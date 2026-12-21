# T84/T85 上游判定：该不该发、发到哪（含查重）— 2026-12-01/03

> 只读 + 只写本文件；未发任何邮件/issue/MR；未 commit；未动 `TASKS/`、`INDEX.md`。
> 实查时间：2026-12-01T12:27Z（UTC，下同）。工具 = `curl --noproxy '*'` 打 GitLab API v4（fd.o 与 gitlab.gnome.org 均如此）。
> 注：本报告路径以子代理产物路径为准（任务文本里的 `archive/20261219-reports-old/t84-t85-upstream-verdict-20261201.md` 由父会话决定是否落盘）。

## 一、查重表（URL + HTTP 码 + 时间）

### 1. phosh（World/Phosh/phosh，项目 id 16747）— issues，`state=all`、不限时间、匿名列表 API 带 `search=`

| # | 检索词 | URL（HTTP 200） | 命中要点 |
|---|---|---|---|
| 1 | `rotation` | `https://gitlab.gnome.org/api/v4/projects/16747/issues?search=rotation&state=all&per_page=100` 200，53 条 | 无 rotate-suggestion 实现；#1165（open，2025-01-03）**仍是唯一同题需求件**；新增一条相关 bug：**#1320**（open，2026-03-21，传感器热插拔后 autorotation 不出现） |
| 2 | `rotate` | 同上 `search=rotate` 200，53 条 | 同上；无新实现 MR |
| 3 | `suggest` | `search=suggest` 200，49 条 | 无 rotate-suggestion；无 suggested-transform |
| 4 | `auto-rotate` | `search=auto-rotate` 200，4 条 | #1320 / #1236 / #1235 / #554，均为 bug 或快捷设置图标，非建议按钮 |
| 5 | `rotate button` | `search=rotate%20button` 200，15 条 | **#1165 `Feature Request: Add a Rotate Button in Phosh Mobile Shell`（open，1 note，updated 2026-03-24）**——直接实查单件：`/api/v4/projects/16747/issues/1165` 200，`state=opened`、`user_notes_count=1` |
| 6 | `orientation suggestion` | 200，1 条 | #762 Lockscreen Rotation（closed 2022），非同题 |

- phosh MR（`/merge_requests?search=…&state=all`，均 HTTP 200）：`rotation` 29 条、`rotate` 12 条、`suggest` 25 条、`auto-rotate` 0 条——**无任何 rotate-suggestion / suggested-transform 实现**；最接近的仍是 !838（merged 2021-06-24，锁定时不 claim accel，即我们要绕的省电分支）与 !1009（closed 2022，`Draft: WIP Back button`，back 主题非旋转）。
- **结论：phosh 侧无撞车，#1165 是现成需求锚点且至今无人认领实现。**

### 2. phoc（World/Phosh/phoc，项目 id 16763）

| # | 件 | URL（HTTP） | 现状（2026-12-01T12:28Z） |
|---|---|---|---|
| 1 | phoc #125 | `/api/v4/projects/16763/issues/125` **200** | `opened`，2020-04-09 开，updated 2026-11-28T09:42Z（= 我方建 !829 那天），`user_notes_count=13`（与 comm-track 11-30 读数一致，无新 note） |
| 2 | phoc !829 | 单件端点 `/merge_requests/829` 匿名 **406**（两次，`Accept: application/json` 亦然）——如实记；改走列表 API `?search=navigation` **200** 拿到 | `opened` + `draft_status`（draft），2026-11-28T09:42Z 创建，**无维护者评审**（comm-track 11-30：2 notes、零回复）；保持 hold（等协议层） |
| 3 | phoc 搜 `xdg-nav` / `xdg_nav` | issues+MRs `search=…` 各 **200** | **0 命中**（无任何 issue/MR 用这两个词） |
| 4 | phoc 搜 `navigation` / `nav` | 各 **200** | MR 仅 !829（我方 draft）+ 无关项（!204、!820、!809、!280）；issues 0 命中 |

- **结论：phoc 侧无撞车；!829 是唯一在场件且就是我方自己的 draft。**

### 3. fd.o wayland-protocols #343（项目 `wayland%2Fwayland-protocols`）

| # | 查询 | URL（HTTP） | 读数 |
|---|---|---|---|
| 1 | issue 单件 | `/api/v4/projects/wayland%2Fwayland-protocols/issues/343` **200**（2026-12-01T12:29Z） | `opened`；`user_notes_count = 10`（11-30 comm-track 读数为 **6** ⇒ **+4 条新 note**）；`updated_at = 2026-12-01T01:44:09.435Z` |
| 2 | notes 明细 | `/issues/343/notes?sort=desc&per_page=10` **匿名 401**（fd.o notes 端点登录墙）——如实记；网页版被 **Anubis 反爬**（无头 Firefox 两轮均停在 "Making sure you're not a bot!"，未破） | **新增 4 条 note 的作者与内容本匿名通道读不到**。可锚定的时间线：updated_at 2026-12-01T01:44:09Z 与 `archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md` 记的「我方末条 12-01T01:44Z」吻合 ⇒ **最后一条活动仍是我方自己的 note，之后无新回复**；4 条新 note 落在 11-30T12:29Z～12-01T01:44Z 之间，作者待人工登录后核（comm-track 已录 wayland-devel 侧同窗口有 Guido 10522/4934/4937 与 orowith2os 4915 各信）。留档见 `reports/comm-track-20261130-p.md` §2/§5 |
| 3 | wp MR 搜 `nav` / `navigation` | `/merge_requests?search=nav`、`search=navigation` 各 **200** | **无 navigation/back 意图类 MR**（`nav` 命中的 "NaveenKumar/content-frame-rate" 等均为词面误中） |
| 4 | wp MR 搜 `back` / `gesture` | 各 **200** | `back` 55 条全是词面误中（background 等）；`gesture` 相关仅 pointer-gestures 修正（!470/!482/!332，merged）与 **!526**（rancell，global input triggers，2026-07-29 open，README-rfc 已判装不下 back 目标/状态）与 !229（carlosg wm-gestures，2023，WM 层非导航意图）。**无撞车** |
| 5 | wp issues 搜 `navigation` / `back gesture` | 各 **200** | 仅 #343 自身 + #289（权限管理，非同题） |

- **结论：协议层无同题 MR/issue；#343 自我方 12-01T01:44Z note 后无新回复，但中间多出的 4 条 note 内容未读——投递前必须先读（阻塞项）。**

## 二、三个判定

### (a) phosh rotate-suggestion 状态机 + 按钮 → **② 在 #1165 增量跟帖问路（不开新 issue、不直接投 MR）**
理由：① 查重命中同题老件 #1165（open、无人实现），技能 §1.6 硬门 = 命中同题件就去老件增量发言，开新件大概率吃 "See #1165" 秒关（p-m-s#143 前车之鉴）；② 不直接投 MR 的硬伤：`rotation_suggestions_enabled` 还是编译期常量（无 gsettings 键）、无真机截图/全量构建、对 !838 的第三态回改需要先给一句理由——这些正是 guidog 一贯的三连问。三句式草稿见 §三-A。
重开为 MR 的条件：#1165 内维护者（guidog）认可方向 + gsettings 键补上 + 真机四步验收有截图。

### (b) phoc `xdg-nav` 服务端原型 → **③ 不发（备料保持本地）**
理由：① phoc!829 是我方自己的 draft 且已明确 hold「等协议层」——服务端原型是 !829 的替代实现路径，协议形状（per-surface? kind 枚举? availability 模型?）未获 agx ack 前发 phoc 代码 = 押注一个可能被改的形状，#343 note_3819264 已问过 per-toplevel 与 per-surface 之争；② phoc 查重 0 同题件 = 不存在「去既有件补充」的入口，发新 MR 只会撞「先问后写」规矩（phoc!829 11-28 教训：依赖新语义的功能先到协议层立概念）。
**重开条件（任一）**：agx 在 #343 明确 ack XML 形状；或 !829 被要求改造成 xdg-nav 事件版（届时以 !829 增量 push 形式发，不开新 MR）。在那之前原型只作 wayland-devel 邮件里「可运行原型承诺」的私有证据，不贴 phoc 仓。

### (c) `xdg-nav` 协议本体（fd.o）→ **② 先确认再发：在 #343 内读新 note + 增量跟帖（不开新 MR、不单独发 issue、不投 wayland-devel 新邮件）**
理由：① 查重无撞车（wp MR/issue 双侧均无 nav/back/gesture 同题件）；② 但 #343 在我方 12-29Z（"may I write the XML after your ack?"）与 12-01T01:44Z 两条之间多了 4 条内容未知的 note——如果其中有 agx 的 ack 或反驳，直接决定 XML 投不投、怎么投；匿名通道读不到（notes API 401 + Anubis 拦网页），**这 4 条未读之前任何投递都是盲发**；③ 我方已承诺 ack 后才写 XML，单方面先发 XML 会自食承诺。
动作：人工登录读 #343 全部 10 条 note → 若 agx 已 ack：按 README-rfc 投递包（#343 内贴 XML + ≤600 词动机 + 原型承诺，wayland-devel 回 Guido 10522，In-Reply-To）；若 agx 追问/反驳：增量答复；若无 ack：保持等待并每 3 天复查一次 note 数。

## 三、草稿（判定②的两份；判定③无文本可发）

长度自查（脚本实测）：A = 1057 字符/18 行；B = 957 字符/18 行（均 ≤ 技能硬线 1200 字符/30 行）。

### A. 贴到 phosh #1165 的增量跟帖（不开新件）

```text
I'd like to work on this: a rotation suggestion à la Android — when auto-rotate
is locked and the device is tilted ≥40° for ~300 ms, a small button appears in a
screen corner and rotates on tap. I have a working prototype (pure state machine
+ PhoshLayerSurface button, no timers in the UI) and can post an MR.

Before writing code I wanted to ask: is phosh the right place for the button and
the suggestion state machine, or should parts of it live elsewhere
(phosh-mobile-settings / iio-sensor-proxy)? I'd put the decision logic in
PhoshRotationManager (new read-only "suggested-transform" property, fed from the
accelerometer already claimed there) and the button in a new PhoshLayerSurface.

Two things I'd like your take on: re-enabling the accelerometer while orientation
is locked (undoing part of !838, like AOSP's needSensorRunningLp) — acceptable?
And should the suggestion be switchable via a gsettings key?

Assisted-by: pi coding agent (LLM) — text drafted with AI assistance, reviewed
and will be maintained by me; code fully human-auditable.
```

证据链接（公开可读，不引本仓报告）：#1165 本身、phosh !838（merged 2021-06-24）、AOSP `needSensorRunningLp`（androidx frameworks base `PhoneWindowManager`）。AI 披露口径 = 技能 §4 五条（commit + MR 描述各一行 `Assisted-by:`，本条先按 issue 文本口径）。

### B. 贴到 wayland-protocols #343 的增量跟帖（不开新 MR；前提 = 先人工读完新增 4 条 note 且其中无竞争提案/无反驳）

```text
Following up on my note from Dec 1 (intent-only, no gesture geometry in the
protocol). The split we converged on — compositor policy decides the gesture,
the protocol only carries back/forward intent plus client-reported
availability — is what I'll write up.

Concretely I plan an `xdg_nav_v1` staging protocol: per-surface object via
`get_navigation(xdg_surface)` (fractional-scale shape), client sets
availability, compositor sends `navigation_intent(kind: back|forward,
phase: begin|update|end|cancelled)` following the pointer-gestures event
cycle. Not tied to xdg-shell, no keysym injection, no threshold parameters —
per your note_3818251/3818229.

If that shape is fine with you I'll post the XML here and on wayland-devel
(in-reply-to your mail), together with a running phoc prototype based on
!829. If you'd rather see a different object shape first, say the word.

Assisted-by: pi coding agent (LLM) — drafted with AI assistance, reviewed by me.
```

证据链接：#343 自身 note_3818251 / note_3818229 / note_3818950（agx 原话锚点）、phoc !829（原型承诺实体）、wayland-devel Guido 10522（回信 In-Reply-To 目标，MID 以 `out/` 报备时落档）。

## 四、投前还缺什么

1. **#343 新增 4 条 note 的内容（阻塞 (c)，也间接阻塞 (b) 重开）**：匿名 401 + Anubis，需人工登录 fd.o 网页读全 10 条；读后按 §二-c 分支行动。
2. **gsettings 键**（`rotation-suggestions-enabled` 等）：T84 第一步遗留，MR 前必补（草稿 A 里已向维护者抛出这个问题，答案回来前补齐即可）。
3. **真机四步验收 + `grim` 截图**（T84 报告 §4）：MR 证据面；QEMU 判不了 layer-shell 真实定位与触觉。
4. **phoc layer-surface 定位坐标系**（native vs post-transform）：读 phoc `layer_surface` arrange 代码，决定 `anchor_for` 是否简化——发 MR 前要在描述里讲清，不能留「未证」。
5. **全量构建绿**：phosh meson 卡缺 dev 包（libecal-2.0 等）；phoc 0.59~rc1 卡 vendored wlroots text-input-v3 API 不匹配——上游投递的 CI 前必须本地全绿或换正确 pin。
6. **!838 第三态回改的一句话论据**（AOSP `needSensorRunningLp` 对齐）：已写进草稿 A，投 MR 时复用。
7. **图标确认**：`object-rotate-right-symbolic` 是否在 phosh 图标集内（T84 待查项 4）。

## 五、残余风险

- #343 那 4 条未读 note 可能含竞争提案（届时 (c) 改判③，回 #343 说明等待）——这是本次判定最大的不确定源。
- phosh 单件 MR 端点匿名 406 / fd.o notes 401 均为平台登录墙，非数据缺失，已如实记录；phoc !829 细节经列表 API 交叉验证。
- 本报告实查时间 2026-12-01T12:27–12:31Z，之后的新活动不覆盖。
