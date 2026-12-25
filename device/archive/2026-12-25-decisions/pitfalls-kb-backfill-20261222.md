# pitfalls 统一 kb schema 回填与导入（kb-unify Y，2026-12-22）

> 任务：`kb-unify` lane Y（taskboard `t-20261222-b000c6`）。写面：`device/scripts/pitfall`、`device/pitfalls/pitfalls.db`、本报告。
> 备份：迁移前 `device/pitfalls/pitfalls.db` 复制到 `device/backup/pitfalls.db.20261222.backup`
> （sha256 `4f939bc75b97a146810bb419f67c2314ae5603ce2c283e364e9d27f82de8d896`，8,586 KiB；`device/backup/` 被 `.gitignore` 排除）。
> md 仍是真源/只读视图：未改写任何 `*pitfalls/sessions/*.md` 或 `PITFALLS-INDEX.md`。

## 0. 结论（数字）

| 项 | 读数 |
|---|---|
| `pitfalls` 条数 | **667**（`files` = 486 pitfall 正文 + 9 report 链接目标） |
| 回填字段 | `kind`/`tags`/`status`/`source_commit`/`verified_at`/`review_after`/`evidence` **667/667 非空** |
| 不可推导条数 | `source_commit=0`、`verified_at=0`、`review_after=0`（`underivable=source_commit:0,verified_at:0,review_after:0`） |
| `verified_at` 来源 | 645 条取正文首个 `YYYY-MM-DD`；**22 条正文无日期**改用该文件首次入库 commit 日期（`git log --follow --diff-filter=A --format=%cs`） |
| `source_commit` | 457 个去重 `body_path` 全部由 `git log --follow --diff-filter=A` 取最早一笔（0 缺失） |
| 过期（`review_after < 2026-12-22`） | **2** 条：`#65`、`#370`（均 `review_after=2026-09-27`）；默认查询已隐藏，`--all/--stale` 可见 |
| `pitfall check` | `OK check errors=0 pitfall_files=486 report_files=9 seqs=667 index_rows=667 index_distinct=667` |
| `pitfall query 710` | 1 hit，0.2–0.5 ms（纯 DB，不扫盘） |
| 统一库 `kb import-y700` | `total=667 imported=667 updated=0 skipped=0 no_date=0 no_source_commit=0 status_normalized=0 supersedes_linked=0 supersedes_unresolved=0` |
| 统一库核对 | `board.db` 中 `repo='y700-elden' AND kind='pitfall'` = **667** 条；必填字段缺项 0；`kb check`：`entries=667 fts=667 active=667 FAIL=0 WARN=1`（WARN=2 条过期未降级，留给 `kb expire`） |

## 1. 回填规则（可推导口径）

| 字段 | 规则 |
|---|---|
| `kind` | 固定 `pitfall` |
| `tags` | 按 `body_path` 中 `pitfalls` 之前的路径段 + `topic` 去重后逗号连接（例：`kernel/sensors/...` ⇒ `kernel,sensors`；`device/...` ⇒ `device`） |
| `status` | 默认 `active`（667/667；无存量 superseded 证据，不猜测降级） |
| `source_commit` | `git log --follow --diff-filter=A --format=%H -- <body_path>` 取最早一笔（改名/迁移可追） |
| `verified_at` | 正文首个 `YYYY-MM-DD`；无日期时回退首次入库 commit 的 `%cs` |
| `review_after` | `verified_at + 90d` |
| `evidence` | 默认为 `body_path`（可复现证据/出处指针） |
| `expires_at` | 无（不设硬过期） |

## 2. `device/scripts/pitfall` 变更

- `migrate --force`：重建时直接写入上述字段；耗时 ~9.1 s（457 路径 × git 历史并发 8 worker）。
- `backfill`（兼容旧库补列）与 `ensure_schema`：对旧 DB 幂等补列。
- `query`：默认过滤 `status='active'` 且未过 `review_after`；`--all`/`--stale` 显示旧条；所有输出纯 DB（不扫 `device/out`/`kernel/cache`）。
- `add`：要求 `--title`、`--body/--body-file`、`--evidence`、`--source-commit`（40 位 sha）、`--verified-at`、`--review-after`；写入 md（`device/pitfalls/sessions/<seq>-<slug>.md`）+ 索引行 + DB；若 `~/.pi/agent/bin/kb` 存在则委托 `kb add --repo y700-elden --kind pitfall ...` 写入统一库。
- `export-kb`：导出统一 schema JSONL（667 行，供 `kb add`/迁移重放）。
- `check`：在原文件/索引对账上新增统一字段校验（tags/status/source_commit/kind/verified_at/review_after/evidence 非空且格式合法，`review_after >= verified_at`）。

### 自测（沙箱假仓，不改本仓）

临时 git 仓（2 条旧 pitfall）实测：
`migrate --force` ⇒ `OK ... seqs=2 underivable=...0`；`check` rc=0；`add --title "test add" --evidence manual --verified-at 2026-12-22 --review-after 2027-03-22` ⇒ `seq=3` 落 md+索引+DB，`query 3` 1 hit，`check` rc=0；
注入坏编号（把 `#3` 改成 `#2`）⇒ `check` rc=1（重复正文编号 + DB 编号消失）。真实库 `pitfall check` rc=0，回滚可用备份。

## 3. 统一库导入实测

```sh
~/.pi/agent/bin/kb import-y700 --db ~/y700-elden/device/pitfalls/pitfalls.db
# import-y700: source=... total=667 imported=667 updated=0 skipped=0 no_date=0
#   no_source_commit=0 status_normalized=0 supersedes_linked=0 supersedes_unresolved=0
~/.pi/agent/bin/kb check
# kb check: entries=667 fts=667 active=667 FAIL=0 WARN=1
#   WARN 过期未降级 active=2 条（跑 `kb expire` 降级）：ids=[5, 103]
```

## 4. shipcheck 接线

- 在 `~/.pi/agent/bin/shipcheck`（真件 `~/cross-project-gate/bin/shipcheck`）新增通用 `pitfall-check` 项：仓库若同时有 `device/scripts/pitfall` 与 `device/pitfalls/pitfalls.db`，收尾时自动跑 `python3 device/scripts/pitfall check`（rc=0 ⇒ OK，否则 FAIL）；`shipcheck --selftest` 13/13 仍过。
- 实测 `shipcheck ~/y700-elden --json` 行：`OK pitfall-check OK check errors=0 pitfall_files=486 report_files=9 seqs=667 index_rows=667 index_distinct=667 schema=...`（其余 FAIL 仅是本次提交前 git-dirty）。
- 统一库查询抽测：`kb query --repo y700-elden --all 710` 命中 2 条（`#429`/`#597` 含正文 710）；`kb query --repo y700-elden "相机 AE"` 命中 `#1`。

## 5. 诚实边界

- 667 条 `status` 全为 `active`（存量无已证实的 superseded/expired 标记）；2 条已过 `review_after`，由统一库 `kb expire` 降级，不在本 lane 擅自改状态。
- `source_commit` 取的是文件首次入库 commit，不等于该踩坑发生时的内核/系统 commit；`evidence` 缺省为文件路径。
- 沙箱假仓 `add` 未测 kb 委托分支（本机 `kb` 已就绪，真实库未新造 pitfall 以保持 667 条对账）。
