# 第七十八轮 PLAN（2026-12-11 17:4x 派发）

> L0 = 本会话。五条 lane 并行派发（`custom.ustc-pool/*`），**零外发**（不发邮件 / 不投上游 / 不改 MR）。
> 设备是单资源：lane A/B/E 都要上机 ⇒ 一律经 `scripts/device-lock.sh`（等锁不算失败，**不得并行绕锁**）。
> 写路径互不重叠（下表「边界」列即白名单）；SSOT（`TASKS/`、`INDEX.md`、`AGENTS.md`）只有 L0 写。

## 0 起点（r77 收口读数）

- r77 `gate.sh --all` = **PASS=22 / FAIL=0 / SKIP=0**；一页 = `reports/round-77-summary-20261211.md`。
- 设备在役（全部 divert + `apt-mark hold`）：phoc `acfd3d9e…`、phosh-osk-stevia `55a7aba7…`、phosh elden8 `daba3194…`、内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`。
- 用户侧未过闸：**H41**（elden8 三分钟）、**H42**（lane C 插拔）、H16（ping 日历）、H39（12-13 发件）、H29（pipewire issue 手工创建）。

## 1 lane 表

| lane | 角色 | 目标 | 边界（写权白名单） | 交付 | gate |
|---|---|---|---|---|---|
| **A** `t127-tools` | impl-worker | T127 D1：出 `ds-probe`（读 `zphoc_device_state_v1` capabilities）+ `uhid-kbd`（制造「像物理键盘」的 HID），交叉编 aarch64 并装到设备 `/usr/local/bin` | `tools/ds-probe.c`、`tools/uhid-kbd.c`、`scripts/build-sim-tools.sh`（新）、`out/tools-r78/`、`reports/t127-d1-tools-r78-20261211.md`；设备只写 `/usr/local/bin/{ds-probe,uhid-kbd}` | 两个静态 aarch64 ELF + 设备侧读数（capabilities 位；插拔后 `/proc/bus/input/devices` 回 9） | 主机 `file` 见 `aarch64`；`ds-probe` 在设备打出 capabilities；`uhid-kbd` create/destroy 后设备数 = 9 |
| **B** `t127-calib` | impl-worker | T127 D2+D4：E5 三点标定（`TouchPoints` + `uinput-touch long-press` + grim bbox）定 `device-ctl` 的 transform 公式（`PITFALLS #895` 镜像支），并把 `ux-capture.sh` 的 `mouse` 动词从 ydotool 改 `wlrctl pointer` | `scripts/device-ctl`、`scripts/ux-capture.sh`、`scripts/touch-calib.sh`（新）、`reports/t127-e5-calibration-r78-20261211.md` | 三点实测残差 + 选定公式（含阴性对照：镜像符号写反必须被判不一致）；`ux-capture --selftest` 仍 rc=0 | `touch-calib.sh --selftest` rc=0 且报告含 3 点残差；`device-ctl` 与 `ux-capture` 改动后各自 `--selftest` rc=0 |
| **C** `aw88461-v2` | impl-worker | 台账 B23 备料：0003 改 `devm_regulator_get_enable()`（不是 `_optional` 吞 `-ENODEV`）+ 折入 deferred 0011 与 shutdown/I2SEN/`Fixes:` 三类 Medium | `patches/upstream/aw88461-v2-20261213/`、`reports/aw88461-v2-0003-fix-r78-20261211.md` | 0/2 或 1/1 替换件 + 门读数 | patch 能在 01..10 之后 `git apply --check` rc=0；checkpatch 0E/0W；`msg-style-check.py` GREEN；**不发** |
| **D** `d10-mail` | mail-io | 常设通信 lane：INBOX 分诊 + bot-review 扫（只扫真投过系列，`--cache-ttl 1800`）+ 12-12 ping-06 当日三步预演（dry-run，不实发）+ Mobian/phosh MR/issue 状态 | `reports/d10-monitor-r78-20261211.md`、`out/mail-r78/` | 待回计数 + bot 未处理计数 + ping-06 预演 rc | 报告含「待回 = N（人）」与 bot-review rc；**发送台账 sha 不变** |
| **E** `camera-front` | physical-exec | 前摄取帧（r76 只写 profile 未跑）：`gc08a8 12-0031 → csiphy4 → csid1 → vfe1_rdi0 → /dev/video3`，两轮独立复跑 | `reports/camera-front-r78-20261211.md`、`out/camera-front-r78/` | 两轮帧读数（bytes/nonzero/stddev）+ 判据结论 | `camera-frame-gate.sh --judge` 两轮均 PASS，或诚实 FAIL 并给链路卡点 |

## 2 依赖与资源

- **设备串行**：E（短）→ A（装件）→ B（标定，最长）。三 lane 各自 `device-lock.sh -w 900`，**禁止**用裸 ssh 绕锁。
- lane C 纯主机侧，可与任何 lane 并行；lane D 只读（IMAP + lore），不碰设备。
- 构建：aarch64 交叉编（`aarch64-linux-gnu-gcc` / musl 工具链），非内核构建不占 build-slot；若用 `slots` 则 `slots run elden:<task> --mb 2000`。
- 时间盒：单 lane `timeout -k 60 5400`；连续空转 2 次由 L0 自己做（全局规则 21）。

## 3 验收（本批）

- `bash .pi/plans/2026-12-11-第七十八轮/gate.sh --all` rc=0（三态；交付未到 = SKIP，不冒充 PASS）。
- 每条 lane 一页报告，结论能指回 `file:line` 或命令原始读数。
- **零外发**：`versions/send-log.tsv` / `out/mail-*` / `SENT.md` 不得有新增行（gate 用 sha 判）。
- 设备件：本批只允许新增 `/usr/local/bin/{ds-probe,uhid-kbd}`；已 divert+hold 的三件（phoc/stevia/phosh）**不得改动**（gate 核 sha）。

## 4 已知前提（避免重踩）

- `PITFALLS #893`（uinput inode 抱死）、`#895`（落点镜像）、`#903`（worktree 里躺未部署补丁 + schema 与件同批）、`#904`（件 mtime 必须晚于源）。
- 注入面纪律：给「投递面 + 效果面」两读数，缺一条标 SKIP。
- 假键盘只在 lane A 造、名字带 `elden-sim-kbd`，结束 `UI_DEV_DESTROY`；判据 = 设备数回 9。
- `ydotoold` 的 uinput 设备会被当「物理键盘」是已知矛盾（T127 §2 ①），E3 A/B 需用户授权，本轮**不做**。
- 自编件只放 `/usr/local/bin`（`#654`：覆盖发行版同名路径会被 apt 冲刷）。
