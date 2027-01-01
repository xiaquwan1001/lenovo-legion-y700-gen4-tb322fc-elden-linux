# 主线显示与输入（mainline-next/display-input）

## AW99706 · vk216 #14

- [失败清理与读 errno：四版本行为矩阵](reports/aw99706-probe-decision-20261231.md) · [离线复跑](scripts/test-aw99706.sh) · [主机桩](scripts/aw99706-probe.c)
- [上游 v2 3/6](https://patchwork.kernel.org/project/dri-devel/patch/20261205005118.884885-4-lukapanio@gmail.com/)已含失败关断。2027-01-01 本人[回信建议保留读 errno](https://lore.kernel.org/dri-devel/20270101101134.2728054-1-xiaqinghuan@mail.ustc.edu.cn/)，[5 个列表和 2 个 Patchwork 项目均可核对](drafts/reply-aw99706-v2-id-20270101/SENT.md)。不另投[本地 B1](../../display/drafts/aw99706-probe-b1-20261231/README.md)，不整撤 [#14](../../display/patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch)。

## 已迁报告

- `kernel/display/reports/m8-krzysztof-r108-20261215.md` → [reports/m8-krzysztof-r108-20261215.md](reports/m8-krzysztof-r108-20261215.md)
- `kernel/display/reports/m8-krzysztof-r114-20261216.md` → [reports/m8-krzysztof-r114-20261216.md](reports/m8-krzysztof-r114-20261216.md)

## 未迁原位

- [m8-v8-sashiko-triage-20261218.md](../../display/reports/m8-v8-sashiko-triage-20261218.md) 仍被 `kernel/upstream/versions/bot-review-handled.tsv` 冻结台账引用，保留原位；M8 补丁与发信备料也未迁移。映射见[第三批迁移报告](../../upstream/reports/kernel-layout-wave3-20261231.md)。
