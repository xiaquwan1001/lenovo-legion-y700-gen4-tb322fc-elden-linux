# 第132轮 lane B — 外发面现查 + M8 v8 lore 回读 + 12-19 ping-01 投前预检（2026-12-18）

> **性质**：主机侧只读巡检；**零外发**（无新 SENT.md、无 request/approve/send、未写 `versions/**`/`TASKS/**`/`out/mail-*` 既有文件）。
> 现查时间：2026-12-18 04:46–04:58 UTC。所有网络命令套 `timeout -k`；凭据只从 `~/.config/pi-auto/tokens.env` 现取，未落盘/未打印。
> 原始读数：`reports/artifacts/mail-r132-20261218/{inbox-scan-20261218.txt, forge-states-20261218.json, lore-m8v8-readback.txt, ping01-preflight-20261218.txt}`。

## 0. 结论（先看数字）

| 面 | 读数 |
|---|---|
| USTC 邮箱（12-16T00:00Z 起 actions） | 1600 行 / actionable **37**；**r131（12-18T04:32Z）之后新增 3 封**：sashiko-bot 对 M8 v8 1/3、2/3、3/3 的自动评审（04:42–04:46Z），全部需 triage |
| 邮件面其它新线索 | Thinh 12-18T00:22:31Z `<ayR69kwk7o5kTlHi@vbox>`（已在 r131 处置）；Konrad 12-16 对 v10 板 DTS 的 3 条意见已由并发 peer 出稿（`out/mail-20261216/reply-konrad-elden-dts/` 已 user approve 未发；`patches/upstream/elden-dts-boot-draft-20261216/` 补丁 no-approval 未入 CALENDAR；见 `reports/comm-monitor-r126-20261217.md:75,123`；本报告初稿误写「无处置记录」，经 reviewer 纠错已改）；Marco 14649/14650 = **12-10 旧信延迟补投副本**（PITFALLS #944，已处置，无新动作） |
| GitLab GNOME（4 对象） | **1 条新人类回复**：phosh!1563 note **2969324**（guidog，2026-12-17T15:08:38Z，方向性负评）；phosh!2005 / pms#26 / gtk!10010 无新回复（最新均为我方 r131 动作）；phosh!2005 现 head `521037e`、无冲突、pipeline 1167857 `manual` |
| GitHub wmww/gtk4-layer-shell#134 | open，comments **0**（12-17T14:47:44Z 我方创建后无回复） |
| gitlab.com ATL !368–!377 | !371/!372 merged（12-12）；其余 opened、0–3 notes；我方 !377（12-17 新开）mergeable、pipeline success、0 回复 |
| droidloom issues | #130（我方，open）0 评论；12-17/18 活动为 Quantum-Quasar 等大量 issue，无我方新回复 |
| **M8 v8 lore 回读** | **成功**：4/4 于 **2026-12-18T04:33:00Z** 归档（发后 ~20 s）；`lore-search` rc=0、curl 页面 HTTP 200、raw 逐枚 200（8711/24360/6884/7712 B）、`t.mbox.gz` 200/16199 B |
| 12-19 ping-01 频率门（`--date 2026-12-19`） | **rc=0**，5 键全 clear（family:battmgr-sdp / kernel.org / linux-arm-msm / linux-kernel / linux-pm） |
| 12-19 `send-gate.sh check --series …v17` | **rc=2**：该目录是回复型 ping，无 SEND.conf ⇒ 如实记；当日走 `ping-day.sh` 生成的 SEND.sh + `send-preflight.sh` |
| `out/mail-20261209/gate.sh` 现跑 | **rc=1**，唯一 FAIL = D4（guard 83→88 行旧指纹，5 行均为 12-15..18 合法实发）⇒ 12-19 第 0 步 `--refresh-guard` |
| ping-01 干跑/风格/FACTS | 5 收件人 / 17 行 813 B / 纯 ASCII / In-Reply-To 在；msg-style `VERDICT: GREEN`；qcom_battmgr.c 两树 marker=0（torvalds 51204 B、next 56486 B） |

---

## 1. 新回复现查（只读）

### 1.1 USTC 邮箱（IMAP `BODY.PEEK`，不置 `\Seen`）

命令：`timeout -k 10 120 python3 scripts/mailctl.py inbox --days 1 --limit 0`（及 `--days 2` 逐条 grep），并复用 `scripts/comm-monitor.py` 的 `collect_mail(since=…)` 补 To/Cc 判 actionable。

**r131 之后新增（3 封，均为 M8 v8 的 sashiko 自动评审）**：

| # | 时间（UTC） | 发件人 | 主题 / MID | 要点 | 需动作？ |
|---|---|---|---|---|---|
| 1 | 2026-12-18T04:42:21Z | sashiko-bot@kernel.org | Re: `[PATCH v8 2/3] drm/msm/mdss: reset all block resets described in DT`；`<sashiko-outbox-276707@kernel.org>` | 1 × [Low]：`devm_reset_control_array_get()` pins one-shot resets until unbind | **是**：triage（成立/不成立；如成立决定是否 v9 或回帖） |
| 2 | 2026-12-18T04:42:43Z | sashiko-bot@kernel.org | Re: `[PATCH v8 3/3] arm64: dts: qcom: sm8750: describe the second MDSS block reset`；`<sashiko-outbox-276709@kernel.org>` | 1 × [Medium]：two-reset MDSS fix untested after dropping RSCC | **是**：triage（与 v8 自陈的未上机相关） |
| 3 | 2026-12-18T04:46:43Z | sashiko-bot@kernel.org | Re: `[PATCH v8 1/3] dt-bindings: display: msm: mdss-common: describe additional block resets`；`<sashiko-outbox-276733@kernel.org>` | 2 × [Low]：false SM8750-only reset claim for 9 INT2 SoCs；omitted `qcom,sm7250-mdss.yaml` resets constraint | **是**：triage（binding 断言范围） |

**12-17/12-18 期间其它相关线索（非 r131 后新，但需入账）**：

| 时间（UTC） | 发件人 / MID | 主题 | 状态 / 是否需动作 |
|---|---|---|---|
| 2026-12-18T00:22:31Z | Thinh Nguyen `<ayR69kwk7o5kTlHi@vbox>` | Re: `[PATCH v17 0/3] usb: dwc3: support two connectors…` | 要求 v18 投列表、CC 相应维护者、**host+device 两 role 都测过**、别再贴 agent 输出 → **已在 r131 处置**（dwc3 v18 备料 + host role 测试计划；未投） |
| 2026-12-17T00:55:07Z | sashiko `<sashiko-outbox-274290@kernel.org>` | Re: `[PATCH v6] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback` | 1 × [Medium] fake fallback with mandatory firmware-name → `reports/comm-monitor-r126-20261217.md` 已记「已知假阳性（v6 已答）；无需 v7」；无需动作 |
| 2026-12-16T14:00:22Z | Konrad Dybcio `<ca8e1fe0-b849-4301-8363-66d4b528f2c2@oss.qualcomm.com>` | Re: `[PATCH v10 2/2] arm64: dts: qcom: sm8750-lenovo-elden…` | 3 条：① 板 DTS as-is「no USB, no serial, no framebuffer」；② `Voltages include the offsets…` 注释多余；③ `gpio-reserved-ranges <39 1>,<74 1>` 是否知道对应（NFC eSE/FP 等），知道就照 `glymur-crd.dtsi` 加注释。**已有并发 peer 处置件**（`out/mail-20261216/reply-konrad-elden-dts/reply.txt` 已 user approve 未发 + `patches/upstream/elden-dts-boot-draft-20261216/` 两枚补丁 no-approval 未入 CALENDAR，`reports/comm-monitor-r126-20261217.md:75,123`）；v13（12-21 计划）README 未提 → **需裁定排期**（reply 已批可发，补丁系列最早 12-24；影响 12-21 v13 | 
| 2026-12-16T08:39/08:41Z | Krzysztof `<1922ae41…@kernel.org>` / `<f83e5041…@kernel.org>` | Re: `[PATCH v7 1/3] dt-bindings: display: msm: mdss-common…` | "Really, where? I see no such code." + "…you did not bother to send the patch to all maintainers" → **已由 v8 处置**（r108 per-variant 限制 + r114 CC 全集，12-18 实发） |
| 2026-12-17T01:02:14/01:02:21Z（arrival） | Marco Giunta `<SN6PR19MB2303BE70EF56956DF8D4BC70FC542@…>` / `<SN6PR19MB230366BD51EE222BE992EB45FC542@…>`；**Date 头 = 2026-12-10** | Re: `[PATCH v3 2/2] ASoC: codecs: aw88461…` | **延迟补投副本**（新 UID + 旧 Date，PITFALLS #944）；原信 12-10 已读并处置（`reports/d10-monitor-r74-20261210.md` §1；aw88461 v2 已备 12-20）→ 无新动作 |

其余 actionable 37 条中非我们线程的：USTC GitLab pipeline 通知、教务系统通知、他人补丁流；`Junk E-mail` 45 条全为他人内核补丁/Srinivas WSA88xx v6/alsa GitHub PR 流，无我方线索。

> 注：`scripts/mailctl.py` 不带 To/Cc ⇒「actionable」判据用 `comm-monitor.py` 的 `fetch_to_cc()`（同凭据 IMAP 批量取 To/Cc，只读）；窗口 = `since` 投递面（IMAP SINCE），`Date:` 头只作辅助注记（Marco 两封即靠 `arrival` 与 Date 差暴露延迟副本）。

### 1.2 GitHub / GitLab / forge（只读 GET，不回帖）

**出口口径**：`gitlab.gnome.org` 走 https 代理时恒 **406**（Varnish/Fastly，`Content-Length: 0`）——沿用 `out/gitlab-20261208-r53/roundtable-read.py` 口径改 **IPv6 + `--noproxy '*'`** 后正常；`gitlab.com` 走默认代理；GitHub 用 `Authorization: Bearer`。token 来源 = `tokens.env:{GITLAB_TOKEN_GNOME,GITLAB_TOKEN_COM,GH_TOKEN}`（未打印）。

| 对象 | state | 新回复数 | 最近活动 | 备注 |
|---|---|---|---|---|
| `World/Phosh/phosh!2005` | **opened** | **0** | 2026-12-18T03:29:53Z（我方系统 note 2969971 加 commit） | sha `521037e`；has_conflicts=false；detailed_merge_status=`unchecked`；head pipeline `1167857` status=`manual`（03:34:31Z）；27 notes；最后人类 note = 我方 2969967/2969966（03:12Z） |
| `World/Phosh/phosh-mobile-settings#26`（project 21486） | **opened** | **0** | 2026-12-18T03:16:34Z（我方 note 2969970） | 15 notes；上一条 guidog 2969476（12-17T16:47Z）已由我方回；未开 MR |
| `World/Phosh/phosh!1563` | **opened**（Draft） | **1（guidog）** | **2026-12-17T15:08:38Z note 2969324** | guidog 原文：「Sorry to say that but what happens with these AI heavy detours is that you *slow* *down* the GTK4 migration as you base work on stale branches and roads we're not going to take eating away maintainer time. We know how to rebase this and what the issues are and we're working on a proper GTK side solution, we've also demonstrated a fully running GTK4 Phosh in the past. This is really only wasting cycles.」→ **需判读/动作**（建议停止在 !1563 上继续投入，见 §1.3）；sha `666e85bb`、has_conflicts=true、draft_status、79 notes |
| `GNOME/gtk!10010` | **opened**（Draft） | **0** | 2026-12-17T07:45:41Z（我方 note 2968855） | sha `ca543bbe`、has_conflicts=true、draft_status、21 notes |
| `wmww/gtk4-layer-shell#134` | **open** | **0**（comments=0） | 2026-12-17T14:47:44Z（我方创建） | https://github.com/wmww/gtk4-layer-shell/issues/134 |
| ATL `!368` | opened | notes 2 | 12-08T01:05Z | need_rebase；pipeline success |
| ATL `!369` | opened | notes 0 | 12-06T11:19Z | need_rebase；pipeline success |
| ATL `!370` | opened | notes 3 | 12-09T07:31Z | need_rebase；pipeline **failed**；has_conflicts |
| ATL `!371` | **merged** | notes 0 | 12-12T14:53Z | — |
| ATL `!372` | **merged** | notes 0 | 12-12T15:17Z | — |
| ATL `!373` | opened | notes 0 | 12-14T14:36Z | mergeable；pipeline success |
| ATL `!374` | opened | notes 0 | 12-15T02:04Z | mergeable；pipeline success |
| ATL `!375` | opened | notes 0 | 12-15T08:07Z | mergeable；pipeline success |
| ATL `!376` | opened | notes 0 | 12-16T10:03Z | mergeable；pipeline success |
| ATL `!377`（我方新 MR） | opened | notes 0 | 12-17T12:24Z | ClipboardManager read path；mergeable；pipeline success |
| `denialwm/droidloom` issues | — | #130 评论 0 | #130 updated 12-15T03:53Z | #130（我方，open）无回复；12-17/18 新活动为 Quantum-Quasar/Eduruiz 的 #138–#167（多为 closed 的 perf/refactor issue；open：143/144/146/148/167），无我方被 @ |

### 1.3 需动作清单（本轮只登记，零外发）

1. **M8 v8 sashiko 三条**（15242/15243/15244）：判读 4 个 findings（Low/Low/Low/Medium）；需决定是否回帖澄清或出 v9（当前不得外发）。
2. **phosh!1563 guidog 2969324**：方向性负评 + 指示「已有正规 GTK 侧方案在推」；建议把 !1563 重基路线标暂停/关账，不再投入（是否回帖由父会话/用户裁）。
3. **Konrad 14506（v10 板 DTS 三点）**：已有并发 peer 出稿（reply 已 approve 未发 + `elden-dts-boot-draft-20261216` 补丁系列 no-approval 未入 CALENDAR，`reports/comm-monitor-r126-20261217.md:75,123`）；需裁定：reply 何时发、补丁系列排期（12-18 输给 M8 v8，最早 12-24）与 12-21 v13 的关系。
4. 其余（Thinh 15212 / Krzysztof 14438/14440 / Marco 14649-14650 / sashiko wcn7861 v6 / phosh!2005 / pms#26 / gtk!10010 / gtk4-layer-shell#134 / ATL / droidloom）：无新动作。

---

## 2. M8 v8 lore 回读（成功）

- **发送**：2026-12-18T04:32:40Z，MID `<20261218043240.1908744-1..4-xiaqinghuan@mail.ustc.edu.cn>`（`patches/upstream/m8-mdss-v8-20261213/SENT.md`）。
- **归档读数**：
  - `mailctl.py lore-search 20261218043240.1908744` → **rc=0**（Anubis 第 1 轮已解）；4 枚 patch 归档时间 **2026-12-18T04:33:00Z**，另有 3 条 sashiko 回复（04:42–04:46Z）。
  - 页面 `curl -sI https://lore.kernel.org/all/20261218043240.1908744-1-xiaqinghuan@mail.ustc.edu.cn/` → **HTTP/2 200**（date: Fri, 18 Dec 2026 04:53:39 GMT）。
  - `lore-fetch-raw.py all <mid>` ×4 → 全 **rc=0**：-1 (cover) 8711 B / -2 (1/3) 24360 B / -3 (2/3) 6884 B / -4 (3/3) 7712 B；Message-ID 逐枚与发送 MID 相同。
  - 线程 `t.mbox.gz` → **200 / 16199 B / application/gzip**。
- **链接（写回 SENT.md 用，本轮未改 SENT.md）**：
  - cover：https://lore.kernel.org/all/20261218043240.1908744-1-xiaqinghuan@mail.ustc.edu.cn/
  - 1/3：https://lore.kernel.org/all/20261218043240.1908744-2-xiaqinghuan@mail.ustc.edu.cn/
  - 2/3：https://lore.kernel.org/all/20261218043240.1908744-3-xiaqinghuan@mail.ustc.edu.cn/
  - 3/3：https://lore.kernel.org/all/20261218043240.1908744-4-xiaqinghuan@mail.ustc.edu.cn/
  - （`/linux-arm-msm/` 与 `/all/` 均可；lore 会重定向）
- 归档时间：**2026-12-18T04:33:00Z**（发后 ~20 s）。

---

## 3. 12-19 ping-01-a2-battmgr 投前预检（只 check）

- **草稿**：`out/mail-20261209/ping-01-a2-battmgr.txt`（Reply 型 ping，无新 diff；Subject `Re: [PATCH v3] power: supply: qcom_battmgr: do not report power_now on SM8750`；In-Reply-To `<20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>`）。
- **CALENDAR 行**：`out/mail-20261209/ping-01-a2-battmgr.txt	2026-12-19	linux-pm@vger.kernel.org	Sebastian Reichel <sre@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org	battmgr-sdp-20261129-v17	0`
- **放行**：H16 一次性放行（2026-12-12）+ `.pi/pending/ledger.jsonl` **B25**（state=open）。
- **系列目录**：`patches/upstream/battmgr-sdp-20261129-v17/`（无 SEND.conf / 无 SEND.sh —— 回复型 ping 不走 send-gate 系列件入口）。

### 3.1 预检读数（2026-12-18 现跑）

| 门 | 命令 | 读数 |
|---|---|---|
| 频率 | `python3 scripts/send/rate.py --check --date 2026-12-19 --to linux-pm@vger.kernel.org --cc "…" --series battmgr-sdp-20261129-v17` | **rc=0**；5 键 clear（family:battmgr-sdp / kernel.org / linux-arm-msm / linux-kernel / linux-pm） |
| 系列件入口 | `bash scripts/send-gate.sh check --series patches/upstream/battmgr-sdp-20261129-v17 --date 2026-12-19` | **rc=2**：`❌ 系列缺 SEND.conf`（如实记；该系列为回复型 ping，无 SEND.conf，不适用此入口） |
| 备料门 | `bash out/mail-20261209/gate.sh` | **rc=1**：唯一 FAIL = D4（台账 sha256 `fd7dc7b4f7b7…/88 行` ≠ guard `da170a24b490…/83 行`；差 5 行 = 12-15..12-18 合法实发）；D1/D2/D3/D5/D6/D7/D8 全 ok（D5 ping-01 `--date 2026-12-19` → rc=0） |
| 信封干跑 | `python3 ~/.local/bin/send-mail-ustc.py out/mail-20261209/ping-day/ping-01-a2-battmgr/envelope.txt` | rc=0；5 收件人 / 正文 17 行 / 813 B / 纯 ASCII / In-Reply-To 在（干跑 Message-ID 非真发，PITFALLS #113） |
| 风格 | `python3 scripts/msg-style-check.py --reply out/mail-20261209/ping-day/ping-01-a2-battmgr/envelope.txt` | **VERDICT: GREEN**（自有正文 11 行 / 引用 0 行） |
| RCPT 探针 | `python3 scripts/mail-rcpt-check.py --from-send-sh out/mail-20261209/ping-day/ping-01-a2-battmgr/SEND.sh` | rc=0；OK=0 REJECTED=0 UNKNOWN=5（5 个地址 554 = Client host 命中 zen.spamhaus.org；非判据，不改名单） |
| 订阅 | `versions/mail-subscriptions.tsv` 现查 | linux-pm confirmed（10-27）；linux-arm-msm confirmed（11-27）；linux-kernel confirmed（11-27）。（`mail-sub-check.py --preflight <v17>` 因目录无 SEND.sh 报 `[ERR]`，rc=0） |
| FACTS | torvalds & next `drivers/power/supply/qcom_battmgr.c` marker `QCOM_BATTMGR_SM8750\|sm8750-pmic-glink` | torvalds 200/51204 B 命中 **0**；next 200/56486 B 命中 **0**（草稿 12-06 记 next 56351 B，+135 B 漂移）；⇒ 未合入（12-19 当日须重跑） |

**D4 说明**：`out/mail-20261209/logs/ledger-guard.tsv` 停在旧指纹（83 行），`versions/send-log.tsv` 现 88 行（新增 5 行：12-15 wcn7861-bt-v5、12-16 reply-thinh、12-17 wcn7861-bt-v6、12-18 m8-mdss-v8 等合法实发）。按 r84 口径，12-19 当日第 0 步须显式 `bash out/mail-20261209/gate.sh --refresh-guard` 并在当日报告写旧→新指纹与理由，再跑 `gate.sh` 期望 rc=0。

### 3.2 12-19 当日执行步骤清单（命令 + 期望读数；本轮均未执行）

```bash
cd /home/xuqianhui/y700-elden
date -u    # 必须 ≥ 2026-12-19T00:00Z

# 0) 刷新 D4 guard（理由 = 12-15..12-18 合法实发入账 5 行；打印旧→新指纹）
bash out/mail-20261209/gate.sh --refresh-guard
bash out/mail-20261209/gate.sh          # 期望 == gate rc=0 ==（D1–D8 全 ok）

# 1) 生成/刷新 ping-day 预置件 + 干跑（不发信）
bash out/mail-20261209/ping-day.sh ping-01-a2-battmgr
#   期望：收件面 To linux-pm / Cc 4；干跑 5 收件人 / 17 行 / 813 B / 纯 ASCII / In-Reply-To 在

# 2) 预检（收件面来自生成的 SEND.sh；期望 PREFLIGHT_OK / rc=0）
bash scripts/send-preflight.sh --series patches/upstream/battmgr-sdp-20261129-v17 \
  --send-sh out/mail-20261209/ping-day/ping-01-a2-battmgr/SEND.sh \
  --allow-verbose="ping 无新 diff：系列补丁文本是已投出的冻结文本，G5 判的是那封历史文本"
#   注：G6 对回复型 ping 会 rc=2 降 warn；手工复核订阅（§3.1 已 confirmed）

# 3) 频率门（当日不带 --date 重跑一次；间隔层用真实 now）
python3 scripts/send/rate.py --check \
  --to linux-pm@vger.kernel.org \
  --cc "Sebastian Reichel <sre@kernel.org>,Konrad Dybcio <konradybcio@kernel.org>,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org" \
  --series battmgr-sdp-20261129-v17     # 期望 rc=0，5 键 clear

# 4) 订阅复核
grep -E 'linux-pm@vger.kernel.org|linux-arm-msm@vger.kernel.org|linux-kernel@vger.kernel.org' versions/mail-subscriptions.tsv
#   期望三行 confirmed

# 5) §FACTS 重跑（未合入证据；按草稿 §FACTS 命令）
timeout -k 5 60 curl -sSL https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/power/supply/qcom_battmgr.c \
  | grep -c 'QCOM_BATTMGR_SM8750\|sm8750-pmic-glink'    # 期望 0

# 6) 申请 + 批准（H16 已一次性放行 B25；批准钉内容指纹）
bash scripts/send-approval.sh --request --series out/mail-20261209/ping-day/ping-01-a2-battmgr \
  --send-sh out/mail-20261209/ping-day/ping-01-a2-battmgr/SEND.sh
bash scripts/send-approval.sh --approve --series out/mail-20261209/ping-day/ping-01-a2-battmgr --by user \
  --note "H16 已一次性放行（B25）；12-19 三闸现跑 rc=0"

# 7) 真发（MID 只认这次 stdout；keyring 阻塞时按 PITFALLS #888 用 sys.modules keyring=None 包装）
python3 ~/.local/bin/send-mail-ustc.py out/mail-20261209/ping-day/ping-01-a2-battmgr/envelope.txt --send \
  2>&1 | tee out/mail-20261209/ping-day/ping-01-a2-battmgr/sent-$(date -u +%Y%m%dT%H%M%SZ).log | tail -3
#   期望 250 收据、MID <…@mail.ustc.edu.cn>

# 8) 记账（手写通道必须手工 record，PITFALLS #868）
python3 scripts/send/rate.py --record --series battmgr-sdp-20261129-v17 \
  --to "linux-pm@vger.kernel.org" \
  --cc "Sebastian Reichel <sre@kernel.org>,Konrad Dybcio <konradybcio@kernel.org>,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org" \
  --when "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
python3 scripts/send/rate.py --stats --days 1     # 期望多 1 条 battmgr-sdp 记录

# 9) 存档 out/mail-20261209/sent/2026-12-19-ping-01-a2-battmgr.md（D3 判据输入；首行 series: battmgr-sdp-20261129-v17，
#    含 MID / 250 收据 / lore / ledger 时间戳）

# 10) lore 回读 + 刷新 guard
python3 scripts/mailctl.py lore-search "<MID 或 Subject 片段>"
bash out/mail-20261209/gate.sh --refresh-guard
```

**跳过日**：12-20 aw88461 v2 / 12-21 elden-dts v13 / 12-22 q6apm / 12-23 ping-08（CALENDAR+UPSTREAM 独占日，不撞）。

---

## 4. 零外发 / 边界证据

- `versions/send-log.tsv` 行数 **88**（末行 2026-12-18T04:32:37Z m8-mdss-v8-20261213，r131 实发）；本轮未新增任何行。
- 未调用 `send-gate.sh request/approve/send`、`send-approval.sh`、`send-mail-ustc.py --send`；未生成任何 SENT.md；未改 `versions/**`、`TASKS/**`、`out/mail-*`。
- 只写两处白名单：`reports/mail-monitor-prep-20261218.md`、`reports/artifacts/mail-r132-20261218/**`。
- 未 commit、未 push、未派子代理。
- 只读副作用检查：IMAP 用 `BODY.PEEK`（不置 `\Seen`）；GitHub/GitLab 全 GET；lore 只 GET；`gate.sh` 只读（唯一写 `/tmp` 台账副本是 D7 自带口径）。

---

## 5. 复现

```bash
# 邮箱（actionable + 新回复）
timeout -k 10 120 python3 scripts/mailctl.py inbox --days 1 --limit 0
timeout -k 10 120 python3 scripts/mailctl.py inbox --days 2 --limit 0 | grep -Ei 'phosh|guidog|krzysztof|krzk|thinh|marco|aw88461|battmgr|power_now|wcn7861|wcn7850|mdss|dwc3|pstore|elden|sm8750'
timeout -k 10 120 python3 scripts/mailctl.py show 15242   # 15243/15244 同；14438/14440/14506/14649/14650/15212 同

# GitLab GNOME（必须 IPv6 + --noproxy '*'，否则代理 406）
TOK=$(grep '^GITLAB_TOKEN_GNOME=' ~/.config/pi-auto/tokens.env | cut -d= -f2-)
timeout -k 10 60 curl -sS -6 --noproxy '*' --max-time 45 -H "Accept: application/json" \
  -H "PRIVATE-TOKEN: $TOK" \
  'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests?iids[]=2005&per_page=1'
# phosh!1563 → iids[]=1563；gtk!10010 → projects/GNOME%2Fgtk/merge_requests?iids[]=10010；
# pms#26 → projects/World%2FPhosh%2Fphosh-mobile-settings/issues?iids[]=26；notes → .../<kind>/<iid>/notes?per_page=100&sort=desc

# GitHub（gtk4-layer-shell#134 / droidloom #130）
GH=$(grep '^GH_TOKEN=' ~/.config/pi-auto/tokens.env | cut -d= -f2-)
timeout -k 10 60 curl -sS --max-time 45 -H "Authorization: Bearer $GH" \
  https://api.github.com/repos/wmww/gtk4-layer-shell/issues/134

# lore v8
timeout -k 10 90 python3 scripts/mailctl.py lore-search 20261218043240.1908744
timeout -k 10 60 curl -sS -I 'https://lore.kernel.org/all/20261218043240.1908744-1-xiaqinghuan@mail.ustc.edu.cn/'
timeout -k 10 120 python3 scripts/lore-fetch-raw.py all 20261218043240.1908744-2-xiaqinghuan@mail.ustc.edu.cn

# ping-01 预检
timeout -k 20 120 python3 scripts/send/rate.py --check --date 2026-12-19 \
  --to linux-pm@vger.kernel.org \
  --cc "Sebastian Reichel <sre@kernel.org>,Konrad Dybcio <konradybcio@kernel.org>,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org" \
  --series battmgr-sdp-20261129-v17
timeout -k 30 180 bash scripts/send-gate.sh check --series patches/upstream/battmgr-sdp-20261129-v17 --date 2026-12-19
timeout -k 10 120 bash out/mail-20261209/gate.sh
timeout -k 10 90 python3 ~/.local/bin/send-mail-ustc.py out/mail-20261209/ping-day/ping-01-a2-battmgr/envelope.txt
timeout -k 10 60 python3 scripts/msg-style-check.py --reply out/mail-20261209/ping-day/ping-01-a2-battmgr/envelope.txt
```
