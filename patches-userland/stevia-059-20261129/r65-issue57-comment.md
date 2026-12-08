# #57 评论稿（r65 草案，**未投递**）

> 收件面 = <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57>（`Add a "DBus" completer`，open，label `helpwanted`）。
> 形态 = **评论**，不是补丁：见 `reports/stevia-draft-r65-20261208.md` §2.3（协议形状属上游设计决定，本 lane 不出假补丁）。
> 长度自检（正文段，现查）：`wc -m` = **1185**（≤1200）、`wc -l` = **20**（≤30）；首句 = 现状 + 为什么不是引擎问题。
> 引用行号 = 上游 `main`（`22f8c670`，2026-12-08 现查），非 v0.59.0。

---

## 正文（可直接粘贴；发送前需用户逐字润色）

I use the pipe completer with an external Chinese engine, and the gap behind
#108/#109 sits in the protocol, not in the engine: `PosCompleter` already has
optional `set_surrounding_text()` and `set_selected()` (`src/pos-completer.h:50`
and `:70`), but the pipe completer implements only `get_name`, `feed_symbol`,
`get_preedit` and `set_preedit` (`src/completers/pos-completer-pipe.c:380-383`).
So a pipe engine never sees the text around the cursor, and it cannot suppress
the trailing space added in `on_completion_selected()`
(`src/pos-input-surface.c:457`).

For an engine that shows up as three missing behaviours: syllable-wise
backspace (only whole-preedit deletion today), commit without a trailing
space, and context-sensitive candidates/punctuation.

Would you prefer that I start by wiring those two vfuncs into the pipe
completer — the helper gets the surrounding text on stdin, unchanged CLI for
engines that ignore it, ~25 lines — or should this wait for the DBus completer
described here? If pipe is the right first step I'll send the MR; the same
engine can then be used to exercise the DBus one.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.

---

## 投前自查（技能 `upstream-pr-etiquette` §1 五问 + §1.6 查重）

| 项 | 答案 |
|---|---|
| 落点 | 协议层在 stevia（`PosCompleter` 接口 + pipe completer 实现）；不是 phosh/phoc/p-m-s（`--find "completer,dbus completer,osk completer"` 在 `World/Phosh/phosh` 命中 0 条同题件，见报告 §1）。 |
| 为什么需要 | 中文词级候选/无尾随空格回填/音节退格三项，pipe 协议层拿不到上下文（#108/#109 是同一缺口的用户可见症状）。 |
| 复用了什么 | `pos_completer_set_surrounding_text()` 已在 `src/pos-input-surface.c:1558` 被调用；接口 vfunc 已存在 ⇒ 只补实现，不新造 API。 |
| 长度 | 1185 字符 / 20 行（门限 1200 / 30，`wc -m` + `wc -l` 现跑）。 |
| 人工过一遍 | 待用户润色；只问一个决定（pipe 先补 vs 等 DBus）。 |
| 查重（#802 硬门） | `--find "completer,pipe,loadable module,dbus completer,surrounding text"`，`state=all`、不限时间，命中 56 件；同题件 = #57 本身（open，`helpwanted`，无 MR 在实现）⇒ 去 #57 增量发言，**不开新 issue**。 |
