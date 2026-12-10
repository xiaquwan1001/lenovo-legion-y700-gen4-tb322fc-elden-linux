# LANE-c: T114 phoc 上游化成品（r73，2026-12-10）

状态：**完成**，全部门禁绿（编译 SKIP 因缺 phoc 构建依赖，诚实标注）。

产物清单：
- `patches/upstream/phoc-osk-activate-intent-20261210/0001-input-method-Activate-on-tap-not-on-touch-down.patch`
- `patches/upstream/phoc-osk-activate-intent-20261210/issue-body.md`
- `patches/upstream/phoc-osk-activate-intent-20261210/mr-body.md`
- `patches/upstream/phoc-osk-activate-intent-20261210/SEND-PLAN.md`
- `patches/upstream/phoc-osk-activate-intent-20261210/check-r73.sh`
- `out/phoc-t114-upstream-r73/tree/`（v0.59.0 干净快照，供 gate.sh apply --check）
- `reports/phoc-t114-upstream-r73-20261210.md`

门禁读数：msg-style rc=2(WARN) / apply rc=0 / 编译 SKIP / 遗红 PASS。
零外发确认：send-log ≥2026-12-10T06:40Z 无新增行。
