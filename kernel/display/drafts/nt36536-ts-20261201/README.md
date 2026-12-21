# NT36536 → 上游：`novatek-nvt-ts` 扩展系列（2026-12-01 起）

> **状态：v4 已实发（2026-12-02T06:14Z，7 封 250，MID `<20261202061414.548247-1..7>`；lore 7/7 在档）**。v3（03:40Z）已转上一版。
> v4 只改 0005：`ABS_MT_TOUCH_MAJOR` 用 `nvt_ts_chip_data.reports_width` 门控（sashiko `[Medium]`，成立）+ `PACKET_SIZE` 109→108
> （sashiko 那条「校验和偏移差一」判**误报**，依据见 `archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md`）。
> 基底 = **torvalds 7.4-rc5**（`fe6ff8d5d675c`）；第 7 枚 no-flash 固件下载按 Konrad 的 (b) 裁决写 = 只 `request_firmware()` + 可选 `firmware-name`，不内置任何 blob。
> 目标不是新写一个 900 行驱动，而是**把 NT36536 接进已被合入的 `novatek-nvt-ts`**——理由与先例见
> `archive/20261219-reports-old/novatek-touch-upstream-prep-20261201.md` §9（standalone `nt36xxx` 系列 2020–2024 共 11 版、2 位作者、4 年，patchwork 全停在 `new`）。

## 0. 为什么是这个形状

| 事实 | 判据 |
|---|---|
| 独立 `nt36xxx` 驱动 4 年 11 版未合 | patchwork `linux-input` `q=nt36xxx` 33 条；v9(2020)/v10(2023)/RFC-RFT(2024) 全 `state=new` |
| 唯一合入的 Novatek 路线 = 扩 `novatek-nvt-ts` | 树内 `drivers/input/touchscreen/novatek-nvt-ts.c` 已有 `nvt_ts_i2c_chip_data` + `novatek,nt36672a-ts`（v6.6 起） |
| 同形状先例（core + 两条总线 shim） | `goodix_berlin_{core,i2c,spi}.c`、`tsc200x-core.c`+`tsc2007_{i2c,spi}.c`、`cyttsp_core.c`+`cyttsp_{i2c,spi}.c`；**树内没有任何驱动在单文件里同时注册两条总线** |
| 面板侧已就位 | `drivers/gpu/drm/panel/panel-novatek-nt36536.c` 的 `of_match` = `csot,pp8807hb1-1` = 本机 `panel0` compatible |

## 1. 已备好的七枚

**现态 = v3（2026-12-02）**：v2 的 sashiko 结论逐条定真伪后修在引入点 —— 0005 补 `linux/bitfield.h`、
把 NT36xxx 记录的偏移改回 0（校验和覆盖前 64 字节）、注册 `ABS_MT_TOUCH_MAJOR`、chip_id 为 0 时先
`input_set_capability()` 再 `touchscreen_parse_properties()`；0007 在 SPI 写回调里把栈上命令拷进 DMA 安全缓冲、
用 `nvt_ts_data.powered` 门控 `nvt_ts_stop()`、改准 cascade 标记描述符的注释、改用 `__free()` 释放。
7 枚 Subject 均为 `[PATCH v3 N/7]`。v2 的东西仍在：0002 的 `dev_set_drvdata(dev, data)` 与胶水层
`i2c_get_match_data()`/`spi_get_device_match_data()`。逐条判定与门禁原文 =
`archive/20261219-reports-old/nt36536-ts-v3-bottriage-20261202.md`（v2 之前的变化见 `archive/20261219-reports-old/nt36536-ts-v2-botfix-20261202.md`）。

**v3b（同日追加，版本号仍是 v3）**：把真机热插拔实测暴露的三处缺陷修进同一批 —— 0003 的 SPI 读改
**单枚全双工 transfer**（地址 + 1 dummy 出、载荷自 `rx+2` 进；原 `spi_write_then_read()` 两段在本板回读 tx 字节）、
0002 的 reset GPIO 改 `devm_gpiod_get_optional()`、0007 的 trim 不匹配补一条 `dev_err`。
供电两路**判定不改代码**（DT 平台 dummy regulator 已使 probe 不失败；依据与两案权衡见
`archive/20261219-reports-old/nt36536-ts-v3b-hardware-fixes-20261202.md`）。六道门全部重跑，原始日志在 `logs/v3b-gates-20261202/`。

**v3c（同日追加，版本号仍是 v3）**：v3b 之后真机还剩最后一处缺口 —— probe/trim/级联选通都过，下载链却停在
`auto-copy timed out, status 56`（7 次 open 全同）。根因 = 容器里的「长度」字是**末字节的文件偏移**（不是字节数），
0007 的 `nvt_ts_fw_write_partition()` 因此少灌最后 1 字节（判据 = 两个头描述符的载荷都恰好等于 `limit`、DLM 的
SRAM 末尾 `0x1158c0` 逐字出现在镜像 0xf0 处）。修法 = 同一处 `partition->size + 1` + 一段注释；**不在 parse 归一**
（这个字还要写进 ILM/DLM 长度寄存器，且在跑的原厂驱动逐字节就是这么做的）。修后真机自证 = evdev 打开即走完
下载链到 `firmware 1a.01 event protocol f1 PID 6097`，25 s 窗口内抓到 5112 字节事件流（**真触点判定仍归手指**）；
报告 = `archive/20261219-reports-old/nt36536-ts-v3c-partition-length-20261202.md`，六道门原始日志 = `logs/v3c-gates-20261202/`。

**v4（2026-12-02 13:0x，v3 发出后的机器人评审）**：sashiko 在 v3 线程给 2 条 `[Medium]` —— ①「校验和偏移差一」
判**误报**（在跑的本地驱动 `novatek-nvt36xxx-spi.c:640-644` = `sum(data[1..64])` 对 `data[65]`，换成报告坐标即
`sum(buf[0..63])` 对 `buf[64]`，与 v3 逐字节等价；只把 `PACKET_SIZE` 109→108 对齐真实报文长度，109 是本地缓冲
（含永不参与的空位）的长度）；②「`ABS_MT_TOUCH_MAJOR` 无条件注册」判**成立**，新增 `nvt_ts_chip_data.reports_width`，
只有 NT36536 置 `true`。7 枚 Subject 升 `v4`，其余件 diffs 逐字未变；六道门 + `dt_binding_check` 全绿，
新指纹 `eaa22831…`。报告 = `archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md`。

| # | 文件 | 内容 | 门禁 |
|---|---|---|---|
| 1/ | `0001-Input-novatek-nvt-ts-add-transport-ops-abstraction.patch` | 把寄存器读抽成 `struct nvt_ts_bus_ops`；`nvt_ts_data` 存 `dev`/`irq`/`bus_ops`；IRQ、open/close、PM 不再回摸 `i2c_client`。**对现有 I2C 设备零行为变化** | 7.4-rc5 上 `git apply --check` rc=0；arm64 `W=1` 编译 **0 warning**；`checkpatch --strict` **0E/0W** |
| 2/ | `0002-Input-novatek-nvt-ts-split-bus-independent-core-out.patch` | 拆 `novatek-nvt-ts-core.c`（参数解析/解码/开关/PM）+ `novatek-nvt-ts-i2c.c`（i2c 读 + probe + ids + `module_i2c_driver`）+ `novatek-nvt-ts.h`；模块名仍是 `novatek-nvt-ts.ko`（同一 Kconfig 符号，`novatek-nvt-ts-y := …`）；MAINTAINERS 文件模式改 `novatek-nvt-ts*` | 同上（apply 2/2 rc=0；core+i2c 编译 0 warning；checkpatch 0E/1W=MAINTAINERS 提示，已用 MAINTAINERS 改动回应） |
| 3/ | `0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch` | `novatek-nvt-ts-spi.c`（**单枚全双工 `spi_transfer`**：地址字节 + 1 dummy 出、载荷自 `rx+2` 进）+ 隐藏 Kconfig `TOUCHSCREEN_NOVATEK_NVT_TS_CORE` + 新 `TOUCHSCREEN_NOVATEK_NVT_TS_SPI`；core 用 `EXPORT_SYMBOL_GPL` 导出 `nvt_ts_probe`/PM/两颗 chip data；模块拆成 `novatek-nvt-ts-core.ko` / `novatek-nvt-ts.ko`（I2C，名字不变）/ `novatek-nvt-ts-spi.ko` | 空树上 apply rc=0；三个模块 `CC/LD` **0 warning**（`W=1`），modpost 无我们符号的 undefined（`nm -u` 里 5 个 `nvt_*` 全部由 core 导出）；`checkpatch` 0E/1W（新文件 ⇒ MAINTAINERS 提示，模式 `novatek-nvt-ts*` 已覆盖） |
| 4/ | `0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch` | binding 增 `$ref: /schemas/spi/spi-peripheral-props.yaml#` + 一个 SPI 例子（compatible 不变：总线由父节点决定） | `make dt_binding_check DT_SCHEMA_FILES=…` **rc=0**（`DTEX`/`DTC` 全过，无 warn）；`checkpatch` 0E/0W |

| 5/ | `0005-Input-novatek-nvt-ts-add-NT36536-packet-decoding.patch` | `chip_data` 扩成 `{chip_id, max_touches, report_touches}`；NT11205 解码挪进 `nvt_ts_report_nt11205()`；新增 NT36xxx 解码（108 B 载荷 + 校验字节、记录从 offset 1、16 位大端、b[5]=width）与包补码校验；参数块读取改为「chip_id 为 0 就不读」（NT36536 几何走 DT、槽位数走 chip data）；IRQ 触发类型无参数块时取 DT 的 `interrupts` 类型 | apply rc=0；三模块 `W=1` **0 warning**；`checkpatch --strict` **0E/0W** |
| 6/ | `0006-dt-bindings-input-novatek-nvt-ts-add-the-NT36536-com.patch` | binding 的 `compatible` 枚举加 `novatek,nt36536-ts` | `dt_binding_check` **rc=0**；`checkpatch` **0E/0W** |
| 7/ | `0007-Input-novatek-nvt-ts-add-no-flash-firmware-download.patch` | core 里加固件下载机（识别 silicon → bootloader 复位 → CRC bank → 15 KiB 分块灌 SRAM → BOOT_RDY → reset-state/fwinfo 轮询，4 分区）；`bus_ops` 加可选 `.write`；`firmware-name` 作为**可选**属性（缺省 = 不下载、不报错）；`select FW_LOADER`；binding 的 `firmware-name` | 空树上 apply rc=0；三模块 `W=1` **0 warning**；`dt_binding_check` **rc=0**；`checkpatch --strict` **0E/1W**（W = 「binding 应与驱动分两枚」，6 行属性声明；若要消除可拆成 0008） |

**复现命令（在 7.4-rc5 的空 worktree 里跑过）**

```bash
git worktree add /tmp/nvt-check fe6ff8d5d675c
cd /tmp/nvt-check
for p in <系列目录>/000[0-9]-*.patch; do git apply --check "$p" && git apply "$p"; done   # 7/7 OK
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
./scripts/config -m TOUCHSCREEN_NOVATEK_NVT_TS -m TOUCHSCREEN_NOVATEK_NVT_TS_SPI
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- include/config/auto.conf   # ⚠ 必须显式同步：只跑 olddefconfig 时 auto.conf 可能滞后（本轮踩过，导致 core/spi 不进 obj-m）
make -j18 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- modules_prepare
make -j18 W=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- M=drivers/input/touchscreen KBUILD_MODPOST_WARN=1 modules
#   → CC core / CC i2c / CC spi / LD ×3 全绿（KBUILD_MODPOST_WARN 只压掉「基底内核没编过」的无关告警）
make -j18 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml
```

## 2. 还没做

| # | 内容 | 关键点 |
|---|---|---|
| — | 上机验证第 7 枚（**唯一未做的一步**） | 门禁全绿不等于能跑；方案见下。固件 blob **不随系列分发**（(b)：由用户/发行版自备，DT 里给 `firmware-name`）；`linux-firmware` 的 `WHENCE` 里今天没有任何触屏固件 |

### 第 7 枚的上机验证方案（现在能想到的，写下来免得临时抓瞎）

本机 DT 现在绑的是**独立驱动** `novatek,nt36536-ts` → `novatek-nvt36xxx-spi`（926 行，在跑）。两者**不能同时绑定同一个 DT 节点**，所以验证只能：
1. 在 `build/daily` 里把 DT 的 `compatible` 换成 `novatek,nt36536-ts` + 让新驱动（`_SPI` 模块）编译进内核；
2. 老驱动从 `Kconfig` 关掉（`CONFIG_TOUCHSCREEN_NOVATEK_NVT36XXX_SPI=n`），避免抢同一个节点；
3. 上机判据 = `dmesg` 出现 firmware download 完成 + **`evtest` 有真实触点**（不是「probe 成功」）；
4. 回滚 = 换回老 compatible + 重新部署（RAM 起新核，先部署整套 `/lib/modules/<UTS>`）。


## 3. 投递前必过的门（与 aw88461 系列同口径）

1. `SEND.sh`（默认 dry-run）静态检查：件数/Subject 编号/收件人/keyring 未锁（`PITFALLS #803`）。
2. 每枚都要在**空 7.4-rc5 worktree** 上 `git apply --check` + arm64 `W=1` 编译 + `checkpatch --strict`。
3. 改 `Documentation/devicetree/bindings/**` 的那枚必须跑 `make dt_binding_check`（本仓 `build/daily` 已有流程）。
4. 正文按 `AGENTS.md`（2026-11-27 起）：**AI 披露行 + 每条论断附可复现证据 + 逐条回应**。
5. 收件人：`linux-input@vger.kernel.org`；Cc `Hans de Goede <hansg@kernel.org>`（maintainer）、`phone-devel@vger.kernel.org`、
   以及 **George Chan** 与 **Konrad Dybcio / AngeloGioacchino Del Regno**（若用到他们 2024/2023 系列的 SPI/固件思路，必须 Cc 并写明来源）。

## 4. 现状指针

- 可行性/先例审计：`archive/20261219-reports-old/novatek-touch-upstream-prep-20261201.md`
- 台账行：`TASKS/UPSTREAM.md` G-E3
- 本机在跑的完整实现（926 行，含固件下载）：`build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c`
- 工作树（本轮用过，可复跑）：`wt/nt36536-20261201`（detached @ `fe6ff8d5d675c`，两个 commit：`5dc14345df674`、`5886c33fede43`）

### ★2026-12-02 更正（实测）：上机方案缺一条 DT 前提，且本机当前 probe 不起来

上面「第 7 枚的上机验证方案」只写了「换 compatible + 关老驱动 Kconfig」，**漏了 DT 前提**。
热插拔实测（vermagic 与在机内核一致的模块，`热插拔验证报告（`reports/` 下 `nt36536-patch7-hotplug` 前缀，lane 完成后落盘）`）：

```
novatek-nvt-ts-spi spi0.0: failed to request reset GPIO: -2
probe with driver novatek-nvt-ts-spi failed with error -2
```

根因：本系列 core 的 `nvt_ts_probe()` **强制** `devm_gpiod_get(dev, "reset", …)`，而本板 `touchscreen@0`
既无 `reset-gpios` 也无 `vcc`/`iovcc`；本机复位走 `pinctrl-0/1`（`touch_active`/`touch_sleep`）+ panel follower
（旧内建驱动 `novatek-nvt36xxx-spi.c` 就是这么做的）。

⇒ 上机前必须先解决「DT 补 `reset-gpios`+供电」或「驱动把 reset 做成 optional」二选一，见 `TASKS/next/T86.md`。

**已处置（v3b，2026-12-02）**：选了「驱动端 optional」——0002 的 reset GPIO 现在走 `devm_gpiod_get_optional()`
（binding 里 `reset-gpios` 本就不在 `required`；本板无该线，复位走带内 `0x7fff80←0x5a` + `0x1fb43e←0x69`，
取证 = `archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md`）。供电两路**未改**：`devm_regulator_bulk_get()`
在有 OF 的平台上缺 supply 会拿到 dummy regulator（`regulator/core.c` 的 `have_full_constraints()` 路径）
⇒ probe 本来就不失败，真机上那句 `-2` 确实是 reset GPIO 那行报的。
