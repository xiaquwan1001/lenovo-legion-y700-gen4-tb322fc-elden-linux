/* SPDX-License-Identifier: GPL-2.0-only */
/* B16: read the partition node corresponding to a mounted QEMU test root. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <linux/fs.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "B16 failed line=%d\n", __LINE__); exit(1); } } while (0)

int main(int argc, char **argv)
{
	struct stat root, node;
	unsigned char buf[4096];
	unsigned long long seq, end, bytes;
	int ro, logical;

	CHECK(getppid() == 1 && argc == 3 &&
	      (!strcmp(argv[1], "/newroot") || !strcmp(argv[1], "/")) &&
	      (!strcmp(argv[2], "/dev/sda17") || !strcmp(argv[2], "/dev/sdb17")));
	CHECK(!stat(argv[1], &root) && S_ISDIR(root.st_mode));
	int fd = open(argv[2], O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
	CHECK(fd >= 0 && !fstat(fd, &node) && S_ISBLK(node.st_mode) && node.st_rdev == root.st_dev);
	CHECK(!ioctl(fd, BLKROGET, &ro) && ro == 1);
	CHECK(!ioctl(fd, BLKSSZGET, &logical) && logical == sizeof(buf));
	CHECK(!ioctl(fd, BLKGETSIZE64, &bytes) && bytes == 32ULL << 20);
	CHECK(!ioctl(fd, BLKGETDISKSEQ, &seq) && seq);
	CHECK(pread(fd, buf, sizeof(buf), 0) == sizeof(buf));
	CHECK(!ioctl(fd, BLKGETDISKSEQ, &end) && end == seq && !close(fd));
	const unsigned char *sb = buf + 1024;
	CHECK(sb[0x38] == 0x53 && sb[0x39] == 0xef && !memcmp(sb + 0x78, "linux", 6));
	printf("node %s %u:%u %llu %d %llu ro linux ", argv[2], major(node.st_rdev),
	       minor(node.st_rdev), seq, logical, bytes);
	for (int i = 0; i < 16; ++i)
		printf("%02x", sb[0x68 + i]);
	putchar('\n');
	CHECK(!fflush(stdout));
	return 0;
}
