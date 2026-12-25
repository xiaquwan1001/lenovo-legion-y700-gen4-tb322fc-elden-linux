# 安卓 a 槽 root（KernelSU-Next LKM）用户自执行手册（2026-12-21）

> 目标：只写 LUN4 的 **a 槽** `vbmeta_a` + `init_boot_a` 刷入 KSU root，**不改 Linux 分区**。
> 红线：不写 LUN0 任何分区（`super`/`userdata`/`metadata`/`linux17`/`misc`/GPT 全不碰）、
> 不写 `boot_b` / `boot_a` / `abl`；**禁** `fastboot -w`、`fastboot --set-active`、
> 原厂 `rawprogram*/patch*.xml`、`t2-stock-lun45.sh`。全部 flash 命令都带 `_a` 后缀。

## 0. 现态与写前备份（2026-12-21 20:03 CST 只读实测）

| 项 | 值 |
|---|---|
| 设备 | Linux `_b` 在线，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，`qbootctl -a`=`_b` |
| LUN0 GPT | 18 项双轨表：`linux17=0x3040000000`(193 GiB)、`userdata=0x402fe53000`、`super=0x580000000`、`pstoreblk=0x800000` |
| LUN4 | `boot_a=b428a31d…`、`boot_b=d7265948…`、`vbmeta_a=419e01ac…`（Flags=1，自签）、`init_boot_a=e8206b81…`（原厂 259） |
| 写前备份 | `device/backup/android-root-wechat-20261221/pre/`：LUN0/LUN4 GPT 主+备表、`misc` head4k、`vbmeta_a.bin`、`init_boot_a.bin`、`SHA256SUMS.txt` |
| KSU 件 | `device/out/android-root-20261119/`（`sha256sum -c SHA256SUMS` **8/8 OK**；`avbtool verify_image` OK；`vbmeta_a_root.img` Flags=1、pubkey sha1 `2597c218…`、Rollback Index=0） |
| 回退件 | `revert/vbmeta_a_flags1_selfsigned_20261118.img`=`419e01ac…`（=今天 vbmeta_a）与 `revert/init_boot_a_259stock.img`=`e8206b81…`（=今天 init_boot_a） |

> 已知风险（执行前必读）：a 槽 ZUXOS 目前**从未实测到 `sys.boot_completed=1`**（历史已知障碍：原厂 super 内
> `com.android.ondevicepersonalization.capex` 损坏 → zygote `NoClassDefFoundError`；超 12-18 实验曾换入好 capex，现盘状态未复测）。
> 本流程只刷 `vbmeta_a`+`init_boot_a`，**不修 super**；刷完若仍卡动画/进 recovery，属于 a 槽本身问题，不是刷写失败，
> 不要连刷第二发。成功判据只认第 5 节实测。

## 1. 前置（任一不满足就停）

1. 设备在 Linux `_b` 在线，电量足并接电源（本窗口会断 SSH/桌面，属预期）。
2. 只连本机平板（不要有第二台 fastboot 设备）；`SERIAL=HA2EXB0E`。
3. 本命令在仓库根 `/home/xuqianhui/y700-elden` 执行；`fastboot`/`adb` 在 PATH（或用 `device/scripts/lib-hosttools.sh` 环境）。

## 2. 在 Linux 侧切到 a 槽（**不要**用 fastboot `--set-active`）

```sh
timeout 12 ssh root@192.168.7.1 'qbootctl -s a; qbootctl -a'
# 期望输出：Active slot: _a
```

若不等于 `_a` → 停手，不要改走 `fastboot --set-active`。

## 3. 进 fastboot 并核对

```sh
cd /home/xuqianhui/y700-elden
device/scripts/to-fastboot.sh          # 等 fastboot 上线；失败按提示物理键（音量上+电源）
fastboot -s HA2EXB0E devices           # 只应见 HA2EXB0E fastboot
fastboot -s HA2EXB0E getvar current-slot   # 必须 a
fastboot -s HA2EXB0E getvar unlocked       # 必须 yes
fastboot -s HA2EXB0E getvar product        # 必须 TB322FC
```

> 禁用 `fastboot getvar all | head`（截断会打死 ABL USB 栈）。

## 4. 刷写（先 dry-run，再 --apply）

```sh
cd /home/xuqianhui/y700-elden
( cd device/out/android-root-20261119 && sha256sum -c SHA256SUMS )   # 期望 8/8 OK
SERIAL=HA2EXB0E bash device/scripts/android-ksu-flash.sh --dry-run   # 只看命令/护栏
# 确认：GPT-GUARD PASS 4 行（linux17/userdata/super/pstoreblk）、目标 = vbmeta_a_root.img + init_boot_ksu.img
SERIAL=HA2EXB0E bash device/scripts/android-ksu-flash.sh --apply
```

脚本自动硬门：`current-slot=a`、`unlocked=yes`、`product=TB322FC`、GPT 护栏、sha 校验；只发两条 flash：
`fastboot flash vbmeta_a device/out/android-root-20261119/vbmeta_a_root.img`
`fastboot flash init_boot_a device/out/android-root-20261119/init_boot_ksu.img`，然后 `fastboot reboot`。
任一闪失败：停在 fastboot，不要连刷，直接做第 6 节回退。

## 5. 成功判据（启动后 2–5 分钟内）

```sh
adb -s HA2EXB0E wait-for-device
adb -s HA2EXB0E shell getprop ro.boot.slot_suffix      # 期望 _a
adb -s HA2EXB0E shell getprop ro.boot.veritymode       # 期望 disabled
adb -s HA2EXB0E shell getprop ro.boot.verifiedbootstate # 期望 orange
adb -s HA2EXB0E shell 'ls -l /data/adb/ 2>/dev/null'   # KSU 首启后会有 /data/adb/ksu
```

最终判据：在 Android 里安装 **KernelSU-Next Manager v3.4.2**，显示「工作中 / Working」，或 `adb shell su -c id` 输出 `uid=0(root)`。
（若 a 槽未起桌面/卡动画/落 recovery：判失败，不追加写，按第 6 节回 Linux。）

## 6. 回 Linux / 回退 / 救砖

**6.1 a 槽起不来（失败回落）**：ABL 消费 `boot_a` retry 后自动回落 `_b`（约 60–69 s，历史上最多 9 连崩后回落）。
等 SSH 回来（≤300 s）：
```sh
timeout 12 ssh root@192.168.7.1 'uname -r; qbootctl -a'
# 期望：7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb；Active slot: _b
```
300 s 仍未回：**长按电源 10–15 s 断电 → 等 3 s → 按电源键开机**；若仍无 → 长按电源 10 s，再「音量下 + 电源」进 fastboot。

**6.2 Android 已起来、要回 Linux**：先试 `adb -s HA2EXB0E shell su -c 'qbootctl -s b'`（若 Android 有 `qbootctl`）；
否则 `adb -s HA2EXB0E reboot bootloader` → 确认 `fastboot -s HA2EXB0E devices` → **只做一次**
`fastboot -s HA2EXB0E --set-active=b` → 立刻 `fastboot -s HA2EXB0E getvar current-slot` 确认 `b`；
**绝不复调/不中断**（历史上重复/中断 `--set-active` 会 `ValidateSlotGuids` 砖）。

**6.3 回退 root（恢复今天状态）**：设备在 fastboot 且 `current-slot=a` 时：
```sh
cd /home/xuqianhui/y700-elden
SERIAL=HA2EXB0E bash device/scripts/android-ksu-flash.sh --revert-preksu --apply
# = 写回 revert/vbmeta_a_flags1_selfsigned_20261118.img (419e01ac…) + revert/init_boot_a_259stock.img (e8206b81…)
```
不要用 `--revert`（会换成 Flags=0 verity 开，改变今天基线）。

**6.4 砖态/读回**：若见 `ValidateSlotGuids` 或掉 fastboot，停手；用第 0 节备份的 LUN4/LUN0 GPT 双表按
`device/scripts/linux-gpt-apply.sh` 入口回写前先只读对账；`qdl reset` 报 `Command aborted`/USB 消失 = 停手，请人物理断电重启，
不要反复重试。

## 7. 停手条件（见即停）

- GPT 护栏任一行 FAIL / `current-slot != a` / `unlocked != yes` / `product != TB322FC`；
- `sha256sum -c` 不是 8/8 OK 或 `avbtool` 不是 Successfully verified；
- 任一闪现 `FAILED`、fastboot 掉线、出现 `ValidateSlotGuids`、或 5 分钟内未达第 5 节判据；
- 同一动作失败 2 次：停，不连刷。
