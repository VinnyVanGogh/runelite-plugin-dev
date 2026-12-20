/* macOS only. Synthetic publication races, no window enumeration or game. */
#include <assert.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <CoreGraphics/CoreGraphics.h>

/* The real watch loop sees just one synthetic layer-zero window for this PID. */
static int probes, rename_attempts, reject_first, reject_nth, hidden, unavailable;
static CFArrayRef visible_window(void) {
	probes++;
	if (unavailable) return NULL;
	if (hidden) return CFArrayCreate(NULL, NULL, 0, &kCFTypeArrayCallBacks);
	assert(probes == 1);
	int pid = (int)getpid(), layer = 0;
	CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &pid);
	CFNumberRef l = CFNumberCreate(NULL, kCFNumberIntType, &layer);
	const void *keys[] = { kCGWindowOwnerPID, kCGWindowLayer };
	const void *values[] = { p, l };
	CFDictionaryRef w = CFDictionaryCreate(NULL, keys, values, 2,
	    &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	const void *windows[] = { w };
	CFArrayRef result = CFArrayCreate(NULL, windows, 1, &kCFTypeArrayCallBacks);
	CFRelease(w);
	CFRelease(l);
	CFRelease(p);
	return result;
}

static int block_rename, entered, release_writer, fail_rename, fail_close;
static pthread_mutex_t gate = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t changed = PTHREAD_COND_INITIALIZER;

static int controlled_rename(const char *src, const char *dest) {
	rename_attempts++;
	if (fail_rename || (reject_first && rename_attempts == 1) || rename_attempts == reject_nth) {
		errno = EIO;
		return -1;
	}
	if (block_rename) {
		pthread_mutex_lock(&gate);
		entered = 1;
		pthread_cond_broadcast(&changed);
		while (!release_writer) pthread_cond_wait(&changed, &gate);
		pthread_mutex_unlock(&gate);
	}
	return rename(src, dest);
}

static int controlled_close(FILE *f) {
	int rc = fclose(f);
	if (!fail_close) return rc;
	errno = EIO;
	return EOF;
}

/* Exercise a missing thread and an exhausted observer without the desktop
 * or a minute-long wait. Keep the test's real race threads below. */
static int delayed_exec;
static int controlled_exec(const char *path, char *const argv[]) {
	if (!delayed_exec) return execv(path, argv);
	assert(putchar('x') == 'x' && fflush(stdout) == 0);
	assert(getchar() == 'x');
	if (delayed_exec == 2) return execv(path, argv);
	errno = ENOENT;
	return -1;
}

static void (*on_exit_callback)(void);
#define execv controlled_exec
#define atexit(fn) (on_exit_callback = (fn), 0)
#define pthread_create(thread, attrs, fn, arg) ((void)(thread), (void)(attrs), (void)(fn), (void)(arg), EAGAIN)
#define usleep(usec) ((void)(usec))
#define main launcher_main
#define rename controlled_rename
#define fclose controlled_close
#define CGWindowListCopyWindowInfo(options, id) visible_window()
#include "../scripts/dev-app/launcher.c"
#undef CGWindowListCopyWindowInfo
#undef execv
#undef usleep
#undef pthread_create
#undef atexit
#undef main
#undef rename
#undef fclose

static void expect_state(const char *state) {
	char line[128];
	FILE *f = fopen(g_progress, "r");
	assert(f && fgets(line, sizeof line, f) && strcmp(line, state) == 0);
	if (strncmp(state, "state=building", 14) != 0) {
		int matching = 0;
		while (fgets(line, sizeof line, f)) matching += strcmp(line, "launch=fixture\n") == 0;
		assert(matching == 1);
	}
	assert(fclose(f) == 0);
}

static void *window(void *unused) {
	(void)unused;
	report_terminal(1);
	return NULL;
}

static void *exiting(void *unused) {
	(void)unused;
	at_exit_report();
	return NULL;
}

static void race(int success_first) {
	pthread_t first, second;
	g_published = g_window_seen = 0;
	g_observed_absence = 1; /* exit can fail only after an empty window query */
	entered = release_writer = 0;
	block_rename = 1;
	assert(!pthread_create(&first, NULL, success_first ? window : exiting, NULL));
	pthread_mutex_lock(&gate);
	while (!entered) pthread_cond_wait(&changed, &gate);
	/* The decision is locked until the atomic replace has completed. */
	assert(pthread_mutex_trylock(&g_publish_lock) == EBUSY);
	assert(!pthread_create(&second, NULL, success_first ? exiting : window, NULL));
	release_writer = 1;
	pthread_cond_broadcast(&changed);
	pthread_mutex_unlock(&gate);
	assert(!pthread_join(first, NULL) && !pthread_join(second, NULL));
	block_rename = 0;
	assert(g_published);
	expect_state(success_first ? "state=done\n" : "state=failed\n");
}

static void fallback(char *exe, int expected, const char *state) {
	pid_t pid = fork();
	assert(pid >= 0);
	if (pid == 0) {
		char *args[] = { exe, NULL };
		_exit(exec_java(args));
	}
	int status;
	assert(waitpid(pid, &status, 0) == pid);
	assert(WIFEXITED(status) && WEXITSTATUS(status) == expected);
	expect_state(state);
}

static void observation_ended(int no_thread) {
	pid_t pid = fork();
	assert(pid >= 0);
	if (pid == 0) {
		g_published = g_window_seen = probes = rename_attempts = 0;
		hidden = 1;
		assert(progress_write("building", "Starting RuneLite"));
		if (no_thread) {
			start_window_watch();
			assert(on_exit_callback);
			on_exit_callback();
		} else {
			watch_for_window(NULL);
			assert(probes == 240);
			at_exit_report();
		}
		expect_state("state=handoff\n");
		_exit(0);
	}
	int status;
	assert(waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0);
}

/* A failed query is not proof of absence. Check the boundary between
 * a successful probe and the first attempt to write its result. */
static void exit_after_query(int absent, int unknown, const char *expected) {
	pid_t pid = fork();
	assert(pid >= 0);
	if (pid == 0) {
		probes = 0;
		hidden = absent;
		unavailable = unknown;
		assert(progress_write("building", "Starting RuneLite"));
		int result = own_window_exists();
		assert(probes == 1);
		at_exit_report();
		expect_state(expected);
		assert(result == (unknown ? -1 : !absent));
		_exit(0);
	}
	int status;
	assert(waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0);
}

/* Exit with no query ever made by the watcher (the JVM failed at once). */
static void immediate_exit(int absent, int unknown, const char *expected) {
	pid_t pid = fork();
	assert(pid >= 0);
	if (pid == 0) {
		probes = g_published = g_window_seen = g_observed_absence = g_observation_ended = 0;
		hidden = absent;
		unavailable = unknown;
		assert(progress_write("building", "Starting RuneLite"));
		at_exit_report();
		expect_state(expected);
		_exit(0);
	}
	int status;
	assert(waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0);
}

int main(int argc, char **argv) {
	assert((argc == 2 || argc == 3) && chdir(argv[1]) == 0);
	alarm(15); /* turn a stuck writer into a failed test */
	strcpy(g_progress, "progress");
	strcpy(g_launch_id, "fixture");
	if (argc == 3) {
		if (strcmp(argv[2], "replaced") == 0) {
			/* The replacement process stays live while Java checks the lock. */
			assert(putchar('y') == 'y' && fflush(stdout) == 0);
			assert(getchar() == 'y');
			return 0;
		}
		if (strcmp(argv[2], "success") == 0) {
			delayed_exec = 2;
			char *args[] = {argv[0], argv[1], "replaced", NULL};
			return exec_java(args);
		}
		assert(strcmp(argv[2], "delay") == 0);
		delayed_exec = 1;
		reject_nth = 2; /* retry the first failure publication */
		char *args[] = {"./missing-java", NULL};
		int rc = exec_java(args);
		assert(rename_attempts == 3);
		return rc;
	}
	assert(!progress_write("done", "no panel"));
	assert(access(g_progress, F_OK) != 0);
	FILE *f = fopen(g_progress, "wx");
	assert(f && fprintf(f, "state=building\n") > 0 && fclose(f) == 0);
	fallback("/usr/bin/true", 0, "state=handoff\n");
	fallback("./missing-java", 1, "state=failed\n");
	/* Each child inherits the initial failed file. Reject one atomic
	 * replacement at handoff, then the first failure after handoff. */
	rename_attempts = 0;
	reject_nth = 1;
	fallback("/usr/bin/true", 0, "state=handoff\n");
	reject_nth = 2;
	fallback("./missing-java", 1, "state=failed\n");
	reject_nth = 0;
	observation_ended(0);
	observation_ended(1);
	exit_after_query(1, 1, "state=handoff\n");
	exit_after_query(1, 0, "state=failed\n");
	exit_after_query(0, 0, "state=done\n");
	/* A JVM that dies before the watcher's first query leaves no observation at
	 * all. The exit handler must look for itself: no window is a failure the
	 * panel has to show, a query outage still is not. */
	immediate_exit(1, 0, "state=failed\n");
	immediate_exit(1, 1, "state=handoff\n");
	immediate_exit(0, 0, "state=done\n");
	/* The first empty observation must not outlive a subsequent query outage. */
	hidden = 1;
	assert(own_window_exists() == 0);
	unavailable = 1;
	assert(own_window_exists() == -1);
	at_exit_report();
	expect_state("state=handoff\n");
	probes = hidden = unavailable = g_observed_absence = g_observation_ended = 0;
	assert(progress_write("failed", "previous state"));
	fail_close = 1;
	report_terminal(1);
	assert(!g_published);
	expect_state("state=failed\n");
	fail_close = 0;
	fail_rename = 1;
	report_terminal(1);
	assert(!g_published);
	expect_state("state=failed\n");
	fail_rename = 0;
	rename_attempts = g_window_seen = 0;
	reject_first = 1;
	watch_for_window(NULL);
	assert(g_published && rename_attempts == 2);
	expect_state("state=done\n");
	reject_first = 0;
	probes = rename_attempts = g_published = g_window_seen = 0;
	fail_rename = 1;
	watch_for_window(NULL);
	assert(!g_published && rename_attempts == 3);
	fail_rename = 0;
	at_exit_report();
	assert(g_published && rename_attempts == 4);
	expect_state("state=done\n");
	race(1);
	race(0);
	return 0;
}
