# 邮件通道整改：alsa-devel 订阅状态核实 + 死地址黑名单机制化（2026-12-01）

> 范围：只读核实邮箱 + 给 `scripts/mail-rcpt-check.py` 加持久黑名单。
> **本轮不发任何邮件、不改任何订阅**；写入面仅 `scripts/mail-rcpt-check.py`、`versions/mail-rcpt-blacklist.tsv`、本报告。
> 证据口径：IMAP `BODY.PEEK`（不置 `\Seen`）只取头/正文；列表归档侧 = HyperKitty 只读查询。

## 0. 结论摘要

| 项 | 结论 |
|---|---|
| alsa-devel 订阅状态 | **未完成**——不是「已发未确认」，而是 **Sent Items 里根本没有发给 alsa-devel 的 `subscribe`/`confirm`**（详见 §1） |
| aw88461 v3 被 hold 的原因链 | 与死地址无关：列表侧 `nonmember hold`（Mailman 3.3.10，`alsa-devel@alsa-project.org`）；**v1/v2/v3 三版共 9 封全部被 hold**，归档侧 0 命中（§1.4） |
| 死地址黑名单 | 已落地为 `versions/mail-rcpt-blacklist.tsv` + 预检硬判 REJECTED（先于任何 5xx 口径），`--selftest` 新增 7 条正/负例全绿（§3） |

## 1. alsa-devel 订阅核实（只读）

### 1.1 方法与边界

```
# 只读探针（自写，等价于 read-mail-ustc.py 的 BODY.PEEK 口径；跑完即弃，不入库）
IMAP mail.ustc.edu.cn:993  邮箱 xiaqinghuan@mail.ustc.edu.cn
箱：Sent Items / INBOX / "Junk E-mail"
检索：SUBJECT alsa|subscribe|confirm|majordomo、FROM alsa-devel|alsa-project|majordomo|vger、
      TO alsa-devel|alsa-devel-request|alsa-devel@alsa-project.org|alsa-devel@lists.sourceforge.net（**不限时间窗**）
```

窗口：`SINCE 18-Nov-2026`（覆盖 11-29 的所谓 subscribe/confirm）＋ 对 `TO alsa-devel*` 与 `SUBJECT confirm` **全时窗**扫描，避免漏掉 10 月的旧尝试。

### 1.2 四个问题逐条作答

| # | 问题 | 答 | 证据（箱/UID/时间/Subject） |
|---|---|---|---|
| ① | 是否发过 `subscribe`？ | **没有**（对 alsa-devel / `alsa-devel-request@` / `@lists.sourceforge.net` 全时窗 0 命中） | 窗口内 3 封 `subscribe` 全部另有归属：Sent[382] `2026-11-27 21:24:06 +0800` → `coresight-join@lists.linaro.org`；Sent[389] `11-27 21:36:58` → 同上；Sent[402] `2026-11-28 20:33:31 +0800` → `wayland-devel-request@lists.freedesktop.org` |
| ② | 是否收到 confirm 要求？ | **没有**（来自 alsa-project 域的信全时窗 9 封，**全是 hold 通知**，无一封是确认信） | INBOX[10531/10532/10533] `2026-11-30 15:29:00/00/06Z`、[10549/10550/10551] `11-30 23:48:03/04/08Z`、[10558/10559/10563] `12-01 06:03:29/33/40Z`，Subject 均 `Your message to alsa-devel@alsa-project.org awaits moderator approval`；`FROM alsa-devel-request` = 0 封；Junk `FROM alsa-project` = 0 封 |
| ③ | 是否回过 confirm？ | **没有**（`TO alsa-devel-request` / `TO alsa-devel@alsa-project.org` 的「命令类」信 0 封） | 窗口内 3 封 `confirm` 同样另有归属：Sent[383] `11-27 21:25:40` → `coresight-request@lists.linaro.org`；Sent[388] `11-27 21:35:27` → 同上（带 token `9e940513…`）；Sent[403] **`2026-11-29 08:28:39 +0800` → `wayland-devel-request@lists.freedesktop.org`（token `a15e2def…`）** |
| ④ | 有无 `You have been added to` 类成功回执？ | **没有**（INBOX `SUBJECT subscribe` 窗口内 0 封；无 welcome、无 `added to`、无 Mailman 确认 token） | 对照：同机 `SUBJECT confirm` 唯一一封 INBOX[10480] `2026-11-27 13:54:54 +0000` `postorius@lists.linaro.org | [lists.linaro.org] Please Confirm Your E-mail Address` —— 是 **linaro 站点注册**，与本列表无关 |

**「11-29 发过 subscribe+confirm」这条记忆的来源可定位**：`2026-11-29 08:28:39` 那封 confirm 收件人是 `wayland-devel-request@lists.freedesktop.org`（Sent[403]），
与 11-27 的 coresight 握手连着做，被记成了 alsa-devel。
⇒ `archive/20261219-reports-old/mail-triage-20261201.md` §2-6 的「Sent Items 已有 `subscribe`+confirm 记录，11-29」应作废；该原件不在本轮可写面，**以本报告为准**。

### 1.3 结论（三选一）

> **未完成**。
> 缺的东西很具体：**一封发往 `alsa-devel-join@alsa-project.org` 的订阅请求**（以及它触发的 confirm 往返）。
> 现状不是「确认了但没生效」——**请求本身从未发出**，所以 `nonmember hold` 与「订阅是否生效」两件事此前是同一件未做的事。

### 1.4 旁证：三版补丁从未进入列表归档

`https://mailman.alsa-project.org/hyperkitty/search?mlist=alsa-devel@alsa-project.org&q=…`（只读）：

| 查询 | 命中 |
|---|---|
| `aw88461` | **0 messages** |
| `AW88461` | **0 messages** |
| `xiaqinghuan` | **0 messages** |

⇒ 9 封 hold 通知 = **v1（11-30 23:29 CST）/ v2（12-01 07:48 CST）/ v3（12-01 14:03 CST）每版 3 封（cover+2）全部被扣**，无一被放行。
`archive/20261219-reports-old/mail-triage-20261201.md` 里「v2 的两封当时似已通过」同样不成立（v2 也有 3 封 hold 通知）。

hold 通知原文（UID 10558，v3 1/2）：

```
From: alsa-devel-bounces@alsa-project.org
Subject: Your message to alsa-devel@alsa-project.org awaits moderator approval
X-Mailman-Version: 3.3.10
List-Id: "Alsa-devel mailing list for ALSA developers - http://www.alsa-project.org" <alsa-devel.alsa-project.org>
...
The message is being held because:

    The sender is in the nonmember hold list
```

## 2. 下一步确切操作（**本轮未执行**，等放行）

宿主 = `mailman.alsa-project.org` 的 **Mailman 3.3.10 + HyperKitty 1.3.12 + Postorius**；`web` 面实测：
`https://mailman.alsa-project.org/postorius/lists/alsa-devel.alsa-project.org/` 的订阅区写的是
**“To subscribe or unsubscribe from this list, please sign in first.”** ⇒ 网页路必须登录态。

| 路 | 确切操作 | 判定/风险 |
|---|---|---|
| **A（首选，一步邮件）** | 发信 `To: alsa-devel-join@alsa-project.org`，Subject 与正文**留空或一行 `subscribe`** | Mailman 3 的 per-list 别名含 `<list>-join@` / `<list>-confirm@`（`mailman/docs` 与 MM3-users 实测口径）。回执应为 `Your confirmation is needed…`（From `alsa-devel-confirm+<token>@alsa-project.org`） |
| **A′** | 收到确认信后：**直接回信**（不改 Subject），或发 `To: alsa-devel-confirm@alsa-project.org`，正文一行 `confirm <token>` | ★ linario 同版本 Mailman 上「回 confirm」被判成站点注册 token 而失败（`archive/20261219-reports-old/coresight-list-subscribe-20261127.md` §0）⇒ 若 A′ 报 `No confirmation token found` / `token did not match`，**别再重复试**（会污染 token），转 B |
| **B（兜底，登录态网页）** | 登录 `https://mailman.alsa-project.org/accounts/login/`（地址 `xiaqinghuan@mail.ustc.edu.cn`）→ 同页 `Subscribe` | 成功判据三条（照 coresight 的同类判据）：① 收到 `Welcome to the alsa-devel@alsa-project.org mailing list`；② Postorius `Manage subscription` 里能看到本地址；③ 之后发到列表的信**不再**出现 `awaits moderator approval` |
| 验证 | 订上后不用新开系列：在 v4 cover 上做正面验证即可（列表归档 HyperKitty 出现该 MID） | — |

配套：`scripts/mail-rcpt-check.py` 探针显示 `alsa-devel@alsa-project.org` 的 MX `alsa1.perex.cz` 对本机出口回
`5.7.1 Client host 36.59.148.173 blocked using ZEN` ⇒ 该 MX 出口声誉已差；这条**不构成**地址死活判据（UNKNOWN），但也说明「靠列表转发拿可见性」这条路本就不该指望探针。

## 3. 死地址黑名单（机制）

### 3.1 表

`versions/mail-rcpt-blacklist.tsv`（`#` 注释 + 空行忽略，`TAB` 四列）：

```
address<TAB>reason<TAB>since<TAB>evidence
wangweidong.a@awinic.com  upstream-554-doesnt-exist  2026-12-01  PITFALLS #808：554 RCPT (wangweidong.a@awinic.com) dosn't exist（awinic.com MX=mx1.qiye.aliyun.com）；来自下游树 MAINTAINERS，上游 AW88395 无此条
```

收录纪律（写进表头）：**只收「有退信/回执实证」的死地址**；`UNKNOWN`（探针不可达 / 出口被封）**不是判据**，不得入表——否则一次网络抖动就把活地址永久封掉。

### 3.2 判定顺序（为什么「口径变了也不漏」）

```
check(addr)
  ├─ 黑名单命中 → REJECTED（mx=None，"blacklist 命中，未探测"）  ← 不做 SMTP 探测，不经 classify()
  └─ 否则 探测 → classify_rcpt(addr, code, detail, blacklist)
                    ├─ 黑名单命中 → REJECTED          ← 兜底：即使某次绕过短路（大小写/直接调用）也不漏
                    └─ 否则 → classify() 原三态口径（OK / REJECTED / UNKNOWN）
```

要点：命中判断**先于**一切回执文本分析 ⇒ ① 某天 SMTP 意外回 `250` 也照样 REJECTED（`--selftest` 有该例）；② `SRC_BLOCK_PAT`/`ADDR_BAD_PAT` 这些措辞正则以后怎么改，黑名单结果都不受影响；③ 不探测 = 不再往死域/坏声誉出口上刷噪声（PITFALLS #808 ④）。

### 3.3 改动点（`scripts/mail-rcpt-check.py`）

- `BLACKLIST_PATH`（默认 `versions/mail-rcpt-blacklist.tsv`，相对脚本位置定位）＋ `parse_blacklist()`（纯函数，地址小写归一）/ `load_blacklist()`。
- `--blacklist PATH` 覆盖；**显式指定的表读不到 ⇒ 退 2**（不静默降级）；默认表读不到 ⇒ stderr 警告并按空表跑。
- `check(..., blacklist=None)`：黑名单短路 + 尾判走 `classify_rcpt()`。
- `classify_rcpt(addr, code, detail, blacklist)`：新增总判定（黑名单 → 黑名单优先，否则 `classify()`）。
- 人类可读输出尾行加「黑名单 N 条，其中命中 M」。
- `--from-send-sh` 路径**自动继承**（收件人解析后逐条走同一个 `check()`），无需额外分支。

### 3.4 `--selftest`（正/负例，离线）

```
python3 scripts/mail-rcpt-check.py --selftest        # selftest: PASS, rc=0
  [ok]   TSV 解析：注释/空行跳过，四列就位
  [ok]   地址/大小写归一化
  [ok]   黑名单地址必红：即使 SMTP 回 250 也不改判（口径变化不漏）
  [ok]   黑名单地址必红：探测源被封这类 5xx 也不改判
  [ok]   check() 命中黑名单 ⇒ 直接 REJECTED（不探测、不吃超时）
  [ok]   白名单地址不受影响：2xx 仍 OK
  [ok]   白名单地址不受影响：真死地址仍按回执判 REJECTED
（原有 9 条解析/三态/阴性对照全绿）
```

### 3.5 `--from-send-sh` 实跑（aw88461 v3 的 SEND.sh）

> 注：任务里写的 `out/mail-20261201/SEND.sh` 不存在（该目录只有 `SENT.md` 等产物）；
> aw88461 v3 的投递脚本实际是 `patches/upstream/aw88461-20261201-v3/SEND.sh`（含该死地址），用它跑。

```
python3 scripts/mail-rcpt-check.py --from-send-sh patches/upstream/aw88461-20261201-v3/SEND.sh --timeout 8
REJECTED  wangweidong.a@awinic.com                      -    - | blacklist 命中，未探测: upstream-554-doesnt-exist（since 2026-12-01）
OK        lgirdwood@gmail.com                           250  gmail-smtp-in.l.google.com | 2.1.5 OK …
OK        tiwai@suse.com                                250  smtp.google.com | 2.1.5 OK …
UNKNOWN   broonie@kernel.org / robh@… / krzk+dt@… / conor+dt@…  -  smtp1.kernel.org | TimeoutError（本机出口不可达）
UNKNOWN   linux-sound@ / devicetree@ / linux-kernel@ …  554  smtp.subspace.kernel.org | blocked using zen.spamhaus.org
UNKNOWN   alsa-devel@alsa-project.org                   554  alsa1.perex.cz | blocked using ZEN
== 14 个收件人：OK=2 REJECTED=1 UNKNOWN=11（黑名单 1 条，其中命中 1）==
   硬拒地址（发信前删掉或换成上游 MAINTAINERS 里的现址）：wangweidong.a@awinic.com
rc=1
```

⇒ 黑名单地址在 `--from-send-sh` 路径上被判 **REJECTED**，且**零探测、零耗时**（其余 11 条 UNKNOWN 是本机出口被挡/不可达，按既有纪律不是判据）。

## 4. 对 aw88461 v4 的投递影响（一句话）

删掉 `wangweidong.a@awinic.com` 只会让 **9 封/3 版的退信噪声归零**（预检现在能硬拦，`SEND.sh` 跑预检即红），
但 **v4 能不能进 alsa-devel 取决于 §2 的订阅是否真的做完**——`nonmember hold` 是列表成员问题，与死地址是两条互不相干的线。

## 5. 残留风险 / 本轮未做

1. **订阅未做**（按约束只读）。§2 的 A/A′ 两路**未实测**：Mailman 3 的 `-join@` 在本宿主是否放行未知；linario 同版本已证「邮件 confirm 会撞站点注册 token」⇒ 预期失败后应直接走 B（网页登录态），不要连发多条 confirm。
2. `parse_recipients()` 会把 SEND.sh 里的 **Message-ID 字符串**当成收件人（实跑里出现 `20261130234745.1063224-1-xiaqinghuan@mail.ustc.edu.cn` 一条 UNKNOWN 噪声）。这是**既有**行为，本轮不动（避免扩大改动面）；要修就在 `parse_recipients` 里排除 `<...@...>` 形式的 Message-ID 上下文。
3. `smtp1.kernel.org` 超时、`subspace`/`perex.cz` 判本机出口为 spam ⇒ 探针对这几家**长期无判据**；真投递仍以退信/lore 归档为准。
4. 本报告与 `archive/20261219-reports-old/mail-triage-20261201.md` §2-6（alsa-devel 订阅记录）冲突：**以本报告为准**，triage 原件本轮不在可写面，留待其所属轮次更正。
