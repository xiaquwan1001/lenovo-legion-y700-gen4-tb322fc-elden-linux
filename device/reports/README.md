# reports/ — 专题报告目录（静态索引）

> 本文件原为 `scripts/reports-index.py` 的机器生成索引；该生成器已随仓库精简出仓，现为静态索引，
> 增删报告后按下面的命名/分组约定手改。
> 入口关系：`INDEX.md` 是唯一入口；本文件只做 `reports/` 内部的**查全**用索引，不承载状态结论。

- 报告总数：196（2026-12-21 实测 `git ls-files 'device/reports/*.md' | wc -l`；含本文件与 `artifacts/` 下的 md）
- 下表收录顶层报告 129 篇（不含本文件）
- 旧报告处置：文件名带日期且早于 2026-12-15 的顶层报告已全部清出——纯进度/试验/巡检/验证类删除（git 历史可查）；规划/方向/架构/决策类移入 `archive/2026-12-21-decisions/`（逐件见该目录 `MANIFEST.tsv`）
- 命名约定：`<主题>-<YYYYMMDD>.md`（无日期的少数为早期件）；日期开头的少数写成 `YYYY-MM-DD-<主题>.md`
- 分组依据：文件名去掉日期后按 `-` 取首段（日期开头的按 `<主题>`）；同组按日期倒序

| 组 | 篇数 | 最近一篇 |
|---|---|---|
| `review` | 26 | `review-t140-20261220.md` |
| `android` | 12 | `android-line-history-followup-20261220.md` |
| `t136` | 10 | `t136-mr838-watch-r122-20261217.md` |
| `reboot` | 5 | `reboot-r108-instrument-20261215.md` |
| `wayland` | 5 | `wayland-343-scanner-upgrade-20261220.md` |
| `device` | 4 | `device-state-check-restore-20261219.md` |
| `gtk` | 4 | `gtk-qt-outreach-targets-20261219.md` |
| `round` | 4 | `round-134-summary-20261219.md` |
| `m8` | 3 | `m8-v8-sashiko-triage-20261218.md` |
| `upstream` | 3 | `upstream-guidog-feedback-20261220.md` |
| `cleanup` | 2 | `cleanup-r109-20261215.md` |
| `comm` | 2 | `comm-monitor-fdo-face-20261219.md` |
| `doc` | 2 | `doc-script-audit-20261220.md` |
| `forensic` | 2 | `forensic-channel-pstore-fix-20261220.md` |
| `human` | 2 | `human-decisions-20261220.md` |
| `maintainer` | 2 | `maintainer-mail-userland-20261220.md` |
| `maintenance` | 2 | `maintenance-pressure-next-20261221.md` |
| `qt` | 2 | `qt-toy-nav-20261219.md` |
| `route` | 2 | `route-plan-20261220-zuxos.md` |
| `agent` | 1 | `agent-degradation-audit-20261219.md` |
| `cache` | 1 | `cache-cleanup-r105-20261215.md` |
| `compat` | 1 | `2026-12-21-compat-links-and-script-paths.md` |
| `feature` | 1 | `feature-registry-20261219.md` |
| `followup` | 1 | `2026-12-21-followup-actions.md` |
| `fw` | 1 | `fw-vpu35-p4-restore-20261220.md` |
| `gjorgji` | 1 | `gjorgji-14156-reply-prep-20261215.md` |
| `h53` | 1 | `h53-t132-swipe-diagnosis-20261215.md` |
| `hw` | 1 | `hw-route3-exec-20261220.md` |
| `incident` | 1 | `incident-20261219-mobian-rootfs-mistake.md` |
| `linux` | 1 | `linux-rebuild-plan-20261218.md` |
| `lun4` | 1 | `lun4-guid-n1-20261215.md` |
| `mail` | 1 | `mail-monitor-prep-20261218.md` |
| `mainline` | 1 | `mainline-upstream-gate-scripts-20261219.md` |
| `management` | 1 | `management-layer-simplification-draft-20261220.md` |
| `nav` | 1 | `nav-intent-community-scan-20261219.md` |
| `pending` | 1 | `pending-upstream-mail-20261220.md` |
| `ping` | 1 | `ping-01-20261219-gate-red.md` |
| `plugin` | 1 | `plugin-exec-acceptance-gaps-20261218.md` |
| `progress` | 1 | `progress-consolidated-20261220.md` |
| `promise` | 1 | `promise-checkpoint-20261216.md` |
| `r70` | 1 | `r70-review.md` |
| `reorg` | 1 | `2026-12-21-reorg-finish.md` |
| `repo` | 1 | `repo-slim-r104-20261215.md` |
| `reports` | 1 | `reports-archive-old-r141-20261219.md` |
| `residual` | 1 | `2026-12-21-residual-paths-cleanup.md` |
| `selftest` | 1 | `selftest-flake-investigation-20261219.md` |
| `stale` | 1 | `stale-cmd-r104-20261215.md` |
| `t134` | 1 | `t134-fstrim-20261216.md` |
| `t138` | 1 | `t138-upstream-issue-draft-20261217.md` |
| `tablet` | 1 | `tablet-devenv-restore-20261219.md` |
| `taskboard` | 1 | `taskboard-wire-20261217.md` |
| `time` | 1 | `time-baseline-captive-portal-investigation-20261219.md` |
| `unit` | 1 | `unit-packaging-r125-20261217.md` |
| `wcn` | 1 | `wcn-bot-v5-triage-20261215.md` |

## `review`（26）

- `review-t140-20261220.md` — T140 独立复核 — Konrad 12-16 v10 板 DTS 三点（reply + elden-dts-boot-draft 备料）
- `review-m8v9-20261220.md` — 只读复核：M8 mdss v9 备料包（20261220）
- `review-forensic-pstore-20261220.md` — 独立复核：forensic-channel pstore 检测口径修复 — 2026-12-20
- `review-external-drafts-20261220.md` — 外发文稿独立审核记录（2026-12-20）
- `review-r142-20261219.md` — 第 142 轮独立复核（reviewer，2026-12-19）
- `review-r141-20261219.md` — 第 141 轮独立复核（reviewer，2026-12-19）
- `review-r134-20261219.md` — r134 独立复核报告（2026-12-19，reviewer，三 lane：A/B/C）
- `review-mainline-upstream-gate-scripts-20261219.md` — review-mainline-upstream-gate-scripts-20261219
- `review-r132-B-20261218.md` — 第132轮 lane B 独立复核 — 邮件监控 + ping-01 预检（2026-12-18）
- `review-r132-ACD-20261218.md` — 第 132 轮 A/C/D 三条 lane 独立复核（reviewer，只读）
- `review-r127-20261217.md` — 独立复核 · 第一百二十七轮（r127，2026-12-17）
- `review-r126-20261217.md` — r126 独立复核 — reviewer（只读，2026-12-17）
- `review-r125-20261217.md` — r125 独立复核（reviewer，只读）— lane I（P40 热点实测）与 lane J（UNIT-PACKAGING）
- `review-r122-r123-20261217.md` — 独立复核 — r122 lane D/E/F + r123 lane G（2026-12-17，reviewer，只读）
- `review-r121-20261217.md` — 独立复核 — r121（3 lane，reviewer 只读；2026-12-17）
- `review-r119-20261216.md` — r119 独立复核（reviewer，只读）— lane A · T136-BOTTOM-BLACK-FIX
- `review-r117-20261216.md` — 独立复核 — 第一百一十七轮（r117，2026-12-16）：分栏键盘 D5/D6 上机 + T136 旋转动画件设备窗
- `review-r116-20261216.md` — 第 116 轮独立复核（reviewer，2026-12-16，只读）
- `review-r111-mail-20261215.md` — 独立复核 — r111 lane MAIL-GJORGJI（来信 USTC seq 14094）
- `review-r111-android-20261215.md` — Review — r111 lane A · ANDROID-GPT-AUDIT（独立复核，2026-12-15）
- `review-r110-20261215.md` — 复核报告 — r110 独立复核（reviewer，2026-12-15）
- `review-r109-20261215.md` — 复核报告 — r109 独立复核（2026-12-15）
- `review-r108-20261215.md` — r108 独立复核（REVIEW-R108-AD）— 2026-12-15 14:0x CST
- `review-r106-20261215.md` — r106 独立复核报告（reviewer，2026-12-15）
- `review-r105-20261215.md` — 独立复核 — 第105轮（2026-12-15）清理（lane E + lane F）
- `review-r104-20261215.md` — 第104轮（2026-12-15）独立复核 — reviewer

## `android`（12）

- `android-line-history-followup-20261220.md` — 安卓线历史调研续篇：12-19 事故复现与门禁落地核对 + phosh+mobian 状态更新（2026-12-20）
- `android-line-history-retrospective-20261219.md` — 安卓线历史复盘：为什么安卓线历史上多次出问题（2026-12-19，只读整理）
- `android-line-evidence-audit-20261219.md` — 安卓线证据归因复核（对 r135 只读复盘的对抗式回查，2026-12-19）
- `android-clean-boot-route-20261219.md` — 安卓「干净尝试启动」路线（2026-12-19，只读规划）
- `android-linux-destroyed-20261218.md` — 平板现有 Linux 系统被安卓恢复会话破坏：证据汇总（2026-12-18）
- `android-aslot-rawdump-rootcause-20261218.md` — 安卓 a 槽崩溃真因：rawdump 内含完整 Android 内核 panic（2026-12-18 专线第一段落）
- `android-aslot-process-regression-20261218.md` — 安卓 a 槽专线流程退化复盘（2026-12-18 三会话）
- `android-boot-recovery-r127-20261217.md` — 安卓 a 槽落 recovery：静态取证与下一步（r127 lane D · ANDROID-BOOT-RECOVERY，2026-12-17）
- `android-aslot-root-r121-20261217.md` — 安卓 a 槽恢复 + KSU root 目标尝试（r121 lane B · ANDROID-ASLOT-ROOT，2026-12-17）
- `android-aslot-ea-r128-20261217.md` — 安卓 a 槽 E-A（EDL 只读 misc/logfs + 切槽观测）· 第一百二十八轮（2026-12-17）
- `android-gpt-audit-r111-20261215.md` — Android 启动问题：历史时间线 + GPT 分区大小/label 对账（r111 lane A，2026-12-15）
- `android-a-slot-r110-20261215.md` — 安卓 a 槽启动尝试（r110 lane A · H56-ANDROID-BOOT，2026-12-15）

## `t136`（10）

- `t136-mr838-watch-r122-20261217.md` — T136 · MR !838 / issue #438 / phoc main 只读现查（r122 lane D，2026-12-17）
- `t136-mr838-ci-fix-r124-20261217.md` — T136 · MR !838 CI 阻塞修复（r124 lane H，2026-12-17）
- `t136-latency-ab-r122-20261217.md` — T136 · 旋转过渡动画档 vs freeze-only 档设备侧延迟 A/B（r122 lane F，2026-12-17）
- `t136-issue438-guidog-reply-20261217.md` — T136 · phoc#438 Guido 回复解读与下一步（2026-12-17）
- `t136-gtk3-gtk4-buffer-latency-20261217.md` — T136 · phosh!1986 精读、GTK3 错尺寸 buffer 机制与上游 GTK4 现况（2026-12-17）
- `t136-anim-strategy-r122-20261217.md` — T136 · phoc 输出过渡动画策略调整（r122 lane E · ANIM-STRATEGY，2026-12-17）
- `t136-upstream-draft-20261216.md` — T136 上游化草案（phoc 旋转过渡动画）— 查重、意图 issue、MR patch 规划
- `t136-rot-anim-r116-20261216.md` — T136 · 旋转过渡动画 WIP GPU lockup 根因 + 纯 wlroots render_pass 快照草案（r116，2026-12-16）
- `t136-rot-anim-device-r117-20261216.md` — T136 · 旋转过渡动画件（render_pass 快照）构建 + 设备窗验收（r117 lane B，2026-12-16）
- `t136-rot-anim-bottom-black-r119-20261216.md` — T136 · 旋转过渡「底部三分之一全黑」定因 + 修复（r119 lane A，2026-12-16）

## `reboot`（5）

- `reboot-r108-instrument-20261215.md` — r108 lane B · RESET-INSTRUMENT — 下一次硬复位的「死前现场」可观测化（2026-12-15）
- `reboot-r108-correlation-20261215.md` — 平板夜间硬复位 × 宿主电源 / USB-C 供电 / 充电器在位 对账（r108 lane A·RESET-CORR）
- `reboot-investigation-hub-20261215.md` — 平板硬复位 × 「平板侧 hub / 自主 agent」线索重查 — 2026-12-15
- `reboot-investigation-20261215.md` — 整机重启调查 — 2026-12-14 夜 → 2026-12-15 08:4x CST
- `reboot-investigation-20261215-b.md` — 整机硬复位增量调查（B）— 2026-12-15 00:10:49 复位后续

## `wayland`（5）

- `wayland-343-scanner-upgrade-20261220.md` — wayland-scanner 升到 1.26.0 + wayland-protocols #343 Draft MR 备料包终版复核（2026-12-20）
- `wayland-toolkit-design-20261219.md` — Wayland 协议 / GTK / Qt 进一步设计路线与任务分拣（2026-12-19，r141 lane B）
- `wayland-outreach-drafts-20261219.md` — Wayland 外发草稿备料（GNOME/gtk issue + QTBUG Suggestion + MR 描述 related-work）— 第 142 轮 lane C
- `wayland-343-reconcile-toolkit-plan-20261219.md` — wayland-protocols #343：内部口径收口 + GTK / Qt 下一步规划（2026-12-19）
- `wayland-343-draft-mr-prep-20261219.md` — wayland-protocols #343：本地 Draft MR 备料包（r134 lane C，2026-12-19）

## `device`（4）

- `device-state-check-restore-20261219.md` — 平板现态检查与「恢复历史最优」尝试（2026-12-19 19:2x–19:4x CST）
- `device-nav-intent-test-20261219.md` — 真机验证：phoc v2 `wp_navigation_intent_v1` 原型在 TB322FC/elden 上（r143 lane A，2026-12-19）
- `device-tests-r133-20261218.md` — 2026-12-18 设备在机待测项（非安卓）：H14 / H5 / H53 / H55
- `device-tidy-r126-20261217.md` — r126 lane B — DEVICE-TIDY-R125-T127：r125 unit 对齐 + T127 尾项（cursor-capture 上机 / OSK0.Visible 采样）

## `gtk`（4）

- `gtk-qt-outreach-targets-20261219.md` — GTK 侧 / Qt 侧 外发落点调研（wayland-protocols #343 `wp_navigation_intent_v1`，2026-12-19）
- `gtk-nav-hook-surface-20261219.md` — GTK 侧 wp_navigation_intent_v1 挂点实证（2026-12-19，本地，未外发）
- `gtk-nav-gdk-patch-20261219.md` — GTK GDK wp_navigation_intent_v1 挂点最小 patch（2026-12-19，r134 lane A，未外发）
- `gtk-nav-client-upstreamize-20261219.md` — GTK 新 API 客户端 + GDK 补丁上游化整理（2026-12-19，r142 lane B）

## `round`（4）

- `round-134-summary-20261219.md` — 第 134 轮一页（2026-12-19，主机侧零外发三 lane）
- `round-132-summary-20261218.md` — 第132轮汇总（2026-12-18 下午）—— suspend 取证 / 邮件监控+ping-01 预检 / gaming 启动器 / phosh 红线清理2
- `round-131-summary-20261218.md` — 第131轮汇总 — 2026-12-18（分仓落地 / phosh!2005 变基 / pms#26 细节 / dwc3 v18 备料 / M8 v8 实发）
- `round-r129-20261217.md` — 第一百二十九轮（r129）— ATL 回复现查 / wcn7861-bt-v6 已发登记 / a 槽与 G9 人工门复核（2026-12-17）

## `m8`（3）

- `m8-v8-sashiko-triage-20261218.md` — M8 mdss v8 sashiko-bot 评审 triage 与 v9 处置（2026-12-18，B31）
- `m8-krzysztof-r114-20261216.md` — M8 mdss —— Krzysztof 2026-12-16 追问（"where?"）与维护者漏 Cc 责难：处置（r114）
- `m8-krzysztof-r108-20261215.md` — M8 mdss —— Krzysztof Kozlowski 对 v7 1/3 的 per-variant 疑问：判读、schema 实证与 v8 修订（r108 lane E，2026-12-15）

## `upstream`（3）

- `upstream-guidog-feedback-20261220.md` — 2026-12-20 用户态上游现状与 guidog 回执（诚实快照，留给下一轮）
- `upstream-shape-preferences-20261219.md` — 上游三对象「贡献形状偏好」调研 + 本地草稿修订（第 143 轮 lane B）
- `upstream-clean-check-20261217.md` — 干净上游补丁门（upstream-clean-check）— 机制落地（2026-12-17，r127 lane A）

## `cleanup`（2）

- `cleanup-r109-20261215.md` — 项目精简归档整理 · 第109轮 lane D（CLEANUP-ARCHIVE，2026-12-15）
- `cleanup-r105-20261215.md` — OUT 账本 + 内核构建树清理 · 第105轮 lane E（2026-12-15）

## `comm`（2）

- `comm-monitor-fdo-face-20261219.md` — comm-monitor 新增 fd.o wayland-protocols 面（`fdowp`）— 2026-12-19
- `comm-monitor-r126-20261217.md` — D10 通信监控 r126（lane C，2026-12-17，主机只读 / 零外发）

## `doc`（2）

- `doc-script-audit-20261220.md` — 文档/脚本精简审计（只读）— 2026-12-20
- `doc-slim-r104-20261215.md` — r104 lane D — 文档精简拆分报告（2026-12-15）

## `forensic`（2）

- `forensic-channel-pstore-fix-20261220.md` — forensic-channel pstore 检测口径修复 — 2026-12-20
- `forensic-channel-serial-ramoops-20261219.md` — 串口 / ramoops 取证通道 — 盘点 + 落地（2026-12-19）

## `human`（2）

- `human-decisions-20261220.md` — 人工待办裁定与文档漂移倒查（2026-12-20 晚，用户窗内）
- `human-decisions-20261215.md` — 人工待办裁定落实（2026-12-15 晚，r111 后续）

## `maintainer`（2）

- `maintainer-mail-userland-20261220.md` — 用户态上游/forge 维护者回复与状态现查（2026-12-20 04:2x UTC）
- `maintainer-mail-kernel-20261220.md` — 内核上游「维护者/邮件列表新回复」现查报告（2026-12-20 04:1x–04:3x UTC）

## `maintenance`（2）

- `maintenance-pressure-next-20261221.md` — 维护压力下一轮（P2，2026-12-21）
- `maintenance-pressure-audit-20261221.md` — AI 维护压力统计与过时内容删除（2026-12-21）

## `qt`（2）

- `qt-toy-nav-20261219.md` — Qt 6 toy client wp_navigation_intent_v1（r142 lane D，2026-12-19，本地未外发）
- `qt-nav-hook-surface-20261219.md` — Qt 侧 wp_navigation_intent_v1 挂点实证（2026-12-19，本地，未外发）

## `route`（2）

- `route-plan-20261220-zuxos.md` — 路线 6 主机侧调研：原厂安卓分区 ZUXOS 部署方案考察与上机实证计划（2026-12-20）
- `route-plan-20261220-hw.md` — 路线 3 主机侧排线与报告：硬件解码 / GPU 版本与装载 / 传感器部署（2026-12-20）

## `agent`（1）

- `agent-degradation-audit-20261219.md` — Agent 执行退化审计：误导/干扰源清单与处置建议（2026-12-19）

## `cache`（1）

- `cache-cleanup-r105-20261215.md` — 第105轮 lane F · `~/elden-cache` 构建树清理（bundle 先行）· 2026-12-15

## `compat`（1）

- `2026-12-21-compat-links-and-script-paths.md` — 2026-12-21 兼容软链清理与服役脚本路径改写（分仓收尾第二批）

## `feature`（1）

- `feature-registry-20261219.md` — 功能注册表（feature-registry）落地与自证 — 第 141 轮 lane C（2026-12-19）

## `followup`（1）

- `2026-12-21-followup-actions.md` — 2026-12-21 用户交办 9 项收口记录（父会话执行部分）

## `fw`（1）

- `fw-vpu35-p4-restore-20261220.md` — `qcom/vpu/vpu35_p4.mbn` 价值判定与恢复落盘（20261220）

## `gjorgji`（1）

- `gjorgji-14156-reply-prep-20261215.md` — Gjorgji seq 14156 回信备料 + r112 发信排期（2026-12-15）

## `h53`（1）

- `h53-t132-swipe-diagnosis-20261215.md` — H53 / T132 三指下滑“失败无反应”定因 + r96 修正件（2026-12-15 r112）

## `hw`（1）

- `hw-route3-exec-20261220.md` — 路线 3 设备侧执行记录（G1 → G2 → G4 → G5）— 2026-12-20

## `incident`（1）

- `incident-20261219-mobian-rootfs-mistake.md` — 事故记录：2026-12-19 r140 phosh+mobian 根重建走错路（旧镜像 / EDL / 主机全量装）

## `linux`（1）

- `linux-rebuild-plan-20261218.md` — Linux 根重建方案与资产核对（2026-12-18）

## `lun4`（1）

- `lun4-guid-n1-20261215.md` — LUN4 GUID 侧对照 N1（r111 批待办落实，2026-12-15 r112）

## `mail`（1）

- `mail-monitor-prep-20261218.md` — 第132轮 lane B — 外发面现查 + M8 v8 lore 回读 + 12-19 ping-01 投前预检（2026-12-18）

## `mainline`（1）

- `mainline-upstream-gate-scripts-20261219.md` — 主线 Linux 内核上游化验收门禁脚本（2026-12-19）

## `management`（1）

- `management-layer-simplification-draft-20261220.md` — 管理层简化与单一化 —— 设计草案（2026-12-20）

## `nav`（1）

- `nav-intent-community-scan-20261219.md` — 导航意图（navigation intent）/返回手势 社区动向扫描（2026-12-19，第 143 轮 lane C）

## `pending`（1）

- `pending-upstream-mail-20261220.md` — 上游内核邮件待投递盘点（2026-12-20 02:5x UTC）

## `ping`（1）

- `ping-01-20261219-gate-red.md` — 2026-12-19 ping-01-a2-battmgr 当日执行：G10 红灯 → 顺延至 2026-12-24

## `plugin`（1）

- `plugin-exec-acceptance-gaps-20261218.md` — 插件能力缺口证据：执行与验收/workflow 失控（pi-agent-handoff + pi-taskboard）

## `progress`（1）

- `progress-consolidated-20261220.md` — 各路线进度总览 + 文档/脚本精简 + 维护者邮件现查（2026-12-20）

## `promise`（1）

- `promise-checkpoint-20261216.md` — 外发「口头支票」检查点（2026-12-16，Krzysztof 来信触发）

## `r70`（1）

- `r70-review.md` — r70 复核账（reviewer 独立复核 + L0 处置）— 2026-12-09

## `reorg`（1）

- `2026-12-21-reorg-finish.md` — 2026-12-21 主题分仓收尾报告

## `repo`（1）

- `repo-slim-r104-20261215.md` — 仓库精简 · 第104轮 lane C（2026-12-15）

## `reports`（1）

- `reports-archive-old-r141-20261219.md` — 旧报告归档（>14 天，第 141 轮，2026-12-19）

## `residual`（1）

- `2026-12-21-residual-paths-cleanup.md` — 2026-12-21 分仓遗留旧路径与产物噪声收口（第三批）

## `selftest`（1）

- `selftest-flake-investigation-20261219.md` — `droidloom-cell-net.sh --selftest` 偶发红（P5/P6/R2/R3/R6）—— 根因、修复与复验

## `stale`（1）

- `stale-cmd-r104-20261215.md` — r104 lane D — 过时命令与主机侧过时脚本清理报告（2026-12-15）

## `t134`（1）

- `t134-fstrim-20261216.md` — T134 ⑤ 补充单变量：`fstrim` 路径 → 硬复位判否（2026-12-16）

## `t138`（1）

- `t138-upstream-issue-draft-20261217.md` — T138 上游 issue/MR 草稿（**未外发**，待用户裁定落点与措辞）

## `tablet`（1）

- `tablet-devenv-restore-20261219.md` — 平板开发环境（12-08/12-11 那一套）重建 —— B 块落地报告（2026-12-19）

## `taskboard`（1）

- `taskboard-wire-20261217.md` — pi-taskboard 接线（y700-elden，2026-12-17）

## `time`（1）

- `time-baseline-captive-portal-investigation-20261219.md` — elden-time-baseline.service 阻塞 boot：机理、实测与修法调查（2026-12-20 只读）

## `unit`（1）

- `unit-packaging-r125-20261217.md` — r125 lane J — wifi-assoc-scan-rescue 纳入 packaging/elden-userland 生成链（2026-12-17）

## `wcn`（1）

- `wcn-bot-v5-triage-20261215.md` — WCN7861 BT v5 的 sashiko `[Medium]` 复评判读（r106 lane A，2026-12-15）
