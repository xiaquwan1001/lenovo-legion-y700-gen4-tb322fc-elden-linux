# 工作区索引 — TB322FC "elden"（SM8750P）固件与驱动研究

> **入口。** 新会话：**§0（现在一页）→ §2「入口阶梯」**（含时间序权重）→ 需要细节再进对应文档/专题档案。
> **唯一入口 = 本文件**；根目录 = 入口 `INDEX.md` + 项目身份 `AGENTS.md` + 公开 `README`/`PROGRESS`（**公开门面，agent 默认不读**），**7 个角度文件夹**（`DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/`），各自 `README.md`（策展 SSOT）+ `sessions/`（会话进度）；标准见 §2。
> 2026-10-03：git 纳管 + 文档收敛（12→6）；自检 `scripts/check-doctor.sh`；不再有 SQLite/生成物。
> **★ 2026-11-29 06:0x–07:0x CST（无人值守轮：昨夜断电未提交件补齐 + 传感器链 33 h 静默死亡定因）**：
> ① **昨夜两件已补提交**（`f818ed9a7`）：L1 `§7 叙事下沉`（`TASKS/sessions/2026-11-28-TASKS-5-7-叙事下沉.md`，UPSTREAM §7 头 3 行 268 B）+ L0 第二轮通信快照 `reports/comms-track-20261128-c.md` §7；`reports/README.md` 重生成、门 FAIL=0。
> ② **传感器链静默死亡 33 h（本轮发现）**：`elden-sensorspd` 用 `Type=oneshot`+`TimeoutStartSec=180` 把**长驻** `hexagonrpcd` 每 **190 s** 杀一次（自 2026-11-27 20:53 起累计 **533 次**），每次泄漏一个 DSP PD；PD 槽耗尽后所有 attach 返回 DSP 错误码 28（`ENOSPC`）⇒ 传感器实际已死，T52/T53 当时的判据成立（之后才坏）。**只能 reboot 清**（`remoteproc stop` 会整机复位，`PITFALLS #773`）。已修：unit 改 `Type=simple` + `RestartPreventExitStatus=4` + 限速移到 `[Unit]`（写在 `[Service]` 被 systemd 忽略），设备已同步（`9d7e4f64…`）；验收 `running/0/success`、`etime>180 s`、`HasAccelerometer=true`、`Accel sent by driver`。`reports/sensors-attach-flap-pdleak-20261129.md`、`PITFALLS #772`、`TASKS/NEXT.md` **T54**。
> ③ **T49 余项收口（宿主侧）**：`layout/0004`（keypad.ui 布局菜单键 + `PosKeypad::layout-menu-requested`）+ `po/0005`（`zh_CN` 11 条全译，`Keypad`→小键盘）；父代理独立复核补丁 dry-run 全绿、产物 sha `75e2a199…`、max GLIBC 2.34；**设备已装新件**（旧件 `.bak-20261129` = `361e393b…`），`ime-single-stack.sh` C1–C9 仍全绿，生效待下次会话/OSK 重启（`pkill` 会「画得出按不动」）。`reports/osk-t49-keypad-menu-20261129.md`。
> ④ **§7 M 系列对 mainline 现查**（`reports/upstream-m-series-recon-20261129.md`）：mainline 与 linux-next 均 `7.4.0-rc4`，**真进 mainline 的我方提交 = 0**；进维护者树+next = 3 枚/1 系列（wl2868c 在 `broonie/regulator` + linux-next，torvalds 404）；上游替我们做掉 1 件（M12 ↔ `be5e7367bceb`）。**漂移 5 条**待父代理合并进 §7（M2 两件静默 32/12 天、M3-DTS 行停在 v9 而 v10 已实发、M4 缺 camss v2 在审、M6 缺 Dmitry `Reviewed-by`、`M3-6` WCN7861 从未投且无台账行）。
> ⑤ **台账漂移清单**（`doc-audit` 只读 lane）：P1 ×8 / P2 ×11，本轮已就地修 ②-1（T1 已发却挂「需用户点头」）/②-2（D13 三处说法 ＋ D13.md 补「上游顺序裁决」节）/②-3（N4/N5 硬件解码已解）/②-4..②-7（INDEX §0 三处自相矛盾 + TASKS/README 路由表硬数字）；余项见 `.pi/plans/2026-11-29-台账漂移清单.md`。
> ⑥ **补记（11-28 已收口但 §0 未记账）**：D14 反向接法结项（`reports/d14-reverse-wiring-20261128.md`）· T45 phoc 0.46 交叉编上机（`reports/build-env-cross-vs-podman-20261128.md`）· T44 四件 Ubuntu 路线打通（`reports/t44-ubuntu-build-scoping-20261128.md`）· T51 apk 基础设施 1–3 步（`reports/apk-install-mvp-20261128.md`）· T40 iris colorspace v3 10:36 实发（MID `<20261128023628.24408-1-…>`）· T42 fork 生态评估（`reports/droidloom-fork-survey-20261128.md`）· T48 `#763` 由 upstream 0.1.0-52 修掉（`reports/droidloom-upgrade-52-763-20261128.md`）。
> ⑦ **设备现态**：见 `DEVICE/README.md` §1.1 ★现态（本轮 ssh 实测更新）；本轮发生过一次整机复位（06:0x），复位后自愈。
> ⑩ **T29 U1–U6 上游件起草完成（无一件可投）**：6 目录 / 14 文件（每份 README 三问门齐、mr-draft 均带 AI 披露）⇒ U1 已提交（gmobile `!131`，仅 review 跟进）· U2 动机被用户 11-28 裁决否掉 · U3/U4/U6a 卡一次设备窗量化 · U6b 不发（无证据）· U5 HOLD（等协议层）。`reports/phosh-u1-u6-drafts-20261129.md`、`patches/upstream/phosh-u*-20261129/`。
> ⑪b **报告/门现值（现查，别引旧数字）**：`reports/` 篇数与孤儿数一律跑 `python3 scripts/reports-orphan-check.py --check` + `python3 scripts/reports-index.py --check` 取当次读数（2026-11-29 曾记 796 篇/孤儿 0；2026-11-30T03:5xZ 现查 **890 篇 / 孤儿 0**（`reports-index.py --check` + `reports-orphan-check.py --check` 当场读数，勿再引旧数））、`docs-health` **2026-12-05 15:2x 现查** = 0 FAIL（`~/.pi/agent/bin/docs-health --brief`，别引旧数）、`check-progress-counts` G1 36/38 · G2 10/13（G1 进行中 2 = `G1-38`/`G1-39`，PMTU 2026-11-30 拆出）、`packaging/verify --offline` FAIL=0、用户态镜像门 同 sha 配对 34 ｜ 白名单漂移(WARN) 1（已裁定）｜ 白名单外漂移(FAIL) 0。
> ⑪ **T51 双击 `.apk` 图形入口 + cell 默认路由收口**：`apk-install-gui`（zenity）+ `apk-install.desktop`（MIME 关联）+ `deploy-desktop-shell.sh §21` 五件判据（反作弊实测篡改 ⇒ MISS=1）；`--serial auto` 从 `adb devices` 挑唯一一台（0/多台都拒）。`reports/apk-install-verbs-20261129.md`。
> ⑨ **droidloom `droidloom-wayland` 52 重编回填（T43/T38 补丁）**：52 升级把 4 个 runtime 件整体覆盖 ⇒ `/usr/bin/droidloom-wayland` = 52 原件 `01e3d30c…`，**T43 的两条 `text_input` 补丁随之丢失**（52 源码仍未含该修法）。已从 52 源树重打两贴（`0002` 对 52 上下文 hunk FAILED ⇒ 重生成 `0002b-…-for-52.patch`）、只重编该件并上机替换（新件 `19105ad1…` / 7 955 824 B / GLIBC 2.39，备份 52 原件在 `/root/droidloom-backup-20261129/`）：`cargo test` 101+8 passed、cell `Android is ready`、adb 在线、journal 无 error。其余 3 件留 52 原件（我方无补丁）。`reports/droidloom-52-wayland-t38-rebuild-20261129.md`、`PITFALLS #768` 补充节。
> ⑧ **D10 通信（本轮父代理自跑；子代理卡在 keyring 锁的 IMAP 上已停）**：**droidloom `#65` 上游已关单**（维护者经机器人：正是 0.1.0-52 的 `b30e8d8` 修掉，要求升级重测）⇒ 已按「默认外发 + 报备」回帖实测（号段框 11 位逐键全落 + Settings 6 字对照，comment `7246731211`）；`#69`/`#48`、gmobile `!131`、phoc `!829`/`#125` 全无变化；**USTC INBOX 本轮未读（无图形会话 ⇒ keyring 锁）**，wayland-devel 那封仍 lore 404（待回订阅确认）。工具事实：`gitlab.gnome.org` API **必须 `curl --noproxy '*'`**（走本机代理一律 406）。`reports/comms-track-20261129.md`。


> **★ 2026-12-02 23:0x–23:5x CST（夜间收尾轮：4 lane 产物 + 3 封上游回信实发 + 明日 5 项待办）**：
> ① **D10 d 轮**（窗 `01:49Z→15:03Z`，13.2 h）：人类 **10 条**（邮件 4 / GitLab note 6）、需我方动作 7 条；我方窗内发 30 封（nt36536 v3/v4/v5 + panel v3 + mdss v6）、**人类回信 0**；真增量 = alsa-devel 9 封 hold **已放行**。`reports/d10-monitor-20261202-d.md`。
> ② **用户「可以发，可以撤回」后实发 3 封认收类回信（3/3 `Result: 250`）**：Srini（sm8250-widgets **NAK** 认收 + 撤件 + 用途说明）、Krzysztof（nt36536 一天五版认收 + DT 侧撤回 + 下次发版前的本地验证方案）、Mathieu（coresight 口径）；MID `<20261202151839/41/43…>`，`out/mail-20261202/SENT.md` §12。**发前改掉一处假陈述**：草案原写「patchwork dt 侧已 handled-elsewhere」，实测 `15045554/15045556` 仍 `state=new` ⇒ 改为「仍为 new，若要显式状态标记请告知做法」；撤回的执行面受客观限制（patchwork 无提交方状态 API）。
> ③ **T88-P4 三条产物**（均过父代理独立复跑）：补丁分流台账 54 行（still-needed 11 / resend 13 / drop 18 / 不可核 7）、stevia rebase 10 件（新 worktree 复跑 10/10，`write-tree 489e990b`）、**phoc 0.59 交叉编件**（`80ae101c…` 839 520 B + `libwlroots-0.20.so 49eaa821…`，max GLIBC 2.38，7 枚补丁标记在）。
> ④ **T86 vendor DTBO 取证结项**：A（板级 DT 补全）**无对象**、B（驱动 optional）成立；更正原报告两处（md5 张冠李戴 / 「5 提到 1 完整定义」）。**T87-T4 结项**：drag handle 属 `PhoshHome`、home bar pill 是 powerbar，phosh 无下滑隐藏 OSK 规则。
> ⑤ **D24 54→55 件准备完**（004 判据修好 + 新 55 脚本 + 物料 `/tmp/droidloom-55/`）；**上游 55 的 helper 仍无 004** ⇒ 上机必须装我方件。
> ⑥ **明日待办 = T92–T96**（`TASKS/NEXT.md` §4.0a）：T92 phoc 件上机（**装前先改 §43 B6 门 + 建 `versions/local-bins.tsv`**）、T93 stevia 件编译+上机、T94 droidloom 55 上机、T95 GitLab 三回复现状核对（**#1329 我方已回 ⇒ 草稿作废**）、T96 mdss v6 两条 sashiko + 批量机检漏报定因。**本轮一律未上机**（用户令「收尾等明天」）。
> ⑦ 门禁 `check-doctor --fast` **FAIL=0 WARN=3**（t84 worktree 待重审 / coresight 台账 unknown / 子门墙钟）；设备零写入（仅只读查询）。

---

> **★ 2026-12-03 08:0x–08:4x CST（用户在场验收反馈轮：六条逐条落地）**：
> ① **H1 / C8 用户验收通过**、**P5 PASS**（`GESTURE_APK_FLOWS_TEST_LISGD=1` route ①：左缘内滑后靶子窗真关）。
> ② **9 键数字键盘入口**（用户报「找不到」）已修：T49 的 `menu_add_keypad()` 原来被 numeric 用途门控 ⇒ 新补丁 `11-0009-keypad-entry-always.patch`（布局菜单始终有 `Keypad`），件 `7d3291b3…` 已上机，等用户复验。
> ③ **符号键盘左右空白**：静态取证 = 我们 11 枚补丁不碰 `src/pos-osk-widget.c`（符号层几何）与包内 `layouts.json`；嫌疑收敛到我们给 `src/ui/keypad.ui` 加的 `btn_layout_menu`（row4/width4）在符号视图下未回收空间 ⇒ 待一次 A/B 目视（装回 `.dpkg-dist` 对比）。
> ④ **foot 下滑收起 OSK 后不回调**：协议层已澄清（`zwp_text_input_manager_v3` v2 与 `zwp_input_method_manager_v2` 都在、foot 1.28 `+ime` 有 v3 串）；机制 = 焦点未变 ⇒ 客户端不重发 `enable`。新开 **T98**（3 条修法候选）。
> ⑤ **两处假红修正**：**T97 结项（前提不成立）** —— 设备 forky 后没有 `wayland-info`，`… | grep -c` 恒 0 被当成「syncobj 没广告」；补装 `wayland-utils` 后 **= 1**（58 globals），patch 6 正常。`scripts/atspi-probe.py` 取错 bus 名（设备是 `at-spi/bus_0`）已修；stevia 加 `GTK_A11Y=1`（user drop-in）后可被 AT-SPI 点名点键。新 PITFALLS **#824**。
> ⑥ 另记：`out/sysroot-sid-arm64` 在 lane H5 刷新 gnome-desktop 后**库不自洽**（链接报 `pcre2_*@PCRE2_10.47`、`gly_loader_set_sandbox_selector`），本轮用 `-Dc_link_args="-Wl,--allow-shlib-undefined"` 过链接；**待整包刷新**。`reports/osk-user-feedback-20261203.md`。

> **★ 2026-12-03 08:4x–09:0x CST（用户二次反馈 + 两条并行 lane）**：
> ① **9 键键盘 = 验收通过，不做直连键**（用户裁定「会占键盘空间」）：入口仍走 🌐 布局菜单 → `Keypad`；准备好的 `12-0010-osk-keypad-direct-key.patch` **未应用已丢弃**。
> ② **候选引擎 v5.1**（`packaging/…/elden-pinyin-completer`，已上机）：新增「**简拼前缀**」档（`dddd` → 弹道导弹/单打独斗/叮叮当当/地地道道/点点滴滴，`kkkk` 仍空是因为**词库没有坎坎坷坷** ⇒ 立项 **T99** 补词库）；另已有全拼前缀续词与首音节单字。用户例 `sjds`→神经毒素、`jjjj`→将计就计/斤斤计较 仍成立。
> ③ **联想词右侧空白/无 icon 按钮 = 上游行为**：`pipe` 补全器对 `mode-symbol`/`mode-menu` 返回 NULL，而 `mode_button` 恒可见 ⇒ 已加补丁 `12-0011-completion-mode-button-hidden`（无模式时隐藏该按钮），件 `e223f94a…` 已上机（12 枚补丁，回滚件 `.dpkg-dist` 在）。
> ④ **sysroot 整包刷新（用户授权）**：真漂移在账不在库 —— lock 702 行/170 个包重复、debs 707 个含 181 个旧版、5 个包盘上仍是旧库；刷新后 **lock 525 行、0 重复**，phoc 与 stevia **不加 `-Wl,--allow-shlib-undefined`** 即链过；phoc 重编逐字节相同（`9e422d7b…`），stevia `7b5ff612…`→`e223f94a…`。快照 `out/sysroot-sid-arm64.bak-20261203`（已入 `versions/out-artifacts.tsv`）。`reports/sysroot-forky-refresh-20261203.md`。
> ⑤ **bettbox 逐节点 GitLab 可达性（30 节点 × 3 目标，三遍自恢复）**：**14 可达 / 15 个 406 / 1 死节点**；406 严格按出口 **/24 段聚集**（`66.90.98/99.x`、`50.7.250.x`、`50.7.253.x`、`23.237.196.x`）；另一发现 = **`curl -A 'Mozilla/5.0'` 本身会被 WAF 判 406**（同节点同分钟内 python-urllib/真 Firefox 200，curl CLI UA 200）⇒ 以后判 GitLab 可达性别用浏览器 UA 的 curl。`reports/bettbox-gitlab-node-matrix-20261203.md`。

> **★ 2026-12-06 09:1x– CST（pi-auto 预约轮：频率门（PITFALLS #847）上线后第一轮上游发信 —— 零外发，4 份 ping 只备稿）**：
> ① **12-09 批次四封 ping 草稿落 `out/mail-20261209/`**（A2 battmgr / P3 gamma LUT / camss v2 / dwc3 v17），**M1-U6 撤下**（他人 `15028414` 覆盖同一 hunk，我方 v1 已于 12-04 撤回）⇒ dwc3 v17 补位。
> ② **必须错日**（不是偏好）：四封 Cc 均含 `@kernel.org` + `linux-arm-msm` + `linux-kernel`，`send-rate.py` 按收件人域计数 ⇒ **同一 UTC 日只能出一封**；负控实测「同日第二封 rc=1 / 收件面不相交 rc=0」。排期 = 12-09 A2 / 12-10 DTS delta / 12-11 P3 / 12-12 camss / 12-14 dwc3（设 14 d 静默门）。
> ③ **频率读数落盘**：近 7 天 **40 条事件 / 42 键**；四稿 `--check` 全 rc=0。**发现台账漏记 3 次真实外发**（12-03 Loic 回信 / 12-03 panel 4/4 撤回 / 12-04 M1-U6 撤回，`send-mail-ustc.py` 不写日志）⇒ 已用 `--record` 补记（37→40 条，幂等复跑不重复）。
> ④ **WCN7861 v3 仍冻结**：`--check` 已变绿（12-05 历史过 UTC 日界）**≠ 解冻**——36 h 间隔 / 实质 review 两条未满足；回 Marcel 那封 = 用户本人 12-05T14:59:39Z 已发（不代发、不催）。
> ⑤ **elden DTS v10 `2/2` delta 四门复核**：G0 rc=0（for-next 现态与 `ca0eb21c` 逐字节同）/ G1 0E1W（W 为 `--no-tree` 环境性）/ G2 GREEN / G3 SKIP / **G4 dtbs_check 未重跑（无内核树，真发轮必须补）**；发送日仍 12-10。
> ⑥ 门禁：`docs-health --brief` **0 FAIL / 0 WARN**；`check-doctor --staged-fast` **FAIL=0**（WARN=4 全部来自反作弊自检夹具）。全账 `reports/mail-round-20261206.md`。

> **★ 2026-12-06 09:2x– CST（第二十七轮：G1-39 根治面三臂实验 + delta G4 原始日志归档 + 门禁拆分）**（轮次账 = `.pi/plans/2026-12-06-第二十七轮-G139黑洞判据-台账核实-门禁拆分/`，gate `a/b/c` 全绿）：
> ① **G1-39 根治面已验**：设备上三个 netns 搭**确定性 PMTU 黑洞**（cl 1500 / rt 转发出向 1400 + 丢 ICMP frag-needed / sv 1500，1428 B DF 帧静默丢、1300 B 通）⇒ 三臂 A `probing=0`+ClientHello **1468 B** = **hang 25 s** / B `probing=0`+`-groups X25519` **234 B** = **ok 0 s（阴性对照）** / C **`tcp_mtu_probing=1`**+1468 B = **ok 3 s** ⇒ `net.ipv4.tcp_mtu_probing=1` 是**根治面**（mode 2 不行：它等 ICMP 黑洞信号，本现场那个信号被上游吞掉）。已落设备：运行时 + `/etc/sysctl.d/99-elden-mtu-probing.conf`，并给 `scripts/net-selfheal.sh` 加 `ensure_mtu_probing()`（`--check` 只报告）。**脚本/自检** = `scripts/net-mtu-blackhole-lab.sh`（`--self-test` 5/5，含「rc=0 但没有 verify 行不许判 ok」的反假绿断言），原始读数 `out/net-mtu-lab-final/`，报告 `reports/g1-39-tcp-mtu-probing-20261206.md`。**未验**：真实热点的 `git fd.o` 失败率（设备现连校园 wifi，现场不可再现）。
> ② **上一轮 ⑤ 的一处说法要更正**：那句「G4 `dtbs_check` 未重跑（无内核树）」不成立——12-06 **01:23–01:25Z** 的后台任务其实跑完了（`NEW_DIAG=0`，delta DTB md5 `50f7cede…` = v10 记录值），只是**原始日志没进系列目录**。本轮把它归档为 `patches/upstream/elden-dts-v10-delta-20261205/logs/dtbs-check-20261206.txt`，并把该轮「各 2 条既有诊断」与这次「两侧 0 条」的差别写清（差在源快照是否带 1/2 的 binding schema；两轮结论同向 = 新增诊断 0）。同轮**独立复跑**了 `gate-upstream-dtbs.sh --self-test`（正样本 = 归档里的 v10 全系列，base `fe6ff8d5d675c` 7.4-rc5）：**G1–G5 全绿、G4 0 诊断、G5 md5 `50f7cede…` 与 delta 一致** ⇒ 「delta 产出 DTB ≡ v10 2/2 DTB」这条结论现在有两条独立路径（delta 自己的 G4 + v10 全系列门）撑着。
> ③ **`scripts/gate-upstream-dtbs.sh --self-test` 从恒 rc=2 修回**：v10 系列 patch 按 12-02 仓库整理进了 `archive/topics/patches-upstream/`，自检夹具仍指 `patches/upstream/` 空壳 ⇒ 改成正样本候选列表（先现役路径、再归档路径），缺夹具时报可读 ENV-FAIL。
> ④ **门禁拆分（本仓需求「一个子代理用于拆分门禁」）**：本轮单体 `gate.sh` 由 `scripts/round-gate-split.sh --write` 拆成 `gates/_common.sh` + `gates/{a,b,c}.sh` + 薄调度器（原件留 `gate.monolith.sh` 作回归对照），`--check` rc=0、`--list` = `a b c`。
> ⑥ **lane d（idle 轮追加，T107 音频面）**：上游现成 `libopensles-standalone`（SONAME `libOpenSLES.so.1`）在**沙箱档**里也 `5-window ran_ok` + **audible RMS=5174.4**（`gl=0`，没有旧文档说的「SDL2 打 64 条 GL 行」）；shim 档同形状 audible RMS=5044.0（A/B 对照）。两处旧口径更正：**shim r24 起不是空桩**（真对象图 + `libpulse-simple` 真写宿主），**真库不必再留「桌面集成/真机」**。顺带修两个会让判据跑不起来的真缺陷：`scripts/atl-audio-probe.sh` 缺 `+x`、`-o/--out` 与 APK 给相对路径时沙箱建 appdata 必失败（两脚本参数解析后统一绝对化）。自检 `atl-sandbox --self-test` 10/10、`atl-audio-probe --self-test` 2/2。报告 `reports/atl-opensles-real-r27-20261206.md`。
> ⑦ **lane e（idle 轮追加，G1-38 取证）**：远程解锁打通（`systemctl restart greetd` + `device-ctl key space`；**`device-ctl unlock` 的 `LockedHint` 判据在真锁屏上误报 `already unlocked`**，待修）后上机做协议层取证：GTK3 客户端**确实**发 `zwp_text_input_v3.enable()+commit()`，而 compositor 发给 stevia 的**只有** `deactivate()+done()`、`activate()` 一次没发；手工 `sm.puri.OSK0.SetVisible(true)` 立刻画出完整键盘 ⇒ **自动弹出的断点在 phoc 的 input-method relay（第二段），不在客户端也不在 stevia 渲染**。G1-38 的「未验四类真人样本」由此重写成一条可判链路段。同轮更正：**`/dev/uinput` 现在存在**（`CONFIG_INPUT_UINPUT=m`），`device-ctl tap`/`type` 可用。报告 `reports/g1-38-osk-autoshow-relay-20261206.md`；设备已复原（`idle-delay 300` / `lock-enabled true` / `ignore-hw-keyboards true` / OSK unit active / `--failed`=0）。
> ⑤ **本轮约束遵守**：零外发（未碰 `SEND.sh --send` / `send-approval` / `mailctl` 实发路径）；设备只做非破坏性写入（netns 实验 + 一个 sysctl drop-in + `/usr/local/sbin/net-selfheal.sh`）；**未解锁屏幕**（`PITFALLS #784`：远程解锁唯一通道 = `systemctl restart greetd`，会连 droidloom 会话一起重置 ⇒ 本轮不做，设备现态 = phosh 锁屏、亮屏、内核 `7.3.6-debug-vk189-suspend-…`）。

> **★ 2026-12-06 12:3x–13:1x CST（第三十轮：composer ABI 差分收口 T104 / limbus bootimage 单键 NEGATIVE / 磁盘余量裁决）**（账 = `.pi/plans/2026-12-06-第三十轮-composer-ABI-limbus-bootimage-磁盘余量/`，gate `a/b/c` 全 rc=0）：
> ① **T104 的 ABI 面收口**（lane a，`reports/droidloom-composer-abi-r30-20261206.md`）：`NO-DIFF:` —— 61 composer 是 55 的**严格超集**（DT_NEEDED 3 条逐字同；导出 64→69，新增 `Composer::{configure,set_refresh_rates,choose_rate,modes,active_rate}`；UND 仅 +`memcmp@LIBC`；版本需求/段布局/strings 无语义差）⇒ **x12（55 树只叠 61 composer）的 FAIL 不在加载期符号面**；唯一硬不兼容在**反方向**（61 `composer_aidl` 导入 55 composer 缺的 `active_rate/modes` ⇒ x11 的 undefined symbol）。
> ② **limbus 单键 `ro.bootimage.build.fingerprint` = NEGATIVE，属性面结案**（lane b，`reports/limbus-singlekey-bootimage-r30-20261206.md`）：两笔 INVALID（product prop 无 `ro.build.fingerprint=` 行；`ro.product.name` 由 init 从 `ro.product.product.name` 派生）→ 第三笔改用 8 键推导，部署前后**逐字符自证 match**、键真生效，仍 `Root_Detection=1`/`20059`/`hackTime 81 ms`/kill 3/3.61 s；回滚逐字节 `0f175d5c…`（`cmp` identical）+ 阴性对照同型。`TASKS/next/T57.md` 末节已记。
> ③ **`SESSIONS/archive` 出仓被否决**（lane c）：`session-archive.py --check` 被 doctor §41 硬接、`mode_check` 用仓内相对路径解析 238 行，移出即 §41 红（第十八轮已实测回滚）⇒ 127 MiB 保留，决策件 `out/repo-slim3-r30/archive-decision.txt`；`reports/artifacts` 第三刀 `candidates=0`（160 候选最小压缩比 0.9961）、回收 0 B；`.pi/sessions` 1.2G 仍待用户裁决。
> ④ 门禁：`check-doctor --fast` **FAIL=0 / WARN=3**（days 落后→已 `gen-history.sh` 重生成；t84 worktree 待重审、coresight 台账 unknown 均为存量）；`reports-index --check` 1195 篇、orphan 0、`docs-health` 0 FAIL。零外发；设备终态 `release=55` / `Android is ready` / `droidloomd` 未动。

> **★ 2026-12-04 08:5x–10:0x CST（第七轮：进度核实 + 8 条 lane + panel core v2 实发 + droidloom 58 首上机）**（账 = `.pi/plans/2026-12-04-第七轮-派发/`，gate `--lane a..h` 全绿 rc=0）：
> ① **panel core v2 已实发**（用户当日批准）：MID `<20261204011210.2494057-1-xiaqinghuan@mail.ustc.edu.cn>`、`Result: 250`×1、9 个 RCPT 无 REJECTED；两道硬门 = preflight `VERDICT: OK`（G1 apply@`drm-misc-next a5646fb8` / G2 / G3 strict 0E / G4 / G5 / G6）+ `send-approval --status` approved 指纹 `957a2ef6…`；报备 `out/mail-20261204/SENT.md`、系列 README 已记新 MID。**归档尚未进索引**（patchwork 仍只回 v1 `15051099`、lore 404），待重查补 id。
> ② **DRM 系「结构性假红」已解**（lane F）：`send-preflight.sh` 的 `BASE_TAGS` 恒 mainline，而 DRM 系列基线是 `drm-misc-next` ⇒ 恒 G1 FAIL。新 `scripts/fetch-drm-misc-next.sh`（filtered+sparse，710 M，冷取 24 s）取树后 `--tree` 重跑 = `PREFLIGHT_OK`；blob 与 `BASELINE.tsv` 逐字一致。待立项：G1 基线应自 `BASELINE.tsv.tree_ref` 推导。
> ③ **`send-approval.sh` 两处会让批准不可读的缺陷已修**（lane G，`--self-test` 11 断言、指纹不变）：receipt 选择改为「优先最新 `PREFLIGHT_OK` + 并存较新 FAIL 时显式警告 + 24 h 过期」；`SEND.sh` 自动探测 + 空收件人时用 `get_maintainer.pl` 出「拟收件人」。
> ④ **D10 h 轮 + IMAP 全对账补齐**（lane A，图形会话已解锁）：三箱窗内新信 **0/0/0**，INBOX 10 802（UID 起止 `1723412689→1723412762`）、Junk 227、Sent 500；patchwork 13 在飞系列、17 个 GitLab 对象**零增量**；更正 a 轮「唯一真增量 1 封」⇒ 实为 **4 封我方发信**。`reports/d10-monitor-20261204-b.md`。
> ⑤ **机器人评审 f 轮**（lane B）：全扫 **rc 2→3**，唯一成因 = 新系列 `15051099` 的 3 条 sashiko 未进台账（0H/2M/1L 全判真，判据打到 `drm-misc-next` 读现态行号）；L0 已 `--record` 三条 ⇒ 重扫回到 `59 目标 / 未核 34 / 未处理 0 / rc=2`。另 lane D 给工具加了 `--patchwork-backfill` 反查（默认关闭、默认输出逐行不变、`--self-test` 24→34 条、真反例：抹 MID 后旧路径 rc=2/0 条，开开关 rc=3 点名）。
> ⑥ **§7 漂移件 rebase 备料**（lane C）：4 件 7 枚在 `torvalds@master 007722b8` 重放，6/7 原样 rc=0、M11 `0001` 1 处真冲突（上游新增 `initrd_mem_end`）机械解；四件裁决全 `keep`，12-09/12-10 触发未到期 ⇒ 只备料（`patches/upstream/rebase-20261204/`）。
> ⑦ **T100 结项取证**（lane E）：stevia 0.59 从不 opt-in `zphoc_layer_shell_effects_v1`（grep rc=1）、phoc `layer-shell-effects.c` 里 `namespace` 出现 **0** 次 ⇒ **注册缺失在 stevia 侧，非 phoc 缺陷**，T92 P8 判据不受影响。`reports/t100-osk-draggable-20261204.md`。
> ⑧ **droidloom 已 rebase 到上游 58**（lane H）：上游 `origin/main` = `250fe9d`「Package release 58」（比作者说的 57 还新）；`~/src/droidloom` 新分支 **`elden-rebase-58`**（`250fe9d` + 3 个 `local:` 提交，零冲突），本地改动 **保住 3 / 退役 5**（`63d0443` #79 旋转、`e22c6ff` #58 runuser、`55ceff2`、`d6a695d` 上游已含 ⇒ 退役）；出件 `out/droidloom-58/runtime-bins/`（3 件 aarch64 / max GLIBC 2.39，`sha256sum -c` 3/3 OK）。**作者在问的**：`#79` 已采纳我们 `63d0443`（credited）、`#74` 要求 release 57 复测 + 退格仍不通就给 tap+key 的 `WAYLAND_DISPLAY`/`WAYLAND_DEBUG=1` 抓包、`#58` 已收 `e22c6ff` ⇒ 回帖**未发**，等 58 设备读数 → **2026-12-04 17:3x 已回帖**（`#79` `issuecomment-7407615450`、`#74` `issuecomment-7407618505`；读数取 55，57 复测受阻于 base-49，见 `reports/droidloom-7479-device-20261204.md`）。
> ⑨ **droidloom 58 上机首轮 = cell 未起来（已回滚 55 健康）**：58 官方 runtime+image+我方 3 件，两次 `--apply` 都在「Android 未 ready」处失败并自动回滚；`droidloomd` 日志显示 supervisor 起、`ADB connected`，但框架不到 ready，**无 ABI 撞车**。判据工具两处缺陷：`grim` 本机报 `no supported format found`（判据 7 恒红）、`droidloomctl status` 未 ready 时单次阻塞 250 s（轮询被吃掉）。官方-only 58 对照因 ssh 超时未完成 ⇒ 下一轮五步计划（含 `base` 仍只有 49 的代次疑点）见 `reports/droidloom-58-device-20261204.md`。
> ⑪ **本轮报告指针（一行一份）**：`reports/d10-monitor-20261204-b.md`（D10 h 轮 + IMAP 全对账）· `reports/bot-review-sweep-20261204-b.md`（f 轮全扫 rc 2→3 定因）· `reports/bot-review-series-backfill-20261204.md`（`--patchwork-backfill` 反查模式）· `reports/send-approval-fixes-20261204.md`（receipt 选择 + 拟收件人）· `reports/upstream-rebase-prep-20261204.md`（§7 四件 rebase 备料）· `reports/drm-misc-next-tree-20261204.md`（DRM 基线树）· `reports/t100-osk-draggable-20261204.md`（T100 归属）· `reports/droidloom-rebase-58-20261204.md`（rebase 到 58）· `reports/droidloom-58-device-20261204.md`（58 上机失败与回滚）。
> ⑩ **门/工作区**：`check-doctor --fast` FAIL=0（WARN 存量）；本轮 gate `--lane a..h` rc=0；设备现态 = Linux 55、`Android is ready`、`adb 10.177.0.2:5555 device`、`systemctl --failed` 空。

> **★ 2026-12-04 06:3x–06:5x CST（同轮续：三波 lane 追加）**：
> ⑥ **`0002` 裁决 = 不做**（`reports/t82-0002-smmu-smr-20261204.md`）：`SMR mask 0x80 out of range for SMMU (0x2)` 的真因是 fork 的
> `qcom,preserve-boot-mappings` 跳过 `arm_smmu_test_smr_masks()`（`arm-smmu.c:2294-2297`）⇒ `smr_mask_mask` 只剩固件 OR 的 `0x2` ⇒ **基线就**有 11 个 fastrpc cb + q6apm-dai 整台丢 IOMMU 附件（22 行）。
> ⑦ **该债治本并上机 PASS**（`reports/t82-preserve-mask-device-20261204.md`）：fork-local `arm-smmu-preserve-mask` 补丁（只在空 SMR 槽上测带宽）⇒ **SMR 越界 22→0**、`Adding to iommu group` 26→34、fastrpc cb 附件 11→15、context fault 0、回归 **7P0F3S**；trial `20261203T224851Z-…`（PASS）。
> ⑧ **panel core v1（patchwork `15051099`）sashiko 3 条全判真并修好**：v2 备件 `patches/upstream/drm-panel-failed-state-v5-20261204/` 四道门全绿（**未发，待你批准**，见 `reports/pending-approvals-20261203.md` §G1）；20261203 README 由「未投递」改为实发事实 + `BASELINE.tsv`；顺手修 `scripts/upstream-blob-drift.sh` 的 drm-misc raw URL（缺 `kernel` 段 ⇒ 该树恒 rc=2）。
> ⑨ **§7 当期刷新**（`reports/upstream-status-refresh-20261204.md`）：13 系列 patchwork 零新增人类回帖、12-09/12-10 触发均未到期、内容级「是否合入」全为否。

> **★ 2026-12-04 06:0x–06:3x CST（无人值守第六轮：4 主机 lane + 2 次设备窗，允许上机）**：
> ① **T102 二次独立复现收口**：新 boot 上 `droidloom-cell-net` boot 时 apply 即「check 三连绿」、`NRestarts=0`、落位件与仓内 sha 三方一致；
> `device-regression` **7P/0F/3S**；APK 全链一条命令 `--go apk-roundtrip --make-apk` PASS（149→150→149、残留 0）⇒ `reports/t102-cellnet-persistence-20261204.md`（含无 RTC 的时钟口径：boot 前 journal 时间戳是 fake-hwclock 假时）。
> ② **T82 `0003` 复测 = PASS**：根因 = 本机 fork 的 `arm_smmu_map_boot_framebuffer()` 只认 DPU master、`memory-region` 只从父节点取
> ⇒ 0003 把 master 换成 mdss 后 splash 恒等映射被早退（`fsr=0x402` TF、`cbfrsynra` SID=`0x800`）。修正件 `0004`（fork-local）
> + 0003 成对零写盘 `fastboot boot`：**context fault 0**（改前 10 条）、`boot framebuffer mapped …` 出现在 mdss、`card0-DSI-1 connected`、`msm_dpu` 绑定、`phoc`=1、`--failed`=0、回归 **7P0F3S**；trial `20261203T222346Z-…`（PASS）⇒ `reports/t82-0003-0004-device-20261204.md`。**顺序硬约束：内核先、DT 后**；0002 仍不得落地。
> ③ **T80 两条工具缺口落地**：`device-ctl kill-by-name`（85/85 selftest，设备侧 rc 语义实测：no-match=1、无 `--yes`=3）+ `a11y-click.py`（extents→tap，14/14；无 extents 如实 SKIP/rc=6）⇒ `reports/t80-tool-gaps-20261204.md`。
> ④ **常设两 lane**：D10 g 轮人类零增量、USTC IMAP keyring 锁死（无图形会话）如实标盲区（`reports/d10-monitor-20261204-a.md`）；机器人评审 e 轮 self-test 24/24、全扫 rc=2 未处理 0、补扫 6 条历史 High 定性后 0 条需现在动代码（`reports/bot-review-sweep-20261204.md`）。
> ⑤ 提交 `18593deabf`/`9975948a85` 已推；门 `check-doctor --fast` **FAIL=0 WARN=3**（存量）；`reports-orphan-check --check` 18→**0**；设备收尾 = 生产 boot_b（`bc8d9dc8…`、DT 复核 mdss 无 iommus/DPU 有）、`--failed`=0、`phoc`=1。

> **📚 2026-12-05 全天轮次的逐轮叙事已逐字下沉**（原 `INDEX.md` 77–145 行）→ `archive/topics/INDEX-§0-20261205-轮次下沉.md`
> （本仓内简称 **`INK-§0-20261205-轮次下沉`**＝第二十六轮 lane b 门 B4 的 grep 串，改名请同步 `gates/_common.sh`）；零删改，抽段区间 / sha 对 / 回滚见 `reports/doc-trim4-20261205.md`。当日读数查那里，**不要据此判现状**。

> **★ 2026-12-07 06:0x– CST（第三十九轮：T111 收口 / 上机回归 / 门禁拆分；需求 = 可上机、不发邮件、一个子代理拆门禁）**（账 = `TASKS/sessions/2026-12-07-第三十九轮.md`，gate `a/b/c` 全绿色）：
> ① **T111 结项**：全树 `bot-review-check` 从 **rc=2（未核 1）→ rc=0（未核 0）**，唯一成因 = `v4l2-compliance-iris-20261127/V3-SEND.md` 里一句人话占位串被正则当真 MID（真发记录其实齐全）——修文档不改工具，`reports/t111-close-r39-20261207.md`。
> ② **上机回归**：`device-regression.sh` **9 PASS / 0 FAIL / 1 SKIP**（首跑 2 FAIL 定因 = 屏 DPMS Off，唤醒后转绿）+ G1-39 两条持久化面 boot 后仍生效（`tcp_mtu_probing=1` / `mtu 1400` / `problems=0`）+ droidloom `Android is ready`，`reports/device-regression-r39-20261207.md`。
> ③ **门禁拆分**：唯一子代理把单体门拆成 `gates/{a,b,c}.sh` + `_common.sh` + 薄调度器，`round-gate-split --check` rc=0、`--all` rc=0、删入口阴性对照 rc=1。
> ④ 零外发（无邮件/MR/issue 评论）；设备动作仅只读 + 一次唤醒屏。

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-12-08 18:0x CST（仓库重整批次 3 收口，doctor 全量 FAIL=0））
> **仓库重整（2026-12-08，派单 = `.pi/plans/2026-12-08-仓库重整/PLAN.md`）**：三 lane 只读盘点（管理面去重 11 行 / 门禁缺口 125 行 / 废弃隔离 66 行）→ 批次 2 执行：
> ① **不造轮子**：`.pi/agents/` 9 张零命中卡搬 `_parked/`（`subagents.agentExcludeDirs` 排除）、`.pi/missions/` 整目录退役、`CONCURRENCY.md` 收窄为项目增量、`maxSubagentDepth` 定 3。
> ② **机械化**：doctor 新增 **§50–54**（pending / close-txn / host-queue / device-job / build-slot，全带阴性控制、进 fast）；退役脚本台账 `versions/retired-scripts.tsv` 接 §4+§24；`check-doc-assets` 扩扫描面并纳入 `.pi/plans`（修掉 53 处死指针）。
> ③ **隔离**：tablet 夜间 runner 6 件 + 13 个零引用历史轮次目录进 `archive/`（带 MANIFEST/恢复方式）。
> 盘点在 `reports/reorg-{mgmt,gates,obsolete}-20261208.md`；本轮记录 `TASKS/sessions/2026-12-08-仓库重整批次2.md`。
> **批次 3（同日收口）**：① dedup 真值件 4 件落地 —— `scripts/lib-gate-report.sh`（5 种 `a_check_report` 口径）、`scripts/doc-sink-verify.py`（多重集回找，4 份薄壳+2 份退役）、`versions/mail-ledger-thresholds.tsv`+`scripts/mail-ledger-check.py`（三处轮次阈值）、`scripts/no-send-claim-check.py`（零外发事后判据），doctor **§58–60** 接线；② 40 件已封账 T##/D## 正文逐字下沉（现查 31+9，原位留指针）；③ 记录 `TASKS/sessions/2026-12-08-仓库重整批次3.md`；`gate-b3.sh` 与 `check-doctor`（全量）FAIL=0。
> **只有人能做/能放行的事 → `TASKS/HUMAN.md`**（放行 / 真手指验收 / 等外部回复三类；agent 可自推的不进该文件）。
> **第二十六轮（3 lane，父代理独立复跑 + 造坏对照）**：
> ① limbus：非属性通道收窄成 **14 行判决矩阵**（6 in-window / 7 out / 1 undecided），`reports/limbus-channels-r26-20261205.md`、`TASKS/next/T57.md`。
> ② 文档：12-05 轮次叙事逐字下沉 ⇒ INDEX 112131→79671 B、NEXT 98682→54957 B（零丢失复核），`reports/doc-trim4-20261205.md`。
> ③ ATL：音频判据常态化为矩阵列（tunnel audible RMS=4632.3）、MediaCodec 判「整块未构造」，`reports/atl-audio-matrix-r26-20261205.md`。
> ④ 发信：**频率硬门**（PITFALLS #847）三处接线；WCN7861 v3 **冻结不发**，`reports/send-rate-limit-20261205.md`。


> **最近一轮摘要（第二十五轮 2026-12-05 22:5x；更早各轮的逐字叙事在上面那行指针里）**
> ① **T108 前提被推翻并收口**：ATL 输入**没有** ABI 缺陷 —— App 只用 `AMotionEvent_*`/`AInputEvent_*` 访问器、不读结构体；「跳表只认 6..13」是索引=`type` 读错（1/2/3 = Down/Up/Move）⇒ `reports/atl-input-r25-20261205.md`、PITFALLS #844/#845/#846。
> ② **ATL 音频机判 audible**：`atl-audio-probe.sh --run tunnel --tap` = audible（RMS=4632.4，rc=0）、无 `--tap` = silent（RMS=0.0，rc=1）；sandbox 默认前缀探测 wrap + `--tap`(xdotool/XTEST) + parec 优先 + shim Enqueue 计数（self-test 14/0）。
> ③ **WCN7861 v3 备料未发**：只改 1/2 subject 加 `Bluetooth:`、cover 说明 MAINTAINERS，两枚正文与 v2 逐字节同 ⇒ `msg-style GREEN`、`SEND.sh --dry-run` 3 封；实发等 12-06 早上解禁轮（本轮零外发）。
> ④ 开放项与状态数字只在 `TASKS/NEXT.md` §4.0/§4.0a 与 `TASKS/README.md` §0，本文件不复述。

> **★ 2026-12-04 20:0x–20:5x CST（第十三轮：6 条 lane，Mobian CI 修好 + T82 余项细化 + arm-smmu 窄改备件 + 常设两面）**（账 = `.pi/plans/2026-12-04-第十三轮-CI定因与上游备料/`，`gate.sh` 无参 rc=0 / 53 ok / 0 FAIL）
> ① **Mobian CI 定因并修好（T106 / 台账 D8）**：`reports/t106-mobian-ci-20261204.md` + `reports/mobian-ci-fix-d8-20261204.md`。首错 `dpkg-genbuildinfo: error: binary build with no binary artifacts found`（job `10766710`），真相 = 交叉 job 只导出 `ARCH/CROSS_COMPILE`、没给 `dpkg-buildpackage` 传 `-a arm64` ⇒ `host architecture amd64` ⇒ `dh_listpackages` 空。用户批准 salsa 外部写后：fork `xuqianhui/packaging-tools` 提交 `4f42885`（`ci/simple-ci.yml` 加 `-a arm64` + `mobian-ci.yml` 模板可覆盖），本仓 `ci_config_path` 指 fork ⇒ 新 job `10771730` 里 **`host architecture arm64`**、内核已进编译（pipeline **1229766**）。
> ② **arm-smmu 上游化被复核改写（台账 D9）**：lane c/e 原判「上游无 preserve 路径 / Robin 否决 vendor preserve」被父代理推翻——pristine `41f5cbb1b` 的 `arm-smmu-qcom.c:450-529` **已有**读回固件 SMR 的循环（`arm-smmu.c:2113` 有 `preserved %d boot mapping`），且 patchwork `11931437` 原话是 "the Qualcomm special case got a bit of a free pass"。由此出**不依赖 fork ABI 的窄改**：`arm_smmu_test_smr_masks()` 只用一个空闲 SMR 测宽、不并入活 SMR 的 mask（attach 校验 `mask & ~smr_mask_mask` 会拒，`arm-smmu.c:1463`）⇒ 备件 = 18 行 OR 进 `smr_mask_mask`（`checkpatch` 0E/0W/0C、`apply --check` rc=0、`msg-style` GREEN，**未发**）。
> ③ **T82 余项细化**：`reports/t82-remaining-ledger-20261204.md` —— 13 条缺 schema = **等上游 12** + **可自造 1**（D07 `wcn7861-bt`，须 §7 立项）；5 条 wontfix-binding 逐条给联合件与风险。
> ④ **常设两面（lane b，零外发）**：`reports/d10-monitor-20261204-h.md`（窗 12:03–12:07Z；四面人类增量 0；droidloom `#74`/`#79`/`#67` 上游仍未回）+ `reports/bot-review-sweep-20261204-h.md`（self-test 39/39、全扫 rc=2 仅覆盖债、未处理 0）。
> ⑤ **本轮纪律事故**：lane f 子代理 `format-patch --root` 把整树当 diff 出了 **1.7 GB** patch，`checkpatch` 吃 4.5 GB 内存挂死 30 min ⇒ 父代理 kill 后重做；纪律 = `format-patch -1` + `checkpatch` 必套 `ulimit -v`/`timeout`、不接 `head` 管道。台账现读 `due=0 scheduled=4 conditions=5 open=11 closed=13`。

> **★ 2026-12-04 19:2x–19:5x CST（第十二轮：3 条主机 lane + 父代理设备窗；用户「可以继续派发待办」）**（账 = `.pi/plans/2026-12-04-第十二轮-台账去腐与通信巡检/`，`gate.sh --lane a|b|c` rc=0）
> ① **待批台账去腐（lane a）**：`reports/pending-ledger-decay-20261204.md`。`D1`（05-vk 20 条 FAIL）**已修待结项** → 独立复跑 `check-doctor.sh --only 05` = `FAIL=0 WARN=5`（墙钟 7.1 s）⇒ `done`；`D2`（05 是否拆快扫/全扫）**裁决 = 维持现口径**（单门 7.1 s 已超 FAST 总预算 6 s，只在 ALL 档跑）；`D6` **本轮真修** —— 第十轮 gate 里 `git diff --quiet -- TASKS/`（工作区 vs index）会因后续轮次合法改 TASKS/ 恒红（实测 lane b 落盘 `TASKS/next/T82.md` 即红），改为按该轮提交 `1a6f0a8f1d` 判 SSOT 数字文件（`TASKS/README|G1|G2`），工作区不判；阴性对照 `c45c848047` 判红。台账现读 `due=0 scheduled=4 conditions=4 open=8 closed=16`。
> ② **T82 台账收口（lane b，C4 结项）**：`TASKS/next/T82.md` 新增「★2026-12-04 收口结论」节 + `reports/t82-ledger-close-20261204.md`（6171 B，12 条断言→证据指针）：0001 **可落地**（冷起 12 样本 GOOD）/ 0002 **不做**（内核侧 vk200 已把 `SMR mask … out of range` 22→0，DT 不再放宽）/ 0003 **必须与 0004 成对**（内核先、DT 后）/ 0004 **fork-local** 不作上游件。
> ③ **在机 = vk200**（`boot_b` sha `7bb214c4…`、`boot_id` `78f20fa7…`、`--failed`=0、`card0-DSI-1 connected`、`phoc`=1、`--quick` 8P/0F/2S）；**D5 收尾（父代理设备窗，只读）**：红 = 设备空闲态 `dpms=Off`（同刻 `wlr-randr Enabled: no`），不是门故障；唤醒后 `device-regression --quick` **8P/0F/2S**（`out/device-regression/20261204-193238/`）。真因（唤醒助手）= `RUN_DIR` 继承 root 的 `/run/user/0` ⇒ 恒 rc=3 假阴性 + `grim` 在 Off 态**挂住**（无 timeout，实测两个僵尸进程 4 min/2 min、ssh rc=124）；已修 `scripts/wake-screen.sh`（RUN_DIR 钉目标 uid / 抓帧 `timeout -k 2 8` / socket 缺失明说 / Off 态先注入），设备件 `/usr/local/bin/elden-wake` sha `0fb5012b…` 同步，Off→唤醒 **0.67 s** ⇒ `reports/device-frame-20261204.md`、**PITFALLS #835**（#827 补记）。
> ④ **常设两面（lane c，零外发）**：`reports/d10-monitor-20261204-g.md`（窗 `11:45Z→11:47Z`，短于常设 30 min，如实标注）：人类对我附名增量 **0**；邮件 +1（npm 机器人，无关）/ Mobian 0 / phosh-phoc 0 / **droidloom +3**（`#83` 由 `synthia-si[bot]` **closed**：确认我方 resize 诊断正确、`122d4e7` 修入 release 58；`#74`/`#79` 我方出站 2 条）；需动作 = 2（真机复测，已登记台账 **D7**）。`reports/bot-review-sweep-20261204-g.md`：self-test **39/39**、全扫 **rc=2**（仅覆盖债：62 目标 / 未核 35）、**未处理 0**（H0/M0/L0）。
> ⑤ **门与工作区**：本轮 gate 全跑 **rc=0**；过程中修掉两处自造断言（lane a 原要求 C4/D5 保持 open、lane b 原把父代理改 `TASKS/NEXT.md` 判越界）；`check-doctor --fast` **FAIL=0 WARN=2**（t84 worktree 待重审 / coresight 订阅 unknown，均存量）；台账现读 `due=0 scheduled=4 conditions=5 open=9 closed=16`。

> **★ 2026-12-04 17:2x–17:4x CST（父代理设备窗串行：droidloom `#74`/`#79` 复测并回帖，全账 `reports/droidloom-7479-device-20261204.md`）**
> ① **`#79`（旋转）**：读数 = 旋转换前后截图（`3040x1902` → `1904x3042`）+ presenter `WAYLAND_DEBUG=1`（74 行）+ `droidloomctl logs -n 300`；**`grep -c xdg_toplevel` = 0 ⇒ phoc 旋转后不给 maximized toplevel 重发 configure**，客户端继续 `3039x1902` buffer + `wp_viewport.set_destination(1013,634)` ⇒ 竖屏里右裁 1/3、底部露桌面（即作者要的「拉伸/错位」证据；与 Plasma 行为相反，作者假设成立）。
> ② **`#74`（宿主 OSK 键被丢）**：本机**复现不出**——触摸走 direct input 直投 InputFlinger（无 `wl_touch`、无 `wl_keyboard.enter`），宿主键以原始 evdev 码到达（`key(…,16,1)` = `KEY_Q`）且字符落进 Android 框（`abcqqqq`）；Android 文本框在本机用自带 LatinIME 而非宿主 OSK。同时**直接复现 `#75`**（`wtype -k BackSpace` 仍到 keycode 1）。作者判断「大头是 #75」被本机读数支持。
> ③ **57 复测受阻**：本机 57/58/59 在 base `0.1.0-49` 上卡 `Android boot phase`（`#67` 已报），复测基线只能取 **55**；两份回帖均写明此限并指向 `#67`。
> ④ 外发 = **2 条 issue 评论**（`issuecomment-7407615450` / `-7407618505`，AI 披露首行在位）+ fork 分支 `xiaquwan1001/droidloom@evidence/55-phoc-rotation`（`49203ac3`，4 件，raw 200 image/png）；账 = `out/gh-20261204-dl7479/SENT.md`。
> ⑤ **设备改动**：`window-policy` 改 **`fit_output`**（横屏下窗口铺满输出；备份 `/root/window-policy-v1.json.bak-dl7479`）；收尾 = `WAYLAND_DEBUG` unset、cell ready、`--failed` 空、transform 90、`/tmp` 物料清零。

> **★ 2026-12-04 15:5x–19:0x CST（第十一轮：音频自愈验收 + vk200 进 boot_b + 设备部署门 §46）**（账 = `.pi/plans/2026-12-04-第十一轮-派发/`，`gate.sh --lane k|g` rc=0）
> ① **音频自愈真修好并验收**（`reports/audio-selfheal-acceptance-20261204.md`）：交接时它**一次也没生效过**，三处实测缺陷 = ①unit `After=wireplumber.service` ⇒ `restart wireplumber` 的停序先停自己（journal 里 TERM 早 1.5 ms）②`restart` 不带 `--no-block` 客户机 >40 s 不返回 ⇒ `TimeoutStartSec` 杀 ③坏态 `wpctl status` 单次 **14 906 ms**。修完 `sysrq` 重启一次即达标：`Speaker playback` + `Internal analog microphone (WCD939x AMIC1)` 同时在、unit 第 1 次检查即「无需动作」。
> ② **vk200（preserve-mask）持久化进 boot_b**（`reports/vk200-preserve-mask-20261204.md`）：`SMR mask … out of range` **22→0**、`Adding to iommu group` 26→**35**、fastrpc cb 0→**15**、`Unhandled context fault` 0、`card0-DSI-1 connected`、`phoc`=1、`--failed`=0、`--quick` **8P/0F/2S**；件 `out/boot-elden-vk200.img` sha `4947b447…`（= lane I 试机件逐字节同件，未重编，UTS 与在机 `/lib/modules` 同名 ⇒ 零模块部署）。
> ③ **新门 §46「设备部署最新最全」**（`reports/device-deployed-gate-20261204.md`）：`scripts/check-device-deployed.py` + `scripts/doctor/46-device-deployed.py`，`--selftest` 9/9、离线诚实 SKIP；判据 = 在机 vk 是否账本最新 + 功能矩阵有节点（非「出声/出图」级）。

> **★ 2026-12-04 14:4x–15:0x CST（第十轮：4 条主机 lane，父代理独立复跑 gate a/b/c/d）**（账 = `.pi/plans/2026-12-04-第十轮-派发/`）
> ① **T101 假前提被否证**（`reports/t101-lts72-qmpphy-gap-20261204.md`）：11-03 起沿用的「`phy@88e8000`（QMP USB3/DP combo）未 match ⇒ DP 永久 defer ⇒ 无 card0」**两条前提同日志全推翻**（`88e8000.phy` `-517`×2 → **`returned 0`**；`af54000` probe 47 次、末次 **`returned 0`**）；两树逐文件/逐函数（Kconfig/Makefile/`.config`/`built-in.a`/`of_device_id`/`sm8750_usb3dpphy_cfg` 44 行逐行/dt-bindings/DTS 节点）**全等价**，`make drivers/phy/qualcomm/` rc=0 0 warning ⇒ **无缺件无补丁**（`patches/replay-20261204-lts/` 只有否证 README）；真因仍是面板驱动未登记 + DSC `slice_per_pkt`，`TASKS/next/T101.md` 已加「前提纠正」节。
> ② **vk 门债清零**（`reports/vk-ledger-debt-20261204.md`）：`bash scripts/check-doctor.sh --only 05` **FAIL=20 → 0**（18 `uts_dup*` 逐件裁定为「刻意复用 UTS 以与一套在机 `/lib/modules`/deb 模块包配对」并逐条写理由进 `versions/vk-ledger-known-issues.tsv`；7 件 t82-* 按三列定义补登 `kernel-src-archive.tsv`；身份表**最小补 15 行 + 删 1 行重复**（`dtbo-dummy` 原两行），144→158 行，**未跑无参 `vk-identity.py`**）；五条 WARN 全是诚实降级（源树残缺 C=2 / 已登记例外 / offsite / 无版本号拷贝）。
> ③ **D10 e 轮**（`reports/d10-monitor-20261204-e.md`，窗 1 h 14 min）：**人类 0 / 机器人 0**，九项全静默；唯一变化 = 我方窗内 2 个外发动作的 3 个观测面；零外发零设备。
> ④ **bot 全扫 e 轮**（`reports/bot-review-sweep-20261204-e.md`）：self-test 39/39、61 目标 / 未核 35 / **未处理 0**；43 条 High·Medium 逐条取证 = 41 真（37 已修）/ 2 误报 / 0 未裁；**key 迁移债归零**（新口径 61/61 兑住，旧口径 0，无法映射 0）。
> ⑤ 同轮父代理修 4 条门红：`scripts/README.md` 过期（重生成 463 入口）、`updates/novatek_ts_csot_3k_fw.bin` 未记账（= droid-juicer 12-03 试跑副产物，同 sha，已记账）、`HISTORY/days` 落后（重生成）、`§42` 单次假红（现 6/6 绿不可复现）；`reports/pending-approvals-20261204.md` 的 C2 核销（T101 12-03 已结项）/ D3 裁定保留 / D4 复探仍 unknown。

> **★ 2026-12-04 13:1x–14:1x CST（第九轮：3 条主题 lane + 3 条杂活/门 lane，批次间另派 1 条 reviewer 复核）**（账 = `.pi/plans/2026-12-04-第九轮-派发/`）
> ① **T103 结项**（`reports/preflight-tree-ref-accept-20261204.md`）：`send-preflight.sh` 的 G1 基线改由系列 `BASELINE.tsv` 的 `tree_ref` 推导（优先级 显式 `--tree` > `tree_ref` > mainline），**不可判即 rc=2 不静默回落**；`--self-test` 5/5 + 正例 1 反例 3 实测（无 BASELINE / `tree_ref` 冲突 / 别名无本地树 ⇒ 全 rc=2 且含 `undeterminable`）⇒ `TASKS/NEXT.md` T103 标 ✅。
> ② **panel core v3 已实发并已核归档**（`out/mail-20261204/SENT.md` §3）：`[PATCH v3]` 04:03:32Z，patchwork **`15052888`**（msgid/date/series `1231423` 三字段现查一致）、lore 线程 200；sashiko 04:19Z 回 1 条 `[Low]`（follower_lock kernel-doc 未同步 + commit 持锁 claim 过宽，两条判真但纯措辞）⇒ **裁决不 respin**（Krzysztof 12-02 已因一天五版摘件），折叠进下一次由人类评审触发的 v4；台账 `b139208a0a19cd02`。
> ③ **「已删的备份其实在科大云盘」入账**（`reports/offsite-ledger-20261204.md` + `reports/cloud-archive-20261203.md`）：`backup/out-history-20261105`（8.13 GB，台账原写 KEEP-CRITICAL「本地在盘」）实际已于 2026-12-03 归档到 `pan:backup/archive-20261203/y700-out-history-20261105.tar.zst`（7 978 960 432 B，sha256 `52b54974…`）并删本地；新增 `versions/offsite-archives.tsv` + 109 行 `offsite:` 退役行 ⇒ `05-vk.sh` **FAIL 21→20**（新增「云盘归档 109 件」WARN）；`vk-identity.py` 三态改造 + self-test 6→12；四处文档改对（原全写「本地在盘」）。
> ④ **`:0` 泄漏机检门**（`reports/gate-user-display-leak-20261204.md` + `PITFALLS #833`）：本轮 lane C 侦察探针裸跑 ATL，继承 `WAYLAND_DISPLAY=wayland-0`/`DISPLAY=:0` ⇒ 测试窗口弹到用户桌面并抢焦点（用户先发现）。已 kill + 二进制改名中断、夹具 `scripts/atl-run.sh` 内置 `env -u`×2 + `REFUSE` 断言；新门 `scripts/doctor/45-user-display-leak.py`（A `/proc` 运行时 provenance + B 静态扫描，`--self-test` 17/17，阴性控制实测会红），接 `check-doctor` ALL 44→**45** / FAST 23→**24**。
> ⑤ **T105 P1**（`reports/t105-atl-p1-20261204.md`）：夹具 `scripts/atl-run.sh`（六类归因 + 三态退出码）+ 6 枚真实 APK headless 读数（`demo_app`/`gd_29` = 5-window ran_ok、`gles3jni`/`sdl2` = GL 无 EGL surface、`ndk_tunnel` = `libgame.so` 链接失败 SIGABRT、`sample_unity` = ATL Vulkan WSI 崩）⇒ 真墙三处 = 原生库 wrap 表 / GLES-SurfaceView 呈现 / Vulkan WSI；6 条决策草案待用户落字。
> ⑥ **仓库精简（按第九轮 lane E 清单裁决后执行）**：删 `out/sysroot-trixie-arm64.dirty-20261129`（1.2 G，台账 superseded）+ 归档后删 3 个取证日志目录（404 M → `logs/archived-20261204/forensics-20261120-21.tar.zst` 117 MB）；`out-status --check` rc=0；`/` 658 G→656 G 已用。
> ⑦ **待人工/待外发总清单 = `reports/pending-approvals-20261204.md`**（A 裁决 3 / B 外发 7 / C 设备与凭据 4 / D 门债 4）；**门债现查**：`check-doctor --fast` FAIL=0 WARN=2，全量 `05-vk.sh` 红 **20**（18 `uts_dup*` 命名硬错 / 1 源树未登记 / 1 身份表 `C=1`，**禁用无参重生成**）。
> ⑧ **外发三件（用户「全部按推荐做，允许外发」后当轮执行）**：M1-U6 `q6v5_pas` **我方 v1 撤回**（MID `<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`，6 RCPT 无被拒；对方 Gopikrishna 11-27 同 hunk 件保留）· fd.o `wayland-protocols#343` **描述改 178 词 + 回帖 note `3830979`**（200/201 实测）· T105 **8 条决策逐条落字**（`TASKS/next/T105.md` §2）；全账 `reports/outbound-20261204-b.md`、报备 `out/mail-20261204/SENT.md` §4/§5。


> **★ 2026-12-04 10:3x–11:3x CST（第八轮：**分层派发**——L0 只调度，4 条主题 L1 各自派 L2 worker 并自复核，L0 只核 4 个廉价锚点 + 设备面独占，批次间另派 1 条 reviewer 型验收 L1）**（账 = `.pi/plans/2026-12-04-第八轮-派发/`，`gate.sh` 全跑 rc=0）：
> ① **A 通信与上游评审**（`reports/d10-monitor-20261204-c.md`）：窗 83 min 人类 0 条；**panel core v2 已进 patchwork `15052584`**（state new），sashiko 其上 1 条 `[Medium]` race **判成立**；工具 `bot-review-check.py` self-test **34→39**、空 body 误报分离。
> ② **panel v2 `[Medium]` 修件已备**（`reports/panel-v6-sashiko-medium-race-20261204.md`）：根因 = `unprepare` 的 `prepare_failed` 早退先于 `!prepared` 检查 ⇒ 可达 `prepared ∧ prepare_failed` 而整链跳过；**修法在 core 侧**（四个 helper 状态检查全移进 `follower_lock`，panel 零改动）；`patches/upstream/drm-panel-failed-state-v6-20261204/` 1 枚 `[PATCH v3]`，三道门绿（msg-style GREEN / apply@`drm-misc-next a5646fb87` / preflight OK），**待用户批准后发**（指纹 `059fc87d…`）。
> ③ **B 上游化门与基线债**（`reports/upstream-preflight-tree-ref-20261204.md`）：preflight 的 G1 树改由 `BASELINE.tsv.tree_ref` 推导、不可判即 rc=2（不再静默回落 mainline），self-test **4→5**；blob 基线 66 系列分类 = 可钉 5 / 待 rebase 10 / 作废 33 / 无需 16 / 已有 2（**未写盘**）；T101 调试镜像出件（L0 裁定暂不上机，T101 已结项）。
> ④ **C droidloom 58 主机侧**（`reports/droidloom-58-prep-20261204.md`）：判据三处缺陷修（status 250 s 阻塞、`grim` 恒红、固定 25 s 等待）+ base 代次现查（仍只有 `0.1.0-49`）+ vendor-only 变体脚本；**L0 上机实测暴露一个真 bug**（`timeout … as_user` 把 shell 函数交给 `timeout` ⇒ 判据 1 恒红、`--apply` 会误回滚），已修 + 补会红的反例，设备复跑 `--check` = 判据 1/7 **PASS**、唯一红点 = `package.json release=55`（脚本断言 58，**正确判据**）。
> ⑤ **T105 ATL P0 四步全绿**（`reports/t105-atl-p0-20261204.md`）：wolfSSL(`--enable-jni`) → `bionic_translation` → **`art_standalone` rc=0** → **`android_translation_layer` rc=0 + demo APK 出窗 PASS**（`vscreen` headless sway `lob-remake`，2560×1440 实渲染 `hello PoC world!`，未碰 `:0`）。首挂根因 = 脚本 `cd` 前未取绝对路径 + `LIBRARY_PATH` 缺 multiarch，深层坑 = `libunwind` 只解 `-dev` 致 ld 静默改链静态库且 `libdl_bio` 带未解析 `lzma_*`（补 `libunwind8` runtime 解）；`dalvikvm` 判据必须带 art 的 `lib64`（报告 §6.1）。决策② 32 位已取证（设备 `CONFIG_COMPAT=y`）⇒ 先 arm64-only。lane D 首轮 L1 曾在**已退出**的编件上连转 30 min ⇒ L0 中断并按日志收口；解链与 step4 由两轮 L2 worker 完成。
> ⑥ **T106 Mobian CI（新立项，常设）**：现查 **1229028**（12-03T13:22Z）⇒ `build-arm64-cross`（`10766710`，5364 s）failed，**504 已不复现**，新根因 = simple-ci cross 未传 `-a arm64`；issue 草稿待批。
> ⑦ **独立验收 L1**（`.pi/plans/2026-12-04-第八轮-派发/VERIFY-A-B-C-20261204.md`）：gate 全跑、每 lane 抽样复跑、判据自证抽查、22 处抽查出 6 条偏差（P1×1 = lore 404 事实错）；**该 P1 已由 L0 复核更正**（`t.mbox.gz` 实测 200 / 6 681 B，含 sashiko 回信）并同步改 `reports/d10-monitor-20261204-c.md` 与 `TASKS/dim/D10.md`。
> ⑧ 门/卫生：`gate.sh` rc=0、`check-doctor --fast` **FAIL=0**、`reports-orphan-check --check` **0 孤儿**（1182 篇）、`gen-history.sh` 已跑（HISTORY 追到 HEAD）。
> ⑨ **门口径补一句（2026-12-04 lane G，现查）**：`check-doctor --fast` **FAIL=0 不代表 vk 门是绿的** ——
> `05-vk.sh`（§5/§5d）**只在全量档 `ALL` 里、不在 `FAST` 列表**（`scripts/check-doctor.sh:78/121`（`ALL=`/`FAST=` 行号，加 `45-user-display-leak.py` 后现查）），
> 而**全量档 vk 门现红 20 条**（18 = `uts_dup*` 命名硬错 / 1 = 源树缺失未登记 `kernel-src-archive.tsv` 的 `t82*` /
> 1 = 身份表新鲜度 `C=1`：现扫盘已不含 22 个仍在表内的名字 ⇒ 需退役登记或重出镜像，**禁用无参全量重生成**）；
> 同轮把「已删的 `backup/out-history-20261105` 其实在科大云盘」入账 ⇒ FAIL 21→**20**，新增一条
> `云盘归档 109 件（本地已删，可恢复）` 的 WARN。读数与后续债 = `reports/offsite-ledger-20261204.md`。



> **★ 2026-12-03 13:0x–13:5x CST（用户授权投递后自主循环轮，父代理 + 3 lane）：**
> ① **T82 `0001` 冷起复验 = GOOD**：`out/boot-elden-t82-fixdts-0001-rd.img`（sha `e28d0bf6…`，kernel `d3fb67f4…`/dtb `527203d4…`/64 MB 生产同代 ramdisk，段对账由父代理 `mkbootimg.read_image()`+`cmp` 复跑；DT 落地正面证据 = 设备 `/proc/device-tree/…/**power-domains` 8 B vs 生产槽 16 B）。 **12 样本×60 s**：boot_id 恒定、`Unhandled context fault`=0、`SMR mask`=22=基线、clk/ufs fail=0、`--failed`=0、回归 8P/0F/2S ⇒ 上一轮「未定因复位」**未复现**。音频半边 **SKIP 且定因** = droidloom 音频桥常驻（每 ~10 s 拉起 `pw-cat --playback … -`）⇒ sink monitor 地板 −37.4 dBFS、`audio-path-verdict` 安全门恒拒跑。trial record `20261203T045821Z-t82-0001-coldboot-20261203.json`；全账 `reports/t82-0001-coldboot-device-20261203.md`。
> ② **A/B 槽健康门修好（新 PITFALLS #828）**：`/usr/local/sbin/partlun.py` **从未部署** ⇒ `slot-attr.py` 直接崩；部署后又发现 `lun_from_sysfs()` 只认旧布局（现役内核 LUN 在 `0:0:0:4` 段）⇒ `trial.sh gate` 恒 WARN，#152 的倒计时保护长期空转。修后 gate **OK**、`partlun.py --selftest PASS`（含新旧布局两例）。
> ③ **投递两件已落地**（用户本轮授权）：stevia cleanup **MR !348**（`input-surface: Drop dead on_keypad_symbol_pressed()`，分支 `86aac6e`，描述已写；`Closes:` 改 `See:`）；phosh **#1329 实质结论 note `2955276`**（发前现跑 §43 桌面基线门 rc=0 取证）。
> ④ **T80 AT-SPI 语义点选试点完成**（结论三分：纯语义点击成立 / GTK4 行仍不可语义激活 / phosh 自身无 extents）⇒ `reports/t80-atspi-pilot-20261203.md`，建议立项 `a11y-click` 与 `device-ctl kill-by-name`。
> ⑤ 门：`check-doctor --fast` **FAIL=0 WARN=3**；`reports-orphan-check --check` **0 孤儿**（1114 篇）；设备写面 = 零写盘 `fastboot boot` + 已回 boot_b。
> ⑥ **T67/T101 追到根因（同轮，四轮零写盘上机）**：LTS 7.2.15 件「无 `card0`」= **payload 只拷了 `panel-novatek-nt36536.c` 却没在 `Kconfig`/`Makefile`/`config.elden` 登记** ⇒ 面板 bridge 恒 `-ENODEV` ⇒ `dsi_dev_probe()` 走它的「DSI 没接就不算失败」分支（`return 0` 且不 `component_add`）⇒ DPU 主控 `master has incomplete components`（`dyndbg drivers/base/component.c` 实证，`adding component (ops dsi_ops)` = 0）。补登记后又暴露第二处 7.3 API 差（`MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`，7.2.15 无此位 ⇒ 面板编译直接失败）⇒ 已去掉该位；修后复测**面板已绑定**（`ae94000.dsi.0 → panel-novatek-nt36536`）、`dsi_ops` 注册 = 2，但 **DP 侧仍 defer**（依赖 `pmic_glink.altmode` 等 `=m` 栈件，测试件 UTS 与设备 deb 模块不匹配）⇒ **必须同构建内核+模块**。件 = `patches/replay-20261229-lts/0004-*.patch` + 7.2.15 树 `ea73ed5609cf`；账 = `TASKS/next/T101.md`、`reports/t67-lts72-device-20261203.md` §5–§6。
> ⑦ **T86 收口**：旧前提「已发 v2」作废 —— **v3/v4/v5 三版都已实发**（v5 7/7 `Result: 250`）；vendor 取证（live `fdt` 12 条属性 + `dtbo_a` entry 51 的 11 条属性）证明 **`reset-gpios`/`vcc`/`iovcc` 在设备上不存在** ⇒ A（板 DT 补全）无对象，B（驱动 optional）裁决正确；v6 备件（只改 Subject/changelog，code 段与 v5 逐字节相同）**先不发**。余 = 真手指 `evtest`。
> ⑧ 在飞 lane：**LTS 7.2.15 整包重编**（deb 7.2.15-2 / UTS `7.2-sm8750` / 面板 `=y`，打包工作区把 `debian.config` 的 `CONFIG_RUST=y` 改成 not set，**不入分支**，已记为 MR 前置待办）+ **T82 D15/D16 声卡 iommus 定因**。
> ⑨ **T101 第二层（14:2x）**：面板补登记后**画面第一次出来**（`card0-DSI-1 connected`、`msm_dpu .*: bound` = 4、phoc/phosh/stevia 各 1、回归 7P/0F/3S），但**用户现场目视 = 四条竖带（2/4 带乱码）**⇒ 根因 = 我上一版把 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT` 当「无关的 7.3 位」删掉，而 7.2.15 的 DSC 路径把 `slice_per_pkt` 硬编码 1 ⇒ 4-slice 面板被拆 4 包。已 backport 该特性（7.2.15 树 `68aea16116fd` + `patches/replay-20261229-lts/0005-*.patch`），出成对件 `out/boot-elden-lts72-dsc-20261203.img`（`2c876cf8…`）+ `out/lts72-dsc-modules-20261203.tar.gz`（`6e1fdb2b…`），**待上机 + 人眼判一次**（`grim` 看不出打包错）。另记：`panel2` 件吃不下 `systemctl reboot`（卡在 droidloom/lxcfs 收尾），用户物理重启；生产件同日多次 reboot 正常。

> **★ 2026-12-03 11:2x–12:0x CST（父代理上机 + 两条主机 lane）：**
> ① **T92 P8 判 PASS**：拖拽插桩并入 `patches-userland/phoc-t98-20261203/`（0002 判据日志 + 0003 调试诊断），横屏三档 40/80/160，
> 160 档接受后 `Geometry y` 与 `619+(off−accept_off)` 逐条 ±1、无 16 逻辑 px 跳变（trial `20261203T034804Z-t92-p8` = PASS）。
> **口径更正**：draggable 面实为 `phosh home`（stevia `ns 'osk'` 面查表恒 NULL）⇒ 新开 **T100**；上一窗「无日志」真因 = 锁屏层吞注入 + `G_MESSAGES_DEBUG` 在 0.59 无效。
> ② **T82 三枚 DT 补丁逐枚上机（零写盘 fastboot boot，生产同代 ramdisk）**：**0003 FAIL**（新增 10 条 stream 0x800 SMMU fault，基线 0 ⇒ 回滚）、
> **0002 不得落地**（新增 `q6apm-dai … SMR mask 0x80 out of range for SMMU (0x2)`；音频判据 SKIP）、**0001 现象正常**（root 挂上、clk/ufs 0 失败）；
> 另记一次**未定因整机复位**（无 pstore/panic，与一条 wireplumber 命令时间重合；生产槽上同命令复跑正常）。全账 `reports/t82-fixdts-device-20261203.md`。
> ③ **T88 droid-juicer 源码定因**：`partition` 走 `/dev/disk/by-partlabel/<p>`、super 机型须 `dynpart = "super"`、destination = `/lib/firmware{,/updates}`；
> 更正「liblp 不可读」= `scripts/android-super.py` 对块设备 `st_size=0` 的 bug（已改 lseek 回退）；live `vendor_a` 只有 1/16 件、原厂清单同样缺 15 件 ⇒
> 配置按源码口径修正 + MR 描述写「机制已验 / 整表未验」（**未 push**）。
> ④ **T69 交接偏差更正**：3 枚 clk 件的内容**已在在役 vk199 内核**（`git log -S HW_CTRL_SKIP_DIS` = `3a3f694f2`）⇒ 今天没有「编译+上机」欠账，剩余是 7.4 重放与 checkpatch 出件格式。
> ⑤ 设备收尾：`Current slot _b`（active+successful）、`systemctl --failed`=0、phoc `82c0c595…`、`Transform: normal`、Sink = `HiFi__Speaker`；门禁 `FAIL=0 WARN=3`。

> **★ 2026-12-03 16:4x–17:1x CST（父代理设备窗 + 3 主机 lane）：**
> ① **T101 结项（竖带消失，人眼 PASS）**：LTS 7.2.15 成对件（`out/boot-elden-lts72-dsc-20261203.img` + `out/lts72-dsc-modules-20261203.tar.gz`，UTS `7.2.15-sm8750+`、1494 `.ko`）
> 零写盘上机 ⇒ `card0`/`card0-DSI-1 connected`/`panel-novatek-nt36536` 绑定/`msm_dpu`=10/phoc=1/`--failed`=0/回归 **7P0F3S**；
> **用户现场看屏 = 正常、无四条竖带** ⇒ 根因确认 = 7.2.15 DSC 路径 `slice_per_pkt` 硬编码 1，`patches/replay-20261229-lts/0005-*.patch` 成立。trial `20261203T090006Z-t101-dsc-lts72-20261203`（PASS）、账 `reports/t101-dsc-device-20261203.md`。
> 回程 `echo b > /proc/sysrq-trigger`（该件 `systemctl reboot` 会卡 droidloom 收尾）→ 生产 `7.3.6-…` 复跑 7P0F3S。**判据教训 = `PITFALLS #830`**（`grim` 读的是 GPU 缓冲，竖带在 DSI 链路上，截图恒正常）。
> ② **开工即红的门已修**：`Y700-elden-linux` 软链目标（`~/elden-cache/src/Y700-elden-linux`）整目录消失 ⇒ `check-layout.sh` FAIL=1 使 pre-commit 恒红；按 `versions/cache-ledger.tsv` regen 口径重 clone ⇒ **PASS（entries=47）**，T70 备料件 `mesa-26.1.6/a830-chip-id.patch` 仍在位。另提交 15 件 fabric→subagent 口径更正（`4a4f9d21b0`）。
> ③ **仓库卫生**（lane）：reports 索引 5 篇未入 → **0**（只走 `scripts/reports-index.py`）、`PITFALLS` URL 编码死链 1 → **0**、T70 备料件复制入仓 `patches-userland/mesa-a830-20261203/`（sha 一致）= `reports/repo-hygiene-20261203.md`。


> **★ 2026-12-03 06:0x–07:0x CST（按新要求规划并派发：T92–T96 全部推进，5 lane + 父代理设备窗）**：
> ① **T94 droidloom 54→55 结项（设备）**：八判据 **8/8 PASS**、会话重启后复跑仍 8/8、`droidloomctl applications` = **17 个应用**、adb `10.177.0.2 device`。途中修三件：设备 `/` 是 **0775** ⇒ `droidloom` 报 `unsafe Android storage parent: /`（`chmod 755 /`，forky 迁移遗留）；判据 6 `grep -cx droidloom-wayland` **恒 0**（`comm` 15 字符截断，改前缀匹配）；root 的 adb key 与设备已授权的桌面用户 key 不一致（对齐后才有 `device`）。期间一次**硬复位**（apply 中途、无 panic/pstore、`/tmp` 清空 + 部分宿主件写成 0 字节），重跑 `--apply` 自愈。`reports/droidloom-55-upgrade-20261203.md`。
> ② **T92 + T93 上机（设备）**：首轮两件都因 **`libgnome-desktop-3.so.20` vs 设备 forky `.so.21`** 打死（桌面 greetd 起不来 / OSK status=127）⇒ 回滚；**lane H5 把 sysroot 的 gnome-desktop 44.3→51.0-1 并重编**（phoc `9e422d7b…` 742/742 步、stevia `e473ceef…` 128/128 步，`NEEDED` = `.so.21`），二次上机 **全绿**：greetd/phoc/phosh/OSK 全起、`dpkg -V` 干净、`wlr-randr` 八档可选、`grim` 91 876 B、§43 **FAIL=0 WARN=5**（= 基线 3 + 两条已登记 divert）、`scripts/ime-single-stack.sh --check` = **单栈成立（FAIL=0 SKIP=1）**；顺带修 C8 的 `/usr/local/bin` 路径漂移。新 PITFALLS **#823**、新脚本 `scripts/preinstall-soname-check.sh`（件 `NEEDED` vs 设备 `ldconfig -p` 差集，旧件被判 FAIL、新件全绿）。新开 **T97**（syncobj 未广告，不影响 droidloom）。`reports/{forky-abi20-abi21-rebuild,phoc-059-rebase-device,stevia-059-rebase-device}-20261203.md`。
> ③ **§43 门 B6 改「本地 divert 必须登记」**（T92 前置）：`versions/local-bins.tsv`（path/divert/source/reexpire）+ 未登记 FAIL／已登记未过期 WARN／过期 FAIL／台账缺失 FAIL，`--selftest` **13/13**；phoc 件落点从 `/usr/local/lib` 改 **`/opt/elden-phoc-059`**（`/usr/local/lib` 在 `ld.so.conf` 会全局顶掉同名 SONAME，且 B7 判 FAIL），安装器 `scripts/phoc-059-rebase-install.sh`。`reports/desktop-baseline-b6-local-bins-20261203.md`。
> ④ **T96 结项（主机）**：`m8-mdss-v6` 两条 sashiko —— Medium「INT2 域 reset 无人挂」**事实成立**（pristine 取证 + 上游 8 块板无先例）性质 = 需澄清；Low「binding 描述」成立（改 `MDSS core INT2 reset`）；**批量漏报定因** = `dedupe()` 按 `(评级,正文,发件人)` 保留首个实例、被 v5 已登记实例占键 + 台账 key 含入口 mid ⇒ 改 key 为机器人自身 Message-ID，`--self-test` **22/22**，单系列 rc=0。`reports/mdss-v6-bot-triage-20261203.md`。
> ⑤ **T95 核对完成、未投（阻塞 = keyring）**：三线程无新回复；新事实 = 我方 `#1329` 回帖是**邮件引文糊的**（要不要更正属用户决定）、`#127`「as discussed」= 清死代码（旧草稿方向已是 guidog 在 `!344` 否掉的那个）。草稿 `out/gitlab-20261203/`，报告 `reports/gitlab-d-round-final-20261203.md`。
> ⑥ **D10/IMAP 面缺席**：`secret-tool lookup host gitlab.gnome.org` / `service smtp` 均 rc=1（无用户图形会话）⇒ 读信与 GitLab 投递都等用户登录。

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
| 入口 | `AGENTS.md` `INDEX.md` `README.md` `PROGRESS.md` `LICENSE` `REPOS.md` | track |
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
  **入库前门已接线**（`core.hooksPath=.githooks`）：`pre-commit` 跑 `--staged-fast`（§7/§8/§9/§10/§11/§13/§14，实测亚秒级（量级见 `reports/script-audit-20261105.md`）；§12 内核 config 门不在这一档）。
  全量 `scripts/check-doctor.sh` 现为**并发子门**（`scripts/doctor/`），稳态 **~1.4 s**（旧版单体串行 12.5 s）；口径与实测见 `reports/script-audit-20261105.md`。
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
| 上游投递现状（当前一页） | `reports/upstream-status-20261125.md` |
| 在机内核 / 槽位 / 单元台账 / 存储策略 | `DEVICE/README.md` §1.1 / §2.2 / §3 |
| 动手前的坑 | `PITFALLS/README.md` §0 + 索引 |
| 从原厂到 b 槽直启的操作步骤 | `RUNBOOK-BRINGUP/README.md`（Phase −1…9） |
| 换机缺口 / 资产与 git 边界 | `RESOURCES/README.md` §3.5 / §3 |
| 文档去重执行账 / 审计依据 | `reports/docs-slim-20261114.md`（本轮：入口收敛二轮）、`reports/docs-slim-20261113.md`、`reports/doc-dedup-audit-20261112.md` |

**已定不做 / 搁置（勿重推）**：正文只在 `TASKS` §4「本轮不投入」+ §1 各 ID 行（`G1-26/27/28` 已出列、`G1-10` 无 NFC 硬件、
`G1-30` slim initramfs）与 `RUNBOOK` §0.5（BL 解锁已定稿关闭）；`kexec` 定位见 `TASKS` §4「迭代通道」条。
**两条不变的硬约束**（内核必须自编 / 传感器栈要 forky-sid 级 `iio-sensor-proxy`+`libssc2`）= 正文在 `DEVICE/README.md` §1.1 末条。


**保留但需知道的旧账**：换机缺口（`RESOURCES` §3.5 + `versions/migration-gaps-2026-10-17.tsv`）、
宿主 rootfs 方向（Alpine → Debian/Mobian，2026-10-26 用户定，`reports/mobian-migration-plan-20261021.md` + `TASKS` T14（T17 已随 sessions 下沉））、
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
