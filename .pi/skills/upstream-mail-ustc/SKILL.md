---
name: upstream-mail-ustc
description: "给上游内核列表发补丁/报告（USTC 邮箱通道）并在 lore 复核投递。触发词：发上游邮件、git send-email 配置、补丁有没有进归档、lore 查不到、QQ/Outlook 发不出去、Message-ID 被改写、vger 订阅。"
---

# 上游邮件：USTC 通道发送 + lore 复核

给 linux-arm-msm / linux-clk / LKML / devicetree / regressions 发补丁或回归报告，并**独立验证真的进了归档**。
通道三选一的实测结论与全部坑见项目 `../../../PITFALLS/README.md` §二十七。

## 何时用

- 要把 patch / 回归报告发到内核邮件列表。
- 怀疑"发出去了但列表没收到"（lore 查不到、没有回信）。

## 统一入口 = scripts/mailctl.py（2026-12-01 起）

读信 / 查归档**不再现写一次性脚本**，统一走 `scripts/mailctl.py`（纯 python3 标准库）：

```bash
python3 scripts/mailctl.py inbox --days 3            # USTC 三处收件（imaplib, BODY.PEEK 只读，不置 \Seen）
python3 scripts/mailctl.py unread --days 1
python3 scripts/mailctl.py search cambist nt36536
python3 scripts/mailctl.py show 10507                # 整封（INBOX）
python3 scripts/mailctl.py --account outlook inbox --days 2   # Outlook 走 himalaya 包装（Sent alias 修正+timeout）
python3 scripts/mailctl.py lore all <msgid...>       # 逐字节取 raw（Anubis PoW）
python3 scripts/mailctl.py lore-search "camss csid"
python3 scripts/mailctl.py selftest                  # stub 注入自检，不动真实账号
```

**lore 降级链**（每级失败才降下一级，不重试）：lore raw → lore 页面 → patchwork API
(`patchwork.kernel.org/api/1.2/patches/?q=…`) → HyperKitty (mailman.alsa-project.org / lists.linaro.org)
→ 打印「全部通道不可达，原因 X，下一步 Y」。

**退出码**：`0` 命中/成功；`2` 用法错误/账号内错误（mailbox 名错、序号越界）；
`3` 通道不可达（lore 全链/网络超时）；`4` 凭据不可用（**不重试猜密码**）：先 `pi-smtp-check`，红了就跑 `pi-cred sync --apply`（或解锁图形会话）；
也可临时 `MAILPW=…`。

支持 `--json` 统一输出。凭据纪律：密码/token 不落仓库与记忆文件。

> **弃用**：手写 `imaplib`/`read-mail-ustc.py --grep` 一次性读信脚本、现写 lore curl/脚本，
> 一律改走 `scripts/mailctl.py`。旧脚本保留但不再扩展。

## 通道事实（2026-10-12 实测，别重试另外两条）

| 通道 | 结论 |
|---|---|
| outlook.com | ❌ basic auth 被账号级禁用（IMAP 直接回 `Basic authentication is disabled.`），应用密码无用 |
| smtp.qq.com:465 | ⚠️ 能发，但**腾讯把 Message-ID 换成 `<tencent_…@qq.com>`** ⇒ 补丁串线程断；仅限单封 |
| **smtp.ustc.edu.cn:465** | ✅ **Message-ID 逐字保真**、线程自洽、正文可逐字节校验 |

## 步骤

### 1) 报告类（纯文本，无补丁）

邮件写成文件：首部 `To:`/`Cc:`/`Subject:`，**空行后正文**（必须纯 ASCII）。

```bash
python3 ~/.local/bin/send-mail-ustc.py <file>          # dry-run：核对头/行数/非 ASCII
python3 ~/.local/bin/send-mail-ustc.py <file> --send   # 真发
```

### 2) 补丁 / 补丁串

```bash
git format-patch -N --cover-letter -o out/
git send-email --annotate --to=<list> --cc=<maintainers> out/*.patch
```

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
12. **订阅确认的机检判据（#815 事故后，2026-12-01）**：`reports/mail-channel-hardening-20261201.md`（alsa-devel 未订阅却投 9 封全 nonmember hold 的定因链）+ `reports/mail-triage-20261201.md`（巡检口径）。正面判据只有三种：Welcome/确认回执（箱/UID/时间）、本人在该列表的归档命中、HyperKitty 会员页证据；**网络不可达 ⇒ unknown，绝不默认通过**。机检 = `scripts/mail-sub-check.py --verify/--preflight`（已接 send-preflight G6），台账 = `versions/mail-subscriptions.tsv`。
