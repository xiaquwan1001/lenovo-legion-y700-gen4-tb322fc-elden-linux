# reset-gpios / vcc / iovcc 的取证读数（2026-12-03，只读）

原始件与可复跑命令都在本目录（`dtbo-parse.py`、`dtbo-forensics.txt`、`live-base-fdt-20261203.dtb{,.dts}`、
`live-touchscreen-node.dts`、`vendor-novatek-node.dts`、`dtboa-entry51.dtb{,.dts}`、
`vendor-dtbo/dtboa-entry{47,48,49,50,51}.dts`）。

---

## 0. 结论一句话

**触屏节点在任何一侧（本机在役的 Linux 基底 DT、原厂 Android DTBO overlay）都没有 reset 线、
没有 `vcc`/`iovcc` 供电器** —— 不是「没补」，是「没有可声明的对象」。

| 项 | vendor（Android DTBO）真值 | 本机在役（Linux 基底 DT）真值 |
|---|---|---|
| 节点 | `…/spi@a90000/novatek@0`（overlay fragment@37，target `&qupv3_se4_spi`） | `…/spi@a90000/touchscreen@0` |
| `compatible` | `novatek,NVT-ts-spi` | `novatek,nt36536-ts` |
| `reset-gpios` | **不存在** | **不存在** |
| `vcc-supply` / `iovcc-supply` | **不存在** | **不存在** |
| 复位手段 | `pinctrl-names = "cs_active","cs_sleep"`（两个都是 **SPI CS** 状态）+ 带内寄存器复位 | `pinctrl-names = "default","sleep"`（`touch-active-state`=gpio162、`touch-spi-cs-sleep-state`=gpio51 …）+ `panel = <&panel0>` follower + 带内复位 |
| IRQ | `novatek,irq-gpio = <&tlmm 162 GPIO_ACTIVE_LOW>`（raw `<0xffffffff 0xa2 0x2001>`） | `interrupts = <0xa2 0x02>` + `interrupt-parent = <0x33>`(tlmm) ⇒ **gpio162, EDGE_FALLING** |

## 1. 取证途径与穷尽性

### 1.1 本机在役的 DT（**这是本轮新增的直接证据**，上一份报告没有）

设备在 Linux 侧，`/sys/firmware/fdt` 就是**当前生效的基底 DT 原件**（154721 字节，
sha256 `d7daed5d1534fc92f7aa919515e45cf36ca87dd23d40085f8abe5967f982b6ec`）：

```bash
timeout -k 3 40 ssh root@192.168.7.1 'cat /sys/firmware/fdt' > live-base-fdt-20261203.dtb
timeout -k 5 60 dtc -I dtb -O dts live-base-fdt-20261203.dtb -o live-base-fdt-20261203.dts
sed -n '/touchscreen@0 {/,/};/p' live-base-fdt-20261203.dts    # → live-touchscreen-node.dts
```

节点全文（逐字，未删减）：

```dts
				touchscreen@0 {
					compatible = "novatek,nt36536-ts";
					reg = <0x00>;
					interrupt-parent = <0x33>;
					interrupts = <0xa2 0x02>;
					pinctrl-0 = <0x70 0x71>;
					pinctrl-1 = <0x72 0x73>;
					pinctrl-names = "default", "sleep";
					spi-max-frequency = <0x989680>;
					firmware-name = "novatek_ts_csot_3k_fw.bin";
					panel = <0x74>;
					touchscreen-size-x = <0x4a61>;
					touchscreen-size-y = <0x76c1>;
					status = "okay";
				};
```

这**正是驱动实际绑定的那个 of_node**（`readlink /sys/bus/spi/devices/spi0.0/of_node` 指向它），
所以它是「唯一 in-tree 用户的 DT 真值」的最硬形式：属性全集 12 条，**无 reset、无 supply**。
`ls /sys/firmware/devicetree/base/soc@0/geniqup@ac0000/spi@a90000/touchscreen@0` 的读数逐字相同
（`compatible firmware-name interrupt-parent interrupts name panel pinctrl-0 pinctrl-1
pinctrl-names reg spi-max-frequency status touchscreen-size-x touchscreen-size-y`）。

phandle 解出的 pinctrl 组（同一次 `dtc` 输出里）：

| phandle | 节点 | `pins` | 备注 |
|---|---|---|---|
| `0x70` | `touch-active-state` | `gpio162` | function=gpio, drive 8, bias-pull-up |
| `0x71` | `qup-spi4-cs-state` | （CS） | SPI 片选 |
| `0x72` | `touch-sleep-state` | `gpio162` | bias-pull-down |
| `0x73` | `touch-spi-cs-sleep-state` | `gpio51` | CS 睡眠态 |
| `0x74` | 面板（`csot,pp8807hb1-1` / `novatek,nt36536`） | — | `drm_panel_follower` |

⇒ 复位/上电时序 = **面板 follower + pinctrl 状态切换**，与带内寄存器复位配合；
**没有任何一条是 reset GPIO**。

对照：全树 `find /sys/firmware/devicetree/base -name "*reset-gpio*"` 命中 12 个节点
（panel@0、camera@56、amplifier@37/@34、pmic@2f、pcie@0、ufs、haptic-controller@5a/@5b、
redriver@4f、camera@31、audio-codec）——**触屏不在其中**。同一份 DT 里面板复位 = **gpio98**，
属于 `ae94000.dsi.0`（见 §3）。

### 1.2 vendor（Android）侧 DTBO

`dtbo-parse.py`（本目录）按 AOSP `mkdtimg` 表头切分：**表头是大端**（把小端读出来的
`0x1eabb7d7` 反过来才是 `0xd7b7ab1e`；上一份报告用 `grep -ac` 命中字节、没声明字节序，本轮把
判定写成脚本，四种镜像一致）：

| 镜像 | magic | entry_count | 全部 payload 是合法 FDT |
|---|---|---|---|
| `backup/dtbo_a.img`（= 设备 `dtbo_a`，`/dev/disk/by-partlabel/dtbo_a`） | `0xd7b7ab1e` | **76** | 是（`dtc` 76/76 可反编译） |
| `backup/dtbo_a-pre-uefi-20261110.img` | 同上 | 76 | 是 |
| `backup/stock-elden/dtbo.img` | 同上 | 76 | 是 |
| `backup/official-rom-15.10.259/dtbo.img` | 同上 | 76 | 是 |
| `backup/stock-259/dtbo_b.img` | **无 magic（头被抹）** | — | 脚本按「无 DTBO magic」明确报错，不猜 |

76 个 entry 全量反编译后统计（`dtbo-forensics.txt` §2）：

```
entry 47: complete definitions(novatek,NVT-ts-spi)=0  novatek@0 node references=2
entry 48: … =0 / 2
entry 49: … =0 / 2
entry 50: … =0 / 2
entry 51: … =1 / 3        ← 唯一完整定义触屏节点的那一枚
```

⇒ 「**5 个提到、1 个完整定义**」（与 `archive/20261219-reports-old/nt36536-vendor-dtb-20261202.md` §5 的更正一致；
47–50 只给同一节点加 `panel`）。

本机生效的是 **entry 51**（`qcom,board-id = <0x2000b 0x00>`、`model = "…Sun QRD SKU2 V8 Power Grid"`，
与 `backup/stock-elden/elden.dts` 表头逐字相同）。节点全文见 `vendor-novatek-node.dts`：

```dts
			novatek@0 {
				compatible = "novatek,NVT-ts-spi";
				reg = <0x00>;
				status = "ok";
				spi-max-frequency = <0x989680>;
				novatek,irq-gpio = <0xffffffff 0xa2 0x2001>;   /* tlmm gpio162, ACTIVE_LOW */
				novatek,pen-support;
				novatek,mp-support-dt;
				pinctrl-names = "cs_active", "cs_sleep";
				pinctrl-0 = <0xffffffff>;
				pinctrl-1 = <0xffffffff>;
			};
```

`0xffffffff` = overlay 里未解析的 phandle 占位，由 loader 按基底 DTB 的 `__symbols__` 修正。
**全表 11 属性，无 `reset-gpios`、无 `*-supply`、无 reset 用途 pinctrl**。

### 1.3 `__fixups__` 是机器生成的「跨引用全集」（不是人眼抽样）

```
$ grep -o '/fragment@37/__overlay__/novatek@0:[a-zA-Z0-9,-]*:[0-9]*' dtboa-entry51.dts | sort -u
/fragment@37/__overlay__/novatek@0:novatek,irq-gpio:0
/fragment@37/__overlay__/novatek@0:pinctrl-0:0
/fragment@37/__overlay__/novatek@0:pinctrl-1:0
```

`pinctrl-0/1` 落在 `__symbols__` 的 `qupv3_se4_spi_cs_active` / `qupv3_se4_spi_cs_sleep`；
`tlmm` 分组里该节点**只有 `novatek,irq-gpio` 一条**。⇒ 若存在指向 tlmm 的 reset、或指向任何
regulator 的 `*-supply`，dtc 必须登记，而它没有 ⇒ **穷尽性证明**。

### 1.4 一个本轮发现的、必须记录的取证陷阱

`backup/stock-elden/elden_overlay.dtb`（md5 `bd875222…`，sha256 `edf3411b…`，dtc totalsize
**467344**）**不等于** `backup/dtbo_a.img` 的 entry 51（md5 `8a1ee168…`，dtc totalsize **467359**，
差 15 字节）。上一份报告写的「md5 `bd875222…` = entry 51」只对
`backup/stock-elden/dtbo.img` 的 entry 51 成立（本轮复核：
`python3 dtbo-parse.py backup/stock-elden/dtbo.img /tmp/x` → `entry51` 的 md5 = `bd875222…`）。

⇒ **两个镜像的 entry 51 是同一份 overlay 的两个构建**（差 15 字节）。本报告的「无 reset、
无 supply」结论在**两份都成立**：`backup/dtbo_a.img/51.dts` 直接反编译读过全表，
`official-rom-15.10.259` 的 entry 51 与 `dtbo_a` 逐字节同尺寸（467359）。
不影响结论，但**「md5 相等 ⇒ 同一文件」这句只在同镜像内成立**，引用时按镜像写清。

## 2. 那 reset/regulator 的「真值」到底是什么

- **`reset-gpios` 真值 = 不存在这条线。** 上游化写法层面：binding 的 `required` 里本来就没有它
  （pristine 与 v5/v6 树同），驱动侧强制 `devm_gpiod_get()` 是实现严于文档 ⇒ 可选化。
  树内同类先例：`goodix_berlin_core.c`、`edt-ft5x06.c` 都是 `devm_gpiod_get_optional(… "reset" …)`。
- **`vcc`/`iovcc` 真值 = DT 里没有任何供电器引用；厂商驱动连 regulator API 都不调。**
  系列驱动用的是 `devm_regulator_bulk_get()`，缺省时会打
  `supply vcc not found, using regulator dummy`（真机日志已见，见 §4）并正常工作 ⇒
  现状**不致命**，本轮**不改**（理由见报告 §5.3）。
- **实际的复位手段 = 带内寄存器**：`0x7fff80 ← 0x5a`（ENG_RST）+ `0x1fb43e ← 0x69`（SWRST_N8），
  上下电时序靠 `drm_panel_follower` + `pinctrl_pm_select_*`（`archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md` §2
  与厂商 `nvt_36xxx.ko` 符号表：无 `gpio_set_value`/`gpio_direction_output`/任何 `regulator_*`）。

## 3. 明确「不要做」（无证据的编造，写了就是污染上游）

- 把面板复位 **gpio98** 写成触屏 `reset-gpios`。证据：`pin 98 (GPIO_98): device ae94000.dsi.0 function gpio`
  （`/sys/kernel/debug/pinctrl/f100000.pinctrl/pinmux-pins`，本轮实测）——它属于 DSI 面板。
- 把某个 1.8 V 轨（如 `vreg_1v8_vddio`）写成 `iovcc-supply`：任何一侧 DT 都没有这条引用，
  `__fixups__` 的 regulator 分组里也没有触屏条目。
- 触屏在 tlmm 上被 `spi0.0` 申请的引脚**只有 2 根**（本轮实测）：

  ```
  pin 51  (GPIO_51):  device spi0.0 function qup1_se4 group gpio51     ← SPI CS
  pin 162 (GPIO_162): device spi0.0 function gpio     group gpio162    ← IRQ
  pin 98  (GPIO_98):  device ae94000.dsi.0 function gpio group gpio98   ← 面板复位
  ```

## 4. 真机侧旁证（本轮只读抓取）

```
$ readlink /sys/bus/spi/devices/spi0.0/driver
../../../../../../../../bus/spi/drivers/novatek-nvt36xxx-spi
$ dmesg | grep novatek | tail -8
[10.692036] novatek-nvt36xxx-spi spi0.0: firmware version 1a.01 event protocol f1 PID 6097
[351.902084] novatek-nvt36xxx-spi spi0.0: panel prepared: scheduling firmware upload
[351.906659] novatek-nvt36xxx-spi spi0.0: host-downloading 4 partitions with cascade auto-copy
[351.909273] novatek-nvt36xxx-spi spi0.0: chip identified: starting firmware download
[352.096598] novatek-nvt36xxx-spi spi0.0: firmware SRAM transfer complete
[352.100903] novatek-nvt36xxx-spi spi0.0: cascade auto-copy complete
[352.106505] novatek-nvt36xxx-spi spi0.0: firmware boot-ready asserted
[352.121640] novatek-nvt36xxx-spi spi0.0: firmware version 1a.01 event protocol f1 PID 6097
```

⇒ 一个**零 reset GPIO、零 regulator**的驱动在这块板上跑完了整条下载链（panel prepare 触发）：
「无 GPIO 也能工作」不是论证，是现态。
（v3c 那一轮的 `supply vcc not found, using dummy regulator` / `supply iovcc not found, …` 两行，
= 系列驱动在同样无供电器 DT 下的行为，见 `archive/20261219-reports-old/nt36536-ts-v3c-partition-length-20261202.md` §4。）

## 5. 取不到的部分（诚实缺口）

| 想要 | 状态 | 缺什么条件 |
|---|---|---|
| **当前生效的 DTBO overlay（Linux 侧启动链）** | **取不到** | Linux 侧的触屏节点是**自编基底 DT 自带**的（`firmware-name`、`panel`、`touchscreen-size-x/y` 都在基底里），启动链不选原厂 DTBO overlay；本轮抓的 `/proc/cmdline` 全文（见 `dtbo-forensics.txt` §5）**没有** `androidboot.dtbo_idx=` 这个 token（本轮只抓到一次；收工前设备转成不可达，未能二次复核）。⇒ 想要「原厂 overlay 在本机生效的那一份」需要先让 Android 引导链起来（`fastboot`/EDL），本轮**禁止**上机写。 |
| 原理图 / 硬件手册 | 无 | 不在仓内，需联想/CSOT 资料 |
| 15 字节差异的成因（§1.4） | 未追 | 需要两份 overlay 的构建脚本或原始 `.dts`；与结论无关，登记不追 |
