// SPDX-License-Identifier: GPL-2.0-only
/* QEMU init: does someone else's cache look like *our* backwards walk? */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

#define PAGE 4096
#define MiB (1024 * 1024)
#define START (8 * MiB)
#define LEN (8 * MiB)
#define FILE_SIZE (START + LEN)
#define RA_PATH "/sys/block/vda/queue/read_ahead_kb"
#define CHECK(x) do { if (!(x)) { perror("FAIL " #x); reboot(RB_POWER_OFF); _exit(1); } } while (0)

static unsigned long long read_bytes(void)
{
	FILE *f = fopen("/proc/self/io", "r");
	unsigned long long n;
	char line[128];

	CHECK(f);
	while (fgets(line, sizeof(line), f)) {
		if (sscanf(line, "read_bytes: %llu", &n) == 1) {
			fclose(f);
			return n;
		}
	}
	CHECK(0);
}

static void set_ra(int kb)
{
	FILE *f = fopen(RA_PATH, "w");
	int actual;

	CHECK(f && fprintf(f, "%d\n", kb) > 0 && !fclose(f));
	f = fopen(RA_PATH, "r");
	CHECK(f && fscanf(f, "%d", &actual) == 1 && actual == kb);
	fclose(f);
}

/* The observer never dereferences this mapping or shares f_ra with the reader. */
static int resident(char *map, int offset, int len)
{
	unsigned char vec[FILE_SIZE / PAGE];
	int n = 0;

	CHECK(!mincore(map + offset, len, vec));
	for (int i = 0; i < len / PAGE; i++)
		n += vec[i] & 1;
	return n;
}

/* Each stride skips a page and the readahead setting covers just one. */
static void prime(int fd, int offset, int misses)
{
	struct rusage a, b;
	char *p = mmap(NULL, MiB, PROT_READ, MAP_PRIVATE, fd, offset);

	CHECK(p != MAP_FAILED && !getrusage(RUSAGE_SELF, &a));
	for (int i = 0; i < misses; i++)
		CHECK(*(volatile char *)(p + i * 2 * PAGE) == 'x');
	CHECK(!getrusage(RUSAGE_SELF, &b) && b.ru_majflt - a.ru_majflt == misses);
	CHECK(!munmap(p, MiB));
}

enum access_type { FIRST, MIDDLE, WALK, AFTER_CUTOFF };

static void trial(int kb, int advice, int warm, enum access_type type)
{
	int huge = advice == MADV_HUGEPAGE;
	int unit = huge ? 2 * MiB : PAGE;
	int offset = type == MIDDLE ? LEN / 2 - PAGE : 0;
	int above = START + offset + unit;
	int observer, reader, below, added;
	unsigned long long before, io;
	struct rusage a, b;
	char *map, *p;

	set_ra(kb);
	observer = open("/mnt/data", O_RDONLY);
	CHECK(observer >= 0);
	CHECK(!posix_fadvise(observer, 0, 0, POSIX_FADV_DONTNEED));
	map = mmap(NULL, FILE_SIZE, PROT_READ, MAP_PRIVATE, observer, 0);
	CHECK(map != MAP_FAILED && !resident(map, 0, FILE_SIZE));
	if (warm) {
		char *buf = malloc(warm);

		CHECK(buf && !posix_fadvise(observer, 0, 0, POSIX_FADV_RANDOM));
		CHECK(pread(observer, buf, warm, above) == warm);
		free(buf);
		CHECK(resident(map, above, warm) == warm / PAGE);
		CHECK(resident(map, 0, FILE_SIZE) == warm / PAGE);
	}
	if (type == AFTER_CUTOFF)
		set_ra(4);
	reader = open("/mnt/data", O_RDONLY);
	CHECK(reader >= 0);
	if (type == AFTER_CUTOFF) {
		prime(reader, 0, 100);
		set_ra(kb);
		/* Update ra_pages without reopening the file or resetting mmap_miss. */
		CHECK(!posix_fadvise(reader, 0, 0, POSIX_FADV_NORMAL));
		CHECK(!posix_fadvise(observer, 0, 0, POSIX_FADV_DONTNEED));
		CHECK(!resident(map, 0, FILE_SIZE));
	}
	p = mmap(NULL, LEN, PROT_READ, MAP_PRIVATE, reader, START);
	CHECK(p != MAP_FAILED && !madvise(p, LEN, advice));
	before = read_bytes();
	CHECK(!getrusage(RUSAGE_SELF, &a));
	if (type == WALK || type == AFTER_CUTOFF) {
		for (int i = LEN - PAGE; i >= 0; i -= PAGE)
			CHECK(*(volatile char *)(p + i) == 'x');
	} else {
		CHECK(*(volatile char *)(p + offset) == 'x');
	}
	CHECK(!getrusage(RUSAGE_SELF, &b));
	/* Let any asynchronous reads complete; check accounting against residency. */
	usleep(100000);
	io = read_bytes() - before;
	below = resident(map, 0, START + offset);
	added = resident(map, START + offset, LEN - offset) - warm / PAGE;
	printf("RA %s %s kb=%d warm=%d bytes=%llu below=%d rest=%d major=%ld\n",
	       huge ? "huge" : "seq", type == AFTER_CUTOFF ? "cutoff" :
	       type == WALK ? "walk" : type == MIDDLE ? "middle" : "first", kb,
	       warm / PAGE, io, below, added, b.ru_majflt - a.ru_majflt);
	CHECK(io == (unsigned long long)(below + added) * PAGE);
	CHECK(!munmap(p, LEN) && !munmap(map, FILE_SIZE));
	close(reader);
	close(observer);
}

/* The child touches only the inherited 2 MiB file mapping. */
static int pmd_kb(void)
{
	FILE *f = fopen("/proc/self/smaps", "r");
	int kb, total = 0;
	char line[256];

	CHECK(f);
	while (fgets(line, sizeof(line), f))
		if (sscanf(line, "FilePmdMapped: %d", &kb) == 1)
			total += kb;
	fclose(f);
	return total;
}

static char *huge_map(int fd, int off)
{
	char *p = mmap(NULL, 2 * MiB, PROT_READ, MAP_PRIVATE, fd, off);

	CHECK(p != MAP_FAILED && !madvise(p, 2 * MiB, MADV_HUGEPAGE));
	return p;
}

/* Prime mmap_miss around 100 without touching the later cold target at 0. */
enum child_access { NONE, SHARED, REOPEN };

static void threshold(int misses, enum child_access child)
{
	int observer, reader, status, n;
	unsigned long long before, io;
	char *map, *p;
	pid_t pid;

	set_ra(4);
	observer = open("/mnt/data", O_RDONLY);
	CHECK(observer >= 0 && !posix_fadvise(observer, 0, 0, POSIX_FADV_DONTNEED));
	map = mmap(NULL, FILE_SIZE, PROT_READ, MAP_PRIVATE, observer, 0);
	CHECK(map != MAP_FAILED && !resident(map, 0, FILE_SIZE));
	p = huge_map(observer, START);
	CHECK(*(volatile char *)p == 'x');
	CHECK(!munmap(p, 2 * MiB) && resident(map, START, 2 * MiB) == 512);
	reader = open("/mnt/data", O_RDONLY);
	CHECK(reader >= 0);
	prime(reader, 14 * MiB, misses);
	p = huge_map(reader, START);
	pid = fork();
	CHECK(pid >= 0);
	if (!pid) {
		struct rusage ru;

		if (child == REOPEN) {
			int fd = open("/mnt/data", O_RDONLY);

			if (fd < 0 || munmap(p, 2 * MiB))
				_exit(1);
			p = huge_map(fd, START);
		}
		if (pmd_kb() || (child != NONE && *(volatile char *)p != 'x') ||
		    pmd_kb() != 2048 * (child != NONE) ||
		    getrusage(RUSAGE_SELF, &ru) || ru.ru_majflt)
			_exit(1);
		_exit(0);
	}
	CHECK(waitpid(pid, &status, 0) == pid && status == 0);
	CHECK(!munmap(p, 2 * MiB) && !resident(map, 0, START));
	p = huge_map(reader, 0);
	before = read_bytes();
	CHECK(*(volatile char *)p == 'x');
	usleep(100000);
	io = read_bytes() - before;
	n = resident(map, 0, START);
	printf("RA gate misses=%d child_pmd=%d reopen=%d bytes=%llu pages=%d\n",
	       misses, child != NONE, child == REOPEN, io, n);
	CHECK(io == (unsigned long long)n * PAGE);
	CHECK(!munmap(p, 2 * MiB) && !munmap(map, FILE_SIZE));
	close(reader);
	close(observer);
}

int main(void)
{
	if (getpid() != 1)
		return 1;
	setbuf(stdout, NULL);
	CHECK(sysconf(_SC_PAGESIZE) == PAGE);
	CHECK(!mount("devtmpfs", "/dev", "devtmpfs", 0, NULL));
	CHECK(!mount("proc", "/proc", "proc", 0, NULL));
	CHECK(!mount("sysfs", "/sys", "sysfs", 0, NULL));
	for (int i = 0; i < 100 && access("/dev/vda", F_OK); i++)
		usleep(20000);
	CHECK(!mount("/dev/vda", "/mnt", "ext4", MS_RDONLY, "noload"));
	for (int rep = 0; rep < 3; rep++) {
		for (int kb = 128; kb <= 8192; kb *= 64) {
			trial(kb, MADV_SEQUENTIAL, 0, FIRST);
			trial(kb, MADV_SEQUENTIAL, kb * 1024 - PAGE, FIRST);
		}
		trial(8192, MADV_HUGEPAGE, 0, FIRST);
		trial(8192, MADV_HUGEPAGE, PAGE, FIRST);
		trial(8192, MADV_HUGEPAGE, 2 * MiB, FIRST);
		trial(128, MADV_SEQUENTIAL, 32 * PAGE, MIDDLE);
		trial(128, MADV_SEQUENTIAL, 0, WALK);
		trial(128, MADV_HUGEPAGE, 0, AFTER_CUTOFF);
		threshold(99, NONE);
		threshold(100, NONE);
		threshold(100, SHARED);
		threshold(100, REOPEN);
		threshold(101, SHARED);
	}
	puts("RA done");
	reboot(RB_POWER_OFF);
	return 1;
}
