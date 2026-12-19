# blob 基线补齐清单 · `patches/upstream/` 逐系列 BASELINE.tsv 处置计划（2026-12-04，worker lane B2）

> **性质**：纯只读计划。本报告只决定「哪些系列该钉 BASELINE.tsv、哪些必须等、哪些永不钉」，
> **本轮未跑任何 `--write-baseline`、未写任何 BASELINE.tsv、未改任何系列目录**。
> 数据源 = `bash scripts/upstream-blob-drift.sh --check`（默认全扫，2026-12-04T02:3xZ 实跑，
> 66 系列 / 204 行，全量 rc=1；原始 TSV 见 `/tmp/b2-drift.tsv`，本报告逐行引用其 verdict）。
> 状态分类依据 = 各系列 `README.md` / `TASKS/UPSTREAM.md` §7 台账 + `archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md`
> （§2.1 BASELINE.tsv 格式、§6「不批量写」的理由、§7 已知局限）。

## 0. 总计与红线

- **总系列数（被门扫到、含 `*.patch` 或 `BASELINE.tsv`）= 66**。另注：`patches/upstream/phosh-u1…u6` 共 6 个
  目录只有 `mr-draft.md`/`*.diff`、无 `*.patch`，门不扫，**无需 BASELINE**（GitLab MR 草稿，见 §3 末行）。
- 分类条数：**确认要换基线（可安全 `--write-baseline`）= 5**；**必须等 rebase 后再钉 = 10**；
  **作废件应排除 = 33**；**无需 BASELINE（仍走 index 行）= 16**；**已有 BASELINE（§2 单列）= 2**。5+10+33+16+2 = 66。
- **红线（为什么不许把已漂移值钉成基线）**：漂移 = 上游已改。`--write-baseline` 的语义是
  「把**现在**的现值定成基线」（gate 报告 §6），把漂掉的现值写进去 = 把上游的改动宣称为我们的
  pre-image ⇒ 以后每次 `--check` 该行恒 `same`、drift 门**恒绿 = 门失效**，在途件原样重投必撞
  apply 冲突却没有任何机器信号。所以凡 `drift/gone` 行，**先 rebase（重切出与新 pre-image 匹配的
  index 行）再谈钉**；钉只允许发生在「确认以当前树为新基线」的件上。

## 1. 逐系列清单

判据命令模板（只读，网络判据按任务要求套 `timeout -k`；脚本内部另有单 GET `timeout -k 2 10`）：

```sh
timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check --series patches/upstream/<系列>
```

下表「判据」列只写 `<系列>`（代进模板即得完整命令）；有特殊树/特殊形态的行单独给完整命令。
verdict 摘要取自 2026-12-04 全量实跑（`same`/`new-file` 记 ✅，`drift`/`gone` 记 ✗，`unverified` 记 ?）。

### 1.1 确认要换基线（= 现值即目标基线），可安全 `--write-baseline`

均为 rebase 备料件：index 行已对准现树（全量实测全 ✅，rc=0），钉 BASELINE.tsv 只是把
tree_ref 显式化（gate 报告 §7.4 建议多枚系列显式 pin），无任何漂移被合法化。

| 系列 | verdict | 判据（`--series` 参数） | 建议动作 |
|---|---|---|---|
| rebase-20261201/a2-battmgr | 1/1 ✅ | `rebase-20261201/a2-battmgr` | `--write-baseline` + 复跑 rc=0 后收工 |
| rebase-20261201/m1-u6-pas-dtbfw | 1/1 ✅ | `rebase-20261201/m1-u6-pas-dtbfw` | 同上 |
| rebase-20261201/m4-c-camss-v2 | 2/2 ✅ | `rebase-20261201/m4-c-camss-v2` | 同上 |
| rebase-20261201/p3-dpu-gamma | 1/1 ✅ | `rebase-20261201/p3-dpu-gamma` | 同上 |
| rebase-20261204 | 9/9 ✅ | `rebase-20261204` | 同上（松散补丁形态，钉上后 depth-2 台账引用更稳） |

### 1.2 必须等 rebase（或先修记录）后再钉 —— 现在钉 = 把漂移合法化

| 系列 | verdict 摘要 | 判据 | 建议动作 |
|---|---|---|---|
| ath12k-bdf-20261201 | `wifi7/hw.c` ✗ | `ath12k-bdf-20261201` | 活备料 v1；对现树重切后再钉 |
| board-dts-conformance-20261201 | `qcom,sm8250.yaml` ✗ | `board-dts-conformance-20261201` | 重切后再钉 |
| coresight-moduletable-20261127 | ctcu/tpda 两文件 ✗ | `coresight-moduletable-20261127` | 投前必 rebase，重切后再钉 |
| elden-dts-v12-20261201 | `sm8750-lenovo-elden.dts` gone（mainline 无此文件） | 完整命令见 §4 注 A | pre-image 本就不在内核上游；改用 `local:` 树或 qcom 树 pin，勿对 torvalds 钉 |
| nt36536-ts-20261201 | `MAINTAINERS` ✗；`novatek-nvt-ts-core.c` gone（rename 拆分件 index 行 pre-image 不可靠，gate 报告 §7.5） | `nt36536-ts-20261201` | 等 linux-input 回信出 v6 时重切；BASELINE 里对 core.c 显式 pin 真实 pre-image |
| nt36536-ts-20261201-v5-20261202 | 同上（9 行，1 ✗ + 1 gone） | `nt36536-ts-20261201-v5-20261202` | 同上（现役版） |
| pstore-ram-initrd-overlap-20261116 | `initrd.h`/`initramfs.c` ✗（在飞 v1，12-14 再评估） | `pstore-ram-initrd-overlap-20261116` | 若决定重投先 rebase 重切；静默期内不钉不动 |
| sm8250-widgets-20261202 | `qcom,sm8250.yaml` ✗ | `sm8250-widgets-20261202` | 重投前 rebase，重切后再钉 |
| sm8750-battmgr-silent-success-20261202 | `qcom_battmgr.c` ✗（记录值 = sre for-next 值 `0789303a5…`，对 torvalds 判漂属**树选错**非真漂） | 完整命令见 §4 注 B | 先用 `--tree sre-power-supply@for-next` 复核；确系对 sre 树切的 ⇒ `BASELINE.tsv` pin `sre-power-supply@for-next`（这是「修正 tree_ref」不是「钉漂移值」），pin 后复跑必须 rc=0 |
| sm8750-tnoc-periphid-20261127 | `sm8750.dtsi` ✗ | `sm8750-tnoc-periphid-20261127` | 投前 rebase（dtsi 已被 m8 系列带动），重切后再钉 |

### 1.3 作废件，应排除（不投、不钉、不进补齐清单执行面）

判据命令同模板。共同动作一行：**不钉 BASELINE、不修 index 行；只在台账标「历史代次/证物」，
投递一律走表内指向的现役代次**。全量实跑里它们的 ✗ 全部是「已发原件/老基线 vs 现树」的预期漂移
（gate 报告 §R1 的规律），不是待办。

| 系列 | verdict 摘要 | 作废依据（出处） |
|---|---|---|
| board-dts-single-20261113-sent-20261117 | 2/2 ✅ | v7 备料，被 elden-dts v10（已发）→ v12 接续（TASKS/UPSTREAM.md M3-DTS 行） |
| camss-csiphy-24-v2-20261117 | 4/4 ✗ | 2026-11-25 dup-check：不再独立系列，降级 delta 素材（TASKS/UPSTREAM.md M4 行） |
| camss-csiphy-24-v2-20261117/logs | 4/4 ✅ | 同上；且 `logs/` 被门当系列属目录卫生问题（见 §5 建议） |
| camss-drop-contiguous-20261113 | 1/1 ✗ | 2026-11-13 草稿，camss 线已被上游 kaanapali v23+ 路线覆盖 |
| camss-icc-20261031 | 1✗+1 gone | 已发原件；现役代次在 rebase-20261201（gate 报告 §R1） |
| charger-icl-20261125 | 1/1 ✅ | ⛔ 2026-11-25 判「已被上游 `be5e7367bceb` 覆盖，不投」（README 首行） |
| dispcc-reset-v2-20261113 | 2✅+2✗ | 老 RFC 草案，M8 线现役 = m8-mdss v6 / rebase-20261204 |
| dpu-gamma-lut-v2-20261113-sent-20261117 | 1/1 ✗ | 已发原件证物；现役 = rebase-20261201/p3-dpu-gamma（gate 报告 §R1 逐位互证） |
| kaanapali-tnoc-periphid-20261127 | 1/1 ✅ | ⛔ SUPERSEDED「不要投递」（README 首行） |
| m1-2026-10-14 | 1/1 ✗ | 已发原件；接续代次 = m6-dsi-phy-v3 |
| m1-pas-dtbfw-20261027 | 1/1 ✗ | 已发原件证物；现役 = rebase-20261201/m1-u6-pas-dtbfw |
| m2-2026-10-13 | 1✅+2✗ | A1 已撤稿（与上游 `3389406e6a03` 重复）；A2 现役 = battmgr-sdp-20261129-v17 |
| m2-a2-linuxnext-20261027 | 1/1 ✗ | A2 的 linuxnext 变体，被 v17 代次取代 |
| m3-1-v5-dt-resend-20261102 | 1/1 ✗ | 已发；M3-1 现役 = dwc3 v17 线 |
| m3-3-2026-10-13 | 1✅+3✗ | 2026-10-13 首批件，未续投 |
| m3-4-2026-10-13 | 1/1 ✅ | 源素材；nt36536 panel 现役 = novatek-…-v3（TASKS/UPSTREAM.md N2 行） |
| m3-6-2026-10-13 | 1✅+1✗ | 2026-11-29 裁定「建议关闭 + 无台账行」（TASKS/UPSTREAM.md §7 头） |
| m3-dwc3-v7-20261106 | 4✅+2✗ | 被 dwc3 v17 取代 |
| m3-dwc3-v7-20261106/superseded | 4✅+3✗ | README 明示「不要再用这里的文件发信」 |
| m3-v4-20261026 | 4✅+3✗ | 已发（2026-10-26），老代次 |
| m3v5-fix-20261030 | 6/6 ✗ | 老代次 fix 件 |
| m4-camss-fixes-20261029 | 2✅+1✗ | 老代次 |
| m4-camss-series-20261029-v3 | 6✅+7✗ | 未发的 v3 候选，被 v2/rebase 线取代 |
| m4-camss-v2-20261031 | 1✗+1✅ | 已发原件；现役 = rebase-20261201/m4-c-camss-v2 |
| m6-b5-v2-20261102 | 2✅+2✗+1?（dsi.xml 恒 `unverified:html-body`，gate 报告 §R4） | 老 RFC；dsi.xml 这类路径门判不了，属已知噪音源 |
| m6-dsi-pll-v2-20261113-sent-20261117 | 1/1 ✅ | 已发归档副本；现役 = m6-dsi-phy-v3-20261126 |
| m8-mdss-v5-20261114 | 2✅+2✗ | 已发，被 v6 取代 |
| m8-mdss-v6-20261202 | 2✅+2✗ | **v6 已实发（2026-12-02）**，目录转为证物；重投走 rebase-20261204 的 m8 三枚（已 9/9 ✅） |
| m-gic-its-claim-20261024 | 1/1 ✗ | 方案被 Marc Zyngier 否、已撤回（M9-收口行） |
| novatek-nt36536-panel-v2-20261201 | 1/1 ✅ | v2 被 v3 取代 |
| q28-dispcc-v2-20261029 | 2✅+2✗ | 未上机草案，M8 线现役已换代 |
| wl2868c-driver-20261028 | 3✅+2✗ | 老代次；wl2868c 已被上游取件（`84e67d2ee13f`/`602f57223457`，TASKS/UPSTREAM.md §7 头） |
| wl2868c-v12-20261117 | 3✅+2✗ | 2026-11-29 判废（合入件已含该 R-b，v12 无新增内容可投） |

### 1.4 无需 BASELINE（仍走 index 行；全量实测全 ✅，无需写盘）

| 系列 | verdict | 判据（`--series` 参数） | 建议动作 |
|---|---|---|---|
| aw86927-v4-prep-20261124 | 2/2 ✅ | `aw86927-v4-prep-20261124` | 维持 index 行；放行状态另按台账核 |
| aw88461-20261201-v3 | 4/4 ✅ | `aw88461-20261201-v3` | 在飞 v3；投前用 `--series` 重跑即可 |
| battmgr-sdp-20261129-v17 | 1/1 ✅ | `battmgr-sdp-20261129-v17` | 在飞；若要核 sre for-next 再 pin 对应 tree_ref（gate 报告 §R2） |
| board-dts-pending-20261202 | 2/2 ✅ | `board-dts-pending-20261202` | 待下次重发带上；投前重跑 |
| dsi-phy-muxes-v2-20261116 | 1/1 ✅ | `dsi-phy-muxes-v2-20261116` | 备料；投前重跑 |
| dwc3-v17-20261130 | 6/6 ✅（对 mainline） | 完整命令见 §4 注 C | 在飞；v18 若对 `usb-next` 重切，届时 pin `gregkh-usb@usb-next`（对 usb-next 现 2 行 ✗，gate 报告 §R2） |
| haptics-v3-20261118 | 2/2 ✅ | `haptics-v3-20261118` | 备料；投前重跑 |
| iris-rc5-20261130 | 12/12 ✅ | `iris-rc5-20261130` | 备料；投前重跑 |
| kbuild-dtbinst-20261129 | 1/1 ✅ | `kbuild-dtbinst-20261129` | 备料；投前重跑 |
| m6-dsi-phy-v3-20261126 | 1/1 ✅ | `m6-dsi-phy-v3-20261126` | 在飞（已获 Dmitry R-b）；投前重跑 |
| novatek-nt36536-panel-v3-20261202 | 1/1 ✅ | `novatek-nt36536-panel-v3-20261202` | 已实发（2026-12-02）；后续代次出件前重跑 |
| phoc-im-keyboard-grab-2026-10-18 | `src/input-method-relay.c` gone | `phoc-im-keyboard-grab-2026-10-18` | userland 件（phoc 仓），内核树必 404；要核须 pin 其自身树，本轮不钉 |
| sm8750-adsp-nonsecure-20261107 | 1/1 ✅ | `sm8750-adsp-nonsecure-20261107` | 在飞 v3；投前重跑 |
| sm8750-eas-capacity-20261202 | 1/1 ✅ | `sm8750-eas-capacity-20261202` | 备料；投前重跑 |
| v4l2-compliance-iris-20261127 | 1/1 ✅ | `v4l2-compliance-iris-20261127` | 备料；投前重跑 |
| wayland-navigation-intent-20261129 | 1✅+3✗ gone +1? | `wayland-navigation-intent-20261129` | userland 件（wayland 仓），同 phoc 行处理 |

补充：`patches/upstream/phosh-u1…u6`（6 目录）无 `*.patch`，门不扫、BASELINE 不适用（GitLab MR 草稿）。

## 2. 已有 BASELINE.tsv 的两个系列：现值核对读数

数据源 = 2026-12-04 全量实跑（两系列走各自 BASELINE.tsv 的 `drm-misc@drm-misc-next`，
匿名 raw 取件本轮可用——12-04 脚本已修 drm-misc URL 缺 `/kernel` 段的问题，不再恒 `html-body`）：

| 系列 | file | recorded（BASELINE.tsv） | current | verdict |
|---|---|---|---|---|
| drm-panel-failed-state-20261203 | drivers/gpu/drm/drm_panel.c | `26d9378563f5ceae851d953fe07052c2127f8f13` | 同左 | **same** |
| drm-panel-failed-state-20261203 | include/drm/drm_panel.h | `d9059a9606fcf818ca060d90ffa0f6679de048f2` | 同左 | **same** |
| drm-panel-failed-state-v5-20261204 | drivers/gpu/drm/drm_panel.c | `26d9378563f5ceae851d953fe07052c2127f8f13` | 同左 | **same** |
| drm-panel-failed-state-v5-20261204 | include/drm/drm_panel.h | `d9059a9606fcf818ca060d90ffa0f6679de048f2` | 同左 | **same** |

结论：两系列基线一致（v5 注释自述「= 20261203 已发版同一基线」，与读数吻合）、4/4 未漂，
**基线无需动**。复跑判据：

```sh
timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check \
  --series patches/upstream/drm-panel-failed-state-20261203 \
  --series patches/upstream/drm-panel-failed-state-v5-20261204   # 期望 rc=0
```

## 4. 特殊判据命令（完整形态）

- 注 A（elden-dts-v12，elden.dts 不在内核上游，torvalds 对 `*.dts` 只能判 gone）：
  ```sh
  timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check \
    --series patches/upstream/elden-dts-v12-20261201 --tree qcom@master
  ```
- 注 B（sm8750-battmgr-silent-success，树选错型「假漂」复核）：
  ```sh
  timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check \
    --series patches/upstream/sm8750-battmgr-silent-success-20261202 --tree sre-power-supply@for-next
  ```
- 注 C（dwc3-v17 对维护者树的在飞口径）：
  ```sh
  timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check \
    --series patches/upstream/dwc3-v17-20261130 --tree gregkh-usb@usb-next
  ```

本轮网络判据全部走默认代理 env、无一次需人工介入；无「未核」条目（唯一 `unverified` =
`m6-b5-v2-20261102:dsi.xml` 的 `html-body`，属 gate 报告 §7.8 已知恒不可核路径，已按作废件处理，
不影响其分类）。

## 5. 执行口径（给后续 lane，本报告不执行）

1. 只对 §1.1 的 5 件跑 `--write-baseline`（每件先 `--check` rc=0，写完复跑 rc=0）。
2. §1.2 的 10 件：谁先 rebase 重切，谁在重切后按 §1.1 同口径钉；**禁止跳过 rebase 直接钉**。
3. §1.3 的 33 件永不进补齐执行面；`camss-csiphy-24-v2-20261117/logs/` 里存有 `*.patch` 导致
   被门当成独立系列，属目录卫生问题，建议后续把 logs 归档移出（另开任务，本轮禁改 `patches/**`）。
4. §1.4 的 16 件继续走 index 行，投递前用 `--series` 点名重跑（gate 报告 §2.5 的正确用法）。

## L1 复核

- **抽样复跑**：`nt36536-ts-20261201-v5-20261202`（§1.2 现役触屏件，9 行）。判据命令
  `timeout -k 2 120 bash scripts/upstream-blob-drift.sh --check --series patches/upstream/nt36536-ts-20261201-v5-20261202`，
  2026-12-04T02:4xZ 复跑读数与全量表**逐位一致**（`MAINTAINERS 84cb98ef4c498 → 02ac35ecda70622f048f21f04aeb2eec54006af4 drift`、
  `novatek-nvt-ts-core.c aaa121d1f963b → absent gone`、其余 7 行 same/new-file），分类「必须等 rebase 后再钉」维持。
- **越界核对**：`git status --porcelain` 全量过目；本 lane 产物仅 `?? archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md`
  （本文件）一行。其余条目（`TASKS/NEXT.md`、`scripts/droidloom-58-upgrade.sh`、`scripts/send-preflight.sh`、
  `reports/droidloom-*`、`reports/t101-*`、`reports/upstream-preflight-tree-ref-*`、`scripts/atl-p0-build.sh` 等）
  均为并发 lane 的改动，不在本 lane 改动面内。**零外发 / 零设备 / 零 push / 未改 `patches/**`、`scripts/**`、
  TASKS 状态行 / 未跑 `vk-identity.py`。**
