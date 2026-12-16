# T136 上游化草案（phoc 旋转过渡动画）— 查重、意图 issue、MR patch 规划

> 2026-12-16。在役实现 = `patches-userland/phoc-rotation-anim-r119-20261216/`（r119 `cc4052b7…`，设备 tb322fc 在役，R1/R4/R5 PASS）。
> 上游基线 = `World/Phosh/phoc` main `51808950fc`（2026-11-27，0.59 + 少量提交；wlroots 0.20.2）。
> 查重工具 = `scripts/upstream-context-mining.py --find`（state=all、since 不限）+ GitLab API 逐条读。

## §0 一页结论

1. **查重**：`World/Phosh/phoc`（109 命中）/ `phosh`（235 命中）/ `gmobile`（0 命中）全历史 `state=all` 多同义词扫描后，**没有「output rotation transition / 旋转过渡动画」的同题 issue 或 MR**。
   最近邻 = **phoc#209**「Flickering on output rotation」（opened 2021-03-25，guidog 2025-12-17 回「!619 helps here already」）与 **!619**「Smoothen mode/transform/scale changes」（merged 2025-01-30，描述明说后续可「add bits rendering the old buffers for view changes, etc, step by step」）。
   我们做的是 !619 之上的**旧帧快照 + 交叉淡出/缩放过渡**，不是 #209/!619 的重复 ⇒ 新开 issue 并在首段引用二者（后续若维护者要求可转成 #209 的补充）。
2. **issue**：已发 `World/Phosh/phoc`，标题 `Add a rotation transition animation when output transform changes`，iid/link 见 §2；正文 1117 字符 / 10 行（≤1200/30 硬线），含落点问题（phoc 是不是对的层、是否接受叠在 !619 上）+ AI 披露一行。
3. **MR 规划**：4 枚提交（2 prep + 1 freeze + 1 animation）**按序 `git apply --check` 全部在 upstream main `51808950fc` 上通过**（实测，见 §3.3）；建议 prep-2（folded drag surface）可拆成独立 MR，其余 3 枚同一 MR 里按 recipe 顺序；feature 合入前要做的清理（去 env 调试开关、风格、测试）列在 §3.2。

## §1 查重读数（硬门 §1.6：全历史 + state=all + 多同义词 + issue/MR 双面 + 邻近仓）

命令：

```bash
export HTTPS_PROXY=http://127.0.0.1:7890
python3 scripts/upstream-context-mining.py --project World/Phosh/phoc \
  --find "rotation,rotate,transform,transition,animation,shield,flicker,black screen,snapshot"
# 同命令对 World/Phosh/phosh、World/Phosh/gmobile 各跑一次
```

| 仓 | 命中对象数 | 同题件 | 最接近的既有件 | 判读 |
|---|---|---|---|---|
| `World/Phosh/phoc` | 109 | **0** | #209（旋转闪烁；guidog：!619 helps）、!619（layout transaction + shield，描述说后续加 old buffers 渲染）、!646（shield 上画 spinner）、!735 | 无 rotation transition 实现/issue；#209 是闪烁不是过渡动画 |
| `World/Phosh/phosh` | 235 | **0** | !1104（旋转时调整 output layout）、#768（旋转/模式变化时调整 panel）、!434（按 orientation 旋转屏幕） | shell 层无旋转过渡动画 |
| `World/Phosh/gmobile` | 0 | **0** | — | 无相关 |

补充 API 检索（`issues?search=...&state=all&in=title,description`）：phoc `rotation animation` 0、`old buffers` 0、`rotate animation` 0、`transition rotation` 0、`crossfade` 0；phosh `rotation animation` 仅 #1138（wifi 扫描按钮动画，无关）、`rotate animation` 同、`transition rotation` 0。
wlroots 面 r116 已查（0.20.2 无 output transform transition API；`wlr_scene_node_snapshot` 仍是 open !4558）。
结论：**新开 issue，不重复**；正文引用 #209 与 !619 并在首段问落点。

## §2 已发 issue

- 项目：`World/Phosh/phoc`（https://gitlab.gnome.org/World/Phosh/phoc）
- 标题：`Add a rotation transition animation when output transform changes`
- 草稿文件：`patches-userland/phoc-upstream-draft-20261216/issue-draft.md`
- 正文长度：**1117 字符 / 10 行**（技能硬线 ≤1200 字符 / ≤30 行）
- 发送时间 / iid / 链接：2026-12-16T14:38:15Z / **#438** / https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438
- 披露：正文末 `Assisted-by: pi coding agent (LLM)`（按 Phosh GenAI 政策）
- 发送前核对：已读 `CONTRIBUTING.md`（要求 MR 前跑 `meson test`、recipe-style commit history、coding style 见 dev.phosh.mobi）与 `.gitlab/` 无 issue 模板；无同题 issue/MR；`#209`、`!619` 已逐条读正文与 notes。

发送回读（同轮）：

- POST 返回 iid：**438**（`created_at` `2026-12-16T14:38:15.044Z`）
- URL：https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438
- 回读：`state=opened`、`labels=[]`、`author=xuqianhui1001`、`notes=0`；`description` 与本地草稿正文逐字节相等（`desc_matches_local=True`；len=1116 / sha256 前缀 `9208dbfc8a835179`）

## §3 MR 规划（patch / prep / feature）

### 3.1 提交拆分（按 recipe 顺序）

| # | 角色 | 目录/来源 | 内容 | 改动面 | 备注 |
|---|---|---|---|---|---|
| 1 | **prep** | `patches-userland/phoc-rotation-anim-20261215/0002-layout-transaction-dont-wait-for-configures-that-never-ack.patch` | layout transaction 不再等永不 ack 的 configure：未 map 的 layer surface 不进事务；unmap/destroy 时离开事务；abort 时 generation++ 丢弃 stale ack | `src/layer-surface.{c,h}`, `src/layout-transaction.{c,h}`, `src/output.c` | 独立 bugfix，可先单独 MR / 也可作为本 MR 首枚 prep；直接解决 3 s `Timeout` 与 freeze/shield 卡住 |
| 2 | **prep** | `patches-userland/phoc-rotation-anim-20261215/0003-layer-shell-effects-keep-folded-drag-surfaces-folded.patch` | 折叠态 drag layer surface 在尺寸变化（旋转）时立刻套用新的 folded margin，避免顶栏露出旧内容 | `src/layer-shell-effects.c` | 独立修复；建议**拆成单独 MR**（或维护者要求时从本 MR 拿掉），不进动画讨论主线 |
| 3 | **feature（freeze 档）** | `patches-userland/phoc-rotation-anim-20261215/0001-output-freeze-last-frame-instead-of-black-shield.patch` | MODE/SCALE/TRANSFORM 触发布局事务时冻结上一帧而不是 raise 黑色 OutputShield；事务结束 damage whole 重绘 | `src/output.c` | 可先独立合入：解决「旋转黑屏」；上游化时**去掉 `PHOC_MODESET_SHIELD` 环境变量逃生口**（或按维护者意见处理） |
| 4 | **feature（动画）** | `patches-userland/phoc-rotation-anim-r119-20261216/0001-output-rotation-animation-render-pass.patch` | 旋转过渡动画：render-pass 快照旧/新场景（`wlr_allocator_create_buffer` + `wlr_texture_from_buffer`），新帧上叠旧帧交叉淡出 + 轻微缩放收拢（默认 350 ms）；零原生 GL、零 readback | `src/output.c`（约 +293 行） | 依赖 #3 的 `modeset_freeze`；合入前做 §3.2 清理 |

合计（4 枚按序叠到 main）：

```
 src/layer-shell-effects.c |  41 ++++++
 src/layer-surface.c       |  45 ++++++-
 src/layer-surface.h       |   1 +
 src/layout-transaction.c  |  22 +++
 src/layout-transaction.h  |   1 +
 src/output.c              | 333 +++++++++++++++++++++++++++++++++++++++++++++-
 6 files changed, 431 insertions(+), 12 deletions(-)
```

### 3.2 合入前清理（投 MR 前必做）

1. **基座**：基于 upstream main（现 `51808950fc`；0.59 之后只有 hide-cursor/move-protos 等无关提交）。本地基座 `5f666ae5` 还带 t125/t132 本地补丁——序列补丁不涉及那些 hunk，但提交前仍按 main 重放一遍并 `git diff` 复核无夹带。
2. **去调试开关**：动画补丁里的 `PHOC_ROTATION_ANIM` / `PHOC_ROTATION_ANIM_MS` 环境变量按维护者偏好改 GSettings 或固定常量（先发 issue 问过）；`0001` 的 `PHOC_MODESET_SHIELD` 同理去掉。
3. **风格**：照 phoc coding style（dev.phosh.mobi/docs/development/coding-style/）整理；每枚 `Signed-off-by:` + `Assisted-by: pi coding agent (LLM)`；recipe-style 提交史。
4. **测试**：`meson test -C _build --print-errorlogs` + 至少一条旋转过渡相关的设备/CI 验证记录（我们已有 r119 的 grain/机判读数与真机稳定性读数，放 MR 描述里 3 行内）；纯 render_pass 路径不得引入 `gl*` 原生调用。
5. **buffer 生命周期**：`wlr_allocator_create_buffer()` 返回的是 drop 不是 lock（`PITFALLS #942`）——上机件已改 3 处 `wlr_buffer_unlock` → `wlr_buffer_drop`，投 MR 前确认补丁里没有残留 unlock。
6. **依赖顺序**：动画用 `priv->modeset_freeze`（#3 引入），因此 #4 不能先于 #3 独立合入；若维护者对「是否保留 shield」有不同意见，fallback 是让动画挂在 shield 原逻辑上只做旧帧快照（需改 `phoc_output_draw_rotation` 的冻结判定）。

### 3.3 兼容性实测（已跑）

在 `/tmp/phoc-main-t136`（`git clone --depth 1 --branch main`，HEAD `51808950fc`）按序 `git apply --check` + `git apply`：

| 序 | 补丁 | 结果 |
|---|---|---|
| 1 | 0002 layout-transaction | `APPLY_OK` |
| 2 | 0003 folded drag surface | `APPLY_OK` |
| 3 | 0001 freeze last frame | `APPLY_OK` |
| 4 | r119 animation | `APPLY_OK`（单独应用到 main 会失败：依赖前 3 枚的 output.c 上下文，属预期） |

（注意：单枚 0002/动画直贴 main 会 `APPLY_FAIL`，因为上下文来自前置补丁——不是冲突，按序列叠即可。）

### 3.4 issue 之后的下一步（待维护者回帖）

1. 等 phoc issue 回帖（落点/是否接受 !619 之上的方案/配置偏好）；回帖后把答复写进 `patches-userland/upstream/review-log.md` 并定稿 MR 形态。
2. 按 §3.2 清理并 rebase 到 main → 生成 `patches-userland/phoc-rotation-upstream-2026xxxx/` 序列（git format-patch 4 枚）→ 推 fork 开 MR（Draft 先）。
3. 本地产物与设备保持在役 r119（`cc4052b7…`）；回滚件不动。

## §4 指针

- 方案/设备证据：`reports/t136-rot-anim-r116-20261216.md`、`reports/t136-rot-anim-device-r117-20261216.md`、`reports/t136-rot-anim-bottom-black-r119-20261216.md`
- 在役补丁：`patches-userland/phoc-rotation-anim-20261215/`（freeze 档 0001–0003）、`patches-userland/phoc-rotation-anim-r119-20261216/`（动画修订）
- 任务台账：`TASKS/next/T136.md`
