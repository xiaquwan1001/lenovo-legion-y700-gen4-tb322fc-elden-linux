# wayland-protocols #343：本地 Draft MR 备料包（r134 lane C，2026-12-19）

- 轮次 / 任务：r134 lane C（WP343-DRAFT-MR-PREP），来源 `reports/wayland-343-reconcile-toolkit-plan-20261219.md`（§1 五处不一致与裁定、§1.6 待发修正文本、§2 下一步）与 `reports/gtk-qt-outreach-targets-20261219.md`。
- **零外发声明**：本轮**未**评论 #343、**未**改线上 issue 描述、**未** fork、**未** push、**未**发信、**未**开 MR、**未**碰设备。只做了只读 HTTP GET（`gitlab.freedesktop.org`：issue #343、`/notes`、若干 `raw/main` 仓库文件）与本地写文件。
- 写面（仅）：`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/**`、`out/wayland-343-20261219/**`、`reports/wayland-343-draft-mr-prep-20261219.md`、`reports/artifacts/r134/C/**`。未改 `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md`。
- 规范稿唯一真身 = `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（sha256 `be305b06…80ef60b`，未改）。

---

## 0. 结论（先结论）

1. **备料包落盘在 `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`**（9 个文件），
   含两份 XML：`navigation-intent-v1.xml`（= `xdg-nav-v2.xml` 字节级副本，上游文件命名惯例无前缀，接口 `wp_`）与
   `xx-navigation-intent-v1.xml`（experimental 变体：`wp_` → `xx_` 机械改名 7 行）。两份都留：报告 §1 I3 的保留口径 =
   **Path A 先走 `experimental/` + `xx_`**（GOVERNANCE §2.1.1.1/§2.3.1，两周评审），Path B `staging/` + `wp_` 只在维护者
   定命名空间后使用（同时需把免责段从 experimental 版换成 staging 版，已列出）。
2. **`wayland-scanner 1.24.0 --strict` 五模式（client-header / server-header / private-code / public-code / enum-header）
   对两份 XML 全部 rc=0、stderr=0**（产物与日志在 `out/wayland-343-20261219/`）。
3. **文本草案已备**：commit message（Subject + body + `Signed-off-by` + AI 披露句）、MR 标题/描述（1165 字符 / 24 行，
   在 1200/30 硬线内）、#343 描述修正段（按 §1.6 并核对 XML，**发现 4 处需修正**：段落替换说明自相矛盾 + 3 处措辞对齐，
   见 §4.2）。
4. **AI 披露口径现查**：wayland-protocols 仓库**没有显式 AI 政策**（`README.md` / `GOVERNANCE.md` / `MEMBERS.md` /
   MR 模板在 `main` 均无 AI/LLM 字样；无 `CONTRIBUTING.md`，raw 404）⇒ 草案按惯例在 **commit body 与 MR 描述**各写
   一句平实披露（不造 trailer）。
5. **#343 现查（只读 GET，timeout 套壳）**：`user_notes_count=20`，`/notes` 返回 21 条含 1 条 system note，末条 =
   Quackdoc `2026-12-18T21:00:47Z`，`updated_at` 同刻，state=`opened`，描述仍是 3 段（第 2 段仍写 per-toplevel）——
   与 12-19 03:0xZ 的 reconcile 报告读数**完全一致**（期间无新发言）。
6. **待改 TASKS 行只列建议文本（未改）**：`TASKS/UPSTREAM.md` 第 92 行 + `TASKS/next/T85.md` 第 8/25 行（见 §5）。

---

## 1. 包内文件清单与 sha256

目录：`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`

| 文件 | 大小 | sha256 | 说明 |
|---|---|---|---|
| `navigation-intent-v1.xml` | 8834 B | `be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b` | `xdg-nav-v2.xml` **字节级副本**（sha256 相同），文件名按上游惯例 `<stem>-v1.xml`；接口 `wp_` |
| `xx-navigation-intent-v1.xml` | 8837 B | `1a76a77b6661a5c9e34511e71f02f2b426734a8c6b5d492e98a40d620869fba5` | experimental 变体；仅 7 行 `wp_`→`xx_` 差异（`out/wayland-343-20261219/diff-wp-to-xx.txt`） |
| `README.md` | 5411 B | `c0e8e5419569b7a9775a7c82a1851f85d0ab02931449b629a5a0c4c6feefdd19` | 包说明：内容、与旧稿关系、命名方案、未发送状态 |
| `README-protocol` | 96 B | `6f7ee858254cc6d01f121c2bbc1843b4e7155b0bb12f6abcc763235ff15ef14c` | 上游协议目录必需的 `README`（`Maintainers:` 行） |
| `meson-entry.txt` | 823 B | `613c4ef385cda96b3eeeb808747e221a1a5548048ef4acf2dc4da236ec3c0d81` | `experimental_protocols` 与 `staging_protocols` 两条候选条目（仅用其一） |
| `mechanical-rename.md` | 3298 B | `681135d167509f66729a010ad7aa3f62a344f0746e539a115cb7f2a9568cf928` | `wp_`→`xx_` 逐行清单（7 行）+ 上游命名取证 + staging 免责段替换文本 |
| `commit-message.txt` | 2755 B | `fb56039b8892433be8f9f105d4a7802c9b050ffbea9ce4a2c69a4c155dd6efb5` | Subject + body（experimental subject 主用、staging 备选）+ `Signed-off-by` + AI 披露句 |
| `mr-description.md` | 1793 B | `db051eaf4ef4cc5e96acb8f281a2ae211ec358341c32f62dfd733e9458ccb2ae` | MR 标题（主/备）+ 正文（1165 字符 / 24 行）+ 请求标签 |
| `issue-343-description-amendment.md` | 7155 B | `f66502ee4852918ab490ab5bf8ad659c8575b33432eed8508f59dcf4298a8fa7` | §1.6 文本核对、4 处不一致与修法、可直接粘贴的 4 段修正版 |

`out/wayland-343-20261219/`：`scanner-run.txt`、`run-scanner.sh`（可复现）、十份 scanner 产物
（两份 × 五模式：`*.h`/`*.c`）、`xml-sha256.txt`、`package-sha256.txt`、`diff-wp-to-xx.txt`、
`issue343-read-20261219.txt`。`reports/artifacts/r134/C/` 放本包的摘录（见该目录 `summary.md`）。

---

## 2. scanner 五模式实跑结果（`wayland-scanner 1.24.0 --strict`）

命令（`out/wayland-343-20261219/run-scanner.sh` 逐字）：

```sh
wayland-scanner --strict client-header  <xml> out/...-client-header.h
wayland-scanner --strict server-header  <xml> out/...-server-header.h
wayland-scanner --strict private-code   <xml> out/...-private-code.c
wayland-scanner --strict public-code    <xml> out/...-public-code.c
wayland-scanner --strict enum-header    <xml> out/...-enum-header.h
```

| 模式 | `navigation-intent-v1.xml` | `xx-navigation-intent-v1.xml` |
|---|---|---|
| client-header | rc=0，stderr 0 B，out 14750 B | rc=0，stderr 0 B，out 14771 B |
| server-header | rc=0，stderr 0 B，out 13703 B | rc=0，stderr 0 B，out 13724 B |
| private-code | rc=0，stderr 0 B，out 2735 B | rc=0，stderr 0 B，out 2753 B |
| public-code | rc=0，stderr 0 B，out 2461 B | rc=0，stderr 0 B，out 2479 B |
| enum-header | rc=0，stderr 0 B，out 2197 B | rc=0，stderr 0 B，out 2203 B |

限制（沿用 12-03/12-08 报告，未变）：本机 scanner **1.24.0** < 上游 `-Dtests=true` 要求的 1.25.0 ⇒ 上游完整
meson 测试门仍未跑；五模式 `--strict`（= DTD 校验）全绿。产物为生成的 C 头/源，可复查。

---

## 3. 命名空间 / 文件名 / 提交形态（按 12-03 报告与现查上游）

现查上游 `main`（2026-12-19，只读 GET）：
- `staging/<name>/<name>-v1.xml`：`<protocol name="content_type_v1">` + 接口 `wp_content_type_v1`（协议名与文件名均**无**命名空间前缀）。
- `experimental/xx-zones/xx-zones-v1.xml`：`<protocol name="xx_zones_v1">` + `xx_zone_manager_v1` / `xx_zone_v1`；`xx-hotkey` 同形（目录/文件带 `xx-`，接口/protocol 带 `xx_`）。
- `meson.build` 字典 key = 目录名：`experimental_protocols` 用 `'xx-zones'` 等，`staging_protocols` 用 `'content-type'` 等；experimental 文件名拼法 `experimental/@0@/@0@-@1@.xml`。
- `GOVERNANCE.md` §2.1.1.1：experimental 用 `xx` 命名空间、不得与 `wp`/`xdg`/`ext` 有连带；§2.2.1：experimental 只需合法 XML + 提案 MR + 明确 experimental 标注；§2.3.1：experimental 自作者请求起**两周**评审（NACK/WAIT 除外）；§2.3.2：三个月无活动移除。`wp_` 需 3 成员 ACK + 3 实现 + 1 成员 sponsor（§2.2.2/§2.2.4/§2.5.2）。
- README：`Draft:` 前缀用于 RFC；commit 必须有 `Signed-off-by`；新协议目录必须带 `README`。

据此，包内给出两条路径（两份 XML 均留，等用户/维护者拍板后只投其一）：

| | Path A（保留口径，**建议**） | Path B（命名空间定在 `wp_` 时） |
|---|---|---|
| XML | `xx-navigation-intent-v1.xml` | `navigation-intent-v1.xml` |
| 上游路径 | `experimental/xx-navigation-intent/xx-navigation-intent-v1.xml` + 同目录 `README` | `staging/navigation-intent/navigation-intent-v1.xml` + 同目录 `README` |
| meson key | `'xx-navigation-intent': {'v1': []},` | `'navigation-intent': {'v1': []},` |
| 免责段 | 已是 experimental 版（"testing phase … extension"，同 `xx-zones`） | **需换** staging 版（"staging phase … protocol"，原文见 `mechanical-rename.md`） |
| MR 标题 | `Draft: experimental: add xx-navigation-intent-v1 protocol` | `Draft: staging: add navigation-intent-v1 protocol` |
| 准入 | 两周评审、无实现门槛 | 30 天 + 3 ACK + 3 实现 + sponsor |

`wp_`→`xx_` 机械改名清单（详见 `mechanical-rename.md`；两份文件 `diff -u` 仅这 7 行）：
1. L2 `<protocol name="navigation_intent_v1">` → `<protocol name="xx_navigation_intent_v1">`
2. L56 `<interface name="wp_navigation_intent_manager_v1" …>`
3. L64 destroy 描述内 `wp_navigation_intent_manager_v1`
4. L71 error 描述内 `wp_navigation_intent_manager_v1`
5. L84 `If the wl_surface already has a wp_navigation_intent_v1 object`
6. L87 `<arg … interface="wp_navigation_intent_v1"`
7. L94 `<interface name="wp_navigation_intent_v1" …>`

（源文件 6 处 `wp_navigation_intent` + 1 处 protocol name；派生文件 `wp_` 出现 0 次。）

**新发现（记录，不改 XML）**：`xdg-nav-v2.xml` 的免责段其实是 **experimental 措辞**（"testing phase … extension"），
不是 `staging/` 的（"staging phase … protocol"）。Path A 正好吻合；若走 Path B 必须换段（已列在 `mechanical-rename.md`），
否则会被上游指出声明段不匹配 phase。

---

## 4. 草案文本与 §1.6 核对

### 4.1 草案文本（文件在包内）

- `commit-message.txt`：
  - Subject（主，Path A）：`xx-navigation-intent-v1: navigation intent and availability protocol`（68 字符）；
    Subject（备，Path B）：`navigation-intent-v1: navigation intent and availability protocol`。
  - Body：3 段（问题 / 两条消息与对象模型 / 移出范围）+ 1 句 AI 披露 + `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`。
    口吻照上游近期 commit（`xx-hotkey-v1: global hotkey protocol` 式：人话、先问题后做什么、不夸张）；**无产品/机型/仓名**
    （无 `y700-elden`/`phoc`/`phosh`；不写 Android API 名）。
- `mr-description.md`：标题两种（`Draft:` 必需，README 原文 RFC ⇒ Draft）；正文 **1165 字符 / 24 行**（硬线 1200 / 30）；
  含：问题、消息签名、移出范围、状态（RFC；一个合成器原型 + 最小客户端在建）、**匿名征询 per-surface availability 与命名**（对应 agx 12-03 的保留与 12-04 未答的 prefix 问）、一句 AI 披露。请求标签 = MR 模板自动标签块。
- `issue-343-description-amendment.md`：见 4.2。

### 4.2 核对 §1.6 待发文本 vs 最终 XML：发现 4 处需修（已修，给出可直接粘贴文本）

| # | 问题 | 证据 | 修法 |
|---|---|---|---|
| A1 | §1.6 说「只改这一段（**替换现描述第 2 段**）」，但它给的文本块有 **3 段**：修订后的第 2 段 + **现第 3 段逐字** + 新的跨 surface 段。若真按「替换第 2 段」把整块贴进去，现第 3 段会被重复一次。 | 现描述（2026-12-19 只读 GET，1159 字符 / 178 词 / 3 段）与 §1.6 块（824 字符 / 134 词）逐段比对 | 改为：第 2 段换成 §1.6 的第 1 段，第 3 段保持不动，追加跨 surface 段为第 4 段（= 用 4 段全文替换现 3 段）。 |
| A2 | §1.6：「reports the same availability **on each of them**」；XML：「**should** report the same availability **for all of them**」（RFC 2119 `should`）。 | XML `set_availability` 描述末句 | 第 4 段对齐 XML 措辞（`should report … for all of them`）。 |
| A3 | §1.6：「what a compositor does **when they disagree**」；XML：「what a compositor does **with objects that disagree**」。 | 同上句 | 对齐 XML。 |
| A4 | §1.6 / 现第 3 段「may use **that swipe** for something else」；XML：「may use **the input** for its own purpose」，且顶层描述说协议两条消息都不是手势（swipe 只是触发源之一）。 | XML 顶层描述 + `set_availability` 描述 | 保留现网已发布句（§1.6 明示保留）；另记可选项「that input」即可，非一致性硬伤。 |

其余逐句对上：`intent` 事件 + `back`/`forward`（修 I2：不再有 `navigate(action)`）；「surface the input was delivered to」↔
per-surface 描述（含 toplevel/popup/IME）；`per-surface availability` ↔ `set_availability(direction, availability)` +
`enum availability { unavailable, available }`（修 I1：XML 全文无 toplevel 状态）；「compositor may use … instead」↔
「Until this request has been sent … must assume unavailable, and may use the input for its own purpose instead of sending an intent」。
修正版 4 段 = **1329 字符 / 206 词 / 7 行**（issue 硬线 1600 / 40）；词数从 178 → 206 因多了一句跨 surface，说明
180 词是 12-03 自设上限、非上游规则。若坚持 §1.6 逐字，第 4 段用 §1.6 原句即可（文件里两版都给了）。

---

## 5. 与 T85 / UPSTREAM 旧状态行不一致处的待改文本（**只列建议行，未改 TASKS/**）

依据 `reports/wayland-343-reconcile-toolkit-plan-20261219.md` §1 I4（「未决」标签过期：per-surface 已由我方裁定；
prefix 用机械改名处理，均不阻塞 Draft MR）+ 本轮备料包落盘 + #343 现查。

### 5.1 `TASKS/UPSTREAM.md` 第 92 行（现文 → 建议行）

现文（第 92 行，逐字）：

```text
| **wayland-protocols #343 / wp_navigation_intent_v1（xdg-nav）**（源 T74、T85） | 在飞 | note 3818229 2026-11-30；interface XML RFC 草案 2026-12-01 | 7 | 等对方 ack；我方下一步 = 提交 interface XML RFC ——（未排期） | `archive/20261219-reports-old/wayland-protocols-issue-20261129.md`、`archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md`、`TASKS/next/T74.md`、`TASKS/next/T85.md` |
```

不一致：① 「最新代次/日期」停在 12-01，漏 12-04 描述重写、12-08 `xdg-nav-v2.xml` 定稿、12-19 备料包与现查读数；
② 「下一动作」仍写「提交 interface XML RFC」，但 12-08 已定稿且 12-19 备料包已出，真实下一动作 = 等用户批准外发（描述修正 + Draft MR）；
③ 对象名仍写 `wp_navigation_intent_v1（xdg-nav）`，现口径 = 文件名 `navigation-intent-v1`、prefix 暂走 `xx_`。

建议行（替换第 92 行）：

```text
| **wayland-protocols #343 / navigation-intent-v1（wp_/xx_，源 T74、T85）** | 在飞 | note 3818229 2026-11-30；规范稿 xdg-nav-v2 2026-12-08（per-surface）；备料包 2026-12-19（未发）；末条 note Quackdoc 2026-12-18T21:00:47Z（20 user notes） | — | 等用户批准外发（① #343 描述修正段 ② `experimental/xx_` Draft MR，均本地备好未发）——（未排期） | `reports/wayland-343-draft-mr-prep-20261219.md`、`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`、`reports/wayland-343-reconcile-toolkit-plan-20261219.md`、`TASKS/next/T85.md` |
```

（`静默天数` 写 `—`：本行在飞但最后实投=我方 11-29 issue / 12-09 note，按台账「基线 2026-12-08」算法需台账维护者复核；
本轮不替它算。）

### 5.2 `TASKS/next/T85.md`

- 第 8 行（E1 行）现文尾句「⇒ 下一步 = 出 interface XML RFC（intent + `set_availability`，阈值留合成器）」过时。
  建议改为：
  `⇒ interface XML 已定稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（2026-12-08，per-surface；scanner 五模式绿）；Draft MR 本地备料包 2026-12-19 = `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`（未发）；余 = 用户批准后改 #343 描述 + 开 `Draft:` MR`
- 第 25 行现文：「立场不变：等 agx 两问 → 才开 Draft MR（XML 已定稿在 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`，scanner 五模式绿）。」
  建议改为：
  `- 立场（2026-12-19 reconcile 收口）：per-surface 为我方已裁定设计（不再当阻塞项）；prefix 按 12-03 报告先走 `experimental/` + `xx_`（机械改名，备料包两份 XML 均留），不再「等 agx 两问才备 Draft MR」；备料包已出，只等用户批准外发（`reports/wayland-343-reconcile-toolkit-plan-20261219.md` §1 I4、`reports/wayland-343-draft-mr-prep-20261219.md`）。`
- 建议追加一行（在第 25 行之后）：
  `- **2026-12-19（r134 lane C）**：#343 只读现查 `user_notes_count=20` / `/notes` 21 条含 1 条 system note，末条 = Quackdoc `2026-12-18T21:00:47Z`（与 reconcile 报告读数一致，无新发言）；Draft MR 备料包落盘（零外发，见 `reports/wayland-343-draft-mr-prep-20261219.md`）。`

以上仅列建议行，**未**编辑 `TASKS/**`（硬边界）。

---

## 6. #343 只读现查（时间戳对照）

- 方式：`curl` 只读 GET，`timeout -k 5 20` 套壳，PAT 取自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_FREEDESKTOP`（未回显）。
  端点：`GET /api/v4/projects/2891/issues/343` → HTTP 200（2881 B）；`GET …/issues/343/notes?per_page=100&sort=desc` → HTTP 200（28055 B）。
- 读数：`iid=343`，`state=opened`，`user_notes_count=20`，`updated_at=2026-12-18T21:00:47.603Z`；
  `/notes` 21 条（含 1 条 system note）；最新三条：Quackdoc `2026-12-18T21:00:47.587Z`、xuqianhui `2026-12-09T13:18:47.501Z`、agx `2026-12-09T09:08:34.369Z`。
- 与 `reports/wayland-343-reconcile-toolkit-plan-20261219.md`（12-19T03:0xZ 读）对照：**完全一致，无新发言**。
- 现描述：1159 字符 / 178 词 / 3 段；第 2 段仍是 og 的 per-toplevel 文字（to-be-fixed by §4 修正版）。
- 原始记录：`out/wayland-343-20261219/issue343-read-20261219.txt`。

---

## 7. AI 披露口径核查

- 只读 GET（`wayland/wayland-protocols/-/raw/main/…`，2026-12-19）：
  `README.md`（304 行）、`GOVERNANCE.md`（217 行）、`.gitlab/merge_request_templates/New protocol.md`（9 行）—— 正则
  `AI|LLM|language model|generative|Assisted-by|Co-authored|chatbot` **0 命中**；仓库顶层无 `CONTRIBUTING.md`（HTTP 404）。
- ⇒ **仓库无显式 AI 政策**。按惯例：披露写在 **commit body**（平实句子）与 **MR 描述**（一句），不造 trailer；
  若维护者后续给出政策，照其改。GTK 的「禁止 `Assisted-by:` trailer」与 libadwaita 的「禁止一切 LLM 内容」规则**不适用**于本仓（那是 GNOME 仓，见 `reports/gtk-qt-outreach-targets-20261219.md` §3）。

---

## 8. 诚实边界（没做什么 / 不能声称什么）

- **未投、未 push、未动线上 #343 描述**：包内 commit/MR 文本、§1.6 修正段都是本地文件；线上 #343 描述与 3 段现文未变；
  未 fork、未开分支、未建 MR、未评论 #343、未发任何邮件。
- **未上机、未动设备**：全部主机侧文件操作。
- **未跑上游完整测试门**：本机 `wayland-scanner 1.24.0` < 上游 `-Dtests=true` 要求 1.25.0；已跑的五模式 `--strict` 全绿，
  `-Dtests=false` meson 注册实测是 12-03 报告的结果（本轮未重跑 meson）。
- **未验证 `xx_` 变体的 DTD 之外编译**（gcc 编译是 12-08 对 `xdg-nav-v2.xml` 做过；本轮未重跑 gcc，只跑 scanner）。
- **未验证上游是否已有同题新 MR**（匿名 GET 没枚举 opened MRs；#343 notes 未变 ⇒ 未见公开讨论进展，但 MR 面未查，属缺证）。
- **命名空间 / per-surface vs per-toplevel 仍无维护者裁决**（本包只按 12-03 报告与 I1/I4 裁定口径备好两条路径，不是替维护者定）。
- Python/lxml DTD 额外校验未跑（scanner `--strict` 已内含 DTD 校验）。

---

## 9. 缺证 / 残余风险

1. **agx / 维护者对 prefix 与 per-surface 的最终表态**仍无（#343 只有 12-09 的 agx + 我方 note 与 12-18 Quackdoc 的 note），
   包里 Path A/B 与 MR 描述里「Feedback on per-surface availability and naming is welcome」就是为此留的口。
2. **PR 需要 phoc / client 链接**：MR 描述用泛称（"One compositor prototype exists"），若用户投递时可补真实链接；本例刻意不写产品名。
3. **Wayland-protocols 未来的 AI 政策未知**：本轮只读现查所得为「无」。
4. **TASKS 行建议文本未落盘**（硬边界），需下一轮或台账 owner 按 §5 应用。

---

## 10. Gate

`cd /home/xuqianhui/y700-elden && bash .pi/plans/2026-12-19-r134.gate.sh --lane c` — 实跑 **rc=0**（输出留档 `reports/artifacts/r134/C/gate-lane-c.txt`）：

```text
INFO lane c WP343-DRAFT-MR-PREP
PASS c 报告在位 21285 B
PASS c XML 在位 patches/upstream/wayland-navigation-intent-20261129/draft-20261219/navigation-intent-v1.xml
PASS c wayland-scanner --strict rc=0
PASS c 零外发声明
PASS c 含 commit/MR 文本草案
```

`reports/artifacts/r134/C/` 内另有 `summary.md`、`scanner-run.txt`、`package-sha256.txt`、`xml-sha256.txt`、
`diff-wp-to-xx.txt`、`issue343-read-20261219.txt`、`draft-README.md`。
