# #944 Mailman 非订阅信延迟审核放行：列表补投副本 = **新 UID + 旧 Date + 同 Message-ID**，按 Date 分诊会漏

- **场景**：Marco Giunta 12-10 17:40+0100 的信（`SN6PR19MB230366BD51EE222BE992EB45FC542@SN6PR19MB2303.namprd19.prod.outlook.com`）本已直投到 USTC INBOX（UID 12493，INTERNALDATE 11-Dec 00:40:37 +0800）；ALSA `alsa-devel` 因 `X-Mailman-Rule-Hits: nonmember-moderation` 押了 6 天，`X-Mailman-Approved-At: Wed, 16 Dec 2026 17:01:09 +0000`（CST 12-17 01:01）放行后列表补投一份（UID 14650，INTERNALDATE 17-Dec 01:02:21 +0800）。同时 UID 14649 是 12-10 10:57 那封的同类补投副本。
- **判据/症状**：`mailctl.py inbox` 文本日期列是信头 `Date:`（显示 `Thu, 10 Dec`），补投副本看起来像旧信重复；如果只看 Date/主题排序会把它当陈旧重复信丢掉（`search` 旧默认只搜 subject，`search marco_giunta` 也返回 0）。真正的新到信号是 UID 增量 + INTERNALDATE，不是 Date 头。
- **修法（2026-12-17）**：`scripts/mailctl.py` ① 列表 fetch 加 `INTERNALDATE`，文本行尾追加 `|arrival=<INTERNALDATE>`、`--json` 带 `internaldate`；② 同 mailbox+Message-ID 多份且 arrival−Date>1 天 ⇒ 标 `delayed_copy` 并打 stderr `[warn] 延迟补投副本`；③ `search --field` 默认 `subject`→`any`（覆盖 subject+from）。selftest 26/26（含反样本 7：延迟补投只标补投那封；NEG：正常到达不标）。
- **账**：`scripts/mailctl.py`（`annotate_delayed_dups`）；`out/mail-r75/SENT-marco-regression.md`（该旧信 12-11 已回，r75 结论：trigger 拆分点等价、无需补丁）。
