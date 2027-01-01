// SPDX-License-Identifier: GPL-2.0-only
/* Userspace shims for the real patched module up to (but not including)
 * late_init(). One synthetic restart per process; no device or kernel I/O.
 */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <zlib.h>

#if __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "The fixture runs on a little-endian host like the target."
#endif
typedef uint8_t u8;
typedef uint16_t __le16;
typedef uint32_t __le32;
typedef uint64_t __le64, u64;
typedef struct { u8 b[16]; } uuid_t;
#define __packed __attribute__((packed))
#define UUID_STRING_LEN 36
#define module_param_string(...)
#define module_param(...)
#define cpu_to_le16(x) (x)
#define cpu_to_le32(x) (x)
#define cpu_to_le64(x) (x)
#define crc32_le(s, p, n) ((uint32_t)crc32((s) ^ ~0U, p, n) ^ ~0U)

static struct { int pid; } pid1 = { 1 };
#define current (&pid1)
enum { NOTIFY_DONE, SYS_RESTART, SYSTEM_RESTART, KMSG_DUMP_SHUTDOWN };
static int system_state = SYSTEM_RESTART;
struct notifier_block {
	int (*notifier_call)(struct notifier_block *, unsigned long, void *);
};
struct sys_off_data;
struct kmsg_dump_iter { u64 cur_seq, next_seq; };
struct kmsg_dump_detail { int reason; };
struct kmsg_dumper {
	void (*dump)(struct kmsg_dumper *, struct kmsg_dump_detail *);
	int max_reason;
};

/* The first rewind belongs to prepare, the second to capture. New messages
 * after the snapshot must never cause a third rewind or a read past end. */
static const u64 floor_id = 100;
static u64 end_id, now = 123456789, measure_cost, text_cost;
static unsigned rewinds, measures, texts, writes, target;
static char **records, *fault;
static u8 sector[512];

static u64 ktime_get_mono_fast_ns(void) { return now; }

static void kmsg_dump_rewind(struct kmsg_dump_iter *it)
{
	rewinds++;
	assert(rewinds <= 2);
	it->cur_seq = 0;
	it->next_seq = rewinds == 1 ? floor_id : end_id;
}

static bool kmsg_dump_get_line(struct kmsg_dump_iter *it, bool syslog,
			       char *buf, size_t size, size_t *n)
{
	assert(syslog && rewinds == 2 && it->next_seq == end_id);
	assert(it->cur_seq >= floor_id && it->cur_seq < end_id);
	unsigned i = it->cur_seq - floor_id;
	const char *err = i == target ? fault : "";

	*n = strlen(records[i]);
	if (!buf) {
		assert(!size && measures == i && texts == i);
		measures++;
		if (i == target)
			now += measure_cost;
		if (!strcmp(err, "size-fail"))
			return false;
		it->cur_seq += !strcmp(err, "size-gap") ? 2 : 1;
	} else {
		assert(size == 2048 && *n < size && measures == i + 1 && texts == i);
		texts++;
		if (i == target)
			now += text_cost;
		/* Even an unsuccessful read may have overwritten the old hit. */
		memset(buf, 0xa5, size);
		memcpy(buf, records[i], *n);
		if (!strcmp(err, "read-fail"))
			return false;
		it->cur_seq += !strcmp(err, "read-gap") ? 2 : 1;
		if (!strcmp(err, "short"))
			--*n;
	}
	return true;
}

static struct file { int unused; } memory;
#define bdev_file_open_by_dev(...) (&memory)
#define IS_ERR(f) false
#define PTR_ERR(f) (-EIO)
#define bdev_fput(f) ((void)0)
#define vfs_fsync(f, d) 0

static ssize_t kernel_write(struct file *f, const void *p, size_t n, loff_t *pos)
{
	writes++;
	assert(!*pos && n == sizeof(sector) && writes == 1);
	memcpy(sector, p, n);
	return n;
}

static ssize_t kernel_read(struct file *f, void *p, size_t n, loff_t *pos)
{
	assert(!*pos && n == sizeof(sector) && writes == 1);
	memcpy(p, sector, n);
	return n;
}

#include "witness.inc"

/* argv: debug fault target-index measure-ns text-ns records... */
int main(int argc, char **argv)
{
	struct kmsg_dump_detail why = { KMSG_DUMP_SHUTDOWN };

	assert(argc >= 6);
	debug = atoi(argv[1]);
	fault = argv[2];
	target = strtoul(argv[3], NULL, 10);
	measure_cost = strtoull(argv[4], NULL, 10);
	text_cost = strtoull(argv[5], NULL, 10);
	records = argv + 6;
	end_id = floor_id + argc - 6;
	arm.version = arm.kind = 1;
	arm.boot.b[15] = 1;
	arm.challenge.b[15] = 2;
	arm.floor = arm.seq = arm.end = 90;
	line = arm;
	request_nb.notifier_call(&request_nb, SYS_RESTART, NULL);
	prepare(NULL);
	observer.dump(&observer, &why);
	assert(!writes && rewinds == 2 && !prepared);
	commit();
	printf("%u %u %u\n", measures, texts, writes);
	return fwrite(sector, 1, sizeof(sector), stdout) != sizeof(sector);
}
