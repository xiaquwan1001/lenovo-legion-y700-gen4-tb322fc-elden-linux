# PLAN: 2026-12-05 第十九轮 — limbus 单键实验 + ATL Vulkan WSI + 精简第二轮 + 上游 12-09 批次

> 骨架 = `scripts/round-new.sh`（lane a–d）。账 = `.pi/plans/2026-12-05-第十九轮-limbus单键-ATL-Vulkan-WSI-精简2-上游批次/`。
> 用户 2026-12-05 14:3x：「可以继续派发」⇒ 承接第十八轮四条线的**下一步**（不是新开方向）。
> 常设授权（`AGENTS.md` 2026-12-05）覆盖 备料/编译/上机/简洁草案/可复现/diff+回滚；**仍保留两闸**：外发补丁/信件前 `send-approval.sh --request`；写设备槽位/分区走 `device-lock.sh` + 显式回滚。**本轮零外发**。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `ce922ab658`，worktree clean，与 github/origin 同点 | `git log --oneline -1` / `git ls-remote` |
| 上一轮 | 第十八轮 4 lane gate a–d 全 rc=0，`check-doctor` rc=0 | `.pi/plans/2026-12-05-第十八轮-.../` |
| limbus | T57 剩余候选已收敛为**属性面**：app 与 `getprop` 同一 property area，约 25 个品牌实键；下一步 = 只改 `ro.product.name` 单键 | `TASKS/next/T57.md`、`reports/limbus-t57-next-20261205.md` |
| ATL | 真墙①（OpenSLES）与②（GLES/SurfaceView，实为判据 #839）已跨过；**真墙③ Vulkan WSI 未动**（`sample_unity` 在 `bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR` 崩） | `reports/atl-gles-surface-20261205.md`、`archive/20261219-reports-old/t105-atl-p1-20261204.md` |
| 精简 | 第十八轮清掉 491 MB + 41 孤儿；lean-audit 余项 = `TASKS/sessions` 350 孤儿、`PITFALLS` 索引正文重复 65.7 KB、reports 同主题 8 组 | `.pi/plans/lean-audit-20261203.md` |
| 上游 | 12-09 批次到期项（A2 v3 / P3 / pas dtbfw / camss v2）+ DTS v10 ping（12-10）+ pstore（12-14） | `TASKS/UPSTREAM.md` §7 |
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；adb 侧仅 P40pro（他人机，禁碰） | `scripts/device-ctl who` |
| 资源 | 28 核空闲；`vscreen lob-remake` 可用 | `pi-load --brief` |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-dsf2` | `out/limbus-singlekey-20261205/`、`reports/limbus-single-key-20261205.md`；droidloom 侧改动只在 cell/droidloom 源（仓内经 `patches-userland/` 留 diff，若产生） | `gate.sh --lane a` | 设备锁 | 设备锁 `scripts/device-job.sh`（整笔） |
| b | worker | `custom.ustc-pool/ustc-dsf2` | `scripts/atl-vulkan-wsi.sh`(新)、`out/atl-t109-20261205/`、`reports/atl-vulkan-wsi-20261205.md`；可改 `scripts/atl-run.sh`/`atl-gles-surface.sh` | `gate.sh --lane b` | 无 | vscreen `lob-remake`（独占） |
| c | worker | `custom.ustc-pool/ustc-glm` | `TASKS/sessions/`（只移孤儿 + 补 `README-trim2.md`）、`PITFALLS/README.md`（索引列缩成主题，行数不减）、`reports/*`（只把同主题旧篇出仓）、`versions/trim2-20261205.tsv`、`scripts/trim2-20261205-rollback.sh`、`reports/trim2-20261205.md` | `gate.sh --lane c` | 无 | 无 |
| d | researcher | `custom.ustc-pool/ustc-glm` | 只读；新件 `reports/upstream-batch-20261209-20261205.md`（+ `reports/artifacts/upstream-batch-20261205/`） | `gate.sh --lane d` | 无 | 无（需读网：patchwork/lore API） |
| P | 收口 | — | `TASKS/**`、`INDEX.md`、`PITFALLS/`、git commit/push | `close-txn.sh` | a–d | — |

## 2. 各 lane 判据要点

### a — limbus 单键实验（`ro.product.name`）
1. **前置门先过**：`resolve-activity` 必须能解析 limbus launcher（上次六键同改导致 PM 层不可解析，副作用必须先修/规避）；仍是 `No activity found` ⇒ **停手报「前置门未过」**，不许硬改。
2. 只改 **`ro.product.name` 一个键**（`aosp_cf_arm64_only_phone` → 中性名，如 `elden`），在 droidloom 侧（`development.rs` bind_product_properties 或等价注入）编译 + 重启 cell；**零槽位/分区写入**。
3. 判据三件：`.hkr` `Root_Detection` 是否翻 0 ∧ 进程存活 >60 s ∧ `E AppSealing: Kill Process` 计数；**阴性对照** = 回滚该键后仍 kill（20059）。
4. 回滚：**逐字节还原**（记改前后 sha256）+ 一条命令级回滚路径。
5. 报告 `reports/limbus-single-key-20261205.md`：前置门读数、改动 diff（文件 + 行）、getprop 改前/改后、`.hkr` 改前/改后、kill 计数、存活时长、回滚核实、设备锁时间窗。

### b — ATL 真墙③ Vulkan WSI
1. 目标：`sample_unity` 从 `3-native/vulkan` 崩（`bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR`）前进；或给 **ATL 源码 file:line 级定因**（哪条 WSI 路径没实现/形状不对 + 上游做法）。
2. 手法：读 ATL `libvulkan`/WSI 实现（`~/.local/atl-20261204` 只读）→ 在 `out/atl-t109-20261205/` 做最小 C 桩复现崩 → 修/绕后重跑。
3. 不回归：`demo_app`/`gles3jni`/`sample_sdl2_app`/`ndk_sample_endless_tunnel` 仍 `5-window ran_ok`（第十八轮基线），`sample_unity` 行必须在矩阵里。
4. 硬线：GUI 一律 `vscreen exec lob-remake`，禁 `:0`；不装系统包；`~/.local/atl-20261204` 只读。
5. 报告带失败调用栈原文、`git diff --stat`、回滚。

### c — 精简第二轮（文档层，**只删/移/合并，不改语义**）
1. `TASKS/sessions/` 孤儿（对 `INDEX.md`/`TASKS/README.md`/`NEXT.md`/`dim/`/`next/`/`PROGRESS.md` 反查基名命中 0）→ 移出仓到 `~/elden-cache/trim2/20261205/`，留 `TASKS/sessions/README-trim2.md`（一句话 + 名单指针）。**单遍 grep，禁逐文件循环**。
2. `PITFALLS/README.md`：索引行的「正文」缩成一句主题（正文真源 = `PITFALLS/sessions/*`）；**台账行数必须不变**（`grep -c '^| [0-9]'` 前后同值）、每行 ≤800 B（doctor §8）。
3. `reports/` 同主题日更序列（≥4 篇/组，如 `mail-triage`/`comm-track`）→ 留最新一篇 + 一行「前序 N 篇见 `~/elden-cache/trim2/...`」，其余出仓；出仓后**重跑** `scripts/reports-index.py`。
4. 账 + 回滚：`versions/trim2-20261205.tsv`、`scripts/trim2-20261205-rollback.sh`（幂等 + `--dry-run`）。
5. 门不得变差：`check-doc-assets.sh` rc=0、`check-progress-counts.sh --selftest` rc=0、`check-doctor.sh` rc=0、`docs-health` FAIL ≤ 现值。

### d — 上游 12-09 批次备料（只读 + 出清单，不发）
1. 现查（patchwork REST + lore 按 MID）：A2 battmgr v3、P3 dpu gamma、`M1-U6 pas dtbfw`、camss v2、elden DTS v10 1/2、pstore ram initrd —— 逐项给「最后人类回帖日期 / 静默天数 / 内容级是否已合入（树中 marker 现查）」。
2. 出 **12-09 / 12-10 / 12-14 动作清单**：每项 = 到期日 / 动作（ping / 不动作 / 判废重做）/ 依据 / 命令草案（含 `send-approval.sh --request` 措辞要点），**不发**。
3. D10 通信窗口增量（上一轮终点 → 本轮开工）：新信数 / 人类信 / 与在飞系列的关联。
4. 报告 `reports/upstream-batch-20261209-20261205.md`：每条读数附命令与原文摘录（MID、state、日期）。

## 3. 不改动声明

- **外发零动作**（lane d 只出草案与命令）。
- 设备仅 lane a，`device-job.sh` 整笔持锁；零槽位/分区写入；`adb` 一律 `-s`；`MDX5T…` 禁碰。
- GUI 仅 lane b（`vscreen exec lob-remake`），禁 `:0`。
- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/*.md` 主干/`versions/vk-*`/ledger）——lane c 例外仅限 `TASKS/sessions/` 内文件与其新 README；父代理统一改 SSOT。
- 不 `git commit`/`push`（父代理收口）。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核方式 |
|---|---|
| a | 独立重跑 `gate.sh --lane a` + 亲自 `ssh elden` 核 getprop 改后值与 `.hkr` 最新件 `Root_Detection`（不信自报）+ 核回滚 sha |
| b | 独立重跑 `gate.sh --lane b` + 自跑一次 5 枚矩阵 + 核 `sample_unity` 行与调用栈原文 |
| c | 独立重跑 `gate.sh --lane c` + 亲核 `PITFALLS` 台账行数不变 + 抽 2 条出仓件回算 sha + 亲自跑 `check-doctor` |
| d | 抽 3 条 MID 用 patchwork API 回查 state/日期 + 核「已合入」marker 命令可复跑 |

**阴性对照**：每条 lane 桩报告必红；lane a 另加「前置门未过仍写结论 ⇒ 判红」；lane c 另加「台账行数减少 ⇒ 判红」；lane d 另加「无 MID/无命令的条目 ⇒ 判红」。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 14:4x | — | 4 lane 承接上轮下一步，零外发 | 用户「可以继续派发」 |
| 2026-12-05 14:4x | a | 先过 `resolve-activity` 前置门，未过则停手报备 | T57 上次六键同改触发 PM 副作用 |
| 2026-12-05 14:4x | c | 只做文档层第二刀，`INDEX`/`TASKS` 主干留父代理 | 与 doc 门、计数门耦合最重 |
| 2026-12-05 14:4x | d | 只出 12-09 批次清单与命令草案，不执行 | 外发闸未过 |
