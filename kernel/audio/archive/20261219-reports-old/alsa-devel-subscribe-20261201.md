# 补办 alsa-devel 邮件列表订阅（2026-12-01 夜，实际执行）

> 输入（不重新调查）：`archive/20261219-reports-old/mail-channel-hardening-20261201.md` §1 —— USTC 全时窗 Sent Items 里没有发给
> alsa-devel 的 `subscribe`/`confirm`，`aw88461` v1/v2/v3 共 9 封全被列表 `nonmember hold` 扣审、归档 0 命中。
> 本轮写入面：本报告 + `out/mail-20261201/alsa-subscribe/`（原始草稿与 SMTP 日志）。
> **未发任何补丁、未动 `TASKS/`/`INDEX.md`/`scripts/`、未 commit。** 总发信数 = **2 封**（订阅请求 1 + 确认 1）。

## 0. 结论（三选一）

> **已订阅**。
> 判据 = 列表侧自己发的欢迎信（Mailman `join` 命令成功后才生成）＋ 命令回执 `Confirmed`：
>
> ```
> INBOX[10595]  Tue, 01 Dec 2026 13:42:47 +0000
> From: alsa-devel-request@alsa-project.org
> Subject: Welcome to the "Alsa-devel" mailing list
> 正文首行: Welcome to the "Alsa-devel" mailing list!
>           To post to this list, send your message to:
>             alsa-devel@alsa-project.org
> Message-ID: <179613256738.21.9134994804685426587@mailman-core.alsa-project.org>
> X-No-Archive: yes
> ```
> ```
> INBOX[10596]  The results of your email commands
> - Results:
> No such command: your
> Confirmed
> ```
> （`No such command: your` 无害：MM3 的命令运行器连 Subject 一起切词，`Re: Your confirmation is needed…`
> 里的 `Your` 被当成一条命令；紧随的 `Confirmed` 才是 `confirm <token>` 的结果。）
>
> 二次判据（成员副本投递）在观测窗内**不可得**，原因见 §4：订阅后 INBOX 无任何新信、列表 12 月归档最新一封是
> 12:04 UTC —— 窗口内列表本身安静，因此「没收到列表副本」**不是**投递失败判据。

## 1. 订阅入口：一手页面原文与实测

### 1.1 网页路（Postorius）确认需要登录态

`GET https://mailman.alsa-project.org/postorius/lists/alsa-devel.alsa-project.org/` → **200**（2026-12-01 21:39 CST）。
该页 `Subscription / Unsubscription` 段原文（去标签后逐字）：

```
Subscription / Unsubscription
To subscribe or unsubscribe from this list, please sign in first.
If you have not previously signed in, you may need to set up an account
with the appropriate email address.
```

版本行（同页 footer）：`Postorius Version 1.3.13`；列表页脚注还给出
`To contact the list owners, use the following email address: alsa-devel-owner@alsa-project.org`。
⇒ 与 `archive/20261219-reports-old/mail-channel-hardening-20261201.md` §2 记载一致：**网页订阅必须先登录/注册站点账号**，不是匿名表单。

### 1.2 邮件路：地址来自列表自己发的信头（最硬的依据）

列表发出的每封 MM3 信都带这三个头，直接给出邮件命令入口（取自 `INBOX` 里列表本轮回信的原头，非记忆）：

```
List-Help: <mailto:alsa-devel-request@alsa-project.org?subject=help>
List-Owner: <mailto:alsa-devel-owner@alsa-project.org>
List-Subscribe: <mailto:alsa-devel-join@alsa-project.org>
List-Unsubscribe: <mailto:alsa-devel-leave@alsa-project.org>
```

⇒ ① `alsa-devel-join@alsa-project.org` **存在**（`List-Subscribe`）；② `alsa-devel-request@alsa-project.org` 是命令入口
（`List-Help` 明写 `?subject=help`）。两条都存在，本轮走 **`-request@` + 正文命令**（MM3 文档里最稳的一条）。

### 1.3 命令语法（MM3 官方文档原文）

- `https://docs.mailman3.org/projects/mailman/en/latest/src/mailman/commands/docs/commands.html`：
  > “For email commands, one sends a plain text message to the list’s **-request** address.”
- 同站 `membership.html`（Membership changes via email）原文：
  > “The mail command **join** subscribes an email address to the mailing list. **subscribe** is an alias for join.”
  > “You will be asked to confirm your subscription request and you may be issued a provisional password.”
- 同站 `help.html` 的语法行：`join [digest=<no|mime|plain>] [address=user@example.com]`
  ⇒ 命令由 `From` 决定订阅地址，无需 `address=`（本轮 From 就是目标地址）。

### 1.4 一个域名事实（避免下次再踩）

`https://lists.alsa-project.org/...`（任务提示里的写法）**证书名不匹配**：
`curl: (60) SSL: no alternative certificate subject name matches target hostname 'lists.alsa-project.org'`。
本列表站点的 host = **`mailman.alsa-project.org`**（Postorius 1.3.13 + HyperKitty + Mailman 3.3.10）。
`alsa-project.org` MX = `10 alsa1.perex.cz.` / `50 alsa0.perex.cz.`（`dig +short`）。

## 2. 发出记录（2 封，原文与 SMTP Result）

发件人 `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，`smtp.ustc.edu.cn:465`（`~/.local/bin/send-mail-ustc.py`，
正文 `text/plain; charset=us-ascii; 7bit`，无 HTML）。草稿：`out/mail-20261201/alsa-subscribe/*.txt`，
日志：`out/mail-20261201/alsa-subscribe/logs/*.log`。

| # | 时间（+0800 / UTC） | To | Subject | 正文 | Message-ID | SMTP Result | Sent Items |
|---|---|---|---|---|---|---|---|
| 1 | 21:39:49 / 13:39:49 | `alsa-devel-request@alsa-project.org` | `subscribe` | `join`（1 行） | `<179613238989.1209.14404781373642840049@mail.ustc.edu.cn>` | `已发送 OK`（EXIT=0，250 无拒） | UID 442 |
| 2 | 21:42:36 / 13:42:36 | `alsa-devel-request@alsa-project.org` | `Re: Your confirmation is needed to join the alsa-devel@alsa-project.org mailing list.` | `confirm 55f8312ca8df16c0a1f527b02aebd052968e4928`（1 行） | `<179613255688.51299.8980177212279702077@mail.ustc.edu.cn>` | `已发送 OK`（EXIT=0） | UID 443 |

第 2 封带 `In-Reply-To`/`References` = `<179613240791.21.10103924980142167557@mailman-core.alsa-project.org>`
（即确认信 MID），以便 MM3 按线程识别。

## 3. 确认链（MM3 应答原文）

| 序 | 时间 (UTC) | 箱/UID | From | Subject | 要点 |
|---|---|---|---|---|---|
| ① | 13:40:07 | INBOX 10593 | `alsa-devel-confirm+55f8312ca8df16c0a1f527b02aebd052968e4928@alsa-project.org` | `Your confirmation is needed to join the alsa-devel@alsa-project.org mailing list.` | 正文 `Email Address Registration Confirmation`，给出两条路：直接回信，或向 `alsa-devel-request@` 发**仅一行** `confirm 55f8312ca8df16c0a1f527b02aebd052968e4928` |
| ② | 13:40:07 | INBOX 10594 | `alsa-devel-bounces@` | `The results of your email commands` | `Confirmation email sent to Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` / `- Done.` |
| ③ | 13:42:47 | INBOX 10595 | `alsa-devel-request@` | `Welcome to the "Alsa-devel" mailing list` | **订阅成功**（见 §0） |
| ④ | 13:42:47 | INBOX 10596 | `alsa-devel-bounces@` | `The results of your email commands` | `No such command: your` + `Confirmed` |

确认信原文（INBOX 10593 正文节选，逐字）：

```
Email Address Registration Confirmation

Hello, this is the GNU Mailman server at alsa-project.org.

We have received a registration request for the email address

    xiaqinghuan@mail.ustc.edu.cn

Before you can start using GNU Mailman at this site, you must first confirm
that this is your email address.  You can do this by replying to this message.

Or you should include the following line -- and only the following
line -- in a message to alsa-devel-request@alsa-project.org:

    confirm 55f8312ca8df16c0a1f527b02aebd052968e4928
```

**实验口径**：4 次轮询（间隔 2.5 / 2.5 / 3 / 4 min），全程只 `BODY.PEEK`（未置 `\Seen`）；
INBOX / `Junk E-mail` / `Sent Items` 三箱都扫过（`Junk E-mail` 命中的 alsa 相关信 = **0 封**，本轮无 `[SPAM]` 误判）。

> **与 linaro（coresight）那次的关键差别**：那边「回 confirm 信」和「`confirm <token>` 到 `-request`」两条都失败
> （token 被判成站点注册 token，`No confirmation token found` / `did not match`）；这边**同一套 MM3 口令在 alsa 站点上一次通过**。
> 差别在站点配置（linaro 走 web 注册 token，alsa 认邮件命令 token），不是列表软件版本。

## 4. 成员副本投递的二次验证（观测窗内不可得，如实记）

订阅后到 14:00 UTC 之间查 INBOX/Junk：**零封新信**（连非列表信也没有）。同时查列表自身归档：

```
GET https://mailman.alsa-project.org/hyperkitty/list/alsa-devel@alsa-project.org/export/\
    alsa-devel@alsa-project.org-2027-01.mbox.gz?start=2026-12-01&end=2027-01-01
→ 200, 5486 B gz；解压后 6 封；最新 Date: Tue, 01 Dec 2026 12:04:02 +0000（Mark Brown,
  Re: [PATCH v3 00/24] ASoC: qcom: AudioReach Active speaker protection for WSA88xx）
```

⇒ 13:42 UTC 之后列表无新流量（或归档尚未追平），**无法也不该用「没收到列表副本」判失败**。
按任务口径（「若收到 welcome/`You have been added` 类回执 ⇒ 订阅成功」）判定为**已订阅**。

## 5. 对 aw88461 v4 的影响（一句话）

订阅生效后，`xiaqinghuan@mail.ustc.edu.cn` 是列表**在册成员**，v4 各封不再因 `The sender is in the nonmember hold list`
被扣审——但 `alsa-devel@` 此前对 `aw88461` 的 **9 封 v1/v2/v3 仍停在 moderator 队列/未归档**，v4 的正面验证判据 =
**HyperKitty 归档出现 v4 cover 的 MID**（不是「发出去了」），若仍见 `awaits moderator approval` 则属列表侧人工审核/内容规则，与订阅无关。

## 6. 复现命令

```sh
# 1) 订阅（正文一行，纯文本）
printf 'To: alsa-devel-request@alsa-project.org\nSubject: subscribe\n\njoin\n' > /tmp/join.txt
~/.local/bin/send-mail-ustc.py /tmp/join.txt --send

# 2) 收确认信（只读 PEEK），再把其中 token 回给 -request
~/.local/bin/read-mail-ustc.py --days 1 --grep alsa-devel

# 3) 确认（正文仅一行）
printf 'To: alsa-devel-request@alsa-project.org\nSubject: Re: Your confirmation is needed\n\nconfirm <TOKEN>\n' > /tmp/cf.txt
~/.local/bin/send-mail-ustc.py /tmp/cf.txt --send
# 成功判据：INBOX 出现 Subject: Welcome to the "Alsa-devel" mailing list
```
