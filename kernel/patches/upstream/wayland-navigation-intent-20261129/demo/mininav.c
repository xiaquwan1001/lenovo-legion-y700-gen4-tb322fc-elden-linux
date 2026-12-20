/* mininav.c - minimal xdg_nav_v1 client demo
 *
 * Binds xdg_nav_v1, maps one xdg toplevel surface, reports "back"
 * availability and exits after receiving a navigation_intent.
 *
 * Build:
 *   gcc $(pkg-config --cflags --libs wayland-client) mininav.c -o mininav
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wayland-client.h>
#include "xdg-shell-client-protocol.h"
#include "xdg-nav-client-protocol.h"

static struct xdg_nav_v1 *nav_mgr;
static struct xdg_wm_base *wm_base;
static struct xdg_surface *xdg_surface;
static struct xdg_toplevel *toplevel;
static struct xdg_navigation_v1 *nav;
static struct wl_compositor *compositor;
static struct wl_surface *surface;
static int configured, running = 1;

static void
handle_xdg_surface_configure (void *data, struct xdg_surface *s, uint32_t serial)
{
	if (!configured) {
		configured = 1;
		xdg_surface_ack_configure (s, serial);
		wl_surface_commit (surface);
		if (nav)
			xdg_navigation_v1_set_availability (nav,
				XDG_NAVIGATION_V1_KIND_BACK,
				XDG_NAVIGATION_V1_AVAILABILITY_AVAILABLE);
	}
}

static void
handle_toplevel_configure (void *data, struct xdg_toplevel *t,
			   int32_t w, int32_t h, struct wl_array *states)
{
}

static void
handle_toplevel_close (void *data, struct xdg_toplevel *t)
{
	running = 0;
}

static const struct xdg_surface_listener xdg_surface_listener = {
	.configure = handle_xdg_surface_configure,
};

static const struct xdg_toplevel_listener toplevel_listener = {
	.configure = handle_toplevel_configure,
	.close = handle_toplevel_close,
};

static void
handle_navigation_intent (void *data, struct xdg_navigation_v1 *n,
			  uint32_t kind, uint32_t phase, uint32_t serial)
{
	fprintf (stderr, "mininav: navigation_intent kind=%u phase=%u serial=%u\n",
		 kind, phase, serial);
	if (phase == XDG_NAVIGATION_V1_PHASE_END) {
		fprintf (stderr, "mininav: intent committed -> navigating back\n");
		fprintf (stderr, "mininav: done, exiting\n");
		running = 0;
	}
}

static const struct xdg_navigation_v1_listener navigation_listener = {
	.navigation_intent = handle_navigation_intent,
};

static void
handle_global (void *data, struct wl_registry *registry, uint32_t name,
	       const char *iface, uint32_t version)
{
	if (strcmp (iface, xdg_nav_v1_interface.name) == 0) {
		nav_mgr = wl_registry_bind (registry, name, &xdg_nav_v1_interface, 1);
	} else if (strcmp (iface, wl_compositor_interface.name) == 0) {
		compositor = wl_registry_bind (registry, name, &wl_compositor_interface, 4);
	} else if (strcmp (iface, xdg_wm_base_interface.name) == 0) {
		wm_base = wl_registry_bind (registry, name, &xdg_wm_base_interface, 1);
	}
}

static void
handle_global_remove (void *data, struct wl_registry *registry, uint32_t name)
{
}

static const struct wl_registry_listener registry_listener = {
	.global = handle_global,
	.global_remove = handle_global_remove,
};

int
main (int argc, char **argv)
{
	struct wl_display *display;
	struct wl_registry *registry;

	display = wl_display_connect (NULL);
	if (!display) {
		fprintf (stderr, "mininav: failed to connect to compositor\n");
		return 1;
	}

	registry = wl_display_get_registry (display);
	wl_registry_add_listener (registry, &registry_listener, NULL);
	wl_display_roundtrip (display);
	if (!nav_mgr || !wm_base) {
		fprintf (stderr, "mininav: xdg_nav_v1 or xdg_wm_base missing\n");
		return 1;
	}

	surface = wl_compositor_create_surface (compositor);
	xdg_surface = xdg_wm_base_get_xdg_surface (wm_base, surface);
	toplevel = xdg_surface_get_toplevel (xdg_surface);
	xdg_surface_add_listener (xdg_surface, &xdg_surface_listener, NULL);
	xdg_toplevel_add_listener (toplevel, &toplevel_listener, NULL);
	wl_surface_commit (surface);
	wl_display_roundtrip (display);

	nav = xdg_nav_v1_get_navigation (nav_mgr, xdg_surface);
	xdg_navigation_v1_add_listener (nav, &navigation_listener, NULL);
	wl_display_roundtrip (display);
	fprintf (stderr, "mininav: mapped, back=available, waiting for intents\n");

	while (running && wl_display_dispatch (display) >= 0)
		;

	return 0;
}
