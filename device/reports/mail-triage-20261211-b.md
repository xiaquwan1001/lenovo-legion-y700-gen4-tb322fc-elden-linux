# 邮件分诊 2026-12-11-b — r75 lane M（窗口 2026-12-11T00:00:00Z → 2026-12-11T02:41Z）

> 边界：只读 IMAP（`BODY.PEEK`，不置 `\Seen`、不删不移）；本文件 + `out/mail-r75/**` 是唯一写面。
> 例外且已报备：**Gopikrishna 线程的一封一行闭口回信已发出**（领域授权 = 派工单 lane M 第 3 条 +
> `.pi/AGENT-OPS.md` §7「回信不在审批闸内，默认允许、发完报备」）；逐字读数在 `out/mail-r75/SENT-gopikrishna.md`。
> 没有发出任何内核补丁、没有 `send-approval.sh` 请求、未改 `versions/`、未动 `out/mail-r74/`。

## §0 一句最要紧的

**窗口内零封新的人力来信**：2026-12-11T00:00Z 起的 46 封里，命中我方地址/我方 Message-ID 的只有
**我方自己 12-11T02:11:45Z / 02:11:50Z 投出的两封 r74 回信**（第三封 Gopikrishna 是 12-10T05:30Z，
在窗口外，按派工单单独处置、已闭口）。上一轮（r74）剩下的三条待办里，Dmitry / Marco 两条**本轮不重复回**，
Gopikrishna 这条的一行回信已发出并在两处列表回读在档。

## §1 通道与窗口读数

| 项 | 读数 |
|---|---|
| 账号/通道 | USTC `mail.ustc.edu.cn:993`，`imaplib` + `BODY.PEEK`（只读） |
| 三处邮箱 | `INBOX` / `"Junk E-mail"` / `"Sent Items"` |
| 拉取命令 | `timeout -k 5 180 python3 scripts/mailctl.py inbox --days 1 --mailbox all` → rc=0，762 行 |
| 头扫描 | `timeout -k 5 300 python3 out/mail-r75/scan-headers.py --since 2026-12-11T00:00:00Z`（本仓脚本，只读）→ `scanned=762 in_window=46` |
| **窗口封数** | **46**（`Date:` 规范化到 UTC 后 ≥ 2026-12-11T00:00:00Z） |
| 匹配规则 | `In-Reply-To`/`References` 含 `mail.ustc.edu.cn`（我方 MID 域）**或** `To`/`Cc` 含我方地址 |
| 命中 | **3 条记录 = 2 枚唯一 Message-ID，全部我方自发**（Marco 回信在 `INBOX` 回环 1 + `Sent Items` 1，同一 MID；Dmitry 回信 `Sent Items` 1） |
| 退信面 | **0** 封（`postmaster` / `Mail delivery failed` / `Undelivered` 全窗口 grep = 0） |
| 列表 hold 面 | **0** 封（`awaits moderator approval` / `nonmember hold` = 0） |

## §2 分类计数（窗口 46 封）

**待回=0**

| 分类 | 封数 | 说明 |
|---|---|---|
| 待回(reviewer) | **0** | 窗口内无任何 reviewer 对我方信件/补丁的新回复（命中项全部是我方自发件） |
| 我方自发（含列表回环） | **3 条 = 2 枚 MID** | r74 两封回信：`<179695510556…>`（INBOX 回环 + Sent）、`<179695511008…>`（Sent） |
| 退信(bounce) | **0** | — |
| 无关（订阅列表流量 / bot） | **43** | 10 封 `bluez.test.bot@gmail.com`；其余 = lkml/bluez 正常流量（Viacheslav Dubeyko 12、Samuel Wu 9、Jeff Xu 3、Christian Brauner 3、Linus 2、Alison Schofield 2、Xiao Yao 1、Arun Raghavan 1） |

逐封判词（命中 3 条，一行一条）：

| UTC | 发件人 | Subject | 分类 | 判词 |
|---|---|---|---|---|
| 02:11:45 | Qianhui Xu（我方） | Re: [PATCH v3 2/2] ASoC: codecs: aw88461: … | 我方自发 | r74 回 Marco 16:40Z 那封（答 `8b9cb258abf6` trigger 拆分线索）；**本轮不重发**，`In-Reply-To` 与 r74 账逐字一致 |
| 02:11:50 | Qianhui Xu（我方） | Re: [PATCH] qcom: add audioreach tplg for Lenovo Legion Y700 Gen4 (TB322FC) | 我方自发 | r74 回 Dmitry 12:17Z 那封（撤回 linux-firmware 件、改投 audioreach-topology PR）；**本轮不重发** |

## §3 r74 两枚回信的 lore 复核（按 Message-ID 取 raw，比字节 + 比 MID）

| # | Message-ID | 归档列表 | raw 字节 | 命中判据 | 复跑 |
|---|---|---|---|---|---|
| 1 | `179695510556.1881577.3724102046040951580@mail.ustc.edu.cn` | **`alsa-devel`** | **9 485 B** | raw 内 `Message-ID:` 与本行逐字相同；`Subject: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: add the Awinic AW88461…` | `python3 scripts/mailctl.py lore alsa-devel 179695510556.1881577.3724102046040951580@mail.ustc.edu.cn -o /tmp/x` → rc=0 |
| 2 | `179695511008.1882012.11441597054162834060@mail.ustc.edu.cn` | **`linux-firmware`**（`linux-arm-msm` 亦命中，5 531 B） | **6 081 B** | raw 内 `Message-ID:` 与本行逐字相同 | `python3 scripts/mailctl.py lore linux-firmware 179695511008.1882012.11441597054162834060@mail.ustc.edu.cn -o /tmp/y` → rc=0 |

取数 URL（`lore-fetch-raw.py` 实际打的地址，Anubis PoW 已解）：
`https://lore.kernel.org/alsa-devel/179695510556.1881577.3724102046040951580@mail.ustc.edu.cn/raw`、
`https://lore.kernel.org/linux-firmware/179695511008.1882012.11441597054162834060@mail.ustc.edu.cn/raw`。
（浏览器态页面 `…/<mid>/` 用 `curl`/`web_fetch` 均被 Anubis 拦（403 / challenge 页），故以 raw 字节为判据，不看 HTTP 200。）

**判词**：两枚回信**都在档、字节数与 r74 `SENT.md` §4 的记录一致（9 485 / 6 081）**，
⇒ 既没有「发了没进档」，也没有「要重发」的理由。

## §4 Gopikrishna Garmidi 线程（2026-12-10T05:30:45Z，INBOX uid 12245）— 单独一节

**原信事实**（`mailctl.py show 12245` 头 + 正文）：`In-Reply-To: <179630942234.3310566.12465022023187939621@mail.ustc.edu.cn>`
= **我方 2026-12-03 那封问句**（「If you think your form should win, please say so and I will withdraw ours.」）；
正文只贴 `https://lore.kernel.org/lkml/20261022-b4-qcom_pas_dtb_fw_release-v1-1-d92d84a05544@oss.qualcomm.com/` + `Thanks,`。

**两条前置核对**（都独立读到）：

| 核对项 | 读数 | 结论 |
|---|---|---|
| 我方 12-04 撤回信在 lore | `linux-remoteproc` raw **5 665 B**，`Message-ID: <179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`（rc=0） | **在档** |
| 他方系列（10-22，`20261022-b4-qcom_pas_dtb_fw_release-v1-1`）现状 | patchwork `linux-remoteproc` id **14908029 `state=new` / `archived=False`**；`linux-arm-msm` id 14908028 `state=handled-elsewhere`；torvalds / linux-next 的 `drivers/remoteproc/qcom_q6v5_pas.c` cgit log **无**「Release DTB…」提交（该文件最新：torvalds 2026-11-05、next 2026-11-08）；lore `lkml` raw 12 438 B 在档 | **未合入、仍在飞**（未 applied） |
| 他这封的性质 | 只答我方 12-03 问句、未提我方 12-04 撤回（相隔 6 天，属迟到回复而非新论据） | 交叉回复 |

**判词**：前置两条都成立（撤回在档 + 他系列未合入）⇒ 派工单第 3 条触发 ⇒ **发一封一行闭口回信**。

**已发出**：`2026-12-11T02:45:27Z`（本地 10:45:27 +0800），
`Message-ID: <179695712781.3183154.10711971775184402960@mail.ustc.edu.cn>`，rc=**0**；
To = Gopikrishna，Cc = 原线程 Cc 面 5 个（`linux-remoteproc`、Bjorn、Mathieu、`linux-arm-msm`、`lkml`）；
线程头 `In-Reply-To: <c9cb6609-0064-4b6b-b559-838c7c8ea3c8@oss.qualcomm.com>`。

正文（逐字两段，纯 ASCII）：

```
Ours is withdrawn (<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>); your series stands.

Prepared with AI assistance; reviewed and edited by me.
```

前置门与发后复核：`mail-style-audit.py --thread <他原信>` → **GREEN rc=0**；`send-rate.py --check` → 4 键全 `clear` rc=0；
`Sent Items` 回读 hits=1（To/Cc/线程头逐字）；lore 回读 **`linux-remoteproc` 5 385 B** + **`linux-arm-msm` 5 364 B**，MID 逐字一致。
逐字读数与「未写 `versions/send-log.tsv`」的补账请示见 `out/mail-r75/SENT-gopikrishna.md` §3/§4/§6。

## §5 未做 / 遗留（交 L0）

1. **Dmitry / Marco 两封不重复回**（r74 已回且在档，§3 已证）；两封信里承诺的**行为**（TPLG PR、aw88261 trigger 对表）
   属 lane U / T，不在 lane M。
2. **`versions/send-log.tsv` 缺本封一行**（写路径白名单不含 `versions/`）⇒ `send-rate` 今天对
   `gopikrishna.garmidi@oss.qualcomm.com` 少计 1 封，请 L0 补（分录在 `out/mail-r75/SENT-gopikrishna.md` §6）。
3. 窗口内**没有任何**退信 / 列表 hold / 新 ping 到期项 ⇒ 本轮无 ping 动作。
4. **发后复查**（02:45:27Z 发出后 3 min 重跑头扫描 `--since 2026-12-11T02:40:00Z`）：`scanned=764 in_window=2`
   = 1 封 `bluez.test.bot` + 我方这封回信本身；**无退信、无新来信** ⇒ 「待回=0」在发后依然成立。

## §6 命令与复现（自上而下可直接重跑）

```bash
cd /home/xuqianhui/y700-elden
# 1) 拉窗口（只读三处邮箱）
timeout -k 5 180 python3 scripts/mailctl.py inbox --days 1 --mailbox all            # rc=0，762 行
# 2) 头扫描 + 匹配（本报告 §1/§2 的 46 / 3 / 2 全由它出）
timeout -k 5 300 python3 out/mail-r75/scan-headers.py --since 2026-12-11T00:00:00Z  # scanned=762 in_window=46
# 3) r74 两枚 MID 的 lore 复核（§3）
timeout -k 5 180 python3 scripts/mailctl.py lore alsa-devel        179695510556.1881577.3724102046040951580@mail.ustc.edu.cn -o /tmp/l1
timeout -k 5 180 python3 scripts/mailctl.py lore linux-firmware    179695511008.1882012.11441597054162834060@mail.ustc.edu.cn -o /tmp/l2
timeout -k 5 180 python3 scripts/mailctl.py lore linux-arm-msm     179695511008.1882012.11441597054162834060@mail.ustc.edu.cn -o /tmp/l3
# 4) Gopikrishna 前置（§4）
timeout -k 5 180 python3 scripts/mailctl.py lore linux-remoteproc  179636582424.1319810.274845245692270149@mail.ustc.edu.cn -o /tmp/l4
timeout -k 5 120 python3 scripts/mailctl.py show 12245                              # 他原信头+正文
curl -s 'https://patchwork.kernel.org/api/1.2/patches/14908029/' | head -c 400      # state=new / archived=False
# 5) 发前门 + 发后回读
timeout -k 5 120 python3 scripts/mail-style-audit.py --thread /tmp/gopi.eml out/mail-r75/reply-gopikrishna-withdraw.txt
timeout -k 5 180 python3 scripts/mailctl.py lore linux-remoteproc  179695712781.3183154.10711971775184402960@mail.ustc.edu.cn -o /tmp/l5
```

末尾门：`bash .pi/plans/2026-12-11-第七十五轮/gate.sh --lane m`
