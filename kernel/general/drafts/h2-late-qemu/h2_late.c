// SPDX-License-Identifier: GPL-2.0-only
/* C1 QEMU virt only. Fixed ivshmem-plain device; no hotplug or unload. */
#include <linux/crc32.h>
#include <linux/kmsg_dump.h>
#include <linux/ktime.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/pci.h>
#include <linux/reboot.h>
#include <linux/sched.h>
#include <linux/uuid.h>

#define SLOT_SIZE 256
#define COMMIT 0x31433248 /* H2C1 */
#define MAX_RECORDS 16
#define BUDGET_NS 5000000ULL

/* Slots 0/1: ARM/LINE. Commit word immediately after each frame.
 * Host supplies a fresh nonzero challenge at offset 2*SLOT_SIZE.
 */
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
module_param_string(boot_id, boot_id, sizeof(boot_id), 0);
static void __iomem *bar;
static struct frame arm, line;
static char record[2048];
static u64 floor_seq;
static bool ordinary, prepared;

/* No reader acknowledgement, waiting for space, retries or guest filesystem. */
static bool publish(struct frame *f, unsigned int slot, u64 start)
{
	void __iomem *dst = bar + slot * SLOT_SIZE;

	if (readl(dst + sizeof(*f)))
		return false;
	f->crc = cpu_to_le32(crc32_le(~0U, (u8 *)f, offsetof(struct frame, crc)) ^ ~0U);
	memcpy_toio(dst, f, sizeof(*f));
	wmb(); /* Publish payload and CRC before the host-visible commit word. */
	if (slot && ktime_get_mono_fast_ns() - start >= BUDGET_NS)
		return false;
	writel(COMMIT, dst + sizeof(*f));
	return true;
}

/* Match the exact C1 syslog render for PID 1, uptime < 100000 seconds. */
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

/* Post device_shutdown, pre syscore_shutdown. Not called by kexec. */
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

	/* Only the same serialized PID 1 transition can consume this window. */
	if (why->reason != KMSG_DUMP_SHUTDOWN || system_state != SYSTEM_RESTART ||
	    current->pid != 1 || !prepared)
		return;
	prepared = false;
	start = ktime_get_mono_fast_ns();
	kmsg_dump_rewind(&it);
	end = it.next_seq;
	if (it.cur_seq > floor_seq || end <= floor_seq || end - floor_seq > MAX_RECORDS)
		return;
	it.cur_seq = floor_seq;
	for (seq = floor_seq; seq < end; seq++) {
		/* get_line can skip records, cross next_seq, or drop entire
		 * continuation lines. Require both size-only and full reads.
		 */
		size_it = it;
		if (ktime_get_mono_fast_ns() - start >= BUDGET_NS ||
		    !kmsg_dump_get_line(&size_it, true, NULL, 0, &need) ||
		    size_it.cur_seq != seq + 1 || !need || need >= sizeof(record) ||
		    !kmsg_dump_get_line(&it, true, record, sizeof(record), &n) ||
		    it.cur_seq != seq + 1 || n != need)
			return;
		/* Refuse an earlier match, duplicate, or a nonmatching tail. */
		if (match(record, n) != (seq + 1 == end))
			return;
	}
	elapsed = ktime_get_mono_fast_ns() - start;
	if (elapsed >= BUDGET_NS || n > sizeof(line.data))
		return;
	line.floor = cpu_to_le64(floor_seq);
	line.seq = cpu_to_le64(end - 1);
	line.end = cpu_to_le64(end);
	line.scan_ns = cpu_to_le64(elapsed);
	line.len = cpu_to_le16(n);
	memcpy(line.data, record, n);
	publish(&line, 1, start);
}
static struct kmsg_dumper observer = {
	.dump = capture,
	.max_reason = KMSG_DUMP_SHUTDOWN,
};

static int __init late_init(void)
{
	struct sys_off_handler *prep;
	struct kmsg_dump_iter it;
	struct pci_dev *dev;
	int ret;

	if (!of_device_is_compatible(of_root, "linux,dummy-virt") ||
	    uuid_parse(boot_id, &arm.boot) || uuid_is_null(&arm.boot))
		return -EINVAL;
	dev = pci_get_device(0x1af4, 0x1110, NULL);
	if (!dev)
		return -ENODEV;
	ret = -ENODEV;
	if (dev->driver || pci_resource_len(dev, 2) != SZ_1M ||
	    !(pci_resource_flags(dev, 2) & IORESOURCE_MEM))
		goto put;
	ret = pci_enable_device_mem(dev);
	if (ret)
		goto put;
	ret = pci_request_region(dev, 2, KBUILD_MODNAME);
	if (ret)
		goto disable;
	bar = pci_iomap(dev, 2, PAGE_SIZE);
	if (!bar) {
		ret = -ENOMEM;
		goto release;
	}
	memcpy_fromio(&arm.challenge, bar + 2 * SLOT_SIZE, sizeof(uuid_t));
	ret = -EINVAL;
	if (uuid_is_null(&arm.challenge))
		goto unmap;
	kmsg_dump_rewind(&it);
	arm.version = 1;
	arm.kind = 1;
	arm.floor = arm.seq = arm.end = cpu_to_le64(it.next_seq);
	line = arm;
	line.kind = 2;
	ret = register_reboot_notifier(&request_nb);
	if (ret)
		goto unmap;
	prep = register_sys_off_handler(SYS_OFF_MODE_RESTART_PREPARE,
					SYS_OFF_PRIO_DEFAULT, prepare, NULL);
	if (IS_ERR(prep)) {
		ret = PTR_ERR(prep);
		goto unregister;
	}
	ret = kmsg_dump_register(&observer);
	if (!ret) {
		if (publish(&arm, 0, 0))
			return 0;
		ret = -EBUSY;
		kmsg_dump_unregister(&observer);
	}
	unregister_sys_off_handler(prep);
unregister:
	unregister_reboot_notifier(&request_nb);
unmap:
	pci_iounmap(dev, bar);
release:
	pci_release_region(dev, 2);
disable:
	pci_disable_device(dev);
put:
	pci_dev_put(dev);
	return ret;
}
module_init(late_init);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("H2 C1 QEMU virt one-shot shutdown log witness");
