# 第七十二轮一页读数（2026-12-10）

> 过程账 = `TASKS/sessions/2026-12-10-第七十二轮.md`；派单 = `.pi/plans/2026-12-10-第七十二轮/PLAN.md`。

## 1. lane 表

| lane | 方向 | 结论（读数） | 证据 |
|---|---|---|---|
| a | 真机只读取证（电源键/传感器/外接键鼠） | 传感器链活（accel+ALS true）；电源键有会话接管；当时 `Bus=0003`=0 | `reports/ux-device-forensics-r72-20261210.md` |
| b | 输入法四条逐行定因 | 4/4 定位到文件:行；3 条本机可改、1 条上游缺能力（stevia #120） | `reports/ux-ime-line-r72-20261210.md` |
| c | 外接键鼠/壳层手势 | 27 个锚点；Alt+Tab 被 phoc 抢；Esc 上游缺能力 | `reports/ux-input-shell-r72-20261210.md` |
| d | 壳层应用两条 | bettbox 双 `.desktop`（S1 命中）；文本选择 GTK 自带 | `reports/ux-shell-apps-r72-20261210.md` |
| e | stevia T116/T117 | 2 枚补丁 46+/2−；构建 rc=0；部署 `733828df…`；自检 3/3 | `reports/stevia-t116-t117-r72-20261210.md` |
| f | phoc T114 tap 判定 | 118 行补丁（+46/−3）；部署 `345d1e64…`；自检 4/4 | `reports/phoc-t114-tap-r72-20261210.md` |
| g | 会话重启取证 | backtrace 拿到；真因 `TransactionIsDestructive`；app 0/3 复现 | `reports/session-abort-forensics-r72-20261210.md` |
| h | T114 上游化草案 | 3 案对比 + issue/MR 双形态；`check.sh` rc=0 | `patches/upstream/phoc-osk-activate-intent-20261210/` |
| i | stevia 候选栏常驻 | 进行中（构建） | `reports/stevia-candidate-only-r72-20261210.md` |
| j | T124 GPU 挂死复现 | 进行中（受控压力） | `reports/t124-gpu-hang-repro-r72-20261210.md` |
| k | T115 二阶缺陷 | **已上机并换成 .deb**（`0.59.0-1+b1+elden2`，`dpkg -V` 六件空） | `reports/phosh-alt-tab-r72-20261210.md`、`reports/phosh-repack-deb-r72-20261210.md` |
| D10 | 通信 lane | 人类增量 2 封（无需回）；bot-review 未处理 **8** 全部登记 | `reports/d10-monitor-r72-20261210.md` |
| P2 | phoc IM popup 预检 | 三变体构建 rc=0；bundle 形态 PITFALLS #782 闭合 | `reports/phoc-p2-trixie-precheck-r72-20261210.md` |
| — | 常驻 UX 机检 | 最终 **PASS 13 / FAIL 0 / SKIP 3**（`scripts/ux-probe.sh`） | `logs/ux-ticks/` + `TASKS/UX-FIELD.md` §4 |
| — | 外发 | 1 封（B14，`2026-12-10T01:14:13Z`，lore 在档） | `out/konrad-style-tuning-20261208/SENT.md` |
| — | 文档/门 | `docs-health` 0 FAIL；`check-doctor` **FAIL=0**（WARN 21–24 随设备态浮动，全为 C 类存量，逐条归类见 `TASKS/sessions/2026-12-10-第七十二轮.md` §收尾） | — |
| — | aw88461 | Marco 三封评审 → **10 枚增量 + 3 封回信**（未发，门全绿） | `patches/upstream/aw88461-followup-20261210/`、`reports/aw88461-marco-triage-r72-20261210.md` |

## 2. 一页结论

用户 9 条报障里 **4 条当轮收口**（T116/T117/T119/T121），T123 取证收口；T114 本机已上机待 H33 验收且**上游草案已备料**；
余下 T115（只剩 MRU 循环键位）/T118/T120/T122/T124 各有明确下一手。
T118(4c) 的「top-panel.c 小改」经复核**是死路**（本机只有一个 xkb 输入源，中/EN 在 OSK 侧）⇒ 改口径为跨 stevia/phosh 两仓，待裁定。本轮还在途中修正了**自己写错的 3 条机检判据**，并发现两枚新坑（#887 判据三坑、#888 keyring 阻塞致发信静默空转、#889 会话重启竞态）。

## 3. 收口补记（11:2x CST）

- `dpkg -V` 六件空输出（phosh 系 `+b1+elden2`）、会话未重启（`pgrep -c -x phosh` = 1，`list-jobs` 空）。
- 自证：`scripts/ux-probe.sh --selftest` PASS；`out/mail-20261209/gate.sh` rc=0（D4 guard 因 B14 实发台账变更而 `--refresh-guard`：`f4adea73…/65` → `15f997de…/66`）。
- 零外发；人工门 = **H33**（T114）、**H34**（T115）。
- 新坑 **#891**：两个会话同时写同一棵 `/tmp` 内核树（lane 的 rebase 改写父代理刚建的提交、双方各导出一份补丁目录）。
- 两个只读复核 lane 在飞：`reports/aw88461-followup-review-r72-20261210.md`、`reports/r72-close-audit-20261210.md`（独立重跑，不得由产出方自证）。
