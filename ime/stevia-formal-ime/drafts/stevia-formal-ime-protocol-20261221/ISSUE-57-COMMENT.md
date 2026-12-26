# stevia #57 增量短评（已发，2026-12-22）

- 目标：`World/Phosh/stevia` issue **#57**「Add a "DBus" completer」（open，`helpwanted`，guidog，2025-05-02）。
- 用户裁决：**不碰已关闭的 #131；只在开放的 #57 上增量发言**（D2=#57）。
- 发布结果：`note 2973691` <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57#note_2973691>
  - `created_at`：`2026-12-22T01:18:37.415Z`，author `xuqianhui1001`，POST HTTP 201。
  - 长度：**12 行 / 737 字符**（含披露行，≤1200 字符/30 行；回复硬线 22 行）。
  - 回读：API POST 响应 body 与逐条 GET 回读均与草稿**逐字相等**（`exact_equal=true`）。
- 门禁：
  - 发前：`upstream-gate check --channel gitlab --kind reply --repo World/Phosh/stevia --issue 57 ...`
    ⇒ **rc=0，FAIL=0，WARN=1，SKIP=1**；receipt
    `reports/artifacts/stevia-formal-ime-20261222/receipt-stevia-57-reply.json`
    （`draft_sha256=1c64856eced3d186040708d941566cb4b3563e64c1e062e7dc131cc9aa5b5730`）。
  - 发后带 `--posted-body` 回读复核 ⇒ **rc=0，FAIL=0，WARN=1（U10 无 Signed-off-by），SKIP=1（U13 后端缺失），U22 PASS**；
    receipt `receipt-stevia-57-reply-readback.json`。
  - 台账：`upstream-gate record` 已记（`records.tsv` 末行，URL 同上）。
- 口径：只问「#57 是否合适的落点 / 请求-应答形状（serial/handled/a{sv}）是否可接受 / 要不要贴 XML 与 DESIGN 全文」；
  未贴设计全文、未开 MR、未在 #131 发言。

## 正文（逐字，已发）

```
Following the pointer from #131, a design sketch for a stevia D-Bus completer
backend: one service behind the existing PosCompleter vtable
(src/pos-completer.h:42), with GetCapabilities, SetContext,
SetSurroundingText, Process, Select and Reset. Process is request/reply
(serial, symbol, preedit -> handled, a{sv} result) and reuses the
input-method-v2 surrounding text/context fields
(protocol/input-method-unstable-v2.xml:111) and its 4000-byte limits. No new
Wayland protocol; pipe and uim stay untouched.

Before any code: is #57 the right place for this, and is that request/reply
shape what you would accept? I can post the draft XML and DESIGN here if useful.
Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

## 证据文件

- 草稿/回读：`reports/artifacts/stevia-formal-ime-20261222/{comment-57-body.txt,posted-body.txt,readback-body.txt}`
- 发后记录：`reports/artifacts/stevia-formal-ime-20261222/{post-record.json,post-57-response.json,after-post-57.json}`
- 门禁 evidence：`ug-probe-stevia.json`、`dedup-stevia-57.json`、`flood-stevia.json`、`prefs-stevia.json`
