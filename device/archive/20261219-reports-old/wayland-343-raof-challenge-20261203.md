# wayland-protocols #343：RAOF（2026-12-03）质疑的事实、技术判定与回复草稿

- 触发：`wayland/wayland-protocols` work item **#343** note **3828383**（Christopher James Halse Rogers / `@RAOF`，2026-12-03T09:35:29Z）
- 本轮性质：**只读 + 只写本文件**。零外发（未评论、未改 GitLab、未 push）、未碰设备。
- 产物：本文件 + `out/wayland-343-20261203/`（原始 API/协议 XML 留档，见 §7）

---

## 0. 抓取方式（含一条本轮新事实）

| 面 | 命令 | rc / 结果 |
|---|---|---|
| issue 元数据 | `curl --noproxy '*' .../api/v4/projects/2891/issues/343` | 200（`state=opened`，`user_notes_count=11`，`updated_at=2026-12-03T09:35:29.259Z`） |
| notes（REST，匿名） | `.../issues/343/notes?per_page=100`（直连与走代理**各一次**） | **401 Unauthorized 两次**（`--noproxy '*'` rc 同） ⇒ 与 2026-12-01 记录一致（`archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md` §二 #6） |
| notes（**GraphQL，匿名**） | `POST https://gitlab.freedesktop.org/api/graphql`，`project(fullPath:"wayland/wayland-protocols"){workItems(iid:"343"){... WorkItemWidgetNotes}}` | **200，11 199 B，notes 全量可取** ✅ |
| 交叉面 | gnome GraphQL：`World/Phosh/phoc` work item 125、MR 829；fdo GraphQL：MR 526 | 均 200 |
| 协议条文 | fdo raw：`wayland/protocol/wayland.xml`、`stable/xdg-shell/xdg-shell.xml`、`unstable/pointer-gestures/pointer-gestures-unstable-v1.xml` | 均 200 |

> **新事实（值得记入台账）**：fdo GitLab 的 **REST notes 接口匿名 401，但 `/api/graphql` 匿名可读 notes**。
> 2026-12-01 的 `401 + Anubis 挡网页` 结论不再是死路（与 `archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md` §二 #6 的口径互补，不推翻它当时的观测）。
> 注意：`workItem(iid:)` 字段在网络里不存在，必须用 `workItems(iid:)`。

---

## 1. #343 全串时间线（description + 全部 10 条人类 note）

| # | note id | 时间（UTC） | 作者 | 要点（逐字关键句见 §2/§7 留档） |
|---|---|---|---|---|
| desc | — | 创建 2026-11-29T12:16:32Z | xuqianhui | 三个 candidate shapes：(1) 约定＝合成器发 `XF86Back`；(2) **协议**（xdg_toplevel 上的 back 提示事件）；(3) 什么都不做＝toolkit 全包。**倾向 (2)**。首段即 RAOF 引用的那句「On touchscreens, swiping in from the screen edge is the conventional "back" gesture. A compositor can claim the touch sequence so the client never sees it」 |
| 1 | 3817974 | 11-30 03:41:42 | orowith2os | 若要新协议/升级：(a) 应阈值化（像 Android）；(b) 不该绑 xdg-shell，可更通用 |
| 2 | 3818137 | 11-30 06:21:35 | xuqianhui | 「reasonable suggestion. I will reconsider it」 |
| 3 | 3818229 | 11-30 07:37:24 | xuqianhui | 两条短答：阈值化＝用 (distance, velocity, time window) 对照 Android `EDGE_SLIP/EDGE_SWIPE_THRESHOLD`；不绑 xdg-shell＝独立 global；问「只 fire 最终 intent，还是也暴露 in-progress/cancelled」 |
| 4 | 3818251 | 11-30 07:52:53 | **agx** | **手势本身不该进协议**；怎么触发是合成器的事（类比 Android 按键导航）；协议只表达 intent "go forward/backward" |
| 5 | 3818255 | 11-30 07:53:51 | **agx** | 方案 (1)「out of question」：合成器无从知道 back 此刻是否有用；`xdg-nav` 应让客户端告诉合成器「这个动作现在有没有用」 |
| 6 | 3818950 | 11-30 12:29:23 | xuqianhui | 接受：**丢掉 gesture-progress，只留 intent**；可用性做成 per-surface 状态（照 `wp_fractional_scale_v1` 形状）；承诺 ack 后写 XML |
| 7 | 3819264 | 11-30 14:08:02 | **agx** | 不确定 back 是 per-surface 而非 per-toplevel ⇒ 建议等 toolkit 维护者意见 |
| 8 | 3819658 | 11-30 14:46:13 | xuqianhui | per-toplevel 承载「能不能退」的状态、per-surface 承载事件投递；阶段照 `wp_pointer_gesture_swipe_v1`；**具体阻塞点＝toolkit 今天无法认领触摸序列**；同帖否决 keysym 路线 |
| 9 | 3821031 | 12-01 01:08:44 | **RAOF** | 与 `!526`（global input trigger / action 注册+订阅）同族；差异是流向相反（合成器广告 binding、客户端关联 action）；**问：为什么必须绑 toplevel，而不是投递给「有焦点且订阅了的客户端」？** |
| 10 | 3821089 | 12-01 01:44:09 | xuqianhui | 三点回答「焦点是错误地址」：①触摸手势空间锚定，焦点与手指下 surface 常不一致；②合成器要在手势完成前就知道能不能退（决定是否吞、是否 fallback）；③拥有栈的单位是窗口不是客户端（一客户端多 toplevel） |
| 11 | **3828383** | **12-03 09:35:29** | **RAOF（本轮触发）** | **两问**：(i) 边缘内滑「This *is* a global gesture, not associated with any particular surface」；(ii) 触摸屏上触摸与 surface 同一坐标系、客户端自己能解释 ⇒ **「Why do we need to involve the compositor here?」**；并指出与我们后续说法「不一致」 |

---

## 2. RAOF 两问逐条判定

### 问 (i)：「边缘内滑是全局手势，不与任何 surface 绑定」

**判定：语义上对，机制上错 —— 而我们 description 的那句写法确实把两者混了（这条要认）。**

- **机制（直接证据）**：`wl_touch.down` 的签名里带 `surface` 参数，注释 `summary="surface touched"`；坐标为 `surface-local x/y`
  ⇒ **触摸事件在协议层是「投给某个 wl_surface」的**，从来不是广播。
  证据：`wayland/protocol/wayland.xml`，`wl_touch.down` 在 `https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml#L2771`，
  `surface` 参数行 `#L2780`（本机副本 `out/wayland-343-20261203/wayland.xml` 行 2771/2780）。
- **语义（解释）**：「边缘内滑＝back」是**跨应用的约定**，这一层确实与具体 surface 无关；RAOF 这一点完全成立，
  也正因为如此，我们 description 首段「A compositor can claim the touch sequence…」被读成「合成器抢全局手势」——**这是我们的表述缺陷**，不是他的误读。
- **置信度：高**（机制有协议条文；语义判定属解释，但与我方 agx 已收敛的「手势归合成器、协议只传 intent」一致）。

### 问 (ii)：「触摸坐标与 surface 同坐标系 ⇒ 客户端自己能判，为什么要合成器？」

**判定：分场景 —— 对「全屏且贴边的客户端」他对；对另外四类情形机制上做不到。** 逐条给证据：

| # | 情形 | 客户端能否自己做 | 机制理由与证据 | 支持类型 |
|---|---|---|---|---|
| a | 客户端 surface 覆盖屏幕边缘（全屏视频/游戏/全屏浏览器） | **能** | 触摸降落在自己 surface 上，surface-local 坐标 + 自己尺寸 ⇒ 边缘距离可算。**这条必须承认，我们的「必须由合成器认领」在此不成立** | 直接证据（wayland.xml `wl_touch.down`）+ 推理 |
| b | 窗口化 / 平铺 / 最大化但未贴边、或有 shell 保留边 | **不能** | 手指从屏幕边缘起手时，落点是 **shell/别的窗口的 surface**，该触摸**根本不会投给这个客户端**（同上条文：事件只给被触摸的 surface）；且 Wayland **不告诉客户端自己在输出上的位置** —— `stable/xdg-shell/xdg-shell.xml` 全文里 `position` 只出现在 `xdg_positioner`/`xdg_popup`（`grep -n -i position` 命中 51/67/124/152… 无 `xdg_toplevel` 位置查询），`wl_surface` 也无位置 ⇒「距屏幕边缘多远」不可计算 | 直接证据（条文缺失 + 事件路由） |
| c | 与合成器自有手势抢同一条边 | **不能稳定** | 核心协议里**本来就有** `wl_touch.cancel`：「**Sent if the compositor decides the touch stream is a global gesture. No further events are sent to the clients from that particular gesture.**」⇒ 合成器吞「全局触摸手势」是**协议已承认的既有行为**；客户端自实现的边缘手势可能中途变 cancel，且 cancel 不携带「被谁拿走、是不是 back」 | 直接证据（`wayland.xml` `wl_touch.cancel`，`#L2820`，描述行 2822–2824） |
| d | 非触摸触发（硬件返回键、鼠标 back 键、键盘、无障碍开关设备） | **不能** | 这些没有「手指下的 surface」；键盘路由按焦点，`wl_seat` 无「back 键」语义 | 直接证据（协议无此通道）+ 解释 |
| e | OSK 弹出 / popup / IME surface 覆盖边 | **不能** | 触摸落在那层 surface 上，app 收不到；这正是我方 note 3819658「per-surface 投递」的由来 | 解释（与我方既有立场一致） |

> **补一条对我们不利但必须写的事实**：`D13` 里「lisgd 旁听 ⇒ 事件照样透传给应用（Firefox 里误滚动）」**不是协议缺口**，
> 而是**在合成器外面旁听 evdev 这个实现选择的后果**。客户端自己实现该手势时不存在这个问题；phoc 侧实现时用 `send_touch_cancel()` 也不存在
> （我方 `!829` 补丁即如此：`patches/phoc-edge-swipe-20261128/0001-cursor-Add-an-edge-swipe-back-gesture.patch:69`）。
> ⇒ **不能拿「事件不透传」当协议必要性的论据**，只能当「本机临时方案为何不够」的论据。

### RAOF 隐含的第三问：「那还需要协议吗？」

**需要，但不是我们原来写的那个协议。** 收敛后真正需要合成器的只剩两件，且**两件都不是手势**：

1. **可用性状态**（客户端→合成器）：「这个 toplevel 现在能不能退」。合成器要靠它决定**是否吞掉这次边缘手势**、以及**吞了之后 fallback 做什么**（关窗/回 overview/切应用）。这是 agx 在 note 3818255 亲口点的需求。
2. **intent 事件**（合成器→拥有输入的那个 toplevel）：「go back / go forward」。它存在的理由不是「客户端判不出手势」，而是**触发源不止触摸**（情形 d），以及**手势可能起手在客户端 surface 之外**（情形 b）。

而 **`!526` 装不下这两件**（直接证据，`out/wayland-343-20261203/wp-mr526-graphql-20261203.json`）：它的模型是
「特权侧注册 action↔trigger，任意客户端凭 token 订阅、**事件与手指下 surface 无关**、附带 `xdg_activation_v1` token 让它自己取焦点」，
即**没有锚定、没有可用性状态**。RAOF 12-01 说的「这里合成器广告 binding、客户端关联 action」正是它；这一点上**两件是互补**而不是重复——只要 `!526` 的手势 trigger 不做锚定，它就答不了「哪一个窗口的栈」。

---

## 3. 结论：**(b) 前提部分站得住 —— 把提案缩到「状态 + intent」，放弃「手势归协议」**

### 3.1 站得住的部分（不缩）
- agx 的 intent-only 口径成立：协议不带几何/阈值/进度；触发是合成器策略。
- 「可用性状态」必须存在，否则合成器无法在吞手势前判断这是不是 no-op（agx note 3818255；亦即我们本机 `phoc` 只能一刀切 `phoc_view_close()` 的病根）。
- 「事件按拥有输入的 surface 投递」成立（`wl_touch.down` 的 `surface` 参数即先例）。

### 3.2 塌掉的部分（要主动放弃，写进 issue）
1. **「合成器必须认领触摸序列，客户端因此需要被告知」这个论证** —— 塌。全屏贴边场景客户端自足（§2 情形 a）。
2. **begin/update/end 阶段** —— 既被 agx 否过（「gesture itself should not be part of the protocol」），又被 RAOF 这问再次顶到；**`xdg-nav-v1.xml` 草案里的 `phase` 字段应删**，只留单次 intent 事件。`archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md` 的 XML 需要相应改口径（本轮不改文件，只记要求）。
3. **「per-surface 投递」的理由要换**：原来的理由是「popup/IME 先吃」，站得住；但**不能再写成「因为合成器吞了序列」**。

### 3.3 收窄后的形状（一句话）
> per-toplevel 的 `availability`（客户端设） + 单次 `intent(back|forward)` 事件投给拥有输入的那个 toplevel；触发源、阈值、是否吞序列全部是合成器策略；客户端不实现也完全合法（合成器 fallback 关窗/overview）。

### 3.4 放弃了什么（明写，不含糊）
- 放弃「协议保证边缘手势一定由合成器产生」；客户端自实现全屏边缘返回**不再被视为问题**。
- 放弃「协议级手势进度」（follow-finger 动效因此只能是**合成器本地**或**客户端自己画**，不能靠协议同步）——这直接影响 `D13` 的动画目标：动画只能落在「谁认领手势谁画」，两者不能同时成立。
- 不放弃：可用性 + intent 通道（无它则 agx 的 fallback 语义与情形 b/d 无解）。

---

## 4. 可直接发的回复草稿（180 词，含披露行；英文）

> 发送前仍按项目硬线走：`scripts/send-approval.sh --request`（本文件不代发）。

```text
Something got lost between the write-up and my later notes, and you are pointing at it. The touch
does land on a surface: `wl_touch.down` carries the touched `wl_surface` and surface-local
coordinates (wayland.xml, wl_touch.down). "Global gesture" describes the convention, not the
delivery. So where a client's surface reaches the screen edge and it wants to handle the swipe, no
protocol is needed, and I am not proposing one there.

What does not work client-side: a swipe starting off the surface is never delivered (windowed or
tiled toplevels, and edges the shell already reserves); Wayland exposes no surface position on the
output, so distance-from-edge is not computable; `wl_touch.cancel` exists precisely because a
compositor may claim a stream as a global gesture, so a client-side implementation can lose the
sequence mid-way; and a hardware back key or mouse back button reaches no client at all.

So the narrowing: no gesture delivery, no phases. Only "this toplevel can go back" as state, plus
an intent event to the toplevel owning the input. Detection stays compositor policy.

Assisted-by: pi coding agent (LLM), proofread by me.
```

- 词数：**180**（`wc -w` 口径，含披露行与末尾 `---`）；正文 3 段。
- 逐条论断的出处：`wl_touch.down`（wayland.xml L2771/L2780）；`wl_touch.cancel`（L2820，描述 2822–2824）；
  xdg-shell 无 toplevel 位置（`stable/xdg-shell/xdg-shell.xml`，grep `position` 仅 positioner/popup）。
- 刻意**没有**重复已说过的三点（焦点是错地址 / !526 边界 / per-surface vs per-toplevel）——那在 note 3821089 里已经写过。

---

## 5. 对我们既有文档的冲击（只给文本，不自己改文件）

- `TASKS/dim/D13.md`「维护者裁『back 在 Linux 无概念 ⇒ 先立 Wayland 协议/工具包层』」**仍然成立**，但**下单理由要改**：
  不成立的是我们自己的「合成器必须抢序列」这条论证（RAOF 已指出），协议必要性改由「可用性 + 非触摸触发源」承载。
- `TASKS/next/T37.md`：本条上游线程需要新增一行台账（note 3828383 已回 / 未回）；若按 §4 回复，分类属技能四类的**「归属/设计前提被质疑」**，应记进 `patches-userland/upstream/review-log.md`。
- `archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md` 的 XML 草案：`phase` 字段按 §3.2 第 2 条应删（下一轮改，本轮不动）。

---

## 6. 矛盾与缺证

1. **description 与 note 口径互相打脸**（RAOF 说的「inconsistent」是真的）：description 首段说「合成器认领触摸序列」，note 3819658/3821089 却在谈 per-toplevel 状态与锚定。**这条我方认错即可，不必辩护。**
2. **agx 与 RAOF 的立场并不完全一致**：agx 要「协议让客户端告诉合成器动作是否有用」（note 3818255），RAOF 更倾向「客户端自己认手势、!526 那套 action 订阅」。两人**没有彼此回应过**；我的收窄方案同时满足二人的最小交集（intent-only + 可用性），但「可用性」是否该进协议，RAOF 尚未表态 ⇒ **缺证**。
3. **toolkit 侧（GTK/Qt）无人回话**：note 3819658 里承诺「I'll ask GTK and Qt」，本轮**未找到**任何 GTK/Qt 侧回帖证据（未查 GTK issue 面，属缺证）。
4. **phoc #125 的 2023 年倾向是 client-side**（`alicem`，2023-02-17T10:14:13Z：「I'm leaning towards doing most of it on the client side」，`out/wayland-343-20261203/phoc-125-graphql-20261203.json`）——与 RAOF 现在的说法同向，与本项目 `T35`「封装进合成器」的目标**相反**。这条冲突必须在 T35 里显式记录，不能装作没有。
5. `user_notes_count=11` vs 实际 10 条 note：差 1，未查明（可能计入 description 变更/system note 计数差异）；不影响结论。

---

## 7. 证据留档

`out/wayland-343-20261203/`
- `notes-343-graphql-20261203.json` — #343 work item + 全部 note（GraphQL 原始响应，本轮唯一可用的 notes 取法）
- `issue-343-rest-20261203.json` — issue REST 元数据（200）
- `wayland.xml` — `wayland/protocol/wayland.xml`（main）全文，`wl_touch` = 2759–2840
- `xdg-shell.xml` — `stable/xdg-shell/xdg-shell.xml`（main）全文
- `pointer-gestures-unstable-v1.xml` — `unstable/pointer-gestures/...`（main）全文（`zwp_pointer_gestures_v1` 描述明写 "**touchpad gestures**"、"gesture detected on an **indirect input device** such as a touchpad"：L29-30、L91、L154）
- `phoc-125-graphql-20261203.json` / `phoc-mr829-graphql-20261203.json` / `wp-mr526-graphql-20261203.json`

关键 URL
- #343：<https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343>；note 3828383 直链 `…/work_items/343#note_3828383`
- `wl_touch.down`：<https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml#L2771>
- `wl_touch.cancel`：<https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml#L2820>
- phoc #125：<https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125>（alicem 2023-02-17 倾向 client-side）
- `!526`：<https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/526>

---

## 8. 下一步（只列值得做的）
1. 若要发 §4 草稿：先 `scripts/send-approval.sh --request` 走用户二次核对（项目硬线），**本 agent 未发**。
2. XML 按 §3.2 收缩（删 `phase`），再在 #343 贴 — 但**先等 RAOF 对「可用性进协议」表态**，否则可能白改一版。
3. `T35` 的「封装进合成器」目标需要重写判定口径（phoc #125 2023 与 RAOF 2026 都偏 client-side）——这是**用户级裁决**，不是 agent 能定的。

---

## 6. 处置（用户 2026-12-03 18:1x 裁定）

- **§4 那版回复不发**（不逐条反驳 RAOF；保持沉默）。理由 = 用户裁定，本文件只留技术判定供后续引用。
- 同日 guidog 补了两条（note_3828425 / note_3828435）：① MR 描述里 phosh/phoc 链接 **404**、且「not super useful」；② 给了一个更干净的二分法 —— **`nav-back`/`nav-forward` 事件需要合成器**，**手势本身可以完全在工具包侧**，且事件若暴露足够信息，合成器可自行实现「`nav-back` 不再可用时边缘内滑 = 关应用」。
- ⇒ 后续动作改为「按 guidog 二分法**精简重写描述**」，见 `archive/20261219-reports-old/wayland-343-redescription-20261203.md`。
