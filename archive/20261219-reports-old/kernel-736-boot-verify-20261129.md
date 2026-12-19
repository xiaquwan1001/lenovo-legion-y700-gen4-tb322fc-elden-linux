# 7.3.6 日常基线 · 零写盘上机验证（T68 收尾，2026-11-29）

**范围**：只验证 `out/boot-elden-736-replay.img` 可 `fastboot boot` 起机、用户态判据全绿、可安全回退。**未 flash 任何分区，未改 vk 台账**。
前置报告：`archive/20261219-reports-old/kernel-736-dev-baseline-20261129.md`（§7 步骤逐条执行）。

## 1. 前置状态

- 在机（起始）：`7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`，boot_b active。
- 产物：`out/boot-elden-736-replay.img` sha256 `71ff60c8d7bb3bc543404e47cb743aee2ed0ed084f809addd70f3b46825a16a0`，22 319 104 B ✓（与报告一致）。
- 模块树：`build/replay-20261129/out-7.3.6/modules/lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5/`，`.ko` 1505。

## 2. 模块部署（新增目录，不动 7.3.1）

```sh
rsync -a build/replay-20261129/out-7.3.6/modules/lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5/ \
     elden-root:/lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5/
# sent 87,612,898 bytes, total size 87,477,389
ssh elden-root 'find /lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5 -name "*.ko" | wc -l; depmod -b / 7.3.6-debug-vk189-suspend-g563bea0f74a5 && echo depmod-ok; sync'
# → 1505 ; depmod-ok
```

## 3. 零写盘试启

```sh
ssh elden-root 'sync; reboot bootloader'
fastboot devices          # → HA2EXB0E	 fastboot（唯一）
fastboot -s HA2EXB0E boot out/boot-elden-736-replay.img
# Sending 'boot.img' (21796 KB)   OKAY [0.484s]
# Booting                         OKAY [10.110s]
```

## 4. 判据表（7.3.6 下，`fastboot boot` 15:49–15:51）

| 判据 | 结果 | 证据 |
|---|---|---|
| `uname -r` 含 7.3.6 | ✅ | `7.3.6-debug-vk189-suspend-g563bea0f74a5` |
| modprobe 抽样 vermagic 无错 | ✅ | `ath12k OK`、`msm OK`、`i2c_hid OK`、`spmi_pmic_arb OK`、`qcom_q6v5_pas OK`；`i2c_hid_acpi` 不存在（DT 平台用 of 变体，非失败） |
| lsmod | ✅ | 49 行，含 ath12k/i2c_hid/spmi/qcom 命中 18 |
| 桌面进程 greetd/phoc/phosh | ✅ | 2/1/1 |
| grim 截屏 | ✅ | `/tmp/g736.png` 89 158 B（>60 KB），DSI-1 点亮 |
| 触屏/按键 | ✅ | event0 `pmic_pwrkey`、event1 `pmic_resin`、event2 `NVTCapacitiveTouchScreen`、event3 `gpio-keys` |
| cell | ✅ | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready` |
| `systemctl --failed` | ✅ | 空（rc=0） |
| dmesg Call trace/Oops | ✅ | 0 |

## 5. 回退（reboot 回 boot_b vk189）

```sh
ssh elden-root 'sync; reboot'   # cmdline: androidboot.slot_suffix=_b
# 回来后：uname -r = 7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty
# systemctl --failed 空；dmesg 无 trace；phosh/phoc 各 1；grim /tmp/g731.png 83 522 B
# droidloomctl status → Android is ready
```

## 6. 两内核对照

| | 7.3.6 replay（fastboot boot） | 7.3.1 vk189（回退后） |
|---|---|---|
| 模块 | 树 1505 个 `.ko`，抽样 modprobe 全 OK | 1505（7.3.6 树保留在盘上，未动 7.3.1 目录） |
| 桌面 | phosh 0.59 全家 + grim 89 KB | 同栈，grim 84 KB |
| cell | ready | ready |
| failed/trace | 0 / 0 | 0 / 0 |

## 7. 回退点与建议

- **回退点**：任何时刻 `reboot` 即回 boot_b vk189；本次未写任何分区，唯一落盘 = `/lib/modules/7.3.6-…`（约 87 MB）与 `/tmp` 截图。正式化只需 `fastboot flash boot_b out/boot-elden-736-replay.img`（需签名/AVB 口径裁决）。
- **建议**：值得正式刷 boot_b —— 全判据一次通过、零 trace、模块整套加载无 vermagic 问题；但 boot.img 未签名（slim ramdisk 回退），正式刷前按 b 槽签名口径走门禁。
- **LOCALVERSION**：建议下次重编时改名（去掉 `-suspend` 字样，如 `-debug-vk190-baseline` 或按父代理 vk 号），本树非 suspend 调试树，现名误导；需一次 `CONFIG_LOCALVERSION` 重编，未自行裁决。

## 8. 可复跑断言集

```sh
# ssh 侧（任一内核通用，改 $K 变量）：
ssh elden-root 'uname -r; systemctl --failed --no-legend; \
  dmesg | grep -cE "Call trace|Oops"; \
  ps -eo comm | grep -cx phosh; ps -eo comm | grep -cx phoc; \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 grim /tmp/v.png && stat -c%s /tmp/v.png; \
  droidloomctl status; \
  find /lib/modules/7.3.6-debug-vk189-suspend-g563bea0f74a5 -name "*.ko" | wc -l'
# fastboot 侧：
fastboot devices   # 必须唯一
fastboot -s HA2EXB0E boot out/boot-elden-736-replay.img   # OKAY 且随后 ssh 判据全绿
```

实跑输出（7.3.6 下 + 回退后）见 §4/§5 原文，本轮全部实测通过。
