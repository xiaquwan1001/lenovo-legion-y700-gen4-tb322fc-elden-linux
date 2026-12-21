# 用户态上游/forge 维护者回复与状态现查（2026-12-20 04:2x UTC）

> 性质：**只读巡检，零外发**（未评论/未 push/未开 issue/未改上游/未碰设备/未改 SSOT 文档）。
> 现查时间：**2026-12-20T04:22:57Z**（网络读数落 `out/maintainer-mail-20261220/userland/raw-fetch.json`）。
> 口径：基线 = 上次外发面快照 `reports/mail-monitor-prep-20261218.md`（12-18T04:58Z）与任务窗 `since 2026-12-17T00:00Z`。
> 凭据只从 `~/.config/pi-auto/tokens.env` 现读、未打印/未落盘；gitlab.gnome.org 本次默认代理 HTTP 200（不需要 `--noproxy`）。
> 标记：**【直接】**= API/本地文件原文读数；**【解读】**= 基于证据的判断；**【推断】**= 未证实。

## §0 结论数字

| 项 | 读数 |
|---|---|
| 现查对象 | **45**（GNOME 20 + fd.o 1 + gitlab.com 14 + Salsa 3 + GitHub 跟踪 3 + droidloom 1 仓 + denial 三仓 7 issue + linux-perpetua/phonewave 2 仓） |
| **新维护者/评审者文字回复**（12-18T04:58Z 之后） | **6 条 / 7 notes / 5 对象**：`pms#26`（guidog）、`ATL!373`（julianwi ×2）、`ATL!374/!375/!377`（Mis012 各 1）、`hexagonrpc#31`（beebono） |
| **新维护者非文字动作**（同窗） | **5 条**：`phosh!2005` **guidog 批准**（12-19T17:47:23Z）＋ `gtk!10010` guidog v0.4 更新（12-18T10:22Z）＋ `phosh#65` guidog ×2（12-18）＋ `phosh!1563` guidog 改描述（12-18，system） |
| 社区新回复（非维护者） | **1 条**：`wayland-protocols#343` Quackdoc（12-18T21:00Z） |
| 若从 12-17T00:00Z 起算 | 追加 guidog 12-17 的 6 notes：`phosh!1563` 1（方向性负评）、`phosh!2005` 4（评审）、`pms#26` 1（副标题） |
| **新 merged** | **0** |
| **新 closed** | **1**：`ATL!377`（12-19T03:05:59Z，**我方自关**；非维护者关，非合入） |
| **新 opened** | **1**：`phosh-mobile-settings!418`（12-20T03:00:57Z，我方 Draft，CI `1168934` success） |
| 新上游 release | `droidloom v0.1.0-67`（2026-12-17T09:51:14Z；H10 的 base>49 已满足） |
| **最紧急待办** | **① `phosh!2005` 已被 guidog 批准但 `detailed_merge_status=need_rebase`**（main 12-19T18:32Z 前进 5 提交到 `54706408`；`merge_status=can_be_merged`、无冲突、0 未 resolve、只动 `src/monitor/monitor.c`）⇒ **rebase 到 `54706408` 并 force-push 即可解锁合入**（外发动作，需按流程批准）。② `pms#26`→`pms!418`：guidog 12-19 说「开了 MR 再看」、MR 已开但 0 通知/0 评论。③ `hexagonrpc#31` beebono 两修已在 12-20T02:56Z 回复+推送并上机验证（`reports/hexagonrpc-pr31-hardware-verify-20261220.md`），现等对方复查 |
| **P0 旧欠账（无新回复）** | `phoc!829` 6 条 inline 仍 unresolved（12-15 起未动）；`stevia!350` 16 条 unresolved（12-16 起）；`phoc#437` 0 回复；`#343` agx 对 12-04 两问仍无表态；Salsa `qcom-linux#61` 12-07 ping 后 13 天无回 |

## §1 逐对象表

> 「最后我方动作」= 我方最后一条非 system note / 提交的 UTC 时间；「维护者最新回复」= 最新非我方人工 note（新回复加粗）。

### 1.1 GNOME GitLab（gitlab.gnome.org）

| 对象 | 最后我方动作 | 维护者/评审者最新回复（谁/日期/要点/URL） | 状态判定 | 建议下一步 |
|---|---|---|---|---|
| **phosh!2005**（monitor power-save） | 回帖 2969966/2969967 @ 12-18T03:12Z；push `521037e` 12-18T03:29Z | **guidog 12-19T17:47:23Z 批准**（`approvals.approved=true, approved_by=guidog`，system note 2971623）；文字最后一条仍是 guidog 2969350 @ 12-17T15:18Z（"focus on the open MRs"）。URL: <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005> | **opened，已 approved，但 `need_rebase`**；`can_be_merged`、`has_conflicts=false`、0 unresolved；head pipeline `1167857` `manual`；main 自 base `cb545cc` 前进 5 提交（`bb9f3b93`/`603b31a0`/`196558c0`/`4421fec1`/`54706408`，末条 12-19T18:32:29Z） | **最高优先**：rebase 到 `54706408` 并 force-push（不改内容；compare 显示只动 `monitor.c`、2 提交）→ guidog 可直接合。属外发动作，需父/用户放行 |
| **pms#26**（applications 面板） | 回帖 2969970 @ 12-18T03:16Z | **guidog 2971618 @ 12-19T17:36:59Z**：「There still desktop file names in the dialog titles but we can look into that once you opened an MR.」<https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26#note_2971618> | opened；**新回复已由 12-20 开的 Draft !418 事实回应**（H54 的「等一句开 MR」条件已满足） | 可选：在 #26 留**一句**指向 !418 的链接（不刷屏）；等 guidog 评审 !418 |
| **pms!418**（新 Draft） | 创建 12-20T03:00:57Z，sha `67b43419`，`applications-panel-26`→main | 无（0 notes） <https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418> | opened/Draft，`has_conflicts=false`，pipeline **`1168934` success**，0 approval，`detailed_merge_status=unchecked` | 等评审；不改动 |
| **phosh!1563**（GTK4 移植，**作者 arun-mani-j 非我方**） | 我方评论 2969255 @ 12-17T14:40Z | guidog 2969324 @ 12-17T15:08Z（方向性负评，已按「停线/关账」处置）；12-18T15:48Z 的 updated 只是 **guidog 改描述**（sys 2970535）+ #65 引用（2970538），**无新回复** | opened/Draft，37 条 resolvable 未 resolve（含旧 2025 线程） | 维持关账：不追评、不投入（`reports/phosh-1563-guidog-audit-20261218.md`） |
| **phosh!2018** + #1165（rotation-suggest） | 回帖 2960275 @ 12-08T01:04Z（#1165）；!2018 0 人工 note | 无新（guidog 末条 2959715 @ 12-07T15:11Z） | opened，静默 12 天；!2018 sha `aed8d787`，pipeline `manual` | 不 ping（guidog 12-17 已警告勿刷屏）；可做描述压缩（内容修，非外发） |
| **phoc!829**（edge-swipe gesture） | 回帖 2967057 @ 12-15T14:48Z（承诺按评审改） | 无新；guidog 2966911–2966917 @ 12-15T13:12Z（6 条 inline + 总评「can't move until there's a generic protocol unless you want to work on the gesture itself (without any consumers) yet」） | opened/Draft，sha 仍 `c2d2bf38`（11-28 后未 push），**6 条 inline 仍 unresolved** | **P0 欠账**：按 2967057 落代码（通用全边缘、阈值属性化、只识别+发信号、类文档/命名、描述改 gesture-only≤900 字符）；不 ping |
| **phoc#437**（导航协议/原型 issue） | 创建 12-15 | **无回复**（0 notes）；<https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/437> | opened，0 回复 | 不重复 ping（等 #343 协议层） |
| **phoc!838** + #438（per-output layout-transaction） | #438 回帖 2968796 @ 12-17T02:40Z；!838 sha `9311df36` push 12-17T05:02Z | 无新（guidog 2968452 @ 12-16T18:07Z 已在 12-17 回）；!838 0 人工 note | !838 opened/Draft、pipeline 绿、0 note；#438 静默 3 天 | 保持等评审；不改描述 |
| **stevia!350**（split 键盘） | 回帖 2968136 @ 12-16T11:41Z | 无新；guidog 2968109 @ 12-16T11:26Z（三变体 + 「wide 自动 / split 选项」偏好）；更早 2967240「pin down the full design first」 | opened/Draft，sha `d9e43aa6`，**16 条 resolvable 仍 unresolved**，描述仍是旧派生类形态 | P0（描述重写为已对齐方向）→ P1 回帖只答「三变体 + 自动/显式」一个决定（等 design 对齐后再动代码） |
| **stevia!344** / **stevia#127** | — | 无新；!344 closed 11-30（转 #127）；#127 closed 12-02（guidog 2953881「feel free to send a cleanup MR separately」；我方 2955056 12-03 承诺 1-commit cleanup MR 至今未发） | !344/#127 均 closed | P2：等 !350 收口后再发 1-commit cleanup MR，或并入下批 |
| **stevia#72** | — | 无新（最后活动 2025-11-20） | opened | 无动作 |
| **phosh#1329** | 我方 2955276 @ 12-03T05:01Z | 无新（guidog 末条 2953848 @ 12-02） | opened；按 T95 更正已裁不发 | 零动作 |
| **phosh#65**（GTK4 路线） | — | **guidog 2970537 @ 12-18T15:49Z**（resolved，「@arun-mani-j picked that up in !1563 so marking this as resolved」）+ **2970539 @ 12-18T15:52Z**（`https://ruhr.social/@agx/116523891030786027` 演示） | opened；非直接点名我方 | 只作背景；不投入 !1563/追加工作 |
| **gtk!10010**（guidog 自己的 GdkCustomSurface Draft） | 我方评论 2968855 @ 12-17T07:45Z | **guidog 2970180 @ 12-18T10:22:10Z**（"v0.4 - Introduce a role object passed in by the application and make `plain` final..."）；**不是对我方评论的回复**；22 notes / 11 unresolved | opened/Draft，sha `4718cff0` | 若要帮 GTK4，落点=#65 或对 !10010 做实测反馈；不另起炉灶（P2） |
| **gmobile!131** | — | 无新（guidog 2952014「thanks!」；merged 11-30） | **merged** | 零动作 |
| **pms#143** | — | 无新（closed 11-30，guidog 指向 #26） | closed | 零动作 |

### 1.2 fd.o GitLab

| 对象 | 最后我方动作 | 维护者/评审者最新回复 | 状态判定 | 建议下一步 |
|---|---|---|---|---|
| **wayland/wayland-protocols#343**（导航 intent） | 回 Fred Funk 3842658 @ 12-09T06:02Z；最后一条我方 3843583 @ 12-09T13:18Z（答 agx） | **Quackdoc 3867715 @ 12-18T21:00:47Z**（社区，非维护者：「I don't think this should necessarily be tied to touch... I do think this is necessary... working on two relevant ecosystems」）；**agx 最后仍为 3842962 @ 12-09T09:08Z**，我方 12-04 两问（前缀 / per-surface vs per-toplevel）仍无 agx 表态 | opened；20 notes；Draft MR 备料已就绪但 **C5 待用户批准**（`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`） | 不外发；等用户批 Draft MR + #343 描述；Quackdoc 支持可作 later 参考，不需要回帖 |

### 1.3 gitlab.com（Mobian / ATL）

| 对象 | 最后我方动作 | 维护者/评审者最新回复 | 状态判定 | 建议下一步 |
|---|---|---|---|---|
| **droid-juicer!46**（elden 配置） | 评论 12-03T13:57Z（vpu35 固件说明） | **无维护者回复**（1 note = 我方；12-03 后无活动） | opened，`mergeable`，sha `b8795b9c`，本仓已核 20 件配置逐字节一致（H4） | 转外部等待；不 ping |
| **ATL!373** | 回复 4526598676 @ 12-19T03:05:42Z（「Applied your simplification; PASS/decode-ok (3030 colors)」）+ push | **julianwi 4522377895/4522386684 @ 12-18T15:40/15:41Z**（suggestion：直接设 limit；「Looks technically correct」）；Mis012 4521411055 @ 12-18T13:55Z（「@julianwi opinions?」） | opened，`mergeable`，sha `c123b762`，3 条 resolvable 未 resolve（我方已回） | 等 julianwi 复核/resolve；不新动作 |
| **ATL!374** | 回复 4526598856 @ 12-19T03:05:49Z（「Reworded the commit message; force-pushed」） | **Mis012 4521406221 @ 12-18T13:55:17Z**：「overly verbose commit message just for adding two stubs」 | opened，`mergeable`，sha `df703178`，0 unresolved | 等复查；**残余风险**：Mis012 同日对 !375 明确「commit messages must be fully human-written」（见 §3） |
| **ATL!375** | 回复 4526599062 @ 12-19T03:05:54Z（reworded/force-pushed） | **Mis012 4521436271 @ 12-18T13:58:48Z**：「again, overly verbose commit message, also commit messages must be fully human-written」 | opened，`mergeable`，sha `e3c7efba`，2 unresolved | 等复查；**必须人工重写 commit message**（若仍由 LLM 代笔，需人工逐字确认后再推） |
| **ATL!376** | 更新 12-19T03:05:15Z（无新 note） | 无（0 notes，从未有评论） | opened，`mergeable`，sha `184d2a7a` | 等待；不 ping |
| **ATL!377**（ClipboardManager read path） | 回复 4526599132 @ 12-19T03:05:57Z（认领「无 app 需要、不宜暴露 read path」）并**自关** 12-19T03:05:59Z | **Mis012 4521471512 @ 12-18T14:02:56Z**：「this is a dangerous thing to allow an app to do ... what app needs this?」 | **closed**（`closed_by=xiaquwan1001`，`merged_at=null`；state event 复核确认） | 已结；不再提 |
| **ATL!368** | 回复 4421398970 @ 12-08T01:05Z | 无新（Mis012 4418760836 @ 12-07T18:43Z 已在 12-08 回）；12-19T03:05:26Z 的 updated 无新 note（元数据/流水线更新，原因未证） | opened，sha `a8abcf5d`，2 notes | 等 |
| **ATL!369** | — | 无（0 notes）；12-19T03:05:38Z updated 无新 note（原因未证） | opened，sha `e1de0b74`，mergeable | 等待；不 ping |
| **ATL!370** | — | **julianwi 4434007907 @ 12-09T07:31:38Z**：问 32-bit 构建（`jlong`→`GtkWindow*` 仅 64 位 ABI 兼容），unresolved；Fox2Code 12-08 正评 | opened，`need_rebase`，`has_conflicts=true`，sha `4e13c1cf`，1 unresolved | 需回 32-bit 问题 + rebase（低优先，但 12-09 已欠） |
| **ATL!371 / !372** | — | 无新（0 notes） | **merged** 12-12T14:53Z / 15:17Z（窗内无新合入） | 零动作 |
| **ATL!378 / !379** | — | HTTP 404（不存在） | — | — |

### 1.4 Salsa（Mobian）

| 对象 | 最后我方动作 | 维护者/评审者最新回复 | 状态判定 | 建议下一步 |
|---|---|---|---|---|
| **Mobian-team/devices/kernels/qcom-linux#61** | 追问 843512 @ 12-07T12:52Z（3 问，任一即可 unblock） | **无维护者回复**（3 notes 全为 xuqianhui；12-07 后无活动） | opened，静默 13 天 | 记「已 ping 未回」；按节奏可再等/换 ping（外发需批准） |
| **qcom-linux#62** | 回复 841321 @ 12-03T13:05Z | a-wai 841320 @ 12-03T12:57Z（已由我方回） | opened，无新 | 无动作 |
| **packaging-tools#3** | — | 无（0 notes） | opened | 无动作 |

### 1.5 GitHub（GNOME 边缘 / linux-msm / Denial）

| 对象 | 最后我方动作 | 维护者/评审者最新回复 | 状态判定 | 建议下一步 |
|---|---|---|---|---|
| **wmww/gtk4-layer-shell#134** | 创建 12-17T14:47:44Z | **无回复**（0 comments）<https://github.com/wmww/gtk4-layer-shell/issues/134> | open，静默 3 天 | 等待；不追加（GTK4 路线已由 guidog 负评转冷） |
| **linux-msm/audioreach-topology#99** | PR 创建 12-11T03:57Z | **无回复**（0 comments / 0 reviews；仅我方 11-29 review）<https://github.com/linux-msm/audioreach-topology/pull/99> | open，静默 9 天 | 等维护者评审；不新开 PR、不改分支 |
| **linux-msm/hexagonrpc#31** | **回复 7879353442 @ 12-20T02:56:49Z**（两修已确认+回归测试）并 force-push（12-20T02:56:39Z）；PR 描述/回帖已改；上机验证见 `reports/hexagonrpc-pr31-hardware-verify-20261220.md` | **beebono 7876657311 @ 2026-12-19T23:27:18Z**：在 Anbernic RG DDS（SM7675/G2 Gen2）发现 2 处小 bug：① `sns_reg_version` 与 `parsed_file_list.csv` 从未被 serve（`rpcd_builder.c` count）；② overlay 新文件父目录缺失 <https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7876657311> | open，updated 12-20T03:13:01Z，2 comments；两 bug 已修并上机验证 | **等待 beebono 复查**；不新动作（若他再回再议） |
| **denialwm/droidloom**（issue #130/#121 + releases） | #130（我方，12-15T03:53Z）0 评论；#121 我方案 12-13 补充 1 条 | **无维护者回复**；mentions 只有旧 #67（12-12 closed）；**新 release `v0.1.0-67`（2026-12-17T09:51:14Z）** | #130/#121 均 open；H10 的「base > 0.1.0-49」条件已满足（67） | 等维护者回 #130；release 67 可作 H10 后续复测候选（非本轮） |
| **denialwm/denial + denial-apps + website**（12-19 所提 **7 条** issue） | 12-19T04:40–05:02Z 一次提交 7 条 | **全部 0 评论**（`denial#460/#461/#462`、`denial-apps#16/#17/#18`、`website#5`） | 7/7 open、0 回复 | 安静等待；不补评论 |
| **denialwm/linux-perpetua / phonewave（fork 面）** | 本地 `~/src/denial/linux-perpetua` `elden-port` HEAD `232ef1ad`（12-19 13:31 +0800；25 枚）；`phonewave` 草稿本地；**均未 push、未开 PR**（上游 PR 规则：perpetua 先合再 phonewave） | 无我方对象的回复；上游两仓 12-19T17:07Z 有更新（phonewave PR #80–#87 为他人） | forks 存在：`xiaquwan1001/linux-perpetua`（分支仅 `master`/`perpetua/v7.3`/`review/hawao-v2`，**无 `elden-port`**）、`xiaquwan1001/phonewave`（仅 `main`）；我方 PR 0 | 按 `reports/phosh-mobian-return-prep-20261219.md` §：**Step2 通过前禁止 push/开 PR**（未解阻塞，非维护者问题） |

### 1.6 Qt / GTK issue 通道（草稿未发）

| 项 | 现状 | 判定 |
|---|---|---|
| **Qt Jira（QTBUG）** | `bugreports.qt.io` → 301 → `qt-project.atlassian.net`；REST v2 已下线（410）；匿名 REST v3 `GET /rest/api/3/search/jql?jql=project=QTBUG AND reporter=xuqianhui` ⇒ HTTP 200 `{"issues":[],"isLast":true}` | **无 QTBUG 在飞对象**；草稿 `patches-userland/upstream-outreach-20261219/qtbug-suggestion.md` 等用户批准（C5）；匿名查询通道可用 |
| **GNOME/gtk issue** | 仅草稿 `patches-userland/upstream-outreach-20261219/gtk-issue.md`（未发） | 无在飞对象；等 C5 |

## §2 新 merged / closed / 拒绝 清单（since 2026-12-17T00:00Z）

1. **新 merged：0**（ATL!371/!372 的 merged 是 12-12，在窗外；gmobile!131 11-30）。
2. **新 closed：1** — `android_translation_layer!377`：`closed_at=2026-12-19T03:05:59.747Z`、`closed_by=xiaquwan1001`（**我方自关**，回应 Mis012 12-18 的安全质疑；`merged_at=null`，非合入/非拒绝）。state event 原文 `[('closed','xiaquwan1001','2026-12-19T03:05:59.795Z')]`。
3. **新 opened：1** — `phosh-mobile-settings!418` Draft（12-20T03:00:57Z，pipeline `1168934` success）。
4. **新批准（非合入）：1** — `phosh!2005` guidog 12-19T17:47:23Z（`approved=true`）。
5. **被拒/被否**：窗内无新「拒绝」状态；`phosh!1563` 方向性负评发生在 12-17T15:08Z（窗内，已按关账处置，非新）。
6. **新上游 release**：`denialwm/droidloom v0.1.0-67`（12-17T09:51:14Z）。

## §3 未证实 / 通道受限项与复现命令

### 3.1 未证实 / 需注意
- **`phosh!2005` 为何 `need_rebase`**：【直接】合并状态 API 给 `merge_status=can_be_merged` + `has_conflicts=false` + `detailed_merge_status=need_rebase`，且 main 在批准后 41 min 前进 5 提交；【解读】项目要求 rebase/流水线在最新 main 上，需 rebase 后再合并；未读项目 merge 设置原文。
- **`ATL!368/!369/!376` 12-19T03:05Z 的 `updated_at` 跳变**：三对象无新 note、无新评论，与 !373–!377 我方批量回复同一秒段；【推断】元数据/流水线或我方动作引起的 updated 变化，**未证**，不计为维护者动作。
- **`ATL!374/!375` 的「commit messages must be fully human-written」合规面**：Mis012 12-18 原话已录；我方 12-19 仅回「Reworded ... force-pushed」，未在 API 中看到新文案是否满足其标准；【推断】若 commit message 仍由工具生成需人工逐字改，**待复核**（本任务只读，未打开 commit 正文）。
- **`phosh!1563` 的作者归属**：API 显示 author = `arun-mani-j`（非我方），避免误记为「我方 MR」；我方是评论者之一。
- **`ATL!370` 32-bit 问题**自 12-09 未回，是否需要我方回应 未查代码。

### 3.2 通道受限
- **Qt Jira**：v2 REST 已移除（410）；匿名 v3 `search/jql` 对 `reporter=xuqianhui` 返回空（200）。**「空」不等于「无 QTBUG」**——若账号 reporter 名不同或 Jira 需登录才返回他人视图，匿名读数可能不全；本仓本就没有已投 QTBUG（仅草稿），故不影响结论。认证读需用户授权通道。
- **Salsa/GNOME/GitHub 全部读通**；gitlab.gnome.org 本次默认代理 HTTP 200，无需 `--noproxy '*'`。

### 3.3 复现命令（只读，不打印 token）
```bash
cd /home/xuqianhui/y700-elden
set -a; . ~/.config/pi-auto/tokens.env; set +a
# 全量重抓（写 out/maintainer-mail-20261220/userland/raw-fetch.json）
timeout -k 5 280 python3 out/maintainer-mail-20261220/userland/_fetch.py

# phosh!2005 批准 + need_rebase 复核
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/2005/approvals" | jq '{approved,approved_by:[.approved_by[]|{u:.user.username,at:.approved_at}]}'
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/2005" | jq '{state,detailed_merge_status,merge_status,has_conflicts,sha}'
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/repository/branches/main" | jq '{commit:.commit.id,date:.commit.committed_date}'

# GNOME 逐对象最新 notes（例：pms#26）
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh-mobile-settings/issues/26/notes?per_page=5&sort=desc" | jq '.[]|{id,author:.author.username,created_at,body}'

# GitHub（hexagonrpc#31 / 全部我方在飞）
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '{state,updated_at,head:.head.sha}'
gh api repos/linux-msm/hexagonrpc/issues/31/comments --jq '.[]|{user:.user.login,created_at,body:(.body[0:120])}'
gh search issues 'author:xiaquwan1001 updated:>=2026-12-17' --sort updated --json url,state,updatedAt,comments,title

# Salsa qcom-linux#61
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_SALSA" \
  "https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61/notes?per_page=10&sort=desc" | jq '.[]|{id,author:.author.username,created_at}'

# fd.o #343
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_FREEDESKTOP" \
  "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343/notes?per_page=5&sort=desc" | jq '.[]|{id,author:.author.username,created_at}'

# Qt Jira 匿名 v3
curl -sSL "https://qt-project.atlassian.net/rest/api/3/search/jql?jql=project=QTBUG%20AND%20reporter=xuqianhui&maxResults=5"
```

## §4 证据文件清单

| 文件 | 内容 |
|---|---|
| `out/maintainer-mail-20261220/userland/raw-fetch.json` | 全量原始读数（GNOME 20 / fd.o 1 / gitlab.com 14 / Salsa 3 / GitHub 3 + droidloom + hexagonrpc/audioreach authored），fetch 时间 `2026-12-20T04:22:57Z` |
| `out/maintainer-mail-20261220/userland/phosh2005-approval-rebase.json` | `phosh!2005` 单对象 + approvals + main 分支 + compare main→head 原始 JSON |
| `out/maintainer-mail-20261220/userland/key-readings-20261220.txt` | 逐对象人读摘要（note id / 时间 / 要点） |
| `out/maintainer-mail-20261220/userland/_fetch.py` | 只读抓取脚本（可复现；凭据只读 `tokens.env`，不打印） |
| 关联本仓报告（未改） | `reports/mail-monitor-prep-20261218.md`（基线）、`reports/phosh-pr-polish-20261219.md`、`reports/pms-26-mr-20261220.md`、`reports/hexagonrpc-pr31-hardware-verify-20261220.md`、`reports/wayland-outreach-drafts-20261219.md`、`archive/20261219-denial-line/denial-issues-20261219.md` |
