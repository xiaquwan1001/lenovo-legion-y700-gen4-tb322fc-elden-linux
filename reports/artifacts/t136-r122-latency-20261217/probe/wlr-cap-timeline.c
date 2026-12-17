/*
 * wlr-cap-timeline.c — persistent wlr-screencopy capture probe for the T136
 * rotation-latency A/B (r122 lane F).
 *
 * Issues capture_output back-to-back on the (single) output and records, for
 * every presented frame, the CLOCK_MONOTONIC request/receipt time and the
 * presentation timestamp carried in zwlr_screencopy_frame_v1.ready, plus a
 * 64x48 max-channel brightness fingerprint (3072 bytes per frame, written to
 * the .fp file in sequence order) and mean/black fractions.
 *
 * Compile on device: gcc -O2 -o wlr-cap-timeline wlr-cap-timeline.c \
 *   wlr-screencopy-protocol.c -lwayland-client
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "wlr-screencopy-client.h"

#define GRID_W 64
#define GRID_H 48
#define FP_SIZE (GRID_W * GRID_H)
#define SHM_SIZE (32u * 1024 * 1024)

static struct wl_display *display;
static struct wl_shm *shm;
static struct wl_output *output;
static struct zwlr_screencopy_manager_v1 *mgr;
static struct wl_shm_pool *pool;
static unsigned char *map;
static FILE *logfp;
static FILE *fpf;
static uint64_t seq;

static double
mono_now (void)
{
  struct timespec ts;

  clock_gettime (CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

struct capframe {
  struct zwlr_screencopy_frame_v1 *frame;
  struct wl_buffer *buf;
  uint32_t fmt, w, h, stride;
  double t_req;
  uint64_t seq;
};

static struct capframe curframe;
static const struct zwlr_screencopy_frame_v1_listener frame_listener;

static void
start_frame (void)
{
  memset (&curframe, 0, sizeof curframe);
  curframe.seq = seq;
  curframe.t_req = mono_now ();
  curframe.frame = zwlr_screencopy_manager_v1_capture_output (mgr, 0, output);
  zwlr_screencopy_frame_v1_add_listener (curframe.frame, &frame_listener, &curframe);
  wl_display_flush (display);
}

static void
frame_handle_buffer (void *data, struct zwlr_screencopy_frame_v1 *frame,
                     uint32_t format, uint32_t width, uint32_t height,
                     uint32_t stride)
{
  struct capframe *cf = data;
  size_t need = (size_t)stride * height;

  cf->fmt = format;
  cf->w = width;
  cf->h = height;
  cf->stride = stride;
  if (need > SHM_SIZE) {
    fprintf (logfp, "FAILED %llu too-big %zu\n", (unsigned long long)cf->seq, need);
    fflush (logfp);
    exit (2);
  }
  cf->buf = wl_shm_pool_create_buffer (pool, 0, width, height, stride, format);
  zwlr_screencopy_frame_v1_copy (frame, cf->buf);
}

static void
frame_handle_flags (void *data, struct zwlr_screencopy_frame_v1 *frame, uint32_t flags)
{
  (void)data; (void)frame; (void)flags;
}

static void
frame_handle_ready (void *data, struct zwlr_screencopy_frame_v1 *frame,
                    uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec)
{
  struct capframe *cf = data;
  double t_recv = mono_now ();
  uint64_t sec = ((uint64_t)sec_hi << 32) | sec_lo;
  double ready_ts = (double)sec + (double)nsec / 1e9;
  uint8_t fp[FP_SIZE];
  unsigned long sum = 0, black = 0;
  int fw = cf->w, fh = cf->h;

  for (int gy = 0; gy < GRID_H; gy++) {
    int y = (int)(((long)gy * fh + fh / 2) / GRID_H);
    if (y >= fh)
      y = fh - 1;
    for (int gx = 0; gx < GRID_W; gx++) {
      int x = (int)(((long)gx * fw + fw / 2) / GRID_W);
      uint8_t b, g, r, v;
      const uint8_t *q;
      if (x >= fw)
        x = fw - 1;
      q = map + (size_t)y * cf->stride + (size_t)x * 4;
      b = q[0]; g = q[1]; r = q[2];
      v = r > g ? r : g;
      if (b > v)
        v = b;
      fp[gy * GRID_W + gx] = v;
      sum += v;
      if (v < 8)
        black++;
    }
  }
  fwrite (fp, 1, FP_SIZE, fpf);
  fflush (fpf);
  fprintf (logfp, "FRAME %llu %.6f %.6f %.6f %u %u %u %u %.3f %.4f\n",
           (unsigned long long)cf->seq, cf->t_req, t_recv, ready_ts,
           cf->w, cf->h, cf->fmt, cf->stride,
           (double)sum / FP_SIZE, (double)black / FP_SIZE);
  fflush (logfp);

  if (cf->buf)
    wl_buffer_destroy (cf->buf);
  zwlr_screencopy_frame_v1_destroy (frame);
  cf->buf = NULL;
  cf->frame = NULL;
  seq++;
  start_frame ();
}

static void
frame_handle_failed (void *data, struct zwlr_screencopy_frame_v1 *frame)
{
  struct capframe *cf = data;

  fprintf (logfp, "FAILED %llu %.6f %.6f\n", (unsigned long long)cf->seq,
           cf->t_req, mono_now ());
  fflush (logfp);
  if (cf->buf)
    wl_buffer_destroy (cf->buf);
  zwlr_screencopy_frame_v1_destroy (frame);
  cf->buf = NULL;
  cf->frame = NULL;
  usleep (20000);
  seq++;
  start_frame ();
}

static const struct zwlr_screencopy_frame_v1_listener frame_listener = {
  .buffer = frame_handle_buffer,
  .flags = frame_handle_flags,
  .ready = frame_handle_ready,
  .failed = frame_handle_failed,
};

static void
output_handle_geometry (void *data, struct wl_output *o, int32_t x, int32_t y,
                        int32_t pw, int32_t ph, int32_t subpixel,
                        const char *make, const char *model, int32_t transform)
{
  (void)data; (void)o; (void)x; (void)y; (void)pw; (void)ph;
  (void)subpixel; (void)make; (void)model; (void)transform;
}

static void
output_handle_mode (void *data, struct wl_output *o, uint32_t flags,
                    int32_t w, int32_t h, int32_t refresh)
{
  (void)data; (void)o; (void)flags; (void)w; (void)h; (void)refresh;
}

static void
output_handle_done (void *data, struct wl_output *o)
{
  (void)data; (void)o;
}

static void
output_handle_scale (void *data, struct wl_output *o, int32_t factor)
{
  (void)data; (void)o; (void)factor;
}

static const struct wl_output_listener output_listener = {
  .geometry = output_handle_geometry,
  .mode = output_handle_mode,
  .done = output_handle_done,
  .scale = output_handle_scale,
};

static void
reg_handle_global (void *data, struct wl_registry *reg, uint32_t name,
                   const char *iface, uint32_t version)
{
  (void)data; (void)version;
  if (strcmp (iface, wl_shm_interface.name) == 0) {
    if (!shm)
      shm = wl_registry_bind (reg, name, &wl_shm_interface, 1);
  } else if (strcmp (iface, wl_output_interface.name) == 0) {
    if (!output)
      output = wl_registry_bind (reg, name, &wl_output_interface, 1);
  } else if (strcmp (iface, zwlr_screencopy_manager_v1_interface.name) == 0) {
    if (!mgr)
      mgr = wl_registry_bind (reg, name, &zwlr_screencopy_manager_v1_interface, 1);
  }
}

static void
reg_handle_global_remove (void *data, struct wl_registry *reg, uint32_t name)
{
  (void)data; (void)reg; (void)name;
}

static const struct wl_registry_listener reg_listener = {
  .global = reg_handle_global,
  .global_remove = reg_handle_global_remove,
};

int
main (int argc, char **argv)
{
  struct wl_registry *reg;
  int shm_fd;

  if (argc < 3) {
    fprintf (stderr, "usage: %s out.log out.fp\n", argv[0]);
    return 2;
  }
  logfp = fopen (argv[1], "w");
  fpf = fopen (argv[2], "wb");
  if (!logfp || !fpf) {
    perror ("fopen");
    return 2;
  }
  display = wl_display_connect (NULL);
  if (!display) {
    fprintf (stderr, "wl_display_connect failed: %s\n", strerror (errno));
    return 1;
  }
  reg = wl_display_get_registry (display);
  wl_registry_add_listener (reg, &reg_listener, NULL);
  wl_display_roundtrip (display);
  wl_display_roundtrip (display);
  if (!shm || !output || !mgr) {
    fprintf (stderr, "missing globals shm=%p output=%p mgr=%p\n",
             (void *)shm, (void *)output, (void *)mgr);
    return 1;
  }
  wl_output_add_listener (output, &output_listener, NULL);

  shm_fd = memfd_create ("r122cap", MFD_CLOEXEC);
  if (shm_fd < 0) {
    perror ("memfd_create");
    return 1;
  }
  if (ftruncate (shm_fd, SHM_SIZE) < 0) {
    perror ("ftruncate");
    return 1;
  }
  map = mmap (NULL, SHM_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, shm_fd, 0);
  if (map == MAP_FAILED) {
    perror ("mmap");
    return 1;
  }
  pool = wl_shm_create_pool (shm, shm_fd, SHM_SIZE);

  fprintf (logfp, "START %.6f pid=%d\n", mono_now (), (int)getpid ());
  fflush (logfp);
  start_frame ();
  while (wl_display_dispatch (display) != -1)
    ;
  return 0;
}
