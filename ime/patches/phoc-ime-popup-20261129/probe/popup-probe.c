/* popup-probe.c — minimal zwp_input_method_v2 client for TESTPLAN T2/T3/T5
 * (patches-userland/phoc-ime-popup-20261129)
 *
 * Modes:
 *   --popup          (default) bind IM, on activate create popup surface + checkerboard
 *   --no-popup       bind IM + activate flow, but never create popup (T2 negative)
 *   --forbid-popup   bind manager + get_input_method only, no activate-path popup work
 *   --teardown-after N   after N seconds destroy popup + IM object (T5)
 *   --grab           also grab_keyboard (default off, keeps keys flowing to the app)
 *
 * Prints machine-greppable evidence lines:
 *   T2-EVIDENCE / T3-EVIDENCE / T5-EVIDENCE / PROBE:
 * All other protocol truth comes from WAYLAND_DEBUG=1.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#include <wayland-client.h>

#include "input-method-unstable-v2-client-protocol.h"

enum mode { MODE_POPUP, MODE_NO_POPUP, MODE_FORBID };

static struct wl_display *display;
static struct wl_registry *registry;
static struct wl_compositor *compositor;
static struct wl_seat *seat;
static struct wl_shm *shm;
static struct zwp_input_method_manager_v2 *im_manager;
static struct zwp_input_method_v2 *im;
static struct zwp_input_popup_surface_v2 *popup;
static struct zwp_input_method_keyboard_grab_v2 *kbgrab;
static struct wl_surface *surface;
static struct wl_shm_pool *pool;
static struct wl_buffer *buffer;

static enum mode mode = MODE_POPUP;
static int want_grab = 0;
static int teardown_after = -1;
static volatile sig_atomic_t quit = 0;
static uint32_t done_serial = 0;   /* number of done events seen */
static int activated = 0;
static int popup_created = 0;
static int need_retry = 0;
static int retries = 0;

static void recreate_input_method(void);

static void ts_log(const char *tag, const char *fmt, ...) __attribute__((format(printf,2,3)));
static void kbgrab_add_listener(void);

static void
ts_log(const char *tag, const char *fmt, ...)
{
	va_list ap;
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	printf("[%ld.%03ld] %s: ", (long)t.tv_sec, t.tv_nsec / 1000000, tag);
	va_start(ap, fmt);
	vprintf(fmt, ap);
	va_end(ap);
	printf("\n");
	fflush(stdout);
}

static void
handle_sigterm(int sig)
{
	(void)sig;
	quit = 1;
}

/* ---- shm checkerboard buffer ---- */
static const int W = 600, H = 200;

static void
draw_checkerboard(uint32_t *px)
{
	for (int y = 0; y < H; y++)
		for (int x = 0; x < W; x++) {
			int c = ((x / 20) + (y / 20)) & 1;
			/* true magenta / white checkerboard, ARGB8888 */
			px[y * W + x] = c ? 0xFFFFFFFF : 0xFFFF00FF;
		}
	/* opaque white 48x48 square in the top-left corner: position marker */
	for (int y = 0; y < 48; y++)
		for (int x = 0; x < 48; x++)
			px[y * W + x] = 0xFFFFFFFF;
}

static void
make_buffer(void)
{
	int fd = memfd_create("popup-probe", 0);
	size_t size = (size_t)W * H * 4;
	if (fd < 0 || ftruncate(fd, size) < 0) {
		perror("memfd/ftruncate");
		exit(1);
	}
	uint32_t *data = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (data == MAP_FAILED) {
		perror("mmap");
		exit(1);
	}
	draw_checkerboard(data);

	pool = wl_shm_create_pool(shm, fd, (int32_t)size);
	buffer = wl_shm_pool_create_buffer(pool, 0, W, H, W * 4,
					   WL_SHM_FORMAT_ARGB8888);
	close(fd); /* pool keeps its own ref */
	munmap(data, size);
}

/* ---- popup ---- */
static void
popup_handle_text_input_rectangle(void *data,
				  struct zwp_input_popup_surface_v2 *p,
				  int32_t x, int32_t y,
				  int32_t width, int32_t height)
{
	(void)data; (void)p;
	ts_log("T3-EVIDENCE", "popup.text_input_rectangle x=%d y=%d width=%d height=%d",
	       x, y, width, height);
}

static const struct zwp_input_popup_surface_v2_listener popup_listener = {
	.text_input_rectangle = popup_handle_text_input_rectangle,
};

static void
create_popup(void)
{
	if (popup_created || mode != MODE_POPUP)
		return;
	surface = wl_compositor_create_surface(compositor);
	popup = zwp_input_method_v2_get_input_popup_surface(im, surface);
	zwp_input_popup_surface_v2_add_listener(popup, &popup_listener, NULL);
	make_buffer();
	wl_surface_attach(surface, buffer, 0, 0);
	wl_surface_damage(surface, 0, 0, W, H);
	wl_surface_commit(surface);
	wl_display_flush(display);   /* without this the requests sit in the client buffer forever */
	popup_created = 1;
	ts_log("T2-EVIDENCE", "popup requested (get_input_popup_surface) + buffer attached + committed %dx%d", W, H);
}

static void
destroy_popup(void)
{
	if (!popup_created)
		return;
	ts_log("T5-EVIDENCE", "destroying popup surface (zwp_input_popup_surface_v2.destroy)");
	zwp_input_popup_surface_v2_destroy(popup);
	popup = NULL;
	wl_surface_destroy(surface);
	surface = NULL;
	popup_created = 0;
}

/* ---- input method ---- */
static void
im_handle_activate(void *data, struct zwp_input_method_v2 *m)
{
	(void)data; (void)m;
	activated = 1;
	ts_log("PROBE", "im.activate (serial done=%u)", done_serial);
	if (want_grab && !kbgrab) {
		kbgrab = zwp_input_method_v2_grab_keyboard(im);
		kbgrab_add_listener();
		ts_log("PROBE", "grab_keyboard sent");
	}
	/* respond to the activate with commit so compositor sees our serial */
	zwp_input_method_v2_commit(im, done_serial);
	wl_display_flush(display);
	create_popup();
}

static void
im_handle_deactivate(void *data, struct zwp_input_method_v2 *m)
{
	(void)data; (void)m;
	activated = 0;
	ts_log("PROBE", "im.deactivate");
	if (kbgrab) {
		zwp_input_method_keyboard_grab_v2_release(kbgrab);
		kbgrab = NULL;
	}
	zwp_input_method_v2_commit(im, done_serial);
	wl_display_flush(display);
}

static void
im_handle_surrounding_text(void *data, struct zwp_input_method_v2 *m,
			   const char *text, uint32_t cursor, uint32_t anchor)
{
	(void)data; (void)m; (void)text; (void)cursor; (void)anchor;
}

static void
im_handle_text_change_cause(void *data, struct zwp_input_method_v2 *m, uint32_t cause)
{
	(void)data; (void)m; (void)cause;
}

static void
im_handle_content_type(void *data, struct zwp_input_method_v2 *m,
		       uint32_t hint, uint32_t purpose)
{
	(void)data; (void)m; (void)hint; (void)purpose;
}

static void
im_handle_done(void *data, struct zwp_input_method_v2 *m)
{
	(void)data; (void)m;
	done_serial++;
	ts_log("PROBE", "im.done serial=%u", done_serial);
}

static void
im_handle_unavailable(void *data, struct zwp_input_method_v2 *m)
{
	(void)data; (void)m;
	ts_log("PROBE", "im.unavailable — retrying (another IM may be releasing the seat)");
	need_retry = 1;
}

static const struct zwp_input_method_v2_listener im_listener = {
	.activate = im_handle_activate,
	.deactivate = im_handle_deactivate,
	.surrounding_text = im_handle_surrounding_text,
	.text_change_cause = im_handle_text_change_cause,
	.content_type = im_handle_content_type,
	.done = im_handle_done,
	.unavailable = im_handle_unavailable,
};

static void
recreate_input_method(void)
{
	im = NULL;
	usleep(300000);
	im = zwp_input_method_manager_v2_get_input_method(im_manager, seat);
	zwp_input_method_v2_add_listener(im, &im_listener, NULL);
	wl_display_flush(display);
}

/* ---- keyboard grab (minimal: drain events, close keymap fd) ---- */
static void
kg_keymap(void *d, struct zwp_input_method_keyboard_grab_v2 *k, uint32_t format,
	  int32_t fd, uint32_t size)
{
	(void)d; (void)k; (void)format; (void)size;
	close(fd);
}
static void
kg_key(void *d, struct zwp_input_method_keyboard_grab_v2 *k, uint32_t s,
       uint32_t k0, uint32_t state, uint32_t mods)
{ (void)d;(void)k;(void)s;(void)k0;(void)state;(void)mods; }
static void
kg_modifiers(void *d, struct zwp_input_method_keyboard_grab_v2 *k, uint32_t s,
	     uint32_t dep, uint32_t lat, uint32_t loc, uint32_t grp)
{ (void)d;(void)k;(void)s;(void)dep;(void)lat;(void)loc;(void)grp; }
static void
kg_repeat_info(void *d, struct zwp_input_method_keyboard_grab_v2 *k, int32_t r, int32_t dly)
{ (void)d;(void)k;(void)r;(void)dly; }

static const struct zwp_input_method_keyboard_grab_v2_listener kg_listener = {
	.keymap = kg_keymap,
	.key = kg_key,
	.modifiers = kg_modifiers,
	.repeat_info = kg_repeat_info,
};

static void
kbgrab_add_listener(void)
{
	if (kbgrab)
		zwp_input_method_keyboard_grab_v2_add_listener(kbgrab, &kg_listener, NULL);
}

/* ---- seat / registry ---- */
static void
seat_handle_capabilities(void *data, struct wl_seat *s, uint32_t caps)
{
	(void)data; (void)s;
	ts_log("PROBE", "seat.capabilities caps=0x%x", caps);
}

static void
seat_handle_name(void *data, struct wl_seat *s, const char *name)
{
	(void)data; (void)s; (void)name;
}

static const struct wl_seat_listener seat_listener = {
	.capabilities = seat_handle_capabilities,
	.name = seat_handle_name,
};

static void
registry_handle_global(void *data, struct wl_registry *r, uint32_t name,
		       const char *interface, uint32_t version)
{
	(void)data;
	if (strcmp(interface, wl_compositor_interface.name) == 0) {
		compositor = wl_registry_bind(r, name, &wl_compositor_interface, 4);
	} else if (strcmp(interface, wl_seat_interface.name) == 0) {
		seat = wl_registry_bind(r, name, &wl_seat_interface,
					version < 7 ? version : 7);
		wl_seat_add_listener(seat, &seat_listener, NULL);
	} else if (strcmp(interface, wl_shm_interface.name) == 0) {
		shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
	} else if (strcmp(interface, zwp_input_method_manager_v2_interface.name) == 0) {
		im_manager = wl_registry_bind(r, name,
					      &zwp_input_method_manager_v2_interface, 1);
		ts_log("PROBE", "bound zwp_input_method_manager_v2 (global %u v%u)", name, version);
	}
}

static void
registry_handle_remove(void *data, struct wl_registry *r, uint32_t name)
{ (void)data; (void)r; (void)name; }

static const struct wl_registry_listener registry_listener = {
	.global = registry_handle_global,
	.global_remove = registry_handle_remove,
};

int
main(int argc, char **argv)
{
	for (int i = 1; i < argc; i++) {
		if (strcmp(argv[i], "--popup") == 0)
			mode = MODE_POPUP;
		else if (strcmp(argv[i], "--no-popup") == 0)
			mode = MODE_NO_POPUP;
		else if (strcmp(argv[i], "--forbid-popup") == 0)
			mode = MODE_FORBID;
		else if (strcmp(argv[i], "--grab") == 0)
			want_grab = 1;
		else if (strcmp(argv[i], "--teardown-after") == 0 && i + 1 < argc)
			teardown_after = atoi(argv[++i]);
		else {
			fprintf(stderr, "usage: %s [--popup|--no-popup|--forbid-popup] [--grab] [--teardown-after N]\n", argv[0]);
			return 1;
		}
	}

	signal(SIGTERM, handle_sigterm);
	signal(SIGINT, handle_sigterm);

	display = wl_display_connect(NULL);
	if (!display) {
		fprintf(stderr, "wl_display_connect failed: %s\n", strerror(errno));
		return 1;
	}
	registry = wl_display_get_registry(display);
	wl_registry_add_listener(registry, &registry_listener, NULL);
	wl_display_roundtrip(display);
	if (!compositor || !seat || !shm || !im_manager) {
		fprintf(stderr, "missing globals: compositor=%p seat=%p shm=%p im_manager=%p\n",
			(void *)compositor, (void *)seat, (void *)shm, (void *)im_manager);
		return 1;
	}

	ts_log("PROBE", "mode=%s grab=%d teardown_after=%d",
	       mode == MODE_POPUP ? "popup" :
	       mode == MODE_NO_POPUP ? "no-popup" : "forbid-popup",
	       want_grab, teardown_after);

	im = zwp_input_method_manager_v2_get_input_method(im_manager, seat);
	zwp_input_method_v2_add_listener(im, &im_listener, NULL);
	ts_log("PROBE", "get_input_method sent; entering dispatch loop");
	wl_display_flush(display);

	time_t start = time(NULL);
	while (!quit) {
		if (teardown_after >= 0 && time(NULL) - start >= teardown_after)
			break;
		struct pollfd pfd = { .fd = wl_display_get_fd(display), .events = POLLIN };
		int rc = poll(&pfd, 1, 500);
		if (rc < 0) {
			if (errno == EINTR)
				continue;
			break;
		}
		if (rc > 0) {
			if (wl_display_prepare_read(display) == 0) {
				if (wl_display_read_events(display) < 0) {
					ts_log("PROBE", "read_events error: %s",
					       strerror(errno));
					break;
				}
			}
		}
		if (wl_display_dispatch_pending(display) < 0)
			break;
		if (need_retry) {
			need_retry = 0;
			if (++retries > 40) {
				ts_log("PROBE", "retries exhausted — another IM holds the seat");
				break;
			}
			recreate_input_method();
		}
	}

	ts_log("T5-EVIDENCE", "shutting down: popup_created=%d activated=%d", popup_created, activated);
	destroy_popup();
	if (kbgrab) {
		zwp_input_method_keyboard_grab_v2_release(kbgrab);
		kbgrab = NULL;
	}
	zwp_input_method_v2_destroy(im);
	zwp_input_method_manager_v2_destroy(im_manager);
	wl_display_roundtrip(display);
	ts_log("PROBE", "clean exit (IM object destroyed, popup destroyed)");
	wl_display_disconnect(display);
	return 0;
}
