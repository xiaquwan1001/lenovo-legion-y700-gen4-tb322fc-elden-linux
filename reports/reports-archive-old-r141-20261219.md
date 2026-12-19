# 旧报告归档（>14 天，第 141 轮，2026-12-19）

> 用户指令 2026-12-19：「开始对旧报告进行归档和删除，归档过程必须要检查时效性和正确性；超过两周的必须归档在默认检索不到的位置」。
> 执行入口 = `scripts/reports-archive-old.py --days 14 --today 2026-12-19 --apply`；归档账 = `archive/20261219-reports-old/ARCHIVE-MANIFEST.tsv`（1128 行，逐篇日期/龄期/原 sha256/改后 sha256）与同目录 `README.md`。

## 0. 数字结论

| 项 | 读数 | 可复算命令 |
|---|---:|---|
| 截止线（>14 天） | 文件名日期（无日期退化 git 首次加入日）< **2026-12-05** | `python3 scripts/reports-archive-old.py --days 14 --today 2026-12-19` |
| 归档篇数 / 原字节 | **1128 篇 / 15,898,265 B** | `wc -l archive/20261219-reports-old/ARCHIVE-MANIFEST.tsv`（含表头 1129）；`cut -f4 … \| awk '{s+=$1}END{print s}'` |
| 跳过（未归档） | **0 篇** | 同上 dry-run 输出「跳过 0 篇」 |
| 归档后 `reports/` | **573 篇**（归档前 1701 篇） | `python3 scripts/reports-index.py --check`（输出「最新的（573 篇）」；`ls reports/*.md` 含 README=574） |
| 活跃面引用改写 | **4420 处 / 1154 个文件**（不含归档目录自身） | `git grep -o 'archive/20261219-reports-old/' -- ':!archive/20261219-reports-old/*' \| wc -l`；`git grep -l … \| wc -l` |
| 归档完整性 | **1128 行 / 0 FAIL** | `python3 scripts/reports-archive-old.py --check`（检查归档件在、原位置不在、sha256 逐件一致） |

## 1. 时效性与正确性检查（归档前逐件）

- **时效性**：选件按文件名 `YYYYMMDD`（17 篇无日期件退化用 `git log --diff-filter=A` 首次日期），严格 `今天 - 日期 > 14` 才入选；2026-12-05 及以后（≤14 天）573 篇留在 `reports/`。
- **基本正确性**：1128 篇全部为非空、UTF-8 可读、含 `# ` 标题；**0 空文件、0 非 UTF-8、0 缺标题、0 重复 sha256 组**（归档前逐件实测，见本轮命令输出；脚本对异常件走 SKIP 而非静默吞，本次 SKIP=0）。
- **门禁依赖正确性**：4 篇被 doctor 门当判据报告引用的旧报告（`desktop-baseline-gate-20261202` / `t101-payload-kconfig-gate-20261203` / `gate-user-display-leak-20261204` / `device-deployed-gate-20261204`）引用已改指归档路径，门常量同步；§44/§45/§46 通过，§43 静态 A4（报告在 + RUNBOOK 指针）通过（其 B 组红是设备当前未起桌面栈的外在状态，非归档引入）。
- **PITFALLS 正文回溯**：`s07-08-docs.py` 的 `_defined_in_reports()` 与 PITFALLS 索引识别扩展到 `archive/*-reports-old/*.md`；`out-manifest-check.py` 引用扫描同样纳入归档目录，避免旧报告移出后门禁失明。
- **指针一致性**：全仓 tracked 文本里 `reports/<旧名>`（含 `../reports/` 相对写法，按各文件所在目录重算 relpath）→ `archive/20261219-reports-old/<旧名>`；`scripts/check-doc-assets.sh` = `checked=2201 missing=0`；`reports-orphan-check.py --check` = `573 篇 / 0 孤儿`；`reports-index.py --check` 最新。
- **冻结/生成/哈希锁定面不重写**（有意边界，避免破门）：`SESSIONS/`（冻结快照，`check-sessions.sh` 逐字节对源）、`HISTORY/`（`git log` 生成）、`packaging/`（`verify.sh` 的 MANIFEST sha 锁）以及 4 个与 `packaging/elden-userland/files/` 同名的镜像脚本（`eldroid-bootctl` / `cam-mode.sh` / `wifi-scan-refresh.sh` / `net-selfheal.sh`）保持原样；其中旧报告路径仅作文本沿革，不参与上述门禁。

## 2. 归档落点与「默认检索不到」

- 目录：`archive/20261219-reports-old/`（`archive/` 属证据层，非 `INDEX.md`/角度层入口；`reports/README.md` 已重生只列 573 篇）。
- 默认检索屏蔽：目录内 `.ignore` 含 `*`（ripgrep/rg 默认跳过整目录）。实测：`rg -l 'desktop-baseline-gate-20261202'` 默认不列 `archive/20261219-reports-old/*` 的任何文件；`rg --no-ignore` 才列出归档件与 `ARCHIVE-MANIFEST.tsv`。
- 原位置 `reports/<旧名>` 已不存在（`git mv`，git 历史保留完整旧文件；`--check` 逐件断言原位置缺失）。
- 恢复：按 `archive/20261219-reports-old/ARCHIVE-MANIFEST.tsv` 的 `name` 列表把文件移回 `reports/`，并对引用做反向替换（`archive/20261219-reports-old/` → 原 `reports/` 相对/根相对形式）；或直接 `git revert` 本次提交。

## 3. 门禁与收尾

- `python3 scripts/reports-archive-old.py --selftest` = `SELFTEST OK（6 条断言）`；`--check` = `1128 行 / 0 FAIL`。
- `scripts/check-sessions.sh` rc=0；`packaging/elden-userland/tools/verify.sh --offline` rc=0（FAIL=0）；`scripts/check-userland-mirror.sh --check` rc=0（WARN 6 条既有白名单）。
- `scripts/check-doctor.sh`：与归档相关门全绿（§8/§23/§31/§32/§33/s38 等）；**残留 FAIL 全部为外部/临时面**：§43 设备 B 组（设备当前在线但桌面栈包缺/divert，与归档无关；基线时设备离线是 SKIP）、§59 仅在 dirty 工作区扫到的旧报告自述矛盾（提交后干净树不扫）。本轮不碰设备。
