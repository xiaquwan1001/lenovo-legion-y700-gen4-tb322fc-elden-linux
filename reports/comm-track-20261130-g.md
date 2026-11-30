# D10 通信跟踪 · 2026-11-30（g 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T03:00:48Z` → 读数末点 `2026-11-30T03:23:47Z`（≈23 min）。
> 起点 = 上一轮全账 `reports/comm-track-20261130-f.md` 的读数末点。
> **时钟核对**：本地 `date -u` = `2026-11-30T03:23:47Z` vs lore HTTP `date: Mon, 30 Nov 2026 03:23:48 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` / 未改任何共享 README / 未 `git commit`。
> **写入面**：仅本文件。取数复用既有脚本（`~/.local/bin/lore-query.py`、`~/.local/bin/read-mail-ustc.py`、`scripts/read-mail-outlook.sh`、`/tmp/lore_threads_c.py`、`/tmp/lore_check_d.py`）+ 内联 python/curl/`gh`/`glab` 式 REST 调用，未新增仓库脚本。
> **凭据**：GNOME PAT 经 `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` 读取（55 B），**未写入本文件或任何文件**；salsa **无可用 token**（见 §3-G）。

---

## §0 三行结论

1. **窗口内唯一新邮件是自动化件（2 封）**：Outlook inbox `4909`/`4912` 同为 `2026-11-30 11:13 CST = 03:13Z` 的 `Debian GitLab | qcom-linux | Failed pipeline for mobian-sm8750-7.2 | 48bccc69`（同一失败的两条通知，非人类）；USTC `INBOX SINCE 30-Nov-2026` 仍 = `10519/10520/10521`（末封仍是 Jie Gan `01:39:14Z`）、Junk `[]`、Sent 仍 `410..413`（**零发信**）⇒ **人类新信 0，需人工回复 0，但新增 1 个 CI 事实**。
2. **dwc3 v17 仍无人类回音，且 f 轮的旁证被推翻**：线程 **5 封 / 83658 B**，末封 sashiko `01:35:30Z`，`Reviewed-by`/`Tested-by`/`Acked-by`/`Reported-by` **全 = 0**，静默 **117 min**；f 轮称「Greg 02:28:54Z 在 linux-usb 回他人」**不成立** —— 该件 `awzfVpjr0UWk5PJD@gnr-sp-2s-612` 原始头是 `From: Zhenzhong Duan <zhenzhong.duan@intel.com>`、`To: Leon Romanovsky`、`List-Id: driver-core`，Greg 只是 **Cc**；Greg 在 `linux-usb` 的**最新一封是 `2026-11-29T16:52:26Z`**，Thinh Nguyen 最新一封是 **`2026-11-25T02:49:23Z`** ⇒ 两位主审在窗口内**都没上线**（窗口内唯一活跃的 dwc3 侧维护者是 Peter Chen `03:02:50Z`，回的是他人 dwc3-qcom 系列）。
3. **salsa fork 分支已确认落地、并新出一个失败 pipeline**：`xuqianhui/qcom-linux` `refs/heads/mobian-sm8750-7.2 = 48bccc6970e08dd51b4dd5874a0a37704d5278c5`（commit 时间 `03:09:11Z`，fork `last_activity_at 03:09:26Z`，heads 52→**53**）；`#61` 的 `user_notes_count` 由 0→**1**，`updated_at 03:11:32Z`，正文读出**是我方**（`xuqianhui`「Update: the branch is now pushed…」）；同时 pipeline **`1226187` failed**（`03:09:27Z`→`03:13:37Z`，子 pipeline `1226188` 的 `build`/`build i386`/`build source` 三个 job `script_failure`，而 `test-build-any`/`test-build-all` success）⇒ **维护者仍 0 回**，另加 1 个「fork CI 红」待父代理决定要不要修。

---

## §1 逐条状态表（只报增量；与 f 轮相同者标「= f」；「读数」列一律为原始输出值）

### 1.1 必查点 1 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 本轮读数（03:16–03:23Z） | 增量 / 备注 |
|---|---|---|
| 线程 `t.mbox.gz` | **5 封 / 83658 B**（gz 28060 B，解压 83658 B）；`[1] -3 01:26:02Z`、`[2] -4 01:26:03Z`、`[3] -2 01:26:01Z`、`[4] -1 01:26:00Z`（我方）、`[5]` sashiko `01:35:30Z` | **= f（0 新）** |
| 整线程 trailer 扫描（解压全文 grep，大小写不敏感） | `Reviewed-by` **0** · `Tested-by` **0** · `Acked-by` **0** · `Reported-by` **0** · `Closes:` **0** · `Link:` **0** · `Co-developed-by` **0** · `suggested-by` **0** | **= f（四类全 0）** |
| 线程 From 清单（逐封） | `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` ×4 + `sashiko-bot@kernel.org` ×1 | **0 位人类评审者** |
| **Thinh Nguyen** 是否回 | **0 封**（线程 From 清单无其人） | = f |
| **Greg KH** 是否回 | **0 封** | = f |
| 二人在 `linux-usb` 是否活跃（旁证） | Greg：`?q=f:gregkh&x=A` 首条 = **`2026-11-29T16:52:26Z`**（`Re: [PATCH] USB: hso: fix skb leak…` `2026112954-sedan-unstamped-3781@gregkh`）⇒ 窗口内 **0 封**，已静默 ≈6 h50 m（相对 03:23Z）；Thinh：首条 = **`2026-11-25T02:49:23Z`**（`awZKeWuFsccOiJCC@vbox`）⇒ 已静默 ≈5.7 天 | **★推翻 f 轮旁证**（见下框） |
| 窗口内 `linux-usb` 其他 dwc3 维护者 | **Peter Chen** `2026-11-30T03:02:50Z`（`Date: Sun, 29 Nov 2026 19:02:50 -0800`）`Re: [PATCH v3] usb: dwc3: qcom: Restore DP/DM wake IRQ trigger types on unbind`（`awznWmBhOT9QL8-n@hu-petche-lv.qualcomm.com`） | **新读数**：Qualcomm 侧 dwc3 人**在线**，但未碰 v17 |
| 归档复核（13/13 MID） | `linux-usb`：sashiko `OK` + `-1..-4` 全 `OK`；`linux-devicetree`：`-1..-4` 全 `OK`、sashiko `404`；`linux-arm-msm`：`-1..-4` 全 `OK`、sashiko `404` | **= f（13/13）**；sashiko 那封 `Cc:` 只含 `linux-usb` ⇒ 两列表 404 属预期 |
| 静默时长 | cover `01:26:00Z` → `03:23:47Z` = **117 min** | +23 min，仍属正常 |

> **★f 轮旁证的更正值（重要）**：f 报告 §1.1 写「Greg `02:28:54Z` 在 `linux-usb` 回了 `[PATCH 16/17] driver core: …` ⇒ 人在线、未选我们的线程」。本轮取该 MID 的 `/raw` 原始头：
> ```
> Date: Mon, 30 Nov 2026 10:28:38 +0800
> From: Zhenzhong Duan <zhenzhong.duan@intel.com>
> To: Leon Romanovsky <leon@kernel.org>
> Cc: Greg Kroah-Hartman <gregkh@linuxfoundation.org>,
> Subject: Re: [PATCH 16/17] driver core: Document trust admission and initrd authorization
> Message-ID: <awzfVpjr0UWk5PJD@gnr-sp-2s-612>
> List-Id: <driver-core.lists.linux.dev>
> ```
> ⇒ 该件**不是 Greg 发的**，它是 driver-core 线程被 Cc 到 linux-usb 的旁支。**结论更正：Greg 在窗口内没有任何 `linux-usb` 发文（末封 `11-29T16:52:26Z`），不能再用「他在线但没选我们」解释 v17 静默。**
> 方法学备注：`?q=f:<addr>+AND+d:<date>` 在 lore 上返回 **HTTP 404**（不是无结果），只能退化为 `?q=f:<addr>&x=A` 取按时间倒序的首条；本条读数即用后者。

**结论**：v17 唯一外部反馈仍是机器人「no issues」（**不得**当审核背书、**不得**在 vN 覆盖信里引用，沿 e/f 口径）；**我方欠动作 = 无**。

### 1.2 必查点 2 — denialwm/droidloom（`gh` 有登录态：`xiaquwan1001`）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79`（含我方评论 `7265933108`） | `open` `updated=2026-11-30T01:12:14Z` `comments=1`；逐条评论仅 `7265933108 xiaquwan1001 2026-11-30T01:12:14Z` | **= f**（维护者 0 回；现龄 ≈2 h11 m） |
| `#69` | `open` `updated=2026-11-28T01:55:36Z` `c=0`（Graphical Android IMEs…） | = f |
| `#74` | `open` `updated=2026-11-29T02:36:46Z` `c=0`（Host OSK keys are dropped…） | = f |
| `#75` | `open` `updated=2026-11-29T02:36:50Z` `c=0`（Key injection forwards raw evdev codes…） | = f |
| 新 issue | `state=all&sort=created&desc` 前 8 = `#79 2026-11-30T01:05:47Z` · `#78 11-29T10:08:14Z` · `#77 11-29T08:39:55Z` · `#76 11-29T06:57:21Z` · `#75` · `#74` · `#73` · `#72(closed)` | **= f（无新件）** |
| 新 PR | `search q=repo:denialwm/droidloom+type:pr` ⇒ `total_count=0` | = f（结构性为 0） |
| 新 release | `releases` 仅 `Droidloom pacman packages 2026-09-11T13:09:20Z` | = f |
| 仓状态 | `pushed_at=2026-11-30T00:53:24Z`、`open_issues=36`；`commits?since=2026-11-30T03:00:48Z` ⇒ **`0`** | 窗口内 0 提交 |

### 1.3 必查点 3 — salsa `Mobian-team/…/qcom-linux` `#61` + fork 分支

| 项 | 读数 | 增量 |
|---|---|---|
| `#61` 主体 | `opened`、`author=xuqianhui`、`created 2026-11-29T13:01:48Z`、**`updated_at 2026-11-30T03:11:32Z`**、**`user_notes_count=1`** | **★新：0→1（窗口内）** |
| `#61` note 逐条（`discussions.json`，匿名可读） | 仅 1 条用户 note：`2026-11-30T03:11:32.187Z | xuqianhui | system=false`，正文开头「Update: the branch is now pushed and available for review. \* **Branch**: https://salsa.debian.org/xuqianhui/qcom-linux/-/tree/mobian-sm8750-7.2 …48bccc69\* **Base**: your \`v7.2.15\` tag (497791a0)\* **Content**: 3 commits, 184 files changed (+41197 / -719)」 | **我方自答**（父代理 lane 所发，非维护者；本 lane 未写入） |
| **fork 分支是否已推** | `git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git` ⇒ **`48bccc6970e08dd51b4dd5874a0a37704d5278c5 refs/heads/mobian-sm8750-7.2`**；heads 总数 **53**（f 轮 52）；branch API：`mobian-sm8750-7.2 48bccc6970e0 2026-11-30T11:09:11+08:00`（= `03:09:11Z`）；fork `last_activity_at 2026-11-30T03:09:26Z` | **★f 轮「未 push」已过期；现确认 push 成功，sha 与父代理交接值 `48bccc69…` 一致** |
| **★新 pipeline（fork 侧）** | `GET /projects/120653/pipelines` ⇒ **`1226187 failed mobian-sm8750-7.2 48bccc69 03:09:27Z → 03:13:37Z`**；`bridges` ⇒ `execute-foreign-ci trigger failed → downstream 1226188 (failed, unknown_failure)`；子 pipeline jobs：`build`(10743703) `failed/script_failure`、`build i386`(10743704) `failed/script_failure`、`build source`(10743705) `failed/script_failure`，而 `test-build-any`(10743706)/`test-build-all`(10743707) **success**，`lintian`/`blhc`/`autopkgtest`/`debrebuild`/`piuparts`/`test-uscan` **skipped** | **★本轮新事实**（job trace `GET /jobs/10743703/trace` = **401**，无 token 读不到日志，不做原因推断） |
| 维护者是否回 | `#61` 唯一 note 是我方；`Mobian-team` 组 `issues?updated_after=2026-11-30T03:00:48Z` ⇒ **1 条 = `#61` 自身**；`merge_requests` 同 ⇒ **0** | 维护者 0 回 |
| 上游仓 `88694` commits | `since=2026-11-30T00:00:00Z` ⇒ **`[]`** | 上游未动 |

### 1.4 必查点 4 — gitlab.gnome.org（PAT 55 B，直连 200，无需切节点）

| 对象 | `state` / `updated_at` / `user_notes_count` | notes 总数（含 system）与**最新一条**作者/时间 | 增量 |
|---|---|---|---|
| phosh `!2013` | `opened` / `2026-11-30T00:38:37.779Z` / **0** | **2** 条，全 system（`00:38:42Z mentioned in commit bc6975ae`、`00:38:44Z added 1 commit`）；最新 pipeline `1155582 manual bc6975ae 00:45:02Z`（更早 `1155581/1155580 canceled` 旧 sha `2eb4ffc9`） | **= f**（0 人类评审） |
| phoc `#125` | `opened` / `2026-11-28T09:42:12.077Z` / **13** | **20** 条（13 用户 + 7 system）；末 3 条：`11-28T08:50:53 guidog`(人) → `11-28T09:40:36 xuqianhui1001`(sys, commit) → **`11-28T09:42:12.057 xuqianhui1001`(人，我方收尾)** | **= f**（最新仍我方） |
| phoc `!829` | `opened` / `2026-11-28T09:42:08.756Z` / **2** / `sha c2d2bf38` | **8** 条；末 3：`09:40:45`(sys) `09:40:54`(sys) **`09:42:08.734 xuqianhui1001`(人)** | **= f** |
| phosh `!2005` | `opened` / `2026-11-27T08:24:39.948Z` / **3** / `sha 5300355a` | **7** 条；末 3：`11-24T06:46:10`(sys) `11-24T06:53:31`(sys) **`11-27T08:24:39.881 xuqianhui1001`(人，AI 披露)** | **= f** |
| stevia `#127` | `opened` / `2026-11-29T05:54:37.698Z` / **0** | **3** 条，全 system（`05:54:57`/`05:55:04`/`06:01:27`，均「mentioned in commit/MR」） | **= f** |
| stevia `!344` | `opened` / `2026-11-29T09:02:31.779Z` / **2** / `sha 32d3f319` | **4** 条；末 3：`06:01:40`(sys) → **`11-29T07:45:58.731 guidog`(人，对方)** → **`11-29T09:02:31.752 xuqianhui1001`(人，我方回应)** | **= f**（仍等 guidog） |
| gmobile `!131` | `opened` / `2026-11-30T01:29:59.259Z` / **2** / `sha 4865aa8d` | **7** 条；末 3：`11-28T09:39:36`(sys) → `11-28T09:40:15 xuqianhui1001`(人，AI 披露答复) → **`2026-11-30T01:29:59.294 xuqianhui1001`(sys，标题改写 = 父代理 T29 动作)** | = f（沿 f 口径：该标题改动是父代理所做，不报异常） |
| GNOME 组聚合（窗口） | `groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T03:00:48Z` ⇒ **0 / 0** | — | 窗口内零活动 |

> 说明：`user_notes_count` 只计人类 note，`/notes?per_page=100` 返回含 system note，两者数字不同属正常（本轮把两者都记下来，避免像前几轮那样出现「13 vs 20」对不上的疑问）。

### 1.5 必查点 5 — GitHub `linux-msm/hexagonrpc` PR `#31`

| 项 | 读数 | 增量 |
|---|---|---|
| PR 主体 | `open`、`updated_at 2026-11-29T00:26:47Z`、`head.sha a23886a1`、`mergeable true`、`mergeable_state unstable`、`review_comments=2`、issue `comments=0` | **= f** |
| reviews（逐条） | `COMMENTED flamingradian 2026-11-28T16:55:55Z` → `COMMENTED xiaquwan1001 2026-11-29T00:26:47Z` | = f（我方已回，未再有新评审） |
| inline review comments | 2 条，均落在 `hexagonrpcd/hexagonfs.c:452`（`flamingradian 11-28T16:55:55Z`、`xiaquwan1001 11-29T00:26:47Z`） | = f |
| check 状态 | check-runs 仅 **`DCO completed/success`**；combined status `{state: pending, n:0}`；workflow runs 最新 = **`46206410234 Build+test writable-overlay pull_request completed/action_required 2026-11-29T00:26:45Z`**（前 8 条全 `action_required`） | **= f（首贡献者待维护者点批准，仍卡着）** |

### 1.6 必查点 6 — 邮件（USTC + Outlook）

| 通道 | 读数 | 窗口内新信 |
|---|---|---|
| USTC keyring | 可用（`read-mail-ustc.py` 模块取密码成功，未锁） | — |
| USTC `INBOX SINCE 30-Nov-2026` | `['10519','10520','10521']`；逐封头：`10519 Date Mon, 30 Nov 2026 00:36:02 -0000 From Patchwork <patchwork@linuxtv.org> Subject [linux-media] Patch notification: 2 patches updated` · `10520 Date Mon, 30 Nov 2026 01:35:30 +0000 From sashiko-bot Subject Re: [PATCH v17 0/3]…` · `10521 Date Mon, 30 Nov 2026 09:39:14 +0800 From Jie Gan <jie.gan@oss.qualcomm.com> Subject Re: [PATCH 0/2] arm64: dts: qcom: sm8750: describe the TNOC AMBA periphid`；INBOX `ALL` 总数 10521 | **0**（三封全早于窗口 `03:00:48Z`） |
| USTC `"Junk E-mail"` | `SINCE 30-Nov` ⇒ `[]`（ALL 总数 240） | 0 |
| USTC `"Sent Items"` | `SINCE 30-Nov` ⇒ `['410','411','412','413']`（ALL 总数 413） | **0 发信** |
| Outlook `--check` | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 通道正常 |
| **Outlook inbox（窗口内 2 封，同题）** | `4912  *  2026-11-30 11:13  Debian GitLab  qcom-linux \| Failed pipeline for mobian-sm8750-7.2 \| 48bccc69`、`4909  *  2026-11-30 11:13  Debian GitLab  qcom-linux \| Failed pipeline for mobian-sm8750-7.2 \| 48bccc69`（`11:13 CST = 03:13Z`，两封均 unread） | **★2 封全自动**（= §1.3 的 pipeline `1226187`；同一失败发了两条通知，API 侧只看到 1 条 pipeline，可能一条来自子 pipeline `1226188`） |
| Outlook 其它箱 | inbox 下一条仍是 `4905 GNOME Discourse [Summary] 11-30 09:58 (=01:58Z)`；junk 首条 `161 GoRaven 11-30 05:45 (=11-29T21:45Z)`；sent 首条 `85 himalaya SMTP test 11-28 12:03` | **= f（无新）** |

**窗口内新信逐封判读**：`4909`/`4912` = GitLab CI 机器人通知，**需我方动作 = 是（但属父代理 lane：要不要修 fork CI 见 §2-A）**；其余 0 封。

### 1.7 必查点 7 — wayland-devel 两 MID + patchwork

| 项 | 读数 | 增量 |
|---|---|---|
| wayland-devel 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` | HTTP `200 / 19217 B`；`0 comments / 1 participants`；线程内**只有 1 封**（`Qianhui Xu 29 Nov 2026 1:42 p.m.`，正文含「I sent this before my subscription was approved, so an earlier copy may still be sitting in the moderation queue」） | **= f（仍 0 回复）** |
| 旧 MID `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` | 线程页内**不出现**（页面里唯一 message 链接仍指向线程 id）；`/message/<旧 MID>/` ⇒ **404** | **仍未进归档**（沿 f 口径：按「先等」不重发） |
| 重发件 MID `<179595257914.1293829.15127854622255335514@mail.ustc.edu.cn>` | `/message/<重发 MID>/` ⇒ 404（该部署的 message 路径不按 MID 解析），但线程页确实承载那封「Note: I sent this before…」⇒ **重发件在归档里、0 回复** | = f |
| patchwork kernel.org | `api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn` ⇒ HTTP `200` / **7046 B**，`grep -c anubis` = **7** ⇒ 仍是 Anubis 挑战页 | **仍不可用**（记通道不可用 ≠ 0 读数） |

---

## §2 需父代理决策项

| # | 事项 | 类型 | 建议 / 待选 |
|---|---|---|---|
| **A** | **fork `xuqianhui/qcom-linux` 新分支 `mobian-sm8750-7.2` 的 CI 红**：pipeline `1226187` failed，子 `1226188` 的 `build`/`build i386`/`build source` 三个 job `script_failure`（`test-build-any`/`test-build-all` 反而 success）。job trace 需 token（**401**）⇒ 本轮**无法给出原因**，也不推断 | **需决策（父代理 lane）** | 三选一：(a) **不管**（fork 只当 staging，真评审面是 MR；但红 pipeline 会挂在 `#61` 的叙事里，维护者点进来会看到）；(b) 用用户已登录的 salsa PAT 取 `jobs/10743703/trace` 定因（我先不做，**凭据不入文件**）；(c) 之后 push 时加 `-o ci.skip` 或只在推 MR 时跑 CI。**本 lane 不做任何写操作** |
| **B** | **f 轮旁证被推翻**：Greg 并未在窗口内发过 `linux-usb`；他的末封是 `11-29T16:52:26Z`，Thinh 末封 `11-25T02:49:23Z` | 结论更正（供父代理记账） | 若后续报告/口播里引用过「Greg 在线但没选我们」，需按本条更正；v17 的「静默」现在应解释为**主审双人都不在线**，而非选择性忽略 |
| **C** | dwc3 v17：静默 117 min，0 人类评审、0 trailer | 观察项 | **不催**。折中口径：等 Greg/Thinh 任一人上线后再计时；若到 `2026-12-01T01:26Z`（投出 24 h）仍 0，再考虑一次性 polite ping（需用户放行投递） |
| **D** | salsa `#61` 现状：我方 `03:11:32Z` 自答（分支已推，3 commits / 184 files / +41197 −719，base `v7.2.15` tag `497791a0`），维护者 0 回 | 观察项 | 静默 ≈10.4 h（相对 03:23Z）。等待 `tiol`/Thomas Goirand 答复「建 `mobian-sm8750-7.2` 上游分支 / in-tree vs quilt」 |
| **E** | GNOME 七件全静默（最新人类 note 仍是我方 `11-29T09:02:31Z` / `11-28T09:42:12Z`；组内窗口 0/0） | 观察项 | 无动作 |
| **F** | hexagonrpc `#31`：`Build+test` 5+ 次 run 全 `action_required`，`flamingradian` 未再评审 | 观察项 | 等维护者点批准；不 ping |
| **G** | 通道能力更新：**salsa `discussions.json` 匿名可读**（本轮靠它读出 `#61` 的 note 正文与作者，绕开了 f 轮「notes 正文 401」的限制）；**但** salsa API 的 `issues/61/notes` 仍 401、**job trace 401**（需 token） | 工具面结论 | f 轮 §3-G 的「`#61` 无回只能靠 `user_notes_count`」应作废：note 正文+作者可匿名读。**建议后续 D10 一律用 `/-/issues/<iid>/discussions.json`** |
| **H** | patchwork kernel.org 仍 Anubis（7046 B / 7 处） | 阻塞（沿袭） | dwc3 / TNOC / elden / battmgr / pstore / fastrpc 的 `state/delegate/checks` 全盲；修法属写操作 |
| **I** | 本文件落盘会触发 `reports/README.md` 索引（§31）与角度层指针（§33）两道门禁 | 需父代理处理（我**未**改共享 README / `TASKS/`） | 实测（03:25Z）：`31-reports-index.sh` ⇒ `[FAIL] reports/README.md 过期（rc=1）`；`33-reports-orphan.sh` ⇒ `[FAIL] 有孤儿报告 1 篇（rc=1）`，其自测 15 条断言 `FAIL=0`（门本身正常）。修法照旧：`python3 scripts/reports-index.py` + 在 `TASKS/dim/D10.md` 追加单行（示例见 f 轮 §3-H），内容建议：<br>`- comm-track-20261130-g.md — D10 通信跟踪 g 轮（只读）：人类新信 0；salsa 分支 48bccc69 已推但 fork CI build 阶段红；Greg/Thinh 窗口内均无 linux-usb 发文（f 轮旁证更正）。` |
| **J** | 本 lane 未做、也不应做：salsa `#61` 的维护者 ping、salsa CI 修复、fork 分支改名、MR 开启 | 边界声明 | 全部属写操作，需用户按批放行 |

---

## §3 残余风险

1. **窗口仅 ≈23 min**（03:00:48Z → 03:23:47Z）。所有「0」均为分钟级结论，**不可外推全天**。
2. **salsa pipeline 失败原因不可读**：`jobs/<id>/trace` = 401（无 token）⇒ 本报告只给 job 名/状态/`script_failure`，**不给原因**；若父代理需要定因，须用用户 PAT 或网页登录读 trace。
3. **`f:` 检索在 lore 返回 404**（`f:<addr> AND d:<date>`），本轮改用 `f:<addr>&x=A` 按时间倒序取首条 ⇒ 「Greg/Thinh 窗口内无发文」是**首页结果**的推断空间极小，但严格说只能保证「其最新一封的日期是 X」，不能保证「X 之后确实没有别的」；两条读数与 f 轮 `d:20261130` 列表（窗口内 `linux-usb` 全部 12 封，无署名为 Greg/Thinh 者）交叉一致。
4. **Outlook 两条通知的差异未查**（同题同时间、两个 envelope id）：可能分别对应父 pipeline `1226187` 与子 pipeline `1226188`；未读正文（避免 `message read` 改已读态），如需精确对应请另派。
5. **patchwork 覆盖不对称**：kernel.org（soc/qcom）挡、linuxtv 未复扫 ⇒ 若 v17 或 TNOC 被标 `changes-requested`/`superseded`，本轮看不到（只能靠 lore 邮件面判断）。
6. **v17「0 trailer」的边界**：扫描对象是 lore 归档线程正文；私下（reply-to-author）评审或尚未入档的列表本轮读不到；USTC `INBOX` 窗口内 0 新人类件已基本排除「私下发我」这条路。
7. **fork 侧只读 salsa**：本地内核树/remote 不在本 lane 视野；分支内容（3 commits / 184 files）只来自 `#61` 我方 note 与 branch API 的 sha 时间，**未做内容校验**。
8. **门禁副作用**：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。

---

## §4 原始命令（可复现，节选）

```bash
# 时钟
curl -sI --noproxy '*' https://lore.kernel.org/all/ | grep -i '^date:'; date -u +%FT%TZ
# ⇒ date: Mon, 30 Nov 2026 03:23:48 GMT  /  2026-11-30T03:23:47Z

# 1) dwc3 v17 线程 + trailer 扫描（t.mbox.gz，Anubis PoW）
python3 /tmp/lore_threads_c.py            # dwc3-v17 83658B / 5 封 / 末 sashiko 2026-11-30T01:35:30Z
python3 - <<'EOF'                          # 解压后逐 tag 计数 = 全 0（见 §1.1）
EOF
python3 /tmp/lore_check_d.py               # 13/13 OK（sashiko 在 devicetree / arm-msm 为 404，预期）

# 1b) 主审活跃度旁证
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3Agregkh&x=A'          # 首条 2026-11-29T16:52:26Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3AThinh.Nguyen&x=A'    # 首条 2026-11-25T02:49:23Z
# 窗口内 linux-usb 全量（12 封）中唯一 dwc3 侧人 = Peter Chen 2026-11-30T03:02:50Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=d%3A20261130'

# 2) droidloom
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api repos/denialwm/droidloom/issues/79/comments --jq '.[]|"\(.id) \(.user.login) \(.created_at)"'
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"#\(.number) \(.state) \(.created_at)"'
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq .total_count          # 0
gh api repos/denialwm/droidloom/releases --jq '.[]|"\(.name) \(.published_at)"'    # 仅 2026-09-11 一件
gh api repos/denialwm/droidloom --jq '{pushed_at,open_issues}'                       # 00:53:24Z / 36
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T03:00:48Z' --jq length     # 0

# 3) salsa #61 + fork 分支 + pipeline（匿名）
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61/discussions.json'
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git | grep 8750
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/repository/branches?per_page=100'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=5'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines/1226187/bridges'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines/1226188/jobs?per_page=50'
curl -sS --noproxy '*' -o /dev/null -w '%{http_code}\n' 'https://salsa.debian.org/api/v4/projects/120653/jobs/10743703/trace'   # 401

# 4) GNOME（PAT from secret-tool；直连 200，本轮未切节点）
TOK=$(secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org)
for p in 16747/merge_requests/2013 16763/issues/125 16763/merge_requests/829 16747/merge_requests/2005 \
         19269/issues/127 19269/merge_requests/344 22559/merge_requests/131; do
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p"
  curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/projects/$p/notes?per_page=100&sort=asc"
done
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/issues?state=all&updated_after=2026-11-30T03:00:48Z'
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/merge_requests?state=all&updated_after=2026-11-30T03:00:48Z'

# 5) hexagonrpc
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '{state,updated_at,sha:.head.sha,review_comments,mergeable_state}'
gh api repos/linux-msm/hexagonrpc/pulls/31/reviews --jq '.[]|"\(.state) \(.user.login) \(.submitted_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/comments --jq '.[]|"\(.user.login) \(.created_at) \(.path):\(.line)"'
gh api "repos/linux-msm/hexagonrpc/commits/a23886a1e4b5b62de30b20cf78740af99e360c67/check-runs" --jq '.check_runs[]|"\(.name) \(.status)/\(.conclusion)"'
gh api 'repos/linux-msm/hexagonrpc/actions/runs?per_page=8' --jq '.workflow_runs[]|"\(.id) \(.name) \(.status)/\(.conclusion) \(.created_at)"'

# 6) 邮箱
python3 - <<'EOF'   # read-mail-ustc 模块：INBOX/Junk/Sent 各 SINCE 30-Nov-2026 + BODY.PEEK 头
EOF
sh scripts/read-mail-outlook.sh --check
sh scripts/read-mail-outlook.sh --days 2 --mailbox all
sh scripts/read-mail-outlook.sh --days 2 --mailbox junk
sh scripts/read-mail-outlook.sh --days 2 --mailbox sent

# 7) wayland-devel + patchwork
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/wd2.html -w '%{http_code} %{size_download}\n' \
  'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/'   # 200 19217 / 0 comments / 1 participants
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'; grep -c anubis /tmp/pwk.out   # 200 7046 / 7
```

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-g.md`（本文件，唯一写入面）
