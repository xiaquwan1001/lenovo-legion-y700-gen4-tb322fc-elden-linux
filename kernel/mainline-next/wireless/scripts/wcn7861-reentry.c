/* Host-only trace adapter. Keep the original H04 extractor's ABI and send stub. */
#define _POSIX_C_SOURCE 200809L
#define main original_probe_main
#include "wcn7861-probe.c"
#undef main

int main(void)
{
	struct pwrseq_qcom_wcn_ctx ctx = { rails, pins, COUNT(rails), COUNT(pins) };
	struct pwrseq_qcom_wcn_pmu_param p[PWRSEQ_QCOM_WCN_PMU_MAX_PARAMS];
	size_t n, npins;

	/* A dangling rail is rejected before use, unlike an absent CAP key. */
	int good = pwrseq_qcom_wcn_validate_maps(&ctx);
	ctx.num_vreg_pdc_map--;
	int dangling = pwrseq_qcom_wcn_validate_maps(&ctx);
	ctx.num_vreg_pdc_map++;
	printf("%d %d\n", good, dangling);

	/* One process per history. Reset instrumentation, not ctx, on reentry. */
	while (scanf("%zu%zu%d", &npins, &n, &fail_at) == 3) {
		assert(npins && npins <= COUNT(pins) && n && n <= COUNT(p));
		assert(fail_at >= 0 && (size_t)fail_at <= COUNT(sent));
		ctx.num_pmu_vreg_map = npins;
		assert(pwrseq_qcom_wcn_validate_maps(&ctx) == 0);
		memset(p, 0, sizeof(p));
		for (size_t i = 0; i < n; i++) {
			char name[PWRSEQ_QCOM_WCN_PMU_PIN_NAME_LEN + 1];
			int fields = scanf("%32s%u%u%u%u", name,
					   &p[i].wake_volt_valid, &p[i].wake_volt,
					   &p[i].sleep_volt_valid, &p[i].sleep_volt);

			assert(fields == 5);
			if (strcmp(name, "-"))
				memcpy(p[i].pin_name, name, strlen(name));
		}
		calls = warnings = 0;
		int ret = pwrseq_qcom_wcn_apply_ol_cpr(&ctx, p, n);

		printf("%d %d %d\n", ret, warnings, calls);
		for (int i = 0; i < calls; i++)
			puts(sent[i]);
	}
	return feof(stdin) ? 0 : 1;
}
