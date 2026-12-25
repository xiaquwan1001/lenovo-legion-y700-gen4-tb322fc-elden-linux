# wayland-protocols #343：内部口径收口 + GTK / Qt 下一步规划（2026-12-19）

- 本轮性质：**只读 + 只写本地文件，零外发**（未评论 issue、未发信、未开 MR、未 push、未碰设备）。
- 数据源：fd.o API `projects/2891/issues/343` 与 `/notes`（PAT，2026-12-19T03:0xZ 现读：`user_notes_count=20`，
  `/notes` 返回 21 条含 1 条 system note；末条 = Quackdoc `2026-12-18T21:00:47Z`，`updated_at` 同刻，state=opened）；
  本地草案与报告（见各条指针）；本机 GTK 树 `~/src/gtk10010/gtk`。
- 前置件：`archive/20261219-reports-old/wayland-nav-protocol-draft-20261203.md`、`archive/20261219-reports-old/wayland-343-redescription-20261203.md`、
  `device/archive/2026-12-21-decisions/t74-xdg-nav-rfc-final-20261208.md`、`archive/20261219-reports-old/wayland-public-discussion-plan-20261203.md`。

---

## 0. 结论（先结论）

1. **规范稿 = `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`**（12-08，186 行，
   sha256 `be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b`）；本轮实测 `wayland-scanner --strict`
   五模式（client-header / server-header / private-code / public-code / enum-header）**rc 全 0**。
   口径 = **纯 per-surface `wp_navigation_intent_v1`（挂 `wl_surface`，无 shell 依赖）+ `intent(direction)` 事件 +
   `set_availability(direction, availability)` 请求**，无 phase/progress/serial/time（4 请求 / 1 事件 / 3 枚举）。
2. **内部不一致共 5 处，已全部裁定**（§1）：最实质的是 **issue 描述写的「per-toplevel」与 XML 的「per-surface」对不上**，
   裁定以 XML 的 per-surface 为准；本地 12-01 旧稿已加「已被取代」横幅（§1.3）。
3. **GTK / Qt 下一步 = 先做本地挂点实证 + toy client，再备外发草稿**：agx 12-03 明说要等 toolkit 维护者反馈；
   上游准入按 GOVERNANCE（`archive/20261219-reports-old/wayland-public-discussion-plan-20261203.md` §1.2 留档）还要 3 个实现
   （`wp_`：2C+1S 或 1C+2S）。现状 = phoc 服务端原型（1S）+ 待写 GTK 客户端（1C）+ 待写 Qt 客户端（2C）⇒
   **2C+1S 凑齐 3 个实现，GTK/Qt 两个 client 就是当前瓶颈**。本轮未外发任何东西，外发草稿只是本地文件（§2、§3）。

---

## 1. 内部不一致清单与裁定（消化）

| # | 现象（证据） | 裁定（今后单一口径） | 落点 |
|---|---|---|---|
| I1 | **对象模型矛盾**：issue 描述现文（2026-12-04 重写，API `description` 直读）写 "delivered to the **toplevel** that owns the input, plus **per-toplevel** availability"；`xdg-nav-v2.xml` 是 per-surface（`get_navigation_intent(wl_surface)`，描述里 "the surface the input was delivered to, whether that surface is a toplevel, a popup or an input-method surface"，全文 only 1 处 toplevel 且无 toplevel 状态）；12-03 报告 §0③/§5 已主动退让到纯 per-surface；12-04 评论自述 "I put the object on `wl_surface`"；12-09 评论又把 per-surface vs per-toplevel 列为未决 | **per-surface 为唯一口径**（12-03 报告的论证：不引 xdg-shell 依赖、消解 RAOF「为何绑 toplevel」整问、agx 的 note 3819264 本就怀疑 per-surface 而非肯定 toplevel；代价 = 跨 surface 视图逐 surface 报同一状态，XML 已写 "compositor behaviour unspecified"）。"back 属于哪个窗口的栈"是**客户端语义**，不是协议对象。备选（维护者坚持 per-toplevel 时把 availability 移到 `xdg_toplevel`）只作退路，不作主口径 | 本次不改线上描述（不外发）；待发修正文本 = §1.6 |
| I2 | **事件名不一致**：12-04 评论说 draft 形状是 "one event `navigate(action)` … one request `set_availability(action, availability)`"；XML 实际是 `intent(direction)` + `set_availability(direction, availability)`，枚举叫 `direction` 不叫 `action` | 以 XML 的 **`intent(direction)` / `direction`** 为准；以后回帖统一用 XML 词汇 | §1.6 待发修正句 |
| I3 | **命名空间/文件多头**：本地同时存在 `xdg-nav-v1.xml`（11-29，xdg_surface + phase）、`wayland-protocols-nav-intent-20261201/wp-navigation-intent-v1.xml`（12-01，三阶段 + `capabilities` 事件、per-toplevel 状态）、`wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml`（12-03）、`wayland-protocols-nav-20261203/experimental/xx-navigation-intent-v1.xml`（`xx_`）与规范稿 `patches/upstream/.../xdg-nav-v2.xml`（12-08，接口 `wp_navigation_intent_*_v1`）；文件名带 `xdg` 但接口是 `wp_`；12-03 报告推荐先走 `experimental/`（`xx_`，2 周评审、1 个 MR），12-04 评论问 prefix 无人答 | ① 规范稿唯一 = `xdg-nav-v2.xml`（改名留到提 MR 时做：上游惯例文件名 `navigation-intent-v1.xml` 无前缀，见 12-03 报告 §6#2）；② **12-01 稿标记作废**（已在本轮改 README 首段加横幅，见 §1.3）；③ prefix：本地口径 = 按 12-03 报告「先 `experimental/xx_` 提 Draft MR、命名空间等维护者表态」，但 XML 内容保持 `wp_` 词干（改名是机械替换）；提交形态等用户批 | README 横幅已加；提交前再做一次 word/name 统一 |
| I4 | **「未决」标签过期**：12-09 评论仍向 agx 追问 prefix 与 per-surface vs per-toplevel；TASKS/T85（12-09 段）也写「等 agx 两问才开 Draft MR」；但 TASKS/UPSTREAM 第 92 行写「下一步=提交 interface XML RFC」；`archive/20261219-reports-old/wayland-public-discussion-plan-20261203.md` §1.1 引 README「RFC ⇒ 开 Draft MR」 | 两个"未决"里 **per-surface 是我方设计决定**（已由 I1 裁定），不再当阻塞项；**prefix 是维护者偏好**，按 12-03 报告走 `xx_`/`wp_` 机械改名即可，也不阻塞 Draft MR | 待更新 `TASKS/next/T85.md` / `TASKS/UPSTREAM.md` 的旧状态行（下一轮 D10 顺带；本轮只记在此） |
| I5 | **可用性方向/默认值在多份文本里各写一遍**：12-01 稿是 `capabilities` **event**（方向反了）；规范稿是 `set_availability` **request**，未上报默认 unavailable、合成器可自行用掉输入、合成器可对 unavailable 发 intent、客户端必须忽略 | 以规范稿 XML 为准；12-01 稿作废（横幅已写） | 无其它动作 |

### 1.3 已执行的本地改动（本轮唯一写面）

- `patches-userland/wayland-protocols-nav-intent-20261201/README.md`：首段插入「**已被取代（2026-12-19 核对）**」横幅
  （指向规范稿路径 + sha256 + 本报告），正文未动。
- 本报告（新件）。其余文件未动。

### 1.6 待发文本（本地草稿，**不发送**；等用户批）

若将来要改 #343 描述（对应 I1/I2），只改这一段（替换现描述第 2 段）：

```text
The shape Guido proposed on 2026-12-03 is what I would like to specify: an intent event,
`back` or `forward`, delivered to the surface the input was delivered to, plus a per-surface
availability telling the compositor whether that action would do anything. Gesture recognition
is not part of this proposal; whether a toolkit handles the touches itself, or a compositor
claims the edge and emits the event, stays policy.

If availability reports `back` as unavailable, a compositor may use that swipe for something
else, such as closing the view. Thresholds, timing, and whether a sequence is claimed at all
are also compositor policy; the protocol fixes only the event and the state. A view that spans
several surfaces reports the same availability on each of them; what a compositor does when
they disagree is unspecified.
```

（相对现文：第 2 句 toplevel → surface；第 2 段补 per-surface 跨多 surface 口径。语言保持与现描述同风格。）

---

## 2. GTK 下一步规划（本地，未外发）

### 2.1 已有本地证据

- 本机 GTK 树：`~/src/gtk10010/gtk`，GTK **4.25.2**（`meson.build:2`），HEAD `856140ec`（本地 fork 带 custom-surface 改动）。
- Wayland 后端入口就在本地：
  - `gdk/wayland/gdkdisplay-wayland.c`：registry / global 绑定与 `pointer-gestures` 等协议 include；
  - `gdk/wayland/gdksurface-wayland.c`：`GdkWaylandSurface` / `wl_surface` 生命周期（`display_server.wl_surface`）；
  - `gdk/wayland/gdkseat-wayland.c`：`wl_touch` 监听（`touch_handle_cancel` L1837，前文 L1698–1890），`wl_seat` caps 初始化 L2518；
  - `gdk/wayland/meson.build`：`proto_sources` 列表（`pointer-gestures` = unstable v1、`xdg-shell` = unstable v6；加新协议 = 一条表项）。
- GTK 核心里**没有** back/forward 导航栈：全树 `KEY_Back` 仅 `gtk/gtkaccelgroup.c:1536`；历史栈在 libadwaita
  `AdwNavigationView`（不在本机树）或 app 层（WebKitGTK/Epiphany）。
- 已有相邻事实（12-01 查重报告）：libadwaita **#1060**（嵌套导航视图 back 手势失效，客户端侧痛点佐证）。

### 2.2 要回答的两个问题（agx 要的「toolkit 挂点」）

1. **事件挂在哪一层**：GDK Wayland 后端把 `wp_navigation_intent_v1::intent` 转成什么公开 API？
   候选：A. 新 GDK event（`GDK_*`，投到 `GdkSurface`）；B. `GdkSurface`/`GdkToplevel` 上的 signal（如 `navigation-intent(action)`）；
   C. 只做私有 GDK 通道，由 GTK/libadwaita 暴露 action（如 `GtkWindow` signal / GAction）。
2. **availability 归谁**：若 per-surface，GDK 只能做「surface 级状态存储 + API（如 `gdk_surface_set_navigation_availability()`）」，
   真正状态仍由 libadwaita/APP 决定；若维护者更认 per-window，则需要 `GdkToplevel` 级 API（与 I1 的退路一致）。

### 2.3 本地步骤（建议顺序，全部不外发）

1. **挂点实证笔记**：读 `gdkdisplay-wayland.c` registry 路径 + `gdksurface-wayland.c` realize/destroy，写出 1 页
   「GTK 改动面」（预计 ≤300 行：bind global + per-surface 对象 + 信号 + 公开 API + meson 表项）；不改上游树，
   改动只在本地 fork `~/src/gtk10010` 或 `patches-userland/gtk-nav-*`。
2. **toy GTK client（治理用的「1C」）**：最小 GTK4 窗口两屏，`set_availability` 随屏切换翻转，收到 `intent` 打印/切换；
   与 phoc 原型（`patches/upstream/wayland-navigation-intent-20261129/0001-phoc-xdg-nav-v1-server-prototype.patch` 或
   `!829` 分支）对跑。先不算「可合入 GTK」，只算协议实现名额。
3. **外发草稿（写文件、不发）**：GNOME GitLab issue 草稿（gtk 或 libadwaita；先查重、别 hijack 已有 issue），正文三问：
   ① GDK 是否愿意绑定一个可选 global 并按 2.2 的 A/B/C 哪一层投递；② availability 挂 surface 还是 window（正好回答 agx
   12-03 的保留）；③ 是否应在核心 GTK 还是 libadwaita 提供。符合 `upstream-pr-etiquette` 长度硬线 + AI 披露。
4. **何时发**：等用户批准（与 #343 描述修正同一批审批，不合在一条消息里）。

---

## 3. Qt 下一步规划（本地，未外发）

### 3.1 现状（先证缺口）

- 本机**没有 Qt 源码 checkout**（`~/src` 无 qt；`/tmp/qt` 只有 20K 的 `boot-state.json`/`cfg*.json`/`proj`，与 Qt 无关）。
- 因此 Qt 规划第一步 = **取本地源码**（`qtbase` + `qtwayland`，QTBUG/gerrit 源码镜像；仅本地克隆/解包，不外发）。
- 已知（架构级，**待源码核实，本轮未读源码**）挂点候选：
  - `qtwayland/src/client/qwaylanddisplay.cpp`（registry/global）、`qwaylandwindow.cpp`（per `wl_surface`）、
    `qwaylandinputdevice.cpp`（seat/触摸）；公开面在 `QWindow` / `QPlatformWindow`；
  - 导航语义消费方：Qt Quick Controls `StackView`（push/pop 栈，对应 availability）、QtWebEngine（back/forward 历史）、
    Qt Android/TV 的返回键（Quackdoc 12-18 的按钮/TV 用例与 Qt 直接相关）；
  - 与 GTK 同两个问题：intent 投到哪层（`QWindow` 事件 vs `QPlatformWindow` 虚函数）、availability 挂 `QWindow` 还是更上层。

### 3.2 本地步骤（全部不外发）

1. **取源码 + 挂点实证**：本地解包/克隆 Qt 6.x `qtbase` + `qtwayland`，按 3.1 逐文件核实（行号级），出 1 页挂点笔记。
2. **toy Qt client（治理用的第 2 个 C）**：最小 `QWindow`（或 `StackView` 两页）实现同样两件事（availability 翻转 + intent 处理），
   与 phoc 原型对跑；不求可合入。
3. **外发草稿（写文件、不发）**：Qt Bug Tracker（QTBUG）或 QtWayland 仓库 issue 草稿，同样三问 + 说明与 Android back 语义的关系；
   先查重（QTBUG 搜索 back/navigation/Wayland）再写。
4. **何时发**：同 §2.3-4，等用户批准。

---

## 4. 顺序、判据与门禁

| 步 | 动作 | 判据 / 验收 | 外发？ |
|---|---|---|---|
| S1 | 本地口径收口（本报告；12-01 稿横幅） | 规范稿扫描rc=0；口径单一 = per-surface；旧稿有作废标记 | 否（已完成） |
| S2 | GTK 挂点实证 + 本地 toy client | 能对 phoc 原型跑通一次 intent 往返；改动面 ≤ 1 页笔记 | 否 |
| S3 | Qt 取源码 + 挂点实证 + 本地 toy client | 同上，且源码行号证到 | 否（源码获取仅本地） |
| S4 | 三个外发草稿（#343 描述修正、GTK 问询、Qt 问询） | 查重记录 + 长度硬线 + AI 披露 + `scripts/send-approval.sh --request` 用户批准 | **是，需用户批** |
| S5 | 开 `Draft:` MR（XML + meson + README） | 按 `wayland-public-discussion-plan-20261203.md` §1.4；命名 `navigation-intent-v1.xml`、目录 `staging/` 或 `experimental/` 由 prefix 裁定 | **是，需用户批** |

治理对应：`wp_` 需 3 ACK + 3 实现（1C+2S 或 2C+1S）+ 1 个 member sponsor；现状 1S（phoc 原型），S2、S3 完成 ⇒ 2C+1S。
KWin 的 Fred Funk（12-08）已主动说愿做示例实现，可在 S4 之后作为第 2 个 server（非本轮动作）。

## 5. 不外发声明

本轮未做：任何 GitLab/GNOME/Qt 的 POST/评论/MR、任何邮件（himalaya、send-email）、任何 push。仅写了 2 个本地文件：
`patches-userland/wayland-protocols-nav-intent-20261201/README.md`（横幅 1 段）、本报告。
