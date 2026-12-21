# WCN7861 Bluetooth：binding + hci_qca（v1，2026-12-05 **已投**）

> 触发 = 用户 2026-12-05「允许前两个外部写」⇒ 本系列（`D11`）获批投递。
> 上一代备料 = `../wcn7861-bt-binding-20261204/`（只有 binding，因「驱动侧无上游 consumer」未能单投）
> 与 `../wcn7861-bt-driver-20261205/`（driver 单枚）。本目录是**成对系列**（cover + 2 枚）。

## 内容

| 枚 | 文件 | 内容 |
|---|---|---|
| 0/2 | `0000-cover-letter.patch` | 系列说明（binding 先、driver 后；上机读数；AI 披露在 `---` 下） |
| 1/2 | `0001-dt-bindings-Bluetooth-add-schema-for-Qualcomm-WCN7861` | `Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7861-bt.yaml`（83 行，7 路 supply + 复用 `qcom,bluetooth-common.yaml`） |
| 2/2 | `0002-Bluetooth-hci_qca-add-WCN7861` | `drivers/bluetooth/hci_qca.c` 的 `of_device_id` 加 `qcom,wcn7861-bt` → `qca_soc_data_wcn7850`（1 行） |

## 门（本轮实跑）

| 门 | 读数 |
|---|---|
| G1 `git apply --check`（累积，@ `t86-7.4-rc5` = Linux 7.4-rc5 `fe6ff8d5d675c`） | 2/2 rc=0 |
| G2 patch-claim-check | rc=0 ×2 |
| G3 checkpatch `--strict` | 0 ERROR ×3（cover 不判） |
| G5 msg-style | **GREEN**（cover 11 行/3 段/73 列；两枚 patch 全 OK） |
| G4 rcpt | 无 REJECTED（To 3 / Cc 8） |
| G6 列表订阅 | `linux-bluetooth@vger.kernel.org` **本轮新订阅**（Welcome UID 10850） |
| preflight | `VERDICT: OK`，receipt `reports/artifacts/send-preflight/wcn7861-bt-20261205-20261205T015926Z.txt` |
| 用户二次核对 | `versions/send-approvals.tsv` approved，指纹 `f21bb59c…`（by user） |

## 投递

`bash SEND.sh --yes` ⇒ **3 封全部 `Result: 250`**（原文 `logs/sent-20261205T015945Z.txt`）。
MIDs：cover `…20261205015945.1695359-1-…`、1/2 `-2-`、2/2 `-3-`。
lore/patchwork 归档复核见 `SENT.md`（列表已分发：本箱收到 list copy 并带 `X-Mailing-List`）。

## 未做

- 没有被要求带上板级 DTS 改动（板 DTS 是独立系列，已由 Bjorn `Applied`）。
- 上机面按口径未复测（第十四轮零写盘上机已有 `hci0 UP RUNNING` + `brhbtfw20.tlv`/`brhbtnv20.bin` 读数）。
