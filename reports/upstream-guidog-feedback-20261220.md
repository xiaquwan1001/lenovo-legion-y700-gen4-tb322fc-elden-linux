# 2026-12-20 用户态上游现状与 guidog 回执（诚实快照，留给下一轮）

> 性质：当日（12-20 下午至晚）用户放行外发后的结果与维护者回执汇总；**所有外发均已有 receipt/回读记录**，
> 未回的维护者意见**均未擅自回帖**，留下一轮用户裁。本文件不写产品/机型标识。

## 1. 已发（全部 rc=0、回读 strip 相等）

| 件 | 结果 / 链接 | 记录 |
|---|---|---|
| phosh!2005 | rebase 到 main `54706408` 并 force-push：`521037e5…` → **`80d0a9aa…`**（2 commits，`range-diff` 两枚 `=`，仅 `src/monitor/monitor.c` +43/-9；第二枚 commit message 去掉了机型/SoC 测试行，留 `Tested on Debian sid, phosh/phoc 0.59rc1.`；回滚 bundle `/tmp/phosh-2005-pre-rebase.bundle`） | `armlinux-phosh/patches-userland/external-drafts-20261220/SENT-20261220.md` §1 |
| pms #26 一句链接 | 未由本会话发送：`mailbox-send --pid 674673 --id pms26-link-20261220` 交 peer（处理 !418 的会话）收尾时带上 | 同上 §2 |
| stevia!350 设计回复 | note `2971982`（10:49:59Z） | 同上 §3 |
| phosh gcc-panels issue | **#1378** <https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1378>（10:50:01Z） | 同上 §4 |
| stevia pipe 选词协议 issue | **#131** <https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/131>（10:50:04Z） | `armlinux-ime/patches-userland/zh-ime-pipe-selection-20261220/SENT.md` |
| ATL RESOURCES_SDK_INT issue | **#131** <https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/131>（10:50:08Z） | `armlinux-atl/patches-userland/atl-resources-sdk-issue-20261220/SENT.md` |
| wayland-protocols #343 极短评论 + 最小 draft patch 附件 | note **`3869271`**（11:45:35Z）；upload id `340576`；备件 = 3 文件 commit `71f7797`（基 `18c75ca1`），**不含**完整草案的 #343 描述修正；fork 被 fd.o 权限门阻塞（`xuqianhui` `projects_limit=0`/`can_create_project=false`） | `armlinux-phosh/.../SENT-20261220.md` §6、`out/wayland-343-minimal-mr-20261220/` |
| phosh #1378 补充评论 | note **`2972012`**（11:45:37Z）：20 处设置跳转里 12 处 mobile-panel，默认 `gcc-panels=false` 时 7/12 同症状（wifi×2 / bluetooth×2 / wwan / network / sound） | 同上 §7 |

## 2. guidog 当日回执（11:37–11:40Z；全部未回帖）

1. **phosh!2005**：`2972007` **unapproved**（11:37:50Z）+ `2972008`：
   "Please don't change approved MRs, especially not without noting what you did, as this just makes them drop back to the queue as they need a new review round."
   → 我方 rebase+force-push 触发重新评审；当前 head `80d0a9aa`、**unapproved**；上一轮「可立即合入」的预判错误。
   → **★2026-12-20 晚已处置（用户选方案 B）**：不回退，回帖说明 —— note **`2972021`**（12:34:21Z，`POST` 201、回读 strip 相等）；只发这一条，未改 MR/未再 push。等 guidog 重新评审/approve。账 = `patches-userland/phosh-2005-review-20261218/SENT-reply-20261220.md`（原始 json = `out/gitlab-2005-rebase-20261220/`）。
2. **stevia #131**：`2972009`：
   "The pipe completer is for experimentation only. Is it not meant for actual use, everything else would need a more complete protocol, see e.g. #57"
   → 方向被否；未投补丁/MR；**★2026-12-20 晚已收口**：issue 已由 guidog **自关**（`closed_at=11:40:02Z`，早于其 note 1 秒）；我方回帖 note **`2972063`**（12:50:35Z，`POST` 201、回读 strip 相等）接受口径，声明不再投 pipe 草稿补丁。账 = `~/projects/armlinux-ime/patches-userland/zh-ime-pipe-selection-20261220/SENT.md`。
3. **phosh #1378**：`2971992`（10:57:40Z，早于我方 11:45Z 评论）：
   "If you want to deviate from the correct Phosh setup you have to adjust, there's no point in having this combinatorial explosion of features upstream. … This can't be true. Debian patches to use the right panels. If you don't use the default setup you have to adjust your sources. The correct way is to enable the p-m-s panels."
   → 上游口径 = **方案①（开启 p-m-s 的 gcc-panels）**，拒绝 phosh 回退方向。我方证据：Debian `0.59.0-1` 的 `debian/rules` 本轮现查未传 `-Dgcc-panels=true`（sources.debian.org），设备原件也无 g-c-c 面板。
   → **★2026-12-20 晚用户裁定：走正路（方案①）**；用户已**撤回追加评论**（note `2972012`）；**不再回帖、不关 issue**；**重开条件 = 正路实证不通**（预计不会发生）。落盘 = `TASKS/next/T138.md` 顶注 + `reports/human-decisions-20261220.md`。

## 3. 其他状态

- **T138 同症状清查**（子代理，主机只读）：phosh v0.59.0 共 20 处设置跳转（12 mobile-panel + 8 GNOME Settings）；默认 `gcc-panels=false` 下 **7/12** 同症状覆盖 5 个 panel 名；蓝牙确认同症状；不受门控正常 = feedback/topbar/overview。报告 `armlinux-phosh/reports/phosh-mobile-panel-routing-audit-20261220.md`（commit `2c2a5d5`）；另标两个【待核】：scaling 插件 `displays` vs GCC 注册表 `display`、电池单击 `settings` action group 源码无插入点。
- **wayland-scanner 升级 + 备料终版核对**（子代理）：本地 `~/local/wayland-1.26.0/bin/wayland-scanner`（wayland tag 1.26.0，`87cc8a87…`）；`meson test` 26/26；两份 XML 五模式 `--strict` 10/10 rc=0（与 1.24.0 产物仅首行版本号不同）；上游 tests 等价检查 rc=0；备料 9 文件 sha 7 MATCH / 2 DRIFT（`README.md`、`mr-description.md` r142/r143 改写，正文实为 1001 chars/17 行）；#343 现态 20 notes、无新发言。报告 `reports/wayland-343-scanner-upgrade-20261220.md`。
- **HUMAN 队列**：H29（确认重复，划掉）/ H8（过时，丢弃）/ H53（不排期除非 wayland 手势协议突破）已归档入 §D；现行在办仅 H10/H11（§C）。
- **立项**：`TASKS/next/T139.md` = stevia #120 外接键盘中文输入 grab 缺口（先写只读设计笔记，不写代码不提 MR）。
- **stevia 补丁归属规则**：`armlinux-ime/README.md` 边界已含（源码补丁/MR 归 `armlinux-phosh`，中文语义/判据归 `armlinux-ime`，pipe 草稿例外）。
- **pms !418**：guidog 09:10Z 留 9 条评审意见（含要求 `ViewStackPage` 而非 dialog、删 `_strv`、AdwSwitchRow 等），归 peer 处理；peer 另落了 `reports/pms-mr418-guido-review-20261220.md`。

## 4. 下一轮开工待裁（均为外发，需用户放行）

1. !2005 是否回帖（说明 rebase 原因与 commit message 改动、致歉/问后续），以及是否需要任何恢复动作（当前 unapproved）。（**待用户裁；按用户「一次只给一条供评审」节奏，本轮只给讲解**）
2. ~~#1378 如何收口~~ ⇒ **✅ 2026-12-20 晚已裁**：撤回追加评论 `2972012`；走正路（方案① 开 p-m-s gcc-panels）；不再回帖/不关 issue；重开 = 正路实证不通。
3. ~~stevia#131 回帖接受并关闭，或只记录。（**待用户裁**）~~ ⇒ **✅ 2026-12-20 晚已裁（① 回帖接受并关闭）**：issue 已由 guidog 自关；我方回帖 note `2972063` 接受口径，不再投 pipe 草稿补丁。
4. ~~wayland #343 等 agx/维护者回复；fork 权限门需用户向 fd.o 提配额或继续走评论路线~~ ⇒ **✅ 2026-12-20 晚已裁**：用户判断**很可能没有 MR 权限**（fd.o `projects_limit=0`）⇒ **不开 Draft MR**，维持「issue 评论 + 最小 draft patch 附件」路线（note `3869271`），等 agx/维护者。
