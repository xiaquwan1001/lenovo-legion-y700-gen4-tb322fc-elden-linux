// SPDX-License-Identifier: GPL-2.0-only
/* Guest only. No LoadUnit, StartUnit, subscriptions or fallback bus. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include <sd-bus.h>

#define DEST "org.freedesktop.systemd1"
#define CHECK(expr) do { if (!(expr)) { puts("B13 reject " #expr); exit(1); } } while (0)

static void inspect(sd_bus *bus, const char *unit)
{
	sd_bus_error err = SD_BUS_ERROR_NULL;
	sd_bus_message *reply = NULL;
	const char *path;
	char *fragment, *state;
	int rc = sd_bus_call_method(bus, DEST, "/org/freedesktop/systemd1", DEST ".Manager",
				    "GetUnit", &err, &reply, "s", unit);
	if (rc < 0) {
		printf("B13 GetUnit %s rc=%d %s: %s\n", unit, rc, err.name ?: "-", err.message ?: "-");
		CHECK(!strcmp(unit, "b13-observe.service") && sd_bus_error_has_name(&err, DEST ".NoSuchUnit"));
		sd_bus_error_free(&err);
		return;
	}
	CHECK(sd_bus_message_read(reply, "o", &path) > 0);
	CHECK(sd_bus_get_property_string(bus, DEST, path, DEST ".Unit", "FragmentPath", NULL, &fragment) >= 0);
	CHECK(sd_bus_get_property_string(bus, DEST, path, DEST ".Unit", "LoadState", NULL, &state) >= 0);
	printf("B13 GetUnit %s FragmentPath=%s LoadState=%s\n", unit, fragment, state);
	free(fragment);
	free(state);
	sd_bus_message_unref(reply);
}

int main(void)
{
	sd_bus *bus = NULL;
	struct ucred peer;
	socklen_t n = sizeof(peer);

	setbuf(stdout, NULL);
	alarm(10);
	CHECK(geteuid() == 0 && getenv("INVOCATION_ID"));
	CHECK(sd_bus_new(&bus) >= 0);
	CHECK(sd_bus_set_address(bus, "unix:path=/run/systemd/private") >= 0);
	CHECK(sd_bus_set_method_call_timeout(bus, 1000000) >= 0);
	CHECK(sd_bus_start(bus) >= 0);
	CHECK(getsockopt(sd_bus_get_fd(bus), SOL_SOCKET, SO_PEERCRED, &peer, &n) == 0);
	printf("B13 private peer_pid=%d peer_uid=%u\n", peer.pid, peer.uid);
	CHECK(peer.pid == 1 && peer.uid == 0);
	inspect(bus, "b13-audit.service");
	inspect(bus, "b13.target");
	inspect(bus, "systemd-udevd.service");
	inspect(bus, "b13-observe.service");
	sd_bus_unref(bus);
	return 0;
}
