# phoc 输出过渡动画 — r122 策略增量（ANIM-STRATEGY，2026-12-17）

上游 issue：`World/Phosh/phoc#438`（https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438）
依据报告：`reports/t136-gtk3-gtk4-buffer-latency-20261217.md`（§4/§5：动画不得额外拉长旋转）
                  `reports/t136-issue438-guidog-reply-20261217.md`（Guido 四点）
本轮报告：`reports/t136-anim-strategy-r122-20261217.md`

## 定位

本目录是相对 v2 草案序列（`patches-userland/phoc-upstream-draft-20261217/series/`，只读）的
**增量**（1 枚 0006）。它不改 v2 目录、不改 MR !838 分支、不新开 MR。

- 基座：`World/Phosh/phoc` main `51808950fc` + v2 序列 `0001`–`0005`
- 追加：`0006-output-Keep-the-transition-within-the-shield-fade-budget.patch`（sha256
  `860554937d2f605c96fd9fc164aa6a6bdcd7dc35c1d3481587953f67c1fae074`，`2 files changed, 39 insertions(+), 4 deletions(-)`）
- 提交上游时应把 0006 **squash 进 0005**（两者都改 `output-transition-duration` 的默认值与
  `phoc_output_draw_transition()`，分开的 commit 只为本机增量可回放）。

## 0006 改了什么（三条目标）

| 目标 | 改动 | 位置（0006 后行号） |
|---|---|---|
| ① 与现有 150 ms shield fade 重叠、不额外延长总时长 | 新增 `OUTPUT_TRANSITION_SHIELD_FADE_MS 150` 作为预算常量并写明契约：淡出从事务结束点（= 原 `phoc_output_lower_shield(..., 150)` 的同一时刻）开始、**取代**而非叠加 shield fade | `src/output.c:593-606` 注释与常量 |
| ② gschema 默认 200 ms、0 关闭 | `output-transition-duration` 默认 `250` → `200`，description 说明"占据原 150 ms shield fade 的时间槽、慢事务会缩短/跳过"；`0` 路径不变（`phoc_output_begin_transition()` 在 `duration_ms == 0` 直接返回） | `data/mobi.phosh.phoc.gschema.xml:21-31` |
| ③ 长/超时事务跳过或缩短 | 记录 `transition_start_us`（请求时刻），phase 2 起点算 `frozen_us`：`≥400 ms` 淡出封顶 `150 ms`；`≥1000 ms` 清 transition 直接画新布局（跳过淡出）。3 s 事务超时（`TIMEOUT_LAYER_MS`）必然落在跳过区间 | `src/output.c:88, 604-606, 620, 813, 854-870, 879` |

未改：变换/模式/缩放分类（`phoc_output_pending_transition_flags()`）、per-output 事务（0001）、
`OUTPUT_TRANSITION_ZOOM 0.06`、快照实现（零原生 GL/readback）。

## 应用与校验

```sh
# 干净 main 51808950fc 上按序叠 v2 0001..0005，再 0006
for p in patches-userland/phoc-upstream-draft-20261217/series/000*.patch; do git apply "$p"; done
git apply --check patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch   # rc=0
git apply patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch
```

实测读数（本机 2026-12-17）：

- `git apply --check` rc=0（干净 main + 当前 on-disk v2 系列；对 12:58 前的 5985f7e 树同样 rc=0）。
- aarch64 chroot 构建（`<chroot-build-wrapper>`，`-Dbuildtype=release -Dembed-wlroots=enabled
  -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`）：
  **RESULT: PASS**，712 targets。日志：
  `out/phoc-anim-strategy-r122-20261217/build-current-series.log`（当前 on-disk 系列 + 0006）、
  `out/phoc-anim-strategy-r122-20261217/build.log`（5985f7e 树 + 0006）。
- 未部署、未上机；设备侧总时长 A/B 属 r122 lane F。
