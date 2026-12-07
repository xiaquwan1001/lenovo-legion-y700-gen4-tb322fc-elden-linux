# SENT — wcn7861-bt-v4-20261206（2026-12-07T05:22:22Z，1 封，`Result: 250`）

## 批准链（可核）

| 步 | 读数 |
|---|---|
| 用户放行 | 2026-12-07 会话内「第一个可以发」⇒ 对应 `TASKS/HUMAN.md` **H1** |
| 申请单（当日重生成） | `out/mail-20261207/APPROVAL-REQUEST.md`（`requested_utc 20261207T052203Z` 前后，内容指纹 `66905f71…731ed`） |
| 批准 | `bash scripts/send-approval.sh --approve --series patches/upstream/wcn7861-bt-v4-20261206 --by xuqianhui` ⇒ `status: approved`、`approved_utc 20261207T052219Z`、`fingerprint == current`（内容未变） |
| 当日 preflight | `reports/artifacts/send-preflight/wcn7861-bt-v4-20261206-20261207T052150Z.txt` ⇒ **`PREFLIGHT_OK`**（G1 apply clean on `t86-7.4-rc5` / G2 / G3 checkpatch / G4 rcpt / G5 msg-style / G6 四列表 / G8 10 键全 clear） |
| 频率门 | `send-rate.py --record` 已落 `versions/send-log.tsv`（`2026-12-07T05:22:22Z`，9 键） |

## 投递读数

```
Subject: [PATCH v4] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback
Date: Mon,  7 Dec 2026 13:22:22 +0800
Message-ID: <20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>
Result: 250        （1 封，rc=0）
```
- 收件人：To 3（Marcel / Luiz / linux-bluetooth）+ Cc 10（brgl / robh / krzk+dt / conor+dt / Balakrishna / Rocky / devicetree / linux-arm-msm / linux-kernel）；实发前 dry-run 的 `RCPT TO` 13 行全列。
- 原文日志：`logs/sent-20261207T052222Z.txt`；dry-run：`logs/dry-run-20261207T0521*.txt`。

## 归档复核

| 面 | 读数 |
|---|---|
| lore（主判据） | `https://lore.kernel.org/all/20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz` ⇒ **http 200**（第 1 次 404、20 s 后 200，3 597 B）；`/raw` 可取，`Authentication-Results: smtp.subspace.kernel.org … smtp.remote-ip=202.38.64.46` |
| patchwork | **已入档**（发送后 ~25 min 复查）：`project=395(bluetooth)` + `submitter=xiaqinghuan@mail.ustc.edu.cn` ⇒ **id `15060414`、state `new`、date `2026-12-07T05:22:22`**，标题 `[v4] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback`。（发送后 3 min 首查时尚未出现 = 索引滞后，非投递问题） |

## 口径决定（记一笔，免得下轮重推）

- **不另发「答 Krzysztof」的回信**：v4 本身（commit message + 点名 Cc `krzk+dt`）就是对他的回答，且当日 `devicetree/kernel.org/linux-arm-msm/linux-kernel` 四键已被本封占满（`send-rate.py --check` ⇒ rc=1，4 键 BLOCKED）⇒ 同日再发一封回信正是 Marcel 抱怨过的「same day multi-version」形态。若他在 v4 上再问，再逐条答。
- 草稿 `reports/wcn7861-reply-draft-r34-20261206.md` 保留作素材，**不再作为待发件**。
