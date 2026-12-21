# 发信频率门（send-rate）—— 2026-12-05 事故与机制化

> 触发：维护者 Krzysztof Kozlowski 2026-12-05 回信
> “v1 was sent three hours before. I think you just keep ignoring our feedback - you were told
> multiple times you send too many versions the same day.”
> 本条 = 事故读数 + 判据口径 + 接线位置 + 复现命令；PITFALLS 条目 **#847**。

## 0. 数字结论（每行可复算）

| 项 | 读数 | 命令 |
|---|---|---|
| v1 发出 | `2026-12-05T01:59:45Z`（`Result: 250` × 3） | `patches/upstream/wcn7861-bt-20261205/SENT.md` |
| v2 发出 | `2026-12-05T05:00:48Z`（`Result: 250` × 3） | `patches/upstream/wcn7861-bt-v2-20261205/SENT.md` |
| 间隔 | **3 h 01 m，同一 UTC 日** | 两份 `SENT.md` 时间戳 |
| 两版收件人集合 | **完全相同**（11 地址：To 3 + Cc 8） | 两份 `logs/sent-*.txt` 的 `RCPT TO:` |
| 历史同类（台账回填现算） | `nt36536-ts` 2026-12-02 **5 次**；`drm-panel-failed-state` 2026-12-04 **2 次** | `python3 scripts/send-rate.py --stats --days 30` |
| 回填事件总数 | **36 条**（另有 3 份日志无 `RCPT/Result:250`，跳过并列名） | `python3 scripts/send-rate.py --backfill` |
| 新门自检 | **PASS=20 FAIL=0**（含 6 条 NEG） | `python3 scripts/send-rate.py --self-test` |
| v3 现态 | **被拦**（8 个频率键当日已满） | `python3 scripts/send-rate.py --check --from-send-sh patches/upstream/wcn7861-bt-v3-20261205/SEND.sh` ⇒ rc=1 |

## 1. 根因（不是漏跑门，是门里没这一面）

既有三道门判的都是「能不能发这一版」：

| 门 | 判什么 | 不判什么 |
|---|---|---|
| `send-preflight.sh` G1–G7 | 树可应用 / claim / checkpatch / RCPT / 风格 / 订阅 / blob 漂移 | 收件人**今天已经收过几次** |
| `send-approval.sh` | 用户是否看过这一版（指纹一致） | 频率 |
| `SEND.sh` | receipt 绿且 <24 h、已批准 | 频率 |

⇒ 三处全绿仍可一天投三版。台账 `versions/send-log.tsv` 一建就看出这不是偶发：同一天多版在 12-02 已发生过一次（5 次）。

## 2. 口径（`scripts/send-rate.py`）

- **个人地址 → 键 = 域**（`holtmann.org` / `kernel.org` / `gmail.com`）：一个人一天只该收到我们一个版本。
- **邮件列表 → 键 = 列表地址**（`linux-bluetooth@vger.kernel.org` ≠ `devicetree@vger.kernel.org`）：列表是不同受众。
- **系列族 → 键 = `family:<名>`**（反复剥 `-v\d+`/`-日期` 后缀）：直接对住维护者那句「too many versions the same day」。
- 上限默认 **1 次/天**（UTC 日界，`--cap` 可调）；`--warn-hours 24` 另给**非阻断**冷却 WARN（跨 UTC 日也提醒）。
- 台账**从发送日志回填**（`--backfill`，按 `(series, msgid 集合)` 幂等）：不依赖人记，漏记也不会让门变绿。
- 散件（`out/mail-*/` 的回信/ping）不参与「系列族」维度，只按收件人域/列表卡频率。

## 3. 接线（三处；任一未接就能绕过）

| 位置 | 行为 |
|---|---|
| `scripts/send-preflight.sh` **G8**（默认硬门） | rc=1 ⇒ `PREFLIGHT_FAIL`，且先跑一次 dry-run `--backfill` 保证读数最新 |
| `scripts/send-approval.sh` `rate_gate()` | `--request` 连申请单都不生成；`--approve` 也批不下来 |
| `patches/upstream/SEND-TEMPLATE.sh` **门 2** + `wcn7861-bt-v3` 的 `SEND.sh` | 真发前最后一次当场读数；发完自动 `--record --from-log` |

`bash scripts/send-preflight.sh --self-test` **5/5 rc=0**；`bash scripts/send-approval.sh --selftest` **pass=11 fail=0**。

## 4. 实测（本轮真跑，非构造）

```
$ bash scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v3-20261205 \
      --send-sh patches/upstream/wcn7861-bt-v3-20261205/SEND.sh --no-rcpt
...
[FAIL] G8 今日已给同一域/列表/系列族发过 ⇒ 拒发（等下一个 UTC 日；别再同日投第二版）
VERDICT: FAIL
PREFLIGHT_FAIL wcn7861-bt-v3-20261205 reports/artifacts/send-preflight/wcn7861-bt-v3-20261205-20261205T150350Z.txt ...

$ bash scripts/send-approval.sh --request --series patches/upstream/wcn7861-bt-v3-20261205
❌ 频率门拒：当日已给同一域/列表/系列族发过（等下一个 UTC 日；见 scripts/send-rate.py --stats）
```

## 5. v3 处置裁定（2026-12-05 晚，父代理）

**冻结不发**，写进 `patches/upstream/wcn7861-bt-v3-20261205/README.md` §处置状态。解冻三条件：
① 先回 Krzysztof 那封 —— **用户本人发**（2026-12-05 用户裁定；agent 草稿 `out/mail-20261205/reply-marcel-rate.md` 仅供参考）；② 与 v2 间隔 ≥ 36 h；
③ 只在有实质 review 需回应时投，**不再为自家 bluez CI 样式项单独重投一版**。

同时更正一处旧台账错误：v3 的 README 原写「v2 未投」，与 `wcn7861-bt-v2-20261205/SENT.md`（实发 250×3）矛盾，已改。

## 6. 未做 / 下一步

- 未接进 `check-doctor`（频率门依赖收件人集合与当天台账，doctor 是离线全量门，接进去会每天红/假红）⇒ 保持只在发送路径上硬拦。
- 未做「人工 override」：需要时必须改 `--cap` 并留理由，脚本没有静默放行口子（有意为之）。
- 其余 24 份历史 `logs/sent-*.txt` 已回填；3 份无 `RCPT/Result:250` 的日志（早期待发件/手工 ping）跳过并列名，不算频率事件。
