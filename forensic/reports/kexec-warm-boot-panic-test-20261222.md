# kexec 暖启新核方案测试判定（2026-12-22）

> 结论先行：上一轮 researcher 建议的几项隔离实验已实测；**ITS 认领补丁（draft m-gic-its-claim）能清掉 99 条 ITS timeout、把 `/init` 从 133 s 拉回 ~9 s，但仍会在 systemd 起动后 ~1 s 内 panic**；改为**屏蔽 `systemd-udev-trigger.service`** 后，同一补丁内核跑到完整用户态（phoc/greetd/wlan/BT）并存活 ≥130 s（ITS timeout=0）。⇒ 当前 kexec 暖启 panic 的触发点在 **udev coldplug（systemd-udev-trigger）链路**，不是 ITS 残留、不是 kdump-load/pstore-catch/ath12k-retry/camera。  
> 设备最终已回盘上旧核 `g0c176e8fd5eb`；测试用临时 unit/脚本已清理，`systemd-udev-trigger` 已恢复；未写 boot/GPT/分区。

## 0. 基线与现场

- 在机旧核：`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（boot_b 冷启）
- 暖启目标：`lts-74` @ `3ea99c849`，UTS `…g3ea99c8493cb`；后续测试 ITS claim 时临时提交 `688cf9119`（已保留分支 `test/its-claim-20261222`，当前 lts-74 HEAD 已恢复 `3ea99c849` 并重建基线产物）
- 载具：`kernel/power/scripts/kexec-boot.sh --initrd device/out/ramdisk-vk181-working.cpio.gz`；每轮锁设备；无分区写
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

## 7. `modprobe qcom_iris` 单因复现 + panic 栈拿到（2026-12-22 22:00，run9）

> 结论：**`modprobe qcom_iris` 单因即可复现暖启 panic**（不需要 udev coldplug）；**panic 栈已通过 kdump 暖启捕获拿到**：进程 `v4l_id` 打开 `/dev/video*` → `iris_open` → `iris_core_init` → `iris_fw_load` → `memset(memremap(video@9c300000, 8 MiB), 0, 8 MiB)` 触发 **synchronous external abort**。冷启同模块/同固件正常（旧核桌面在跑、`/dev/video*` 在），故是**暖启继承的 iris/PAS/显存状态**问题（具体保护机制未证实，见 §7.4）。

### 7.1 实验设置（run9）

- 目标核：patched Image `…g688cf9119907`（ITS claim 分支）；dtb `e12/dtb-patched`；initrd `device/out/ramdisk-vk181-working.cpio.gz`；cmdline 沿用旧核 + `kexec_target=1`。
- **暖启 kdump 的关键**：crash kernel 也换成同一 patched Image（原 `/var/lib/kdump` 的旧 `g0c176` Image 无 ITS claim；本轮临时把 `…g688cf9119` 部署到 `/var/lib/kdump/` 并把 `elden-kdump.kernel` 指向它），测试后已恢复旧指针与旧 Image。
- 临时 probe：`kexec-irisprobe.service`（`DefaultDependencies=no; After=systemd-remount-fs.service; Before=systemd-udev-trigger.service; WantedBy=sysinit.target`），脚本先调 `/usr/local/sbin/elden-kdump-load.sh` 并断言 `kexec_crash_loaded=1`，再 `modprobe qcom_iris`，日志落 `/var/tmp/kexec-irisprobe-<boot_id>.log`。
  ⇒ **`systemd-udev-trigger` 被本服务按 ordering 挡住（未 mask）**仍复现 ⇒ 与 coldplug 无关。
- kexec 前按 §6 踩坑停纯 GUI/容器服务并确认 `phoc=0`；无分区写。

### 7.2 读数（证据：`artifacts/kexec-warm-test-20261222/run9-*`）

`run9-irisprobe.log`：
```
start uname=…g688cf9119907 uptime=9.94 bid=190971f9-… rw_wait=0
kdump_load_rc=0 out=[elden-kdump-load] loaded: Image-…g688cf9119907 + initrd-kdump.cpio.gz（预留 805306368 B）
kdump_loaded=1 crash_size=805306368
before iris_loaded=0 driver=none
modprobe_start uptime=10.37
modprobe_rc=0 out= uptime=10.38
```
（无 `survived_5s` 行 ⇒ 随后 panic）

`run9-dmesg-kdump.txt`（kdump 落盘，`run9-kdump.meta`: `dmesg_rc=0 vmcore_rc=0`；vmcore 112,517,108 B 留在设备 `/var/crash/vmcore-kdump-19700107T064049Z`）：
```
[   10.398083] [    T604] Internal error: synchronous external abort: 0000000096000010 [#1]  SMP
[   10.398125] [    T604] CPU: 0 UID: 0 PID: 604 Comm: v4l_id Kdump: loaded Tainted: G   M  …g688cf9119907 #8 PREEMPT
[   10.398144] [    T604] pc : __pi_memset_generic+0x16c/0x188
[   10.398152] [    T604] lr : iris_fw_load+0x15c/0x4e8 [qcom_iris]
…
[   10.398220] [    T604] Call trace:
[   10.398223] [    T604]  __pi_memset_generic+0x16c/0x188 (P)
[   10.398228] [    T604]  iris_core_init+0xb4/0x180 [qcom_iris]
[   10.398235] [    T604]  iris_open+0x84/0x448 [qcom_iris]
[   10.398242] [    T604]  v4l2_open+0x74/0x170 [videodev]
[   10.398255] [    T604]  chrdev_open+0xb4/0x218
…
[   10.398321] [    T604] SMP: stopping secondary CPUs
[   10.398706] [    T604] Starting crashdump kernel...
```
- `modprobe rc=0` 后 11 ms 即 fault；触发进程是 udev 规则对新建 `/dev/video*` 拉起的 `v4l_id`（先 open 的设备节点）。
- 寄存器/地址对齐：`x25=0x9c300000`、`x22=0x800000`、`x0=x8=ffff800084800000`。`0x9c300000` = DT `video_mem: video@9c300000 { reg = <0 0x9c300000 0 0x800000>; no-map; }`（iris `memory-region`）；`x0` 是 `memremap(mem_phys, res_size, MEMREMAP_WC)` 的 VA。
- 源码落点：`drivers/media/platform/qcom/iris/iris_firmware.c` `iris_load_fw_to_memory()`：`mem_virt = memremap(mem_phys, res_size, MEMREMAP_WC); memset(mem_virt, 0, res_size);` ⇒ **fault 在该首次 memset**，在 `qcom_mdt_load`/`qcom_pas_auth_and_reset` 之前。
- 整轮 kexec→panic→kdump 落盘→回旧核 ≈24 s（`run9-run.log`）；systemd 时间线见 dmesg 879–884 行。

### 7.3 判定

1. **单因果**：`modprobe qcom_iris` 在 patched 暖启核（`iris_loaded=0`、`driver=none`）单独即可复现，不需要 `systemd-udev-trigger`/全量 uevent；`aa00000.video-codec` 的 add uevent（§6）只是触发同一个 `kmod load`。
2. **panic 栈已确认**：fault 不在 qcom_iris probe 阶段，而是**首个 open `/dev/video*`**（udev 的 `v4l_id`）把 core 拉起到 `iris_fw_load`，在清零 `video_mem`（8 MiB, `no-map` 预留）时发生同步外部中止。
3. **冷启对照**：旧核冷启同样 `qcom_iris` 绑定、`/dev/video*` 在、桌面正常 ⇒ 非模块/固件/DT 本身坏，**暖启特有的残留硬件/TZ/PAS 状态**。

### 7.4 根因假设（未证实）与下一步

- 假设：旧核冷启的 udev 早已让 `iris_fw_load` 跑过 `qcom_pas_auth_and_reset(9)` + `qcom_scm_mem_protect_video_var(...)`；kexec 退出侧没有 quiesce（没关 iris/PAS、没把 `video_mem` 的 TZ/XPU 保护/所有权还给 HLOS），暖启新核 CPU 直接写 `video@9c300000` 被总线/XPU 拒绝 ⇒ external abort。
- 对照实验（已执行，结果见 §8.5）：
  a) 旧核 kexec 前 `rmmod qcom_iris`（走 `iris_remove→iris_core_deinit→iris_fw_unload→qcom_pas_shutdown`；注意驱动里**没有** unprotect 调用）后再暖启 + `modprobe qcom_iris`；
  b) 或旧核启动时禁掉 iris 加载（不让旧核碰 video_mem）再暖启 → 验证「旧核 iris 会话是残留源」；
  c) 若 a/b 仍 abort ⇒ 保护在 TZ/XPU 层且需 SCM unprotect/assign_mem（或 kexec 退出链复位 PAS/IOMMU）。

### 7.5 收尾状态

- 设备：已回旧核 `g0c176e8fd5eb` 冷启；GUI/容器服务已恢复（`phoc` 在，`systemctl --failed=0`）；`kexec-irisprobe` service/script/symlink、`/var/tmp/kexec-irisprobe-*` 与 `/var/tmp/kexec-1826779` 已清理；`/var/lib/kdump/elden-kdump.kernel` 已恢复旧 `…g0c176` 并用 `elden-kdump-load.sh` 重载（`kexec_crash_loaded=1`）；临时部署的 `/var/lib/kdump/Image-…g688cf9119907` 已删除；`systemd-udev-trigger` 未改（static，正常）。
- 设备遗留证据（未删）：`/var/crash/{dmesg-kdump-19700107T064049Z.txt,kdump-19700107T064049Z.meta,vmcore-kdump-19700107T064049Z}`。
- 复现脚本暂存在 `artifacts/kexec-warm-test-20261222/run9-irisprobe.{sh,service}`，设备侧已清理。

## 8. 线内累计进度与交接（2026-10-24 → 2026-12-22）

> 交接任务：taskboard `t-20261222-160d7d`（board `y700-elden-bfe91ed6`）；kb pitfall 672/674、runbook 673。

### 8.1 阶段链

| 阶段 | 结论 / 读数 | 证据 |
|---|---|---|
| ① ITS 退出侧 quiesce（2026-10-24） | `gic_its_quiesce_for_kexec()`：ITS timeout 99→33 次，/init 126→43 s；残留 8 个 RD 继承 EnableLPI=1 | commit `bda8ff665c`（vk153） |
| ② ITS incoming claim（2026-10-24） | 认领继承 LPI 表：timeout 99→0，/init 126.35→1.31 s；已上游投递 `kernel/interconnect/drafts/m-gic-its-claim-20261024` | commit `de2eba0047` / `87d3f40926`；lts-74 测试分支 `test/its-claim-20261222`=`688cf9119` |
| ③ 暖启 panic 隔离（2026-12-22，e705270497） | patched 核 ITS timeout 0、到用户态 ~9 s，但 ~10.5 s panic；E1/E2/E3/E6/E8 排除 oops=warn、kdump-load、pstore-catch、ath12k-retry、camera；mask `systemd-udev-trigger` 后存活 ≥130 s 完整用户态（phoc/wlan/BT） | 报告 §1–§3；`journal-boot-e9.txt`、`journal-boot-e11.txt`、`kexec-survive-*.txt` |
| ④ uevent 二分（2026-12-22，f6d660d6ee） | run7 锁定批次索引 [3530,3540)；run8 聚焦 10 条 ⇒ 单一触发 = `aa00000.video-codec` 的 `add` 事件（modalias `qcom,sm8750-iris` → `qcom_iris`） | 报告 §6；`run7-*`、`run8-*` |
| ⑤ 单因 + panic 栈（2026-12-22，a3974c216d） | run9：`modprobe qcom_iris`（此前 `iris_loaded=0/driver=none`，`systemd-udev-trigger` 被 probe ordering 挡住）rc=0 @10.37 s，11 ms 后 abort；栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`，进程 `v4l_id`；地址 `video_mem video@9c300000` 8 MiB `no-map`；冷启同模块/固件正常 | 报告 §7；`run9-*`（栈在 `run9-dmesg-kdump.txt` L885–925） |
| ⑥ 退出侧 quiesce 对照 a/b（2026-12-22） | run10a：旧核 `rmmod qcom_iris` rc=0 → 暖启 `modprobe qcom_iris` rc=0，存活 5 s（无 abort，无新 crash）；run11b：旧核启动 `blacklist qcom_iris`（`NO_IRIS_MODULE`/`DRIVER_NONE`）→ 暖启 `modprobe qcom_iris` + 显式 open `/dev/video17` rc=0，存活 5 s（无 abort） | 报告 §8.5；`run10a-*`、`run11b-*`、`run11-irisprobe.sh` |

### 8.2 当前判定（已证实 / 未证实）

- **已证实**：触发 uevent = `aa00000.video-codec` add；`modprobe qcom_iris` 单因可复现；fault 在首个 open `/dev/video*`（udev `v4l_id`）拉起 core 后，`iris_load_fw_to_memory()` 首次 `memset(memremap(video@9c300000, 8 MiB), 0, 8 MiB)` 发生 synchronous external abort；冷启正常 ⇒ 暖启特有残留状态；暖启 kdump 可取证（crash kernel 用 ITS-claim patched Image，`dmesg_rc=0 vmcore_rc=0`）。
- **已证实（2026-12-22 §8.5）**：残留源是**旧核 iris/PAS 会话**——旧核先 `rmmod qcom_iris`（对照 a）或启动即禁 iris 不碰 `video_mem`（对照 b）后，暖启新核 `modprobe qcom_iris`/open `/dev/video17` 均成功、存活 5 s，不再 external abort。
- **未证实**：为何 `rmmod`（只走 `qcom_pas_shutdown`，无 unprotect）就足以解除；被拒/被保护的层级（TZ/XPU 还是 PAS/IOMMU 所有权）未定位；未测无 rmmod 的退出链 unprotect 补丁。
- **异常观察**：一次旧核 `rmmod qcom_iris` 卡在 D 态：`__synchronize_irq ← disable_irq ← iris_vpu_power_off ← iris_core_deinit ← iris_remove`（sysrq-b 恢复）；与暖启/重启后残留 IRQ 态关系未证实。
- **其他 open 项**：暖启新核无串口根因 = `i2c@a94000` geni_i2c tx DMA `-5`（`gpi a00000.dma-controller EV ALLOCATE -5`）→ `redriver@4f` 未探 → `88e3000.phy` deferred → `a600000.usb` deferred → 无 UDC/`ttyGS0`（kb 674；E11 dmesg L603–607/884–889/927）；`kexec-boot.sh` 假绿回退判据与 `/var/tmp/kexec-$$` 残留未修；宿主 `elden-serial-logger.service` ExecStart 仍指仓库重排前路径（`/home/xuqianhui/y700-elden/scripts/serial-fanout.sh`，2026-12-22 06:00 起 failed）未修。

### 8.3 对照实验计划（已在 §8.5 完成 `t-20261222-160d7d`）

- **a/b 结论**：均已通过（不再 abort）；后续若要修 kexec 退出侧，方向是把 `rmmod`/PAS shutdown 等价 quiesce 接入 kexec 退出链（或 `iris` kexec notifier）。
- **遗留**：未测 SCM unprotect/assign_mem；未改 kexec-boot.sh / serial-fanout 路径等旧债。

### 8.5 对照 a/b 实测（2026-12-22 23:00，task `t-20261222-160d7d`）

- **对照 a（旧核先 `rmmod qcom_iris`）**：旧核冷启（`g0c176`）加载了 qcom_iris；stop 服务后 `rmmod qcom_iris` rc=0（`/proc/modules` 无 iris、driver=none），随后 kexec patched Image（`g688cf9119`）+ run9 probe：
  - `start uptime=9.69`；`kdump_load_rc=0`；`kdump_loaded=1 crash_size=805306368`；`before iris_loaded=0 driver=none`；
  - `modprobe_rc=0 @10.12`；`survived_5s uptime=15.13 iris_loaded=1 driver=.../qcom-iris`；
  - 无 external abort、`/var/crash` 无新条目、无新 dmesg 异常（`run10a-newdmesg-grep.txt` 仅 probe 行）。
  - 注：本轮 probe 未显式 open 节点，open 由 udev `v4l_id` 触发（与 run9 相同链路）；对照 b 用显式 open 补齐。
- **对照 b（旧核启动禁 iris，从未碰 `video_mem`）**：`/etc/modprobe.d/blacklist-iris.conf`=`blacklist qcom_iris` + sysrq-b 冷重启；暖启前核查 `NO_IRIS_MODULE`/`DRIVER_NONE`。kexec patched Image + probe v2（`run11-irisprobe.sh`，显式 open iris 节点）：
  - `start uptime=9.96`；`kdump_load_rc=0`；`kdump_loaded=1`；`before iris_loaded=0 driver=none`；
  - `modprobe_rc=0 @10.42`；`iris_video_node=/dev/video17`；`open_start @10.43` → `open_rc=0 @10.48`；`survived_5s uptime=15.49 iris_loaded=1 driver=.../qcom-iris`；
  - 无 external abort、`/var/crash` 仍只有 run9 三件、无新 vmcore。
- **判定**：a/b 均不再 abort ⇒ **残留源 = 旧核 iris/PAS 会话（`qcom_pas_auth_and_reset(9)`+`qcom_scm_mem_protect_video_var`）；退出侧 `qcom_pas_shutdown` 已足以让暖启新核重新写 `video@9c300000`**。具体被保护层级（TZ/XPU vs PAS/IOMMU 所有权）仍未证实；一次 `rmmod` 卡 `disable_irq→__synchronize_irq` D 态（§8.2 异常观察）。
- **证据**：`device/reports/artifacts/kexec-warm-test-20261222/run10a-{run.log,irisprobe.log,dmesg.txt,newdmesg-grep.txt,post.txt}`、`run11b-{run.log,irisprobe.log,dmesg.txt,post.txt}`、`run11-irisprobe.sh`、`run11b-{cleanup,final-state}.txt`。

### 8.4 环境与状态快照（2026-12-22 22:35 核查）

- lts-74 worktree：HEAD=`573185765`（elden 0019.1，父 `3ea99c849`；21:12 提交）；测试分支 `test/its-claim-20261222`=`688cf9119`（19:56，基于 `3ea99c849`）。patched Image（UTS `…g688cf9119907`）在宿主 `/tmp/kexec-test-current/e12/Image-patched`；worktree 基线 Image（mtime 20:08，UTS `…g3ea99c8493cb`）**未含** 0019.1（纯 DTS binding 改动，与 iris 无关）；设备 `/lib/modules/…g688cf9119907` 保留。
- 设备：旧核 `g0c176e8fd5eb` 冷启在线、桌面正常（`failed=0`）；`kexec_crash_loaded=1`（旧 Image 已重载）；`/var/lib/kdump` 4 件 + 旧 Image；临时 probe service/script/`/var/tmp/kexec-irisprobe-*` 已清；`/var/crash` 保留 `dmesg-kdump-19700107T064049Z.txt`、`kdump-19700107T064049Z.meta`、`vmcore-kdump-19700107T064049Z`（112,517,108 B）。
- 复现载具：`kernel/power/scripts/kexec-boot.sh --image /tmp/kexec-test-current/e12/Image-patched --dtb /tmp/kexec-test-current/e12/dtb-patched --initrd device/out/ramdisk-vk181-working.cpio.gz --command-line "<旧核 cmdline> kexec_target=1"`；kexec 前 stop `greetd droidloomd waydroid-container waydroid-ipv6 droidloom-braun-camera-stub bluetooth wpa_supplicant` 且确认 `phoc=0`。
- 宿主临时证据目录 `/tmp/kexec-test-current/{e9,e11,e12,e13}`（临时，非权威；权威件在仓库 artifacts）。

### 8.6 收尾状态（2026-12-22 23:05 核查，本任务后）

- 设备已回旧核 `g0c176e8fd5eb` 冷启（boot_id `7f9b42f6-50af-4f68-beef-2db95421f4c8`），桌面正常：`phoc=1`、`greetd=active`、`failed=[]`（boot 时 `elden-sensorspd` 因 `/dev/fastrpc-adsp` 权限竞态失败，`systemctl restart` 后 active）；`qcom_iris` 已重载并绑定 `qcom-iris`。
- `/var/lib/kdump/elden-kdump.kernel` 恢复指向旧 `Image-…g0c176e8fd5eb`；临时部署的 `Image-…g688cf9119907` 已删；`kexec_crash_loaded=1`（`crash_size=805306368`）。
- 临时 `kexec-irisprobe` service/script/symlink、`blacklist-iris.conf`、`/var/tmp/kexec-*`、`/var/tmp/kexec-irisprobe-*` 均已清理；`/var/crash` 仍保留 run9 三件证据。
- 证据见 `run11b-final-state.txt`、`run11b-cleanup.txt`。

## 9. 收束结论（2026-12-22 调查线结案）

### 9.1 调查链（均已落盘可复现）

1. ITS 跨 kexec：退出侧 quiesce vk153 + incoming claim 补丁（timeout 99→0，/init 126.35→1.31 s）。
2. 暖启 panic 隔离：mask `systemd-udev-trigger` 后存活 ≥130 s ⇒ 触发在 udev coldplug。
3. uevent 二分：run7/run8 锁定单一触发 = `aa00000.video-codec` add（`qcom,sm8750-iris` → `qcom_iris`）。
4. 单因 + panic 栈：run9 `modprobe qcom_iris`（+udev `v4l_id` open /dev/video*）→ `iris_fw_load` 首次 `memset(video@9c300000)` 同步外部中止；patched crash kernel 的暖启 kdump 落盘成功（`dmesg_rc=0`、`vmcore_rc=0`）。
5. 退出侧 quiesce 对照：run10a（旧核 `rmmod qcom_iris`）与 run11b（旧核启动 `blacklist qcom_iris`，从未碰 video_mem）暖启后 `modprobe qcom_iris` + open `/dev/video17` 均 rc=0 且存活 5 s，无 abort。

### 9.2 结案判定

- **根因已证实**：旧核 iris/PAS 会话（`qcom_pas_auth_and_reset(9)` + `qcom_scm_mem_protect_video_var`）在 kexec 退出侧未 quiesce，暖启新核 CPU 首次写 `video@9c300000` 被总线拒绝 ⇒ synchronous external abort。**不是**冷启驱动/固件/DT 问题。
- **退出链缺口**：`kernel_kexec()` 走 `kernel_restart_prepare() → device_shutdown()`，只调用驱动 `.shutdown`；`qcom_iris` 平台驱动只有 `.remove`（`iris_probe.c:463`），没有 `.shutdown`/kexec quiesce 回调。
- **修复方向（未实现，后续另立任务）**：给 `qcom_iris` 增加 `.shutdown`（执行 `iris_core_deinit → qcom_pas_shutdown`，并规避 `disable_irq→__synchronize_irq` D 态挂死路径）或统一 PAS/外设 kexec quiesce 机制；修复前暖启实验须先 `rmmod qcom_iris` 或旧核启动 `blacklist qcom_iris`。
- **仍 open（不阻塞本调查线结案）**：
  - 被拒/被保护层级（TZ/XPU 保护 vs PAS/IOMMU 所有权）未定位；未测 `qcom_scm_assign_mem`/unprotect。
  - 一次旧核 `rmmod qcom_iris` 卡 D 态 `disable_irq→__synchronize_irq`（sysrq-b 恢复），与残留 IRQ/硬件态关系未证实。
  - 暖启新核无串口（`i2c@a94000` geni_i2c tx DMA -5 → `a600000.usb` deferred → 无 UDC/`ttyGS0`）、`kexec-boot.sh` 假绿判据与 `/var/tmp/kexec-$$` 残留、宿主 `serial-fanout` 旧路径 unit 修复。
- **证据与索引**：本报告 §7/§8；`artifacts/kexec-warm-test-20261222/run9-*`、`run10a-*`、`run11b-*`；pitfall #952（`device/pitfalls/sessions/952-*.md`）；task `t-20261222-160d7d`（收尾因 reservation 过期由用户豁免）。
- **设备收尾**：旧核 `g0c176e8fd5eb` 冷启（`failed=0`、`phoc=1`、`qcom_iris` 已加载绑定）；kdump 指针恢复旧 Image、`kexec_crash_loaded=1`；临时 probe/blacklist/patched crash Image/`/var/tmp/kexec-*` 已清理，`/var/crash` 留 run9 三件证据。
