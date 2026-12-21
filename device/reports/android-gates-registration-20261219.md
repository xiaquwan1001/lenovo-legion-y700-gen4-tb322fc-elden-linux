# 安卓线五条 E 门：登记入 `cross-project-gate` 门禁登记表（2026-12-19）

> 性质：**纯主机侧登记 + 文档计数同步**。只改 `~/cross-project-gate/config/gates.json` 与计数文档，新写本回执；不改 y700 其他文件、不碰设备、不外发、不 commit/push。

## 结论

- 五条 E 门已按 `~/cross-project-gate` 的 `cpg-gates-v1` schema 追加进 `config/gates.json`（family=`E`、project=`y700`、owner=`y700`、mode=`plan-only`；草案未接生产入口，不谎报 production-wired/adapter）。
- 登记表条目数 **35 →（前序 +1 npm 门 36）→ 本次 +5 = 41**；`cpg gates audit` **41/41 PASS**。
- 五门 `--selftest` 均已现跑，全部 **rc=0**（10/10/7/7/13 cases）。
- `cpg selftest` 当前 **rc=1**，原因**不在本改动**：oracle-lock 两条外部文件漂移（见下）。`gates audit --selftest` rc=0。

## 登记条目（5 条 id → entry）

| id | entry（`~` 可展开） | 触发面 | selftest |
|---|---|---|---|
| `y700-e-gpt-coverage` | `~/y700-elden/reports/artifacts/android-gates-20261219/e_gpt_coverage.py` | 写盘前当前 GPT vs 目标写入区/目标表逐 LBA 求交 | rc=0，10 cases |
| `y700-e-backup-sufficiency` | `~/y700-elden/reports/artifacts/android-gates-20261219/e_backup_sufficiency.py` | 写盘前被覆盖分区本体备份/waiver 核对 | rc=0，10 cases |
| `y700-e-rc-propagation` | `~/y700-elden/reports/artifacts/android-gates-20261219/e_rc_propagation.sh` | 执行包装不吞 rc + 静态查危险管道 | rc=0，7 cases |
| `y700-e-post-state` | `~/y700-elden/reports/artifacts/android-gates-20261219/e_post_state.py` | 写后按声明判据核对实测并写 blocker | rc=0，7 cases |
| `y700-e-highrisk-registry` | `~/y700-elden/reports/artifacts/android-gates-20261219/e_highrisk_registry.py` | 高危动作触发前登记表 + receipt 校验 | rc=0，13 cases |

每条 `escape` 按脚本实际行为登记：无 env 绕过；空夹具 rc=3 SKIP 不算绿、调用方须把非 0/SKIP 视为不放行；highrisk 唯一放行 = 有效 receipt（risk_id + cmd_sha256 + docs_read/evidence/approver）；post-state 写 blocker；均未接生产入口。`last_measured`：`date=2026-12-19`、`rc=0`，`evidence` 指向 `~/y700-elden/reports/artifacts/android-gates-20261219/selftest/<script>.selftest.log`。

## 机检验收（全真跑）

| 命令 | rc | 输出摘要 |
|---|---|---|
| `cd ~/cross-project-gate && ./bin/cpg gates audit` | 0 | `cpg gates audit: 41/41 PASS fails=0`（含既有 36 条 + 新 5 条） |
| `cd ~/cross-project-gate && ./bin/cpg gates audit --selftest` | 0 | 13 项阴性控制全 `[OK]`（缺入口/过期/缺逃生/未登记 wiring/坏 family/坏 mode/空表全红） |
| `cd ~/cross-project-gate && ./bin/cpg selftest` | 1 | upstream/wiring/gates/npm-gate 各项 OK；仅 `[BAD] oracle-lock ok=False`：`~/pi-plugins/tools/verify.sh` 实算 `e2984dc4…` ≠ 锁 `516a3824…`、`~/pi-hub/pi-hub-server/scripts/gate.sh` 实算 `757c228f…` ≠ 锁 `0adef2f3…`。 **非本改动**：oracle-lock 只读 `oracle/ORACLE.lock.json` 与两外部路径；本改动未碰 `oracle/` 与外部两件，`cpg selftest` 的 gates 自检用内存夹具不读 `config/gates.json`。 |

五门现跑复验（`reports/artifacts/android-gates-20261219/` 下）：`e_gpt_coverage.py --selftest` rc=0（10 cases）、`e_backup_sufficiency.py --selftest` rc=0（10）、`e_rc_propagation.sh --selftest` rc=0（7）、`e_post_state.py --selftest` rc=0（7）、`e_highrisk_registry.py --selftest` rc=0（13）。

## 文档计数同步

- `~/cross-project-gate/README.md`：`config/gates.json` 行 35 条 → **41 条**。
- `~/cross-project-gate/docs/GATE-CRITERIA-DRAFT.md`：头部与 §8.1 的 35 条/35/35 → **41 条/41/41**（注记「原 35 + y700 五门 plan-only」）。
- `~/cross-project-gate/reports/REPORT.md`：结论数字表与 2026-12-19 收口段 35/35 → **41/41**。

## 前序未提交改动（未 revert/覆盖，增量叠加）

`~/cross-project-gate` 工作树在本任务前已有未提交改动，本任务在其上追加：`README.md`（npm-gate 两行 + 本次计数）、`config/gates.json`（`pi-plugins-npm-publish-gate` + 本次 5 条）、`cpg/cli.py`（`npm-gate` 子命令 + selftest 接线）、`projects/pi-plugins/tools/verify.sh`（2 行，未动）、未跟踪 `cpg/npm_gate.py`。本次新增改动面：`config/gates.json` 5 条、`README.md` 1 行、`docs/GATE-CRITERIA-DRAFT.md` 3 处、`reports/REPORT.md` 3 处，及本回执。**未 commit/push**。

## 仍缺的「生产接线」下一步

1. **E-RC-PROPAGATION / E-HIGHRISK-REGISTRY**（先接，纯工具层）：`scripts/check-shell-hygiene.py` 合入 `scan` 规则；`scripts/device-job.sh` 的 `pre`/step 调 `check`/`run`。
2. **E-GPT-COVERAGE**：`scripts/t2-stock-lun45.sh` step0.5 之后、step2 之前接 `--current-gpt`/`--write-range`（需先展开 `rawprogram*.xml`/`patch0.xml`）；`linux-gpt-apply.sh` 写前追加目标表几何比对。
3. **E-BACKUP-SUFFICIENCY**：约定备份 manifest 生成（O_DIRECT sha）；193 GiB 无本体备份物理不可行 ⇒ 预期 FAIL 停手，需用户裁定。
4. **E-POST-STATE**：`device-job.sh judge` / `t2-stock-lun45.sh` poll / handoff 收尾消费 blocker（依赖插件/handoff 裁定）。
5. 接线完成后将对应条目的 `mode` 从 `plan-only` 升 `production-wired`（登记 `wired_in`）并重跑 `cpg gates audit`；另需刷新 oracle 锁（`~/pi-plugins/tools/verify.sh`、`~/pi-hub/.../gate.sh`）由实件 owner 在收口提交里做。
