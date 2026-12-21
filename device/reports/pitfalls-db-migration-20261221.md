# pitfall 改数据库管理：立项取证（2026-12-21）

> 用户 2026-12-21 指示：「类似 `grep -rln "#710" --exclude-dir=cache --exclude-dir=.git .` 的命令输出很慢，后期可能会把 pitfall 改为数据库管理模式，今天先取证立项」。
> 本文只取证 + 立项，不改现有 pitfall 存储与索引。

## 1. 现态读数（2026-12-21 实测）

| 项 | 读数 | 命令/出处 |
|---|---|---|
| 仓库总大小 | 139 G | `du -sh .` |
| 其中 `device/out` | 54 G | `du -sh device/out` |
| 其中 `kernel/cache` | 60 G | `du -sh kernel/cache` |
| 其中 `.git` | 2.7 G | `du -sh .git` |
| pitfalls 目录 | 20 个 `<topic>/pitfalls`（不含 cache/out） | `find . -maxdepth 3 -name pitfalls -type d ...` |
| pitfall 正文 md | 486 份（`*pitfalls/sessions/*.md`），合计 1,733,896 B（均值 3,568 B） | 见 §3 命令 |
| 总索引 `device/pitfalls/PITFALLS-INDEX.md` | 763 行，出现 667 个不同 `#NNN` | `wc -l` + `grep -rhoE` |
| 最大编号 | `#950`（正文在 `kernel/dts/pitfalls/sessions/`） | 全 pitfalls 目录 grep `^# #[0-9]+` |

## 2. 慢在哪（实测计时）

| 命令 | 耗时 | 备注 |
|---|---|---|
| `grep -rln "#710" --exclude-dir=cache --exclude-dir=.git .` | **2m20.4s**（real），`head -3` 提前截断仍不可救（grep 先全扫） | 只排除了 `cache` 与 `.git`，**没排除 `device/out`（54 G）**；且 grep 无索引 |
| `find . -name "950-*" -not -path "*/cache/*"` | 1.83 s | 仍扫 54 G `device/out` 的目录项 |
| `find . -path "*pitfalls/sessions/*.md" -not -path "./kernel/cache/*" -not -path "./device/out/*"` | 1.90 s | 排除 out 后可接受，但每次全扫 |
| 同口径 `*.md` 计数 | 1.97 s | — |

结论：**耗时主因是仓库内 54 G+ 非源产物目录被无索引全文 grep/遍历**；pitfall 本身只有 ~1.7 MB、486 份，规模不是瓶颈，但编号/索引靠手维，已出现结构债：

- 索引里 `#950` 链接写 `sessions/950-...`（`device/pitfalls/sessions/` 下无此文件，正文在 `kernel/dts/pitfalls/sessions/`）⇒ 分仓后路径已半漂移；
- 编号唯一性靠「新增取最大号 +1」的人工约定，无机器校验；
- 查询只能 grep 全仓，按编号/主题/日期/状态/标签无法结构化过滤。

## 3. 复现命令

```sh
cd ~/y700-elden
time grep -rln "#710" --exclude-dir=cache --exclude-dir=.git . | head -3
du -sh device/out kernel/cache .git
find . -path "*pitfalls/sessions/*.md" -not -path "./kernel/cache/*" -not -path "./device/out/*" -printf "%s\n" | awk '{s+=$1;n++} END{print n, s, s/n}'
wc -l device/pitfalls/PITFALLS-INDEX.md
grep -rhoE "#[0-9]{3}" device/pitfalls/PITFALLS-INDEX.md | sort -u | wc -l
```

## 4. 立项建议（不改今天既有存储）

**目标**：pitfall 查询/增补走结构化入口，不再全仓 grep；索引由数据库生成，路径/编号唯一性可机检。

| 项 | 建议 |
|---|---|
| 存储 | SQLite 单文件（`device/pitfalls/pitfalls.db`，文本可 diff 的导出可另存），表 `pitfalls(id INTEGER PK, seq TEXT UNIQUE, title, date, topic, body_path, body, tags, status, supersedes, source_commit)` |
| 入口 | `pitfall` CLI：`query <kw>`（FTS5/编号/主题/日期/状态）、`add`（自动取号 + 必填日期/出处）、`check`（编号唯一、索引/正文对账、路径存在） |
| 机检 | `pitfall check` 接 `shipcheck`；坏编号/断链/重复必红；从 DB 生成 `PITFALLS-INDEX.md`（兼容旧 `#NNN` 链接） |
| 迁移 | 一次性脚本扫 486 份 md + 索引，抽 `#NNN`/标题/日期/topic/正文，`seq` 冲突显式报错不猜；保留 md 原文为 body 真源（DB 只做索引）以降低风险 |
| 验收 | ① `pitfall query 710` 命中 1 条且 <100 ms；② `pitfall check` 对现库 0 红；③ 注入重复 `#NNN`/断链必红；④ 迁移前后 486 条全量计数对账；⑤ 查询不触碰 `device/out`/`kernel/cache`（用 DB 不扫盘） |
| 排期 | 立项今天（2026-12-21）；实现排在 handoff 之后单独一轮，先改工具不改内容 |

## 5. 边界

- 本轮未动任何现有 pitfall 正文/索引格式（只在 `#951` 追加一行索引，按现有约定）。
- 未创建 DB、未写迁移脚本；taskboard 已登记任务（见下）。
- 相关：#951 已按现有 md 模式落盘（`kernel/dts/pitfalls/sessions/951-板级使能必须写板级firmware-name-共享rootfs.md`）。

## 6. 实现落盘（2026-12-21，第二轮）

| 项 | 落点/读数 | 命令 |
|---|---|---|
| CLI | `device/scripts/pitfall`（`migrate`/`query`/`check`），`~/.local/bin/pitfall` 软链 | `pitfall --help` |
| DB | `device/pitfalls/pitfalls.db`：`files` 486 条 pitfall 正文 + 9 条报告链接目标；`pitfalls` 667 条编号；FTS5 | `pitfall migrate --force` |
| 验收① | `pitfall query 710` → 1 hit，0.2 ms 内部 / 0.02–0.03 s 含启动 | `pitfall query 710` |
| 验收② | `pitfall check` → `errors=0 pitfall_files=486 seqs=667 index_rows=667`（0.36 s） | `pitfall check` |
| 验收③ | 注入重复 `#951` → rc=1（重复正文编号+DB 缺文件）；注入断链 → rc=1（索引断链） | 临时注入后恢复再 `check` |
| 验收④ | 迁移前后 486 份 pitfall md 全量 sha256 对账；DB `files(kind='pitfall')=486` | `pitfall migrate/check` 输出 |
| 验收⑤ | `strace -e openat,newfstatat pitfall query 710` 中 `device/out`/`kernel/cache` 命中 0；只读 `pitfalls.db` | `grep -cE 'device/out/kernel/cache' /tmp/pitfall-query.strace` |
| 遗留 | 索引 667 条里有 27 条链接指向已按主题归档的报告（basename 解析到 `kernel/*/archive/`），未改 md 链接；`pitfall check` 按 basename 解析兼容 | `pitfall check` |
