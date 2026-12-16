/* macOS only. Synthetic publication races, no window enumeration or game. */
#include <assert.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <unistd.h>
#include <CoreGraphics/CoreGraphics.h>

/* The real watch loop sees just one synthetic layer-zero window for this PID. */
static int probes, rename_attempts, reject_first;
static CFArrayRef visible_window(void) {
	assert(++probes == 1);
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
	if (fail_rename || (reject_first && rename_attempts == 1)) {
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

#define main launcher_main
#define rename controlled_rename
#define fclose controlled_close
#define CGWindowListCopyWindowInfo(options, id) visible_window()
#include "../scripts/dev-app/launcher.c"
#undef CGWindowListCopyWindowInfo
#undef main
#undef rename
#undef fclose

static void expect_state(const char *state) {
	char line[128];
	FILE *f = fopen(g_progress, "r");
	assert(f && fgets(line, sizeof line, f) && strcmp(line, state) == 0);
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

int main(int argc, char **argv) {
	assert(argc == 2 && chdir(argv[1]) == 0);
	alarm(15); /* turn a stuck writer into a failed test */
	strcpy(g_progress, "progress");
	assert(!progress_write("done", "no panel"));
	assert(access(g_progress, F_OK) != 0);
	FILE *f = fopen(g_progress, "wx");
	assert(f && fprintf(f, "state=building\n") > 0 && fclose(f) == 0);
	fallback("/usr/bin/true", 0, "state=handoff\n");
	fallback("./missing-java", 1, "state=failed\n");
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
