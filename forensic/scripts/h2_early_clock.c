// SPDX-License-Identifier: GPL-2.0-only
/* Diskless B11 only: clock checks around the B6 observer, then native journal probes. */
#define SD_JOURNAL_SUPPRESS_LOCATION
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sd-journal.h>

static uint64_t now(clockid_t id)
{
	struct timespec t;
	if (clock_gettime(id, &t))
		exit(1);
	return (uint64_t)t.tv_sec * 1000000 + t.tv_nsec / 1000;
}

/* Read one live entry. The host joins by boot, sequence domain, number and J. */
static int snapshot(const char *label, const char *file)
{
	sd_journal *j;
	sd_id128_t boot, domain;
	uint64_t us, seq;
	const char *paths[] = { file, NULL };
	if (sd_journal_open_files(&j, paths, 0) < 0)
		return 1;
	uint64_t begin = now(CLOCK_MONOTONIC);
	int ok = sd_journal_seek_tail(j) >= 0 && sd_journal_previous(j) > 0 &&
		sd_journal_get_monotonic_usec(j, &us, &boot) >= 0 &&
		sd_journal_get_seqnum(j, &seq, &domain) >= 0;
	if (ok)
		printf("B11 %s boot=" SD_ID128_FORMAT_STR " domain=" SD_ID128_FORMAT_STR
		       " seq=%" PRIu64 " j_us=%" PRIu64 " begin_us=%" PRIu64 " read_us=%" PRIu64 "\n",
		       label, SD_ID128_FORMAT_VAL(boot), SD_ID128_FORMAT_VAL(domain), seq, us,
		       begin, now(CLOCK_MONOTONIC));
	sd_journal_close(j);
	return !ok;
}

int main(int argc, char **argv)
{
	struct timespec res;
	if (argc < 2 || getpid() == 1 || !getenv("INVOCATION_ID") ||
	    access("/run/b5-query", X_OK) || clock_getres(CLOCK_MONOTONIC, &res) || res.tv_sec)
		return 1;
	if (!strcmp(argv[1], "tail") || !strcmp(argv[1], "early"))
		return argc == 3 ? snapshot(argv[1], argv[2]) : 1;
	const uint64_t a = now(CLOCK_MONOTONIC);
	const uint64_t b = now(CLOCK_BOOTTIME);
	const uint64_t c = now(CLOCK_MONOTONIC);
	printf("B11 %s mono_boot_mono_us=%" PRIu64 ",%" PRIu64 ",%" PRIu64 " res_ns=%ld pid=%d\n",
	       argv[1], a, b, c, res.tv_nsec, getpid());
	if (!strcmp(argv[1], "before"))
		return 0;
	if (strcmp(argv[1], "after"))
		return 1;
	for (int i = 1; i <= 3; i++) {
		uint64_t begin = now(CLOCK_MONOTONIC);
		if (sd_journal_send("MESSAGE=B11 after observation %d", i,
				    "B11_BEGIN=%" PRIu64, begin, NULL) < 0)
			return 1;
		printf("B11 send=%d begin_us=%" PRIu64 " end_us=%" PRIu64 "\n",
		       i, begin, now(CLOCK_MONOTONIC));
	}
	return 0;
}
