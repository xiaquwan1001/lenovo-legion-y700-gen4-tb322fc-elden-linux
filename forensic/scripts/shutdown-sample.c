// SPDX-License-Identifier: GPL-2.0-only
// Read-only process observer for a transient DefaultDependencies=no service.
// No D-Bus, signals, tty opens, tracefs or log output via the console. Run as
// root. Never log syscall arguments, addresses, command lines or arbitrary paths.
#define _GNU_SOURCE
#include <dirent.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#ifndef SAMPLE_ROOT
#define SAMPLE_ROOT ""
#endif
#define PROCS SAMPLE_ROOT "/sys/fs/cgroup/system.slice/plymouth-reboot.service/cgroup.procs"

static long long now_us(void)
{
	struct timespec ts;
	if (clock_gettime(CLOCK_MONOTONIC, &ts))
		_exit(2);
	return ts.tv_sec * 1000000LL + ts.tv_nsec / 1000;
}

static int get_text(const char *path, char *buf, size_t size)
{
	int fd = open(path, O_RDONLY | O_CLOEXEC);
	if (fd < 0)
		return -1;
	ssize_t n = read(fd, buf, size - 1);
	close(fd);
	if (n < 0)
		return -1;
	buf[n] = '\0';
	if (n && buf[n - 1] == '\n')
		buf[--n] = '\0';
	return (int)n;
}

static int proc(int pid, const char *name, char *buf, size_t size)
{
	char path[256];
	snprintf(path, sizeof(path), SAMPLE_ROOT "/proc/%d/%s", pid, name);
	return get_text(path, buf, size);
}

// Resolve only the fd passed to selected I/O calls. The path is a label,
// not necessarily the final sink (e.g. /dev/console with TIOCCONS).
static const char *device(int pid, int fd)
{
	char path[256], link[100];
	snprintf(path, sizeof(path), SAMPLE_ROOT "/proc/%d/fd/%d", pid, fd);
	ssize_t n = readlink(path, link, sizeof(link) - 1);
	if (n <= 0)
		return "?";
	link[n] = '\0';
	if (!strncmp(link, "socket:[", 8))
		return "socket";
	if (!strncmp(link, "/dev/pts/", 9))
		return "pts";
	if (!strcmp(link, "/dev/ttyGS0"))
		return "ttyGS0";
	if (!strcmp(link, "/dev/console"))
		return "console";
	if (!strcmp(link, "/dev/tty0") || !strcmp(link, "/dev/tty1") ||
	    !strcmp(link, "/dev/tty7") || !strcmp(link, "/dev/ptmx"))
		return "local-tty";
	return "other";
}

// A terminal may be open but not the object of the current syscall.
static const char *serial_mode(int pid)
{
	char path[256], info[512];
	snprintf(path, sizeof(path), SAMPLE_ROOT "/proc/%d/fd", pid);
	DIR *dir = opendir(path);
	if (!dir)
		return "?";
	const char *result = "absent";
	struct dirent *ent;
	while ((ent = readdir(dir))) {
		if (ent->d_name[0] == '.')
			continue;
		int fd = atoi(ent->d_name);
		if (strcmp(device(pid, fd), "ttyGS0"))
			continue;
		char name[32];
		snprintf(name, sizeof(name), "fdinfo/%d", fd);
		result = "unknown";
		if (proc(pid, name, info, sizeof(info)) > 0) {
			char *p = strstr(info, "\nflags:");
			unsigned int flags;
			if (p && sscanf(p, "\nflags: %o", &flags) == 1)
				result = flags & O_NONBLOCK ? "nonblock" : "blocking";
		}
		break;
	}
	closedir(dir);
	return result;
}

static const char *syscall_name(int pid, const char **target)
{
	char buf[256];
	int nr;
	unsigned long fd;
	*target = "-";
	if (proc(pid, "syscall", buf, sizeof(buf)) <= 0)
		return "?";
	if (!strcmp(buf, "running"))
		return "running";
	if (sscanf(buf, "%d %lx", &nr, &fd) != 2)
		return "?";
	switch (nr) {
	case SYS_write:
	case SYS_writev:
	case SYS_read:
	case SYS_ioctl:
	case SYS_recvmsg:
		*target = device(pid, (int)fd);
		return nr == SYS_write ? "write" : nr == SYS_writev ? "writev" :
		       nr == SYS_read ? "read" : nr == SYS_ioctl ? "ioctl" : "recvmsg";
	case SYS_epoll_pwait: return "epoll_pwait";
	case SYS_ppoll: return "ppoll";
	case SYS_waitid: return "waitid";
	case SYS_futex: return "futex";
	default: return "other";
	}
}

static void sample(FILE *out, int pid)
{
	long long start = now_us();
	char stat[512], name[32], state, wchan[256], stack[4096], frames[1536] = "";
	int parent;
	if (proc(pid, "stat", stat, sizeof(stat)) <= 0 ||
	    sscanf(stat, "%*d (%31[^)]) %c %d", name, &state, &parent) != 3)
		return;
	if (pid == 1) {
		if (strcmp(name, "systemd") && strcmp(name, "systemd-shutdow"))
			return;
	} else if (strcmp(name, "plymouthd") && strcmp(name, "plymouth"))
		return;
	if (proc(pid, "wchan", wchan, sizeof(wchan)) <= 0)
		strcpy(wchan, "?");
	const char *target, *call = syscall_name(pid, &target);
	int n = proc(pid, "stack", stack, sizeof(stack));
	if (n > 0) {
		size_t used = 0;
		for (char *p = strtok(stack, "\n"); p; p = strtok(NULL, "\n")) {
			// Only symbolic frames; no kernel addresses or offsets.
			if (strncmp(p, "[<0>] ", 6))
				continue;
			p += 6;
			char *end = strchr(p, '+');
			if (!end || end == p || used + (size_t)(end - p) + 2 > sizeof(frames))
				break;
			if (used)
				frames[used++] = ',';
			memcpy(frames + used, p, end - p);
			used += end - p;
			frames[used] = '\0';
		}
	}
	const char *serial = pid == 1 ? "-" : serial_mode(pid);
	fprintf(out, "%lld %lld %d %d %s %c %s %s %s %s %s\n", start, now_us(),
		pid, parent, name, state, wchan, call, target, serial,
		*frames ? frames : n == 0 ? "-" : "?");
}

int main(int argc, char **argv)
{
	char boot[64], ids[512];
	if (argc != 3 || get_text(SAMPLE_ROOT "/proc/sys/kernel/random/boot_id", boot, sizeof(boot)) != 36 ||
	    strcmp(boot, argv[1]))
		return 2;
	int fd = open(argv[2], O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
	if (fd < 0)
		return 3;
	FILE *out = fdopen(fd, "w");
	if (!out)
		return 3;
	fprintf(out, "boot=%s clock=MONOTONIC_us format=1\n", boot);
	long long start = now_us(), flush = 0;
	for (;;) {
		sample(out, 1);
		if (get_text(PROCS, ids, sizeof(ids)) > 0) {
			// No broad /proc sweep. The service is not delegated.
			char *save, *p = strtok_r(ids, "\n", &save);
			for (int i = 0; p && i < 12; i++, p = strtok_r(NULL, "\n", &save)) {
				int pid = atoi(p);
				if (pid > 1)
					sample(out, pid);
			}
		}
		long long now = now_us();
		if (fflush(out) || ferror(out))
			return 4;
		if (now >= flush) {
			if (fdatasync(fd))
				return 4;
			flush = now + 250000;
		}
		if (now - start >= 150000000 || ftell(out) >= 8 * 1024 * 1024)
			break;
		usleep(now - start < 20000000 ? 4000 : 250000);
	}
	return fclose(out) != 0;
}
