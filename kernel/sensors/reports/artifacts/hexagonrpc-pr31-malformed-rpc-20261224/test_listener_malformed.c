/*
 * test_listener_malformed.c - standalone harness for the hexagonrpc PR #31
 * listener malformed-RPC paths.
 *
 * This file is NOT part of the upstream hexagonrpc worktree.  It is compiled
 * against the unmodified 72e90cb sources:
 *
 *   hexagonrpcd/listener.c
 *   hexagonrpcd/iobuffer.c
 *   hexagonrpcd/interface/adsp_listener.c   (method definitions only)
 *   hexagonrpcd/interface/apps_std.c         (method definitions only)
 *
 * and provides a stub hexagonrpc() transport instead of /dev/fastrpc-adsp, so
 * run_fastrpc_listener() can be driven with crafted FastRPC requests on a
 * device without touching the running daemon or the DSP.
 *
 * Modes (argv[1]):
 *   main          deterministic malformed-RPC matrix (exit 0 on all checks)
 *   nin0          probe: n_in=0 for a method whose def expects arguments
 *   outbuf-short  probe: n_out=1 for a def that needs prim + OUT_BLOB_SEQ
 */

#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <libhexagonrpc/error.h>
#include <libhexagonrpc/hexagonrpc.h>

#include "interface/adsp_listener.h"
#include "interface/apps_std.h"
#include "iobuffer.h"
#include "listener.h"

/* ------------------------------------------------------------------ */
/* scripted transport                                                  */

#define MAX_STEPS 32
#define MAX_REPLIES MAX_STEPS
#define INBUFS_MAX (512 * 1024)

struct step {
	const char *name;
	uint32_t handle;
	uint32_t sc;
	size_t inbufs_len;
	unsigned char *inbufs;
	uint32_t want_result;
	uint8_t want_out_count;
	size_t want_sizes[4];
	uint8_t want_out0_kind; /* 0 none, 1 zero-filled, 2 impl marker */
	uint8_t want_out1_kind; /* 0 none, 1 zero-filled, 2 impl fill 0x41 */
	bool want_impl_called;
};

struct reply {
	uint32_t result;
	uint32_t outbufs_len;
	unsigned char *outbufs;
};

static struct step *g_steps;
static size_t g_n_steps;
static size_t g_next_step; /* index of the next request to hand out */
static bool g_terminal_sent;
static size_t g_n_replies;
static struct reply g_replies[MAX_REPLIES];
static int g_init_calls;
static int g_impl_calls;
static uint8_t g_impl_out_count;

static void put_u32(unsigned char *p, uint32_t v)
{
	p[0] = (unsigned char) (v & 0xff);
	p[1] = (unsigned char) ((v >> 8) & 0xff);
	p[2] = (unsigned char) ((v >> 16) & 0xff);
	p[3] = (unsigned char) ((v >> 24) & 0xff);
}

static void record_reply(uint32_t result, uint32_t outbufs_len, const void *outbufs)
{
	struct reply *r;

	if (g_next_step == 0 || g_next_step > g_n_steps)
		return;
	if (g_n_replies >= MAX_REPLIES)
		return;

	r = &g_replies[g_n_replies++];
	r->result = result;
	r->outbufs_len = outbufs_len;
	r->outbufs = NULL;
	if (outbufs_len && outbufs != NULL) {
		r->outbufs = malloc(outbufs_len);
		if (r->outbufs != NULL)
			memcpy(r->outbufs, outbufs, outbufs_len);
	}
}

/*
 * Stub transport.  run_fastrpc_listener() calls adsp_listener_init2() once and
 * then adsp_listener_next2() for every iteration.  For next2 the listener
 * first passes the reply of the previous request, then receives the next
 * request in the out arguments.
 */
int hexagonrpc(const struct hrpc_method_def_interp4 *def,
	       int fd, uint32_t handle, ...)
{
	va_list ap;
	uint32_t ret_rctx, ret_res, ret_out_len;
	const void *ret_out;
	uint32_t *rctx_out, *handle_out, *sc_out, *inbufs_len_out;
	uint32_t inbufs_size;
	char *inbufs;

	(void) fd;
	(void) handle;

	va_start(ap, handle);

	if (def == &adsp_listener_init2_def) {
		va_end(ap);
		g_init_calls++;
		return 0;
	}

	if (def != &adsp_listener_next2_def) {
		va_end(ap);
		fprintf(stderr, "stub: unexpected method def %p\n", (const void *) def);
		return -1;
	}

	ret_rctx = va_arg(ap, uint32_t);
	ret_res = va_arg(ap, uint32_t);
	ret_out_len = va_arg(ap, uint32_t);
	ret_out = va_arg(ap, const void *);
	rctx_out = va_arg(ap, uint32_t *);
	handle_out = va_arg(ap, uint32_t *);
	sc_out = va_arg(ap, uint32_t *);
	inbufs_len_out = va_arg(ap, uint32_t *);
	inbufs_size = va_arg(ap, uint32_t);
	inbufs = va_arg(ap, char *);
	va_end(ap);

	(void) ret_rctx;
	record_reply(ret_res, ret_out_len, ret_out);

	if (g_next_step < g_n_steps) {
		struct step *st = &g_steps[g_next_step++];

		if (st->inbufs_len > inbufs_size) {
			fprintf(stderr, "stub: step %s encoded inbufs too large\n", st->name);
			return 1;
		}
		*rctx_out = 0x1000;
		*handle_out = st->handle;
		*sc_out = st->sc;
		if (st->inbufs_len)
			memcpy(inbufs, st->inbufs, st->inbufs_len);
		*inbufs_len_out = (uint32_t) st->inbufs_len;
		g_impl_out_count = (uint8_t) st->want_out_count;
		return 0;
	}

	if (!g_terminal_sent) {
		g_terminal_sent = true;
		*rctx_out = 0x1001;
		*handle_out = 0;
		*sc_out = REMOTE_SCALARS_MAKE(0, 0, 0);
		*inbufs_len_out = INBUFS_MAX + 1; /* forces the fatal oversize exit */
		return 0;
	}

	/* Not reached: the listener stops after the oversize buffer. */
	return 1;
}

/* ------------------------------------------------------------------ */
/* test interface: positions match the real apps_std procs table        */

static uint32_t stub_impl(void *data, const struct fastrpc_io_buffer *inbufs,
			  struct fastrpc_io_buffer *outbufs)
{
	size_t i;

	(void) data;
	(void) inbufs;
	g_impl_calls++;

	for (i = 0; i < g_impl_out_count; i++) {
		if (outbufs == NULL || outbufs[i].p == NULL || outbufs[i].s == 0)
			continue;
		if (i == 0 && outbufs[i].s >= 4) {
			unsigned char m[4];

			put_u32(m, 0xA1B2C3D4u);
			memcpy(outbufs[i].p, m, 4);
		} else if (i > 0) {
			memset(outbufs[i].p, 0x41, outbufs[i].s);
		}
	}

	return AEE_SUCCESS;
}

static const struct fastrpc_function_impl test_procs[37] = {
	[0] = { .def = NULL, .impl = stub_impl },
	[3] = { .def = &apps_std_fclose_def, .impl = stub_impl },
	[4] = { .def = &apps_std_fread_def, .impl = stub_impl },
	[5] = { .def = &apps_std_fwrite_def, .impl = stub_impl },
	[7] = { .def = &apps_std_fwrite_def, .impl = NULL },
	[24] = { .def = &apps_std_fremove_def, .impl = stub_impl },
	[31] = { .def = &apps_std_stat_def, .impl = stub_impl },
	[33] = { .def = &apps_std_frename_def, .impl = stub_impl },
	[34] = { .def = &apps_std_fopen_fd_def, .impl = stub_impl },
	[36] = { .def = &apps_std_fopen_with_env_fd_def, .impl = stub_impl },
};

static const struct fastrpc_interface test_iface = {
	.name = "test",
	.data = NULL,
	.n_procs = HRPC_ARRAY_SIZE(test_procs),
	.procs = test_procs,
};

static struct fastrpc_interface *test_ifaces[1] = {
	(struct fastrpc_interface *) &test_iface,
};

/* ------------------------------------------------------------------ */
/* helpers                                                             */

static void set_inbufs(struct step *st, size_t n,
		       const size_t *sizes, const void *const *datas)
{
	struct fastrpc_io_buffer bufs[8];
	size_t i;

	if (n > HRPC_ARRAY_SIZE(bufs)) {
		fprintf(stderr, "set_inbufs: too many buffers\n");
		exit(2);
	}
	for (i = 0; i < n; i++) {
		bufs[i].s = sizes[i];
		bufs[i].p = (void *) datas[i];
	}

	st->inbufs_len = outbufs_calculate_size(n, bufs);
	st->inbufs = NULL;
	if (st->inbufs_len) {
		st->inbufs = malloc(st->inbufs_len);
		if (st->inbufs == NULL) {
			fprintf(stderr, "set_inbufs: out of memory\n");
			exit(2);
		}
		outbufs_encode(n, bufs, st->inbufs);
	}
}

/* Mirror outbufs_encode()'s layout and report the parsed outbuf data. */
struct parsed_out {
	size_t sizes[4];
	const unsigned char *data[4];
	size_t written; /* offset after the last byte actually written */
};

static int parse_outbufs(uint8_t n, const unsigned char *buf, size_t len,
			 struct parsed_out *po)
{
	size_t off = 0, align = 0, zero, i;
	uint32_t size;

	memset(po, 0, sizeof(*po));
	for (i = 0; i < n; i++) {
		if (i >= 4 || off + 4 > len)
			return -1;
		size = (uint32_t) buf[off] | ((uint32_t) buf[off + 1] << 8) |
		       ((uint32_t) buf[off + 2] << 16) | ((uint32_t) buf[off + 3] << 24);
		off += 4;
		align = (align + 4) & 7;
		po->sizes[i] = size;
		if (size) {
			zero = align ? 8 - align : 0;
			if (off + zero + size > len)
				return -1;
			po->data[i] = buf + off + zero;
			off += zero + size;
			align = (align + zero + size) & 7;
		} else {
			po->data[i] = NULL;
		}
	}
	po->written = off;
	return 0;
}

static int check_reply(const struct step *st, const struct reply *r,
		       struct parsed_out *po)
{
	struct fastrpc_io_buffer exp[4];
	size_t exp_len, i;
	int ok = 1;

	exp_len = 0;
	for (i = 0; i < 4; i++) {
		exp[i].s = i < st->want_out_count ? st->want_sizes[i] : 0;
		exp[i].p = NULL;
	}
	exp_len = outbufs_calculate_size(st->want_out_count, exp);

	if (r->result != st->want_result) {
		printf("FAIL %s: result=%u want=%u\n", st->name,
		       r->result, st->want_result);
		ok = 0;
	}
	if (r->outbufs_len != exp_len) {
		printf("FAIL %s: outbufs_len=%u want=%zu\n", st->name,
		       r->outbufs_len, exp_len);
		ok = 0;
	}
	if (r->outbufs_len != exp_len)
		return 0;

	if (parse_outbufs(st->want_out_count, r->outbufs, r->outbufs_len, po)) {
		printf("FAIL %s: could not parse reply outbufs\n", st->name);
		return 0;
	}
	for (i = 0; i < st->want_out_count; i++) {
		if (po->sizes[i] != st->want_sizes[i]) {
			printf("FAIL %s: out[%zu].s=%zu want=%zu\n", st->name,
			       i, po->sizes[i], st->want_sizes[i]);
			ok = 0;
		}
	}
	if (st->want_out0_kind && st->want_sizes[0] > 0) {
		const unsigned char *p = po->data[0];
		unsigned char m[4];

		put_u32(m, 0xA1B2C3D4u);
		if (st->want_out0_kind == 1) {
			for (i = 0; i < st->want_sizes[0]; i++) {
				if (p[i] != 0) {
					printf("FAIL %s: out[0][%zu]=%02x want 0\n",
					       st->name, i, p[i]);
					ok = 0;
					break;
				}
			}
		} else if (st->want_out0_kind == 2) {
			if (memcmp(p, m, 4) != 0) {
				printf("FAIL %s: out[0] marker mismatch\n", st->name);
				ok = 0;
			}
		}
	}
	if (st->want_out1_kind && st->want_sizes[1] > 0) {
		const unsigned char *p = po->data[1];

		if (st->want_out1_kind == 1) {
			for (i = 0; i < st->want_sizes[1]; i++) {
				if (p[i] != 0) {
					printf("FAIL %s: out[1][%zu]=%02x want 0\n",
					       st->name, i, p[i]);
					ok = 0;
					break;
				}
			}
		} else if (st->want_out1_kind == 2) {
			for (i = 0; i < st->want_sizes[1]; i++) {
				if (p[i] != 0x41) {
					printf("FAIL %s: out[1][%zu]=%02x want 41\n",
					       st->name, i, p[i]);
					ok = 0;
					break;
				}
			}
		}
	}

	return ok;
}

static int run_driver(struct step *steps, size_t n, bool verify)
{
	size_t i;
	int ret, fails = 0;
	struct step *st;
	struct parsed_out po;

	g_steps = steps;
	g_n_steps = n;
	g_next_step = 0;
	g_terminal_sent = false;
	g_n_replies = 0;
	g_init_calls = 0;
	g_impl_calls = 0;

	ret = run_fastrpc_listener(-1, 1, test_ifaces);

	printf("driver: ret=%d init_calls=%d requests=%zu replies=%zu impl_calls=%d\n",
	       ret, g_init_calls, n, g_n_replies, g_impl_calls);

	if (g_init_calls != 1) {
		printf("FAIL: init_calls=%d want=1\n", g_init_calls);
		fails++;
	}
	if (g_n_replies != n) {
		printf("FAIL: replies=%zu want=%zu\n", g_n_replies, n);
		fails++;
	}

	if (verify) {
		if (ret != -1) {
			printf("FAIL: listener returned %d, want -1 (oversize exit)\n",
			       ret);
			fails++;
		}
		for (i = 0; i < n; i++) {
			int k;

			st = &steps[i];
			if (i >= g_n_replies) {
				printf("FAIL %s: no reply\n", st->name);
				fails++;
				continue;
			}
			k = check_reply(st, &g_replies[i], &po);
			if (!k) {
				fails++;
			} else {
				printf("PASS %s result=%u outbufs_len=%u out_sizes=[",
				       st->name, g_replies[i].result,
				       g_replies[i].outbufs_len);
				for (size_t j = 0; j < st->want_out_count; j++)
					printf("%s%zu", j ? "," : "",
					       g_replies[i].outbufs_len ?
					       po.sizes[j] : 0);
				printf("] encoded_written=%zu\n", po.written);
			}
		}
		{
			size_t want_impl = 0;

			for (i = 0; i < n; i++)
				if (steps[i].want_impl_called)
					want_impl++;
			if ((size_t) g_impl_calls != want_impl) {
				printf("FAIL: impl_calls=%d want=%zu\n",
				       g_impl_calls, want_impl);
				fails++;
			}
		}
	} else {
		for (i = 0; i < n && i < g_n_replies; i++) {
			printf("OBS %s result=%u outbufs_len=%u\n", steps[i].name,
			       g_replies[i].result, g_replies[i].outbufs_len);
		}
	}

	for (i = 0; i < g_n_replies; i++) {
		free(g_replies[i].outbufs);
		g_replies[i].outbufs = NULL;
	}
	for (i = 0; i < n; i++) {
		free(steps[i].inbufs);
		steps[i].inbufs = NULL;
	}

	return fails;
}

/* ------------------------------------------------------------------ */
/* main matrix                                                         */

static int run_main_matrix(void)
{
	struct step steps[MAX_STEPS];
	size_t n = 0;
	unsigned char prim_fread_ok[8];
	unsigned char prim_fread_short[4];
	unsigned char prim_fwrite_ok[8];
	unsigned char prim_fwrite_bad[8];
	unsigned char prim_fremove_bad[4];
	unsigned char prim_stat_ok[8];
	unsigned char prim_stat_bad[8];
	unsigned char prim_fopen_ok[12];
	unsigned char prim_fopen_bad[12];
	unsigned char prim_fopen_env_ok[20];
	unsigned char prim_fopen_env_bad[20];
	unsigned char prim_ext_oob[4];
	unsigned char short_word[2] = { 0xaa, 0xbb };
	static const unsigned char d5[] = "hello";
	static const unsigned char d3[] = "abc";
	static const unsigned char d2[] = "ab";
	static const unsigned char d7[] = "1234567";
	static const unsigned char d1a[] = "a";
	static const unsigned char d1b[] = "b";
	static const unsigned char d1r[] = "r";
	static const unsigned char d2rz[] = "rz";

#define LEN(p) (sizeof(p) - 1)

	/* ---- pre-def branches (def == NULL / handle / method) ---- */
	put_u32(prim_ext_oob, 99);

	memset(steps, 0, sizeof(steps));
	steps[n].name = "handle_oob";
	steps[n].handle = 1; /* n_ifaces = 1 */
	steps[n].sc = REMOTE_SCALARS_MAKE(3, 0, 0);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EUNSUPPORTED;
	n++;

	steps[n].name = "handles_in_args";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKEX(0, 3, 0, 0, 1, 0);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EBADPARM;
	n++;

	steps[n].name = "handles_out_args";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKEX(0, 3, 0, 0, 0, 1);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EBADPARM;
	n++;

	steps[n].name = "def_null_method20";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(20, 0, 0);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EUNSUPPORTED;
	n++;

	steps[n].name = "def_null_nout2";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(20, 0, 2);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EUNSUPPORTED;
	steps[n].want_out_count = 2;
	steps[n].want_sizes[0] = 0;
	steps[n].want_sizes[1] = 0;
	n++;

	steps[n].name = "impl_null_nout1";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(7, 0, 1); /* procs[7]: def set, impl NULL */
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EUNSUPPORTED;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 0;
	n++;

	steps[n].name = "ext_method_missing_inbufs";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 0, 0);
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EBADPARM;
	n++;

	steps[n].name = "ext_method_short_word";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 1, 1);
	{
		const size_t sz[1] = { sizeof(short_word) };
		const void *ds[1] = { short_word };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 0;
	n++;

	steps[n].name = "ext_method_oob";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 1, 0);
	{
		const size_t sz[1] = { sizeof(prim_ext_oob) };
		const void *ds[1] = { prim_ext_oob };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_EUNSUPPORTED;
	n++;

	/* ---- fread (method 4): def {WORD, OUT_BLOB 4, OUT_BLOB 4, OUT_BLOB_SEQ 1} ---- */
	put_u32(prim_fread_ok + 0, 5);
	put_u32(prim_fread_ok + 4, 5);
	put_u32(prim_fread_short, 5);

	steps[n].name = "fread_mismatch_prim_short";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 2);
	{
		const size_t sz[1] = { sizeof(prim_fread_short) };
		const void *ds[1] = { prim_fread_short };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 2;
	steps[n].want_sizes[0] = 8;
	steps[n].want_sizes[1] = 0;
	steps[n].want_out0_kind = 1;
	n++;

	steps[n].name = "fread_mismatch_nout0";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 0);
	{
		const size_t sz[1] = { sizeof(prim_fread_ok) };
		const void *ds[1] = { prim_fread_ok };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	n++;

	steps[n].name = "fread_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 2);
	{
		const size_t sz[1] = { sizeof(prim_fread_ok) };
		const void *ds[1] = { prim_fread_ok };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 2;
	steps[n].want_sizes[0] = 8;
	steps[n].want_sizes[1] = 5;
	steps[n].want_out0_kind = 2;
	steps[n].want_out1_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	steps[n].name = "fread_extra_outbuf";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 3);
	{
		const size_t sz[1] = { sizeof(prim_fread_ok) };
		const void *ds[1] = { prim_fread_ok };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 3;
	steps[n].want_sizes[0] = 8;
	steps[n].want_sizes[1] = 5;
	steps[n].want_sizes[2] = 0;
	steps[n].want_out0_kind = 2;
	steps[n].want_out1_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	/* ---- fwrite (method 5): def {WORD, BLOB_SEQ 1, OUT_BLOB 4, OUT_BLOB 4} ---- */
	put_u32(prim_fwrite_ok + 0, 7);
	put_u32(prim_fwrite_ok + 4, 5);
	put_u32(prim_fwrite_bad + 0, 7);
	put_u32(prim_fwrite_bad + 4, 9);

	steps[n].name = "fwrite_mismatch_inbuf_size";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(5, 2, 1);
	{
		const size_t sz[2] = { sizeof(prim_fwrite_bad), LEN(d3) };
		const void *ds[2] = { prim_fwrite_bad, d3 };

		set_inbufs(&steps[n], 2, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 1;
	n++;

	steps[n].name = "fwrite_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(5, 2, 1);
	{
		const size_t sz[2] = { sizeof(prim_fwrite_ok), LEN(d5) };
		const void *ds[2] = { prim_fwrite_ok, d5 };

		set_inbufs(&steps[n], 2, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	/* ---- fremove (method 24): def {BLOB_SEQ 1}, no out args ---- */
	put_u32(prim_fremove_bad, 3);

	steps[n].name = "fremove_mismatch_extra_outbuf";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(24, 2, 1);
	{
		const size_t sz[2] = { sizeof(prim_fremove_bad), LEN(d2) };
		const void *ds[2] = { prim_fremove_bad, d2 };

		set_inbufs(&steps[n], 2, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 0;
	n++;

	/* ---- stat (method 31, extended id): 13 OUT_BLOB, prim out = 96 B ---- */
	put_u32(prim_stat_ok + 0, 31);
	put_u32(prim_stat_ok + 4, 7);
	put_u32(prim_stat_bad + 0, 31);
	put_u32(prim_stat_bad + 4, 7);

	steps[n].name = "stat_ext_mismatch_inbuf_size";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 2, 1);
	{
		const size_t sz[2] = { sizeof(prim_stat_bad), LEN(d3) };
		const void *ds[2] = { prim_stat_bad, d3 };

		set_inbufs(&steps[n], 2, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 96;
	steps[n].want_out0_kind = 1;
	n++;

	steps[n].name = "stat_ext_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 2, 1);
	{
		const size_t sz[2] = { sizeof(prim_stat_ok), LEN(d7) };
		const void *ds[2] = { prim_stat_ok, d7 };

		set_inbufs(&steps[n], 2, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 96;
	steps[n].want_out0_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	/* ---- fopen_fd (method 34, extended id): 2 BLOB_SEQ + 2 OUT_BLOB ---- */
	put_u32(prim_fopen_ok + 0, 34);
	put_u32(prim_fopen_ok + 4, 3);
	put_u32(prim_fopen_ok + 8, 1);
	put_u32(prim_fopen_bad + 0, 34);
	put_u32(prim_fopen_bad + 4, 3);
	put_u32(prim_fopen_bad + 8, 1);

	steps[n].name = "fopen_fd_ext_mismatch_path_len";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 3, 1);
	{
		const size_t sz[3] = { sizeof(prim_fopen_bad), LEN(d2), LEN(d1r) };
		const void *ds[3] = { prim_fopen_bad, d2, d1r };

		set_inbufs(&steps[n], 3, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 1;
	n++;

	steps[n].name = "fopen_fd_ext_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 3, 1);
	{
		const size_t sz[3] = { sizeof(prim_fopen_ok), LEN(d3), LEN(d1r) };
		const void *ds[3] = { prim_fopen_ok, d3, d1r };

		set_inbufs(&steps[n], 3, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	/* ---- fopen_with_env_fd (method 36, extended id): 4 BLOB_SEQ + 2 OUT_BLOB ---- */
	put_u32(prim_fopen_env_ok + 0, 36);
	put_u32(prim_fopen_env_ok + 4, 1);
	put_u32(prim_fopen_env_ok + 8, 1);
	put_u32(prim_fopen_env_ok + 12, 3);
	put_u32(prim_fopen_env_ok + 16, 1);
	memcpy(prim_fopen_env_bad, prim_fopen_env_ok, sizeof(prim_fopen_env_bad));

	steps[n].name = "fopen_env_fd_ext_mismatch_mode_len";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 5, 1);
	{
		const size_t sz[5] = { sizeof(prim_fopen_env_bad), LEN(d1a),
				       LEN(d1b), LEN(d3), LEN(d2rz) };
		const void *ds[5] = { prim_fopen_env_bad, d1a, d1b, d3, d2rz };

		set_inbufs(&steps[n], 5, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 1;
	n++;

	steps[n].name = "fopen_env_fd_ext_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(31, 5, 1);
	{
		const size_t sz[5] = { sizeof(prim_fopen_env_ok), LEN(d1a),
				       LEN(d1b), LEN(d3), LEN(d1r) };
		const void *ds[5] = { prim_fopen_env_ok, d1a, d1b, d3, d1r };

		set_inbufs(&steps[n], 5, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 8;
	steps[n].want_out0_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	/* ---- final control: normal call still served after all errors ---- */
	steps[n].name = "fread_after_errors_ok";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 2);
	{
		const size_t sz[1] = { sizeof(prim_fread_ok) };
		const void *ds[1] = { prim_fread_ok };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_SUCCESS;
	steps[n].want_out_count = 2;
	steps[n].want_sizes[0] = 8;
	steps[n].want_sizes[1] = 5;
	steps[n].want_out0_kind = 2;
	steps[n].want_out1_kind = 2;
	steps[n].want_impl_called = true;
	n++;

	{
		int fails = run_driver(steps, n, true);

		printf("MALFORMED_LISTENER_CASES=%zu FAILS=%d\n", n, fails);
		if (fails == 0)
			printf("MALFORMED_LISTENER_TEST_OK\n");
		return fails ? 1 : 0;
	}
}

static int run_probe_nin0(void)
{
	struct step steps[1];
	size_t n = 0;

	memset(steps, 0, sizeof(steps));
	steps[n].name = "probe_nin0_fread";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 0, 2); /* fread def needs prim input */
	set_inbufs(&steps[n], 0, NULL, NULL);
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 2;
	steps[n].want_sizes[0] = 8;
	steps[n].want_sizes[1] = 0;
	n++;

	printf("PROBE nin0: n_in=0 with apps_std_fread def\n");
	return run_driver(steps, n, false) ? 1 : 0;
}

static int run_probe_outbuf_short(void)
{
	struct step steps[1];
	size_t n = 0;
	unsigned char prim[8];

	put_u32(prim + 0, 5);
	put_u32(prim + 4, 4);

	memset(steps, 0, sizeof(steps));
	steps[n].name = "probe_outbuf_short_fread";
	steps[n].handle = 0;
	steps[n].sc = REMOTE_SCALARS_MAKE(4, 1, 1); /* def needs prim + 1 seq out */
	{
		const size_t sz[1] = { sizeof(prim) };
		const void *ds[1] = { prim };

		set_inbufs(&steps[n], 1, sz, ds);
	}
	steps[n].want_result = AEE_EBADPARM;
	steps[n].want_out_count = 1;
	steps[n].want_sizes[0] = 0;
	n++;

	printf("PROBE outbuf-short: n_out=1 with apps_std_fread def (needs 2)\n");
	return run_driver(steps, n, false) ? 1 : 0;
}

int main(int argc, char **argv)
{
	const char *mode = argc > 1 ? argv[1] : "main";

	setvbuf(stdout, NULL, _IONBF, 0);

	if (strcmp(mode, "main") == 0)
		return run_main_matrix();
	if (strcmp(mode, "nin0") == 0)
		return run_probe_nin0();
	if (strcmp(mode, "outbuf-short") == 0)
		return run_probe_outbuf_short();

	fprintf(stderr, "unknown mode: %s (want main|nin0|outbuf-short)\n", mode);
	return 2;
}
