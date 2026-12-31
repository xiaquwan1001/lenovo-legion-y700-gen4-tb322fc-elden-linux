// SPDX-License-Identifier: GPL-2.0-only
/* Built into the kernel's initramfs, separate from the external test image. */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

static void load(const char *path)
{
	int fd = open(path, O_RDONLY);

	if (fd < 0 || syscall(SYS_finit_module, fd, "", 0)) {
		perror(path);
		_exit(1);
	}
	close(fd);
	printf("test: loaded %s\n", path);
}

static long retained(void)
{
	struct stat st;

	if (stat("/sys/firmware/initrd", &st))
		return errno == ENOENT ? -1 : -2;
	return st.st_size;
}

int main(void)
{
	char data[16];
	int fd, marker;

	setbuf(stdout, NULL);
	if (mount("sysfs", "/sys", "sysfs", 0, NULL)) {
		perror("sysfs");
		return 1;
	}
	fd = open("/proof", O_RDONLY);
	if (fd < 0) {
		if (errno != ENOENT)
			return 1;
		marker = 0;
	} else {
		if (read(fd, data, sizeof(data)) != 8 || memcmp(data, "unpacked", 8))
			return 1;
		close(fd);
		marker = 1;
	}
	printf("test: marker=%d retained=%ld\n", marker, retained());
	if (!access("/ramoops.ko", F_OK)) {
		load("/reed_solomon.ko");
		puts("test: probing after unpack");
		load("/ramoops.ko");
	}
	printf("test: done retained=%ld\n", retained());
	reboot(RB_POWER_OFF);
	return 1;
}
