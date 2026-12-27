/*
 * wlr-ftl-close.c — foreign-toplevel controller for the phoc !838 multi-output
 * fixture (draft §5 P0-e, §3 S5/S6).
 *
 * Connects to a parent compositor that advertises
 * zwlr_foreign_toplevel_management_v1 (phoc does unconditionally, src/desktop.c),
 * lists its toplevels and sends `close` to the ones matching --app-id and/or
 * --title. In the nested-wayland topology the parent phoc turns that into
 * xdg_toplevel.close on the child phoc's wlroots backend output, which calls
 * wlr_output_destroy() (wlroots backend/wayland/output.c) — the only software
 * path that reaches phoc's output-destroy handlers (draft F7).
 *
 * Build: phosh/phoc/scripts/probes/build-probes.sh (host cross-compile).
 *
 * Usage:
 *   WAYLAND_DISPLAY=mo-parent wlr-ftl-close --list
 *   WAYLAND_DISPLAY=mo-parent wlr-ftl-close --app-id wlroots --title 'wlroots - WL-2'
 *
 * Exit codes: 0 matched toplevel(s) reported closed; 1 display or protocol
 * error; 2 usage error; 3 no toplevel matched; 4 timed out waiting for the
 * compositor's `closed` event.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <wayland-client.h>

#include "wlr-ftl-client-protocol.h"

#define MAX_TOPLEVELS 64

struct toplevel {
	struct zwlr_foreign_toplevel_handle_v1 *handle;
	char *title;
	char *app_id;
	bool closed;
	bool matched;
};

static struct wl_display *display;
static struct zwlr_foreign_toplevel_manager_v1 *manager;
static struct toplevel toplevels[MAX_TOPLEVELS];
static int ntoplevels;

static double
now_mono(void)
{
	struct timespec ts;

	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static void
tl_title(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle, const char *title)
{
	struct toplevel *tl = data;

	(void)handle;
	free(tl->title);
	tl->title = title ? strdup(title) : NULL;
}

static void
tl_app_id(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle, const char *app_id)
{
	struct toplevel *tl = data;

	(void)handle;
	free(tl->app_id);
	tl->app_id = app_id ? strdup(app_id) : NULL;
}

static void
tl_done(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle)
{
	(void)data;
	(void)handle;
}

static void
tl_closed(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle)
{
	struct toplevel *tl = data;

	(void)handle;
	tl->closed = true;
	printf("EVENT closed app_id=%s title=%s t=%.3f\n",
	       tl->app_id ? tl->app_id : "",
	       tl->title ? tl->title : "",
	       now_mono());
	fflush(stdout);
}

static void
tl_output_enter(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle,
		struct wl_output *output)
{
	(void)data;
	(void)handle;
	(void)output;
}

static void
tl_output_leave(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle,
		struct wl_output *output)
{
	(void)data;
	(void)handle;
	(void)output;
}

static void
tl_state(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle,
	  struct wl_array *state)
{
	(void)data;
	(void)handle;
	(void)state;
}

static void
tl_parent(void *data, struct zwlr_foreign_toplevel_handle_v1 *handle,
	  struct zwlr_foreign_toplevel_handle_v1 *parent)
{
	(void)data;
	(void)handle;
	(void)parent;
}

static const struct zwlr_foreign_toplevel_handle_v1_listener tl_listener = {
	.title = tl_title,
	.app_id = tl_app_id,
	.output_enter = tl_output_enter,
	.output_leave = tl_output_leave,
	.state = tl_state,
	.done = tl_done,
	.closed = tl_closed,
	.parent = tl_parent,
};

static void
mgr_toplevel(void *data, struct zwlr_foreign_toplevel_manager_v1 *mgr,
	     struct zwlr_foreign_toplevel_handle_v1 *handle)
{
	struct toplevel *tl;

	(void)data;
	(void)mgr;
	if (ntoplevels >= MAX_TOPLEVELS) {
		printf("WARN toplevels>%d ignored\n", MAX_TOPLEVELS);
		fflush(stdout);
		return;
	}
	tl = &toplevels[ntoplevels++];
	memset(tl, 0, sizeof(*tl));
	tl->handle = handle;
	zwlr_foreign_toplevel_handle_v1_add_listener(handle, &tl_listener, tl);
}

static void
mgr_finished(void *data, struct zwlr_foreign_toplevel_manager_v1 *mgr)
{
	(void)data;
	(void)mgr;
	manager = NULL;
}

static const struct zwlr_foreign_toplevel_manager_v1_listener mgr_listener = {
	.toplevel = mgr_toplevel,
	.finished = mgr_finished,
};

static void
reg_global(void *data, struct wl_registry *reg, uint32_t name,
	   const char *iface, uint32_t version)
{
	(void)data;
	if (strcmp(iface, zwlr_foreign_toplevel_manager_v1_interface.name) == 0 && !manager) {
		uint32_t bind_version = version < 3 ? version : 3;

		manager = wl_registry_bind(reg, name,
					   &zwlr_foreign_toplevel_manager_v1_interface,
					   bind_version);
	}
}

static void
reg_global_remove(void *data, struct wl_registry *reg, uint32_t name)
{
	(void)data;
	(void)reg;
	(void)name;
}

static const struct wl_registry_listener reg_listener = {
	.global = reg_global,
	.global_remove = reg_global_remove,
};

static void
usage(FILE *fp)
{
	fprintf(fp,
		"usage: wlr-ftl-close [--list] [--app-id ID] [--title TITLE]\n"
		"                    [--timeout SECONDS]\n"
		"  connects to $WAYLAND_DISPLAY (parent compositor), lists\n"
		"  zwlr_foreign_toplevel_management_v1 toplevels and sends `close` to\n"
		"  the ones whose app_id and/or title match exactly.\n"
		"exit: 0 closed, 1 proto/display error, 2 usage, 3 no match, 4 timeout\n");
}

int
main(int argc, char **argv)
{
	const char *want_app_id = NULL, *want_title = NULL;
	bool list_only = false;
	double timeout_s = 3.0;
	struct wl_registry *reg;
	char *have_display;
	int i, nmatch = 0, closed = 0;
	double deadline;
	bool all_closed;

	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--app-id") && i + 1 < argc) {
			want_app_id = argv[++i];
		} else if (!strcmp(argv[i], "--title") && i + 1 < argc) {
			want_title = argv[++i];
		} else if (!strcmp(argv[i], "--list")) {
			list_only = true;
		} else if (!strcmp(argv[i], "--timeout") && i + 1 < argc) {
			timeout_s = atof(argv[++i]);
		} else if (!strcmp(argv[i], "--help") || !strcmp(argv[i], "-h")) {
			usage(stdout);
			return 0;
		} else {
			fprintf(stderr, "wlr-ftl-close: bad argument: %s\n", argv[i]);
			usage(stderr);
			return 2;
		}
	}
	if (!list_only && !want_app_id && !want_title) {
		fprintf(stderr, "wlr-ftl-close: need --app-id and/or --title (or --list)\n");
		usage(stderr);
		return 2;
	}

	display = wl_display_connect(NULL);
	if (!display) {
		have_display = getenv("WAYLAND_DISPLAY");
		fprintf(stderr, "wlr-ftl-close: wl_display_connect failed (WAYLAND_DISPLAY=%s)\n",
			have_display ? have_display : "(unset)");
		return 1;
	}

	reg = wl_display_get_registry(display);
	wl_registry_add_listener(reg, &reg_listener, NULL);
	if (wl_display_roundtrip(display) < 0) {
		fprintf(stderr, "wlr-ftl-close: roundtrip failed\n");
		return 1;
	}
	if (!manager) {
		fprintf(stderr, "wlr-ftl-close: compositor has no zwlr_foreign_toplevel_management_v1\n");
		return 1;
	}

	zwlr_foreign_toplevel_manager_v1_add_listener(manager, &mgr_listener, NULL);
	/* roundtrip 1 delivers `toplevel`, roundtrip 2 the initial handle events */
	if (wl_display_roundtrip(display) < 0 || wl_display_roundtrip(display) < 0) {
		fprintf(stderr, "wlr-ftl-close: roundtrip failed\n");
		return 1;
	}

	for (i = 0; i < ntoplevels; i++) {
		struct toplevel *tl = &toplevels[i];

		printf("TOPLEVEL index=%d app_id=%s title=%s\n", i,
		       tl->app_id ? tl->app_id : "",
		       tl->title ? tl->title : "");
	}
	fflush(stdout);

	for (i = 0; i < ntoplevels; i++) {
		struct toplevel *tl = &toplevels[i];

		if (want_app_id && (!tl->app_id || strcmp(tl->app_id, want_app_id)))
			continue;
		if (want_title && (!tl->title || strcmp(tl->title, want_title)))
			continue;
		tl->matched = true;
		nmatch++;
	}
	printf("MATCH count=%d\n", nmatch);
	fflush(stdout);
	if (list_only)
		return 0;
	if (nmatch == 0)
		return 3;

	for (i = 0; i < ntoplevels; i++) {
		struct toplevel *tl = &toplevels[i];

		if (!tl->matched)
			continue;
		zwlr_foreign_toplevel_handle_v1_close(tl->handle);
		printf("REQUEST close index=%d app_id=%s title=%s t=%.3f\n", i,
		       tl->app_id ? tl->app_id : "",
		       tl->title ? tl->title : "",
		       now_mono());
	}
	fflush(stdout);
	wl_display_flush(display);

	deadline = now_mono() + timeout_s;
	for (;;) {
		all_closed = true;
		for (i = 0; i < ntoplevels; i++) {
			struct toplevel *tl = &toplevels[i];

			if (tl->matched && !tl->closed)
				all_closed = false;
		}
		if (all_closed)
			break;

		double left = deadline - now_mono();
		if (left <= 0)
			break;
		if (wl_display_dispatch_pending(display) < 0)
			break;
		if (wl_display_prepare_read(display) != 0) {
			wl_display_dispatch_pending(display);
			continue;
		}
		wl_display_flush(display);
		struct pollfd pfd = {
			.fd = wl_display_get_fd(display),
			.events = POLLIN,
		};
		int pr = poll(&pfd, 1, (int)(left * 1000) + 1);
		if (pr > 0) {
			if (wl_display_read_events(display) < 0) {
				fprintf(stderr, "wlr-ftl-close: display error: %s\n",
					strerror(errno));
				break;
			}
			wl_display_dispatch_pending(display);
		} else {
			wl_display_cancel_read(display);
			break;
		}
	}

	for (i = 0; i < ntoplevels; i++) {
		struct toplevel *tl = &toplevels[i];

		if (tl->matched && tl->closed)
			closed++;
	}
	printf("RESULT matched=%d closed=%d\n", nmatch, closed);
	fflush(stdout);
	return closed == nmatch ? 0 : 4;
}
