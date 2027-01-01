// SPDX-License-Identifier: GPL-2.0-only
/* B5: one read-only peer, fixed unit names, finite snapshots. QEMU guest only. */
#define _GNU_SOURCE
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>
#include <sd-bus.h>

#define DEST "org.freedesktop.systemd1"
#define UNIT DEST ".Unit"
#define PEER "unix:path=/run/systemd/private"
#define FIXTURE "b5-control.service"
#define OBSERVER "b5-observe.service"
#define RUNTIME "/run/systemd/system/"
#define REQUIRE(ok) do { if (!(ok)) { printf("B5 reject %s\n", #ok); exit(1); } } while (0)
#define CALL(expr) do { int rc = (expr); if (rc < 0) { \
	printf("B5 error %s: %s\n", #expr, strerror(-rc)); exit(1); } } while (0)

static uint64_t mono(void)
{
	struct timespec ts;
	REQUIRE(clock_gettime(CLOCK_MONOTONIC, &ts) == 0);
	return (uint64_t)ts.tv_sec * 1000000 + ts.tv_nsec / 1000;
}

static char *lookup(sd_bus *bus, const char *name, const char *dir)
{
	sd_bus_error err = SD_BUS_ERROR_NULL;
	sd_bus_message *reply = NULL;
	const char *path;
	char *copy, *fragment;
	int rc = sd_bus_call_method(bus, DEST, "/org/freedesktop/systemd1", DEST ".Manager",
				    "GetUnit", &err, &reply, "s", name);
	if (rc < 0) {
		printf("B5 GetUnit %s rc=%d %s: %s\n", name, rc,
		       err.name ?: "-", err.message ?: strerror(-rc));
		REQUIRE(!dir && sd_bus_error_has_name(&err, DEST ".NoSuchUnit"));
		sd_bus_error_free(&err);
		return NULL;
	}
	REQUIRE(dir && sd_bus_message_read(reply, "o", &path) > 0);
	CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "FragmentPath", NULL, &fragment));
	printf("B5 GetUnit %s FragmentPath=%s\n", name, fragment);
	REQUIRE(!strncmp(fragment, dir, strlen(dir)) && !strcmp(fragment + strlen(dir), name));
	copy = strdup(path);
	REQUIRE(copy);
	free(fragment);
	sd_bus_message_unref(reply);
	return copy;
}

static void invocation(sd_bus *bus, const char *path, sd_id128_t *id)
{
	sd_bus_message *reply;
	const void *bytes;
	size_t n;
	CALL(sd_bus_get_property(bus, DEST, path, UNIT, "InvocationID", NULL, &reply, "ay"));
	REQUIRE(sd_bus_message_read_array(reply, 'y', &bytes, &n) > 0);
	/* An inactive unit can have an empty ay. Never accept it as an invocation. */
	if (n == 0)
		*id = SD_ID128_NULL;
	else {
		REQUIRE(n == sizeof(*id));
		memcpy(id, bytes, n);
	}
	sd_bus_message_unref(reply);
}

#ifdef B7
#include "h2_early_file.h"
#endif
#ifdef B6
#include "h2_early_unit_udevd.h"
#endif

int main(void)
{
	sd_bus *bus = NULL;
	struct ucred cred;
	socklen_t len = sizeof(cred);

	setbuf(stdout, NULL);
	alarm(10);
#ifdef B7
	if (getenv("B7_ACTION"))
		return b7_control(getenv("B7_ACTION"));
#endif
	REQUIRE(geteuid() == 0 && getenv("INVOCATION_ID") && access("/run/b5-query", X_OK) == 0);
#ifdef B7
	b7_claim();
#endif
	CALL(sd_bus_new(&bus));
	CALL(sd_bus_set_address(bus, PEER));
	CALL(sd_bus_set_method_call_timeout(bus, 1000000));
	CALL(sd_bus_start(bus));
	REQUIRE(getsockopt(sd_bus_get_fd(bus), SOL_SOCKET, SO_PEERCRED, &cred, &len) == 0);
	printf("B5 address=" PEER " peer_pid=%d peer_uid=%u method_timeout_us=1000000\n", cred.pid, cred.uid);
	REQUIRE(cred.pid == 1 && cred.uid == 0);
	free(lookup(bus, OBSERVER, RUNTIME));
#ifdef B6
	observe_udevd(bus);
#else
	sd_id128_t initial = SD_ID128_NULL;
	uint64_t pre_end = 0, event = 0;
	lookup(bus, "systemd-udevd.service", NULL);
	char *path = lookup(bus, FIXTURE, RUNTIME);
	for (int i = 0; i < 3; i++) {
		sd_id128_t a, b;
		char *state, *sub;
		uint64_t begin = mono(), t;
		uint32_t restarts;
		invocation(bus, path, &a);
		CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "ActiveState", NULL, &state));
		CALL(sd_bus_get_property_string(bus, DEST, path, UNIT, "SubState", NULL, &sub));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, UNIT, "ActiveEnterTimestampMonotonic", NULL, 't', &t));
		CALL(sd_bus_get_property_trivial(bus, DEST, path, DEST ".Service", "NRestarts", NULL, 'u', &restarts));
		invocation(bus, path, &b);
		uint64_t end = mono();
		printf("B5 %s sample_us=[%" PRIu64 ",%" PRIu64 "] %s/%s ActiveEnterTimestampMonotonic=%" PRIu64
		       " InvocationID=" SD_ID128_FORMAT_STR " end_id=" SD_ID128_FORMAT_STR " NRestarts=%u\n",
		       FIXTURE, begin, end, state, sub, t, SD_ID128_FORMAT_VAL(a), SD_ID128_FORMAT_VAL(b), restarts);
		REQUIRE(!sd_id128_is_null(a) && sd_id128_equal(a, b) && !restarts);
		if (!i) {
			REQUIRE(!strcmp(state, "activating") && !strcmp(sub, "start") && !t);
			initial = a;
			pre_end = end;
			sleep(3);
		} else {
			REQUIRE(!strcmp(state, "active") && !strcmp(sub, "exited") && sd_id128_equal(initial, a));
			REQUIRE(pre_end < t && t < begin && (i == 1 || t == event));
			event = t;
			if (i == 1)
				usleep(250000);
		}
		free(state);
		free(sub);
	}
	free(path);
#endif
	sd_bus_unref(bus);
	return 0;
}
