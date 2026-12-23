---
status: active
verified_at: 2026-12-23
review_after: 2027-01-22
source_commit: 86dca2e682
---
# upstream-watch 落地报告（2026-12-23）

依据草案 `device/drafts/upstream-watch-20261223/DESIGN.md`，本轮完成 P1（清单+只读扫描+selftest）与 P2（退役棘轮+旧存量冻结），P3 已由 a8786e02a7 完成（见 `device/reports/upstream-watch-p3-20261223.md`）。

## 交付

- `device/versions/upstream-watch.tsv`：15 行种子，覆盖 phosh/phoc/pms/stevia/gtk/mesa/wayland/kernel/atl/ime/droidloom(+gmobile)，引用均仓内可证。
- `device/scripts/upstream-watch.py`：`--validate`/`--check`/`--json`/`--only-topic`/`--selftest`；gitlab 只读，github 可选；lore/debian/manual 记 skipped；rc 0/10/2/3/4/6。
- `device/scripts/upstream-retire-check.py` + `device/versions/upstream-patch-baseline.tsv`（696 条旧存量冻结）：新增未登记下游件 rc=10 红，空输入 rc=6 SKIP。
- `device/docs/UPSTREAM-WATCH/README.md`；`device/README.md` 指针；计划 `.pi/plans/upstream-watch-20261223/`（PLAN/gate/LANE + 12 腿）。

## 实测数字

- 全量 gate：`bash .pi/plans/upstream-watch-20261223/gate.sh` → `pass=12 fail=0 skip=0`，rc=0；分 lane a=2 / b=3 / c=6 全 PASS；`gateplan check` rc=0（FAIL=0 WARN=0）。
- selftest（黑洞代理离线）：watcher `SELFTEST pass=7 fail=0`，retire `SELFTEST pass=10 fail=0`；空清单/全 manual rc=6、坏行 rc=2、鉴权 rc=4、网络错 rc=3、merged→10、unchanged→0，夹具 token 不回显。
- 真实清单只读扫描：rc=10，`checked=13 actionable=6 error=0 skipped=2`（actionable：phosh×2、gmobile、gtk、mesa×2）；输出 token 泄漏=0。
- 真仓退役检查：rc=0，`registered=696 unregistered=0 retirable=1`。
- 独立 reviewer：同 gate 重跑 + 坏/空夹具阴性 + 种子抽查，结论 OK with notes；3 项 P2（lane 过滤假绿、git untracked 口径、计数说明）已修并复跑全绿。
- `proj-audit --only tool --quiet` rc=0；双远端 push 成功（origin/github → `86dca2e682`）。

## 未做 / 留待办

- P3 已由 a8786e02a7 完成：定时扫描（systemd user timer / pi-auto 入口）、taskboard `--key` 幂等建单、mailbox 摘要通知；收口报告 `device/reports/upstream-watch-p3-20261223.md`。
- `lore`/`debian` provider 仅 schema 占位（skipped）；`github` 依赖 `GH_TOKEN`（缺则 skipped 不记 error）。
- `retirable` 的墙钟/上游 merged 联动依赖可选 `--scan-json`，本轮流程未接入；当前真仓 retirable=1 来自 `state=retired` 归档行。
