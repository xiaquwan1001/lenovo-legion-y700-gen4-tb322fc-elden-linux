/* SPDX-License-Identifier: GPL-2.0-only */
/* B15: inspect open objects only. No mounting, writing or device access. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/fs.h>
#include <linux/magic.h>
#include <linux/openat2.h>
#include <linux/stat.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/statfs.h>
#include <sys/syscall.h>
#include <unistd.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "B15 failed line=%d errno=%d\n", __LINE__, errno); exit(1); } } while (0)

static struct statx describe(int fd, const char *kind, unsigned type)
{
	struct fsuuid2 id = {};
	struct statfs fs;
	struct statx s, unique;
	unsigned mask = STATX_MNT_ID | STATX_INO | STATX_TYPE;

	CHECK(statx(fd, "", AT_EMPTY_PATH, mask, &s) == 0 && (s.stx_mask & mask) == mask);
	CHECK((s.stx_mode & S_IFMT) == type);
	/* The two requests use the same output field, not the same ID space. */
	mask = STATX_MNT_ID_UNIQUE | STATX_INO;
	CHECK(statx(fd, "", AT_EMPTY_PATH, mask, &unique) == 0 &&
	      (unique.stx_mask & mask) == mask && unique.stx_ino == s.stx_ino);
	CHECK(fstatfs(fd, &fs) == 0 && fs.f_type == EXT4_SUPER_MAGIC && (fs.f_flags & MS_RDONLY));
	CHECK(ioctl(fd, FS_IOC_GETFSUUID, &id) == 0 && id.len == 16);
	printf("%s mid=%llu unique=%llu dev=%u:%u ino=%llu ro_ext4=", kind,
	       s.stx_mnt_id, unique.stx_mnt_id, s.stx_dev_major, s.stx_dev_minor, s.stx_ino);
	for (unsigned i = 0; i < id.len; ++i)
		printf("%02x", id.uuid[i]);
	putchar('\n');
	return unique;
}

static int witness(int root, unsigned extra)
{
	struct open_how how = {
		.flags = O_RDONLY | O_CLOEXEC | O_NONBLOCK,
		.resolve = RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS | extra,
	};
	return syscall(SYS_openat2, root, "var/lib/b14-example/round", &how, sizeof(how));
}

int main(int argc, char **argv)
{
	struct stat self, init;
	CHECK(argc == 2 && (!strcmp(argv[1], "/") || !strcmp(argv[1], "/newroot")));
	CHECK(getppid() == 1 && !stat("/proc/self/ns/mnt", &self) && !stat("/proc/1/ns/mnt", &init));
	CHECK(self.st_dev == init.st_dev && self.st_ino == init.st_ino);
	printf("pid1_mnt=%lu\n", (unsigned long)init.st_ino);
	int root = open(argv[1], O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
	CHECK(root >= 0);
	describe(root, "root", S_IFDIR);
	int file = witness(root, 0);
	CHECK(file >= 0);
	struct statx object = describe(file, "file", S_IFREG);
	unsigned char buf[17];
	CHECK(read(file, buf, sizeof(buf)) == 16 && read(file, buf, 1) == 0);
	printf("challenge=");
	for (unsigned i = 0; i < 16; ++i)
		printf("%02x", buf[i]);
	putchar('\n');
	int strict = witness(root, RESOLVE_NO_XDEV);
	if (strict < 0) {
		CHECK(errno == EXDEV);
		puts("no_xdev=EXDEV");
	} else {
		struct statx s;
		unsigned mask = STATX_INO | STATX_MNT_ID_UNIQUE;
		CHECK(statx(strict, "", AT_EMPTY_PATH, mask, &s) == 0 && (s.stx_mask & mask) == mask &&
		      s.stx_mnt_id == object.stx_mnt_id && s.stx_ino == object.stx_ino);
		CHECK(close(strict) == 0);
		puts("no_xdev=same");
	}
	CHECK(close(file) == 0 && close(root) == 0 && fflush(stdout) == 0);
	return 0;
}
