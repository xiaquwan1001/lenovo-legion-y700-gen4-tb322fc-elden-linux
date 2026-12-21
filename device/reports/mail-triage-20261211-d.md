# 邮件分诊 2026-12-11-d — USTC 收信（只读 / 零外发）

> 窗口：`2026-12-10T00:00:00Z` → 现跑止点 `2026-12-11T11:03Z`；**新信**按上一分诊止点 `2026-12-11T10:20:00Z`
> （`reports/d10-monitor-r78-20261211.md` §1 窗口上界）之后计。
> 边界：只读 IMAP（`select(..., readonly=True)` + `BODY.PEEK`，不置 `\Seen`、不删不移）；**未**发任何信、
> 未跑 `send-mail-ustc.py --send` / `send-approval.sh --request`、未改任何补丁、未 `--record`。写面 = 本文件。
> 已读基线（不重报）：`reports/mail-triage-20261211.md`（止 12-11T01:50Z）、`reports/mail-triage-20261211-b.md`（止 02:41Z）、
> `reports/d10-monitor-r78-20261211.md`（04:00→10:20Z）、`out/mail-20261209/CALENDAR.tsv`。

## §0 数字（每个都指回命令）

| 项 | 读数 | 命令 / 来源 |
|---|---|---|
| 拉取总数 | **1903** 封（INBOX 1764 / Junk 107 / Sent 32） | `python3 scripts/mailctl.py --json inbox --days 3` → **rc=0**（`SINCE 08-Dec-2026`） |
| 窗口 ≥12-10T00:00Z | **785** | 同上 JSON，`Date:` 归一 UTC 后过滤 |
| **新信（>10:20Z）** | **16** | 同上过滤 `>= 2026-12-11T10:20Z` |
| 人类（我方线程，窗口内） | **6 封 / 4 人**：Konrad ×2、Marco ×2、Dmitry ×1、Gopikrishna ×1 | 785 封逐封取 `IN-REPLY-TO/REFERENCES/TO/CC` ⇒ hit **45**（内含我方自发 27） |
| 人类（**新**） | **2**（Konrad Dybcio `<konrad.dybcio@oss.qualcomm.com>`，非他常用的 `konradybcio@kernel.org`） | 同上 |
| bot（窗口内） | **50**：sashiko 16（aw88461 ×10 已入 r78 + net/smc ×6 非我方）、bluez.test.bot 34 | 同上（`frm` 分类） |
| bot（新） | **1**（bluez.test.bot 10:40:55Z，非我方线程） | 同上 |
| **需我方回** | **1 线程 / 2 封**（m8-mdss v6 的 1/3 与 2/3） | §1 第 1–2 行 |
| 退信 / 列表 hold | **0 / 0** | 785 封 `frm+subject` grep `postmaster`/`Mail delivery failed`/`Undelivered`/`awaits moderator`/`nonmember` = 0 |
| 我方新外发 | **0** | 本轮零外发 |

新窗口 16 封构成：Konrad ×2（我方线程）＋ Alexander Mikhalitsyn ×1（proc/timers，非我方）＋
Nabige Aala ×11（Nord v5 投递，非我方）＋ Arnd Bergmann ×1（uaccess v3 7/9，非我方）＋ bluez.test.bot ×1。

## §1 逐封（新信 + 缝里的一封）

| # | UTC | Message-ID | 发件人 | 要点（对方原话 ≤2 行） | 我方动作 |
|---|---|---|---|---|---|
| 1 | 12-11 10:35:15 | `<baa0c715-db59-4eb9-bc03-84cfd8a06a76@oss.qualcomm.com>` | Konrad Dybcio | 系列 = **`patches/upstream/m8-mdss-v6-20261202/` 0001**（`TASKS/UPSTREAM.md:74` **M8** 行，v6 4 封 2026-12-02T09:09Z，`In-Reply-To: <20261202090933.3989092-2-…>`）。他质疑 binding 里那行描述：**"I'm not sure the INT here means 'interrupt controller'.. Dmitry?"** | ① 改 `mdss-common.yaml` 描述措辞（去掉 `interrupt controller`，与 commit message 的「dispcc 第二 MDSS core 域 / `mdss_int2_gdsc`」说法对齐 —— 这正是 v6 只改了 commit message、没改 diff 的遗留，见该目录 README §已知遗留 1）；② 回一句说明并接住 Dmitry 的判定 |
| 2 | 12-11 10:35:56 | `<3553aab1-13e3-4282-a3e4-74ab9541a3a1@oss.qualcomm.com>` | Konrad Dybcio | 同一系列 **0002**（`In-Reply-To: <20261202090933.3989092-3-…>`）。纯文风：**"Feel free to unbreak this line"**（指 `devm_reset_control_array_get(dev, RESET_CONTROL_OPTIONAL_EXCLUSIVE);` 被拆两行） | 合并成一行：84 列（tab 记 8），`checkpatch` 默认 100 列不红 ⇒ v7 里照改即可，无需解释 |
| 3 | 12-11 03:55:26 | `<20261211035529.827339-1-andersson@kernel.org>` | Bjorn Andersson | **[GIT PULL] More Qualcomm Arm64 DeviceTree updates for v7.5**（tag `qcom-arm64-for-7.5-2`，To `arm@kernel.org, soc@kernel.org`）。正文作者清单含 **Qianhui Xu (3)**：`sm8750: mark the ADSP fastrpc node as non-secure domain`、`dt-bindings: arm: qcom: document the Lenovo Legion Y700 Gen4`、`arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo Legion Y700 Gen4` | 通知类，**不需回**；但 M3-DTS 行状态应升为「已进 qcom for-7.5 tag + 已进 arm-soc pull」，且 12-21 的 v13 要按「已落内容」重算 delta（研判归 L0/lane 计划）。**这封落在 r75(止 02:41Z) 与 r78(起 04:00Z) 的缝里，两份报告都没提** |
| 4 | 12-11 10:40:55 | `<6b1bd337.fe5e9244.337085.3fed@mx.google.com>` | bluez.test.bot | `RE: [bluetooth-next,v4] Bluetooth: btusb: Fix RTL8723DE warm reboot`（他人系列） | 无（非我方线程，0 动作） |
| 5 | 12-11 02:44 / 03:28 / 03:40 / 03:40 | — | bluez.test.bot / Zhang Yi / Laurent Pinchart(`[SPAM]`) / Julian Sun | 同缝内其余 4 封：bluez CI、ext4 RFC 讨论 ×2、ipu3 投递 | 全程非我方线程 ⇒ 0 动作 |

**已入账、本轮不重报**（785 窗口内，附指针）：Marco Giunta `12-10T09:57:56Z`/`16:40:10Z`（`mail-triage-20261211.md` §2，我方 12-11T02:11:45Z 已回）、
Dmitry Baryshkov `12-10T12:17:46Z`（同上，我方 02:11:50Z 已回）、Gopikrishna `12-10T05:30:40Z`（`mail-triage-20261211-b.md` §4，02:45:27Z 已闭口）、
sashiko aw88461 ×10 `12-11T04:07–04:18Z`（`d10-monitor-r78` §1/§2，High 7 条 = 0003 真 bug，已立项 B23）。

## §2 与 12-12 → 12-21 日历的冲突点

真源 `out/mail-20261209/CALENDAR.tsv`（含 r76 追加行）。**判据注**：`send-rate.py --check` 只统计台账**已发**件
⇒ 未发生的 ping 不会让它变红（r73/r78 已记的「时钟口径」），所以下列冲突以日历为准，不以 rc 为准。

| 日 | 日历占用 | 与「回 Konrad / mdss v7」的冲突 |
|---|---|---|
| **12-11（今天）** | 无日历项，但 `aw88461-followup` 03:58:26Z 已用满 **devicetree / kernel.org / linux-kernel** 三键 | **mdss 新版今天发不出**：`send-rate --check --date 2026-12-11 …--series m8-mdss-v6-20261202` ⇒ **rc=1**「3 个频率键已用满」。纯回信（`--series m8-mdss-reply`）rc=0、7 键全 clear（详见 §3 的 reply 额度观察） |
| **12-12** | `ping-06-m6-dsi-phy`（Dmitry Baryshkov；Cc dri-devel/freedreno/arm-msm/linux-kernel/devicetree） | **mdss v7 同日会撞同一批键**（日历已占）。纯回信不占域额度 ⇒ 回复不冲突，但同日给 `oss.qualcomm.com` 两个地址各一封，需 L0 看是否接受 |
| **12-13** | `ping-02-p3-gamma-lut`（series 类）＋ r76 已判 `aw88461 0011/0012` 需**独占**该 UTC 日 | mdss v7 **不得**挤 12-13（三方抢 devicetree/kernel.org/linux-kernel） |
| 12-14 / 12-15 / 12-16 / 12-17 / 12-18 / 12-19 / 12-21 | ping-03 / wcn7861-bt-v5 / ping-04 / ping-08 / ping-07 / ping-01 / elden-dts v13 | 逐日均含 `devicetree`+`linux-kernel`（部分含 `kernel.org`）⇒ mdss v7 排进去就撞键；**12-20 空出**（B15 已 12-09 实发、日历已订正）是当前唯一干净日 |
| 12-21 elden v13 | rc=0 | 与 §1 第 3 行（Bjorn pull 已含板 DTS）叠加 ⇒ v13 的 delta 口径需重算，属 lane 计划不属本轮动作 |

结论：**欠的动作 = 一封回信（今天可发，reply 类 rc=0）+ 一个 v7 件（需独占日，最早 12-20）**；两者都不是本轮权限内的事（零外发）。

## §3 通道与不可达项

| 项 | 读数 |
|---|---|
| 拉取 | `python3 scripts/mailctl.py --json inbox --days 3` → **rc=0**，1903 封。**注**：首次按派工单原样跑 `inbox --days 3 --limit 60 --json` ⇒ **rc=2**（`--json` 是全局旗标，须写在子命令前），改正后 rc=0；`--limit 60` 会截**最老**的 60 封（`ustc_list` 末尾 `rows[:limit]`），故本轮改为不限条数 |
| 全文读 | `mailctl.py show 12943` / `show 12944` / `show 12785` → 各 **rc=0**（`select(readonly=True)` + `BODY.PEEK[]`，未置 `\Seen`） |
| lore 核对 #2/3 | `mailctl.py lore linux-arm-msm 3553aab1-….@oss.qualcomm.com -o /tmp/lore-k2` → **rc=0**，raw **11 930 B**，`Message-ID:` 与行首逐字一致，正文含 "upbreak…unbreak this line" ✔ |
| lore 核对 #1/3 | `linux-arm-msm` 侧**不可达**：返回 Anubis/HTML 页、`-o` 落空目录（0 文件）⇒ 按口径记「该列表未证实」，**不重试**。同 MID 在 **`dri-devel`** 命中：rc=0，raw **10 467 B**，MID 逐字一致，正文含 "I'm not sure the INT here means 'interrupt controller'.. Dmitry?" ✔ ⇒ **两封都已进 archive（各至少 1 张列表）** |
| 凭据 | keyring 未锁：全过程无 rc=4，无口令落盘 |
| 匹配覆盖面 | 785 封**逐封**取头（`IN-REPLY-TO/REFERENCES/TO/CC/SUBJECT/DATE/MESSAGE-ID`，785/785 rc=OK），非抽样；规则 = `mail.ustc.edu.cn` 出现于 In-Reply-To/References **或** To/Cc 含 `xiaqinghuan@` ⇒ hit 45 |
| `send-rate.py` 观察（不归本轮修） | reply 类跑出「同一地址今日已 **5** 封，上限 **3**」却 **rc=0**：`check_replies()` 的 `reply_blocked`（`scripts/send-rate.py:743`）被赋值后**从未参与 `blocked_all`**（`:757`）⇒ **答复 3/天 上限是死代码**。故 §2 里 12-11 的「reply rc=0」属**假绿**，实际今日答复数已超自定上限 |
| 未做 | 未跑 `bot-review-check.py`、未查 patchwork 的 m8-mdss 现态、未判 Bjorn pull 里 12-06 delta 是否已在（内容级复核属另一条 lane） |

## §4 复现（自上而下）

```bash
cd /home/xuqianhui/y700-elden
python3 scripts/mailctl.py --json inbox --days 3 > /tmp/inbox-full.json      # rc=0，1903 封
python3 scripts/mailctl.py show 12943                                        # Konrad 1/3 全文（BODY.PEEK）
python3 scripts/mailctl.py show 12944                                        # Konrad 2/3 全文
python3 scripts/mailctl.py show 12785                                        # Bjorn [GIT PULL] 全文
python3 scripts/mailctl.py lore dri-devel    baa0c715-db59-4eb9-bc03-84cfd8a06a76@oss.qualcomm.com -o /tmp/lore-k1d   # rc=0, 10467 B
python3 scripts/mailctl.py lore linux-arm-msm 3553aab1-13e3-4282-a3e4-74ab9541a3a1@oss.qualcomm.com -o /tmp/lore-k2    # rc=0, 11930 B
TO="Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>,linux-arm-msm@vger.kernel.org,dri-devel@lists.freedesktop.org"
CC="devicetree@vger.kernel.org,linux-kernel@vger.kernel.org,Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>,Abel Vesa <abel.vesa@oss.qualcomm.com>,Bjorn Andersson <andersson@kernel.org>"
python3 scripts/send-rate.py --check --date 2026-12-11 --to "$TO" --cc "$CC" --series m8-mdss-v6-20261202   # rc=1（3 键已满）
python3 scripts/send-rate.py --check --date 2026-12-11 --to "$TO" --cc "$CC" --series m8-mdss-reply        # rc=0（reply 类；见 §3 假绿观察）
```
