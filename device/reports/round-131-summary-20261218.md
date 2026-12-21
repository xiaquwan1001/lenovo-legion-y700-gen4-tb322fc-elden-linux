# 第131轮汇总 — 2026-12-18（分仓落地 / phosh!2005 变基 / pms#26 细节 / dwc3 v18 备料 / M8 v8 实发）

> 本页整合 2026-12-18 全天已完成项与仍未闭合项；逐项证据指向各报告/账。

## 0. 今日已完成（数字）

| 项 | 读数 | 账 |
|---|---|---|
| 通用组件分仓（6 个 `armlinux-*`，USTC public） | 6/6 本地与远端 HEAD 一致、工作区 clean、`redline-check` OK；`armlinux-gaming` 已按用户要求拆出（Limbus + Steam/Proton）；红线 ratchet 首轮收紧（atl 98→95、phosh 928→899、ime 447→441、droidloom 619→602、waydroid 185→185、gaming 369→371 含来源指针 2 行）；备份 `~/backup/y700-elden-pre-split-20261218.bundle`（546M）+ `~/backup/y700-armlinux-6-tablet-20261218.tgz`（65M） | `MIGRATED.md`、`~/projects/.pi/plans/y700-repo-split/EXECUTION.md` |
| phosh!2005 第三轮评审处置 | guidog 12-17 四条逐条落地（无关缩进还原、拆 2 commit `999ef42`+`521037e`、去 `g_return_val_if_fail`/`g_assert` 程序流）；rebase upstream `main@cb545cc` 重推 `521037e`；单文件编译 rc=0/0 error；回帖 note 2969966/2969967，4 条讨论 resolve；pipeline 1167853 一个 flaky job 重试 success（`unit-test:native-debian-forky`，如实记录） | `patches-userland/phosh-2005-review-20261218/README.md` |
| pms#26（guido 细节） | 行副标题 desktop id → `Comment`（空 comment 不设 subtitle；113 个 .desktop 中 27 个无 Comment）；chroot 构建 384/384 + 2/2 test PASS；产物 sha256 `d3235668…`；已回帖 note 2969970；**未开 MR**（等整体形态敲定） | `reports/pms-26-row-comment-20261218.md` |
| dwc3 v18（Thinh 12-18 回信） | 回信要求「投递前 tested in both host and device roles」；不单独回信，正式件 `patches/upstream/dwc3-v18-20261216/`（cover+3 枚）已备，cover 保 `@@HOST_ROLE_TEST@@` 占位；host role 实测准备 `v18-host-watch.sh` + runbook 落盘；**未投递** | `reports/dwc3-v18-host-role-test-plan-20261218.md`、`reports/dwc3-v18-thinh-correspondence-20261216.md` §6 |
| **M8 mdss v8 实发** | `send-gate.sh check` `VERDICT: OK`（receipt `20261218T043047Z`）→ request（指纹 `cfc7fd96…`）→ approve（默认口径：外发默认允许 + 规则 33 按 H58 推荐维持 12-18）→ dry-run（15 RCPT）→ `send --yes` **4/4 `Result: 250`**，MID `<20261218043240.1908744-1..4-xiaqinghuan@mail.ustc.edu.cn>`；P01→done；H58 结清；lore 待回读 | `patches/upstream/m8-mdss-v8-20261213/SENT.md`、`reports/artifacts/send-gate/logs/m8-mdss-v8-20261213-sent-20261218T043240Z.txt` |
| Steam/Proton（平板侧 12-17/18 落地件归档） | standalone Xwayland 绕行架构实测：旋转 normal→90→normal 后 `steam=1/steamwebhelper=8/Xwayland=1` 存活；OSK 可手动 `SetVisible`；G3-A 原生 ARM64 Steam 到登录界面（`WaitingForCredentials - OK` 6 次）；Proton-CachyOS ARM64 371 MB 已备 | `~/projects/armlinux-gaming/docs/STEAM-PROTON.md`、同仓 `evidence/tablet-20261218/` |

## 1. 本轮同时落盘的 peer 产物（此前未提交）

- `scripts/promise-check.py` + doctor 门 66 + `versions/promise-ledger.tsv` + `.pi/AGENT-OPS.md`「口头支票检查点」（Krzysztof「where?」触发）。
- `PITFALLS #944`（Mailman 延迟补投副本：新 UID + 旧 Date + 同 Message-ID）+ `scripts/mailctl.py`（`INTERNALDATE`/`delayed_copy`/`--field`）+ `scripts/mail-style-audit.py` M8 + `versions/bot-review-sent-mids.tsv`。
- `TASKS/next/T136.md`（phoc v2 / !838 / GTK3-4 延迟调研）、`patches-userland/upstream/review-log.md` 第 16 行、`reports/ath12k-vht-p40-20261216.md` §11、`patches/upstream/m8-mdss-v8-20261213/SEND.conf` r114 CC 全集。
- 清理：`pitfalls-index.py --write`、`versions/layout.tsv`+`INDEX.md` 登记 `MIGRATED.md`、删 `qemu_gtk4-*.core`、修两文件自述与实发痕迹矛盾（门 60 S3）。

## 2. 仍未闭合并需人/等待的项

- **dwc3 v18 host role 实测**（人：OTG 设备插两个 connector + fastboot 窗口起 v18 镜像）→ 填 `@@HOST_ROLE_TEST@@` → 才可发；发送仍需 L0/user 一句。
- **phosh!2005 / pms#26**：等 guidog 上游回应（pms#26 未开 MR）。
- **a 槽 E-C/E-D**：待批准；E-D 需 H57 人按键（设备现 Linux `_b` 安全态）。
- **设备今日 05:00/05:14 suspend 失败 + 05:54 重启**：`systemd-suspend.service` 现 failed（`Device or resource busy`）；05:14 进入 s2idle 后 05:54:47 新 boot（boot_id `b3634e35…`），现状 online vk212、`systemctl --failed`=1；**只读观察**，待单独立项（勿与设备上 peer 采样并发）。
- **外发日历**：12-19 `ping-01-a2-battmgr`；12-20 `aw88461 v2`；12-21 `elden-dts v13`；12-22 `q6apm`；12-23 `ping-08`。
- **分仓观察期**：红线存量逐步清理；旧 y700 路径 ≥2 周后再删；armlinux-gaming「standalone Xwayland 启动器」脚本化。
