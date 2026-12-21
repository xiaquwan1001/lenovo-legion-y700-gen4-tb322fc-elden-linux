# PLAN: 2026-12-05 第十六轮 — ATL 路线续推（P2 沙箱 + 原生 wrap 真墙）+ D12 裁定 + 常设两面

> 骨架 = `scripts/round-new.sh`（split 形态：`gate.sh` 薄调度器 + `gates/<lane>.sh`）。
> 需求原文（用户 2026-12-05 10:2x CST）：「规划任务并派发」＋「**至少一个用于继续 atl 路线**」。

## 0. 开工实测（父代理，2026-12-05 10:2x–10:5x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `4ddf1f4567`，worktree clean | `git log --oneline -1` / `git status --short` |
| 设备 | 在线 Linux，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`ssh root@192.168.7.1` 通；adb 侧只有 P40pro（他人机，禁写） | `scripts/device-ctl who` |
| 资源 | LOAD OK 28 核 load 6.59 / busy 6% / mem 可申请 15125 MB；build 槽 **26 空**；mem 无预约 | `pi-load --brief` / `build-slot avail` / `mem-slot avail` |
| 磁盘 | `/` 937 G，用 687 G，**可用 203 G**（ATL 产物另有 3.2 G + 前缀 783 M） | `df -h /` |
| 待批台账 | `due=0 scheduled=4 conditions=6 open=10`（四项 scheduled 均在 12-09/10 到期） | `python3 scripts/pending-queue.py --brief` |
| 上一轮 | 第十五轮 5 lane gate a–e 全 rc=0（门禁拆分 + 双 DM 重启复验 + WCN7861 驱动 consumer + 两面） | `.pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/PLAN.md` |
| 上一轮遗留 | 用户 2026-12-05 裁定：`D12` v7(已合入 ca0eb21c) vs v10 2/2 逐 hunk 裁定，**留到下一条会话** ⇒ 本轮 lane e | `.pi/pending/ledger.jsonl` D12 |
| ATL 现态 | P0 四步绿 + P1 六枚 APK 出窗读数齐（2 `ran_ok` / 2 `gl` / 1 `native_symbol` / 1 `vulkan`）；夹具 `scripts/atl-run.sh` 在位；P2 未开工 | `archive/20261219-reports-old/t105-atl-p0-20261204.md` / `archive/20261219-reports-old/t105-atl-p1-20261204.md` / `bash scripts/atl-run.sh --list` |

判断：
- **设备本轮不派 lane**（无到期项；设备动作留给有明确判据的轮次），只保留只读核对；
- **ATL 路线给两条 lane**（用户要求 ≥1）：lane c = P2 沙箱与桌面集成；lane d = 真墙①原生库 wrap 表；
- 两条 ATL lane 的 `vscreen` profile 互斥分配（c=`lob-remake`、d=`lob-render`），**禁碰 `:0`**；
- 本轮**零外发**（无到期件；§7 逐次批准仍有效）。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | researcher | `reports/d10-monitor-20261205-b.md` | `bash .pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gate.sh --lane a` | 无 | 无（只读 API/邮箱） |
| b | researcher | `reports/bot-review-sweep-20261205-b.md` | `... --lane b` | 无 | 无（只读） |
| c | worker | `scripts/atl-sandbox.sh`(新) `scripts/atl-desktop.sh`(新) `reports/atl-p2-sandbox-20261205.md` `out/atl-p2-20261205/` | `... --lane c` | 无 | 无编译；vscreen `lob-remake` |
| d | worker | `reports/atl-native-wrap-20261205.md` `patches-userland/atl-20261205/` `out/atl-wrap-20261205/` `scripts/atl-wrap-repro.sh`(新) | `... --lane d` | 无 | build-slot `y700-elden:atl-wrap --jobs 6`；vscreen `lob-render` |
| e | researcher | `reports/d12-dts-v7-v10-20261205.md` | `... --lane e` | 无 | 无（只读比对） |
| P（父代理） | 收口 + 复核 | `TASKS/NEXT.md`、`TASKS/next/T105.md`、`.pi/pending/ledger.jsonl`、`INDEX.md` | `bash scripts/close-txn.sh` | a–e | — |

## 2. 各 lane 判据要点

- **a（D10 常设通信）**：窗口 = 上一轮收口（2026-12-05 06:4x CST）至本 lane 开工；三面（邮件三箱 / Mobian-salsa+GitHub / phosh+GNOME+fd.o）每个数字配命令行；凭据来源写 `~/.config/pi-auto/tokens.env`；**不得以 keyring 锁作 SKIP 理由**；零外发。
- **b（机器人评审常设全扫）**：先 `python3 scripts/bot-review-check.py --self-test` 出读数，再 `--series-dir patches/upstream` 全扫，与上一轮（64 目标 / 未处理 0 / rc=2）对照；出 `[High]` 当轮判真伪（只判不改）。
- **c（ATL P2：沙箱 + 桌面集成）**：
  - `scripts/atl-sandbox.sh`：bwrap 包装（per-apk 数据目录 + 只读绑定 + 宿主 portal），**自剥显示变量 + 只认 vscreen profile + 内层断言**（照 `scripts/atl-run.sh` 的既有硬约束）；
  - `scripts/atl-desktop.sh`：生成/安装/卸载 `.desktop`，`--residue <prefix>` 契约 = rc0 残留 0 / rc1 列出残留；
  - 两脚本 `--self-test` **离线、非 GUI、≤60 s**，各 ≥5 断言且**至少一条阴性断言**（输出含 `NEG` 行）；
  - 真跑判据：`demo_app.apk` 在沙箱内 `vscreen lob-remake` 出窗（`window_hit=1`、`ran_ok`）；安装→卸载后 `--residue` rc0。
- **d（ATL 真墙①原生库 wrap 表）**：对 `ndk_sample_endless_tunnel.apk` 的 `failed to link libgame.so` 给出**可复现命令级定因**（`nm -D` / linker 错误原文 / wrap 表缺项点名）；可修则在 `patches-userland/atl-20261205/` 出最小补丁并重编验证；**不回归** = `gles3jni` 仍 `gl`、`sample_sdl2_app` 仍 `gl`、`demo_app` 仍 `ran_ok`。不可修也要给出「断在哪一行 + 下一最小实验」。
- **e（D12 v7 vs v10 逐 hunk）**：以已合入 `ca0eb21c`(v7) 与 `archive/topics/patches-upstream/elden-dts-v10-20261126/` 的 v10 2/2 为输入，**逐 hunk 出裁定表**（发 delta / 不做 + 依据），复现 3708 vs 4021 B 口径；只读，不改 DTS、不外发。

## 3. 不改动声明

- 零外发：不投补丁/邮件/MR/issue/评论；不 `git push`。
- 设备：本轮不派设备 lane；如需读数一律只读（`ssh` 查询），**禁写盘/禁刷槽**。
- 各 lane 不碰领域层 SSOT（`INDEX.md` / `TASKS/**` / `versions/*` / `.pi/pending/ledger.jsonl`），父代理收口时同步。
- 禁在用户 `:0` 建窗：一切 GUI 走 `vscreen exec <profile>`（全局规则 16）；lane c 用 `lob-remake`、lane d 用 `lob-render`，**同 profile 不并发**。
- 构建一律 `build-slot take/drop`（lane d 需重编时），并行度用授予值。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a–e | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane <id>` + 抽样现查（邮件窗口/LIVE API 计数、bot rc、两脚本 `--self-test`、tunnel 复跑、hunk 计数） | 退出码 + 关键数字 |

**阴性对照（门必须会红）**：每条 lane 的 gate 内置「桩产物/桩报告 ⇒ 红」；lane c 额外要求 `--residue` 在伪造残留目录上 rc=1；lane d 要求「报错原文缺失 ⇒ 红」。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 10:5x | — | ATL 续推给两条 lane（P2 沙箱 c / 原生 wrap d），profile 分配 `lob-remake` / `lob-render` | 用户「至少一个用于继续 atl 路线」+ T105 §3 P1/P2 划分 |
| 2026-12-05 10:5x | — | 本轮不派设备 lane | 无到期项（`pending-queue --brief` due=0），且 ATL 两 lane 全主机侧 |
| 2026-12-05 10:5x | e | D12 只读比对，不预置「发 delta」结论 | ledger D12 trigger「只读比对 + 备料」 |
