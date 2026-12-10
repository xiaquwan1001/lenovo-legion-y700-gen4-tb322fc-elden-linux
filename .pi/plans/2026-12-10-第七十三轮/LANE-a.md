# LANE-a — Mobian 上游动向 + issue #61 追评稿（2026-12-10）

**做了什么**：只读盘 salsa `Mobian-team/devices/kernels/qcom-linux`（88694）分支/MR/issue/tag + `packaging-tools`，解剖 `wip/tiol/7.3-milos` 作为新设备唯一范本；产出报告 `reports/mobian-upstream-survey-r73-20261210.md`、追评草稿 `out/mobian-r73/issue-61-followup-draft.md`（15 行，**未发送**）。

**读数（2026-12-10 现查）**
- 36 条 `mobian-*` 分支；7.3 四条全在 12-06/12-07：sdm670 `7.3.8-1 e836e13a` / sdm845 `7.3.8-1 6148deff` / sc7280 `7.3.8-1 a54efc0f` / sm6350 `7.3.6 1a038884`；7.2 线止于 11-01/11-02。
- suite 分工写死：6.12/6.18 changelog = `trixie`，7.x = `unstable` ⇒ forky 用户态只能走 7.x。
- 新设备先例 = `mobian-milos-7.3`（11-30 建，tip `c75c928b` "Linux 7.3.7"，**根目录无 debian/**）+ `wip/tiol/7.3-milos`（12-05，4 个纯打包 commit）+ draft `!65`（0 评论，description 一句 `still WIP`）。
- 范本形态：`Source: linux-7.3-milos`；changelog `(7.3.7-1)`；`3.0 (quilt)`，series 41 行（`milos/0001-0039` + `debian/0040` + `mobian/0041`）；kconfig 4 层 `debian.config`(8145) → `debian.arm64.config`(2840) → `mobian.config`(85) → `milos.config`(574)；`gbp.conf` `debian-branch = mobian-milos-7.3`；`README.milos-linux` 只两行（来源仓 + 同步日期）。
- 上游 7.3.7 本体已带 `milos.dtsi`/`milos-fairphone-fp6.dts`/`sm8750.dtsi`/`sm8750-mtp.dts`（全 HTTP 200 @c75c928b）⇒ quilt 只叠增量；我们的 payload 同型。
- tag：`upstream/7.3.8 = 5c986616`（12-06）在，`v7.3.8` 仍缺。
- issue #61：opened，3 条 note 全我方（末条 12-07T12:52Z），维护者零回复。

**结论三句**：① 基线 7.3（rebase `upstream/7.3.8`，`Source: linux-7.3-sm8750`，`7.3.8-1`）；② 分支 `mobian-sm8750-7.3`（打包分支 `wip/tiol/7.3-sm8750`，draft MR 指向前者）；③ payload 走 quilt（`debian/patches/sm8750/` + series）+ 单层 `debian/config/sm8750.config`，现分支的树内 payload / `Source: linux` 必须改造。

**未决**：维护者是否认可「新 SoC 切 7.3 分支」这一入线方式；`v7.3.8` 缺失是否有意；`packaging-tools#3` 未修则 MR 恒红。

**下一手**：lane b 的 7.3 rebase 预演按 §3 判据落地（`git log upstream/7.3.8..HEAD` 只能有三类 commit，`git diff --stat upstream/7.3.8..HEAD -- arch drivers` 必须空）。

**门禁**：`bash .pi/plans/2026-12-10-第七十三轮/gate.sh --lane a` → `FAIL=0`，rc=0。
