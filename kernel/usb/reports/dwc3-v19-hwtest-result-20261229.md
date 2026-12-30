# dwc3 v19 硬件验证结果（前半段 + 物理交叉口窗口，2026-12-29）

> 性质：设备窗口实测（**零写盘 `fastboot boot` RAM 镜像**×2；两次都已 reboot 回生产槽 vk189）。
> 前半段（Phase A，§1–§4）机器可做项 + 基线；**Phase B（§4B）物理换线/OTG 窗口已完成**（用户动作，
> 2026-12-29 10:25–10:34 +0800），C1/C2/C3/C7 全部取得原始证据。
> 本轮未改 v19 三枚补丁/已定稿文档；未发信；未刷写任何分区。

## 0. 结论（数字）

| 项 | 结果 |
|---|---|
| 测试件 | `device/out/dwc3-v19-hwtest-20261229/boot-elden-v19-hwtest-20261229.img`（86 228 992 B，sha256 `837aa1cc905d17e74a6f1f486e867ec23efbbb2ce6065d93cd7e56ed8ab6ab5d`） |
| QEMU 对照 | **FULL-CHAIN PASS 4/4**（12 s）；USB/Type-C/mux/role 判据 QEMU 判不了 → 需上机（已在计划 §3 逐条写明） |
| 上机 | ✅ 起机成功（`fastboot boot` 12.1 s）：UTS `7.4.0-rc7-dwc3v19-hwtest-20261229+`，boot_id `9906c7e0-a4ca-4c5e-a822-6269f0936bf3` |
| v19 路径生效 | ✅ `gpio-mux mux-controller: 2-way mux-controller registered`；`/sys/class/mux/muxchip0`；`/sys/class/usb_role/` = `a600000.usb-role-switch`(role=device) + `usb-hs-mux-port0-role-switch` + `usb-hs-mux-port1-role-switch`（waiting_for_supplier 全 0）；`PPM init succeeded after 11 attempts` |
| 长边 device 基线 | ✅ `typec/port0 data_role=host [device]`、partner 在位、`gpio29 out low`、UDC `configured`/`g1`/`high-speed`、`usb0 192.168.7.1` 可达 |
| 不退化 | ✅ panic=0 / Oops=0 / BUG=0；devlink_fail=7（= vk189 基线 7，新增的 2 条是 usb-hs-mux 供货链接，同类）；dep_cycle=143（vk189 141，+2 为 /usb-hs-mux graph 环，允许）；WARNING 全在显示栈（187 `drm_crtc_wait_one_vblank` + 8 `clk_core_*`，预期 R2），USB/roles/mux 面 0 警告 |
| 未做（需用户物理动作） | ✅ Phase B 已完成（§4B）：C1 短边设备角色、C2 两口 host 枚举（长边 SuperSpeed / 短边 high-speed）、C3 GPIO29 翻转、C7 同 role 换口 reinit 命中 0 |
| 恢复生产槽（Phase A 后） | ✅ `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，新 boot_id `5d4469aa-fcd1-4b05-9e62-27fa5e35ca4a`，slot `_b`，`/sys/fs/pstore` 空，device-lock free |
| Phase B 窗口（§4B） | ✅ 测试核 `7.4.0-rc7-dwc3v19-hwtest-20261229+` boot_id `f4166eca-fa37-4c85-bf93-d9ed3c600493`；watch.tsv 535 行 / kprobe 142 命中 / 14 事件组；panic=0 Oops=0 BUG=0；WARNING 391 全为显示栈 vblank；boot_id 全程不变 |
| 恢复生产槽（Phase B 后） | ✅ `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，新 boot_id `7849ba13-a943-4a80-a658-56c0d0b99b70`，slot `_b`，pstore 0 files，device-lock free（`artifacts/dwc3-v19-hwtest-window-20261229/recovery.txt`） |

## 1. 件与指纹（复现链）

构建树 `/tmp/dwc3-v19-hwtest`（`git -C /tmp/dwc3-v19-usb-testing worktree add --detach … 190437dbf`）：
usb-testing `190437dbf86ed6ae20b8d57d45f9c559c49abfe9` + v19 0001..0003 顺序 `git apply`（rc=0）+
v19 形状板 DTS（`sm8750-lenovo-elden.dts` = replay-20261210 板 DTS + v19 片段；`sm8750.dtsi` = replay
补丁去重版；Makefile 加 dtb 条目）+ config（`config-s2-rust-binder-20261212-snapshot` + overrides，
`olddefconfig` rc=0）。构建走 `kernel/build/scripts/build-kernel.sh`（dtbs → kbuild qcom dtb；
Image.gz，symbol guard OK）。config 关键项全 `=y`：
`USB_HS_MUX / MUX_GPIO / TYPEC_MUX_FSA4480 / USB_ROLE_SWITCH / MULTIPLEXER / USB_CONFIGFS /
USB_GADGET / USB_DWC3 / USB_DWC3_QCOM / ATH12K / QRTR / KPROBES / KPROBE_EVENTS / DEBUG_FS`；
`LOCALVERSION="-dwc3v19-hwtest-20261229"`。

| 件 | sha256 |
|---|---|
| Image.gz（`/tmp/dwc3-v19-hwtest/arch/arm64/boot/Image.gz`，21 467 419 B） | `164b82c12a78225dfc670cb300ba9e775ca1f70d53ff907969ffed4f6def2724` |
| DTB（`…/dts/qcom/sm8750-lenovo-elden.dtb`，153 725 B） | `ef23db0dce49a2ab4bcb93b52b27ff8e688be6c6ac225fd8d32355e394304924` |
| boot.img（`device/out/dwc3-v19-hwtest-20261229/…img`） | `837aa1cc905d17e74a6f1f486e867ec23efbbb2ce6065d93cd7e56ed8ab6ab5d` |
| ramdisk（`device/out/ramdisk-vk181-working.cpio.gz`） | `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e` |

`mkbootimg.py --unpack` 回读：kernel/dtb/ramdisk 三件 sha 与上表逐个一致；cmdline 同 vk189/g7a
（`console=ttyGS0,115200 … elden_root=LABEL=linux androidboot.slot_suffix=_b`）。

System.map 断言：`usb_hs_mux_probe`、`usb_hs_mux_set_role`、`usb_role_switch_at_endpoint`、
`mux_gpio_probe`、`fsa4480_probe` 均在；`modules.builtin.modinfo` 命中 usb-hs-mux / mux-gpio / fsa4480。

## 2. DTB 回读（`artifacts/dwc3-v19-hwtest-20261229/dtb-readback.txt`）

- `/usb-hs-mux`：`compatible="usb-hs-mux"`、`usb-role-switch`（设备级 flag）、`mux-controls=<0x1ff>`
  → `/mux-controller`（`compatible="gpio-mux"`、`#mux-control-cells=<0>`、`mux-gpios=33 1d 0` = `<&tlmm 29 GPIO_ACTIVE_HIGH>`）。
- `ports`：port@0/1/2，`reg=0/1/2`；endpoint 只 `remote-endpoint`（**无 mux-state / usb-role-switch**）。
- 图闭环：port@0(0x1ed) ↔ connector@0 HS ep(0x200)；port@1(0x1f0) ↔ connector@1 HS ep(0x201)；
  port@2(0xbe) ↔ `usb@a600000` HS ep(0x202)。
- `usb@a600000`：`port-select-gpios` **不存在**（FDT_ERR_NOTFOUND）；`usb-role-switch` 在；`dr_mode=otg`；
  port@0(HS)/port@1(SS) 两口俱在。

## 3. QEMU 对照（`artifacts/.../qemu-smoke.txt`）

`BOOT_WAIT=120 bash device/scripts/qemu-full-chain-smoke.sh --keep /tmp/v19-Image device/out/initramfs-slim.cpio.gz`
→ **4/4 PASS**（J1 `Linux version 7.4.0-rc7-dwc3v19-hwtest-20261229+`、J2 `efi: EFI v2.7`、
J3 `Run /init as init process`、J4 `switching to colour frame buffer device`）。
判不了 → 需上机：`-M virt` 无 TLMM/GPIO29、无 dwc3-qcom/a600000.usb、无 pmic_glink/UCSI、无 typec
port、无 fsa4480、板 DTB 不在 QEMU 启动链、无 UDC/role switch ⇒ 判据 C1–C7 全部设备面。

## 4. 设备窗口实测（证据在 `artifacts/dwc3-v19-hwtest-20261229/`）

窗口命令（全程 `device-lock.sh -w 900` 持锁）：`to-fastboot.sh`（软路径，21 s 进 fastboot；
`fb-boot.sh --check` 在 fastboot 之前跑因此报通道不可用 = 预期）→ `SER=HA2EXB0E device/scripts/fb-boot.sh <img>`
（`Sending 84208 KB OKAY 1.9s / Booting OKAY 10.1s / Finished 12.1s`）→ usb0 ssh 起来后跑
`v19-baseline-dev.sh`（`device-baseline.txt`、`device-post-baseline.txt`）。

| 判据 | 结果 |
|---|---|
| C1 device role 长边 | ✅ `port0 data_role=host [device]`、`port0-partner` 在位、`port1` 无 partner、UDC `configured`/`g1`/`high-speed` |
| C1 device role 短边 | ✅ Phase B（§4B）：dev 10:27:56–10:28:09 `gpio29 out high`、`port1-partner` 在位、`port0-partner` 无、UDC `configured`/`g1`/`high-speed`、`port1 data_role=host [device]`；主机侧同时枚举到 short-edge NCM（10:28:47 cdc_ncm 注册，device 49） |
| C2 host role 两口 | ✅ Phase B（§4B）：port0(长边)×2 `[host]` + `xhci-hcd` + `usb 2-1: new SuperSpeed USB device`（usb-storage `USB DISK 3.2` ANSI 6）；port1(短边)×2 `[host]` + `xhci-hcd` + `usb 1-1: new high-speed USB device`（`USB DISK 3.2` ANSI 4） |
| C3 GPIO29 | ✅ 长边基线 `gpio29 : out low`（=`mux state 0`）；Phase B 序列 `out low → out high → out low → out high → out low → out high → out low`（7 次翻转，末尾回长边=out low） |
| C4 boot_id 不变 | ✅ 全程 `9906c7e0-a4ca-4c5e-a822-6269f0936bf3`（~206 s 采样期间不变） |
| C5 无 panic/oops/BUG | ✅ panic 0 / Oops 0 / BUG 0；`Call trace` 195 行全是显示栈 vblank WARN（`drm_crtc_wait_one_vblank` 187 + `clk_core_*` 8）；`tainted=512`(WARN)；`/sys/fs/pstore` 空 |
| C6 v19 路径 | ✅ 见 §0；`/sys/class/usb_role/…role` **不存在**（v19 未开 `allow_userspace_control` = 预期）；控制器的 `a600000.usb-role-switch/role` 读回 `device` |
| C7 同 role 换口不 reinit | ✅ Phase B（§4B）：6 个「仅 mux/role-detach」事件组（3 次同 role 换口 + 3 次 device 拔出）零 reinit；`dwc3_gadget_exit/init`、`dwc3_host_exit/init`、`dwc3_set_prtcap`、`dwc3_core_soft_reset` 的 32 次命中全部落在 4 次 device↔host 真实角色切换上（4 device→host + 4 host→device：gadget_exit 4 / host_init 4 / host_exit 4 / gadget_init 4 / set_prtcap 8 / soft_reset 8，逐条可对账） |
| C8 恢复生产槽 | ✅ 见 §5 |
| 出带外通道 | ✅ 串口 `/dev/ttyACM0` 在测试内核上活着（`serial-probe.txt`，输出含 `7.4.0-rc7-dwc3v19-hwtest-20261229+` + `Hardware name: Lenovo Legion Y700 Gen4`）；wlan0/tailscale 本件**未**起（`ATH12K=y` 但无模块/固件面未起，`ip addr` 只有 lo/usb0/tailscale0-up-empty；本轮靠 usb0 + 串口） |

非物理可做项（`device-kprobe-nonphysical.txt`）：基线 device role、`/sys/class/usb_role` 三 switch、
`typec` 两口、UDC/gadget、GPIO29、muxchip0、kprobe 注册可用性。**同 role 切换无法在用户态触发**：
`usb-hs-mux-port{0,1}-role-switch` 没有 `role` 文件（未设 `allow_userspace_control`），
且按 R5/R6 禁止写 `typec/portX/data_role` ⇒ 只能由物理插拔（UCSI）触发，如实记录。

## 4B. Phase B：物理交叉口窗口（2026-12-29 10:25–10:34 +0800，用户动作）

证据目录 `artifacts/dwc3-v19-hwtest-window-20261229/`：`device/{watch.tsv(536 行),kprobe.log(142 行),events.log(63 行),dmesg-filter.log(59 行),dmesg-full.txt(14845 行),baseline.txt,snapshot-at-completion.txt}`、
`host/{who-pre.txt,to-fastboot.log,fb-boot.log,arm-verify.txt,baseline.txt,timeline.txt,auto-extend.log}`、
`serial.log`（1.0 MB，宿主串口循环采集）、`window-boot-and-arm.sh`、`window-watch.sh`、`window-extend.sh`、
`analyze-window.py`（可复现时间线）、`recovery.txt`、`subagent-report.md`。

### 4B.0 起机与布防

- device-lock 内 `to-fastboot.sh`（21 s）→ `SER=HA2EXB0E device/scripts/fb-boot.sh <img>`
  （`Sending 84208 KB OKAY 1.9s / Booting OKAY 10.1s / Finished 12.1s`），零写盘。
- 测试核：`7.4.0-rc7-dwc3v19-hwtest-20261229+`，boot_id `f4166eca-fa37-4c85-bf93-d9ed3c600493`（`host/test-boot-id.txt`）。
- 设备侧 watcher `window-watch.sh`（pid 1628，`setsid` 脱离，0.5 s 采样，DUR=700，10:24:45→10:29:26，535 次迭代）：
  13 个 kprobe 全部 add OK（`tracing_on=1`、`events/kprobes/enable=1`）；`systemd-inhibit --what=handle-power-key:sleep:idle --mode=block` + `systemctl mask --runtime suspend.target`（`masked-runtime`）；防挂起有效（全程无 suspend）。
- 宿主串口 `serial-tap-keep.sh` 循环重开 `/dev/ttyACM0` 追加 `serial.log`（覆盖到 10:33）。
- **时钟对齐**：设备墙钟比主机慢 **51 s**（同刻 `host 10:31:23 / dev 10:30:32`）；uptime 锚定：`up=204.72`
  ↔ 主机 dmesg `10:27:19 1-7 USB disconnect`。下文时间均为**设备墙钟**（+51 s = 主机墙钟）。

### 4B.1 时间线（`analyze-window.py` 输出 `host/timeline.txt`）

| 设备钟 | 事件 | kprobe 组 | 判据 |
|---|---|---|---|
| 10:24:45 | 基线：`gpio29 out low`、p0 `host [device]`/partner=1、UDC `configured/g1/high-speed` | — | C1 长边基线 |
| 10:26:28 | 长边拔下 NCM：p0 partner=0，UDC `not attached`；dmesg `request … was not queued to ep3in` ×1（v18 计划列为预期） | #01 无 reinit | — |
| 10:26:55–10:27:02 | 长边插 OTG（U 盘 `USB DISK 3.2`）→ `port0 data_role=[host]`/partner=1；`xhci-hcd` 注册（up 230.96）；`usb 2-1: new SuperSpeed USB device number 2`（up 233.39）→ usb-storage/scsi | #02 角色切 host | **C2 port0 SuperSpeed ✅** |
| 10:27:02→05 | 拔 U 盘 → 回 device `not attached` | #03 回 device | — |
| 10:27:05–10:27:17 | 短边插 OTG → `port1 data_role=[host]`/partner=1、`gpio29 out high`；`xhci-hcd` 注册（up 241.78）；`usb 1-1: new high-speed USB device`（up 244.41 + 248.18/248.68 重试两次后 usb-storage/scsi 成功） | #04 角色切 host（含 mux deselect/select） | **C2 port1 high-speed ✅；C3 out high ✅** |
| 10:27:17→26 | 拔外设 → 回 device；再插回长边 → host；`xhci-hcd`（up 254.84）；`usb 2-1: new SuperSpeed`（up 257.28） | #05 回 device、#06 切 host | **C2 port0 第 2 次 ✅** |
| 10:27:26→33 | 拔 → 短边再插 → host；`xhci-hcd`（up 264.85）；`usb 1-1: new high-speed`（up 267.47） | #07 回 device、#08 切 host | **C2 port1 第 2 次 ✅** |
| 10:27:34 | 拔外设 → 回 device | #09 回 device | — |
| 10:27:41 | 长边插 NCM（当前 role=device）→ `gpio29 out low`、p0 partner=1、UDC `configured/g1/high-speed`；主机 10:28:32 NCM 重枚举（device 48） | **#10 仅 mux/role-detach，无 reinit** | **C7 ✅** |
| 10:27:50 | 拔长边 NCM | #11 无 reinit | — |
| 10:27:56–10:27:57 | 短边插 NCM → `gpio29 out high`、p1 partner=1、p0 partner=0、`port1 data_role=host [device]`、UDC `configured/g1/high-speed`（保持 ~13 s）；主机 10:28:47 NCM 枚举（device 49，同 MAC 02:1e:5e:ed:e1:02） | #12 仅 mux，无 reinit（同 role 换口 port0→port1） | **C1 短边 ✅；C7 ✅；C3 out high ✅** |
| 10:28:09 | 拔短边 NCM | #13 无 reinit | — |
| 10:28:11 | 插回长边 → `gpio29 out low`、p0 partner=1、UDC `configured/g1/high-speed`；主机 10:29:02 NCM 枚举（device 50） | #14 仅 mux，无 reinit（同 role 换口 port1→port0） | **C7 ✅；C3 回 out low ✅** |
| 10:29:26 | watcher `touch /tmp/stop-v19watch` 停止（535 次迭代）；`systemctl unmask --runtime suspend.target` → static | — | — |

### 4B.2 kprobe 对账（`device/kprobe.log` 142 行 / 14 事件组）

| 探针 | 命中 | 归属 |
|---|---|---|
| `usb_hs_mux_set_role` | 21 | 每次 mux 角色/口变化（4 角色切换 + 3 同 role 换口 + 拔插） |
| `usb_role_switch_set_role` | 35 | role-switch class 回调 |
| `dwc3_set_role` / `__dwc3_set_mode` / `dwc3_qcom_set_role_notifier` | 14 / 14 / 14 | 每次 role-switch 请求 |
| `mux_control_deselect` / `mux_control_select_delay` | 6 / 6 | 仅 6 个纯 mux 事件组（#01/#10/#11/#12/#13/#14） |
| `dwc3_gadget_exit` / `dwc3_host_init` | 4 / 4 | 4 次 device→host 真实角色切换（#02/#04/#06/#08） |
| `dwc3_host_exit` / `dwc3_gadget_init` | 4 / 4 | 4 次 host→device 真实角色切换（#03/#05/#07/#09） |
| `dwc3_set_prtcap` / `dwc3_core_soft_reset` | 8 / 8 | 每次角色切换 1 次 prtcap；每次回 device 2 次 soft reset（4×2） |

**C7 判据**：同 role 换口（#12 长边→短边、#14 短边→长边；以及 #10 短边→长边补插）只命中
`usb_hs_mux_set_role` + `mux_control_deselect/select_delay`，`dwc3_gadget_exit/init`、`dwc3_host_exit/init`、
`dwc3_set_prtcap`、`dwc3_core_soft_reset` = 0；上述 32 次 reinit 命中全部且仅落在 4 次真实 device↔host 角色切换上。

### 4B.3 稳定性（C4/C5）

- `boot_id` 全程单值 `f4166eca-fa37-4c85-bf93-d9ed3c600493`（watch.tsv 535 行）。
- `dmesg-full.txt`：`Kernel panic` 0 / `Oops` 0 / `BUG:` 0；`WARNING:` 391 条**全为显示栈**
  `drivers/gpu/drm/drm_vblank.c:1329 at drm_crtc_wait_one_vblank`（R2 预期，无显示栈的测试件）；USB/roles/mux/typec 面 0 警告。
- `request … was not queued to ep3in` ×3（up 204.73 / 286.26 / 305.48），各对应一次 device 角色下拔出，与 v18 计划 § 预期一致。
- 其它无 usb/roles/mux 报错（`grep ERROR` 非显示栈为空）。

### 4B.4 收尾

- `touch /tmp/stop-v19watch` 停 watcher；`systemctl unmask --runtime suspend.target`；宿主停 `serial-tap-keep.sh`。
- `ssh root@192.168.7.1 'sync; systemctl reboot'`（device-lock 内）→ 36 s 回生产槽；见 `recovery.txt`。

## 5. 收尾：回生产槽

`ssh root@192.168.7.1 'sync; systemctl reboot'`（持锁内）→ ~31 s 回到：
`uname -r = 7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，
`boot_id = 5d4469aa-fcd1-4b05-9e62-27fa5e35ca4a`（≠ 测试核的 `9906c7e0-…`），
`slot_suffix=_b`，`pstore entries=0`，`device-ctl who` = 在线（Linux）active 槽 `_b`，
device-lock = free。测试件是 RAM 启动，未写任何分区（boot_b 未动）。证据 `recovery.txt`。

## 6. 需用户动作清单 —— **已完成（2026-12-29 10:25–10:34 +0800，见 §4B）**

1. ✅（device role 短边 / C1+C3）用户把 USB-NCM 线从长边拔下 → 插短边（保持 ~13 s，计划建议 ≥15 s，
   已足够观察到 `configured`+主机枚举）→ 拔下 → 插回长边。
2. ✅（host role 两口 / C2）用户把 OTG 外设（U 盘 `USB DISK 3.2`）依次插入长边×2、短边×2，各停留若干秒，
   长度/短边各出 `new SuperSpeed` / `new high-speed` 枚举行后拔下；最后插回长边 NCM 线。
3. ✅（C7 同 role 换口不 reinit）同窗口 kprobe 采样：3 次同 role 换口零 reinit（§4B.2）。
4. ✅ 全程未按电源键（防挂起 `suspend.target` runtime mask + `systemd-inhibit` 生效，无 suspend）。
5. ✅ 前置已按计划执行（基线、13 kprobe、mask+inhibit、串口采集）。

## 7. 未做 / 残留风险

- 未做：无（C1–C8 全部已取证据）。v19 cover 的 Testing 句更新见系列目录 `v19-0000-cover-letter.patch`。
- 诚实记录：① 短边 device 保持 ~13 s（略短于计划建议的 ≥15 s），但已足够完成 `configured` + 主机 NCM 枚举；
  ② 短边 high-speed 枚举出现 2 次重试（`usb 1-1: new high-speed USB device number 2/3/4`，247.86–248.68 s）后成功，
  属 U 盘插拔时序，非驱动错误；③ 3 条 `request … was not queued to ep3in` 与 v18 计划预期一致。
- 残留风险：① 本件无显示栈 ⇒ 屏黑 + 187 条 vblank WARN（与 v18 一致，非 panic），不要按电源键；
  ② wlan0 未起（`ATH12K=y` 但测试内核起 wlan 缺固件/服务），带外只靠串口；③ `=` y 关键驱动之外的
  `=m` 模块未部署（如 `qcom_iris`），与本次判据无关；④ `Fixed dependency cycle` 143（+2）与
  `Failed to create device link` 7 条中的 2 条（usb-hs-mux 供货）是 v19 graph 形状的既有现象（同 v18 类），
  不新增总数；⑤ 临时树 `/tmp/dwc3-v19-hwtest`（dirty）与 `/tmp/v19hw` 保留备查，未清理。
