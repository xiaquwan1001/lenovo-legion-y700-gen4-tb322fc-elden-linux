# WCN7861 BT v5 的 sashiko `[Medium]` 复评判读（r106 lane A，2026-12-15）

> 输入 = `sashiko-outbox-269725@kernel.org`（2026-12-15T00:53:05Z，`out/wcn-v5-bot-269725/1.raw`，
> 对应 v5 实发件 `<20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn>`）：
> 1 条 `[Medium]`「dt-bindings: qcom,wcn7850-bt: fake fallback with mandatory firmware-name」。
> 基线树 = mainline `v7.4-rc5` `fe6ff8d5d675c`（`~/elden-cache/trees/active/wcn-bot-v6-20261215`，
> `scripts/tree-lease.sh take y700-elden:r106-wcn-bot … --sha fe6ff8d5d675c`，跑前跑后 `git status` 干净）。
> 本报告与 `patches/upstream/wcn7861-bt-v6-20261215/` 是唯一交付物；**未外发 / 待审批**。

## 0. 结论（先看这个）

| 项 | 裁决 |
|---|---|
| sashiko 两条论点的核心诉求（`qcom,wcn7861-bt` 改 standalone compatible、`firmware-name` 可选、由 driver 从 compatible 选芯片默认固件） | **有据反驳**（不改） |
| sashiko 「v5 正文/设计让 `firmware-name` 看起来像为绕开新 compatible 而加」的可读性批评 | **接受**（改 commit message，把先例与必填理由写清） |
| **总裁决** | **部分接受** ⇒ 产出 **v6**：YAML diff 与 v5 逐字节相同；只重写 commit message（`patches/upstream/wcn7861-bt-v6-20261215/`） |
| 外发状态 | **未外发 / 待审批**（无 send-email、无 send-gate request/send、无 send-log 记录） |

关键数字：v6 补丁 1 枚 / 90 行 / 1 文件 +22−4，sha256 `de060aa3…0de792a`；
`git apply --check` rc=0；`dt_binding_check` **GATE PASS**（rc=0，零诊断，DTEX 在）+ 3/3 NEG 判红；
`checkpatch --strict --no-signoff` **0 errors / 0 warnings / 0 checks**；`msg-style-check` **GREEN**
（11 行 / 72 列 / 3 段）；NEG：checkpatch rc=1、msg-style v4 回放 `WARN` rc=2。

## 1. sashiko 原文逐条判词

原文（`1.raw` 尾段）分三层，逐条对树：

### 判词 ①：「Should qcom,wcn7861-bt be a standalone compatible instead of using qcom,wcn7850-bt as a fallback with a mandatory firmware-name? … goes against writing-bindings.rst.」

**判：反驳（不成立）。** 逐条对着规则书：

- `Documentation/devicetree/bindings/writing-bindings.rst:60` 的原话是
  「DON'T add fake fallback compatibles **when software cannot use such to match and bind to a
  device, and still operate correctly.**」主线上 **能** 用这个 fallback 正确工作：
  `drivers/bluetooth/btqca.c:750-752` `qca_uart_setup()` 接 `firmware_name` 与 `rampatch_name` 两个参数；
  `:784-785` 有 `rampatch_name` 就直接 `snprintf("qca/%s", rampatch_name)`；
  `:868-871` 的 NVM 带扩展名（`qca_filename_has_extension`）也直接 `qca/%s`。
  而 `drivers/bluetooth/hci_qca.c:2448-2449` 用 `device_property_read_string_array(..., qcadev->firmware_name,
  ARRAY_SIZE(=2))` 读两枚（`:233` `const char *firmware_name[2]`，`:257/:268` 分别取 `[0]` NVM / `[1]` rampatch）。
  也就是说 DT 写 `compatible = "qcom,wcn7861-bt", "qcom,wcn7850-bt"; firmware-name = "brhbtnv20.bin",
  "brhbtfw20.tlv";` 时，现主线绑到 fallback 后加载的就是 **WCN7861 自己的两枚文件**，不是 WCN7850 默认。
- `writing-bindings.rst:85`「DON'T add properties to avoid a specific compatible」的语境里，
  `firmware-name` 不是本系列新发明的属性：`Documentation/devicetree/bindings/net/bluetooth/qcom,bluetooth-common.yaml:14-18`
  早已是 `minItems: 1` + 两枚 items（NVM、rampatch）；扩成两枚的上游 commit `86029c6025292`
  （`dt-bindings: net: bluetooth: qca: Expand firmware-name property`，**`Acked-by: Krzysztof Kozlowski`**）
  的 commit message 明说是为「shares the same IP core as the WCN6855 but has different RF components
  and RAM sizes, requiring new firmware files」的 QCA6698 服务；随后 `a4c5a468c6329`、`30209aeff75f`
  把驱动接通。即「同 IP 不同固件 ⇒ 用既有 compatible + `firmware-name` 指名固件」是**上游已接受的做法**。
- 树内同型板级先例（4 处，均在 `fe6ff8d5d675c`）：
  - `arch/arm64/boot/dts/qcom/lemans-ride-common.dtsi:1063-1064`：
    `compatible = "qcom,wcn6855-bt"; firmware-name = "QCA6698/hpnv21", "QCA6698/hpbtfw21.tlv";`
  - 同两行：`arch/arm64/boot/dts/qcom/qcs615-ride.dts:614-615`、`qcs8300-ride.dts:831-832`、
    `talos-evk-som.dtsi:531-532`。
  - 它们的 fallback 语义（既有 compatible 落在先，无专属 match 项）比本系列「pair + 专属 compatible」更松，
    上游照收。
- 另一条同型先例：`Documentation/devicetree/bindings/net/bluetooth/qcom,wcn6750-bt.yaml:15-23`
  的 `qcom,wcn6755-bt` fallback 对，驱动 `hci_qca.c:2826-2833` 的 `qca_bluetooth_of_match[]` 里
  **没有** `wcn6755` 表项（靠 fallback 落 `qca_soc_data_wcn6750`）。
- 至于 sashiko 建议的「driver 从 compatible 选芯片默认固件」：当前主线**做不到**。
  `drivers/bluetooth/btqca.h:147-161` 的 `enum qca_btsoc_type` 到 `QCA_WCN7850` 为止（无 `QCA_WCN7861`）；
  `hci_qca.c:2832` 的 `of_device_id` 只有 `qcom,wcn7850-bt`；`btqca.c:826-828` 的 WCN7850 默认 rampatch 是
  `qca/hmtbtfw%02x.tlv`（HAMILTON），`:920-922` 的 NVM 默认 stem 是 `hmtnv`；WCN7861（BRAHMA）要的是
  `brhbtnv20.bin`/`brhbtfw20.tlv`。上游没有 WCN7861 默认名可「选」，要做就得先引入新的 soc_type 与
  默认命名（并改一串 `switch`），远超本 binding 系列；本仓下游 WCN7861 驱动同样**没有**默认 `brh*` 表，
  也是靠 DT 的 `firmware-name` 两枚（见 §3 旁证）。

### 判词 ②：「Existing qcom,wcn7850-bt drivers prior to commit 30209aeff75f … will bind to the fallback, ignore the second firmware-name entry, and try to load the incompatible WCN7850 rampatch」

**判：机制成立，但不构成「必须改 standalone」的理由（接受事实、驳回处方）。**

- 事实核对（`git show 30209aeff75f^`）：`hci_qca.c:231` `const char *firmware_name;`（标量）、
  `:2312-2313` `device_property_read_string(&serdev->dev, "firmware-name", &qcadev->firmware_name)`
  ⇒ 两枚列表只取到第一枚（NVM），第二枚（rampatch）被忽略；`btqca.c:785` 的 `qca_uart_setup()` 连
  `rampatch_name` 参数都没有 ⇒ rampatch 走 `case QCA_WCN7850` 的 `qca/hmtbtfw%02x.tlv` 默认。
  老内核会绑上并拿错 rampatch —— 这一句是真的。
- 但老内核（早于 `30209aeff75f`）**根本没有办法为任何芯片指定 rampatch 文件**，WCN7861 在那些内核上
  无论如何都起不来；这是「新芯片在旧内核上不被支持」，不是对既有支持面的回归，也不动现有 WCN7850 DTS
  （新 compatible 只在 `oneOf` 里新增分支）。同一逻辑适用于上游已接受的 QCA6698 板（它们落在
  `86029c6025292` 之前的内核上同样绑 `qcom,wcn6855-bt` 并拿默认 `hpbtfw`）。
- 换句话说：要消除「老内核误绑」只能让新 compatible 不被老内核识别 ⇒ 必须 **standalone compatible**
  + 新驱动 match 项。那是 v3 的路线，已被 Krzysztof 2026-12-09 前的意见（「why it cannot use same
  fallback since driver code is THE SAME?」）和 `86029c6025292` 先例否掉；且 v5 的 pair 是 H19= A
  的既有用户裁决。维持 pair。

### 判词 ③：「Requiring hardcoded firmware-name strings in DT also bypasses runtime rom_ver selection in qca_uart_setup() (and boardid selection when an extension is included), locking that workaround into the DT ABI.」

**判：半真，属性语义是上游设计（不改）。**

- `btqca.c:784-785`：有 `rampatch_name` 时 `qca/%s` 直用，不过 `rom_ver` 表 —— 成立；
  `btqca.c:868-871`：`firmware_name` 带扩展名时直用，不再走 `qca_read_fw_board_id()` + `qca_get_nvm_name_by_board()`
  —— 成立（不带扩展名才走 `:873-875` 的 boardid 分支）。
- 但 `86029c6025292` / `a4c5a468c6329` 的 commit message 白纸黑字把这种「直用全名」列为
  `firmware-name` 的三种合法配置之一（`"QCA6698/hpnv21.bin", "QCA6698/hpbtfw21.tlv"` / `"…/hpnv21", …` /
  `"…/hpnv21.bin"`），是**上游有意设计的板级覆盖语义**，不是绕过。WCN7861 的 `brh*` 名里固化了 20（ROM
  版本）且不在主线的 WCN7850 默认表里，需要 DT 指名。
- 「锁进 DT ABI」：确实，一旦板子写上 `firmware-name = "brhbtnv20.bin", "brhbtfw20.tlv"`，将来驱动即使补了
  WCN7861 默认名也不影响旧 DTS（属性显式优先），无 ABI 破坏；且这是 QCA6698 板上游接受的同一代价。
- 附带：`firmware-name` 在本系列里是**必填**而不是可选（v5 `if/then` + `minItems: 2`）正是为了防止
  「省略时落 WCN7850 默认」——sashiko 的「firmware-name optional」与它自己的另一句「WCN7861 cannot run
  with the WCN7850 default firmware」自相矛盾（除非附带驱动默认名，而 §判词① 已证主线没有）。

## 2. 总裁决与 v6 落点

**部分接受**：
- **不改设计**：保持 `oneOf` fallback 对 + `if/then` 强制 `firmware-name`（`minItems: 2`）+ 例子；
  YAML diff 与 v5 逐字节相同（以避免把已经发过的补丁重新引入样式/语义风险）。
- **接受可读性批评**：v5 commit message「the driver needs no new match entry」是给 `:85` 的口实。
  v6 把第 1 段改成：「fallback 可用 —— 带 `firmware-name` 时驱动加载给定 NVM/rampatch 而不是 WCN7850 默认，
  就像今天 QCA6698 板用 `firmware-name` 配 WCN6855 compatible 一样（`86029c6025292`）」，第 2 段保留
  「必填 + 两枚 + 裸名」三句。逐字稿 `out/wcn-bot-20261215/commit-msg-v6.txt`。
- 不产出 `0000-cover-letter.patch`（单补丁；加了会把投递单元变 2 封）。

## 3. 阴性对照与门（摘要，原始读数在 v6 GATES.md）

真跑命令与原始日志（全部落 `reports/artifacts/wcn-bot-20261215/`）：

| 门 | 正跑 | 阴性对照（突变必红） |
|---|---|---|
| `dt_binding_check`（`DT_SCHEMA_FILES=…/qcom,wcn7850-bt.yaml`，按诊断文本判，PITFALLS #470/#471） | rc=0，本文件零诊断，`DTEX …qcom,wcn7850-bt.example.dts` 在 ⇒ **GATE PASS** | NEG① 删 `firmware-name` ⇒ `'firmware-name' is a required property`；NEG② 只写 1 枚 ⇒ `['nvm.bin'] is too short`；NEG③ compatible 改裸 `qcom,wcn7861-bt` ⇒ `'oneOf' conditional failed … is not one of ['qcom,wcn7850-bt']`；3/3 `SELFTEST PASS` |
| `checkpatch --strict --no-signoff` | 0 errors / 0 warnings / 0 checks（51 行），rc=0 | `neg-checkpatch.patch`（>100 列 + 行尾空白）⇒ 1 error，rc=1 |
| `scripts/msg-style-check.py` | **GREEN**（11 行 / 72 列 / 3 段），rc=0 | v4 补丁回放 ⇒ `WARN: R3 测试叙述句`，rc=2 |
| `git apply --check`（基线 `fe6ff8d5d675c`） | rc=0 | —（NEG③ 就是「不按 schema」的负例） |

旁证（非本系列补丁，只读核对）：本仓下游 WCN7861 驱动补丁
`out/kernel-r96/series/0009-elden-0010-13-WCN7861-pwrseq-Bluetooth.patch` 里 WCN7861 与 WCN7850 共用
`switch` 分支，默认 rampatch/NVM 仍是 `hmt*` 族，`brh*` 全由 DT 的 `firmware-name` 提供
（板级 DTS：`out/g7-routeA-20261121/board-dts-g7a.dts:2935` `firmware-name = "brhbtnv20.bin", "brhbtfw20.tlv";`）
⇒ 连下游实现也不支持「从 compatible 选芯片默认」，与判词①一致。

## 4. 产物与复现

- 补丁目录：`patches/upstream/wcn7861-bt-v6-20261215/`
  （`0001-…patch`、`GATES.md`、`README.md`、`BASELINE.tsv`、`gate.sh`）。
- 原始日志：`reports/artifacts/wcn-bot-20261215/`（`dtbc-v6-positive.log`、`gate-v6-positive.log`、
  `gate-v6-neg-selftest*.log`、`checkpatch-v6.log`、`msg-style-check-v6.log`、`evidence-tree-lines.txt`）。
- 中间件：`out/wcn-bot-20261215/`（`commit-msg-v6.txt`、`0001.raw.patch`、`neg-checkpatch.patch`、
  `neg3-standalone.patch`）。

复现命令（全部可重跑；单命令已套 `timeout -k`）：

```
TREE=~/elden-cache/trees/active/wcn-bot-v6-20261215
git -C "$TREE" apply --check patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch   # rc=0
bash patches/upstream/wcn7861-bt-v6-20261215/gate.sh "$TREE"                       # GATE PASS
bash patches/upstream/wcn7861-bt-v6-20261215/gate.sh "$TREE" --selftest            # SELFTEST PASS
bash patches/upstream/wcn7861-bt-v6-20261215/gate.sh "$TREE" --selftest-minitems   # SELFTEST PASS
bash patches/upstream/wcn7861-bt-v6-20261215/gate.sh "$TREE" --selftest-standalone # SELFTEST PASS
perl "$TREE/scripts/checkpatch.pl" --strict --no-signoff patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
```

## 5. 外发状态与剩余

- **未外发 / 待审批**：本 lane 没有发信、没有 `send-gate.sh request/approve/send`、没有 `SEND.sh`，
  也没有写 `versions/send-log.tsv`、`versions/bot-review-handled.tsv`、`TASKS/**`、`INDEX.md`。
  v6 是否投、是否只回信不发新版，留父会话/用户裁定。
- 若维护者后续仍坚持 standalone：需要**驱动**补丁（`btqca.h` 加 `QCA_WCN7861`、`hci_qca.c` 加
  `qcom,wcn7861-bt` match 项、`btqca.c` 加默认 `brh*` 名）—— 本报告不臆造，等有取证/人拍再立项。
