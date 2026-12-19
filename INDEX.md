# 工作区索引 — TB322FC "elden"（SM8750P）固件与驱动研究

> **入口。** 新会话：**§0（现在一页）→ §2「入口阶梯」**（含时间序权重）→ 需要细节再进对应文档/专题档案。
> **唯一入口 = 本文件**；根目录 = 入口 `INDEX.md` + 项目身份 `AGENTS.md` + 公开 `README`/`PROGRESS`（**公开门面，agent 默认不读**），**7 个角度文件夹**（`DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/`），各自 `README.md`（策展 SSOT）+ `sessions/`（会话进度）；标准见 §2。
> 2026-10-03：git 纳管 + 文档收敛（12→6）；自检 `scripts/check-doctor.sh`；不再有 SQLite/生成物。

> **历次轮次日志（2026-11-29 → 2026-12-06，21 段）逐字下沉** → `TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md` §A（本文件只留最近 1 段 = 2026-12-07 第三十九轮；更早各轮不再进本文件）

> **📚 2026-12-05 全天轮次的逐轮叙事已逐字下沉**（原 `INDEX.md` 77–145 行）→ `archive/topics/INDEX-§0-20261205-轮次下沉.md`
> （本仓内简称 **`INK-§0-20261205-轮次下沉`**＝第二十六轮 lane b 门 B4 的 grep 串，改名请同步 `gates/_common.sh`）；零删改，抽段区间 / sha 对 / 回滚见 `reports/doc-trim4-20261205.md`。当日读数查那里，**不要据此判现状**。

> **★ 2026-12-07 06:0x– CST（第三十九轮：T111 收口 / 上机回归 / 门禁拆分；需求 = 可上机、不发邮件、一个子代理拆门禁）**（账 = `TASKS/sessions/2026-12-07-第三十九轮.md`，gate `a/b/c` 全绿色）：
> ① **T111 结项**：全树 `bot-review-check` 从 **rc=2（未核 1）→ rc=0（未核 0）**，唯一成因 = `v4l2-compliance-iris-20261127/V3-SEND.md` 里一句人话占位串被正则当真 MID（真发记录其实齐全）——修文档不改工具，`reports/t111-close-r39-20261207.md`。
> ② **上机回归**：`device-regression.sh` **9 PASS / 0 FAIL / 1 SKIP**（首跑 2 FAIL 定因 = 屏 DPMS Off，唤醒后转绿）+ G1-39 两条持久化面 boot 后仍生效（`tcp_mtu_probing=1` / `mtu 1400` / `problems=0`）+ droidloom `Android is ready`，`reports/device-regression-r39-20261207.md`。
> ③ **门禁拆分**：唯一子代理把单体门拆成 `gates/{a,b,c}.sh` + `_common.sh` + 薄调度器，`round-gate-split --check` rc=0、`--all` rc=0、删入口阴性对照 rc=1。
> ④ 零外发（无邮件/MR/issue 评论）；设备动作仅只读 + 一次唤醒屏。

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-12-19 17:0x CST（离开 Denial Mobile：设备已刷回回滚件恢复 vk212（14 s SSH，`uname -r`=7.4.0-rc6-…g0c176e8fd5eb，boot_b 读回 sha=`d7265948…`）；主线可复用经验 10 条已逐条核验留档 `archive/20261219-denial-line/denial-mainline-lessons-20261219.md`；Denial 线停止推进、保持未 push；未外发））
> **★ 2026-12-19 18:0x CST（事故记录与收尾：phosh+mobian 重建走错路；PITFALLS #948/#949/#950；本轮不再上机）**：
> ① 错误：为绕 sudo 复用 11-19 旧 minbase 镜像（旧 UTS 7.3.1 / 旧包 / 6 GiB 旧布局，#948）；已证 fastboot 认识 `denial`（`partition-size:denial=0x60873FB000`）仍走 `fastboot oem edl` + `qdl write 0/22651904`（#949）；`qdl reset` 报 `Command aborted` 后设备无 18d1/05c6/USB-NCM/SSH，需用户物理进 fastboot；主机 qemu 全量装 151 包违反「先最小系统、平板原生装」且在 step 4 overlay 失败（`rsync … /lib: Too many levels of symbolic links`），残留 root 属主半成品 `/opt/elden/mobian-rootfs-20261219`（3.0 G 待清，#950）；
> ② 保住的：Denial 根备份双份（本地 ext4 sha `5d7af0fc…` + 状态包 `cc8d0d53…` + WiFi 配置）与云盘包 `pan:backup/os-images-20261219/denial/`（7 对象，主件 863,834,692 B sha `1246c564…`，`rclone check` 0 diff）；`boot_b` 未动仍 `d7265948…`；GPT 未动；
> ③ 正确恢复顺序与封存状态 = `reports/incident-20261219-mobian-rootfs-mistake.md`（新最小根用当轮 sid+stage-debian/vk212 → 写盘先试 `fastboot flash denial` → 平板原生装）；PITFALLS 条目 `PITFALLS/sessions/948-*`、`949-*`、`950-*`；本轮仅文档改动、**未触设备**。
> **★ 2026-12-19 17:4x CST（r140：Denial 进度入库 + 完整 mobian+phosh 前置）**：
> ① Denial 线已记录（`archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`，commit `3cb03658b8`）；
> ② 设备只读备份（用户口径：再生件不备份）`out/denial-rootfs/backup-20261219/denial-device-state-20261219.tar.zst` 59,566,902 B sha `cc8d0d53…`（1480 条，仅非再生状态面；3 个关键件 sha 与设备逐字节 MATCH；`/home` 11G 与 `/root` 4G 跳过）；
> ③ `versions/phosh-inservice-manifest-20261219.tsv`（5 件 fork 件 + mesa + vk212 内核/模块/回滚件 sha 全量对齐；现设备实测 trixie 原件 phoc 0.46.0-1 / phosh 0.46.0-3+deb13u1）；
> ④ `rootfs/debian/build-rootfs.sh` 桌面档 fstab 门禁参数化（`ROOTSPEC=LABEL=linux`），dry-run rc=0；根真重建需 sudo（hub 会话 `sudo_exec` 不可用）⇒ 待用户主终端跑一条后台命令（见报告 §3）；回滚点核对发现 `denial-layout` 所引 `rollback/` 不存在，真回退表 = canonical GPT + `pre-write-*.bin`；本轮零写盘/零外发。报告 `reports/mobian-phosh-rebuild-r140-20261219.md`。
> **★ 2026-12-19 17:3x CST（Denial Mobile 线进度记录落盘）**：进度总账 `archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`（§0 现态：SSH 可通、vk212、`/etc/debian_version`=13.8、`/` 22G/380G、`systemctl --failed`=1 `kdump-load.service`；G-D1 ✅ / G-D2 🟡 Step2 挂死未过 / G-D3 🟡 设备等价落地+phonewave 草稿 / G-D4 issue 7/7 已提、PR 0 投递；资产 sha 重算；交接 = phosh+mobian，先只读备份 Denial 根增量再重建根）；线收束保持未 push；零设备写/零外发。
> **★ 2026-12-19 17:0x CST（Denial 线收束：主线经验逐条核验 + 离开 Denial Mobile）**：
> ① **主线可复用经验核验**（`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`）：候选 10 条对主线 `~/src/qcom-for-next`（7.4-rc1 `1745cacf8`）原文逐条核验 = 直接成立 2（L1 提交拆分、L10 SoB/DCO）/ 需改述后成立 8（L2–L9）；Denial 私有契约单列不带走；
> ② **复核**：`archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md`（reviewer 只读二次核验，PASS-WITH-NOTES：P0=0/P1=4/P2=7/补漏 16 条，已并入报告）；
> ③ **离开 Denial Mobile**：已刷 `boot_b`=回滚件 `d7265948…` → reboot 后 **14 s** SSH 上线，`uname -r`=7.4.0-rc6-…g0c176e8fd5eb，设备侧 `dd` 读回 boot_b sha 一致；设备根仍 Debian 13 trixie + Denial（LUN0 `denial`），`systemctl --failed`=1（`kdump-load.service`，需重装 kdump 部署件）；`linux-perpetua` `elden-port` 25 枚与 phonewave `devices/elden/` 草稿留本地未 push；下一步按 `reports/phosh-mobian-return-prep-20261219.md` 重建 phosh 根；
> **★ 2026-12-19 16:20–16:3x CST（r138：Denial 二分 s1 仍挂 + 变更面盘点与收尾）**：
> ① **二分 s1**：分支 `bisect-s1-arm-smmu` @ `elden-port` 232ef1ad5，仅 `git checkout cbe971771^ --` 回退 `arm-smmu.c`/`arm-smmu-qcom.c`/`arm-smmu.h`（+5/-103），其余 24 枚与官方 config/DTS 全不动；构建 rc=0 Image 50,153,984 B；替换官方 Step2 boot.img（`--verify` = only-kernel-differs，cmdline/ramdisk/dtb 相同）；签后 sha `a22fbf08…` 刷 `boot_b` 写 OKAY → reboot → 观察至 114 s 无屏幕（用户）/lsusb 无 18d1/05c6/SSH 不回 ⇒ **arm-smmu 新码非单独充分原因**；已排除项汇总：handoff 全段、pstore/early-gadget、arm-smmu 单独；下一刀 = 整枚 revert `cbe971771`（含 clk orphan reparent/aw99706/coresight/mc-entity）或 DTS mdss（0ff1c720f）或 commit 组粗二分；设备现停 `boot_b=a22fbf08…` 挂死内核，待用户物理进 BL 刷回滚件 `d7265948…`；报告 `archive/20261219-denial-line/denial-step2-r138-20261219.md`，trial record NOROUTE；源树已切回 `elden-port`；
> **★ 2026-12-19 16:10–16:2x CST（r137：Denial pstore-fixed 上机 + 五条 E 门登记 cross-project-gate）**：
> ① **Denial 上机**：回滚件 `d7265948…` → 12 s SSH 上线 vk212（读回 sha 一致、failed=0）→ 软路径 12 s 进 BL → 刷 pstore 修复件 `cbedab39…`（`PSTORE_BLK=y`+`PARTLABEL=pstoreblk`+`best_effort=Y`+`elden_early_gadget=1`）→ **180 s 零 USB 枚举/SSH 不回/仅背光** ⇒ 挂点早于 early gadget 与 pstore late_initcall；合并 r136 已排除 handoff 全段；下一步转新树驱动/DTS 二分（首疑 arm-smmu 新码/mdss GDSC/dwc3-qcom+ucsi）；设备现停 `boot_b=cbedab39…` 挂死内核，待用户物理进 BL 刷回滚件；报告 `archive/20261219-denial-line/denial-step2-r137-20261219.md`，2 条 trial record；上游 25 commits 未 push/未开 PR；
> ② **E 门登记**：`~/cross-project-gate/config/gates.json` 追加 5 条 `y700-e-*`（family=E/project=y700/mode=plan-only，entry 指 `reports/artifacts/android-gates-20261219/` 脚本真实路径，last_measured 2026-12-19 rc=0）；计数文档同步 35→41；`cpg gates audit`=41/41 PASS rc=0、`gates audit --selftest` 13/13 rc=0；`cpg selftest` 仅因前序外部 oracle-lock 两条漂移 rc=1（与本改动无关）；回执 `reports/android-gates-registration-20261219.md`；未接线（mode=plan-only）；
> **★ 2026-12-19 16:01–16:2x CST（r136 两线：Denial 上机对照 + 安卓证据归因/E 门草案）**：
> ① **Denial 上机**：刷回滚件 `d7265948…` 回 vk212（25 s SSH、boot_b 读回 sha 一致、failed=0）→ 软路径 12 s 进 BL → 刷 `ARM64_FDT_HANDOFF=n` 对照件 `fb4c0978…`（配置 diff 仅 3 行）→ **181 s 无 USB 枚举/SSH 不回/仅背光** ⇒ `CONFIG_ARM64_FDT_HANDOFF=y` 整段排除，挂点收敛到新树驱动/DTS/built-in probe（首嫌 `cbe971771` arm-smmu 新路径、mdss GDSC+iommus、dwc3-qcom/ucsi）；设备现停 `boot_b=fb4c0978…` 挂死内核，待用户物理进 BL 刷回滚件；下一发首选 pstore 修复件 `cbedab39…` 或驱动/DTS 二分；报告 `archive/20261219-denial-line/denial-step2-r136-20261219.md`，2 条 trial record；仍 25 commits 未 push/未开 PR；
> ② **安卓证据复核+L2**：24 条事件复核 = 实证 19 / 需纠正 5（#6/#8/#10/#18/#21）；8 类模式 = 实证 6 / 需纠正 2（R3/R7）；五条 E 门草案（GPT-COVERAGE/BACKUP-SUFFICIENCY/RC-PROPAGATION/POST-STATE/HIGHRISK-REGISTRY）已出并各自 selftest rc=0（10/10/7/7/13 cases，汇总 rc=0，未接线）；产物 `reports/android-line-evidence-audit-20261219.md`、`reports/android-line-gate-drafts-20261219.md`、`reports/artifacts/android-gates-20261219/`；
> ③ 本批落盘：3 份新报告 + 草案脚本/夹具 + trial records；`reports/README.md` 已重生（1711 篇）；未改现有 scripts/门禁。
> **★ 2026-12-19 15:45–16:1x CST（r135 三线：Denial Step2 r135 / phosh+mobian 备料 / 安卓历史复盘；未 push 未外发）**：
> ① **Denial L1**：设备在 fastboot 时先刷回滚件 `d7265948…` 回 vk212（21 s SSH 上线，boot_b 读回 sha 一致、`systemctl --failed`=0）→ 软路径 9 s 进 BL → 刷 nohandoff 对照件 `e5b67321…` → **253 s 无 USB 枚举/无 SSH/仅背光**（用户目视）；按 §8.5 判读挂点与 handoff own_tree 换树路径无关（残余例外：`fdt_handoff_check(stock)` 非 NOTFOUND 走 `while(true)`，待 `ARM64_FDT_HANDOFF=n` 对照件二选一）；离线已备两枚诊断件 `fb4c0978…`（HANDOFF=n）与 `cbedab39…`（pstore 修复版）；设备现停 nohandoff 挂死内核，需用户物理进 BL → 刷回滚件 vk212；报告 `archive/20261219-denial-line/denial-step2-r135-20261219.md`，2 条 trial record；上游 `linux-perpetua` `elden-port` 仍 25 commits 未 push，PR 诚实状态修正稿在 `out/denial-step2-20261219/r135/pr-linux-perpetua.updated.md`，Step2 未过前禁止 push/开 PR；
> ② **phosh+mobian L2**：只读接续备料 `reports/phosh-mobian-return-prep-20261219.md`：phosh 根在设备上已不存在（`linux17` 12-18 被删；LUN0 仅 386.11 GiB `denial`，16/16 条目满），未收口 17 条（10 在飞 / 3 待裁 / 4 设备侧），回切顺序 = 恢复 vk212 → 备份 Denial 根增量 → 主机重建 phosh 根（`ROOTSPEC=LABEL=linux`）→ 才能覆盖写；
> ③ **安卓线 L3**：只读复盘 `reports/android-line-history-retrospective-20261219.md`：24 条事件 / 8 类反复模式（6 类 ≥2 次）；最硬根因 = 破坏性写操作无机械判据 + 失败 rc 被管道吞 + 收尾/交接不查脏树/门禁/record；12-18 五条 E 门仍未落地；
> ④ 本批落盘：三报告 + 既有 denial 报告并指向 TASKS/README 指针；`reports/README.md` 已重生（1708 篇）；`reports/trials/index.tsv` 增 2 条 r135 record；`out/denial-step2-20261219/r135/` 日志 17 件。
> **★ 2026-12-19 15:5x CST（Denial Step2 首次上机失败 / 调试内核 / 归因 / 交接插件报告；未 push 未外发）**：
> ① 写盘实绩：`flash-b.sh` 写官方 Step2 件读回 sha `e17853d0…` → 重启后 6 分钟无 USB 枚举、仅背光、SSH 180s 不回 → 用户进 BL 刷回滚件 `out/denial-step2-20261219/boot_b-rollback-vk212.img`（sha `d7265948…`）回 vk212；
> ② 调试内核（`CONFIG_PSTORE_BLK=y` + `elden_early_gadget=1 pstore_blk.blkdev=/dev/sda18 pstore_blk.best_effort=Y`）签后 sha `eafb1595…` 写入，重启仍仅背光无 USB（设备现停在它，**待用户长按电源进 BL 后刷回滚件**）；
> ③ 子代理归因 `out/denial-step2-20261219/rootcause-analysis.md`：全天无内核 OOM（15:17:53 systemd-oomd 杀 Steam scope，早于刷机 8 分钟，无关）；Wine 占 USB 已否证（设备侧 ABL fastboot bulk 卡死）；pstore/blk 三硬事实（best_effort 默认 false、内建路径必须 `PARTLABEL=pstoreblk`、late_initcall 与 UFS 竞态）；**父会话校正 §B4**：在机 live FDT root 为 `lenovo,elden/qcom,sm8750`（PITFALLS #600/#601），handoff 走 own_tree 保留 bootargs，非「cmdline 被换成内置 DTS bootargs」；优先排查 own_tree/setup_fdt_handoff 与 arm-smmu/mdss-GDSC/dwc3-ucsi 新改动；
> ④ 设备 `slot-attr.py` 缺 `partlun.py` ⇒ `mark-successful b` 一直失败（独立欠账）；
> ⑤ 交接插件负向干扰报告已落盘并投递 plugin 侧：`/home/xuqianhui/pi-plugins/.pi/plans/handoff-interference-20261219/REPORT.md`（6 条：人工门对话被打断、过期 next marker 矛盾注入、acceptance 假阴性、human 字段丢失、脏树重复噪声、pointer 文案时序）；详见 `archive/20261219-denial-line/denial-k1-port-20261219.md` §8。
> **★ 2026-12-19 14:0x CST（Denial Step2 前设备 fastboot 通道卡死排查；无写盘）**：fastboot `getvar all` 首条成功后 bulk 挂死（device-side ABL）；Wine `winedevice.exe` 曾持有 USB fd 但已否证为因；`usbreset` 无效，用户物理重进 BL 后恢复；详见报告 §7/§8。
> **★ 2026-12-19 12:2x CST（Denial 线 elden 开箱即用 PR/issue 备料整理，只整理未投递）**：
> 报告 `archive/20261219-denial-line/denial-pr-prep-20261219.md`。通道 = `linux-perpetua` device PR（perpetua/v7.3，先合）→ `phonewave` devices/elden PR（main，后提）；`denial` 只 issue。账号 `xiaquwan1001` 两仓 `push=false` ⇒ fork 后 PR。
> 现状：两仓克隆干净（`~/src/denial/{linux-perpetua,phonewave}`）；参考核 `out/kernel-r102/wt` delta 160 文件（26 新增 / 134 修改），新增件 17 项 perpetua MISSING / 9 项已 PRESENT（touch 用上游 `nt36536/`）；DTS 无 `/chosen/fdt-handoff`，stock tree 需按 reconstructed 路径重建（`backup/stock-elden/dtb` + `backup/official-rom-15.10.259`）。
> 工作分解 K0–K5 + P1–P2 + D1–D2 与门禁/投递流程见报告 §1–§5；待决 = 设备窗口、sensors 诚实标缺口（#692/#694）、7.4-rc6 vs 7.3.7 版本差 triage。
> **★ 2026-12-19 13:4x CST（Denial PR 备料第二批：series 整理 25 枚 / Step2 离线产物 / phonewave 草稿 / PR 草稿+receipt，未 push/未投递/未写设备）**：`~/src/denial/linux-perpetua` `elden-port` HEAD `232ef1ad5`（25 枚，binding 已拆 5 枚、去 `force_hz` module_param 与 WCN7861 yaml 残留、DTS/comment 修复；逐 commit checkpatch 0 error/0 warning，仅 5 MAINTAINERS advisory）；`LOCALVERSION=-devices1-elden` 构建 rc=0 零 warning（Image 50,153,984 B）；`devices/check elden ... origin/perpetua/v7.3` 42 ok / 1 FAIL（identity vs erhai）/ 5 skip，handoff/test 本机×fixture rc=0、交叉 rc=2；Step2 release `out/denial-step2-20261219/releases/devices-1-elden/`（77M）；phonewave `devices/elden/` 草稿 5 件（tests 全绿）；PR 草稿 `out/denial-pr-20261219/pr-linux-perpetua.md` + `upstream-gate check` rc=0（FAIL=0/WARN=4，receipt 同目录）**未开 PR**；报告 `archive/20261219-denial-line/denial-k1-port-20261219.md` §6。
> **★ 2026-12-19 13:2x CST（Denial PR 线 K0/K1 执行：fork + linux-perpetua elden 端口 20 枚 commit，未 push/未外发）**：分支 `~/src/denial/linux-perpetua` `elden-port` HEAD `cebc30376`；`Image+modules+dtbs` rc=0 零 warning（50,153,984 B）；`devices/check` 38 ok / 1 FAIL（identity vs erhai，行为面 handoff/test 交叉 rc=2）/ 5 skip；checkpatch 0 error / 26 warning（binding 需拆 patch + 行宽）；fixture/产物 `out/denial-pr-20261219/`，报告 `archive/20261219-denial-line/denial-k1-port-20261219.md`（含 Step 0 重建、已跳过件与下一批 TODO）。
> **★ 2026-12-19 11:5x CST（r134 三 lane，全主机侧、零外发；一页 = `reports/round-134-summary-20261219.md`）**：
> ① **lane A GTK GDK 挂点最小补丁（选项 B）**：本地 GTK 4.25.2 fork（`~/src/gtk10010`）改动 10 文件（代码面 9 文件 +161 行 + vendored XML 186 行）；补丁 `patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（+347）；`wayland-scanner --strict` rc=0、`meson setup --wrap-mode=nodownload` rc=0、`ninja -j8` 链接 `libgtk-4.so.1.2502.0` rc=0、`nm -D` 导出 `gdk_surface_set_navigation_availability` + 两枚举（系统 GTK 4.22.4 阴控 0）；诚实边界 = 无合成器真往返、未 arm64/GIR/单测。
> ② **lane B comm-monitor 补 fd.o 面 `fdowp`**：`scripts/comm-monitor.py` FACES 六→七（仅只读 GET/GraphQL）；`--selftest` 8/8 rc=0、doctor §57 A1–A4 全 ok；live 只读读数 #343 `total_notes=21`（human 20 / system 1）、末条 Quackdoc `2026-12-18T21:00:47Z`、无新发言。
> ③ **lane C #343 Draft MR 本地备料包**：`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/` 9 文件（`navigation-intent-v1.xml` = 规范稿逐字节 `be305b06…`；`xx-navigation-intent-v1.xml` 7 行 `wp_`→`xx_` 机械改名；commit/MR 描述与 #343 描述修正草案）；scanner `--strict` 五模式对两份 XML 10/10 rc=0；口径 = per-surface 已裁定，prefix 先走 `experimental/`+`xx_`；**只等用户批准外发**。
> ④ 复核 = `reports/review-r134-20261219.md`（PASS-WITH-NOTES，P0=0/P1=0/P2=7；B-1/C-1 已修，其余记录在案）；台账 T85/UPSTREAM 旧状态行已同步；未 commit 前工作区含本轮与前序脏面（父会话收口统一提交）。
> **★ 2026-12-19 09:3x CST（T141 已修；ping-01 仍顺延 2026-12-24）**：
> cpg `upstream check` 增 `--waive K1=<理由>`（白名单 K1、理由非空、receipt 记 `waivers`）；preflight `--allow-verbose` 同源接 G10 K1。
> 自测：cpg selftest **52/52**、preflight selftest **8/8**；ping-01 v17 阴控（无豁免）G10 RED rc=1 → 带豁免 `PREFLIGHT_OK` rc=0（receipts `…012740Z`/`…012810Z`）。台账 T141=done；报告 `reports/ping-01-20261219-gate-red.md` §5；12-24 当日仍三闸现跑。
> **★ 2026-12-19 09:3x CST（12-19 ping-01-a2-battmgr 当日执行 → G10 红门 → 顺延 2026-12-24，零外发）**：
> gate.sh 刷新 D4 guard 83→89 后 rc=0；ping-day 干跑 5 收件人/17 行/813 B/纯 ASCII/In-Reply-To 在；当日 `send/rate.py --check` rc=0（5 键 clear）、订阅三行 confirmed、§FACTS torvalds/next 均 0；**唯一红门 = `scripts/send/preflight.sh` rc=1**：G10 `cpg upstream check --profile y700-kernel` 的 K1 对历史冻结补丁（11-29 v17，无新 diff）判 RED（msg-style 段落 6>3），`--allow-verbose` 只降 G5 不接 G10；按 boot 指令顺延并报备，未 request/approve/send；`CALENDAR.tsv` ping-01 → 2026-12-24（该日 `rate.py --check --date 2026-12-24` rc=0），根因台账 T141；报告 `reports/ping-01-20261219-gate-red.md`。
> 设备/网络：`adb` 仅他人机 P40、`fastboot` 空、`ssh 192.168.7.1` 超时 ⇒ 与 `DEVICE/README.md` §1.1 一致（本机平板无可用 Linux）。
> **★ 2026-12-19 09:0x CST（Denial rootfs setuid/setgid 被 `chown -R` 清掉 → sudo 不可用）**：
> 根因 = `scripts/denial-rootfs-build.sh` 的 `do_fixown` 全树 `chown -R root:root`（`chown` 清 s 位与 file caps，并盖掉 shadow/mail/messagebus 等属组）；
> 设备 live 已按 21:20 tar 基线恢复 38 项（18 个 s 位 + 属组 + `/init`）+ gst-ptp-helper cap + ping sysctl drop-in；
> 验收：`sudo -n id` uid=0、`ping` rc=0、suid=19、`systemctl --failed`=0。脚本已改安全 chown + `do_image` 20 项属性门；
> `out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img` 已修补（sha `5d7af0fc…`，sparse `c4f32992…`）。报告 `archive/20261219-denial-line/denial-rootfs-suid-strip-20261219.md`；
> 余 = 主机 `/opt/elden/denial-rootfs` 树需 `sudo bash /tmp/fix-host-denial-rootfs.sh`（或全量重建）。
> **★ 2026-12-18 23:5x CST（Denial Mobile 能力补回：传感器/中文输入法/Vulkan 根治/droidloom 67/x86-Steam）**：
> ① **Vulkan 段错误根治**：根因 = Turnip `tu_memory_emit_report()` 在 `VK_EXT_device_memory_report` + lazy memory（`mem->bo==NULL`）解引用（`tu_device.cc:3570`）；自实现 backport（Mesa main 同源 `78f9b71d` / MR !42828）上机 PASS：`vulkan_frames=100 gles_frames=0`、`Outputs 1/1 active`、`grim` 3.5 MB、无 SIGSEGV；`/etc/denial/session.conf` 已去 `DENIAL_NO_VULKAN=1`。报告 `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`（前序 `archive/20261219-denial-line/denial-vulkan-20261218.md`、补丁 `patches/userland/mesa-turnip-lazy-memory-report-20261218/`），已回帖 `denialwm/denial#392`（comment-7845672539，`upstream-gate check` rc=0）。
> ② **中文输入法**：fcitx5 用户服务 + rime-luna-pinyin + profile `DefaultIM=rime`；uinput 真键盘 `nihao`→`你好`（`e4 bd a0 e5 a5 bd 0a`）；报告 `archive/20261219-denial-line/denial-ime-20261218.md`（入口 `scripts/denial-ime-harden.sh`）。
> ③ **传感器/自动旋转**：`HasAccelerometer/HasAmbientLight/HasProximity` 全 true，`elden-sensorspd`/`iio-sensor-proxy` active；报告 `archive/20261219-denial-line/denial-sensors-20261218.md`。
> ④ **droidloom 67 补装**：9/9 判据 PASS、`droidloomctl status` = Android is ready、adb `10.177.0.2:5555 device`；报告 `archive/20261219-denial-line/denial-droidloom-20261218.md`。
> ⑤ **x86/Steam**：box64 0.3.4 通过 x86-64 busybox；Steam ARM64 客户端到 `WaitingForCredentials`（登录=人工门）；报告 `archive/20261219-denial-line/denial-x86-20261218.md`。
> ⑥ **设备现态**：Denial root 固件恢复自定义 tplg（`c6fffdbc…`）/haptic（`7f81d4b1…`）并补回 `qcom/vpu/vpu35_p4.mbn`（`9f6352d5…`）；人工门 = Steam 登录、OSK 逐键触控、自动旋转端到端。
> **★ 2026-12-18 19:2x CST（Linux 重建方案 / Denial 生态调研；只读，零写盘）**：
> ① **Linux 重建方案落盘**：设备现态 = fastboot `HA2EXB0E`、SSH 不通、无可用 Linux（`linux17` 已毁）；核过 LUN0 pre GPT 含 **18 分区**（`linux17` 193.0 GiB @LBA `73277435..123871226`、`userdata` 256.7 GiB）、minbase ext4 6,442,450,944 B O_DIRECT sha `abf96ec4…` 与 `.sha256` 一致、vk212 启动件 `1718a8fe…`（86,257,664 B）+ 全量 ramdisk/模块包齐 ⇒ 路线 = `linux-gpt-apply --restore` 写前快照 → EDL 写 minbase/主机重建根 → 签 vk212 写 `boot_b` → 整套模块 → daily-baseline + deploy-desktop-shell + Mesa + overlay；最小化 9 坑与验收门见报告 `reports/linux-rebuild-plan-20261218.md`。
> ② **Denial 生态整理**：`denialwm/denial` v0.7.4（2026-12-17，1828★）已有 Debian 13 ARM64 官方签名 APT 包；mobile profile 走 `DENIAL_SHELL_PROFILE=mobile`，旋转走 `steinerd`→`iio-sensor-proxy` 回退，不捆绑中文输入法；`phonewave`（服务/设备/整机镜像）与 `denial-apps`、`linux-perpetua` 接受外部 PR，`denial`/`droidloom` 不接受 PR；整机镜像 = 共用 Arch rootfs + 共用 init_boot + 每设备 boot，官方设备表无 TB322FC，最近似平板 `iceland`（1904×3040/NT36536/sensors=adsp/rtc-offset）可作设备模板；结论 = 在 Debian 13 + vk212 根上并行试 Denial、保留 Phosh，不直接刷 Arch 镜像；详见 `archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`。
> ③ **Denial Mobile 已上机跑通（vk212 + Debian trixie 根）**：LUN0 `denial` 386.11 GiB 装 trixie+Denial，`greetd`/`deniald` 在线、`Outputs 1/1 active`（1904×3040@165 Hz，中文欢迎页）；本轮修音频 Speaker/mic（UCM2+WirePlumber wait/selfheal）、haptics（elden-hapticd+ffrumble）、kdump（kexec_crash_loaded=1）、USB-NCM 默认路由动态发现（宿主租约 .9）、net-up 无凭据不再 failed、time-baseline 离线/与 time-sync 互斥，`systemctl --failed`=0；宿主 NAT 未开（需 sudo）与 WiFi 凭据/物理触控属人项，Denial 初始 Vulkan 段错误用 `DENIAL_NO_VULKAN=1` 规避；详见 `archive/20261219-denial-line/denial-mobile-elden-20261218.md`。
> **★ 2026-12-18 15:2x CST（安卓 a 槽专线 E-F/E-G/E-H）**（报告 = `reports/android-aslot-rawdump-rootcause-20261218.md` §0–§6）：
> ① **E-H 根因定案**：20 KiB debug 补丁（强制 adb 早启）写后读回 5/5 OK，+32 s adb 上线；logcat 钉死 zygote 死在 `SystemServiceRegistry` `NoClassDefFoundError`（前置：`boot-framework-adservices.art` component_count=31 > allowed 30）。根因 = 原厂 super 内 `/system/apex/com.android.ondevicepersonalization.capex` 损坏（deflate 流 offset `0x269000` 起 57 344 B 全零 = rawprogram 14 扇区空洞 345466..345480；v1 super 同 md5 `c4d669f3…`）→ 该 APEX 未挂载 → BOOTCLASSPATH 缺 `framework-ondevicepersonalization.jar`（50 vs 51）。
> ② **下一步（E-I）**：换入完好同版本（`360499999`）`com.android.ondevicepersonalization.capex`（super offset `1 041 797 120` = LUN0 4K LBA `344849`，6 459 392 B）并读回校验。
> ③ **设备收尾（差物理复位）**：pre LUN4 GPT 双表（`e896ade2…`/`75aeb89e…`）已写回 + misc head 4KiB 已清零；reset 后仍进 fastboot 且 USB fastboot 栈不响应（getvar 管道截断所致），待用户长按电源 10–15 s 复位后核实 Linux `_b`；super 保留 20 KiB debug 补丁（pre 5 块在 `debug-patch/pre/`）；vbmeta_a/metadata 维持 E-G 状态。
> **★ 2026-12-18 13:0x CST（r132：4 lane）**（一页 = `reports/round-132-summary-20261218.md`，逐轮 = `TASKS/sessions/2026-12-18-第132轮.md`）：
> ① **suspend 取证（只读）**：两条 journal 不同 boot —— 上一 boot 电量耗尽 → ABL `Reset by PSHOLD` 掉电关机；当前 boot RTC 丢钟慢 3297.98 s，`upowerd` 0% 电量请求 suspend 被 alarmtimer 2 s 门限 −EBUSY 拒（`suspend_stats` fail=2 `alarmtimer.0.auto` errno=-16）；报告 `reports/suspend-fail-20261218.md`。
> ② **邮件监控+预检（零外发）**：M8 v8 lore 4/4 归档 2026-12-18T04:33:00Z；新 sashiko 3 封（Low×3/Medium×1，待 triage=B31）；phosh!1563 guidog note 2969324 方向性负评（建议暂停该线=T139）；Konrad 12-16 v10 DTS 3 条未入账（影响 12-21 v13=T140）；12-19 ping-01 预检 rate rc=0、`gate.sh` 仅 D4 旧 guard 需 `--refresh-guard`、信封 5 收件人/17 行/813 B 纯 ASCII、msg-style GREEN；报告 `reports/mail-monitor-prep-20261218.md`。
> ③ **gaming 启动器**：`~/projects/armlinux-gaming` commit `67b3e84`+`ce0eaa7`（standalone Xwayland+Steam 启动器、OSK 开关；selftest 8/5；未上机；未 push）。
> ④ **phosh 红线清理2**：`~/projects/armlinux-phosh` commit `cd36504`+`ffeb992`：redline 204f/899h → 188f/845h；`a11y-click --selftest` 19/19。
> ⑤ 复核 = `reports/review-r132-ACD-20261218.md`（A/C/D PASS-WITH-NOTES，P0=0/P1=0/P2=8，关键项已修）+ `reports/review-r132-B-20261218.md`。
> **★ 2026-12-18 12:4x CST（r131：分仓 / phosh!2005 / pms#26 / dwc3 v18 / M8 v8 实发）**（一页 = `reports/round-131-summary-20261218.md`，逐轮 = `TASKS/sessions/2026-12-18-第131轮.md`）：
> ① **分仓 6 个 `armlinux-*` 落地**（USTC public，本地=远端 HEAD / clean / `redline-check` OK）：atl/phosh/ime/droidloom/waydroid/gaming（Limbus+Steam/Proton）；`MIGRATED.md` 已登记；红线首轮 ratchet（atl 98→95、phosh 928→899、ime 447→441、droidloom 619→602、waydroid 185→185、gaming 369→371）。
> ② **phosh!2005 第三轮**：按 guidog 12-17 四条改（还原无关缩进/拆 2 commit/去 g_assert 程序流）→ rebase `main@cb545cc` → 推 `521037e`（`999ef42`+`521037e`）；编译 rc=0；回帖 note 2969966/2969967；4 讨论 resolve。
> ③ **pms#26**：应用行副标题 desktop id → Comment（空值不设 subtitle）；chroot 384/384 + 2/2 test PASS；回帖 note 2969970；未开 MR。
> ④ **dwc3 v18**：Thinh 12-18 回信要求 host+device 双 role 实测；正式件 `patches/upstream/dwc3-v18-20261216/` 与 host-watch 备齐，cover 留 `@@HOST_ROLE_TEST@@` 占位；**未发**，待用户 OTG 实测。
> ⑤ **M8 mdss v8 实发**（H58 按推荐维持 + 外发默认允许）：`2026-12-18T04:32:40Z` 4/4 `Result: 250`，MID `<20261218043240.1908744-1..4-xiaqinghuan@mail.ustc.edu.cn>`，15 RCPT；`SENT.md` 落盘、P01→done、H58 结清；lore 待回读。
> ⑥ 落盘 peer 欠账：promise 门 §66、PITFALLS #944/mailctl、T136 v2/!838、review-log 第 16 行、ath12k §11、M8 SEND.conf r114 CC 全集；doctor FAIL=0（清掉 pitfalls-index / layout / S3 / core / P01）。
> ⑦ **设备今日观察**：05:00 `systemd-suspend` 失败（Device or resource busy）、05:14 进入 s2idle、05:54:47 新 boot（`boot_id b3634e35…`），现 online vk212、`systemctl --failed`=1（systemd-suspend）；仅只读观察，未立项。
> **★ 2026-12-17 20:4x CST（r128：droidloom 66→67 升级上机 + ATL 剪贴板读路径 MR !377）**：
> ① **droidloom 66→67 升级 PASS**：`APPLY_RC=0`、八判据 8/8、未回滚；`release=67`、failed=0、cell ready；三件 host-bins 与 `out/droidloom-67/runtime-bins/SHA256SUMS` 逐字节相等（0002/0003 在 67 生效）；备份 `/root/droidloom-backup-67-20261217-203627`；服务 275→276、相机 1、传感器 3、DRM 不变 = `reports/droidloom-67-land-r128-20261217.md`。
> ② **ATL MR !377 已投**：`ClipboardManager: implement clipboard read path`（opened/mergeable/pipeline 3212869634 success/lint 19077659444）；提交 `622c951c`、5 文件、描述 1090 字符回读一致；查重 clipboard MR 仅 !220、issue 0 = `reports/atl-upstream-send-r128-20261217.md`。
> ③ **a 槽 E-A 已执行（用户批 EDL）**：`--set-active=a` 不写 BCB（misc-head4k 全 0）；全量 logfs 8 MiB `Booting from slot (_a)` **9 次** + `BootLinux`（0 recovery 记录）⇒ **G1/G3 否证、G2 成立**（a 槽 normal boot 反复失败 core dump，ABL retry 7→0 + UNBOOTABLE 后回落 `_b`）；已写回 pre LUN4 GPT 双表还原 Linux `_b`（`e896ade2…`/`75aeb89e…`）= `reports/android-aslot-ea-r128-20261217.md`。
> ④ **待批未动**：a 槽 E-D（H6b wipe data / H57 人按键）与 E-C（串口 boot_a）待批；Limbus R5–R8 裁定未变；G9 叙述项是否升硬门待用户裁。
> **★ 2026-12-17 20:0x CST（r127 五 lane：干净上游补丁门 / ATL WebView 状态访问器 / droidloom 上游 v67 / a 槽 recovery 静态取证 / Limbus root 捕获基线）**：
> ① **干净上游补丁门**：`scripts/upstream-clean-check.py` 落地并接进 `send/preflight.sh` G9（`--clean-strict`/`--no-clean-check`）；自测 27/27、真实 4 系列 3 WARN + 1 真红（wcn7861-bt-v6）、全量 90 目录 85 WARN/5 RED；`send/selftest.sh` 20/20 未破 = `reports/upstream-clean-check-20261217.md`。
> ② **ATL**：WebView 状态访问器 `getUrl/getOriginalUrl/getTitle/getProgress` 落地（1 文件 +26 行；三臂 baseline FAIL ↔ fixed PASS/ran_ok ↔ blank FAIL；自检 43/43、既有 5 脚本不回归）；上游 130 issues/376 MRs 现查无维护者新回复；剪贴板读路径新 MR 草案未发 = `reports/atl-feature-upstream-r127-20261217.md`。
> ③ **droidloom**：上游最新 **`v0.1.0-67`**（`7fc42b5`，3 commits/15 files/+1190−5，不触 keep 面）；T110 现算 retire 15 / keep 7 / unknown 0；4 条 open issue 零回复、本轮外发 0；设备仍 66，升 67 待裁 = `reports/droidloom-upstream-follow-r127-20261217.md`。
> ④ **安卓启动 / Limbus**：a 槽 r121 确认跑原厂 recovery ramdisk，recovery `adb shell` 结构性死路（策略 `adbd→adbd:process` 缺 setcurrent）；落 recovery 非 retry 消费、疑似 ABL recovery 路径 = `reports/android-boot-recovery-r127-20261217.md`；rootcap 基线自检 89/89 + 新分类器 22/22 + U3/U4/U5 判读表与 R0–R8 总表落盘（零设备，root 目标仍卡 a 槽）= `reports/limbus-rootcap-baseline-r127-20261217.md`。
> ⑤ 独立复核 = `reports/review-r127-20261217.md`（OK with notes；P0=0 / P1=1 已修 / P2=4）。
> **★ 2026-12-17 19:0x CST（r126 四 lane：ath12k 驱动候选 / 设备收尾+T127 / 通信监控 / ATL 桌面真音频）**：
> ① **ath12k 驱动内修复候选 PASS**（B20）：`ASSOC→AUTHORIZED` 后 `wiphy_work` 调 `remain_on_channel` 做 200 ms 异信道离频（5745→5180，不硬编码）；checkpatch 0E/0W/0C、build rc=0、QEMU 4/4；上机 A/B 阴性 FAIL_AS_EXPECTED、阳性无 rescue 即 `nmcli_rc=0` + beacon rx 增长 + DHCP + 151/152 s 长窗口 drops=0；零写盘回 vk212（boot_b 未改）= `reports/ath12k-assoc-retune-20261217.md`。
> ② **设备收尾 + T127 尾项 PASS**：render 版 `wifi-assoc-scan-rescue.service` 上机（在线 verify FAIL 49→48，仅消该 drift）；`cursor-capture` 加 `XBGR8888` 解码后真机正/负对照 920 px vs grim 0（`PITFALLS #945`）；OSK0.Visible A/B 补齐（两臂点击均 true，`ignore-hw-keyboards=true` 豁免）= `reports/device-tidy-r126-20261217.md`。
> ③ **ATL 桌面+真音频 PASS（主机侧）**：真库接回默认前缀（脚本零改动）；桌面 `.desktop` Exec 实跑 `stage=5-window ran_ok / opensles=off`；真音频 RMS 4875.9（真库）vs 4632.4（shim）；shim 不转正/暂不退役 = dormant fallback = `reports/atl-desktop-r126-20261217.md`。
> ④ **通信监控（零外发）**：48h 收信 863 在窗/30 唯一 MID，需新草稿=0；bot-review rc=3（未处理 4）；B27 lore 回读 rc=0；12-18 M8(H58) 与 peer boot-draft 撞 4 键只能一个 = `reports/comm-monitor-r126-20261217.md`。
> ⑤ 独立复核 = `reports/review-r126-20261217.md`（OK with notes，无 P0/P1）。
> **★ 2026-12-17 15:4x CST（r125：P40 5 GHz 热点端到端验证 + `wifi-assoc-scan-rescue` 纳入 packaging）**：
> ① **P40 5 GHz 热点实测 PASS**：P40 关 WLAN→开 5 GHz 热点（SSID `HUAWEI P40 Pro`）→平板扫到 5745/ch149/VHT80 无 HE；停 `wifi-scan-refresh` 后 `nmcli con up` 命中 rescue `authorized → 已做纯离频 5180MHz/200ms`；**重连 3/3 PASS**；**长窗口 332 s / 33 采样**：drops=0、beacon rx 108→3281、reason2=0、ping 网关/外网 33/33；`ustcnet` 白名单跳过回归 PASS；收尾平板回 ustcnet（5805 / `114.214.185.238/20`）、P40 还原测试前态、lock free = `reports/ath12k-p40-hotspot-test-r125-20261217.md`。
> ② **unit 纳入 packaging**：`services.tsv`/`MANIFEST.tsv`/`files/` 新增 `wifi-assoc-scan-rescue`；`render.py --check` rc=0、`verify.sh --offline` FAIL=0 WARN=0；render 产物与设备侧手落 unit 差 3 行（预期 online drift，下一轮可部署 render 版对齐）= `reports/unit-packaging-r125-20261217.md`。
> ③ 独立复核 = `reports/review-r125-20261217.md`。
> **★ 2026-12-17 13:3x CST（r122–123：T136 MR !838 现查 / 动画策略 / 设备延迟 A/B + P40 热点兜底 unit）**：
> ① **T136 MR !838 现查**：`opened`/draft、无评审意见；pipeline `1167198` failed 唯一阻塞 = `build-gtkdoc`（`phoc_output_get_layout_transaction` 缺 `(transfer none)`）；CI 修复草稿已落盘（未应用/未 push）= `reports/t136-mr838-watch-r122-20261217.md`。
> ② **动画策略**：0006 增量（淡出取代/不叠加 shield 150 ms、默认 200 ms、≥400 ms 封顶 150 ms、≥1000 ms 跳过；chroot 构建 PASS）= `patches-userland/phoc-anim-strategy-r122-20261217/`、`reports/t136-anim-strategy-r122-20261217.md`。
> ③ **设备延迟 A/B（已恢复 r119 收尾）**：A r119 总中位 **553.3 ms** vs B freeze-only **217.1 ms**，Δ总 +321.4 ms、Δ冻结 −5.0 ms（事务不被拉长、淡出串行叠加 ~0.33 s）；0 黑帧、`hc=0 rec=0` = `reports/t136-latency-ab-r122-20261217.md`。
> ④ **P40 兜底 unit + 回归**：`wifi-assoc-scan-rescue` 已部署 `enabled/active`（白名单 `HUAWEI P40 Pro`，`ustcnet` 跳过回归 PASS）；**P40 5 GHz 复测 BLOCKED**（P40 热点未开，零写 P40，已给用户开热点步骤）= `reports/ath12k-wifi-rescue-r123-20261217.md`。
> ⑤ 独立复核 = `reports/review-r122-r123-20261217.md`；并发 peer 面（GTK4 路线研究/邮件/上游在飞件）未触碰。
> **★ 2026-12-17 12:4x CST（r121：ATL WebChromeClient / 安卓 a 槽 root 目标（N1）/ Limbus 捕获套件主机侧对齐）**：
> ① **ATL 功能面**：WebView `WebChromeClient` 回调落地（`onConsoleMessage`/`onProgressChanged`/`onReceivedTitle` + `android.webkit.ConsoleMessage`，补丁 5 文件 +188/−1；`scripts/atl-webchrome-client.sh` 三臂 `chrome-baseline` FAIL ↔ `chrome-fixed` PASS/webchrome-client-ok ↔ `chrome-blank` FAIL，自检 44/44）= `reports/atl-func-r121-20261217.md`。
> ② **安卓 a 槽**：**N1 修正 PASS**（`fastboot --set-active=a` 后 `boot_a.type ≠ abl_a.type`）；刷 KSU 套件后 a 槽 reset +35 s 到 `HA2EXB0E recovery`（非 r110 零枚举），但 recovery adbd 被 SELinux 拒（`shell_service.cpp:380` SIGABRT）⇒ 无 root shell、R1/R2 未执行；已按 pre 备份逐字节还原，**设备现 Linux `_b` 在线**（唯一残留 `metadata` 整分区 sha 变，已记）= `reports/android-aslot-root-r121-20261217.md`。
> ③ **Limbus 捕获主机侧**：r109 自测 89/89；stock 259 bionic libc 解出并脚本化 7 个 `__system_property_*` 偏移；R1–R4 RUNBOOK + runblocks + 设备侧脚本自测 35/35（零设备动作）= `reports/limbus-rootcap-host-r121-20261217.md`。
> ④ 独立复核 = `reports/review-r121-20261217.md`；并发 peer 面（T136 旋转动画/邮件/上游在飞件/ath12k）本轮未触碰。
> **★ 2026-12-17 06:3x CST（r120：T138 PMS 补完 `gcc-panels=true` 并上机验证 Wi-Fi Settings 入口）**：
> ① **G1–G4 全 PASS**：chroot `-Dgcc-panels=true` 构建 `RESULT: PASS`（1144 目标），新件 4,262,904 B sha `861ec12a…`（含 CcWifi/CcNetwork/CcWwan/CcBluetooth/CcSound/CcOnlineAccounts + MsApplicationsPanel，NEEDED 含 libnm/libnma-gtk4/libmm-glib/libgoa 等）；设备 divert+hold 在役。
> ② **真机验证**：下拉 → Wi-Fi 磁贴箭头 → 展开页上滑 → `Wi-Fi Settings` → PMS 内嵌 Wi-Fi 面板（Wi-Fi 开关/Saved Networks/隐藏网络/热点/Airplane Mode/可见网络列表）；侧栏 Connectivity 六面板齐、Applications/子页不回归；收尾回桌面无 pms 残留。
> ③ **回滚**：旧 r96 件 `out/pms-26/phosh-mobile-settings`（`0f42e3ad…`）或 Debian 原件 `.dpkg-dist`（`765a0acf…`）；上游 issue 只出草稿（`reports/t138-upstream-issue-draft-20261217.md`，未外发，三落点待裁）；账 = `reports/t138-pms-gcc-panels-20261217.md`、`out/t138-pms/`。
> ④ **B27 已发**：`wcn7861-bt v6` 2026-12-17T00:45:29Z 1/1 250（MID `<20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn>`），`patches/upstream/wcn7861-bt-v6-20261215/SENT.md`；12-17 名额已占（elden-dts-boot-draft/reply-konrad 最早 12-18）。
> ⑤ **T137 跨夜复核闭合**（09:01 CST）：vk212、boot_id `c9325821…`、uptime-s `2026-12-16 20:53:46`（前次 20:50 clean `systemd-reboot`）、无新 kdump、abort=0、tainted=0、failed=0、THP=`[always]`、DT `no-map`/无 `reusable`、fastrpc/sensorspd/droidloomd active。
> **★ 2026-12-16 22:1x CST（r119：用户目视 — A 分栏通过；B 旋转过渡底部 1/3 全黑 → 定因修复）**：
> ① **A（分栏 D5/D6）用户目视验收通过**（「a 的效果正确」）；在役 stevia 仍 D5 `8b13616a…19ab`。
> ② **T136 底部 1/3 黑带根因**：r117 snapshot damage 用 `wlr_output_transformed_resolution()`（== 输出 buffer 契约要用原生坐标；transform 90/270 交换宽高后只盖顶部 1904 行，底部 1136 行 = 37.37% 黑带，`PITFALLS #943`）；修法 = damage 改 `(0,0,w,h)` 原生 buffer 尺寸；修前 90→normal 底部 1/3 黑 100.0% → 修后 12 次旋转/9 张过渡帧均 0.0%；稳定性 `hc=0 rec=0 gres=0 failed=0`；新件 **r119 `cc4052b7…`** 在役（回滚件 `/root/phoc-r117-v2` / freeze `8e8b7219…`）；账 = `reports/t136-rot-anim-bottom-black-r119-20261216.md`、`reports/review-r119-20261216.md`。
> ③ 遗留：r117 过渡中间帧旧帧方向（侧向/倒置）未改，待用户复看。
> **★ 2026-12-16 20:3x CST（r117 上机实验：分栏键盘 D5/D6 真机验证 + T136 旋转动画件）**：
> ① **分栏键盘 D5/D6 真机 PASS**：D5 上线新件 **`8b13616a…19ab`**（Split 下长按 q 无弹窗、e 对照仅 `è é ê ë ē`、hint 1..0 仍在、逐键得 `abqeuio`、几何同 v3）；D6 `scripts/device-ctl` 0004+0005 应用（`--selftest` 100/100），竖屏 `Transform: normal`、TouchPoints 残差 2.5/3.8/3.8 px、5 点回放 `abq v v`。回滚件 v3 `fc67b798…a439`；账 = `reports/stevia-d5d6-device-r117-20261216.md`。
> ② **T136 旋转动画**：v1（r116 草案）上机第 2 次旋转 SIGABRT（`wlr_buffer_unlock` 断言，`PITFALLS #942`）→ 自动回滚；修订 3 处 unlock→drop 后 v2 **`2533c1f2…`** 在役：10 次旋转 + ~14 min 观察 `hc=0 rec=0 failed=0`、60 张 grim 全非黑；R1 PASS / R2 PARTIAL（中间帧方向需目视）/ R3 未证实（真触摸）/ R4 PASS / R5 PASS。回滚件 freeze `8e8b7219…`；账 = `reports/t136-rot-anim-device-r117-20261216.md`。
> ③ **设备现态**：vk212、boot `18:08:33` 未重启、`/usr/bin/phoc` = v2 `2533c1f2…`、stevia = D5 `8b13616a…`、`failed=0`；独立复核 = `reports/review-r117-20261216.md`。
> **★ 2026-12-16 19:0x CST（r116 五 lane：ATL 功能面 / Limbus 只读三件 / 分栏键盘 D5+D6 / T136 调研 / ATL 上游 02 包实投；零邮件外发 by 本会话）**：
> ① **ATL 功能面**：WebView JavaScript 桥落地（`addJavascriptInterface`/`removeJavascriptInterface`/`JavascriptInterface`；`scripts/atl-webview-bridge.sh` 三臂 `bridge-baseline` FAIL ↔ `bridge-fixed` PASS/js-bridge-ok ↔ `bridge-blank` FAIL，自检 37/37）= `reports/atl-func-r116-20261216.md`。
> ② **ATL 上游**：实投 **MR !376**（`FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`，opened/mergeable/pipeline `3206763392` success，`2db81583` 基线）= `reports/atl-upstream-send-r116-20261216.md`。
> ③ **Limbus 零改动只读三件**（U1 `.sealing_reports` 466 件 / U2 `pm` 139 / U4 modules 52 + kallsyms 320577 全零地址；零 launch 零写；判词不变）= `reports/limbus-u124-r116-20261216.md`；附注 18:07 CST 一次干净重启（`systemd-reboot.service`，非 lane）。
> ④ **分栏键盘 D5/D6**：D5 主机侧 PASS（hint 属性 + q 行对象化，A9 门 15 NEG 全红）；D6 根因 = `device-ctl touch_native()` 只认 Transform 270（设备实读 90）→ 0004 补丁补全四支，真机标定未证实 = `reports/stevia-split-kbd-d5d6-r116-20261216.md`。
> ⑤ **T136 旋转动画调研**：WIP 动画档 lockup 根因判词（原生 GL 离屏快照路径）+ 纯 wlroots render_pass 快照草案补丁（+293 行，未构建未上机）= `reports/t136-rot-anim-r116-20261216.md`。独立复核 = `reports/review-r116-20261216.md`（OK，5/5 PASS，无越界）。
> **★ 2026-12-16 15:5x CST（文档整理轮：零新工作 / 零外发 / 零设备写）**：
> ① **T137**：vk212 已上机闭环（见下条 r115）；12-16 14:14 跨夜前基线干净；跨夜复核排 12-17 09:00 CST（`pi-auto-t137-crossnight.timer`）。
> ② **dwc3 v18（peer 会话进行中，未投）**：Thinh 12-15 评审 5 点 → 本地 v18 WIP（独立 `usb-hs-mux` driver + 独立 DT node + rebase `usb-testing`，基座 `ed33571be2468`）= `reports/dwc3-v18-rework-20261216.md`；Tier-2 上机出现黑屏事故，强制重启后设备在 fastboot（生产槽未写，见 `reports/dwc3-v18-hwtest-incident-20261216.md`）；回 Thinh 草稿待用户批准。
> ③ **Gjorgji seq 14156**：已交 peer 回复并结项（ledger B30 done；仓内草稿不得再发）。
> ④ **外发**：12-16 camss v3 1/1 + reply-luiz 已发（r114）；下窗口 = wcn7861-bt v6（12-17 08:43 CST 后）；ping-04 已取消、ping-08 顺延 12-23。
> ⑤ **文档整理**：`TASKS/README.md` 指针 41 行下沉 → `TASKS/sessions/2026-12-16-README指针下沉.md`（27 619 → 6 780 B，`doc-sink-verify --negctl` rc=0）；`reports/README.md` 重生成；`HISTORY/days` 刷新；`TASKS/UPSTREAM.md` M3/M4-c 行更新。
> **★ 2026-12-16 13:3x CST（r115：平板夜间硬复位根因定案 + 修复上机 vk212）**：
> ① **根因（kdump 复判）**：12-15 两次深夜复位 = 内核 panic（两份 `/var/crash/dmesg-kdump-1970012{9,30}T00*.txt` + vmcore 被 1970 mtime 漏读），栈同为 `synchronous external abort` @ `__pi_memset_generic`（THP 首次清零）← `do_huge_pmd_anonymous_page`；fault PA 落在 DT `adsp-rpc-remote-heap` `[0xf2c00000,0xf3800000)`，根因 = 该池标 `reusable;`（应 `no-map;`，上游 `730aae8cf388` 已修）= `reports/abrupt-reset-adsp-remote-heap-thp-20261216.md`；`PITFALLS #940/#941`；任务 `TASKS/next/T137.md`。
> ② **修复已上机 vk212**（`out/boot-elden-vk212.img`，boot_b 签名件 sha `d7265948…e46b41`）：DT `no-map`/dmesg `nomap non-reusable`、fastrpc assigned、`/dev/fastrpc-adsp`+`elden-sensorspd` active、`systemctl --failed`=0、phoc/phosh/stevia=1、droidloomd active、THP=`[always]`、`tainted=0`、`device-regression --quick` 8P/0F/2S；门 = `out/kernel-r102/gate.sh` PASS=6/FAIL=0 + QEMU full-chain 4/4；回滚件 = vk211。
> ③ **发见（部署新 UTS 期间）**：旧 vk211 上任一页分配（12-16 12:44 `Comm: depmod`，THP=never）仍可命中同一 adsp heap → panic（新 dmesg `19700130T131237Z`）；后续部署改为主机预生成 modules.dep + sync 原子 mv。
> ④ **并发注意**：dwc3-v18（`.pi/plans/dwc3-v18-20261216/`、`reports/dwc3-v18-*.md`）与 stevia timeline 报告属同时段另一会话；本轮未改其文件，仅在 `TASKS/sessions/2026-12-16-第115轮.md` 留指针。
> **★ 2026-12-15 08:5x CST（r103 接批复核；零外发）**：
> ① **今晚 1 次未计划硬复位**（2026-12-15 00:10:49 CST）调查已收口 = `reports/reboot-investigation-20261215.md`（非 panic/非掉电/非用户态，ABL `PSHOLD`+`Hard Reset`+`cold boot`，与 12-13 E1–E3 同族，APSS 答不了）。
> ② **ABL 自动落盘修复已上机复核**：设备脚本 sha `f89932a7…b1b6`；`KEEP=20` 夹具（20 旧 + 新生 8 MiB）实测删最旧 `1797000000`、保留新件 + 19 旧、计数 20（rc=0）。00:00 那次启动的新件是旧脚本（修复上机前）删掉的 ⇒ 真实留存待下次重启复核；旧 20 份现为 12-14 09:29–13:24。
> ③ **12-15 无到期外发**；WCN7861 BT v5 已于 `2026-12-15T00:43:21Z` 实发（1 封 250，见 `patches/upstream/wcn7861-bt-v5-20261208/SENT.md`）。**已备好 12-16 两件**：ping-04（B25 2/4）信封 `out/mail-20261209/ping-day/ping-04-dwc3-v17/` + reply-luiz（B26）`out/mail-20261216/reply-luiz/`（干跑 2 收件人/12 行/纯 ASCII，`In-Reply-To` 在）；`gate.sh` D4 guard 已按 v5 实发刷新 79→80（rc=0）。
> ④ 设备 `device-regression.sh --quick` = **8 PASS / 0 FAIL / 2 SKIP**；`check-doctor` FAIL=0（本条新增后 WARN=1 存量 `out/kernel-r100`）。
> **★ 2026-12-14 16:2x–18:5x CST（第九十七轮 r97：T134 ⑤ + ② 两条欠账；零外发）**：
> ① **T134 ⑤ `cell` 启停复现 = 阴性**：10 轮 **0 复位 / 0 空转**（非空性判据 = 每轮 `system_server` etimes 17–18 s→2 s、`host_pid` 换新；单轮 5–6 s），静置对照 **65 点 / 64 min / 0 复位**；执行件 `scripts/t134-reset-repro.sh`（`cell`/`idle`/`report`/`--selftest` 12 断言）= `reports/t134-reset-repro-20261214.md`。口径纠错：`droidloomctl stop` 在 root 下**假成功**、`systemctl stop/start droidloomd` **不是 cell 启停** ⇒ 真入口 = user unit（`PITFALLS #920` 补记）。
> ② **T134 ② 欠账① `/var/crash` 无轮转 → 已自动化并上机**：`extra/…/elden-crash-rotate.sh`（保留最新 5 组 + 表观 2048 MB 上限，默认 dry-run）+ timer（每日 / 开机 5 min）；dry-run 读到 2 组真实 dump 均 keep、首次 oneshot rc=0、`failed=0` = `reports/crash-rotation-20261214.md`、坑 `PITFALLS #931`。
> ③ **T134 ② 欠账② `crashkernel` 1024M → 640M 上机绿（vk211）**：QEMU 预检先绿 → `gate.sh` PASS=9/FAIL=0（含阴性对照）→ 写 boot_b 冷启；`crash_size` 805 306 368、`MemTotal` 14 048 192 → **14 441 408 kB（+384 MiB）**、sysrq-c 注入仍产 `dmesg-kdump` 2 232 行 + vmcore 161 141 509 B、`makedumpfile` 两层 rc=0、`failed=0` = `reports/crashkernel-640m-r101-20261214.md`。回滚件 = vk210。
> ④ **仍待人的** = `TASKS/HUMAN.md`：H55（长按电源键样本）、H53/H54/H19 等未动；T134 ⑤ 剩充电插拔 / USB-C 角色切换（物理动作）+ 触控手势（可脚本，未排）。
> **★ 2026-12-13 22:0x–23:3x CST（第九十六轮 r96：phosh / 内核 / droidloom / ATL / Limbus 五 lane；一页 = `reports/round-96-summary-20261213.md`）**：
> ① **droidloom 设备在役 64 → `v0.1.0-66`**（八判据 8/8、`systemctl --failed=0`、相机 1 台、10 件可执行全非空、`boot_id` 未变即无复位、未触发回滚）= `reports/droidloom-66-land-r96-20261213.md`。
> ② **pms #26**：guido 四条评审全部落地并回帖（note `2965025` @ 15:10:41Z），**未开 MR**（等一句认可）= `reports/pms-26-review-r96-20261213.md`、`TASKS/next/T133.md` §12。
> ③ **内核**：上游最新发布仍 `7.4-rc6` 且与本地 `v7.4-base` 逐字节同树 ⇒ **本轮无基可抬**；出件 `out/kernel-r96/boot-elden-vk206.img`（**未上机**）；7.5 清件表 = 等 153 / 换 5 / 删 0，快门 = v7.5 tag = `reports/kernel-{delta,local-cleanup}-r96-20261213.md`。
> ④ **Limbus 反作弊情报**（23 行，零设备写）：6 面仍「已排除」、3 面结构不可达、新增 5 个未测面（U1–U5，单变量设计已给）= `reports/limbus-intel-r96-20261213.md`、`TASKS/next/T57.md` 末节。
> ⑤ **ATL**：伪造 OpenXR 返回值的实验件出了（`patches-userland/atl-openxr-forge-20261213/`）—— APK 从 `atl_rc=139` 崩溃推进到 `stage 5-window` 出窗；读数与 T109 三判 = `reports/atl-forge-r96-20261213.md`。
> ⑥ **仍待人的** = `TASKS/HUMAN.md`：**H53**（三指手势 C7/C8 真手指）+ **H54**（pms #26 等 guido 一句才开 MR，我催）。
> **★ 2026-12-13 12:3x CST（r92 后半：用户三项 —— 设备写授权默认开 / 12-15 wcn7861 v5 放行 / 下一轮交办 #26）**：
> ① **T132 设备侧落位**：截图磁贴已配置（`quick-settings` `@as []` → `['screenshot-quick-setting']`；**但插件目录有存量构建缺陷**：二进制查 `/usr/local/lib/aarch64-linux-gnu/phosh/plugins`、包装 `/usr/lib/phosh/plugins` ⇒ 已建 symlink，**需重启会话才出现**，`PITFALLS #914`）；`slurp 1.6.0really1.5.0-1` + `wf-recorder 0.6.0-1.1` 已装（forky，0 升级）；新件 `elden-screencast`（start/stop/toggle/status + `--selftest`，默认 `-D -r 30`）已上机，实测 **3.9 s / 118 帧 / h264 1902×3038 可读 mp4**；判据 **C3/C5/C10 PASS**、C4 SKIP、C1/C2/C6 待真手指 = `reports/t132-device-land-r92-20261213.md`。
> ② **12-15 wcn7861-bt-v5 已放行**（H19 + ledger B17）⇒ 当日三闸后直接 request→approve→send。
> ③ **下一轮主线** = phosh-mobile-settings **#26**「Allow to mark applications as adaptive」（guido）：机制已在（`mobi.phosh.shell.force-adaptive`，现値 `['firefox-esr.desktop','org.gnome.Todo.desktop']`），缺 UI ⇒ `TASKS/next/T133.md`。
> 回退：`apt-get remove slurp wf-recorder`；`rm /usr/local/bin/elden-screencast /usr/share/applications/elden-screencast.desktop`；磁贴 = `gsettings reset mobi.phosh.shell.plugins quick-settings`；symlink = `rm /usr/local/lib/aarch64-linux-gnu/phosh/plugins`。
> **★ 2026-12-13 12:0x CST（r92：两行日历数据 + H16 计数订正 + M8 v8 定案 + send-rate 入口名统一；零外发、零上机）**：
> ① `out/mail-20261209/CALENDAR.tsv` 补 **12-20 aw88461 v2** / **12-21 elden-dts v13** 两行数据 + 逐行 rc（`scripts/send/rate.py --check` 全层 **rc=0**；`send-gate check` 两行也 **rc=0**，receipt `aw88461-v2-20261220-20261213T040718Z` / `elden-dts-v13-20261209-20261213T040721Z`；原始读数 `out/upstream-r92/calendar-rc-20261213.txt`，当日仍须重跑）。
> ② H16 计数订正 **5→4 封**（`ping-07-coresight` 已 CANCELLED）：`TASKS/HUMAN.md` H16 行 + CALENDAR 两处注 + ledger B25（日期行一律不动）。
> ③ M8 v7 1/3 sashiko `<sashiko-outbox-265059@kernel.org>` 两条 [Low] 判读 = 均成立非阻塞；v8 方案定 = `resets` 放宽**下移**到 `qcom,sm8750-mdss.yaml`（`minItems/maxItems: 2`）、`mdss-common.yaml` 回上游零 diff（两条同一改动解掉），决定与精确 diff = `reports/m8-v8-decision-r92-20261213.md`；**本轮不出件不投**。
> ④ 入口名统一：实件 = `scripts/send/rate.py`（`scripts/send-rate.py` 降为 deprecated wrapper，历史件/存档不改）。门：`out/mail-20261209/gate.sh` **rc=0**（D4 guard 77→78 显式 `--refresh-guard`，理由 = 12-12T04:58Z M8 事故件记账）、`check-doctor` **FAIL=0 / WARN=1**（存量 session 归档欠账）、`reports-orphan-check --check` rc=0。
> **★ 2026-12-13 11:2x CST（分栏键盘 v3：空格文字标签 + 可读性 + 竖屏分栏错落；一页 = `reports/stevia-split-kbd-v3-20261213.md`）**：
> ① 用户反馈「横屏两边空格没有空格文字 icon、按钮可读性差、竖屏左右分开仍是对齐方块」；② v3 = 两枚空格都显示「空格」（`po/zh_CN.po` + 设备装 `.mo`）、q 行加 1–0 数字 hint、分栏字号 +12%、`render_hint` 改亮色；
> ③ 竖屏 split 不再退回满宽：判方向改用 `gdk_monitor_get_geometry()`（v2 用 OSK 表面宽高比，恒假），实测 `u=48`（9.0 mm）、`g=4/m=8`、a 行错落 12 px、中央最窄 78 px（直行 102）；横屏 `u=53`（直行留白 414 / a 行 361）。
> ④ 语义回归 `q v v` 通过；补丁 `patches-userland/stevia-split-kbd-20261213/0002-*.patch`，设备件 sha `fc67b798…8439`，回滚件 `/root/bak-stevia-pre-v3-20261213`（= v2）。
> **★ 2026-12-13 11:0x CST（横屏分栏键盘：v2 已按用户裁决重做几何并上机；一页 = `reports/stevia-split-kbd-20261213.md`）**：
> ① **用户裁决（H52，已办）**：不自动切（开关 = 布局菜单两项）、空格**不居中而拆两枚 2u**、不要键位编辑；追加要求 = **保留每行错落**、
>   **居中的键两边各放一份**。② **v2 几何**：`stagger=[0,0.5,0,0]`（a 行内缩半键 26 px，左右镜像），`g`/`v`/`&`/`;` 两侧各一枚，
>   空格两枚 2u 贴簇内缘；键盒 53×53（9.9 mm）、单栏 285、中央留白 **419（41.4%）**。③ 布局文件写全 4 行（`null` 标分界、`@marker@` 造功能键）。
> ④ 判据：C0–C7 全 ✅（`q v v` 逐键对账、backspace 门 1 PASS/0 FAIL、`ime-single-stack` FAIL=0），静态门 `--selftest` **15 个负控制全红**。
> ⑤ 补丁 = `patches-userland/stevia-split-kbd-20261213/`；设备在役 sha `66d22dcc…a3e`，回滚件 `out/stevia-split-20261213/phosh-osk-stevia.pre-split`。
> **设备现态（2026-12-16 13:2x `ssh` + `device-regression --quick` 实测）**：在机 **vk212**（`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，`boot_b` 冷启 sha `d7265948…e46b41`，`systemctl --failed` = 0，`device-regression --quick` 8P/0F/2S）。细节与沿革只读 `DEVICE/README.md` §1.1。
> **📚 2026-12-12 四段 ★ 逐字下沉** → `TASKS/sessions/2026-12-15-INDEX-s0-1212下沉.md`（零删改）；**更早各轮（2026-12-09 → 2026-12-11 的 17 段 ★ + 仓库重整 / 第二十六轮 / 最近一轮摘要）** → `TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md`（本节只留最近 3 天 = 2026-12-13 → 2026-12-15；更早的 §0 沿革见文末指针；2026-12-12 的「设备现态」一行留在上条）

> **只有人能做/能放行的事 → `TASKS/HUMAN.md`**（放行 / 真手指验收 / 等外部回复三类；agent 可自推的不进该文件）。
> **📚 2026-12-02 版的 §0**（原第二个 `## 0.` 块，208–356 行）已于 2026-12-05 逐字下沉 → `archive/topics/INDEX-§0-沿革-20261202.md`（第十八轮 lane b 查出「双 §0」，父代理执行）。

---

## 1. 使命与范围（3 行；目标定义只在一处）

- **机型唯一**：只研究 **TB322FC / elden / SM8750(P)**，不做别的机型移植；研究面 = 让本机在主线 Linux 上功能完整（固件/驱动为主，刷写只是手段）。
- **G1 / G2 / G3 / 拓展 / 核心原则（设备等价 / 存储 / 构建并发 / 上游发信授权）= 唯一正文在 `AGENTS.md`**（每轮自动注入，此处不复述）。
- **术语**：设备称 **U1 / U2**；备份目录 `backup/<SN>-<容量档>/`；禁用 `new-tablet` 与「两轨分机」旧口径；容量裁定见 `DEVICE/README.md` §3。

---

## 2. ★ 文档结构（文件夹＝角度；会话进度进 sessions/）

> **文档 v2（2026-10-14 起）**：每个**角度** = 一个**文件夹**，内含 `README.md`（该角度**策展 SSOT 正文**，唯一维护面）+ `sessions/`（**以会话为单位**的进度文件）。
> **会话进度文件**：命名 `YYYY-MM-DD-<主题>.md`（同日多主题加 `-2`）；文件头记 日期 / pi 会话 id / 主题 / 结论 / 证据指针 / **★SSOT 待并入**。
> **记录时的区分度**（取代自检脚本的计数/索引）：写入时就靠 文件夹(角度) + 文件名(日期+主题) + pi 会话 id 区分。
> **会话检索** = pi 原生项目会话（`.pi/sessions/*.jsonl`，项目级 `sessionDir`）：`scripts/sess.sh` / `/resume`；不手抄索引表。
> **SSOT**：数字/结论只在该角度 `README.md` 维护，其余用链接；跨会话新增先落 `sessions/`，由宿主择机并入 `README.md`。
> **阅读顺序只在一处声明**：唯一路径 = 下面「入口阶梯」（按新鲜度加权；与 `.pi/AGENT-OPS.md` §0 开工三件事是同一阶梯）。

### ★ 会话结束时写什么（唯一规则，8 条）

> 目标：**增量记录**——每次会话只新增文件，不改旧文件；状态数字只有一处出口。

1. **只写 1 个新文件**：`<角度>/sessions/YYYY-MM-DD-<主题>.md`；同一会话多主题加 `-2`。**不新建目录、不改已存在的 sessions 文件、不建索引表**。
2. **可用角度 5 个**：`TASKS/`（任务/进度/未解）、`PITFALLS/`（踩坑）、`DEVICE/`（单元/镜像状态）、`RESOURCES/`（资产/资源）、`RUNBOOK-BRINGUP/`（bringup 流程与相变记录）。
   `SESSIONS/` **冻结不写**；`HISTORY/` 由脚本生成**不手写**；`RUNBOOK-BRINGUP/` 已有正文（Phase −1…9 + `sessions/`），属可写角度。跨角度时写**主角度**一个文件，其余角度补一行指针。
3. 文件头只写 6 个字段：`日期 / pi 会话 id / 主题 / 结论 / 证据指针 / ★SSOT 待并入`。`pi 会话 id` 取 `$PI_SESSION_ID`。
4. **状态数字只改一处**：`TASKS/README.md` §0（总览）/ `TASKS/GAPS.md` §5（Q 行）。任务行状态标记在 `TASKS/G1.md`/`G2.md`（2026-11-26 拆分，README 留路由表）。其它任何地方**不写状态数字**，只写指针。
5. **会话全文不复述、不复制**——它就在 `.pi/sessions/*.jsonl`；文件里只放「结论 + 指向证据的路径/命令」。
6. **索引只放一句话主题**：`PITFALLS/README.md` 的索引行 ≤800 B，结论/命令/数字一律在正文。超长会被 `check-doctor §8` 判 FAIL。
7. **不写死计数**：任何「共 N 条 / N 个文件 / N 个提交」都必须现查（`scripts/gen-history.sh --stats`、`ls`、`check-doctor §8`）。写死必漂，且漂了没人发现。
8. **收尾判据**（`.pi/AGENT-OPS.md` §5）：产物落盘 + SSOT 同步 + `check-doctor.sh` **FAIL=0** + `git commit` + 工作区干净。


### ★ 时间序裁决（同一事实出现多个说法时的**唯一**规则）

> 目的：文档里**不准并列两说**。历史上多次出现「旧结论 + 勘误 + 再勘误」同时躺在正文里，
> 新会话无法判断哪个算数 —— 实测代价 = 每轮开工先花几十分钟考古。

1. **同一事实只允许一个「当前口径」**，写在**离它职责最近的那一份 SSOT** 里（状态 → 本文件 §0 / `TASKS`；设备事实 → `DEVICE`；经验 → `PITFALLS`；行为 → `.pi/AGENT-OPS.md`）。
2. **胜负判定 = 证据强度优先，其次日期**：会话内**实测证据（命令 + 原始输出）** > 带日期的报告（`reports/*.md`）> 文档叙述；同类证据取**日期更新**者。无日期、无证据的叙述直接输。
3. **输了的那条只有两种待遇**：① 与现状无沿革价值 → **删**（commit 信息写明「删除旧口径 + 依据」）；② 有沿革价值（曾被当真、影响过判断）→ 就地改成一行 `~~旧说法~~ **作废（YYYY-MM-DD，真因 + 指针）**`，**不得**在别处再复述一遍旧的。
4. **改口径必须同轮改完所有引用点**（grep 旧结论的关键词），并在提交信息里写「口径更正（YYYY-MM-DD）：旧 X → 新 Y（证据）」。发现新的实测证据与本文件 §0 冲突时，**先改本文件 §0 的结论与核对日期**，再改下游文档。
5. **本节自身有门**：`scripts/check-doctor.sh` §15 做两项比对（落后就 WARN、矛盾就 FAIL）：
   §0「核对日期」vs **最新会话证据日期**；以及 **§0 写的「在机 `vkNN`」必须出现在 `DEVICE` §1.1 首条**
   （§1.1 只允许一个 `★★` 权威行 —— 2026-11-14 之前那里同时挂着 vk190/vk191 两套说法，就是本节的实测代价反例）。

### ★ 入口阶梯（**唯一**路径；数字越小越权威，冲突时上位胜 —— 这就是时间序权重）

| # | 读什么 | 为什么它在这个位置 |
|---|---|---|
| 0 | 本文件 **§0 现在一页**（做到哪 / 卡什么 / 下一步） | 最新会话证据的摘要，标题带核对日期 |
| 1 | **`scripts/recent-sessions.sh 3`** + `*/sessions/` 最新 2 篇的「结论 / ★SSOT 待并入」 | **比任何 README 新**：本轮及上两轮的实测结论 |
| 2 | **`.pi/AGENT-OPS.md` §0**（开工三件事）→ §1–§5 | 行为唯一入口；§0 直接要求先做第 1 行 |
| 3 | **`PITFALLS/README.md` §0**（零号纪律）+ 索引 | 动手前必查的既有结论 |
| 4 | **`TASKS/README.md`**（索引：§0 数字 + 章节路由）→ `TASKS/{G1,G2,NEXT,GAPS,ANDROID-COMPAT,UPSTREAM}.md` | 状态数字与台账的唯一出处；§1–§7 正文在章文件，`§N` 旧写法按 README 路由表解析（2026-11-26 拆分） |
| 5 | `DEVICE` §1.1（在机）/ `RESOURCES` §3（资产）/ `RUNBOOK-BRINGUP`（步骤） | 按需展开 |
| 5b | **`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md`**（＋`scripts/linux-state-audit.sh`） | **设备状态被改后重建 Linux 的唯一入口**：8 项清单 / S0–S9 步骤 / 卡 BL 误判防护 / 反向回 Android |
| 5b2 | **`RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md`**（＋`scripts/deploy-desktop-shell.sh`） | **EDL/fastboot → 可用桌面的端到端链路（2026-11-19 实测）**：S1–S12 每步命令/判据/失败形态/回退 + 一页速查 + 溯源表 |
| 5c | **`RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md`**（＋`scripts/gpt-minimal-build.py`） | **分区表如何简化 + 最小 Debian 刷机件清单**（LUN0 18→10 项、单 `linux` 472 GiB）；与 5b 是同一目标的两层 |
| 6 | `reports/*.md`（按日期）→ `archive/` · `SESSIONS/` · `PROGRESS.md` · `HISTORY/` | **只作沿革与证据，不得当「当前结论」引用** |

> `reports/` 内部查全用 **`reports/README.md`**（机器生成目录，`scripts/reports-index.py` 产；`--check` 过期即 rc=1。**篇数不写死**：现查 `ls reports/*.md | wc -l`）。
> 它**不是入口**，不承载结论，只解决「reports 里到底有什么、哪篇没人引用」——2026-11-15 实测有 135 个报告/台账文件名全仓只出现 1 次（**快照，已过时；现数以本文件顶部报告总数与 `scripts/reports-index.py` 重跑为准**）。

> **权重规则（硬）**：第 1 行（最近会话）与第 4–6 行冲突时，**先按会话读**，并在**同一提交**内把下行文档改成一致；
> 不允许「两边都写着，读者自己判」。`README.md` / `PROGRESS.md` 是**公开门面**，agent 默认不读（不占入口位）。

### ★ 根目录四文件的职责边界（单一事实源；2026-10-15 收敛）

> 收敛前：机型规格出现 4 处、G1–G3 目标在 4 个文件各复述一遍 ⇒ 必然漂移（实测 `README.md`
> 的机型表与 `AGENTS.md` 重复、目标段与 `INDEX.md` §1 重复）。现按「一条事实只有一个正文位置」
> 收敛如下，**其余位置一律只给链接**：

| 文件 | 唯一职责（正文位置） | 不得复述 |
|---|---|---|
| **`AGENTS.md`** | **项目身份**：机型唯一性、G1–G3 目标定义与优先级、核心原则（设备等价/存储/SSOT） | 不写进度数字 |
| **`INDEX.md`**（本文件） | **路由**：入口阶梯（含时间序权重）、文件夹地图与 SSOT 口径、§0 现状摘要、快速命令 | 不写状态数字（指向 `TASKS` §0）、不复述目标（指向 `AGENTS`） |
| **`README.md`** | **公开门面**：面向 GitHub 读者的定位、免责/许可、快速开始 | 机型表/目标只留速查副本 + 指向 `DEVICE`/`AGENTS` |
| **`PROGRESS.md`** | **公开时间线**：诚实进度叙事（含被推翻的结论） | 不写权威台账（指向 `TASKS`） |

细节（机型规格、分区、单元台账）以 `DEVICE/README.md` 为准；状态数字以 `TASKS/README.md` §0 为准。

### 规范入口（agent 行为唯一入口）

| 入口 | 文件（权威） | 装什么 |
|---|---|---|
| **行为/规范** | **`.pi/AGENT-OPS.md`** | agent **自主优先**、物理干预边界、设备安全纪律、研发纪律、文档写入权限、汇报/时间盒；并发细则见 `.pi/CONCURRENCY.md`，三层编排见 `.pi/ORCHESTRATION.md` |

> 项目描述（机型/目标/设备等价）在 `AGENTS.md`；各角度 `README.md` 不再复述规范与经验。
> （原「1 分钟版」三步已于 2026-11-14 并入上方「入口阶梯」第 0/2/3 行，不再单列。）

### 角度文件夹（`README.md` = 权威正文；子目录 = 以会话/单元为单位的记录）

| 角度 | 文件夹 | 装什么 |
|---|---|---|
| **设备状态 + 设备描述** | **`DEVICE/`** | 机型规格、固件清单与通路、驱动矩阵、单元台账 U1/U2、状态→任务分派、GPT 参数、**§3 Linux 容量策略**、**`CAPABILITIES.md` = 硬件能力集合五桶表（缺什么/为什么/下一步）** |
| **任务 / 进度 / 未解 / 方案** | **`TASKS/`** | **唯一任务台账 + 进度权威**（§0）；G1/C/A 任务（§1–4）；**§5 查漏补缺（GAPS，Q 编号以表内为准）**；**§6 G2 安卓兼容方案**；**§7 上游化（M 系列，以 §7 为准）** |
| **资源 / 资产 / 会话** | **`RESOURCES/`** | §1 外部参考 · §2 本地资源 · **§3 文件与资产台账（git 边界/可清理）** · §4 会话检索（pi 原生） |
| **上机手册** | **`RUNBOOK-BRINGUP/`** | 任一单元从原厂状态做到 b 槽直启 + 持久根的 Phase −1…9 |
| **开发经验 / 踩坑** | **`PITFALLS/`** | **开发经验唯一入口**：`README.md` = §0 零号纪律 + 索引表（条数以该表实际行数为准，勿在此写死）；正文在 `sessions/NN-*.md`（含 **§15 过时/废弃登记**） |
| **会话档案（逐会话）** | **`SESSIONS/`** | ⚠ **已冻结的历史快照（2026-10-15 起不再增补）**：`README.md` = 索引表/统计/内核时间线 + `sessions/YYYY-MM-DD-<名称>.md`。**新会话一律不进本目录**；会话身份与全文检索 = pi 原生会话（`scripts/sess.sh` / `/resume`）。此处保留仅为档案 + `check-sessions.sh` 校验基准 |
| **git 提交史（逐提交）** | **`HISTORY/`** | 提交视角权威：`README.md` = 规范/查询入口（**不写死数字**）+ `days/YYYY-MM-DD.md`（机械生成）。统计现查 `scripts/gen-history.sh --stats` |

### 顶层布局（5 区 + AI 大脑；**逐项 = 机器表**）

> **机器真源 = `versions/layout.tsv`**（人读 `scripts/check-layout.sh --list`），门 = `check-layout.sh`（`check-doctor.sh` §14：
> **每条路径必须在本节出现且磁盘存在**）。规则：**根目录新增条目先登记 `versions/layout.tsv`**，未登记即 FAIL。
> 本节只回答「这个目录能不能删、要不要入库」的**分区级**口径；逐条职责/删除风险读 `RESOURCES/README.md` §3。

| 区 | 顶层条目（与 `layout.tsv` 同源） | 版本控制 |
|---|---|---|
| 入口 | `AGENTS.md` `INDEX.md` `README.md` `PROGRESS.md` `LICENSE` `REPOS.md` `MIGRATED.md` | track |
| 角度文档 | `DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/` `archive/` | track |
| 源码/补丁/工具 | `scripts/` `tools/` `patches/` `patches-userland/` `reference/` `versions/` `packaging/` `initramfs/` `rootfs/` `probes/` `net/` `waydroid-ota/` `restore-259/` `cycle.sh` `elden-net.sh` `.githooks/` `.gitignore` | track |
| 证据/备份 | `reports/`（md 入库，大件 ignore）· `backup/`（**不可再生**：删前必须云盘或 bundle 兜底）· `assets/`（原厂安卓资产提取树，2026-11-19 起；专有、仅本机用、不入库，脚本可重建） | track / ignore |
| 工作区（**可再生成**） | `out/` `logs/` `runs/` `bootslot-b/` `env-pass/` `dl-cam/` `wt/` + 软链 `linux` | ignore（`runs/` = lane 实跑回执工作区，2026-11-20 起） |
| **缓存（可再生 / 同机可共享；物理在 `~/elden-cache/`）** | `build/`（36 G 内核树）· `geekidos-linux/`（6.4 G 上游克隆）· `Y700-elden-linux/`（28 M 旧克隆）· `external/`（895 M 第三方工作区）· `dl-cam/`（630 M 相机交叉编译，仓库内只留 231 纳管源件 + 12 软链） | ignore（**台账 = `versions/cache-ledger.tsv`**：逐条「能不能删 / 能不能共享 / 怎么重建」；门 = `scripts/cache-audit.sh --check`） |
| ↳ **现状（2026-11-26）** | ① 11-19 清理掉的内核树与上游克隆已于 11-21 恢复（恢复配方见 `versions/layout.tsv` 表头）；② **11-26 缓存搬家**：上表五个缓存目录物理移到 `~/elden-cache/`，仓库只留软链 ⇒ 仓库目录 123 G → **80 G**；逐条判读 = `versions/cache-ledger.tsv` | — |
| AI 大脑 | `.pi/`（规范/并发/编排/技能/记忆/会话；分工见 `.pi/README.md`） | track |


### 证据层（`archive/`，追加为主）

> 专题档案＝**过程证据**；结论一律以领域层为准，archive 不得被引用为「当前结论」。
> **追加为主**；允许为更正错误 / 回填结果做带日期的最小修订（不改写既有结论口径，权威恒在领域层）。

### 机器可查（无 SQLite，无生成物）

> **项目资产归属（2026-11-02）**：记忆/技能/会话全在仓库内——`.pi/memory/`（记忆 SSOT，`~/.pi/agent/projects-memory/y700-elden` 只是软链，自检 `scripts/check-project-memory.sh`）、
> `.pi/skills/`（项目技能，Pi 按工作目录叠加加载）、`.pi/sessions/`（会话轨迹，ignore）。lane 工作树在 `../wt/`、外部工作区在 `../external/`（均 ignore，`scripts/lane.sh` 默认 `WT_ROOT=<repo>/wt`）。

- 文本搜索：`rg` / `grep`（`PITFALLS/README.md` 找踩坑、`RESOURCES/README.md` 找资源、`TASKS/README.md` 找任务）。
- 会话回忆：pi 原生会话选择器（`/resume`）/ `scripts/sess.sh`；**逐会话快照** `SESSIONS/`、**逐提交史** `HISTORY/`（`scripts/gen-sessions.py` / `gen-history.sh` 再生）。
- 机器账自检：`scripts/check-doctor.sh`（退场入口 / vk 版本账 §5+§5d / manifest §5e / **§5f ABI 敏感项一致性（`.config`↔模块树）** / 静态卫生 /
  **§7 入口文档完整性（围栏·截断·证据指针泄漏）** / **§8 索引↔磁盘对账（编号撞车·索引行超长）** /
  **§9 SESSIONS 快照** / **§10 HISTORY 对账** / **§11 提交钩子生效性** / **§14 顶层布局注册表** /
  **§15 时间序健康（§0 核对日期 vs 最新会话证据；见 §2「时间序裁决」）**）。
  顶层布局真源 = **`versions/layout.tsv`**（项数现查 `scripts/check-layout.sh --list | wc -l`；5 区：入口/文档 · 源码/补丁 · 证据/备份 · 工作区 · 缓存（`~/elden-cache/`，台账 `versions/cache-ledger.tsv`）；人读面 = 本节「顶层布局」表，门 = `scripts/check-layout.sh`）。
  **入库前门已接线**（`core.hooksPath=.githooks`）：`pre-commit` 跑 `--staged-fast`（§7/§8/§9/§10/§11/§13/§14，实测亚秒级（量级见 `archive/20261219-reports-old/script-audit-20261105.md`）；§12 内核 config 门不在这一档）。
  全量 `scripts/check-doctor.sh` 现为**并发子门**（`scripts/doctor/`），稳态 **~1.4 s**（旧版单体串行 12.5 s）；口径与实测见 `archive/20261219-reports-old/script-audit-20261105.md`。
  > 2026-11-27 复测现值：30 子门规模下旧数已失效；同日门禁改造后争用口径（同机另有 lane）full **14.5 s**（load1=35）／`--staged-fast` **3.0 s**；idle: not-measured。逐子门秒数 + 软阈值 WARN（fast>5 s/full>10 s）已打进 doctor 输出与 `--json`（`secs`/`total`）。
- **打包前门**：`scripts/assert-kernel-sane.sh`（config 锚点 / System.map 符号 / UTS 对齐 / 非陈旧 / **§1b ABI 敏感项**，后者调 `scripts/check-abi-config.sh` 比对 SSOT config 的 27 项）。
- 版本对账：**`versions/vk-kernel-identity.tsv`**（构建号 ↔ 内核二进制 ↔ 源提交，含每个镜像的失真标记）。
  它是本目录**唯一入 git 的派生表**（破例理由：兼作版本欠账账本）；由 `scripts/vk-identity.py` 重生成，
  `check-doctor` §5d 强新鲜度（过期即 FAIL）。“vkN 是什么”的口径见 `PITFALLS` #135。

---

## 3. 去哪读（**细节指针**；本节不写状态、不写结论）

> 本文件 §0 = 唯一状态入口；数字 = `TASKS/README.md` §0；设备/镜像 = `DEVICE/README.md` §1.1/§2.2。
> 本节只回答「某个细节去哪找」，不重复任何结论。

| 要查什么 | 去哪 |
|---|---|
| 任务台账 / 未解（Q 表）/ 待办 / 上游化（M 系列） | `TASKS/README.md`（§0 + 路由表）→ `TASKS/G1.md`、`G2.md`、`NEXT.md`(§4)、`GAPS.md`(§5)、`UPSTREAM.md`(§7)、`ANDROID-COMPAT.md`(§6) |
| 上游投递现状（当前一页） | `archive/20261219-reports-old/upstream-status-20261125.md` |
| 在机内核 / 槽位 / 单元台账 / 存储策略 | `DEVICE/README.md` §1.1 / §2.2 / §3 |
| 动手前的坑 | `PITFALLS/README.md` §0 + 索引 |
| 从原厂到 b 槽直启的操作步骤 | `RUNBOOK-BRINGUP/README.md`（Phase −1…9） |
| 换机缺口 / 资产与 git 边界 | `RESOURCES/README.md` §3.5 / §3 |
| 文档去重执行账 / 审计依据 | `archive/20261219-reports-old/docs-slim-20261114.md`（本轮：入口收敛二轮）、`archive/20261219-reports-old/docs-slim-20261113.md`、`archive/20261219-reports-old/doc-dedup-audit-20261112.md` |

**已定不做 / 搁置（勿重推）**：正文只在 `TASKS` §4「本轮不投入」+ §1 各 ID 行（`G1-26/27/28` 已出列、`G1-10` 无 NFC 硬件、
`G1-30` slim initramfs）与 `RUNBOOK` §0.5（BL 解锁已定稿关闭）；`kexec` 定位见 `TASKS` §4「迭代通道」条。
**两条不变的硬约束**（内核必须自编 / 传感器栈要 forky-sid 级 `iio-sensor-proxy`+`libssc2`）= 正文在 `DEVICE/README.md` §1.1 末条。


**保留但需知道的旧账**：换机缺口（`RESOURCES` §3.5 + `versions/migration-gaps-2026-10-17.tsv`）、
宿主 rootfs 方向（Alpine → Debian/Mobian，2026-10-26 用户定，`archive/20261219-reports-old/mobian-migration-plan-20261021.md` + `TASKS` T14（T17 已随 sessions 下沉））、
单元台账（`DEVICE` §1）。
---

## 4. 快速入口命令

```bash
cd ~/y700-elden          # ★ 启动入口即此（旧 cd 包装与根目录兼容包装 build.sh/iterate.sh/pack.sh 均已移除 → PITFALLS §15.1）
# 【收尾自检】退场入口 / vk 版本账与内核身份 / manifest 完整性 / 静态卫生（全绿再收工）
scripts/check-doctor.sh
# 【版本对账】“这个 boot.img 里到底是哪个内核” / 重生成对齐表
python3 scripts/vk-identity.py --gate                    # 只看命名/溯源规则结果
python3 scripts/vk-identity.py > versions/vk-kernel-identity.tsv   # 重生成（随后连表一起提交）
# 【脚本账】全量可执行入口清单（live / hist-only / unreferenced；整理轮用，勿手改表）
python3 scripts/static-scan.py --inventory | sed '1d' > versions/scripts-inventory.tsv
# 【动手前 30 秒】引导链类问题（解锁/AVB/降级/GPT/EDL）先查本地既有结论（PITFALLS #87）
grep -rn -iE "unlock|解锁|sn\.img|rollback|testkey|073" \
  .pi/skills/*/references/*.md *.md archive/topics/*.md | grep -v '^Binary'
```

```bash
# 目标形态：b 槽直启 Linux（~5–9 s 进 Phosh），日常不需 fastboot
sudo bash elden-net.sh && ssh -o StrictHostKeyChecking=no root@192.168.7.1
# 内核迭代＝统一入口 scripts/iterate.sh（四档环，细则 RUNBOOK §迭代）
scripts/iterate.sh mod <driver-dir>              # 环0：=m 模块热载 ~30s 不重启（需先应用 fragment-modular）
#   成功判据 = build-id 匹配（脚本会自己打印 ✅/❌ 并在未确认时 rc=1；见 PITFALLS #447）
LOCALVERSION=-debug-vkNN scripts/mod-loop.sh <driver-dir> --reload <mod-name>
#   设备 UTS 与本树 KV 不一致时脚本会 REFUSING；跨 KV 只能用 --bootstrap 或 --allow-mismatch
scripts/iterate.sh kernel VERSION=vkNN           # 全量重编（零写盘快环：kexec 可用，但目标无显示/USB，见 §4「迭代通道」条）
scripts/iterate.sh kernel --flash VERSION=vkNN   # 写回 boot_b（设备写：按 .pi/AGENT-OPS.md 先备份后执行）
scripts/device-lock.sh --status                  # 谁占着设备；并发子代理写操作前必查
# ★ 绝不跑 olddefconfig（会删 CONFIG_ARCH_QCOM → 死内核，PITFALLS #162）
ssh elden-root 'sync; reboot bootloader'   # 唯一软路径进 fastboot（PITFALLS #650）
#   ⛔ 作废（2026-11-19）：`./cycle.sh --soft`（sysrq-b 暖复位，到不了 ABL）与 `eldroid-bootctl` 均不可用（PITFALLS #690）
fastboot boot bootslot-b/boot_b-minbase-labellinux-20261119.img  # 零写盘·持久变体（vk192 核/DTB/initrd + 磁盘根，cmdline LABEL=linux），功能测试用（PITFALLS #93）
#   历史：boot_b-f2fs-root.img 的 cmdline = LABEL=linux18，而 linux18 已于 2026-10-31 删除 ⇒ 该件永久起不来，勿用
fastboot boot <img>                        # 零写盘·纯RAM变体（无桌面/服务）仅内核/引导级验证；先 blank 活跃槽 dtbo 否则卡 logo（PITFALLS #1/#10）
# 新单元开工三件套（先写台账，再备份，再手术）
fastboot getvar serialno; adb shell getprop ro.boot.hwboardid   # → 写进 DEVICE/README.md §2.2
sh scripts/gpt-dump.sh                                          # 打印本单元 backup_lba（禁跨容量档复用）
# b 槽三件套备份：本 ABL **无 fastboot fetch**（实测与报错全文见 PITFALLS #290）
ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/boot_b of=/tmp/boot_b.img'  # 再取回；或从官方线刷包解出
python3 scripts/slot-attr.py show                               # 槽位属性（在 GPT attribute，非 misc）
# 设备侧三态判据（显示问题）：NOCARD / STORM / GOOD
scripts/q28-devprobe2.sh          # 在设备上跑（SSH 读全 dmesg + 查 card0）
scripts/trial.sh                  # 一次设备实验 = 一条机器可读记录（reports/trials/，--reset 必填）
```
