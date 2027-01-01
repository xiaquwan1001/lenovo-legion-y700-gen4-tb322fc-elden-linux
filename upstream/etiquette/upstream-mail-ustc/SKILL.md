---
name: "upstream-mail-ustc"
description: "给上游内核列表发补丁/回归报告（USTC 邮箱通道）并在 lore 复核是否真进归档（统一入口 mailctl.py）。"
version: 2
created: "2026-10-12"
updated: "2027-01-01"
---

# 上游邮件：USTC 通道发送 + lore 复核

给 linux-arm-msm / linux-clk / LKML / devicetree / regressions 发补丁或回归报告，并**独立验证真的进了归档**。
通道三选一的实测结论与全部坑见 `device/pitfalls/PITFALLS-INDEX.md`「上游邮件通道」节
（`device/pitfalls/sessions/28-上游邮件通道.md`）。

> **统一门禁（2026-12-18 起）**：外发前先跑 `upstream-gate check --draft <patch|邮件> --channel kernel-mail --kind patch|cover|reply`（U1–U19；已包装 `msg-style-check.py` / `mail-style-audit.py`）；收件面/频率/归档仍走 `kernel/upstream/scripts/send-gate.sh`。
> 文风规则（commit/回信长度、禁用词、像不像人写的）= `upstream-kernel-style`；
> AI 披露总口径 = `upstream-pr-etiquette` §4。本技能只管通道、发送与归档复核。

## 触发词

触发词：发上游邮件、git send-email 配置、补丁有没有进归档、lore 查不到、QQ/Outlook 发不出去、Message-ID 被改写、vger 订阅。

## 何时用

- 要把 patch / 回归报告发到内核邮件列表。
- 怀疑"发出去了但列表没收到"（lore 查不到、没有回信）。

## 统一入口 = `~/y700-elden/kernel/upstream/scripts/mailctl.py`（2026-12-01 起）

读信 / 查档入口、lore 降级链、退出码与 `--json` 一律见 `python3 ~/y700-elden/kernel/upstream/scripts/mailctl.py --help`（纯 python3 标准库；不再现写一次性 `imaplib`/lore 脚本，旧 `read-mail-ustc.py --grep` 保留但不再扩展）。退出码 `4` = 凭据不可用（**不猜密码**）：先 `pi-smtp-check`，红了跑 `pi-cred sync --apply`（或解锁图形会话），也可临时 `MAILPW=…`；凭据真源 = keyring，密码/token 不落库。

## 通道事实（2026-10-12 实测，别重试另外两条）

| 通道 | 结论 |
|---|---|
| outlook.com | ❌ basic auth 被账号级禁用（IMAP 直接回 `Basic authentication is disabled.`），应用密码无用 |
| smtp.qq.com:465 | ⚠️ 能发，但**腾讯把 Message-ID 换成 `<tencent_…@qq.com>`** ⇒ 补丁串线程断；仅限单封 |
| **smtp.ustc.edu.cn:465** | ✅ **Message-ID 逐字保真**、线程自洽、正文可逐字节校验 |

## 步骤

### 1) 内核原线程回信

**用户只做一次决定**：看到全文、全部 To/Cc 和风险后，明确同意按该版投递即可。一次可以涵盖指明的多封，不要求固定口令。备稿、分流、查重、登记、投前刷新和核账归 Agent，不把机检步骤拆成多个审批问题。

先查原线程、实发账、Sent Items 与排期，不回复机器人、不重复投递。备稿方在已有的通道证据 JSON 中记录原信 `thread`（含尖括号的 MID）和 `reply_scope`，按任务来源而非标题、工具披露或用户同意来判断：

- `discussion`：普通原线程讨论，例如通知维护者暂缓合入自己的旧版。仅对无代码提交、无附件、无签署的整信使用本节。
- `reporter-only`：[内核 AI 找错和修复流程](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L75)要求交本人报送的发现只交材料，不申请代发；即使标题是 Re: 也一样。来源不明先查原任务和证据，不默认普通讨论。补丁、附件、新系列走补丁入口，禁止代签。

1. 在仓根操作。每件单独的 `reply-*` 目录，仅需 `reply.txt` 和 `SEND.conf`。整信首部为 To、Cc（可无）、Subject（原题加 Re:）、In-Reply-To、References（原链加父 MID），空行后 ASCII 正文、逐行原文引用、工具披露。配置用双引号静态赋值：`SERIES_NAME` 与目录同名，`TO` 和 `CC` 各自对应完整信头，`PATCH_GLOB="reply.txt"`。执行[草稿检查](../../../kernel/upstream/scripts/mail-draft-check.py)的 `--reply-name <名> <整信>` 和[两道文风检查](../upstream-kernel-style/SKILL.md)。
2. 用 [cpg](../../../kernel/upstream/cpg/bin/upstream-gate) 对整信检查，不能只给正文。变量取真实材料，例如 `$channel` 指向含 `{"repo":"kernel-mail","thread":"<parent@example.org>","archived":false,"reply_scope":"discussion"}` 的文件。普通回信不用 `--reviewed-by`。

```bash
S=kernel/upstream/scripts
name=${dir##*/}  # dir 为仓根相对路径，不带尾斜杠
receipt="device/out/mail-schedule/$name.reply.json"
kernel/upstream/cpg/bin/upstream-gate check --channel kernel-mail --kind reply --repo kernel-mail \
  --thread "$parent" --draft "$dir/reply.txt" --require-disclosure --strict --exit-style cpg \
  --placement "$placement" --motivation "$why" --reuse "$reuse" --dedup-evidence "$dedup" \
  --attach-decision "attach:$thread_url" --channel-evidence "$channel" --flood-evidence "$flood" \
  --receipt-file "$receipt" && "$S/send-gate.sh" request --series "$dir"
```

3. `request` 先验严格回执、收件人、黑名单、订阅和频率再生成确认单。一次展示整封信和所有收件人，说明会公开归档及具体风险。`request` 是备稿，不是用户同意；`approve` 是 Agent 登记这次决定，不是再问一遍。换会话先查 `status` 和原展示记录：同版已批准则沿用，已获同意而未记账则补登记。用**当初展示的**完整指纹与申请核对，不能拿当前件倒填；来源只记可追溯引用，不贴私人原话。不推定逐字审阅，不填虚构审阅人。正文、主题、收件人或 SEND.conf 变更须展示新版重新确认。

```bash
"$S/send-gate.sh" approve --series "$dir" --by "$approver" --confirmed-fingerprint "$shown_fp" --note "$source_ref"
"$S/send-gate.sh" status --series "$dir"  # 只读同版批准，不代表已排期或已发
```

4. 只在准备实际投递、全部条件满足后写[排期](../../../kernel/upstream/versions/send-schedule.tsv)；**定时器会真发**。七个 TAB 列：UTC 日、`reply`、目录、`-`、同名、`-`、前置系列（独立件填 `-`）。核对当日全部条目和定时器窗口后用 [mail-schedule-run.sh](../../../kernel/upstream/scripts/mail-schedule-run.sh) `--dry-run` 预演；无参数为当日实发，禁止直接调用底层发送器。回执限当日 UTC、最多 4 小时；过期、跨天或升级前回执只刷新机检，限频则等窗口后复验。同版不重批。逐封按 MID 核发送日志、实发账、Sent Items 和 lore；结果不明或有 `.inflight` 先查证不重发。

### 2) 补丁 / 补丁串（唯一入口 = `kernel/upstream/scripts/send-gate.sh`，2026-12-12 起）

```bash
# 系列定位：--series <dir>，系列规格 = <dir>/SEND.conf（SERIES_NAME/TO/CC/FROM/PATCH_GLOB）
S=~/y700-elden/kernel/upstream/scripts
bash $S/send-gate.sh check   --series <dir> [--base <tag|sha>] [--tree <pristine>] [--allow-verbose=<理由>] [--date YYYY-MM-DD]   # 全门（apply/claim/checkpatch/风格/频率）+ receipt；不联网；基线缺省按 <dir>/BASELINE.tsv 的 tree_ref 别名解析（无本地克险 = rc=2，不猜）
bash $S/send-gate.sh request --series <dir>                  # 申请单（TO/CC/全部件/指纹）呈用户
bash $S/send-gate.sh approve --series <dir> --by xuqianhui   # 用户批；指纹含 SEND.conf ⇒ 改收件面即 stale
bash $S/send-gate.sh status  --series <dir>                  # 须 approved 且指纹一致
bash $S/send-gate.sh send    --series <dir>                 # 无 --yes = **dry-run**（同义于 --dry-run），不真发、不写台账
bash $S/send-gate.sh send    --series <dir> --yes            # 真发：**无 --yes 就只 dry-run**；逐封断言 Result: 250，自动 record 频门台账
```

- 顺序固定 **check → request → approve → status → send --dry-run → send**；**`send` 无 force 开关**：receipt（< 24 h、无 FAIL）/ 批准（指纹一致）/ 当日频率三道任一红即 `exit 1`（退出码 0 过 / 1 门拒 / 2 用法或环境错）；跨 UTC 日必须重跑 `check`。
- **旧入口已删除**：`send-preflight.sh` / `send-approval.sh` / `send-rate.py` / `SEND-TEMPLATE.sh`（由 `send-gate.sh` 取代）；系列目录 `SEND.sh` 已降为 shim（无参 = dry-run，`--yes` = 真发）。件生成仍用 `git format-patch -N --cover-letter -o out/`。
- 发完必须回读归档（本技能 §5）并把 MID/Result/patchwork 写回该系列 `SENT.md`；台账只认 `logs/sent-*.txt`。

配置在 `~/.gitconfig`（`sendemail.smtpServer=smtp.ustc.edu.cn`、465/ssl、`smtpUser=xiaqinghuan@mail.ustc.edu.cn`、
`confirm=always`、`suppresscc=self`）；凭据取自 `git credential` 链 —— **首位 helper 是 `~/bin/git-credential-pifile`**，
直接读 `~/.config/pi-auto/tokens.env` 的 `USTC_MAIL_PW`（0600，`pi-cred sync` 维护），**无图形会话也能发**；
未命中才落到 keyring helper（主机键 `smtp.ustc.edu.cn:465`，带端口）。发前预检用 `pi-smtp-check`（0=可取，1=不可取）。

### 3) 订阅（未订阅会被审核/丢弃）— 已实测的可脚本化流程（2026-10-13）

```bash
# a) 发任意内容的信到 +subscribe（subspace 页面的 sub 链接就是这个地址）
printf 'To: linux-clk+subscribe@vger.kernel.org\nSubject: subscribe\n\nsubscribe\n' > /tmp/sub.txt
python3 ~/.local/bin/send-mail-ustc.py /tmp/sub.txt --send
# b) 等 Confirm subscription（**别用 26 s 当预期**：2026-10-13 linux-clk 实测 ~5 min，可能灰名单）
python3 ~/.local/bin/read-mail-ustc.py --days 1 --grep 'linux-clk'
# c) 确认信 Reply-To 形如 <list>+confsub-<token>-<user>=<domain>@vger.kernel.org：回任何内容即可
python3 ~/.local/bin/read-mail-ustc.py ... # 取 Reply-To（或直接照抄确认信正文里的地址）
printf 'To: linux-clk+confsub-<token>-xiaqinghuan=mail.ustc.edu.cn@vger.kernel.org\nSubject: confirm\n\nconfirm\n' > /tmp/conf.txt
python3 ~/.local/bin/send-mail-ustc.py /tmp/conf.txt --send
# d) 收到 'Welcome to <list>@vger.kernel.org' 才算成功（核对：INBOX + "Junk E-mail"）
```

地址格式以 https://subspace.kernel.org/vger.kernel.org.html 的 sub 链接为准（HTML 里 `+subscribe` 被转义成 `&#37;&#52;&#48;` = `@`）。
**非 vger 列表另走各家门**：dri-devel = lists.freedesktop.org 表单、ath12k = lists.infradead.org 表单（邮件 +subscribe 无效）。

发信到 `<list>+subscribe@vger.kernel.org`（**majordomo 已退役**），确认信回一发即生效。
列表/归档的权威目录：`https://subspace.kernel.org/vger.kernel.org.html`。

### 4) 读回信（IMAP）

```bash
# IMAP 主机 = mail.ustc.edu.cn:993（imap.ustc.edu.cn 无 DNS，别按名字猜）
# 凭据：`git credential` 链（首位读 ~/.config/pi-auto/tokens.env 的 USTC_MAIL_PW）；工具在 ~/.local/bin/
read-mail-ustc.py --days 3                       # 三处（INBOX / "Junk E-mail" / "Sent Items"）
read-mail-ustc.py --days 7 --grep cambistmclkcc,nt36536   # 按主题/发件人过滤
read-mail-ustc.py --days 14 --replies-only       # 只看对我们的 Message-ID 的回复（In-Reply-To/References）
```

### 5) 复核投递（必做）

**首选（2026-11-21 实测，最省事）**：用 `web_fetch`（Firecrawl）直接渲染线程页，**能过 lore 的 Anubis**：

```
web_fetch  https://lore.kernel.org/<list>/<MID>/          # list 名：linux-usb / linux-devicetree / lkml …
```

页面标题 + `Thread overview` 就是归档证据（能直接看到整个线程与 `In-Reply-To` 是否符合预期）。
判据：① 标题 = 我们的 Subject；② MID 逐字相同；③ 线程页里上一代与本次都在。
**patchwork 不能当第一判据**：它可能整体摄停几十小时（2026-11-21 实测全项目最新件停在 11-20T23:39Z，
而同时 lore 已归档）⇒ 看到 patchwork「还没有」时先去看 lore，不要重发。

其它方式：

```bash
# 按发件人查（自动过 Anubis PoW）
python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/linux-arm-msm/?q=f:<你的地址>"

# 按 Message-ID 直取 raw —— 不依赖搜索索引，最可靠；再比正文 sha256
```

## 坑（都踩过）

1. **inbox 路径不能按列表名猜**：`devicetree` → **`/linux-devicetree/`**、`linux-kernel` → `/lkml/`。查错路径得 404，会误判"未投递"。
2. **lore 有 Anubis PoW**；`pass-challenge` 必须带 `id=` 参数，否则 HTTP 500 + 新挑战。
3. **认证失败后凭据会被自动清空**（`git credential reject`）——先重存再排查。
4. **列表信会被 USTC 标 `[SPAM]`**；`Junk E-mail` 在 IMAP 里必须加引号才能 select。回信要三处都看。
5. **本地文件行数 ≠ 收到行数**是正常的：`git send-email` 会把 format-patch 的伪头提升为邮件头。
6. 有的地址会"邮箱满"退信（`554 5.2.2`）——地址没错，过几天单独重投，别当配置问题。
7. **`git format-patch` 对 >80 列 Subject 折行、并按同样规则截断文件名** —— 这是 git 的正常行为，**不是补丁损坏**：`git format-patch -1 <commit>` 重生成会一模一样（2026-10-13 实测 m2/m3/m3-4 全部如此）。判"Subject 被截断/补丁坏了"前先复现一次。
8. **未订阅的 vger 列表也能投递并归档**（2026-10-13 实测）：M3-1 三枚补丁 To `linux-usb`、Cc `devicetree`/`linux-arm-msm`/`linux-kernel`（后三者中 devicetree/lkml 未订阅），结果 **linux-usb 与 linux-devicetree 各自 4/4 归档**。⇒ 「未订阅即被审核/丢弃」只对部分列表成立；但**投递后仍必须按 Message-ID 到每个目标 inbox 单独复核**（`lore-query.py "https://lore.kernel.org/<list>/?q=f:<地址>"`，注意 devicetree 的 inbox 是 `/linux-devicetree/`）。
9. **读回信**：IMAP = `mail.ustc.edu.cn:993`。`--replies-only` 靠 `In-Reply-To`/`References` 匹配我们自己的 Message-ID，是查「有没有人回」的最快路径（比翻列表洪水可靠）。判归档一律按 Message-ID 取 raw 比正文 sha256，**别只看「已发送」**。
10. **`send-mail-ustc.py` 每次运行都重新生成 Message-ID**（`email.utils.make_msgid()` 在 `main()` 里调）⇒
    **dry-run 打印的 id 不是真正发出件的 id**（2026-10-20 实测：dry-run `179249416509…`，实发 `179249416915…`）。
    复核只能走 **Sent Items 回读** 或 **lore 检索/取 raw**，拿 dry-run 的 id 去查会 404 并误判「被丢弃」。
    同理：同一份草稿重发两次会得到两个不同 Message-ID，不会自动去重。
11. **带附件的报告信**（`Attach: <绝对路径>` 行，必须写在头部空行之前）：`lore` 会连附件一起归档（2026-10-20 实测 240 KB / 5 附件、正文 sha256 与本地逐字节相同）。附件不要超过 300 KB，vger 侧有大报文风险。
12. **订阅确认的机检判据（#815 事故后，2026-12-01）**：`device/archive/20261219-reports-old/mail-channel-hardening-20261201.md`（alsa-devel 未订阅却投 9 封全 nonmember hold 的定因链）+ `device/archive/20261219-reports-old/mail-triage-20261201.md`（巡检口径）。正面判据只有三种：Welcome/确认回执（箱/UID/时间）、本人在该列表的归档命中、HyperKitty 会员页证据；**网络不可达 ⇒ unknown，绝不默认通过**。机检 = `~/y700-elden/kernel/upstream/scripts/mail-sub-check.py --verify/--preflight`（已接 send-preflight G6），台账 = `kernel/upstream/versions/mail-subscriptions.tsv`。
