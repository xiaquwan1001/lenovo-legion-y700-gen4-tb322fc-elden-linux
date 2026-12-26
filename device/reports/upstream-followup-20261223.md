# 分线跟进上游动向（2026-12-23，只读）

5 个 researcher lane 并行核查 `upstream/versions/upstream-watch.tsv` 15 条 + waydroid/gaming/device 空白线。
基线扫描：`upstream-watch.py --check --json` ⇒ rc=10，checked=13 actionable=6 error=0 skipped=2。

**数字结论**：核查清单 15 项，相对仓内记录有新上游事实 **6 项**（A 2 / B 1 / C 3 / D 0）；空白线扫描 1666 文件、候选 9、现查 7、建议新增 watch 行 3。全程只读，未改上游、未发邮件、未碰设备。

## Lane A — phosh 核心（phosh / pms / gmobile）

| id | 最新上游状态 | 相对仓内变化 | 建议动作 |
|---|---|---|---|
| phosh-app-grid-preload | 有变：`#607` closed（2026-12-22T10:23:47Z, marge-bot），MR `!2022` merged（sha c7d8f097，merge 76dda832），notes 新增 dos 实测赞同（2972109/2972110）、alex-min 主观无感（2971960） | 仓内已记合入 main；新增 dos/alex-min 评论与 issue 自动关闭 | 改清单 notes（state 仍 temporary，等 phosh 0.60）；不回移 |
| phosh-app-grid-overshoot | 无变：MR `!2007` merged（0c31539a，2026-12-09） | 无 | 等 0.60 撤 0001 补丁 |
| phosh-immersive-bars-966 | 无变：issue `#966` open，最后 note 2973971 guidog 12-22（应用层 set_fullscreen） | 无 | 保持 retired |
| pms-applications-panel-418 | **有变**：MR `!418` head→`5915b106`（2026-12-22T05:45Z），pipeline 1170296 success，已回帖 note 2973784；11 条 discussions 未 resolve；issue `#26` 无新 | 仓内报告仍记 head 67b43419 / CI 1168934 / 未推送 | 回填 tsv+报告；等 guidog 复核；resolve inline + 发 #26 链接评论需用户放行 |
| gmobile-elden-panel-131 | 无变：MR `!131` merged（4865aa8d），最新 tag 仍 v0.7.5 | 无 | 等 0.7.6 发版+Debian 跟进 |

证据：
- https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2022
- https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2007
- https://gitlab.gnome.org/World/Phosh/phosh/-/issues/966
- https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418
- https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26
- https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131

未证实：phosh 0.60 / gmobile 0.7.6 时间表与 Debian 打包进度未查 salsa。

## Lane B — phosh 外围 + ime（phoc / stevia / wayland-protocols / gtk）

| id | 最新上游状态 | 相对仓内变化 | 建议动作 |
|---|---|---|---|
| phoc-rotation-transition-438 | 无变：issue `#438` open（notes 2），MR `!838` Draft/opened head 9311df36，无新评论 | 无 | 等维护者回复 !838 形态 |
| stevia-split-keyboard-350 | 无变：MR `!350` Draft head d9e43aa6，最后 note 2971982 我方；从属 `!351` head d0e665f5（need_rebase） | 无（!351 快照后变化） | 维持等 guido 设计答复；后续跟 !351 新形状 |
| wayland-navigation-intent-343 | 无变：issue `#343` open（21 notes），最后 note 3869271 我方 12-20 | 无 | 继续等维护者/agx 表态 |
| gtk-gtk4-shell-api | **有变**：gtk `!10010` v0.4 推送（2026-12-18T10:22:10Z，note 2970180，head 4718cff0：引入 GdkSurfaceRoleInterface、GtkPlain final、GdkCustomSurfaceInterface），pipeline 1168066 failed；`!9851` 仍 Draft，`!10387` merged，`#2132` open | 仓内 12-18 报告仍记 pre-otte 形状 | 已更新路线图 §1.1 为 v0.4；trace 已查（`phosh/gtk/gtk-10010/reports/gtk-10010-pipeline-1168066-trace-20261223.md`：3 个阻断项均为 v0.4 自家源码问题）⇒ 不给消费方追加约束/不基于 v0.4 写代码，等 v0.5 |
| ime-stevia-dbus-completer-57 | 无变：stevia `#57` open/helpwanted，仅我方 note 2973691；main 2160702a | 无 | 维持 upstream-pending 等 guido |

证据：
- https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438
- https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838
- https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350
- https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72
- https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343
- https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010
- https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/9851
- https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10387
- https://gitlab.gnome.org/GNOME/gtk/-/issues/2132
- https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57

未证实：gtk `!10010` v0.4 是否被 otte 接受。管线 1168066 失败原因已查（见 `phosh/gtk/gtk-10010/reports/gtk-10010-pipeline-1168066-trace-20261223.md`：gnomeos 编译/gobject-linter/reference docs 三项阻断，均为 v0.4 源码问题）。

## Lane C — kernel/audio + mesa

| id | 最新上游状态 | 相对仓内变化 | 建议动作 |
|---|---|---|---|
| kernel-aw88461-v3 | **有变**：lore 线程 t.mbox.gz=200 共 14 封；发件后新增 2 封 sashiko-bot 评审：`sashiko-outbox-284290`（12-22T12:43:37Z, [Low] commit message sentinel 表述）与 `sashiko-outbox-284294`（12-22T12:44:26Z, [Medium] `aw88461_recover()` 失败路径未调 `aw88461_down()`）；维护者无新回复，Krzysztof 立场未变（15:09:30Z 后无邮件） | 本地 SENT.md 未记这 2 封 | 用户裁决是否修 Medium 并出 v4（Krzysztof 已声明不与 AI 辅助作者对话）；先查 patchwork |
| mesa-a830-chipid | MR `!43878` merged 无新评论；commit 2061a5ee 只在 main/26.3；最新 `mesa-26.3.3`（2026-12-21），Debian sid=26.3.3-1 | 本地 README Debian 读数过时；retire_when（mesa>=26.3）已满足 | 标 retired；待目标套件落地后撤本地补丁；无需 backport 26.2 |
| mesa-turnip-lazy-memory-report | MR `!42828` merged 无新评论；commit 78f9b71d 只在 main/26.3；26.1 止于 26.1.8（EOL）；trixie-backports 仍 26.1.6 | 26.3.3 发布+Debian sid 26.3.3-1；retire_when 已满足 | 上游侧可收口；trixie-backports 升级前保留本机 26.1.6 backport |

证据：
- https://lore.kernel.org/linux-sound/20261222123213.1311302-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz
- https://lore.kernel.org/linux-sound/sashiko-outbox-284290@kernel.org/
- https://lore.kernel.org/linux-sound/sashiko-outbox-284294@kernel.org/
- https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/43878
- https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/42828
- https://sources.debian.org/api/src/mesa/

未证实：aw88461 patchwork 标记；Debian 26.2.8→26.3.x 迁移时间线；列表外/私信沟通无法排除。

## Lane D — atl + droidloom

| id | 最新上游状态 | 相对仓内变化 | 建议动作 |
|---|---|---|---|
| atl-alertdialog-dismiss | 无变：MR `!383` opened+Draft，0 评论，CI 3232906153 success，head 2bde3cc0 | 无 | 持有等评审 |
| droidloom-issue130 | 无变：issue `#130` open，comments=2（最新我方 7912576868 12-21T12:51Z），无新评论/关闭/标签 | 无 | 持有观察；若作者再问补 DPMS/wlopm 证据 |

证据：
- https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383
- https://github.com/denialwm/droidloom/issues/130

未证实：ATL 维护者是否排入评审队列；droidloom 作者最终表态。

## Lane E — waydroid / gaming / device 空白线候选

- 清单现 16 行，topic 仅覆盖 phosh/kernel/atl/ime/droidloom，waydroid/gaming/device **0 行**；扫描 patches/drafts/reports+README 跟踪件 1666（waydroid 48 / gaming 139 / device 1479），文本 970，URL 命中 55 文件（全在 device，waydroid/gaming 0）。
- **建议新增 watch 行 3 条（均在 device）**：① `droid-juicer-elden-46`（gitlab.com/mobian1/droid-juicer `!46`，opened 无新活动，本地 `distro/mobian/droid-juicer-elden-20261203/`）；② `gtk4-layer-shell-134`（github.com/wmww/gtk4-layer-shell `#134`，open 0 comments，本地补丁未入库，`device/drafts/freedesktop-upstream-20261221/gtk/INDEX.md`）；③ `pipewire-sbc-channel-mode-5659`（gitlab.freedesktop.org/pipewire/pipewire `#5659`，opened / work item，`device/drafts/freedesktop-upstream-20261221/pipewire/INDEX.md`）。
- 其他候选：`hexagonrpc#31`（open，comments 5/review 2，12-21 有新活动，但产物属 kernel topic，建议 kernel 线建行）、`audioreach-topology#99`（open 0 评论，属 kernel/audio）、`qcom-linux#61`（opened 仅提问帖，低优先/不建行）、`iio-sensor-proxy#441`（12-21 已裁定重复不投）、mobian-ci salsa fork（未推，非上游对象）、gtk-issue 草稿（NOT SENT）→ 不建行。
- waydroid/gaming：本地件均无我方上游提交引用（仅 AOSP/外部 issue 背景），建议 0 行。

证据：
- https://gitlab.com/mobian1/droid-juicer/-/merge_requests/46
- https://github.com/wmww/gtk4-layer-shell/issues/134
- https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5659
- https://github.com/linux-msm/hexagonrpc/pull/31
- https://github.com/linux-msm/audioreach-topology/pull/99
- https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/work_items/61
- https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/441

未证实：droid-juicer !46 线下进展；gtk4-layer-shell 补丁未入库无法机检退役；pipewire #5659 notes=0 与 updated_at 差异原因；waydroid 上游未做全量 issue 检索。

## 待处理（建议）

1. 回填 `upstream/versions/upstream-watch.tsv` 的 pms !418（head 5915b106/CI 1170296/note 2973784）、phosh !2022 notes、gtk !10010 v0.4、aw88461 v3 sashiko 两封；mesa 两项可标 retired（retire_when 已满足，Debian 落地后再撤本地件）。
2. ~~`pms !418` 未 resolve 的 inline discussions + `pms#26` 链接评论需用户放行~~ **已完成（2026-12-23）**：`pms !418` 9/9 resolvable discussions 已全部 resolved；`pms#26` 链接评论已发 note `2974774`，证据 `phosh/pms/pms-26/reports/pms-26-link-comment-20261223.md`。
3. ~~aw88461 是否按 sashiko Medium 修 `aw88461_recover()` 出 v4 需用户裁决~~ **已完成（2026-12-23）**：已按 sashiko 284294(Medium)+284290(Low) 整改；v3 合入后改为 v4 增量 1 枚，2026-12-24 已发（见 `kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/SENT.md`）；原 v4 整包目录已按用户指示删除；上机回归 PASS（有 RSTN）证据 `kernel/audio/reports/aw88461-v4-device-test-20261223.md`。
4. waydroid/gaming/device 可择机补 3 条 watch 行；kernel 线的 hexagonrpc#31 新活动建议建行。

## 执行结果（2026-12-23 下午，用户放行后）

- 回填完成：`upstream/versions/upstream-watch.tsv` 6 行 notes、`phosh/pms/pms-26/reports/pms-26-mr-20261220.md`、`phosh/pms/pms-418/reports/pms-mr418-guido-review-20261220.md`、`phosh/shell/reports/phosh-gtk4-route-map-20261218.md`。
- pms !418 discussions：API 现查 15 条 discussions 中 9 条 resolvable **全部 resolved**，无未解决项（本轮未做额外 PUT）。
- pms #26 链接评论：用户 2026-12-23 放行后已发 note `2974774`（2026-12-23T06:55:07Z，<https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26#note_2974774>），回读正文 strip 相等；记录见 `phosh/pms/pms-26/reports/pms-26-link-comment-20261223.md`。
- aw88461 v4：按 sashiko 284294(Medium)+284290(Low) 整改备料（历史路径 `kernel/audio/drafts/aw88461-v4-20261223/` 已删除），本地门 G1/G2/G3/G5–G9 通过，上机回归 PASS（`kernel/audio/reports/aw88461-v4-device-test-20261223.md`）。

> **2026-12-24 追记**：aw88461 v3 已合入 sound for-7.5（11/11）；原 v4 整包 11 枚已作废并已删除；增量 1 枚（Fixes `c3638c80c06f`）已于 2026-12-24T04:41:29Z 发送，见 `kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/SENT.md`；无 RSTN 板路线按用户裁定整条删除、不计为待办。
