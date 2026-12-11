# 12-12 ping-06 预演（r79 追加，2026-12-11 20:1x CST）

> 目的：明天（12-12）要实发 M6 DSI-PHY 的 ping-06，今天把能预演的部分跑一遍，把「明天才暴露的坑」提前打掉。
> runbook = `out/mail-r78/runbook-20261212.md`；**本轮改它的步 3（原命令用法错误）**。

## 0 读数

| 步 | 命令 | 读数 | 判定 |
|---|---|---|---|
| 2 信封 | `python3 out/mail-r76/build-envelope.py out/mail-20261209/ping-06-m6-dsi-phy.txt` | 输出 `out/mail-20261209/ping-06-m6-dsi-phy.envelope.txt`（40 行 / 1530 B），sha256 前 24 = **`0d72963d2a55365d65fe953c`** = r78 预演值 | ✅ 草稿未变 |
| 4 台账门 | `bash out/mail-20261209/gate.sh` | 首跑 **rc=1**，唯一 FAIL = `D4 台账被改动：sha 919ff7ab…/行 76 ≠ guard 346666a5…/行 75` | ⚠️ 合法变更（见 §1） |
| 4′ 刷新 guard | `bash out/mail-20261209/gate.sh --refresh-guard` | 旧 `346666a529b0…/75` → 新 `919ff7abccb7…/76` | ✅ |
| 4″ 重跑 | `bash out/mail-20261209/gate.sh` | **rc=0**（D1–D8 全过；D7 负控 = P3 面拦 / 无关收件人放） | ✅ |

## 1 D4 为什么红：今天合法写过一次台账

r79 当天给 `versions/send-log.tsv` 补记了 M8 回 Konrad 的那封（`2026-12-11T11:32:27Z`，
`--record` 写 `source=manual`，+1 行）——**不补记会让明天的答复额度少算 1 封**（见 `PITFALLS #907` 的口径）。
所以这是**合法变更**，按 gate 的口径必须 `--refresh-guard` 并写理由；本文件即理由。

## 2 runbook 步 3 的口径错误（已改）

原命令：

```sh
scripts/send-preflight.sh --send-sh out/mail-20261209/build-envelope/ping-06.txt --base v7.3.6
```

实测 **rc=2 + 打印 usage**：`--send-sh` 的语义是「一个 SEND.sh **脚本**」（模板契约：读 `PREFLIGHT_OK`
receipt、判 24 h、判指纹），不是「一封信的信封 txt」。而 ping-06 是**普通邮件**（不是 patch 系列），
`send-preflight` 的 G1–G7（apply/claim/checkpatch/…）对它没有对象。

⇒ 更正为：**ping 类不做 `send-preflight`**，当日门禁 = 步 1 频门（`send-rate --check --date …` 与节奏层 as-of 复算）
+ 步 4 `gate.sh`（D1–D8）+ `send-approval` 二次核对。runbook 已按此改写，并把「`--send-sh` 只接 SEND.sh」写成一句硬提示。

## 3 明天仍待办（预演覆盖不到的）

1. `date -u` 确认过 `2026-12-12T00:00Z` 后再跑步 1 频门（`PITFALLS #905/#902`：`--date` 不移动节奏层，必须配 as-of 复算）。
2. `out/mail-r76/rate-matrix-r76.py` 的 as-of 复算读数归档。
3. 实发后 10 min 内 lore `?q=<MID>` 200 + `send-rate --record` + `SENT.md` 记账。

## 4 命令（可复跑）

```sh
cd /home/xuqianhui/y700-elden
python3 out/mail-r76/build-envelope.py out/mail-20261209/ping-06-m6-dsi-phy.txt
sha256sum out/mail-20261209/ping-06-m6-dsi-phy.envelope.txt | cut -c1-24   # 000d72963d…
bash out/mail-20261209/gate.sh                                             # rc=0
```
