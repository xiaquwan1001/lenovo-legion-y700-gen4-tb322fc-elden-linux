// SPDX-License-Identifier: GPL-2.0-only
/* QEMU-only writer. Register before or after the observer, not inside it. */
#include <linux/kmsg_dump.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/syscore_ops.h>

static bool duplicate;
module_param(duplicate, bool, 0);

static void head(void *unused)
{
	pr_notice("H2-head\n");
}

static const struct syscore_ops ops = { .shutdown = head };
static struct syscore core = { .ops = &ops };

static void tail(struct kmsg_dumper *d, struct kmsg_dump_detail *why)
{
	if (why->reason != KMSG_DUMP_SHUTDOWN)
		return;
	if (duplicate)
		pr_emerg("reboot: Restarting system\n");
	else
		pr_notice("H2-first\n");
	pr_notice("H2-second\n");
}

static struct kmsg_dumper writer = {
	.dump = tail,
	.max_reason = KMSG_DUMP_SHUTDOWN,
};

static int __init writer_init(void)
{
	int ret;

	if (!of_machine_is_compatible("linux,dummy-virt"))
		return -ENODEV;
	ret = kmsg_dump_register(&writer);
	if (!ret)
		register_syscore(&core);
	return ret;
}
module_init(writer_init);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("QEMU-only H2 printk ordering control");
