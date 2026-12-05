# PLAN: 2026-12-05 第二十轮 — limbus 剩余三键 + ATL 默认档 + sessions 指针迁移 + DTS v10 delta

> 骨架 = `scripts/round-new.sh`（lane a–d）。账 = `.pi/plans/2026-12-05-第二十轮-limbus三键-ATL默认档-sessions指针-DTS-delta/`。
> 用户 2026-12-05 15:5x：「可以，继续派发」⇒ 承接第十九轮各 lane 的**唯一下一步**。
> 常设授权覆盖 备料/编译/上机/简洁草案/可复现/diff+回滚；**两闸仍在**：外发补丁/信件前 `send-approval.sh --request`；写设备槽位/分区走 `device-lock.sh` + 显式回滚。**本轮零外发**。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `48439fa188`，worktree clean，与 github/origin 同点 | `git log --oneline -1` |
| 上一轮 | 第十九轮 4 lane gate a–d 全 rc=0；`check-doctor` rc=0；reports 孤儿 0 | `.pi/plans/2026-12-05-第十九轮-.../` |
| limbus | 单键 `ro.product.name` **阴性**（`Root_Detection` 1→1、kill 2→2、存活 1.1 s）；剩余单键矩阵 = fingerprint 前两段 / `ro.build.flavor` / `ro.product.device` | `TASKS/next/T57.md` 末节 |
| ATL | `sample_unity` 已 `5-window ran_ok`（仅 `ATL_DIRECT_EGL=1` 支）；默认档仍在 `native_window.c:458` 崩（NULL window → `XGetWindowAttributes`，`si_addr=0x968`）；两 hunk 修法已出件未应用 | `reports/atl-vulkan-wsi-20261205.md` §2.1 |
| 精简 | 第二轮已出仓 281 件；`TASKS/sessions` 还余 176 篇不能移（是 reports 孤儿门唯一指针源） | `reports/trim2-20261205.md` |
| 上游 | DTS v10 `1/2` 已 applied（`65f5541efa94`），applied `2/2` 是 v7 内容 ⇒ v10 `2/2` 有 `+vin12/vin34/vin5/vin7-supply` 真增量，12-10 应发 delta | `reports/upstream-batch-20261209-20261205.md` |
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；adb 仅 P40pro（禁碰） | `scripts/device-ctl who` |
| vscreen | `lob-remake` 可用 | `vscreen list` |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate | 依赖 | 资源槽 |
|---|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-dsf2` | `out/limbus-keys3-20261205/`、`reports/limbus-keys3-20261205.md`、`patches-userland/droidloom-single-key-*-20261205/`（新目录） | `gate.sh --lane a` | 设备锁 | `device-job.sh`（整笔） |
| b | worker | `custom.ustc-pool/ustc-dsf2` | `~/.local/atl-20261205-patched`（新前缀，`atl-20261204` 只读）、`scripts/atl-vulkan-wsi.sh`（可改）、`out/atl-t110-20261205/`、`reports/atl-default-arch-20261205.md` | `gate.sh --lane b` | 无 | vscreen `lob-remake` |
| c | worker | `custom.ustc-pool/ustc-glm` | `TASKS/sessions/`（余 176 篇中可迁移者）、`TASKS/dim/`、`reports/`（新指针件）、`versions/trim3-20261205.tsv`、`scripts/trim3-20261205-rollback.sh`、`reports/trim3-pointer-20261205.md` | `gate.sh --lane c` | 无 | 无 |
| d | worker | `custom.ustc-pool/ustc-glm` | `patches/upstream/elden-dts-v10-delta-20261205/`（新）、`reports/dts-delta-prep-20261205.md`、`out/dts-delta-20261205/` | `gate.sh --lane d` | 无 | 无 |
| P | 收口 | — | `TASKS/**` 主干、`INDEX.md`、`PITFALLS/`、git commit/push | `close-txn.sh` | a–d | — |

## 2. 各 lane 判据要点

### a — limbus 剩余三键（**每条都是独立单变量**）
1. 顺序：`ro.build.fingerprint`（**只改第 1 段 brand**）→ `ro.build.flavor` → `ro.product.device`。每条：前置门 `resolve-activity` → 只改该键 → 重启 cell → 判据（`.hkr` `Root_Detection` ∧ `Kill Process` 计数 ∧ 存活秒数）→ **逐字节回滚**再进下一条。
2. 变量隔离硬线：**一次只改一个键**；`ro.build.fingerprint` 第 2 段是 init `property_derive_build_fingerprint()` 自动派生，不属改动（要如实注明）。
3. 若某键让 `resolve-activity` 失败（已知副作用），**该键判「不可单变量测」并停在该条**，不修 PM 面（那是另一件）。
4. 报告 `reports/limbus-keys3-20261205.md`：三键 × 三判据表 + 前置门读数 + 回滚 sha + 锁窗 + 结论（哪条键 = 判据 / 全部阴性 ⇒ 属性面整体削弱，下一档改看 `libbinder` 内容面）。

### b — ATL 默认档（把 `native_window.c` 两 hunk 落地）
1. 新建 **`~/.local/atl-20261205-patched`**（`cp -a` 自 `atl-20261204`，原树只读），在 `src/libandroid/native_window.c` 按报告 §2.1 加两 hunk 校验：句柄为 0/无效时 `bionic_vkCreateAndroidSurfaceKHR` 返回 `VK_ERROR_INITIALIZATION_FAILED`，`vkCreateXlibSurfaceKHR` 失败时不再回报 `VK_SUCCESS`。
2. 重编 `bionic_translation`（`libandroid`）与 ATL，跑 **默认档**（**不设** `ATL_DIRECT_EGL`）矩阵 5 枚。
3. 判据：`sample_unity` **不再 SIGSEGV**（干净 `vulkan`/`VK_ERROR_INITIALIZATION_FAILED` 归因即可算「不崩」），另 4 枚仍 `5-window ran_ok`；`ATL_DIRECT_EGL=1` 档不得回归。
4. 结论要回答一条：**默认档要不要也建 X11 子窗**（要/不要 + 依据 + 代价），写进报告。
5. 硬线：只改新前缀；`atl-20261204` 只读；GUI `vscreen exec lob-remake`；不装系统包。

### c — `TASKS/sessions` 指针迁移（让余 176 篇可移）
1. 先用 `python3 scripts/reports-orphan-check.py --check` 与 `--verbose` 弄清「哪 176 篇 sessions 是哪些 reports 的唯一指针」；把这些指针**上移到角度层**（`TASKS/dim/D##.md` 或 `reports/*.md` 的合规指针行：单行 ≤4 篇 + 一句真用途），再移 sessions 出仓到 `~/elden-cache/trim3/20261205/`。
2. 判据：`reports-orphan-check.py --check` 仍 **0 孤儿**、`check-doctor` rc=0、`check-doc-assets` rc=0、`PITFALLS` 台账行数不变、无死链。
3. 账 + 回滚：`versions/trim3-20261205.tsv`、`scripts/trim3-20261205-rollback.sh`（幂等 + `--dry-run`）。
4. **不许**「为了让门变绿而删指针」：指针必须指向真实存在的件或明确写「已出仓 → 归档路径」。

### d — elden DTS v10 `2/2` delta 备料（**只备料，不发**）
1. 目录 `patches/upstream/elden-dts-v10-delta-20261205/`：cover + 1 枚 delta（`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 相对**已 applied 件**的增量，即 `+vin12/vin34/vin5/vin7-supply` 与注释改写），基线 = 当前 main（`f6e7ffc9`）+ 已 applied 状态。
2. 四道门实测：`git apply --check`、`checkpatch.pl --strict`（0 ERROR）、`scripts/msg-style-check.py`（GREEN）、`dt_binding_check` rc=0（本系列 0 binding 变更 ⇒ 诚实 SKIP 也可，写清理由）、`dtbs_check` 在真 DTB 上新增诊断 0。
3. `SEND.sh --dry-run` 必须跑（收件人/断言），**不 `--send`**；报告写 `send-approval.sh --request` 的调用方式与呈报摘要要点。
4. 报告 `reports/dts-delta-prep-20261205.md`：applied 件 sha（`65f5541efa94` / `ca0eb21c2777`）、delta `diff --stat`、四道门读数、回滚（撤目录即净）、**不发声明**。

## 3. 不改动声明

- **外发零动作**：lane d 只备料 + dry-run。
- 设备仅 lane a（整笔持锁、零槽位/分区写入、`adb -s`、`MDX5T…` 禁碰）。
- GUI 仅 lane b（`vscreen exec lob-remake`），禁 `:0`。
- 各 lane 不碰 `INDEX.md`/`TASKS/*.md` 主干（lane c 例外仅限 `TASKS/dim/`、`TASKS/sessions/`、`reports/`）；父代理收口统一改 SSOT。
- 不 `git commit`/`push`。

## 4. 复核安排（不压 L0）

| lane | 复核方式 |
|---|---|
| a | 独立重跑 gate + 亲自 `ssh elden` 核三键 `.hkr` 与 getprop 现值 + 核回滚 sha |
| b | 独立重跑 gate + 自跑默认档矩阵 1 枚（`sample_unity`）+ 核 patch diff 与 `nm`/日志原文 |
| c | 独立重跑 gate + 亲自跑 `reports-orphan-check --check` 与 `check-doctor` + 抽 2 条出仓件回算 sha |
| d | 独立重跑 gate + 亲自 `git apply --check` + `checkpatch` + `SEND.sh --dry-run` |

**阴性对照**：每条 lane 桩报告必红；a 另加「一次改两个键 ⇒ 判红」；c 另加「孤儿数 >0 ⇒ 判红」；d 另加「`send-approval` 未跑/无 dry-run 读数 ⇒ 判红」。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 15:5x | — | 承接上轮唯一下一步，4 lane 并行，零外发 | 用户「可以，继续派发」 |
| 2026-12-05 15:5x | a | 三键串行、一次一键；PM 失败即停该键 | 上轮六键同改致 PM 不可解析 |
| 2026-12-05 15:5x | b | 新前缀 `atl-20261205-patched`，原树只读 | 保护可复现基线 |
| 2026-12-05 15:5x | d | 只备料 + dry-run；12-10 发信前另起 `send-approval --request` | 外发闸 |
