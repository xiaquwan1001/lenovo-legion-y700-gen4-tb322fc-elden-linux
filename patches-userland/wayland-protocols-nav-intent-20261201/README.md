# wp_navigation_intent_v1 — 协议 XML 草稿（未投递）

> **已被取代（2026-12-19 核对）**：本目录 12-01 稿含 `begin/update/end` 阶段与 `capabilities` 事件、可用性按 toplevel，
> 与 #343 后续收敛结论（intent-only + `set_availability` request、纯 per-surface）相反。
> **规范稿 = `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`**（12-08，scanner 五模式 rc=0，
> sha256 `be305b063f07a1fa…`）；口径裁定见 `reports/wayland-343-reconcile-toolkit-plan-20261219.md` §1。
> 本件仅作历史留档，不得再引用其消息形状。

状态：**草稿，只落盘**。未提交上游、未开 MR、未发任何外部请求。
协议本体 = `wp-navigation-intent-v1.xml`（wayland-scanner 两面均 rc=0）。

## 1. 为何是这个形状

四条形状结论来自 `archive/20261219-reports-old/gesture-protocol-references-20261201.md` §4，并与已发出的
`out/mail-20261201/fdo-343-note-2.md` 正文一致（三阶段、阈值不进协议、per-surface 投递 + per-toplevel 状态）：

| 决定 | 落点 | 理由（一句话） |
|---|---|---|
| 状态/可用性 = **per-toplevel** | `capabilities` 事件（bitfield enum `capability`，现只有 `can_go_back=1`） | 「这个视图还能不能往回」描述的是导航栈，不是某个 surface；replying agx 2026-11-30T14:08:04Z 的 per-surface 疑问 |
| 事件投递 = **per-surface** | 对象由 `get_navigation_intent(surface)` 创建，形状同 `wp_fractional_scale_v1` | 触摸序列的接收者天然是 surface：popup / IME / 子 surface 可能先吃，投递必须能落在它们身上 |
| 两者共存方式 | 同一个 `wp_navigation_intent_v1` 对象 | 为某 toplevel 的任一 surface 建立的对象：报**那个 toplevel** 的 capabilities，投**那个 surface** 的事件（XML 顶层 description 与 `capabilities` 事件描述里各写了一句） |
| 阶段 = `begin` / `update` / `end(cancelled)` | 三个 event | 照 `wp_pointer_gesture_swipe_v1`：识别与阈值归合成器，协议只传意图 |
| 进度参数 = `fixed`，0.0→1.0 | `update(progress)` | 见 §2 |
| `end` 用 **flag** 而非独立 `cancelled` 事件 | `end(serial, cancelled: int)` | 见 §2 |
| 不做 | 不塞 xdg-shell、不发 keysym、不要 action 枚举、不要阈值参数 | §4 第 4 条 |

**参数面严格最小**：事件参数只有 `serial`（`end` 的可关联性）、`cancelled`（`end` 的状态）、
`progress`（`update` 的进度）、`flags`（`capabilities` 的位图）。没有阈值、没有 keysym、没有 direction/action 枚举。

## 2. 两处二选一的理由

- **进度用 `fixed` 0.0→1.0，不用 `uint` 万分数**：与 `wp_pointer_gesture_swipe_v1` 的
  `dx/dy` 同为 `fixed`，同一族协议不必自带单位约定；0..1 归一化后客户端要阈值就自己乘，
  合成器改识别曲线不影响协议语义。XML 里明说「非保证单调、与屏幕位移无关」。
- **`end` 带 `cancelled` flag，不开独立 `cancelled` 事件**：与 `wp_pointer_gesture_swipe_v1::end`
  逐字同形，客户端只有一条收尾路径（收 `end` ⇒ 看 flag ⇒ 提交或回滚），不会出现「既没收到
  `end` 也没收到 `cancelled`」的漏态。

## 3. 与现有协议的关系

- `wp_pointer_gesture_swipe_v1`：只借鉴**形状**（三阶段 + 阈值留在合成器）。它本身是 touchpad 专用
  且无导航语义，不能复用来表达「返回」。
- `wp_fractional_scale_v1`：借鉴**对象模型**（per-surface add-on 对象 + `get_*(surface)` +
  `*_exists` 错误 + 单事件通知）。例外点：本协议在该对象上同时承载 per-toplevel 的
  `capabilities`（`fractional_scale` 没有对应物，其状态本身就是 per-surface）。
- `xdg_toplevel`：**不改**。一是 xdg-shell 已 stable，改它要 bump 版本且影响所有客户端；
  二是同一 toplevel 下可能有多个 surface 需要收事件，绑到 xdg_toplevel 会把投递面搞错。
- phoc `phoc_layer_surface_effects_unstable_v1`（Phosh 私有）：标准协议缺位时的过渡实现，
  本协议是它的上游化替代方向（不是替代它的全部语义，只覆盖返回意图）。
- 被否决路线（keysym `XF86Back`、toolkit 自处理）：判据见 `archive/20261219-reports-old/gesture-protocol-references-20261201.md` §2/§3。

## 4. 验证命令（本机实测，可直接复跑）

```sh
cd patches-userland/wayland-protocols-nav-intent-20261201
wayland-scanner client-header wp-navigation-intent-v1.xml /tmp/nav.h   && echo rc=$?
wayland-scanner server-header wp-navigation-intent-v1.xml /tmp/nav-s.h && echo rc=$?
xmllint --noout wp-navigation-intent-v1.xml          # 本机无 xmllint，见下
python3 -c "import xml.etree.ElementTree as E;E.parse('wp-navigation-intent-v1.xml')"  # well-formedness 兜底
grep -n '<event name=' wp-navigation-intent-v1.xml        # 事件清单
grep -c 'toplevel' wp-navigation-intent-v1.xml            # per-toplevel 覆盖度
grep -n 'keysym\|threshold\|xdg_' wp-navigation-intent-v1.xml   # 无输出 = 干净（rc=1）
```

本机 `wayland-scanner` = `/usr/bin/wayland-scanner`（来自宿主 wayland 包）；
`xmllint` 本机未安装 ⇒ 该步 **N/A**，用 `python3 xml.etree` 做 well-formedness 兜底 + wayland-scanner 自身解析作为合法性证据。

## 5. 待 ack 事项（投递前必须由用户裁决，本轮不做）

1. **版权行**：现写 `Copyright © 2026 the y700-elden project authors`。上游惯例是个体真名
   + 邮箱（`fractional-scale-v1.xml` = `Kenny Levinsen`）。**需用户给署名口径**。
2. **文件名/路径**：现名 `wp-navigation-intent-v1.xml`（任务指定）。上游 staging 惯例是
   `<name>/<name>-v1.xml`，即 `navigation-intent/navigation-intent-v1.xml`；改名会改 MR 形态，**等 ack**。
3. **`wp_` 前缀**：`wp_` = wayland-protocols 自有协议；若最后决定先做 compositor 私有实验版，
   应改 `zwp_` + `-unstable-v1`。**等 ack**。
4. **capability 位图 vs 单个 boolean**：现用 bitfield 位图（为将来 `can_go_forward` 留位，
   且不必为加一项 bump 事件签名）。若上游反对"为未来留位"，退化为 `can_go_back: int`。
5. **`depth` 是否要暴露**：`reports/...` §4 举例提到 depth，本稿**故意没有**加 `depth` 参数——
   栈深度是客户端自己的知识，合成器只该说"能不能返回"。若 reviewer 要求，再作为
   capabilities 的第二个字段加。
6. **没有 toplevel 的 surface**（无 xdg_toplevel 的 `wl_surface`，如 cursor/layer surface）：
   本稿靠散文写「合成器可不发事件」，未加协议错误。是否需要显式 `error` **等 ack**。
7. **`begin` 是否要带 `time`**：`wp_pointer_gesture_swipe_v1` 的 begin/update/end 都有 `time`
   时间戳；本稿按任务约束（只允许 progress + serial）**未加**。上游可能要求补上，属可加项。
