# v2 上机播放回归 —— 操作单（2026-12-12）

> 目的：补上 `README.md` §2 的 G11（唯一阻塞），把 cover 里 `TODO(board)` 换成真读数。
> 背景：设备上的 `aw88461` 是 **builtin**（`/sys/bus/i2c/devices/9-0034/driver → aw88461`，`lsmod` 无该模块），
> 所以不能走模块快环，必须换核 + `fastboot boot` 零写盘启动。

## 1 备料（已完成）

| 件 | 做法 | 读数 |
|---|---|---|
| 测试树 | `~/elden-cache/trees/active/aw88461-v2-lts74`（= 在机内核同源 `lts-74` @ `06781135f`，7.4.0-rc6） | `git log -1` 同上 |
| 代码替换 | 用 v2 的 `sound/soc/codecs/aw88461.c` **整文件替换**（在机树里该文件是 `elden 0008/13` 的变体，与上游 v3 blob 不同 ⇒ 不能直接 `git am`），binding 走 `git apply 0001`（bash 干净） | `git apply --check` rc=0 |
| 编译（对象） | `make … W=1 sound/soc/codecs/aw88461.o` | **rc=0**，无告警 |
| 编译（全量） | `KDIR=<测试树> bash -c '. scripts/env-build.sh && kbuild Image.gz dtbs'`（自动 build-slot） | 见 `logs/`（auto_bg 日志） |
| UTS | **不设 `LOCALVERSION`**（保持与在机内核同一个 UTS，避免 `/lib/modules` 的 =m 件 vermagic 失配） | 用 `uname -v`（编译时间戳）区分新旧核 |

## 2 启动（零写盘）

```bash
# 打包（RAMDISK 用现成的 rootfs cpio）
cd ~/y700-elden
VERSION=vk-aw88461v2 KDIR=$HOME/elden-cache/trees/active/aw88461-v2-lts74 \
  bash scripts/build-boot.sh                     # → out/boot-elden-vk-aw88461v2.img
bash scripts/to-fastboot.sh --boot out/boot-elden-vk-aw88461v2.img
```

回退：`fastboot boot` 不写盘，断电重启用回原 boot 槽（`scripts/to-fastboot.sh --boot` 之前原槽未动）。

## 3 判据（按序，任一红就记 FAIL 并留读数）

| # | 命令（在设备上，`ssh root@192.168.7.1`） | 期望 |
|---|---|---|
| 1 | `uname -v` | 编译时间戳 = 本轮，**不是** `…06781135fc2d` 那个旧 build 时间 |
| 2 | `dmesg \| grep -i aw88461` | `aw88461 9-0034: …` 之类 probe 成功；**无** `failed to enable the DVDD supply` / `unexpected chip ID` |
| 3 | `cat /sys/bus/i2c/devices/9-0034/driver/uevent` | 绑在 `aw88461` |
| 4 | 冷路径播放：`su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/$(id -u) pw-play /tmp/tone.wav'; echo rc=$?` | `rc=0`，能听见声音 |
| 5 | `dmesg \| grep -E 'start failure\|PLL lock failed\|amplifier fault' \| tail` | 空 |
| 6 | 热路径：连续播放两次（第二次是 `hw_params()` 重算 I2SCTRL1 的路径） | 两次都 `rc=0` 且都有声 |
| 7 | 寄存器复核（可选）：`scripts/dev/aw88461-i2c.py` 读 `0x01/0x04/0x06` | I2SEN 位不再被驱动改写（SYSCTRL 空闲 `0xd343`），I2SSR 仍是 48k 码 `0b1000` |
| 8 | suspend 一次再唤醒后播一次（`systemctl suspend` → 电源键） | `rc=0`（`recover()` 的 guard 路径不误触发） |

## 4 收尾

1. 把 §3 的读数填进 `series/0000-cover-letter.patch` 的 `TODO(board)` 段（换成真读数，不许写没跑过的）。
2. `bash SEND.sh`（应过 `TODO(` 门）→ 进 `README.md` §2 的 G11 = PASS。
3. 记录：本文件末尾追加「实测」小节（时间、`uname -v`、rc、dmesg 摘要）。
4. 设备回到运行核：断电重启（`RAM boot` 不落盘，重启即回原核）。
