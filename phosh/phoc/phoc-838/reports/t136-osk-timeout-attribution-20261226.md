# T136 · stevia `osk` 二次 configure 3 s 超时归属调研（2026-12-26，纯离线）

> 只读调研；未上机、未外发、未改现有文件；只新建本报告。对象：
> phoc 拆分树 `/tmp/phoc-838-rework-20261226`（`rework-838-per-output` @ `a3178084`；`rework-838-behavior` @ `6883eff2`）、
> 基线树 `/tmp/phoc-main-build`（`5180895`，!838 前 main）、内嵌 wlroots
> `/tmp/phoc-main-build/subprojects/wlroots-0.20.x`（0.20.2）、stevia 树 `/tmp/stevia-rework-2626`（`1e2295d`）。
> 事实来源：代码 + `phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/data/osk-B-dbg/journal-phoc-window.txt`
> 与 `t136-mr838-split-device-20261226.md` §3.4。

## §0 一页数字结论（已证实 / 未证实分开）

1. **归属（已证实，代码链闭环）：主因在 stevia/PhoshLayerSurface 客户端侧「ack 后不 commit」，不是 phoc !838/0002b 的回归。**
   phoc 侧行为（两次 configure、按 commit 计账）符合 layer-shell 协议与既有设计；`!838 0001/0002b` 改的只是事务归属/离场/代数，
   计数逻辑与 !838 前 main 逐字同构（`5180895:src/layer-surface.c:284-289,736-754`）。
2. **「没 ack」的精确说法（已证实协议语义 + 部分未证实）：** phoc 观测的不是 `ack_configure` 本身，而是**带 ack 的 `wl_surface.commit`**
   （wlroots `ack_configure` 只写 `pending.configure_serial`，下一次 commit 才搬到 `current`）。stevia 的 handler **无条件
   `zwlr_layer_surface_v1_ack_configure(surface, serial)`**（`layersurface.c:88`），所以「未 ack」更可能是**ack 了但没有任何新 commit**。
   stevia 是否真 acks 61 仍需客侧日志证实（见 §3 探针）。
3. **phoc 允许未 ack 前再发 configure（已证实）：** wlroots 用 `configure_list` 存多条未 ack configure（
   `wlr_layer_shell_v1.c:316-331`），ack 旧 serial 会丢弃更早项（`:87-124`）；协议未禁止挂起期间的二次 configure。
   phoc 也**只**在 `box.width/height` 变化时才发 configure（`src/layer-shell.c:217-218`），故 55 与 61 的尺寸必然不同（已证实）。
4. **事务计数口径（已证实）：** 二次 configure **不**再加计数（`src/layer-surface.c:781-782` 只在 `!pending_serial && mapped` 时
   `add_layer_dirty`），但 `pending_serial` 被 61 覆盖（`:793-794`），于是 55 的 ack+commit 不算数、只认 `current.configure_serial >= 61`
   （`:308-311`）→ 61 无 commit 就只挂在 `pending_layer_configures == 1` 上，3 s 后 `Timeout (3000ms)`（`layout-transaction.c:65-75`）。
5. **触发机制（推断，强证据支持，未证实）：** osk 是 `bottom|left|right`、`desired_width=0`、`desired_height` 由
   `pos_input_surface_check_resize()` 自定（`pos-app.c:276-283`、`pos-input-surface.c:1813-1817`）。旋转后 phoc 首个 configure 给
   `(W_new, H_old)`；GTK3 把窗口长到子项 requisition `(W_new, H_new)` 并画出/commit，同时 `set_size(-1,H_new)`+`set_exclusive_zone(H_new)`；
   phoc 据此 arrange 发出的**第二个 configure 正是 `(W_new, H_new)` —— 与 GTK 已画尺寸相同** → `gtk_window_resize` 无变化 →
   GTK3 无 `pending_commit`/无新 buffer → ack 61 之后**不产生 commit** → phoc 3 s 超时。
6. **时间相关性 6/6（已证实，日志定量）：** `osk-B-dbg` 6 次 OSK 二次 configure 的间隔与结果完全二分（阈值 ~2 帧）：

   | 旋转（osk-B-dbg） | 首/次 configure(epoch) | Δ | phoc 日志 osk ack | 结局 |
   |---|---|---|---|---|
   | #0 normal→90 | 620.454 → 620.553 (55→61) | 99.7 ms | 无 | **TO 623.462** |
   | #2 270→normal | 627.520 → 627.549 (67→73) | 28.4 ms | 73 @627.637 | FIN 362 ms |
   | #3 normal→90 | 631.054 → 631.107 (82→88) | 53.5 ms | 无 | **TO 634.059** |
   | #4 90→normal | 634.599 → 634.631 (93→99) | 32.4 ms | 99 @634.725 | FIN 350 ms |
   | #7 normal→270 | 645.169 → 645.227 (110→116) | 57.8 ms | 无 | **TO 648.181** |
   | #9 90→180 | 652.212 → 652.245 (122→128) | 32.9 ms | 128 @652.326 | FIN |

   Δ≤33 ms 全过、≥53 ms 全超时：与「二次 configure 落在 GTK 贴出首帧之前/之后」一致（落在之后 = echo，无 commit）。
7. **不属于 !838：** 两拆分件同工况都 3 s 超时；!838 前 main 同段代码同构；0002b 只治 stale-ack assertion
   （12→0，已上机）与 unmapped/destroy，**设计上不覆盖**「mapped 且已 ack 未 commit」。

## §1 根因判据（文件:行号 → 代码路径）

| 环节 | 位置 | 结论 |
|---|---|---|
| 1. 旋转后首 configure | `phoc-838-rework…/src/layer-shell.c:217-218`、`src/layer-surface.c:762-794` | box 尺寸变即发 configure；55 记 `pending_serial`，事务 +1 |
| 2. 客户端 ack 55 且 commit（带 exclusive_zone 变化） | stevia `src/pos-input-surface.c:1813-1817`（自定 H_new）、`src/contrib/layersurface.c:75-107` | commit 携带 `set_size(H_new)`+`set_exclusive_zone(H_new)` |
| 3. phoc 重排再发 61 | `src/layer-surface.c:299-303`（exclusive zone 变→layer dirty）→ `src/layer-shell.c:298-309` arrange → `:217-218` | 61 尺寸 = `(W_new,H_new)` ≠ 55 的 `(W_new,H_old)`；**不**加计数 |
| 4. 客户端处理 61 | stevia `src/contrib/layersurface.c:87-88` | `gtk_window_resize` 后 `ack_configure`；无显式 commit（只有 `pos_input_surface_move` 动画路径在 `pos-input-surface.c:1105` commit） |
| 5. wlroots 记账 | `wlroots-0.20.x/types/wlr_layer_shell_v1.c:119,123,427-435` | ack 只写 `pending`；commit 才 `current`←`pending` |
| 6. phoc 判 ack | `src/layer-surface.c:308-311` | `current.configure_serial >= pending_serial(61)` 才 `leave_transaction` |
| 7. 3 s 超时 | `src/layout-transaction.c:193,202,65-75` | 计数停在 1 → `Timeout (3000ms) expired with 1 configures pending` |
| 8. !838 前同构 | `5180895:src/layer-surface.c:284-289,736-754`；`src/layout-transaction.c` 计数同 | **既存问题，非 !838 引入** |

## §2 最小修复方向（分桶，均未改码）

1. **主修（stevia/phosh 侧，独立 issue/MR，不进 !838）：** `PhoshLayerSurface::layer_surface_configure`
   （stevia `/tmp/stevia-rework-2626/src/contrib/layersurface.c:75-107`，phosh 0.59 同 `src/layersurface.c:85-115`）在
   `ack_configure` 之后**保证一次 state-only `wl_surface_commit`**（可复用既有 `phosh_layer_surface_wl_surface_commit`，
   `pos-input-surface.c:1105` 已有先例；不 attach 新 buffer，规避 guidog note 2914799 的「错尺寸 buffer」顾虑，仍需上机验证）。
   另可只在「configure 尺寸与当前 GtkWindow 尺寸相同」时补 commit，最小化行为变化。
2. **phoc 侧无需为此改 !838/0002b**：协议行为正确、无硬错误；若要观测性，仅建议临时/可选 debug：在
   `phoc_layer_surface_send_configure` 打印 `geo.width/height`（现日志只有 serial），便于区分两次 configure。
3. **不建议** phoc 侧「按 ack 而非 commit 计账」：wlroots 0.20.2 无 layer-surface ack 信号（`wlr_layer_shell_v1.c:87-124`
   仅内部写 `pending`），且事务语义本就是「等客户端贴出匹配 buffer」。
4. **归属落地建议**：给 stevia（或 phosh 的 `layersurface.c`）开独立 issue，附本报告 §0 表 6/6 时序与 §3 探针；phoc 上游侧可在
   `!838` 或既有 issue 评论里注明「3 s 超时 = 客户端 ack 未 commit 的既存现象，与 per-output 无关」（是否外发由用户放行）。

## §3 机械验证探针（下轮上机可复跑，均离线准备）

1. **stevia 侧 `WAYLAND_DEBUG=client`**（按 `wl_surface` 对象 id 过滤个 `registry`/`layer_surface` 对象，只抓一次 `normal→90`，避免整轮几十 MB）：
   判据 A：失败旋转中是否存在 `zwlr_layer_surface_v1@N.ack_configure(61)`；判据 B：其后 3 s 内该 `wl_surface@M` 是否有 `commit`。
   - 有 ack 无 commit → 证实 §0-2/§0-5；无 ack → 转查 stevia 事件循环为什么未处理 configure。
2. **stevia `G_MESSAGES_DEBUG=phosh-layer-surface`**（现成 `g_debug ("Configured %s (%p) (%dx%d)")`, `layersurface.c:100`）：
   比对失败旋转两次 `Configured osk ... (WxH)` 的尺寸是否相同（相同 = echo configure 直接证实）。
3. **phoc 侧临时日志**：在 `phoc_layer_surface_send_configure` 打印 `geo.width/height`，确认 55/61 尺寸确异（代码上已由
   `layer-shell.c:217` 保证，此步仅作佐证）。
4. **对照复现（关键）**：同一 foot+OSK 工况用**设备现态 stock phoc 0.59**（`0f2b6bd8…`）跑 11 转，若同样出现 3 条
   `Timeout (3000ms)` → 证实事中与 !838 无关（未上机，推断成立）。
5. **修复验证**：带 §2-1 补丁的 stevia 在 OSK 工况 11 转 `Timeout Δ0`，且 `osc-B-dbg` 同样 6 个二次 configure 全部 ack 有 commit。

## §4 仍需上机 / 上游确认（未证实项，不写成结论）

| 项 | 状态 | 说明 |
|---|---|---|
| stevia 实际 ack 了 61 还是根本没 ack | **未证实** | 需 §3-1；当前只能证明「没有带 61 的 commit」 |
| GTK3 在 configure 55 后窗口已长到 `(W_new,H_new)` | **未证实（推断）** | 需 §3-2 的两次 `Configured` 尺寸比对；GTK3 语义见 `t136-gtk3-gtk4-buffer-latency-20261217.md` §2.1-5/6 |
| stock phoc 0.59 同现象 | **未上机** | 代码同构，推断存在；需 §3-4 实测 |
| §2-1 state-only commit 是否消除且无副作用 | **未上机** | 需实测 + 查 GTK3 是否因提前 commit 出现错尺寸 buffer（guidog note 2914799） |
| 上游是否有同类 issue/修法 | **未证实（离线）** | 未联网查 phosh/stevia 上游；外发归用户放行 |

### §4 后续更新（2026-12-28 上机；`t-20261226-e5bb4c`）

上表各行原文保留（当日未上机口径）；上机结果见
`phosh/stevia/reports/stevia-osk-ack-commit-device-20261228.md` 与
`phosh/stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/`（设备 boot_id `d7658960-…`，
在役 phoc 仍 stock 0.59.0-1 `0f2b6bd8…`）：

| 项 | 2026-12-28 状态 | 读数 |
|---|---|---|
| stevia 实际 ack 了 61 还是根本没 ack | **已实证（D2 E2 已闭环：两次都 ack 了）** | 本轮 trace 复现：每转首/次 configure 均 `ack_configure`（`zwlr_layer_surface_v1#55`） |
| GTK3 在 configure 55 后窗口已长到 `(W_new,H_new)` | **已实证（§3-2 探针：`Configured osk` 成对出现）** | 补丁件 6 对 12 行（`950x244→950x268`、`595x268→595x244`）；在役 `13b74d18…` 该 debug 行仍 0 |
| stock phoc 0.59 同现象 | **已实证（D2 E1，2026-12-26）**；本轮同 boot 对照再复现 `Timeout +3 / assertion +3` | 在役 stevia `13b74d18…` 11 转对照 E0：Δ+3/+3（18:39:07/18/32） |
| §2-1 state-only commit 是否消除且无副作用 | **已实证：消除（`Timeout Δ0`、6/6 二次 configure ack+state-only commit）；持久/可见错尺寸 buffer 未见** | 补丁件 `1c22a505…5a1bb` 11 转：`Timeout 0`/`assertion 0`、`to` 计数不变；截图 4 张几何与测前一致；仅「27–60 ms 旧 buffer 瞬时帧是否被缩放」**未证实**（未录屏逐帧）。补丁见 `phosh/stevia/patches/stevia-osk-ack-commit-20261228/` |
| 上游是否有同类 issue/修法 | **未证实（离线，未变）** | 本轮零外发 |
