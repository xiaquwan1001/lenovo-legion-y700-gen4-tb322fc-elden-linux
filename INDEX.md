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
> ⑪b **报告/门现值（现查，别引旧数字）**：`reports/` 篇数与孤儿数一律跑 `python3 scripts/reports-orphan-check.py --check` + `python3 scripts/reports-index.py --check` 取当次读数（2026-11-29 曾记 796 篇/孤儿 0；2026-11-30T03:5xZ 现查 **890 篇 / 孤儿 0**（`reports-index.py --check` + `reports-orphan-check.py --check` 当场读数，勿再引旧数））、`docs-health` 0/0/0（170 文档）、`check-progress-counts` G1 36/38 · G2 10/13（G1 进行中 2 = `G1-38`/`G1-39`，PMTU 2026-11-30 拆出）、`packaging/verify --offline` FAIL=0、用户态镜像门 同 sha 配对 34 ｜ 白名单漂移(WARN) 1（已裁定）｜ 白名单外漂移(FAIL) 0。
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

> **★ 2026-12-05 10:2x–11:2x CST（第十六轮：ATL 路线续推两条 lane + D12 裁定 + 常设两面；5 lane，父代理逐条独立重跑 `gate.sh --lane a..e` 全 rc=0）**（账 = `.pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/`）：
> ① **ATL P2 落地**（用户「至少一个继续 atl 路线」）：`scripts/atl-sandbox.sh`（bwrap 根只含 `/usr`+`/etc`，ro 绑定 ATL 前缀、per-apk `appdata|art-cache|home|tmp`、`--dev-bind /dev`、`--proc`、共享 X11/`XDG_RUNTIME_DIR`；**默认不断网**，`--net` 才 `--unshare-net`）+ `scripts/atl-desktop.sh`（`.desktop` emit/install/uninstall + `--residue` rc0/1/2）。真跑 `demo_app` 在沙箱内 `stage=5-window/ran_ok/window_hit=1`（2560×1440 实渲染截图）、装 6 项→卸→残留 0、伪造残留 rc=1；两脚本 `--self-test` PASS 7/8 各含 NEG（写只读前缀 EROFS、`WAYLAND_DISPLAY` 非空 REFUSE、`DISPLAY=:0` REFUSE）。`reports/atl-p2-sandbox-20261205.md`。
> ② **ATL 真墙①定因：不是「wrap 表缺一行」**：tunnel 的 `failed to link libgame.so` = **9 枚缺符号**（报错原文被 art 的 fake logd 默认 INFO 阈值吃掉，需 `ANDROID_LOG_TAGS='*:v'` 才见 `cannot locate symbol`）；两枚 `libandroid` API 缺口已补（缺项 9→7，`patches-userland/atl-20261205/`，反打在树内已核），**余 7 枚全在 OpenSLES 面**（前缀无 `libOpenSLES.so.1`，`cfg.d` 只做映射）⇒ 立项 `TASKS/next/T107.md`；实验桩补齐后 tunnel 能 `finished linking libgame.so` 且跑满时间盒 ⇒ 之后无第二个未知墙。`reports/atl-native-wrap-20261205.md`。
> ③ **D12 结项（原定「留到下一条会话」的那条）**：v10 2/2 相对已合入 v7 只差 **2 hunk / +10 −3 行**（注释改写 + `pmic@2f` 4 条 `vin*-supply`，功能差 0 三层取证）⇒ **不发 delta 系列**，折进下一版真改该文件的板 DTS；台账「3708 vs 4021 B」口径纠正 = **v9-0002 vs v10-0002**（v7=3741）；不得重投 v10 2/2（现树 `git apply --check` rc=1）。`reports/d12-dts-v7-v10-20261205.md`、ledger D12 done。
> ④ **WCN7861 成对系列被 sashiko 判回（新台账 D14，外发需批）**：`[High]` = `max-speed=<8000000>` 被 `qca_get_baudrate_value()` 的 `default` 静默映射成 115200、`host_set_baudrate` 返回 void 故无报错（`hci_qca.c:1312-1346/1542-1548/1403`），lane a/lane b **两次独立判真**，且**本机板 DTS 也写 8000000**（`build/daily/.../sm8750-lenovo-elden.dts:3042`）；`[Medium]` = 固件回落（本机不受影响），5×`[Low]` 多为绑定去重/措辞。`reports/d10-monitor-20261205-b.md`、`reports/bot-review-sweep-20261205-b.md`。
> ⑤ **常设两面**：D10 窗 ≈4 h 27 min，INBOX 14 / Junk 3 / Sent 5，人类 10 封（给我方 2 = Bjorn 两条 `Applied`，上轮已入账），GitLab/GitHub 17 对象人类增量 0；bot 全扫 **rc=2→1**：66 目标 / 未核 38 / 结论 68 / 未处理 7，`--key-migration-audit` 114 key / 仅旧口径 0。
> ⑥ **门/工作区**：`gate.sh --lane a..e` 全 rc=0（L0 逐条独立重跑 + 抽样：截图目视、patch 反打核、`--residue` 伪造残留、`atl-wrap-repro --check` rc=0）；设备零写入；`vscreen` 残留仅用户自己的 limbus 会话（`lob-remake`/`lob-render` 已收），`ps … android-translation-layer` = 0。

> **★ 2026-12-05 11:3x–12:3x CST（第十七轮：ATL 真墙①跨过 + WCN7861 v2 备料 + 设备取证 + 常设两面；4 lane，父代理逐条独立复跑 `gate.sh --lane a..d` 全 rc=0）**（账 = `.pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/`；**用户常设授权**：备料/编译上机/简洁草案/可复现/diff/可回滚 不逐次请示，ATL 全线可自主 —— 已落 `AGENTS.md`）：
> ① **ATL 真墙①跨过（T107）**：现成 `libOpenSLES` 不存在 ⇒ thin shim（7 枚符号，常量按 AOSP 真值，`scripts/atl-opensles-shim.sh`，**只在沙箱内挂载**）⇒ `ndk_sample_endless_tunnel` **`5-window ran_ok`**（无 shim 对照 = `native_symbol / signal=1 / rc=134`；有 shim = `signal=0 / inner_rc=124`，verbose 日志 7 条 `hooked symbol` + `finished linking libgame.so`）。矩阵 4/4：`demo_app ran_ok` · `gles3jni gl` · `sample_sdl2_app ran_ok` · `tunnel ran_ok`。`reports/atl-opensles-20261205.md`。
> ② **判据缺陷修复（PITFALLS #838）**：归因把 **GSK 自己**打的良性 `vkQueuePresentKHR(): … (VK_SUBOPTIMAL_KHR)` 当 App 的 Vulkan 失败（关键词含 `swapchain`）⇒ 4 枚 APK 全判 `vulkan`；`atl-run.sh` 与 `atl-sandbox.sh` 两处抄写的 `attribute()` 同修（计数前剥该行），阴性对照 = 「一行 yay + 一行 GSK 提示」必须 `ran_ok`。修后才有 ① 的读数。
> ③ **WCN7861 v2 备料（未发，台账 D14）**：`patches/upstream/wcn7861-bt-v2-20261205/`（cover + binding 例子 `max-speed`→`3200000` + driver 与 v1 逐字节同）；四道门真跑 = `PREFLIGHT_OK`（receipt `20261205T035102Z`）/ checkpatch **0 ERROR**（唯一 WARN = 新增文件固有 `FILE_PATH_CHANGES`，gate 判据已按此裁定放宽）/ `msg-style VERDICT: GREEN` / `dt_binding_check` rc=0；sashiko 两封逐条一句话回复草案。`reports/wcn7861-v2-20261205.md`。
> ④ **设备取把机器人口径推翻一半**：现役 fork 终态 主机 **8000000**（tracefs `geni_serial_set_termios`）、控制器收外设命令 `0x15`=8 Mbps、其后 214 KB TLV 全绿 ⇒「静默停在 115200」不成立；缺陷只在 mainline 侧（无 8 Mbps case + `host_set_baudrate` void 丢 rc）。`reports/wcn7861-baud-evidence-20261205.md`；回信已删「无速率码可发」的过强断言（下游有 `0x15`）。
> ⑤ **常设两面**：窗 ≈1 h 06 min，三箱 0 新信 / GitLab+GitHub 0 人类增量 / patchwork 仅自动流水线 `new→needs-ack`；bot self-test 64/64、全扫 66 目标 未处理 7，与上轮差 0。

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-12-05 12:3x CST（第十七轮：ATL 真墙①跨过（OpenSLES shim + 矩阵 4/4）+ PITFALLS #838 判据修复 + WCN7861 v2 备料（四道门绿，未发）+ 设备取证推翻「静默 115200」+ 两面零增量；设备零写盘）（2026-12-05 11:2x CST（第十六轮：ATL P2 沙箱/桌面集成 + ATL 真墙①定因（OpenSLES）+ D12 结项 + WCN7861 sashiko [High] 判真（台账 D14）+ D10/bot 两面；设备零写入）（2026-12-05 06:3x CST（第十五轮：门禁拆分工具化 + 双 DM 重启复验 PASS + WCN7861 驱动 consumer 备料 + D10/bot 两面；设备 b 槽、重启后 gdm 活动 0、`--quick` 8P/0F/2S）（2026-12-04 20:5x CST（第十三轮：Mobian CI 定因并修好（交叉构建 host=arm64）、T82 余项细化、arm-smmu 窄改备件 D9（未发）、D10/bot h 轮；设备在机 vk200、`--quick` 8P/0F/2S）（第十二轮：台账 D1/D2/D6 结项 + T82 收口 + D5 定因「屏 `dpms=Off`」并修唤醒助手；设备 vk200 在 boot_b、`--quick` 8P/0F/2S）（droidloom `#74`/`#79` 设备复测 + 回帖：`#79` 拿到作者要的旋转截图/WAYLAND_DEBUG/`logs -n 300`，`#74` 报「本机复现不出」；设备 55 健康、`fit_output` 保留））

> **★ 2026-12-05 06:0x–06:4x CST（第十五轮：门禁拆分工具化 + 双 DM 重启复验 + WCN7861 驱动 consumer + 常设两面；5 lane，父代理逐条独立重跑 `gate.sh --lane a..e` 全 rc=0）**（账 = `.pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/`；开工先提交第十四轮遗留 23 项 `a3f8595d52`）
> ① **门禁拆分落地（用户「一个子代理用于拆分门禁」）**：新 `scripts/round-gate-split.sh` 把「一轮一坨」的单体 `gate.sh` 拆成 `gates/<lane>.sh` 逐 lane 入口 + `gates/_common.sh` 共享库 + 薄调度器（`--lane/--all/--list`，退出码契约不变、空门必红），原件留 `gate.monolith.sh`；`scripts/round-new.sh` 新轮次直接产 split 形态。**回归 = 第十四轮 7 条 lane 拆分前后 rc 逐条一致（7/7）**、selftest 20/20 与 26/26、阴性对照（判据改恒真 ⇒ 仍红）。`reports/round-gate-split-20261205.md`。
> ② **双 DM 修复跨重启成立**（`reports/device-reboot-verify-20261205.md`，18 份原始读数）：`boot_id` 变 `c9260ac5…`；`journalctl -b | grep -c gdm-greeter` **84 → 0**、`gnome-session-shutdown` **40 → 0**、`pgrep -c gdm`=0、`display-manager`=alias→greetd、`phoc/phosh` 1/1、`card0-DSI-1` connected、`--failed`=0、70 s/110 次采样无 churn；`device-regression --quick` 8P/0F/2S、doctor §47 9/9。**顺手定因一个门假红**：doctor §46 在 uptime 21 s 时判 `wifi-ipv4` FAIL（DHCP 未落），89 s 复跑 PASS ⇒ 启动早期时序假阳性，入台账。
> ③ **WCN7861 驱动侧 consumer 备料**（`patches/upstream/wcn7861-bt-driver-20261205/`，1 枚 1 行 `qcom,wcn7861-bt` → `qca_soc_data_wcn7850`）：四树现查 `hci_qca.c`/`btqca.c` 的 `wcn7861` 命中 **0/0**（正对照 `wcn7850` 17/16/18）、lore `q=wcn7861` 3 条 0 枚驱动补丁、patchwork 395 patches 0 ⇒ **consumer 真缺**；apply rc=0、checkpatch **0E/0W**、`drivers/bluetooth` 编译 rc=0。**只备料未投**（投递顺序 binding 先、driver 后；上机面按口径 SKIP，引第十四轮 `hci0 UP RUNNING`+`brhbtfw20` 旁证）。`reports/wcn7861-bt-driver-20261205.md`。
> ④ **D10 a 轮**（窗 6 h 36 min，凭据改走 `~/.config/pi-auto/tokens.env`，**不再以 keyring 锁作 SKIP**）：人类 2 条且都是好消息 —— Bjorn **Applied** M10 ADSP fastrpc（`6b032524be1`）、Joonhoe Kim 在 TB323FU 给 aw86927 v4 `Tested-by`；GitLab 四面 15 个我方对象 **0 增量**；salsa CI 已自愈（`1229766` success，12-03 六连红为抖动）；需回信 0。`reports/d10-monitor-20261205.md`。
> ⑤ **机器人评审 b 轮**：`--self-test` 64/64、全扫 65 目标 / 未核 38 / 结论 61 / **未处理 0**（rc=2 = 纯覆盖债；未核 2 条为未投系列）。`reports/bot-review-sweep-20261205.md`。
> ⑦ **2026-12-05 07:3x–10:0xZ 用户在场轮（两个外部写均已执行）**：① **M3-DTS 与 M10 双双 Applied**（Bjorn Andersson）：板绑定 `65f5541e`（v10 1/2）、板 DTS `ca0eb21c`（**v7 代次**）、ADSP fastrpc `6b032524be1`；⚠ 台账 `D12` = applied 的 DTS 是 v7 而最新 v10 2/2 是增量（3708 vs 4021 B），下轮逐 hunk 裁定发 delta 或不做。② **WCN7861 成对系列已投**（binding+driver，3 封 250，lore 3/3 归档），同轮新订阅 `linux-bluetooth@vger`（Welcome UID 10850）以满足 preflight G6；台账 `D11` done。③ **Mobian CI（D8）结项**：子流水线 `1229767` success、job `10771730` build-arm64-cross success、artifacts 2 枚 arm64 deb（原 `no binary artifacts` 缺陷消失）。指针 = `patches/upstream/wcn7861-bt-20261205/{SENT.md,README.md}`、`TASKS/UPSTREAM.md` ★2026-12-05 块、`reports/mobian-ci-fix-d8-20261204.md` 追记。
> ⑧ **2026-12-05 用户体检三条**：**T44 通过**（droidloom 真手指输入/⌫/切换正常，结项）；**T51 通过**（本轮先放入最小可装包 `/home/xuqianhui1001/下载/elden-gui-test.apk`，8 538 B；用户用它在 cell 内实测装/卸提示窗正常）；**T90 电源键熄屏唤醒本就正常**；真正缺的是**熄屏时单靠触摸屏唤醒（touch-to-wake）** —— 机理 = phoc `seat.c` 熄屏期早退（`PITFALLS #822`），用户判低优先级 ⇒ 台账 `D13`（重写后）；`C3` 人手验收项全部收口；`D12` 按用户裁定留待下一条会话。

> ⑥ 门/工作区：`check-doctor --fast` FAIL=0（WARN 存量）、`scripts/reports-index.py --check` 与 `scripts/reports-orphan-check.py --check` 现查 0 债；设备回生产 b 槽（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）。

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

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-12-02 20:2x CST（本轮）；**2026-12-02 20:2x CST（父代理）**：① **T88 桌面栈基线已切到 Debian forky 并上机** —— 用户裁「接受 forky / 不做备份 / mesa 放开」，实做 = 记录+备份 49 MB（`/root/pre-forky/<ts>/`）→ 移 6 条本地 divert + 腾位 OSK 三处 → 定向装官方栈 208 包 → 全量 dist-upgrade（1784 包，**0 待升级**）→ P3 清 `/usr/local` 桌面栈残留；**验收 V1–V5 全绿**：`dpkg -S` 能解释 phoc/phosh/stevia 三个执行体、`Phosh-OSK` alternatives = stevia(30)+slave、**OSK 父进程 = `systemd --user`（不再是 gnome-session）**、`dpkg -V` 空、0 撞名；版本 = `phosh 0.59.0-1+b1 / phoc 0.59.0-1 / stevia 0.59.0-1 / libgmobile0 0.7.5-1`，`/etc/debian_version` = `forky/sid`，内核未动 |② 升级期两个硬门已修并入 `PITFALLS #819`：`/` 属主 uid 1000 使 `greetd` postinst exit 73（`chown root:root /`）、我们历史「文件级覆盖的 .mo」与 Debian `-common` 拆分冲突 |③ **新 T89**：GPU 走软合成 —— 内核报 chip id `0x44050001`，Mesa（forky 26.2.7 与 bpo 26.1.6 都试过）只认 `0x44050000`；当前 `WLR_RENDERER=pixman` 可用，修法二选一见 T89 |④ **上游发信政策变更**：Linux 上游**暂停发信**（维护者对我们高频改稿有意见），`sm8250-widgets` 撤件信与 `#1329` 更正信均**不发**，详见 `TASKS/UPSTREAM.md`「发信频率政策」｜**2026-12-02 19:4x CST（父代理）**：① 桌面栈基线对齐立项 **T88** —— guidog 两次点名后按用户裁决「先对齐基线再谈上游」；三边对账确认 **Mobian 自有仓无 phosh/phoc/stevia 包（`mobian-phosh`=`Depends: phosh-full`）、BengalOS = Debian forky + `deb.phosh.mobi/nightly` + mkosi**，而 **Debian forky/unstable 整包就有我们自编的同一套 0.59**（trixie/backports 无 `phosh-osk-stevia`）⇒ 结论 = 迁 Debian testing 而非降级 0.46；设备侧只读试算 **1784 包 / 1103 MiB**（只混装桌面栈 = 208 包且照样升 libc6→2.43，已否决）⇒ 方案 `reports/desktop-stack-baseline-migration-20261202.md`（P0–P5，含每阶段验证/回滚）、对账 `reports/mobian-bengalos-desktop-baseline-20261202.md`；② guidog 12-02 六条回复逐条处置 = `reports/gitlab-guidog-replies-20261202.md`（**无新回帖**；phoc `input-popup` MR 继续冻结、内核 `sm8250-widgets` 撤件信待批、`#1165` 不回）；③ 查出我方 `#1329` **第二处事实错误**：`phosh-tour` 其实装着（`0.46.0-1`，unit enabled，`run-once` 由 16:00:03 开机后 4 s 生成）⇒ 更正草稿待批；④ `tools/stevia-osk-alternatives-align.sh` 按官方布局修正（prio 30 + slave + 腾位/回滚）｜2026-12-01 14:2x CST（2026-12-01 07:47 用户放行后：aw88461 **v2 已实发** 3×250，patchwork `15039558/15039559` = new、v1 转 superseded；v2 `2/2` 收到 1 条 sashiko `[Medium]` 待核。以下为 06:3x 无人值守轮读数：aw88461 **v1 报备**（2026-11-30T23:28 实发 3 封 250，lore/patchwork 已归档）+ sashiko-bot 5 条自动评审逐条核查（3 真缺陷 + 1 竞态 + 1 Kconfig，v2 已备件过全部门禁；~~发送受阻于 keyring 锁~~ 已于 07:47:45+0800 实发）｜设备只读取证：speedbin fuse `0xe8` = 档 2、aw88461 双实例 probe 成功、一次 qfprom 裸读致 hard reset）｜2026-11-30 23:05 CST（台账漂移 24 行修正 + M 系列/G-E1 备料落盘 + M11 定因 = `handled-elsewhere` 为错树分诊非上游处置 + INDEX §0/D10 叙事下沉 ~57 KB）｜2026-11-30 21:5x CST（T81 部署 `put` 四处切完结项 MISS=0；T29 U3/U4 坡值收口；`stevia!344` closed + `phosh!2005` 补 Assisted-by；fd.o #343 实质回复已投出；dwc3 v17 已投）｜2026-11-30 16:1x CST（T79 上游风格整改落地：语境提取 167 MR/273 note ⇒ 技能 `upstream-pr-etiquette` + `scripts/upstream-context-mining.py`；4 个在跑 MR 审计草案；`phosh!2013` 功能改走 p-m-s 落点 issue 草稿。T80 设备自动化：盘点报告 + `scripts/device-ctl`（selftest 8/8、实机 `ps`/`grab` 通））｜2026-11-30 12:2x CST（父代理：① 语音桥 whisper 线程 4→8 上机 6.4 s→3.5 s，`PITFALLS #795`；② G1 计数经 doc-audit 对齐后为 **36/38**，PMTU 从 `G1-35` 拆出为 `G1-39`；③ `reports/` 894 篇/孤儿 0、镜像门 34/1/0 现查）（父代理 ssh 逐件实测：**在机 = vk199 = 7.3.6 + Adreno 830v1（chip id `0x44050001`）**（`boot_b` 自签件 sha `f2e66809…3b04`（`sha256sum /dev/disk/by-partlabel/boot_b` 现测）、`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`、`--failed`=0、phoc 在、`Vulkan device: Adreno (TM) 830v1`、remoteproc 2+fastrpc 3+声卡 2、adb 在线）；账 = `reports/vk199-5001-persist-20261129.md`、`versions/vk-registry.tsv` vk199 行｜同日 20:2x 时在机曾是 vk198（`g563bea0f74a5`）、07:0x 时 vk197（`6341a981…`）；当天 19:00–22:3x 七件收口（T43/T46/T47/T49/T50/T52/T53）已入账；G2 主路线 = droidloom，Waydroid 未初始化）｜**2026-11-30 06:2x** 同日两件已在机：应用网格长按菜单＝`Mark/Unmark as Mobile Friendly` + `卸载`（D25，卸载兜底走本地 helper；验证=屏幕级 + `force-adaptive` 加/删各一次）、边缘侧滑返回跟随屏幕旋转（D13，`transform=90` 下视觉左边缘内滑 ⇒ 物理 B+DU ⇒ 窗口关闭）；在机状态未变（vk199、`--failed`=0、`dpkg -l ^ii`=1657）｜**2026-11-30 09:1x（父代理实测，核对日期以此为准）** ① **PiliPlus/Bettbox 打不开已修**：根因 = 昨夜 a830 自编 Mesa 砍了 EGL 平台（`platforms=['wayland']`+`gbm=disabled`+`glx=disabled`，桌面走 surfaceless 所以假绿），重编并**成对**装 `libgallium 8c22510e…`+`libEGL_mesa.so.0.0.0 d662155f…`（`apt-mark hold libegl-mesa0`）⇒ `eglInitialize=1`、两应用起窗（grim 截图留档）；`PITFALLS #786`。② **顺带**：自编 phoc 0.59 的 Xwayland 路径被编成构建目录且设备没装 `xwayland` ⇒ 无 X11；已装包 + 软链规避，**会话重启后实测通过**（`xdpyinfo` = X.Org 24.1.6 / `/tmp/.X11-unix/X0` / lazy 起停 / PiliPlus 回归正常），正解 = `T72`；`PITFALLS #787`。⑥ **T29 收口**：`pending_accept` 拐点 = 16 逻辑 px = 48 设备 px（折叠/展开各一遍，U3 补偿已在机验证）；**T58 语音链无人 E2E PASS**（设备本地 STT 6.3 s / 传输 5.6 s / 注入 0.7 s，静音门 exit 2）；**D18 键盘设置 GUI v1 上机**（selftest 15/15），并查出「震动不生效 = `aw86927-haptics` 无 udev 规则」「按键音不响 = 缺 `button-pressed.oga`」两条缺口（修复 lane 在跑）。⑦ **Mobian 分支已推**：salsa fork `xuqianhui/qcom-linux` 新增 `mobian-sm8750-7.2`（`48bccc69`，基线上游 `v7.2.15`，184 文件/+41197−719）+ issue #61 已追问形态；**语音三件**：幻觉三道闸（设备 sha `f42479f3…`，五档判据）、OSK 语音键桥协议级 PASS（Stevia 客户端收到 text；文本仅 completion 模式提交）、PITFALLS #792/#793。⑧ **dwc3 v17 已投**（`2026-11-30T01:26Z`，4 封 250，cover `<20261130012603.189458-1>`，lore 三列表 12/12 命中）。③ **D25 收口**（卸载真删 = 用户实测 zutty，`^ii` 1657→1656）+ 标记项上游 **phosh !2013**（pipeline 18/18 绿）。④ `T36` 三件之「真人横竖屏手感」已过，余 OSK/全屏视频两项待目视。⑤ droidloom 横竖屏根因已锁（`denial.rs` 把 Android 合成空间钉死在首帧 configure，而 SF 跟最新 configure ⇒ 各轴非等比拉伸；已开窗口也不重配）⇒ 上游 issue **denialwm/droidloom#79** 已发，本机补丁立项 `T73`；`PITFALLS #788`
> **★ 2026-12-02 21:3x–22:0x CST（第三轮：门禁 + 审计 + 电源键 + forky↔最小安装差异；4 lane 并行，父代理独立复核）**：
> ① **新门禁 §43**（`scripts/doctor/43-desktop-baseline.py`，已接 `check-doctor`）：把 T88/T89 的人工验收读数固化成机器判据（forky 版本 / `dpkg -S` 三执行体 / alternatives Value / OSK 单启动者 / `dpkg -V` / 两件 mesa sha+hold / `/usr/local` 覆盖层 / 无 `/etc/elden-soft-render`），**反作弊 9/9**（含白名单过期自毁、离线诚实 SKIP）；`--fast` FAIL=0 WARN=3（存量）。首跑真实捕获 = T88 P3 只清可执行件、`/usr/local` 仍留 4 类自编 stevia 数据件（27 路径且遮蔽包内件）⇒ **T91**（白名单到期 2026-12-16 自动升 FAIL）。设计与「判不了什么」= `reports/desktop-baseline-gate-20261202.md`。
> ② **父代理复核揪出门自己的一处假绿**：B5 原照抄 T88 的 `grep -cx phosh-osk-stev`，`comm` 15 字符截断使该式**恒 0**（真进程 `phosh-osk-stevi` 在跑时实测仍 0）⇒ 两个启动者也判绿。已改前缀匹配 `grep -cE '^phosh-osk-stev'` + `@@OSKNAMES` 证据行 + 「两启动者必 FAIL」用例，`--selftest 9/9`；`TASKS/next/T88.md` 不变量行同步改口径。
> ③ **T88/T89 结项独立复核**（`reports/forky-baseline-claim-audit-20261202.md`）：V1/V2/V4 一致、GPU 一致（本轮重跑 sha/EGL 行）、V3 判据失效（同上）、V5 属弱检验（未重开会话）；另出仓内 trixie 期口径漂移清单（必改/可延后/历史不改三档）。
> ④ **电源键不亮已闭环**（`reports/power-key-wake-triage-20261202.md` → **T90**）：真因 = phosh 0.59 `on_power_button_pressed()` 按下分支空转 + 全树无 `AddUserActiveWatch` 消费端，点亮只靠外部 `SetActive(false)`；本机唯一调用者 `elden-unblank`（今日 21:23 部署、**仓内此前无源**）订阅的 watch 是**一次性**的（`idle-manager.c` resumed 后 `watch_remove`）⇒ 「第一次能亮、之后怎么按都不亮」。已排掉内核/面板层（`SetActive(false)` 秒级点亮）与挂起层（本 boot `PM: suspend`=0）。修件入仓 `tools/elden-unblank`（每次 fire 重新武装）+ unit 抄回；上机验收需用户按键。风险 R1（旧 `zwlr_output_power_v1` 死 proxy 会在启用 droidloom 时回流）/R2（`HandlePowerKey=suspend` + `deep` 需裁决）。
> ⑤ **触摸点不亮的第二级根因**（用户实测后 22:1x 追查）：phoc 0.59 `src/seat.c` `handle_touch_down()` 在 `output->enabled == false`（熄屏）时**先 `return` 再 `notify_activity`** ⇒ 触摸事件整条丢弃、`ext-idle-notify` 不 resumed ⇒ 任何 IdleMonitor 唤醒对触摸结构上无效；对照判据 = 熄屏后触摸 0 条 `watch fired`、注入 `KEY_POWER` 立即 fire。本机规避试过又撤：加了 evdev 第二源后真机 `event4` 在熄屏期 **0 条事件**（用户真手指点过仍未收）⇒ 空转且有幽灵触摸误亮风险；**用户裁定「触摸点亮无所谓、电源键能亮就可以」** ⇒ 补偿件回到 D-Bus 单源，触摸点亮不在本机能力范围，正解 = 上游把通知提到 disabled 判断之前（发信暂停期不投）。`PITFALLS #822`。
> ⑥ **forky 现态 vs 旧自建最小安装差异账**（`reports/forky-vs-minimal-install-diff-20261202.md` + `out/forky-vs-minimal/*.tsv` 9 表）：包集合 +281/−29（1783→2035）+ 1573 条版本变、`/usr/local` 153→133、本地 divert 6→2、hold 9→2、`dpkg -V` 桌面栈脏 5→0、**内核/启动面 0 改动**、firmware 121/121 sha 一致；**丢失能力 10 条**（最要紧 = gmobile 的 `lenovo,elden.json` 面板数据整件丢失且无替代 —— divert 已移除、上游件内无 Lenovo 条目）。
> **★ 2026-12-02 08:0x–09:1x CST（用户三条裁决后：投递解禁 + IMAP 可读 + 设备口径纠正）**：
> ① **投递（用户同会话明文「允许投递」）共 8 封补丁 + 1 封回信，全部 `Result: 250`**：
>    · **G-E3 `nt36536-ts` 7 枚全系列**（第 7 枚 = no-flash 固件下载，按 Konrad `13:31:43Z` 的 (b) 裁决写：`firmware-name` optional、无内置 blob、无 linux-firmware 承诺）—— cover MID `<20261202003159.1321846-1>`，lore 线程 **7 封全在档**；
>    · **`sm8250-widgets` 独立单枚重投**（Mark Brown 流程异议的落实：去 `n/3`、自己一份完整 Cc）—— MID `<20261202003154.1321334-1>`，lore 200；
>    · 回信 Mark Brown（承认编号误会 + 说明三枚独立 + 给出重投件 lore 链接）已发。
>    **发前修掉两处会毁投递的问题**：`0001–0005` 缺 `Signed-off-by`（checkpatch ERROR，6 枚里只有 0006/0007 有）；`send-preflight.sh` 的 **G1 逐枚对 pristine 查**会把依赖系列 4/7 判假红 ⇒ 改**累积模式**（前序真应用→查下一枚→末尾 reset+clean 回退）。
> ② **IMAP 面闭环（图形会话已登录）**：退信 **9 封**（非 6）根因 = `wangweidong.a@awinic.com` 死地址在 aw88461 v1/v2/v3 的 Cc 上（`554 RCPT … dosn't exist`），与列表无关；**alsa-devel 9 封 `nonmember hold` 至今未放行**（v3 进的是 `linux-sound`，patchwork `15040458`）；**T82 三封回信 lore 404 定因 = 只 `To:` 维护者、无列表 Cc**（lore 只归档列表件）⇒ 新 PITFALLS **#816**；窗口内人类新信 **0**。`reports/d10-monitor-20261202-b.md`。
> ③ **设备口径纠正（用户指出误判）**：`adb devices` 里那台 **`MDX5T20730009849` = P40pro（他人机）**，本机平板**恒在 Linux** —— 实测 `ssh root@192.168.7.1` → `uname -r` = `7.3.6-debug-vk189-suspend-…`、`systemctl --failed` = 0。新增 `scripts/device-ctl who`（`--selftest` 72/72 仍绿）为**判设备现态的唯一口径**，并落 `DEVICE/README.md` §1.1 ★行与项目 `AGENTS.md` 一行。
> ④ 台账：`versions/send-approvals.tsv` 两行 approved（`--by xuqianhui`，指纹与实发件一致）；`out/mail-20261202/SENT.md` §6；`PITFALLS #816`。

> **★ 2026-12-02 13:0x CST（G-E3 v3 发出后的机器人评审 → v4 备件）**：sashiko 在 v3 线程给 2×`[Medium]` —— 校验和偏移差一判**误报**（在跑本地驱动 `novatek-nvt36xxx-spi.c:640-644` = `sum(data[1..64])` 对 `data[65]`，即报告 `sum(buf[0..63])` 对 `buf[64]`，与 v3 逐字节等价；只把 `PACKET_SIZE` 109→108）；`ABS_MT_TOUCH_MAJOR` 无条件注册判**成立** ⇒ v4 加 `nvt_ts_chip_data.reports_width` 门控（仅 NT36536 true）。7 枚升 `v4`、六道门全绿（preflight `VERDICT: OK`，指纹 `eaa22831…`）、**已于 06:14Z 实发 7×250**（MID `<20261202061414.548247-1..7>`，lore 7/7 在档）；**patchwork v3 已 7/7 在档**（上轮「5/7」= 入库滞后）。全扫 50 条结论 / 未处理 High 0 Medium 0（3 个存量 Low/key=None 已归类）。`reports/nt36536-ts-v4-bot-review-20261202.md`、`TASKS/UPSTREAM.md` G-E3。
> **★ 2026-12-02 06:0x–07:3x CST（无人值守轮：按新要求规划并派发 4 lane + 补齐上轮截断件，父代理逐条复核）**：
> ① **上轮截断件补齐**（提交 `2bf07072c`，已推 origin）：2026-12-01 23:21 lane 干的 `patches/upstream` **53 个历史代次目录（7.8 MiB）→ `archive/topics/patches-upstream/`** 当时只落了 git mv + 引用改写就断线 ⇒ 本轮补 54 个原位 MOVED-TO stub + 索引重生成（427 入口）+ `repo-boundaries` HEAD 刷新；工作区 clean。
> ② **「新要求」的真实缺口被定位并补上**：12-01 六条要求（边界/读信/订阅/风格抽检/精简/门禁分级）的 6 个新脚本里**只有 37 号接进了 check-doctor**（grep 0 命中）⇒ 本轮新接 **5 个子门 38–42**（repo 边界 / 订阅台账 / 风格标定 / 会话归档 / 投递预检），每门带反作弊或诚实 SKIP：`--fast` **FAIL=0 WARN=3**（HISTORY 落后、t84 worktree 待重审、2 个列表 unknown）总墙钟 **2.74 s**（改前 2.98–3.11 s）；`--list` 40 门（ALL 40 / FAST 23）。断面 `reports/gate-matrix-20261202.tsv`（40 项冷/热实测）+ `reports/gate-matrix-refresh-20261202.md`。
> ③ **§7 停工令③ 缺口已闭 ⇒ 暂停令撤销**：真因 = include 闭包只走一跳（第 2 跳断），另收紧「注释行不算消费者」（附负例 case 12）；实测 `--self-test` **12/12 rc=0**、0001 `vdda-supply` 仍 **rc=1**（Konrad 判决仍可复现）、0003 由 rc=1→**rc=0**（5 个真消费者）。残余（`&{/path}` / `&label` 子节点 / `.dts.S`）= `reports/patch-claim-override-20261202.md`。**投递恢复后口径 = 门禁全绿 + `send-approval --request` 呈摘要给用户 ⇒ 拿到 `--approve` 才发**（首件由父代理盯）。
> ④ **D10 通信（常设 lane）**：窗内人类 **0 条**；**补录台账从未记的 3 条** —— **Konrad Dybcio `13:31:43Z` 裁定 G-E3 触屏固件走方案 (b)**（父代理独立抓 lore：HTTP 200/8734 B、「This is the realistic outcome」原文在档）⇒ 解锁第 7 枚补丁；**Mark Brown `14:34:35Z` 对 `[PATCH 3/3] sm8250 widgets` 提流程异议**（父代理复核 200/5627 B、`Date: 14:34:35 +0000`）⇒ **推翻** `reject-handling-20261201.md` 的「0003 无回复」口径；sashiko 对 panel v2 两条 `[Low]`（「40Hz 排序」经 pristine 复核成立）。USTC IMAP 仍被 **keyring 锁**（exit 4、无图形会话）⇒ INBOX 面缺席，以 lore 同源替代；**lore `/all/<mid>/t.mbox.gz` 本轮全 200**。`reports/d10-monitor-20261202.md`。
> ⑤ **风格门整改（未发送件）**：7 个未发系列的 cover 按 Konrad 口径重写（≤30 非空行/≤3 段/≤75 列、去产品名、AI 披露移到 `---` 下）；**27 枚编号 `.patch` sha256 逐枚不变**（父代理 `git diff --name-only` 复核：只有 7 个 `0000-cover-letter.patch` 变动）；读数 m4-camss-v3 9/3→6/0、m6-b5-v2 9/0→6/0、dwc3-v10 7/2→5/0、charger-icl 5/5→3/2、haptics-v3 4/0→1/0、camss-csiphy-v2 4/0→1/0、kaanapali 3/0→1/0；系列仍 RED 的残余全在**编号 patch 的 commit prose**（要改就得改 sha）⇒ 作为下一版 punch list，`reports/style-remediation-20261202.md` §7。
> ⑥ **顺手修掉一个被归档打坏的门**：`send-preflight.sh --self-test` 因 12-01 归档把例 3 fixture（`patches/upstream/wl2868c-v5-20261102`）变成只剩 README ⇒ rc=2；夹具改指归档路径（内容冻结、必不再发）后 **4/4 rc=0（3.9–13.9 s）**；医生门 42 仍默认 SKIP（13.9 s 占全量档预算一半），**纪律：改 `send-preflight.sh`/`SEND-TEMPLATE.sh` 的提交必须 `FORCE=1 --only 42` 跑一次**。
> ⑦ **设备面本轮未做**：`adb devices` = `MDX5T20730009849 device`（在 Android，HWELS），`ssh root@10.0.0.2` 超时 ⇒ 上机项需物理 BL 流程。


> ① **四道门落地**：`patch-claim-check`（claim 只对 pristine 树取证，0002 实跑 rc=1）→ `send-preflight`（G1 apply/G2 claim/G3 checkpatch/G4 rcpt/**G5 msg-style**，父代理实测「失败系列 rc=1 且无 `PREFLIGHT_OK`」）→ `SEND-TEMPLATE`（无 OK/超 24h/含 `VERDICT: FAIL` 即拒发）→ **`send-approval`**（用户 2026-12-03 令：发送前必须经你二次核对，`--approve` 绑内容指纹，改件即 stale）。
> ② **风格专项**：技能 `.pi/skills/upstream-kernel-style/SKILL.md` + `msg-style-check.py`；全仓 102 在飞系列 **8 绿 / 94 红 / 16 含产品名**（Top：`m3-dwc3-v7` cover **251 行**、`wl2868c-v5` 驱动 prose 写 Lenovo/TB322FC）；已整改 5 个待投系列（aw88461-v3 cover 53→30 行等），`msg-style` 全 rc=0 且 **diff 本体 sha 未变**。
> ③ **真上机一件**：haptic 换自造 sine4（`7f81d4b1…`，备份 `/root/fw-backup-20261201/`，rebind 后无 `-EILSEQ`，manifest 记 `selfmade`，vendor-only 18→17）。
> ④ **BDF/ACF 判明不可做**：BDF 在 7.3.6 上 `board_api1_only=true` 且容器名 `17aa/e0e6`≠实机 `17cb/110e board_id=0xff` ⇒ 需先改内核+重做容器；ACF 与原件同 sha = no-op。
> ⑤ **列表通道**：alsa-devel **此前从未订阅**（Sent 全时窗无 subscribe）⇒ aw88461 v1/v2/v3 共 9 封全被 `nonmember hold`；补办完成（`Welcome` 回执 13:42:47Z）⇒ `PITFALLS #815`；死地址 `wangweidong.a@awinic.com` 已进 `versions/mail-rcpt-blacklist.tsv`。
> ⑥ **上游互动**：phosh `#1165`（Rotate Button 需求件，open）已回帖 note `2953074`；phoc `xdg-nav` 原型 + demo 实编通过（等 agx ack）。
> ⑦ **勘误**：本轮曾把日期写成 12-03，已全仓校正为 **12-01**（18 份报告改名、2 个 patch 目录改名、设备备份目录改名；`out/mail-*` 保留批次标签）。
> ⑧ **内核补丁投递仍暂停**：①②④+风格门就绪，③ 机判就位但 `&label {}` override 解析有缺口 ⇒ `TASKS/UPSTREAM.md` §7 停工令继续有效。
>
> **★ 2026-12-01 20:5x–21:0x CST（查漏补缺轮第八波：**收到两封 maintainer 拒信**，已处置并加门禁）**：
> ① **0002 `spmi-flash-led` 被 Luca Weiss 拒**（原文 "All of these three claims are completely bogus… you run this on a completely different source tree"）：父代理现查 pristine `v7.3.6` 的 `leds-qcom-flash.c` 对 `power-supplies|battery-*` **零命中** ⇒ 三条 claim 全来自**本地 payload**（`patches/replay-20261229/0001-…:421/436/440` + 本地驱动）⇒ **循环自证**，Luca 全对；**已 withdraw**（MID `<20261201130828.3644649-1>`）。
> ② **0001 `pcie vdda` 被 Konrad Dybcio 判 "slop"**：claim 本身真（`pcie-qcom.c:618/:1007` 读 `vdda`），但**上游无 in-tree 消费者**、做法无实益 ⇒ **认收关闭**（MID `<20261201130829.3644770-1>`）。
> ③ **0004 dwc3 `usb-psy-name` = 重复投递**：Venkat Yadlapati 早 **9 天**发了同文件同属性 v2（patchwork `15010746` = `needs-ack`）⇒ **撤回我方**（MID `<20261201131249.3954490-1>`）。三封均 `Result: 250` 带 AI 披露。
> ④ **0003 `sm8250 widgets` claim 成立**（`common.c:198-199` 真读）且无人回复 ⇒ 留观不动。
> ⑤ 新账：`PITFALLS #813`（claim 只许对 pristine 上游树取证）/`#814`（判「有没有人回」必须抓 `lore …/t.mbox.gz`，patchwork comments 会漏——Konrad 的回信在 3 个 patchwork 实例里 comments 全 0）。
> ⑥ **自裁暂停**：内核补丁投递停到 `scripts/patch-claim-check.sh` 落地并接进 `SEND.sh` 预检 + 人工过「上游有无 in-tree 消费者」；回信/issue 评论不受限。停令与恢复条件在 `TASKS/UPSTREAM.md` §7 头。
> ⑦ 同期正面进展：haptic 自造波形**真上机**（设备件 `7f81d4b1…`，备份 `6413c0c0…`，rebind 后无 `-EILSEQ`，manifest 改 `selfmade`）；BDF 判明在现内核不可行（`board_api1_only=true` + 容器名 `17aa/e0e6` ≠ 实机 `17cb/110e`）；phosh `#1165` 已回帖（note `2953074`）。
>
> **★ 2026-12-01 19:3x–19:5x CST（查漏补缺轮第二波 = 5 lane 落地，父代理逐条复核后提交）**：
> ① **T82 门禁**（`scripts/gate-board-dts-pure-upstream.sh`）：run A=**1** / run C=**45** 固化；`--self-test` 反例 = 46（=45+1）且 rc=1；ratchet 基线 `versions/dt-pure-upstream-baseline.tsv`；接 `scripts/doctor/37`（**只进 ALL 档**，未 FORCE 时命中账本 0.02 s）。父代理 `FORCE=1 --only 37` 实跑 = `[ok] run A=1 / run C=45`（94 s，告警仅墙钟）。
> ② **T82 台账 + 草案**：`versions/dt-conformance-ledger.tsv` **45 行**（upstream-dep 25 / fix-binding 13 / fix-dts 6），7 类计数 13/7/6/14/3/1/1 与日志逐类一致；3 枚「binding 落后于驱动」草案（pcie vdda / flash-led battery / sm8250 widgets）父代理 `git apply --check` 3/3 干净，打上后 run C **45→41**（`/tmp/t82-after.lst` 41 行）。
> ③ **T83 零成本 3 件**：`scripts/firmware-swap-a-class.sh`（`--selftest` 正/负例全绿；`--check` 实跑 = 2 `replace` + 1 `remove-candidate`）——**两处口径更正**：`vpu35_p4.mbn` 裸名是 linux-firmware `WHENCE` 的 Link 别名（raw 404），且两件上游件是 **QC test key 签名** ⇒「可分发 ≠ 可直接换」；`skl_hda…tplg` 属 dpkg（不 unlink，脚本默认 SKIP+WARN）。设备写留设备窗。
> ④ **T84 旋转意图状态机**：`wt/t84-rotation-suggest/` 纯三态机 + manager 第三态（锁定仍跑 accel）+ `suggested-transform`；`scripts/rotate-suggest-test.sh` 基线 **7/7**、`--selftest` 三种坏配置全转红；`gcc -fsyntax-only` 过，整包 `meson` 缺 `libecal-2.0-dev` 等（非本改动问题）。**未上机、未做 UI**。
> ⑤ **T85 `xdg-nav` RFC**：`xdg-nav-v1.xml` 首轮 **`wayland-scanner` 报 `:57 destroy request should be destructor type`**（global 上多了 `destroy` event）⇒ 父代理删该 event，`client-header`/`server-header`/`private-code` 三连改后全绿；查重 7 组带 HTTP 码（fd.o notes 匿名 401 + Anubis 如实标注）。
>
> **★ 2026-12-01 19:x CST（查漏补缺轮：4 lane 调研，父代理逐条复核后登记 T82–T85）**：
> ① **L1 驱动/DT 对上游规范差集**（`reports/driver-dt-upstream-conformance-20261201.md`）：上游板 DTS **136 行/6 compatible** vs 日常线 **3178 行/35**；**门禁绿是假象** —— 日常线自带 6 个新 binding + 改过 23 个，`CHECK_DTBS` 只剩 **1** 条诊断；换成**纯上游 7.3.6 schema 后 45 条**（13 缺 binding⇒根本不校验 / 7 私有属性 / 6 属性放错层 / 14 裸字节无类型 / 3 超量 / 1 缺必填 / 1 根 compatible）；`dt-check-style --mode=strict` **914** 条 vs relaxed 0 条（门禁实际用 relaxed）。父代理复核：三份原始日志 `grep -c 'elden.dtb: '` = **1 / 37 / 45**，与报告逐字一致。→ **T82**
> ② **L2 私有固件可替代性**（`reports/firmware-blob-reimplementation-feasibility-20261201.md`）：20 件私有 blob 分级 = **A 可完全脱离厂商 7 件（7.2–11.5 人日）/ G 容器可自造·内容仍需厂商标定 5 件（5–8）/ H 只能等上游 8 件**；真变自研的只有 haptic 波形与 speaker ACF 的 REG 段；`regdb.bin` **不能删**（`ath12k/qmi.c:4418-4421` 致命 `return ret`）。父代理复核：`aw86927.c:777/:846`、`qmi.c:4418-4421`、`wifi7/hw.c:822` 行号与台账 size 均对上。→ **T83**
> ③ **L3 phosh 触屏交互缺口 vs iOS/Android/HOS**（`reports/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md`）：15 项能力矩阵，缺 11 项；**旋转意图**专章 —— Android rotation suggestion（锁定时传感器仍跑→导航栏按钮→`USER_ROTATION`+自然朝向回置）、iOS `requestGeometryUpdate`、HOS `RESTRICTED` 枚举；phosh 只有 `orientation-lock` 布尔且**锁住即释放传感器**（`rotation-manager.c:294`），MVP = 3–5 人日不加新协议。父代理复核源码行号并更正 4 处（原记 `:334/:263/:842` → `:294/:254/:699`）。→ **T84**
> ④ **L4 触屏协议/意图基础设施**（`reports/touch-input-infrastructure-survey-20261201.md`）：7 层都「有手指、无意图」；libinput 明文不解释触摸屏手势（架构立场）；最值得跟的上游 = **`xdg-nav`**（fd.o `#343` + Guido `agx` 11-30 wayland-devel 回复「keysym out of question」）⇒ 余 = interface XML RFC；触觉反馈协议在 wayland-protocols **0 提案**；三套手势竞技场（合成器/GTK/Flutter）互不可见。→ **T85**
>
> **★ 2026-12-01 14:2x CST（同一自主循环轮，续）**：
> ④ **G-E1 aw88461 v3 已实发**：v2 之后 sashiko 第 6 条 `[Medium]`（`15039559`，「`aw88461_down()` 是否也该清 `TXEN`、把 `VOLUME` 复位 1023」）
> **核到代码成立**（`stop()` 任一步失败即进 `down()`，旧 `down()` 只做静音+断电 ⇒ 下次 `start()` 带着 `TXEN=1` 出 `PWDN`、在 fade 复位音量前解静音）
> ⇒ `down()` 改成 `stop()` 的超集收尾，patch 1 与 v2 内容逐字节相同；门禁 apply 2/2、checkpatch 0E/1W、arm64 单文件/整模块 0 warning、
> dry-run 12 收件人；**3 封全 `Result: 250`**，cover `<20261201060310.2982169-1>`。报备 `out/mail-20261201/SENT.md` §9。
> **复核口径变化**：`lore.kernel.org` 现上 **Anubis 反爬**（v2 的 MID 也拿不到正文）⇒ 判据改成 patchwork 出现 `[v3,1/2]`/`[v3,2/2]` 且 v2 转 superseded（发送后 ~2 min 仍只见 v2=new，抓档滞后，下轮复查）。
> ⑤ **T76② 转机判并上机 PASS**（`scripts/cc-panel-open-time.sh`）：N 次切面板 ⇒ N 条 `Time to open panel` + 阴性对照 0 条 + 收尾进程数回原位；
> 实测 **8–141 ms（中位 15–25 ms）** ⇒ **口径更正**：cc 每次同步重建面板**不是**「明显延迟」的来源（候选真因转向 adw 页面切换动画或 phosh 快速设置排队，下一步测视觉切换）。
> 三个坑：cc **单实例**（有实例在跑时新起的静默退出 rc=0）、`ps -eo comm` **只留 15 字符**（整名 `grep -cx` 恒 0）、`G_MESSAGES_DEBUG` 域按文件要用 `all`。`--selftest` 21/21（3 条变异），上机阴性 `CC_BOUND_MS=1` ⇒ FAIL。`reports/cc-panel-open-time-20261201.md`。

> **★ 2026-12-01 13:3x CST（自主循环轮：把「只能物理操作」的验收项继续改成机器判据）**：
> ① **T49 数字键盘回程上机 PASS**：`scripts/osk-flows.sh --go keypad` 改成四步真回程（数字面板 → `ABC` 字母 → 布局菜单「小键盘」→ 数字面板），
> 判据 = 每步**可见**数字键数（`extents` 判可见：`HdyDeck` 隐藏 deck 的子控件仍在 a11y 树里、`extents` 是 `INT_MIN` 哨兵，只数「有动作」会把没离开读成离开了）；
> 旧口径「进入前数字键应 0 个」实测永不成立（`--purpose digits` 一起窗就是数字面板）；布局菜单键 icon-only（`name=''`）⇒ 给 `atspi-probe` 加 **`--path`**。
> 上机 `[PASS] pre=10 → 字母 0 → 菜单含「小键盘」(1) → post=10`，`--selftest` **59→62**（8 条 T49 变异）。`reports/osk-t49-keypad-roundtrip-20261201.md`。
> ② **T36 配置层机判落地并上机 PASS（新检查 `back-swipe-config`）**：设备侧探针 `scripts/lisgd-swipe-config-probe.sh`（`uinput-touch hold-swipe` 建虚拟节点 →
> 起**测试用** `lisgd-edge-swipe` 绑该节点 → 数 L/R 回调次数），判据 = `swipe_config_plan` 期望表 + `swipe_probe_verdict`；
> 上机 **7/7 phase**（0/180 下设备那条物理 B 边零触发、270 下只触发右回调、四 transform 的正控都绿）=「换 transform 原边不触发」变成机判。
> `--selftest` **101→135**（`G-MUT8/9/10`），上机阴性对照 `EDGE_X=500` ⇒ 5/7 变红。部署层「窗口真的关了」+ 手感仍归人。`reports/gesture-apk-flows-20261201.md` §12。
> ③ **D10 只读复扫（本轮口径变化，必须知道）**：GNOME GitLab（stevia#127 / p-m-s#26）**已要求登录**（API 401、网页跳 Keycloak），
> fd.o（phoc#343）**已上反爬 Anubis 挑战** ⇒ 三条匿名读不动了（本机 `glab` 只配了 gitlab.com/ustc）；可读的两条无新变化：
> `denialwm/droidloom` #79/#69/#74/#75 最近更新仍 2026-11-30T01:12Z、patchwork aw88461 v2（`15039558/15039559`）仍 `state=new`；
> v2 的 sashiko `[Medium]`（`aw88461_down()` 未清 `TXEN` / 未复位 `VOLUME=1023`）**已核到代码，成立**（`stop()` 失败路径进 `down()` 时这三件正是没做完的）⇒ 待出 v3。

> **★ 2026-12-01 06:0x–06:3x CST（无人值守轮，父代理 + 4 lane）**：
> ① **G-E1 aw88461：v1 已实发但昨日无报备（补记）+ sashiko-bot 5 条自动评审**。v1 = 2026-11-30T23:28+0800 三封 `Result: 250`（cover MID `<20261130152838.979263-1>`），lore `linux-sound` 4 命中、patchwork `15038341/15038342` = new；bot 回帖 = comment **27420223**（`15:52:44Z`，High 1 / Medium 3 / Low 1），逐条核到行号后 **5 条全部成立**（`aw88461_fault()` 永久锁死、V1 ACF profile id 重编号、`volume` 未初始化⇒默认静音、`running` TOCTOU、缺 `imply`）。v2 已备件并过全门禁（apply 2/2、checkpatch 0E、arm64 单文件/整模块 0 warning、binding 枚与 v1 逐字节同 ⇒ 沿用 dt_binding_check），**但发送失败**：本机现在只有 gdm-greeter 会话 ⇒ login keyring `KeyringLocked`，`git send-email` 取不到 SMTP 密码（`SEND.sh` 当时未捕获 stderr，只留下 `logs/sent-*` 三行文件名）。**需用户**：登录桌面后跑 `bash archive/topics/patches-upstream/aw88461-20261201-v2/SEND.sh --yes`（脚本已补 `2>&1` 与凭据预检）。台账 `TASKS/UPSTREAM.md` G-E1、`out/mail-20261201/SENT.md` §6/§7、`reports/aw88461-sashiko-review-20261201.md`。
> ② **设备只读取证（T69 B3 + 音频面）**：GPU chip id = `0x44050001`（DT 回声，非寄存器）、**speedbin fuse = `0xe8` ⇒ 档 2**（qfprom 声明 cell 读，2 B）；aw88461 两颗（`9-0034`/`9-0037`）真 probe 成功、dmesg 无 profile 加载错误。**事故**：探路时一条 `cat …/qfprom0/nvmem` 把设备打 hard reset（`PITFALLS #778` 第 4 次复现，`panic=15` 自愈），已在 #778 行补「只读声明 cell」正确写法。`reports/device-probe-20261201.md`。
> ③ **D10 通信巡检**（只读）：见 `reports/d10-monitor-20261201.md`。
> ④ **T77 收口（宿主侧）**：应用网格「键盘设置」重复两份 ⇒ 旧 v0 加 `NoDisplay=true`、MANIFEST 行同步、`deploy-desktop-shell.sh §23` 判据改成「仅一份可见」，三项门单跑绿。

> **★ 2026-11-29 晚二段（18:4x–20:2x CST，父代理单线；7.3.6 正式进 boot_b = vk198）**：
> ① **日常内核 = vk198 = 7.3.6 已持久进 boot_b**：`out/boot-elden-vk198.img`（85 848 064 B，sha `1edd2f3e…`；自签 96 MiB 件 `998d7d64…`，readback 一致）经 `scripts/flash-b.sh` 写入，重启实测 `uname -r` = `7.3.6-debug-vk189-suspend-g563bea0f74a5`，判据全绿（`failed=0` / phoc / DSI connected / `gen80000`×3 + GMU v5.1.25 / remoteproc 2 + `/dev/fastrpc-*` 3 + 声卡 2 / `HasAccelerometer`=true / wlan0 有 IPv4 / adb 在线 / 0 条 `version magic` / 0 trace）。两项决策落定：**b 槽沿用既有自签 AVB 链**（§26 门 PASS）、**不做 LOCALVERSION 重命名**（git describe 已可区分；构建号 = vk198）。`patches/current-tree` → `build/replay-20261129/pristine-7.3.6`（分支 `baseline-736`），`build/daily`(7.3.1) 降为历史树。回滚件 `bootslot-b/boot_b-device-20261129-vk197.img`。
> ② **★chip id 决策再反转（比 ① 更重要的判据）**：`0x44050001` **内核侧** 2/2 可用，但 **Mesa 26.1.6 不认 a830 的 `0xffff44050001`**（= Adreno 830v1 的 drm/msm 形态）⇒ `MESA: error: fd_pipe_new2:49: unsupported GPU id 0x0 / chip id 0xe844050001`、phoc 无 EGL、greetd 6 s 一循环、**桌面整个没有**。⇒ **日常基线留 `0x44050000`**；5001 待 Mesa 升级/回移后再切：**上游 Mesa 26.3.1 已含该条**（`GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1")`），在机 26.1.6 backport 与 26.2.7 都没有 ⇒ **不必提上游 MR**，只需把一行回移进 backport 件（补丁已备 `~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch`），台账 **T70**。旁证 = `MSM_PARAM_CHIP_ID` 上位 32 位是 speedbin `0xE8`。
> ③ **新坑 PITFALLS #780**：持久件必须用全量 ramdisk（`out/ramdisk-vk181-working.cpio.gz`）；slim busybox 件下 remoteproc 看不到 `/lib/firmware` ⇒ 无 ADSP/CDSP/传感器/声卡，**而桌面照绿**（首刷就是被这个骗过）。`reports/vk198-736-persist-20261129.md`、`TASKS/NEXT.md` **T68/T69**、`DEVICE/README.md` §1.1 现态。
> **★ 2026-11-29 晚（18:0x–18:4x CST，父代理单线；GPU chip id 翻案 + 7.3.6 基线核对）**：
> ① **GPU chip id 前一轮「4/4 崩 ⇒ 不采用」作废**：真因 = 设备上 `7.3.6-…-ga6726a2def8f` **模块目录是 `…-g563bea0f74a5` 那份的整目录拷贝**（vermagic 错配，一次启动 **95 条** `version magic` 拒载 ⇒ provider 模块缺 ⇒ `3d37000.gmu` 起不来 ⇒ msm 组件主驱动等不齐、无 card0），**与 chip id 无关**。修模块后**同一 boot.img（sha `b8bd34ab…` 未重打）2/2 正常**（card0+renderD128、DSI-1 connected/enabled 1904x3040、`gen80000`×3、`Loaded GMU firmware v5.1.25`、GPU devfreq 14 档 160 MHz–1.1 GHz）；对照 `…-replay.img`（5000）2/2 正常；**阴性对照 `out/boot-elden-736-dtsonly.img`**（DT 5000 + catalog 5001）= `Unknown GPU revision: 44050000`、`gen80000`=0 ⇒ DT 串与 catalog 必须成对（`adreno_device.c:142` 只从 DT 取号），交接计划的「单改 catalog / 单改 DT」结构性不可判。上游 v7.4-rc3 两侧都是 `0x44050001` ⇒ **采用 5001**，7.3.6 基线取 `chipid-44050001`（`a6726a2def8f`，三行）。`reports/gpu-chipid-recheck-20261129.md`、`PITFALLS #779`、`TASKS/NEXT.md` **T69**。
> ② **上游跟进（只读，无新动作）**：USTC 三箱 `--replies-only` **0 封**；stevia `!344` 最新 note 仍是我方 `2950878`（guidog 未再回）。battmgr v3 维持已投状态。
> **★ 2026-11-29 二轮并行（10:5x–11:3x CST，4 lane；父代理逐条复跑）**：
> ① **D10 通信（lane A，只读）**：窗口 `11-28T22:00Z→11-29T02:58Z` 两套邮箱**人类新信 0**、lore 8 线程**人类新回复 0**；我方 M2 两封 ping（`00:39:10Z`/`00:39:11Z`）**已进 lore 归档**（父代理本地 `t.mbox.gz` 复跑：24 封/2 封，末封即 ping）；真变化 = **hexagonrpc PR #31 首条人类评审**（`flamingradian` `11-28T16:55:55Z`，「别新建 file type，复用既有」）已由我方 `a23886a` 处置（父代理 `gh api` 复核：13 文件/7 提交/+1163−81）+ droidloom `#74`/`#75` 新建。**待用户裁决 1 项**：wayland-devel 那封仍 lore 404（订阅已确认）⇒ 等审核 or 以订阅者身份重发。`reports/comms-track-20261129-b.md`。
> ② **§7 M 系列（lane B，只备料）**：M2 两 ping 已发 ⇒ 等回信至 `12-09`；**A2 主体未被 M12 `be5e7367bceb` 覆盖**（五 hunk 零重叠，三树关键串 0），维护者最后发言 `10-23T13:57:29Z` = **36.5 天**；P3 三树 `dpu_crtc.c` 逐字节同（54528 B）未合入；**M3-DTS v11 现在不可发**（目录 0 个 patch，v10 才在飞 2.9 天）；**M6 `Cc: stable` 适用但不发 v4**（零代码改动、trailer 已在维护者手里）；**M3-6 WCN7861 建议明确关闭**（三面现查无消费者，重开条件已写）；M4-c 在审 **28.9 天**；**M3-6 WCN7861 已按用户 2026-11-29 裁决关闭**（重开条件 3 条在行内）。台账 D1–D5 已合并进 `TASKS/UPSTREAM.md` §7；`reports/upstream-m-series-advance-20261129.md`。
> ③ **T47 收口（lane C + 父代理加闸）**：`scripts/doctor/35-sysroot-lock.sh` 已接入 check-doctor（ALL+FAST+`--only 35`）；门首战果 = `sysroot-add.sh` 只 glob `*_arm64.deb` ⇒ **62 个 arch:all 漏锁**（真 bug，脚本已修）；lock 父代理补齐 **600→662**（`+62/−0`）；再加 **debs 完整度闸**（debs 只剩 25/662 ⇒ 死条目降级诚实 WARN，反向仍 FAIL）。`--only 35` = FAIL=0/WARN=3；全量门 FAIL=0/WARN=8。**需用户 2 条**：sysroot `chown -R`、`libhandy-1.pc` 缺件（重建）。`reports/t47-sysroot-lock-gate-20261129.md` §6。
> ④ **droidloom 52 余三件（lane D，主机侧）**：`audio/devices/gpu-server` 从 `build/droidloom-52-src` 重编 rc=0（16.83 s），sha `ccceb770…`/`669cdf25…`/`c17a5141…`、GLIBC `2.38/2.39/2.34`（≤2.41）、设备真机 `ldd` missing=0/0/0；四条本地补丁干跑**只碰 wayland**、三件零涉及 ⇒ **2026-11-29 用户裁决替换并已上机**（备份 `/root/droidloom-backup-20261129-2/`；三 unit active/NRestarts=0、cell `Android is ready`、adb 在线、5 min 无 warning）。`reports/droidloom-52-remainder-20261129.md`。

> **★ 2026-11-29 三轮（11:5x–12:2xCST，3 lane + 父代理设备侧；父代理逐条复核）**：
> ① **驱动上游化（lane E）**：`patches/upstream/` **100 目录 → 28 行总账**；真进 mainline 我方提交 **0**、进维护者树+next 1 组 3 枚（wl2868c）、在飞 **14 项**；门禁重跑 3 系列 **11/11 apply rc=0 / 0 ERROR / dt_binding_check ×2 / dtbs 0 诊断 ×2**；新缺口 **2**（`awinic,aw88461` 功放上游 404、`awinic,aw86937` 触觉三树 0）；**否证 3**（iris / GPU-A830 / SM8750 音频 machine driver 上游都不缺）；新发现 `m1-pas-dtbfw` 静默 32.6 天**无台账跟踪**（已并入 M2 行）。`reports/upstream-backlog-audit-20261129.md`。
> ② **phosh 手势/视觉（lane F）**：U3/U4/U6a 量化工具化（源码常量表 16 条 + 三档 scale 预期 + `scripts/phosh-gesture-metrics.sh` 15 键只读）；**phoc 交叉编基线 PASS**（aarch64 / GLIBC_2.38 / NEEDED 0 / 671304 B）+ U3/U4 补丁包（上游 `!828` 回移，`--fuzz=0` 干净 + 重编 PASS，sha `0b31b242…`）；**T28 P2 决策 = 开写**。`reports/phosh-gesture-visual-hostprep-20261129.md`。
> ③ **语音输入（lane G，新主题）**：上游 **stevia 0.59 已实现 speech input**（`pos-speech-input.c` + vosk `127.0.0.1:2700` + `pulsesrc`，父代理 curl 200 复核），本机 0.46 **0 命中**；droidloom 内 Gboard 语音不可行（headless IME）；临时链 `pw-record → whisper.cpp → wl-copy --paste-once + ydotool Ctrl+V` **中文已上屏**；whisper.cpp aarch64 2826744 B / GLIBC_2.38 / NEEDED 0。台账 **T58**。`reports/voice-input-feasibility-20261129.md`、`tools/voice-stt/`。
> ④ **limbus 安卓版（父代理设备侧）**：启动 0.1–0.2 s 被 **AppSealing 2.35.1.0 模拟器检测** kill（`E AppSealing: Kill Process [20059]`，`SIGNALED status=14`）；SDK 字符串 `Emulator_Detection`/`Emulator_ProductName`/`Emulator_Version`；本机血统 `aosp_cf_arm64_only_phone`（Cuttlefish 镜像 build 15885347），已排除 root/debuggable/goldfish 节点。台账 **T57**；G2 **C9** 吃进首条真实反作弊样本。`reports/limbus-appsealing-20261129.md`。

> **★ 2026-11-29 四轮（12:2x–12:4xCST，同步盘点 2 lane + 设备窗；父代理复核）**：
> ① **phosh 系上游同步盘点（lane H）**：上游 **phosh/phoc/stevia = v0.59.0**、**gmobile v0.7.5**，本地 0.46/0.3.1 ⇒ 落后 **14–16 tag ≈19.5 个月**；**吃 sid 包被硬断链**（`phosh 0.59 Breaks: gnome-settings-daemon(<<49)` vs trixie 48.1；`phoc 0.59` 要 wlroots 0.20 vs trixie 0.18.2）⇒ 只能自编交叉+divert/hold；补丁承接实测 = phosh 1/2 PASS、phoc 3/4 PASS（`syncobj` FAIL）、stevia 9 枚仅 2 PASS；**依赖实查 = phosh 0.59 要 `gnome-session-bin>=49` + `gnome-settings-daemon>=49`**（设备 48.0/48.1）⇒ 全对齐成本高、分层（phoc/stevia/gmobile）可行；**上游化进度实证 = 我方 phoc 提交已随 v0.59.0 发布**（`bb1f7465`，NEWS Contributors 有 Qianhui）；**反向纠正**：stevia 0.59 的 keypad `KEY_BACKSPACE` 字面量 bug **仍在**（`pos-keypad.c:109`）⇒ 够开上游 issue。台账 **T60**。
> ② **droidloom 上游同步（lane I）**：上游 **release 54**（`bb527c6f`，52→54 = 26 commit，**AOSP 基线零变化**）；本地 4 条补丁**零丢弃可承接**（全链 CHAIN-APPLY-OK +78/−5）；`#74/#75` 仍 open。**limbus 改动面更正**：改 `ro.product.*` **不需要重编 image** —— 只需 droidloomd `development.rs:2319`/`:2159` 两处 Rust（源码无 `aosp_cf` 运行时分支）。台账 **T59** + T57 行内更正。
> ③ **phoc U3/U4 设备窗（父代理）**：新件 `500e32cd…`（`791b562` edge-swipe + U3/U4 + 上游 `!828` 回移）**已在机**，桌面/cell/手势/传感器全绿；**真值采到** `WLR_RANDR_SCALE=3.000000`、面板 **165 Hz**、`auto-maximize=false`（偏离上游默认）、`close` 含 `XF86Back`；换算 = jump 下界 **48 设备px**、reject 72、step **3 px/步**、home bar 45、top bar 96、home-drag 912。**未取到 `pending_accept`**（注入命中 quick-settings 而非 OSK 把手）；工具事实 = phoc 无 `G_LOG_DOMAIN` ⇒ 必须 `G_MESSAGES_DEBUG=all`、日志进 journal 不带 `-t phoc`。所有系统改动已还原并复验。`reports/phoc-u3u4-device-window-20261129.md`。

> **★ 2026-11-28 晚轮（19:00–23:2x 收口，父代理实测核对）**：
> ① **T52 传感器结项**：mount matrix 终值 `diag(-1,1,-1)`（三轮目视联立：竖屏由 y、横屏由 x 决定）；平放 `AccelerometerTilt` = **face-up**；`iio-sensor-proxy 3.9-3elden`（0001 claim 竞态 + 0002 ALS deadband + 0003 平滑）⇒ 背光写入 **0 次/90 s**、`ambient-enabled` 已回 true。
> ② **T53 phosh 重 claim 结项**：`0002` = `g_bus_watch_name` + 1 s×5 重试 + 每次显式 `Properties.Get`（绕开 `GDBusProxy` 缓存）；判据 = 只 `restart iio-sensor-proxy` 不重启会话 ⇒ 2 s 内 `Claimed accelerometer`、`ClaimAccelerometer` 15→16、phosh PID 不变。divert+hold 在位，`/usr/libexec/phosh` sha `9c01c259…ebeb80`。上游 `main` 端口已编译过 714 步，MR 前仍需回归。
> ③ **T47 sysroot 三步机械化**：`rootfs/sysroot-trixie.pkgs`（72 项）+ `scripts/sysroot-add.sh`（零 root，冷启 2m11s / 662 包）+ `rootfs/sysroot-trixie.lock`（600 条，`--check` 双向）。端到端 = 新 sysroot 全新 build dir 交叉编 phoc，`NEEDED` 逐项一致。
> ④ **T49 OSK Keypad 回程**：补丁 0003（布局菜单在 NUMBER/DIGITS/PIN/PHONE 下多一项 `Keypad`）已装，sha `361e393b…de71d`，`ime-single-stack.sh` C1–C9 全绿；**残留 = 真手指点一次的验收 + `po/zh_CN` 标签**。
> ⑤ **T50 第一动作完成**：droidloom 升 image `0.1.0-52` ⇒ `#763`（号段框逐键丢字）复判**已修**（`138 0013 8000` 11 位全落 + Settings 对照）；升级抹本地 patch 的坑已修（`droidloomd` 从 `source-52` 重打重编，sha `de0f1dca…6501`，`PITFALLS #768`）。
> ⑥ **T43/T46**：T38 数字键盘缓解补丁 0002 已装（`7d5f4303…`，单次手指点号段框即出数字键盘）；`droidloom-cell.desktop` 修好 `restart greetd` 后不自启（真重启验过、cell ready）。
> ⑦ **设备现态（本轮 ssh 实测）**：`uname` = `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`，`boot_b` = **vk197**（`6341a981…`，`versions/vk-registry.tsv` 已记账），`qbootctl` `_b` 全 1；`/dev/video*` 19、`lsmod` 51、`/` 25 G/190 G、`fastrpc-adsp`+`cdsp` 均在；`Waydroid is not initialized`。⇒ `DEVICE/README.md` §1.1 旧「现态 = vk192」已按本条改写（同轮）。

> **★ 2026-11-28 09:3x CST（T32 层次结论 + D13 手势放宽 + T33 gmobile 素材 + 默认 IME 回退）**：
> ① **T32 收口**：droidloom 里「软键盘不出」在**宿主投影层**——图形 Android IME（Trime/Fossify 都复现）在 cell 内 `mInputShown=true`/`mImeWindowVis=3`、`adb screencap` 能看到键盘，但宿主 `grim` 无键盘（架构 `docs/architecture.md:419`「headless input method never shows a window」）。**`default_input_method` 已回退 `com.android.droidloom.ime/.HostInputMethod`**（宿主 phosh OSK，用户真机确认可输入）；~~残留 = 宿主 OSK 无中文~~ **已解决（2026-11-28 09:5x，见下 ⑤：宿主 OSK 的 RIME completer 桥接）** / 让图形 IME 可见需上游特性（droidloom #69）。**T30 的验收是假绿**（`adb screencap` 判据）。`reports/trime-droidloom-keyboard-20261128.md`、`PITFALLS #753`。
> ② **D13 落地**：lisgd 加 `-r 45` + 按分类链绑 `DU/DLUR/LR/ULDR`（左）/`DU/UD/URDL/RL/DRUL`（右）；`tools/uinput-touch` 新增 `hold-arc`。上机验收：左弧 44.7° / 右弧 315.1° / 原死区 20.8° 均触发并关窗，中部竖划不误触，水平 90° 无回归；`deploy --check` MISS=0、`verify --offline` FAIL=0、镜像门 35 对/0 漂移。残留 = lisgd 不 `EVIOCGRAB` ⇒ Firefox 误滚动，吞事件路线待裁。`reports/d13-gesture-leniency-20261128.md`。
> ③ **T33 素材**：gmobile 条目键 = DT compatible **`lenovo,elden`**（`lenovo,elden.json`），只能重编 `libgmobile`/上游 MR；几何 = 1904×3040、8.8" 16:10、无挖孔、原厂有硬件圆角（`vendor.display.enable_rounded_corner=1`），~~唯一缺值 = 圆角半径（测量协议 + 候选带 96–136 px）~~ **作废（2026-11-28 09:5x）**：半径 = 原厂 persist dump 实测 **80 px**，`!131` 已提、本机 T34 已装（`border-radius=80`）。草稿 JSON + 构建步骤 + 验收 5 条：`reports/gmobile-panel-entry-prep-20261128.md`。
> ④ **D10 增量**：**Dmitry Baryshkov 给 M6 DSI-PHY v3 `Reviewed-by`**（11-27T22:26+0200）；其余面零新回复（PR #31 / droidloom #48/#65 无变化）。`reports/comms-track-20261128.md` 末节。
> ⑤ **用户裁决后追加（2026-11-28 09:5x）**：① **中文输入已闭环（自研路线）** —— 宿主 `phosh-osk-stub` 的 RIME completer 经 droidloom text-input 桥把中文 commit 进 Android，实测「关于提取」入框（`reports/trime-droidloom-keyboard-20261128.md` §4.1）；② **droidloom issue #69** 已提（图形 IME 不投影到宿主，请求文档化 + 评估支持，<https://github.com/denialwm/droidloom/issues/69>）；③ **gmobile MR !131** 已提（`lenovo,elden.json`，`corner-radii=[80,80,80,80]`，半径取自原厂 Android persist dump，<https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131>）；④ **phoc #125** 已回证据帖（lisgd 不吞事件的实测边界 + phoc 内实现提议，note `2948914`）。台账 `reports/upstream-userland-20261128.md`。
> ⑥ **本轮的未做项已登记待办**（2026-11-28 收尾）：**T34** 本机编 `libgmobile` 带条目并验收顶栏内缩（需先备 sysroot）、**T35** phoc 边缘侧滑返回上游 MR（等 #125 定形状；含「封装 + 逐级返回意图」设计目标）、**T36** D13 人手验收 3 项、**T37** 三处上游线程跟进（gmobile !131 / droidloom #69 / phoc #125）、**T38** 小红书数字键盘输入一个数字即自隐且再唤不出（已复现，待单变量分离）。
> ⑦ **用户真机复验（10:0x）**：PiliPlus/Firefox 上**弧度正常**；但边缘滑动仍透传给应用 ⇒ 归入 T35。新 bug 证据 = `reports/droidloom-osk-keypad-hide-20261128.md`（含 3 张截图）。

> **★ 2026-11-28 早轮（无人值守：上游机械对账 + phosh 两条调研）**：
> ① **iris v4l2-compliance 系列对账（结论更正）**：v1 **已于 2026-11-27T15:20Z 外发 4 封**（lore 线程 4 封实证；INDEX 旧文「草稿未发」作废），**Bryan O'Donoghue 16:04Z 在 1/3 回帖要 `Fixes:` + `Cc: stable`**。对 mainline（v7.4-rc3）机械核对：**1/3 = 已合入主线的重复**（`1facae9bc3c1`，Vishnu Reddy 2026-09-29，同一行同一改法）、**3/3 = 被主线 `iris_vdec_s_fmt()` 无条件 seed `inst->crop` 取代**（`:271-274`/`:309-312`）、**只 2/3（colorspace 默认）仍成立** ⇒ v2 单贴已备（rebase v7.4-rc3，`Fixes: b530b95de22c` + `Cc: stable`，checkpatch 0E/0W/0C、模块编过、`git send-email --dry-run` OK），**2026-11-28 08:37 CST 用户登录后已实发（`Result: 250`，MID `<20261128003737.1300698-1-…>`；lore `/linux-media/` 线程 6 封、HTTP 200 / 15 377 B、Subject 未改写；`patches/upstream/v4l2-compliance-iris-20261127/SENT.md`）**，等 review。全账 `reports/v4l2-compliance-v2-20261128.md`。
> ② **Q36 残留对账**：INDEX 旧文记的「Moonlight 判据未验 / Tested-by 未发」**两项都已完成**（硬解日志 `out/iris-backport-1222157/moonlight-hwdecode-20261127.log` 的 `hevc_v4l2m2m`@`/dev/video17`；Tested-by v2 已于 11-27T15:26Z 发并进 lore，`patches/upstream/v4l2-compliance-iris-20261127/SENT.md` 同型账）；仅剩「上游合入后撤 backport」。
> ③ **T28/T29 主机侧产出**（用户 11-27 深夜点名的明早待办）：phosh 输入法弹窗上游调研 + phosh 手势/视觉上游评估（报告落 `reports/`，手感/观感项标注「需设备窗 + 人目视」）。

> **📚 2026-11-25 傍晚 → 2026-11-27 深夜的 §0 轮次块（45,273 B）已逐字下沉** → `archive/topics/INDEX-§0-沿革-20261127-28.md`（原文未改一字；下表按日给**代表指针**，块内全部 `reports/…` / `PITFALLS #…` 指针在归档原文里）：

| 日期（CST） | 一句话 | 代表指针 |
|---|---|---|
| 11-27 深夜 | Q36 硬解打通（H.264/HEVC 与软解 90/90 帧一致）+ T26 收口 + droidloom T2 3/4 + T5 Trime 默认 IME | `reports/iris-backport-1222157-20261127.md` |
| 11-27 晚 · 黄昏 · 午间 · 续轮 ×3 | vk196 持久化 + Coresight 已投；能力集合；四 lane 收口 + 门禁加固；脚本引用面 T14/T16；§4.0 叙事下沉 | `reports/upstream-coresight-fixes-20261127.md` · `DEVICE/CAPABILITIES.md` · `reports/arch-audit-20261127.md` · `reports/scripts-ref-audit-20261127.md` · `reports/tasks-next-sink-20261127.md` |
| 11-27 收口 · 06:0x · 20:1x 现态 | 传感器在主线 Linux 可用 + 开机自生效 + 可写 overlay；`#692` 后续① 收口；换核后 fastrpc 缺失现态 | `reports/sensors-ssc-restored-20261127.md` · `reports/sensors-adsp-pd-pdr-20261127.md` · `PITFALLS #738`–`#741` |
| 11-26 23:1x · 22:2x · 夜 2 · 21:4x · 晚 · 午后 · 晨 | `#692` 假说 A 否证（ADSP `remoteproc stop` ⇒ 整机复位，内核侧止损）；整理轮审计 + 6 处门禁加固；入口面 314.5→169.2 KB；droidloom 可用化；上游两件投出；四 lane 只读 | `PITFALLS #737` · `reports/droidloom-cell-network-20261126.md` · `reports/fs-dedup-20261127.md` · `reports/droidloom-upstream-lane-20261126.md` · `reports/gunyah-lane-20261126.md` |
| 11-25 夜 2 · 夜 · 傍晚 · 同晚 | 四项点名调查；板 DTS v8 已投 + WARN 6→3 + 日常线重新可编；dwc3 v15 已投 + M12 结项；Venkat v2 实测通过 | `reports/mobian-phosh-upstream-20261125.md` · `reports/warn-remediation-20261125.md` · `reports/dup-check-20261125.md` · `reports/m12-upstream-test-20261125.md` |

> **📚 更早的 §0 块**（2026-11-18 → 2026-11-25 上午，共 27 块）逐字下沉 → `archive/topics/INDEX-§0-沿革-20261118-25.md`；
> 本页只留**最近 3 天**的结论块（2026-11-26 整理轮审计 A18 + `.pi/plans/2026-11-27-文档精简拆分归档.md` B1 已执行）。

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
