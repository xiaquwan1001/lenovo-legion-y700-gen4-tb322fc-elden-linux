# elden 板 DTS 2/2：`&i2c10` 前移到 `&qupv3_2` 之前（**待下次重发时带上，不单独发版**）

> 触发 = sashiko 对 v10 2/2 的 `[Low]`（key `35fbbdce615295a4`）：
> 新增的 phandle 节点块不是字母序（`&i2c10` 排在 `&qupv3_2` 之后）。
> 本目录**不是新版本**：只有一个 drop-in 替换件，等 v10 之后**因实质改动重发**时带上。

## 文件

| 文件 | 说明 |
|---|---|
| `v10-0002-arm64-dts-qcom-sm8750-lenovo-elden-add-Lenovo-Legion-Y700-Gen4.patch` | = `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0002-…` 原文，只把 `&qupv3_2` 四行块整体移到 `&i2c10` 块**之后** |

改后新增节点顺序 = `&gpi_dma2` → `&i2c10` → `&qupv3_2` → `&tlmm`（全字母序）；
hunk `@@ -0,0 +1,136 @@` 行数不变（纯移动），Makefile hunk 不动。

## 为什么不动 v10 原件

`archive/topics/patches-upstream/elden-dts-v10-20261126/` 带 `SHA256SUMS` 与 `SENT.md`，是**已投审计件**；
改它会让投递指纹与 lore 归档对不上。同理不动 `patches/upstream/board-dts-single-20261113-sent-20261117/`
（那是更早的 v7 已投件，与本条不是同一代）。

## 门禁（本轮实跑）

| 门 | 结果 |
|---|---|
| `git apply --check`（v7.4-rc3 `aebb72744764`，= v10 基线） | rc=0；原文同样 rc=0 |
| 只编译该板 dtb（`make -j8 ARCH=arm64 … qcom/sm8750-lenovo-elden.dtb`） | rc=0，`DTC` 无新增 warning（存量 warning 与原文逐条相同） |
| dtb 二进制 | **与原文逐字节相同** `499fd5914d291c0ba2b698504683a0d4d64ffe005150d486dbf913ae6e5c68a0`（两处 `&`-引用落到的节点本就存在于 `sm8750.dtsi`，DTS 里的引用顺序不改变输出树） |
| checkpatch `--strict --no-signoff` | **0E/1W**（唯一 W = `MAINTAINERS` 提示，与 v10 原文同位同因，`logs/checkpatch.log`） |

## 下一步

v10 之后第一次**因实质改动**的重发（板文件扩到 pcie/console 那一代，或 v12 折叠进板系列时）：
用本文件替换该代的 2/2，再把 `Changes in vN` 里写一句「moved the i2c10 node before qupv3_2 for
alphabetical ordering」。

## 同批要带上的另一件（binding，不是 DTS）

板系列扩到音频（`sound{}` dai-link）那一代时，**`widgets` 的 binding 变更随该代一起带**（不单投，
= 已对 Srini NAK 承认的做法）；写法硬线与 `audio-graph.yaml` 现文 = `patches/upstream/sm8250-widgets-20261202/README.md` §6
（Mark Brown `2026-12-02T17:52:28Z` 要求：沿用 `audio-graph.yaml` 已有的 description，不自撰）。
