# 安卓 a 槽 E-A（EDL 只读 misc/logfs + 切槽观测）· 第一百二十八轮（2026-12-17）

> 用户批准：a 槽 EDL 允许；需要人工物理干预的直接开始。
> 设备 = 本机 TB322FC `HA2EXB0E`；全程持 `scripts/device-lock.sh`、外命令 `timeout -k`；P40 `MDX5T20730009849` 只读不触碰。
> 原始日志 = `reports/artifacts/android-ea-r128-20261217/{baseline-pre,ea-probe,restore-from-edl}.log`；
> 证据目录 = `backup/android-aslot-ea-r128-20261217/{pre,restore-readback}/`、`out/android-aslot-ea-r128-20261217/probe/`。
> 结论先行：**E-A 判决成功 —— G1/G3（`--set-active=a` 让 ABL 直接走 recovery）被否证；G2 成立：ABL 确实反复选 a 槽 normal boot（logfs 9 次 `Booting from slot (_a)`），a 槽内核/Android 启动失败后 ABL 把 retry 7→0、`boot_a` 标 UNBOOTABLE 并回落 Linux `_b`；`--set-active=a` 不写 BCB（misc 头 4 KiB 全程全零）。** 设备已还原到 pre GPT 逐字节一致、Linux `_b` 在线。

## 0 一页读数

| 阶段 | 关键读数 | 判读 |
|---|---|---|
| pre 基线 | `qbootctl -a=_b`；GPT：`boot_a byte6=0x22 (retry4, active0, succ0, unb0)`、`boot_b 0x7f (active1, succ1)`；`boot_a.type=abl_a.type=77036cd4…`（a 侧原非法）、`boot_b=20117f86… ≠ abl_b=bd6928a1…`；`misc-head4k=ad7facb2…`（全 0）；LUN4 GPT pre 主/备 sha `e896ade2…` / `75aeb89e…` | 开工态保存（`backup/android-aslot-ea-r128-20261217/pre/`） |
| fastboot `--set-active=a` 后（boot 前，EDL 只读） | GPT：`boot_a 0x3f (active1, retry7, succ0)`、`boot_b 0x7a (active0, succ1)`；`boot_a.type=20117f86… ≠ abl_a.type=bd6928a1…`；`boot_b.type=abl_b.type=77036cd4…`；**`misc-head4k` 仍 `ad7facb2…`（全 0，= pre）**；step1 LUN4 主/备 sha `5776b54e…` / `cfc8b147…`；step1 logfs 记录 `Handling Cmd: getvar:current-slot …` 与 `Alternate slot _b, New slot _a` | `--set-active=a` 只改 LUN4 GPT（换 type GUID + active/retry 位），**不写 misc BCB**（G1 的 BCB 机制否证） |
| a 槽起机观测 | `qdl reset` 后 120 s 内主机无 adb 枚举（P40 除外）/无 ssh；用户目视「安卓 core dump 警告频发」 | a 槽在崩溃-重启循环；不是 recovery（r121 是 `+35s` recovery） |
| 自动回落 Linux `_b`（≈ 5 min 后） | Linux `_b` 在线、`Active slot: _b`；boot_id 新值；GPT step2：`boot_a 0x82 (retry0, active0, succ0, **unb1**)`、`boot_b 0x7f (active1)`；GUID 回到 `boot_a=abl_a=77036cd4…` / `boot_b≠abl_b`（= pre 布局）；`misc-head4k` 仍全 0（`ad7facb2…`）；step2 LUN4 主/备 sha `a0087e44…` / `5c54f1b2…` | ABL 消费 retry（7→0）、标 boot_a UNBOOTABLE、回落 b；**不写 BCB** |
| 全量 logfs（8 MiB）取证 | `Booting from slot (_a)` × **9**；`Booting from slot (_b)` × **1**（回落这次）；每次 `_a` 后都有 `Booting Into Mission Mode`、`Loading Image recovery_a/init_boot_a/pvmfw_a/boot_a`、`VB2: Authenticate complete! boot state is: orange`、`BootLinux: factory_build = 1`、Android cmdline（`androidboot.selinux=permissive … video=vfb:640x400…`）；**无 `Recovery:` / `Booting Into Recovery Mode` 记录** | **G2 成立**：ABL 确实选 a 槽 normal boot 并进内核，a 槽启动失败导致循环重试；**G1/G3 否证**（不是 ABL 直走 recovery） |
| 还原 | `03-restore-from-edl.sh` 写回 pre LUN4 GPT 双表（读回 + 设备端 sha 一致）→ reset → ssh 25 s 回 Linux `_b`；`FINAL_LUN4_PRIMARY/BACKUP_MATCH_PRE`；`boot_a 0x22 retry4 unb0`；`misc-head4k=ad7facb2…`；`systemctl --failed=0`；`boot_a=b428a31d…`、`boot_b=d7265948…`、`vbmeta_a=55929c15…`、`init_boot_a=e8206b81…`、`metadata=a4a7b81a…`、`super-head512k=67ff7604…` 全部 = pre | 安全态恢复，无残留写面 |

## 1 步骤与产物

| 步 | 脚本 | 日志 | 产物 |
|---|---|---|---|
| pre 基线 | `out/android-aslot-ea-r128-20261217/01-baseline-pre.sh` | `reports/artifacts/android-ea-r128-20261217/baseline-pre.log` | `backup/android-aslot-ea-r128-20261217/pre/**`（LUN4/LUN0 GPT、misc-head4k、logfs-seg0、分区 sha、slot-attr） |
| E-A 主实验 | `out/android-aslot-ea-r128-20261217/02-ea-probe.sh` | `reports/artifacts/android-ea-r128-20261217/ea-probe.log` | `out/android-aslot-ea-r128-20261217/probe/step1-*`（boot 前 EDL 只读）、`step2-*`（回落 Linux 后 ssh 只读） |
| 还原（Linux→fastboot→EDL） | `out/android-aslot-ea-r128-20261217/04-restore-from-linux.sh` → `03-restore-from-edl.sh` | `reports/artifacts/android-ea-r128-20261217/restore-from-edl.log` | `backup/android-aslot-ea-r128-20261217/restore-readback/`、`out/android-aslot-ea-r128-20261217/restore/` |

### 1.1 证据文件定位

- boot 前 EDL 只读：`out/android-aslot-ea-r128-20261217/probe/step1-{lun4-primary.bin,lun4-backup.bin,misc-head4k.bin,logfs-seg0-64k.bin}`。
- boot 后（回落 Linux 后 ssh 只读）：`probe/step2-{lun4-primary.bin,lun4-backup.bin,misc-head4k.bin,logfs-seg0-64k.bin}` + `step2-logfs-full-8m.bin`（8 388 608 B，full partition 只读）+ `step2-logfs-full.strings.txt`（5 480 行）。
- 关键计数命令：`grep -c 'Booting from slot (_a)' out/android-aslot-ea-r128-20261217/probe/step2-logfs-full.strings.txt` = **9**；`_b` = **1**。
- GPT 对照（`gptcmp.py` 口径 / 自写解析）：pre `boot_a 0x22 / boot_b 0x7f` → step1 `boot_a 0x3f / boot_b 0x7a` → step2 `boot_a 0x82 / boot_b 0x7f`；step2 GUID 布局 = pre。
- 还原后核对：`out/android-aslot-ea-r128-20261217/restore/final-lun4-primary.bin` 与 `pre/lun4-pre_main.bin` `cmp` identical（sha `e896ade2…`）；backup `75aeb89e…`。

## 2 对 r127 假说矩阵的更新

| 假说 | 判决 | 依据 |
|---|---|---|
| **G1** `--set-active=a` 后 ABL 直接走 recovery_a（或 BCB 被 `--set-active` 写成 boot-recovery） | **否证** | boot 前 `misc-head4k` 仍全 0（无 BCB 写入）；logfs 9 次 `Booting from slot (_a)` + `Booting Into Mission Mode` + `BootLinux`，0 次 `Recovery:`/`Booting Into Recovery Mode` |
| **G2** a 槽 normal boot 起了但失败 → ABL 记失败/重试/回落（或落 recovery） | **成立（本形态 = 崩溃重试后回落 `_b`）** | 9× `Booting from slot (_a)`；最终 `boot_a retry 7→0 + UNBOOTABLE`、`boot_b active=1`、Linux `_b` 起来；用户目视 core dump 警告频发 |
| **G3** ABL 在 `slot-successful=no` 下认为新切换的 a 槽需先过 recovery | **否证（同一组读数：无 recovery 记录）** | 同上 |
| r121 的 `+35s recovery` 差异 | **未定因（新口径 = 待裁）** | r121 与本次唯一差异 = r121 额外刷了 `vbmeta_a_root.img` + `init_boot_ksu.img` 并把 `boot_a` 成功率位改为 `0x7f (succ=1)`；本次 = 全 stock vbmeta_a/init_boot_a + `0x3f (succ=0)`。两者一个落 recovery、一个崩后回落 `_b`；下一步若追 recovery 路径需单变量对照（见 §3） |

**新事实（推翻/修正 r121/r127 两处口径）**：
1. `--set-active=a` **不写 misc BCB**（boot 前/后 `misc-head4k` 均 `ad7facb2…`）⇒ `PITFALLS #702` 的 BCB 说法只适用于 `adb/fastboot reboot bootloader`，不适用于 `--set-active`。
2. r121 的「retry 未被消费（仍=7）」**不是所有切槽路径的共性**：本次 stock a 槽失败后 ABL **确实把 retry 7→0 并标 UNBOOTABLE**；r121 当时 `boot_a byte6=0x7f`（successful 位被补丁脚本置 1）⇒ ABL 把它当已成功槽，失败后不扣 retry，反而进 recovery（机制待证）。

## 3 下一动作（待裁）

1. **a 槽崩溃原因**：logfs 只到 ABL `BootLinux`；Android 侧 core dump 原因需串口/内核日志（**E-C**：`boot_a` 换 `boot-ttygs0-boot.img` + `console=ttyGS0`，r110 现成件）或 H6b `/data` wipe（**E-D/H57**，人按键 + 写 userdata/metadata，本轮未做）。
2. **r121 recovery 路径单变量**：若要复现 recovery，候选变量 = `vbmeta_a_root`/`init_boot_ksu` 或 `boot_a.successful=1`（需另批）。
3. **E-B**：本轮已顺带排除「切槽路径的 BCB 机制」；E-B（Linux 侧 `qbootctl -s a`）未做，当前判别力已被本轮 `<9×_a + 回落>` 覆盖，暂不需要。
4. 设备现态 = Linux `_b` 安全态（pre GPT 逐字节一致、misc 全 0、failed=0）；a 槽 `bootable=1/retry=4/unb=0`（= 开工态）。

## 4 边界

- 本轮写面 = `fastboot --set-active=a`（LUN4 GPT）与还原写回 pre LUN4 GPT；**未写** `vbmeta_a`/`init_boot_a`/`boot_a`/`super`/`userdata`/`metadata`/`misc`（misc 头始终全 0，未清未写）；未刷机；未做 E-D。
- 120 s 观测窗内设备未枚举 USB，随后自行回落 Linux `_b`；采集由回落后的 ssh 只读 + 全量 logfs 8 MiB 补齐；用户物理目视「安卓 core dump 警告频发」已作为旁证记录。
- `metadata` sha 全程 `a4a7b81a…`（= r121 残留值，本轮未变）；`logfs` 在还原后又被一次 Linux 启动覆盖（`logfs-seg0` sha 变化属正常，不影响 GPT/分区判据）。
- 报告与证据指针已回填 `TASKS/next/T57.md` r128 段。
