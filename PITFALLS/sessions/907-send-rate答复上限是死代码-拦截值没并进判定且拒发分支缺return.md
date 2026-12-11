# #907 `send-rate.py` 的「答复 3 封/天」上限是死代码：拦截值算出来了却没并进判定，且拒发分支缺 return

## 结论

2026-12-11 分诊子代理实测：同一地址当日答复已 5 封（超过自定上限 3），`send-rate.py --check` 仍 **rc=0**。
两处断链，缺一条就足以让它「看起来在工作」：

- **断链 1（判定）**：`check_replies()` 返回的 `reply_blocked` 在 `kind == "reply"` 分支被赋值，但
  `blocked_all = set(blocked) | pace_blocked` **没有并入它** ⇒ 拦截值算完即丢。
- **断链 2（退码）**：`if blocked_all: if kind == "reply": print("❌ 拒发…")` 之后**没有 `return 1`**，
  落到函数末尾的 `return 0` ⇒ 即使并进判定，退出码仍是绿。

## 判据（可复跑）

```sh
# 造 3 行同日同址 reply 台账后跑真实 CLI（别只测函数）：
python3 scripts/send-rate.py --check --ledger <tmp-ledger> \
        --series reply-demo-20261210 --date 2026-12-10 --to marco.giunta@outlook.it
# 期望 rc=1；修前 rc=0
python3 scripts/send-rate.py --self-test      # 修后 47 PASS / 0 FAIL（新增 5 个用例）
```

**判别力**：新用例走**子进程跑真实 CLI**（不复制公式）——这是关键，只测函数时断链 1 和断链 2 各自都能躲过。

## 为什么这类 bug 特别危险

`send-rate.py` 是**外发前唯一机械闸**（`send-preflight` G8 直接调它）。答复类别又有意不占人域/列表/系列族额度，
所以它是「唯一挡刷屏的那条线」。它静默失效时：

- 报告与 runbook 会照抄「`send-rate --check` rc=0 ⇒ 频门 clear」（r78 的 ping-06 预演、r79 分诊前的多封回信都这么写过）；
- 而真实状态是「今天已回 5 封」，维护者会把它读成刷屏（Marco 2026-12-10 的投诉正是这个主题）。

⇒ **口径**：凡在报告里写「频门 rc=0」，必须同时写类别（series/reply）与当日同址已用数；只写 rc 不算证据。

## 修法（2026-12-11，已在树内）

- **修 1**：`check_replies()` 返回 `(当日最大已用数, 达上限的地址集合)`（原来是 bool，信息不足）。
- **修 2**：`blocked_all = set(blocked) | pace_blocked | set(reply_blocked)`。
- **修 3**：reply 拒发分支补 `return 1`。
- **修 4**：selftest 从 42 增到 47，新增 = 3 个返回值断言 + 2 个 CLI 接线用例（rc≠0 / 次日 rc=0）。

## 指针

`scripts/send-rate.py`（`check_replies` / `blocked_all` / reply 拒发分支）、
`reports/mail-triage-20261211-d.md` §3（发现过程与原始读数）、`reports/send-rate-reply-semantics-20261211.md`（同一主题的上一轮语义修复）。
