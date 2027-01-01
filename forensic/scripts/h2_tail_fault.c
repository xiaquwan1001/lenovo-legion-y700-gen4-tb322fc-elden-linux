// SPDX-License-Identifier: GPL-2.0-only
/* QEMU negative controls only. Separate build; never part of the debug patch. */
#include <linux/blkdev.h>
#include <linux/kmsg_dump.h>
#include <linux/ktime.h>
#include <linux/module.h>
#include <linux/of.h>

static bool gap, hit;
module_param(gap, bool, 0);
static bool match(const char *s, size_t n);

static bool test_read(struct kmsg_dump_iter *it, bool syslog, char *buf,
		      size_t size, size_t *len)
{
	bool ok;

	/* Skip over H2-first on the size probe. H2-second is a real record. */
	if (gap && hit && !buf)
		it->cur_seq++;
	ok = kmsg_dump_get_line(it, syslog, buf, size, len);
	if (ok && buf && match(buf, *len))
		hit = true;
	return ok;
}

static u64 test_clock(void)
{
	return ktime_get_mono_fast_ns() + (hit && !gap ? 50000000ULL : 0);
}

/* Refuse the test-only variant before it can arm on any other target. */
static int test_disk(const char *name, dev_t *dev)
{
	if (!of_machine_is_compatible("linux,dummy-virt") || strcmp(name, "/dev/sda"))
		return -ENODEV;
	return lookup_bdev(name, dev);
}

#define lookup_bdev test_disk
#define kmsg_dump_get_line test_read
#define ktime_get_mono_fast_ns test_clock
#include "witness.inc"
