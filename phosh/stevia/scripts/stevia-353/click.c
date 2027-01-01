/* Keep one virtual pointer alive so Stevia has time to bind wl_pointer. */
#include <linux/input-event-codes.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <stdlib.h>
#include "pointer.h"

static struct zwlr_virtual_pointer_manager_v1 *manager;

static void global(void *data, struct wl_registry *registry, uint32_t name,
                   const char *interface, uint32_t version)
{
    if (!strcmp(interface, zwlr_virtual_pointer_manager_v1_interface.name))
        manager = wl_registry_bind(registry, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
}

static void removed(void *data, struct wl_registry *registry, uint32_t name) {}

static uint32_t now(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

int main(int argc, char **argv)
{
    int nx = 149, ny = 778, nw = 595, nh = 950, clicks = 8;
    if (argc == 6) {
        nx = atoi(argv[1]); ny = atoi(argv[2]);
        nw = atoi(argv[3]); nh = atoi(argv[4]); clicks = atoi(argv[5]);
        if (nw <= 0 || nh <= 0 || clicks < 1) return 6;
    } else if (argc != 1) return 6;
    /* Only the socket from the isolated fixture, never a default display. */
    struct wl_display *d = wl_display_connect("inner");
    const struct wl_registry_listener listener = { global, removed };
    if (!d) return 1;
    wl_registry_add_listener(wl_display_get_registry(d), &listener, NULL);
    if (wl_display_roundtrip(d) < 0 || !manager) return 2;
    struct zwlr_virtual_pointer_v1 *p =
        zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, NULL);
    if (wl_display_roundtrip(d) < 0) return 3;
    usleep(300000);
    zwlr_virtual_pointer_v1_motion_absolute(p, now(), nx, ny, nw, nh);
    zwlr_virtual_pointer_v1_frame(p);
    if (wl_display_roundtrip(d) < 0) return 4;
    usleep(400000);
    for (int i = 0; i < clicks * 2; i++) {
        zwlr_virtual_pointer_v1_button(p, now(), BTN_LEFT, !(i % 2));
        zwlr_virtual_pointer_v1_frame(p);
        if (wl_display_roundtrip(d) < 0) return 5;
        usleep(i % 2 ? 350000 : 100000);
    }
    zwlr_virtual_pointer_v1_destroy(p);
    wl_display_disconnect(d);
    return 0;
}
