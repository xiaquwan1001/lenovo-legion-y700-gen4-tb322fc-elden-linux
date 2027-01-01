/* SPDX-License-Identifier: GPL-2.0-only */
/* B7: one disposable virtio ext4 volume. Guest only; never a device writer. */
#include <errno.h>
#include <fcntl.h>
#include <linux/fs.h>
#include <linux/magic.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/statfs.h>
#include <sys/utsname.h>

/* Public one-shot ABIs of the two pinned B6 runtime libraries. */
extern unsigned char *SHA256(const unsigned char *, size_t, unsigned char *);
extern unsigned long crc32(unsigned long, const unsigned char *, unsigned int);

#define MNT "/run/b7-mnt"
#define SLOTS 3
struct plan {
	sd_id128_t challenge, fs;
	unsigned char image[32], cmd[32];
};

/* Little-endian arm64. All non-applicable fields and unused slots are zero. */
struct record {
	char magic[4];
	uint16_t size, seq;
	struct plan plan;
	sd_id128_t boot;
	unsigned char previous[32];
	sd_id128_t invocation;
	uint64_t exec, pre, pre_end, event, post[2], end[2];
	uint32_t pid;
	unsigned char reserved[16];
	uint32_t crc;
};
_Static_assert(sizeof(struct record) == 256, "B7 format");
static struct record seed, claim, b7;
static int output;
#ifdef B10
static char cut;
#endif

static uint32_t checksum(const struct record *r)
{
	return crc32(0, (const unsigned char *)r, sizeof(*r) - sizeof(r->crc));
}

static void previous(struct record *r, const struct record *prev)
{
	REQUIRE(SHA256((const unsigned char *)prev, sizeof(*prev), r->previous));
}

static void store(int fd, struct record *r)
{
	r->crc = checksum(r);
	REQUIRE(pwrite(fd, r, sizeof(*r), r->seq * sizeof(*r)) == sizeof(*r));
}

static ssize_t read_once(const char *path, void *buf, size_t len)
{
	int fd = open(path, O_RDONLY | O_NOFOLLOW);
	REQUIRE(fd >= 0);
	ssize_t n = read(fd, buf, len);
	char extra;
	REQUIRE(n > 0 && read(fd, &extra, 1) == 0 && close(fd) == 0);
	return n;
}

static int volume(int create, int ro)
{
	struct stat block, st;
	struct statfs fs;
	struct fsuuid2 id;
	struct utsname uts;
	unsigned char cmd[512], digest[32], dt[64];
	struct plan *p = &seed.plan;
	memcpy(seed.magic, "B7v1", 4);
	seed.size = sizeof(seed);
	REQUIRE(read_once("/etc/b7.plan", p, sizeof(*p)) == sizeof(*p));
	REQUIRE(!sd_id128_is_null(p->challenge) && !sd_id128_is_null(p->fs));
	REQUIRE(read_once("/proc/device-tree/compatible", dt, sizeof(dt)) == sizeof("linux,dummy-virt") &&
		!memcmp(dt, "linux,dummy-virt", sizeof("linux,dummy-virt")));
	REQUIRE(uname(&uts) == 0 && !strcmp(uts.release, B7_UTS));
	ssize_t n = read_once("/proc/cmdline", cmd, sizeof(cmd));
	REQUIRE(SHA256(cmd, n, digest) && !memcmp(p->cmd, digest, sizeof(digest)));
	REQUIRE(stat("/dev/vda", &block) == 0 && S_ISBLK(block.st_mode));
	REQUIRE(mkdir(MNT, 0700) == 0);
	const char *options = ro ? "noload" : NULL;
#ifdef B10
	int dev = open("/dev/vda", O_RDONLY), locked;
	char cache[32] = {};
	REQUIRE(dev >= 0 && !ioctl(dev, BLKROGET, &locked) && !close(dev));
	read_once("/sys/block/vda/queue/write_cache", cache, sizeof(cache) - 1);
	if (ro && !strcmp(getenv("B7_ACTION"), "recover"))
		options = NULL;
	/* Positive replay control only. Never change the preparer or readers. */
	if (cut == 'j')
		options = "data=journal";
	printf("B10 BLKROGET=%d mount=%s cache=%s", locked,
	       !ro ? "rw" : options ? "ro,noload" : "ro", cache);
	if (!ro || options)
		REQUIRE(locked == ro);
#endif
	int rc = mount("/dev/vda", MNT, "ext4", MS_NODEV | MS_NOSUID | MS_NOEXEC | (ro ? MS_RDONLY : 0),
		       options);
#ifdef B10
	if (rc && errno == EROFS && locked && ro && !options) {
		puts("B10 mount refused EROFS");
		exit(1);
	}
#endif
	REQUIRE(rc == 0);
	int root = open(MNT, O_DIRECTORY | O_NOFOLLOW | O_RDONLY);
	REQUIRE(root >= 0 && fstatfs(root, &fs) == 0 && fs.f_type == EXT4_SUPER_MAGIC &&
		!!(fs.f_flags & MS_RDONLY) == ro);
	REQUIRE(ioctl(root, FS_IOC_GETFSUUID, &id) == 0 && id.len == 16);
	if (memcmp(id.uuid, p->fs.bytes, 16)) {
		printf("B7 refuse fs expected=%s\n", SD_ID128_TO_STRING(p->fs));
		exit(1);
	}
	umask(0077);
	if (create)
		REQUIRE(mkdirat(root, "b7", 0700) == 0);
	int dir = openat(root, "b7", O_DIRECTORY | O_NOFOLLOW | O_RDONLY);
	REQUIRE(dir >= 0 && fstat(dir, &st) == 0 && !st.st_uid && !st.st_gid &&
		(st.st_mode & 07777) == 0700 && st.st_dev == block.st_rdev);
	int fd = openat(dir, "round", O_NOFOLLOW | O_NONBLOCK | (ro ? O_RDONLY : O_RDWR) |
			(create ? O_CREAT | O_EXCL : 0), 0600);
	REQUIRE(fd >= 0 && flock(fd, LOCK_EX | LOCK_NB) == 0);
	if (create) {
		REQUIRE(fallocate(fd, 0, 0, SLOTS * sizeof(seed)) == 0);
		CALL(sd_id128_get_boot(&seed.boot));
		store(fd, &seed);
		REQUIRE(fsync(fd) == 0 && fsync(dir) == 0 && fsync(root) == 0);
	}
	REQUIRE(fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_nlink == 1 &&
		!st.st_uid && !st.st_gid && (st.st_mode & 07777) == 0600 && st.st_dev == block.st_rdev);
	if (st.st_size != SLOTS * sizeof(seed)) {
		printf("B7 refuse size=%jd\n", (intmax_t)st.st_size);
		exit(1);
	}
	REQUIRE(st.st_blocks * 512 >= st.st_size);
	REQUIRE(close(dir) == 0 && close(root) == 0);
	return fd;
}

static void detach(int fd)
{
	REQUIRE(close(fd) == 0 && umount(MNT) == 0);
}

static int b7_control(const char *action)
{
	int readback = !strcmp(action, "read");
#ifdef B10
	readback |= !strcmp(action, "recover");
#endif
	REQUIRE(getppid() == 1 && (readback || !strcmp(action, "prepare")));
	int fd = volume(!readback, readback);
	if (readback) {
		unsigned char buf[sizeof(seed)];
		for (int i = 0; i < SLOTS; i++) {
			REQUIRE(read(fd, buf, sizeof(buf)) == sizeof(buf));
			printf("B7 slot%d=", i);
			for (size_t j = 0; j < sizeof(buf); j++)
				printf("%02x", buf[j]);
			putchar('\n');
		}
	}
	detach(fd);
	printf("B7 %s fs=%s mode=%s detached\n", action, SD_ID128_TO_STRING(seed.plan.fs), readback ? "ro" : "rw");
	return 0;
}

static void b7_claim(void)
{
	struct record data[SLOTS];
#ifdef B10
	/* Bind B8 to a separate channel before any file write, even if the
	 * claim is later missing from both views. This is not attestation. */
	sd_id128_t boot;
	CALL(sd_id128_get_boot(&boot));
	int tty = open("/dev/ttyAMA0", O_WRONLY | O_NOCTTY);
	REQUIRE(tty >= 0 && dprintf(tty, "B10 writer_boot=%s\n", SD_ID128_TO_STRING(boot)) > 0);
	REQUIRE(!close(tty));
	/* A cut writer cannot reach the B6 shell's post-observation check. */
	REQUIRE(system("/bin/busybox sha256sum -c /run/b6-hashes") == 0);
	REQUIRE(read_once("/etc/b10.cut", &cut, 1) == 1 && (cut == 's' || cut == 'w' || cut == 'j'));
#endif
	output = volume(0, 0);
	REQUIRE(read(output, data, sizeof(data)) == sizeof(data));
	REQUIRE(read_once("/etc/b7.setup", &seed.boot, sizeof(seed.boot)) == sizeof(seed.boot));
	seed.crc = checksum(&seed);
	REQUIRE(!sd_id128_is_null(seed.boot) && !memcmp(data, &seed, sizeof(seed)));
	if (memcmp(data + 1, (struct record[2]){}, 2 * sizeof(seed))) {
		detach(output);
		puts("B7 refuse occupied detached");
		exit(1);
	}
	claim = seed;
	CALL(sd_id128_get_boot(&claim.boot));
	REQUIRE(!sd_id128_is_null(claim.boot) && !sd_id128_equal(claim.boot, seed.boot));
	claim.seq = 1;
	previous(&claim, &seed);
	store(output, &claim);
	b7 = claim;
	b7.seq = 2;
	previous(&b7, &claim);
	printf("B7 claim boot=%s fs=%s\n", SD_ID128_TO_STRING(claim.boot), SD_ID128_TO_STRING(seed.plan.fs));
}

static void b7_finish(sd_id128_t id, uint32_t pid, uint64_t start, uint64_t pre_end, uint64_t event)
{
	if (!pre_end) {
		detach(output);
		puts("B7 claim-only detached");
		return;
	}
	b7.invocation = id;
	b7.pid = pid;
	b7.exec = start;
	b7.pre_end = pre_end;
	b7.event = event;
	uint64_t begin = mono();
	store(output, &b7);
	uint64_t written = mono();
#ifdef B10
	/* No close or unmount. Host kills this QEMU on the completed receipt.
	 * The alarm still bounds the wait. The directory sync in the positive
	 * control forces a transaction, NOT a file fdatasync acknowledgment. */
	if (cut == 'j') {
		int dir = open(MNT "/b7", O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
		REQUIRE(dir >= 0 && fsync(dir) == 0);
		printf("B10 cut=j post_us=%" PRIu64 " written_us=%" PRIu64 " dir_fsync_ok_us=%" PRIu64 " open\n",
		       begin, written, mono());
	} else if (cut == 'w') {
		printf("B10 cut=w post_us=%" PRIu64 " written_us=%" PRIu64 " fdatasync=skipped open\n",
		       begin, written);
	} else {
		REQUIRE(fdatasync(output) == 0);
		printf("B10 cut=s post_us=%" PRIu64 " written_us=%" PRIu64 " fdatasync_ok_us=%" PRIu64 " open\n",
		       begin, written, mono());
	}
	for (;;)
		pause();
#else
	REQUIRE(fdatasync(output) == 0);
	uint64_t synced = mono();
	detach(output);
	printf("B7 post_us=%" PRIu64 " written_us=%" PRIu64 " fdatasync_ok_us=%" PRIu64 " detached\n",
	       begin, written, synced);
#endif
}
