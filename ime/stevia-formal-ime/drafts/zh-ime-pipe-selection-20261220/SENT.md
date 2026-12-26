# SENT — stevia pipe 选词协议 issue（2026-12-20）

- 用户放行：2026-12-20「5 可以发」。
- 投递对象：`World/Phosh/stevia` issue **#131** <https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/131>
  （iid 131 / id 251754，`2026-12-20T10:50:04.841Z`，state opened）。
- 正文：`issue-draft.md`（标题 + 22 行/1468 字符）；发后 API 回读 strip 相等（1467 字符）。
- 门禁：`upstream-gate check --channel gitlab --kind issue --repo World/Phosh/stevia` ⇒ rc=0，FAIL=0，WARN=3，SKIP=0；
  receipt `receipt-stevia-issue-131.json`。
- 口径：只发 issue 等设计表态，未开 MR；补丁草稿留在本目录。

## 维护者回复（2026-12-20T11:40:03Z）

- guidog note `2972009`（stevia#131）：
  "The pipe completer is for experimentation only. Is it not meant for actual use, everything else would need a more complete protocol, see e.g. #57"
- 判读：方向被否（pipe completer 仅实验用途）；未投补丁/MR，issue 仍 opened；是否回帖/关闭留下一轮用户裁。

## 收口（2026-12-20T12:50Z）

- 用户 2026-12-20 裁「① 回帖接受并关闭 #131」。
- **issue 已由 guidog 自己关闭**：`closed_by=guidog`、`closed_at=2026-12-20T11:40:02.723Z`（早于其 note 1 秒）；我方未再开、未改 state。
- 我方回帖 note **`2972063`**（`2026-12-20T12:50:35.921Z`，`POST` 201、回读 strip 相等）：接受「pipe 仅实验用途，真需求走 #57 更完整协议」，声明不再投 pipe 草稿补丁。
- 门禁：`upstream-gate check --kind reply` ⇒ **rc=0**（FAIL=0 WARN=6）；`record` 已记（`records.tsv` 末行）。
- 草稿补丁 `0001-pipe-completer-selection.patch` 按维护者口径**不投**（留档于本目录）。
