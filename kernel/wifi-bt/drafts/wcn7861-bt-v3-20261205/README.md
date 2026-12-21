# WCN7861 Bluetooth：v3 备料（2026-12-05，**未发出**）

> 沿革：v1 = `../wcn7861-bt-20261205/`（**2026-12-05T01:59:45Z 已投**，MIDs 见其 `SENT.md`）；
> v2 = `../wcn7861-bt-v2-20261205/`（**2026-12-05T05:00:48Z 已投**，见其 `SENT.md`；本行 2026-12-05 晚更正，旧文写「未投」是错的）。
> 本目录 = v2 上的 CI 修复版，**零外发**；真发仍走 `scripts/send-approval.sh --request` + 用户二次核对。

## 内容与差异（相对 v2）

| 枚 | 差异 |
|---|---|
| 0/2 `0000-cover-letter.patch` | Subject → `[PATCH v3 0/2]`；changelog 只留 v3 两条（v2 条目见 lore 历史）；正文写「binding 由既有 Bluetooth MAINTAINERS 条目覆盖」 |
| 1/2 `0001-…add-binding.patch` | Subject → **`Bluetooth: dt-bindings: qcom,wcn7861-bt: add binding`**（消 bluez CI 的 `SubjectPrefix` FAIL）；diff 与 v2 **逐字节相同** |
| 2/2 `0002-Bluetooth-hci_qca-add-WCN7861.patch` | 仅版本行 `v2`→`v3`；diff 与 v2 **逐字节相同** |

`diff <(sed '1,/^Subject:/d' v2/<f>) <(sed '1,/^Subject:/d' v3/<f>)` ⇒ BODY-IDENTICAL（两枚）。

## 门（本目录实跑）

| 门 | 读数 |
|---|---|
| `python3 scripts/msg-style-check.py .` | **GREEN**（cover 3 段 / 1 枚 3 段 / 2 枚 2 段；最长 73–74 列） |
| `bash SEND.sh --dry-run` | 通过，`3 封`；1/2 subject 带 `[PATCH v3 1/2] Bluetooth: dt-bindings: …`；RCPT 同 v2 |
| `git apply --check` | 未重跑：v2 已验证 2/2 rc=0；v3 的 diff 与 v2 逐字节相同 ⇒ 结论不变（基线 `BASELINE.tsv` = `torvalds@v7.4-rc5`） |

## 仍会红的 CI 项（预期，不为它改代码）

- `CheckPatch` 的 `MAINTAINERS` warning：新增 binding 文件的系统性噪声，cover 已说明。
- `GitLint` B1：` create mode 100644 …` 行由 git 生成、88>80；路径属上游惯例目录，压不下来，接受。

## 处置状态

> **★2026-12-07 更新：本目录 = 永久退役（不是「冻结待解」）。**
> v4（`../wcn7861-bt-v4-20261206/`，**2026-12-07T05:22:22Z 已投**，`Result: 250`、lore 200、patchwork `15060414` `new`）
> 换成了维护者更接受的做法：**不新建 `qcom,wcn7861-bt.yaml`**，而是在既有 `qcom,wcn7850-bt.yaml` 里写成 fallback 对
> `qcom,wcn7861-bt, qcom,wcn7850-bt`（+ 对 WCN7861 强制 `firmware-name`）。
> 因此本目录两枚都**没有投出去的必要**：1/2（新建 binding）= 被 v4 编辑既有 yaml 取代；
> 2/2（`hci_qca` 加 WCN7861 匹配项）= **本来就不需要** —— fallback 对让既有 `qca_soc_data_wcn7850` 直接匹配，
> 驱动侧零改动（v4 的 commit message 已写明这点）。下面的「解冻三条件」**作废**，不再尝试解冻。

**历史状态（2026-12-05 裁定，已被上条取代）：冻结，不发。** 原因 = 维护者当面点名：v1 与 v2 同一 UTC 日相隔 3 小时重投（PITFALLS **#847**）。原因 = 维护者当面点名：v1 与 v2 同一 UTC 日相隔 3 小时重投（PITFALLS **#847**）。现由 `scripts/send-rate.py` 硬拦：同日 `family:wcn7861-bt` / `holtmann.org` / `linux-bluetooth@vger.kernel.org` 等 8 个频率键已用满 ⇒ `send-preflight` G8、`send-approval --request/--approve`、本目录 `SEND.sh` 门 2 三处同时拒发。

解冻条件（三条都要）：
1. 先回 Krzysztof 那封（致歉 + 说明频率已成硬门）—— **由用户本人发**（2026-12-05 用户裁定）；参考草稿 `out/mail-20261205/reply-marcel-rate.md`（agent 起草，用户自行取舍）；
2. 与 v2 间隔 ≥ 36 h（不是跨 UTC 日就发）；
3. v3 只在**有实质 review 需要回应**时投，不为自家 CI 样式项单独重投一版。
