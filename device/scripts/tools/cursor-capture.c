/* cursor-capture.c — screenshot that *includes the cursor* (T127 G4-a, replaces grim).
 *
 * Why this exists (T127 §3.3 / device/reports/input-sim-feasibility-r77-20261211.md):
 * `grim` uses wlr-screencopy, whose frames never contain the mouse pointer, so every
 * "光标没画在落点上 / hover 没生效 / 拖拽中状态" verdict came back ambiguous. The
 * upstream answer is ext-image-copy-capture: create_session() with the paint_cursors
 * option makes the compositor composite the cursor into the captured buffer
 * (wlroots types/ext_image_capture_source_v1/output.c locks software cursors).
 *
 * Hard rule of this tool: a cursor-less frame is never produced silently.
 *   * paint_cursors is ON unless the caller passes --no-cursors;
 *   * if the compositor refuses that option (protocol error invalid_option) or does
 *     not offer ext-image-copy-capture at all, we exit non-zero and write no file;
 *   * geometry/format constraints that cannot be satisfied are errors, not fallbacks.
 * Silently writing "the screen without the cursor" would make every later verdict
 * ambiguous again (PITFALLS #895: 投递面 + 效果面缺一就 SKIP).
 *
 * Protocols (staging, stable in wayland-protocols 1.47 on this host):
 *   ext-image-capture-source-v1, ext-image-copy-capture-v1
 *
 * Output: PNG (RGBA, zlib) or PAM/P7 (RGBA, no deps) — PAM is what --selftest parses.
 *
 * Exit codes: 0 ok; 2 usage; 3 display connect; 4 missing global; 5 PAINT_CURSORS
 * refused; 6 unusable buffer constraints (no shm format / zero size); 7 capture
 * failed; 8 write failed.
 *
 * build: device/scripts/build-cursor-capture.sh [--cross]   (outputs device/scripts/tools/cursor-capture)
 */
#define _GNU_SOURCE
#include <wayland-client.h>

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <zlib.h>

#include "ext-image-capture-source-v1-client-protocol.h"
#include "ext-image-copy-capture-v1-client-protocol.h"

enum out_format { FMT_PNG = 0, FMT_PAM = 1 };

/* --selftest-only seams. Production runs always pass STUB_NONE; every stub is an
 * *explicit* simulated compositor answer, never a fallback of the real path. */
enum stub_mode { STUB_NONE = 0, STUB_NO_PAINT_CURSORS };

struct capture_req {
	const char *output;  /* NULL until --output is parsed */
	int paint_cursors;      /* 1 unless --no-cursors */
	enum out_format format;
	enum stub_mode stub;
};

struct cap {
	struct wl_display *display;
	struct wl_registry *registry;
	struct wl_output *output;
	struct wl_shm *shm;
	struct ext_output_image_capture_source_manager_v1 *source_mgr;
	struct ext_image_copy_capture_manager_v1 *capture_mgr;

	struct ext_image_capture_source_v1 *source;
	struct ext_image_copy_capture_session_v1 *session;
	struct ext_image_copy_capture_frame_v1 *frame;
	struct wl_shm_pool *pool;
	struct wl_buffer *buffer;
	uint8_t *pixels;
	size_t pixels_len;
	int pool_fd;

	uint32_t width, height;
	uint32_t format;
	int have_size, have_format, have_done;
	uint32_t transform;
	int ready, failed, stopped;
	uint32_t fail_reason;
};

/* ------------------------------------------------------------------ decisions */

static int parse_args(int argc, char **argv, struct capture_req *req,
                      char *err, size_t errlen);
static void usage(FILE *out);

/* Requested create_session options. paint_cursors is mandatory unless the user
 * opted out by hand: this tool's single purpose is the composited cursor. */
static int plan_options(const struct capture_req *req, uint32_t *options,
                        char *err, size_t errlen)
{
	if (req->stub == STUB_NO_PAINT_CURSORS) {
		snprintf(err, errlen,
		         "compositor does not support PAINT_CURSORS (stub: no paint_cursors "
		         "capability); refusing to write a cursor-less image "
		         "(use --no-cursors to accept a grim-equivalent frame)");
		return 5;
	}
	*options = req->paint_cursors
	           ? EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS : 0;
	return 0;
}

/* Map a Wayland protocol error to an explicit exit code + diagnostic. A refusal of
 * paint_cursors (manager error invalid_option) must be reported as such, never
 * degraded into "captured without cursor". */
static int explain_protocol_error(const struct wl_interface *iface, uint32_t code,
                                  char *err, size_t errlen)
{
	if (iface == &ext_image_copy_capture_manager_v1_interface) {
		if (code == EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_ERROR_INVALID_OPTION) {
			snprintf(err, errlen,
			         "compositor rejected the PAINT_CURSORS option "
			         "(ext_image_copy_capture_manager_v1 error invalid_option=%" PRIu32
			         "); no image written", code);
			return 5;
		}
		snprintf(err, errlen,
		         "ext_image_copy_capture_manager_v1 protocol error %" PRIu32
		         "; no image written", code);
		return 4;
	}
	snprintf(err, errlen, "Wayland protocol error %" PRIu32 " on %s; no image written",
	         code, iface ? iface->name : "(unknown)");
	return 7;
}

/* Buffer constraints the compositor advertised. Returns 0 and fills width/height/
 * format, or a hard error: a zero-sized source or a shm format we cannot read must
 * never be papered over (that would hand callers a blank/garbage image). */
static int evaluate_constraints(const struct cap *c, uint32_t *w, uint32_t *h,
                                uint32_t *format, char *err, size_t errlen)
{
	if (!c->have_done) {
		snprintf(err, errlen, "compositor never sent the capture constraint 'done' event");
		return 6;
	}
	if (c->width == 0 || c->height == 0) {
		snprintf(err, errlen,
		         "capture source reports zero size (%" PRIu32 "x%" PRIu32
		         "); refusing to risk an empty image", c->width, c->height);
		return 6;
	}
	if (!c->have_format) {
		snprintf(err, errlen,
		         "compositor advertised no readable shm format for the capture "
		         "(need ARGB8888 or XRGB8888)");
		return 6;
	}
	*w = c->width;
	*h = c->height;
	*format = c->format;
	return 0;
}

/* ------------------------------------------------------------- transform (RGBA) */

/* wl_output_transform: rotate/flip the captured buffer into the upright output
 * image. Encoded as (transpose, flip_x, flip_y) so the mapping has a single
 * spelling; --selftest checks the group property (every transform has an inverse
 * among the eight) rather than restating a hand-copied table.
 * The semantic match against phoc's DSI output (Transform 270) is NOT verified
 * yet ⇒ 未上机 (see device/reports/cursor-capture-g4a-20261212.md). */
struct tf_params { int transpose, flip_x, flip_y; };

static struct tf_params tf_params_of(uint32_t tf)
{
	switch (tf) {
	case WL_OUTPUT_TRANSFORM_90:          return (struct tf_params){ 1, 0, 1 };
	case WL_OUTPUT_TRANSFORM_180:         return (struct tf_params){ 0, 1, 1 };
	case WL_OUTPUT_TRANSFORM_270:         return (struct tf_params){ 1, 1, 0 };
	case WL_OUTPUT_TRANSFORM_FLIPPED:     return (struct tf_params){ 0, 1, 0 };
	case WL_OUTPUT_TRANSFORM_FLIPPED_90:  return (struct tf_params){ 1, 1, 1 };
	case WL_OUTPUT_TRANSFORM_FLIPPED_180: return (struct tf_params){ 0, 0, 1 };
	case WL_OUTPUT_TRANSFORM_FLIPPED_270: return (struct tf_params){ 1, 0, 0 };
	default:                              return (struct tf_params){ 0, 0, 0 };
	}
}

/* Produce a tightly packed RGBA buffer in output orientation. */
static uint8_t *transform_apply(const uint8_t *src, uint32_t sw, uint32_t sh,
                                uint32_t tf, uint32_t *ow, uint32_t *oh)
{
	struct tf_params p = tf_params_of(tf);
	uint32_t w = p.transpose ? sh : sw;
	uint32_t h = p.transpose ? sw : sh;
	uint8_t *dst = malloc((size_t)w * h * 4);

	if (!dst)
		return NULL;
	for (uint32_t dy = 0; dy < h; dy++) {
		for (uint32_t dx = 0; dx < w; dx++) {
			uint32_t sx = p.transpose ? dy : dx;
			uint32_t sy = p.transpose ? dx : dy;
			if (p.flip_x) sx = sw - 1 - sx;
			if (p.flip_y) sy = sh - 1 - sy;
			memcpy(dst + ((size_t)dy * w + dx) * 4,
			       src + ((size_t)sy * sw + sx) * 4, 4);
		}
	}
	*ow = w;
	*oh = h;
	return dst;
}

/* ---------------------------------------------------------------- writers */

static void put_be32(uint8_t *p, uint32_t v)
{
	p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16);
	p[2] = (uint8_t)(v >> 8);  p[3] = (uint8_t)v;
}

static int write_all(int fd, const void *buf, size_t len)
{
	const uint8_t *p = buf;
	while (len) {
		ssize_t n = write(fd, p, len);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			return -1;
		}
		p += n;
		len -= (size_t)n;
	}
	return 0;
}

static int png_chunk(int fd, const char type[4], const uint8_t *data, size_t len)
{
	uint8_t hdr[8], crcb[4];
	uLong crc;

	put_be32(hdr, (uint32_t)len);
	memcpy(hdr + 4, type, 4);
	crc = crc32(0L, (const Bytef *)type, 4);
	if (len)
		crc = crc32(crc, (const Bytef *)data, (uInt)len);
	put_be32(crcb, (uint32_t)crc);
	if (write_all(fd, hdr, 8) < 0)
		return -1;
	if (len && write_all(fd, data, len) < 0)
		return -1;
	return write_all(fd, crcb, 4);
}

/* PNG, 8-bit RGBA (color type 6), filter 0 per row, one IDAT. */
static int png_write(const char *path, const uint8_t *rgba, uint32_t w, uint32_t h)
{
	static const uint8_t sig[8] = { 0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n' };
	size_t raw_len = ((size_t)w * 4 + 1) * h;
	uLongf comp_len;
	uint8_t *raw, *comp, ihdr[13];
	int fd = -1, rc = 0;

	raw = malloc(raw_len);
	comp = malloc(compressBound(raw_len));
	if (!raw || !comp) {
		rc = 8;
		goto out;
	}
	for (uint32_t y = 0; y < h; y++) {
		raw[(size_t)y * (w * 4 + 1)] = 0;
		memcpy(raw + (size_t)y * (w * 4 + 1) + 1, rgba + (size_t)y * w * 4,
		       (size_t)w * 4);
	}
	comp_len = compressBound(raw_len);
	if (compress2(comp, &comp_len, raw, raw_len, 6) != Z_OK) {
		rc = 8;
		goto out;
	}

	fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (fd < 0) {
		rc = 8;
		goto out;
	}
	put_be32(ihdr, w);
	put_be32(ihdr + 4, h);
	ihdr[8] = 8;   /* bit depth */
	ihdr[9] = 6;   /* RGBA */
	ihdr[10] = 0;  /* compression */
	ihdr[11] = 0;  /* filter */
	ihdr[12] = 0;  /* interlace */
	if (write_all(fd, sig, 8) < 0 || png_chunk(fd, "IHDR", ihdr, 13) < 0 ||
	    png_chunk(fd, "IDAT", comp, comp_len) < 0 ||
	    png_chunk(fd, "IEND", NULL, 0) < 0)
		rc = 8;
out:
	if (fd >= 0)
		close(fd);
	free(raw);
	free(comp);
	if (rc == 8)
		unlink(path);
	return rc;
}

/* PAM (P7) RGBA — trivial to re-read in --selftest, no codec dependency. */
static int pam_write(const char *path, const uint8_t *rgba, uint32_t w, uint32_t h)
{
	char hdr[160];
	int n, rc = 0;
	FILE *f;

	f = fopen(path, "wb");
	if (!f)
		return 8;
	n = snprintf(hdr, sizeof hdr,
	             "P7\nWIDTH %" PRIu32 "\nHEIGHT %" PRIu32
	             "\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n", w, h);
	if (n <= 0 || fwrite(hdr, 1, (size_t)n, f) != (size_t)n ||
	    fwrite(rgba, 4, (size_t)w * h, f) != (size_t)w * h)
		rc = 8;
	if (fclose(f) != 0)
		rc = 8;
	if (rc == 8)
		unlink(path);
	return rc;
}

static int image_write(const struct capture_req *req, uint8_t *rgba,
                       uint32_t w, uint32_t h)
{
	return req->format == FMT_PAM ? pam_write(req->output, rgba, w, h)
	                              : png_write(req->output, rgba, w, h);
}

/* ------------------------------------------------------------ wayland client */

static void on_buffer_size(void *data, struct ext_image_copy_capture_session_v1 *s,
                           uint32_t width, uint32_t height)
{
	struct cap *c = data;
	(void)s;
	c->width = width;
	c->height = height;
	c->have_size = 1;
}

static void on_shm_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                          uint32_t format)
{
	struct cap *c = data;
	(void)s;
	/* Prefer alpha; accept XRGB/XBGR too. wlroots advertises the renderer's
	 * preferred read format: GLES2 on Mali/panfrost reports DRM_FORMAT_XBGR8888,
	 * which reaches us as WL_SHM_FORMAT_XBGR8888 (fourcc 'XB24'). */
	if (format == WL_SHM_FORMAT_ARGB8888) {
		c->format = format;
		c->have_format = 1;
	} else if ((format == WL_SHM_FORMAT_XRGB8888 || format == WL_SHM_FORMAT_XBGR8888)
	           && !c->have_format) {
		c->format = format;
		c->have_format = 1;
	}
}

static void on_dmabuf_device(void *data, struct ext_image_copy_capture_session_v1 *s,
                             struct wl_array *device)
{
	(void)data; (void)s; (void)device;
}

static void on_dmabuf_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                             uint32_t format, struct wl_array *modifiers)
{
	(void)data; (void)s; (void)format; (void)modifiers;
}

static void on_session_done(void *data, struct ext_image_copy_capture_session_v1 *s)
{
	struct cap *c = data;
	(void)s;
	c->have_done = 1;
}

static void on_session_stopped(void *data, struct ext_image_copy_capture_session_v1 *s)
{
	struct cap *c = data;
	(void)s;
	c->stopped = 1;
}

static const struct ext_image_copy_capture_session_v1_listener session_listener = {
	.buffer_size = on_buffer_size,
	.shm_format = on_shm_format,
	.dmabuf_device = on_dmabuf_device,
	.dmabuf_format = on_dmabuf_format,
	.done = on_session_done,
	.stopped = on_session_stopped,
};

static void on_frame_transform(void *data, struct ext_image_copy_capture_frame_v1 *f,
                               uint32_t transform)
{
	struct cap *c = data;
	(void)f;
	c->transform = transform;
}

static void on_frame_damage(void *data, struct ext_image_copy_capture_frame_v1 *f,
                            int32_t x, int32_t y, int32_t w, int32_t h)
{
	(void)data; (void)f; (void)x; (void)y; (void)w; (void)h;
}

static void on_frame_presentation_time(void *data,
                                       struct ext_image_copy_capture_frame_v1 *f,
                                       uint32_t hi, uint32_t lo, uint32_t ns)
{
	(void)data; (void)f; (void)hi; (void)lo; (void)ns;
}

static void on_frame_ready(void *data, struct ext_image_copy_capture_frame_v1 *f)
{
	struct cap *c = data;
	(void)f;
	c->ready = 1;
}

static void on_frame_failed(void *data, struct ext_image_copy_capture_frame_v1 *f,
                            uint32_t reason)
{
	struct cap *c = data;
	(void)f;
	c->failed = 1;
	c->fail_reason = reason;
}

static const struct ext_image_copy_capture_frame_v1_listener frame_listener = {
	.transform = on_frame_transform,
	.damage = on_frame_damage,
	.presentation_time = on_frame_presentation_time,
	.ready = on_frame_ready,
	.failed = on_frame_failed,
};

static void on_global(void *data, struct wl_registry *registry, uint32_t name,
                      const char *interface, uint32_t version)
{
	struct cap *c = data;
	(void)version;

	if (strcmp(interface, wl_output_interface.name) == 0) {
		if (!c->output)
			c->output = wl_registry_bind(registry, name, &wl_output_interface, 1);
	} else if (strcmp(interface, wl_shm_interface.name) == 0) {
		c->shm = wl_registry_bind(registry, name, &wl_shm_interface, 1);
	} else if (strcmp(interface, ext_output_image_capture_source_manager_v1_interface.name) == 0) {
		c->source_mgr = wl_registry_bind(registry, name,
		                                 &ext_output_image_capture_source_manager_v1_interface, 1);
	} else if (strcmp(interface, ext_image_copy_capture_manager_v1_interface.name) == 0) {
		c->capture_mgr = wl_registry_bind(registry, name,
		                                  &ext_image_copy_capture_manager_v1_interface, 1);
	}
}

static void on_global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
	(void)data; (void)registry; (void)name;
}

static const struct wl_registry_listener registry_listener = {
	.global = on_global,
	.global_remove = on_global_remove,
};

static int dispatch_until(struct cap *c, int (*done)(const struct cap *),
                          char *err, size_t errlen)
{
	while (!done(c)) {
		if (wl_display_dispatch(c->display) < 0) {
			const struct wl_interface *iface = NULL;
			uint32_t id = 0;
			uint32_t code = wl_display_get_protocol_error(c->display, &iface, &id);
			if (code)
				return explain_protocol_error(iface, code, err, errlen);
			snprintf(err, errlen, "Wayland connection lost: %s", strerror(errno));
			return 7;
		}
	}
	return 0;
}

static int constraints_ready(const struct cap *c) { return c->have_done || c->stopped; }
static int frame_done(const struct cap *c) { return c->ready || c->failed || c->stopped; }

static int make_buffer(struct cap *c, char *err, size_t errlen)
{
	size_t stride = (size_t)c->width * 4;

	c->pixels_len = stride * c->height;
	c->pool_fd = memfd_create("cursor-capture", MFD_CLOEXEC);
	if (c->pool_fd < 0) {
		snprintf(err, errlen, "memfd_create failed: %s", strerror(errno));
		return 8;
	}
	if (ftruncate(c->pool_fd, (off_t)c->pixels_len) < 0) {
		snprintf(err, errlen, "ftruncate(%zu) failed: %s", c->pixels_len, strerror(errno));
		return 8;
	}
	c->pixels = mmap(NULL, c->pixels_len, PROT_READ | PROT_WRITE, MAP_SHARED,
	                 c->pool_fd, 0);
	if (c->pixels == MAP_FAILED) {
		c->pixels = NULL;
		snprintf(err, errlen, "mmap(%zu) failed: %s", c->pixels_len, strerror(errno));
		return 8;
	}
	memset(c->pixels, 0, c->pixels_len);
	c->pool = wl_shm_create_pool(c->shm, c->pool_fd, (int32_t)c->pixels_len);
	if (!c->pool) {
		snprintf(err, errlen, "wl_shm_create_pool failed");
		return 8;
	}
	c->buffer = wl_shm_pool_create_buffer(c->pool, 0, (int32_t)c->width,
	                                      (int32_t)c->height, (int32_t)stride,
	                                      (uint32_t)c->format);
	if (!c->buffer) {
		snprintf(err, errlen, "wl_shm_pool_create_buffer failed");
		return 8;
	}
	return 0;
}

/* Convert the shm ARGB8888/XRGB8888/XBGR8888 pixels to packed RGBA. */
static uint8_t *pixels_to_rgba(const struct cap *c, uint32_t *w, uint32_t *h)
{
	uint8_t *rgba = malloc((size_t)c->width * c->height * 4);
	int has_alpha = c->format == WL_SHM_FORMAT_ARGB8888;
	int xbgr = c->format == WL_SHM_FORMAT_XBGR8888;

	if (!rgba)
		return NULL;
	for (size_t i = 0; i < (size_t)c->width * c->height; i++) {
		const uint8_t *p = c->pixels + i * 4;
		/* ARGB/XRGB: little-endian B,G,R,A/X; XBGR: R,G,B,X. */
		rgba[i * 4 + 0] = xbgr ? p[0] : p[2];         /* R */
		rgba[i * 4 + 1] = p[1];                       /* G */
		rgba[i * 4 + 2] = xbgr ? p[2] : p[0];         /* B */
		rgba[i * 4 + 3] = has_alpha ? p[3] : 0xff;    /* A */
	}
	*w = c->width;
	*h = c->height;
	return rgba;
}

static int capture_run(const struct capture_req *req, char *err, size_t errlen)
{
	struct cap c;
	uint32_t options = 0, w, h, fmt, ow, oh;
	uint8_t *rgba = NULL, *oriented = NULL;
	int rc;

	memset(&c, 0, sizeof c);

	rc = plan_options(req, &options, err, errlen);
	if (rc)
		return rc;

	c.display = wl_display_connect(NULL);
	if (!c.display) {
		snprintf(err, errlen, "cannot connect to a Wayland display (WAYLAND_DISPLAY unset?)");
		return 3;
	}
	c.registry = wl_display_get_registry(c.display);
	wl_registry_add_listener(c.registry, &registry_listener, &c);
	if (wl_display_roundtrip(c.display) < 0) {
		snprintf(err, errlen, "registry roundtrip failed: %s", strerror(errno));
		rc = 4;
		goto out;
	}
	if (!c.capture_mgr || !c.source_mgr || !c.output || !c.shm) {
		snprintf(err, errlen,
		         "compositor lacks: %s%s%s%s(ext-image-copy-capture is wlroots/phoc; "
		         "mutter/GNOME does not implement it) — use grim for cursor-less frames",
		         c.capture_mgr ? "" : "ext_image_copy_capture_manager_v1 ",
		         c.source_mgr ? "" : "ext_output_image_capture_source_manager_v1 ",
		         c.output ? "" : "wl_output ",
		         c.shm ? "" : "wl_shm ");
		rc = 4;
		goto out;
	}

	c.source = ext_output_image_capture_source_manager_v1_create_source(
	               c.source_mgr, c.output);
	if (!c.source) {
		snprintf(err, errlen, "create_source failed");
		rc = 4;
		goto out;
	}
	c.session = ext_image_copy_capture_manager_v1_create_session(
	                c.capture_mgr, c.source, options);
	if (!c.session) {
		snprintf(err, errlen, "create_session failed");
		rc = 5;
		goto out;
	}
	ext_image_copy_capture_session_v1_add_listener(c.session, &session_listener, &c);

	rc = dispatch_until(&c, constraints_ready, err, errlen);
	if (rc)
		goto out;
	if (c.stopped) {
		snprintf(err, errlen, "capture session stopped before constraints were complete");
		rc = 6;
		goto out;
	}
	rc = evaluate_constraints(&c, &w, &h, &fmt, err, errlen);
	if (rc)
		goto out;

	rc = make_buffer(&c, err, errlen);
	if (rc)
		goto out;

	c.frame = ext_image_copy_capture_session_v1_create_frame(c.session);
	if (!c.frame) {
		snprintf(err, errlen, "create_frame failed");
		rc = 7;
		goto out;
	}
	ext_image_copy_capture_frame_v1_add_listener(c.frame, &frame_listener, &c);
	ext_image_copy_capture_frame_v1_attach_buffer(c.frame, c.buffer);
	ext_image_copy_capture_frame_v1_damage_buffer(c.frame, 0, 0, (int32_t)w, (int32_t)h);
	ext_image_copy_capture_frame_v1_capture(c.frame);

	rc = dispatch_until(&c, frame_done, err, errlen);
	if (rc)
		goto out;
	if (c.failed || c.stopped) {
		snprintf(err, errlen, "capture failed (reason=%" PRIu32 "%s)",
		         c.fail_reason, c.stopped ? ", session stopped" : "");
		rc = 7;
		goto out;
	}

	rgba = pixels_to_rgba(&c, &w, &h);
	if (!rgba) {
		snprintf(err, errlen, "out of memory converting %" PRIu32 "x%" PRIu32 " frame", w, h);
		rc = 8;
		goto out;
	}
	oriented = transform_apply(rgba, w, h, c.transform, &ow, &oh);
	if (!oriented) {
		snprintf(err, errlen, "out of memory applying transform %" PRIu32, c.transform);
		rc = 8;
		goto out;
	}
	rc = image_write(req, oriented, ow, oh);
	if (rc == 8)
		snprintf(err, errlen, "cannot write %s: %s", req->output ? req->output : "(no path)",
		         strerror(errno));
out:
	free(rgba);
	free(oriented);
	if (c.pixels)
		munmap(c.pixels, c.pixels_len);
	if (c.pool_fd > 0)
		close(c.pool_fd);
	if (c.display)
		wl_display_disconnect(c.display);
	return rc;
}

/* ---------------------------------------------------------------- selftest */

static int st_pass, st_fail;

static void chk(int cond, const char *name)
{
	printf("  %s  %s\n", cond ? "PASS" : "FAIL", name);
	if (cond)
		st_pass++;
	else
		st_fail++;
}

static char *read_file(const char *path, size_t *len)
{
	FILE *f = fopen(path, "rb");
	char *buf;
	long n;

	if (!f)
		return NULL;
	fseek(f, 0, SEEK_END);
	n = ftell(f);
	fseek(f, 0, SEEK_SET);
	if (n < 0) {
		fclose(f);
		return NULL;
	}
	buf = malloc((size_t)n + 1);
	if (!buf || fread(buf, 1, (size_t)n, f) != (size_t)n) {
		free(buf);
		fclose(f);
		return NULL;
	}
	buf[n] = 0;
	fclose(f);
	if (len)
		*len = (size_t)n;
	return buf;
}

static const char *tmpfile_new(const char *suffix, char *tmpl, size_t len)
{
	snprintf(tmpl, len, "/tmp/cursor-capture-selftest-XXXXXX%s", suffix);
	int fd = mkstemps(tmpl, (int)strlen(suffix));
	if (fd < 0)
		return NULL;
	close(fd);
	return tmpl;
}

/* 4x3 test frame: background (32,16,8,255), plus a 2x1 "cursor blob" at (1,0) of
 * (200,100,50,255). Used to prove the writers preserve the pixels a composited
 * cursor occupies. */
static void fill_test_frame(uint8_t *rgba, uint32_t w, uint32_t h)
{
	for (uint32_t i = 0; i < w * h; i++) {
		rgba[i * 4 + 0] = 32; rgba[i * 4 + 1] = 16;
		rgba[i * 4 + 2] = 8;  rgba[i * 4 + 3] = 255;
	}
	for (uint32_t x = 1; x <= 2; x++) {
		rgba[(0 * w + x) * 4 + 0] = 200;
		rgba[(0 * w + x) * 4 + 1] = 100;
		rgba[(0 * w + x) * 4 + 2] = 50;
	}
}

static void test_png(void)
{
	char tmpl[128];
	const char *path;
	size_t len = 0;
	char *buf;
	uint8_t frame[4 * 3 * 4];
	uint32_t w = 4, h = 3;

	if (!tmpfile_new(".png", tmpl, sizeof tmpl)) {
		chk(0, "png: temp file");
		return;
	}
	path = tmpl;
	fill_test_frame(frame, w, h);
	chk(png_write(path, frame, w, h) == 0, "png: write 4x3 rgba");
	buf = read_file(path, &len);
	chk(buf && len > 60, "png: file non-empty");
	if (!buf) {
		unlink(path);
		return;
	}
	chk(memcmp(buf, "\x89PNG\r\n\x1a\n", 8) == 0, "png: signature");
	/* IHDR follows: len(4) type(4) then width/height */
	chk(len > 33 && memcmp(buf + 12, "IHDR", 4) == 0 &&
	    (uint8_t)buf[16] == 0 && (uint8_t)buf[17] == 0 &&
	    (uint8_t)buf[18] == 0 && (uint8_t)buf[19] == w &&
	    (uint8_t)buf[22] == 0 && (uint8_t)buf[23] == h,
	    "png: IHDR dimensions 4x3");
	/* Recover the raw scanlines from the single IDAT and compare byte for byte. */
	{
		size_t off = 8, idat_off = 0, idat_len = 0;
		uint8_t *raw = malloc(((size_t)w * 4 + 1) * h);
		uLongf raw_len = (uLongf)(((size_t)w * 4 + 1) * h);
		int ok = 0;

		while (off + 8 <= len) {
			uint32_t clen = ((uint8_t)buf[off] << 24) | ((uint8_t)buf[off + 1] << 16) |
			                ((uint8_t)buf[off + 2] << 8) | (uint8_t)buf[off + 3];
			if (memcmp(buf + off + 4, "IDAT", 4) == 0) {
				idat_off = off + 8;
				idat_len = clen;
				break;
			}
			off += 12 + clen;
		}
		if (idat_len && raw &&
		    uncompress(raw, &raw_len, (const Bytef *)buf + idat_off, (uLong)idat_len) == Z_OK &&
		    raw_len == ((size_t)w * 4 + 1) * h) {
			ok = 1;
			for (uint32_t y = 0; y < h && ok; y++) {
				ok = raw[(size_t)y * (w * 4 + 1)] == 0 &&
				     memcmp(raw + (size_t)y * (w * 4 + 1) + 1,
				            frame + (size_t)y * w * 4, (size_t)w * 4) == 0;
			}
		}
		chk(ok, "png: IDAT inflates back to the exact RGBA scanlines");
		free(raw);
	}
	free(buf);
	unlink(path);
}

static void test_pam(void)
{
	char tmpl[128];
	const char *path;
	char *buf;
	size_t len = 0;
	uint8_t frame[4 * 3 * 4];
	const char *hdr_end;

	if (!tmpfile_new(".pam", tmpl, sizeof tmpl)) {
		chk(0, "pam: temp file");
		return;
	}
	path = tmpl;
	fill_test_frame(frame, 4, 3);
	chk(pam_write(path, frame, 4, 3) == 0, "pam: write 4x3 rgba");
	buf = read_file(path, &len);
	chk(buf && strncmp(buf, "P7\nWIDTH 4\nHEIGHT 3\nDEPTH 4\n", 28) == 0,
	    "pam: P7 header carries geometry");
	if (buf) {
		hdr_end = strstr(buf, "ENDHDR\n");
		chk(hdr_end != NULL, "pam: ENDHDR present");
		if (hdr_end) {
			const uint8_t *px = (const uint8_t *)(hdr_end + 7);
			chk(px[0] == 32 && px[1] == 16 && px[2] == 8 && px[3] == 255,
			    "pam: background pixel preserved");
			/* cursor blob at (1,0) and (2,0) must survive the write path */
			chk(px[4 * 1 + 0] == 200 && px[4 * 1 + 1] == 100 && px[4 * 1 + 2] == 50 &&
			    px[4 * 2 + 0] == 200 && px[4 * 2 + 1] == 100 && px[4 * 2 + 2] == 50,
			    "pam: 2x1 cursor blob pixels preserved");
		}
	}
	free(buf);
	unlink(path);
}

static void test_options(void)
{
	struct capture_req req;
	uint32_t opts = 0;
	char err[256] = "";

	memset(&req, 0, sizeof req);
	req.paint_cursors = 1;
	chk(plan_options(&req, &opts, err, sizeof err) == 0 &&
	    opts == EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS,
	    "options: default requests PAINT_CURSORS");
	req.paint_cursors = 0;
	chk(plan_options(&req, &opts, err, sizeof err) == 0 && opts == 0,
	    "options: --no-cursors sends empty option mask");

	/* REQUIRED NEGATIVE (W2): no PAINT_CURSORS support must be an explicit error,
	 * and no image may be produced. */
	err[0] = 0;
	req.paint_cursors = 1;
	req.stub = STUB_NO_PAINT_CURSORS;
	chk(plan_options(&req, &opts, err, sizeof err) == 5 &&
	    strstr(err, "PAINT_CURSORS") != NULL && strstr(err, "cursor-less") != NULL,
	    "negative: missing PAINT_CURSORS fails loudly (rc=5, names the option)");
	err[0] = 0;
	snprintf(err, sizeof err, "NEG-MARK");
	{
		char tmpl[128];
		struct capture_req bad;
		memset(&bad, 0, sizeof bad);
		bad.stub = STUB_NO_PAINT_CURSORS;
		bad.paint_cursors = 1;
		bad.output = tmpfile_new(".png", tmpl, sizeof tmpl);
		unlink(tmpl);  /* capture must not recreate it */
		chk(bad.output && capture_run(&bad, err, sizeof err) == 5 &&
		    access(tmpl, F_OK) != 0,
		    "negative: no image file is written when cursors cannot be painted");
	}
}

static void test_constraints(void)
{
	struct cap c;
	uint32_t w = 0, h = 0, fmt = 0;
	char err[256] = "";

	memset(&c, 0, sizeof c);
	c.have_done = 1;
	c.width = 3040;
	c.height = 1902;
	c.have_format = 1;
	c.format = WL_SHM_FORMAT_XRGB8888;
	chk(evaluate_constraints(&c, &w, &h, &fmt, err, sizeof err) == 0 &&
	    w == 3040 && h == 1902, "constraints: normal source accepted");

	c.width = 0;
	chk(evaluate_constraints(&c, &w, &h, &fmt, err, sizeof err) == 6,
	    "constraints: zero-sized source is a hard error");
	c.width = 3040;
	c.have_format = 0;
	chk(evaluate_constraints(&c, &w, &h, &fmt, err, sizeof err) == 6,
	    "constraints: no readable shm format is a hard error");
	c.have_format = 1;
	c.have_done = 0;
	chk(evaluate_constraints(&c, &w, &h, &fmt, err, sizeof err) == 6,
	    "constraints: missing done event is a hard error");
}

static void test_protocol_error(void)
{
	char err[256] = "";
	chk(explain_protocol_error(&ext_image_copy_capture_manager_v1_interface,
	                           EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_ERROR_INVALID_OPTION,
	                           err, sizeof err) == 5 &&
	    strstr(err, "PAINT_CURSORS") != NULL,
	    "negative: compositor invalid_option => rc=5, names PAINT_CURSORS");
}

static void test_transform(void)
{
	/* 3x2 marker frame: distinct byte in the R channel per pixel */
	uint32_t sw = 3, sh = 2, ow, oh, iw, ih;
	uint8_t src[3 * 2 * 4];
	int dims_ok = 1, inverses_ok = 1, ident_ok = 1;
	uint8_t *out;

	for (int i = 0; i < 3 * 2; i++) {
		src[i * 4 + 0] = (uint8_t)(i + 1);
		src[i * 4 + 1] = (uint8_t)(i * 10 + 2);
		src[i * 4 + 2] = (uint8_t)(i * 10 + 3);
		src[i * 4 + 3] = 255;
	}

	out = transform_apply(src, sw, sh, WL_OUTPUT_TRANSFORM_NORMAL, &ow, &oh);
	ident_ok = out && ow == sw && oh == sh && memcmp(out, src, sizeof src) == 0;
	free(out);
	chk(ident_ok, "transform: normal is identity");

	/* 180 with a 1x4 strip: 1 2 3 4 -> 4 3 2 1 */
	{
		uint8_t strip[4 * 4] = { 1,0,0,255, 2,0,0,255, 3,0,0,255, 4,0,0,255 };
		out = transform_apply(strip, 4, 1, WL_OUTPUT_TRANSFORM_180, &ow, &oh);
		chk(out && ow == 4 && oh == 1 && out[0] == 4 && out[4] == 3 &&
		    out[8] == 2 && out[12] == 1, "transform: 180 reverses the scanline");
		free(out);
	}

	for (uint32_t tf = 0; tf < 8; tf++) {
		uint32_t want_w = (tf == WL_OUTPUT_TRANSFORM_90 || tf == WL_OUTPUT_TRANSFORM_270 ||
		                   tf == WL_OUTPUT_TRANSFORM_FLIPPED_90 ||
		                   tf == WL_OUTPUT_TRANSFORM_FLIPPED_270) ? sh : sw;
		uint32_t want_h = (want_w == sh) ? sw : sh;
		uint8_t *t = transform_apply(src, sw, sh, tf, &ow, &oh);
		int found = 0;
		if (!t || ow != want_w || oh != want_h) {
			dims_ok = 0;
			free(t);
			continue;
		}
		/* group property: within the eight transforms one must undo tf */
		for (uint32_t inv = 0; inv < 8 && !found; inv++) {
			uint8_t *back = transform_apply(t, ow, oh, inv, &iw, &ih);
			if (back && iw == sw && ih == sh && memcmp(back, src, sizeof src) == 0)
				found = 1;
			free(back);
		}
		if (!found)
			inverses_ok = 0;
		free(t);
	}
	chk(dims_ok, "transform: 90/270 (and flipped) swap width and height");
	chk(inverses_ok, "transform: every wl_output_transform is undone by one of the eight");
}

static void test_usage(void)
{
	/* parser contract: -o is mandatory, unknown format is a usage error */
	char err[256] = "";
	struct capture_req req;
	int rc;

	rc = parse_args(2, (char *[]){ "cursor-capture", "--format=bogus" }, &req,
	                err, sizeof err);
	chk(rc == 2, "usage: unknown --format is rejected (rc=2)");
	rc = parse_args(1, (char *[]){ "cursor-capture" }, &req, err, sizeof err);
	chk(rc == 2, "usage: missing --output is rejected (rc=2)");
}

static int selftest(void)
{
	printf("cursor-capture --selftest (no compositor needed; every case calls the\n"
	       "production functions, stubs only replace a compositor's answer)\n");
	test_options();
	test_protocol_error();
	test_constraints();
	test_transform();
	test_png();
	test_pam();
	test_usage();
	printf("selftest: %s (%d passed, %d failed)\n",
	       st_fail == 0 ? "PASS" : "FAIL", st_pass, st_fail);
	if (st_fail == 0)
		printf("note: compositor-side assertion (cursor really composited into the frame)\n"
		       "      is NOT covered here — needs the device window ⇒ 未上机.\n");
	return st_fail == 0 ? 0 : 1;
}

/* ---------------------------------------------------------------------- CLI */

static int parse_args(int argc, char **argv, struct capture_req *req,
                      char *err, size_t errlen)
{
	memset(req, 0, sizeof *req);
	req->paint_cursors = 1;
	req->format = FMT_PNG;

	for (int i = 1; i < argc; i++) {
		const char *a = argv[i];
		if (strcmp(a, "--selftest") == 0) {
			continue;
		} else if (strcmp(a, "-o") == 0 || strcmp(a, "--output") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--output needs a path");
				return 2;
			}
			req->output = argv[i];
		} else if (strncmp(a, "--output=", 9) == 0) {
			req->output = a + 9;
		} else if (strcmp(a, "--format") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--format needs png|pam");
				return 2;
			}
			if (strcmp(argv[i], "png") == 0) {
				req->format = FMT_PNG;
			} else if (strcmp(argv[i], "pam") == 0) {
				req->format = FMT_PAM;
			} else {
				snprintf(err, errlen, "unknown --format '%s' (png|pam)", argv[i]);
				return 2;
			}
		} else if (strncmp(a, "--format=", 9) == 0) {
			const char *v = a + 9;
			if (strcmp(v, "png") == 0) {
				req->format = FMT_PNG;
			} else if (strcmp(v, "pam") == 0) {
				req->format = FMT_PAM;
			} else {
				snprintf(err, errlen, "unknown --format '%s' (png|pam)", v);
				return 2;
			}
		} else if (strcmp(a, "--no-cursors") == 0) {
			req->paint_cursors = 0;
		} else if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) {
			return 1;
		} else {
			snprintf(err, errlen, "unknown argument '%s'", a);
			return 2;
		}
	}
	if (!req->output) {
		snprintf(err, errlen, "--output PATH is required");
		return 2;
	}
	if (req->format == FMT_PNG && strstr(req->output, ".pam")) {
		req->format = FMT_PAM;
	}
	return 0;
}

static void usage(FILE *out)
{
	fprintf(out,
	        "usage: cursor-capture -o PATH [--format png|pam] [--no-cursors]\n"
	        "       cursor-capture --selftest\n"
	        "\n"
	        "Screenshot with the cursor composited in (ext-image-copy-capture +\n"
	        "PAINT_CURSORS), replacing grim for pointer/click/hover evidence.\n"
	        "The cursor is mandatory: --no-cursors is the only way to get a\n"
	        "grim-equivalent frame, and a compositor that cannot paint it is a\n"
	        "hard error (exit 5, no file written).\n"
	        "\n"
	        "exit: 0 ok 1 help 2 usage 3 no display 4 missing protocol\n"
	        "      5 PAINT_CURSORS refused 6 unusable constraints 7 capture failed\n"
	        "      8 write failed\n");
}

int main(int argc, char **argv)
{
	struct capture_req req;
	char err[512] = "";
	int rc;

	for (int i = 1; i < argc; i++)
		if (strcmp(argv[i], "--selftest") == 0)
			return selftest();

	rc = parse_args(argc, argv, &req, err, sizeof err);
	if (rc == 1) {
		usage(stdout);
		return 0;
	}
	if (rc == 2) {
		fprintf(stderr, "cursor-capture: %s\n", err);
		usage(stderr);
		return 2;
	}
	rc = capture_run(&req, err, sizeof err);
	if (rc != 0)
		fprintf(stderr, "cursor-capture: %s\n", err[0] ? err : "failed");
	return rc;
}
