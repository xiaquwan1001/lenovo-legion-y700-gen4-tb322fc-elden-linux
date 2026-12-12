# DPU 卡死/重启 证据报告 — 20261212

> 设备：TB322FC / elden（HA2EXB0E），内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（Dec 11 10:05:35 build）
> 采集：2026-12-12 11:11–11:25 CST，**纯只读 ssh**（`root@192.168.7.1`），设备侧零写盘；证据包 `out/dpu-hang-20261212/`（17 文件 / 334,985 B；原写 `~/hw-stability/evidence/inbox/…`，该仓 2026-12-12 11:4x 被退役归档，证据已从 `~/archive/2026-12-12-hw-stability-retirement/hw-stability-tree.tar.zst` 原样取回仓内）
> 用户报告：「平板的 DPU 好像有问题会让整机卡住重启」

## 1. 数字结论

| boot | 起（monotonic 反推） | 止 | 存活 | **结束方式** | dpu error 行 | 其中 vblank timeout | **真 wdt/lockup/panic 行** |
|---|---|---|---|---|---|---|---|
| -7 | 12-11 10:06:49 | 12-11 10:08:32 | 103 s | **突然中断** | 0 | 0 | 0 |
| -6 | 12-11 10:08:46 | 12-11 22:44:47 | 12 h 36 m | **突然中断** | 8 | 4 | 0 |
| -5 | 12-11 22:45:32 | 12-12 00:15:11 | 1 h 30 m | **突然中断** | 12 | 6 | 0 |
| -4 | 12-12 00:15:51 | 12-12 00:56:00 | 40 m | **突然中断** | 8 | 4 | 0 |
| -3 | 12-12 00:56:52 | 12-12 01:30:56 | 34 m | **突然中断** | 0 | 0 | 0 |
| -2 | 12-12 01:31:30 | 12-12 09:08:20 | 7 h 37 m | 干净关机（预期，被我们关掉） | 4 | 2 | 0 |
| -1 | 12-12 09:08:50 | 12-12 09:15:36 | 6 m 46 s | 干净关机（预期，09:08 `fastboot boot` 回归） | 0 | 0 | 0 |
| 0 | 12-12 09:15:35 | 存活至采集 | 2 h | 存活 | 0 | 0 | 0 |

- **5/8 次 boot 突然中断**（`-7/-6/-5/-4/-3`，0 条 PID-1 关机行；journal 在 `/var/log/journal` 持久化，故「无关机行」= 真截断），每次截断后 **14–52 s** 内重启（-7→-6 14 s、-6→-5 45 s、-5→-4 40 s、-4→-3 52 s、-3→-2 34 s）。
- `-2/-1` 的干净关机与已知预期一致（`patches/upstream/aw88461-v2-20261220/BOARD-TEST.md` 的 09:08 上机回归），**不计入故障**。
- **0 条**真看门狗/崩溃指纹（`soft lockup`/`hard lockup`/`rcu stall`/`BUG:`/`Oops`/`panic`/`Call trace`/`Unable to handle`），grep 命中 8 行全为良性：**`watchdog: Hard watchdog permanently disabled`**、`watchdog: NMI not fully supported`、cmdline 的 `panic=15`、ramoops 注册行。
- **0 条** iommu/SMMU fault；**0 条** `command DMA timeout`/`panel init … failed`/`-5`（即**不是**既有 Q28 坏发指纹）。
- `DSI PLL(0) lock failed, status=0x00000000` ×4 + `orphan reparent failed: -110` ×4 出现在**每一次** boot（含当前健康 boot）⇒ **无区分度**，与 `.pi/memory/failures-kernel-display.md` 既有结论一致。
- 当前 boot 显示链路健康：`card0-DSI-1=connected`、`drm:dri` name=`msm dev=ae01000.display-controller`、背光 `aw99706` brightness 1024/4095 bl_power=0、IRQ `msm_mdss`=4964 / `dsi_isr`=41 / `dp_display_isr`=0、dmesg 无 dpu error。

**首个可疑行（逐字，boot -6，wall 12月 11 19:05:02，uptime 32175 s）**
```
[32175.788055] elden kernel: [drm:dpu_encoder_phys_vid_wait_for_commit_done:549] [dpu error]vblank timeout: 400000
[32175.788105] elden kernel: [drm:dpu_kms_wait_for_commit_done:531] [dpu error]wait for commit done returned -110
```
**离截断最近的一次（boot -5，末次 uptime 4998.43 s，381 s 后整机截断）**
```
[ 4998.376228] elden kernel: [drm:dpu_encoder_phys_vid_wait_for_commit_done:549] [dpu error]vblank timeout: 400000
[ 4998.432379] elden kernel: [drm:dpu_kms_wait_for_commit_done:531] [dpu error]wait for commit done returned -110
```

## 2. 初判：驱动 vs 硬件

**显示面 = 驱动/软件楔死的证据较强；「整机卡住后自动重启」这一步 = 无软件指纹，硬件/PMIC 侧复位不能排除。**

- 判「显示面是驱动」的依据：`vblank timeout: 400000` + `-110` 都是 **vid-mode encoder 等不到 vblank/commit-done**（超时值 400000 µs 打满），无 iommu fault、无 DSI 命令 DMA 超时 ⇒ 不是总线/PHY 传输错，而是**中断/帧完成事件没来**（DPU 侧状态机楔死）。同一内核在 `-2` 上出现同样两条却继续存活 7 h 37 m 并干净关机 ⇒ **单发 vblank timeout 不致命**，它是楔死的「显示器」而非唯一原因。
- 判「整机复位无软件指纹」的依据：`Hard watchdog permanently disabled` ⇒ 不可能是 APSS WDT 自复位；journal 持久化但 5 次截断前 **0 条 panic/Oops**，且采集时 `/sys/fs/pstore/` **为空**（ramoops 已由 `console=ramoops` 注册，真 panic 应留 `dmesg-ramoops-N`）⇒ 不支持「panic→`panic=15` 重启」。
- 因此「卡住 → 14–52 s 后自己起来」这一形态，最可能是 **SoC 级完全僵死 + PMIC/PS_HOLD 级复位**（或人断电后重开，当前仪器分不开）。**旁证**：`rtc0 = rtc-pm8xxx` 计数 `since_epoch=2202451`（≈25.5 天连续计数、未归零）⇒ 事件窗口内未发生整颗 PMIC 掉电/电池断开，复位是 **warm reset**。
- ⚠️ 顺带坐实一个**仪器缺陷**（会影响一切后续归因）：boot 早期 wall clock 不可信——`rtc0` 读数为 **1970-01-26**、8 次 boot 里 5 次首条日志被打上陈旧常量 `Thu 2026-11-05 23:40:21`，实测 boot 起点偏差 15–56 min（NTP 起来后跳正）。**凡用 wall clock 判「上次死机到本次启动间隔」的旧脚本结论都需复核**；本次表格的 boot 起点一律用「末条 wall − 末条 monotonic」反推。

## 3. 下一步最小判别实验（只写方案，未执行）

按「先造指纹、再分因」排序，每步单变量：

1. **先补指纹（必要前提，否则永远只能猜）**：下一次 `fastboot boot` 的 cmdline 加 `hardlockup_panic=1 softlockup_panic=1 watchdog_thresh=10 sysrq_always_enabled`，并**保持 ramoops/pstore 不被清**；同时用 `scripts/serial-logger.sh` 接 `ttyACM0` 全程记录（t=0 现场，替代挂死时不可用的 ssh）。判据：若为 SoC 僵死，`hardlockup_panic` 会在 ~10 s 内打印回溯并留 `dmesg-ramoops-N`；若 pstore 仍空且无串口输出，则「复位发生在内核之外」成立（硬件/PMIC 方向）。
2. **分清 DPU 楔死与整机僵死的先后**：同一 boot 内跑心跳探针（`ping 192.168.7.1` + 0.5 s 间隔 `cat /proc/interrupts | grep msm_mdss`），复现时看 **IRQ 计数先停还是网络先死**。IRQ 先停 = DPU 楔死拖死整机；网络先死 = 整机僵死另有主因（DPU 只是同窗口受害者）。
3. **给 vblank timeout 定级**：`-2` 已证明单发不致命；下一步只在 `drm.debug=0x1e`（DPU/DSI debug mask）下复现，抓 `dpu_encoder_phys_vid` 在 timeout 前后的 `pending_commit/ctl_start` 状态与 `mdss` genpd 状态，判断是 **encoder 状态机未推进** 还是 **vblank IRQ 丢失**（后者会指向 clock/genpd 而非 DPU 编解码逻辑）。
4. **硬件侧只读排除（需父会话/用户放行再动）**：读 PMIC/PON 复位原因寄存器（`spmi` 只读读法）+ `/sys/class/power_supply/*` 与电池温度曲线，确认 5 次截断对应「PON_KPDPWR/RESIN/UVLO 中的哪一种」。

## 4. 未采到的项与原因

| 项 | 状态 | 原因 |
|---|---|---|
| 崩溃转储（ramoops/pstore） | **无** | 采集时 `/sys/fs/pstore/` 为空（5 次截断都没留下 `dmesg-ramoops-N`）⇒ 本身就是「非内核 panic」的判据 |
| 串口日志（`ttyGS0`/`ttyACM0`） | **无** | 本次只用 ssh；挂死瞬间 ssh 不可用，需物理接串口（下一步实验 1） |
| 挂死瞬间的 `/proc/interrupts`、sysrq 回溯 | **无** | 只读 + 无串口，无法在僵死时抽证（下一步实验 1/2） |
| 5 次中断的复位源（PON/WDT/PS_HOLD） | **无** | 需 root 读 spmi 寄存器，超出本次「纯 sysfs/journal 只读」范围 |
| boot `-7/-6` 的精确边界 | **存疑** | 两 boot 的 wall 时间戳互相重叠（boot 早期 RTC 未同步）；本次只取 `-5..0` 作判定 |
| adb 侧设备 | **未触碰** | `10AF5J0FHQ0039G`/`MDX5T20730009849` 非本机平板 |

---
复现命令（只读，逐条）：
```
ssh root@192.168.7.1 'journalctl --list-boots -n 8'
ssh root@192.168.7.1 'for n in -5 -4 -3 -2 -1 0; do echo "== $n"; journalctl -b $n -n 60 --no-pager; done'
ssh root@192.168.7.1 'journalctl -b -5 -k --no-pager | grep -iE "dpu|mdss|dsi|panel|vblank|atomic|iommu"'
ssh root@192.168.7.1 'journalctl -b -5 --no-pager | grep -cE "systemd\[1\]: Shutting down|systemd-shutdown\[1\]|Journal stopped"'
ssh root@192.168.7.1 'for n in -5 -4 -3 -2 -1 0; do echo -n "$n "; journalctl -b $n -o short-monotonic --no-pager | tail -1; done'
```

## 5 父会话复核追加（2026-12-12 11:3x CST，只读）

> **证据归属变动（11:5x 复核时发现）**：`~/hw-stability` 仓于 2026-12-12 11:38–11:47 被**整体退役归档**（`~/archive/2026-12-12-hw-stability-retirement/`，含全树 `tar.zst` + bundle；全局硬规则 12 已改写为“退役”、`hw-stability-tools` 技能已删），本报告原先的 inbox 路径已不存在。已从归档 tarball 中原样取回本包到 **`out/dpu-hang-20261212/`**（17 文件 / 334,985 B，字节数与退役前一致）。
> **范围口径（用户 2026-12-12 裁定）**：平板稳定性属于本项目职责 —— 全局规则 12 只管 x86 宿主机，本线按**项目任务**追到底，不再走“只上交证据”那套协议。

**L0 核过的四个便宜锚点**：需要 17 文件 / 334,985 B 全对上了；`summary.tsv` 8 行 boot 全对上；`git status` 只多本报告；独立重跑 `journalctl -k -b -5 | grep -c 'vblank timeout'` = **6**（与表内 -5 行一致）、`/sys/fs/pstore/` 条目 = **0**。

**对「未采到串口日志」一句的修正（仪器面）**：主机侧**已有** `elden-serial-logger.service`（serial-fanout 只读 `/dev/ttyACM0` → `/var/log/elden-serial/ttyACM0.log*`，`check-doctor` §49 在管），但现役产物**不能当复位目击器**（现跑计数）：

| 文件 | 行数窗口 | `Linux version` 条数 | 启动标记条数 | wall 时间戳条数 |
|---|---|---|---|---|
| `ttyACM0.log`（现役） | 553 行，首行 uptime 25244、末行 7012 | 0 | 0 | 0 |
| `ttyACM0.log.1`（06:48 轮转） | 1367 行，首行 uptime 482、末行 18300 | 0 | 0 | 0 |
| `ttyACM0.log.2.gz`（12-11 10:16 轮转） | 59268 行 | 0 | 0 | 0 |

⇒ ① 三条日志里**零个启动头**（开流窗口不跨 boot）；② **零个 wall 时间戳**（只有 monotonic `[uptime]`，跨 boot 后 uptime 复位 ⇒ 行间无绝对时间可比）；③ `.log.1` 起 482 → 止 18300 而 `.log` 首行 25244、末行 7012（末行 uptime 比首行**小**）⇒ 中间一段窗口缺失（DD 断开/重开）。
**所以实验 1 的「用 `scripts/serial-logger.sh` 接 ttyACM0」不是新建、而是先修现有 service**：至少要 (a) 保留启动头不轮转掉、(b) 每行带 wall 时间（`ts` 前缀或 fanout 时打点）、(c) 轮转后仍能判定边界。未修好前，不要用串口日志当「有没有复位」的证据。

