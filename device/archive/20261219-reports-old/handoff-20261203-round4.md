# 交接：2026-12-03 第四轮收尾（给下一个会话）

> 本文件 = 交接附件（brief 里只写关键项 + 指针）。仓 `/home/xuqianhui/y700-elden`，HEAD `81ff7c596b`，工作区 clean（仅 `scripts/upstream-blob-drift.sh` 未跟踪 = 在跑 lane 的产物）。
> 门：`scripts/check-doctor.sh --fast` = **FAIL=0 WARN=3**（存量）。设备：在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`。build-slot：`lobcorp:r414egoreg -j20` 周期性占位（`pid=0` 未验证，30 min 自过期）⇒ 本仓通常可用 `-j6`，别去动别人的槽。

## 0. 本轮已定的决策（不要重开）
1. **panel v3 4/4 = 撤回**（B 案）—— 已发 `<179630866361.3175134.11453698336357849006@mail.ustc.edu.cn>`；理由 = core 已有 `panel->prepared`，`drm_panel.c` 的 core 侧可实现（Neil 是对的）。
2. **代偿件 = drm_panel core 补丁已实发** `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>`（`patches/upstream/drm-panel-failed-state-20261203/`），等 review。
3. **M1-U6 = 合流**，已回 Gopikrishna 线程 `<179630942234.3310566.12465022023187939621@mail.ustc.edu.cn>`；**不再发原 ping**（草稿 `.WITHHELD-20261203`）。他若回「用我的形状」，我方撤回 v1。
4. **G-E3 固件许可 = 不发厂商函**（驱动 `firmware-name` 可选 + distro non-free）。
5. **droid-juicer = 采纳 `!46` 口径**（modem/bluetooth 源 + rename 到驱动名），已补 VPU 条目并推 `b8795b9`；**不新开 MR**。
6. **发信政策已解除**（用户 2026-12-03「今天开始邮件可以发」），但**ping 类先等**（用户明说「ping 的先等」）。
7. **Mobian CI**：`build_timeout` 3600→**14400**，child pipeline `1229030` 已 retry，job `10766710 build-arm64-cross` 在云端跑。

## 1. 在跑 / 待跟随
| 项 | 状态 | 下一步判据 |
|---|---|---|
| **blob 漂移门禁 lane**（子代理，跟随本会话） | 在跑，产物 `scripts/upstream-blob-drift.sh`（未跟踪）+ `archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md` | 验收：`bash -n`、`--self-test` 自证会红、≥3 个真实系列断面；**它被明令不许接 `check-doctor`**（接线由父会话裁） |
| **Mobian CI build** | job `10766710` running（14:58Z 起，预期 2.5–4 h） | 绿 ⇒ 「成功一次」到手，再决定发 salsa-ci issue（草稿 `patches-userland/mobian-ci-20261203/salsa-ci-issue-draft.md`）；红 ⇒ 读 `…/jobs/10766710/trace`，区分编译错 vs fetch 504。回滚 `PUT /projects/120653 build_timeout=3600` |

## 2. 待办（按触发条件）
| # | 项 | 触发/条件 | 指针 |
|---|---|---|---|
| 1 | A2 battmgr 第二封 ping | **12-09 起**且线程仍无人类回帖（口径已收敛为 ping、不 rebase） | `out/mail-20261203/ping-a2-battmgr.txt`（MID 已挂 v3） |
| 2 | P3 gamma LUT ping | 同上 | `ping-p3-gamma-lut.txt` |
| 3 | aw86927 ping | **12-10 起**；**先查 Lee Jones 11-27 起 10 连发是否覆盖我方改动** | `ping-aw86927.txt` |
| 4 | elden DTS v10 ping | **12-10 起**且 `qcom.yaml` 仍 0 个 `elden`；**永不发 v11** | `ping-elden-dts-v10.txt` |
| 5 | M11 pstore v2 | **12-14** 评估；出 v2 要补 `linux-fsdevel` + VFS（Viro/Brauner/Jan Kara），去掉 `linux-arm-msm`（噪声） | `TASKS/UPSTREAM.md` M11 行 |
| 6 | panel v3 1/4–3/4 | 等 **Neil 取件**（他是 panel Maintainer，`MAINTAINERS` `M:` + `T: drm-misc`）；观察 `drm-misc-next` 的 `panel-novatek-nt36536.c` blob；~**12-17** 无取件可 ping | `archive/topics/patches-upstream/…panel…`、A 报告 §R13 |
| 7 | 落点缺陷（下次投递时改） | M4-c 补 `Mauro Carvalho Chehab <mchehab@kernel.org>`；dwc3 1/3 补 `Felipe Balbi`；M11 见上 | `archive/20261219-reports-old/upstream-routing-audit-20261203.md` |
| 8 | droidloom | 只继续投 `#58`；`#83/#74/#69/#79` 回复；`#74` 要 57 复测（需设备）；`#79` 上游要拉伸截图 | `archive/20261219-reports-old/droidloom-issue48-20261203.md` §三态 |
| 9 | fd.o `#343` | 改描述（phosh/phoc 链接 404）+ 回应 RAOF/agx 的「`nav-back` 事件 vs 手势」两分法；**外发需批** | `reports/d10-monitor-20261203-f.md` §3 |
| 10 | cell-net 真 reboot 验证（5 项） | 需设备窗（断桌面 1–2 min） | `archive/20261219-reports-old/cell-net-deploy-gate-20261203.md` §9 |
| 11 | droid-juicer `!46` | 等维护者；若被要来源证明 ⇒ 切 Android 回读 `modem` 分区清单 | `archive/20261219-reports-old/droid-juicer-g-e3-decisions-20261203.md` |
| 12 | salsa `#62` | note `841321` 归属已定（当日 Mobian CI 会话的技术回复）；token = `secret-tool lookup server debian` | `archive/20261219-reports-old/pending-approvals-20261203.md` C4 |

## 3. 本轮踩过并已修/已记的坑（别重犯）
1. **checkpatch 拒绝无邮箱的 `Assisted-by:`**（`Assisted-by: pi coding agent (LLM)` / `Assisted-by: LLM` 都报 `ERROR: Unrecognized email address`）⇒ AI 披露写进 commit message 的 `---` 区（`Prepared with AI assistance (pi coding agent); reviewed and edited by me.`），trailer 只留 `Signed-off-by`。改后 preflight 全绿。
2. **`send-mail-ustc.py` 每次运行重生 Message-ID 且不落日志** ⇒ 发送必须 `| tee out/mail-<日期>/sent-<name>.log`；已丢的 MID 可从 USTC **`Sent Items`** 箱（UTF-7 `&XfJT0ZAB-`）按 `SINCE` 回读补回（本轮 panel UID 497 / m4c UID 498 / m1u6）。
3. **lore 被 Anubis 挡**（`/raw` 403、`t.mbox.gz` 404、headed 浏览器也在解 PoW）⇒ 归档复核改走 patchwork API 或等列表回送进 INBOX。
4. **`drm-misc-next` 与 mainline 的 `drm_panel.c` 行号不同**（576/596/678 vs 661/681/763）⇒ 引用行号前必须分别现取；补丁正文干脆不写行号。
5. **`linux-pstore@vger.kernel.org` 不存在**（MAINTAINERS 无 `L:`、lore 404、vger 304 列表 0 命中）⇒ 以后别再「投 pstore 列表」。
6. **gate.sh 的 `cd ../..` 深度**（脚本在 `.pi/plans/<dir>/`）已由 C lane 修为 `../../..`；且 `check-doctor | grep -q` 在 `pipefail` 下会假红 ⇒ 先取输出再 grep。
7. **`build-slot` 里 `pid=0` 且无编译进程的槽 = 僵尸**，`drop --force` 可清；但 `lobcorp` 会周期性重占 `-j20`，不要反复动。

## 4. 本批产物索引
- 批次账：`.pi/plans/2026-12-03-第四轮-域级派发/{PLAN.md,gate.sh}`（gate rc=0）
- 待办/待批总表：`archive/20261219-reports-old/pending-approvals-20261203.md`
- 外发报备与发送日志：`out/mail-20261203/{SENT.md,sent-*.log,APPROVAL-REQUEST.md}`
- 5 lane：`reports/{upstream-ready-check,d10-monitor-20261203-f,bot-review-sweep-20261203-d,droidloom-issue48,cell-net-deploy-gate}-20261203*.md`
- 复核：`archive/20261219-reports-old/round4-verification-20261203.md`（gate rc=0、5 lane 抽样全复现、P0/P1=0）
- 落点审计：`archive/20261219-reports-old/upstream-routing-audit-20261203.md`
- 文稿：`archive/20261219-reports-old/upstream-drafts-20261203.md` + `out/mail-20261203/*.txt`
- CI：`archive/20261219-reports-old/mobian-ci-failure-20261203-b.md`
- 备料：`patches/upstream/drm-panel-failed-state-20261203/`（**已发**，不是备料了）+ `archive/20261219-reports-old/drm-panel-core-prep-20261203.md`
