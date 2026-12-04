# panel core v3 备料：sashiko `[Medium]` race 意见判真伪 + 修件（2026-12-04）

**对象**：v2（patchwork `15052584`）上 sashiko-bot 2026-12-04T01:25:51Z 的 1 条
`[Medium] drm/panel: unlocked prepared/enabled checks race with prepare_failed`
（key `a03a53c6bd7a6b3d`，`<sashiko-outbox-248887@kernel.org>`）。
**本轮零外发**：无 `git send-email`、无 patchwork/邮件评论、无 push、无 `--approve`；
`send-approval.sh` 未运行（连 `--request` 也没跑，等用户批准后再走）。不碰设备。

## 1. 意见原文摘录

> - [Medium] drm/panel: unlocked prepared/enabled checks race with prepare_failed

主张三点（`reports/bot-review-sweep-20261204-c.md` §⑤）：
(a) `drm_panel_prepare()` 在拿 `follower_lock` 之前读 `panel->prepared`、锁内不复查；
(b) `drm_panel_unprepare()` 先查 `prepare_failed` 再查 `!panel->prepared`，命中即早退，
跳过 followers/unprepare()/清 prepared ⇒ prepared 态泄漏；
(c) `drm_panel_enable()` 的 `panel->enabled` 检查仍在锁外。

## 2. 真伪结论：**成立**（证据行号，基线 drm-misc-next `a5646fb`）

| 点 | 证据 | 判定 |
|---|---|---|
| (a) | `drivers/gpu/drm/drm_panel.c:584`（`if (panel->prepared)`）在 `:589` `mutex_lock(&panel->follower_lock)` 之前 —— 主线既有；v2 新增的 `prepare_failed` 写（补丁 `:33-40` 段）在锁内。两并发 prepare 都过 `:584` → 先者 `prepared=true`（`:596`），后者 `prepare_failed=true` ⇒ `prepared && prepare_failed` 并存 | 属实（既有缺口，v2 使其后果变重） |
| (b) | v2 补丁 `:59-61`（`if (panel->prepare_failed) { … goto exit; }`）先于 `:69`（`if (!panel->prepared)`）执行，且在早退分支不清 `prepared`。单线程不可达，经 (a) 可达 ⇒ unprepare 整链跳过、面板保持上电 | **v2 引入，真实状态泄漏，成立** |
| (c) | `drm_panel.c:688` 附近 `if (panel->enabled)` 在 `mutex_lock`（`:691`）之前 —— 主线既有 | 属实但非本系列引入 |

## 3. 修法（一行）

**core 侧**：四个 helper 的状态检查全部移到 `follower_lock` 内（`prepare()`/`enable()` 取锁前移，
`unprepare()`/`disable()` v2 已做），`prepared`/`enabled`/`prepare_failed` 全部读写同一把锁串行；
panel 侧零改动。

## 4. 修件

- 新目录 `patches/upstream/drm-panel-failed-state-v6-20261204/`：`0001-drm-panel-skip-enable-after-a-failed-prepare.patch`（`[PATCH v3]` 单枚重发，44+/13−）、`README.md`（三问门 + 逐条回应）、`BASELINE.tsv`（照 v5 原样，blob 未漂）。
- **v5 目录既有文件未改一字**；`TASKS/UPSTREAM.md`/`G1.md`/`G2.md` 未动。

## 5. 门读数

| 门 | 读数 |
|---|---|
| msg-style | `VERDICT: GREEN` rc=0（正文 15 行 / 最长 73 列 / 3 段） |
| apply --check | rc=0，drm-misc-next `a5646fb` 干净应用（经 `--tree ~/elden-cache/src/drm-misc-next`，无假红） |
| preflight | `VERDICT: OK`（G1/G2/G3/G5 全绿；G6 无 SEND.sh = [warn] 未判定，备料阶段正常）；receipt `reports/artifacts/send-preflight/drm-panel-failed-state-v6-20261204-20261204T030855Z.txt` |

## 6. 零外发声明

本轮**零外发**：未运行 `git send-email`、未发 issue 评论/回信、未 push、未运行
`scripts/send-approval.sh`（连 `--request` 也未跑）。**待用户批准后才允许发送。**

## 7. 回信要点（发信时用，本轮不发）

1. 承认 unprepare 的 `prepare_failed` 早退顺序问题，v3 已修（早退移到 `!prepared` 检查的语义之内，且全部检查在锁内）。
2. `prepared`/`enabled` 锁外检查是主线既有；v3 一并把 `prepare()`/`enable()` 的检查移进 `follower_lock`（"in all four helpers" 落地）。
3. `prepared=true && prepare_failed=true` 单线程不可达、只经并发 prepare 可达（附 `drm_panel.c:584/:596` 行号）——作严重度定位，不作反驳。
