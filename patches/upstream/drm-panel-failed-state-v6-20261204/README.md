# drm/panel: skip enable after a failed prepare — v3（2026-12-04 **已实发**）

> **实发事实（2026-12-04T04:03:32Z）**：MID `<20261204040332.175830-1-xiaqinghuan@mail.ustc.edu.cn>`，`Result: 250`×1，
> preflight receipt `…T040325Z` = `VERDICT: OK`，批准 = `versions/send-approvals.tsv` by `xuqianhui`（指纹 `059fc87d…c3fc56`）、
> 报备 = `out/mail-20261204/SENT.md` §3；lore 线程 45 s 内已归档（200 / 4 371 B），patchwork 索引滞后（`[]`，待补 id）。

> 来源 = v2（`patches/upstream/drm-panel-failed-state-v5-20261204/`，patchwork **15052584**，
> `<20261204011210.2494057-1-xiaqinghuan@mail.ustc.edu.cn>`，2026-12-04T01:12:10Z 已实发）上
> sashiko-bot 新留的 1 条 `[Medium]`（2026-12-04T01:25:51Z，key `a03a53c6bd7a6b3d`）：
> `drm/panel: unlocked prepared/enabled checks race with prepare_failed`。
> 逐条判读与证据行号见 `archive/20261219-reports-old/panel-v6-sashiko-medium-race-20261204.md`。
> **本目录 = 备料，零外发；待用户批准后才允许走 SEND 流程。**

## 为什么是「v3 重发整枚」而不是另出一枚 0002

已发 v2 是单枚 `[PATCH v2]`；本次改动落在 v2 已改的同一批函数（`drm_panel_prepare()` 的
锁位置 + commit message 第三段），出 0002 会与 0001 直接冲突、也无法表达「替换」语义。
与 v1→v2 同理：`[PATCH v3]` 单枚重发。**v5 目录里的既有补丁未动一字**。

## 意见真伪（结论：成立，修在 core）

三点拆分：

- **(a) `drm_panel_prepare()` 锁外读 `prepared`**（`drm_panel.c:584`，主线既有，hunk 上下文）：
  两个并发 prepare 都能通过 `:584` 检查 → 先到者成功置 `prepared=true`（`:596`），后到者失败置
  `prepare_failed=true`（v2 新增）⇒ 出现 `prepared=true && prepare_failed=true`。
- **(b) v2 引入的早退顺序**：`drm_panel_unprepare()` 在 `!panel->prepared`（补丁 `:69`）之前先吃掉
  `prepare_failed` 并早退（补丁 `:59-61`）。单线程下 `prepared && prepare_failed` 不可达（失败路径
  不置 `prepared`），但经 (a) 可达 ⇒ unprepare 静默跳过 followers / `funcs->unprepare()` /
  清 `prepared`，面板留在已上电状态而调用方认为已关。**真实状态泄漏，成立。**
- **(c) `drm_panel_enable()` 锁外读 `enabled`**（`drm_panel.c:688` 附近，主线既有）：与 `disable()`
  竞态。非本系列引入，但修复面与 (a) 一致。

## 修法（一行）

四个 helper 的状态检查全部移到 `follower_lock` 内（`prepare()`/`enable()` 把取锁前移到
`prepared`/`enabled` 检查之前；`unprepare()`/`disable()` v2 已做），`prepared`/`enabled`/
`prepare_failed` 的全部读写串行在同一把锁上 —— sashiko 建议的 "in all four helpers" 的落地，
纯 core 侧（`drivers/gpu/drm/drm_panel.c`），无平台/产品特例。

## 三问门

1. **这个补丁解决什么问题？** v2 引入的 `prepare_failed` 早退与主线既有的锁外 `prepared`/`enabled`
   检查组合后，并发 prepare 可让面板同时处于 prepared 与 prepare_failed，unprepare 会整链跳过并
   泄漏 prepared 态。
2. **为什么在这层修？** 竞态根因在 core 的锁纪律（状态检查在锁外），panel 驱动各自打补丁修不了
   共享状态；与 Neil Armstrong 对 4/4 的方向一致：core 能修就不在 panel 打补丁。
3. **不修会怎样？** prepare 失败重试/并发路径上面板保持上电、followers 收不到 unpreparing 回调，
   且后续 enable 被 `prepare_failed` 抑制 —— 显示状态机静默失配。

## 门禁（本轮实跑读数，2026-12-04）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 apply | `send-preflight.sh --series <本目录> --tree ~/elden-cache/src/drm-misc-next`（树 HEAD `a5646fb`，= BASELINE.tsv） | **rc=0**，applies clean |
| G2 claim | 同上 | rc=0 |
| G3 checkpatch strict | 同上（树内 `scripts/checkpatch.pl --no-tree --strict`） | 无 ERROR |
| G5 msg-style | `python3 scripts/msg-style-check.py 0001-*.patch` | 正文 15 行 / 最长 73 列 / 3 段；**VERDICT: GREEN rc=0** |
| 汇总 | preflight verdict | **VERDICT: OK**，receipt `reports/artifacts/send-preflight/drm-panel-failed-state-v6-20261204-20261204T030855Z.txt`（G6 无 SEND.sh = [warn] 未判定，备料阶段正常） |

注：receipt 里 G1 行印的标签是 `on v7.3.6`（脚本对显式 `--tree` 的标签沿用了默认 baseline_tag），
实际 apply 的树是 `--tree` 指定的 drm-misc-next（命令行与路径在 receipt 原文可查），非假红。

## 对 sashiko 该条的回应要点（发信时用，**本轮不发**）

- 承认 (b)：unprepare 的 `prepare_failed` 早退在 `!prepared` 之前，与 (a) 组合可泄漏 prepared 态，v3 已修。
- (a)(c) 的锁外检查是主线既有，但既然与本系列相关，v3 一并把 `prepare()`/`enable()` 的状态检查移进 `follower_lock`。
- 指出 `prepared=true && prepare_failed=true` 单线程不可达、只经并发 prepare 可达（给行号），作为严重度定位而非反驳。

## 基线

照 v5 的 `BASELINE.tsv` 原样复制（`tree_ref = drm-misc@drm-misc-next`，blob 未漂，
`fetch-drm-misc-next.sh --check` 可复验）。
