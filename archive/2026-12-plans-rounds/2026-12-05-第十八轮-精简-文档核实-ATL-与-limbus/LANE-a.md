# LANE a — 仓库精简（worker）

> 账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`。判据口径 = 同目录 `PLAN.md` §2 lane a + `gate.sh --lane a`。

## 目标
按 `.pi/plans/lean-audit-20261203.md` 的「收尾顺序」做**只删/移/冻结**的精简：把已登记的大件与孤儿移出仓、修一条死链，全程零 md 断链、零门禁退化。

## 必做（顺序）
1. **步 1（大件出仓，收益最大）**：`runs/laneBootAnalyze`（266 MB）、`runs/laneDeviceV3`（226 MB）、`SESSIONS/archive/`（127 MB）→ `~/elden-cache/trim/20261205/` 下保持相对路径。三者都在 `.gitignore`（`/runs/`、`/SESSIONS/archive/`）⇒ 纯粹 mv，不动 git。**禁止 rm**。
2. **MANIFEST**：`versions/trim-20261205.tsv`，每行 `relpath<TAB>bytes<TAB>sha256<TAB>mtime`（relpath 相对仓根；sha256 可对大件用 `sha256sum` 真算，耗时允许）。
3. **步 4（低风险）**：`.pi/plans/` 无入站引用的孤儿件（口径按 lean-audit D 表的反查命令**现算**，别照抄「40 件」）→ 同法移出并进 MANIFEST；`PITFALLS/README.md` 里 `%20` 编码那条死链改成真实文件名。
4. **`out/*.img` 只走 `scripts/out-archive.py`**：先 `python3 scripts/out-archive.py`（dry-run）出清单；再 `--apply --date 20261205`。前后各跑一次 `python3 scripts/vk-identity.py --all`（**绝不重定向写回 versions/**），记录新鲜度读数（基线实测 = `C 2` = 降级比对，因 `build/` 源树不在盘；只要前后一致即可，**不要追 C=0**）；`bash scripts/check-doctor.sh` 前后对比不得新增 FAIL。
5. **回滚脚本** `scripts/trim-20261205-rollback.sh`：逐条 mv 回原位、幂等、`--dry-run`、打印缺失即跳过；`bash -n` 必过。
6. **报告** `reports/trim-20261205.md`：每条动作前后 `du -sh` 读数、MANIFEST 行数、三条门读数（`check-doc-assets.sh` / `check-progress-counts.sh --selftest` / `~/.pi/agent/bin/docs-health --brief`）、回滚命令、**没做什么与原因**。

## 硬线
- `TASKS/sessions/` 350 件孤儿、`PITFALLS/README.md` 索引去正文、`INDEX.md` 行 82 下沉 **本轮都不做**（父代理裁定）。
- `reports/README.md` 只能用 `scripts/reports-index.py` 生成，禁手改；跑生成器放在所有 mv 之后。
- 不 `git commit`/`git push`；不装系统包。
- 结束时 `git status --short` 只应出现允许的新件/改件；若 mv 造成 git 变更，先在报告里说明。

## 验收
`bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane a` → rc=0，并把退出码与关键数字写进报告末尾。
