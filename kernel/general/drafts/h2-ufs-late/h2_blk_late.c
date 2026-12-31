// SPDX-License-Identifier: GPL-2.0-only
/* C1 experimental late-restart witness: arm/line frames on a dedicated block device.
 * Requires the companion h2-ufs-late kernel variant exports (h2_late_commit and
 * h2_defer_ufs_shutdown).  Disposable lab module; no unload path.
 */
#include <linux/blkdev.h>
#include <linux/crc32.h>
#include <linux/fs.h>
#include <linux/kmsg_dump.h>
#include <linux/ktime.h>
#include <linux/module.h>
#include <linux/reboot.h>
#include <linux/sched.h>
#include <linux/uuid.h>

#define FRAME_BYTES 512
#define MAX_RECORDS 256
#define BUDGET_NS 50000000ULL

extern void (*h2_late_commit)(void);
extern bool h2_defer_ufs_shutdown;

struct frame {
	u8 version, kind;
	__le16 len;
	uuid_t boot, challenge;
	__le64 floor, seq, end, scan_ns;
	u8 data[88];
	__le32 crc;
} __packed;
static_assert(sizeof(struct frame) == 160);

static char boot_id[UUID_STRING_LEN + 1];
static char challenge[UUID_STRING_LEN + 1];
static char blkdev[128] = "/dev/disk/by-partlabel/pstoreblk";
static u64 offset;
static int debug;
static dev_t blk_dev;
module_param_string(boot_id, boot_id, sizeof(boot_id), 0);
module_param_string(challenge, challenge, sizeof(challenge), 0);
module_param_string(blkdev, blkdev, sizeof(blkdev), 0);
module_param(offset, ullong, 0);
module_param(debug, int, 0);

static struct frame arm, line;
static char record[2048];
static u64 floor_seq, diag_floor, diag_end, diag_n, diag_need;
static int diag_reason;
static bool ordinary, prepared, captured;

static int put_frame(struct frame *f)
{
	u8 buf[FRAME_BYTES] = {};
	struct file *file;
	ssize_t n;
	loff_t pos = offset;

	if (offset & 511)
		return -EINVAL;
	f->crc = cpu_to_le32(crc32_le(~0U, (u8 *)f, offsetof(struct frame, crc)) ^ ~0U);
	memcpy(buf, f, sizeof(*f));
	file = bdev_file_open_by_dev(blk_dev, BLK_OPEN_READ | BLK_OPEN_WRITE,
				     &arm, NULL);
	if (IS_ERR(file))
		return PTR_ERR(file);
	n = kernel_write(file, buf, sizeof(buf), &pos);
	if (n != sizeof(buf)) {
		bdev_fput(file);
		return n < 0 ? n : -EIO;
	}
	if (vfs_fsync(file, 0)) {
		bdev_fput(file);
		return -EIO;
	}
	memset(buf, 0, sizeof(buf));
	pos = offset;
	n = kernel_read(file, buf, sizeof(buf), &pos);
	bdev_fput(file);
	if (n != sizeof(buf) || memcmp(buf, f, sizeof(*f)))
		return -EIO;
	return 0;
}

static bool match(const char *s, size_t n)
{
	static const char suffix[] = "][    T1] reboot: Restarting system\n";
	int i;

	if (n != 16 + sizeof(suffix) - 1 || memcmp(s, "<0>[", 4) ||
	    s[9] != '.' || memcmp(s + 16, suffix, sizeof(suffix) - 1))
		return false;
	for (i = 4; i < 8 && s[i] == ' '; i++)
		;
	if (i < 8 && s[i] == '0')
		return false;
	for (; i < 16; i++)
		if (i != 9 && (s[i] < '0' || s[i] > '9'))
			return false;
	return true;
}

static int request(struct notifier_block *nb, unsigned long action, void *cmd)
{
	ordinary = action == SYS_RESTART && !cmd && current->pid == 1;
	return NOTIFY_DONE;
}
static struct notifier_block request_nb = { .notifier_call = request };

static int prepare(struct sys_off_data *data)
{
	struct kmsg_dump_iter it;

	if (ordinary && current->pid == 1) {
		kmsg_dump_rewind(&it);
		floor_seq = it.next_seq;
		prepared = true;
	}
	return NOTIFY_DONE;
}

static void capture(struct kmsg_dumper *d, struct kmsg_dump_detail *why)
{
	struct kmsg_dump_iter it, size_it;
	u64 start, seq, end, elapsed;
	size_t n, need;

	if (why->reason != KMSG_DUMP_SHUTDOWN || system_state != SYSTEM_RESTART ||
	    current->pid != 1 || !prepared) {
		diag_reason = 1;
		return;
	}
	prepared = false;
	start = ktime_get_mono_fast_ns();
	kmsg_dump_rewind(&it);
	end = it.next_seq;
	diag_floor = floor_seq;
	diag_end = end;
	if (it.cur_seq > floor_seq || end <= floor_seq || end - floor_seq > MAX_RECORDS) {
		diag_reason = 2;
		return;
	}
	it.cur_seq = floor_seq;
	for (seq = floor_seq; seq < end; seq++) {
		size_it = it;
		if (ktime_get_mono_fast_ns() - start >= BUDGET_NS) {
			diag_reason = 3;
			return;
		}
		if (!kmsg_dump_get_line(&size_it, true, NULL, 0, &need) ||
		    size_it.cur_seq != seq + 1 || !need || need >= sizeof(record)) {
			diag_reason = 4;
			return;
		}
		if (!kmsg_dump_get_line(&it, true, record, sizeof(record), &n) ||
		    it.cur_seq != seq + 1 || n != need) {
			diag_reason = 5;
			return;
		}
		diag_n = n;
		diag_need = need;
		if (match(record, n) != (seq + 1 == end)) {
			diag_reason = 6;
			return;
		}
	}
	elapsed = ktime_get_mono_fast_ns() - start;
	if (elapsed >= BUDGET_NS || n > sizeof(line.data)) {
		diag_reason = 7;
		return;
	}
	diag_reason = 8;
	line.version = 1;
	line.kind = 2;
	line.floor = cpu_to_le64(floor_seq);
	line.seq = cpu_to_le64(end - 1);
	line.end = cpu_to_le64(end);
	line.scan_ns = cpu_to_le64(elapsed);
	line.len = cpu_to_le16(n);
	memcpy(line.data, record, n);
	captured = true;
}
static struct kmsg_dumper observer = {
	.dump = capture,
	.max_reason = KMSG_DUMP_SHUTDOWN,
};

static void commit(void)
{
	struct frame diag;

	if (captured) {
		captured = false;
		put_frame(&line);
		return;
	}
	if (!debug)
		return;
	diag = arm;
	diag.kind = 3;
	diag.floor = cpu_to_le64(diag_floor);
	diag.seq = cpu_to_le64(diag_reason);
	diag.end = cpu_to_le64(diag_end);
	diag.scan_ns = cpu_to_le64(diag_need);
	diag.len = cpu_to_le16(diag_n > sizeof(diag.data) ? sizeof(diag.data) : diag_n);
	memcpy(diag.data, record, diag.len);
	put_frame(&diag);
}

static int __init late_init(void)
{
	struct sys_off_handler *prep;
	struct kmsg_dump_iter it;
	int ret;

	if (uuid_parse(boot_id, &arm.boot) || uuid_is_null(&arm.boot) ||
	    uuid_parse(challenge, &arm.challenge) || uuid_is_null(&arm.challenge))
		return -EINVAL;
	if (offset & 511)
		return -EINVAL;
	ret = lookup_bdev(blkdev, &blk_dev);
	if (ret)
		return ret;
	kmsg_dump_rewind(&it);
	arm.version = 1;
	arm.kind = 1;
	arm.floor = arm.seq = arm.end = cpu_to_le64(it.next_seq);
	line = arm;
	line.kind = 2;
	ret = put_frame(&arm);
	if (ret)
		return ret;
	ret = register_reboot_notifier(&request_nb);
	if (ret)
		return ret;
	prep = register_sys_off_handler(SYS_OFF_MODE_RESTART_PREPARE,
					SYS_OFF_PRIO_DEFAULT, prepare, NULL);
	if (IS_ERR(prep)) {
		ret = PTR_ERR(prep);
		goto unregister;
	}
	ret = kmsg_dump_register(&observer);
	if (ret)
		goto unprep;
	h2_late_commit = commit;
	h2_defer_ufs_shutdown = true;
	return 0;
unprep:
	unregister_sys_off_handler(prep);
unregister:
	unregister_reboot_notifier(&request_nb);
	return ret;
}
module_init(late_init);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("H2 C1 experimental late restart log block witness");
