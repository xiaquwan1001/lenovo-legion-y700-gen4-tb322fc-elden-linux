# wcn7861-bt-v6-20261215 —— WCN7861 走 WCN7850 fallback（v5 + 判词入 commit message）

状态：**备料完成，零外发 / 待频率窗**（用户 2026-12-15「可以备料，准备完成再发」；未跑 `git send-email`、未调 `request/send`、未写 `versions/send-log.tsv`）。`send-gate check` 预检：G1/G2/G3/G5/G6 全绿，**唯一阻塞 = 频率闸**（同族 `family:wcn7861-bt` 48h 间隔，v5 已占 2026-12-15T00:43:21Z）⇒ 最早 **2026-12-17T00:43:21Z**（CST 08:43）后重跑 check/request/send；12-17 当天要先复核与 ping-08 的撞键。

v5 已于 2026-12-15T00:43:21Z 实发
（MID `<20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn>`）；本条是 sashiko 对 v5 的
`[Medium]` 复评（`sashiko-outbox-269725@kernel.org`，2026-12-15T00:53:05Z）的应对件，**尚未投递**。

基线 = mainline `v7.4-rc5` = `fe6ff8d5d675c`（同 v5）。单补丁，只改
`Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml`。
补丁 sha256 = `de060aa31c110df0abf2176216334a4f14d843e20cb9b14b4b1c3af350de792a`（90 行）。

## 裁决：部分接受（有据反驳 + 接受「把判词写进 commit message」）

逐条判读与树证据（file:line / commit）见 `reports/wcn-bot-v5-triage-20261215.md`。摘要：

- **不接受「standalone compatible + firmware-name 可选」**（Sashiko 两论点的核心诉求）：
  - `writing-bindings.rst:60` 的判据是「software cannot use such to match and bind to a device,
    and still operate correctly」；主线 `btqca.c:784-785` / `:868-871`（commit `30209aeff75f`）已能
    用两枚 `firmware-name` 正确加载指定 NVM/rampatch ⇒ fallback 在现主线**可用**，非 fake fallback。
  - `writing-bindings.rst:85`「加属性避免新 compatible」的反证：同一份 `firmware-name` 属性
    正是上游为「同 IP 不同固件」芯片扩出来的（commit `86029c6025292`，`Acked-by: Krzysztof Kozlowski`；
    树内 QCA6698 板 = `compatible = "qcom,wcn6855-bt"; firmware-name = "QCA6698/hpnv21",
    "QCA6698/hpbtfw21.tlv"`，`lemans-ride-common.dtsi:1063-1064` 等 4 处）。
  - 「firmware-name 可选、由 driver 选芯片默认」在主线上做不到：`btqca.h:147-161` 无 `QCA_WCN7861`、
    `hci_qca.c:2832` 仅 `qcom,wcn7850-bt`、`btqca.c:920-922` 默认名是 WCN7850 的 `hmtnv`。
    省略 `firmware-name` 就是灌 WCN7850 镜像（`minItems: 2` 的钉子见 GATES NEG②）。
  - 「老内核绑 fallback 用错 rampatch」机制成立（`30209aeff75f^`：`hci_qca.c:231/2312` 标量读、
    `btqca.c:785` 无 rampatch 参数），但那是老内核**本来就无法支持** WCN7861 的状态，非回归；
    QCA6698 先例同理。
- **接受**：v5 正文「the driver needs no new match entry」正给 `:85` 口实；v6 重写 commit message，
  写入上述上游先例与「为何必填两枚」。YAML diff 与 v5 **逐字节相同**（`git apply --check` rc=0）。

## 相对 v5 的差异（唯一）

| 项 | v5 | v6 |
|---|---|---|
| YAML diff | 1 文件 +22/−4 | **逐字节相同** |
| commit message | 8 行 / 3 段 | 11 行 / 3 段（新增 QCA6698 + `86029c6025292` 先例与 ``qca/`` 前缀解释并入两段） |
| Subject | `[PATCH v5] …` | `[PATCH v6] …` |
| AI 披露 | `---` 撕线之下 4 行 | 同（`---` 之下，不计入 message） |
| 驱动 / DTS | 0 行 | 0 行 |

## 封面 / 投递形态

单补丁，**不加 `0000-cover-letter.patch`**（加了会把投递单元变成 2 封）；论证全在 commit message 与
逐条回信里。**已补 `SEND.conf` + `SEND.sh`**（收件面同 v5，`SERIES_NAME=wcn7861-bt-v6-20261215`，`PATCH_VERSION=6`）。

预检命令：`bash scripts/send-gate.sh check --series patches/upstream/wcn7861-bt-v6-20261215 --tree ~/elden-cache/trees/active/send-preflight-apply-t86-7.4-rc5 --base fe6ff8d5d675c`（receipt `reports/artifacts/send-gate/wcn7861-bt-v6-20261215-20261215T044852Z.txt`；PREFLIGHT 门绿、rate 门拒至 12-17）。

## 门禁与原始读数

见 `GATES.md`（apply-check rc=0；dt_binding_check 正跑 GATE PASS + 3 NEG；checkpatch 0/0/0 + NEG；
msg-style GREEN + NEG）。原始日志 `reports/artifacts/wcn-bot-20261215/`。

## 投递状态 / 下一步

1. **已备料，等频率窗**：用户 2026-12-15 口径「可以备料，准备完成再发」；最早 2026-12-17T00:43:21Z 后跑 `check → request → approve --by user --note "用户 2026-12-15：可以备料，准备完成再发" → send --dry-run → send --yes`（台账 `.pi/pending/ledger.jsonl` B27）。
2. 若维护者仍坚持 standalone：需要一枚**驱动**补丁（`btqca.h` 加 `QCA_WCN7861`、`hci_qca.c` 加
   match 项、`btqca.c` 加默认 `brh*` 名）—— 超出本 binding 系列范围，且下游 WCN7861 驱动同样
   依赖 DT `firmware-name`，不应在未取证前提下臆造默认名。
