# WCN7861 Bluetooth：v2 备料（2026-12-05，**未发出**）

> v1 = `../wcn7861-bt-20261205/`（12-05 01:59Z 已投，3 封 250，MIDs 见其 `SENT.md`）。本目录是 sashiko 评审后的 respin 备料，
> **不覆写 v1**、**零外发**；真发出仍走 `scripts/send-approval.sh --request` + 用户二次核对。

## 内容

| 枚 | 文件 | 与 v1 的差异 |
|---|---|---|
| 0/2 | `0000-cover-letter.patch` | 新增 `Changes in v2:`（4 条），其余同 v1 |
| 1/2 | `0001-dt-bindings-bluetooth-qcom-wcn7861-bt-add-binding.patch` | ① 例子 `max-speed` 8000000 → **3200000**；② 删本地 `firmware-name` 节点（`qcom,bluetooth-common.yaml` 已给）；③ 删顶层 `description:`（写的是 schema 组织理由，非硬件）；④ Subject → `dt-bindings: bluetooth: qcom,wcn7861-bt: add binding`（小写子系统 + 芯片前缀，去掉 "schema"）。yaml 83 → 72 行 |
| 2/2 | `0002-Bluetooth-hci_qca-add-WCN7861.patch` | **diff 与提交信息逐字节相同**（仅版本号 `[PATCH]` → `[PATCH v2]`；`git diff` 正文 `cmp` 判 IDENTICAL） |

## High 的修法：为什么是 3200000，不是「驱动补 8 Mbps 映射」

| 证据 | 读数 | 命令 |
|---|---|---|
| `qca_get_baudrate_value()` 支持的档位 | case 到 `3500000` 为止（`hci_qca.c:1318-1343`），无 8000000，`default` → `QCA_BAUDRATE_115200` | `sed -n '1312,1346p' drivers/bluetooth/hci_qca.c` |
| 能不能给 8 Mbps 加 case | **不能**：`enum qca_baudrate` 到 `QCA_BAUDRATE_3500000`（`btqca.h:76`）为止，**没有 8 Mbps 的速率码**可发给控制器 | `grep -n 'QCA_BAUDRATE_' drivers/bluetooth/btqca.h` |
| 树内板级用例 | `max-speed = <3200000>` **75 处**；`<8000000>` **0 处**（`arch/arm64/boot/dts/qcom/`） | `grep -rc 'max-speed = <3200000>' …/*.dts*` / `grep -rn '8000000'` |
| 同族 binding 例子 | `qcom,wcn7850-bt.yaml:85`、`wcn6750`/`wcn3990`/`wcn3950` 全是 `<3200000>` | `grep -rn max-speed Documentation/…/bluetooth/*.yaml` |

⇒ 选 3200000（改动最小、与上游用例同构）。**不硬断言芯片能力**：本 lane 没有 WCN7861 支持 8 Mbps 的证据，
「驱动补 8 Mbps 映射」因此不可做（无枚举码）；若将来有控制器固件证据，再单独提驱动补丁。
我方板级 DT（`build/daily/…/sm8750-lenovo-elden.dts:3042`）也写 8000000，但该 bluetooth 节点**尚未上游化**，
随 WCN7861 板级 DTS 系列提交时直接写 3200000（不在本系列内）。

## 门（本轮实跑，日志在 `logs/`）

| 门 | 读数 |
|---|---|
| G1 `git apply --check`（对 `BASELINE.tsv` 基线 = `fe6ff8d5d675c` / Linux 7.4-rc5） | 2/2 rc=0（累积应用后 0002 亦 rc=0） |
| G3 checkpatch `--strict` | 0001 `total: 0 errors, 1 warnings`（WARN = `FILE_PATH_CHANGES`，任何 new file mode 必触发）；0002 `0 errors, 0 warnings` |
| G5 msg-style | `VERDICT: GREEN`（cover 19 行/3 段/73 列；0001 9 行 3 段；0002 8 行 2 段） |
| preflight `send-preflight.sh --series …` | 见 `logs/preflight.txt`（本轮只读数，不投） |

## 提交人 / 基线

- commit：`eef2b03f79dad`（1/2）、`827357…`→amend 后 `7471553396b3`（2/2）；生成树 `/tmp/wcn-v2` = `fe6ff8d5d675c` 干净检出。
- 基线指针：`BASELINE.tsv`（`torvalds@v7.4-rc5`，`hci_qca.c` blob `158f294c18902`）。

## 回滚（本目录零外部副作用）

- 撤回备料：`rm -rf patches/upstream/wcn7861-bt-v2-20261205/`（本目录不在 git 索引内，无需 `git restore`）。
- 若将来已发出再撤：`bash scripts/send-approval.sh --withdraw --series patches/upstream/wcn7861-bt-v2-20261205`（作废批准行）+
  按 patchwork 的 `Superseded`/`Changes Requested` 状态改判（v2 本身不被撤回，只标记 v1 被取代）。
