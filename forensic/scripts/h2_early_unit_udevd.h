/* SPDX-License-Identifier: GPL-2.0-only */
/* Optional B6 arm of the B5 guest observer. No load/start/subscribe operations. */
#include <sys/stat.h>

#define VENDOR "/usr/lib/systemd/system/"
#define DAEMON "systemd-udevd.service"
#define SERVICE DEST ".Service"

static void check_socket(sd_bus *bus, const char *name)
{
	char *path = lookup(bus, name, VENDOR), *state, *sub;
	CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "ActiveState", NULL, &state));
	CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "SubState", NULL, &sub));
	printf("B6 %s %s/%s\n", name, state, sub);
	REQUIRE(!strcmp(state, "active") && (!strcmp(sub, "running") || !strcmp(sub, "listening")));
	free(sub);
	free(state);
	free(path);
}

static void check_process(uint32_t pid)
{
	char path[64], exe[256];
	struct stat live, pkg;
	REQUIRE(pid > 1);
	snprintf(path, sizeof(path), "/proc/%u/exe", pid);
	ssize_t n = readlink(path, exe, sizeof(exe) - 1);
	REQUIRE(n > 0);
	exe[n] = 0;
	REQUIRE(!strcmp(exe, "/usr/bin/udevadm"));
	REQUIRE(stat(path, &live) == 0 && stat("/usr/lib/systemd/systemd-udevd", &pkg) == 0);
	REQUIRE(live.st_dev == pkg.st_dev && live.st_ino == pkg.st_ino);
	printf("B6 %s=%s package_dev:inode=%ju:%ju match=yes\n", path, exe,
	       (uintmax_t)pkg.st_dev, (uintmax_t)pkg.st_ino);
}

static void observe_udevd(sd_bus *bus)
{
#ifdef B6_LATE
	/* Delay this observer only, within the same alarm. No unit ordering change. */
	puts("B6 observer_delay_s=7");
	sleep(7);
#endif
	char *path = lookup(bus, DAEMON, VENDOR), *type, **drop_ins;
	sd_id128_t initial = SD_ID128_NULL;
	uint64_t pre_end = 0, event = 0, start = 0, crossed = 0;
	uint32_t main_pid = 0;
	int verified = 0;

	CALL(sd_bus_get_property_string(bus, DEST, path, SERVICE, "Type", NULL, &type));
	printf("B6 " DAEMON " Type=%s\n", type);
	REQUIRE(!strcmp(type, "notify-reload"));
	free(type);
	CALL(sd_bus_get_property_strv(bus, DEST, path, UNIT, "DropInPaths", NULL, &drop_ins));
	REQUIRE(drop_ins && drop_ins[0] && !drop_ins[1]);
	printf("B6 " DAEMON " DropInPaths=%s\n", drop_ins[0]);
	REQUIRE(!strcmp(drop_ins[0], VENDOR DAEMON ".d/syscall-architecture.conf"));
	free(drop_ins[0]);
	free(drop_ins);
	for (int i = 0; i < 32 && !verified; i++) {
		sd_id128_t a, b;
		char *state, *sub;
		uint64_t begin = mono(), t, exec;
		uint32_t restarts, pid;
		invocation(bus, path, &a);
		CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "ActiveState", NULL, &state));
		CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "SubState", NULL, &sub));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, UNIT, "ActiveEnterTimestampMonotonic", NULL, 't', &t));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, SERVICE, "NRestarts", NULL, 'u', &restarts));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, SERVICE, "MainPID", NULL, 'u', &pid));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, SERVICE, "ExecMainStartTimestampMonotonic", NULL, 't', &exec));
		invocation(bus, path, &b);
		uint64_t end = mono();
		printf("B6 " DAEMON " sample_us=[%" PRIu64 ",%" PRIu64 "] %s/%s ActiveEnterTimestampMonotonic=%" PRIu64
		       " InvocationID=" SD_ID128_FORMAT_STR " end_id=" SD_ID128_FORMAT_STR
		       " NRestarts=%u MainPID=%u ExecMainStartTimestampMonotonic=%" PRIu64 "\n",
		       begin, end, state, sub, t, SD_ID128_FORMAT_VAL(a), SD_ID128_FORMAT_VAL(b), restarts, pid, exec);
		REQUIRE(!restarts);
		if (sd_id128_is_null(initial) && sd_id128_is_null(a) && !sd_id128_is_null(b) && !t) {
			/* First assignment, not two invocations. Discard the torn snapshot;
			 * all further samples must bracket the newly assigned nonzero ID. */
			puts("B6 discard first-id-assignment");
			initial = b;
			free(state);
			free(sub);
			usleep(250000);
			continue;
		}
		REQUIRE(sd_id128_equal(a, b));
		if (sd_id128_is_null(initial))
			initial = a;
		REQUIRE(sd_id128_equal(a, initial));
		if (t && t >= begin) {
			/* A sequence of Gets straddled activation. Not a pre- or post-sample. */
			REQUIRE(!sd_id128_is_null(a) && !event && !crossed && t <= end);
			crossed = t;
			puts("B6 discard event-in-sample");
		} else if (!strcmp(state, "inactive")) {
			REQUIRE(!t && !event && !crossed && !pid && sd_id128_is_null(a));
		} else if (!strcmp(state, "activating")) {
			REQUIRE(!sd_id128_is_null(a) && !event && !crossed && !t);
			pre_end = end;
#ifdef B7
			REQUIRE(!strcmp(sub, "start"));
			b7.pre = begin;
#endif
		} else {
			REQUIRE(!strcmp(state, "active") && !strcmp(sub, "running") && !sd_id128_is_null(a));
			REQUIRE(exec && exec <= t && pre_end < t && t < begin);
			REQUIRE(!crossed || crossed == t);
			check_process(pid);
#ifdef B7
			b7.post[!!event] = begin;
			b7.end[!!event] = end;
#endif
			if (event) {
				REQUIRE(event == t && main_pid == pid && start == exec);
				verified = 1;
			}
			event = t;
			main_pid = pid;
			start = exec;
		}
		free(state);
		free(sub);
		if (!verified)
			usleep(250000);
	}
	REQUIRE(verified);
	check_socket(bus, "systemd-udevd-kernel.socket");
	check_socket(bus, "systemd-udevd-varlink.socket");
	struct stat sock;
	REQUIRE(stat("/run/udev/io.systemd.Udev", &sock) == 0 && S_ISSOCK(sock.st_mode));
	puts("B6 /run/udev/io.systemd.Udev=socket");
	lookup(bus, FIXTURE, NULL);
	printf("B6 evidence=%s event_us=%" PRIu64 " pre_end_us=%" PRIu64 "\n",
	       pre_end ? "same-invocation-bracket" : "readback-only", event, pre_end);
#ifdef B7
	b7_finish(initial, main_pid, start, pre_end, event);
#endif
	free(path);
}
