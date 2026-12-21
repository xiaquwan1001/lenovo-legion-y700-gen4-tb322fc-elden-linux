# 投递轮账 —— 2026-12-06 下午（第三十七轮 E lane）

> 性质：**1 封真发**（elden DTS v10 `2/2` delta，2 邮件）。W1/R1/R2 lane 的读数不在本文件（各自报告）。
> 依据：用户 2026-12-06 会话授权「开始新一轮任务。派子代理。可以发邮件，但是注意每个投递对象的频率」。

## 0. 投递对象与频率判定

| 项 | 读数 |
|---|---|
| 件 | `patches/upstream/elden-dts-v10-delta-20261205/`（cover + 1 枚，`base-commit: ca0eb21c2777`） |
| 收件人 | To 2（`andersson@kernel.org`、`konradybcio@kernel.org`）+ Cc 8 |
| 频率键（`send-rate.py`，判定日 2026-12-06） | **6 键全 clear**：`devicetree@vger` / `linux-arm-msm@vger` / `linux-kernel@vger` / `kernel.org` / `family:elden-dts` / `mail.ustc.edu.cn` |
| 当日其它投递 | **无**（`versions/send-log.tsv` 12-06 仅本行；12-05 的 wcn7861 v1/v2/reply 已过 UTC 日界） |
| 同日必须避开的件 | **WCN7861 v4**（同 `kernel.org` / `linux-arm-msm` / `linux-kernel` 键）⇒ H1 顺延 12-07 及以后 |

## 1. 闸门链（按执行顺序）

| 闸 | 读数 |
|---|---|
| `send-approval --request` | 20261206T124030Z，指纹 `f99fc8a6b2ac…`，申请单 `out/mail-20261206/APPROVAL-REQUEST.md` |
| 用户授权 | 2026-12-06 会话原话（见本文件头）⇒ `--approve --by xuqianhui`（指纹复核一致，rate_gate clear） |
| `send-preflight.sh` | 当场重跑 20261206T140410Z = **`VERDICT: OK`**（G1 apply 绿 / G2 claim 绿 / G3 0 ERROR / G5 GREEN / G4 无 REJECTED / G6 订阅 confirmed / G8 6 键 clear），基线 `~/src/qcom-for-next@for-next 1745cacf888d` |
| `SEND.sh` 门 0/1/2/3 | receipt 绿且 age=31 s ✓ / 批准且指纹一致 ✓ / 频率 6 键 clear ✓ / keyring 可取 ✓ |

> **本轮对 `SEND.sh` 的唯一改动**：把原「只备料 ⇒ `--send` exit 99」换成模板的三道硬门 + 真发段（preflight/批准/频率/凭据 → `git send-email` → `Result:250 ×2` 断言 → 自动 `send-rate --record`）。
> 投出件（`*.patch`）**未改**，指纹不变。

## 2. 发出与归档（发出后 ≈6 min 现查）

| 枚 | Subject | Message-ID | lore |
|---|---|---|---|
| 0/1 | `[PATCH 0/1] …camera PMIC inputs` | `<20261206140441.3420706-1-…>` | `all` **200**（5 645 B） |
| 1/1 | `[PATCH 1/1] …describe camera PMIC inputs` | `<20261206140441.3420706-2-…>` | `all` **200**、`linux-devicetree` 200（5 646 B）、`linux-arm-msm` 200（3 642 B） |

- SMTP：**`Result: 250` × 2**（`logs/sent-20261206T220441Z.txt`）。
- 认证：`spf=pass` / `dkim=pass (d=mail.ustc.edu.cn)` / `dmarc=pass`，`smtp.remote-ip=202.38.64.46`。
- patchwork：新系列 **`1233413`**，patch **`15058937` `new`**，cover `14181407`。
- 频率台账：`versions/send-log.tsv` `2026-12-06T14:04:40Z`（SEND.sh 自动 `--record`）。
- 旧 v10 `2/2`（patchwork `15024580`）仍 `new`：本 delta 是增量而非重投，**不代其改状态**。

## 3. 台账/文档同步

- `patches/upstream/elden-dts-v10-delta-20261205/SENT.md`（新，含批准链/归档/patchwork 复核）。
- `TASKS/HUMAN.md`：H12 移入「已完成」；H11 指针改指 H13；H1 加「最早 12-07」频率说明。
- `TASKS/next/T7.md`：新增「delta 已实发」结论段与新的验收判据（归档/patchwork/评审）。
- `TASKS/NEXT.md` T7 行：状态改为「已实发，只等归档/评审」。
- `out/mail-20261209/README.md`：12-10 名额空出的说明（四封 ping 排期不变）。

## 4. 本轮**没有**做的事

- 没发 WCN7861 v4（H1 仍待放行 + 频率门同日冲突），没发 12-09 批的任一 ping，没给 pstore 发第二封 ping（H13 未放行）。
- 没有改任何其他系列的投出件；没有推 patchwork state。
