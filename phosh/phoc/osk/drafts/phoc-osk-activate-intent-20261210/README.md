# OSK「拖拽滚动时反复弹起」上游化草案（2026-12-10，未外发）

> 零外发：本目录只有本地文本，投递走 `.pi/AGENT-OPS.md` §7。
> 本机定因（行号）+ 判据 = `reports/ux-ime-line-r72-20261210.md` §①1；本机已实现的 A 方案 = `patches-userland/phoc-t114-tap-r72/`。
> 上游事实 2026-12-10 现查：phoc `main`（0.59.0）`src/input-method-relay.c:268` 已有 `handle_text_input_show_input_panel()` → `activate_osk()`，
> `:253` 对绑上 v≥2 的客户端在 `enable()` 上直接 return；`src/cursor.c` 上游无任何 tap 判定；
> text-input v3 的 `show_input_panel`/`hide_input_panel` 是 **v2 新增请求**（wayland-protocols 1.48，commit `d4f629ac`，2026-03-23，Carlos Garnacho）。

## 三方案对比

| 方案 | 做什么 | 优点 | 缺点 | 上游接不接得住 | 我们要改哪一层 |
|---|---|---|---|---|---|
| **A** phoc 侧 tap 判定 | 按到「IM 已启用」的 surface 时不再在 touch-down 发 `activate`，改成抬手且位移 ≤10 逻辑 px、时长 ≤400 ms 才发 | 一个文件、~60 行；对**所有**客户端有效（含不绑 v2 的旧客户端）；phoc 已有 `gesture-*` 框架与 `TODO: Use press gesture` 的位置感 | 阈值是启发式：手指抖动接近 10 px 会漏判；从输入框起手、3 px 内滑走会误判成 tap；文字选择拖拽若位移小也会弹 | 中：等于合成器猜意图，维护者可能要求复用 `PhocGesture`；但 phoc #409「OSK unfolds too often」方向一致 | 只 phoc（`src/cursor.c`，+ 已存在的 `im_activate()` 语义不变） |
| **B** 协议层（`show_input_panel` 上行） | 显隐交给客户端显式请求，合成器不再猜；phoc 只保留「v1 客户端用 enable 兜底」 | 已是**上游自己的设计**（1.48 已合、phoc main 已消费）；语义干净，客户端最清楚「这时要不要键盘」 | 缺一半：客户端不知道用户把面板收起了（`hide_input_panel` 是 client→compositor，`zwp_input_method_v2` 无「面板已隐藏」事件），且规范写 `show_input_panel` **repeated calls will be ignored** ⇒ 同一个焦点下重发不合法；还要 GTK/Qt 各仓配合 | 高（协议与 phoc 两侧都已接受），但**单独提 phoc MR 补不齐**——真缺口在「IME 隐藏面板要通知客户端」这个协议事件 | 协议（新事件）+ 客户端；phoc 侧几乎不用改 |
| **C** stevia/OSK 侧抑制窗 | 刚被手动收起后 N 秒内忽略 `activate` | 完全在 OSK 侧、最省事；不动合成器语义 | N 是魔数；用户收起后立刻要打字会被吃掉一次点击；多指/长按场景时序难判 | 中低：现有 `ignore-activation` 是**按 app-id 名单**（`data/mobi.phosh.osk.gschema.xml:21`），不是时间窗，要新增键与状态 | stevia（`src/pos-app.c:214-231` 的 `on_input_method_activate` + 一个新键） |

**推荐先提 A**：它是三者里唯一「改一层就把现象关掉、且对所有客户端成立」的，成本 ~60 行、阈值能写成数字（10 px ≈ scale 3 下 3 物理 px，远小于任何一次有意的滚动）、
且方向与 phoc #409 同向；B 同期以 issue 形式问「面板被用户收起后客户端如何得知 / 如何再请求」，把真缺口（缺一个 IM→client 事件）摆到协议层，不指望 phoc 单独修完；C 只作本机兜底。

- `proposal.md`：issue 正文（≤25 行）+ MR 正文（≤30 行）+ 待核实上游事实清单。
- `check.sh`：本目录机器门（只读本地文件，复用 `scripts/msg-style-check.py` 的产品名/空话词表）。
