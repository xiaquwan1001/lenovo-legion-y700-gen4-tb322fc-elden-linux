# dwc3 双连接器（G7）硬件验收可行性与计划（v18 备料，2026-12-16）

作者：physical-exec L1（只读调查；**零设备写、零 fastboot、零 reboot、零 sudo**）。
唯一产物 = 本文件。所有设备访问 = `ssh root@192.168.7.1` 只读命令，外部命令一律 `timeout -k`。

## 0. 一句话结论

**硬件验收可行，且分两档**：① **Tier-1 现在就能做、零刷机**——当前在机内核（vk189 线，driver 侧走 `port-select-gpios` 原始 GPIO）**已经注册了两个维护口 role switch 且 `waiting_for_supplier=0`**，线插在**长边（connector A）**、`GPIO29` 实测 **out low**、UDC `configured`、`port0-partner` 在位 ⇒ 只要人**把线换到短边**并全程记 `gpio29`/`typec`/`udc`，就能补上 "port switching never tested" 的**硬件/驱动面**空缺；② **Tier-2 需要一次 `fastboot boot` 窗口**（零写盘）——在机内核 `CONFIG_USB_DWC3=y` + 在用板 DTS 仍是 **v4 私有属性 `port-select-gpios`**（`/sys/class/mux` 空、无 `mux-controls`），**不能**在现内核上验证 v17/v18 那套 **mux-controller（gpio-mux + endpoint@0/@1）** 路径 ⇒ 必须一次 RAM 起机窗口，件 = 7.4 树 + v17-0002/0003 + **板 DTS 改 v17 形状** + `CONFIG_MUX_GPIO=y`。

| 判据 | 现态（2026-12-16 11:5x 实测） | 说明 |
|---|---|---|
| 两个 role switch | ✅ `a600000.usb-port0-role-switch` / `-port1-role-switch`，`waiting_for_supplier=0/0` | 驱动是「两连接器」版本（主线只注册一个） |
| `role` 属性 | ❌ 无（`allow_userspace_control=false`） | **设计行为**（`drivers/usb/roles/class.c:252`），不是失败；⇒ 用户态不能写 role 切口 |
| `/sys/class/mux` | 空（`/sys/kernel/debug/mux` 不存在） | 在用 DT 无 `mux-controls`、驱动未用 mux 框架 |
| mux select line | `gpiochip8`(f100000.pinctrl) **`gpio29 : out low`** | = DT `port-select-gpios = <&tlmm 29 GPIO_ACTIVE_HIGH>` |
| Type-C | `port0` data_role=`host [device]` power_role=`source [sink]` orientation=normal **partner 在位**；`port1` data_role=`[host] device` power_role=`source [sink]`，**无 partner** | 线插在 **port0 = connector@0 = 长边** |
| UDC | `a600000.usb` state=`configured` function=`g1` speed=`high-speed` | gadget 由 **Waydroid/Android 容器** 的 init 管（`g1`: `ncm.usb0`+`acm.GS0/GS1`） |
| 出带外通道 | ✅ `wlan0 114.214.190.74`、`tailscale0 100.82.153.49` 从主机 ssh 可达 | **换口测试的安全网**（usb0 断仍能观测） |
| device lock | **free**（`flock -n` 成功） | 无别人持锁 |

---

## 1. 设备现态证据（只读，命令 + 输出要点）

会话上下文：`bash scripts/device-ctl who` ⇒ `在线（Linux） 内核=7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 host=elden`。
（`adb` 侧的 `10AF5J0FHQ0039G` 不是本机平板，本轮未碰。）

### 1.1 身份 / 根 / 通道

```
$ ssh root@192.168.7.1 'uname -a; cat /etc/os-release|head -2; cat /proc/uptime; cat /proc/sys/kernel/random/boot_id'
Linux elden 7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 #6 SMP PREEMPT Mon Dec 14 14:01:58 CST 2026 aarch64
PRETTY_NAME="Debian GNU/Linux forky/sid"   uptime 43271.14 s   boot_id a5a6e974-6e39-4209-90b8-76e2b1ea8955
$ ... 'tr -d "\0" < /proc/device-tree/model; cat /proc/cmdline'
Lenovo Legion Y700 Gen4   … elden_root=LABEL=linux androidboot.slot_suffix=_b …
$ ... 'ip -4 -o addr'
usb0 192.168.7.1/24 · tailscale0 100.82.153.49/32 · wlan0 114.214.190.74/20 · lxcbr0 10.0.3.1/24 · dlh1001 10.177.0.1/30
```
主机侧出带外可达性（只读 `echo`）：
```
$ timeout -k 5 12 ssh -o ConnectTimeout=5 -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@100.82.153.49 'echo OK $(uname -r)'   → OK 7.4.0-rc6-…-gecf6cff7cb06
$ 同上 root@114.214.190.74                                                                                                                              → OK 同上
```
（不带 `StrictHostKeyChecking=no` 时报 `Host key verification failed` ⇒ 真做窗口时务必带这两个选项。）

### 1.2 USB role / Type-C / UDC / mux

```
$ ssh … 'ls -l /sys/class/usb_role/'
a600000.usb-port0-role-switch -> …/soc@0/a600000.usb/usb_role/a600000.usb-port0-role-switch
a600000.usb-port1-role-switch -> …
$ … 'ls -la /sys/class/usb_role/a600000.usb-port0-role-switch/'
… device  power  subsystem  uevent  waiting_for_supplier      ← **没有 role 文件**
$ … 'cat /sys/class/usb_role/*/waiting_for_supplier'  → 0 / 0
$ … 'cat /sys/class/udc/a600000.usb/{state,function,current_speed,maximum_speed}'
state=configured  function=g1  current_speed=high-speed  maximum_speed=super-speed-plus
$ … 'ls /sys/class/mux/; ls /sys/kernel/debug/mux'
（空）        /sys/kernel/debug/mux: 没有那个文件或目录
$ … 'ls /sys/class/typec/'
port0  port0-partner  port1
$ … 'cat port0/{data_role,power_role,orientation,usb_power_delivery_revision}'
data_role=host [device]  power_role=source [sink]  orientation=normal  pd=3.0
$ … 'cat port1/{data_role,power_role}'
data_role=[host] device  power_role=source [sink]
$ … 'ls -d /sys/class/typec/port*/supplier* ; cat port*/waiting_for_supplier'
port0: supplier:i2c:5-0043 · supplier:platform:88e8000.phy · supplier:platform:a600000.usb ; waiting=0
port1: supplier:i2c:5-0042 · supplier:platform:a600000.usb                          ; waiting=0
```
`/sys/kernel/debug/gpio`（debugfs 已挂，rw）：
```
gpiochip8: 216 GPIOs, parent: platform/f100000.pinctrl      ← TLMM
 gpio29  : out low  func0 2mA pull down                      ← **select line，实测 low**
```
config（`zcat /proc/config.gz`）：
```
CONFIG_USB_DWC3=y  CONFIG_MULTIPLEXER=y  CONFIG_MUX_MMIO=y  CONFIG_MUX_GPIO=m
CONFIG_MODULES=y   CONFIG_MODULE_UNLOAD=y   CONFIG_DEBUG_FS=y   CONFIG_USB_GADGET=y  CONFIG_USB_CONFIGFS=y
```
`/lib/modules/7.4.0-rc6-…-gecf6cff7cb06/kernel/drivers/mux/mux-gpio.ko` **在位**（=m）。

### 1.3 gadget / 容器（★必须写进风险）

```
$ … 'ls /sys/kernel/config/usb_gadget/ /sys/kernel/config/usb_gadget/g1/{functions,configs}; cat g1/UDC g1/max_speed'
g1 ; functions: acm.GS0 acm.GS1 ncm.usb0 ; configs: c.1 ; UDC=a600000.usb ; max_speed=super-speed-plus
$ … 'ps -eo pid,args | grep -E "waydroid|droidloom"'
  784 python3 /usr/bin/waydroid container start   + droidloom-* 若干
```
dmesg 里有 `init: Added '/system/etc/init/hw/init.usb.rc' …` 与 `healthd: Discovered new charger device ucsi-source-psy-pmic_glink.ucsi.02/.01`
（= **Android/Waydroid 容器的 init 在写 kmsg**）。⇒ 当前 `usb0`（ssh 载体）是 **Android 的 gadget `g1`**（`ncm.usb0`），
不是 Debian systemd 管的；换口/角色切换实验里它是一个**可能重写 `g1/UDC` 的额外参与者**。

### 1.4 dmesg 现态基线（判据要用的数）

```
$ … 'dmesg | grep -c "Failed to create device link"'  → 7      （qcom_pmic_glink→5-0042/5-0043/88e8000.phy/a600000.usb×2 + 重放 2）
$ … 'dmesg | grep -c "Fixed dependency cycle"'        → 141    （允许项）
$ … 'dmesg | grep -c "WARNING:"'                      → 1      （initramfs payload-modules-load，不是内核 WARN）
$ … 'dmesg | grep -iE "ucsi|PPM"'                     → ucsi_glink.pmic_glink_ucsi pmic_glink.ucsi.0: PPM init succeeded after 4 attempts
$ … 'dmesg | grep dwc3'                               → request … was not queued to ep3in ×2 · remote wakeup not configured ×2
```
（对照：`reports/dwc3-v17-20261130/v17-0000-cover-letter.patch` 记的 11-25 日常核基线 = devlink 8 / cycle 141；本次 devlink **7**，与 cover「本系列不新增」的口径一致。）

### 1.5 设备侧 DT 现态（`/proc/device-tree`）

| 路径 | 关键属性（实测读值） |
|---|---|
| `/soc@0/usb@a600000` | `compatible = qcom,sm8750-dwc3, qcom,snps-dwc3`；`dr_mode = otg`；`usb-role-switch`（bool）；`usb-psy-name = qcom-battmgr-usb`；`maximum-speed = super-speed-plus-gen2x1`；**`port-select-gpios` = `00 00 00 33 · 00 00 00 1d · 00 00 00 00` ⇒ `<&tlmm 29 GPIO_ACTIVE_HIGH>`**；`pinctrl-names = default`；**无 `mux-controls`** |
| `/soc@0/usb@a600000/ports` | `port@0/endpoint`：`usb-role-switch` + **`mux-state`** + `remote-endpoint`；`port@1/endpoint`：无 mux-state（= SS）；`port@2/endpoint`：`usb-role-switch` + **`mux-state`** + `remote-endpoint` |
| `/pmic-glink` | `orientation-gpios`、`qcom,battery-current-inverted`、`connector@0`（`data-role=dual`、`power-role=dual`、ports 3 个）、`connector@1`（`data-role=dual`、`power-role=dual`、ports 2 个） |
| `/soc@0/geniqup@ac0000/i2c@a94000` | `typec-mux@42` = `fcs,fsa4480`（`mode-switch`+`orientation-switch`，reg 0x42）、`typec-mux@43` = `fcs,fsa4480`（0x43）、`redriver@4f` = `nxp,ptn3222` |

**映射（本轮实测 + dmesg 交叉）**：
```
长边 connector@0 ── hs ──> dwc3 port@0/endpoint (mux-state 0) ←→ typec port0 ←→ supplier i2c 5-0043 (fsa4480@0x43)
短边 connector@1 ── hs ──> dwc3 port@2/endpoint (mux-state 1) ←→ typec port1 ←→ supplier i2c 5-0042 (fsa4480@0x42)
select line: TLMM GPIO29 (gpiochip8 line 29) — 现态 out low = 「connector@0 被选」
```
⇒ **本轮新增的硬件事实**：`线在 port0（长边） + GPIO29 out low` 同时成立，把 cover 里
「which receptacle corresponds to mux state 0/1 is **not proven**」的**一半**钉住了（state 0 = 长边 / connector@0 / port0）；
**另一半（换到短边后 GPIO29 是否翻 high / 数据面是否跟随）仍缺样本 = 本计划的 Tier-1 目标**。
（口径注：「port0 = 长边」的独立证据 = `archive/20261219-reports-old/usb-dual-port-test-protocol-20261029.md` 首段「SSH 经 USB-NCM 走长边」+ 上游 DT 注释 `connector@0 /* Long edge */`；强度=中，建议 Tier-1 用「换口后 partner 从 port0 移到 port1」再复验一次。）

---

## 2. 板 DTS 源在哪 + 节点结构与「改成独立 mux node」的改造

### 2.1 三份不同的「板 DTS」，别混

| 角色 | 路径 | USB/mux 现状 |
|---|---|---|
| **① 在上游线上飞**（板文件系列本体） | `~/elden-cache/trees/active/elden-dts-v13-20261209/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（`git log -1` = `ca0eb21c27772 arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo Legion Y700 Gen4`） | **`grep -i usb` 零命中** ⇒ 这份上游板文件**完全没有** USB connector/mux 节点（v13 只加 iris/gmu，见 `patches/local/elden-dts-v13-20261209/README.md`） |
| **② 现役日常线（在机 vk189 的 DTB 来源）** | `patches/replay-20261210/0001-arch-arm64-board-dts-and-configs.patch`（`port-select-gpios` 在 patch 第 3174 行）＋ `patches/replay-20261210/0011-usb-dwc3-roles-and-typec.patch`（驱动 + 本地 binding，`port-select-gpios` 私有属性、`gpiod_direction_output(mux->select, mux_port)`） | 两连接器 + **私有 GPIO 属性**（v4 形状：`port@0`/`port@2` 各一个 `endpoint`，各带 `usb-role-switch`+`mux-state`） |
| **③ v17 形状的板 DTS 样张（2026-11-21 备料）** | `out/g7-routeA-20261121/board-dts-g7a.dts`（`usb_hs_mux: mux-controller` 在 1298 行、`mux-controls = <&usb_hs_mux>` 在 2979 行）；decompiled 版 `out/g7-routeA-20261121/sm8750-lenovo-elden.dts`（`mux-controls = <0xbd>`，L2574） | **已是 `gpio-mux` 独立 mux node**，但仍用旧 v7 形状（`port@0`+`port@2` 两个 port），不是 v17 binding 的 `port@0/endpoint@0+endpoint@1` |

`build/elden-tree/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 在（本轮）`grep port-select-gpios` 零命中，且 `out/g7*` 之外没有别的板文件副本 ⇒ **别把 `build/elden-tree` 当板 DTS 真源**；改造的基线应取 ①/②。

### 2.2 v17 binding 要求的形状（`patches/upstream/dwc3-v17-20261130/v17-0001-…patch`，实测读）

- `mux-controls`：`$ref: phandle-array`，`maxItems: 1`（消费者指向 mux controller）。
- 带 `mux-controls` ⇒ **强制** `required: [ports, usb-role-switch]`、`dr_mode: const otg`；
  `ports.port@0`（HS）**必须**同时有 `endpoint@0` 与 `endpoint@1`（`endpoint` 单数被 `false` 禁掉，
  `endpoint@2+` 也禁），两个 endpoint 各自 `required: [usb-role-switch, mux-state]`，
  **且 `mux-state` 必须一 0 一 1**（`oneOf`）；`port@1` = SS（普通 `endpoint`）。
- 不带 `mux-controls` ⇒ 回落到通用 graph 形状，`usb-role-switch`/`mux-state` 在 `port@0` 端点上是**被拒**的。

驱动侧（`v17-0003`，实测读）：`dwc3_role_mux_init()` 见 `mux-controls` 就 `devm_mux_control_get()` +
`mux_control_states() >= 2` + 遍历 `fwnode_graph_for_each_endpoint()` 按 `mux-state` 挂两个 role switch
（名字 `a600000.usb-port0/port1-role-switch`），迁移用 `mux_control_select/deselect`（只在 mode worker 里调，可睡）；
**没写 `allow_userspace_control`** ⇒ 依旧没有 `role` sysfs 属性。
**错误语义（重要风险）**：`mux-controls` 在但端点不合法 ⇒ 返回 `-EINVAL` ⇒ `dwc3_setup_role_switch()` 返回错误 ⇒
**dwc3 probe 失败 ⇒ 连 udc 都没有 ⇒ 起机即没有 usb0**（见 §6 风险 R3）。

### 2.3 改造清单（把现役 DTS 变 v17 形状；下一步实现用）

`&usb`（HS 口）目标形状（相对 `patches/replay-20261210/0001` 的删改）：

```dts
/* 新增：独立 mux controller（放 soc 层，与 pmic_glink 同级） */
usb_hs_mux: mux-controller {
        compatible = "gpio-mux";
        #mux-control-cells = <0>;
        mux-gpios = <&tlmm 29 GPIO_ACTIVE_HIGH>;
        pinctrl-names = "default";
        pinctrl-0 = <&eusb_mux>;
        /* 刻意不写 idle-state（MUX_IDLE_AS_IS），否则 deselect→select 之间会打一个错电平 */
};

&usb {
        dr_mode = "otg";
        usb-psy-name = "qcom-battmgr-usb";
        usb-role-switch;
-       port-select-gpios = <&tlmm 29 GPIO_ACTIVE_HIGH>;
+       mux-controls = <&usb_hs_mux>;
        pinctrl-0 = <&eusb_mux>;
        pinctrl-names = "default";
        maximum-speed = "super-speed-plus-gen2x1";
        status = "okay";

        ports {
                #address-cells = <1>;
                #size-cells = <0>;
                port@0 {                      /* HS：两个 endpoint，不是两个 port */
                        reg = <0>;
                        endpoint@0 {
                                reg = <0>;
                                remote-endpoint = <&pmic_glink_hs_in>;      /* connector@0 长边 */
                                usb-role-switch;
                                mux-state = <0>;
                        };
                        endpoint@1 {
                                reg = <1>;
                                remote-endpoint = <&pmic_glink_hs_c2_in>;   /* connector@1 短边 */
                                usb-role-switch;
                                mux-state = <1>;
                        };
                };
                port@1 { reg = <1>; endpoint { remote-endpoint = <&usb_dp_qmpphy_out>; }; };  /* SS 保持 */
        };
};
```
改造要点（逐条）：
1. **删 `port-select-gpios`**（私有属性，v17 binding 里不存在）。
2. **加 `mux-controller`（gpio-mux）**，`mux-gpios = <&tlmm 29 GPIO_ACTIVE_HIGH>`（GPIO 号本轮已实测 = 29、电平语义 = low→state0）、
   `#mux-control-cells = <0>`；`eusb_mux` pinctrl 挂到 mux 节点（usb 节点上的 pinctrl 可保留，幂等）。
3. **`port@2` 合并进 `port@0`**：改成 `endpoint@0` / `endpoint@1` + `reg`（v17 `required: [reg]`），
   保留 `usb-role-switch` + `mux-state` 0/1，`remote-endpoint` 不变（`pmic_glink_hs_in` / `pmic_glink_hs_c2_in`）。
4. **`port@1`（SS）不动**。
5. 芯片侧 `i2c@a94000` 的 `typec-mux@42/43`（fsa4480，orientation/mode switch）+ `redriver@4f` 不动 —— 它们**不是** port select。
6. 已知不可解（写进 cover 的 known gap，别在本轮尝试）：`gpio-mux` probe 用 `GPIOD_OUT_LOW`，固件留的电平不被保留；
   改 `GPIOD_ASIS` 要动 `drivers/mux/gpio.c`（~70 个用户），不进本系列。
7. 参考现成样张：`out/g7-routeA-20261121/board-dts-g7a.dts` L1298-1306（mux 节点）/ L2970-3006（&usb），
   只差「`port@0`+`port@2` → `port@0/endpoint@0+endpoint@1`」这一步。

---

## 3. 最小硬件验收（a–e）——步骤与判据

工具（现成，别造新的）：
- `scripts/g7-mux-probe.sh`（读 GPIO29 + typec data_role/orientation 一行 TSV；`--watch 90 --log f.tsv` 采样，变化才打印）
- `probes/g7-dwc3.sh`（设备侧只读全套快照：devlink/role/udc/typec/mux/dmesg 计数）
- `scripts/trial.sh record --label <L> --image <IMG> --reset cold --verdict <V> --note …`（**无 record 不得写 verdict**）
- 落证目录约定：`reports/artifacts/dwc3-v18-hwtest-20261216/`（设备侧掉线也不丢：写 **`/var/tmp/g7flip/`**，disk 不是 tmpfs）

### 3.1 Tier-1：**零刷机**（在机内核 vk189 + 现役 DTS）——只需人来插拔

预置：先起飞 `scripts/g7-mux-probe.sh --watch 180 --log reports/artifacts/…/mux-watch.tsv`（在**带外**会话里跑，
因为 usb0 上的 ssh 可能断：`TAB=root@100.82.153.49 scripts/g7-mux-probe.sh …`），并先把基线快照存盘。

| # | 步骤（谁做） | 命令 / 动作 | 通过判据（数字） |
|---|---|---|---|
| **B0** | 基线（agent） | `ssh … 'sh probes/g7-dwc3.sh'` → `baseline.txt` | `ROLE_SWITCHES`=两条、`waiting_for_supplier=0/0`、`UDC=a600000.usb`、`MUXCLASS=` 空、**gpio29=out low**、devlink=7、cycle=141、WARNING=1 |
| **(a)** connector A 插线枚举（现状即满足，复述取证） | 无动作（线在长边） | B0 的 `typec` 段 + `cat /sys/class/typec/port0-partner/uevent` | `port0-partner` 存在、`port1` 无 partner；`udc.state=configured`、`current_speed=high-speed`；宿主 `lsusb` 见 `1d6b:0104`（NCM gadget） |
| **(d1)** GPIO29 观测（A 位） | 无 | `grep ' gpio29 ' /sys/kernel/debug/gpio` | `out low`（= mux-state 0） |
| **(b1)** **拔出** A（**用户**） | 拔掉长边 Type-C | watch 打印变化 | `port0-partner` 消失；`udc.state` 离开 `configured`（`not attached`/`powered`）；`gpio29` 允许保持 low（active_port 未变）；≤10 s 内 1 条 `request … was not queued to ep3in` 类 dwc3 事件 |
| **(b2)** **改插** connector B（短边）（**用户**） | 插短边 Type-C | 同上 | **`gpio29` 由 `out low` → `out high`**（本项是核心新证据）；`port1-partner` 出现；`udc.state=configured`（`high-speed`）；`Fixed dependency cycle`/devlink 计数不新增 |
| **(c)** A/B 同插（异角色，**用户**） | 长边接 PC（保持数据）+ 短边接 PD 充电器 | 同 watch | 判据（长边优先仲裁）：**gpio29 回到 `out low`**、`port0-partner` 在、`port1-partner` 也可能在但 `udc` 数据口仍是 port0；充电面读 `ucsi-source-psy-pmic_glink.ucsi.02` ONLINE / `qcom-battmgr-usb` 电压（参考 `archive/20261219-reports-old/usb-dual-port-test-protocol-20261029.md` 的 A/B/C/D 四格） |
| **(c2)** A/B 同插（同角色，可选） | 两口都接主机（需用户第二台主机或一个 U 盘/键盘于短边） | 同 watch | 期望：**只有长边拿到数据面**（`gpio29` low），短边若做 host 尝试则**不成功**（`dmesg` 无该口枚举）；这条是「两个口同角色 » 一人胜出」的负向判据 |
| **(e)** dmesg / role / UDC / typec 读数 | 每步后 | `probes/g7-dwc3.sh` + `dmesg | tail -40` | 两个 role switch 名不变、`waiting_for_supplier=0/0`；`/sys/class/mux` 仍空（本内核预期）；`WARNING:` 计数不增（=1）；无 `BUG:`/`Oops`/`call trace` |

**Tier-1 的已知不可判项（如实写）**：`/sys/class/mux/muxchip0` 的 `mux_state` 读数在这条线上**根本不存在**
（class 无属性、`/sys/kernel/debug/mux` 不存在）⇒ mux 状态只能用 **GPIO29 电平**做物理代理；
`role` sysfs 不开放 ⇒ 「用户态主动切角色」这条路本系列**不做**（也是不该做的）。

### 3.2 Tier-2：**一次 `fastboot boot` 窗口**（零写盘）——验证 v17/v18 的 mux-controller 路径

前置件（主机侧先做，**本轮未做、也未构建**）：7.4 树（建议 `v7.4-rc5` 或与日常线同代）+ `patches/upstream/dwc3-v17-20261130/v17-000{1,2,3}` +
§2.3 改造后的板 DTS + `CONFIG_MUX_GPIO=y`（原 `=m`；样张见 `archive/20261219-reports-old/dwc3-g7-prep-20261121.md` §1.4 的 fragment 与 `check-abi-config.sh` 门）；
打包参照 `out/g7-routeA-dtfix-20261123/` 的可复现配方（`archive/20261219-reports-old/g7-routeA-dtfix-20261123.md` §6 六条：DTS→DTB→镜像三级 sha），
以及 **模块树必须与 UTS 配对**（`PITFALLS #40/#41`、`T69 ①` 的 vermagic 事故）。

起机（**需用户在场**：进 fastboot 是物理动作）：
```
# 缩略：软路径（PITFALLS #712，唯一实现 scripts/lib-soft-bootloader.sh）
ssh root@192.168.7.1 'sync; systemctl reboot --reboot-argument=bootloader'   # 或 scripts/to-fastboot.sh
fastboot devices                       # 逐条跑，预期 HA2EXB0E
fastboot boot out/<v18 件>.img         # 零写盘（PITFALLS #3：fastboot 逐条，不批量）
```
窗口内判据（对 Tier-1 全部重跑，另加三条 v17 专属）：
| # | 判据 | 期望 |
|---|---|---|
| V1 | dmesg | `gpio-mux mux-controller: 2-way mux-controller registered`；`/sys/bus/platform/drivers/gpio-mux` 有绑定；**`/sys/class/mux/muxchip0` 存在** |
| V2 | role switch | 仍是 `a600000.usb-port0-role-switch` / `-port1-role-switch`，`waiting_for_supplier=0/0`（**仍无 `role` 文件 = 预期**） |
| V3 | 起机不退化 | `Failed to create device link` **≤ 7**（不新增）；`Fixed dependency cycle` ≈141；`WARNING:` ≤ 基线（**注意 11-21 那两枚 g7 件显示栈 WARN 42/58 条**，本件若不携带显示栈则按无显示栈口径记）；`udc=a600000.usb`、`usb0` UP |
| V4 | 换口 | 同 (b2)：`gpio29` 翻转 + `port1-partner` + `udc configured`；**且**这一次驱动走的是 `mux_control_select()`（不是裸 `gpiod_direction_output`）⇒ 才是 v17 代码的硬件样本 |
| V5 | 收尾 | `fastboot reboot` 或 `systemctl reboot` 回生产槽；复核 `uname -r` = 在机串、`/` = `sda17`、`--failed`=0；`scripts/trial.sh record --reset cold` 落 record |

**Tier-2 的窗口纪律**：全程 `scripts/device-lock.sh -w 900 bash -c '…'`（或 `scripts/device-job.sh run <id>`，整笔持锁）；
物理动作（插拔/进 fastboot）全部**由用户执行**，agent 只给步骤与预期现象。

### 3.3 Thinh 2026-12-15 五条意见（`MID <ayHJ_BFwMt5vPJWV@vbox>`）→ 本计划的对应判据

> 五条原文口径见 `.pi/plans/dwc3-v18-20261216/PLAN.md`（**lane 触发件，非本报告独立取证**）；下列只写它们对「怎么测」的增量要求。

| Thinh 意见 | 对硬件验收的增量要求 |
|---|---|
| ① mux 应由**独立驱动**处理 mux + 两个 connector | 新驱动若把「双连接器仲裁」从 dwc3 挪走，观测面会变：`/sys/class/usb_role/` 名字可能不再是 `a600000.usb-port0/1-role-switch`（改由新 driver 注册），**判据要与 v18 实现对齐后再钉数字**；§3.1/§3.2 的 table 里凡写死名字的格子都要按 v18 实现复核一遍 |
| ② mux 放**自己的节点**，不进 dwc3 | 与 §2.3 一致（`mux-controller` 独立节点）。若 v18 改成由新 driver 消费 `mux-controls`，则 `mux-controls` 应从 `&usb` **移到新 driver 节点**、`&usb` 侧只留 `usb-role-switch` + `ports`；上机件构建前先确认绑定形状，否则命中 §6 R3（dwc3 probe 失败） |
| ③ 问「同角色换口为什么要重初始化控制器」 | 验收要**显式覆盖同角色换口**：Tier-1 的 (b2)（device→device 换口）就是该场景。除「是否枚举成功」外，**加采控制器是否被重新初始化**：`boot_id`/`uptime` 连续（无重启）、`/sys/class/udc/a600000.usb/state` 的 `configured→not attached→configured` 时间序、`dmesg` 里有无 dwc3 reset/core init 类行（`dwc3 … soft reset`/`Core Soft Reset`），以及 `gpiod` 侧 `active_port` 变化引起的最小动作。判据写法：**换口前后 `uname -r`+`boot_id` 不变**，且控制器初始化行**不应出现**（若出现 = 意见③ 成立，需回驱动侧） |
| ④ **port switch 从未测试** | = 本文件存在的理由：Tier-1 立刻可补（零刷机，只需人换线），得到 `gpio29` 翻转 + partner 迁移的**首份样本**；Tier-2 补 v18 代码路径样本 |
| ⑤ rebase 到 Greg 的 `usb-testing` | Tier-2 件的**基座**取 `gregkh-usb/usb-testing`（不是 v7.4-rc5）；基座变了 ⇒ `archive/20261219-reports-old/dwc3-v17-rebase-20261130.md` 的门禁（apply/checkpatch/build）与 `out/g7-*` 的旧配方都要按新基座重跑，**§3.2 的「前置件」清单以 `wt/dwc3-v18-usb-testing` 的 HEAD 为准** |

---

## 4. 当前设备能否「不刷机」加载测试模块 / 换驱动？

| 问题 | 实测结论 | 依据 |
|---|---|---|
| 用 `insmod`/`modprobe` 换掉 dwc3 驱动？ | ❌ **不行** | `CONFIG_USB_DWC3=y`；`/proc/modules` 里无 `dwc3/roles/mux/typec`；`/sys/module/dwc3*` 在（builtin）= 编译进内核 ⇒ 换驱动必须换内核 |
| 只换 DTS？ | ❌ **不行**（现内核上改了也没用/反而退化） | 在用板 DTB 的 `port-select-gpios` 是现役 driver（`patches/replay-20261210/0011`）读取的：`devm_gpiod_get_optional(dev, "port-select", GPIOD_ASIS)`，**没有** `mux-controls` 分支；反过来若只把 DT 换成 `mux-controls`，现内核 `dwc3_setup_role_mux()` 见不到 `port-select-gpios` 就 `return 0` ⇒ **退回单 role switch**，两连接器路径整个不注册 |
| 需要一次内核窗口吗？ | ✅ **需要（而且只有一次的机会最划算）** | Tier-2 见 §3.2；两条零写盘路径：① **`fastboot boot`**（首选，`PITFALLS` §0 零写盘优先；11-21/11-23/11-24 三发实测可行）；② **`kexec`**（设备侧 `/usr/sbin/kexec` + `/sys/kernel/kexec_loaded` 在位，仓内 `scripts/kexec-boot.sh`（自持 device-lock，需**未压缩 Image** + dtb，`--load-only` 可先验））——**次选**（暖复位，`PITFALLS` 对复位敏感项有前科） |
| 依赖的模块是否齐 | ⚠️ `mux-gpio.ko` 现内核有（=m） | 但 Tier-2 起新内核时 `/lib/modules/<新UTS>` 必须**同轮部署**（`PITFALLS #40/#41`：只起内核不部署模块树 ⇒ 功能性全丢）；更省事的做法 = 件里直接 `CONFIG_MUX_GPIO=y` |
| 现内核上 `mux-gpio` 模块能「预演」mux 框架吗？ | 价值有限 | `insmod mux-gpio` 也**没有** gpio-mux 设备节点（DT 没有 `mux-controller` 节点）⇒ `/sys/class/mux` 仍然空。**结论：不做** |

---

## 5. device-lock 与窗口纪律（本轮核查）

```
$ timeout -k 5 20 flock -n /tmp/elden-device-root_192_168_7_1.lock -c 'echo LOCK_FREE'  → LOCK_FREE
$ ls -la /tmp/elden-device-*.lock*  → /tmp/elden-device-root_192_168_7_1.lock (30 B)
$ bash scripts/device-lock.sh --status   # 正确用法是 --status（不是 status）
```
- **现态 = free，无别人持锁**；也没有正在跑的 `device-job`（`.pi/device-jobs/` 只有 `20261204-readonly-sample.json`、`20261204-quick-verify.json` 两个样板 spec）。
- 本轮全部 ssh 都是**只读单命令**，未取锁（无需取；但任何**写/插拔/起机**窗口必须先取锁）。
- 诚实披露：本轮一开始误把 `device-lock.sh` 的参数写成 `status`（正确是 `--status`），脚本按 `$@` 分支把 `status` 当命令执行了一遍
  —— = 取锁后立刻退锁，**没有取到长锁**，只在锁文件里留了一行 holder 文本（`holder pid=… cmd=status`）。下一持锁者会覆盖它；
  `flock -n` 复核仍为 free。（教训：`device-lock.sh` 对未知子命令不报错而是当命令跑，`--status` 少写一个横线就变真取锁。）

---

## 6. 风险与停下判据

| # | 风险 | 影响 | 缓解 / 停下判据 |
|---|---|---|---|
| **R1** | **换口后 usb0（ssh 载体）断** | host 侧观测通道全盲 | **出带外通道已实测可用**：`ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@100.82.153.49`（tailscale）/ `root@114.214.190.74`（wlan0）。换口前务必把 host 侧 `TAB` 指到带外 IP，且设备侧采样写 `/var/tmp/g7flip/`（disk） |
| **R2** | **Android/Waydroid 容器**在管 gadget `g1`（`ncm.usb0`+`acm.GS0/GS1`，UDC=a600000.usb） | 换口/UCSI 事件可能触发 `init.usb.rc` 重写 `g1/UDC`，与我们的观测动作打架；`pkill` 容器会**直接掉 usb0** | 测试期**不要**停容器；把 `dmesg | grep -c "init: "` 与 `g1/UDC` 时间序一并采；若出现 `UDC` 被改写导致判据自相矛盾 ⇒ 停手保现场，回总管决定是否做「停容器」对照 |
| **R3** | **Tier-2 的 DTS 形状写错**（v17：`mux-controls` 在但端点不合 v17 形状） | 驱动返回 `-EINVAL` ⇒ **dwc3 probe 失败 ⇒ 无 udc/无 usb0**，起机即失去主通道 | 上机前先在主机侧过 `dtbs_check` + `dt-validate`（v17 binding），并用 `fdtget`/`dtc -I dtb -O dts` 核对两个 endpoint 的 `mux-state` 一 0 一 1；窗口内先靠带外 ssh（R1）；失败即 `fastboot reboot` 回生产槽（零写盘，无残留） |
| **R4** | `fastboot boot` 后模块树 UTS 不匹配 | 模块全拒载（`version magic … should be …`），功能面误判成回归 | 件里 `CONFIG_MUX_GPIO=y`；或同轮把 `/lib/modules/<新UTS>` 部署好（`device-ctl put`，禁 `ssh 'cat > f'`，`PITFALLS #800`）；`assert-kernel-sane.sh` 先过 |
| **R5** | 误用 `echo host > /sys/class/typec/port0/data_role` 模拟换口 | **ssh 立刻断，恢复要人工断电**（2026-11-24 已评估放弃） | **禁止**（`scripts/g7-mux-probe.sh` 头注已写死）；本计划所有角色变化**只由物理插拔/连接器驱动触发** |
| **R6** | 显示栈 vblank WARN 噪声（11-21/11-23 的 g7 件 42–58 条） | 判据表被噪声淹没 | USB 判据与显示无关（g7 件本就无 B5 显示栈）；把 `WARNING:` 分成「显示栈 vs 其它」两组计数，只要求**非显示组不增** |
| **R7** | 观测脚本自匹配坑 | `pkill -f "dmesg -w"` 会杀掉自己（2026-11-23 实踩） | 用 `dmesg [-]w` 字符组写法 |
| **R8** | 「port0 = 长边」的独立证据强度只到「18-10-29 报告 + 上游 DT 注释」 | 若映射反了，state 0/1 的语义结论会整体反转 | 换口样本本身就能定案（partner 从 port0→port1 + 电平翻转同时发生即闭环）；cover 里继续写 "Receptacle A/B"，别写 long/short edge |

**升级/停下条件**（与 `AGENT-OPS` §1 口径一致）：出现与 `PITFALLS`/`RUNBOOK` 已知模式**不符**的失败（设备不回退、反复重启、
`udc` 消失且带外也不可达）⇒ 立即停手、保现场（dmesg/slot/镜像 sha）、回总管转用户。

---

## 7. 最小复现命令清单（可逐条粘贴）

```sh
# 1) 现态快照（只读，laptop 侧）
timeout -k 5 60 ssh -o ConnectTimeout=8 -o BatchMode=yes root@192.168.7.1 'sh probes/g7-dwc3.sh' \
  | tee reports/artifacts/dwc3-v18-hwtest-20261216/baseline.txt
timeout -k 5 60 ssh -o ConnectTimeout=8 -o BatchMode=yes root@192.168.7.1 \
  'grep " gpio29 " /sys/kernel/debug/gpio; cat /sys/class/usb_role/*/waiting_for_supplier; ls /sys/class/mux; cat /sys/class/typec/port*/data_role'
# 2) 锁状态（正确参数 = --status）
bash scripts/device-lock.sh --status
flock -n /tmp/elden-device-root_192_168_7_1.lock -c 'echo LOCK_FREE'
# 3) Tier-1 换口观测（带外通道，收到变化行；用户此刻插拔）
TAB=root@100.82.153.49 timeout -k 10 240 bash scripts/g7-mux-probe.sh --watch 180 \
  --log reports/artifacts/dwc3-v18-hwtest-20261216/mux-watch.tsv
# 4) Tier-2 起机（需 user 在场；fastboot 命令逐条）
timeout -k 5 30 bash scripts/to-fastboot.sh            # 或 ssh … 'systemctl reboot --reboot-argument=bootloader'
timeout -k 5 30 fastboot devices                       # 预期 HA2EXB0E
timeout -k 5 120 fastboot boot out/<v18 件>.img        # 零写盘
# 5) 收尾记录（无 record 不得写 verdict）
timeout -k 10 60 bash scripts/trial.sh record --label dwc3-v18-hwtest-20261216 \
  --image out/<v18 件>.img --reset cold --verdict <PASS|FAIL|INCONCLUSIVE> --note "…"
```

## 8. 本轮做了什么 / 没做什么（边界声明）

- **做**：仅 `ssh root@192.168.7.1`（及 tailscale/wlan 两条 `echo` 连通性）只读命令；主机侧 `grep`/`sed -n`/`ls` 读仓内文件。
- **没做**：设备任何写、`fastboot`、`fastboot boot`、`reboot`、`kexec`、`sudo`、`insmod`；未改任何仓库文件（唯一新增 = 本报告）；未构建任何件。
- **未证实（留缺口，别当结论）**：换到短边后 GPIO29 是否翻 `high`（Tier-1 待做）；v17 驱动路径的硬件样本（Tier-2 待做）；
  「port0 = 长边」的独立实证强度（中）；v18 件本身（**尚未构建**）。
