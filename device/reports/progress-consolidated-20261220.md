# 各路线进度总览 + 文档/脚本精简 + 维护者邮件现查（2026-12-20）

> 本轮交办：「整理我们各个路线的进度，精简文档，淘汰过时内容和脚本，查阅邮件相关项目的 maintainer 邮件等；注意 peer 工作不要干涉；派发子代理」。
> 时间：2026-12-20 12:1x–12:5x CST（UTC 04:1x–04:5x）。HEAD 基线 = `2f33375670`。
> 边界：**未叠加 peer 未提交改动**（peer 的 `reports/review-t140-20261220.md`、`reports/review-m8v9-20261220.md`、`reports/dwc3-v18-host-role-*.md`、`reports/pms-26-mr-20261220.md`、`reports/hexagonrpc-pr31-hardware-verify-20261220.md`、`reports/pending-upstream-mail-20261220.md`、`reports/fw-vpu35-p4-restore-20261220.md`、`TASKS/sessions/2026-12-20-第144轮-收尾未解调查.md`、`reports/device-nav-intent-test-20261219.md` 等**原样留在工作区，未改写/未回滚/未提交**）。本轮未碰设备写（仅一次 `device-ctl who` 与只读 `ssh` 状态查询）、未发信/未评论/未 push。
> 子代理（researcher ×3，均只读落盘）：内核邮件现查、用户态 forge 现查、文档/脚本审计。合并结论在本报告与三份子报告。

## §0 结论（数字先行）

1. **设备在线且当前根可用**：`scripts/device-ctl who` = 在线（Linux），在机 **vk212**（`uname -r`=`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；根 = Debian **forky/sid**（`/etc/debian_version`=`forky/sid`，`/dev/sda17` 189G/7.5G，**1082** 已装包，`systemctl --failed`=**0**）；桌面 = sid 官方 **phoc 0.59.0-1 / phosh 0.59.0-1+b1 / pms 0.59.0-1 / stevia 0.59.0-1**；`droidloomd`=inactive 且无 `/var/lib/droidloom/package.json`；`elden-sensorspd`=inactive、`elden-sensorproxy-sync`=inactive、`iio-sensor-proxy`=inactive（安全态）；`adb` 仅他人机 P40、fastboot 空。
2. **文档精简**：`INDEX.md` **81,908 B → 29,552 B（−52,356 B / −63.9%）**，原 §0 的 2026-12-07→12-19 轮次块 **195 行逐字下沉**到 `TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`（56,604 B）；`doc-sink-verify --negctl` = **rc=0 / missing=0**；新 §0 = 9 条路线进度总览（含 12-20 现态）。`DEVICE/README.md` §1.1 顶条 12-18 旧现态改为历史、补 12-20 实测现态；`TASKS/HUMAN.md` 把 **8 条**已完成/已放行项（H19/H58/H44/H23/H55/H57/H13/H54）归档到「已完成（不删）」，在办从 13→**5 条**（H8/H10/H11/H29/H53）。
3. **脚本淘汰**：按项目口径（保留文件 + `# RETIRED` 头 + 台账行，不 `git rm`）退役 **A 类 6 件**（`scripts/t120-drag-device-probe.sh`、`scripts/denial-droidloom-evidence.sh`、`scripts/ath12k-scan-rescue-matrix.sh`、`scripts/droidloom-composer-diff/{calls2,rel}.sh`、`scripts/droidloom-symbol-matrix.sh`），`versions/retired-scripts.tsv` **41→47 行**；B 类 **25 件** + droidloom 升级链组 8 条只出候选（审计 §3，未动）；C 类 585 件不得动清单在审计 §4。
4. **维护者邮件现查（只读）**：内核窗口 12-17T00:00Z→12-20T04:36Z：INBOX 1209 封，**真人维护者新回复 2 封**（Thinh Nguyen 12-18 dwc3 v17 线程 / Bryan O'Donoghue 12-18 camss csid v3 重复）；**aw88461 v2 12-20 03:12–03:16Z 新到 sashiko 3 封待 triage（1 Medium + 2 Low）**；其余在飞对象无新真人回复。用户态 45 对象：**新维护者/评审者文字回复 6 条/7 notes/5 对象**，**`phosh!2005` 已于 12-19T17:47:23Z 被 guidog 批准但 `need_rebase`**；**新 merged 0 / 新 closed 1（ATL!377 我方自关）/ 新 opened 1（pms Draft !418）**；`droidloom v0.1.0-67` 已发布。两份明细 = `reports/maintainer-mail-kernel-20261220.md`、`reports/maintainer-mail-userland-20261220.md`。

---

## §1 各路线进度（现状 → 下一动作）

| 路线 | 现状（可指回的读数） | 下一步 / 阻塞 |
|---|---|---|
| **设备 / 根** | 在线 vk212；Debian forky/sid；1082 包；failed=0；fork 5 件 manifest 未覆盖；传感器安全态；`qcom/vpu/vpu35_p4.mbn` 已恢复（firmware-audit 120/120，`reports/fw-vpu35-p4-restore-20261220.md`）；新根来源/构建记录 `[未证实]`（`reports/android-line-history-followup-20261220.md` §4） | fork manifest 5 件覆盖；`topbar-color` 标定；传感器恢复需取证通道已就绪（12-19）+ 用户裁决/在场；主机半成品 `/opt/elden/mobian-rootfs-20261219`（3.0G）**2026-12-20 复核已不存在**（见 `reports/human-decisions-20261220.md` §2） |
| **G1 主线 Linux + 上游化** | G1 封账快照 **36/38**（2026-12-08 历史）；已合入/取件 = M3-DTS 板 DTS+binding（`qcom-arm64-for-7.5-2`）、M6 DSI-PHY v3（`ad98aa1f1119e3`）、M10 ADSP non-secure（`6b032524be16`）、P3 gamma LUT（`85ed774d`）、aw88461 v3（`2f1e8c7f7cd3`+`e316e097ee60`）、coresight modules；在飞 = aw88461 v2（12-20 **12/12 实发** + lore 12/12 在档 + sashiko 3 封待 triage）、WCN7861 BT v6（12-17 实发）、M8 mdss v9 备料（复核 P1=1 待修 cover 文案）、dwc3 v18（12-20 host-role 双口 PASS，`reports/dwc3-v18-host-role-result-20261220.md`；门禁态）、elden-dts v13（排 12-21）、q6apm（排 12-22）、pstore ping（12-23）、battmgr ping（12-24）、T140 reply+boot-draft（复核 OK-with-notes P1=3）；撤回❌ = camss v3（重复）、M9 等；aw86927 v5 等 Dmitry | 逐日排期执行：12-21 v13 / 12-22 q6apm / 12-23 ping-08 / 12-24 ping-01（当日重跑 check→request→approve→send）；M8 v9 与 T140 最早 12-25 冲突待选日+批；dwc3 v18 待批；aw88461 v2 sashiko 3 封先只读 triage（v3 与否待裁） |
| **G2 安卓容器 / 安卓 a 槽** | G2 封账 **10/13**（历史）；droidloom 67 曾在旧 Denial 根通过（现根未装）；安卓 a 槽 E-H 定因 = 原厂 super `com.android.ondevicepersonalization.capex` 损坏 → zygote `NoClassDefFoundError`（`reports/android-aslot-rawdump-rootcause-20261218.md`）；下一步 E-I = 换同版本完好 capex（未做）；Limbus root 目标仍卡 a 槽；五条 E 门 plan-only（cpg 41/41 登记，生产接线 0，`reports/android-line-history-followup-20261220.md`） | E-I 换 capex（需 userdata/super 写盘窗口与备份）；E 门按最小顺序接线；Waydroid 冷备不动 |
| **G3 x86 / Steam** | 现无可用运行环境（新根未装 droidloom/box64/Steam）；历史证据：Alpine Box64+Wine PoC、Debian sid 原生 Steam 到登录界面、Denial box64 0.3.4 过 busybox + Steam ARM64 到 `WaitingForCredentials`（存档） | 重新搭环境才会推进；Steam 登录 = 人工门 |
| **phosh+mobian 桌面** | 12-19 晚已建 Debian sid 新根；开发环境 32/32、failed=0；上游：pms #26 已开 Draft **!418**（12-20，`reports/pms-26-mr-20261220.md`）、phosh !2005 第三轮等 guidog（现 **approved + need_rebase**）、phoc !829 6 unresolved、stevia !350 16 unresolved、phoc #437 0 回复、wayland-protocols #343 等 agx、phosh !1563 已停/关账 | `phosh!2005` rebase 到 main `54706408` + force-push（外发需放行）；`pms!418` 等评审；`phoc!829`/`stevia!350` 按已承诺评审改代码/描述（不 ping）；`#343` Draft MR 待用户批 |
| **Denial Mobile 线** | 12-19 17:0x 收束停止推进（本地 25 枚 `elden-port` + phonewave 草稿未 push）；Step2 挂死已排除 handoff 全段 / pstore+early-gadget / arm-smmu 单因；根备份双份（本地+云盘）；7 条 issue 已提（全 0 评论）；PR 备料本地留档 | Step2 通过前禁止 push/开 PR；等维护者回 7 issue；保持归档 |
| **用户态上游 / ATL** | ATL !373/!374/!375 已回推等复查（Mis012 要求 commit message 全人工，!375 需人工重写）；!376 无评论；!377 我方自关；!368/!369 旧等；!370 欠 32-bit 回答+rebase；droid-juicer !46 等；audioreach-topology #99 9 天无回；hexagonrpc PR #31 两修已上机验证并回帖（`reports/hexagonrpc-pr31-hardware-verify-20261220.md`）；Mobian qcom-linux #61 13 天无回；GTK GDK nav 补丁本地；Qt/GNOME 草稿待批 | 等评审；需外发的改版（`phosh!2005` rebase、ATL 人工 commit message、#343 Draft）逐件按批准门走 |
| **外发 / 邮件线** | 12-20 aw88461 v2 12/12 已发（`Result: 250`，MID `<20261220030550.1032198-1..12-xiaqinghuan@mail.ustc.edu.cn>`，lore 12/12 在档，P02→done）；12-18 M8 v8 4/4；12-17 WCN7861 v6；12-16 camss v3 + reply-luiz；12-14 ping-03；12-13/12-15 其它 | 排期见 `out/mail-20261209/CALENDAR.tsv`：12-21 v13 / 12-22 q6apm / 12-23 ping-08 / 12-24 ping-01；当日重跑三闸；新增待裁 = aw88461 sashiko triage、M8 v9 vs T140 选日、dwc3 v18 批准 |
| **治理 / 门禁** | 五条 E 门（GPT-COVERAGE/BACKUP-SUFFICIENCY/RC-PROPAGATION/POST-STATE/HIGHRISK-REGISTRY）selftest 47 cases 绿、cpg 41/41 登记、生产接线 0；`promise-check` P01/P02 均 done；`retired-scripts.tsv` 47 行；`check-doc-assets.sh` 新 sink 已纳入扫描面；`human-ledger-check` 在办 5 条 | 本报告落盘后跑 `check-doc-assets.sh` / `check-doctor.sh --domain docs` / 全量 doctor 复核；E 门接线另轮 |

---

## §2 邮件/维护者现查摘要（只读；明细见两份子报告）

### 2.1 内核（`reports/maintainer-mail-kernel-20261220.md`）

- **新真人维护者/评审回复 2 封**：
  1. **Thinh Nguyen 2026-12-18T00:22:31Z** `<ayR69kwk7o5kTlHi@vbox>`（dwc3 v17 线程）：v18 要发列表、Cc 新驱动/binding 维护者、**host+device 两 role 都实测**；并点名「回复请自己审阅，agent 输出浪费评审时间」。→ 与 12-20 host-role 实测 PASS 对齐；后续回信措辞需人工过一遍。
  2. **Bryan O'Donoghue 2026-12-18T11:23:40Z** `<7b8b55ab-2e62-40fb-b838-47783a91ce26@linaro.org>`：camss v3 与 `camss-next` 冲突且 `e7c03fedf123a` 已覆盖同题 → 我方 12-18T15:14:17Z 已回 drop，**已闭合，不投 v4**。
- **新机器人评审待 triage**：**aw88461 v2 3 封 sashiko（12-20T03:12/03:14/03:16Z，MID `sashiko-outbox-280069/280074/280078@kernel.org`）**：`03/11` Medium（`amp->reset==NULL` 时跳过软复位 ⇒ 粘滞 SYSST）＋ Low（probe 无 GPIO 仍睡 3ms）；`06/11` Low（缺 `Fixes: e316e097ee60`）；`07/11` Low（`AW88461_1000_US` 命名不表用途）。**未 triage**。
- `aw88461 v2` lore **12/12 在档**（已纠正此前「待确认」）；patchwork series `1249172`（state=new）。
- 其余在飞对象（wcn7861-bt v6、m8-mdss v8、elden-dts v13、aw86927 v5、camss series v2、pstore、battmgr、q6apm、board-dts-conformance、nt36536）窗口内**无新真人回复**；Junk 87 封 0 命中我方对象。
- **文档漂移已修**：`TASKS/UPSTREAM.md` WCN7861 行从 v5 更新为 **v6 2026-12-17 实发**；M11 下一动作更新为 12-23；G-E2 更新为等 Dmitry。

### 2.2 用户态/forge（`reports/maintainer-mail-userland-20261220.md`）

- 现查 **45 对象**；新增维护者/评审者文字回复 **6 条 / 7 notes / 5 对象**：`pms#26`（guidog 12-19 17:36Z，说开了 MR 再看）、`ATL!373`（julianwi ×2）、`ATL!374/!375/!377`（Mis012 各 1）、`hexagonrpc#31`（beebono 12-19 23:27Z，两 bug 已由我方 12-20 修+上机验证）；社区回复 1（`wayland-protocols#343` Quackdoc，非维护者）。
- **关键非文字动作**：**`phosh!2005` guidog 12-19T17:47:23Z 批准**（`approved=true`），但 main 前进 5 提交至 `54706408` ⇒ `need_rebase`（无冲突/0 unresolved/只动 `monitor.c`）。→ **rebase+force-push 即可解锁合入（外发动作，需批准）**。
- 新 opened：`pms!418` Draft（CI `1168934` success）；新 closed：`ATL!377`（我方自关，非合入）；新 merged：**0**；新 release：`droidloom v0.1.0-67`（12-17）。
- 旧欠账无新回复：`phoc!829`（6 unresolved）、`stevia!350`（16 unresolved）、`phoc#437`（0）、`qcom-linux#61`（13 天）、`audioreach-topology#99`（9 天）、denial 7 issue（0 评论）、linux-perpetua/phonewave fork（`elden-port` 未 push，按 Step2 阻塞）。

---

## §3 文档/脚本精简执行账

1. **构建基线**：`/tmp/INDEX.pre-trim-20261220.md`（= 本轮前 `INDEX.md` 副本）；复算命令：
   `python3 scripts/doc-sink-verify.py --baseline-rev HEAD:INDEX.md --current INDEX.md --sink TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md --negctl` ⇒ 基线 `#` 行已在 sink 附「原行 7」保留；`missing=0`、negctl rc=1（删一行必红）。
2. **INDEX.md**：新 §0 = 九条路线进度总览；旧 12-07→12-19 块逐字进 `TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`（头注 + 原行 7 附录）；`scripts/check-doc-assets.sh` 的默认扫描面已加入新 sink（旧 12-12/12-08 下沉件同口径）。
3. **TASKS/HUMAN.md**：已办/已放行 8 行（H19/H58/H44/H23/H55/H57/H13/H54）移入「已完成（不删）」；`最后核对` 刷新 12-20；H10 基线改 `v0.1.0-67`；在办 5 条（H8/H10/H11/H29/H53）；`human-ledger-check --check` A/B 0 违例。
4. **DEVICE/README.md §1.1**：顶条换为 12-20 实测现态（vk212/在线/Debian forky/sid/1082 包/failed=0/官方 phoc-phosh 0.59.0/传感器安全态/vpu35 已恢复/新根来源未证实），12-18「无可用 Linux」降为历史现态。
5. **TASKS/UPSTREAM.md**：列口径基准日、当前一页快照计数（162 目录）、WCN7861 v5→v6、dwc3 v18 门禁 + host-role PASS、M4-a′ 已发+sashiko 待 triage、M8 v9 复核 P1、M11 ping2 12-23、G-E2 已回信；行内均 ≤600 字符、阶段词表合法。
6. **退役 6 件**（`# RETIRED 2026-12-20` + `versions/retired-scripts.tsv` 新增 6 行；`scripts/README.md` / `versions/scripts-inventory.tsv` 由生成器重跑）：见 §0-3 与 `reports/doc-script-audit-20261220.md` §3；B 类 25 件 + 升级链 8 条仅候选，未动（含 3 条断默认路径 B 类）。
7. **未动清单**：`scripts/doctor/**`、`.githooks/**`、`packaging/**`、兼容 wrapper、`scripts/send/**`、`versions/retired-scripts.tsv` 既有 41 行、`.pi/plans/**` 旧轮目录（§56 现有外部引用，归档案不自动做）。

---

## §4 待用户/人工门（按急迫序）

1. **`phosh!2005` rebase + force-push**（guidog 已批准；不改内容只变基到 `54706408`）——外发需放行。
2. **12-21 elden-dts v13** 当日 `send-gate check --base ca0eb21c2777` → request → approve → send；**12-22 q6apm** 同理（H44 已放行，当日只需三闸）；**12-23 ping-08 / 12-24 ping-01** 同理（H13/H16 已放行）。
3. **aw88461 v2 sashiko 3 封 triage**（先只读判 Medium 是否成立；是否出 v3 待裁，不抢 12-21/22 日位）。
4. **M8 mdss v9 vs T140 reply+boot-draft**：最早同为 12-25，需二选一（并批 boot-draft 两枚、修 v9 cover P1 文案）。
5. **dwc3 v18**：host-role 实测已 PASS（`reports/dwc3-v18-host-role-result-20261220.md`），待 `send-gate check/request` 与批准；回信/cover 措辞需人工过一遍（Thinh 12-18 点名）。
6. **设备/主机人工项**：传感器取证窗**已建并 PASS（12-19）**，现只剩用户裁决重开 D22 + 在场 + 清 `/var/lib/hexagonrpc` overlay；`/opt/elden/mobian-rootfs-20261219` 3.0G **2026-12-20 复核已不存在**（幂等脚本 `scripts/clean-mobian-rootfs-20261219.sh`）；H29 pipewire issue 浏览器点 Create（已裁定重复作废）；H53 三指手势真手指验收（已裁定不排期）。

---

## §5 证据与指针

- 子报告：`reports/maintainer-mail-kernel-20261220.md`、`reports/maintainer-mail-userland-20261220.md`、`reports/doc-script-audit-20261220.md`。
- 新落盘/修正：`TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`、`TASKS/sessions/2026-12-20-路线进度整理与精简.md`、`INDEX.md`、`DEVICE/README.md`、`TASKS/HUMAN.md`、`TASKS/UPSTREAM.md`、`scripts/check-doc-assets.sh`、`versions/retired-scripts.tsv`、6 个退役脚本。
- 证据目录：`out/maintainer-mail-20261220/kernel/`、`out/maintainer-mail-20261220/userland/`、`out/doc-script-audit-20261220/`。
- 被引用的前序报告（本轮归拢指针，避免孤儿）：`reports/dwc3-v18-host-role-ready-20261220.md`、`reports/review-m8v9-20261220.md`、`reports/review-t140-20261220.md`、`reports/pending-upstream-mail-20261220.md`、`reports/hexagonrpc-pr31-hardware-verify-20261220.md`、`reports/pms-26-mr-20261220.md`、`reports/ath12k-vht-p40-20261216.md`、`reports/m8-krzysztof-r114-20261216.md`、`device/archive/2026-12-21-decisions/m8-v8-decision-r92-20261213.md`、`reports/promise-checkpoint-20261216.md`。
- 说明：peer 未提交文件保持原样（见文首）；本轮提交只含本报告列出的自有文件。

## §6 本轮收尾读数（2026-12-20 13:0x CST）

- 计划门 `bash .pi/plans/progress-trim-mail-20261220/gate.sh`：**PASS=5 / FAIL=0 / SKIP=0**；`gateplan check` = **FAIL=0 / WARN=0 / OK=1**。
- `doc-sink-verify.py --negctl --baseline /tmp/INDEX.pre-trim-20261220.md`：**missing=0**；删一行阴性对照 rc=1。
- `scripts/check-doc-assets.sh`：**checked=2217 / missing=0 / PASS**（注：命令 = `bash scripts/check-doc-assets.sh`）；`reports-orphan-check.py --check`：**611 篇 / 0 孤儿**；`reports-index.py --check` 最新。
- `scripts/doctor/04-retired.sh` 口径：`versions/retired-scripts.tsv` **47 行**，6 件新退役均带 `# RETIRED 2026-12-20` 头；`scripts/README.md` 结构指纹最新（616 入口）。
- `scripts/human-ledger-check.py --check`：**在办 5 条**（H8/H10/H11/H29/H53）、A/B 违例 0；`promise-check`：P01/P02 done。
- 全量 `scripts/check-doctor.sh`：除 1 条 **peer 未提交文件** `reports/review-t140-20261220.md` 的 §60 S3 自述误报（正文有「Result: 250」干跑示意而自称本轮无外发动作；按用户「不要干涉 peer 工作」未改该文件）外，**FAIL=0**；其余 WARN=18 为既有 out sha 未登记与 HISTORY days 未刷新。
