# send-rate 日限层：答复不再占系列额度（2026-12-11，L0 修）

> 触发：r74 两封回信（`2026-12-11T02:11:45Z` / `02:11:50Z`）记进台账后，
> `send-rate.py --check --from-send-sh patches/upstream/aw88461-followup-20261210/SEND.sh`
> 判 **7 个键全 BLOCKED**（`devicetree@vger` / gmail.com / kernel.org / lkml / linux-sound@vger /
> perex.cz / suse.com），而 `.pi/AGENT-OPS.md` §7 ③ 写的是「答复不受 ①② 限」。
> 即：**同日先回一封评审，当天就再也发不出系列**——与维护者口径（该回的要回、别拖）相互打架。

## 成因（文件:行）
`scripts/send-rate.py:check()` 的日限层遍历当日全部台账行，**没按 `event_kind()` 过滤**；
节奏层（`check_pace`）与地址层（`check_replies`）早就只算各自类别，唯独日限层漏了。

## 改法（最小改动）
`check()` 增加一行过滤：`event_kind(r["series"]) != "series" ⇒ skip`（+ docstring 写明为什么）。
不放宽任何 series 判据：同日已有一个 series 仍拦（selftest 里两条 NEG 钉住拦截力）。

## 读数（原始）
```
$ python3 scripts/send-rate.py --self-test
PASS=45 FAIL=0            # 原 42/0，新增 3 条（1 正 2 负）

$ python3 scripts/send-rate.py --check --from-send-sh patches/upstream/aw88461-followup-20261210/SEND.sh
  devicetree@vger.kernel.org   clear     ... 8 键全 clear
rc=0                      # 修前：7 键 BLOCKED、rc=1
```

## 影响面 / 回退
- 只影响「当日已有 reply 行」时的判定；无 reply 行时结果逐字节不变。
- 回退 = 还原 `check()` 那一行过滤（单行 revert，无数据迁移）。

## 连带
- `out/mail-r74/SENT.md` §5 记的那条「门禁语义不一致」**已修**，那句「需要时用 `--override-reason`」不再必要。
- aw88461 11 枚系列（H35）**投前** `send-rate --check` rc=0（2026-12-11T03:58Z 已实发 11/11；**投后**同日重发复跑 rc=1 = 设计内拦截，不是回归）；重投仍取决于用户批准 + `send-approval` 指纹一致 + preflight。
