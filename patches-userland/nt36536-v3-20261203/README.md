# nt36536-ts **v6** 草案（T86 lane，2026-12-03，**未投递**）

> **一句话** = 三处真机缺口（reset 强制 / SPI 读帧 / `fw_identify` 静默）**已经全在已发的 v5 里**，
> 本版**不改一行代码**：只把 7 枚 Subject `v5 → v6`，并把 0003、0007 changelog 里把 SPI 读帧修法
> 归因到 `spi_write_then_read()`（本地 shim 形状，列表上从未对应到代码）的描述改准。
> 全量取证 + 判定 + 上机判据 = **`archive/20261219-reports-old/t86-nt36536-v3-20261203.md`**（本目录只是投递件与日志）。

## 与上一代的关系

| 目录 | 状态 |
|---|---|
| `patches/upstream/nt36536-ts-20261201/` | **v4 已发审计件**（含 `SEND.sh`、`logs/sent-*`、v3b/v3c 门禁日志）；不动 |
| `patches/upstream/nt36536-ts-20261201-v5-20261202/` | **v5 已发**（2026-12-02T09:10Z，7/7 `Result: 250`，MID `<20261202091015.4003538-1..7>`）；不动 |
| **本目录** | **v6 草案**，7 枚 diff 与 v5 **逐字节相同**（`diff` 行数 0 × 7），只差 Subject 版本段 + 0003/0007 的 changelog |

## 文件

| 文件 | 说明 |
|---|---|
| `000{1..7}-*.patch` | = v5 同名七枚，Subject 段 `v5 → v6`；0003/0007 各新增一段 `Changes in v6:` 并删掉那条描述未发布形状的 `Changes in v3:` 条目 |
| `evidence/spi-read-frame.md` | SPI 读帧取证：系列（落树后行号 `:39/:42/:44/:46`）vs 本机在跑驱动（`:92-110`）的逐字节等价关系 + `spi_write_then_read()` 只存在于 v2 的反证 |
| `evidence/reset-power-forensics.md` | `reset-gpios` / `vcc` / `iovcc` 的真值读数（本机 `/sys/firmware/fdt` + 原厂 `dtbo_a` entry 51 + `__fixups__` 全集 + `pinctrl` debugfs 引脚归属） |
| `dt/touchscreen-node-elden.dtsi.fragment` | **A 案（板 DT 补全）候选片段 = 不采用，仅存档**；三条无证据属性显式注释掉 |
| `logs/apply-check.log` | G1 逐枚 `git apply --check`（累积）7/7 rc=0 |
| `logs/am-check.log` | G1b `git am` 7/7 `[ok]` + 落树 tree hash + 四个驱动文件 md5（与 v3c 上机那份逐字节对比）|
| `logs/checkpatch-strict.log` | `checkpatch.pl --no-tree --strict`：0E；已知 2 W（0003 MAINTAINERS、0007 binding 分枚）与 v4/v5 同位同因 |
| `logs/msg-style.log` | `scripts/msg-style-check.py`：7/7 OK，`VERDICT: GREEN` |
| `logs/modules-arm64-w1.log` | arm64 `W=1` 编译三枚 `.o`：rc=0、`warning:` 计数 0 |
| `logs/dtbcheck.log` | `dt_binding_check DT_SCHEMA_FILES=…/novatek,nvt-ts.yaml`：rc=0 |
| `logs/preflight-receipt.txt` | `send-preflight.sh` receipt 副本（`VERDICT: OK`，`PREFLIGHT_OK … 20261203T052452Z`） |
| `logs/v5-to-v6.diff` | 七枚逐字差量（每枚头部标 `code-section diff lines: 0`）|

## 门禁复跑（基线 = torvalds 7.4-rc5 `fe6ff8d5d675c`）

`send-preflight.sh` 需要一个**可解析的基线 tag**，而 `~/elden-cache/src/geekidos-linux` 此前没有 rc5 的
tag ⇒ 本轮在该 commit 上打了轻量 tag **`t86-7.4-rc5`**（只加 tag，未改该仓任何文件）。

```bash
scripts/send-preflight.sh --name nt36536-ts-20261201-v6-20261203 \
        --series patches-userland/nt36536-v3-20261203 --base t86-7.4-rc5
# → VERDICT: OK（G1/G2/G3/G5 逐枚 [ok]；G6 [warn] = 本目录无 SEND.sh，订阅门未判定，同 v5 目录）
```

## 要发本版时（**本轮未发**，需父代理 + 用户二次核对）

```bash
scripts/send-approval.sh --request --series patches-userland/nt36536-v3-20261203   # 生成待发摘要给用户
scripts/send-approval.sh --approve --by <user> --series patches-userland/nt36536-v3-20261203
```

本目录**没有** `SEND.sh`：v5 目录里那支的 `SERIES` 是目录 basename，直接复制会指向旧代次/旧批准指纹。

## 若判「不发 v6」

也成立：本目录退化为「v5 的复核件 + T86 取证件」，报告 §1–§3 的取证与判定不依赖是否投递 v6。
