/*
 * RuneLite Dev.app's executable. Built by scripts/build-dev-app.sh.
 *
 * Why native: when the app's script `exec`s the JDK's bin/java, macOS sees the
 * running client as "java" (net.java.openjdk.java), not as the app, so tools
 * that find windows by app (Gemini computer use, `open -a`) cannot see it.
 * This launcher instead loads the JDK's libjli and calls JLI_Launch in its own
 * process, like jpackage does: the client window belongs to RuneLite Dev.
 *
 * Flow:
 *   1. Run Contents/Resources/run.sh (the dev loader: build, sideload, resolve
 *      the run command) with DEV_APP_PRINT_EXEC=<tmp file>. The loader writes
 *      NUL-separated: client log, working dir, java, then the full argv.
 *   2. Redirect stdout/stderr to the client log, chdir, dlopen
 *      <java home>/lib/libjli.dylib and call JLI_Launch with that argv.
 *   3. On macOS, libjli parks this first thread in the Cocoa run loop and
 *      calls main() again on a new thread with the same argv
 *      (java_md_macosx.m, apple_main). `g_jli` tells that second call to go
 *      straight to JLI_Launch.
 * If libjli cannot be loaded, it falls back to exec'ing java (the old way).
 *
 * Loading window: the loader (scripts/dev-loader.sh) shows scripts/ProgressWindow.java
 * and leaves it on "Starting RuneLite" when it hands over, watching this process.
 * It must stay up until the client is really there, so this launcher rewrites the
 * window's status file (the same key=value file the loader writes, DEV_LOADER_PROGRESS_FILE):
 *   - state=done once this process owns an on-screen window (the client's first one,
 *     splash included), found with CGWindowListCopyWindowInfo; no permission is needed
 *     for the owner pid and layer;
 *   - state=failed if the process exits before that happened (the JVM could not start).
 * Nothing is written when there is no status file, i.e. no window was started.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

/* JLI_Launch from OpenJDK java.base/share/native/libjli/java.h (jdk21u).
 * jboolean is unsigned char, jint is int. */
typedef int (*jli_launch_fn)(int argc, char **argv, int jargc, const char **jargv,
                             int appclassc, const char **appclassv,
                             const char *fullversion, const char *dotversion,
                             const char *pname, const char *lname,
                             unsigned char javaargs, unsigned char cpwildcard,
                             unsigned char javaw, int ergo_class);

static jli_launch_fn g_jli = NULL;

static int jli(int argc, char **argv) {
	return g_jli(argc, argv, 0, NULL, 0, NULL, "dev", "dev", "java", "java", 0, 1, 0, 0);
}

static void logmsg(const char *msg, const char *detail) {
	fprintf(stderr, "runelite-dev launcher: %s%s%s\n", msg, detail ? ": " : "", detail ? detail : "");
}

/* ---- loading window status (see the header comment) ---- */

static char g_progress[PATH_MAX]; /* the window's status file; empty if unknown */
static volatile int g_window_seen = 0;

/* Rewrites the status file whole and moves it into place (the window never reads a
 * half write). Does nothing when the file is not there: no window was started. */
static void progress_write(const char *state, int percent, const char *text) {
	struct stat st;
	char tmp[PATH_MAX];
	if (g_progress[0] == '\0' || stat(g_progress, &st) != 0) return;
	snprintf(tmp, sizeof tmp, "%s.launcher.tmp", g_progress);
	FILE *f = fopen(tmp, "w");
	if (f == NULL) return;
	fprintf(f, "state=%s\npercent=%d\ntext=%s\n", state, percent, text);
	fclose(f);
	rename(tmp, g_progress);
}

/* True when this process owns an on-screen, normal-layer window. */
static int own_window_exists(void) {
	CFArrayRef list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
	int found = 0;
	if (list == NULL) return 0;
	CFIndex n = CFArrayGetCount(list);
	for (CFIndex i = 0; i < n && !found; i++) {
		CFDictionaryRef w = (CFDictionaryRef)CFArrayGetValueAtIndex(list, i);
		CFNumberRef pidn = (CFNumberRef)CFDictionaryGetValue(w, kCGWindowOwnerPID);
		CFNumberRef layern = (CFNumberRef)CFDictionaryGetValue(w, kCGWindowLayer);
		int p = 0, layer = -1;
		if (pidn != NULL) CFNumberGetValue(pidn, kCFNumberIntType, &p);
		if (layern != NULL) CFNumberGetValue(layern, kCFNumberIntType, &layer);
		if (p == (int)getpid() && layer == 0) found = 1;
	}
	CFRelease(list);
	return found;
}

/* Polls for the client's first window; the window closes itself after 60 s anyway. */
static void *watch_for_window(void *arg) {
	(void)arg;
	for (int i = 0; i < 240; i++) {
		if (own_window_exists()) {
			g_window_seen = 1;
			progress_write("done", 100, "RuneLite is up");
			return NULL;
		}
		usleep(250000);
	}
	return NULL;
}

/* The process is ending: if the client never showed a window, say so. */
static void at_exit_report(void) {
	if (!g_window_seen) {
		progress_write("failed", 100, "RuneLite exited before its window appeared.");
	}
}

static void start_window_watch(void) {
	pthread_t t;
	pthread_attr_t attr;
	atexit(at_exit_report);
	if (pthread_attr_init(&attr) != 0) return;
	pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);
	if (pthread_create(&t, &attr, watch_for_window, NULL) != 0) {
		logmsg("cannot start the window watcher", strerror(errno));
	}
	pthread_attr_destroy(&attr);
}

int main(int argc, char **argv) {
	if (g_jli != NULL) {
		return jli(argc, argv); /* second call, on the Java main thread */
	}

	/* App log for our own messages (run.sh appends to the same file). */
	const char *home = getenv("HOME");
	const char *pfile = getenv("DEV_LOADER_PROGRESS_FILE");
	char path[PATH_MAX];
	if (pfile != NULL && *pfile) {
		snprintf(g_progress, sizeof g_progress, "%s", pfile);
	} else if (home != NULL) {
		snprintf(g_progress, sizeof g_progress, "%s/.runelite/dev-loader/progress", home);
	}
	if (home != NULL) {
		snprintf(path, sizeof path, "%s/.runelite/dev-loader", home);
		mkdir(path, 0755);
		snprintf(path, sizeof path, "%s/.runelite/dev-loader/app.log", home);
		int fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0644);
		if (fd >= 0) {
			dup2(fd, 1);
			dup2(fd, 2);
			close(fd);
		}
	}

	/* Contents/MacOS/<exe> -> Contents/Resources/run.sh */
	char exe[PATH_MAX], real[PATH_MAX], script[PATH_MAX];
	uint32_t size = sizeof exe;
	if (_NSGetExecutablePath(exe, &size) != 0 || realpath(exe, real) == NULL) {
		logmsg("cannot find own path", NULL);
		return 1;
	}
	snprintf(script, sizeof script, "%s/../Resources/run.sh", dirname(real));

	const char *tmpdir = getenv("TMPDIR");
	char out[PATH_MAX];
	snprintf(out, sizeof out, "%s/runelite-dev-exec.XXXXXX", tmpdir && *tmpdir ? tmpdir : "/tmp");
	int ofd = mkstemp(out);
	if (ofd < 0) {
		logmsg("mkstemp failed", strerror(errno));
		return 1;
	}
	close(ofd);

	char pid[32];
	snprintf(pid, sizeof pid, "%d", (int)getpid());
	setenv("DEV_LOADER_WATCH_PID", pid, 1);
	setenv("DEV_APP_PRINT_EXEC", out, 1);

	pid_t child = fork();
	if (child < 0) {
		logmsg("fork failed", strerror(errno));
		unlink(out);
		return 1;
	}
	if (child == 0) {
		execl("/bin/bash", "bash", script, (char *)NULL);
		logmsg("cannot run", script);
		_exit(127);
	}
	int status = 0;
	while (waitpid(child, &status, 0) < 0 && errno == EINTR) {
	}
	unsetenv("DEV_APP_PRINT_EXEC");
	unsetenv("DEV_LOADER_WATCH_PID");

	/* Read the command. Empty: the loader ran the client itself (fallback) or
	 * a session was already running; either way, we are done. */
	FILE *f = fopen(out, "rb");
	char *buf = NULL;
	long len = 0;
	if (f != NULL) {
		fseek(f, 0, SEEK_END);
		len = ftell(f);
		fseek(f, 0, SEEK_SET);
		if (len > 0 && (buf = malloc((size_t)len + 1)) != NULL) {
			len = (long)fread(buf, 1, (size_t)len, f);
			buf[len] = '\0';
		}
		fclose(f);
	}
	unlink(out);
	int rc = WIFEXITED(status) ? WEXITSTATUS(status) : 1;
	if (buf == NULL || len == 0) {
		return rc;
	}

	int n = 0;
	for (long i = 0; i < len; i++) {
		if (buf[i] == '\0') n++;
	}
	char **ent = calloc((size_t)n + 1, sizeof(char *));
	if (ent == NULL) return 1;
	int k = 0;
	for (long i = 0; i < len && k < n; k++) {
		ent[k] = buf + i;
		i += (long)strlen(buf + i) + 1;
	}
	if (n < 5) { /* log, wd, java, at least -cp/main */
		logmsg("command file too short", out);
		return 1;
	}
	const char *clientlog = ent[0], *wd = ent[1];
	char **jargv = ent + 2; /* java, args... */
	int jargc = n - 2;

	if (chdir(wd) != 0) {
		logmsg("cannot cd", wd);
	}
	if (*clientlog) {
		int fd = open(clientlog, O_WRONLY | O_CREAT | O_TRUNC, 0644);
		if (fd >= 0) {
			dup2(fd, 1);
			dup2(fd, 2);
			close(fd);
		}
	}

	/* <java home>/bin/java -> <java home>/lib/libjli.dylib */
	char javareal[PATH_MAX], lib[PATH_MAX];
	if (realpath(jargv[0], javareal) != NULL) {
		char *bin = dirname(javareal);
		snprintf(lib, sizeof lib, "%s/../lib/libjli.dylib", bin);
		void *h = dlopen(lib, RTLD_NOW | RTLD_GLOBAL);
		if (h != NULL) {
			g_jli = (jli_launch_fn)dlsym(h, "JLI_Launch");
		}
		if (g_jli == NULL) {
			logmsg("libjli not usable, falling back to exec java", dlerror());
		}
	}
	if (g_jli != NULL) {
		start_window_watch(); /* the loading window stays up until the client's window exists */
		return jli(jargc, jargv);
	}
	execv(jargv[0], jargv);
	logmsg("exec java failed", strerror(errno));
	return 1;
}
