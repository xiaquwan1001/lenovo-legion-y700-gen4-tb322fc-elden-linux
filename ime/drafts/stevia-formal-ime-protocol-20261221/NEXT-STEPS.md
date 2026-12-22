# NEXT-STEPS — 投前门禁、查重与用户裁决记录（2026-12-21；2026-12-22 已按 D2=#57 执行）

> 2026-12-22 状态：用户已裁 **不碰已关闭的 #131；只在开放的 #57 增量发言**。已投 `#57` note `2973691`，
> 未发 #131、未开新 issue/MR；详见 §5 与 `ISSUE-57-COMMENT.md`。

## 1. 用户裁决与执行

| # | 裁决项 | 选项 | 用户裁决 / 执行结果 |
|---|---|---|---|
| D1 | #131 是否再回帖 | (a) 不发（已有 note `2972063` 收尾）(b) 把 `ISSUE-REPLY-DRAFT.md` 作为后续回帖 (c) 不发 #131，直接去 #57 发设计 | **已裁：不碰已关闭的 #131**；#131 保持 closed（`updated_at=2026-12-20T12:50:35.939Z`，notes=2），未再发言 |
| D2 | 设计草案贴哪里 | (a) #57 里增量发言（维护者原话就指 #57；#57 无评论）(b) 新开 issue 并引用 #57 | **已裁 & 已执行：(a) 只在开放 #57 增量发言**；note `2973691`（2026-12-22T01:18:37.415Z），未开新件 |
| D3 | 发多少 | (a) 只发一段 ≤1200 字符的问题（先问落点/形状）(b) 附上 XML 草案与 DESIGN 全文 | **已执行 (a)**：12 行 / 737 字符短评（含披露行）；只问落点/形状/是否要看 XML 与 DESIGN，未贴全文 |
| D4 | 命名口径 | `mobi.phosh.osk.Completer1`（占位）vs 另拟 | 草案保持占位，明确写「TBD」由维护者定 |
| D5 | 是否把本目录纳入本仓边界说明 | 本仓 `README.md`「边界」现写「仅在 `zh-ime-pipe-selection-20261220/` 保留 pipe 协议草稿」；若要加一句指向本目录，需用户批（不改他人历史文件） | 暂不改 README（本任务红线：只新增目录） |
| D6 | 后续谁出码 | stevia 侧最小实现按分工归 `armlinux-phosh`（源码/构建/MR），本仓只出规格与判据 | 与 `route-plan-20261220-ime-osk.md` §3.5 一致 |

## 2. 投前门禁（2026-12-22 已逐条跑；结果见 §5）

> 以下 1–8 是 2026-12-21 的待办清单原文留档；其中「本轮未跑」等措辞指当时状态，
> 2026-12-22 的实际执行读数全部见 §5（查重/邻仓/门禁/回读/红线均已跑）。

1. **全量查重（硬门，etiquette §1.6）**：`state=all`、不限时间、同义词 ≥3 组、issue 与 MR 两边、邻近仓
   （stevia / phoc / phosh / wayland-protocols）。建议词：
   `dbus completer`、`completer`、`surrounding text`、`candidate`、`selection`、`preedit`、`commit`、
   `chinese`、`cjk`、`input method`。本轮已只读 `issues?search=completer` 与 `search=DBus`：
   命中 #57（DBus completer）、#108/#109（中文词/候选展开）、#119、#32/#28/#29/#23、#48/#38/#30；
   未跑 MR 面与邻仓全量（`upstream-context-mining.py` 属设备私仓工具，投前由用户环境执行）。
2. **落点**：stevia（IM 客户端内部 completer 契约）；不投 wayland-protocols（除非维护者要求，见 PROTOCOL §7）。
3. **长度**：回帖/描述 ≤1200 字符 / 30 行（`ISSUE-REPLY-DRAFT.md` 正文 12 行 ≈ 700 字符，合线）。
4. **AI 披露**：`Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` 已在正文末尾；
   issue/MR 均带；不写免责段落。
5. **复用**：引用现有 `PosCompleter`（`src/pos-completer.h:44-88`）、`PosInputSurface` 上下文注入
   （`pos-input-surface.c:1539-1560`）、`set_selected` 先例（`pos-input-surface.c:460`）、IMF 字段语义
   （`protocol/input-method-unstable-v2.xml`）。
6. **工具门禁**：发前跑 `upstream-gate check --channel gitlab --kind reply --repo World/Phosh/stevia`（或 issue），
   留 receipt；发后 API 回读与草稿 strip 相等；成功后追加 `SENT`/`records.tsv` 记录。
7. **红线**：新文件不含产品/机型标识（`tools/redline-check.py` 只扫 tracked 文件，新目录需另跑同规则 grep 复核；
   2026-12-22 已复核 0 命中）；不写本机路径；不改历史报告；本目录本轮只新增任务文件（按用户放行提交）。
8. **人工润色**：逐字读过、删 meta 套话、不用 `## Problem/## Root cause` 式四级标题模板。

## 3. 后续（P1 若获放行；当前等 #57 维护者回复）

- 在 `armlinux-phosh` 的 stevia 源码树跟进：新 `PosCompleterDbus` + gsettings 键 + `tests/` mock 服务；
  先 issue 表态（#57）后 MR（按 `!350` 教训：先定设计）。
- 离线判据建议（本仓可出脚本）：mock D-Bus 服务的「空格选首选上屏 / 数字选词 / 退格退音节 / 点选无尾空格 /
  超时降级不丢键 / 畸形应答忽略」六条行为，与 2026-12-20 的 pipe 离线自检（`scripts/ime-pipe-proto-selftest.sh`）
  同形态，便于对照「旧实验路线」与「正式路线」。
- 真机延迟测量（U1）需另开设备门。

## 4. 已知未证 / 残余风险

- ~~未能读到 #57 / #131 的 GitLab notes~~：2026-12-22 用只读 token 现查——#57 发前仅 2 条系统 mention note
  （0 条人工评论），发后 1 条人工 note（我方 `2973691`）；#131 notes=2（含我方 2026-12-20 note `2972063`），
  保持 closed 未动。
- 命名与形状仍可能是维护者不想要的方向（例如入树引擎 / #28 可加载模块 / #32 串联）；已用短评只问不改。
- 每键 D-Bus 往返的实际延迟无测量；本轮 `device-ctl` 不可用，**未上机，需设备窗**。
- `DESIGN.md` 源码引用已在 2026-12-22 复核：`main` 仍为 `2160702a`（与基线同 sha），29 处引用均命中
  （仅 3 处端点偏移 1–3 行，无语义漂移；见 `reports/artifacts/stevia-formal-ime-20261222/source-refs-check.json`）。
- 离线自检为等价 Python 状态机 mock，不是 stevia C 单测或真 D-Bus；`tests/` 现有 GDBus mock 范式（U5）仍未逐文件读。

## 5. 2026-12-22 执行记录（数字与证据）

### 5.1 现态与查重

- `#57`：`opened`，`labels=[helpwanted]`，`user_notes_count=0`（发前；2 条系统 note）；发后 `user_notes_count=1`（note `2973691`）。
- `#131`：`closed`（`closed_by=guidog`，`closed_at=2026-12-20T11:40:02.723Z`），未触碰。
- 全量查重（`reports/artifacts/stevia-formal-ime-20261222/dedup-stevia-57.json`）：9 组同义词
  `completer, dbus, surrounding text, candidate, selection, preedit, chinese, cjk, input method`，
  `state=all`、全历史、issue+MR+分支；stevia 去重 **97** 命中 = issue 47（20 open / 27 closed）+
  MR 50（3 open / 43 merged / 4 closed），分支命中 0；邻仓总命中 phoc **85**、phosh **291**、
  wayland-protocols **176**（相关命中 12/22/28）；未发现需另开新件的同题件，落点=贴入 `#57`（`attach:`）。

### 5.2 源码行号核对（现查 main）

- `git ls-remote` / 浅克隆 HEAD：`2160702a0e47d7f1a2090071061ba2475e5bc297`（2026-12-20T04:10:25Z），与草案基线 `2160702a` 相同。
- 29 处 `file:line` 引用全部在范围内且语义对应（`source-refs-check.json`）。轻微端点差异：
  `pos-input-surface.c:591-637`（实际函数 592-635）、`pos-completer-pipe.c:350-372`（首行 350 空白，内容 351-372）、
  `pos-input-surface.c:460`（460 为注释、`set_selected` 调用在 461）；无行为漂移，不改正文。

### 5.3 频次闸

- 手工 GitLab API（`flood-stevia.json`；`upstream-gate flood --forge gitlab` 尚未接，返回 2）：
  `my_merged_total=1`（`!348` 已合）、`prs_24h=0`、`prs_7d=1`（`!350`）、`comments_24h=0`、`comments_7d=10`
  （#131 两条 + MR 回复 4 条 + `!350` 评审线程 6 条，2026-12-15..20；`after=2026-12-10` 单页 64 事件无截断）。
  U12 PASS；残余漏项风险：事件 API 不含隐藏/系统 note，但人工评论计数与 MR 作者列表交叉一致。

### 5.4 门禁与发言

- 发前 `upstream-gate check --channel gitlab --kind reply --repo World/Phosh/stevia --issue 57 ...`：
  **rc=0，PASS=19 WARN=1 FAIL=0 SKIP=1**（WARN=U10 无 Signed-off-by；SKIP=U13 `mail-style-audit.py` 后端缺失）。
- 发后带 `--posted-body`：**rc=0，PASS=20 WARN=1 FAIL=0 SKIP=1**，U22 PASS；两次回读逐字相等。
- 发布：note **`2973691`**，POST 201，<https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57#note_2973691>；
  `record` 已写 `records.tsv`。

### 5.5 离线自检（正式协议）

- 新增 `scripts/stevia-formal-ime-proto-selftest.sh`（等价 mock；不启动 stevia / 不连真 D-Bus / 不碰设备）：
  - `--selftest`：**REQ 6/6 PASS、ROB 6/6 PASS、IDEMPOTENT PASS**，rc=0（六条：空格选首选、数字选词、退格退音节、
    点选无尾空格、超时降级不丢键、畸形应答忽略；附加 N1–N6）。
  - `--idempotent`：两次结果一致 **6/6**，rc=0；外部两次运行 `diff` 一致。
  - `--bad-injection`：注入 6 类 bug ⇒ **6/6 必红**，rc=1（如期）；`--all` rc=0。
- 未上机：当前环境无 `device-ctl`，真机延迟/真 D-Bus 需另开设备窗。
