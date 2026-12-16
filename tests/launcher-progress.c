/* macOS only. Synthetic publication races, no window enumeration or game. */
#include <assert.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>

static int block_rename, entered, release_writer, fail_rename, fail_close;
static pthread_mutex_t gate = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t changed = PTHREAD_COND_INITIALIZER;

static int controlled_rename(const char *src, const char *dest) {
	if (fail_rename) {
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
#include "../scripts/dev-app/launcher.c"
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
	g_published = 0;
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
	report_terminal(1);
	assert(g_published);
	expect_state("state=done\n");
	race(1);
	race(0);
	return 0;
}
