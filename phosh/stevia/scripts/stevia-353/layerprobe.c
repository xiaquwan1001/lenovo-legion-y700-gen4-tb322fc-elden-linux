/* Minimal layer-shell client for sustained fully-offscreen frame probes.
 * Host-only fixture; no OSK/Stevia code. WAYLAND_DEBUG=client logs callbacks. */
#include <errno.h>
#include <linux/memfd.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "wlr-layer-shell-unstable-v1-client-protocol.h"

static struct wl_display *display;
static struct wl_compositor *compositor;
static struct wl_shm *shm;
static struct zwlr_layer_shell_v1 *shell;
static struct wl_surface *surface;
static struct zwlr_layer_surface_v1 *layer_surface;
static struct wl_buffer *buffer;
static struct wl_callback *callback;
static int configured, closed, done_count, margin_bottom;
static uint32_t cur_w, cur_h;
static long long req_ms[2];
static long long done_ms[2];
static int req_count;
static struct timespec t0;

static long long now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (long long)(ts.tv_sec - t0.tv_sec) * 1000 + (ts.tv_nsec - t0.tv_nsec) / 1000000;
}

static int pump(int timeout_ms) {
    struct pollfd pfd = { .fd = wl_display_get_fd(display), .events = POLLIN };
    while (wl_display_prepare_read(display) != 0) {
        if (wl_display_dispatch_pending(display) < 0) return -1;
    }
    int r = poll(&pfd, 1, timeout_ms);
    if (r > 0) {
        if (wl_display_read_events(display) < 0) return -1;
    } else {
        wl_display_cancel_read(display);
    }
    if (wl_display_dispatch_pending(display) < 0) return -1;
    return r;
}

static void cb_done(void *data, struct wl_callback *cb, uint32_t time) {
    (void)data; (void)time;
    int idx = req_count > 0 ? req_count - 1 : 0;
    if (done_ms[idx] == 0) {
        done_ms[idx] = now_ms();
        fprintf(stderr, "PROBE done idx=%d t=%lld latency_ms=%lld\n",
                idx, done_ms[idx], done_ms[idx] - req_ms[idx]);
    }
    done_count++;
    wl_callback_destroy(cb);
    if (callback == cb) callback = NULL;
}
static const struct wl_callback_listener cb_listener = { .done = cb_done };

static void buf_release(void *data, struct wl_buffer *b) { (void)data; (void)b; }
static const struct wl_buffer_listener buf_listener = { .release = buf_release };

static struct wl_buffer *make_buffer(uint32_t w, uint32_t h) {
    int stride = (int)w * 4;
    int size = stride * (int)h;
    int fd = (int)syscall(SYS_memfd_create, "occprobe", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, size) < 0) return NULL;
    uint32_t *p = mmap(NULL, (size_t)size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (p == MAP_FAILED) { close(fd); return NULL; }
    for (int i = 0; i < size / 4; i++) p[i] = 0xff202020u;
    munmap(p, (size_t)size);
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, size);
    struct wl_buffer *b = wl_shm_pool_create_buffer(pool, 0, (int)w, (int)h, stride,
                                                    WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
    wl_buffer_add_listener(b, &buf_listener, NULL);
    return b;
}

static void request_frame(const char *tag) {
    req_count++;
    int idx = req_count - 1;
    req_ms[idx] = now_ms();
    callback = wl_surface_frame(surface);
    wl_callback_add_listener(callback, &cb_listener, NULL);
    wl_surface_commit(surface);
    fprintf(stderr, "PROBE frame-req idx=%d tag=%s t=%lld\n", idx, tag, req_ms[idx]);
    wl_display_flush(display);
}

static void ls_configure(void *data, struct zwlr_layer_surface_v1 *ls,
                         uint32_t serial, uint32_t w, uint32_t h) {
    (void)data;
    zwlr_layer_surface_v1_ack_configure(ls, serial);
    fprintf(stderr, "PROBE configure w=%u h=%u serial=%u t=%lld\n", w, h, serial, now_ms());
    if (!configured) {
        configured = 1;
        cur_w = w ? w : 200;
        cur_h = h ? h : 100;
        buffer = make_buffer(cur_w, cur_h);
        if (!buffer) { fprintf(stderr, "PROBE buffer-failed\n"); return; }
        wl_surface_attach(surface, buffer, 0, 0);
        wl_surface_damage(surface, 0, 0, (int)cur_w, (int)cur_h);
        request_frame("first");
    }
}
static void ls_closed(void *data, struct zwlr_layer_surface_v1 *ls) {
    (void)data; (void)ls; closed = 1; fprintf(stderr, "PROBE closed t=%lld\n", now_ms());
}
static const struct zwlr_layer_surface_v1_listener ls_listener = {
    .configure = ls_configure, .closed = ls_closed,
};
static void global(void *data, struct wl_registry *reg, uint32_t name,
                   const char *iface, uint32_t version) {
    (void)data;
    if (!strcmp(iface, wl_compositor_interface.name))
        compositor = wl_registry_bind(reg, name, &wl_compositor_interface, version < 4 ? version : 4);
    else if (!strcmp(iface, wl_shm_interface.name))
        shm = wl_registry_bind(reg, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, zwlr_layer_shell_v1_interface.name))
        shell = wl_registry_bind(reg, name, &zwlr_layer_shell_v1_interface, version < 3 ? version : 3);
}
static void global_remove(void *data, struct wl_registry *reg, uint32_t name) {
    (void)data; (void)reg; (void)name;
}
static const struct wl_registry_listener reg_listener = { global, global_remove };

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: layerprobe MARGIN_BOTTOM\n"); return 2; }
    margin_bottom = atoi(argv[1]);
    clock_gettime(CLOCK_MONOTONIC, &t0);
    display = wl_display_connect(NULL);
    if (!display) return 3;
    struct wl_registry *reg = wl_display_get_registry(display);
    wl_registry_add_listener(reg, &reg_listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !compositor || !shm || !shell) return 4;
    surface = wl_compositor_create_surface(compositor);
    layer_surface = zwlr_layer_shell_v1_get_layer_surface(shell, surface, NULL,
        ZWLR_LAYER_SHELL_V1_LAYER_TOP, "occprobe");
    zwlr_layer_surface_v1_add_listener(layer_surface, &ls_listener, NULL);
    zwlr_layer_surface_v1_set_anchor(layer_surface,
        ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM |
        ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT |
        ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT);
    zwlr_layer_surface_v1_set_size(layer_surface, 0, 100);
    zwlr_layer_surface_v1_set_margin(layer_surface, 0, 0, margin_bottom, 0);
    zwlr_layer_surface_v1_set_exclusive_zone(layer_surface, 0);
    zwlr_layer_surface_v1_set_keyboard_interactivity(layer_surface, 0);
    wl_surface_commit(surface);
    wl_display_flush(display);
    long long start = now_ms();
    while (!configured && !closed && now_ms() - start < 5000) {
        if (pump(100) < 0) return 5;
    }
    if (!configured) {
        fprintf(stderr, "PROBE summary margin=%d configured=0 closed=%d\n", margin_bottom, closed);
        return 6;
    }
    while (done_ms[0] == 0 && now_ms() - req_ms[0] < 2000) {
        if (pump(100) < 0) return 5;
    }
    request_frame("second");
    while (done_ms[1] == 0 && now_ms() - req_ms[1] < 3000) {
        if (pump(100) < 0) return 5;
    }
    fprintf(stderr, "PROBE summary margin=%d configured=%d closed=%d "
            "first_done_ms=%lld second_done_ms=%lld t=%lld\n",
            margin_bottom, configured, closed,
            done_ms[0] ? done_ms[0] - req_ms[0] : -1,
            done_ms[1] ? done_ms[1] - req_ms[1] : -1, now_ms());
    return 0;
}
