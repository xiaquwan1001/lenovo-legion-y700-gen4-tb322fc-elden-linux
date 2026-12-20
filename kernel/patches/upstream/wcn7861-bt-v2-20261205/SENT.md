# SENT —— WCN7861 Bluetooth v2（2026-12-05）

## 批准链

- 触发 = sashiko 对 v1 判 1×[High]（真）+ 1×[Medium] + 5×[Low]（`reports/bot-review-sweep-20261205-b.md`）⇒ 备 v2（台账 `D14`）。
- `scripts/send-approval.sh --request` ⇒ 指纹 `6e01665f3382d982578860752ee0530905792517f4f18f1591729526a1e7b057`，
  申请单 `out/mail-20261205/APPROVAL-REQUEST.md`；用户 2026-12-05「可以发」⇒ `--approve --by xuqianhui`（指纹一致）。
- preflight `VERDICT: OK`：`reports/artifacts/send-preflight/wcn7861-bt-v2-20261205-20261205T042429Z.txt`。

## 发出

`bash SEND.sh --yes` ⇒ **`Result: 250` × 3**（原文 `logs/sent-20261205T050048Z.txt`）。

| 枚 | Subject | Message-ID |
|---|---|---|
| 0/2 | `[PATCH v2 0/2] Bluetooth: qca: add WCN7861 support` | `<20261205050048.2994538-1-xiaqinghuan@mail.ustc.edu.cn>` |
| 1/2 | `[PATCH v2 1/2] dt-bindings: bluetooth: qcom,wcn7861-bt: add binding` | `<20261205050048.2994538-2-xiaqinghuan@mail.ustc.edu.cn>` |
| 2/2 | `[PATCH v2 2/2] Bluetooth: hci_qca: add WCN7861` | `<20261205050048.2994538-3-xiaqinghuan@mail.ustc.edu.cn>` |

## 与 v1 的差别（已随信发出）

- `[High]`：binding 例子 `max-speed` `<8000000>` → `<3200000>`（mainline `qca_get_baudrate_value()` 无 8 Mbps case；
  树内 75 处 3200000 / 0 处 8000000；同族 4 个 binding 例子同值）。
- `[Low]`：删本地 `firmware-name` 节点（`qcom,bluetooth-common.yaml` 已给）、删顶层 `description`、Subject 改小写。
- `[Medium]`：不改驱动，逐条解释（`minItems: 1` 对全部 qca 串口绑定一致；`btqca.c` 无 WCN7861 默认名）。
- 驱动枚与 v1 **逐字节相同**（仅版本号）。
- 回信草案另行（`sashiko-reply.txt`，**未发**，等 v2 归档后再回，避免与自动化线程抢时间点）。

## 归档复核（发出后补）

- lore / patchwork 复核结论见下方「复核」节（发出后 10 min 内的读数）。

## 复核（发出后 ≈10 min 现查）

- lore：`python3 scripts/mailctl.py lore all <msgid>` 逐枚现取 ⇒ 1/2、2/2 命中 **mboxrd 原文**（`Authentication-Results: smtp.subspace.kernel.org … remote-ip=202.38.64.46`），
  3/3 走 `lore-page` 通道亦命中（同一 Message-ID 页）⇒ **3/3 已进归档**。
- patchwork：待 10–30 min 后复查 `wcn7861-bt` 系列应有 v2 新系列（旧 v1 应转 superseded）。
- patchwork（2026-12-05 13:0x CST 现查，`?q=wcn7861&project=bluetooth`）：**`v2,1/2` 与 `v2,2/2` 均已入 `new`**；
  v1 两枚仍在（`devicetree` 侧 v1 1/2 = `needs-ack`、v1 2/2 = `handled-elsewhere`，属自动流水线状态，不影响 v2 取代关系）。

## CI（linux-bluetooth / bluez.test.bot，2026-12-05 只读补记）

- v2 1/2 的 CI 回执（IMAP 10872/10873，`2026-12-05T12:33:45Z`）：`CheckPatch FAIL`（**0 errors / 1 warning** = 新增文件 MAINTAINERS 提示）、`GitLint FAIL`（`create mode` 行 88>80，git 生成不可控）、`SubjectPrefix FAIL`（缺 `Bluetooth: ` 前缀）；其余 **9 项 PASS**（含 BuildKernel/CheckSparse/CheckKernelLLVM/BuildKernel32/IncrementalBuild）。
- v1（10856/10857）：`CheckPatch`/`GitLint` 同样 FAIL，`SubjectPrefix PASS` ⇒ **v2 无回归**。
- 处置（**未发，待批准**）：v3 = 1/2 subject 改 `Bluetooth: dt-bindings: qcom,wcn7861-bt: add binding` + cover 加一句 MAINTAINERS 说明；GitLint B1 建议在 cover 说明或接受。
- 详表与判读：`reports/wcn7861-bt-ci-20261205.md`。
