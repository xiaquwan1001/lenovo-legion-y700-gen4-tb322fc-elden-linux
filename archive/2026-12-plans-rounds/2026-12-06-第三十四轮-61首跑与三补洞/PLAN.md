# 第三十四轮 PLAN（2026-12-06）：61 首跑关 b2a + 物料/串口/回滚三补洞

- 报告：`reports/droidloom-r34-61-first-run-20261206.md`
- 设备窗产物：`out/droidloom-r34-20261206/`（`window.sh` v1 有缺陷 / `window2.sh` 有效；`apply2.log`、`post2.txt`、`b2a-verdict.txt`、`serial-window2.log`、`rollback2.log`）
- 任务：`TASKS/next/T104.md` §下一步 1（b2a 关单）

## Lane 表（本轮已完成）

| lane | 边界（文件） | gate | 结果 |
|---|---|---|---|
| A 物料清单 | `scripts/droidloom-61-stage.sh` + `scripts/doctor/48-cell-overrides.sh` A5 | `scripts/droidloom-61-stage.sh --selftest`（1 正 3 负）+ `--check` | PASS（#856） |
| B 串口取证 | `scripts/doctor/49-serial-evidence.sh` + `scripts/check-doctor.sh` | `scripts/doctor/49-serial-evidence.sh`（A2–A5） | PASS（#855） |
| C 升级判据/回滚 | `scripts/droidloom-61-upgrade.sh`（`wait_cell_ready`/`judge1`/`backup_all`/`rollback`）+ 48 的 A6 | `--selftest` 12/12 + `scripts/doctor/48-cell-overrides.sh` | PASS（#854/#858） |
| D 设备窗 | 设备侧 `/tmp/droidloom-61`（stage --push） | `b2a-verdict.txt` 11 条 | **VERDICT PASS** |
| E installd 影响面 | `out/droidloom-r34-20261206/installd-impact.md` | 二进制/符号/DT_NEEDED 对照 | 结论：非因果件、无加载风险 |
| F 通信 lane | `reports/comm-lane-r34-20261206.md` | 只读；入站增量与待回应清单 | 见报告 |

## 下一批（不依赖人）建议

1. **61 转正评估（需先立判据，不要直接换默认版本）**：在 61 档跑「audio（audible）/ 相机（IPA+AE）/ 输入法（phosh-osk/stevia）/ 持久性（3 次 cell 重启 + 1 次主机重启后仍 ready）」四组，
   每组判据与 55 档同口径；结果落 `reports/droidloom-61-promotion-*.md`，再由人裁决是否改默认。
   设备纪律：走 `scripts/droidloom-61-stage.sh --push` + `window2.sh` 模式（物料 sha、boot_id、串口切片、回滚核实），`/root/droidloom-r34/` 留脚本副本。
2. **b2b 复现观察**：只在真复现时取 `out/*/serial-window*.log` + `/root/*apply*.log`；没有 shutdown/panic 标记 ⇒ 按 `~/hw-stability/AGENTS.md` 走硬件面。
3. **bot-review MID 台账**：`python3 scripts/bot-review-check.py --series-dir patches/upstream` 现报 26 个系列「取不到任何 MID」⇒ 在飞系列（wcn7861-bt-v3、m8-mdss-v6、elden-dts-v10-delta、dwc3-v17、battmgr-sdp-v17…）缺 `logs/sent-*`/SENT.md 的 MID 记录，补台账后才能机检机器人评审。
4. **`droidloom-package-helper setup`** 是否在升级末尾恢复（产品决策；`--from-recipe` 是最小修法）。
5. **旧代次脚本收敛**：`droidloom-57/58/59-upgrade.sh` 仍是旧判据（`primary_ready`/`judge1` 假绿）且**没有** `merge_cell_overrides`/`cell.json` 回滚（`grep -c merge_cell_overrides` = 0）
   ⇒ 要么把 #852/#854/#858 三处修一并回植，要么在 61 转正后标记退役（否则将来用它们升级会重演 b2a/假绿）。
