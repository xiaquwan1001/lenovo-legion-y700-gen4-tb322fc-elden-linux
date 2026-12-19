# preflight G1 基线从系列 BASELINE.tsv 的 tree_ref 推导（任务 B1，2026-12-04）

落实现：`scripts/send-preflight.sh` 的 G1 基线树选择改为三级优先——
**显式 `--tree` > 系列 `BASELINE.tsv` 的 `tree_ref` > 旧 mainline 默认（v7.3.6-base/v7.3.6）**。

## 0. 根因引用

- `archive/20261219-reports-old/drm-misc-next-tree-20261204.md`：DRM 系系列 `BASELINE.tsv` 记
  `tree_ref = drm-misc@drm-misc-next`，而 preflight 曾恒用 mainline `v7.3.6`；
  两树 `drivers/gpu/drm/drm_panel.c`（730 vs 1234 行）与 `struct drm_panel` 布局已分叉
  ⇒ `git apply --check` 结构性假红（hunk 上下文本身不同，与补丁质量无关）。
- `archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md` §2.1：tree_ref 的别名→URL 表
  （`tree_url()`，`drm-misc` = gitlab `/drm/misc/kernel/-/raw`），本任务只借它的别名清单，
  映射到**本地克隆路径**（`drm-misc` → `~/elden-cache/src/drm-misc-next`，与
  `scripts/fetch-drm-misc-next.sh` 的 dest 一致）；无本地克隆的别名 = 树不可判，不猜。

## 1. 改动点（只改 `scripts/send-preflight.sh`；`fetch-drm-misc-next.sh` 未动）

1. **新增推导段**（在解析基线 tag 之前）：
   - 仅 `--series` 模式且 `--tree`/`--base` 均未显式给时生效；显式 `--tree` 仍最高优先，
     `--base` 显式给时保持现语义（只在 `PRISTINE_SRC` 里解析、只试一个）。
   - 读 `$SERIES/BASELINE.tsv` 第 2 列 `tree_ref`（跳过 `#` 注释/空行）；
     多行 `tree_ref` 经 `sort -u` 后 >1 条 ⇒ **rc=2「树不可判」**（不猜）。
   - `repo@ref` 分派：`torvalds|mainline` → 现 `PRISTINE_SRC` + 旧 `BASE_TAGS` 逻辑；
     `drm-misc` → 本地树 `~/elden-cache/src/drm-misc-next`（缺 `.git` ⇒ rc=2，提示可跑
     `fetch-drm-misc-next.sh`）；其它别名（无本地克隆映射）⇒ rc=2。
   - **无 `BASELINE.tsv` 且未给 `--tree/--base` ⇒ rc=2**，输出
     `baseline tree undeterminable: <name> 无 BASELINE.tsv，请给 --tree/--base 或补 BASELINE.tsv`，
     绝不静默回落 mainline。
2. **BASELINE 推导路径的基线串**：`BASE_TAG = "<ref>+<HEAD sha>"`（如
   `drm-misc-next+a5646fb8…`），receipt 的 `baseline_tag` 同时含树名与 commit；
   基线在**该本地树**上解析（HEAD sha），不在 `PRISTINE_SRC` 里解析（sha 不一定在那棵仓）。
   新增 receipt 行 `baseline_source: BASELINE.tsv tree_ref=…`，审计可溯源。
3. **累积模式收尾**：BASELINE 推导的树也纳入自动回退（`reset --hard` 到记录的 sha + clean）——
   该树是脚本自动选的，累积模式会真应用补丁，必须恢复 pristine，否则下一轮 G1 见脏树退回逐枚。
   用户显式 `--tree` 的行为不变（只报警、不回退）。
4. **`--self-test`**：既有 4 例全部加显式 `--base v7.3.6`（摆脱对「无 BASELINE.tsv 静默回落
   mainline」旧路径的依赖，断言内容不变）；新增第 5 例钉住「tree_ref=drm-misc@drm-misc-next
   的系列不得解析到 mainline 基线」：本地树在 ⇒ rc=0 且 receipt 的 `tree:`/`baseline_tag:`
   含 `drm-misc-next` 且无 `baseline_tag: v7…`；本地树缺 ⇒ rc=2 且输出含 `undeterminable`。
5. 头部注释同步（G1 门说明改为三级优先）。

## 2. self-test 读数（改前 → 改后）

| 时点 | 条数 | rc | 明细 |
|---|---|---|---|
| 改前（20261204T0235 附近跑） | 4 | 0 | 1/4 ok（FAIL 系列 rc=1 无 OK 行）；2/4 ok（伪造红 receipt 模板拒绝）；3/4 ok（G5 判红 rc=1）；4/4 ok（豁免降 [warn]，本例 rc=0） |
| 改后 | **5** | 0 | 前 4 条逐字不退化；**5/5 ok：BASELINE.tsv tree_ref=drm-misc@drm-misc-next ⇒ 解析到 drm-misc-next 树（rc=0）**，receipt 断言 `tree: …/drm-misc-next`、`baseline_tag: drm-misc-next+a5646fb8…`、无 mainline 残留 |

## 3. 实测（drm-panel-failed-state-v5-20261204，未给 --tree/--base）

```
bash scripts/send-preflight.sh --series patches/upstream/drm-panel-failed-state-v5-20261204 --no-rcpt
```

- 树自动推导：`tree: /home/xuqianhui/elden-cache/src/drm-misc-next`，
  `baseline_tag: drm-misc-next+a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`，
  `baseline_source: BASELINE.tsv tree_ref=drm-misc@drm-misc-next`。
- 前置对账：`bash scripts/fetch-drm-misc-next.sh --check` ⇒ `CHECK_OK`，BASELINE.tsv 两行
  blob 全 MATCH（`drm_panel.c=26d9378…`、`drm_panel.h=d9059a96…`），HEAD=`a5646fb8…`。
- 逐门：G1 apply --check **[ok]**（本树）；G2 claim rc=0；G3 checkpatch 无 ERROR；
  G5 msg-style 绿；G6 订阅全 confirmed。**verdict = OK，rc=0。**
- receipt：`reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T023730Z.txt`
  （`PREFLIGHT_OK … 20261204T023730Z`，script_sha256 `7e79102c…`）。
- 对照（12-04 lane F 报告 §4）：同一系列不带 `--tree/--base` 在旧逻辑下 G1 FAIL ⇒ rc=1；
  本次自动推导后同命令直接绿，假红消除。

## 4. 边界

- 零外发（无 send-email/push/POST）、零设备（无 ssh/adb/fastboot）、未跑 vk-identity.py；
  未改任何 `patches/upstream/**` 补丁内容；所有外部命令套 `timeout -k`。
- 树 `~/elden-cache/src/drm-misc-next` 不入仓（预存，HEAD 未动）。

## 5. L1 复核

- gate `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane b` 独立重跑：报告落盘后除
  「archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md 缺失或空」（属**另一任务 B2** 的产物，
  非本任务范围）外，本任务相关断言（BASELINE.tsv 依据、self-test 读数、补丁冻结、t101 件）全 ok。
- **lane B 收口复核（L1 lead，2026-12-04，B1–B3 全部落盘后）**：`gate.sh --lane b` 独立重跑 **rc=0**（8 项全 ok）。
  `send-preflight.sh --self-test` 独立复跑 **5/5 ok rc=0**。B3 抽样复跑：`boot-img-cmdline.py --dump` 回读
  cmdline 逐字含 `initcall_debug` 与 `dyndbg="file drivers/gpu/drm/msm/* +p"`，header_version=2 不变；
  新镜像 sha256 `025a317f…` 与 T101.md 12-03 实验 1 的 `boot-elden-lts72-dbg-20261203.img` 逐位相同
  ——确定性重打包（同 payload + 同追加 cmdline ⇒ 同字节），与既有实测件交叉印证，非异常。
  越界：本 lane 足迹 = `M scripts/send-preflight.sh` + 3 份新报告 + `reports/artifacts/send-preflight/*` 新 receipt
  + `out/t101-dbg-20261204/`（out/ 不入库）；`patches/upstream/` 冻结（gate 断言 ok）、TASKS 状态文件未动。
- `git status --porcelain` 越界核对：本轮改动仅
  `M scripts/send-preflight.sh` + 新增本报告与 preflight/self-test receipt（脚本产物）；
  其余改动项（`TASKS/NEXT.md`、`TASKS/next/*`、`reports/android-native-runtime-selection-*`、
  `scripts/atl-p0-build.sh`、`t101-*`、`.pi/plans/…`）为同轮其它任务/lane 的在飞文件，非本任务触碰。
