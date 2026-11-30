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


---

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-11-30 21:5x CST（T81 部署 `put` 四处切完结项 MISS=0；T29 U3/U4 坡值收口；`stevia!344` closed + `phosh!2005` 补 Assisted-by；fd.o #343 实质回复已投出；dwc3 v17 已投）｜2026-11-30 16:1x CST（T79 上游风格整改落地：语境提取 167 MR/273 note ⇒ 技能 `upstream-pr-etiquette` + `scripts/upstream-context-mining.py`；4 个在跑 MR 审计草案；`phosh!2013` 功能改走 p-m-s 落点 issue 草稿。T80 设备自动化：盘点报告 + `scripts/device-ctl`（selftest 8/8、实机 `ps`/`grab` 通））｜2026-11-30 12:2x CST（父代理：① 语音桥 whisper 线程 4→8 上机 6.4 s→3.5 s，`PITFALLS #795`；② G1 计数经 doc-audit 对齐后为 **36/38**，PMTU 从 `G1-35` 拆出为 `G1-39`；③ `reports/` 894 篇/孤儿 0、镜像门 34/1/0 现查）（父代理 ssh 逐件实测：**在机 = vk199 = 7.3.6 + Adreno 830v1（chip id `0x44050001`）**（`boot_b` 自签件 sha `f2e66809…3b04`（`sha256sum /dev/disk/by-partlabel/boot_b` 现测）、`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`、`--failed`=0、phoc 在、`Vulkan device: Adreno (TM) 830v1`、remoteproc 2+fastrpc 3+声卡 2、adb 在线）；账 = `reports/vk199-5001-persist-20261129.md`、`versions/vk-registry.tsv` vk199 行｜同日 20:2x 时在机曾是 vk198（`g563bea0f74a5`）、07:0x 时 vk197（`6341a981…`）；当天 19:00–22:3x 七件收口（T43/T46/T47/T49/T50/T52/T53）已入账；G2 主路线 = droidloom，Waydroid 未初始化）｜**2026-11-30 06:2x** 同日两件已在机：应用网格长按菜单＝`Mark/Unmark as Mobile Friendly` + `卸载`（D25，卸载兜底走本地 helper；验证=屏幕级 + `force-adaptive` 加/删各一次）、边缘侧滑返回跟随屏幕旋转（D13，`transform=90` 下视觉左边缘内滑 ⇒ 物理 B+DU ⇒ 窗口关闭）；在机状态未变（vk199、`--failed`=0、`dpkg -l ^ii`=1657）｜**2026-11-30 09:1x（父代理实测，核对日期以此为准）** ① **PiliPlus/Bettbox 打不开已修**：根因 = 昨夜 a830 自编 Mesa 砍了 EGL 平台（`platforms=['wayland']`+`gbm=disabled`+`glx=disabled`，桌面走 surfaceless 所以假绿），重编并**成对**装 `libgallium 8c22510e…`+`libEGL_mesa.so.0.0.0 d662155f…`（`apt-mark hold libegl-mesa0`）⇒ `eglInitialize=1`、两应用起窗（grim 截图留档）；`PITFALLS #786`。② **顺带**：自编 phoc 0.59 的 Xwayland 路径被编成构建目录且设备没装 `xwayland` ⇒ 无 X11；已装包 + 软链规避，**会话重启后实测通过**（`xdpyinfo` = X.Org 24.1.6 / `/tmp/.X11-unix/X0` / lazy 起停 / PiliPlus 回归正常），正解 = `T72`；`PITFALLS #787`。⑥ **T29 收口**：`pending_accept` 拐点 = 16 逻辑 px = 48 设备 px（折叠/展开各一遍，U3 补偿已在机验证）；**T58 语音链无人 E2E PASS**（设备本地 STT 6.3 s / 传输 5.6 s / 注入 0.7 s，静音门 exit 2）；**D18 键盘设置 GUI v1 上机**（selftest 15/15），并查出「震动不生效 = `aw86927-haptics` 无 udev 规则」「按键音不响 = 缺 `button-pressed.oga`」两条缺口（修复 lane 在跑）。⑦ **Mobian 分支已推**：salsa fork `xuqianhui/qcom-linux` 新增 `mobian-sm8750-7.2`（`48bccc69`，基线上游 `v7.2.15`，184 文件/+41197−719）+ issue #61 已追问形态；**语音三件**：幻觉三道闸（设备 sha `f42479f3…`，五档判据）、OSK 语音键桥协议级 PASS（Stevia 客户端收到 text；文本仅 completion 模式提交）、PITFALLS #792/#793。⑧ **dwc3 v17 已投**（`2026-11-30T01:26Z`，4 封 250，cover `<20261130012603.189458-1>`，lore 三列表 12/12 命中）。③ **D25 收口**（卸载真删 = 用户实测 zutty，`^ii` 1657→1656）+ 标记项上游 **phosh !2013**（pipeline 18/18 绿）。④ `T36` 三件之「真人横竖屏手感」已过，余 OSK/全屏视频两项待目视。⑤ droidloom 横竖屏根因已锁（`denial.rs` 把 Android 合成空间钉死在首帧 configure，而 SF 跟最新 configure ⇒ 各轴非等比拉伸；已开窗口也不重配）⇒ 上游 issue **denialwm/droidloom#79** 已发，本机补丁立项 `T73`；`PITFALLS #788`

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

> **★★ 2026-11-27 深夜轮（Q36 硬件解码打通 + T26 收口 + droidloom T2 3/4 + T5 IME 持久性；上机）**：
> ① **Q36 已解** —— backport 上游 patchwork **1222157**（Neil Armstrong，11 贴，未合入）到日常树（`patch -p1 --fuzz=3`；我方树老 6 周，`git apply` 从 03 起失败；唯一缺符号 `iris_vb2_signal_eos()` 本地补 4 行），
> **只重编 `qcom-iris.ko`、不换内核不改 DT** ⇒ H.264 `frame=90` / HEVC `frame=90`、无 `decode error`、**framemd5 与软解逐帧 90/90 零不一致**。
> **根因表述更正**：`:393` 少判 `PSC_LAST` **不是修复点**（backport 后该行未变），真修复 = 系列 09/10 的 `early_capture`/`drc_unsignalled` 分支（零尺寸 `PSC_LAST` 走重入队，不置 ERROR）。
> ② **T26 收口，真因是我方自己** —— `/etc/modprobe.d/elden-blacklist-iris.conf`（`blacklist qcom-iris` 实验保险丝）⇒ alias/udev/kmod 全正常但被静默跳过；改名 `.disabled` 后 `udevadm trigger` 即加载，**冷启实测自动加载 + `/dev/video17` 权限变 `crw-rw----+`（uaccess ACL，普通用户可直用）**；未用 `modules-load.d`。
> ③ **T2 本地 patch 3/4 落地（上机验收全绿）** —— 002 去 `--forward-signals` + 003 宿主 resolver 进 lease + 004 `runuser` 路径，承接二进制是 **`droidloomd`**（只换 `droidloom-supervisor` 不生效）；判据 = cell `Android is ready`、删 `/usr/local/bin/unshare` 后仍起、cell `DnsAddresses` 前两条 = 宿主 resolver 且 `dl_dns_redirect` = 0 + cell 内 `ping www.ustc.edu.cn` 直通。**残留 = 001 `WifiProvisioning` 自愈**（属 Android systemui，要跑包构建器，>1 GiB 下载红线 ⇒ 待裁决）。T4（DNS 重定向持久化）随之作废。
> ④ **T5/T30 已闭合 —— Trime = 默认中文输入法（2026-11-27 深夜，纯 adb 无人值守）**：`default_input_method` = `com.osfans.trime/.ime.core.TrimeInputMethodService`；librime 自部署 `3 success, 0 failure`；软键盘「朙月拼音」点 `nihao` → 候选首项**「你好」**入框（`uiautomator dump` 读回）。**根因更正**：`Skip starting rime: storage not available` **不是缺 SAF 目录**，Step1 默认 app-specific storage 即可，真因 = 向导没走完 ⇒ rime 不启动。残留 = 整机重启后默认 IME 未本轮复核。报告 `reports/droidloom-trime-default-20261127.md`。
> ⑤ **外发已发并报备**：droidloom issue #48 补充复现数据 <https://github.com/denialwm/droidloom/issues/48#issuecomment-7221182777>（正文 sha `7d621ce4…`，已隐去宿主 IP/校名/校内 DNS，`SENT.md` 记账）。
> ⑥ **v4l2-compliance driver-quality 系列**（2026-11-28 更正：**v1 已发**，11-27T15:20Z 4 封 lore 归档；Bryan 在 1/3 回帖要 `Fixes:`+`Cc: stable` ⇒ 对 mainline 对账后 **只留 colorspace 1 贴做 v2**（1/3 重复 `1facae9bc3c1`、3/3 被主线 s_fmt 重写取代），v2 待发（keyring 锁），账 `reports/v4l2-compliance-v2-20261128.md`）。历史：v1 三贴落地后 `v4l2-compliance -d /dev/video17` **39过/9败 → 47过/1败**（bus_info 前缀 / colorspace 默认 / crop-compose seed；REQBUFS 由 backport 副产物修好）；残留 1 = `MIN_BUFFERS_FOR_CAPTURE` 在 SUBSCRIBE_EVENT 子测试找不到（控件其实已在，需细定位，未臆造补丁）。解码无回归（framemd5 0 mismatch）。产物 `patches/upstream/v4l2-compliance-iris-20261127/`（含 REPORT.md、SEND.sh dry-run）。
> 产物 = `out/iris-backport-1222157/`（ko sha `9b815bc359012c1b…`）+ 组合补丁 `patches/backport-iris-drc-1222157/`；全账 `reports/iris-backport-1222157-20261127.md`。~~残留：Moonlight 判据未验、给 Neil 的 `Tested-by:` 未发~~ **（2026-11-28 更正：两项均已完成，见本页顶栏 ②）**；仅剩「上游合入后撤 backport」。

> **★ 2026-11-27 晚轮（vk196 持久化部署 + `reboot2` 退役 + Coresight 两处上游缺陷已投）**：
> ① `boot_b` **首次写盘** = vk196（payload 与已验收 vk195 **逐字节同**：`Image.gz 9728a751…`/DTB `ce27003e…`/img `d702a93f…`；
> 差别只在两枚 coresight 模块带 `of:`/`amba:` alias），重启后 `uname` 命中、`qbootctl` `_b succ=1`、AMBA 未绑定 0、显示/WiFi/音频/相机/输入/ADSP+CDSP/TRNG 全绿；
> **撤掉 `/etc/modules-load.d/elden-coresight.conf` 后仍自动加载**（证明 alias 生效）。
> ② `reboot2` 真件留档 + PATH 换拒绝壳（`scripts/retire-reboot2.sh`，幂等；rootfs 重建后须重跑），`PITFALLS #749`。
> ③ 上游 v1 已投两系列各 3×250：`coresight: ctcu/tpda add missing MODULE_DEVICE_TABLE`（`<20261127113137.931578-1-…>`）、
> `arm64: dts: qcom: sm8750: TNOC periphid` + binding（`<20261127113158.932414-1-…>`）。全账 `reports/upstream-coresight-fixes-20261127.md`。

> **★ 2026-11-27 黄昏轮（能力集合补完 + 串口双读者修复）**：两 lane 只读审计（驱动/DT 面 + 固件面）合成 **`DEVICE/CAPABILITIES.md`**：
> 31 个硬件块 × 五桶（①无驱动 4 ②有驱动未部署 7 ③未模块化 2 ④未上游化 8 类 ⑤已达成 17）；固件 **27/27 在位**、linux-firmware 逐字覆盖 **5/27**、**3 块 16 件不可分发**（WCN7861/触屏/awinic ACF）。
> 纠了 11-27 前序审计 **5 条错**（相机其实常驻 17 video；st21nfca 驱动在树只缺 CONFIG；`aw99706`/`ptn3222` 已在 torvalds master；iris 判据要改；GMU 差异方向反了）。
> 同时修掉一个真缺陷：`/dev/ttyGS0` 上 init 的 `respawn` root shell 与 systemd `serial-getty` **两个读者抢输入**（命令忽执行忽被当用户名）⇒ `respawn` 限定 RAM 根/legacy、`serial-run.sh` 走 `/dev/ttyACM1`、设备侧活体清理，`PITFALLS #746`。
> 复现入口 = `scripts/capability-audit.sh`（CONFIG/绑定/固件三段，只读）。全账 `reports/hw-capability-{drivers,firmware}-20261127.md`。


> **★ 2026-11-27 续轮 #5（D6③ 第一批：§4.0 叙事下沉）**：`TASKS/NEXT.md` **28,906 → 21,107 B（−7,799 B / −27%）**，6 个早于 11-26 的 `★` 过程叙事块逐字搬
> `TASKS/sessions/2026-11-27-TASKS-4-久积叙事下沉.md`，原位留一行指针。父代理复核 = 6/6 块在旧文里连续子串、新文逐行不再出现；维度表 24 行与 `T 行 17` 逐字节未动；
> `§4.1 之后` 段 md5 两版相同。残留 = `TASKS/GAPS.md`（§5）与 `TASKS/UPSTREAM.md`（§7，9 个块）同范式下沉。全账 `reports/tasks-next-sink-20261127.md`。

> **★ 2026-11-27 续轮 #4（脚本引用面 T14+T16 收口；零设备）**：T16 把 62 条误分类全部重判 —— **① 退役 37**（脚本头 `RETIRED 2026-11-27：<原因/替代件/可复核报告>`，不删文件）+ **② 补指针 25**
> （`RESOURCES/README.md` §5 新增 25 行、新立 4 个面）；**父代理独立复算：`scripts/` 零引用脚本 = 0**，抽查 4 条退役理由的可复核报告全部存在且真提到该脚本。
> 至此 `scripts/` 363 个入口：活面文档命中 193+、其余全部有「退役头注」或「角度指针」两种落点之一，不再有「只能靠生成索引找到」的哑件。全账 `reports/scripts-ref-audit-t16-20261127.md`。

> **★ 2026-11-27 续轮（T14 脚本引用面前半段 + 父代理降档；零设备）**：按 A7 口径复算 —— `scripts/` **363** 入口、14 份活面文档命中 **193（53.5%）**；
> **审计的「7 条死引用」经父代理逐个 `test -f` 复核 = 5 条误报**（`archive/…-retired-scripts/`、`env-pass/scripts/` 的尾部 `scripts/` 被正则当仓根，文件都在盘），
> 另更正一条与盘上事实相反的旧错述（「q28 取证脚本本机已无」）。落地 = `RESOURCES/README.md` **§5 脚本角度指针 49 行** + 3 个一次性件 `RETIRED` 头注（不删文件）+ 死引用归零。
> **降档依据（反例）**：131 条「保持私有」里只有 **69** 条真有非注释调用点（10 条仅被注释提到、**52 条零引用**）⇒ T14 判「部分完成」，残留登记 **T16（62 条重判）**。
> 全账 `reports/scripts-ref-audit-20261127.md`（含父代理复核节与复现命令）。同轮 D10 复扫：人 0 / 机器人 0；PR #31 CI 仍 `action_required`（窗口内连新 run 都没有，我方无 push 权限点不了 Approve）。

> **★★ 2026-11-27 午间轮（四 lane 收口 + 文档核实 + 判据门加固，**零设备接触**）**
> **设备离线**：`adb devices` 只有 `10AF5J0FHQ0039G`（vivo V2454A）、`fastboot devices` 只有 `MDX5T20730009849`（P40pro），U2 `HA2EXB0E` 无 ssh ⇒ 本轮全主机侧。
> ① **文档核实**（父代理逐条重跑，不采信文档自述）：T11 其实早已由 `ca787f3f` 落地（INDEX 122 744 → 44 416 B）、T10 数字由 158/694 更正为 **165/706**、
> 审计 A11 的 24 个 `.pi/agents/*.bak-alias-1112` 已不在盘 ⇒ **A11 结项**、审计 A7（scripts 孤儿 ~166 + 死引用 7）此前漏进台账 ⇒ 新开 **T14**；全部落 `reports/arch-audit-20261127.md` 新 §7。
> ② **T9 用户态镜像门交付**：`scripts/check-userland-mirror.sh`（三态 + `--selftest`）+ doctor **§32** 接 `verify.sh --offline`；
> 现查 同 sha 配对 **20** ｜ 白名单漂移 **14 对 = 13 组** ｜ 未登记漂移 **0** ｜ 设备专有件 78（父代理自行 sha256 复算一致）。残留 = 13 组「谁是权威」需用户裁定
> （反直觉三条：`init`/`time-sync.sh`/`net-up.sh` 是 **`files/`（设备快照）更新**）。`reports/userland-mirror-gate-20261127.md`。
> ③ **T10 收口 710/710**，但过程抓到**假绿**：子代理把 165 行写成同一句模板用途（字数够、零信息）⇒ 父代理加固判据（空句黑名单 + 同句复用 >3 次作废 +
> 行点名 >4 个报告需另附 ≥40 字说明 + 路径 token 正则收紧），重扫露出 32 篇后逐篇改用报告自身 H1 标题 ⇒ `--check` rc=0 / `--selftest` 15 条断言。
> 教训入库 `PITFALLS #745`。索引 10 篇在 `TASKS/sessions/2026-11-27-reports索引-*.md`。
> ④ **D10 复扫（窗口 11-27T01:10Z→03:2xZ）**：人类 **0** / 机器人 **0** / 我方新增欠账 **0**；四个在飞系列**内容级全未进树**（next-20261126 `a9c48428cbd8`、torvalds 7.4.0-rc4）；
> `hexagonrpc` PR #31 = OPEN / `MERGEABLE`+`UNSTABLE`、+1279−81/17 文件/6 提交、reviews 0/comments 0、**`Build+test` 5 次全 `action_required`**（首次贡献待维护者批准，非我方问题）。全账 `reports/comm-triage-20261127-b.md`。
> ⑤ **D24 第二轮（主机侧）**：上游 open **33**、fork **29**（2026-11-27 窗口；11-28 复查为 **32**，`reports/droidloom-fork-survey-20261128.md`）；四条缺陷只有 1 条被既有 issue 覆盖（`#48`）；**「宿主缺 `denial_text_input_panel_manager_v1`」被否证**（上游用普通 `zwp_text_input_v3`）⇒ 改 T3 判据；
> 裁决 = **不整包跟 fork，只 cherry-pick 4 条 patch**（`patches/local/`）+ **先把 49 升到上游 51 再判 IME**（`4df8af9`）。`reports/droidloom-upstream-cluster-20261127.md`。
> ⑥ 收尾门：`check-doctor` **FAIL=0 / WARN=3**（三条 C 类存量：源树不可核 67 行、账本登记例外、身份表降级一致）；`docs-health` **0/0/0**；
> `check-progress-counts` **G1 36/37 · G2 10/13**；~~`reports-orphan-check --check` rc=0（710/710）~~ / ~~2026-11-28 复跑 rc=1（TOTAL 756–757、孤儿 12–13，已登记 T39）~~ ⇒ **现态（2026-11-29 复跑）= rc=0 / TOTAL 782 / 孤儿 0**（T39 已收口，判据统一进 doctor §33）；`git fsck` rc=0。

> **⚠ 2026-11-27 20:1x 现态**：设备被换到内核 `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`（`build/daily` 直出）后 **`/dev/fastrpc-adsp` 不存在**
> （该 DTB 缺 adsp fastrpc 的 `qcom,non-secure-domain` = G1-34 的已知回归形态）⇒ **传感器当前不起**；`elden-sensorspd` 已改 oneshot + 有界等待，
> 不再重启循环（`NRestarts=0`、`Result=success`）。换回带该节点的内核即自动恢复，无需手工。详见 `reports/sensors-ssc-persistent-20261127.md` 修订节。
> **★★ 2026-11-27（收口）：主线 Linux 上传感器已`可用`** —— `HasAccelerometer/HasAmbientLight/HasProximity` 三 **true**、
> `ssccli --sensor accelerometer` 连续出值（X≈-1.17 Y≈-0.66 Z≈9.55 m/s²）。全账 = `reports/sensors-ssc-restored-20261127.md`
> （真因链：droid-juicer 配置 0 字节占位 + `hexagonrpcd` 的 `-R` 布局不匹配 ⇒ DSP 断言 ⇒ 本板整机复位；换真 vendor 配置 + 扁平 `-R` 树 + udev/代理接线即恢复。新 `PITFALLS #741`）。
> **已做到开机自动生效**：`elden-sensorspd.service`（`/usr/local/bin/hexagonrpcd-patched` + 扁平 `-R` 树）+ `iio-sensor-proxy` enabled，
> 真重启后三属性仍 true、`ssccli` 连续出值。已知残留：attach 末尾一次 `free(): invalid next size`（systemd 自动重拉，不影响出数），
> 那个堆损坏**已由 ASan 定位并修好**（`#742`：`apps_std_procs[]` 按方法号当索引，我们的 34/35/36 占了 32/33/34 + `n_procs` 57 ⇒ 越界），
> 设备现态 `NRestarts=0`、三属性仍 true。剩唯一功能缺口 = **真写后端**（registry 持久化）。
> 全账 = `reports/sensors-ssc-persistent-20261127.md` + `reports/hexagonrpcd-heap-oob-20261127.md`。
> **可写 overlay（registry 持久化）已交付**：`-O /var/lib/hexagonrpc` + copy-up + 真 fwrite/frename/fsync；
> 设备实测 overlay 里出现真写入（`cam_registry_dump.txt` 18.6 KB / `fstempfile` 14.3 KB / `sns_reg_version` 9 B），
> 传感器三属性仍 true、`NRestarts=0`。关键坑两条 = `fwrite` 的 `in sequence<byte>` size word 别重复计入 def、签名不匹配不要 abort 监听。
> 全账 = `reports/hexagonrpcd-writable-overlay-20261127.md` + `patches/userland/hexagonrpc-write-20261127/0002-writable-overlay.patch`。

> **🆕 2026-11-27 06:0x（无人值守轮：`#692` 后续① 收口 + D10 复扫 + ABL logfs 判据纠偏）**：
> ① **「补齐 ADSP 的 PD 依赖」被否证（不做）**：主线 PDR + in-kernel pd-mapper 齐全（`qcom_pd_mapper.c:665` 把 `qcom,sm8750`
> 映射到 `sm8550_domains`），**本机实测** `PDR: Indication received from msm/adsp/audio_pd|charger_pd`（UP）、`q6apm` 已绑、声卡 `card0` 在
> ⇒ PD 链路四件齐全；而主线 PDR **没有「关 PD」接口**、`qcom_pas_stop()` 不碰 PD，pd-mapper 注销发生在 stop **之后**；
> **同 SoC 反例**（Xiaomi Pad 8 Pro / `piano`，mainline 7.2.10）= `remoteproc0 stop→start` 与 ADSP SSR 都不复位整机 ⇒ 本机复位归**板级 PMIC/AOP/TZ**
> （他方 issue 已由父代理读原文核）。全账 = `reports/sensors-adsp-pd-pdr-20261127.md`（lane 调研 + 父代理逐条重跑）；T6 已改写。
> ①c **`#692` 真根因落到用户态（上游 issue #29 同源）**：sensors PD attach 时要写 `/persist/sensors/registry/**`，
> hexagonrpcd（主线和在机包）**一律拒绝写**、且 listener 输入缓冲只有 256 B ⇒ DSP 断言 `sns_registry`；
> 同族机器 X1P42100 只掉 ADSP（rproc SSR），我们板子**静默硬复位整机** ⇒ 又一条板级复位策略的独立佐证。
> 最小补丁草稿已落 `patches/userland/hexagonrpc-write-20261127/`（v0.5.0 +87 行，本机 `meson test` 3/3 OK，**未上机**）；
> 新待办 **T13** = 交叉编译 + 上机三态判据（预期一次整机复位）。全账 = `reports/hexagonrpc-upstream-registry-write-20261127.md`。
> 顺带纠正：设备上是 **`hexagonrpcd 0.3.2-2`**（非文档所写 0.4.0），`/usr/bin/hexagonrpcd` 是 Debian shell wrapper，**无参调用自动补 `-s`**。
> ② **ABL logfs 判据纠偏（新 `PITFALLS #738`）**：本机 `UEFILOG1.TXT` 目录项 size = **65536（只留最近一次启动）**，
> `reports/uefi-observability-pivot-20261101.md` 的「10 段环形可回溯」在本机现态**不成立**（9 段是陈旧 `_a` 残留）；
> 且 23:11 那次（= #692 最后复位的回落启动）ABL 记的 `Reset by PSHOLD / Hard Reset` 与正常重启同款 ⇒ **该字段不能判根因**（#184/#182）。
> 证据 = `reports/artifacts/sensors-692-logfs-20261127/`（logfs 8 MiB + 只读采集）。
> ①f **★换上真 vendor 配置后 `-s` 不再复位整机**（trial6，2026-11-27）：官方 ROM `super_1..8` 按 `rawprogram*.xml` 的 start_sector
> 稀疏拼回 22 GB → `lpunpack -p vendor_a` → `debugfs rdump /etc/sensors`（`out/vendor-extract-20261127/`，本地不入库）；
> 真 `config/`（139 json）+ 真 `sns_reg.conf` + 扁平 `-R` 树 ⇒ **0 条 `PDM crash`、ADSP 一直 running**。
> 残余：①真写后端（`hexagonfs_mapped` 只读，现在 registry 是 343 条 0 字节骨架）②`-s` 后进程自退（同 boot 二次 attach 会 `Could not register ADSP default listener`）
> ③宿主缺 `81-libssc-elden.rules` 且 `iio-sensor-proxy` masked。全账 = `reports/sensors-692-real-configs-20261127.md`，T13 已重写。
> ①e **同轮续 3 发（trial3/4/5）**：`hexagonrpcd 0.5.0` 的 `-R` 树是**扁平布局**（`<R>/sensors/{config,registry,sns_reg.conf}`、`dsp/<dsp>`），
> 与 droid-juicer 的 Android 布局不符（trial4 三个 `Could not open` 的真因）；按扁平布局重建后**文件服务全绿**（trial5），
> 但 DSP 仍断言 ⇒ 真因是 **droid-juicer 抽出的 sensor config/registry 几乎全是 0 字节占位**（`sns_reg_config`/`json.lst` 均 0 B，139 个 config 只有 1 个非空）。
> 新 `PITFALLS #740`：`scp` 后未 `sync` 就复位 ⇒ 文件尺寸不变、内容全 0（trial3 的「跑不起来」真因）。
> 下一步 = 从官方 ROM 的 `super_1..8.img`（按 `rawprogram*.xml` 的 start_sector 稀疏拼回）`lpunpack` 出 `vendor` 取真配置。全账 = `reports/sensors-692-file-root-20261127.md`。
> ①d **上机 2 发（2026-11-27）+ 串口第一次抓到崩溃现场**：`-s` 时 DSP 断言 `sns_registry_sensor.c:309`，内核**看到了** fatal error
> 并进入 `recovering adsp`，整机死在其后的 PAS 关停/重启段 ⇒ **`#737` 的「串口零行 ⇒ 复位在 Linux 之外」作废**（已在该条追加修订）。
> 本轮补丁（假成功 fwrite）**不足** ⇒ T13 下一步 = apps_std 全方法假成功。另记采集坑：`nohup … >/dev/ttyGS0` 会被 nohup 改写到 `nohup.out`（用户态日志全丢）。
> 全账 = `reports/sensors-692-attach-crash-serial-20261127.md`。
> ①b **V2 取证（PMIC PON 侧）已做、且判不了根因**：主线 `qcom-pon` 只写 reboot-mode magic、**不读任何 reason 寄存器**；
> 用户态也没路（`regmap` debugfs 无 `access`、`registers` 是缓存值 ⇒ 新 `PITFALLS #739`）。ABL 留的 `Reset by PSHOLD`
> ⇒ 可排除「PMIC 看门狗」一支，但 PS_HOLD 分不清 AOP/TZ 谁拉的低 ⇒ H2a/H3 **在 PMIC 侧不可分**，该通道到此为止。
> 上游缺口登记（不立项、不提）：主线缺 PON reason ABI（通用 `power_on_reason.h` 已存在），但 `qcom-pon` 正被 SPMI sub-device 系列（v8–v10）大改 ⇒ 等合并后再评估。
> 全账 = `reports/pmic-pon-reset-reason-20261127.md`。
> ③ **D10 复扫**（`reports/comm-triage-20261127.md`）：窗口内**人类评审新增 0 条**；四个上游系列封数与上轮逐一相同、不建议催；
> `mobian1/droid-juicer !46` 逐字段不变（notes=0）；**新工具事实** = `lore-kernel.gnuweeb.org` 是免 Anubis 的 lore 镜像。
> （**2026-11-27 01:1xZ 已补**：keyring 解锁后 IMAP 三箱实测 —— INBOX 24 / Junk 17 新件，**我方四系列回信 0、退信 0**；
> 并已获用户放行回帖 `linux-msm/hexagonrpc#29`：<https://github.com/linux-msm/hexagonrpc/issues/29#issuecomment-7207186502>，
> 文本存档 `out/upstream-post-20261127/`。）

> **🆕 2026-11-26 23:1x（用户放行上机后接续：`#692` 假说 A **被实验否证**）**：三次零写盘 `fastboot boot` 试验核（`out/fastrpc1-20261126/` sha `2050cf6c…`）+ 在机 vk192 对照，共 6 发实测（报告 §8）：
> ① **先补上一班漏的采集**：试验核 `/dev/fastrpc-adsp`（非 secure）**在**、`qrtr 400` 在、ADSP `running` ⇒ `qcom,non-secure-domain` 生效，旧阻塞项消除（且并不依赖补丁）。
> ② **决定性结果**：`hexagonrpcd … -s` 在**打了 remote-heap 补丁的核**上 **2/2 静默硬复位整机**，在**未打补丁的在机 vk192** 上**同样复位**（C1）⇒ 补丁既非原因也非解药；不带 `-s` 时同一核完全正常（rc=0）。
> ③ **机制**：ADSP `remoteproc stop`（**不跑 hexagonrpcd**）**同样 1–2 s 静默复位**（C2，2/2，且 `echo` 本身未返回 = 卡在停止握手），而 **CDSP stop/start 全绿**（C3）⇒ 复位在 Linux 之外（PMIC/引导层或安全监控），**ADSP 故障与 ADSP 停止共用这条路**。崩时串口 relay **零行**（探针证明通道本来通）、磁盘日志因未回写全丢、`pstore` 空、APSS 硬看门狗启动即禁用。
> ④ **收口**：按 S 报告 §6.3 止损，内核侧停手；`PITFALLS **#737`** 立条（含「禁在本机 stop ADSP」）；TASKS **T6** 已改写为「止损 + 三条后续（PD 依赖/ DSP 侧证据/ 用户态离线推）」。设备已回在机旧核、`--failed`=0、`hexagonrpcd`/`iio-sensor-proxy` 仍 masked、slot `_b`。

> **🆕 2026-11-26 22:2x（网关额度中断后的收尾轮；本段全部数字为收尾轮独立重跑）**：
> ① **门禁**：`check-doctor` **FAIL=0 / WARN=3**（均为存量：① slim bundle 源树不可核 ⇒ 67 行身份「暂不可核」② `vk-ledger-known-issues.tsv` 已登记例外 ③ 身份表降级一致 C=2）；本轮修掉两条 FAIL（scripts 索引过期 / 其反作弊②残留）并清掉 `out/boot-elden.img` 重复副本（与 fastrpc1 同 sha `2050cf6c…`，21:51 构建副产物）。
> ② **传感器 #692 工单（S2）真相**：假说 A **仍未判**，而且不是被否定 —— `journalctl -b` 的 **-1/-2/0 三 boot 中 `hexagonrpcd` 计数 0/0/0**（上轮 21:52 只完成「第二次上机 + 证据采集」，决定性 `-s` 从未跑）；补丁语义在试验核里可证（`assigned reserved memory node adsp-rpc-remote-heap`），但**补 DTB 后 `/dev/fastrpc-adsp` 是否真出现没采** ⇒ 已写成下一班第一条命令。产物归位：`out/fastrpc1-20261126/`（sha `2050cf6c…` O_DIRECT 两读一致，已登记 `versions/out-candidate-sha.tsv`），证据 `reports/artifacts/sensors-692-trial-20261127/`；设备已回在机旧核（`…-00005-g4bdf1711b5c0`）。全账 = `reports/sensors-692-backport-test-20261126.md` §7。
> ③ **droidloom 重 boot 后回归（新实测）**：`nft dl_dns_redirect` = **0 条**（T4 判据实测 FAIL）；「开机自启」**不成立** —— 真正的起停件是 **user 1001** 的 `droidloom.service`（`WantedBy=graphical-session.target`，该 target inactive），手工起后 cell 地址面齐全（两侧 `/30`）但 `ping` 100% 丢包、`adb 10.177.0.2:5555` 不在；总线上的 `MDX5T20730009849` = 华为 ELS-AN00（非本机）。见 `reports/droidloom-cell-network-20261126.md` §9。
> ④ **T10 口径落地**：`scripts/reports-orphan-check.py`（13 条反作弊自测全过，`--check` 可当门）⇒ 三刻度实测 readme 50/694、top 143/694、**all 536/694（孤儿 158）**；A16 的「468 篇 / 32.5%」在三种语料上都复现不出来，**以 all 刻度 158 为唯一口径**，剩余工作 = 补 158 篇指针（`TASKS/NEXT.md` T10）。

> **🆕 2026-11-26 夜 2（整理轮：三条审计 + 6 处门禁加固；**计划 = `.pi/plans/2026-11-27-整理三线派工.md`**）**：
> ① **架构审计**（`reports/arch-audit-20261127.md`，18 条，父代理逐条复核）：P0 两条 = 顶层杂件 `=50KB`（已移 `/tmp`）与 **`fabric.json` 双说法**（`.pi/AGENT-OPS.md`/`.pi/ORCHESTRATION.md`/`.pi/CONCURRENCY.md` 仍写「配置真值」）⇒ 已改口 `settings.json` 的 `subagents` 段 + 删 `.pi/fabric.json`/`.pi/fabric/`。
> ② **门禁加固（本轮已落地并各带阴性对照）**：**§31 reports 索引门**（新建 `scripts/doctor/31-reports-index.sh`；此前 694 篇的唯一查全入口**无门**且漂 60 篇）· **死脚本门不再被自吞**（`static-scan.py` 的 `SELF_OUTPUT` 加 `scripts/README.md`；父代理用 tracked 孤儿探针实证「重建索引即从 DEAD 消失」）· **资产门前缀绕道收紧**（`check-doc-assets.sh`：宽前缀 `scripts/ch…`/`patches/0…` 现判 MISSING，真截断 `PITFALLS/sessions/01` 仍过）· **`layout.tsv` 的 `vcs` 列有语义**（`ignore` 区不得有 ≥5 MiB 或 `.img/.bin/.mbn/.elf/.ko` 的 tracked 件）。
> **🆕 2026-11-26 21:4x（收敛执行：用户放行「允许删和化简」）**：入口面两处必读文件 **314.5 → 169.2 KB（-46%）**
> —— `INDEX.md` §0 的 27 个旧块逐字下沉 `archive/topics/INDEX-§0-沿革-20261118-25.md`（122.7→44.4 KB）、
> `PITFALLS/README.md` 368 行按「第一句判据」收敛（191.8→124.8 KB，不钉字数，被裁尾巴里的正文路径强制保留）；
> `.pi/memory/failures-kernel.md` 199 KB / 346 条按主题拆 7 件（每件 ≤47 KB，`mem -t project` 跨件命中不变）；
> `reports/artifacts` Top16 试验目录 **449 MB → 45 MB**（tar.zst，抽样逐文件 sha 复核后才删原件，清单 `archive/artifacts/MANIFEST.tsv`）；
> 并清 `.pi` 残留（24 个 `*.bak-alias-1112`、`tmp-tasks/` 3 张任务卡归档、`reports/ rambuild/ mcp.json` 补登记）。
> 全账 = `.pi/plans/2026-11-27-文档精简拆分归档.md` §7。**随后放行两项**：T12 会话归档 gzip 工具先行 + 只压 >30 天
> ⇒ `.pi/sessions` **1.08 G → 666 M**（省 373 MiB，`/resume` 仍只见近期）；T10 `reports/artifacts` 的 173 条 gitignore
> 规则收敛成 32 行统一块（ignored 条目数前后同为 542，探针 `.img` 忽略 / `.md` 可见）；顺带修掉 `gen-sessions.py --check`
> **先清空再重写、守卫在最后**的门级缺陷（`PITFALLS #736`：跑「校验」会被自己盖章，还实测把 171 篇刷成 D 后恢复）。
> **仍未做**：468 篇无角度指针的报告补指针（NEXT T10 右列）。
> ③ **文件去重**（`reports/fs-dedup-20261127.md`）：`backup/` 内 10 组同 sha 大件中 **7 组早已同 inode**（上轮 `disk-audit` 的「9.9 G 待回收」**已不成立**），本轮再硬链 1 对（hyp 8 MiB，inode/nlink/sha 三向复核）；`out/`/`runs/`/`bootslot-b/` 按判据不动。`.pi/sessions/` gzip 收益 23.9% 但 `sessfind`/`recent-sessions.sh`/doctor §15 全按 `*.jsonl` 硬匹配 ⇒ **先改工具再压**（未做）。
> ④ **文档精简计划**（`.pi/plans/2026-11-27-文档精简拆分归档.md`，6 批）：最大三批 = INDEX §0 下沉（~80 KB）· PITFALLS 索引瘦身（~130 KB，需你裁定裁剪幅度）· `reports/artifacts` Top15 tar.zst（~385 MiB）。**口径修正**：全仓 tracked md = **2229**（旧记 1356 少算）；`docs-health` 154 篇是**刻意只覆盖 agent 脑袋层**（1.1% 不是缺口）。
> ⑤ **进度复核（本轮独立重跑，非采信文档）**：`check-doctor` **FAIL=0 / WARN=3**（存量三条）· `docs-health` 0/0/154 · G1 **36/37** / G2 **10/13** · 设备在机 vk192 镜件、`--failed`=0、`hexagonrpcd*`/`iio-sensor-proxy` 仍 masked。**一处分歧已澄清**：现 `input_current_limit=2000000`、`voltage_now=5.68 V`、电池 **+80 mA**（98%）——短边 PD 在位时 charge-watch 顶到 2 A 顶档，`PITFALLS #734` 的 900 mA/4.40 V 是 **SDP-only** 档，非矛盾。

> **🆕 2026-11-26 晚（droidloom 可用化 + 面板唤醒通道；**现役待办 = `TASKS/NEXT.md` §4.0a**）**：
> ① **droidloom 装上并可用**：0.1.0-49 正式摊装（cell + 开机自启），**cell 联网修复**（captive-portal 探针改 vivo 204 + 独立 nft `ip dl_dns_redirect` 把 cell DNS 转校内 resolver + 解禁 `Droidloom` 网络）⇒ `dumpsys connectivity` = `VALIDATED`、宿主 `adb devices` 出 `10.177.0.2:5555 device:droidloom`（**从此 UI 问题可 adb 自动化复现**）。
> ② **小红书**：全屏真因 = droidloom 按包名给「非可调整 App」分配手机尺寸窗口 ⇒ 修法 = `~xuqianhui1001/.config/droidloom/window-policy-v1.json` 的 **per-app 覆写**（1904x3040），实测窗口 `1902x3039`；**键盘**真因 = 占位 IME `onFailed at PHASE_IME_ON_SHOW_SOFT_INPUT_TRUE` ⇒ 绕行 = 装 **Fossify Keyboard** 并切默认 IME（占位器保留可回退），三轮「输入-失焦-再点」9 图全过；**Limbus** 命中 AppSealing `Root_Detection=1`（非 emulator）⇒ 不投（Steam 版能跑）。
> ③ **面板熄屏的 SSH 唤醒通道**（`PITFALLS #735`）：熄屏时 `dpms=On`/`bl_power=0`/`connected` 三条 sysfs 会骗人、`screencap` 也仍返回成功图 ⇒ **唯一判据 = 合成器出帧**（`grim` 成功且 >60 KB）；唤醒 = 注入输入事件。已落 `scripts/wake-screen.sh` + 设备 `elden-wake.path/.service`（enabled）⇒ `ssh elden 'elden-wake'` / `ssh elden-root 'touch /run/elden-wake.trigger'`，两种熄屏状态（停帧 / 真 DPMS off）均 0.7 s 内唤醒。
> ④ **D24 常设 lane 首轮收口**（`TASKS/dim/D24.md`、`reports/droidloom-upstream-lane-20261126.md`）：上游 29 open / **27 fork**，`EvilBorsch/droidloom` `eb/main` **ahead 24** 逐条命中我方两个本地规避（`unshare --forward-signals`、host resolvers）⇒ 结论 **「只当实验」**、不作 G2 主线；升级风险表见 §D3。
> **🆕 2026-11-26 午后（上游两件投出 + 三线攻坚派工 + 首轮三条收口）**：
> ① **M6 DSI-PHY v3 与 elden 板 DTS v10 已投**（`05:20:54Z` / `05:20:58–05:21:04Z`，全 250，lore 两处 3/3 命中）：M6 v3 带 Jianfeng Liu 的第三方 `Tested-by`（diff 与 v2 逐字节相同）；
> v10 的 1/2 补回 Krzysztof 对 v8 给的 `Acked-by`、2/2 修 sashiko 指出的 `pmic@2f` 缺 `vin12/vin34/vin5/vin7-supply`（同指 `wl2868c_vsys` stand-in）。
> ② **sashiko 对 v10 2/2 的 2×`[Medium]` 均不需动作**：binding 不在目标树（等 `regulator.git for-7.5`，cover 已专节写明）、缺 core boot/电源节点（cover 已声明本版不含）⇒ **不回机器人线程**。
> ③ **GitLab 面**（`--noproxy` 公开 API + phoc issue 渲染页现查）：`droid-juicer !46` 人类 note **0**、74 h 零变化（仓库队列月级，不催）；phoc `#125` 最后 note 仍 **2023-02-17**、open MR **13**（!827 于 11-25 更新待核）。
> ④ **三线攻坚已派 4 lane（并行）**：传感器（#692 = `hexagonrpcd -s` 一 start 就硬崩的根因 + 零崩溃风险验证计划）、Gunyah（进不进日常线 + 成本）、droidloom（重装 + Limbus split / 小红书部署）、v10 sashiko 裁决（有/无 core 节点惯例核对）。派工单 = `.pi/plans/2026-11-26-三线攻坚派工.md`。
> ⑤ 运维：16 个未推提交已补推 GitHub + USTC；`check-doctor` **FAIL=0 / WARN=3**（存量三条）；设备 U2 在线、在机 **vk192 镜件**（UTS `7.3.1-debug-vk189-suspend-00005-g4bdf1711b5c0`）、`--failed`=0、`hexagonrpcd*`/`iio-sensor-proxy` 仍 masked（#732 后的安全态）。全账 = `reports/comm-triage-20261126-d11.md`。
> ⑥ **首轮 lane 收口三条（父代理逐条重跑复核，2026-11-26T06:5xZ）**：
> · **传感器 #692 根因到「双缺陷链」**（`reports/sensors-hexagonrpcd-20261126.md`）：`-s` = 一次 `INIT_ATTACH_SNS`，文件是 sensorspd 反向来取；真凶候选 ① 内核 `fastrpc_get_args` 对 `SENSORS_PD` 仍走 context bank（`build/daily:1102`）而**上游三处树（torvalds master / char-misc-next / char-misc-linus）都没有那 1 行修复**（父代理现查 → patchwork `handled-elsewhere` 但树上无痕）② hexagonrpcd（真上游 = `github.com/linux-msm/hexagonrpc`，**不是** Codeberg）无写支持 + listener 输入缓冲 256 B 上限 ⇒ registry 写必失败。另纠正：#733 后「pstore 空」不再能当非 AP panic 的证据。
> · **Gunyah = 裁定不做、不进日常线**（`reports/gunyah-daily-line-20261126.md`，§9 = 父代理复核表）：进不了不是卡点而是结构事实（上游 `drivers/virt` 无目录、patchwork 系列 0），移植树已删、每级内核 0.3–0.5 人日周期性支出且「跑子 VM」已终局不可行；止损判据 R1/R2/R3 写死。
> · **v10 sashiko 两条 Medium 裁定 (A)**（`reports/dts-v10-sashiko-20261126.md`）：都不算新缺陷（binding 等 7.5、core 节点自 v6 起声明不含），**合照 qcom 惯例**（`sm8750-mtp` 首版带 PMIC/RPMh/console，UFS +4 个月、USB +11 个月）⇒ 不改 DTS、不回机器人，文本已备 `patches/upstream/elden-dts-v11-20261126/cover-scope-section.txt`。
> ⑦ **droidloom 重装收口（lane D，`reports/droidloom-deploy-20261126.md`）**：上游 **0.1.0-49** 三包正式摊装（`/opt/dl-test` 手工摊装已不存在），doctor `ready=True blockers=0`、cell `Android is ready`、开机自启；**小红书装上且上屏**（`IndexActivityV2` 1440x2400）但 **cell 无网**；**Limbus 三 split 安装成功却启动即被 AppSealing（INKA）杀**。台账 = `TASKS/G2.md` 新块。
> ⑧ **三个后续已出结论**：**cell 无网 = 双根因**（SSID `"Droidloom"` 被 `WifiConfigStore` 持久化永久禁用（一次性供给器不复查，与上游 #48 同构）+ cell DHCP responder 硬编码 DNS `1.1.1.1/8.8.8.8` 而校园网封校外 UDP/53）⇒ `reports/droidloom-cell-network-20261126.md`；**Limbus 命中项 = `Root_Detection=1`（非 emulator）** —— 从 AppSealing 自己的明文报告 `…/.sealing_reports/…` 直接读到（`Emulator_*` 全空、`msg [20059] …rooting device is not allowed`、43–82 ms）⇒ **打回 lane D3 的「结构性不可过」机制判定**，但仍是「不投」（Steam 版能跑）；**小红书画面不全 = freeform 任务 1440x2400 被 droidloom 原样当窗口尺寸**（非分辨率/非缩放），已把任务 resize 到全屏且 dpi 改 690，但 restart 后回退 ⇒ `reports/droidloom-display-sizing-20261126.md`。
> ⑨ **在跑**：lane S2（fastrpc 试验核已 `fastboot boot`，发现试验核只注册 `fastrpc-adsp-secure` 无 `/dev/fastrpc-adsp`，已令其收口还原并释放设备锁）。

> **🆕 2026-11-26 晨（无人值守轮，设备在线但四 lane 均只读）**：
> ① **gunyah 线分界写死（TASKS **D21**，`reports/gunyah-lane-20261126.md`）**：主线 `drivers/virt/gunyah` 仍不存在
> （driver 系列停 2024-02 v17）⇒ 无接收面不投；`gunyah_wdt` **早已在主线**（`drivers/watchdog/gunyah_wdt.c`）且本机 hyp 空实现
> ⇒ 既不能当看门狗也无上游化空间；移植树 `build/gunyah-port`/`out/gunyah-73` 已随 11-25 清理消失 ⇒ 任何上机读回先要重建（≈0.5 天）。
> ② **「传感器驱动有问题」核实（TASKS **D22**，`reports/sensor-claim-verify-20261126.md`）= 部分成立但归因层错**：内核/DTB/fastrpc/QRTR
> 四层实测健康（`qcom,non-secure-domain` 是真在 DTB 的 0 长 boolean、`/dev/fastrpc-adsp` owner=`fastrpc:fastrpc`、
> `qrtr-lookup` 有 **400 SSC**，而 `journalctl -b \| grep -c hexagonrpcd` = 0）⇒ **推翻**旧报告「svc 400 未注册」；
> 真缺口 = trixie `iio-sensor-proxy 3.7-3` 无 libssc + 部署层四件未装。**用户态备料已出**（`reports/sensor-libssc-prep-20261126.md`）：
> Debian testing/unstable **已有官方 SSC 版包**（`iio-sensor-proxy 3.9-1` NEEDED `libssc.so.2` + `libssc 0.4.4-2.1`，ABI 对 trixie 兼容）
> ⇒ 路线 A 零构建；路线 B 本机交叉构成功。卡点 = udev 规则仍不认 `ssc-accel`（`PITFALLS #451`）。
> ③ **elden 板 DTS v9 已投出（2026-11-26T00:21:57Z，3/3 `Result: 250`）**：回应 Krzysztof「cover/changelog 必须明写 waiting on bindings」
> ⇒ cover 第 12 行专节；补丁 diff 与 v8 逐字节相同；`dt_binding_check` rc=0/5420 DTC、`dtbs_check` elden 诊断 1→0（加 wl2868c binding）。
> **lore `linux-arm-msm` 三封全命中**（父代理用 Firefox 渲染独立复核；curl 直取/走代理均 Anubis 403）。
> 沿革：07:00 CST 首次 `--send` 被 keyring Login collection 锁挡住（`fatal: could not read Password for smtp://…`），用户登录图形会话后重跑即通。
> 台账 = `patches/upstream/elden-dts-v9-20261126/SENT.md`；下一步 = 盯 review（1/2 可先合，2/2 等 7.5-rc1）。
> ④ **B5 APSS watchdog 静态复核**（`reports/b5-apss-wdt-static-review-20261126.md`）：`0x16410000` 双推收敛（XBL XPU 表 +
> 同族 `WDT=PDP−0x10000`），vendor DT/reserved-memory **无冲突**，上机判据清单 §4（头号风险 = hyp/TZ 独占则 `readl(WDT_STS)` 同步外部中止）。
> ⑤ **通信复扫**（`reports/comm-triage-20261126.md`）：dwc3 v16 拿到 sashiko 首个「no issues」；M8/M10 换址补发进档 0 回音；
> **IMAP 收件侧与 phosh API 因 keyring 锁无法核验（如实记错误码）** ⇒ **2026-11-26T02:4xZ 图形会话已登录（seat0/tty2 + gnome-keyring 在跑）⇒ 这两项下一轮可直接补核**。
> ⑥ **传感器上机尝试 = 装包成功、出数失败，且 #692 已复现（2026-11-26 08:2x，用户放行后执行）**：`libssc2`/`libssc-bin`/`iio-sensor-proxy 3.9-1` + udev 规则都到位，
> 但 iio-sensor-proxy 报 **`'registry' sensor unavailable … is hexagonrpcd running?`** ⇒ **registry 由 hexagonrpcd 供给，纯用户态 libssc 绕不开 #692**（早轮设想否证）；
> 手动 `start hexagonrpcd`（带 `-s`）当场硬崩，又因其 **本来就 enabled** 而我 `unmask` 时未 `disable` ⇒ **5 次「phosh 转圈→关机」启动循环**（`PITFALLS #732`），
> 已用零写盘救援 + initramfs SSH 挂 `sda17` 修根恢复安全态（`hexagonrpcd*`/`iio-sensor-proxy` 全 masked、`--failed`=0、桌面正常）。
> **前置硬门 = 先建取证通道（物理串口或修 ramoops）**；全账 `reports/sensor-ssc-deploy-20261126.md`。
> ⑦ **传感器落地件已备**：`scripts/deploy-ssc-sensors.sh`（`--check` 只读体检矩阵 / `--from-debian` 官方包 + sha256 / `--dry-run` / `--rollback`，
> 全程不碰 `hexagonrpcd*`）——放行后一条命令即可上机验 SSC 出数。
> ⑧ **droidloom Debian 包收尾**：runtime 缺 `libwayland-server0` 实证补齐 + 交叉 `--sysroot` 绝对化（**`PITFALLS #730`**），双架构重建。
> ⑨ **「插着线却充不进电」已定因并修好（2026-11-26 10:5x CST，`PITFALLS #734` + `reports/usb-charging-dualport-20261126.md`）**：长边数据线（连 PC）+ 短边 PD 线时，ADSP 只从长边 SDP 取电且默认 `ICL=100000` ⇒ 电池 **−770 mA**；
> 真根因 = **`charge-watch` 服务从未装到设备**（脚本在、unit `not-found`，并根丢启动接线）；三档实测：100 mA −770 mA / **500 mA 仍 −270 mA** / 900 mA **+126…137 mA**。
> 已装 unit 并 `enable --now`，ICL 被顶到 900 mA 且 ≤2 s 自愈（代价 = 超规范取电、`v_bus` 4.45–4.52 V）。
> **11:2x 收尾**：sag guard 已加且**阈值被上机数据改过**（4.60 V 是误判线 ⇒ 4.40 V / floor 500 mA，`--selftest` 10 断言），`deploy-desktop-shell.sh` **§17** 把三件判据固化（设备 `--check` MISS 3→0 幂等）⇒ 重建根不会再丢。剩 = 反向接法需人插拔实测。

> **🆕 2026-11-25 夜 2（四项点名调查轮，零设备：平板不在线）**：4 lane 全收口 + 1 条派生构建 lane。
> ① **Mobian/phosh 上游化 + 通信**（`reports/mobian-phosh-upstream-20261125.md`）：增量窗口**人类评审 0 封**，机器人给
> **dwc3 v15 2×`[Low]` ⇒ 待出 v16**、**elden 板 v8 2×`[Medium]`（不改 DT，已入 cover）**；`abel.vesa@linaro.org` 死地址（下次用 OSS 址）；
> Mobian `droid-juicer !46` 人类 0 note / 48 h 无变化、`mobian-recipes` qcom 三处目录仍空、**7.x staging 可用但 0 条 sm8750 分支**；
> phoc `#125`（edge-swipe-back）自 2020 仍无 MR ⇒ 我们的 lisgd 路线仍最优。**外部门（需用户）＝ IMAP 存储层自 03:44:39Z 冻结**。
> ② **droidloom × GMS × 目标 APK**（`reports/droidloom-app-compat-20261125.md`）：登录已验证 / Integrity 免责 / 商店落 `uncertified`；
> **Limbus 现役装法起不来（只有 split 包）**，且实物里发现 Firebase 12.6 + `credentials-play-services-auth`（无 GMS 时首启风险）；小红书预期能起但相机/定位/输入/推送缺件。
> 实物件 = `~/apk-20261125/`（自 vivo V2454A 提出，含 sha 账）。
> ③ **电源**（`reports/power-on-demand-20261125.md`）：四个观测面（`pm_test`/`wakeup_sources`/`pm_wakeup_irq`/`pm_print_times`）+ 已合指进 PLAN。
> ④ **长短边 USB 总账**（`reports/usb-ports-consolidation-20261125.md`）⇒ 派生 **M12 口径更正**：日常线源码本就带可写 ICL（`reports/m12-daily-already-writable-20261125.md`）。
> ⑤ **D19 看门狗缺口有了候选解**：`gunyah_wdt`（SMCCC vendor-hyp）在树、设备有 `gunyah-wdt` 平台设备 ⇒ 仅需 `CONFIG_GUNYAH_WATCHDOG=m`；候选核件 lane 已派（`out/gunyah-wdt-20261125/`）。

> **🆕 2026-11-25 夜（放行轮）：板 DTS v8 已投 + WARN 6→3 + 日常线重新可编**：
> ① **elden 板 DTS `[PATCH v8 0/2]` 已投**（09:13Z，3×250，cover `<20261125091309.124354-1@…>`）：1/2 补 `qcom.yaml`
> `lenovo,elden`（v7 漏的那行），2/2 = v7 板件原文；**Cc 里带上 Pengyu Luo**（关系声明需他在线程里）。
> ② **`check-doctor` WARN 6 → 3**（全账 `reports/warn-remediation-20261125.md`）：`posctrl-markspin` 4 件移入
> `backup/out-history-20261105/retired-uefi-posctrl/`（UEFI 正控载荷、非内核，不删只退出扫描面）、删无版本号
> `out/boot-elden.img`、**重建 `build/daily`**（worktree @ `4da9a8b69fc8` + `config-daily-c3-uinput-20261113`）
> ⇒ 模块化门禁 3 PASS、`Image.gz` 真编译通过（21 057 110 B，符号守卫 OK，UTS `7.3.1-debug-vk189-suspend-g4da9a8b69fc8`）。
> 剩下 3 条 = 源树不可核（断链 sha 已指名，网络取不到 ⇒ 不可复刻）/ vk 账本已登记例外 / 身份表降级一致（前者的连体）。
> ③ **坑：`PITFALLS #727`** —— partial clone 上查缺失对象会**静默联网回填**，代理链路挂死时表现为「命令永久卡住」；
> 只读核对一律 `GIT_NO_LAZY_FETCH=1`。

> **🆕 2026-11-25 傍晚（上游面轮）：dwc3 v15 已投 + 全系列重复性核查 + M12 结项**：
> ① **dwc3 双连接器 `[PATCH v15 0/3]` 已投**（08:12Z，4×250，cover `<20261125081219.3661014-1@mail.ustc.edu.cn>`）：
> **`linux-usb` 已补进 Cc**（v12–v14 缺的正是它，Greg 11-24 的第二条要求），新线程；1/3–3/3 与 v14
> **diff 段 `cmp` 逐字节相同**（patch-id `aa6ed734`/`5688adec`/`60721b9f`，只换 Date+Subject），只有 cover 是新的；
> Greg 第一条（真机测试）落成 cover 的 `Testing on hardware` 段（`reports/g7-routeA-dtfix-20261123.md` §8：role switch
> `waiting_for_supplier=0` ×2、`muxchip0` 注册、HS gadget 在 connector0 枚举、devlink 7≤基线 8）+ 显式 `Not tested`（物理换口未做）。
> lore 复核 `linux-usb` 线程 4/4 归档。全账 `patches/upstream/dwc3-v15-20261125/{SENT.md,CHECKLIST.md,logs/}`。
> ② **全系列重复性核查 = `reports/dup-check-20261125.md`（触发 = M12 撞车：我方补丁与已收录的 `be5e7367bceb` 重复）⇒ 2 停 5 继续**：
> **⛔ M3-DTS 板件 v8/v9 备料停投** —— **Pengyu Luo 2026-07-26 已投同一个 `sm8750-lenovo-elden.dts`**（1170 行骨架，
> 且他同期把该机 NT36536 面板推进 qcom for-next）；**⛔ M4 csiphy 2.4.0 v2 不再作独立系列** —— 上游 Wenmeng v7 `[06/23]`
> 已把 `qcom,sm8750-csi2-phy` 定到 kaanapali（2.3.0 表）并带 Bryan R-b，我方只剩「13 条值差 / 净行为 4 条 0x0000 写」的 delta 素材。
> 继续的 5 个 = dwc3 / M8 mdss / M10 fastrpc / M11 pstore / aw86927。
> ③ **M12 充电控制链结项 = 已被上游覆盖**：Joonhoe Kim 2026-10-07 的 `[PATCH] power: supply: qcom_battmgr: Allow setting
> the USB input current limit` 被 Sebastian Reichel **2026-11-08 收录为 `be5e7367bceb`**（30 行，与我方 `0001` 语义逐条相同）
> ⇒ 我方系列作废（`patches/upstream/charger-icl-20261125/` 标 ⛔、`SEND.sh` exit 99），**只留作本机 backport 参考**
> （`upstream-be5e7367bceb.patch`）；本机 A/B 判据与脚本（`probes/m12-icl-ab.sh` / `-upstream.sh`）保留可复用。
> **★ 同晚上机复核：上游件与 Venkat v2 都已实测通过** —— 零写盘 `fastboot boot` 三发（`out/m12-upstream-20261125/`），
> 写 900000↔500000 回读一致、`unknown message`=0、`usb_type` 门放行；顺带把 `Tested-by` 回给 Venkat
> （`out/mail-20261125/re-venkat-battmgr-v2.txt`，08:14Z 投出，lore 摄取未到）。
> 同轮取证更正：`usb_type=Unknown [SDP] …` 的现场值是 **SDP**（方括号里才是当前值）⇒ 「ADSP 判 Unknown」作废，
> 见 `reports/m12-upstream-test-20261125.md` + `PITFALLS #726`。
> 教训 = `PITFALLS #724`（查缺口必须查维护者树）· 工具事实 = `PITFALLS #725`（checkpatch 喂 stdin，别传文件路径）。
>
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
| 入口 | `AGENTS.md` `INDEX.md` `README.md` `PROGRESS.md` `LICENSE` | track |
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
