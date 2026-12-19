# 2026-12-19 退役脚本归档（15 件）

> 证据层 · 只增不改。权威登记条目在 `../../PITFALLS/sessions/15-过时废弃功能缺陷登记.md` §15.1。
> 判据来源：`out/repo-hygiene-r70/lane-scripts/raw/dead-scripts-triage.tsv`（2026-12-09 r70 脚本整理 lane A：
> E 类已被后继取代 / F 类一次性轮次件，当时只出建议未执行）＋ 本轮 `python3 scripts/static-scan.py --inventory`
> 里 verdict=`UNREFERENCED` 的 new 行（`live=0 hist=0`，全仓纳管文本零引用）。
> 复核（2026-12-19）：15 件均为 `live=0`（没有活文档/门禁/活脚本引用；只余 `archive/`、`reports/`、`*/sessions/` 的历史提及），
> 且未被 `scripts/doctor/**`、`.githooks/`、`versions/*.tsv` 引用。

- 逐件 sha256 / 字节 / 行数 / 理由 / 回退命令 = `MANIFEST.tsv`
- 复原单件：`mv archive/2026-12-19-retired-scripts/<名> <原路径>`（MANIFEST 最后一列为原 `git mv` 命令，反向执行即可）
- 复原后重生索引：`python3 scripts/gen-scripts-index.py`；并 `python3 scripts/static-scan.py --inventory > /tmp/x.tsv` 对账

| 件 | 类别 | 为什么退役 | 现在看 |
|---|---|---|---|
| `phoc-059-deploy.sh`、`phosh059-stage-check.sh` | F | phoc/phosh 0.59 上机部署与 stage 依赖检查，2026-11-29 一轮用；现役 = `scripts/phoc-install.sh`，phosh/phoc fork 已分仓 armlinux-phos | `scripts/phoc-install.sh` |
| `uefi-boot-trial.sh` | F | G1-29 UEFI 单发取证驱动；UEFI 线两种形态已通并转非主线（`TASKS/README.md` §0 拓展）；正文仍用 `reboot2`（PITFALLS #690/#701 判软路径作废） | `scripts/trial.sh` + `reports/trials/` |
| `acceptance-automation.sh` | F | 2026-12-06 第二十八轮 lane g 一次性验收入口，轮已闭环 | `scripts/device-regression.sh`、`scripts/device-ctl` |
| `net-mtu-blackhole-nft-lab.sh` | F | G1-39 r36 宿主侧 PMTU 黑洞一次性实验室 | G1-39 报告（`reports/`） |
| `fw-device-window.sh` | F | T83 三件固件设备窗一次性执行预案（2026-12-01） | T83 报告 |
| `gesture-apk-flows-mpv-ipc-target.py` | F | T36b 一次性全屏靶子 | T36b 报告 |
| `subscribe-list.py` | F | 2026-12-01 Mailman join 一次性运维件 | `versions/mail-subscriptions.tsv` |
| `limbus-r36-capture.sh`、`limbus-r36-fd82.sh`、`limbus-localversion-ab-window.sh` | F | limbus r36 / T57 一次性取证与上机窗口 | 对应 `reports/limbus-*` |
| `trim-20261205-rollback.sh`、`trim3-20261205-rollback.sh` | F | 2026-12-05 文档精简第十八/二十轮一次性回滚器（已闭环） | `scripts/trim2-20261205-rollback.sh`（仍留 scripts/） |
| `q6apm-probe-mech.sh`、`q6apm-state-probe.sh` | UNREF | 2026-12-11 第八十轮一次性 device 侧 kprobe 探针（`static-scan --inventory` = UNREFERENCED，live=0 hist=0） | 对应轮次报告（`reports/`） |

## 同批复核后「不退役」的候选（必须留但登记理由）

r70 lane A 的其余候选逐条复判后**未动**（每条都有反证据）：

- `scripts/droidloom-57-upgrade.sh` / `-58-` / `-59-`：`scripts/doctor/48-cell-overrides.sh` A7 **强制要求文件存在且带 `ELDEN_ALLOW_RETIRED` 退役守卫** ⇒ 已退役但必须留原位。
- `scripts/mailbox-cleanup-weekly.sh` + `scripts/mailbox-cleanup-20261102.py`：**不是死件** —— 本机 `~/.config/systemd/user/elden-mailbox-cleanup.timer`（enabled/active）的 `ExecStart` 就是它，`r70` 当时称「user unit 不在仓」与实际相反。
- `scripts/droidloom-composer-diff/{calls2,rel}.sh`、`scripts/lib-dump-verdict.sh`、`scripts/camera-stream-up.sh`、`scripts/device-ctl-selftest.sh`、`scripts/doctor/ab-bench.sh`：分别为「工具链内未接线件 / 库无消费者 / 仅被已退役脚本引用 / 文档称门调但门未接线 / doctor 子目录豁免」—— 属待裁（改门/改注释/并档的风险面），本轮不归档；见 PITFALLS §15.1 的「待裁」行。
- C 类 7 件活手工入口（`serial-console.sh`、`gate-matrix.py`、`pre-poweroff-snapshot.sh`、`g7-mux-probe.sh`、`check-ime-candidates.sh`、`deploy-wireplumber-alsa-wait.sh`、`droidloom-rb-fetch.py`）：缺受管指针，不是过时，不归档。
- `scripts/gpt-restore-tb322fc.py`：灾难恢复件（GPT 反向手术），仍在役语义，留。

## 悬挂指针说明

`reports/`、`archive/`、`PITFALLS/sessions/`、`TASKS/sessions/`、`.pi/plans/` 里的历史提及**按「历史账不追改」口径保留旧路径**（这些目录不进 `check-doc-assets.sh` 的默认扫描面）；
活跃面（`INDEX.md`、`TASKS/README.md` 与章节文件、`DEVICE`/`RESOURCES`/`PITFALLS/README.md`、`scripts/README.md`）本轮已复核无这些 basename 的活引用。
