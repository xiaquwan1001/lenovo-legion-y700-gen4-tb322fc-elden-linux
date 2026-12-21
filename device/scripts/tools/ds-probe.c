/* ds-probe.c — one-shot reader of zphoc_device_state_v1 capabilities (T127 D1, r78 lane A).
 *
 * Adapted from phoc examples/device-state.c (GPL-3.0-or-later, Purism SPC) —
 * trimmed to a one-shot CLI: connect, bind v2, roundtrip, print capabilities bits, exit.
 * capability bits (protocols/phoc-device-state-unstable-v1.xml):
 *   1 = tablet_mode_switch, 2 = lid_switch, 4 = keyboard (since v2)
 *
 * build: aarch64-linux-gnu-gcc --sysroot=<sysroot> -I<gen> -o ds-probe ds-probe.c -lwayland-client
 */
#include "phoc-device-state-unstable-v1-client-protocol.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static struct zphoc_device_state_v1 *phoc_device_state;
static uint32_t caps_received = 0;
static int caps_valid = 0;

static void
device_state_handle_capabilities (void *data,
                                  struct zphoc_device_state_v1 *state,
                                  uint32_t capabilities)
{
  caps_received = capabilities;
  caps_valid = 1;
}

static const struct zphoc_device_state_v1_listener device_state_listener = {
  .capabilities = device_state_handle_capabilities,
};

static void
handle_global (void *data, struct wl_registry *registry,
               uint32_t name, const char *interface, uint32_t version)
{
  if (strcmp (interface, zphoc_device_state_v1_interface.name) == 0) {
    /* bind max(2, offered) so the keyboard bit (since=2) is available */
    uint32_t bind_version = version < 2 ? version : 2;
    phoc_device_state = wl_registry_bind (registry, name,
                                          &zphoc_device_state_v1_interface, bind_version);
    zphoc_device_state_v1_add_listener (phoc_device_state, &device_state_listener, NULL);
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
  int roundtrips;

  display = wl_display_connect (NULL);
  if (display == NULL) {
    fprintf (stderr, "ds-probe: failed to connect to Wayland display\n");
    return 2;
  }

  registry = wl_display_get_registry (display);
  wl_registry_add_listener (registry, &registry_listener, NULL);
  for (roundtrips = 0; roundtrips < 2 && !caps_valid; roundtrips++)
    if (wl_display_roundtrip (display) < 0)
      break;

  if (phoc_device_state == NULL) {
    fprintf (stderr, "ds-probe: zphoc_device_state_v1 global not available\n");
    wl_display_disconnect (display);
    return 3;
  }

  /* phoc sends initial capabilities on bind (src/device-state.c:301); be
   * patient for a few extra dispatches just in case. */
  for (roundtrips = 0; roundtrips < 4 && !caps_valid; roundtrips++)
    if (wl_display_roundtrip (display) < 0)
      break;

  if (!caps_valid) {
    fprintf (stderr, "ds-probe: no capabilities event received\n");
    wl_display_disconnect (display);
    return 4;
  }

  printf ("capabilities: %u (0x%x)\n", caps_received, caps_received);
  printf ("tablet_mode_switch: %s\n", (caps_received & 1) ? "yes" : "no");
  printf ("lid_switch: %s\n", (caps_received & 2) ? "yes" : "no");
  printf ("keyboard: %s\n", (caps_received & 4) ? "yes" : "no");

  wl_display_disconnect (display);
  return 0;
}
