# 第三十八轮（2026-12-06 UTC 下午→晚，22:4x CST）lane 表

> L0 = 本会话。开工核实：`scripts/recent-sessions.sh 3`、`TASKS/sessions/2026-12-06-第三十七轮.md`、
> `scripts/device-ctl who` = 平板在线 Linux（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）；
> `docs-health --brief` = 0 FAIL / 0 WARN（183 文档）；`check-progress-counts` 口径不变（G1 36/38、G2 10/13）。
> 用户本轮原话：「整理待办并派发」＋「建议派一个用于拆分和精简文档」。
> 现状读数：`bot-review-check --offline` 未核 13 / 未投递 17（R37 收口值）；`git status` clean（HEAD `efdd2767d9`）。
> 未投递/在飞都不由本轮改判：未发的一律只备料，**本轮零外发**（除 D10 只读）。

## lane 表

| lane | 类型 | 边界（只写这些） | gate | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **DOC** 文档拆分精简 | worker | `TASKS/UPSTREAM.md`、`TASKS/sessions/2026-12-06-§7增量叙事下沉.md`（新建）、`reports/doc-trim5-20261206.md`（新建） | `bash .pi/plans/2026-12-06-第三十八轮/gate.sh DOC` | 无 | 纯本地 |
| **CAL** 发信日历与备料 | worker | `out/mail-20261209/**`、`versions/mail-subscriptions.tsv`、`reports/mail-calendar-r38-20261206.md`（新建） | `bash .pi/plans/2026-12-06-第三十八轮/gate.sh CAL` | 无 | 离线 `send-rate.py --check`；联网 `mail-sub-check` ≤1 req/s |
| **T110** droidloom Debian 回帖备料 | worker | `out/mail-20261206-droidloom106/**`（新建）、`reports/droidloom-t110-106-reply-r38-20261206.md`（新建） | `bash .pi/plans/2026-12-06-第三十八轮/gate.sh T110` | 无 | `gh api` 只读，≤1 req/s |
| **D10** 通信巡检（每轮必派） | researcher（只读） | 只写 `reports/d10-monitor-r38-20261206.md` | `bash .pi/plans/2026-12-06-第三十八轮/gate.sh D10` | 无 | lore/IMAP/glab 只读，串行 ≤1 req/s |

**互斥**：四 lane 写入路径两两不相交（见上表）；`TASKS/UPSTREAM.md` 只有 DOC 能碰；`patches/upstream/**` 本轮**无人可写**。
**零外发范围**：DOC/T110/D10 一律不写邮件、不投 MR、不写设备；CAL 只出草稿与 `send-rate --check` 读数，**不 `SEND.sh --send`、不 `--record`**。
**禁止**：任何 lane 都不得 `git commit` / `git add`（L0 收尾统一提交）；不得改 `scripts/`、`TASKS/README.md`、`TASKS/HUMAN.md`。

## DOC 任务要点（目标：`TASKS/UPSTREAM.md` 83 352 B → ≤ 72 000 B）

1. **只搬不删**：把 §7 的「一次性增量叙事」块（典型形态 `> **★2026-1x-xx …）` 逐字搬进
   `TASKS/sessions/2026-12-06-§7增量叙事下沉.md`（新文件，头部写清来源/区间/基线 sha256/回滚命令）。
   **逐字 = 逐字节**，不改标点、不改全角、不重排；搬走处留一行指针（`⟪已下沉：…⟫` 形态，照 §7 既有写法）。
2. **必须留在 §7 的（不能搬）**：`| M…` 台账行（`| M1 |`…`| M12 |`、`| M9-收口 |`）与 G-E/N 缺口台账表行；
   口径/规则行 —— 含「投递口径（★2026-11-27」「归档复核口径」「上游化规则/违例清单」「发信频率政策」整节、
   「Mark Brown 对 `widgets` 措辞的硬要求」、「## 指针（」、「M 系列的当前状态只读上面」；
   最后一条 M 行**内嵌的当前状态**（每行行内 ★ 段是权威读数，不得搬走）。
3. 搬完在 `reports/doc-trim5-20261206.md` 写：搬走区间清单（原文行号）、搬走字节数、逐字证明（sha256 对照）、
   指针清单、回滚命令、门禁读数、`docs-health` 读数。
4. **验收**：`gate.sh DOC` rc=0（含「原文件每一行都能在新文件 ∪ 归档文件里按出现次数找回」的多重集校验 ⇒ 丢内容必红）。

## CAL 任务要点（12-07 → 12-16 每 UTC 日一封，键不撞）

现状：`out/mail-20261209/` 已有四稿（A2 12-09 / P3 12-11 / camss 12-12 / dwc3 v17 12-14），
但 R37 另排了 `aw86927 ping`=12-08、`m6-dsi-phy ping`=12-10、`coresight v2 ping`=12-13（条件件）、
**H13 pstore ping2 建议 12-09（与 A2 同日 ⇒ 撞键，必须改日）**，且 12-07 名额属 WCN7861 v4。

要求：
1. 出 `out/mail-20261209/CALENDAR.tsv`（**机器可读真源**）：`file<TAB>utc_day<TAB>to<TAB>cc<TAB>series<TAB>rc`，
   覆盖 12-07 WCN7861 v4（指 `patches/upstream/wcn7861-bt-v4-20261206/SEND.sh`，不出新稿）+ 上述全部草稿；
   行内 `rc` 必须是**当场跑出来的** `send-rate.py --check --to … --cc … --date … --series …` 退出码。
2. 补三份缺稿：`ping-05-aw86927.txt`（12-08）、`ping-06-m6-dsi-phy.txt`（12-10）、`ping-07-coresight.txt`（12-13 条件件）。
   收件面按 `reports/ping-candidates-r37-20261206.md` 的三道核对结论逐字取（aw86927 补 Griffin；dsiphy To 用 `lumag@kernel.org`；
   coresight 若 `coresight@lists.linaro.org` 仍 `unknown` ⇒ **显式不 Cc** 并在稿里注明）。
3. 把 H13 pstore 第二封 ping 的收件面按审计改对：补 `linux-fsdevel@vger.kernel.org` + VFS 维护者
   （viro/brauner/jack 现址以 `MAINTAINERS` 现算为准）、**删** `linux-arm-msm@`；落 `ping-08-pstore-v1-ping2.txt`，
   并给出建议日（须与其它稿键不相交）。
4. `linux-fsdevel@` 与 `coresight@lists.linaro.org` 的订阅前置：**只写清动作与命令**（`versions/mail-subscriptions.tsv`
   里 status 保持 `unknown` 直到拿到 Welcome）；订阅信草稿放 `out/mail-20261209/subscribe-*.txt`，**不代发**。
5. `reports/mail-calendar-r38-20261206.md`：日历表（键/名额判据）、每稿 rc 原始输出、冲突矩阵（谁与谁撞哪个键）、
   发送前必做的当场复跑清单、`TASKS/HUMAN.md` 里受影响的行（只写建议，不改该文件）。

## T110 任务要点（`#106` 回帖备料，`denialwm/droidloom`）

1. 现查 `gh api repos/denialwm/droidloom/issues/106` 的 state/labels/最新评论（只读；`--jq` 取关键字段写进报告）。
2. 出回帖稿 `out/mail-20261206-droidloom106/comment-106.md`：内容面 = ① 我方 `packaging/debian/droidloom-{base,image,runtime}.*`
   包形状（三段拆包理由 + 依赖）② 构建命令 ③ 已知本机件（`droidloom-cell.desktop`）不随包 ④ 问是否接受 MR 及偏好目录。
   **不承诺**未验证的内容；每条论断标证据路径（`file:line` 或命令）。
3. 附 `out/mail-20261206-droidloom106/README.md`：投递方式（`gh issue comment` 命令）、发前须过的门（AI 披露/证据/逐条）、
   `T110.md` 需要回填的行（**只写建议，不改 `TASKS/next/T110.md`**）。
4. 报告 `reports/droidloom-t110-106-reply-r38-20261206.md`：`#106` 现态、稿的证据映射、与 #74/#65/#18/#25/#71 的关系结论。

## D10 任务要点（每轮必派；只读）

1. 邮件 INBOX 增量（`scripts/mailctl.py`，窗口 = 上一轮 `reports/d10-monitor-r36-20261206.md` 之后）+ 在飞系列线程末封。
2. **机器人评审重扫**（用户 2026-12-02 要求每轮必扫）：`python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800`
   **只跑一次**（≈80 次 lore 请求），记录 rc 与 未核/未投递/未处理 计数；**新 [High] 一条都不许漏写**。
3. Mobian（`gitlab.com/mobian1/*`、salsa `Mobian-team/*`、droid-juicer MR）+ phosh/phoc（`gitlab.gnome.org/World/Phosh/*`）回复巡检。
4. ATL `!368`/`!369`、droidloom `#106`、M11 pstore / M8 mdss v6 / M2(P3) / D9 线程的「最后人类发言 + 球在谁」表。
5. 报告 `reports/d10-monitor-r38-20261206.md`：每行 = 对象 + 最后活动时间 + 球在谁 + 建议动作；末尾给「本轮需要 L0 裁定的分歧」≤5 条。

## 收尾（L0 做）

`bash scripts/check-doctor.sh`（FAIL=0，WARN 逐条归类）、`python3 ~/.pi/agent/bin/docs-health --brief`（0 FAIL）、
`python3 scripts/reports-orphan-check.py --check`（0 孤儿）；四个 lane gate 各自 rc=0；
`TASKS/sessions/2026-12-06-第三十八轮.md` 轮账 + `TASKS/README.md`/`INDEX.md` §0 若数字变动同步；一次提交。
