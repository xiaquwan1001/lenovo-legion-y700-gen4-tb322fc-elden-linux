# board-dts-conformance-20261201 — T82 第二件：45 条诊断的安全子集 patch 草案

> **Status: draft only — 不投递、不 commit。** 台账 = `versions/dt-conformance-ledger.tsv`（45 行 = run C 诊断逐条）；
> 审计报告 = `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md`（§2.1/§2.2 诊断分类）；
> 本轮报告 = `archive/20261219-reports-old/t82-dt-conformance-ledger-20261201.md`。

## 0. 三问门（写任何一行代码前，人工判定）

| 问 | 判定 |
|---|---|
| Q1 主线上游有对应子系统吗？ | 有：三枚都只动 `Documentation/devicetree/bindings/`，无新驱动 |
| Q2 上游有同类芯片驱动吗？ | 有：三枚对应属性**上游驱动已在读**（pcie-qcom.c:481/619、leds-qcom-flash.c:241-265、sound/soc/qcom/common.c:198），binding 落后于驱动 |
| Q3 这是硬件事实还是软件策略？ | 硬件事实（供电/电池/声卡 widget 描述），进 DT/binding |

## 1. 为什么只有这三枚（安全子集的口径）

只收「**不改变任何硬件语义、不改 DT、不改驱动**」的 fix-binding 缺口，且**不与在飞系列重复**：

| patch | 性质 | 为什么安全 | 为什么不在别的系列里 |
|---|---|---|---|
| 0001 pcie-sm8550 `vdda-supply` | 补声明驱动已消费的属性 | DT 写法本来正确（板 :2470），驱动一直请求 "vdda"；老平台 binding（apq8064/msm8996）有同款 | `patches/upstream/` 无 pcie 系列；本地 23 处 binding 放宽之一，回退后必现 |
| 0002 spmi-flash-led battery 三属性 | 补声明驱动已消费的属性 + 依赖约束 | 驱动 leds-qcom-flash.c 上游主线在读三者；只加 schema | 无系列；`qcom,battery-*` 是本地放宽掩盖的真缺口 |
| 0003 qcom,sm8250 `widgets` | 补声明公共解析器已消费的属性 | common.c:198 在读；apq8016-sbc-sndcard.yaml 有同款声明可照抄 | 无系列；本地 qcom,sm8250.yaml 放宽（+4 行）掩盖，见审计报告专节1 |

**明确不出的**（都在台账标了修法/风险）：
- `iommus` 放回 mdss（D28/D29）：改硬件语义，需设备窗 → 只在台账；
- gcc `power-domains`、q6apm `iommus` 裁剪（D03/D15/D16）：需先确认驱动实际用法，需设备窗；
- `qcom,preserve-boot-mappings`、`qcom,battery-current-inverted` 删除（D37/D41）：需设备窗；
- 其余 bare-byte/缺 schema 全部有在飞系列承载或未立项（upstream-dep），不重复造轮子。

## 2. Commits

| # | Patch | checkpatch --strict | git apply --check |
|---|---|---|---|
| 1 | `0001-…pcie-sm8550-document-vdda-supply.patch` | （未跑，见 GATES.md） | rc=0 |
| 2 | `0002-…spmi-flash-led-document-battery-supply-properties.patch` | 同上 | rc=0 |
| 3 | `0003-…qcom-sm8250-document-widgets.patch` | 同上 | rc=0 |

验收基线 = `41f5cbb1b`（pristine linux-7.3.6，与审计 run C 同一 schema 源）。

## 3. 与审计报告的对应

- D34/D35（led-controller@ee00 两行诊断）→ 0002 合入后归零；
- D38（pcie vdda-supply）→ 0001 合入后归零；
- D40（sound widgets）→ 0003 合入后归零；
- 合入后（假设其余不变）run C 诊断 45 → 41。
