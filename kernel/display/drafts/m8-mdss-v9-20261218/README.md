# M8 mdss v9（4 枚 = cover + 1/3..3/3）—— 状态：**已发送 2026-12-26T03:20:19Z（4/4 250；见 SENT.md；lore 归档待复核）**

> 对象 = 2026-12-18 v8 实发后的 3 封 sashiko-bot 评审（`<sashiko-outbox-276707/276709/276733@kernel.org>`）；
> 判读与处置 = `reports/m8-v8-sashiko-triage-20261218.md`。
> 基线 = **drm-msm-next `b1aa862`（包含 drm-msm-next-2026-12-08 for v7.5，含 qcom,sm7250-mdss.yaml）**，
> 本地稀疏树 `~/elden-cache/src/msm-next-probe`（47 MB，branch `v9` 保留 v9 三枚 commit）。

## v9 相对 v8 的改动（逐 finding）

| finding | v8 位置 | v9 处置 |
|---|---|---|
| [Low] `devm_reset_control_array_get()` pins one-shot resets until unbind | 2/3 | 改 `fwnode_reset_control_array_get(dev_fwnode(dev), RESET_CONTROL_OPTIONAL_EXCLUSIVE)` + `reset_control_put()`（含 `<linux/property.h>`）；不再由 devres 持有到 unbind |
| [Medium] two-reset MDSS fix untested after dropping RSCC | 3/3 | 代码 diff 不变；commit message 补 RSCC 归属依据（RSCC 非 MDSS 子节点 reset；dispcc `disp_cc_sm8750_critical_cbcrs` 开机保持其 AHB/VSYNC 时钟），并继续披露 two-reset shape 未单变量实测；保留三个 Reviewed-by |
| [Low] false SM8750-only reset claim for 9 INT2 SoCs | 1/3 | commit message 改写：只说本系列只转换 SM8750；其他 dispcc 也定义第二个 MDSS core reset，但 DT 尚未描述、不在本系列范围 |
| [Low] omitted `qcom,sm7250-mdss.yaml` resets constraint | 1/3 | 新增 `qcom,sm7250-mdss.yaml` 的 `resets: maxItems: 1`（该 binding 在 drm-msm-next 已在树；v7.4-base 没有）；commit message 计数改为「other 29 consumers」 |

## 1 四枚件与指纹（2026-12-18 现算）

| 件 | 字节 | sha256 |
|---|---|---|
| `v9-0000-cover-letter.patch` | 3804 | `f1387d13e77852f9ce2250a951ba1631eb34d0a9248ce880f57d00099f3f94dd` |
| `v9-0001-dt-bindings-display-msm-mdss-common-describe-addi.patch` | 19684 | `a4db546aac55d247f64acbaf9e89ebc55db74740d236e844219a55d7870c0477` |
| `v9-0002-drm-msm-mdss-reset-all-block-resets-described-in-.patch` | 1850 | `fa6737cbb7a80b3c91e75fdb742cc4b679e19f5c17cfd82539faa596dace46e2` |
| `v9-0003-arm64-dts-qcom-sm8750-describe-the-second-MDSS-bl.patch` | 2459 | `c1796e269b298000401d27dec05a9b1602a2c70e76db75a0b8567dcdf9514ed0` |

净 diffstat（`b1aa862..v9`）：**33 files changed, 100 insertions(+), 4 deletions(-)**
（1/3 = 31 files +95 -2；2/3 = 1 file +3 -1；3/3 = 1 file +2 -1）。

## 2 门读数（2026-12-18 05:57Z 现跑）

见 `GATES.md`；receipt `reports/artifacts/send-preflight/m8-mdss-v9-20261218-20261218T055716Z.txt`（`PREFLIGHT_OK`）。

## 3 发送口径

- **未外发**；v8 2026-12-18T04:32:40Z 刚发，同族 `family:m8-mdss` 间隔 ≥2 天 ⇒ 最早 **2026-12-20T04:32Z**。
  CALENDAR 12-20 aw88461 v2 / 12-21 elden-dts v13 / 12-22 q6apm / 12-23 ping-08 已占；发信日按当日 `send-gate.sh check` 重跑并选空闲日。
- 发信日命令（不手改收件面）：
  `bash scripts/send-gate.sh check --series patches/upstream/m8-mdss-v9-20261218 --tree ~/elden-cache/src/msm-next-probe --base b1aa862`
  → `status` → `request`/`approve` → `send --dry-run` → `send --yes` → lore 回读写 SENT.md。
- 不回帖 sashiko 线程（沿用处置口径；v9 新版本投递即回应）。
