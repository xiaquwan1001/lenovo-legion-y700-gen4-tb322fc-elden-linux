# WCN7861 Bluetooth：v3 备料（2026-12-05，**未发出**）

> 沿革：v1 = `../wcn7861-bt-20261205/`（已投，MIDs 见其 `SENT.md`）；v2 = `../wcn7861-bt-v2-20261205/`（**未投**）。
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

**未发**，等用户批准（与 12-09 四项上游 ping 同批决策；`sch-20261205-236ac9` 只出申请单，不发送）。
