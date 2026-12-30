# dwc3 v19 硬件验证计划（前半段，2026-12-29）

作者：worker lane（v19 hwtest 前半段）。范围：构建测试内核/DTB/boot.img、QEMU 对照、零写盘
`fastboot boot` 起机、基线读数与证据归档。**需要用户物理换线/插拔的交叉口测试不在本轮自动执行**
（做到可做部分并给下一轮留清单，见 §7）。

约束：禁刷写分区/写盘（仅 `fastboot boot` RAM 启动）；禁发信；v19 三枚补丁与已定稿文档零改动；
设备操作全程 `device/scripts/device-lock.sh` 持锁；`fastboot boot` 只走 `device/scripts/fb-boot.sh`；
不碰 adb 侧非本机设备（`10AF5J0FHQ0039G` 等）。

## 0. 一句话

v19 测试件（7.4.0-rc7 `usb-testing` 190437dbf + v19 0001..0003 + v19 形状板 DTS + 日常线 config）
已编译并打包；DTB 三口/role-switch/gpio-mux 已回读核对；QEMU 全链 4/4 PASS（判据只覆盖启动链，
USB/Type-C/mux 面判不了 → 需上机）。零写盘起机后可做基线、role 接口与 kprobe 观测；**两口换线样本
（device 短边 / host 两口 / 同 role 换口）需用户物理插拔**。

## 1. 测试件与指纹

构建树：`/tmp/dwc3-v19-hwtest`（`/tmp/dwc3-v19-usb-testing` 的 git worktree，HEAD
`190437dbf86ed6ae20b8d57d45f9c559c49abfe9` usb-testing；工作区 dirty、未 commit）
上的增量（相对 190437dbf）：

1. `v19-0001/0002/0003` 三枚 patch 顺序 `git apply`（rc=0）。
2. 板 DTS：`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` = replay-20261210 板 DTS
   （v4 形状，`kernel/dts/patches/replay-20261210/0001-…patch`）+ v19 片段改造
   （`dwc3-v19-20261229/dts-work/board-dts-v19-snippet.dts`；取自 `/tmp/dwc3-v19-dtscheck`，
   与 replay 原始板 DTS 的 diff = 76 行，仅 v19 节点/端口改造）。
3. `arch/arm64/boot/dts/qcom/sm8750.dtsi` = replay-20261210 的 dtsi 补丁（去重版，来自 dtscheck）。
4. `arch/arm64/boot/dts/qcom/Makefile` 加 `sm8750-lenovo-elden.dtb` 条目（replay 0001 的那一行）。
5. config = `kernel/build/patches/config-s2-rust-binder-20261212-snapshot`（在机 vk189 的
   7.4.0-rc6 配置）+ `make olddefconfig`，并覆盖：
   `CONFIG_LOCALVERSION="-dwc3v19-hwtest-20261229"`、`LOCALVERSION_AUTO=n`、
   `CONFIG_USB_HS_MUX=y`、`CONFIG_MUX_GPIO=y`、`CONFIG_TYPEC_MUX_FSA4480=y`、
   `CONFIG_USB_ROLE_SWITCH=y`、`CONFIG_MULTIPLEXER=y`、`CONFIG_USB_CONFIGFS=y`、
   `CONFIG_USB_GADGET=y`、`CONFIG_USB_DWC3=y`、`CONFIG_USB_DWC3_QCOM=y`、
   `CONFIG_USB_CONFIGFS_{NCM,ACM}=y`、`CONFIG_ATH12K=y`、`CONFIG_QRTR=y`、
   `CONFIG_KPROBES=y`、`CONFIG_KPROBE_EVENTS=y`、`CONFIG_DEBUG_FS=y`、`CONFIG_MODULES=y`。
   （`fsa4480` / `mux-gpio` / `usb-hs-mux` 全 `=y` ⇒ **不依赖模块树**；v18 incident 的
   `fsa4480=m` 根因已封死。`CONFIG_MODULES=y` 但本件未部署 `/lib/modules/<UTS>`。）
6. UTS：`7.4.0-rc7-dwc3v19-hwtest-20261229+`（dirty 树自带 `+`）。
   System.map 断言：`usb_hs_mux_probe`/`usb_hs_mux_set_role`/`usb_role_switch_at_endpoint`/
   `mux_gpio_probe`/`fsa4480_probe` 均在；`modules.builtin.modinfo` 命中 usb-hs-mux/mux-gpio/fsa4480。

| 件 | 路径 | sha256 |
|---|---|---|
| Image.gz | `/tmp/dwc3-v19-hwtest/arch/arm64/boot/Image.gz` | `164b82c12a78225dfc670cb300ba9e775ca1f70d53ff907969ffed4f6def2724` |
| DTB | `/tmp/dwc3-v19-hwtest/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb` | `ef23db0dce49a2ab4bcb93b52b27ff8e688be6c6ac225fd8d32355e394304924` |
| boot.img | `device/out/dwc3-v19-hwtest-20261229/boot-elden-v19-hwtest-20261229.img`（86 228 992 B） | `837aa1cc905d17e74a6f1f486e867ec23efbbb2ce6065d93cd7e56ed8ab6ab5d` |
| ramdisk | `device/out/ramdisk-vk181-working.cpio.gz`（同 vk189/g7a/v18） | `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e` |

boot.img 打包：`device/scripts/mkbootimg.py`（header v2，os 15.0.0 / 2025-08，base 0，
kernel_offset 0x8000，ramdisk_offset 0x1000000，second 0xf00000，tags 0x100，dtb 0x1f00000，
pagesize 4096）；cmdline：
`console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b`
（同 g7a/v18；`--unpack` 回读三件 sha 与上表逐个一致）。

## 2. DTB 回读（`fdtget`/`dtc`，原始输出见 `artifacts/dwc3-v19-hwtest-20261229/dtb-readback.txt`）

| 项 | 期望（v19 契约 SCHEMA-CONTRACT.md） | 实测 |
|---|---|---|
| `/usb-hs-mux` compatible / `usb-role-switch` | `"usb-hs-mux"` + 设备级 flag | ✅ `usb-hs-mux`、flag 在 |
| `/usb-hs-mux` `mux-controls` | 指向 gpio-mux phandle | ✅ `0x1ff` = `/mux-controller` |
| `/usb-hs-mux/ports` | port@0/1/2 各一 endpoint，endpoint 只 `remote-endpoint` | ✅ 三口齐全，endpoint props=`[remote-endpoint phandle]`（无 mux-state/usb-role-switch） |
| port `reg` | 0/1/2（=mux state） | ✅ 0/1/2 |
| port@0 ↔ connector@0（长边） | phandle 互指 | ✅ port@0 ep 0x1ed ↔ connector@0 port@0 ep 0x200 |
| port@1 ↔ connector@1（短边） | 同上 | ✅ port@1 ep 0x1f0 ↔ connector@1 port@0 ep 0x201 |
| port@2 ↔ `usb@a600000` HS ep | 同上 | ✅ port@2 ep 0xbe ↔ usb port@0 ep 0x202 |
| `/mux-controller` | `gpio-mux`、`#mux-control-cells=<0>`、`mux-gpios=<&tlmm 29 GPIO_ACTIVE_HIGH>` | ✅ `33 1d 0`（phandle 0x33=tlmm，29，0） |
| `usb@a600000` | `port-select-gpios` **不存在**；`usb-role-switch` 在；`dr_mode=otg`；port@0 HS + port@1 SS | ✅ `port-select-gpios` FDT_ERR_NOTFOUND；flag 1；otg；port@0/port@1（SS 来自 sm8750.dtsi） |

## 3. QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`）

命令：`BOOT_WAIT=120 bash device/scripts/qemu-full-chain-smoke.sh --keep /tmp/v19-Image device/out/initramfs-slim.cpio.gz`
（`/tmp/v19-Image` = 本件 Image.gz 解压，sha `b6dad7d4eb95211b9f041cd5482ea3d8c3b95dbb786e59c014e60e4e14301940`）。

结果：**FULL-CHAIN PASS 4/4**（12 s）：J1 `Linux version 7.4.0-rc7-dwc3v19-hwtest-20261229+`；
J2 `efi: EFI v2`；J3 `Run /init as init process`；J4 `Console: switching to colour frame buffer device`。

QEMU 判不了（→ **需上机**）：`-M virt` 无 qcom TLMM/GPIO29、无 dwc3-qcom/`a600000.usb`、无
pmic_glink/UCSI、无 typec port、无 fsa4480、无 gpio-mux/usb-hs-mux 节点（板 DTB 未进 QEMU 启动链）、
无 host/device role 切换、无 UDC。⇒ §4 的判据 1–6 全部只能在设备上判定。

## 4. 判据表（设备窗口）

| # | 判据 | 期望（通过值） | 谁做 |
|---|---|---|---|
| C1 | device role 两口（长边 / 短边） | 两口各一次：`/sys/class/udc/a600000.usb/state`=`configured`，`current_speed=high-speed`，对应 `port{0,1}-partner` 在位，`typec/portX/data_role` 含 `[device]` | 长边=基线（机器）；短边=**用户换线** |
| C2 | host role 两口 | 两口各一次：`typec/portX/data_role` 含 `[host]`；`dmesg` 有 `xhci-hcd` 注册 + `usb N-1: new (SuperSpeed|high-speed) USB device` | **用户插 OTG 外设** |
| C3 | GPIO29 随口翻转 | 长边 `out low`、短边 `out high`（debugfs `/sys/kernel/debug/gpio`） | 长边=基线；短边=**用户换线** |
| C4 | `boot_id` 不变 | 全程同一 `boot_id`（换口不触发重启）；`uname -r` 不变 | 机器+用户动作期 |
| C5 | 无 panic/oops/BUG | `dmesg`：`panic`/`Oops`/`BUG:`/`Call trace` = 0 新增；`usb-hs-mux`/`dwc3` 无 error 级报错；`/sys/fs/pstore` 空 | 机器 |
| C6 | v19 路径生效（新增） | `/sys/class/mux/muxchip0` 在；`dmesg` `2-way mux-controller registered`；`/sys/class/usb_role/` 含 `a600000.usb-role-switch` + `usb-hs-mux-port0-role-switch` + `usb-hs-mux-port1-role-switch`（`waiting_for_supplier=0`）；`usb-role-switch` 的 `role` 属性仍**无**（`allow_userspace_control` 未开=预期） | 机器 |
| C7 | 同 role 换口不 reinit | kprobe：换口只命中 mux deselect/select + `usb_role_switch_set_role`；`dwc3_gadget_exit/init`、`dwc3_host_exit/init`、`dwc3_set_prtcap`、`dwc3_core_soft_reset` 命中 0 | **用户换线** + 机器 kprobe |
| C8 | 恢复生产槽 | `systemctl reboot` 后 `device-ctl who` = 在线 Linux、`uname -r` = `7.4.0-rc6-debug-vk189-…`、`Active slot: _b`、`boot_id` 变化、`/sys/fs/pstore` 空 | 机器 |

本轮（前半段）**只做 C3/C4/C5/C6 的基线、C1 长边基线、role 接口可触发面、kprobe 挂载；C1 短边、
C2、C7 的交叉口需用户动作（§7）**。

## 5. 窗口步骤（本轮实际执行）

1. `device-ctl who` → 在线 Linux、`active=_b`（fastboot boot 安全）→ 否则停。
2. `device-lock.sh` 持锁；`to-fastboot`（软路径）→ `SER=HA2EXB0E device/scripts/fb-boot.sh <boot.img>`（零写盘）。
3. 带外通道优先：**串口** `/dev/ttyACM0`（ttyGS0 agetty + `console=ttyGS0`，主机侧始终在）、
   `tailscale 100.82.153.49` / `wlan 114.214.190.74`（ATH12K=y ⇒ 盘根起来后 wlan 应可用）；
   usb0 `192.168.7.1` 只在长边device role时可用，不作为唯一观测面。
4. 采基线（§4 的 C1 长边/C3/C4/C5/C6 + `/sys/class/mux`、`/sys/class/usb_role/*`、
   `typec/port{0,1}/data_role`、debugfs gpio29、UDC state、dmesg 过滤、kprobe 可用性），
   写 `/var/tmp/v19-hwtest/`（disk，非 tmpfs）。
5. 换线前必须：`systemd-inhibit --what=handle-power-key:sleep:idle --mode=block` + runtime mask
   `suspend.target`（v18 incident：短按电源键触发 suspend 导致全盲；本件无显示栈，屏幕黑是预期，
   **不要按电源键**）。
6. 收尾：`sync; systemctl reboot`（回生产槽）→ 验证 C8。

## 6. 风险与回退

| # | 风险 | 缓解 / 停下判据 |
|---|---|---|
| R1 | 换口期间 usb0（ssh 载体）断 | 串口 `/dev/ttyACM0` 常开（带外）+ wlan/tailscale；设备侧 logger 写 `/var/tmp/v19-hwtest/`（disk） |
| R2 | 本件无显示栈（usb-testing 基座缺显示时钟/面板补丁）⇒ 屏黑 + vblank WARN | 预期现象，**不是 panic**；不要按电源键；`WARNING:` 计数分「显示栈 vs 其它」两组，只要求非显示组不增 |
| R3 | Waydroid 容器管 gadget `g1`（usb0 载体） | 不停容器；把 `g1/UDC` 时间序一并采 |
| R4 | 模块树缺失（UTS 不匹配） | 关键驱动全 `=y`（fsa4480/mux-gpio/usb-hs-mux/dwc3/configfs/ath12k）；缺的只是非关键 `=m`（如 qcom_iris） |
| R5 | DTS 形状写错致 dwc3 probe 失败（无 udc） | 已验证 DTB 形状（§2）；即使 probe 失败仍有串口 + `fastboot reboot` 零写盘回退 |
| R6 | 误写 `typec/portX/data_role` 模拟换口 | **禁止**（会导致 usb0 断需人工断电） |
| R7 | `fastboot boot` 在 active=a 卡 logo | 起机前 `device-ctl who` 复核 `active=_b`；fb-boot.sh 自带槽闸 |
| R8 | 起机失败但能回 fastboot | `fastboot reboot` 零写盘回生产槽；记录失败现象与 boot.img sha 后返回 |

回退：`fastboot reboot`（或 `systemctl reboot`）→ 生产槽（boot_b 未写，零残留）。

## 7. 需用户动作清单（下一轮接续）

1. **（device role 短边）** 把 USB-NCM 线从长边拔下 → 插到短边（保持 15 s，期间供观测）→ 拔下 → 插回长边。
2. **（host role 两口）** 把 OTG 外设（U 盘/键盘）依次插入长边、短边（各停留 10 s 直到 dmesg 有枚举行）后拔下，最后插回长边 NCM 线。
3. **（可选，同 role 双口）** 两口同时接主机/外设，观察长边优先仲裁。
4. 全程**不要按电源键**（本件无显示栈，屏幕黑是预期）。

## 8. 本轮边界

做：构建/DTB 回读/QEMU 对照/持锁零写盘起机/基线读数/证据归档/回生产槽。
未做：物理换线样本（C1 短边、C2、C7）、host role 枚举、v19 cover 的 Testing 句更新（另 lane）。
