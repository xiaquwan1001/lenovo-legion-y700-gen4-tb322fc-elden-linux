# dwc3 v18 host role 实测结果（2026-12-20）

> 性质：设备窗口实测（零写盘 `fastboot boot` RAM 镜像）；测试后已 reboot 回生产槽 vk189。
> 用户物理操作：把 OTG 外设分别插入长边、短边 connector；agent 负责起机、watcher、回读归档。

## 0. 结论（数字）

- **PASS：两个 connector 的 host role 均在硬件上枚举成功**（长边 SuperSpeed、短边 high-speed，均 xhci-hcd；无 panic/oops/BUG）。
- boot_id 全程不变：`4e02424c-0042-4a64-914f-e88b19fc3f9e`（UTS `7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`）。
- 证据归档：`out/dwc3-v18-20261216/device-watch-host/{host-watch.tsv,events.log}`。
- cover 占位 `@@HOST_ROLE_TEST@@` 已替换为实测结论；测试后设备已回生产槽 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（新 boot_id `90621bb8-2b9f-44b5-80f4-3e32fcecf0b3`）。

## 1. 起机与基线

- 镜像：`out/dwc3-v18-20261216/boot-elden-v18-wip-b.img`（sha256 `cb4dcaea5baf…`；`fastboot boot`，零写盘）。
- 起机链：`scripts/to-fastboot.sh --boot`（软重启进 fastboot 12 s；`wait_until` 函数缺失导致脚本在 `reboot-bootloader` 后报 rc=3，随后手工 `fastboot devices` → `fastboot -s HA2EXB0E boot <img>`，rc=0，12 s 完成）。
- 11:07:40 baseline：`gpio29 out low`，`d0=host [device]`，`p0=1 p1=0`，`udc=configured`，`mux=muxchip0`，roles = `a600000.usb-role-switch,usb-hs-mux-port0-role-switch,usb-hs-mux-port1-role-switch`。

## 2. 物理换口样本（`host-watch.tsv`）

| 时间（+0800） | gpio29 | typec data_role | partner | udc | usbdev / dmesg |
|---|---|---|---|---|---|
| 11:07:40 | out low | d0=host **[device]** | p0=1 p1=0 | configured | baseline（长边 device 线） |
| 11:10:13 | out low | — | p0=0 p1=0 | not attached | 拔线；`dwc3-qcom … request … ep3in was not queued`（既有基线） |
| 11:10:20 | out low | **d0=[host]** device | p0=1 p1=0 | （无） | xhci-hcd 注册 bus1/bus2；`usb 2-1: new SuperSpeed USB device number 2 using xhci-hcd`（长边 host） |
| 11:10:31 | out low | d0=[host] | p0=0 p1=0 | not attached | 拔下；xhci remove / bus deregistered |
| 11:10:33 | **out high** | d0=[host] **d1=[host]** | p0=0 p1=1 | （无） | 短边插入；xhci-hcd 注册 bus1/bus2 |
| 11:10:36 | out high | d0=[host] d1=[host] | p0=0 p1=1 | （无） | `usb 1-1: new high-speed USB device number 2 using xhci-hcd`（短边 host） |
| 11:10:44 | out high | d0=[host] d1=[host] | p0=0 p1=0 | not attached | 拔下；xhci remove / bus deregistered |
| 11:10:48 | out low | d0=host **[device]** | p0=1 p1=0 | configured | 插回原 USB-NCM 长边线，SSH 恢复（host test 结束） |

## 3. 判据核对（对照 reports/dwc3-v18-host-role-test-plan-20261218.md）

| 项 | 结果 |
|---|---|
| 两个 connector 各一次 `data_role` 含 `[host]` | ✅ 长边 `d0=[host]`（11:10:20）、短边 `d1=[host]`（11:10:33） |
| `dmesg` 出现 xhci 枚举 / `usb 1-1` 等设备行 | ✅ 长边 `usb 2-1: new SuperSpeed USB device`；短边 `usb 1-1: new high-speed USB device` |
| 无 `usb-hs-mux` 报错 / panic / oops / BUG | ✅ filter 无 panic/oops/BUG；仅有既有 device-link 告警与既有 `ep3in was not queued` |
| 换 connector 后 `boot_id` 不变 | ✅ 全程 `4e02424c-0042-4a64-914f-e88b19fc3f9e` |
| `gpio29` 随 connector 翻转 | ✅ 长边 out low → 短边 out high → 回长边 out low |
| 回退/收尾 | ✅ `sync; systemctl reboot` 回生产槽；`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` |

## 4. 已做的文书改动

- `patches/upstream/dwc3-v18-20261216/v18-0000-cover-letter.patch`：删 `@@HOST_ROLE_TEST@@`，改为
  「In host role, a device enumerated through xHCI on each connector (SuperSpeed on one, high-speed on the other).」
- 待办：`send-gate.sh check`（换 cover 后重算指纹）→ 排期（12-25 起；需与 M8 v9 / T140 协调）→ request/approve/send。
