# H02 4/4

**2/2 目标进入各自 `built-in.a`，3 个实体接口已列出，硬件未上机。** 4 项只计主机适配；不是整机或真机签收。特别注意：AW86937 **校验并装入 RAM 表，但 FF 实际走 CONT**，不能把第 4 条波形、回落串或成功上传当成实振。

- RUN `elden-20261230T044140Z`，2026-12-30 04:46–05:06 UTC。项目 HEAD `6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5`，内核 BASE `38d060ca77529cafec597c5858bb937b4a774b27`，父 `8e6c3adc3a617e5bc13163945af4cbece30ee0f3`，含 v3；无新提交。`T=kernel/cache/trees/active/daily-elden-20261230T044140Z-H02`，独立租约保留。`T:行号` 指 [decisions.tsv](decisions.tsv) 同行 path 的移植后源码。
- `include/config/kernel.release` 实读 `7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty`，仅本卡目标构建，继承配置标签，**非候选身份**。boot SHA：未打包；boot_id：禁止接触设备，未上机。未分配 vk。
- 下表为相对本目录的证据及 SHA-256 前 12 位，全文在 [evidence.sha256](evidence.sha256)（自身 `e46e51e046c15dfc9a65f43c3fcc5f93b8164b6a1f86f8b4e2c1dc2cbc451910`）。[raw.tsv](raw.tsv) `29bd5612496b` 对应 7 份原始日志的仓根相对路径、UTC 时间、大小和 SHA-256。`.gitignore` 排除 `.log`、`.fragment`，故另留同内容 `build.txt`、`config.cfg`，未改忽略规则。

## 主机判据

| 项 | 输入 → 命令与退出码 | 实测 / 阈值 | 证据（SHA 前缀） |
|---|---|---|---|
| 1 路径及可重放性 | H00 source/owners/additional 与 replay；`sha256sum -c`、`tree-lease.sh take`、比 HEAD 和 clean、按路径 `git apply --check` / `apply --include=…`，均 0。导出跟踪件 `git diff --binary --full-index` 0，新文件 `--no-index /dev/null path` 1 表示有差异。独立复验见下。 | 6/6 原始路径，0019 同一绑定 1/1；2/2 补丁，隔离 BASE 子集逐文件重放与构建树 6/6 哈希一致，0 越权路径、0 代签、0 重叠 v3。 | [preflight](preflight.txt) `e20fdc389c7d`、[apply](apply.txt) `4b39e59f70e5`、[decisions](decisions.tsv) `5993cca7c139`、[series](series.tsv) `b555f96b8c43`、[隔离重放](replay-isolated.txt) `f39a3c9aec50` |
| 2 触屏内建 | 锁定种子配置（14 个要求值原已为 y），严格槽入口 `olddefconfig` 首次 1、修正入口后 0；`check-abi-config.sh "$T/.config"` 0；`W=1 drivers/input/touchscreen/novatek-nvt36xxx-spi.o drivers/input/misc/aw86927.o` 0，再编两子目录 0。 | `CONFIG_TOUCHSCREEN_NOVATEK_NVT36XXX_SPI=y`，.o 从无到 **23664 B**，SHA `591c668592d90c7fb9d26e45d9da6f2927f42e61ce6c49d1994bea293fe7f557`；归档 1/1，非 `-DMODULE`，`.initcall6.init`、AArch64 BTI/PAC、probe、固件、IRQ、panel follower、MT 符号齐。 | [配置](config.fragment) `516949953a73`、[build.log](build.log#L120) `79b1031b297f`（[文本](build.txt#L268)）、[验证](verify.txt) `f2492cbc72f5` |
| 3 马达内建及芯片路径 | 同次 W=1 `.o` 和目录构建 0；`bash "$E/verify.sh"` 0（实际执行 ar/readelf/nm/strings + 配置和路径断言）。 | `CONFIG_INPUT_AW86927=y`，.o 从无到 **25872 B**，SHA `6122c44b170fe70a4cddd61a6deb10ffab73cd0b48c55194c522b4dc54ca99c3`；归档 1/1，非模块、BTI/PAC、硬件 IRQ、固件、regmap_noinc 读写、memless FF。两配置文件各 14/14，BTI_KERNEL、Rust Binder、GENI、GPI、面板均 y；ABI 27/27，成功三段编译新增诊断 0。 | [build](build.txt#L277) `79b1031b297f`、[核验脚本](verify.sh) `bf3e3dff19e2`、[核验读回](verify.txt) `f2492cbc72f5` |
| 4 板级需求、固件和接口 | 0001 板级只读、0019 仅绑定；`dt-doc-validate` 两 YAML 0；H00 RD 的 `gzip -dc`、`cpio` 清单和流式 SHA 0，`bash "$E/firmware-check.sh"` 0，模拟 schema 子条件另列。 | 触屏和两路 I²C 地址 3/3，各列匹配、固件、预期接口及排除条件；RD 2/2 名称各 1 份，头、几何和选中索引满足源码约束。 | [bindings](bindings.txt) `0dfebb5d65cf`、[dt-needs](dt-needs.tsv) `0d59a66463d1`、[input](input.tsv) `2deffbefcd66`、[固件脚本](firmware-check.sh) `78c960eea890`、[RD 读回](rd-check.txt) `57e6bc32ea6c` |

## 关键差异及后续判据

- **SPI 与面板不同**。`novatek-nvt36xxx-spi.c:189–257,285–405,473–634,695–790,832–923`：SPI4 CS0，10 MHz，GPIO162 下降沿，GPIO98 属 DSI `panel0`，不是触屏 reset；`0x7fff80←0x5a` 工程复位、`0x1fb43e←0x69` 引导复位，初次 trim `15 ** ** 23 65 03`。`panel` 引用触发 DRM follower，prepared 排工作，default pinctrl → request_firmware → 分区/CRC 寄存器、级联 DMA（最多 200 次）和复位状态（最多 100 次）→ 版本互补与 PID `6097`；仅固件就绪且输入已打开才使能 IRQ。unpreparing 取消工作、关 IRQ、释放 10 槽、清加载标志、选 sleep，下一次 prepared 重载。**无独立系统休眠回调**，依赖面板切换；异步上传失败时仅枚举 `NVTCapacitiveTouchScreen` 不能证明可用。D02 需实际五点各两次、双指两槽、滑动和灭亮后复验。
- **AW86937 两路**。`aw86927.c:330–365,447–541,770–863,952–1215`：5a 左 reset127/IRQ99，5b 右 reset119/IRQ95；低有效硬复位、软件复位 `0xaa`，读 `0x57/58` 大端，声明 937 却非 `0x9370` 则 `-ENODEV`。清锁存再申请 threaded IRQ；强制外部固件、范围/总和/索引/边界检查，16 B 分块写回读，错配 `-EILSEQ`，成功才打印 `AW86937: SRAM verified (index 4), FF uses continuous mode` 并继续注册。FF 非零只启 CONT（固定驱动参数，不承诺幅度线性），零走 STOP+GO 并等 standby；休眠门控请求、取消工作并停播，失败返回错误，恢复仅开门，不重传 RAM；关机禁工作并断言 reset。**保留原 927/938 RAM 播放和参考码**，不把 0006 的 937 板级 CONT 参数推广到 938。D03 必须沿同名 `aw86927-haptics` 各自 I²C 父链分开短振各两次；D08 复核唤醒后两路。驱动未填马达 input bustype，不强制 `BUS_I2C`，不写死 event 编号。
- **固件版本边界**。RD SHA `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e`。`novatek_ts_csot_3k_fw.bin` 253952 B，级联 4 分区（130092/88256/256/256 B，长度字 +1）。`awinic/y700-gen4-haptic.bin` 5881 B，`6413c0c0…`，sum16 `0x2147`、14 项，第 4 条 `0xba1..0xfd2`，整体末端开区间 `0x1ef5 ≤ 0x2000`。**不同于** `device/versions/firmware-manifest.tsv:10` 同名 429 B `7f81d4b1…`。未改固件，清单不代表当前根文件系统，早期与切根后实际加载哪份未证实，D00/D03 分开核对。主机仅复核容器数字字段，未验证硬件 CRC、RAM 或物理效果。

## 失败现场、命令和恢复读回

1. 04:50:58 首次 strict `olddefconfig` rc=1，在编译前停止，种子 SHA 不变。旧入口按 `--quiet` 空回执误判；父会话调整 `env-build.sh` 后，核对本人死 PID 及 owner，**只按精确 ID** drop、读回 0，再按同一入口构建。[slot.txt](slot.txt) `5250fbf3cb93`；[build.txt:1–119](build.txt#L1) 保留两次退出码。最终本 owner 构建槽 0；树不释放。
2. 初次额外复验 `git -C "$W/replay" apply` 在项目子目录静默跳过 6 路径，文件集合断言 rc=1，**不算通过**；[初测](replay.txt) `310b491cf87f`、[诊断](replay-diagnosis.txt) `398c41d42481`。保留现场，另在 `$W/replay-isolated` 空目录 `git init -q`（无提交/暂存），以 `git -C "$T" show "$BASE:$path"` 仅放 4 个既有文件；相同两枚 `apply --verbose --check --whitespace=error-all`、实际 apply、T 反查均 0，再核 4 既有 + 2 新文件哈希。父会话仍须在完整树重放。`apply.txt` 和初测日志显示仓根相对补丁名；用 `git -C` 复核时传绝对 `"$PWD/$path"`。
3. 本卡只改 `series.tsv` 指向的两枚补丁、本目录证据、授权的临时件及独立 T（6 路径见 `decisions.tsv`，另有忽略的配置/生成物）；未改共享 DTS/dtsi、发行配置、公共台账或 `accepted.tsv`，未暂存/签名/提交。无设备操作，无设备恢复读回项。未做：整机链接/DTB 与模块、QEMU、设备探测和部署；SKIP：主机必测 0；模拟：仅 10/10 schema 子条件正反例，未创建虚拟输入；物理观察：0，未上机、未部署。H08 合并 12 项需求，B01/B02 核同树成品，D02/D03/D08 再核实际功能。

复核（仓根，树保留期，非构建命令；构建原命令见 `build.txt:21,32,125,289`）：

```bash
export RUN=elden-20261230T044140Z TASK=H02
set -euo pipefail
E="$PWD/kernel/build/reports/artifacts/daily-$RUN/$TASK"
(cd "$E" && sha256sum -c evidence.sha256)
awk -F'\t' 'NR>1 {print $3"  "$2}' "$E/series.tsv" | sha256sum -c -
awk -F'\t' 'NR>1 {print $4"  "$2}' "$E/raw.tsv" | sha256sum -c -
bash "$E/verify.sh"
bash "$E/firmware-check.sh"
```
