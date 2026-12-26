# phoc 旋转过渡动画 — 上游 draft v2（按 #438 Guido 回复重做，2026-12-17）

上游 issue：`World/Phosh/phoc#438`（https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438）
前版：`patches-userland/phoc-upstream-draft-20261216/`
解读/下一步账：`reports/t136-issue438-guidog-reply-20261217.md`

## 针对 #438 回复的改动

1. **per-output layout transaction**（新增 prep，0001）：`PhocLayoutTransaction` 不再全局单例，`PhocOutput` 各持一个（`phoc_layout_transaction_new()` + `phoc_output_get_layout_transaction()`）；`PhocLayerSurface` 按所属 output 加入/ack 事务。
2. **区分 transform / mode / scale change**（0005）：`phoc_output_pending_transition_flags()` 显式记录 `TRANSFORM` / `MODE` / `SCALE` 变化；动画同时覆盖三者，旧快照按新输出尺寸等比缩放适配（transform 变化时为 1:1，mode 变化时 fit），不再只看 `transform != old_transform`。
3. **不再硬编码动画时长**（0005）：新增 gschema 键 `output-transition-duration`（uint，默认 **250** ms，0 = 关闭过渡）；`phoc_server_get_output_transition_duration()` 读取。缩放比仍为编译期常量 `OUTPUT_TRANSITION_ZOOM=0.06`。
4. **既有 prep 保留**：0002（不等永不 ack 的 configure）、0003（folded drag margin）、0004（freeze 旧帧替黑 shield，仅在 arrange 真正启动事务时冻结）。
5. **延迟回归应对**：等设备实测 transform → 事务结束耗时 + freeze-only/transition A/B 后再定默认/是否加阈值（本轮未做设备测量）。

## 序列（基座 `World/Phosh/phoc` main `51808950fc`，wlroots 0.20.2）

| # | 文件 | 角色 | 说明 |
|---|---|---|---|
| 0001 | `series/0001-layout-transaction-Track-layout-transactions-per-out.patch` | prep | 每 output 独立 layout transaction |
| 0002 | `series/0002-layout-transaction-Do-not-wait-for-configures-that-n.patch` | prep | 未 map/destroy 的 surface 离开事务；generation 防 stale ack |
| 0003 | `series/0003-layer-shell-effects-Keep-folded-drag-surfaces-folded.patch` | prep（可独立 MR） | 折叠 drag surface 尺寸变化跟新 folded margin |
| 0004 | `series/0004-output-Freeze-last-frame-instead-of-raising-shield-o.patch` | feature | 事务期间冻结上一帧替代黑 shield |
| 0005 | `series/0005-output-Add-output-transition-animation.patch` | feature | render-pass 快照交叉淡出；覆盖 transform/mode/scale；GSettings 时长；零原生 GL/readback |

每枚带 `Signed-off-by` + `Assisted-by: pi coding agent (LLM)`。

## 校验

- 干净 main `51808950fc` 上按序提交 5 枚（worktree `/tmp/phoc-r120`，分支 `t136-draft-v2`）。
- aarch64 chroot 构建（`sudo -n /usr/local/sbin/elden-chroot-build /tmp/phoc-r120 --name t136-upstream-prep-r120 --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`）：**RESULT: PASS**（712 targets；仅既有 gvdb `-fanalyzer` 输出）。
- 尚未开 MR；等与 Guido 确认 prep MR 拆分与设置键口径后推 fork。
