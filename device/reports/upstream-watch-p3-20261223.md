---
status: active
verified_at: 2026-12-23
review_after: 2027-01-22
source_commit: a8786e02a7
---
# upstream-watch P3 收口报告（2026-12-23）

依据 `.pi/plans/upstream-watch-p3-20261223/`（PLAN/gate/LANE + 9 腿），本轮完成 P3：taskboard 幂等建单（`--emit-tasks`/`--dry-run`）、周扫 systemd timer + mailbox 摘要、`retire --scan-json` 退役联动。

## 交付（commit a8786e02a7）

- `device/scripts/upstream-watch.py`：新增 `--emit-tasks`/`--dry-run`/`--taskboard-bin`；fingerprint 剔除 compare 计数；selftest 10 例（含 emit 三标签）。
- `device/scripts/upstream-watch-run.sh`：watch → retire `--scan-json` → mailbox-send；摘要另落 `device/out/upstream-watch/mailbox-last.txt`；兜底 taskboard/mailbox 绝对路径。
- `device/scripts/upstream-watch-install-units.sh`；`device/systemd-user/upstream-watch.service`（`Environment=PATH=%h/.pi/agent/bin:...`，`TimeoutStartSec=300`）与 `upstream-watch.timer`（`OnCalendar=Mon 08:30, Persistent=true`）。
- `device/docs/UPSTREAM-WATCH/README.md`（P3 说明，TimeoutStartSec 对齐 300）。

## 实测数字

- 全量门禁：`bash .pi/plans/upstream-watch-p3-20261223/gate.sh` ⇒ **rc=0**，`pass=9 fail=0 skip=0`（close0/d1/d2/e1/e2/close1-4）；`--lane d`/`--lane e` 各 `pass=2 fail=0`；`gateplan check` ⇒ rc=0（`FAIL=0 WARN=0`）。
- 离线 selftest：黑洞代理下 `SELFTEST pass=10 fail=0`，假 taskboard 未被调用，`LEAK=0`；假 token 扫描 7 键×11 产物 `leaks=0`。
- 真实 dry-run：`--manifest device/versions/upstream-watch.tsv --check --emit-tasks --dry-run` ⇒ **rc=10**，`checked=13 actionable=6 error=0 skipped=2`，输出 6 条 `taskboard create --draft --key upstream-watch:*`，taskboard 真任务数 **8→8** 不变。
- runner 模拟 systemd 环境（`env -i PATH=<unit PATH>`）⇒ rc=0，`SUMMARY rc_scan=10 actionable=6 checked=13 error=0 rc_retire=0 emitted=6`。
- timer：`systemctl --user is-enabled upstream-watch.timer` = `enabled`，next 2026-12-28 08:32 CST；已安装单与仓内单逐字节一致。
- 独立复核：`.pi/plans/upstream-watch-p3-20261223/evidence/reviewer-report-2.md`，**OK with notes**，5 项修复逐项实测生效，无 P0/P1。

## 残余 / 未证实

- lore/debian provider 仍为骨架 skipped（全跳过 rc=6，不假绿），留待后续。
- timer 首次真实触发未到点（next 2026-12-28 08:32 CST），`Persistent=true` 补跑与 systemd 下真实建单/发信路径未上机（仅模拟 PATH dry-run）。
- reviewer-2 P2 遗留：`evidence_fingerprint` 计数剔除正则只覆盖 gitlab「compare 得」措辞，github「N 个新提交」变体与 `branch:` head sha 在当前清单不可达但未来可能漂移；close1 取不到任务数时退化为 NA 假绿；service `%h/y700-elden` 路径写死。
- 网关侧曾出现 k5 键 400，已由 litellm 侧修复（keypool 排除 RETIRED_KEY_IDS），复核已完成。
