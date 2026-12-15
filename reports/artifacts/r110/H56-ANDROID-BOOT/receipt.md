# 回执 — r110 lane A · H56-ANDROID-BOOT（2026-12-15）

## 1. 结论

- **lane 过程判据：PASS**（一页表/只读基线/逐发前后读数/收尾/未越界 五项全过，详见 `reports/android-a-slot-r110-20261215.md`）。
- **任务目标（启动安卓 a 槽）：未证实**——两发都失败并自动回落 Linux `_b`：
  - **E1**（零新变量：清 BCB → `boot_a` 属性 `0x7a` → `qbootctl -s a` → `sync; reboot`）：ABL 尝试了 a 槽（`boot_a` 属性 `0x7a→0x82`、`Bootable 1→0`），~40–60 s 后自动回落 `_b`。
  - **E3**（单变量 `boot_a`=`console=ttyGS0` 件 `0dad04f1…`）：同形态，+69 s 回落 `_b`；串口窗口内主机 USB **零枚举**（`/dev/ttyACM0` 节点消失 60 s）。
- **本轮新硬事实**：① ABL 确实试过 a 槽；② 回落后的 `logfs` seg0 只剩 `_b` 启动记录（a 次记录被覆盖）⇒ E1 的 seg0 通道在本机形态**不可达**；③ `console=ttyGS0` 通道因 a 槽 USB 零枚举**打不通**；④ 用户目视的「崩溃警告/黑屏/BL 警告闪一次」与 `dtbo_a`（=原厂 `45f51790…`）、LUN4 GPT type GUID（对 11-20 基线 0 差异）、切槽路径（本轮未用 `fastboot --set-active`）无关 ⇒ H7 黑盒仍存活。
- **设备收尾**：Linux `_b` 在线、`qbootctl -a=_b`、`systemctl --failed` 空、`boot_a=b428a31d…`（原厂写回）、`boot_b=ef62f790…`（未碰）、`misc` 4 KiB 全 0。
- **E2（recovery *Wipe data*）未做**（需物理按键 = 人项），精确步骤已写进报告 §5 后停。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/android-a-slot-r110-20261215.md` |
| 脚本 | `out/android-a-slot-r110-20261215/{baseline-readonly.sh,e1-attempt.sh,wait-fallback-capture.sh,e3-attempt.sh}` |
| 原始日志 | `reports/artifacts/android-r110-20261215/{baseline-pre.log,e1-attempt.log,e1-fallback-capture.log,e1-post-state.log,e3-attempt.log,serial-delta-e3.txt,logfs-seg0-post-e1.strings.txt,logfs-seg0-post-e3.strings.txt,final-state.txt}` |
| 基线/备份 | `backup/android-a-slot-r110-20261215/{pre,post-e1,post-e1-fallback,post-e3,final}/`（1.6 MB） |
| 本回执 | `reports/artifacts/r110/H56-ANDROID-BOOT/receipt.md` |

## 3. 关键数字

| 项 | 开工（16:06） | E1 后（16:10） | E3 后 / 收尾（16:23） |
|---|---|---|---|
| `qbootctl -a` | `_b` | `_b`（`_a Bootable 0`） | `_b`（`_a Bootable 1`，属性复位后） |
| `boot_a` 属性 byte6 | `0x22`（retry 4/succ 0/unboot 0） | `0x82`（retry 0/unboot 1） | `0x20`（retry 4/succ 0/unboot 0；≈`0x22`，仅 bit1 OEM 位差） |
| `boot_a` sha | `b428a31d…`（原厂） | `b428a31d…` | `b428a31d…`（E3 写过 `0dad04f1…` 后已写回并校验） |
| `boot_b` sha | `ef62f790…` | `ef62f790…` | `ef62f790…`（未碰） |
| `vbmeta_a` sha | `55929c15…` | — | `55929c15…`（未碰） |
| `super` 头 512K sha | `67ff7604…`（v1） | — | `67ff7604…`（未碰） |
| `misc` 头 4 KiB sha | `ad7facb2…`（全 0） | `ad7facb2…`（全 0） | `ad7facb2…`（全 0） |
| `logfs` seg0 64 KiB sha | `3684164b…` | `e4f6e772…`（仅 `_b` 启动） | `f3b2f486…`（仅 `_b` 启动） |
| 回落耗时 | — | reboot 16:08:20 → ssh 回 16:10:01（serial open 16:09:24，+60 s） | reboot 16:15:50 → 回落 +69 s（serial open 16:16:53） |
| 主机 USB 缺口 | — | `/dev/ttyACM0` closed 16:08:24→open 16:09:24（60 s） | closed 16:15:53→open 16:16:53（60 s），journal 无 `18d1`/`05c6` |
| serial delta（E3） | — | — | 133 875 B，全部是 mainline 关机 + mainline 回落启动日志 |
| `systemctl --failed` | — | 空 | 空 |

## 4. 复现命令

```sh
# 只读基线
timeout -k 5 60 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/baseline-readonly.sh pre2
# E1（清 BCB → 修 boot_a 属性 → qbootctl -s a → sync; reboot）
timeout -k 10 500 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/e1-attempt.sh
# 回落等待 + 立刻取证（判据 = boot_id 变化）
timeout -k 10 300 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/wait-fallback-capture.sh 49f3360c-428c-4b45-8cc9-e7d0d1c10fb2
# E3（boot_a = console=ttyGS0 件，结束写回原厂 + 属性复位）
timeout -k 10 700 bash scripts/device-lock.sh -w 1200 bash out/android-a-slot-r110-20261215/e3-attempt.sh
# 收尾复核
timeout -k 5 60 bash scripts/device-lock.sh -w 1200 bash -c 'ssh -o BatchMode=yes root@192.168.7.1 "qbootctl -a; systemctl --failed --no-legend; sha256sum /dev/disk/by-partlabel/boot_a"'
```

**已知瑕疵（如实记）**：`e1-attempt.sh` 的回落等待用「ssh 可达」做判据，reboot 后 +0 s 误判（拿到旧 seg0），已改用 `wait-fallback-capture.sh`（要求 `boot_id` 变化）补救；`e3-attempt.sh` 末步属性复位因重启后 `/tmp/slot-attr.py` 被清而失效，已另起一次持锁调用补做。下次等回落统一用 `boot_id` 变化判据、写后重 scp 工具。
