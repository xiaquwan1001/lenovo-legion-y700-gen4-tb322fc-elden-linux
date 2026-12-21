# T86 取证：NT36536（`spi0.0` / `spi4` CS0）的 reset 线与供电真值

> 只读取证。未 ssh、未改任何已跟踪文件、未 commit。所有反编译命令均套 `timeout -k`。
> **⚠ 2026-12-02T14:5xZ 独立复核（`archive/20261219-reports-old/nt36536-vendor-dtb-20261202.md`）对本文件有两处更正**：§1.1 给的 `md5 15242bed…` 实为 `.dts`（`.dtb` = `bd875222…`）；「只有 1 个 overlay 带触屏节点」应为 **5 个提到 / 1 个完整定义**。结论（B 成立、A 无对象）复核后不变。
> 结论先行：**本板不存在可由软件驱动的触屏 reset GPIO，也不存在 DT 可声明的供电器 ⇒ 选 B（驱动端 `_optional`），A 不可行（不是"没补"，是"没线可补"）。**

---

## 摘要（三问三答）

1. **vendor DTB 里触屏节点没有 reset GPIO、没有 vcc/iovcc。** 全量 76 个 stock overlay 中只有 **1 个**带触屏节点，属性全表见下：只有 `novatek,irq-gpio`（tlmm **gpio162**）与两个 **SPI CS** pinctrl 状态，另有一个 `panel` phandle（面板联动）。
2. **在跑的内建驱动根本不碰 GPIO 复位，也不碰 regulator。** 复位是**带内寄存器复位**：`0x7fff80 ← 0x5a`（ENG_RST）+ `0x1fb43e ← 0x69`（SWRST_N8）；上下电时序靠 `drm_panel_follower` + `pinctrl_pm_select_{default,sleep}_state`。**vendor 的 `nvt_36xxx.ko` 同样是这套**（符号表里没有 `gpio_set_value`/`gpio_direction_output`/任何 `regulator_*`）。
3. **上游同族驱动 `devm_gpiod_get`（强制），但 binding 里 `reset-gpios` 已经是可选。** 7.3.6 与 7.4-rc5 两版该文件除一处 `devm_kzalloc_obj` 外逐字相同。同类 SPI/双总线触屏有 3 个"reset 可选"先例。**B 的技术风险 ≈ 0**（`gpiod_set_value_cansleep(NULL, x)` 是 no-op，已在 gpiolib 源里核对）。

---

## 1. vendor DTB / 厂商配置里触屏节点有没有 reset GPIO 与供电？

### 1.1 取证方法与穷尽性

```bash
# 穷尽性：把 stock dtbo.img 里的每个 FDT 都切出来（76 个），逐个找触屏节点
cd backup/stock-elden
python3 - <<'EOF'
import struct
d=open('dtbo.img','rb').read(); i=n=0
while True:
    i=d.find(b'\xd0\x0d\xfe\xed',i)
    if i<0: break
    tot=struct.unpack('>I',d[i+4:i+8])[0]
    open(f'/tmp/dtbo-x/{n:02d}.dtb','wb').write(d[i:i+tot]); n+=1; i+=4
print(n)          # -> 76
EOF
for f in /tmp/dtbo-x/*.dtb; do grep -qa "novatek,NVT-ts-spi" $f && echo "== $f"; done
# -> 只有 /tmp/dtbo-x/51.dtb

# 单文件反编译（本报告直接来源，可复跑）
timeout -k 5 60 dtc -I dtb -O dts backup/stock-elden/elden_overlay.dtb -o /tmp/elden_overlay.dts
```

`elden_overlay.dtb` 与 `reference/stock-elden.dts` 内容一致（同一份 Lenovo 板级 overlay；`md5sum` = `15242bed28f60e64a42ed73dc025b35b`，由 `scripts/pack-cloud-backup.sh:78` 记为"从原厂镜像解出"）。

### 1.2 触屏节点属性全文（直接证据）

`/tmp/elden_overlay.dts:3514`（= `reference/stock-elden.dts:3515`，fragment@37 target `&qupv3_se4_spi`）：

```dts
novatek@0 {
	compatible = "novatek,NVT-ts-spi";
	reg = <0x00>;
	status = "ok";
	spi-max-frequency = <0x989680>;              /* 10 MHz */
	novatek,irq-gpio = <0xffffffff 0xa2 0x2001>; /* phandle→&tlmm, gpio 0xa2=162, flags 0x2001 */
	novatek,pen-support;
	novatek,mp-support-dt;
	pinctrl-names = "cs_active", "cs_sleep";
	pinctrl-0 = <0xffffffff>;                     /* qupv3_se4_spi_cs_active */
	pinctrl-1 = <0xffffffff>;                     /* qupv3_se4_spi_cs_sleep */

	novatek-mp-criteria-6097@0 { ... };           /* 量产测试矩阵，与电源无关 */
};
```

第二处（fragment@58 target `&qupv3_se4_spi`，`elden_overlay.dts:5302`）：

```dts
novatek@0 {
	panel = <0x00 0x04>;   /* = <&elden_nt36523_csot_3k_dsc_vid>, <&elden_nt36523_csot_dsc_vid> */
};
```

**该节点里不存在的属性（逐项核对，非推断）：**
- 无 `reset-gpios` / `reset-gpio` / `*-rst-*`；
- 无 `vcc-supply` / `iovcc-supply` / `avdd-*` / `vdd*`；
- 无 reset 用途的 `pinctrl-*`（两个状态名是 `cs_active`/`cs_sleep`，见 1.3 的符号级确认）。

对照：同板**面板**节点是有 reset 与供电的，说明"overlay 结构本身能表达 reset"，触屏的缺失是硬件事实而非写法差异：

```dts
/* stock overlay, elden_nt36523_* 面板 */
qcom,platform-reset-gpio = <&tlmm>, <0x62 0x00>;   /* gpio 98 —— 面板 reset，非触屏 */
...
vdd-supply   = <&L11B>;
vddio-supply = <&L12B>;
```

### 1.3 厂商驱动（`nvt_36xxx.ko`）交叉验证——线上就是这些线

```bash
cd backup/stock-elden/vendor_dlkm
aarch64-linux-gnu-nm -u nvt_36xxx.ko | grep -E "gpio|pinctrl|regulator"
```

```text
U devm_pinctrl_get        U pinctrl_lookup_state     U pinctrl_select_state
U gpio_request_one        U gpio_free                U gpiod_to_irq
U gpio_to_desc            U of_get_named_gpio
U of_drm_find_panel
```

```bash
strings -a -n 4 nvt_36xxx.ko | grep -iE "pinctrl|irq-gpio|vdd|vcc"
# 3[%s] %s %d: Failed to get pinctrl state:qupv3_se4_spi_cs_active, r:%d
# 3[%s] %s %d: Failed to get pinctrl state:qupv3_se4_spi_cs_sleep, r:%d
# 3[%s] %s %d: novatek,irq-gpio=%d
```

判读（直接证据 + 一步解释）：
- **没有任何 `gpio_set_value` / `gpiod_set_value` / `gpio_direction_output` 未定义符号 ⇒ 厂商驱动从不输出驱动任何 GPIO**；`gpio_request_one`+`gpiod_to_irq` 只用于 IRQ（`novatek,irq-gpio`）。
- **没有任何 `regulator_*` 符号 ⇒ 触屏驱动不控任何供电器**（`strings` 里连 `vdd`/`vcc` 都没有）；上电完全由面板/PMIC 默认态决定。
- pinctrl 只查那两个 **CS** 状态名 ⇒ 厂商侧 pinctrl 也只表达 CS，不表达 reset。
- 复位函数名（来自 `.ko` 符号/字符串）：`nvt_eng_reset`、`nvt_bootloader_reset`、`nvt_sw_reset`、`nvt_sw_reset_idle`、`ENG_RST_ADDR`、`swrst_sif_addr` —— **全是寄存器复位**。

### 1.4 本仓 DT 现态（pristine 与 `build/daily` 均逐字核对）

`build/daily` 与 pristine 7.3.6 的 `sm8750-lenovo-elden.dts` **完全相同**（`md5sum` 均 `3a82b7ee6b3bfa288505b907b179d4b0`，`diff -q` 无输出）。文件同在两棵树的 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`。

```dts
/* 2659-2679 */
touchscreen@0 {
	compatible = "novatek,nt36536-ts";
	reg = <0>;

	interrupt-parent = <&tlmm>;
	interrupts = <162 IRQ_TYPE_EDGE_FALLING>;

	pinctrl-0 = <&touch_active &qup_spi4_cs>;
	pinctrl-1 = <&touch_sleep &touch_spi_cs_sleep>;
	pinctrl-names = "default", "sleep";

	spi-max-frequency = <10000000>;
	firmware-name = "novatek_ts_csot_3k_fw.bin";
	panel = <&panel0>;

	/* Stock reports inclusive coordinate maxima 19040 and 30400. */
	touchscreen-size-x = <19041>;
	touchscreen-size-y = <30401>;

	status = "okay";
};
```

```dts
/* 2895-2922 */
touch_active: touch-active-state {
	pins = "gpio162";  function = "gpio";
	drive-strength = <8>;  bias-pull-up;
};

touch_spi_cs_sleep: touch-spi-cs-sleep-state {
	pins = "gpio51";   function = "gpio";
	drive-strength = <2>;  bias-pull-down;
};

touch_spi_data_sleep: touch-spi-data-sleep-state {
	pins = "gpio48", "gpio49", "gpio50";  function = "gpio";
	drive-strength = <2>;  bias-pull-down;
};

touch_sleep: touch-sleep-state {
	pins = "gpio162";  function = "gpio";
	drive-strength = <2>;  bias-pull-down;
};
```

```dts
/* sm8750.dtsi:4396 —— qup_spi4_cs 也是 CS 引脚 gpio51，function qup1_se4 */
qup_spi4_cs: qup-spi4-cs-state { pins = "gpio51"; function = "qup1_se4";
	drive-strength = <6>; bias-disable; };
```

⚠️ **命名陷阱（下一个动手的人必须先知道）**：`touch_active` / `touch_sleep` 名字像"上电/复位状态"，但 `pins = "gpio162"` —— 那是 **IRQ 线**的偏置配置（配合 `interrupts = <162 ...>`），**不是 reset 引脚**。本板 DT 里没有任何一条 pinctrl 是为 reset 服务的。

**结论（Q1）**：vendor 侧与 mainline 侧一致，触屏**没有 reset GPIO、没有供电器**。confidence = **high**（vendor overlay 全量穷尽 + 厂商 .ko 符号表双重印证）。

---

## 2. 旧内建驱动（在跑的那只）怎么复位芯片？

文件：`build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c`（926 行）。同源拷贝也在 `build/replay-20261129/pristine-7.3.6/...`（即它已在 7.3.6 树内建）。

```bash
grep -c "gpiod"     novatek-nvt36xxx-spi.c   # -> 0
grep -c "regulator" novatek-nvt36xxx-spi.c   # -> 0
grep -n "pinctrl_pm_select" novatek-nvt36xxx-spi.c
```

### 2.1 它「有」的东西（原样列出，含行号）

| 机制 | 行号 | 原文 |
|---|---|---|
| 唯一 pm pinctrl 调用（上电侧） | **734** | `error = pinctrl_pm_select_default_state(&nvt->spi->dev);` |
| 唯一 pm pinctrl 调用（下电侧） | **784** | `return pinctrl_pm_select_sleep_state(&nvt->spi->dev);` |
| 复位 = 带内寄存器写 | **218-228** | `nvt36xxx_bootloader_reset()`：`nvt36xxx_write_addr(nvt, NVT_SWRST_N8_ADDR, 0x69)` + `usleep_range(5000,5500)` |
| 「工程复位」= 带内寄存器写 | **228-241** | `nvt36xxx_identify()`：`nvt36xxx_write_addr(nvt, NVT_ENG_RST_ADDR, 0x5a)`，`usleep_range(1000,1500)`，再 10 ms，再 bootloader reset |
| 常量 | 46、48 | `#define NVT_ENG_RST_ADDR 0x7fff80`、`#define NVT_SWRST_N8_ADDR 0x1fb43e` |
| 固件下载前再复位一次 | **567-612** | `nvt36xxx_bootloader_reset()` → 分区写 → `NVT_EVENT_RESET_COMPLETE` → `nvt36xxx_wait_reset()`（轮询 `0xa0..0xaf`） |
| 上电时序钩子 | **747-757 / 766-786** | `nvt36xxx_panel_prepared()` → 调度 `firmware_work`；`nvt36xxx_panel_unpreparing()` → 取消 work、报抬起、`pinctrl_pm_select_sleep_state()` |
| probe | **800-900** | **完全不碰芯片**：只做 alloc / SPI 参数（`cs_setup=cs_hold=300 ns`）/ IRQ / 注册 `drm_panel_follower`。非 follower 分支才直接 upload |

### 2.2 所以「复位靠什么」

**复位 = pinctrl 状态切换（只切 CS/数据线的偏置）+ 面板上电时序 + 带内寄存器复位命令。**
- 硬件级"chip reset pin"在这条链里**不存在**（见 §1.3 厂商驱动同样不驱动任何 GPIO 输出）。
- 驱动在 `panel_prepared` 后（= 面板已上电、IOVCC 已就绪）才 `pinctrl_pm_select_default_state()` → 拉 SPI 线到工作态 → 立刻发 ENG_RST/SWRST 把芯片打进 bootloader 态 → 下固件。这与 T86 里 v3 系列把上传点从 `panel prepared` 改到 `input open` 的设计差异是**另一个问题**（见 `archive/20261219-reports-old/nt36536-ts-v3-bottriage-20261202.md` §8），不影响本问。

**结论（Q2）**：旧驱动不碰 GPIO、不碰 regulator；复位=带内命令，供电=面板。confidence = **high**（源码行号 + vendor .ko 符号表互证）。

---

## 3. 上游同族驱动怎么处理 reset 可选性？

### 3.1 `drivers/input/touchscreen/novatek-nvt-ts.c`：两版都是**强制**

```bash
# 7.3.6 = build/replay-20261129/pristine-7.3.6/...
# 7.4-rc5 = wt/nt36536-20261201 的基线提交 fe6ff8d5d675c（Makefile: 7.4.0-rc5）
git -C wt/nt36536-20261201 show fe6ff8d5d675c:drivers/input/touchscreen/novatek-nvt-ts.c > /tmp/nvt-74rc5.c
diff -u .../pristine-7.3.6/drivers/input/touchscreen/novatek-nvt-ts.c /tmp/nvt-74rc5.c
# 唯一 hunk：- data = devm_kzalloc(dev, sizeof(*data), GFP_KERNEL);
#            + data = devm_kzalloc_obj(dev, *data);
```

两版同为 349 行，关键区（7.3.6 行号，7.4-rc5 行号相同）：

```c
/* 223-235 */
data->regulators[0].supply = "vcc";
data->regulators[1].supply = "iovcc";
error = devm_regulator_bulk_get(dev, ARRAY_SIZE(data->regulators), data->regulators);
if (error) { dev_err(dev, "cannot get regulators: %d\n", error); return error; }
error = regulator_bulk_enable(...);

/* 237-243 */
data->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW);   /* ← 强制，非 _optional */
error = PTR_ERR_OR_ZERO(data->reset_gpio);
if (error) { regulator_bulk_disable(...);
             dev_err(dev, "failed to request reset GPIO: %d\n", error); return error; }
```

### 3.2 binding：`reset-gpios` **早已是可选项**

`Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml`（7.3.6 与 7.4-rc5 同为）：

```yaml
properties:
  reset-gpios:
    maxItems: 1
  vcc-supply: true
  iovcc-supply: true
required:
  - compatible
  - reg
  - interrupts        # ← reset-gpios / vcc / iovcc 都不在 required
```

⇒ **B 不需要改 binding**。"reset 可选"在 binding 层已经是既定契约，驱动端的 `devm_gpiod_get` 是**实现跟不上文档**的那一侧。

### 3.3 供电器缺省为什么没先炸（顺带解掉 T86 里 `-2` 而非 `-19` 的疑点）

```c
/* drivers/regulator/core.c:131-134 (pristine 7.3.6) */
static bool have_full_constraints(void)
{
	return has_full_constraints || of_have_populated_dt();
}
/* :2425-2445 —— -ENODEV 且 have_full_constraints() ⇒ dummy regulator + dev_warn */
```

有 OF 时缺 supply **不失败**，只打 `supply vcc not found, using dummy regulator`。所以 `devm_regulator_bulk_get/enable` 能过，probe 才死在下一行的 `devm_gpiod_get("reset")` → `-ENOENT(-2)`，与 T86 记录的
`failed to request reset GPIO: -2` / `probe with driver novatek-nvt-ts-spi failed with error -2` 一致。
（interpretation；原始 dmesg 未落盘，见 §5 缺失项。）

### 3.4 同类 SPI 触屏「reset 可选」先例（3 例，均有行号）

| 驱动 | 行 | 代码 | binding 侧 |
|---|---|---|---|
| `goodix_berlin_core.c`（核心被 **`goodix_berlin_spi.c`** 与 i2c 共用） | **749** | `cd->reset_gpio = devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_HIGH);` | `goodix,gt9916.yaml` 的 `required:` = compatible/reg/interrupts/avdd-supply/size-x/size-y，**不含 reset-gpios** |
| `ili210x.c`（i2c 与 spi 双总线共用） | **975** | `reset_gpio = devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_HIGH);` + `if (reset_gpio) { ... hardware_reset(...) }` | `ilitek,ili210x.yaml` 的 `required:` 只有 compatible/reg |
| `edt-ft5x06.c`（ft5x06/6x06/6236 家族） | **1197** | `tsdata->reset_gpio = devm_gpiod_get_optional(&client->dev, "reset", GPIOD_OUT_HIGH);` | `edt-ft5x06.yaml` 有 `reset-gpios`，非 required |

（另有 `cyttsp5.c:874`、`hynitron-cst816x.c:203`、`stmfts.c:695` 等同类，先例并不稀缺。）

NULL 安全（B 的必要前提，已核对源码）：

```c
/* drivers/gpio/gpiolib.c:4497-4515 + :398 */
int gpiod_set_value_cansleep(struct gpio_desc *desc, int value)
{ might_sleep(); VALIDATE_DESC(desc); return gpiod_set_value_nocheck(desc, value); }
#define VALIDATE_DESC(desc) do { int __valid = validate_desc(desc, __func__); if (__valid <= 0) return __valid; } while (0)
static int validate_desc(const struct gpio_desc *desc, const char *func)
{ if (!desc) return 0; ... }        /* NULL ⇒ 直接 return 0 */
```

⇒ `reset_gpio == NULL` 时，现有 `gpiod_set_value_cansleep(data->reset_gpio, 0/1)` 全部变成 no-op，**无需包 `if`**（但建议包，理由：可读性 + 未来若加日志）。

### 3.5 若走 B，维护者最可能的拒法与反制

| 可能的拒法 | 反制证据（本报告已取到） |
|---|---|
| ①（最可能）"你的 DT 不完整，去把 `reset-gpios` 补上（和 `vcc`/`iovcc` 一起），别让驱动迁就坏 DT。" —— 这是 Hans de Goede / Dmitry Torokhov 对"optional 化资源"的默认反应 | **没有线可补**：stock `dtbo.img` 中 76 个 overlay 只有 1 个带触屏节点，其属性全表无 reset/无 supply（§1.2 可复跑）；厂商自家 `nvt_36xxx.ko` **从不输出驱动任何 GPIO**、**不引用任何 regulator 符号**（§1.3）。可以直白写进 cover："This controller has no reset line on any known board; the vendor driver resets it in-band." |
| ②"`optional` 会让你不能保证 probe 时芯片处于确定状态（复位态/未知态），出问题无从判断。" | 驱动**本次改动不改变任何时序**：它本来就在拿到 reset 之后立刻 `msleep(100)` 再读参数，读不到就 `-EIO` 退出；现在缺 reset 时行为 = 现有 in-tree `novatek-nvt36xxx-spi` 的行为（同样是"无 reset、带内 ENG_RST/SWRST 打进 bootloader、失败即报错"），而该驱动在本板**已量产级在用、有真实触点**（`TASKS/next/T80.md:114`：`event4=NVTCapacitiveTouchScreen` 被 lisgd 绑定；`PITFALLS/sessions/616-...md:23` 同）。另可加一句前瞻：`_optional` 后若 `!reset_gpio`，可在 probe 里 `dev_info("no reset GPIO; controller is reset in-band")` 把状态显式化，堵住"确定状态"这条意见。 |

note：以上两条"拒法"是**推断（基于 upstream 惯例）**，不是已发生的评审记录；反制证据全部为直接证据。若确认走 B，建议顺带在 binding commit message 里写清"`reset-gpios` 保持可选，NT36536 无该线"，避免下一个人再问一遍。

---

## 4. 裁决：**B（驱动端可选化）**；A 不成立

- **A 不可行，不是"未补"**：本机（以及任何已知同型单元）触屏节点没有 reset 引脚、没有供电器。要写 A 就得**发明一个 GPIO 号**，那是造假；`dtbs_check` 也判不了真假。
- **A 若强行做还会引入新错误**：唯一"看起来像 reset"的现成 GPIO 是面板 reset `gpio98`（`qcom,platform-reset-gpio = <&tlmm 0x62>`）与 1.8V 使能 `gpio161`（`vreg_1v8_vddio`，`regulator-always-on`）。把 `gpio98` 再声明给触屏 = 两个驱动共管同一条线；把 `vreg_1v8_vddio` 写成 `iovcc-supply` = 猜测（硬件上是否同网无证据）。两者都会在评审里被打回。
- **B 的最小改动面**（供下一个人直接照做）：
  1. `novatek-nvt-ts-core.c:791`（series 树；pristine 行 237）`devm_gpiod_get` → `devm_gpiod_get_optional`；
  2. 后续 `gpiod_set_value_cansleep()` 建议包 `if (data->reset_gpio)`，并在 `!reset_gpio` 时 `dev_info` 一句（语义自证，不是必须）；
  3. binding **不改**（已可选）；series 第 4 枚（`0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch`）的 SPI 例子仍保留 `reset-gpios` 是对的——例子不是要求；
  4. 验收两态：本板 DT（无 reset）probe 成功 + `evtest` 真触点；任一有 reset 的 DT（I2C 的 nt36672a 板 / 造 `reset-gpios = <&tlmm 22 GPIO_ACTIVE_LOW>` 的对照）probe 成功且时序不变。
- **A 的真正用途只剩"文档"**：可在板 DT 的 `touchscreen@0` 里加一行注释说明"controller has no reset line; reset is in-band + panel sequencing"，**但这会改动 pristine 板 DT 并触发 `dtbs_check`/评审噪音，不建议并入本次 series**。

### 若将来真的发现 reset 线（备查形状，当前**不可用**——GPIO 号未知）

```dts
&spi4 {
	touchscreen@0 {
		/* N 无法从任何可得来源推出，禁止凭空填 */
		reset-gpios = <&tlmm N GPIO_ACTIVE_LOW>;
		pinctrl-0 = <&touch_active &qup_spi4_cs &touch_reset_active>;
		pinctrl-1 = <&touch_sleep &touch_spi_cs_sleep &touch_reset_sleep>;
	};
};

&tlmm {
	touch_reset_active: touch-reset-active-state {
		pins = "gpioN"; function = "gpio"; drive-strength = <2>; bias-disable;
	};
	touch_reset_sleep: touch-reset-sleep-state {
		pins = "gpioN"; function = "gpio"; drive-strength = <2>; bias-pull-down;
	};
};
```

---

## 5. 还缺什么证据（诚实清单）

1. **patch7 热插拔那一轮的原始 dmesg 没有落盘**：`out/nt36536-patch7-20261202/` 只有二进制与 diff，`grep -rl "reset GPIO"` 命中的都是别的驱动的字符串常量。§3.3 对 `-2`（而非 regulator 先 `-19`）的解释目前是**从内核源码推的（interpretation）**，补一条 `dmesg | grep -i novatek` 即可闭合（应能看到 `supply vcc not found, using dummy regulator`）。
2. **硬件层面"触屏 VCC/IOVCC 到底挂哪条轨"无直接证据**：vendor 不给 supply、驱动不取 supply ⇒ 只能证明"软件不管"，不能证明"与面板同网"。若将来要做 A 式补供电器，必须先有原理图/点位图。
3. **"复位网络是否与面板 reset(gpio98) 并联"无直接证据**（只有间接现象：两者都在 panel prepared 后可用）。不影响 B。
4. **B 的最终验收仍需上机**：v3 模块 probe + `evtest` 真手套（本报告全程只读，未 ssh）。

---

## 6. 复跑命令汇总（一条块，直接可贴）

```bash
# Q1: vendor overlay 全量扫 + 触屏节点
cd backup/stock-elden && python3 -c "
import struct;d=open('dtbo.img','rb').read();i=n=0
while True:
    i=d.find(b'\xd0\x0d\xfe\xed',i)
    if i<0:break
    t=struct.unpack('>I',d[i+4:i+8])[0];open(f'/tmp/dtbo-x/{n:02d}.dtb','wb').write(d[i:i+t]);n+=1;i+=4
print(n)"
for f in /tmp/dtbo-x/*.dtb; do grep -qa novatek,NVT-ts-spi $f && echo $f; done
timeout -k 5 60 dtc -I dtb -O dts backup/stock-elden/elden_overlay.dtb 2>/dev/null | sed -n '/novatek@0 {/,/};/p'

# Q1b: 厂商驱动用了哪些内核接口
aarch64-linux-gnu-nm -u backup/stock-elden/vendor_dlkm/nvt_36xxx.ko | grep -E "gpio|pinctrl|regulator"

# Q2: 旧内建驱动
cd build/daily/drivers/input/touchscreen
grep -n "pinctrl_pm_select\|NVT_ENG_RST_ADDR\|NVT_SWRST_N8_ADDR" novatek-nvt36xxx-spi.c
grep -c gpiod novatek-nvt36xxx-spi.c; grep -c regulator novatek-nvt36xxx-spi.c

# Q3: 上游两版 + binding
git -C wt/nt36536-20261201 show fe6ff8d5d675c:drivers/input/touchscreen/novatek-nvt-ts.c | grep -n "gpiod_get"
grep -n -A3 "^required:" build/replay-20261129/pristine-7.3.6/Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml
grep -rn 'devm_gpiod_get_optional(dev, "reset"' build/replay-20261129/pristine-7.3.6/drivers/input/touchscreen/*.c
```
