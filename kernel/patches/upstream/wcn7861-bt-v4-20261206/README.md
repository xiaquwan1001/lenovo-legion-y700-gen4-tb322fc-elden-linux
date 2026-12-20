# wcn7861-bt-v4-20261206 —— WCN7861 走 WCN7850 fallback（单补丁，只改 binding）

状态：**备料完成，未外发**（等用户放行：v3 冻结 + PITFALLS #847 频率门同日不重投）。
上一版 = `../wcn7861-bt-v3-20261205/`（2 枚：新 binding + hci_qca 匹配项）。

## 相对 v3 的变化（依据 `reports/wcn7861-reply-draft-r34-20261206.md` §2）

| v3 | v4 |
|---|---|
| `0001` 新建 `qcom,wcn7861-bt.yaml`（72 行，与 wcn7850 逐字重复） | 删；改既有 `qcom,wcn7850-bt.yaml`：compatible 改 `oneOf` fallback 对（同 `qcom,wcn6755-bt` 先例） |
| `0002` `hci_qca.c` 加 `qcom,wcn7861-bt` of_device_id | 删（fallback 已覆盖 ⇒ 驱动 0 行） |
| `0000` cover | 删（单补丁不需要） |
| 无 | 新增 `if/then`：7861 pair **必须** `firmware-name`（答 sashiko `[Medium]`：否则驱动回落到 `qca/hmtbtfw%02x.tlv` 的 WCN7850 镜像） |

## 门禁

- `./gate.sh <pristine 树>`：apply→`dt_binding_check`→reverse；按**诊断文本**判（#470/#471：内核对 schema 诊断 rc 恒 0）。
  自检：`./gate.sh <pristine 树> --selftest`（把例子里 `firmware-name` 换成空行 ⇒ 必须判红）。
- 结果见 `GATES.md`；`SEND.sh --dry-run` 期望 **1 封**。

## 未决 / 留给下发前

1. **回信另发**：`reports/wcn7861-reply-draft-r34-20261206.md` §4.1（给 Krzysztof 的 13 行回复）需用户润色后单独发，
   `To:` 必须 Cc `devicetree@` / `linux-arm-msm@` / `linux-kernel@`（12-05 那两封漏了，列表侧仍算未答，见 `reports/comm-lane-r34-20261206.md` §3.1）。
2. 板级 dts 不在 v7.4-rc5 里（本机 downstream），故 v4 不含 dts 改动；本地树 `compatible` 改成 pair
   与 `max-speed` 的 H1 3 Mbps 候选属于**设备侧**，见 `patches/candidate-bt-maxspeed-3000k.patch`（未验证，与上游系列分开）。
3. `BASELINE.tsv` 的 tree_ref 留空 ⇒ preflight 需显式 `--base t86-7.4-rc5`（本地无 bluetooth-next 克隆）。
