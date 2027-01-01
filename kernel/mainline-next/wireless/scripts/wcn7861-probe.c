/* Host-only fixture for check-wcn7861.py. No QMP, UART or hardware access. */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef uint8_t u8;
typedef uint32_t u32;
#define check_add_overflow __builtin_add_overflow
#define max(x, y) ((x) > (y) ? (x) : (y))
#define kcalloc(n, size, flags) calloc(n, size)
#define kfree free
#define dev_err_probe(dev, err, ...) (err)
#define dev_dbg(...) ((void)0)
#define dev_err(...) ((void)0)
#define dev_warn(...) (++warnings)
#define COUNT(a) (sizeof(a) / sizeof((a)[0]))

struct pwrseq_qcom_wcn_ctx {
	struct pwrseq_qcom_wcn_map *vreg_pdc_map, *pmu_vreg_map;
	size_t num_vreg_pdc_map, num_pmu_vreg_map;
};

struct uart {
	enum { QCA_WCN7850, QCA_WCN7861 } btsoc_type;
	unsigned int oper_speed;
	const char *firmware_name[2];
};

static int calls, fail_at, warnings;
static char sent[8][64];

static int pwrseq_qcom_wcn_qmp_send(struct pwrseq_qcom_wcn_ctx *ctx, const char *msg)
{
	assert((size_t)calls < COUNT(sent) && strlen(msg) < sizeof(sent[0]));
	strcpy(sent[calls++], msg);
	return calls == fail_at ? -EIO : 0;
}

#include <h04.h>

static void check(const char *label, struct pwrseq_qcom_wcn_pmu_param *p, size_t n,
		  int fail, int rc, int attempts, int warns)
{
	struct pwrseq_qcom_wcn_ctx ctx = { rails, pins, COUNT(rails), COUNT(pins) };

	calls = warnings = 0;
	fail_at = fail;
	int ret = pwrseq_qcom_wcn_apply_ol_cpr(&ctx, p, n);
	printf("OL-CPR %s: rc=%d calls=%d warnings=%d\n", label, ret, calls, warnings);
	assert(ret == rc && calls == attempts && warnings == warns);
	if (calls > 0)
		assert(!strcmp(sent[0], "{class: wlan_pdc, ss: rf, res: s5f.v, upval: 882}"));
	if (calls > 1)
		assert(!strcmp(sent[1], "{class: wlan_pdc, ss: rf, res: s5f.v, dwnval: 830}"));
}

int main(void)
{
	/* Synthetic CAP entries, real H08 pin mappings. Maxima come from different pins. */
	struct pwrseq_qcom_wcn_pmu_param p[] = {
		{ "VDDD_AON_0P9", 1, 861, 1, 833 },
		{ "VDDD_WLCX_0P9", 1, 867, 1, 821 },
		{ "UNKNOWN", 1, 901, 0, 0 },
	};
	check("shared", p, 2, 0, 0, 2, 0);
	check("mixed", p, 3, 0, 0, 2, 1);
	check("unknown", p + 2, 1, 0, -ENODATA, 0, 1);
	check("fail-first", p, 2, 1, -EIO, 1, 0);
	check("fail-second", p, 2, 2, -EIO, 2, 0);
	p[1].wake_volt = UINT32_MAX;
	check("overflow", p, 2, 0, -ERANGE, 0, 0);
	p[0].wake_volt_valid = p[0].sleep_volt_valid = 0;
	check("no-valid-bits", p, 1, 0, 0, 0, 0);

	/* Only qca_serdev_probe's rejection guard, not OF matching or setup. */
	struct uart bt = { QCA_WCN7861, V6_SPEED, { "nvm", "rampatch" } };
	assert(V6_SPEED == 3200000 && H08_SPEED == 8000000);
	assert(guard(&bt) == -EINVAL);
	bt.oper_speed = H08_SPEED;
	assert(guard(&bt) == 0);
	bt.firmware_name[1] = NULL;
	assert(guard(&bt) == -EINVAL);
	bt.firmware_name[0] = NULL;
	bt.firmware_name[1] = "rampatch";
	assert(guard(&bt) == -EINVAL);
	bt.btsoc_type = QCA_WCN7850;
	assert(guard(&bt) == 0);
	puts("BT guard only: 7861 dual 3.2M reject / 8M pass; each missing reject; 7850 bypass");
	return 0;
}
