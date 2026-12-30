// SPDX-License-Identifier: GPL-2.0-only
// Drain the dedicated H2 trace instance across the fault shell's EXIT cleanup.
// Only record selected symbols, DCTL writes, markers and coverage; no addresses,
// user process names or arbitrary trace content. TERM is a coverage boundary.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t caught;
static void stop(int sig) { caught = sig; }

static long long now(void)
{
	struct timespec t;
	if (clock_gettime(CLOCK_MONOTONIC, &t))
		_exit(2);
	return t.tv_sec * 1000000LL + t.tv_nsec / 1000;
}

static int event(FILE *out, const char *s, char **names)
{
	char stamp[32], what[64];
	unsigned int value;
	const char *cpu = strstr(s, "] ");
	if (!cpu || strstr(s, "LOST ") ||
	    sscanf(cpu, "] %*s %31[0-9.]: %63[a-zA-Z0-9_]", stamp, what) != 2)
		return -1;
	if (!strcmp(what, "tracing_mark_write")) {
		if (strstr(cpu, "tracing_mark_write: H2-armed"))
			return fprintf(out, "%s H2-armed\n", stamp);
		if (strstr(cpu, "tracing_mark_write: H2-reboot"))
			return fprintf(out, "%s H2-reboot\n", stamp);
	} else if (!strcmp(what, "dwc3_writel")) {
		// trace_pipe has an addr field that archived probe traces redact.
		const char *p = strstr(cpu, "dwc3_writel: ");
		unsigned long long base;
		if (!p || sscanf(p, "dwc3_writel: %llx:", &base) != 1 || base != 0xa600000)
			return -1;
		p = strstr(p, " offset c704 value ");
		if (p && sscanf(p, " offset c704 value %8x", &value) == 1)
			return fprintf(out, "%s DCTL=%08x RS=%u\n", stamp, value, value >> 31);
	} else {
		for (; *names; names++)
			if (!strcmp(what, *names))
				return fprintf(out, "%s %s\n", stamp, what);
	}
	return -1;
}

int main(int argc, char **argv)
{
	struct sigaction sa = { .sa_handler = stop };
	char line[4096], boot[64];
	FILE *id = fopen("/proc/sys/kernel/random/boot_id", "r");
	if (argc < 5 || !id || fscanf(id, "%63s", boot) != 1 || strcmp(boot, argv[1]))
		return 2;
	fclose(id);
	if (sigaction(SIGTERM, &sa, NULL) || sigaction(SIGINT, &sa, NULL) ||
	    sigaction(SIGHUP, &sa, NULL))
		return 2;
	int fd = open(argv[2], O_RDONLY | O_CLOEXEC | O_NONBLOCK);
	if (fd < 0)
		return 3;
	int dst = open(argv[3], O_WRONLY | O_CLOEXEC | O_CREAT | O_EXCL, 0600);
	FILE *out = dst < 0 ? NULL : fdopen(dst, "w");
	if (!out)
		return 3;
	fprintf(out, "boot=%s clock=mono format=1\n", boot);
	long long start = now(), beat = 0, flush = 0;
	struct pollfd pfd = { .fd = fd, .events = POLLIN };
	const char *end = "timeout";
	int bad = 0;
	size_t used = 0;
	while (!caught && now() - start < 165000000) {
		long long t = now();
		if (t >= beat) {
			fprintf(out, "alive_us=%lld invalid=%d\n", t, bad);
			beat = t + 1000000;
		}
		if (fflush(out) || ferror(out) || (t >= flush && fdatasync(dst)))
			return 4;
		if (t >= flush)
			flush = t + 250000;
		if (ftell(out) >= 4 * 1024 * 1024) {
			end = "limit";
			break;
		}
		int ready = poll(&pfd, 1, 200);
		if (!ready || (ready < 0 && errno == EINTR))
			continue;
		if (ready < 0) {
			end = "poll-error";
			bad++;
			break;
		}
		ssize_t n = read(fd, line + used, sizeof(line) - used - 1);
		if (n < 0 && (errno == EAGAIN || errno == EINTR))
			continue;
		if (n <= 0) {
			end = "read-error";
			bad++;
			break;
		}
		used += n;
		line[used] = 0;
		char *s = line, *e;
		while ((e = strchr(s, '\n'))) {
			*e = 0;
			if (event(out, s, argv + 4) < 0)
				bad++;
			s = e + 1;
		}
		used -= (size_t)(s - line);
		memmove(line, s, used);
	}
	close(fd);
	fprintf(out, "end_us=%lld reason=%s signal=%d invalid=%d partial=%zu\n",
		now(), caught ? "signal" : end, (int)caught, bad, used);
	return fflush(out) || ferror(out) || fdatasync(dst) || fclose(out) || bad || used;
}
