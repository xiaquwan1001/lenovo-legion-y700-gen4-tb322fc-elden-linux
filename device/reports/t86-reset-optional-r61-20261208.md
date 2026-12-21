# T86 lane H（第六十一轮）—— nt36536 `reset-gpios` 可选化 + 上机 probe 取证

> 日期：2026-12-08 · lane H · 执行者 = worker（`custom.ustc-pool/ustc-dsf`）
> 计划：`.pi/plans/2026-12-08-第六十一轮/PLAN.md`（H 行）· 任务书：`TASKS/next/T86.md`
> 产物：`patches/upstream/nt36536-reset-optional-20261208/`（1 枚补丁 + README）
> 结论一句话：**驱动侧改 `_optional` 是唯一有对象的修法（A 案已无对象），出件 1 枚 1 行；
> 上机 A/B 复现了 `failed to request reset GPIO: -2`，同语义改成 optional 后 probe 成功、input 节点注册；
> `tap` 注入不进面板 evdev（SKIP，真手指归人）。本轮不外发、不改仓内 DT。**

---

## 0. 摘要

| 项 | 读数 |
|---|---|
| 补丁 | `0001-Input-novatek-nvt-ts-Make-the-reset-GPIO-optional.patch`，`1 file changed, 1 insertion(+), 1 deletion(-)` |
| 改点 | `drivers/input/touchscreen/novatek-nvt-ts.c:237`（`nvt_ts_probe()`）：`devm_gpiod_get(dev, "reset", …)` → `devm_gpiod_get_optional(dev, "reset", …)` |
| base | `v7.3.6-base` = `41f5cbb1b` |
| 风格门 | `msg-style-check` = **GREEN**（rc=0） |
| 落树门 | `git am` @ `/tmp/t86-r61-am` **rc=0** |
| 编译门 | `W=1 KCFLAGS=-Werror … novatek-nvt-ts.o` **rc=0、`warning:` 0 条** |
| 上机（A/B，同语义、SPI 传输） | **forced ⇒ `failed to request reset GPIO: -2`**；**optional ⇒ probe 成功 + `/dev/input/event4`（`spi0.0`）**，reset 错误计数 0 |
| 注入点击 | **SKIP**：`device-ctl tap` 走 uinput，系统里新增的是 `elden-virtual-touch`（自己的虚拟设备），面板 evdev 上 **0 字节**（原因见 §6） |
| 回滚 | 内建 `novatek-nvt36xxx-spi` 重新 bind，`/proc/modules` 里 novatek 模块 0 条，dmesg 里内建驱动跑完整条下载链 |

---

## 1. 现状核实（先纠正任务书里两条过期前提）

1. **「已发 v2 的 `reset` 强制」对 v2 成立，对现在不成立**：系列 **v3（12-02T03:40Z）起** 0002 就把
   `+devm_gpiod_get_optional(dev, "reset", …)` 带进去了（`patches/upstream/nt36536-ts-20261201-v5-20261202/0002-*.patch:270`），
   `TASKS/next/T86.md` 的 2026-12-03 复核段已记录；v5 是 7/7 `Result: 250` 的已发版本。
2. **仓内 pristine 树里还在的 in-tree 用户 = i2c core**：`v7.3.6-base` 的
   `drivers/input/touchscreen/novatek-nvt-ts.c` 仍是 `devm_gpiod_get(dev, "reset", …)`（第 237 行），
   而 binding 的 `required:` 只有 `compatible/reg/interrupts` ⇒ **实现落后于文档**这一条**今天仍然成立**，
   且它对**任何**省略 `reset-gpios` 的 in-tree 用户都成立，不依赖那个 7 枚系列是否被接受。
   这就是本 lane 出件打 pristine 的原因：它是独立可投的单元，而系列里那处改动已经发过了。

> 本机板子在跑的驱动是树内的**本地** `novatek-nvt36xxx-spi.c`（`CONFIG_TOUCHSCREEN_NOVATEK_NVT36XXX_SPI=y`，
> 绑 `spi0.0`，input 名 `NVTCapacitiveTouchScreen`），它**根本不用** reset GPIO（带内复位），
> 所以板子本身一直是好的；「probe 不起」只发生在把系列 core 装上去的时候。

---

## 2. 改法（文件 / 函数 / hunk）

```diff
--- a/drivers/input/touchscreen/novatek-nvt-ts.c
+++ b/drivers/input/touchscreen/novatek-nvt-ts.c
@@ -234,7 +234,7 @@ static int nvt_ts_probe(struct i2c_client *client)
 		return error;
 	}
 
-	data->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW);
+	data->reset_gpio = devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_LOW);
 	error = PTR_ERR_OR_ZERO(data->reset_gpio);
 	if (error) {
 		regulator_bulk_disable(ARRAY_SIZE(data->regulators), data->regulators);
```

**为何不需要额外守卫**：`gpiod_set_value_cansleep(NULL, v)` 是显式空操作 ——
`drivers/gpio/gpiolib.c:380-384` 的 `validate_desc()` 注释写着 *"If the desc is NULL it is an optional GPIO
and calls should just bail out"*，`VALIDATE_DESC(desc)` 对 NULL 直接 `return 0`。
所以 `nvt_ts_start()`（`gpiod_set_value_cansleep(reset, 0)`）、`nvt_ts_stop()`（`…, 1`）、
probe 里「Put back in reset」三处都不用改。`msleep(100)` 也照旧（有/无复位线都无害，且参数块读之前需要芯片在跑）。

**没有改的东西**（有意）：
- **供电**：`devm_regulator_bulk_get(vcc, iovcc)` 缺 supply 时拿 dummy regulator，不阻塞 probe
  （真机日志实测：`novatek-nvt-ts-spi spi0.0: supply vcc not found, using dummy regulator`）。改了只会引入新漂移。
- **binding**：`reset-gpios` 已经不在 `required`，无需改文档。
- **Kconfig / 模块名 / DT**：一律没碰。

---

## 3. 为什么选 optional 而不是改 DT（沿用 T86 取证，不重做实验）

| 判据 | 读数 | 出处 |
|---|---|---|
| binding `required` 不含 `reset-gpios`/`vcc`/`iovcc` | `novatek,nvt-ts.yaml` `required: compatible, reg, interrupts` | pristine `v7.3.6-base`（本轮现查） |
| live 基底 DT 的 `touchscreen@0` 属性全集（12 条） | 无 `reset-gpios`、零 `vcc`/`iovcc` 引用 | `archive/20261219-reports-old/t86-nt36536-v3-20261203.md` §1、`reports/artifacts/t86-nt36536-v3-20261203/live-touchscreen-node.dts` |
| 原厂 `dtbo_a` entry 51（board-id `0x2000b`）`novatek@0` 属性（11 条） | 同上，只有 `novatek,irq-gpio` 一条跨引用 | 同上、`archive/20261219-reports-old/nt36536-vendor-dtb-20261202.md` |
| 厂商 `nvt_36xxx.ko` 符号表 | 无 `gpio_set_value`/`gpio_direction_output`/`regulator_*` | `archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md` |

⇒ A 案（板 DT 补 `reset-gpios`）**连一个合法 phandle 都编不出来**（没有线），所以只剩 B（驱动 optional）。

---

## 4. 门读数（照抄）

### 4.1 风格门

```console
$ python3 scripts/msg-style-check.py patches/upstream/nt36536-reset-optional-20261208/
== patches/upstream/nt36536-reset-optional-20261208/0001-Input-novatek-nvt-ts-Make-the-reset-GPIO-optional.patch
   subject: Input: novatek-nvt-ts - Make the reset GPIO optional
   长度: 正文 8 行(不含 0 行 trailer) / 最长行 72 列 / 3 段
   OK
VERDICT: GREEN
rc=0
```

commit message 全文（无产品名、无 "our board"、无 R3/R5 触发）：

```
The binding makes reset-gpios optional and requires only compatible, reg
and interrupts, yet the driver refuses to probe without it. Controllers
that are taken out of reset by other means have no reset line to
describe, which is why the property is optional there.

Request the GPIO with devm_gpiod_get_optional(). The GPIO value setters
already treat a NULL descriptor as nothing to do, so the reset handling
in the open, close and suspend paths needs no extra conditionals.

Boards that do describe a reset line keep the previous behaviour.
```

### 4.2 落树门

```console
$ git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/t86-r61 v7.3.6-base
HEAD 现在位于 41f5cbb1b pristine linux-7.3.6 ...
$ git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/t86-r61-am v7.3.6-base
$ cd /tmp/t86-r61-am && git am --whitespace=nowarn …/0001-Input-novatek-nvt-ts-Make-the-reset-GPIO-optional.patch
应用：Input: novatek-nvt-ts - Make the reset GPIO optional
am rc=0
$ git log --oneline -1
f5b206e3f Input: novatek-nvt-ts - Make the reset GPIO optional
$ git diff v7.3.6-base --stat
 drivers/input/touchscreen/novatek-nvt-ts.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
```

### 4.3 编译门

```console
$ cd /tmp/t86-r61 && cp build/replay-20261129/pristine-7.3.6/.config . \
    && ./scripts/config --module TOUCHSCREEN_NOVATEK_NVT_TS \
    && make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig      # rc=0
$ build-slot run elden:t86-r61 --jobs 6 -- make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    W=1 KCFLAGS=-Werror drivers/input/touchscreen/novatek-nvt-ts.o
  CC [M]  drivers/input/touchscreen/novatek-nvt-ts.o
rc=0 · warning: 0 条（`grep -c 'warning:'` = 0）
```

> `.config` 是复制的 pristine 树配置，唯一改动 = `CONFIG_TOUCHSCREEN_NOVATEK_NVT_TS=m`（原值 `not set`，
> 否则目标文件不参与编译）。这一步只发生在 `/tmp` worktree 里，不动仓内树。

---

## 5. 上机 probe 取证（真机，零重启热插拔）

### 5.1 测试设计（为什么不是直接 insmod 本补丁编出的 ko）

- 本补丁改的是 **i2c** core；本机触屏在 **SPI**（`spi0.0`，compatible `novatek,nt36536-ts`），
  in-tree i2c driver 的 `of_match` 只有 `nt11205-ts`/`nt36672a-ts`，**这块板子上没有任何设备能 bind 它**
  ⇒ 直接 `insmod novatek-nvt-ts.ko` 只能证明「模块能装载」，证不了 probe。
- 所以上机做**同语义 A/B**：在 7.3.6 的**系列树**（`/tmp/nvt-hotplug/tree-v3`，core md5 `a126f5fe…`，
  即 v3c 真机跑通下载链的同代树）里只翻转那一行，编两套 ko：

| 套 | 源码行 | core.ko md5 | vermagic |
|---|---|---|---|
| `forced` | `devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW)` | `1d8d54cbe8ab…` | `7.3.6-debug-vk189-suspend-ga6726a2def8f` |
| `optional` | `devm_gpiod_get_optional(dev, "reset", GPIOD_OUT_LOW)` | `bee80c68b5c1…` | 同上（逐字 = 在机内核） |

`novatek-nvt-ts-spi.ko` 两侧 md5 **相同**（`3922d119d8cf…`）⇒ 差异只在 reset 取用那一行。
被翻转的那一行**与交付补丁的 hunk 文本逐字相同**（同一语句、同一语义），区别只是所在文件
（系列把 core 拆成了 `novatek-nvt-ts-core.c`）。

### 5.2 冲突检查（开跑前）

```console
$ scripts/device-ctl who
状态     : 在线（Linux）  内核=7.3.6-debug-vk189-suspend-ga6726a2def8f  host=elden
$ scripts/device-ctl ps 'evtest|python3|stress'
device-ctl: 无进程精确匹配 'evtest|python3|stress'（rc=1）
```

### 5.3 phase 1（forced）—— 复现 T86 的失败

```console
# 命令（设备侧脚本 = /tmp/r61h/hotplug.sh，POSIX sh，每条远端命令 timeout -k 包住）
# echo spi0.0 > /sys/bus/spi/drivers/novatek-nvt36xxx-spi/unbind
# insmod /tmp/r61h/forced/novatek-nvt-ts-core.ko ; insmod /tmp/r61h/forced/novatek-nvt-ts-spi.ko

  insmod core rc=0
  insmod spi rc=0
  driver on spi0.0: /sys/devices/platform/soc@0/ac0000.geniqup/a90000.spi/spi_master/spi0/spi0.0/driver
  input node: 
  dmesg phase 1:
[  880.459006] [  T20523] novatek-nvt-ts-spi spi0.0: supply vcc not found, using dummy regulator
[  880.459079] [  T20523] novatek-nvt-ts-spi spi0.0: supply iovcc not found, using dummy regulator
[  880.459112] [  T20523] novatek-nvt-ts-spi spi0.0: failed to request reset GPIO: -2
[  880.459116] [  T20523] novatek-nvt-ts-spi spi0.0: probe with driver novatek-nvt-ts-spi failed with error -2
  RESET_ERR_P1=1
  rmmod spi rc=0
  rmmod core rc=0
```

> 「driver on spi0.0」那一行非空只是因为 `readlink -f` 落到父目录 `/sys/devices/.../spi0.0/driver`（我没绑上时它也存在），
> **真正的判据是 `input node:` 空 + `failed to request reset GPIO: -2` + `RESET_ERR_P1=1`**。
> 另外这两行 dummy regulator 正好是「供电不需要改」的真机证据。

### 5.4 phase 2/3/4（optional）—— probe 成功 + input 节点

```console
  insmod core rc=0
  insmod spi rc=0
  driver on spi0.0: /sys/bus/spi/drivers/novatek-nvt-ts-spi
  input node: event4
  capabilities/abs: 261800000000003
  capabilities/key: 400 0 0 0 0 0
  capabilities/ev: b
  modalias: input:b001Cv0000p0000e0000-e0,1,3,k14A,ra0,1,2F,30,35,36,39,mlsfw
  RESET_ERR_P2=0
  dmesg phase 2:
[  882.551321] [  T20463] R61H1796693367p2 begin
[  882.555546] [  T20567] novatek-nvt-ts-spi spi0.0: supply vcc not found, using dummy regulator
[  882.555613] [  T20567] novatek-nvt-ts-spi spi0.0: supply iovcc not found, using dummy regulator
[  882.657703] [  T20567] input: spi0.0 as /devices/platform/soc@0/.../spi0/spi0.0/input/input18
```

- `RESET_ERR_P2=0` + `input: spi0.0 as …/input/input18` ⇒ **probe 成功**（同一 DT、同一硬件，唯一差异 = `_optional`）。
- `capabilities/abs = 0x261800000000003` 解出来 = `ABS_X`, `ABS_Y`, `ABS_TOOL_WIDTH`(bit47),
  `ABS_MT_TOUCH_MAJOR`, **`ABS_MT_POSITION_X`(53), `ABS_MT_POSITION_Y`(54), `ABS_MT_TRACKING_ID`(57)**；
  `capabilities/ev = b` = `EV_SYN|EV_KEY|EV_ABS`，`modalias` 里 `k14A` = `BTN_TOUCH`
  ⇒ 注册的是一个**能上报多指坐标**的触屏节点（`touchscreen-size-x/y` 从 DT 取到 19041×30401，否则 core 会
  `dev_err("touchscreen-size-x and/or -y missing")` 直接失败 —— 这一步没报错，也是「DT 前提齐全」的旁证）。
- 三套 optional 运行（phase 2 / 3 / 4）分别拿到 `input18` / `input21` / `input24`，每次
  `failed to request reset GPIO` 计数 **0**；`/dev/input/` 里对应 event 号同时出现。

**NULL 描述符路径确实被执行了（不是「理论上安全」）**：`nvt_ts_start()` 里的
`gpiod_set_value_cansleep(data->reset_gpio /* = NULL */, 0)` 在 phoc / seatd 打开节点时执行
（phase 3 抓到 `owner of node before open: … seatd … phoc`），`nvt_ts_stop()` 里的 `…(NULL, 1)` 在
`rmmod` 触发 close 时执行；两次都**没有 Oops/WARN**（`dmesg | tail -300 | grep -cE "WARNING|BUG:|Oops|Call trace"` = **0**），
`rmmod` rc=0。

**固件下载链也跑过了（推断，非直读）**：`cat /dev/input/event4` 在 capture 窗口里跑满 20 s
（`cat rc=124` = 只被 `timeout` 杀，`stderr` 空）⇒ evdev `open()` 返回 0 ⇒ `input->open` =
`nvt_ts_start()`（含 `nvt_ts_load_firmware()`）返回 0。动态调试本想把中间步骤也抓下来，
但 `file novatek-nvt-ts-*.c +p` 在 **insmod 之前**下（sites 数 0），phoc 又在注册瞬间就打开了节点，
所以下载过程没留下 `dev_dbg` 行 —— 这是本轮**未覆盖**的一点（见 §7）。

### 5.5 回滚（每次都执行，最后状态干净）

```console
  rmmod novatek_nvt_ts_spi rc=0 ; rmmod novatek_nvt_ts_core rc=0
  echo spi0.0 > /sys/bus/spi/drivers/novatek-nvt36xxx-spi/bind
  driver on spi0.0: /sys/bus/spi/drivers/novatek-nvt36xxx-spi
  novatek modules loaded:            # 空
  built-in input node: /dev/input/event4
--- dmesg tail after rollback
[  894.858224] novatek-nvt36xxx-spi spi0.0: NT36536 hardware cascade=1 strap=02
[  894.858228] novatek-nvt36xxx-spi spi0.0: chip identified: starting firmware download
[  895.044529] novatek-nvt36xxx-spi spi0.0: firmware SRAM transfer complete
[  895.044727] novatek-nvt36xxx-spi spi0.0: cascade auto-copy complete
[  895.045760] novatek-nvt36xxx-spi spi0.0: firmware boot-ready asserted
[  895.057660] novatek-nvt36xxx-spi spi0.0: firmware version 1a.01 event protocol f1 PID 6097
```

最终态（本轮收尾再查一次）：`driver=novatek-nvt36xxx-spi`、`grep -c novatek /proc/modules` = **0**、
`/lib/modules/$(uname -r)/kernel/drivers/input/touchscreen/` 里**没有**任何 novatek 模块
（**没有替换系统模块**，全程只用 `/tmp/r61h/*.ko` 的 `insmod`）。

---

## 6. 注入点击：SKIP（原因如实写）

`device-ctl tap` 走的是设备端 `uinput-touch`，它创建的是**自己的**虚拟输入设备：

```console
[  991.163830] [  T22526] input: elden-virtual-touch as /devices/virtual/input/input25
```

panel 的 evdev（`spi0.0` → `event4`）在整个 capture 窗口里收到 **0 字节**：

```console
  CAPTURE_WINDOW_OPEN 09:31:10
  CAPTURE_WINDOW_CLOSE 09:31:30 cat rc=124 bytes=0 stderr=
```

⇒ **注入的点击永远不落在面板的 evdev 上**（它走 `elden-virtual-touch` → 合成器），
所以任务书里「用 tap 注入一次点击看该节点是否出事件」在原理上不成立，判 **SKIP**。
面板节点的 `ABS_MT_POSITION_X/Y` / `BTN_TOUCH` 变化仍然**只能靠真手指**（归人，T86 §「真机验证」同口径）。

---

## 7. 未覆盖面 / 风险

1. **补丁本体（i2c core）没有在本机 bind 过**：本机触屏是 SPI，`novatek-nvt-ts`（i2c）在这块板上没有匹配设备
   ⇒ 上机证据是「同语义改动 + SPI 传输 + 同一块板」的 A/B（§5.1 已说明），不是「这个 .ko 在这块板上 probe 成功」。
   要补这一格需要一块 i2c 接法的 novatek 板子，或等系列被接受后在本机跑（系列已经带这处改动）。
2. **固件下载的中间步骤没有直读日志**（§5.4 末段）：结论靠「evdev open 成功」推断，没有 `trim ID`/`firmware …PID` 行。
   若要直读，需要在 insmod 之后、phoc 打开之前开动态调试（难对齐），或临时把 phoc 停掉。
3. **真手指坐标/手势**没做（归人）。
4. **`vcc`/`iovcc` optional 化没做**（有意，§2）：若某维护者要求显式处理，需再加一版；依据已备好（dummy regulator 日志）。
5. **一次上机改动都在 `/tmp`**：`/tmp/t86-r61`、`/tmp/t86-r61-am`、`/tmp/nvt-hotplug/tree-v3`（只翻转了一行，已还原为
   `devm_gpiod_get_optional`，md5 `a126f5fe…` 与实验前一致）、设备 `/tmp/r61h/`。

---

## 8. 边界声明

- **不改仓内 DT**：`arch/arm64/boot/dts/**` 本轮零改动（`git status --short` 里没有它）。
- **不投递**：`patches/upstream/nt36536-reset-optional-20261208/` 只是备料；未走 `send-approval`、未发任何邮件。
- **不 `git commit` 主仓、不 push**：主仓工作区里只有未跟踪的新目录/新报告（另有 lane I 的
  `scripts/msg-style-check.py` 改动，属另一条 lane）。
- 设备侧只做「unbind 内建 → insmod /tmp 模块 → rmmod → bind 回内建」，**没有**动分区/槽位/`/lib/modules`；
  adb 侧 `MDX5T…`（他人机）全程未碰。

---

## 9. 自查门

```console
$ bash '.pi/plans/2026-12-08-第六十一轮/gate.sh' --lane h
=== lane h: T86 reset-gpios 可选化
  [ok]   H1 报告在盘
  [ok]   H2 补丁目录在盘
  [ok]   H3 有上机判据
  [ok]   H4 明写不投递
  [ok]   H5 有编译判据

== gate rc=0
```

### 收尾现态（本轮最后一查）

```console
$ md5sum /tmp/nvt-hotplug/tree-v3/drivers/input/touchscreen/novatek-nvt-ts-core.c
a126f5feba9c3a23dc50533ab7a8d634   # = 实验前，A/B 已还原
$ scripts/device-ctl ssh 'readlink -f /sys/bus/spi/devices/spi0.0/driver; grep -c novatek /proc/modules'
/sys/bus/spi/drivers/novatek-nvt36xxx-spi
0
```

## 关联

- `TASKS/next/T86.md`（A/B 两案裁决与 2026-12-03 复核）
- `archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md`、`archive/20261219-reports-old/t86-nt36536-v3-20261203.md`（vendor DTB 取证）
- `archive/20261219-reports-old/nt36536-patch7-hotplug-20261202.md`（热插拔方法与回滚口径）
- `patches/upstream/nt36536-ts-20261201-v5-20261202/`（系列 v5，已发；0002 含同一处 optional 改动）
