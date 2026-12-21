# r127 lane A · UPSTREAM-CLEAN-GATE · 回执

## 1. 结论（一行）

干净上游补丁门落地并接进 preflight G9：`scripts/upstream-clean-check.py`（纯 stdlib，`--series/--patch/--selftest`，
rc 0/1/2）自测 **27 例全过**（6 正例 + 21 阴性 + 空装备用 CLI rc=2），4 个指定在飞系列 **3 WARN(rc=2) + 1 RED(rc=1，真命中)**，
90 个 `patches/upstream/*` 目录 **85 WARN / 5 RED（全为真命中）**；`preflight --self-test` 5/5、`scripts/send/selftest.sh` 20/20 未破。

## 2. 产物（绝对路径）

- `/home/xuqianhui/y700-elden/scripts/upstream-clean-check.py`（新增，判据脚本）
- `/home/xuqianhui/y700-elden/scripts/send/preflight.sh`（改：头部 G9 段 + `--clean-strict` / `--no-clean-check` + G9 门块；G1–G8 未动）
- `/home/xuqianhui/y700-elden/scripts/send/selftest.sh`（**未改**：无需改，实测仍 20/20）
- `/home/xuqianhui/y700-elden/reports/upstream-clean-check-20261217.md`（主报告）
- `/home/xuqianhui/y700-elden/out/upstream-clean-gate-20261217/README.md`
- `/home/xuqianhui/y700-elden/out/upstream-clean-gate-20261217/sweep-90.tsv`
- `/home/xuqianhui/y700-elden/reports/artifacts/r127/UPSTREAM-CLEAN-GATE/01-selftest.log`
- `/home/xuqianhui/y700-elden/reports/artifacts/r127/UPSTREAM-CLEAN-GATE/02-real-series.log`
- `/home/xuqianhui/y700-elden/reports/artifacts/r127/UPSTREAM-CLEAN-GATE/03-sweep-90-series.log`
- `/home/xuqianhui/y700-elden/reports/artifacts/r127/UPSTREAM-CLEAN-GATE/04-preflight-g9.log`
- `/home/xuqianhui/y700-elden/reports/artifacts/r127/UPSTREAM-CLEAN-GATE/05-send-selftest.log`

## 3. 关键数字 + 复现命令

| 项 | 数字 | 复现命令（cwd=/home/xuqianhui/y700-elden） |
|---|---|---|
| 自测 | 27 例全 `[ok]`，rc=0 | `timeout -k 5 120 python3 scripts/upstream-clean-check.py --selftest` |
| elden-dts-v13 | rc=2，red=0 warn=3 | `timeout -k 5 60 python3 scripts/upstream-clean-check.py --series patches/upstream/elden-dts-v13-20261209` |
| m8-mdss-v8 | rc=2，red=0 warn=10 | `timeout -k 5 60 python3 scripts/upstream-clean-check.py --series patches/upstream/m8-mdss-v8-20261213` |
| aw88461-v2 | rc=2，red=0 warn=7（cover 供系列测试证据 1 行 info） | `timeout -k 5 60 python3 scripts/upstream-clean-check.py --series patches/upstream/aw88461-v2-20261220` |
| wcn7861-bt-v6 | rc=1，red=1（`assertion-no-data`：「is usable」无测数据） | `timeout -k 5 60 python3 scripts/upstream-clean-check.py --series patches/upstream/wcn7861-bt-v6-20261215` |
| 全量扫 | 90 目录：rc=2 ×85、rc=1 ×5；warn 合计 narr-test-env 124 / results 196 / rollback 203 / cover-missing 19 / series-order 1 | 逐目录跑 `--series`（逐行读数见 `out/upstream-clean-gate-20261217/sweep-90.tsv`） |
| preflight 自测 | 5/5 ok，rc=0 | `timeout -k 5 300 bash scripts/send/preflight.sh --self-test` |
| send 自测 | pass=20 fail=0，rc=0 | `timeout -k 5 300 bash scripts/send/selftest.sh` |
| G9 接线 | wcn7861 探针 rc=1（`[FAIL] G9`）；m8 探针 rc=0（`[warn] G9`）；`--clean-strict` rc=1；`--no-clean-check` G9 不出场 rc=0 | `timeout -k 5 300 bash scripts/send/preflight.sh --name <n> --series patches/upstream/<d> --no-rcpt --base v7.3.6 [--clean-strict|--no-clean-check]` |
| 假红修复 | 第一版 32 RED/10 规则 → 修 7 类假红 + 1 类误伤 → 5 RED | 主报告 §6（每条附反例 + 钉住它的正例） |

## 4. 未决 + 待裁

1. **叙述项（测试环境/原代码定位/改了什么/测试结果/回退降级）是否升硬门**：现状默认 WARN 不拦（4 个指定系列全 WARN）；
   `--clean-strict` 可整单升红。升默认会把 elden-dts v13(12-21)、m8 v8(12-18)、aw88461 v2(12-20) 全部挡下 ⇒ 需用户/父代理裁。
2. **wcn7861-bt-v6 的 RED**：`The fallback is usable` 无实测数据（真命中）；补一句可复现实测或改陈述后才过 G9。
3. `narr-origin-code` 是否从「宏名/文件名即算」收紧到 `file:line`/`foo()`（当前 0 命中，偏宽）。
4. 是否把 G9 说明同步进 `scripts/send/gate.sh` 的文档面（本轮只动 preflight，gate.sh 未改；收口统一）。
5. 在飞系列补「回退/降级策略」一句（203 条 warn 的主体）。
6. 已知边界 6 条见主报告 §6（改述式复述、语义复用框架、断言词法面、prep 行为改动等）——登记不修。
