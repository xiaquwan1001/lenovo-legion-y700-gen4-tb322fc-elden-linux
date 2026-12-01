# NT36536 → 上游：`novatek-nvt-ts` 扩展系列（2026-12-01 起）

> **状态：未投递**（已备 **4/5 枚**，全部在空 7.4-rc5 树上验过）。基底 = **torvalds 7.4-rc5**（`fe6ff8d5d675c`）。
> 目标不是新写一个 900 行驱动，而是**把 NT36536 接进已被合入的 `novatek-nvt-ts`**——理由与先例见
> `reports/novatek-touch-upstream-prep-20261201.md` §9（standalone `nt36xxx` 系列 2020–2024 共 11 版、2 位作者、4 年，patchwork 全停在 `new`）。

## 0. 为什么是这个形状

| 事实 | 判据 |
|---|---|
| 独立 `nt36xxx` 驱动 4 年 11 版未合 | patchwork `linux-input` `q=nt36xxx` 33 条；v9(2020)/v10(2023)/RFC-RFT(2024) 全 `state=new` |
| 唯一合入的 Novatek 路线 = 扩 `novatek-nvt-ts` | 树内 `drivers/input/touchscreen/novatek-nvt-ts.c` 已有 `nvt_ts_i2c_chip_data` + `novatek,nt36672a-ts`（v6.6 起） |
| 同形状先例（core + 两条总线 shim） | `goodix_berlin_{core,i2c,spi}.c`、`tsc200x-core.c`+`tsc2007_{i2c,spi}.c`、`cyttsp_core.c`+`cyttsp_{i2c,spi}.c`；**树内没有任何驱动在单文件里同时注册两条总线** |
| 面板侧已就位 | `drivers/gpu/drm/panel/panel-novatek-nt36536.c` 的 `of_match` = `csot,pp8807hb1-1` = 本机 `panel0` compatible |

## 1. 已备好的四枚

| # | 文件 | 内容 | 门禁 |
|---|---|---|---|
| 1/ | `0001-Input-novatek-nvt-ts-add-transport-ops-abstraction.patch` | 把寄存器读抽成 `struct nvt_ts_bus_ops`；`nvt_ts_data` 存 `dev`/`irq`/`bus_ops`；IRQ、open/close、PM 不再回摸 `i2c_client`。**对现有 I2C 设备零行为变化** | 7.4-rc5 上 `git apply --check` rc=0；arm64 `W=1` 编译 **0 warning**；`checkpatch --strict` **0E/0W** |
| 2/ | `0002-Input-novatek-nvt-ts-split-bus-independent-core-out.patch` | 拆 `novatek-nvt-ts-core.c`（参数解析/解码/开关/PM）+ `novatek-nvt-ts-i2c.c`（i2c 读 + probe + ids + `module_i2c_driver`）+ `novatek-nvt-ts.h`；模块名仍是 `novatek-nvt-ts.ko`（同一 Kconfig 符号，`novatek-nvt-ts-y := …`）；MAINTAINERS 文件模式改 `novatek-nvt-ts*` | 同上（apply 2/2 rc=0；core+i2c 编译 0 warning；checkpatch 0E/1W=MAINTAINERS 提示，已用 MAINTAINERS 改动回应） |
| 3/ | `0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch` | `novatek-nvt-ts-spi.c`（`spi_write_then_read()` 一条 message：地址字节 + 1 dummy + 载荷）+ 隐藏 Kconfig `TOUCHSCREEN_NOVATEK_NVT_TS_CORE` + 新 `TOUCHSCREEN_NOVATEK_NVT_TS_SPI`；core 用 `EXPORT_SYMBOL_GPL` 导出 `nvt_ts_probe`/PM/两颗 chip data；模块拆成 `novatek-nvt-ts-core.ko` / `novatek-nvt-ts.ko`（I2C，名字不变）/ `novatek-nvt-ts-spi.ko` | 空树上 apply rc=0；三个模块 `CC/LD` **0 warning**（`W=1`），modpost 无我们符号的 undefined（`nm -u` 里 5 个 `nvt_*` 全部由 core 导出）；`checkpatch` 0E/1W（新文件 ⇒ MAINTAINERS 提示，模式 `novatek-nvt-ts*` 已覆盖） |
| 4/ | `0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch` | binding 增 `$ref: /schemas/spi/spi-peripheral-props.yaml#` + 一个 SPI 例子（compatible 不变：总线由父节点决定） | `make dt_binding_check DT_SCHEMA_FILES=…` **rc=0**（`DTEX`/`DTC` 全过，无 warn）；`checkpatch` 0E/0W |

**复现命令（在 7.4-rc5 的空 worktree 里跑过）**

```bash
git worktree add /tmp/nvt-check fe6ff8d5d675c
cd /tmp/nvt-check
for p in <系列目录>/000[0-9]-*.patch; do git apply --check "$p" && git apply "$p"; done   # 4/4 OK
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
./scripts/config -m TOUCHSCREEN_NOVATEK_NVT_TS -m TOUCHSCREEN_NOVATEK_NVT_TS_SPI
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- include/config/auto.conf   # ⚠ 必须显式同步：只跑 olddefconfig 时 auto.conf 可能滞后（本轮踩过，导致 core/spi 不进 obj-m）
make -j18 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- modules_prepare
make -j18 W=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- M=drivers/input/touchscreen KBUILD_MODPOST_WARN=1 modules
#   → CC core / CC i2c / CC spi / LD ×3 全绿（KBUILD_MODPOST_WARN 只压掉「基底内核没编过」的无关告警）
make -j18 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml
```

## 2. 还没做（按顺序）

| # | 内容 | 关键点 |
|---|---|---|
| 4/（原 5） | NT36536 chip 变体：`novatek,nt36536-ts` + `chip_data` 加解码/校验分叉（16 位大端坐标 + 65 字节补码） | 与 NT11205「12 位拆半字节、无校验」不同；本机实现 = `build/daily/…/novatek-nvt36xxx-spi.c` 的 60 行解码。**投这一枚时必须同时上机验证 SPI 帧**（本机现在跑的是独立驱动 `novatek-nvt36xxx-spi`，两者不能同时绑同一个 DT 节点） |
| 5/（原 5） | no-flash 固件下载（4 分区 + CRC bank + DMA 等待 + boot-ready 轮询，≈417 行） | **卡在固件可再分发性**（`linux-firmware` 的 `WHENCE` 里今天没有任何触屏固件），见报告 §5.1 |

## 3. 投递前必过的门（与 aw88461 系列同口径）

1. `SEND.sh`（默认 dry-run）静态检查：件数/Subject 编号/收件人/keyring 未锁（`PITFALLS #803`）。
2. 每枚都要在**空 7.4-rc5 worktree** 上 `git apply --check` + arm64 `W=1` 编译 + `checkpatch --strict`。
3. 改 `Documentation/devicetree/bindings/**` 的那枚必须跑 `make dt_binding_check`（本仓 `build/daily` 已有流程）。
4. 正文按 `AGENTS.md`（2026-11-27 起）：**AI 披露行 + 每条论断附可复现证据 + 逐条回应**。
5. 收件人：`linux-input@vger.kernel.org`；Cc `Hans de Goede <hansg@kernel.org>`（maintainer）、`phone-devel@vger.kernel.org`、
   以及 **George Chan** 与 **Konrad Dybcio / AngeloGioacchino Del Regno**（若用到他们 2024/2023 系列的 SPI/固件思路，必须 Cc 并写明来源）。

## 4. 现状指针

- 可行性/先例审计：`reports/novatek-touch-upstream-prep-20261201.md`
- 台账行：`TASKS/UPSTREAM.md` G-E3
- 本机在跑的完整实现（926 行，含固件下载）：`build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c`
- 工作树（本轮用过，可复跑）：`wt/nt36536-20261201`（detached @ `fe6ff8d5d675c`，两个 commit：`5dc14345df674`、`5886c33fede43`）
