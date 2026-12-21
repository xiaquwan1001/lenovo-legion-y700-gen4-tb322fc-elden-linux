# T82 0001-only DT 冷起复验（2026-12-03 13:4x CST）

> 目的：上一轮（`archive/20261219-reports-old/t82-fixdts-device-20261203.md`）判 0001「现象正常」但要求「单独 ≥10 min 冷起复验」，
> 因为同窗跑 0001+0002 时有过一次未定因整机复位。本轮只上 0001，**零写盘 `fastboot boot`**。

## 1. 件与身份（父代理独立复核，不信 lane 自报）

| 项 | 值 |
|---|---|
| 源补丁 | `patches-userland/dt-fixdts-20261203/0001-dts-sm8750-gcc-power-domains-cx-only.patch`（`sm8750.dtsi`，`-2 +1`） |
| DTB | `out/t82-0001-20261203/artifacts/sm8750-lenovo-elden.t82-fixdts-0001-20261203.dtb`，153,128 B，sha256 `527203d4c13278…86e510` |
| 镜像（本轮实跑） | `out/boot-elden-t82-fixdts-0001-rd.img`，85,848,064 B，sha256 `e28d0bf6d3231d…e7555b` |
| 段对账（父代理用 `scripts/mkbootimg.py:read_image()` 复跑） | kernel `d3fb67f4…`（= `build/replay-20261129/pristine-7.3.6/Image.gz`，`cmp` 逐字节相同）；dtb `527203d4…`（`cmp` 与上表逐字节相同）；ramdisk 64,595,425 B（`cmp` 与 `out/ramdisk-vk189-extracted.cpio.gz` 相同） |
| 命令行 | `DTB_FILE=<上表 DTB> RAMDISK=out/ramdisk-vk189-extracted.cpio.gz VERSION=t82-fixdts-0001-rd bash scripts/build-boot.sh` |

**为什么重打一张 rd 版**：lane 首版（`out/boot-elden-t82-fixdts-0001-20261203.img`，22,319,104 B，sha `fab28f75…`）用的是
**slim busybox ramdisk（1.07 MB）**。上一轮已实测：slim initramfs 无固件 ⇒ `adsp.mdt error -2` 自带 10 条 `stream 0x800` SMMU fault，
**判 0002/音频时不可用**。本报告的所有读数都来自 64 MB 生产同代 ramdisk 那张。

## 2. 上机过程

```
scripts/trial.sh gate --slot b            # GATE=OK（修好 slot-attr 之后，见 PITFALLS #828）
ssh root@192.168.7.1 'sync; systemctl reboot --reboot-argument=bootloader'   # ~30 s 进 fastboot
fastboot -s HA2EXB0E boot out/boot-elden-t82-fixdts-0001-rd.img             # Sending 83836 KB OKAY / Booting OKAY (12.0 s)
```

DT 落地的正面证据（设备侧）：`/proc/device-tree/soc@0/clock-controller@100000/power-domains` = **8 B**（2 个 cell = 只有 `RPMHPD_CX`）；
生产槽同路径 = **16 B**（4 cell = CX+MX）⇒ 本轮确实跑的是 0001 的 DT。

## 3. 12 分钟采样（`/tmp/t82-coldboot-watch.sh 12 60`，逐轮 60 s，共 12 样本）

日志：`out/t82-coldboot-20261203-124301/watch.log` + `sample-01..12.txt`；判据读数逐样本一致：

| 判据 | 读数（12/12 样本） | 基线对照（生产槽同口径） |
|---|---|---|
| `boot_id` | 全程 `5d31799e-9c33-4262-9e89-75adf1e7cd09`（**无复位**） | — |
| uptime | 21.66 → 699.19 s（单调，12 样本） | — |
| `dmesg \| grep -c "Unhandled context fault"` | **0** | 0 |
| `dmesg \| grep -c "SMR mask"` | **22**（= 已在基线存在的 fastrpc 同源告警） | 22 |
| `clk: failed to enable` / `ufs.*(timeout\|error)` | **0 / 0** | 0 / 0 |
| `dmesg \| grep -c q6apm-dai` | **0** | 0 |
| `systemctl --failed` | **0** | 0 |
| 电池 | 99→100 %，Charging | 100 % Charging |
| `card0-DSI-1` | connected / enabled | 同 |
| phoc / phosh 进程 | 1 / 1 | 1 / 1 |
| 回归 `device-regression.sh --quick --json` | **8 PASS / 0 FAIL / 2 SKIP**（rc=0） | 8 PASS / 0 FAIL / 2 SKIP |
| 根文件系统 | `/dev/sda17 ext4` | 同 |

⇒ **上一轮「未定因整机复位」在本轮 0001-only 图上没有复现**（12 分钟、12 样本、boot_id 恒定）。

## 4. 音频判据 = SKIP（原因已定，不是本次补丁）

`bash scripts/audio-path-verdict.sh --go` 前置通过（`monitor id=81 mic id=82`），但**安全门拒跑**：

```
安全门：sink monitor 地板 = -37.4 dBFS（要求 ≤ -55）
SKIP：默认 sink 正有音频在播
```

根因（现查，非猜测）：**droidloom 的音频桥常驻**——`/usr/bin/droidloom-audio --socket /run/user/1001/droidloom/audio.sock`
持续拉起 `pw-cat --playback --raw --format f32 --rate 48000 --channels 2 -`（`pactl list short sink-inputs` 恒有 1 条来自 `pw-cat`）。
杀掉后仍在 ~10 s 内被重新拉起 ⇒ 只要 droidloom 在跑，`audio-path-verdict.sh` 的安全门恒 SKIP。

另：本图起机后 PipeWire 处于已知的「虚拟输出」态（`archive/20261219-reports-old/audio-restore-20261203.md`），
`runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart wireplumber` 后
Sink 60 `内置音频 Speaker playback` + Source 61 `WCD939x AMIC1` 就位，**本次没有触发复位**（boot_id 不变）。

## 5. 结论与设备安全态

- **0001 判 GOOD**：12 分钟稳定、零 SMMU fault、零新增告警、回归 8P/0F/2S、无复位。
  trial record = `reports/trials/20261203T045821Z-t82-0001-coldboot-20261203.json`（`--reset cold --deploy fastboot-boot --verdict GOOD`）。
- **音频半边未验**（SKIP + 已定因）；若要验，需先停 droidloom 音频桥或给它一条静音路径（新待办）。
- 设备已回生产态：`systemctl reboot` → boot_b（`boot_a 0x22 / boot_b 0x77 active+succ retry=6`）、
  `/proc/device-tree/...power-domains` = 16 B（生产 DT）、`device-regression --quick` = **7 PASS / 0 FAIL / 3 SKIP**。

## 6. 本轮顺带修掉的两处真缺陷（详见 `PITFALLS #828`）

| 缺陷 | 影响 | 修法 |
|---|---|---|
| `/usr/local/sbin/partlun.py` 从未部署 | `slot-attr.py` 直接 `FileNotFoundError` | `device-ctl put scripts/partlun.py /usr/local/sbin/` |
| `partlun.py:lun_from_sysfs()` 只认旧内核布局（LUN 在 target 段） | 现役内核 LUN 在 SCSI 设备段（`target0:0:0/0:0:0:4`）⇒ 判成 LUN0 与静态表冲突、`trial.sh gate` 恒 WARN | 两段都解析（非 0 者即真 LUN）+ selftest 加新布局两例；`--selftest` PASS |
