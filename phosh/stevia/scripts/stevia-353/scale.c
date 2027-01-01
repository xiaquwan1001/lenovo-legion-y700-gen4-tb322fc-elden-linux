/* Fast native host client: set one head's output scale via wlr-output-management. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wayland-client.h>
#include "output-management.h"

static struct zwlr_output_manager_v1 *manager;
static struct {
    struct zwlr_output_head_v1 *obj;
    char *name;
    struct zwlr_output_mode_v1 *current_mode;
    int x, y;
    int32_t transform;
    wl_fixed_t scale;
} heads[8];
static int nheads, done, result_state;
static uint32_t manager_serial;

static void mode_noop(void *d, struct zwlr_output_mode_v1 *m) { (void)d; (void)m; }
static void mode_int2(void *d, struct zwlr_output_mode_v1 *m, int32_t a, int32_t b) { (void)d; (void)m; (void)a; (void)b; }
static void mode_int(void *d, struct zwlr_output_mode_v1 *m, int32_t a) { (void)d; (void)m; (void)a; }
static const struct zwlr_output_mode_v1_listener mode_listener = {
    .size = mode_int2, .refresh = mode_int, .preferred = mode_noop, .finished = mode_noop,
};
static void head_name(void *d, struct zwlr_output_head_v1 *h, const char *name) {
    (void)h; int i = (int)(intptr_t)d; heads[i].name = strdup(name);
}
static void head_noop(void *d, struct zwlr_output_head_v1 *h) { (void)d; (void)h; }
static void head_int2(void *d, struct zwlr_output_head_v1 *h, int32_t a, int32_t b) { (void)d; (void)h; (void)a; (void)b; }
static void head_mode(void *d, struct zwlr_output_head_v1 *h, struct zwlr_output_mode_v1 *m) {
    (void)d; (void)h; zwlr_output_mode_v1_add_listener(m, &mode_listener, NULL);
}
static void head_current_mode(void *d, struct zwlr_output_head_v1 *h, struct zwlr_output_mode_v1 *m) {
    (void)h; heads[(int)(intptr_t)d].current_mode = m;
}
static void head_position(void *d, struct zwlr_output_head_v1 *h, int32_t x, int32_t y) {
    (void)h; heads[(int)(intptr_t)d].x = x; heads[(int)(intptr_t)d].y = y;
}
static void head_transform(void *d, struct zwlr_output_head_v1 *h, int32_t t) {
    (void)h; heads[(int)(intptr_t)d].transform = t;
}
static void head_scale(void *d, struct zwlr_output_head_v1 *h, wl_fixed_t s) {
    (void)h; heads[(int)(intptr_t)d].scale = s;
}
static void head_str(void *d, struct zwlr_output_head_v1 *h, const char *s) { (void)d; (void)h; (void)s; }
static void head_uint(void *d, struct zwlr_output_head_v1 *h, uint32_t u) { (void)d; (void)h; (void)u; }
static void head_enabled(void *d, struct zwlr_output_head_v1 *h, int32_t e) { (void)d; (void)h; (void)e; }
static const struct zwlr_output_head_v1_listener head_listener = {
    .name = head_name, .description = head_str, .physical_size = head_int2,
    .mode = head_mode, .enabled = head_enabled, .current_mode = head_current_mode,
    .position = head_position, .transform = head_transform, .scale = head_scale,
    .finished = head_noop, .make = head_str, .model = head_str,
    .serial_number = head_str, .adaptive_sync = head_uint,
};
static void mgr_head(void *d, struct zwlr_output_manager_v1 *m, struct zwlr_output_head_v1 *h) {
    (void)d; (void)m;
    if (nheads >= 8) return;
    heads[nheads].obj = h;
    zwlr_output_head_v1_add_listener(h, &head_listener, (void *)(intptr_t)nheads);
    nheads++;
}
static void mgr_done(void *d, struct zwlr_output_manager_v1 *m, uint32_t serial) { (void)d; (void)m; manager_serial = serial; done = 1; }
static void mgr_finished(void *d, struct zwlr_output_manager_v1 *m) { (void)d; (void)m; }
static const struct zwlr_output_manager_v1_listener mgr_listener = {
    .head = mgr_head, .done = mgr_done, .finished = mgr_finished,
};
static void conf_succeeded(void *d, struct zwlr_output_configuration_v1 *c) { (void)d; (void)c; result_state = 1; }
static void conf_failed(void *d, struct zwlr_output_configuration_v1 *c) { (void)d; (void)c; result_state = 2; }
static void conf_cancelled(void *d, struct zwlr_output_configuration_v1 *c) { (void)d; (void)c; result_state = 3; }
static const struct zwlr_output_configuration_v1_listener conf_listener = {
    .succeeded = conf_succeeded, .failed = conf_failed, .cancelled = conf_cancelled,
};
static void global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t v) {
    (void)d; (void)v;
    if (!strcmp(iface, zwlr_output_manager_v1_interface.name))
        manager = wl_registry_bind(r, name, &zwlr_output_manager_v1_interface, 1);
}
static void global_rm(void *d, struct wl_registry *r, uint32_t n) { (void)d; (void)r; (void)n; }
int main(int argc, char **argv) {
    if (argc < 2) return 2;
    double target = strtod(argv[1], NULL);
    if (!(target > 0.0 && target < 100.0)) return 2;
    const char *want = argc > 2 ? argv[2] : NULL;
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) return 3;
    struct wl_registry *registry = wl_display_get_registry(display);
    const struct wl_registry_listener reg_listener = { .global = global, .global_remove = global_rm };
    wl_registry_add_listener(registry, &reg_listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !manager) return 4;
    zwlr_output_manager_v1_add_listener(manager, &mgr_listener, NULL);
    while (!done && wl_display_roundtrip(display) >= 0) {}
    if (!done) return 5;
    int idx = -1;
    for (int i = 0; i < nheads; i++) {
        if ((!want || (heads[i].name && !strcmp(heads[i].name, want))) && heads[i].current_mode) {
            idx = i; break;
        }
    }
    if (idx < 0) return 6;
    struct zwlr_output_configuration_v1 *cfg = zwlr_output_manager_v1_create_configuration(manager, manager_serial);
    zwlr_output_configuration_v1_add_listener(cfg, &conf_listener, NULL);
    struct zwlr_output_configuration_head_v1 *ch = zwlr_output_configuration_v1_enable_head(cfg, heads[idx].obj);
    zwlr_output_configuration_head_v1_set_mode(ch, heads[idx].current_mode);
    zwlr_output_configuration_head_v1_set_position(ch, heads[idx].x, heads[idx].y);
    zwlr_output_configuration_head_v1_set_scale(ch, wl_fixed_from_double(target));
    zwlr_output_configuration_head_v1_set_transform(ch, heads[idx].transform);
    zwlr_output_configuration_v1_apply(cfg);
    while (result_state == 0) {
        if (wl_display_dispatch(display) < 0) return 7;
    }
    return result_state == 1 ? 0 : 8 + result_state;
}
