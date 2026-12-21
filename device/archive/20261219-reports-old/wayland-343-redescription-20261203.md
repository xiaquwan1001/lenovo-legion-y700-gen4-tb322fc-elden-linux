# wayland-protocols #343：按 guidog 二分法重考虑 + 描述精简重写（2026-12-03）

- 触发：`wayland/wayland-protocols` #343 note **3828425**（agx / Guido Günther，2026-12-03T09:59:34Z，实际 UTC；任务书里写的 17:59Z 是本地时间）+ note **3828435**（同日 10:06:46Z）
- 前置：`archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md`（RAOF 两问的技术判定；§4 那版回复**用户裁定不发**）
- 本轮性质：只读 + 只写本文件 + `out/wayland-343-20261203-links/`。**零外发**（未评论、未改 GitLab 描述、未 push），未碰设备。
- 状态：**未发**。下发前按硬线 `scripts/send-approval.sh --request` 走用户二次核对（§3 的 description 属"改 issue 描述"，同一闸）。

---

## 1. 重考虑：以 guidog 二分法重组立场

guidog 原话（note_3828435，逐字）：

> I think there's two things mixed in this issue currently:
> 1. Sending `nav-forward`, `nav-back` style events that would e.g. facilitate button style navigation as was used on Android.
> 2. Gestures expressing the same intent
> I think 1. needs compositor interaction while 2. can likely be done completely on the toolkit side. If 1. exposes enough information it would even allow compositors to enable a "close app on edge swipe when `nav-back` is no longer possible" gesture, in case a compositor wants that.

### 1.1 这个骨架把我们真正要的东西讲清楚了吗 —— 基本是，且比我们原稿清楚

| 我们要的 | guidog 二分法里的位置 | 判定 |
|---|---|---|
| `back`/`forward` intent 事件（合成器→客户端） | 条 1 明写 "needs compositor interaction" | **对上了**；且他用的名字就是 `nav-back`/`nav-forward` |
| per-toplevel 可用性状态（客户端→合成器） | 条 1 的 "exposes enough information" + "when `nav-back` is no longer possible" | **对上了但没点名**：他说的是"信息够多"这个条件，不是"必须有状态"。这是我们**需要自己补一句**的地方 |
| 手势识别/阈值/进度 | 条 2 "can likely be done completely on the toolkit side" | **对上了**；且给了我们"移出范围"的正当性 |
| fallback 语义（不可用 ⇒ 合成器可关窗） | 条 1 末句，逐字给了 "close app on edge swipe" | **对上了**，且是他主动提的，不是我们要来的 |

⇒ 结论：**重述成立**。它同时满足 agx 11-30 的 intent-only（note_3818251）、可用性（note_3818255）与 RAOF 12-03 的"手势客户端能做"，是把三方交集写成一段话的**最短形式**。

### 1.2 留下的漏洞（必须在描述里堵，否则会被再问一轮）

1. **「可用性」是规定还是可选？** guidog 只说"信息够多就行"，没说这是协议义务。若不写清"客户端**可选**上报、合成器**不得**因此拒绝投递"，会被读成"又一个必须实现的接口"（wayland-protocols 对可选性的敏感度见 #343 里 orowith2os 的首条）。→ §3 用 "availability" 一词 + "may use" 处理，且不承诺强制。
2. **「规定 vs 策略」的边界没说全**：规定 = 事件语义（一次 intent，投给拥有输入的那个 toplevel）+ 状态语义（"这个动作现在有没有用"）；策略 = 阈值/时机/是否认领触摸序列/不可用时干什么。§3 第 3 段一句封口。
3. **「手势移出范围」后，合成器为什么还要参与** —— 这是 RAOF 12-03 的原问，在新骨架下答案变成两条，**必须写出来**，否则新描述会被读成"那你就别发这个 issue 了"：
   - 机制上：合成器本来就会 `wl_touch.cancel` 认领全局手势（协议条文既有），结果无处可送；
   - 触发源上：硬件返回键 / 鼠标 back 键在任何协议里都没有导航语义，只有合成器能接。
4. **谁收事件（焦点 vs 手指下 surface）**：RAOF 12-01 已问过、已在 note_3821089 答过（"焦点是错地址"）。**新描述不重复**，沿用旧 note；这是有意的省略，不是遗漏。
5. **未被回答、且不是我们能替答的**：`nav-back` 与 `!526`（input trigger / action 注册）是否合并成一条线 —— RAOF 12-01 提过同族，guidog 没表态。**保留为缺证**（§6）。

### 1.3 一处自家不一致（本轮发现，必须记）

`patches-userland/wayland-protocols-nav-intent-20261201/wp-navigation-intent-v1.xml` 是**较新**的草案，但它把 `begin` / `update(progress)` / `end(cancelled)` **又加回来了**
（`<event name="update">` L160、`<arg name="progress">` L171），与本轮"单次 intent、删 phase"的收缩方向相反；
而旧草案 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml` 有 `phase` 枚举（L102–116）与 `phase` 参数（L152）。
⇒ **两份 XML 现在都不是"收缩后"的形状**，改法见 §5。这条不解决，贴 XML 时会被 guidog/RAOF 当场指出来。

---

## 2. 链接逐条实测（2026-12-03T10:23Z，`curl --noproxy '*'`）

现行 #343 description（description 全文见 `out/wayland-343-20261203-links/issue343-graphql-20261203.json`）只有 **3 条链接**；
相关 MR（`gitlab.gnome.org/World/Phosh/phoc!829`，我们自己的 draft）**description 里没有任何 URL**（实测正则扫 `https?://` = 空）。

| # | 链接（原样） | 不带 `-L` | 带 `-L` | 判定 |
|---|---|---|---|---|
| 1 | `https://lists.freedesktop.org/hyperkitty/list/wayland-devel@…/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/` | **200** | 200（20 264 B） | **可用**；且线程内只有 1 封 = 我方原帖（"no replies yet" 仍成立） |
| 2 | `https://gitlab.freedesktop.org/phosh/phoc/-/issues/125` | **302 → /users/sign_in** | 200（18 165 B，登录页） | **坏**（见下） |
| 3 | `https://gitlab.freedesktop.org/phosh/phoc/-/merge_requests/829` | **302 → /users/sign_in** | 200（18 165 B，登录页） | **坏**（见下） |

**"坏"的取证（不是为了下结论，是为了防误判）**：
- `GET /api/v4/projects/phosh%2Fphoc` → **404 `{"message":"404 Project Not Found"}`**（匿名 API 可读公开项目，wayland/wayland-protocols 同法 200 ⇒ 404 是项目层结论，不是权限）。
- 控制组：`https://gitlab.freedesktop.org/phosh/phoc-nonexistent-xyz/-/issues/1` 匿名访问同样是 **302 → sign_in**（18 164 B）
  ⇒ **匿名看到的 302 不能单独证明项目消失**，它与"不存在"同形；但 API 404 + guidog（登录态）实测 404 两条独立证据同向 ⇒ 结论成立。
- **这解释了 `-L` 的陷阱**：`curl -L` 对这两条会给 200（登录页），跟 11-29 那次"200 可访问"的记录很可能是同一个坑（当时多半也是 302→登录页被 `-L` 吃掉）。

**替代 URL（真实内容在 GNOME GitLab，实测 200、匿名无 redirect）**：
- issue 125：`https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125`（API 200，`state=opened`，题 `Have a back gesture to close dialogs`；`web_url` 现为 `…/-/work_items/125`，`/-/issues/125` 仍 200）
- MR 829：`https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829`（API 200，`state=opened`，题 `Draft: cursor: Add an edge swipe back gesture`）

**处置**：guidog 原话"**I don't think they're super useful**"= 授权删。原则"链接不承载论证就删" ⇒ **两条 phoc 链接直接删，不替换**
（新描述里完全不提 phoc/phosh；GNOME 侧 URL 只留在本文件 §2，便于自己复查，不进上游文本）。
实测原始输出：`out/wayland-343-20261203-links/http-codes-raw.txt`。

---

## 3. 精简重写（交付核心）：可直接粘进 GitLab 的 description

硬线自检：**178 词**（`wc -w`）/ **3 段** / 无项目符号 / 无 phosh-phoc 细节 / 无 AI 披露 / 每条论断一个链接或"协议既有行为"式不可否认事实。

```text
The compositor already has to interpret edge swipes: core Wayland lets it claim a touch stream as a global gesture (`wl_touch.cancel` in [wayland.xml](https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml)). There is nowhere to send the result. Closing the view is the only shell-side action available, and that is wrong for any client with a history of its own; a hardware back key or a mouse back button has no navigation meaning in any protocol either.

The shape Guido proposed on 2026-12-03 is what I would like to specify: an intent event, `back` or `forward`, delivered to the toplevel that owns the input, plus per-toplevel availability telling the compositor whether that action would do anything. Gesture recognition is not part of this proposal; whether a toolkit handles the touches itself, or a compositor claims the edge and emits the event, stays policy.

If availability reports `back` as unavailable, a compositor may use that swipe for something else, such as closing the view. Thresholds, timing, and whether a sequence is claimed at all are also compositor policy; the protocol fixes only the event and the state.
```

- 词数口径：`wc -w` = **178**（低于 180 硬线，留 2 词余量）。
- 唯一链接 = `wayland.xml`（`gitlab.freedesktop.org/wayland/wayland/-/blob/main/…`，实测 200）。**故意不写行号**：`#L2771`/`#L2820` 会随上游改动漂移，而 `wl_touch.cancel` 是具名 event，按名可查（本机副本行号见 §7，仅供自己引用）。
- 刻意**不复述**的三点（已在 #343 notes 里写过，重复只会让描述变长）：焦点≠手指下 surface（note_3821089）、`!526` 边界（note_3821031/3821089）、per-surface vs per-toplevel（note_3819264/3819658）。

### 这版删掉了什么（三行）

1. **`phase`**（begin/update/end/cancelled）与任何进度/时序参数 —— 只留单次 intent。
2. **"手势归协议"的整段**：边缘识别、阈值、谁认领触摸序列全部移出范围，明写归工具包或合成器策略。
3. **两条 phosh/phoc 链接**（`fdo/phosh/phoc` 已 302→登录页、API 404；guidog 说"not super useful"），以及 "prototypes in phoc and GTK" 这句承诺式尾巴。

---

## 4. 可选：一句回复 guidog（31 词，英）

> 不发也完全可以（用户对 RAOF 那条的裁定是"保持沉默"）；若发，只发这一句，不辩解、不重述技术论证。

```text
Thanks — I rewrote the description along your split: the intent event plus availability needs the compositor, gesture recognition is explicitly out of scope now. Dropped the broken phoc links too.
```

---

## 5. XML / 文件侧最小改法清单（只列清单，本轮**未改任何 XML**）

按"单次 intent + 可用性"收缩，共 **6 条**（1–2 是同一份内容的两份拷贝，必须同步；3–4 是衍生物；5 是较新草案，方向相反要回调；6 是门禁）：

| # | 文件（真身已 grep 确认） | 改动 |
|---|---|---|
| 1 | `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml` | 删 `<enum name="phase">`（L102–116）；删 `<event name="navigation_intent">` 内 `<arg name="phase" type="uint" enum="phase"/>`（L152）；把该 event 的 description（L143–151）从"begin→update→end/cancelled 序列"改写为"合成器决定这是一次 intent 时发一次" |
| 2 | `patches/upstream/wayland-navigation-intent-20261129/demo/xdg-nav-v1.xml` | 与 #1 逐字同内容（`diff -q` 无差异）⇒ 同样三处改动，否则 demo 与协议不同步 |
| 3 | `patches/upstream/wayland-navigation-intent-20261129/demo/mininav.c` | 监听器签名去掉 `phase`（L62–66），删 `XDG_NAVIGATION_V1_PHASE_END` 判定（L66），改为"收到事件即打印" |
| 4 | `patches/upstream/wayland-navigation-intent-20261129/0001-phoc-xdg-nav-v1-server-prototype.patch` | 重生成：`phase` 出现在 +120 / +170 / +468 / +483 / +596 / +609 / +611 / +614 / +669，全部随之消失 |
| 5 | `patches-userland/wayland-protocols-nav-intent-20261201/wp-navigation-intent-v1.xml` | 方向要回调：删 `<event name="update">`（L160）与其 `<arg name="progress">`（L171）；`<event name="begin">`（L146）与 `<event name="end">`（L175）二选一或合并为单个 `intent`；`end` 的 `<arg name="cancelled">`（L187）随之删（单次 intent 无回滚语义）。同步 `README.md` 的"阶段/进度"两行判定（§1 表第 4/5 行） |
| 6 | 门禁 | 改完用 `wayland-scanner` 三连（client-header / server-header / private-code）验，**不要只靠 `python3 xml.etree`**（PITFALLS：2026-12-01 就是 etree 过了、scanner 报 `destroy request should be destructor type`） |

附带（非 XML，但同轮该改）：`patches/upstream/wayland-navigation-intent-20261129/README-rfc.md` L39 / L48 / L50 三处把 `phase` 口径写成"已删"；`docker` 无关。

---

## 6. 矛盾 / 缺证

1. **两份 XML 方向相反**（§1.3）：旧草案有 `phase`、新草案有 `update(progress)`，都不等于"单次 intent"。这是仓内不一致，不是上游问题。
2. **`nav-back` vs `!526` 是否同一条线**：RAOF 12-01 说同族、guidog 未表态。若上游认为"事件 = `!526` 的 action 订阅"，我们的提案会被并进去 —— **缺证**。
3. **可用性该不该进协议**：guidog 只说"exposes enough information"，没说是协议义务。**缺证**（这也是 §3 用 "may use" 而不用 "must" 的原因）。
4. **guidog 说"MR description"**，但 #343 是 issue、我们也没有 wayland-protocols 的 MR（`authorUsername: xuqianhui` 的 MR 列表 = 空，实测）。实测坏链接确实在 **issue description** ⇒ 按 issue 描述处理，不影响结论。
5. **timeline 细节**：note 3828425 与 3828435 的 UTC 时间是 09:59:34Z / 10:06:46Z（GraphQL `createdAt`），任务书给的 17:59Z/18:06Z 是本地时区 8 小时差；description 里我只写日期（2026-12-03），避免时区争议。
6. hyperkitty 线程仍只有 1 封（我方 11-29 原帖）⇒ 描述里若保留该链接，"no replies yet" 仍准确；但新描述里**没有**保留它（不承载论证）。

---

## 7. 证据留档

`out/wayland-343-20261203-links/`
- `issue343-graphql-20261203.json` — #343 work item + description 全文 + 全部 notes（含 3828383 / 3828425 / 3828435 逐字）
- `mrs-by-author.json` — `authorUsername: "xuqianhui"` 的 wayland-protocols MR 列表（**空**）
- `mr829-gnome.json` / `mr829-description.txt` — phoc!829（GNOME 侧）元数据与描述（描述内无 URL）
- `hyperkitty-thread.html` — wayland-devel 线程页（1 封帖子，无回复）
- `http-codes-raw.txt` — §2 全部 curl 原始输出（含 `-L` / 不带 `-L` / 控制组 / API 探针）

行号（本机副本 `out/wayland-343-20261203/wayland.xml`）：`wl_touch` 接口 L2759；`<event name="down">` **L2771**（`surface` 参数 L2780）；`<event name="cancel">` **L2820**（描述行 2822–2824，逐字 "Sent if the compositor decides the touch stream is a global gesture."）。

---

## 8. 下一步（值得做的，按序）

1. **用户裁决**：§3 的 description 是否替换现行 #343 description。替换前走 `scripts/send-approval.sh --request`（改上游文本，属硬线闸）。
2. 若替换：**同时**决定 §4 那 31 词回复发不发（可只替换描述、不评论 —— guidog 的两条已不需要回）。
3. §5 的 6 条 XML 改动**先做 #5（新草案回调）再做 #1–#4**，否则会按错形状重生成 patch；改完过 `wayland-scanner` 三连再谈贴 XML。
4. `TASKS/next/T37.md` 台账需补两行（3828425 / 3828435 已读、按二分法重写、未发）—— 本轮按硬边界**未改 TASKS**。
