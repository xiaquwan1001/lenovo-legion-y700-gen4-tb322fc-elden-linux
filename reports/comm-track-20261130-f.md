# D10 通信跟踪 · 2026-11-30（f 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T02:35:47Z` → 读数末点 `2026-11-30T03:00:48Z`（≈25 min）。
> 起点 = 上一轮全账 `reports/comm-track-20261130-e.md` 的读数末点（e 轮窗口 01:49Z→02:35:47Z）。
> **时钟核对**：本地 `date -u` = `2026-11-30T03:00:48Z` vs lore HTTP `date: Mon, 30 Nov 2026 03:00:49 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` / 未改任何共享 README / 未 `git commit`。
> **写入面**：仅本文件。取数复用 `~/.local/bin/lore-query.py`、`~/.local/bin/read-mail-ustc.py`、`scripts/read-mail-outlook.sh` 与 `/tmp/lore_threads_c.py`、`/tmp/lore_check_d.py`、`/tmp/lore_tnoc_d.py`（均 e 轮既有，未新增脚本）。

---

## §0 三行结论

1. **零人类新信**：USTC `INBOX SINCE 30-Nov-2026` 仍 = `10519/10520/10521`（末封仍是 Jie Gan `01:39:14Z`，e 轮已记账），Junk `[]`，Sent 仍 `410..413`（= v17 四封，**本轮零发信**）；Outlook `--check` **6/6 PASS**，inbox 首条仍是 `4905 GNOME Discourse [Summary] @01:58:16Z`（e 轮已记）⇒ **窗口内 0 封新信**。
2. **dwc3 v17 仍无人类回音**：线程 **5 封 / 83658 B**（4 我方 + 1 sashiko），**`Reviewed-by` / `Tested-by` / `Acked-by` / `Reported-by` 计数全 = 0**；静默 **94 min**（cover `01:26:00Z` → 03:00Z）。旁证：**Greg 本轮确实在 `linux-usb` 活跃**（`02:28:54Z` 回了他人的 driver-core 系列），**只是没碰我们的线程** ⇒ 「维护者不在线」不能作为解释，只能继续等。
3. **其余必查项全零增量**（droidloom / GNOME 六件 / phosh `!2013` / gmobile `!131` / salsa `#61` / fd.o `#343` / hexagonrpc `#31` / wayland-devel / lore 七线程 / TNOC / linuxtv / feedbackd）。**唯一新事实 = salsa fork 分支尚未 push**：`xuqianhui/qcom-linux` `last_activity_at = 2026-11-29T12:07:13Z`（= 建仓时刻，**无任何 push 事件**），`ls-remote --heads` = **52 个分支、无一含 `8750`/`elden`**（详见 §1.4）。

---

## §1 逐条状态表（只报增量；与 e 轮相同者标注「= e」）

### 1.1 必查点 1 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 本轮读数（03:00Z） | 增量 |
|---|---|---|
| 线程封数（`t.mbox.gz`） | **5 封 / 83658 B**；`[1] -3 :02 / [2] -4 :03 / [3] -2 :01 / [4] -1 01:26:00Z`（我方）；`[5]` sashiko `01:35:30Z` | **= e（0 新）** |
| **评审 tag 扫描**（整线程正文 grep） | `Reviewed-by` **0** · `Tested-by` **0** · `Acked-by` **0** · `Reported-by` **0** | **本项为该轮新做的显式核查**：**无任何 tag** |
| **Thinh Nguyen** | **0 封** | = e |
| **Greg KH** | **0 封**（但其 `02:28:54Z` 在 `linux-usb` 回了 `[PATCH 16/17] driver core: …`（`awzfVpjr0UWk5PJD@gnr-sp-2s-612`）⇒ 人**在线**、**未选我们的线程**） | **新旁证**（不改结论，但推翻「他没上线」的假设） |
| lore 全档检索 | `all/?q=dwc3+AND+s:connectors+AND+d:20261130` ⇒ 只回 **3 条**（`-0 01:26:16Z`、`-1 01:26:16Z`、sashiko `01:35:31Z`）；`all/?q="two connectors sharing one"` 最新一条仍是 sashiko | **= e** |
| 归档复核（13/13） | `linux-usb`：sashiko + `-1..-4` **5/5 OK**；`linux-devicetree` / `linux-arm-msm`：`-1..-4` **4/4 OK**、sashiko `404`（其 `Cc:` 只含 `linux-usb` ⇒ 预期） | **= e（13/13）** |
| 邮箱侧 | `INBOX` 无 v17 相关新件；`Sent Items SINCE 30-Nov` 仍 `410..413` | 0 新 |
| 静默时长 | cover `01:26:00Z` → `03:00:48Z` = **94 min** | +25 min，仍属正常 |

**结论**：v17 唯一外部反馈仍是机器人「no issues」；**欠动作 = 无**。sashiko「no issues」**不得**当审核背书、**不得**在 vN 覆盖信里引用（沿 e 轮口径）。

### 1.2 必查点 2 — denialwm/droidloom（#79 / #69 / #74 / #75 + 上游跟进）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79`（含我方候选修复评论 `7265933108`） | `open` `updated=01:12:14Z` `c=1`；唯一评论仍 `xiaquwan1001 01:12:14Z`「Candidate fix … (route (a))」 | **= e**（维护者 0 回；现龄 ≈1 h48 m） |
| `#69` | `open` `updated=2026-11-28T01:55:36Z` `c=0` | = e |
| `#74` / `#75` | `open` `updated=2026-11-29T02:36:46Z` / `:50Z` `c=0` | = e |
| 新 issue / 新 PR | `state=all&sort=created&desc` 前 8 = `72..79`（最大仍 `#79`，`created 01:05:47Z`）；`open_issues=36`；`search q=repo:…+type:pr` ⇒ **`total_count=0`**（该仓无 PR，`/pulls` API 亦 `404`） | **= e（无新）** + PR 面确认为「结构性为 0」 |
| 新 release | `releases` 仅 `packages @ 2026-09-11T13:09:20Z` | = e（无 release 57） |
| 仓内提交 | `pushed_at = 2026-11-30T00:53:24Z`；`commits?since=02:30Z` ⇒ **`[]`** | 0 新 |

### 1.3 必查点 3 — phosh `!2013` + gmobile `!131`

| 对象 | 读数 | 增量 |
|---|---|---|
| `!2013` 主体 | `opened`、`sha bc6975ae`、`updated 2026-11-30T00:38:37Z`、`user_notes_count=0` | **= e** |
| `!2013` notes（逐条） | 仍 **2 条 system**：`00:38:42Z mentioned in commit` / `00:38:44Z added 1 commit (bc6975ae - app-grid-button)` | **0 人类评审意见** |
| `!2013` pipeline | 最新 `1155582 manual 00:45:02Z bc6975ae`；更早 `1155581/1155580 canceled`（旧 sha `2eb4ffc9`） | **= e**（`manual` 为 phosh 常态；play 属写操作，不做） |
| gmobile `!131` | `opened` notes=2（`user_notes_count=2`）、`updated 2026-11-30T01:29:59Z` = title 改写（父代理所为，沿 e 轮口径不报异常）；逐条 notes 首条即该 title 变更，其后仍是我方 `11-28T09:40:15Z` 的 AI 披露答复，guidog 问句（`11-28T08:47:48Z`）**未再被跟** | **= e（等对方）** |

### 1.4 必查点 4 — salsa `qcom-linux` `#61` + **fork 分支 ls-remote**

| 项 | 读数 | 增量 |
|---|---|---|
| `#61`（Mobian 内核） | `opened`、`updated 2026-11-29T13:01:48Z`、`user_notes_count=0`、`author=xuqianhui` | **= e**（静默 ≈13.98 h，无任何回复） |
| `Mobian-team` 群（窗口内） | `issues updated_after=02:35:47Z` ⇒ **0**；`merge_requests` 同 ⇒ **0** | 窗口内零活动 |
| `Mobian-team` 群（11-29 起，作背景） | issues：仅 `#61`；MRs：`!34 18:30:19Z`、`!63 18:21:24Z`、`!62 08:35:22Z`、`!173 11:52:17Z`（**全为 11-29 旧件，非我方**） | 与 e 轮一致，无新增 |
| 上游仓 `88694` commits | `since=2026-11-30T00:00:00Z` ⇒ **`[]`** | 上游未动 |
| 上游 `ls-remote --heads` grep `8750\|elden` | **无匹配** | sm8750 分支仍不存在于上游 |
| **fork `xuqianhui/qcom-linux`（id 120653）** | `last_activity_at = 2026-11-29T12:07:13Z` = **建仓时刻**；`events?per_page=8` ⇒ **只有 `created 12:07:14Z` 一条，无 `pushed` 事件** | **★本轮新读数：分支尚未 push** |
| **fork `ls-remote --heads`** | **52 个 heads**，全部为继承自上游的 `mobian-*` / `wip/tiol/*` / `wip/a-wai/*`；**无 `mobian-sm8750-*`、无含 `elden`/`8750` 的分支** | 同上 |

**结论**：父代理另一 lane 的分支推送**在本轮读数末点前未发生**（既无 push 事件、也无对应 ref）。若后续推成功，下一轮只需记 `ls-remote` 的 `refs/heads/<name>` + sha 与 `#61` 是否有人回。**本轮不代推、不代开 MR。**

### 1.5 必查点 5（常设对象）

| 对象 | 读数 | 增量 |
|---|---|---|
| USTC `INBOX SINCE 30-Nov-2026` | `[10519, 10520, 10521]` | **0 新**（末封仍 `10521` Jie Gan `01:39:14Z`） |
| USTC `"Junk E-mail"` | `[]` | 0 新 |
| USTC `"Sent Items"` | `[410, 411, 412, 413]` | **0 发信** |
| Outlook（`--check`） | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 正常 |
| Outlook inbox | 首条仍 `4905 GNOME Discourse [Summary] @ 2026-11-30 09:58 CST = 01:58:16Z` | **0 新** |
| Outlook junk / sent | junk 首条 `161 GoRaven @11-30 05:45 CST`（= `11-29T21:45Z`，= e）；sent 首条 `85 himalaya SMTP test @11-28 12:03` | **= e** |
| lore 七线程 | battmgr-v3 **25**（末 `11-29T17:19:17+0800` 我方）· dpugamma-v2 **2**（`11-29T08:39:11+0800` 我方）· elden-v10 **4**（`11-26T05:30:05Z` sashiko）· dsi-phy-v3 **2**（`11-27T22:26:47+0200` Dmitry R-b）· dwc3-v16 **5**（`11-25T14:36:13Z` sashiko）· pstore-v1 **4**（`11-25T17:07:09+0800` 我方）· adsp-v3 **8**（`11-25T10:23:28+0800` 我方） | **全部 = e** |
| lore TNOC 线程（第 8 条） | 仍 **6 封 / 15026 B**；末封 = `Jie Gan 2026-11-30 09:39:14 +0800` ⇒ **其后无人跟** | **= e** |
| GNOME 六件（逐件 `updated_at`） | `phoc#125` 13 notes `11-28T09:42:12Z` · `phoc!829` 2 notes `11-28T09:42:08Z` · `phosh!2005` 3 notes `11-27T08:24:39Z` · `stevia#127` 0 notes `11-29T05:54:37Z` · `stevia!344` 2 notes `11-29T09:02:31Z` · `gmobile!131` 见 §1.3 | **逐条未变** |
| GNOME 群聚合（窗口） | `World/Phosh` `updated_after=02:35:47Z` ⇒ issues **0** / MRs **0** | 窗口内零活动 |
| fd.o `wayland-protocols` `#343` | `opened` `updated 2026-11-29T12:16:48Z` `user_notes_count=0` | **= e**（正文 401，见 §3-F） |
| hexagonrpc `#31` | `open` `updated 2026-11-29T00:26:47Z` `sha a23886a1` `review_comments=2` | = e |
| gitlab.com `mobian1` | `groups/mobian1/issues?updated_after=11-29T00:00Z` ⇒ **`[]`** | = e |
| wayland-devel `navigation-intent` 线程 | `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2` ⇒ HTTP `200 / 19217 B`、**`0 comments / 1 participants`** | **= e**（仍只有我方那封） |
| patchwork kernel.org（soc/qcom 面） | `200 / **7043 B**`，`grep -c anubis` = **7** ⇒ 仍是挑战页 | **仍不可用**（≠ 0 读数） |
| patchwork linuxtv（media 面） | `175036 under-review 11-28T02:36:28` · `175033 superseded 11-28T00:37:37` · `174913/174907/174910 changes-requested 11-27T15:20`（其余 168139/168136/167839 仍是 `new`） | **= e** |

### 1.6 必查点 6（新增）— feedbackd 上游现状（我方尚未开 issue/MR，只记现状）

| 项 | 读数 | 增量 |
|---|---|---|
| 项目 | `gitlab.freedesktop.org/feedbackd/feedbackd`（id **24802**），默认 `main` | = e |
| 新 issue（本窗口 / 自 11-26） | `issues?updated_after=2026-11-26T00:00:00Z` ⇒ 仅 **`#64` `README.md: triggering events via gdbus not possible`（`updated 2026-11-26T07:51:13Z`）**；**窗口内新增 = 0** | **0 新** |
| 新 MR | 按 `updated_at` 倒序前 3：`!219 11-27T11:06:16Z` · `!225 11-27T09:47:52Z` · `!226 11-25T18:21:17Z`；**无 11-27 之后的新件** | **0 新** |
| `udev` 相关 issue 检索 | **仅 `#87`**（`vibra: Consider using gain …`，`open`，`2025-03-09`，未变） | = e |
| 与我方（D18）相关的既有事实 | ① `aw86927-haptics` 规则自 **v0.8.5** 起在官方 `data/72-feedbackd.rules`；② 上游**持续接受**「第三方设备自加规则」型 MR：`!222 rules: Add WIP AW86224 Motorola Edge30 haptics driver` 已于 **2026-10-29 merged** ⇒ 「加一条规则」这条路在上游是**活的**（但 aw86927 已无需再加） | **新增旁证！222**（不改 e 轮改判，但补强「不必去上游开 issue」的结论） |

**结论**：feedbackd 上游**无新动态**；我方**仍未开**任何 issue/MR（保持不动），e 轮 §3-C 的处置建议（distro 升级 ≥ v0.8.5，兜底 `/etc/udev/rules.d/90-elden-vibra.rules`）**不变**。

---

## §2 原始命令 + 读数（可复现）

### 2.1 时钟核对
```bash
curl -sI https://lore.kernel.org/all/ | grep -i '^date:'; date -u +%FT%TZ
# ⇒ date: Mon, 30 Nov 2026 03:00:49 GMT  /  2026-11-30T03:00:48Z（差 1 s）
```

### 2.2 USTC 三箱（不加 `--seen`，readonly SELECT）
```bash
python3 - <<'EOF'
import imaplib, importlib.util
spec = importlib.util.spec_from_file_location("rm", "/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
M = imaplib.IMAP4_SSL(rm.HOST, rm.PORT); M.login(rm.USER, rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True); print(box, M.search(None,'(SINCE "30-Nov-2026")')[1][0].split())
EOF
# ⇒ INBOX ['10519','10520','10521'] / Junk [] / Sent ['410'..'413']
```

### 2.3 Outlook
```bash
sh scripts/read-mail-outlook.sh --check                # 6/6 PASS
sh scripts/read-mail-outlook.sh --days 2 --mailbox all # inbox 首条 4905|2026-11-30 09:58|GNOME Discourse [Summary]
```

### 2.4 lore 八线程（`/tmp/lore_threads_c.py`，过 Anubis PoW；`t.mbox.gz` + `(?m)^From \S+` 计数）
```bash
python3 /tmp/lore_threads_c.py    # dwc3-v17 83658B/5/末 01:35:30Z sashiko；其余七线程封数与末封时间 = e
python3 /tmp/lore_tnoc_d.py       # TNOC 6 封 / 15026B，末封 Jie Gan 2026-11-30 09:39:14 +0800
```

### 2.5 v17 归档逐 MID 复核 + **评审 tag 扫描**
```bash
python3 /tmp/lore_check_d.py
# linux-usb        sashiko-outbox-240210:OK   -1..-4:OK
# linux-devicetree sashiko-outbox-240210:404  -1..-4:OK
# linux-arm-msm    sashiko-outbox-240210:404  -1..-4:OK
python3 - <<'EOF'   # 拉 v17 t.mbox.gz 后逐 tag 计数
# bytes 83658  msgs 5
# Reviewed-by 0 / Tested-by 0 / Acked-by 0 / Reported-by 0
EOF
```

### 2.6 lore 定向检索（新增旁证）
```bash
python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/all/?q=dwc3+AND+s%3Aconnectors+AND+d%3A20261130"
python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/linux-usb/?q=d:20261130"
# ⇒ 02:28:54Z 「Re: [PATCH 16/17] driver core: …」awzfVpjr0UWk5PJD@gnr-sp-2s-612（Greg 在线、未碰 v17）
```

### 2.7 GitHub / GitLab / salsa / fd.o
```bash
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'          # open 01:12:14Z c=1
gh api repos/denialwm/droidloom --jq '{pushed_at,open_issues,fork}'                                 # 00:53:24Z / 36 / false
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq '.total_count'                        # 0
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) \(.updated_at) c=\(.comments)"'; done
for p in 16747/merge_requests/2013 16763/issues/125 16763/merge_requests/829 16747/merge_requests/2005 \
         19269/issues/127 19269/merge_requests/344 22559/merge_requests/131; do
  glab api --hostname gitlab.gnome.org "projects/$p" | jq -r '[.references.full,.state,.updated_at,(.user_notes_count|tostring)]|@tsv'; done
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/notes?per_page=20'
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/pipelines?per_page=3'
glab api --hostname gitlab.gnome.org 'projects/22559/merge_requests/131/notes?per_page=10'
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T02:35:47Z'
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) rc=\(.review_comments)"'
glab api --hostname gitlab.com 'groups/mobian1/issues?state=all&updated_after=2026-11-29T00:00:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/groups/Mobian-team/{issues,merge_requests}?state=all&updated_after=2026-11-30T02:35:47Z'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
```

### 2.8 salsa fork 分支（本轮重点，只读）
```bash
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653' \
  | jq -r '[.path_with_namespace,.last_activity_at]|@tsv'          # xuqianhui/qcom-linux  2026-11-29T12:07:13.892Z
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/events?per_page=8' \
  | jq -r '.[]|"\(.created_at) \(.action_name)"'                  # 2026-11-29T12:07:14.140Z created（仅此一条）
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git   # 52 heads
GIT_TERMINAL_PROMPT=0 git ls-remote https://salsa.debian.org/xuqianhui/qcom-linux.git | grep -Ei '8750|elden'   # 无匹配
GIT_TERMINAL_PROMPT=0 git ls-remote https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux.git | grep -Ei '8750|elden'  # 无匹配
```
（注：`git ls-remote` 全量 12082 行中含 `8750` 的仅为 tag 名/哈希巧合，已用 `--heads` + `refs/heads/` 前缀复核排除。）

### 2.9 feedbackd（fd.o id 24802）
```bash
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/issues?state=all&order_by=updated_at&per_page=8'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/merge_requests?state=all&order_by=updated_at&per_page=8'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/issues?search=udev&state=all&per_page=20'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/issues?state=opened&updated_after=2026-11-26T00:00:00Z&per_page=20'
```

### 2.10 patchwork 两面 / wayland-devel
```bash
curl -sS -A 'Mozilla/5.0' -o /tmp/pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'; grep -c anubis /tmp/pwk.out   # 200 7043 / 7
curl -sS -A 'Mozilla/5.0' 'https://patchwork.linuxtv.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=10'
curl -sS -A 'Mozilla/5.0' 'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/' \
  -o /tmp/wd.html -w '%{http_code} %{size_download}\n'; grep -oE '[0-9]+ (comments|participants)' /tmp/wd.html   # 200 19217 / 0 comments / 1 participants
```

---

## §3 欠动作 / 需裁决

| # | 事项 | 类型 | 建议动作 | 依据 |
|---|---|---|---|---|
| **A** | dwc3 v17：人类 0 回、静默 94 min；**Greg 同窗口在 `linux-usb` 活跃（02:28Z 回他人）** | 观察项 | **不催**。若 24 h 仍无回（≈11-30 01:26Z +24h），再考虑一次性 polite ping；不得引用 sashiko「no issues」当背书 | §1.1 |
| **B** | droidloom `#79`：维护者 ≈1 h48 m 未回 | 观察项 | 不催（等 24 h） | §1.2 |
| **C** | **salsa fork 分支尚未 push**（fork `last_activity = 建仓时刻`、52 heads 无 `sm8750`/`elden`） | **交接项（父代理另一 lane）** | 若该 lane 已推或稍后推，下一轮我只记 `ls-remote` 的 ref+sha；**本轮不代推**。推成功后仍须等 `#61` 的 `tiol` 答复再决定 MR 形态 | §1.4, §2.8 |
| **D** | feedbackd：e 轮改判（distro 升级 ≥ v0.8.5 / 兜底 `/etc/udev/rules.d/`）仍成立；本轮新增 `!222` 旁证（上游持续接受规则型 MR） | 结论（转 D18/部署 lane） | 维持 e 轮两条路；**不需要**去上游开 issue/MR；两条路都是写操作，本 lane 不做 | §1.6 |
| **E** | 本轮**无任何「必须回复」的人来信** | 结论 | 不需草稿；后续若出现评审，仍按三件必备（AI 披露 / 每条论断附可复现证据 / 逐条回应），**投递须用户按批放行** | §1 全表 |
| **F** | patchwork kernel.org 仍 Anubis（`7043 B` / 7 处） | 阻塞（工具面，沿袭 e） | dwc3 / TNOC / elden / battmgr / pstore / fastrpc 的 `state/delegate/checks` 全盲；修法属写操作，请裁 | §2.10 |
| **G** | salsa / fd.o 的 **notes 正文 401** | 阻塞（需用户） | `#61` / `#343` 的「无回」靠 `user_notes_count=0` 支撑，不影响判定；要正文需用户自建 PAT 并 `glab auth login`（**我不代建、不代填**） | §1.4, §1.5 |
| **H** | 本文件落盘会触发两道门禁：`reports/README.md` 索引未含本文件（§31）、`reports/` 无角度层指针（§33） | 需父代理处理（我**未**改共享 README / `TASKS/`） | 实测：`31-reports-index.sh` ⇒ `[FAIL] reports/README.md 过期（rc=1）`；`33-reports-orphan.sh` ⇒ `[FAIL] 有孤儿报告 1 篇（rc=1）`、自测 15 条断言 `FAIL=0`（门本身正常）。修法：`python3 scripts/reports-index.py`；并在角度层补合规指针（单行 ≤4 篇 + 一句真用途句），例如 `TASKS/dim/D10.md` 追加：<br>`- comm-track-20261130-f.md — D10 通信跟踪 f 轮（只读）：USTC 0 新 / v17 静默 94min 且 0 评审 tag（Greg 同窗口在线未回）/ salsa fork 分支未 push。` | `scripts/doctor/31-reports-index.sh`、`33-reports-orphan.sh` |
| **I** | salsa `#61` 静默 ≈14.0 h | 观察项（沿袭） | 处置（自答 / 转 MR / 搁置）仍需用户裁决 | §1.4 |
| **J** | wayland-devel 旧 MID 仍在 moderator 队列（0 comments / 1 participants） | 观察项 | 不催、不重发 | §1.5 |

---

## §4 残余风险

1. **窗口仅 ≈25 min**（本轮最短）。所有「0」均为分钟级结论，**不可外推全天**。
2. **`read-mail-ustc.py --replies-only` 仍失效**（`OUR_IDS` 硬编码 2026-10 三个 MID，`read-mail-ustc.py:13-15`）；本轮判据 = 精确 `SINCE` 计数 + lore `t.mbox.gz` + 各站 API 三路交叉，未再单跑该开关。
3. **patchwork 覆盖不对称**：linuxtv（media）通、kernel.org（soc/qcom）挡 ⇒ 若 v17 或 TNOC 被标 `changes-requested`/`superseded`，本轮看不到（只能靠 lore 邮件面判断）。
4. **v17「0 评审 tag」的边界**：扫描对象是 lore 归档线程正文；若有人在**私下**（仅 reply-to-author）发了 Reviewed-by，或 tag 出现在尚未入档的列表，本轮读不到（USTC `INBOX` 0 新信已把「私下直接发我」这条路基本排除）。
5. **fork 是否 push 只能看 salsa 侧**：本地内核树 remote/工作区不在本 lane 视野；若另一 lane 在**本地**已完成 commit 而尚未 push，本报告不作判断（只报 salsa 侧 `ls-remote`/events 读数）。
6. **本机 feedbackd 版本仍未直接读**（e 轮同）：`≤ v0.8.4` 是由 `90-feedbackd.rules` 文件名 + 无 `aw86927` 反推，建议 D18/部署 lane 用 `dpkg -l feedbackd` 直接确认。
7. **门禁副作用**：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。
8. **工作树副作用（非本会话）**：开工时 `git status --porcelain` **为空**；读数末点（03:00:20Z）出现 `M packaging/elden-userland/extra/usr/local/bin/elden-voice-input`、`M tools/voice-stt/voice-stt.sh`、`?? packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge`，（另有 lane 在跑 voice-input 面；`reports/droidloom-rotation-20261130.md` 已被该 lane 落盘并进索引）。本会话**只**新增 `reports/comm-track-20261130-f.md`，其余均未 touch。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-f.md`（本文件，唯一写入面）
