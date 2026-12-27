/*
 * phoc-layer-stall.c — layer-shell test client for the phoc !838 multi-output
 * fixture (draft §3 S2/S3/S3b/S5/S7, §5 P0-g).
 *
 * Creates one zwlr_layer_surface_v1 on a named output, paints a solid colour
 * and controls when (if ever) it acknowledges the compositor's configure:
 *
 *   --ack-delay 0        acknowledge immediately (normal client)
 *   --ack-delay MS       acknowledge MS milliseconds later (late ack, S3b)
 *   --ack-delay never    never acknowledge (stalled transaction, S3)
 *
 * The solid colour makes the output non-black (a bare nested phoc renders
 * nothing: it has no background layer surface), so screenshot assertions have
 * a signal. Prints one line per protocol event with a CLOCK_MONOTONIC stamp so
 * the host side can reconstruct the timeline from the client log.
 *
 * Build: phosh/phoc/scripts/probes/build-probes.sh (host cross-compile).
 *
 * Usage:
 *   WAYLAND_DISPLAY=mo-1 phoc-layer-stall --output HEADLESS-1 \
 *       --ack-delay never --color 3366cc --namespace s3-a --hold 30
 *
 * Exit codes: 0 closed by compositor / --hold elapsed; 1 display error;
 * 2 usage error; 3 requested output not found.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#include <wayland-client.h>

#include "wlr-layer-shell-client-protocol.h"

#define MAX_OUTPUTS 16
#define MAX_ACKS 64

struct output {
	struct wl_output *wl_output;
	uint32_t global_name;
	char *name;
};

struct ack {
	uint32_t serial;
	uint32_t width, height;
	double due;
};

static struct wl_display *display;
static struct wl_compositor *compositor;
static struct wl_shm *shm;
static struct zwlr_layer_shell_v1 *layer_shell;
static struct output outputs[MAX_OUTPUTS];
static int noutputs;

static struct wl_surface *surface;
static struct zwlr_layer_surface_v1 *layer_surface;
static struct wl_buffer *buffer;
static uint32_t buffer_w, buffer_h;

static const char *cfg_output_name;
static int cfg_delay_ms;
static bool cfg_never;
static bool cfg_have_color;
static uint32_t cfg_color = 0x3366cc;
static uint32_t cfg_width = 200, cfg_height = 200;
static int cfg_exclusive;
static uint32_t cfg_layer = ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY;
static const char *cfg_namespace = "phoc-layer-stall";
static double cfg_hold_s;

static bool closed_flag;
static bool first_configure_done;
static struct ack acks[MAX_ACKS];
static int nacks;

static double
now_mono(void)
{
	struct timespec ts;

	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static struct wl_buffer *
get_buffer(uint32_t w, uint32_t h)
{
	uint32_t stride, r, g, b, px, *p;
	uint32_t *map;
	size_t size, i;
	int fd;
	struct wl_shm_pool *pool;

	if (buffer && buffer_w == w && buffer_h == h)
		return buffer;
	if (buffer) {
		wl_buffer_destroy(buffer);
		buffer = NULL;
	}
	stride = w * 4;
	size = (size_t)stride * h;
	fd = memfd_create("phoc-layer-stall", MFD_CLOEXEC);
	if (fd < 0) {
		fprintf(stderr, "phoc-layer-stall: memfd_create: %s\n", strerror(errno));
		return NULL;
	}
	if (ftruncate(fd, (off_t)size) < 0) {
		fprintf(stderr, "phoc-layer-stall: ftruncate: %s\n", strerror(errno));
		close(fd);
		return NULL;
	}
	map = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (map == MAP_FAILED) {
		fprintf(stderr, "phoc-layer-stall: mmap: %s\n", strerror(errno));
		close(fd);
		return NULL;
	}
	r = (cfg_color >> 16) & 0xff;
	g = (cfg_color >> 8) & 0xff;
	b = cfg_color & 0xff;
	px = (r << 16) | (g << 8) | b;
	p = map;
	for (i = 0; i < (size_t)w * h; i++)
		p[i] = px;
	pool = wl_shm_create_pool(shm, fd, (int32_t)size);
	buffer = wl_shm_pool_create_buffer(pool, 0, (int32_t)w, (int32_t)h,
					   (int32_t)stride, WL_SHM_FORMAT_XRGB8888);
	wl_shm_pool_destroy(pool);
	munmap(map, size);
	close(fd);
	buffer_w = w;
	buffer_h = h;
	return buffer;
}

static void
do_ack(uint32_t serial, uint32_t w, uint32_t h, int delay_ms)
{
	struct wl_buffer *b;

	if (!layer_surface || !surface)
		return;
	zwlr_layer_surface_v1_ack_configure(layer_surface, serial);
	if (w == 0)
		w = cfg_width;
	if (h == 0)
		h = cfg_height;
	if (cfg_have_color) {
		b = get_buffer(w, h);
		if (b) {
			wl_surface_attach(surface, b, 0, 0);
			if (wl_proxy_get_version((struct wl_proxy *)surface) >= 4)
				wl_surface_damage_buffer(surface, 0, 0,
							 (int32_t)w, (int32_t)h);
			else
				wl_surface_damage(surface, 0, 0,
						  (int32_t)w, (int32_t)h);
			wl_surface_commit(surface);
		}
	}
	printf("ACK serial=%u delay_ms=%d w=%u h=%u t=%.3f\n",
	       serial, delay_ms, w, h, now_mono());
	fflush(stdout);
}

static void
ls_configure(void *data, struct zwlr_layer_surface_v1 *ls,
	     uint32_t serial, uint32_t w, uint32_t h)
{
	(void)data;
	(void)ls;
	printf("CONFIGURE serial=%u width=%u height=%u t=%.3f\n",
	       serial, w, h, now_mono());
	fflush(stdout);
	/* Map the surface first (ack the initial configure immediately) so phoc
	 * treats it as mapped; --ack-delay/never then apply to later configures
	 * (the ones caused by output transforms). */
	if (!first_configure_done) {
		first_configure_done = true;
		do_ack(serial, w, h, 0);
		return;
	}
	if (cfg_never) {
		printf("STALL serial=%u never t=%.3f\n", serial, now_mono());
		fflush(stdout);
		return;
	}
	if (cfg_delay_ms <= 0) {
		do_ack(serial, w, h, 0);
		return;
	}
	if (nacks < MAX_ACKS) {
		acks[nacks].serial = serial;
		acks[nacks].width = w;
		acks[nacks].height = h;
		acks[nacks].due = now_mono() + cfg_delay_ms / 1000.0;
		nacks++;
	}
	printf("QUEUED serial=%u delay_ms=%d t=%.3f\n",
	       serial, cfg_delay_ms, now_mono());
	fflush(stdout);
}

static void
ls_closed(void *data, struct zwlr_layer_surface_v1 *ls)
{
	(void)data;
	closed_flag = true;
	printf("CLOSED t=%.3f\n", now_mono());
	fflush(stdout);
	zwlr_layer_surface_v1_destroy(ls);
	layer_surface = NULL;
	if (surface) {
		wl_surface_destroy(surface);
		surface = NULL;
	}
}

static const struct zwlr_layer_surface_v1_listener ls_listener = {
	.configure = ls_configure,
	.closed = ls_closed,
};

static void
out_geometry(void *data, struct wl_output *wl_output, int32_t x, int32_t y,
	     int32_t pw, int32_t ph, int32_t subpixel, const char *make,
	     const char *model, int32_t transform)
{
	(void)data;
	(void)wl_output;
	(void)x;
	(void)y;
	(void)pw;
	(void)ph;
	(void)subpixel;
	(void)make;
	(void)model;
	(void)transform;
}

static void
out_mode(void *data, struct wl_output *wl_output, uint32_t flags,
	 int32_t w, int32_t h, int32_t refresh)
{
	(void)data;
	(void)wl_output;
	(void)flags;
	(void)w;
	(void)h;
	(void)refresh;
}

static void
out_done(void *data, struct wl_output *wl_output)
{
	(void)data;
	(void)wl_output;
}

static void
out_scale(void *data, struct wl_output *wl_output, int32_t factor)
{
	(void)data;
	(void)wl_output;
	(void)factor;
}

static void
out_name(void *data, struct wl_output *wl_output, const char *name)
{
	struct output *out = data;

	(void)wl_output;
	free(out->name);
	out->name = name ? strdup(name) : NULL;
	printf("OUTPUT name=%s t=%.3f\n", out->name ? out->name : "", now_mono());
	fflush(stdout);
}

static void
out_description(void *data, struct wl_output *wl_output, const char *description)
{
	(void)data;
	(void)wl_output;
	(void)description;
}

static const struct wl_output_listener out_listener = {
	.geometry = out_geometry,
	.mode = out_mode,
	.done = out_done,
	.scale = out_scale,
	.name = out_name,
	.description = out_description,
};

static void
reg_global(void *data, struct wl_registry *reg, uint32_t name,
	   const char *iface, uint32_t version)
{
	(void)data;
	if (strcmp(iface, wl_compositor_interface.name) == 0 && !compositor) {
		uint32_t v = version < 4 ? version : 4;

		compositor = wl_registry_bind(reg, name, &wl_compositor_interface, v);
	} else if (strcmp(iface, wl_shm_interface.name) == 0 && !shm) {
		shm = wl_registry_bind(reg, name, &wl_shm_interface, 1);
	} else if (strcmp(iface, zwlr_layer_shell_v1_interface.name) == 0 && !layer_shell) {
		uint32_t v = version < 4 ? version : 4;

		layer_shell = wl_registry_bind(reg, name,
					       &zwlr_layer_shell_v1_interface, v);
	} else if (strcmp(iface, wl_output_interface.name) == 0 && noutputs < MAX_OUTPUTS) {
		struct output *out = &outputs[noutputs++];
		uint32_t v = version < 4 ? version : 4;

		memset(out, 0, sizeof(*out));
		out->global_name = name;
		out->wl_output = wl_registry_bind(reg, name, &wl_output_interface, v);
		wl_output_add_listener(out->wl_output, &out_listener, out);
	}
}

static void
reg_global_remove(void *data, struct wl_registry *reg, uint32_t name)
{
	int i;

	(void)data;
	(void)reg;
	for (i = 0; i < noutputs; i++) {
		if (outputs[i].global_name != name)
			continue;
		printf("OUTPUT_REMOVED global=%u name=%s t=%.3f\n",
		       name, outputs[i].name ? outputs[i].name : "", now_mono());
		fflush(stdout);
	}
}

static const struct wl_registry_listener reg_listener = {
	.global = reg_global,
	.global_remove = reg_global_remove,
};

static void
usage(FILE *fp)
{
	fprintf(fp,
		"usage: phoc-layer-stall [--output NAME] [--ack-delay MS|never]\n"
		"       [--color RRGGBB] [--exclusive ZONE] [--width N --height N]\n"
		"       [--layer overlay|top|bottom|background] [--namespace NAME]\n"
		"       [--hold SECONDS]\n");
}

int
main(int argc, char **argv)
{
	struct wl_registry *reg;
	struct output *target = NULL;
	int i;
	bool saw_name = false;

	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--output") && i + 1 < argc) {
			cfg_output_name = argv[++i];
		} else if (!strcmp(argv[i], "--ack-delay") && i + 1 < argc) {
			const char *v = argv[++i];

			if (!strcmp(v, "never")) {
				cfg_never = true;
			} else {
				cfg_delay_ms = atoi(v);
				if (cfg_delay_ms < 0) {
					fprintf(stderr, "phoc-layer-stall: bad --ack-delay %s\n", v);
					return 2;
				}
			}
		} else if (!strcmp(argv[i], "--color") && i + 1 < argc) {
			cfg_color = (uint32_t)strtoul(argv[++i], NULL, 16);
			cfg_have_color = true;
		} else if (!strcmp(argv[i], "--exclusive") && i + 1 < argc) {
			cfg_exclusive = atoi(argv[++i]);
		} else if (!strcmp(argv[i], "--width") && i + 1 < argc) {
			cfg_width = (uint32_t)atoi(argv[++i]);
		} else if (!strcmp(argv[i], "--height") && i + 1 < argc) {
			cfg_height = (uint32_t)atoi(argv[++i]);
		} else if (!strcmp(argv[i], "--layer") && i + 1 < argc) {
			const char *v = argv[++i];

			if (!strcmp(v, "overlay"))
				cfg_layer = ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY;
			else if (!strcmp(v, "top"))
				cfg_layer = ZWLR_LAYER_SHELL_V1_LAYER_TOP;
			else if (!strcmp(v, "bottom"))
				cfg_layer = ZWLR_LAYER_SHELL_V1_LAYER_BOTTOM;
			else if (!strcmp(v, "background"))
				cfg_layer = ZWLR_LAYER_SHELL_V1_LAYER_BACKGROUND;
			else {
				fprintf(stderr, "phoc-layer-stall: bad --layer %s\n", v);
				return 2;
			}
		} else if (!strcmp(argv[i], "--namespace") && i + 1 < argc) {
			cfg_namespace = argv[++i];
		} else if (!strcmp(argv[i], "--hold") && i + 1 < argc) {
			cfg_hold_s = atof(argv[++i]);
		} else if (!strcmp(argv[i], "--help") || !strcmp(argv[i], "-h")) {
			usage(stdout);
			return 0;
		} else {
			fprintf(stderr, "phoc-layer-stall: bad argument: %s\n", argv[i]);
			usage(stderr);
			return 2;
		}
	}

	display = wl_display_connect(NULL);
	if (!display) {
		const char *d = getenv("WAYLAND_DISPLAY");

		fprintf(stderr, "phoc-layer-stall: wl_display_connect failed (WAYLAND_DISPLAY=%s)\n",
			d ? d : "(unset)");
		return 1;
	}

	reg = wl_display_get_registry(display);
	wl_registry_add_listener(reg, &reg_listener, NULL);
	if (wl_display_roundtrip(display) < 0 || wl_display_roundtrip(display) < 0) {
		fprintf(stderr, "phoc-layer-stall: roundtrip failed\n");
		return 1;
	}
	if (!compositor || !shm || !layer_shell) {
		fprintf(stderr, "phoc-layer-stall: missing wl_compositor/wl_shm/zwlr_layer_shell_v1\n");
		return 1;
	}

	for (i = 0; i < noutputs; i++) {
		printf("OUTPUT_AVAILABLE index=%d name=%s t=%.3f\n",
		       i, outputs[i].name ? outputs[i].name : "", now_mono());
		if (outputs[i].name)
			saw_name = true;
	}
	fflush(stdout);

	if (cfg_output_name) {
		for (i = 0; i < noutputs; i++) {
			if (outputs[i].name && !strcmp(outputs[i].name, cfg_output_name)) {
				target = &outputs[i];
				break;
			}
		}
		if (!target) {
			fprintf(stderr,
				"phoc-layer-stall: output '%s' not found (saw %d outputs, wl_output name events: %s)\n",
				cfg_output_name, noutputs, saw_name ? "yes" : "no");
			return 3;
		}
	} else if (noutputs > 0) {
		target = &outputs[0];
	}

	surface = wl_compositor_create_surface(compositor);
	layer_surface = zwlr_layer_shell_v1_get_layer_surface(
		layer_shell, surface,
		target ? target->wl_output : NULL,
		cfg_layer, cfg_namespace);
	zwlr_layer_surface_v1_add_listener(layer_surface, &ls_listener, NULL);
	if (cfg_width == 0 && cfg_height == 0) {
		/* 0x0 size only makes sense with all anchors: fill the output.
		 * The surface geometry then tracks output transforms, so phoc's
		 * arrange_layer() sends a new configure on --transform (which
		 * starts the per-output layout transaction under test). */
		zwlr_layer_surface_v1_set_anchor(layer_surface,
			ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT |
			ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT |
			ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP |
			ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM);
	}
	zwlr_layer_surface_v1_set_size(layer_surface, cfg_width, cfg_height);
	zwlr_layer_surface_v1_set_exclusive_zone(layer_surface, cfg_exclusive);
	zwlr_layer_surface_v1_set_keyboard_interactivity(layer_surface, 0);
	wl_surface_commit(surface);
	printf("MAPPED namespace=%s output=%s ack_delay=%s color=%s t=%.3f\n",
	       cfg_namespace,
	       cfg_output_name ? cfg_output_name : (target && target->name ? target->name : "(first)"),
	       cfg_never ? "never" : (cfg_delay_ms ? "delayed" : "0"),
	       cfg_have_color ? "yes" : "no", now_mono());
	fflush(stdout);

	double hold_deadline = cfg_hold_s > 0 ? now_mono() + cfg_hold_s : 0;

	for (;;) {
		double now, wake = 0;
		int timeout_ms = -1;

		if (closed_flag) {
			printf("EXIT reason=closed t=%.3f\n", now_mono());
			fflush(stdout);
			return 0;
		}
		now = now_mono();
		/* ack any queued configure whose delay elapsed */
		for (i = 0; i < nacks;) {
			if (acks[i].due <= now) {
				do_ack(acks[i].serial, acks[i].width, acks[i].height, cfg_delay_ms);
				acks[i] = acks[--nacks];
			} else {
				i++;
			}
		}
		if (hold_deadline && now >= hold_deadline) {
			printf("EXIT reason=hold t=%.3f\n", now_mono());
			fflush(stdout);
			return 0;
		}
		for (i = 0; i < nacks; i++) {
			if (wake == 0 || acks[i].due < wake)
				wake = acks[i].due;
		}
		if (hold_deadline && (wake == 0 || hold_deadline < wake))
			wake = hold_deadline;
		if (wake > 0) {
			timeout_ms = (int)((wake - now) * 1000) + 1;
			if (timeout_ms < 0)
				timeout_ms = 0;
		}

		if (wl_display_dispatch_pending(display) < 0)
			break;
		if (wl_display_prepare_read(display) != 0) {
			wl_display_dispatch_pending(display);
			continue;
		}
		if (wl_display_flush(display) < 0 && errno != EAGAIN) {
			wl_display_cancel_read(display);
			break;
		}
		struct pollfd pfd = {
			.fd = wl_display_get_fd(display),
			.events = POLLIN,
		};
		if (poll(&pfd, 1, timeout_ms) > 0) {
			if (wl_display_read_events(display) < 0) {
				fprintf(stderr, "phoc-layer-stall: display error: %s\n",
					strerror(errno));
				break;
			}
			wl_display_dispatch_pending(display);
		} else {
			wl_display_cancel_read(display);
		}
	}

	printf("EXIT reason=error t=%.3f\n", now_mono());
	fflush(stdout);
	return 1;
}
