# 退信审计：aw88461 三版共 9 封退信，真因 = Cc 里的下游死地址（2026-12-01）

> 触发：用户报「最近有好几条退信」，示例为 v3 的 14:03:11 那封（`wanweidong.a@awinic.com` → 实为 `wangweidong.a@awinic.com`）。
> 结论先行：**不是投递失败，也不是列表拒收** —— 三版各 3 封退信，全部指向**同一个收件人**，
> 而该地址来自**下游树的 MAINTAINERS**，上游根本没有；其余收件人（列表 + 维护者）每封都是 `Result: 250`。
> 已加机检门 `scripts/mail-rcpt-check.py`（含两条阴性对照），并把来源纪律写进 `PITFALLS #808`。

## 1. 退信清单（USTC INBOX，seq 号 = `read-mail-ustc.py` 输出）

| seq | 时间（+0800） | 对应发送 | 命中地址 | 回执 |
|---|---|---|---|---|
| 10529 / 10530 | 2026-11-30 23:29:06 | aw88461 **v1**（23:28 发） | `wangweidong.a@awinic.com` | `554 RCPT (…) dosn't exist` |
| 10534 | 2026-11-30 23:29:20 | 同上（driver 那封） | 同上（HTML 报告内） | 同上 |
| 10546 / 10547 / 10548 | 2026-12-01 07:48:04–05 | **v2**（07:47 发） | 同上 | 同上 |
| 10560 / 10561 / 10562 | 2026-12-01 14:03:45–47 | **v3**（14:03 发） | 同上 | 同上 |

- 8 天窗口内与本项目相关的退信 = **9 封**，另 1 封 `githubaccount56556@proton.me`（11-25，与本项目无关）。
- **3 封/次** 的构成 = cover + `0001-binding` + `0002-codec` 各一封 ⇒ 每封都只死在这一个地址上。
- 列表侧证据：`patches/upstream/aw88461-20261201-v3/logs/sent-20261201-140310.txt` 三封全 `Result: 250`；patchwork `15040458/15040459` state=new。

## 2. 地址来源（为什么会被写进 Cc）

| 线索 | 事实 |
|---|---|
| `patches/upstream/m3-3-2026-10-13/README.md:41` | 当日说明「树根跑 `get_maintainer.pl` 取收件人（binding 维护者 Weidong Wang <wangweidong.a@awinic.com>）」 |
| 同目录 `0002-*.patch:39` | 该补丁甚至**新增**了 `+M: Weidong Wang <wangweidong.a@awinic.com>` 的 MAINTAINERS 行 |
| 上游树 `fe6ff8d5d675c:MAINTAINERS` | `AW88395` **0 命中**（只有 `AWINIC AW99706` 背光条目，维护者是别人） ⇒ 上游从没登记这个地址 |
| 现查探测（2026-12-01） | `awinic.com` MX = `mx1.qiye.aliyun.com`，返回 `Reject by behaviour spam at Rcpt State`（按行为拒，不再是 `dosn't exist`） |

⇒ 两个独立错误叠在一起：**① 名单来自下游树**（上游没有该条目）；**② 11-30 起的实测退信已证明该邮箱不存在**，但三版 SEND.sh 沿用同一份 Cc。

## 3. 新门：`scripts/mail-rcpt-check.py`

```sh
scripts/mail-rcpt-check.py --selftest                                   # 离线：6 条解析/分类断言 + 2 条阴性对照
scripts/mail-rcpt-check.py --from-send-sh patches/upstream/<系列>/SEND.sh
```
- 三态：`OK`（2xx）/`REJECTED`（5xx **且回执点名收件人**）/`UNKNOWN`（其余，含探测源被封、4xx、超时）⇒ 退码 0/1/0。
- **阴性对照（为什么不会恒红）**：`Client host [x] blocked using zen.spamhaus.org`（本机出口被封）与 `503 bad sequence`（本机 smtp）都判 `UNKNOWN`，**不**判 REJECTED。
- **探针 `MAIL FROM` 必须非空**：空发件人是 bounce 语义，`linux-sound@vger.kernel.org` 会回「Auto-replies and bounces…」= 假红（本轮已踩到并修正）。
- 本机现状：`dri-devel`/`linux-kernel`（subspace）/`mripard@kernel.org` 均因**出口 IP 36.59.148.173 被 spamhaus/行为拒**判 UNKNOWN ⇒ **探针不能当「列表不可用」的证据**；列表实际收信历史为 250。

## 4. 处置

1. **Cc 名单**：awinic 地址从**后续版本**的 SEND.sh 里删掉（已发版本目录保持原样 = 历史记录，不改写）；若确实要找厂商，用上游 MAINTAINERS 的现址。
2. 发信前跑一次 `mail-rcpt-check.py --from-send-sh …`；`REJECTED` 必须清零或写明保留理由。
3. 已发的 v1/v2/v3 **不重发、不补发说明**（列表侧已完整收到；再发只会多一轮噪声）。
4. 纪律落盘：`PITFALLS #808`（来源 + 探针两条坑）。

## 5. 复跑命令

```sh
python3 ~/.local/bin/read-mail-ustc.py --days 3 --grep bounce --limit 40
python3 scripts/mail-rcpt-check.py --selftest
scripts/mail-rcpt-check.py wangweidong.a@awinic.com
scripts/mail-rcpt-check.py --from-send-sh patches/upstream/aw88461-20261201-v3/SEND.sh
```
