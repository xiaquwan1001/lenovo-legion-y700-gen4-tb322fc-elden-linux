# PLAN — S2：内核基座 7.3.8 → 7.4-rc6

立 2026-12-10 23:2x（规则 26 要求的派单件）。方案真源 = `reports/upstream-divergence-plan-20261210.md` §4 S2；
本轮读数 = `reports/lts-74-s2-20261210.md`；序列 = `patches/replay-20261210-74/`（16 枚）；交接卡 = 本目录 `HANDOFF.md`。

## lane 表

| lane | 边界（只碰这些） | gate | 依赖 | 资源槽 |
|---|---|---|---|---|
| L-replay | `~/elden-cache/wt/lts-74` 的 15/16 枚重放与冲突裁决 | `scripts/replay-stable-merge-gate.py … --allow …` → PASS（6 条例外已声明）；`build-kernel.sh dtbs` rc=0 | `v7.4-base`（`a2a317968`） | 无 |
| L-build | `Image.gz dtbs modules` | `build-kernel.sh` 符号守卫 + `modpost` 零 error | L-replay | `build-slot`（脚本内自动） |
| L-dtbs | `dtbs_check` 对 `sm8750-lenovo-elden.dtb` | `make W=1 CHECK_DTBS=y qcom/sm8750-lenovo-elden.dtb` rc=0 | L-build | `slots run` |
| L-boot | 设备 `boot_b` / `fastboot boot` | phoc/phosh=1、无 `unsupported GPU`、音卡+`pw-play` rc=0、`pm_genpd` pending=0、vermagic 错=0 | L-build + vk 号 | 设备独占（规则 11） |
| L-iris | `framemd5` 90/90（iris） | `archive/20261219-reports-old/iris-backport-1222157-20261127.md` §2.3 | L-boot | 设备独占 |

## 已知风险（上机首选怀疑对象）

1. GMU 地址：上游 7.4 `gmu@3d6c000` vs 设备现役 `3d37000` ⇒ probe 失败就改回并对照原厂 DTB。
2. a830 chip id 本地降级 `0x44050000`（设备 Mesa 26.2.8-2）；Mesa ≥ 26.3.1 后删。
3. iris 0004 零冲突 ≠ 语义对，必须 `framemd5`。

## no-gate

本目录是 S2 的执行期目录（交接卡 + 方案指针）；**门不在这里**，在
`.pi/plans/2026-12-11-第七十四轮/gate.sh`（lane a 打包 / b 上机 / c 批准申请 / d iris 静态 / f framemd5+相机）。

