/* jitter-capture.c — 流式 ext-image-copy-capture 帧采集器（App 网格首滑抖动夹具，草案 §3.3）。
 *
 * 为什么需要它（草案 §3.1/§3.2）：设备没有 wf-recorder/kooha；grim 单帧 0.42–0.63 s（~2 fps）⇒
 * 抓不到 6.06 ms（165 Hz）级瞬态。要测「帧间隔」必须有**逐帧 presentation_time 的流式采集**，
 * 唯一在机可行通道 = phoc 已广告的 ext-image-copy-capture（cursor-capture 已真机跑通）。
 *
 * 相对 cursor-capture.c 的增量（**不改** cursor-capture 的「单帧」契约）：
 *   1) 流式：一次 create_session，循环 create_frame→attach_buffer→capture；协议规定同一
 *      session 同时至多一个 frame（wlroots 会发 duplicate_frame 协议错误）⇒ depth 固定 1；
 *   2) 接出 `presentation_time`（cursor-capture 里是空实现）+ 本地 `t_req` / `t_ready`；
 *   3) 每帧写 `frames.tsv`：`idx t_req t_ready t_present w h format mean blackfrac sha256 roi_xywh transform`
 *      （transform 为 wl_output.transform 枚举；w/h 为该帧捕获时的 buffer 尺寸，约束更新会重建池）；
 *   4) 每帧写 64×48 亮度指纹（3072 B，`frames-roi.bin`，沿用 wlr-cap-timeline.c 的做法）；
 *   5) 抽帧落 PAM（无编解码依赖）：首帧 + 「t_ready − t_present > 阈」帧及其后 2 帧（`--dump all` 全落）；
 *   6) `--selftest` 全离线（不连合成器）：sha256 / 指纹 / PAM / presentation_time 换算 / 停止判据 /
 *      选项契约 / `failed` 事件不静默（落 `FAILED <seq> <reason>` 且退出码非零）。
 *
 * 硬规则（沿用 cursor-capture）：**绝不静默产出无 cursor 帧**。`paint_cursors` 默认 ON，合成器拒绝即
 * 非零退出（rc=5）；`--no-cursors` 是唯一放弃光标的显式开关。
 *
 * 性能口径（草案 §3.3 第 4 条；设备是 CPU 软光栅，采集器自己不抢 CPU 才不会冒充产品抖动）：
 *   * 不逐帧 PNG 编码；每帧只做 64×48 中心抽样 + 3072 点统计；
 *   * `--sha` 默认 `fingerprint`（对 3072 B 指纹取 sha256）：整帧原始像素（5.8 Mpx）逐帧 sha256 实测
 *     ~10–50 ms/帧，**采样本会自己造出 >25 ms 间隔**（观察者效应）⇒ 不作默认；`--sha roi|full`
 *     只在确知代价可接受时用，`roi_xywh` 列写实际覆盖范围（默认写 `fp64x48`）。
 *
 * 已知未做（诚实记账，不许当已实现）：
 *   * 「超阈帧的前 2 帧」抽帧（需整帧环形缓冲，未做）⇒ 只落该帧与其后 2 帧；
 *   * 末帧抽帧未做（同上）；
 *   * 画面朝向 = 合成器给的原生 buffer 朝向（不做 wl_output_transform 旋转，省每帧 5.8 Mpx 拷贝；
 *     analyzer 的 scroll 轴自动判定不依赖朝向，`capture-meta.tsv` 里记 `orientation=raw`）；
 *     逐帧 transform 枚举用于解释朝向/ROI，ROI 仍是 raw buffer 像素坐标。
 *
 * build: phosh/scripts/build-jitter-capture.sh [--host|--cross]
 * exit: 0 ok 1 help 2 usage 3 display 4 missing global 5 PAINT_CURSORS refused
 *       6 unusable constraints 7 capture failed 8 write failed
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

#include "ext-image-capture-source-v1-client-protocol.h"
#include "ext-image-copy-capture-v1-client-protocol.h"

#define FP_W 64
#define FP_H 48
#define FP_SIZE (FP_W * FP_H)
#define MAX_DEPTH 4

/* ------------------------------------------------------------- 契约（可单测） */

enum sha_mode { SHA_FINGERPRINT = 0, SHA_ROI = 1, SHA_FULL = 2 };
enum dump_mode { DUMP_NONE = 0, DUMP_FIRST = 1, DUMP_ALL = 2 };

/* --selftest-only seams：生产路径永远是 STUB_NONE。 */
enum stub_mode { STUB_NONE = 0, STUB_NO_PAINT_CURSORS };

struct cap_req {
	char *out_dir;
	double duration;      /* 秒；0 = 只看 --max-frames */
	int max_frames;       /* 0 = 不限 */
	int depth;            /* 协议上限：固定 1（同 session 至多一个 frame） */
	int paint_cursors;    /* 默认 1（硬规则） */
	int dump;             /* enum dump_mode */
	double dump_thr_ms;   /* t_ready−t_present 超此值即抽帧（0=关） */
	int dump_ahead;       /* 超阈帧后再落几帧 */
	int dump_every;       /* >0 = 每 N 帧抽一帧整帧（粗粒度全精度行追踪；默认 0=关） */
	enum sha_mode sha;
	int roi[4];           /* x,y,w,h 或全 0 = 整帧 */
	enum stub_mode stub;
};

static int parse_args(int argc, char **argv, struct cap_req *req, char *err, size_t errlen);

/* create_session 选项：paint_cursors 默认必带，合成器不支持必须显式失败 */
static int plan_options(const struct cap_req *req, uint32_t *options, char *err, size_t errlen)
{
	if (req->stub == STUB_NO_PAINT_CURSORS) {
		snprintf(err, errlen,
		         "compositor does not support PAINT_CURSORS (stub: no paint_cursors "
		         "capability); refusing to record cursor-less frames "
		         "(use --no-cursors to accept grim-equivalent frames)");
		return 5;
	}
	*options = req->paint_cursors
	           ? EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS : 0;
	return 0;
}

/* 停止判据（时间到 或 帧数到）——抽成函数才能离线验边界 */
static int should_stop(double now, double t_start, double duration, int n_frames, int max_frames)
{
	if (max_frames > 0 && n_frames >= max_frames)
		return 1;
	if (duration > 0 && (now - t_start) >= duration)
		return 1;
	return 0;
}

static double present_ns_to_sec(uint32_t hi, uint32_t lo, uint32_t ns)
{
	uint64_t sec = ((uint64_t)hi << 32) | (uint64_t)lo;
	return (double)sec + (double)ns / 1e9;
}

static const char *format_name(uint32_t fmt)
{
	switch (fmt) {
	case WL_SHM_FORMAT_ARGB8888: return "argb8888";
	case WL_SHM_FORMAT_XRGB8888: return "xrgb8888";
	case WL_SHM_FORMAT_XBGR8888: return "xbgr8888";
	default:                     return "other";
	}
}

/* 64×48 单元中心抽样，取 max(R,G,B) 作亮度（同 wlr-cap-timeline.c 指纹口径）。 */
static void fingerprint(const uint8_t *pix, int w, int h, int stride, uint8_t *fp)
{
	for (int gy = 0; gy < FP_H; gy++) {
		int y = (int)(((long)gy * h + h / 2) / FP_H);
		if (y >= h)
			y = h - 1;
		for (int gx = 0; gx < FP_W; gx++) {
			int x = (int)(((long)gx * w + w / 2) / FP_W);
			const uint8_t *q;
			uint8_t v;
			if (x >= w)
				x = w - 1;
			q = pix + (size_t)y * stride + (size_t)x * 4;
			/* shm 32bpp little-endian 的通道顺序是 B,G,R,X 或 R,G,B,X，
			 * 两种字节序下 max(R,G,B) 都等于 max(q[0],q[1],q[2])。 */
			v = q[0] > q[1] ? q[0] : q[1];
			if (q[2] > v)
				v = q[2];
			fp[gy * FP_W + gx] = v;
		}
	}
}

static void fp_stats(const uint8_t *fp, double *mean, double *blackfrac)
{
	double sum = 0;
	int black = 0;
	for (int i = 0; i < FP_SIZE; i++) {
		sum += fp[i];
		if (fp[i] < 8)
			black++;
	}
	*mean = sum / FP_SIZE;
	*blackfrac = (double)black / FP_SIZE;
}

/* ------------------------------------------------------------------ SHA-256 */

struct sha256 {
	uint32_t h[8];
	uint64_t len;
	uint8_t buf[64];
	size_t buflen;
};

static const uint32_t K256[64] = {
	0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
	0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
	0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
	0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
	0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
	0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
	0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
	0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};

static uint32_t rotr32(uint32_t v, int n) { return (v >> n) | (v << (32 - n)); }

static void sha256_block(struct sha256 *s, const uint8_t *p)
{
	uint32_t w[64], a, b, c, d, e, f, g, h;
	for (int i = 0; i < 16; i++)
		w[i] = ((uint32_t)p[i * 4] << 24) | ((uint32_t)p[i * 4 + 1] << 16) |
		       ((uint32_t)p[i * 4 + 2] << 8) | (uint32_t)p[i * 4 + 3];
	for (int i = 16; i < 64; i++) {
		uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
		uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
		w[i] = w[i - 16] + s0 + w[i - 7] + s1;
	}
	a = s->h[0]; b = s->h[1]; c = s->h[2]; d = s->h[3];
	e = s->h[4]; f = s->h[5]; g = s->h[6]; h = s->h[7];
	for (int i = 0; i < 64; i++) {
		uint32_t S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
		uint32_t ch = (e & f) ^ ((~e) & g);
		uint32_t t1 = h + S1 + ch + K256[i] + w[i];
		uint32_t S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
		uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
		uint32_t t2 = S0 + maj;
		h = g; g = f; f = e; e = d + t1;
		d = c; c = b; b = a; a = t1 + t2;
	}
	s->h[0] += a; s->h[1] += b; s->h[2] += c; s->h[3] += d;
	s->h[4] += e; s->h[5] += f; s->h[6] += g; s->h[7] += h;
}

static void sha256_init(struct sha256 *s)
{
	static const uint32_t iv[8] = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
	};
	memcpy(s->h, iv, sizeof iv);
	s->len = 0;
	s->buflen = 0;
}

static void sha256_update(struct sha256 *s, const void *data, size_t len)
{
	const uint8_t *p = data;
	s->len += len;
	while (len) {
		size_t n = 64 - s->buflen;
		if (n > len)
			n = len;
		memcpy(s->buf + s->buflen, p, n);
		s->buflen += n;
		p += n;
		len -= n;
		if (s->buflen == 64) {
			sha256_block(s, s->buf);
			s->buflen = 0;
		}
	}
}

static void sha256_hex(struct sha256 *s, char out[65])
{
	uint64_t bits = s->len * 8;
	uint8_t pad[80];
	size_t padlen = 0, off = 0;

	pad[padlen++] = 0x80;
	while (((s->buflen + padlen) % 64) != 56)
		pad[padlen++] = 0;
	for (int k = 0; k < 8; k++)
		pad[padlen++] = (uint8_t)(bits >> (56 - 8 * k));
	/* 直接灌补位块（不动 len：长度字段用的是原始 bits） */
	while (off < padlen) {
		size_t n = 64 - s->buflen;
		if (n > padlen - off)
			n = padlen - off;
		memcpy(s->buf + s->buflen, pad + off, n);
		s->buflen += n;
		off += n;
		if (s->buflen == 64) {
			sha256_block(s, s->buf);
			s->buflen = 0;
		}
	}
	for (int k = 0; k < 8; k++)
		snprintf(out + k * 8, 9, "%08x", s->h[k]);
	out[64] = 0;
}

static void sha256_str(const void *data, size_t len, char out[65])
{
	struct sha256 s;
	sha256_init(&s);
	sha256_update(&s, data, len);
	sha256_hex(&s, out);
}

/* ------------------------------------------------------------------ I/O 小件 */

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

/* PAM (P7) RGB 落盘：输入是 32bpp shm（LE: B,G,R,X），输出 RGB 三通道。
 * 无编解码依赖；analyzer 的 read_pam() 直接读这种 P7。 */
static int pam_write_rgb(const char *path, const uint8_t *pix, int w, int h, int stride)
{
	char hdr[160];
	int n, rc = 0, fd;
	uint8_t *row;

	fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (fd < 0)
		return 8;
	n = snprintf(hdr, sizeof hdr,
	             "P7\nWIDTH %d\nHEIGHT %d\nDEPTH 3\nMAXVAL 255\nTUPLTYPE RGB\nENDHDR\n", w, h);
	if (n <= 0 || write_all(fd, hdr, (size_t)n) < 0) {
		close(fd);
		unlink(path);
		return 8;
	}
	row = malloc((size_t)w * 3);
	if (!row) {
		close(fd);
		unlink(path);
		return 8;
	}
	for (int y = 0; y < h; y++) {
		const uint8_t *q = pix + (size_t)y * stride;
		for (int x = 0; x < w; x++) {
			row[x * 3 + 0] = q[x * 4 + 2];
			row[x * 3 + 1] = q[x * 4 + 1];
			row[x * 3 + 2] = q[x * 4 + 0];
		}
		if (write_all(fd, row, (size_t)w * 3) < 0) {
			rc = 8;
			break;
		}
	}
	free(row);
	close(fd);
	if (rc == 8)
		unlink(path);
	return rc;
}

/* ------------------------------------------------------------------ 采集状态 */

struct cap;

struct slot {
	struct cap *cap;
	int idx;
	struct ext_image_copy_capture_frame_v1 *frame;
	uint64_t seq;
	double t_req;
	double t_present;
	int have_present;
	double t_ready;
	int failed;
	uint32_t fail_reason;
	uint32_t transform;
	uint32_t cap_w, cap_h, cap_stride;
	size_t cap_offset;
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

	uint32_t width, height, format, transform;
	int have_size, have_format, have_done, stopped;
	uint32_t pool_w, pool_h, pool_format;
	int need_realloc, reallocating;

	uint8_t *pool_map;
	size_t pool_len, slot_len;
	int pool_fd;
	struct wl_shm_pool *pool;
	struct wl_buffer *buffers[MAX_DEPTH];
	struct slot slots[MAX_DEPTH];

	struct cap_req req;
	FILE *tsv;
	FILE *roi_fp;
	FILE *meta;
	uint64_t n_frames;
	uint64_t next_seq;
	int failures;
	int dump_ahead_left;
	double t_start;
	int stop_requested;
};

static double now_mono(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static double uptime_first_field(void)
{
	FILE *f = fopen("/proc/uptime", "r");
	double v = 0;
	if (!f)
		return 0;
	if (fscanf(f, "%lf", &v) != 1)
		v = 0;
	fclose(f);
	return v;
}


static void start_frame(struct cap *c, int i);

/* 一帧收尾：统计 + 落 frames.tsv + 视需抽帧 PAM；随后销毁帧对象并立即补发下一帧。 */
static void slot_finish(struct slot *s)
{
	struct cap *c = s->cap;
	char tpres[32];

	c->n_frames++;
	if (s->failed) {
		c->failures++;
		fprintf(c->tsv, "FAILED %" PRIu64 " %" PRIu32 "\n", s->seq, s->fail_reason);
		fflush(c->tsv);
	} else {
		uint8_t *pix = c->pool_map + s->cap_offset;
		uint8_t fp[FP_SIZE];
		double mean = 0, blackfrac = 0;
		char sha[65];
		char roihdr[64];
		int fw = (int)s->cap_w, fh = (int)s->cap_h;
		int rx = 0, ry = 0, rw = fw, rh = fh;

		fingerprint(pix, fw, fh, (int)s->cap_stride, fp);
		fp_stats(fp, &mean, &blackfrac);
		fwrite(fp, 1, FP_SIZE, c->roi_fp);
		fflush(c->roi_fp);

		if (c->req.roi[2] > 0 && c->req.roi[3] > 0) {
			rx = c->req.roi[0]; ry = c->req.roi[1];
			rw = c->req.roi[2]; rh = c->req.roi[3];
			if (rx < 0) rx = 0;
			if (ry < 0) ry = 0;
			if (rx + rw > fw) rw = fw - rx;
			if (ry + rh > fh) rh = fh - ry;
		}
		if (c->req.sha == SHA_FINGERPRINT) {
			sha256_str(fp, FP_SIZE, sha);
			snprintf(roihdr, sizeof roihdr, "fp%dx%d", FP_W, FP_H);
		} else {
			struct sha256 h;
			sha256_init(&h);
			if (c->req.sha == SHA_FULL) {
				sha256_update(&h, pix, (size_t)fw * 4 * (size_t)fh);
				snprintf(roihdr, sizeof roihdr, "full");
			} else {
				for (int y = ry; y < ry + rh; y++)
					sha256_update(&h, pix + (size_t)y * s->cap_stride + (size_t)rx * 4,
					              (size_t)rw * 4);
				snprintf(roihdr, sizeof roihdr, "%d,%d,%d,%d", rx, ry, rw, rh);
			}
			sha256_hex(&h, sha);
		}
		if (s->have_present)
			snprintf(tpres, sizeof tpres, "%.6f", s->t_present);
		else
			snprintf(tpres, sizeof tpres, "-1");
		fprintf(c->tsv, "%" PRIu64 "\t%.6f\t%.6f\t%s\t%u\t%u\t%s\t%.3f\t%.4f\t%s\t%s\t%u\n",
		        s->seq, s->t_req, s->t_ready, tpres,
		        s->cap_w, s->cap_h, format_name(c->format),
		        mean, blackfrac, sha, roihdr, s->transform);
		fflush(c->tsv);

		if (c->req.dump != DUMP_NONE) {
			int want = 0;
			if (c->req.dump == DUMP_ALL)
				want = 1;
			else if (c->req.dump == DUMP_FIRST && s->seq == 0)
				want = 1;
			if (c->req.dump_every > 0 &&
			    (s->seq % (uint64_t)c->req.dump_every) == 0)
				want = 1;
			if (c->req.dump_thr_ms > 0 && s->have_present &&
			    (s->t_ready - s->t_present) * 1000.0 > c->req.dump_thr_ms)
				c->dump_ahead_left = c->req.dump_ahead;
			if (c->dump_ahead_left > 0) {
				want = 1;
				c->dump_ahead_left--;
			}
			if (want) {
				char path[1024];
				snprintf(path, sizeof path, "%s/frames/%04" PRIu64 ".pam",
				         c->req.out_dir, s->seq);
				if (pam_write_rgb(path, pix, fw, fh, (int)s->cap_stride) == 8)
					fprintf(stderr,
					        "jitter-capture: warn: 写不了 %s: %s\n",
					        path, strerror(errno));
			}
		}
	}

	if (s->frame) {
		ext_image_copy_capture_frame_v1_destroy(s->frame);
		s->frame = NULL;
	}
	s->failed = 0;
	s->have_present = 0;
	s->fail_reason = 0;
	if (!c->stop_requested && !c->stopped && !c->reallocating)
		start_frame(c, s->idx);
}

static void on_frame_transform(void *data, struct ext_image_copy_capture_frame_v1 *f,
                               uint32_t transform)
{
	struct slot *s = data;
	(void)f;
	s->transform = transform;
	s->cap->transform = transform;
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
	struct slot *s = data;
	(void)f;
	s->t_present = present_ns_to_sec(hi, lo, ns);
	s->have_present = 1;
}

static void on_frame_ready(void *data, struct ext_image_copy_capture_frame_v1 *f)
{
	struct slot *s = data;
	(void)f;
	s->t_ready = now_mono();
	slot_finish(s);
}

static void on_frame_failed(void *data, struct ext_image_copy_capture_frame_v1 *f,
                            uint32_t reason)
{
	struct slot *s = data;
	(void)f;
	s->t_ready = now_mono();
	s->failed = 1;
	s->fail_reason = reason;
	slot_finish(s);
}

static const struct ext_image_copy_capture_frame_v1_listener frame_listener = {
	.transform = on_frame_transform,
	.damage = on_frame_damage,
	.presentation_time = on_frame_presentation_time,
	.ready = on_frame_ready,
	.failed = on_frame_failed,
};

static void start_frame(struct cap *c, int i)
{
	struct slot *s = &c->slots[i];

	s->seq = c->next_seq++;
	s->t_req = now_mono();
	s->t_ready = 0;
	s->t_present = 0;
	s->have_present = 0;
	s->failed = 0;
	s->fail_reason = 0;
	s->transform = 0;
	s->cap_w = c->pool_w;
	s->cap_h = c->pool_h;
	s->cap_stride = c->pool_w * 4;
	s->cap_offset = (size_t)i * c->slot_len;
	s->frame = ext_image_copy_capture_session_v1_create_frame(c->session);
	if (!s->frame) {
		fprintf(stderr, "jitter-capture: create_frame failed (slot %d)\n", i);
		return;
	}
	ext_image_copy_capture_frame_v1_add_listener(s->frame, &frame_listener, s);
	ext_image_copy_capture_frame_v1_attach_buffer(s->frame, c->buffers[i]);
	ext_image_copy_capture_frame_v1_damage_buffer(s->frame, 0, 0,
	                                              (int32_t)c->pool_w, (int32_t)c->pool_h);
	ext_image_copy_capture_frame_v1_capture(s->frame);
	wl_display_flush(c->display);
}

static void on_session_buffer_size(void *data, struct ext_image_copy_capture_session_v1 *s,
                                   uint32_t width, uint32_t height)
{
	struct cap *c = data;
	(void)s;
	c->width = width;
	c->height = height;
	c->have_size = 1;
}

static void on_session_shm_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                                  uint32_t format)
{
	struct cap *c = data;
	(void)s;
	if (format == WL_SHM_FORMAT_ARGB8888) {
		c->format = format;
		c->have_format = 1;
	} else if ((format == WL_SHM_FORMAT_XRGB8888 || format == WL_SHM_FORMAT_XBGR8888)
	           && !c->have_format) {
		c->format = format;
		c->have_format = 1;
	}
}

static void on_session_dmabuf_device(void *data, struct ext_image_copy_capture_session_v1 *s,
                                     struct wl_array *device)
{
	(void)data; (void)s; (void)device;
}

static void on_session_dmabuf_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                                     uint32_t format, struct wl_array *modifiers)
{
	(void)data; (void)s; (void)format; (void)modifiers;
}

static void on_session_done(void *data, struct ext_image_copy_capture_session_v1 *s)
{
	struct cap *c = data;
	(void)s;
	c->have_done = 1;
	if (c->pool_w && (c->width != c->pool_w || c->height != c->pool_h ||
	                  c->format != c->pool_format))
		c->need_realloc = 1;
}

static void on_session_stopped(void *data, struct ext_image_copy_capture_session_v1 *s)
{
	struct cap *c = data;
	(void)s;
	c->stopped = 1;
}

static const struct ext_image_copy_capture_session_v1_listener session_listener = {
	.buffer_size = on_session_buffer_size,
	.shm_format = on_session_shm_format,
	.dmabuf_device = on_session_dmabuf_device,
	.dmabuf_format = on_session_dmabuf_format,
	.done = on_session_done,
	.stopped = on_session_stopped,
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

static int explain_protocol_error(struct cap *c, char *err, size_t errlen)
{
	const struct wl_interface *iface = NULL;
	uint32_t id = 0, code = wl_display_get_protocol_error(c->display, &iface, &id);

	if (iface == &ext_image_copy_capture_manager_v1_interface &&
	    code == EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_ERROR_INVALID_OPTION) {
		snprintf(err, errlen,
		         "compositor rejected the PAINT_CURSORS option (invalid_option=%" PRIu32
		         "); refusing to record cursor-less frames", code);
		return 5;
	}
	snprintf(err, errlen, "Wayland protocol error %" PRIu32 " on %s", code,
	         iface ? iface->name : "(unknown)");
	return 7;
}

static int constraints_ready(const struct cap *c) { return c->have_done || c->stopped; }

static int dispatch_until(struct cap *c, int (*done)(const struct cap *),
                          char *err, size_t errlen)
{
	while (!done(c)) {
		if (wl_display_dispatch(c->display) < 0) {
			uint32_t code = wl_display_get_protocol_error(c->display, NULL, NULL);
			if (code)
				return explain_protocol_error(c, err, errlen);
			snprintf(err, errlen, "Wayland connection lost: %s", strerror(errno));
			return 7;
		}
	}
	return 0;
}

static int evaluate_constraints(const struct cap *c, char *err, size_t errlen)
{
	if (!c->have_done) {
		snprintf(err, errlen, "compositor never sent the capture 'done' event");
		return 6;
	}
	if (c->width == 0 || c->height == 0) {
		snprintf(err, errlen, "capture source reports zero size (%ux%u)", c->width, c->height);
		return 6;
	}
	if (!c->have_format) {
		snprintf(err, errlen, "no readable shm format (need ARGB8888/XRGB8888/XBGR8888)");
		return 6;
	}
	return 0;
}

static int alloc_pool(struct cap *c, char *err, size_t errlen)
{
	c->slot_len = (size_t)c->width * 4 * c->height;
	c->pool_len = c->slot_len * (size_t)c->req.depth;
	c->pool_fd = memfd_create("jitter-capture", MFD_CLOEXEC);
	if (c->pool_fd < 0) {
		snprintf(err, errlen, "memfd_create: %s", strerror(errno));
		return 8;
	}
	if (ftruncate(c->pool_fd, (off_t)c->pool_len) < 0) {
		snprintf(err, errlen, "ftruncate(%zu): %s", c->pool_len, strerror(errno));
		return 8;
	}
	c->pool_map = mmap(NULL, c->pool_len, PROT_READ | PROT_WRITE, MAP_SHARED, c->pool_fd, 0);
	if (c->pool_map == MAP_FAILED) {
		c->pool_map = NULL;
		snprintf(err, errlen, "mmap(%zu): %s", c->pool_len, strerror(errno));
		return 8;
	}
	memset(c->pool_map, 0, c->pool_len);
	c->pool = wl_shm_create_pool(c->shm, c->pool_fd, (int32_t)c->pool_len);
	if (!c->pool) {
		snprintf(err, errlen, "wl_shm_create_pool failed");
		return 8;
	}
	for (int i = 0; i < c->req.depth; i++) {
		c->buffers[i] = wl_shm_pool_create_buffer(c->pool, (int32_t)((size_t)i * c->slot_len),
		                                          (int32_t)c->width, (int32_t)c->height,
		                                          (int32_t)(c->width * 4),
		                                          (uint32_t)c->format);
		if (!c->buffers[i]) {
			snprintf(err, errlen, "wl_shm_pool_create_buffer failed (slot %d)", i);
			return 8;
		}
	}
	return 0;
}

static void pool_destroy(struct cap *c)
{
	for (int i = 0; i < MAX_DEPTH; i++) {
		if (c->buffers[i]) {
			wl_buffer_destroy(c->buffers[i]);
			c->buffers[i] = NULL;
		}
	}
	if (c->pool) {
		wl_shm_pool_destroy(c->pool);
		c->pool = NULL;
	}
	if (c->pool_map) {
		munmap(c->pool_map, c->pool_len);
		c->pool_map = NULL;
	}
	if (c->pool_fd > 0) {
		close(c->pool_fd);
		c->pool_fd = 0;
	}
}

static void session_destroy(struct cap *c)
{
	for (int i = 0; i < MAX_DEPTH; i++) {
		if (c->slots[i].frame) {
			ext_image_copy_capture_frame_v1_destroy(c->slots[i].frame);
			c->slots[i].frame = NULL;
		}
	}
	if (c->session) {
		ext_image_copy_capture_session_v1_destroy(c->session);
		c->session = NULL;
	}
	if (c->source) {
		ext_image_capture_source_v1_destroy(c->source);
		c->source = NULL;
	}
	pool_destroy(c);
}

static void close_outputs(struct cap *c)
{
	if (c->tsv) {
		fflush(c->tsv);
		fclose(c->tsv);
		c->tsv = NULL;
	}
	if (c->roi_fp) {
		fflush(c->roi_fp);
		fclose(c->roi_fp);
		c->roi_fp = NULL;
	}
	if (c->meta) {
		fprintf(c->meta, "t_end_mono=%.6f\n", now_mono());
		fprintf(c->meta, "t_end_uptime=%.6f\n", uptime_first_field());
		fprintf(c->meta, "n_frames=%" PRIu64 "\n", c->n_frames);
		fprintf(c->meta, "failures=%d\n", c->failures);
		fprintf(c->meta, "duration_s=%.3f\n", c->req.duration);
		fprintf(c->meta, "depth=%d\n", c->req.depth);
		fprintf(c->meta, "paint_cursors=%d\n", c->req.paint_cursors);
		fprintf(c->meta, "w=%u\nh=%u\nformat=%s\n", c->width, c->height,
		        format_name(c->format));
		fprintf(c->meta, "transform=%u\n", c->transform);
		fprintf(c->meta, "pool_w=%u\npool_h=%u\n", c->pool_w, c->pool_h);
		fprintf(c->meta, "frame_clock=CLOCK_MONOTONIC\n");
		fprintf(c->meta, "presentation_time_source=ext_image_copy_capture_frame_v1.presentation_time\n");
		fprintf(c->meta, "sha_mode=%d\n", (int)c->req.sha);
		fclose(c->meta);
		c->meta = NULL;
	}
}

/* prepare_read / poll / read_events / dispatch_pending —— 带超时，不阻塞在 dispatch 上 */
static int pump(struct cap *c, int timeout_ms)
{
	struct pollfd pfd;

	while (wl_display_prepare_read(c->display) != 0)
		if (wl_display_dispatch_pending(c->display) < 0)
			return -1;
	if (wl_display_flush(c->display) < 0) {
		wl_display_cancel_read(c->display);
		return -1;
	}
	pfd.fd = wl_display_get_fd(c->display);
	pfd.events = POLLIN;
	pfd.revents = 0;
	if (poll(&pfd, 1, timeout_ms) > 0 && (pfd.revents & POLLIN)) {
		if (wl_display_read_events(c->display) < 0)
			return -1;
	} else {
		wl_display_cancel_read(c->display);
	}
	if (wl_display_dispatch_pending(c->display) < 0)
		return -1;
	return 0;
}

static int capture_run(const struct cap_req *req, char *err, size_t errlen)
{
	struct cap c;
	uint32_t options = 0;
	int rc, started = 0;
	char path[1024];

	memset(&c, 0, sizeof c);
	c.req = *req;

	rc = plan_options(req, &options, err, errlen);
	if (rc)
		return rc;

	/* 输出文件先开好（写不了就别费劲连合成器） */
	if (mkdir(req->out_dir, 0755) < 0 && errno != EEXIST) {
		snprintf(err, errlen, "mkdir %.200s: %s", req->out_dir, strerror(errno));
		return 8;
	}
	snprintf(path, sizeof path, "%s/frames", req->out_dir);
	if (mkdir(path, 0755) < 0 && errno != EEXIST) {
		snprintf(err, errlen, "mkdir %.200s: %s", path, strerror(errno));
		return 8;
	}
	snprintf(path, sizeof path, "%s/frames.tsv", req->out_dir);
	c.tsv = fopen(path, "w");
	if (!c.tsv) {
		snprintf(err, errlen, "fopen %.200s: %s", path, strerror(errno));
		return 8;
	}
	fprintf(c.tsv, "idx\tt_req\tt_ready\tt_present\tw\th\tformat\tmean\tblackfrac\t"
	               "sha256\troi_xywh\ttransform\n");
	fflush(c.tsv);
	snprintf(path, sizeof path, "%s/frames-roi.bin", req->out_dir);
	c.roi_fp = fopen(path, "wb");
	if (!c.roi_fp) {
		snprintf(err, errlen, "fopen %.200s: %s", path, strerror(errno));
		close_outputs(&c);
		return 8;
	}
	snprintf(path, sizeof path, "%s/capture-meta.tsv", req->out_dir);
	c.meta = fopen(path, "w");
	if (!c.meta) {
		snprintf(err, errlen, "fopen %.200s: %s", path, strerror(errno));
		close_outputs(&c);
		return 8;
	}
	c.t_start = now_mono();
	fprintf(c.meta, "t_start_mono=%.6f\n", c.t_start);
	fprintf(c.meta, "t_start_uptime=%.6f\n", uptime_first_field());
	fprintf(c.meta, "paint_cursors=%d\n", req->paint_cursors);
	fprintf(c.meta, "orientation=raw\n");
	fflush(c.meta);

	c.display = wl_display_connect(NULL);
	if (!c.display) {
		snprintf(err, errlen, "cannot connect to a Wayland display (WAYLAND_DISPLAY unset?)");
		close_outputs(&c);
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
		         "compositor lacks: %s%s%s%s(ext-image-copy-capture is wlroots/phoc)",
		         c.capture_mgr ? "" : "ext_image_copy_capture_manager_v1 ",
		         c.source_mgr ? "" : "ext_output_image_capture_source_manager_v1 ",
		         c.output ? "" : "wl_output ",
		         c.shm ? "" : "wl_shm ");
		rc = 4;
		goto out;
	}
	c.source = ext_output_image_capture_source_manager_v1_create_source(c.source_mgr, c.output);
	if (!c.source) {
		snprintf(err, errlen, "create_source failed");
		rc = 4;
		goto out;
	}
	c.session = ext_image_copy_capture_manager_v1_create_session(c.capture_mgr, c.source, options);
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
	rc = evaluate_constraints(&c, err, errlen);
	if (rc)
		goto out;
	rc = alloc_pool(&c, err, errlen);
	if (rc)
		goto out;
	c.pool_w = c.width;
	c.pool_h = c.height;
	c.pool_format = c.format;

	started = 1;
	for (int i = 0; i < req->depth; i++) {
		c.slots[i].cap = &c;
		c.slots[i].idx = i;
	}
	for (int i = 0; i < req->depth; i++)
		start_frame(&c, i);

	while (!c.stop_requested) {
		double elapsed;
		int timeout_ms;

		if (should_stop(now_mono(), c.t_start, req->duration, (int)c.n_frames,
		                req->max_frames)) {
			c.stop_requested = 1;
			break;
		}
		elapsed = now_mono() - c.t_start;
		timeout_ms = (req->duration > 0) ? (int)((req->duration - elapsed) * 1000.0) : 200;
		if (timeout_ms > 200)
			timeout_ms = 200;
		if (timeout_ms < 1)
			timeout_ms = 1;
		if (pump(&c, timeout_ms) < 0) {
			uint32_t code = wl_display_get_protocol_error(c.display, NULL, NULL);
			rc = code ? explain_protocol_error(&c, err, errlen) : 7;
			if (rc == 7 && !code)
				snprintf(err, errlen, "Wayland connection lost: %s", strerror(errno));
			goto out;
		}
		if (c.stopped)
			c.stop_requested = 1;
		if (c.need_realloc) {
			int inflight = 0;
			c.reallocating = 1;
			for (int i = 0; i < req->depth; i++)
				if (c.slots[i].frame)
					inflight = 1;
			if (inflight)
				continue;
			pool_destroy(&c);
			c.need_realloc = 0;
			rc = alloc_pool(&c, err, errlen);
			if (rc)
				goto out;
			c.pool_w = c.width;
			c.pool_h = c.height;
			c.pool_format = c.format;
			c.reallocating = 0;
			for (int i = 0; i < req->depth; i++)
				start_frame(&c, i);
		}
	}

	/* 收尾：给在飞帧最多 ~100 ms 落地（丢掉最后 1–2 帧可接受，1.6 s 窗内已有 ≥100 帧） */
	for (int k = 0; k < 5; k++) {
		int inflight = 0;
		for (int i = 0; i < req->depth; i++)
			if (c.slots[i].frame)
				inflight = 1;
		if (!inflight)
			break;
		pump(&c, 20);
	}

	rc = (c.failures > 0) ? 7 : 0;
	if (rc == 7)
		snprintf(err, errlen, "%d capture frame(s) failed (see frames.tsv FAILED lines)",
		         c.failures);

out:
	if (started)
		session_destroy(&c);
	if (c.display) {
		wl_display_flush(c.display);
		wl_display_disconnect(c.display);
	}
	close_outputs(&c);
	return rc;
}

/* ------------------------------------------------------------------ selftest */

static int st_pass, st_fail;

static void chk(int cond, const char *name)
{
	printf("  %s  %s\n", cond ? "PASS" : "FAIL", name);
	if (cond)
		st_pass++;
	else
		st_fail++;
}

static void test_sha256(void)
{
	char hex[65];

	sha256_str("abc", 3, hex);
	chk(strcmp(hex, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") == 0,
	    "sha256: FIPS 向量 \"abc\" 匹配");
	sha256_str("", 0, hex);
	chk(strcmp(hex, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") == 0,
	    "sha256: 空串向量匹配");
	{
		static char buf[1000];
		memset(buf, 'a', sizeof buf);
		sha256_str(buf, sizeof buf, hex);
		chk(strcmp(hex, "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3") == 0,
		    "sha256: 1000×'a' 跨块向量匹配");
	}
	{
		/* 补位边界：55 / 56 / 64 / 119 字节（55=不跨块刚好塞长度，56/64/119 各多一/两块） */
		static char z[119];
		memset(z, 0, sizeof z);
		sha256_str(z, 55, hex);
		chk(strcmp(hex, "02779466cdec163811d078815c633f21901413081449002f24aa3e80f0b88ef7") == 0,
		    "sha256: 55 B 补位边界向量匹配");
		sha256_str(z, 56, hex);
		chk(strcmp(hex, "d4817aa5497628e7c77e6b606107042bbba3130888c5f47a375e6179be789fbb") == 0,
		    "sha256: 56 B 补位边界向量匹配");
		sha256_str(z, 64, hex);
		chk(strcmp(hex, "f5a5fd42d16a20302798ef6ed309979b43003d2320d9f0e8ea9831a92759fb4b") == 0,
		    "sha256: 64 B 整块边界向量匹配");
		sha256_str(z, 119, hex);
		chk(strcmp(hex, "f616b0d54e78571a9611f343c9f8e022e859e920381ab0e4d3da01e193a7bd7e") == 0,
		    "sha256: 119 B 多块边界向量匹配");
		chk(strlen(hex) == 64, "sha256: 摘要长度 64 hex");
	}
}

static void test_fingerprint(void)
{
	int w = 128, h = 96;
	uint8_t *pix = calloc((size_t)w * h, 4);
	uint8_t fp[FP_SIZE];
	double mean = 0, black = 0;

	fingerprint(pix, w, h, w * 4, fp);
	fp_stats(fp, &mean, &black);
	chk(mean == 0.0 && black == 1.0, "fingerprint: 全黑帧 mean=0 blackfrac=1");

	memset(pix, 0x80, (size_t)w * h * 4);
	fingerprint(pix, w, h, w * 4, fp);
	fp_stats(fp, &mean, &black);
	chk(mean > 127.0 && mean < 129.0 && black == 0.0, "fingerprint: 均匀灰 mean≈128");

	memset(pix, 0, (size_t)w * h * 4);
	for (int c = 0; c < 3; c++)
		pix[(1 * w + (w / 2) / FP_W) * 4 + c] = 255;
	fingerprint(pix, w, h, w * 4, fp);
	chk(fp[0] >= 250, "fingerprint: 单元 (0,0) 抽样命中 (w/2/64, h/2/48) 处白点");
	chk(sizeof fp == 3072, "fingerprint: 指纹尺寸 64×48 = 3072 B");
	free(pix);
}

static void test_present_time(void)
{
	double t = present_ns_to_sec(0, 1000, 500000000);
	chk(t > 1000.5 - 1e-9 && t < 1000.5 + 1e-9, "presentation_time: sec_hi/lo+ns → 秒");
	t = present_ns_to_sec(1, 0, 250000000);
	chk(t > 4294967296.25 - 1e-3, "presentation_time: hi 非零（>2^32 s）正确拼接");
}

static void test_should_stop(void)
{
	chk(should_stop(1.6, 0.0, 1.6, 0, 0) == 1, "should_stop: 时间到停");
	chk(should_stop(1.0, 0.0, 1.6, 0, 0) == 0, "should_stop: 窗口未尽不停");
	chk(should_stop(0.1, 0.0, 1.6, 60, 60) == 1, "should_stop: max_frames 到停");
	chk(should_stop(100.0, 0.0, 0.0, 1, 0) == 0, "should_stop: duration=0 ⇒ 只看 max_frames");
}

static void test_pam(void)
{
	char tmpl[] = "/tmp/jitter-capture-selftest-XXXXXX.pam";
	uint8_t pix[2 * 3 * 4];
	char buf[512];
	const char *body = NULL;
	int fd = mkstemps(tmpl, 4), n = 0;
	FILE *f;

	if (fd < 0) {
		chk(0, "pam: 临时文件");
		return;
	}
	close(fd);
	for (int i = 0; i < 2 * 3; i++) {
		pix[i * 4 + 0] = 0x10; pix[i * 4 + 1] = 0x20;
		pix[i * 4 + 2] = 0x30; pix[i * 4 + 3] = 0xff;
	}
	chk(pam_write_rgb(tmpl, pix, 2, 3, 2 * 4) == 0, "pam: 写 2×3 成功");
	f = fopen(tmpl, "rb");
	if (f) {
		n = (int)fread(buf, 1, sizeof buf - 1, f);
		fclose(f);
	}
	if (n > 0)
		buf[n] = 0;
	chk(n > 0 && strncmp(buf, "P7\nWIDTH 2\nHEIGHT 3\nDEPTH 3\nMAXVAL 255\n", 39) == 0,
	    "pam: P7 头带几何");
	if (n > 0)
		body = strstr(buf, "ENDHDR\n");
	chk(body != NULL && (uint8_t)body[7] == 0x30 && (uint8_t)body[8] == 0x20 &&
	    (uint8_t)body[9] == 0x10,
	    "pam: BGR→RGB 字节序正确（R=0x30 G=0x20 B=0x10）");
	unlink(tmpl);
}

static void test_options(void)
{
	struct cap_req req;
	uint32_t opts = 0;
	char err[256] = "";

	memset(&req, 0, sizeof req);
	req.paint_cursors = 1;
	chk(plan_options(&req, &opts, err, sizeof err) == 0 &&
	    opts == EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS,
	    "options: 默认请求 PAINT_CURSORS");
	req.paint_cursors = 0;
	chk(plan_options(&req, &opts, err, sizeof err) == 0 && opts == 0,
	    "options: --no-cursors 发空 option mask");

	err[0] = 0;
	req.paint_cursors = 1;
	req.stub = STUB_NO_PAINT_CURSORS;
	chk(plan_options(&req, &opts, err, sizeof err) == 5 &&
	    strstr(err, "PAINT_CURSORS") != NULL && strstr(err, "cursor-less") != NULL,
	    "negative: 合成器不支持 PAINT_CURSORS 必须 rc=5 并点名");
}

static void test_usage(void)
{
	char err[256] = "";
	struct cap_req req;
	int rc;

	rc = parse_args(1, (char *[]){ "jitter-capture" }, &req, err, sizeof err);
	chk(rc == 2, "usage: 缺 --out-dir 拒绝（rc=2）");
	rc = parse_args(3, (char *[]){ "jitter-capture", "--out-dir", "/tmp/x" }, &req, err,
	                sizeof err);
	chk(rc == 0 && req.duration > 0 && req.depth == 1 &&
	    req.paint_cursors == 1, "usage: 默认 duration/depth/paint_cursors 合法");
	rc = parse_args(4, (char *[]){ "jitter-capture", "--out-dir", "/tmp/x", "--duration", "-1" },
	                &req, err, sizeof err);
	chk(rc == 2, "usage: 负 --duration 拒绝");
	rc = parse_args(5, (char *[]){ "jitter-capture", "--out-dir", "/tmp/x", "--depth", "9" },
	                &req, err, sizeof err);
	chk(rc == 2, "usage: --depth>1 拒绝（协议每 session 至多一帧）");
	rc = parse_args(5, (char *[]){ "jitter-capture", "--out-dir", "/tmp/x", "--depth", "1" },
	                &req, err, sizeof err);
	chk(rc == 0 && req.depth == 1, "usage: 显式 --depth 1 接受");
}

/* failed 事件不静默：走一遍 slot_finish（不连合成器）⇒ 落 `FAILED <seq> <reason>` 且计数 +1 */
static void test_failed_event(void)
{
	char tmpl[] = "/tmp/jitter-capture-selftest-XXXXXX.tsv";
	int fd = mkstemps(tmpl, 4), n = 0;
	struct cap c;
	struct slot s;
	char buf[256];
	FILE *f;

	if (fd < 0) {
		chk(0, "failed: 临时 tsv");
		return;
	}
	memset(&c, 0, sizeof c);
	memset(&s, 0, sizeof s);
	c.tsv = fdopen(fd, "w");
	c.req.dump = DUMP_NONE;
	c.stop_requested = 1;   /* 不补发下一帧（没有合成器） */
	s.cap = &c;
	s.seq = 7;
	s.failed = 1;
	s.fail_reason = 1;      /* buffer_constraints */
	slot_finish(&s);
	fflush(c.tsv);
	fclose(c.tsv);
	f = fopen(tmpl, "rb");
	if (f) {
		n = (int)fread(buf, 1, sizeof buf - 1, f);
		fclose(f);
	}
	if (n > 0)
		buf[n] = 0;
	chk(n > 0 && strcmp(buf, "FAILED 7 1\n") == 0,
	    "negative: failed 帧落 FAILED <seq> <reason> 行");
	chk(c.failures == 1, "negative: failed 帧使 failures 计数 +1（⇒ 退出码非零）");
	chk(s.frame == NULL, "failed: 帧对象已销毁（不泄漏/不重用）");
	unlink(tmpl);
}

static int selftest(void)
{
	printf("jitter-capture --selftest (离线；不连合成器，桩只替换合成器的回答)\n");
	test_sha256();
	test_fingerprint();
	test_present_time();
	test_should_stop();
	test_pam();
	test_options();
	test_usage();
	test_failed_event();
	printf("selftest: %s (%d passed, %d failed)\n", st_fail == 0 ? "PASS" : "FAIL",
	       st_pass, st_fail);
	if (st_fail == 0)
		printf("note: 合成器侧断言（真机帧率 / PAINT_CURSORS 真生效 / 流式时序）不在本自检覆盖\n"
		       "      范围 ⇒ 未上机（需设备窗口，草案 §9 第 2 条）。\n");
	return st_fail == 0 ? 0 : 1;
}

/* ---------------------------------------------------------------------- CLI */

static int parse_args(int argc, char **argv, struct cap_req *req, char *err, size_t errlen)
{
	memset(req, 0, sizeof *req);
	req->duration = 1.6;
	req->depth = 1;
	req->paint_cursors = 1;
	req->dump = DUMP_FIRST;
	req->dump_thr_ms = 25.0;
	req->dump_ahead = 2;
	req->sha = SHA_FINGERPRINT;

	for (int i = 1; i < argc; i++) {
		const char *a = argv[i];
		if (strcmp(a, "--selftest") == 0) {
			continue;
		} else if (strcmp(a, "--out-dir") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--out-dir 需要路径");
				return 2;
			}
			req->out_dir = argv[i];
		} else if (strncmp(a, "--out-dir=", 10) == 0) {
			req->out_dir = (char *)(a + 10);
		} else if (strcmp(a, "--duration") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--duration 需要秒数");
				return 2;
			}
			req->duration = atof(argv[i]);
			if (req->duration < 0) {
				snprintf(err, errlen, "--duration 必须 ≥ 0（收到 %s）", argv[i]);
				return 2;
			}
		} else if (strcmp(a, "--max-frames") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--max-frames 需要整数");
				return 2;
			}
			req->max_frames = atoi(argv[i]);
		} else if (strcmp(a, "--depth") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--depth 只支持 1（同 session 至多一个 frame）");
				return 2;
			}
			req->depth = atoi(argv[i]);
			if (req->depth != 1) {
				snprintf(err, errlen,
				         "--depth 只支持 1（ext-image-copy-capture 同 session 至多一个 frame；收到 %s）",
				         argv[i]);
				return 2;
			}
		} else if (strcmp(a, "--roi") == 0) {
			if (++i >= argc ||
			    sscanf(argv[i], "%d,%d,%d,%d", &req->roi[0], &req->roi[1],
			           &req->roi[2], &req->roi[3]) != 4) {
				snprintf(err, errlen, "--roi 形如 x,y,w,h");
				return 2;
			}
		} else if (strcmp(a, "--sha") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--sha 需要 fingerprint|roi|full");
				return 2;
			}
			if (strcmp(argv[i], "fingerprint") == 0)
				req->sha = SHA_FINGERPRINT;
			else if (strcmp(argv[i], "roi") == 0)
				req->sha = SHA_ROI;
			else if (strcmp(argv[i], "full") == 0)
				req->sha = SHA_FULL;
			else {
				snprintf(err, errlen, "未知 --sha '%s'", argv[i]);
				return 2;
			}
		} else if (strcmp(a, "--dump") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--dump 需要 first|all|none");
				return 2;
			}
			if (strcmp(argv[i], "first") == 0)
				req->dump = DUMP_FIRST;
			else if (strcmp(argv[i], "all") == 0)
				req->dump = DUMP_ALL;
			else if (strcmp(argv[i], "none") == 0)
				req->dump = DUMP_NONE;
			else {
				snprintf(err, errlen, "未知 --dump '%s'", argv[i]);
				return 2;
			}
		} else if (strcmp(a, "--dump-threshold-ms") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--dump-threshold-ms 需要毫秒");
				return 2;
			}
			req->dump_thr_ms = atof(argv[i]);
		} else if (strcmp(a, "--dump-every") == 0) {
			if (++i >= argc) {
				snprintf(err, errlen, "--dump-every 需要 N（0=关）");
				return 2;
			}
			req->dump_every = atoi(argv[i]);
			if (req->dump_every < 0) {
				snprintf(err, errlen, "--dump-every 必须 ≥ 0");
				return 2;
			}
		} else if (strcmp(a, "--no-cursors") == 0) {
			req->paint_cursors = 0;
		} else if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) {
			return 1;
		} else {
			snprintf(err, errlen, "未知参数 '%s'", a);
			return 2;
		}
	}
	if (!req->out_dir) {
		snprintf(err, errlen, "--out-dir DIR 必填");
		return 2;
	}
	return 0;
}

static void usage(FILE *out)
{
	fprintf(out,
	        "usage: jitter-capture --out-dir DIR [--duration SEC] [--max-frames N]\n"
	        "                      [--depth 1] [--roi x,y,w,h] [--sha fingerprint|roi|full]\n"
	        "                      [--dump first|all|none] [--dump-threshold-ms MS] [--dump-every N]\n"
	        "                      [--no-cursors]\n"
	        "       jitter-capture --selftest\n"
	        "\n"
	        "流式 ext-image-copy-capture 帧采集（App 网格首滑抖动夹具草案 §3.3）。写：\n"
	        "  DIR/frames.tsv        idx t_req t_ready t_present w h format mean blackfrac sha256 roi_xywh transform\n"
	        "  DIR/frames-roi.bin    每帧 64×48 亮度指纹（3072 B/帧）\n"
	        "  DIR/frames/NNNN.pam   抽帧（首帧 + t_ready−t_present>阈帧及其后 2 帧 + --dump-every N）\n"
	        "  DIR/capture-meta.tsv  时钟对齐（t_start_mono / t_start_uptime）与参数\n"
	        "\n"
	        "光标硬规则：paint_cursors 默认 ON；合成器拒绝 ⇒ rc=5 且不写帧（--no-cursors 才放弃）。\n"
	        "exit: 0 ok 1 help 2 usage 3 display 4 missing global 5 PAINT_CURSORS refused\n"
	        "      6 unusable constraints 7 capture failed 8 write failed\n");
}

int main(int argc, char **argv)
{
	struct cap_req req;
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
		fprintf(stderr, "jitter-capture: %s\n", err);
		usage(stderr);
		return 2;
	}
	rc = capture_run(&req, err, sizeof err);
	if (rc != 0)
		fprintf(stderr, "jitter-capture: %s\n", err[0] ? err : "failed");
	return rc;
}
