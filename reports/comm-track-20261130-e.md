# D10 通信跟踪 · 2026-11-30（e 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际）**：`2026-11-30T01:49:00Z` → 读数末点 `2026-11-30T02:35:47Z`（≈47 min）。
> 起点 = 上一轮全账 `reports/comm-track-20261130-d.md` 的读数末点（其窗口 01:36Z→01:49Z）。
> **时钟核对**：本地 `date -u` = `2026-11-30T02:30:24Z` vs lore HTTP `date: Mon, 30 Nov 2026 02:30:23 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信/未评论/未开 MR/未改订阅/未改 `TASKS/`/未改任何共享 README/未 `git commit`。
> **写入面**：仅本文件。临时取数脚本复用 `/tmp/`（`lore_threads_c.py`、`lore_check_d.py`、`lore_tnoc_d.py`），未新增脚本。

---

## §0 三行结论

1. **USTC 侧 0 封新信**（`INBOX SINCE 30-Nov-2026` 仍 = `10519/10520/10521`，最新 `10521` @01:39:14Z 已在 d 轮记账；Junk 0；Sent 仍 4 封 `410..413`）。
   **Outlook 1 封** = `GNOME Discourse` 周报摘要（`Date: 01:58:16Z`），自动化 digest，**无待办**。
2. **dwc3 v17 无变化**：线程仍 **5 封**（4 我方 + 1 sashiko「no issues」）；**Thinh / Greg = 0 回**（投出～69 min，不催）；归档复核仍 **13/13 应有件到齐**。
   droidloom / phosh / GNOME / salsa / fd.o / hexagonrpc / mobian / wayland-devel / patchwork——**逐条读数与 d 轮相同**（零增量）。
3. **新增项有实质结论（本轮唯一新事实）**：feedbackd 真上游 = **`https://gitlab.freedesktop.org/feedbackd/feedbackd`**（非 GNOME，也非 source.puri.sm 旧址）。
   其**无**「第三方 haptics 驱动需自加 udev 规则 / `FEEDBACKD_TYPE`」的独立 issue；**但该机制早已在上游落地**，且 **`aw86927-haptics` 自 v0.8.5 起就在官方规则里**
   ⇒ D18 判定的「需上游一条 udev 规则」应改判为「**需 distro 侧升级 feedbackd ≥ v0.8.5**」（详见 §1.6）。

---

## §1 逐条状态表（只报增量；与 d 轮相同者标注「= d」）

### 1.1 必查点 1 — dwc3 v17（cover MID `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`）

| 项 | 本轮读数 | 增量 |
|---|---|---|
| 线程封数（`t.mbox.gz`） | **5 封 / 83658 B**，`[1..4]` 我方 `-3 :02 / -4 :03 / -2 :01 / -1 01:26:00Z`，`[5]` sashiko `01:35:30Z` | **= d**（0 新） |
| **Thinh Nguyen** | **0 封** | = d |
| **Greg KH** | **0 封** | = d |
| 归档复核 | `linux-usb`：`-1..-4` + sashiko **5/5 OK**；`linux-devicetree` / `linux-arm-msm`：`-1..-4` **4/4 OK**、sashiko `404`（其 `Cc:` 只含 `linux-usb` ⇒ 预期） | **= d（13/13）** |
| 邮箱侧 | `INBOX` 无 v17 相关新件；`Sent Items SINCE 30-Nov` 仍 `410..413` | 0 新 |
| 静默时长 | cover `01:26:00Z` → 末点 `02:35:47Z` = **69 min** | 人类维护者历史响应 ≥ 数日 ⇒ **不催** |

**结论**：v17 唯一外部反馈仍是机器人「no issues」；**欠动作 = 无**。

### 1.2 必查点 2 — denialwm/droidloom（#79 / #69 / #74 / #75 + 上游跟进）

| 对象 | 读数（UTC） | 增量 |
|---|---|---|
| `#79`（含我方候选修复评论 `7265933108`） | `open` `updated=01:12:14Z` `c=1`（唯一评论 = `xiaquwan1001`） | **= d**（维护者 0 回，现龄 ≈1 h30 m） |
| `#69` | `open` `updated=11-28T01:55:36Z` `c=0` | = d |
| `#74` / `#75` | `open` `updated=11-29T02:36:46Z` / `:50Z` `c=0` | = d |
| 新 issue / 新 PR | `state=all&sort=created&desc` 前 8 = `72..79`；**编号最大仍是 `#79`**（`#78/#77/#76` 均 11-29 旧件） | **= d（无新）** |
| 新 release | `releases` 仅 `packages @ 2026-09-11T13:09:20Z`；`tags` 仅 `packages` | **= d（无 release 57）** |
| 仓内提交 | `commits?since=2026-11-30T01:40:00Z` ⇒ **`[]`**（d 轮见到的 `Package release 56 @00:53:07Z` 仍是末提） | 0 新 |

### 1.3 必查点 3 — phosh `!2013` + gmobile `!131`

| 对象 | 读数 | 增量 |
|---|---|---|
| `!2013` 主体 | `opened`、`sha bc6975ae`、`updated 00:38:37Z`、`notes=0`、`reviewers=0`、`mergeable` | **= d** |
| `!2013` notes | 仍 **2 条 system**（`00:38:42Z mentioned in commit` / `00:38:44Z added 1 commit`） | **0 人类评审意见** |
| `!2013` pipeline | 最新 `1155582` **`manual`**（`00:45:02Z`, sha `bc6975ae`）；更早 `1155581`/`1155580` `canceled`（旧 sha `2eb4ffc9`） | **= d**（`manual` 为 phosh 常态；未 play，属写操作） |
| gmobile `!131` | `opened` `sha 4865aa8d` `notes=2`；`updated 01:29:59Z` = **title 改写（父代理所为，沿 d 轮口径不报异常）**；唯一人类问句仍是 guidog 11-28「AI 生成？」→ **我方 11-28T09:40Z 已答** | **= d**（等对方） |

### 1.4 必查点 4 — 常设对象

| 对象 | 读数 | 增量 |
|---|---|---|
| USTC `INBOX SINCE 30-Nov-2026` | `[10519, 10520, 10521]`（`10519` linuxtv patchwork 通知 00:36:02Z；`10520` sashiko 01:35:30Z；`10521` Jie Gan 01:39:14Z） | **0 新** |
| USTC `"Junk E-mail"` | `SINCE 30-Nov` ⇒ **`[]`** | 0 新 |
| USTC `"Sent Items"` | `SINCE 30-Nov` ⇒ `[410, 411, 412, 413]`（= v17 四封） | **0 发信** |
| Outlook（`--check`） | **6/6 PASS**（himalaya 在位 / XOAUTH2 `len=1420` / 三箱 SELECT） | 正常 |
| Outlook 三箱 | inbox 最新 **`4905 GNOME Discourse [Summary] @ 2026-11-30 09:58 CST = 01:58:16Z`**（落在本窗口内）；junk 最新 `11-30 05:45 CST`（=`11-29T21:45Z` 营销件，= d）；sent 最新 `11-28 12:03`（= d） | **+1（digest，无待办）** |
| lore 七线程（v17 之外） | battmgr-v3 **25**（末 `11-29T09:19:17Z` 我方）· dpugamma-v2 **2**（`11-29T00:39Z` 我方）· elden-v10 **4**（`11-26T05:30Z` sashiko）· dsi-phy-v3 **2**（`11-27T20:26Z` Dmitry R-b）· dwc3-v16 **5**（`11-25T14:36Z` sashiko）· pstore-v1 **4**（`11-25T09:07Z` 我方）· adsp-v3 **8**（`11-25T02:23Z` 我方） | **全部 = d** |
| lore TNOC 线程（第 8 条，d 轮新信引出） | 仍 **6 封**；末封 = Jie Gan `01:39:14Z`；**其后再无人跟** | **= d** |
| GNOME 六件 | `phoc#125` notes 13 `11-28T09:42:12Z` · `phoc!829` notes 2 `11-28T09:42:08Z` · `phosh!2005` notes 3 `11-27T08:24:39Z` · `stevia#127` notes 0 `11-29T05:54:37Z` · `stevia!344` notes 2 `11-29T09:02:31Z` · `gmobile!131` 见 §1.3 | **逐条 updated_at 全未变** |
| GNOME 群聚合 | `updated_after=2026-11-30T01:49:00Z` ⇒ **issues 0 / MRs 0** | 窗口内零活动 |
| salsa `qcom-linux` `#61` | `opened` `updated 11-29T13:01:48Z` `notes=0` ⇒ 静默 **≈13.6 h**（至 02:35Z） | **= d**（等 `tiol`，裁决项悬置） |
| salsa `Mobian-team` 群 | `updated_after=11-30T00:00Z` ⇒ issues **0** / MRs **0** | = d |
| fd.o `wayland-protocols` `#343` | `opened` `updated 11-29T12:16:48Z` `notes=0` | = d（notes 正文仍 401，见 §3-F） |
| hexagonrpc `#31` | `open` `updated 11-29T00:26:47Z` `sha a23886a1` `rc=2` `comments=0` | = d |
| gitlab.com `mobian1` | `updated_after=11-29T00:00Z` ⇒ issues **0** | = d |
| wayland-devel `navigation-intent` 线程 | 页面 `200 / 19217 B` ⇒ **`0 comments / 1 participants`** | = d（仍只有我方那封） |
| patchwork kernel.org（soc/qcom 面） | `200 / **7043 B**`，`grep -c anubis` = **7** ⇒ 仍是挑战页 | **仍不可用**（≠ 0 读数） |
| patchwork linuxtv（media 面） | `175036 under-review 11-28T02:36:28` · `175033 superseded 11-28T00:37:37` · `174913/174907/174910 changes-requested 11-27T15:20` | = d |

### 1.5 `--replies-only` 口径（沿袭）

d 轮已认定 `read-mail-ustc.py --replies-only` **事实性失效**（`OUR_IDS` 硬编码 2026-10 三个 MID，`read-mail-ustc.py:13-15`）。本轮「有无回复」的判据仍是：
`INBOX SINCE 30-Nov-2026` 精确计数 + 逐封 `In-Reply-To` / lore `t.mbox.gz` + 各站 API。本轮未再单跑该开关（结论不会变，省时）。

### 1.6 必查点 5（新增）— feedbackd 上游：第三方 haptics 驱动与 `FEEDBACKD_TYPE`

**(a) 真上游在哪（现查）**

| 站点 | 现查 | 判定 |
|---|---|---|
| `gitlab.gnome.org/World/Phosh/feedbackd` | 项目搜索只返回 `maxrdz/libfeedback-rs`、`guidog/libfeedback-rs`、`Infrastructure/Mirrors/lorry-mirrors/source_puri_sm/Librem5/feedbackd`（`last_activity 2025-04-20`）；`World/Phosh` 项目清单 20 个里**无 feedbackd** | **不是上游**（GNOME 侧只有 lorry 镜像） |
| `source.puri.sm/Librem5/feedbackd` | `id=1215`、`default=main`、`last_activity **2025-05-20T14:08Z**`、`moved_to_id=null` | **旧址**（已停更） |
| **`gitlab.freedesktop.org/feedbackd/feedbackd`** | `id=24802`、`default=main`、`last_activity **2026-11-26T12:43:59Z**`、tags 至 **`v0.8.11`（2026-11-06）** | **✅ 真上游**（旁证：`guidog/libfeedback-rs` 描述写 "Move to https://gitlab.freedesktop.org/feedbackd/libfeedback"） |

**(b) 有无「第三方 haptics 驱动需自加 udev 规则 / `FEEDBACKD_TYPE`」的既有 issue？**

issue 检索（`state=all`，title+description）：`FEEDBACKD_TYPE` **0 hits** · `udev rule` **0** · `rules.d` **0** · `third party` **0** · `aw869` **0** · `udev` **1**（`#87`）。
⇒ **无专门 issue**。最接近的三条：

| issue | 状态 | 与本问题的关系 |
|---|---|---|
| [`#94`](https://gitlab.freedesktop.org/feedbackd/feedbackd/-/issues/94) `vibra: support more backend interfaces?` | **closed** 2025-08-28（by `agx`，notes=1 但正文 401） | 问的是「除 input force-feedback 外是否支持 gpio motor / `timed_output/vibrator` sysfs / 非 Linux」；**不是** udev 规则问题 |
| [`#87`](https://gitlab.freedesktop.org/feedbackd/feedbackd/-/issues/87) `vibra: Consider using gain to adjust for device differences` | **open**（2025-03-09） | 只提「gain 可经 udev 设」，即 udev 作为**参数注入**面，非设备识别 |
| [`#78`](https://gitlab.freedesktop.org/feedbackd/feedbackd/-/issues/78) `Tracking Feedbackd Integration` | open | 集成跟踪，无 udev 内容 |

**(c) 但机制在上游**早已落地** —— 这直接决定我们该做什么**：

- 识别**完全**靠 udev 属性：`src/fbd-dev-leds.c:142` / `src/fbd-dev-vibra.c` 比对 `FEEDBACKD_UDEV_ATTR`（= `FEEDBACKD_TYPE`）于 `vibra` / `led` / `alert-slider`。
- 官方规则 [`data/72-feedbackd.rules`](https://gitlab.freedesktop.org/feedbackd/feedbackd/-/blob/main/data/72-feedbackd.rules)：haptics 段共 18 条 `SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="<drv>", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"`，**明确含非 mainline 驱动**（`aw86224-haptics`/`aw86927-haptics`/`aw8695-haptics`/`cs40l20`/`isa1200-haptic`/`pmi8998_haptics` …）。
- 第三方设备**自带规则**是官方认可的用法：[`examples/90-framework-laptop-feedbackd.rules`](https://gitlab.freedesktop.org/feedbackd/feedbackd/-/blob/main/examples/90-framework-laptop-feedbackd.rules)（文件头给了 `cp → udevadm trigger → killall feedbackd` 三步）。
- **`aw86927-haptics`（本机 Y700 马达驱动）早在 2025-08-22 进上游**：commit `7a6b113a` / MR **`!189`** `udev: Add rule for AW86927`（merged 2025-08-24），随 **v0.8.5（2025-09-30）** 发布；规则文件 `90-` → `72-` 改名在 `01c2aad1` / MR `!192`（**v0.8.6**，2025-10-05）。

**(d) 对我们（D18 §1.1）的改判**：设备上是 **`/usr/lib/udev/rules.d/90-feedbackd.rules`**，且其 haptics 段只到 `drv2624:haptics` / `spmi_haptics` 一类、**无 `aw86927-haptics`**。
比对 tag 快照：`v0.8.4` 的 `90-feedbackd.rules` haptics 集合 = `{aw8695, drv260x, drv2624, gpio-vibrator, max77693, pm8xxx_vib_ffmemless, pwm-vibrator, regulator-haptic, spmi_haptics, twl4030}`（**无 aw86927**）；`v0.8.5` 才加 `aw86927-haptics`。
⇒ **本机 feedbackd ≤ v0.8.4（2025-08-07）**；**不需要上游新 issue / 新 MR**，需要的是 **distro 侧把 feedbackd 升到 ≥ v0.8.5**（升到 ≥ v0.8.6 则连文件名都对上）。
若短期不便升级，兜底 = 自定义 `/etc/udev/rules.d/90-elden-vibra.rules`（形状照 `examples/`），但**这是写操作 / 部署项，非本 lane 权限**。

---

## §2 原始命令 + 读数（可复现）

### 2.1 时钟核对
```bash
curl -sI https://lore.kernel.org/all/ | grep -i '^date:'; date -u +%FT%TZ
# ⇒ date: Mon, 30 Nov 2026 02:30:23 GMT  /  2026-11-30T02:30:24Z（差 1 s）
```

### 2.2 USTC 三箱（不加 `--seen`）
```bash
python3 ~/.local/bin/read-mail-ustc.py --days 2      # 清单：INBOX 36 / Junk 6 / Sent 15
python3 - <<'EOF'
import imaplib, importlib.util
spec = importlib.util.spec_from_file_location("rm", "/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
M = imaplib.IMAP4_SSL(rm.HOST, rm.PORT); M.login(rm.USER, rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True); print(box, M.search(None,'(SINCE "30-Nov-2026")')[1][0].split())
EOF
```
读数：`INBOX ['10519','10520','10521']` / `Junk []` / `Sent ['410'..'413']` ⇒ **0 新**。

### 2.3 Outlook
```bash
sh scripts/read-mail-outlook.sh --check                # 6/6 PASS
sh scripts/read-mail-outlook.sh --days 2 --mailbox all # inbox 首条 4905|2026-11-30 09:58 GNOME Discourse [Summary]
himalaya message read 4905                             # Date: Mon, 30 Nov 2026 01:58:16 +0000（digest）
```

### 2.4 lore 八线程（`/tmp/lore_threads_c.py`；`t.mbox.gz` + `(?m)^From \S+` 计数）
读数：`dwc3-v17 83658 B / 5 / 末 01:35:30Z sashiko`；`battmgr 25 / dpugamma 2 / elden 4 / dsi-phy 2 / dwc3-v16 5 / pstore 4 / adsp 8`（末封时间同 d 轮）；`/tmp/lore_tnoc_d.py` ⇒ TNOC 6 封、末封 Jie Gan 01:39:14Z。

### 2.5 v17 归档逐 MID 复核（`/tmp/lore_check_d.py`）
```
linux-usb        sashiko-outbox-240210:OK   -1..-4:OK
linux-devicetree sashiko-outbox-240210:404  -1..-4:OK
linux-arm-msm    sashiko-outbox-240210:404  -1..-4:OK
```

### 2.6 GitHub / GitLab / salsa / fd.o
```bash
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) \(.updated_at) c=\(.comments)"'
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"\(.number) \(.created_at)"'
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T01:40:00Z' --jq '.[]|.commit.message'
gh api 'repos/denialwm/droidloom/releases?per_page=5' --jq '.[]|"\(.tag_name) \(.published_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8]) rc=\(.review_comments)"'
for p in 16747/merge_requests/2013 16763/issues/125 16763/merge_requests/829 16747/merge_requests/2005 \
         19269/issues/127 19269/merge_requests/344 22559/merge_requests/131; do
  glab api --hostname gitlab.gnome.org "projects/$p" | jq -r '[.references.full,.state,.updated_at,(.user_notes_count|tostring)]|@tsv'; done
glab api --hostname gitlab.gnome.org 'projects/16747/merge_requests/2013/pipelines?per_page=3'
glab api --hostname gitlab.gnome.org 'groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T01:49:00Z'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
glab api --hostname gitlab.com 'groups/mobian1/issues?state=all&updated_after=2026-11-29T00:00:00Z'
curl -sS -A 'Mozilla/5.0' 'https://lists.freedesktop.org/hyperkitty/list/wayland-devel@…/thread/RQIUIRIB…/' | grep -oE '[0-9]+ (comments|participants)'
```

### 2.7 patchwork 两面
```bash
curl -sS -A 'Mozilla/5.0' -o /tmp/pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'; grep -c anubis /tmp/pwk.out
# ⇒ 200 7043 / 7
```

### 2.8 feedbackd 上游取证
```bash
glab api --hostname gitlab.gnome.org 'projects?search=feedbackd&per_page=50'   # 仅 libfeedback-rs ×2 + lorry 镜像
curl -sS --noproxy '*' 'https://source.puri.sm/api/v4/projects/Librem5%2Ffeedbackd'      # last_activity 2025-05-20
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd'  # id=24802, last_activity 2026-11-26
for q in FEEDBACKD_TYPE udev "udev rule" rules.d "third party" aw869 haptic vibra; do
  curl -sS --noproxy '*' "https://gitlab.freedesktop.org/api/v4/projects/24802/issues?search=$q&state=all&per_page=50"; done
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/repository/files/data%2F72-feedbackd.rules/raw?ref=main'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/repository/files/data%2F90-feedbackd.rules/raw?ref=v0.8.4'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/repository/commits?path=data/72-feedbackd.rules&per_page=15'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/merge_requests?search=aw86927&state=all'
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/24802/repository/tags?per_page=10'
```
（注：fd.o 的 issue **notes / code-search** 一律 `401`，与 §3-F 同源。）

---

## §3 欠动作 / 需裁决

| # | 事项 | 类型 | 建议动作 | 依据 |
|---|---|---|---|---|
| **A** | dwc3 v17：人类维护者 0 回（69 min） | 观察项 | **不催**；继续等 Thinh/Greg。sashiko「no issues」**不可**当审核背书、也不宜在 vN 覆盖信引用 | §1.1 |
| **B** | droidloom `#79`：维护者 ≈1 h30 m 未回 | 观察项 | **不催**（上游窗口内零提交，但未答）；如需加速，等 24 h 再 ping | §1.2 |
| **C** | **feedbackd：D18「需上游一条 udev 规则」应改判为「需 distro 升级 ≥ v0.8.5」** | **结论修正（需父代理转 D18/部署 lane）** | 两条路：① 升级 feedbackd（≥ v0.8.5 得 `aw86927-haptics` 规则；≥ v0.8.6 文件名变 `72-`）；② 兜底加 `/etc/udev/rules.d/90-elden-vibra.rules`（形状抄上游 `examples/`）+ `udevadm trigger` + 重启 feedbackd。**两者都是写操作，本 lane 不做**；也**不需要**去上游开 issue/MR | §1.6 |
| **D** | 本轮**无任何「必须回复」的人来信** | 结论 | 不需要草稿；后续若出现评审，仍按三件必备（AI 披露 / 每条论断附可复现证据 / 逐条回应），**投递须用户按批放行** | §1 |
| **E** | patchwork kernel.org 仍 Anubis（7043 B / 7 处） | 阻塞（工具面，沿袭 d） | dwc3/TNOC/elden/battmgr/pstore/fastrpc 的 `state/delegate/checks` 全盲；修法（复用 `lore-query.py solve()` 做 PoW 客户端）属写操作，请裁 | §2.7 |
| **F** | salsa / fd.o / feedbackd 的 **notes 正文 401** | 阻塞（需用户） | `#61`/`#343` 的「无回」靠 `user_notes_count=0` 支撑，不影响判定；要正文需用户自建 PAT 并 `glab auth login`（**我不代建、不代填**）。feedbackd `#94` 的 1 条 note 因此读不到（结论不依赖它） | §1.6, §2.8 |
| **G** | 本文件落盘会触发两道门禁：`reports/README.md` 索引未含本文件（§31）、`reports/` 无角度层指针（§33） | 需父代理处理（我**未**改共享 README / `TASKS/`） | `python3 scripts/reports-index.py`；在 `TASKS/dim/D10.md` 追加：<br>`- comm-track-20261130-e.md — D10 通信跟踪 e 轮（只读）：USTC 0 新 / v17 静默 69min / feedbackd 真上游在 fd.o 且 aw86927 规则自 v0.8.5 已有。` | `scripts/doctor/31-reports-index.sh`、`33-reports-orphan.sh` |
| **H** | salsa `#61` 静默 ≈13.6 h | 观察项（沿袭） | 处置（自答 / 转 MR / 搁置）仍需用户裁决 | §1.4 |
| **I** | wayland-devel 旧 MID 仍在 moderator 队列 | 观察项 | **不催、不重发** | §1.4 |

---

## §4 残余风险

1. **窗口仅 ≈47 min**。所有「0」都是分钟级结论，**不可外推全天**。
2. ** `read-mail-ustc.py --replies-only` 仍失效**（`OUR_IDS` 硬编码 2026-10）；本轮判据 = 精确 `SINCE` 计数 + lore/API 交叉。
3. **patchwork 覆盖不对称**：linuxtv（media）通、kernel.org（soc/qcom）挡 ⇒ 若某 soc 系列被标 `changes-requested`，本轮看不到。
4. **`#94` 的关闭理由读不到**（notes 401）⇒ 「上游是否愿接受非 input-FF 后端」我只能报「已 closed by agx + 现存代码仍只走 input FF（`fbd-dev-vibra.c:6` 引 `input/ff.html`）」，**不能**报其政策原文。
5. **本机 feedbackd 版本未直接读**（adb 目标是 **Android/Waydroid 侧**，`uname 5.10.43` + `shell` uid，无 `/usr/lib/udev`；pmOS 宿主需 ssh）。「≤ v0.8.4」是**由规则文件内容反推**（`90-` 文件名 + 无 `aw86927` ⇒ 早于 v0.8.5 的 2025-08-22 commit），建议 D18/部署 lane 用 `dpkg -l feedbackd` 直接确认。
6. **TNOC 撤稿的 patchwork 侧残留**仍不可读（kernel.org 面 Anubis）⇒ 无法确认我方 `[PATCH 0/2] …TNOC periphid` 是否已被标 `superseded/withdrawn`。
7. **`gmobile !131` title 改写归属**按 d 轮认领为父代理所为，本轮不报异常；guidog 的问句仍在等对方。
8. **门禁副作用**：本文件落盘后 `check-doctor.sh` §31/§33 会在父代理补索引/指针前判红——**预期内**，非仓库损坏。
9. **工作树副作用（非本会话）**：开工时 `git status --porcelain` **为空**；读数末点（02:37:57Z）出现两个未跟踪项 `reports/haptic-sound-fix-20261130.md` 与 `scripts/deploy-haptic-sound.sh` ⇒ **另有 lane 正在处理 haptics/声音部署面**（与 §3-C 同一主题，可能与我方建议③撞车/互补）。本会话**只**新增 `reports/comm-track-20261130-e.md`，其余均未 touch。

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-e.md`（本文件，唯一写入面）
