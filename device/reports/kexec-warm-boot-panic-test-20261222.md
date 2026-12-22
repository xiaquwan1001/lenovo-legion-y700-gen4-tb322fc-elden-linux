# kexec 暖启新核方案测试判定（2026-12-22）

> 结论先行：上一轮 researcher 建议的几项隔离实验已实测；**ITS 认领补丁（draft m-gic-its-claim）能清掉 99 条 ITS timeout、把 `/init` 从 133 s 拉回 ~9 s，但仍会在 systemd 起动后 ~1 s 内 panic**；改为**屏蔽 `systemd-udev-trigger.service`** 后，同一补丁内核跑到完整用户态（phoc/greetd/wlan/BT）并存活 ≥130 s（ITS timeout=0）。⇒ 当前 kexec 暖启 panic 的触发点在 **udev coldplug（systemd-udev-trigger）链路**，不是 ITS 残留、不是 kdump-load/pstore-catch/ath12k-retry/camera。  
> 设备最终已回盘上旧核 `g0c176e8fd5eb`；测试用临时 unit/脚本已清理，`systemd-udev-trigger` 已恢复；未写 boot/GPT/分区。

## 0. 基线与现场

- 在机旧核：`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（boot_b 冷启）
- 暖启目标：`lts-74` @ `3ea99c849`，UTS `…g3ea99c8493cb`；后续测试 ITS claim 时临时提交 `688cf9119`（已保留分支 `test/its-claim-20261222`，当前 lts-74 HEAD 已恢复 `3ea99c849` 并重建基线产物）
- 载具：`device/scripts/kexec-boot.sh --initrd device/out/ramdisk-vk181-working.cpio.gz`；每轮锁设备；无分区写
- 现象对应：用户看到「只有背光、几分钟后关机/复位」= 暖启新核（MSI/DSI 未就绪，无内容）~136 s panic → `panic=15` 复位回旧核；不是正常冷启

## 1. 隔离实验（均未解决 panic）

| 实验 | 变量 | 结果（kexec 回连/日志） | 判定 |
|---|---|---|---|
| E1 | cmdline + `oops=warn` | 仍在 ~160 s 回旧核；pstore 最后 `pstore_blk attached` @135.45、QCA 下载 @135.88，无 Oops 文本 | panic 非普通进程上下文 oops；`oops=warn` 无效 |
| E2 | cmdline 去掉 `crashkernel=640M`（kdump-load 不跑） | 仍在 ~157 s 回旧核 | 非 `kdump-load` / `kexec -p` 触发 |
| E3 | mask `pstore-catch.service` | 仍在 ~165 s 回旧核；journal no kdump/pstore-catch | 非 `pstore-catch`/pstore_blk 触发 |
| E6 | mask `ath12k-retry.service` | 仍在 ~165 s 回旧核；新核 probe 日志 t=2（136.10 s）断 | 非 `ath12k-retry` 触发 |
| E8 | cmdline + `elden_nocamera=1` | 仍在 ~165 s 回旧核 | 非 camera-modules-load 触发 |
| E7 | 临时 oneshot probe（`Before=sysinit.target`） | 仅 t=1→t=2 即断（134.63→134.64 s）；该 ordering 未阻塞 udev-trigger 等并行 unit，不能证明「systemd 全停」 | 仅作排除参考，不作正判据 |

证据：`device/reports/artifacts/kexec-warm-test-20261222/e1-pstore-console.txt`；各轮 journal 在 `/tmp/kexec-test-current/journal-boot-*.txt`（临时，主机）。

## 2. ITS 认领补丁实测（方案 A）

- 补丁：`kernel/interconnect/drafts/m-gic-its-claim-20261024/0001-irqchip-gic-v3-its-Claim-LPI-tables-inherited-across.patch`（干净 apply 到 lts-74，0 reject）
- 构建：`KDIR=kernel/cache/wt/lts-74 kernel/build/scripts/build-kernel.sh Image modules` rc=0，符号守卫 OK；UTS `…g688cf9119907`
- 部署模块：`DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --from lts-74 --lock` rc=0，verify local=1520 device=1520 sample_sha_ok=1
- 新核日志（journal -1）：`GICv3: claiming inherited LPI property table @0x880310000` + `claiming inherited LPI pending tables`；**`ITS queue timeout` 计数 0**（旧 99）；到 systemd ~9 s（旧 133–135 s）
- 但：**~10.5 s 仍 panic 复位**；最后两行 `pstore_blk: attached … (no dedicated panic_write!)` @10.540998，随后 15 s `panic=15` 复位回旧核（kexec-boot 回连 7.4.0-…g0c176，总 ~37 s）
- 判定：**方案 A 治好了 ITS（timeout 99→0），但不是当前 panic 的充分修复**；ITS 只是把旧核暖启拖到 135 s，panic 实际在系统起动约 1 s 后由另一路径触发。

证据：`device/reports/artifacts/kexec-warm-test-20261222/journal-boot-e9.txt`（1220 行；pid 补丁内核 boot journal）。

## 3. 触发面定位：udev coldplug

- 变量：patched 内核不变，仅 `systemctl mask systemd-udev-trigger.service`，cmdline 加 `kexec_target=1`；装临时 detectorservice `kexec-survive.service`（仅带 `kexec_target=1` 的 boot 运行：等 30 s，把 dmesg+ITS 计数写 `/var/tmp/kexec-survive-<boot_id>.log`，然后 `reboot -f` 回旧核）
- 结果：新核（g688cf9119）存活到完整用户态：`greetd/phoc` 起动、`ath12k_wifi7_pci` bind 成功 `MSI vectors: 32`、wlan0 关联拿 IP、Bluetooth hci0 `QCA setup on UART is completed`；detector 记录：
  - `start uname=…g688cf9119 uptime=99.85`
  - `survived-30s uname=…g688cf9119 uptime=130.01 its_timeout=0` → `reboot -f` 回旧核
- 对照：同 patched 内核不 mask `systemd-udev-trigger`（E9）在 ~10.5 s panic；⇒ **udev coldplug 链路是 panic 的直接触发面**（含其引发的设备 add/uevent/驱动 probe/modprobe；具体哪一个 uevent 待下一步二分）。

证据：`device/reports/artifacts/kexec-warm-test-20261222/journal-boot-e11.txt`、`kexec-survive-6788d66f-a4e9-4b06-9779-dc3b3e7e3481.txt`、`kexec-survive-6788d66f-a4e9-4b06-9779-dc3b3e7e3481-dmesg.txt`。

## 4. 未证实 / 下一步

- **已定位（见 §6）**：udev coldplug 中触发 panic 的 uevent 已二分到 `/sys/devices/platform/soc@0/aa00000.video-codec`（modalias `of:Nvideo-codecT(null)Cqcom,sm8750-iris`，对应模块 `qcom_iris`）。
- **仍未证实**：panic 栈（pstore_blk 无 dedicated panic_write，暖启新核串口不可用）与 `qcom_iris` 加载/probe 触发 panic 的具体内核路径；下一步验证 udev `kmod load`/`modprobe qcom_iris` 是否单因、以及 kexec 退出侧 quiesce 或 iris 状态复位方案。
- `kexec-boot.sh` 自身假绿判据（先拍 boot_id + 校验目标 UTS + 300 s）尚未改，建议与上述根因分开修；本次未改脚本，只做测试判定。

## 5. 收尾状态

- 设备：旧核 `g0c176e8fd5eb` 在线；`pstore-catch.service`/`ath12k-retry.service` enabled；`systemd-udev-trigger.service` 已 unmask；临时 `kexec-survive`/`kexec-probe` 及 §6 的 `kexec-udevprobe`/`kexec-udev-focus`/`kexec-uevent-*` 文件已清理；`/lib/modules/…g688cf9119907`（测试模块）与 `…g3ea99c8493cb` 留在设备供复用。
- lts-74：HEAD 回到 `3ea99c849`（基线 Image 已重建，UTS `…g3ea99c8493cb`）；测试提交保存在分支 `test/its-claim-20261222`（`688cf9119`）。
- 主机临时证据：`/tmp/kexec-test-current/`。

## 6. uevent 二分定位（2026-12-22 晚）

### 方法踩坑（后续复用）

- **根文件系统只读**：`Before=sysinit.target` 的自定义服务跑在 `systemd-remount-fs.service` 之前，直接写 `/var/tmp` 会失败且无日志 ⇒ service 必须 `After=systemd-remount-fs.service`，脚本再等 `/var/tmp` 可写（`rw_wait`）。
- **mask udev-trigger 的副作用**：`dev-zram0.device` 等不到 coldplug，`sysinit.target` 会等 90 s 超时（E11 detector 之所以 uptime≈100 s 才启动）；不代表内核慢。
- **kexec 退出侧不能在有活跃 GUI/容器时做**：旧核进入桌面/有活跃 phoc/waydroid/蓝牙/wpa 时 kexec 会卡死（无新 boot、无 USB-NCM）；实测先 `systemctl stop greetd droidloomd waydroid-container waydroid-ipv6 droidloom-braun-camera-stub bluetooth wpa_supplicant`（确认 `phoc` 进程=0）再 kexec，随后 patched 核可稳定启动到 probe。
- **`udevadm trigger --verbose` 接管道会假定位**：stdout 4 KB 块缓冲 + pipe 64 KB 可让触发进度领先日志上至 ~1900 条（run4 日志末行 `bcm2835-dma` 实为滞后）；改为自写 Python 逐条 `open(uevent,'w')` + 每条 `fsync` 日志，且每 10 条 `udevadm settle`。

### 二分读数

- **run7（全量逐条 + batch=10 settle，patched `g688cf9119`，uptime=9.61 s）**：`udevadm trigger --dry-run --verbose --type=all --action=add --prioritized-subsystem=module,block,tpmrm,net,tty,input` 得 4604 条；已触发到索引 3539，`SETTLED` 到 3520/3530；日志停在 `SETTLE 3540`（无 `SETTLED 3540`），随后 panic=15 复位回旧核。⇒ 触发点在批次 **[3530,3540)**：`a00000.dma-controller/dma/dma1chan3..7`、`a600000.usb`、`aa00000.video-codec`、`aaf0000.clock-controller`、`ac0000.geniqup/a94000.i2c`、`.../i2c-6/i2c-dev/i2c-6`。
- **run8（聚焦 10 条，batch=1 逐条 settle，patched `g688cf9119`，uptime=9.94 s）**：
  - `FSETTLED 0..4`：dma1chan3..7 全部通过；
  - `FTRIG 5 a600000.usb` → `FSETTLED 5` 通过；
  - `FTRIG 6 /sys/devices/platform/soc@0/aa00000.video-codec` → `FSETTLE 6` 后**无** `FSETTLED 6`，随后 panic=15 复位回旧核。
  - ⇒ **单一触发 uevent = `aa00000.video-codec` 的 `add` 事件**（写 uevent 本身返回；panic 发生在 `udevadm settle` 等 udevd 处理该事件期间）。

### 关联面与假设（待验证）

- `aa00000.video-codec`：modalias `of:Nvideo-codecT(null)Cqcom,sm8750-iris`；`/lib/modules/…/modules.alias` 匹配 `qcom_iris`；udev 规则 `/usr/lib/udev/rules.d/80-drivers.rules:5` `ENV{MODALIAS}=="?*", RUN{builtin}+="kmod load"`。旧核当前该设备无 driver 绑定、`lsmod | grep iris` 未加载。
- 假设（未证实）：patched 暖启核上该 uevent 驱动 udev `kmod load`/`qcom_iris` probe（继承旧核 venus/iris、IOMMU、clock/power 状态）触发 panic；下一步先验证 `modprobe qcom_iris` 是否单独复现，再评估 kexec 退出侧复位或 iris quarantine/preload 方案。
- 证据：`device/reports/artifacts/kexec-warm-test-20261222/run7-probe.log`、`run7-trigger.log`、`run8-probe.log`、`run8-trigger.log`。
