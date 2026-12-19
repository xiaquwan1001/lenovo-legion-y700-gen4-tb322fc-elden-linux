## #815 列表投递前必须确认订阅真的完成：Mailman 3 的 `nonmember hold` 会静默扣审，唯一正面判据是 Welcome 回执

- 事实（2026-12-01 现查）：`aw88461` v1/v2/v3 **共 9 封**被 alsa-devel 以
  `The message is being held because: The sender is in the nonmember hold list` 扣审，归档侧 0 命中；
  而此前台账写「11-29 已 subscribe+confirm」——**Sent Items 全时窗扫描里根本没有发给 alsa-devel 的订阅信**，即从未订阅。
  补办（`join` → `alsa-devel-request@alsa-project.org`，再回 `confirm <token>`）后 **13:42:47Z 收到 Welcome**，订阅才成立。
- 判据：① 订阅入口只能从**列表自己发出的信头**取（`List-Subscribe: <mailto:<list>-join@…>`；Postorius 网页版要登录态）；
  ② **唯一正面判据 = 收到 `Welcome to the "<list>" mailing list`**，`Confirmation email sent`/`Confirmed` 只证明命令被处理；
  ③ 投递侧「进没进归档」仍要抓 `lore /all/<MID>/t.mbox.gz`（`#814`），`nonmember hold` 不会体现在 250 的 SMTP 回执里。
- 规约：任何新列表首次投递前跑一次订阅检查并把 Welcome 的 Message-ID 记进 `out/mail-*/SENT.md`；
  `SEND.sh` 预检里对「首次投递到某列表」加一条提示（不做自动拦，避免误伤已订阅场景）。
- 机器化（同日）：`scripts/mail-sub-check.py --verify/--preflight`（已接 `send-preflight.sh` G6 档）+
  台账 `versions/mail-subscriptions.tsv`（19 列表：confirmed 17 / unknown 2）。定因链 =
  `archive/20261219-reports-old/mail-channel-hardening-20261201.md`（alsa-devel 未订阅却投 9 封全 hold 的核实与黑名单机制化），
  巡检口径 = `archive/20261219-reports-old/mail-triage-20261201.md`（邮件巡检：通道状态与否定类回信检索方法）。
- 证据：`archive/20261219-reports-old/alsa-devel-subscribe-20261201.md`（入口/命令/4 次轮询/回执 UID `10593`/`10595`）、`out/mail-20261201/SENT.md §5`。
