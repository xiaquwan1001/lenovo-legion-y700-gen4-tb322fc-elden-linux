// SPDX-License-Identifier: GPL-2.0-only
/* Minimal command controls. Only run as PID 1 in the disposable QEMU initramfs. */
#include <fcntl.h>
#include <linux/reboot.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

static int equals(const char *path, const char *s)
{
	char buf[64];
	int fd = open(path, O_RDONLY);
	ssize_t n = read(fd, buf, sizeof(buf));

	close(fd);
	return n == (ssize_t)strlen(s) + 1 && !memcmp(buf, s, n);
}

int main(int argc, char **argv)
{
	static const char fake[] = "<0>reboot: Restarting system\n";
	unsigned int cmd = LINUX_REBOOT_CMD_RESTART;
	int fd;

	if (argc != 2 || getpid() != 1 ||
	    !equals("/proc/device-tree/compatible", "linux,dummy-virt") ||
	    access("/sys/module/h2_blk_late", F_OK))
		return 1;
	if (!strcmp(argv[1], "command"))
		cmd = LINUX_REBOOT_CMD_RESTART2;
	else if (!strcmp(argv[1], "poweroff"))
		cmd = LINUX_REBOOT_CMD_POWER_OFF;
	else if (strcmp(argv[1], "restart"))
		return 2;
	/* Same T1 and same body. The kernel should render this as <8>, not <0>. */
	fd = open("/dev/kmsg", O_WRONLY);
	if (write(fd, fake, sizeof(fake) - 1) != sizeof(fake) - 1)
		return 3;
	close(fd);
	return syscall(SYS_reboot, LINUX_REBOOT_MAGIC1, LINUX_REBOOT_MAGIC2,
		       cmd, "h2-test");
}
