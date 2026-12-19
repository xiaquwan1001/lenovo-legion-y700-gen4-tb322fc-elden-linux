## 4. 下一步（按顺序，含并行项）

> **口径（2026-12-12 r90）**：本节各轮段里的「上机 = Hxx / 行为 = Hxx / 待你 = Hxx」是**当日快照**，不代表现状；H 编号的现行状态只读 `TASKS/HUMAN.md`（§A/§B/§C 现行 + §D 已归档）。门 = doctor §64（C 类跨入口）。

> **本节只列开放项，一行一句结论 + 指针。** 历史裁决、已收口条目、N1/N2 全过程与旧编号 1–11 条**逐字**下沉 →
> `sessions/2026-11-03-TASKS-§4-待办沿革.md`（2026-11-03 前的 §4 全文，零删改）；
> **2026-11-14 的第二轮压缩**（19 个长块 → 结论+指针）沉到 `sessions/2026-11-14-TASKS-4-沿革下沉.md`（逐块 `§4-N`）。
> 功能状态只在 §1 任务行维护；未解/未收口只读 §0 与 §5；上游投递队列以 §7 为准。

> **★2026-12-19（ping-01 当日执行停于 G10 红门，顺延 2026-12-24；零外发）**：前置 gate.sh（guard 83→89 刷新后 rc=0）、干跑（5 收件人/17 行/813 B/纯 ASCII/In-Reply-To 在）、rate 当日 rc=0（5 键 clear）、订阅三行 confirmed、§FACTS 两树 0 均绿；唯一红门 = preflight G10 cpg K1（历史冻结补丁 v17 的 msg-style RED，`--allow-verbose` 只降 G5 不接 G10）。未 request/approve/send；
> `CALENDAR.tsv` ping-01 → 2026-12-24（当日 `rate.py --check --date 2026-12-24` rc=0）；根因/修法台账 = **T141**（回复型 ping 的 G10/K1 接线）；一页 = `reports/ping-01-20261219-gate-red.md`。注：T140 boot-draft 原最早 12-24，现最早 12-25。
> **★2026-12-19 09:3x CST（T141 已修，方案①）**：cpg 增 `--waive K1=<理由>`（白名单 K1、理由非空、写 receipt `waivers`）；preflight `--allow-verbose` 同源接 G10 K1。自测 cpg 52/52 + preflight 8/8；ping-01 v17 阴控 G10 RED（rc=1）→ 带豁免 `PREFLIGHT_OK`（rc=0）。台账 T141=done；12-24 仍当日三闸现跑。

> **★2026-11-21（全天增量）①–⑨ 过程叙事已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §E（2026-11-29 拆分，零改写）。

> **当前口径（2026-10-06 立，2026-11-03 复核）**

> **📚 2026-12-14 00:5x–09:2x CST（用户交办「查清昨晚整机重启」；一页 = `reports/reboot-investigation-20261214.md`）**：
> **结论**：12-13 夜 20:34 之后**连挂 3 次，全部硬复位**（E1 23:35:36 / E2 23:57:31 / E3 00:45:03 CST，`±3–5 s` 窗口），
> 共同形态 = 用户态日志写到死前 4–10 s、零 panic/oops、pstore 空；阴性对照 = 20:34:23 那次**干净重启**（powerlog `CLEAN-STOP` + `reboot.target`）。
> **E3 已取到启动器证据**（ABL logfs）：`PM: Reset by PSHOLD` + `Reset Type: Hard Reset` + `ddr_init = 1 cold boot` + `VBAT: 4040mV` ⇒ **不是按键、不是掉电、不是用户态重启**，是固件/安全侧拉低 PS_HOLD；E1/E2 的 ABL 块已被后续启动覆盖（logfs 每次重写）。
> **三处观测缺口已立项 = `TASKS/next/T134.md`**（PON reason 导出 / ramoops `console-size` 8 KiB→64 KiB / console relay 断流）；
> 新坑 **`PITFALLS #926`**（取证顺序：ABL logfs → powerlog 二值 → `btime`；APSS 零痕迹 ≠ 无原因；宿主 relay 整夜 0 行是盲区）；
> 需人项 **`H55`** = PON 判据的长按样本（等导出件上机后，现在不用做）。原始件 = `out/reboot-inv-20261214/`（160 KB，已登记）。

> **📚 2026-12-15 08:4x CST（用户交办「查一下昨晚 y700 硬复位重启」；一页 = `reports/reboot-investigation-20261215.md`）**：
> **结论**：昨晚**一次未计划硬复位** = **2026-12-15 00:10:49 CST**（boot `a4874506…` 自 18:37:22 存活 5 h 33 m / 20 007 s；新 boot `0eebe23a…` 00:11:09 起）。
> 硬复位 = 无 `CLEAN-STOP` + journald unclean；ABL（复位后直读 logfs）= `PSHOLD` + `Hard Reset` + `VBAT 4373mV` + `cold boot`（与计划重启同形，不具区分力）；
> **内核 panic 可排除（观测口径内）** = pstore/blk console 285 116 B 末尾停在 uptime 19985 s 的 healthd（无 panic/Oops）+ kdump 已装载而 `/var/crash` 无新 dump；PON 全 0（无区分力）；电池 95%/4391 mV/29.1 ℃ 充电中。⇒ 与 12-13 E1–E3 同族（硬复位、APSS 零痕迹）。
> **同日修观测器自伤**：`abl-dump` 裁剪 `sort -t-` 被路径连字符切开 ⇒ 常量键删新留旧（13:24 后 ABL 自动件全丢）⇒ 改 basename `sort -rn` 并上机（`PITFALLS #935`）；原件 `out/reboot-inv-20261215/`（14 MB，已登记）。
> **WCN7861 BT v5 已发**：2026-12-15T00:43:21Z，`Result: 250`，MID `<20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn>`，lore 已归档；账 = `patches/upstream/wcn7861-bt-v5-20261208/SENT.md`。

> **📚 2026-12-13 22:0x–12-14 06:1x CST r96（五 lane：droidloom / pms#26 / 内核 / ATL / Limbus 情报；一页 = `reports/round-96-summary-20261213.md`）**：
> ① **droidloom 设备在役 64 → `v0.1.0-66`**（八判据 8/8、`release=66`、`systemctl --failed=0`、相机 1、10 件可执行全非空、宿主件 sha 逐字节相等、无复位、未回滚）—— = `reports/droidloom-66-land-r96-20261213.md`；local 0002/0003 已重打为 `patches/local/droidloom-66/`。
> ② **pms #26** guido 四条评审全部落地（面板泛化 / reset 改整表 / 行尾 `>` / `MsApplicationSettingsSection` 结构位）并回帖（note `2965025`），构建 PASS、单测 13 条；**未开 MR** = `reports/pms-26-review-r96-20261213.md`、`TASKS/next/T133.md` §12；分栏键盘三条裁决的翻案代价表 = `reports/stevia-split-kbd-decisions-r96-20261213.md`（新开口 D5/D6）。
> ③ **内核**：上游最新发布仍 `7.4-rc6` 且与本地 `v7.4-base` 逐字节同树 ⇒ **本轮无基可抬**；7.5 清件 = 等 153 / 换 5 / 删 0，快门条件 = v7.5 tag；出件 `boot-elden-vk206.img` **未上机**（同一 commit + 同一 config，无功能差异）= `reports/kernel-delta-r96-20261213.md` + 清件表 `reports/kernel-local-cleanup-r96-20261213.md`（清件行于 7.5 tag）。
> ④ **ATL 真墙已定位**：伪造 OpenXR 返回值把 `atl_rc` 从 139 推到 124、`stage` 4→5，但 60 s 刷 837 MB `xrPollEvent` 自旋 ⇒ **假绿，此路不通**；下一步只有真 runtime（monado）= `reports/atl-forge-r96-20261213.md`。
> ⑤ **Limbus 情报**（酷安 MCP 23 行，零设备写）：6 面仍已排除 / 3 面结构不可达 / 新增 5 个未测面 U1–U5（单变量设计已给）= `reports/limbus-intel-r96-20261213.md`、`TASKS/next/T57.md` 末节。
> ⑥ **仍待人** = `TASKS/HUMAN.md` **H53**（三指手势 C7/C8 真手指）+ 新 **H54**（等 guido 一句才开 MR，我催）；**待裁的自主项**（进城下一轮：ATL 真 runtime / Limbus U1–U4 / 分栏 D5–D6 / 12-14 ping-03）见一页报告 §3。

> **📚 2026-12-13 r95（真手指放行 + phoc 手势 rebase，零设备写）**：
> ① **H33/H34 真手指通过**（用户「h33 h34 通过」）、**T132 的 C1 通过**（「截屏的插件磁贴也通过」⇒ 全屏 PNG 1904×3042 @ 20:31:43 +
> 区域尺寸 1219×1516 @ 20:32:14；**落盘目录真源 = `~/.config/user-dirs.dirs` 的 `XDG_PICTURES_DIR="$HOME/图片"`**，不是 `~/Pictures/Screenshots/`）= `TASKS/HUMAN.md` §D、`TASKS/next/T132.md` §0b。
> ② **phoc 三指手势已 rebase 到在役基座**（`28370f6` + t125，`cursor.c` 与在役件逐字节相等）并出 aarch64 release 件
> `out/phoc-touch-swipe/r95/phoc-r95b-gesture`（842 664 B、sha `591b8d1b…`、RUNPATH `$ORIGIN:/opt/elden-phoc-059`）⇒ **20:48–20:49 已上机**：
> 一次 `stop/start greetd` 后会话起来（1×phoc + 1×phosh、`Enabling shell mode`、dmesg 零 `recover_worker`、音频两条门仍绿）⇒ 只剩真手指 **H53（C7/C8）**。
> ③ **★新坑 PITFALLS #923**：r94 上机件的 RUNPATH 是构建树路径 ⇒ 实际加载的是**发行版** libwlroots（不是 `/opt/elden-phoc-059` 那份）
> ⇒ r94 「补丁触发 DPU 恢复」降级为**未证实**；本轮件已 patchelf 对齐变量。
> ④ **音频仍红**：`scripts/check-doctor.sh` `FAIL=2`（audio-speaker/audio-mic），根因 = `PITFALLS #922`（greetd 反复失败重启把 codec pm_runtime 弄坏）
> ⇒ **唯一修法 = 整机重启**（等用户授权/按电源键），重启后再复核 audio 两条门 + cell + phoc sha。

**当前口径（2026-10-06 立，2026-11-03 复核）**

- **本轮主线** = 尽可能覆盖硬件驱动；判据 =「命令 + 原始输出」可复现。
- **本轮不投入**：Q24（2026-10-23 停止采样——根因已指名、日常线免疫，只读 §5 Q24）。UEFI/G1-29 已于 2026-11-01 恢复推进；G1-26/27/28 已出列。
- **迭代通道**：`fastboot boot`（零写盘）/ `--flash`；**kexec 定位 = 不需显示/网络的调试快环**（K3 裁决）——`mask=1` 全链零掉电、目标内核能起（写盘 marker + `nokaslr` 实证），但带磁盘根时死于 Q28 同源 bonded DSI 初始化，且 `0154` 对 kexec 机制性无效 ⇒ **本机 kexec 拿不到显示**；工程侧见 §7 M9，全过程见归档。
- **内核基线**：`clean/base`（= vk64 内核源 `d02658e63`，tag `baseline/clean-base`）为唯一功能基线；分界与旧树处置见归档。
- **boot_b 形态 / 上机纪律 / 归因分层**：只在 `DEVICE/README.md` §1.1、`PITFALLS` #3/#115 维护，本文件不复述。

> **📚 第八十六轮（2026-12-12，四 lane + 一个追加单，全零外发）指针**（派单 = `.pi/plans/2026-12-12-r86/`）：
> 投递统一入口收口（5 FAIL → 4 PASS + 1 不可核；真缺陷 4 条，含 G1 双前缀假红与 receipt 头注释自伤）=`reports/send-gate-fix-20261212.md`（`scripts/send/selftest.sh` 20/0）·
> droidloom 64 评审（T110 #8/#9 双 keep、#112 仍成立、升级件 13/13）=`reports/droidloom-64-prep-20261212.md` ·
> ATL 下一缺口（jsoncpp 缺项 25→3，墙移到 ATL 自身 OpenXR 桩 `bionic_xrCreateInstance` rip=0）=`reports/atl-gap-r86-20261212.md` ·
> 上机只读（iio 实为 5 Hz 非 50、3.1 G 是 30 boot 累积）=`reports/device-r86-20261212.md` ·
> **★ G2 阻断级新发现（已立项 T130，用户裁定走 Rust binder）：上游 7.4 已删 C binder**（`drivers/android/Kconfig` 只剩 `ANDROID_BINDER_IPC_RUST`）⇒ 在役 vk205 没有任何 binder（`~/elden-cache/wt/lts-74/.config` 里 `^CONFIG_ANDROID` 命中 0；设备 `binderfs unavailable`、droidloom cell 根本起不来）。R1 工具链（`make rustavailable` rc=0）与 R2 配置（`patches/config-s2-rust-binder-20261212.fragment` 3/3 + 负例）已绿，**R1/R2/R3/R4 全绿（真机 `/dev/binderfs` 五节点 + droidloom cell ready）**=`reports/t130-rust-binder-r4-20261212.md`、`reports/droidloom-cellnet-r86-20261212.md`、`TASKS/next/T130.md` ·
> bot-review 未处理 36→0（离线+在线同读数）=`reports/bot-review-triage-r85-20261212.md` 附录。

> **📚 第八十七轮（2026-12-12，三 lane：G2 功能面回归 / ATL OpenXR 桩 fail-fast / cell-net 超时加固，零外发）指针**（派单 = `.pi/plans/2026-12-12-r87/`）：
> G2 功能面回归（Rust binder 在役下 274 条 framework 服务、`am start -W` 143 ms + focus 命中、输入/图形/音频在位；**DRM 降级为「只有 ClearKey HAL、framework `media.drm` 缺席」、相机 0、传感器 0、GApps 未装 ⇒ PI 未验**）=`reports/g2-func-r87-20261212.md`。
> ATL OpenXR 桩 fail-fast（桩层改成返回 `XR_ERROR_RUNTIME_UNAVAILABLE`(-51)，日志三条 + APK 确实收到错误码；**但 `atl_rc` 仍是 139** —— 这枚 APK 不查 `XrResult`，拿未初始化 `XrInstance` 继续跑，崩溃点已移出 ATL 到它自己的 `libopenxr_app.so` ⇒ r86「APK 会走错误分支退」预测**被证伪**；要让 rc≠139 只剩「真 runtime」或「伪造返回值」两条路）=`reports/atl-openxr-failfast-r87-20261212.md`。
> droidloom cell-net step 1 超时加固（预算从迭代计数改成挂钟 + 全外部调用套 `timeout -k`；同口径 5 s 预算改前 45.00 s 被杀 → 改后 **5.02 s**，保真 300 s 用例仍能在 300 s 内 `[skip]` rc=0）=`reports/cellnet-timeout-r87-20261212.md`。
> 七锚点独立复核（W2 selftest/负例判别力/语义未变 + W1 patch 可打/原始行对上/诚实标注，全 PASS，无 P0/P1）=`reports/r87-verify-20261212.md`。
> **G2 空档的可行性判词**（相机 = 「可做」：cell 侧 HAL/VINTF/init/broker/socket 全在跑，只缺宿主 `org.braun.Camera1`，~50–100 行 D-Bus 桩即可 0→1；传感器 = 「立项级」：缺 HAL+broker 端点+supervisor 白名单，且 gyro/compass 宿主**无数据源**；Waydroid 那套件三处接口面不同、**不可原地复用**）=`reports/droidloom-cam-sensor-feasibility-r87-20261212.md`。
> **coresight CTCU/TPDA 已合入上游**（Greg KH 四封 applied 通知：v2 两枚patch × `char-misc-testing`/`char-misc-next`，`27ac8d26ec3d` ctcu / `c6ce787f576b` tpda，Suzuki committer `2026-12-11T17:37:56Z`，随 `coresight-next-v7.5` pull；未进 mainline/linux-next（404）；patchwork 仍 new 不可信）=`reports/gregkh-coresight-applied-r87-20261212.md`；连带 `CALENDAR.tsv` 的 12-18 ping-07 改 CANCELLED（撤稿四）。

> **📚 第八十八轮（2026-12-12，放行落位批，用户已放行 H49/H50；PI 暂不做）指针**（派单 = `.pi/plans/2026-12-12-r88/`）：
> H49 + H50 落位（cell-net 脚本设备件 sha = 主机件 `e97a7bcc…`、设备上 `--selftest` 107/0；**相机枚举 0→1**：宿主 `org.braun.Camera1` 桩 = Python3+PyGObject/GDBus，`Number of camera devices: 1`，停桩+重启 cell 回 0/起桩回 1 三态齐）=`reports/h49-h50-land-r88-20261212.md`（源件 `patches-userland/droidloom-camera-stub-20261212/`）。
> H48 口径更新（用户「跟上游最新即可」，原话「7.0」为打字错）：四路现查**最新 = droidloom `v0.1.0-64`**（releases/tags/packages 三路一致，base 仍 49、`#112` 成立；内核面 vk206 = 7.4-rc6 已在上游最新之上）=`reports/h48-upstream-refresh-r88-20261212.md`。

> **📚 2026-12-13 r92（用户三项：设备写授权默认开 / wcn7861 v5 放行 / 下一轮交办 #26）**：
> ① **T132 设备侧已落位**：截图磁贴已开（`quick-settings` `@as []` → `['screenshot-quick-setting']`）、`slurp 1.6.0really1.5.0-1` + `wf-recorder 0.6.0-1.1` 已装、新件 `elden-screencast`（`packaging/elden-userland/files/usr/local/bin/`）已上机并 `--selftest` OK（实测 h264 3.9 s/118 帧可读 mp4；C3/C5/C10 PASS、C4 SKIP；C1/C2/C6 待真手指；**r95：C1 已 PASS**（用户「截屏的插件磁贴也通过」⇒ 全屏 PNG 1904×3042 @ 20:31:43 + 区域尺寸 1219×1516 @ 20:32:14，落盘目录真源 = `~/.config/user-dirs.dirs` 的 `XDG_PICTURES_DIR="$HOME/图片"`；C2 等一句确认）= `reports/t132-device-land-r92-20261213.md` §5b、`TASKS/next/T132.md` §0b。
> ② **12-15 wcn7861-bt-v5 已放行**（H19 行已记，ledger B17 note 已追加）⇒ 当日只跑三闸 + request/approve。
> ③ **下一轮主线交办** = phosh-mobile-settings issue **#26**「Allow to mark applications as adaptive」（guido 线）：机制已在（`mobi.phosh.shell.force-adaptive`），缺 UI；立项与判据 = `TASKS/next/T133.md`。

> **📚 第八十九轮（2026-12-12，三句放行后：droidloom 64 升级 / #119 评论 / 传感器立项）指针**（派单 = `.pi/plans/2026-12-12-r89/`）：
> droidloom #119 评论**已投**（comment `7649240748`，`2026-12-12T09:35:14Z`；回读 strip 后 byte-identical）=`reports/droidloom-119-comment-r89-20261212.md`、台账 `patches-userland/droidloom-camera-stub-20261212/SENT.md`。
> droidloom 61→**64 已上机成功**（第二次尝试 `APPLY_RC=0`、八判据 8/8、`release=64`、cell ready、相机仍 1 台、宿主件 sha 与 `out/droidloom-64/runtime-bins/` 逐字节相等 ⇒ 0002/0003 生效）；**第一次尝试**因设备在 `apply:install` 中途复位而失败并回滚（回滚缺口已修 + `PITFALLS #913`）：设备在 `apply:install` 中途复位 ⇒ 7 个 `/usr/bin/droidloom*` 留 0 字节（`droidloomctl: Exec format error`），回滚只备 3 件故补不齐 —— 已修脚本（备份/回滚改「按写入面全量」+ 装后非空不变量）与 `PITFALLS #913`；设备已恢复到 61 且五项基线与升级前一致 =`reports/droidloom-64-land-r89-20261212.md`；宿主件备料可用（`out/droidloom-64/runtime-bins/`，0002/0003 已移植，`cargo test` 120 passed）
> 传感器面**已立项**（三级判据：`devInitCheck: 0` 空列 → accel 有数 → 阴性对照；前置阻断 = cell 镜像无 sensors HAL、需镜像 fork 或上游 PR；gyro 无数据源/compass 未验为诚实边界）=`TASKS/next/T131.md`、`reports/droidloom-sensors-project-r89-20261212.md`；上游 issue 草稿（未发）`patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`。

> **📚 2026-12-13（用户一次性指令）：横屏分栏软键盘草案已出（只出草案、未碰 src/）**：左右各 5 列×4 行，方格 54×54 px（10.1 mm）、栏内间隙 5 px、外边距 12、中央留白 409 px（76.4 mm，40.4%）；单键面积较现役全宽横屏（101.3×60.2）−52%，纵向算术 `5+4·54+3·5+5=241` 与现役 OSK 高逐 px 相等（不动 `pos-size-manager`）。含 A/B/C/D 四档参数表、split 实现落点（`pos-osk-widget.c:1547-1573`）、A1–A4 静态判据与 C0–C4 上机判据、三条待裁决。全文 = `.pi/plans/2026-12-13-横屏分栏键盘草案.md`；静态几何门 = `scripts/check-split-kbd-geometry.py --selftest`（6/6 负控制全红）。
>
> **✅ 同轮已落地并上机（默认档 A、手选入口）**：键盒实测 **53×53（9.9 mm）**、单栏 285、中央留白 **419（41.4%）**、空格 236 居中（surface 高被 `guint` 截成 240 ⇒ `u=floor((240−25)/4)=53`）；布局菜单新增 `English (US) (Split)`（同 `layout_id`，只换几何），竖屏自动退回满宽。C0–C4 逐条 ✅（`qweas`→`qweaQ` 逐键对账、backspace 门 1 PASS/0 FAIL、`ime-single-stack` FAIL=0）。补丁 = `patches-userland/stevia-split-kbd-20261213/`，报告 = `reports/stevia-split-kbd-20261213.md`，静态门扩到 A1–A7（`--layout/--src/--measured`，13 负控制全红）。**§9 三条产品裁决仍未裁决**（自动切 / 空格拆两枚 / 键位可编辑），实现取最保守默认。

> **📚 非上游改动 → 上游替代清单（2026-12-11，只读盘点）**：逐条判「能换上游 / 在飞 / 必须留」，含三条可立即消掉的本地件（a830 chip id + Mesa divert、rpmhpd 死代码）与风险排序，见 `reports/upstream-replacement-inventory-20261211.md`。
> **📚 分叉收敛第一批（2026-12-11，含两次设备侧事故的完整记录）**：q6apm GPR dest-domain 回移、rpmhpd 删死码、a830 回 5000 + Mesa 回发行版；设备已跑 vk201（`g029229cf2016`）并进 boot_b，见 `reports/divergence-convergence-20261211.md`。

> **📚 第二十六轮（3 lane：limbus 通道收窄 / 文档下沉 / ATL 音频判据）指针见 `reports/doc-trim4-20261205.md` §2。**

> **📚 第四十九轮（2026-12-08，4 lane 全主机侧）指针**（过程与读数 = `TASKS/sessions/2026-12-08-第四十九轮.md`）：
> limbus 静态取证 `reports/limbus-appsealing-static-r49-20261208.md`（**免重编路 = 0**）·
> ATL 能力覆盖面 `reports/atl-capability-coverage-r49-20261208.md`（**ran_ok 11/16**、符号 198/3/55）·
> droidloom 上游 `reports/droidloom-upstream-follow-r49-20261208.md`（**零推进**）·
> 通信 `reports/comm-lane-r49-20261208.md`（人类 10 封、零外发、bot-review rc=3 / High 0）。

> **📚 第五十轮（2026-12-08，3 缺口收口 + 通信）指针**（过程与读数 = `TASKS/sessions/2026-12-08-第五十轮.md`）：
> ATL GL 判据噪声已修（`PITFALLS #865`；自检 15/0）·
> jsoncpp 缺口 `--check` **25 → 3**（墙移到 OpenXR runtime）·
> limbus `/system/etc/hosts` = **原版**（diff=0，「须重建 image」3 → 2）·
> 通信 `reports/comm-lane-r50-20261208.md`（人类 4 封；**H20 = 放行 phosh#1165 回帖**；3 条 Medium 均判 red 已入账）。

> **📚 第六十七轮（2026-12-09，4 lane）指针**（过程 = `TASKS/sessions/2026-12-09-第六十七轮.md`，一页读数 = `reports/round-67-summary-20261209.md`）：
> ath12k 降级判据修复与零写盘上机读数看 `reports/ath12k-vht-ab-r67-20261209.md`；B19 频门未发与改期依据看 `reports/comm-lane-r67-20261209.md`、收信分诊与 bot-review 读数看 `reports/d10-monitor-r67-20261209.md`。
> `/tmp` 第三轮回收的删留判据看 `reports/tmp-cleanup-l-20261209.md`；本轮机检漂移清单（D1–D17）与 docs-health 读数看 `reports/hygiene-r67-20261209.md`。
> `/tmp` 第四轮回收（12-12，释放 27.05 GiB）的删除规则、保留清单与「需重建的默认缓存」看 `reports/cleanup-20261212.md`。
> **📚 第六十八轮（2026-12-09，3 lane，零实发）指针**（过程 = `TASKS/sessions/2026-12-09-第六十八轮.md`，一页读数 = `reports/round-68-summary-20261209.md`）：
> 外发就绪（B14 五门 + 申请单 pending）看 `reports/outbound-r68-lanea-20261209.md`、收信分诊看 `reports/d10-monitor-r68-20261209.md`；
> ath12k-rescan 饥饿修复（+248.97 s → +9.3 s）看 `reports/ath12k-rescan-r68-20261209.md`（新 `PITFALLS #878`）；B21 v13 投递件与五门看 `reports/elden-dts-v13-send-r68-20261209.md`（`Subject` 版本号待裁）。
> **📚 第六十九轮（2026-12-09，6 lane 六方向，零实发）指针**（过程 = `TASKS/sessions/2026-12-09-第六十九轮.md`，一页读数 = `reports/round-69-summary-20261209.md`）：
> ATL 缺口 `setTransitionGroup` 已实现（spic `java_class`→`ran_ok`，覆盖面 11/16→**12/16**）看 `reports/atl-gap-r69-20261209.md`；
> phosh/phoc 四线程态势与 T28 断点（`input-popup.c:83` 早退三处 + `relay.c:231` 门A）看 `reports/phosh-phoc-follow-r69-20261209.md`、`reports/t28-relay-r69-20261209.md`；
> droidloom 上游零推进 + T110（0/7/0）+ 旋转判据脚本看 `reports/droidloom-upstream-follow-r69-20261209.md`、`reports/droidloom-rotation-criteria-r69-20261209.md`；
> limbus 裁决（**推荐放弃**，四条路线带推翻条件）与 G2 C2 取证面看 `reports/limbus-verdict-r69-20261209.md`、`reports/limbus-g2-integrity-r69-20261209.md`；
> **T73 在 release 61 不复现**（configure 每步 ≥1、mBounds/尺寸同步翻转、两向截图无拉伸）看 `reports/droidloom-rotation-r69-20261209.md`；
> D10 零实发 + B14 三闸全绿看 `reports/d10-monitor-r69-20261209.md`（B14 12-10 实发五步复核句 = `reports/comm-lane-r69-20261209.md`）；新坑 `PITFALLS #879/#880/#881`；
> 用户报的蓝牙 A2DP 新 bug（iQOO TWS 2：普通 SBC 只有右声道）已定因 = **耳机侧 JOINT_STEREO 缺陷**（空口抓帧证明主机左右满幅），零改动规避 = `a2dp-sink-sbc_xq` 已持久化 ⇒ `TASKS/next/T112.md`、`reports/bt-a2dp-sbc-r69c-20261209.md`、新 `PITFALLS #882`。
> GApps 装上了（用户授权，已回滚）：LiteGapps arm64 17.0 → `droidloom-gapps` add-on，GMS/Play/GSF 在 cell 内；**PI 请求已入 Finsky**（回包 −17），两道门 = 无 TEE 证明锚（结构性）+ cell→Google 无通路（环境性）⇒ 决策项 `TASKS/next/T113.md`、读数 `reports/droidloom-gapps-r69b-20261209.md`。
> **📚 第七十二轮（2026-12-10，4 lane + 常驻 UX 抽检）指针**：B14 回信已实发（`out/konrad-style-tuning-20261208/SENT.md`，MID `…524918…`）·
> 真机取证 `reports/ux-device-forensics-r72-20261210.md`（传感器链活但 orientation undefined、电源键被会话层吞、USB host 未现）·
> 输入法四条的逐行定因 `reports/ux-ime-line-r72-20261210.md` · 外接键鼠与壳层手势的逐行定因 `reports/ux-input-shell-r72-20261210.md` ·
> 壳层应用两条的定因 `reports/ux-shell-apps-r72-20261210.md` · 通信分诊与 bot 未处理 8 条登记 `reports/d10-monitor-r72-20261210.md`。
> 常驻抽检入口 = `TASKS/UX-FIELD.md` + `scripts/ux-probe.sh`（条目 T114–T122）。
>
> **📚 第七十二轮续（10:0xCST）**：T114 本地 tap 判定已上机（`345d1e64…`，四条自检 4/4，报告 `reports/phoc-t114-tap-r72-20261210.md`；
> 人肉验收 T114-a…g 见该报告 §5）· T114 上游化草案（issue/MR 双形态 + 三案对比 + 机检）在 `patches/upstream/phoc-osk-activate-intent-20261210/`
> （关键现查：上游 `phoc` main 无 tap/press→activate 钩子；`zwp_text_input_v3` v2 的 `show_input_panel` 已是官方意图通道，wayland-protocols 1.48 起）·
> 会话重启取证 `reports/session-abort-forensics-r72-20261210.md`（真因 = `gnome-session-init-worker` 撞 `TransactionIsDestructive` ⇒ SIGABRT ⇒ 重拉循环，见 `PITFALLS #889`）·
> T124 GPU 挂死的复现尝试（4 种压力 ~7 min 在当前 7.3.6 上 hangcheck 0 次，但 `DSI-1 atomic EBUSY` 90 s 内 7 次可复现；事故内核是 7.3.1）见 `reports/t124-gpu-hang-repro-r72-20261210.md`。
> DPU 卡死/重启取证（2026-12-12：8 次 boot 里 5 次无 PID-1 关机行即截断，但 panic/Oops/lockup 全 0 + pstore 空 ⇒ 复位发生在内核之外；单发 vblank timeout 不致命）见 `reports/dpu-hang-evidence-20261212.md`（证据包 `out/dpu-hang-20261212/`）。
> T115 剩余（Alt+Tab 在 MRU 窗口间循环的键位方案与改动点）见 `reports/phosh-alt-tab-r72-20261210.md`。
> **T115 二阶已落地（2026-12-10 续）：** `phosh 0.59.0-1+b1+elden6` 上机（`dpkg -V` 空），Alt+Tab 首次展开抽屉、再按在窗口间步进、`Shift+Alt+Tab` 反向；
> 无外接键盘的验证用 `scripts/t115-alt-tab-probe.sh`（wtype 虚拟键盘 + 截图判据）**PASS=5 FAIL=0**，读数与截屏见 `reports/t115-mru-r72-20261210.md`；
> 键位口径脚本 `scripts/ux-keybindings.sh` 已改二阶（含「phosh 带 cycle 动作」前置判据）；本轮新坑 = `PITFALLS #892`（Screenshot D-Bus 拒覆盖 ⇒ 旧图假读数）。
> 本轮 lane 收口读数：phosh .deb 重打包与 `dpkg -V` 清零见 `reports/phosh-repack-deb-r72-20261210.md`；aw88461 v3 的 Marco 质疑逐条判词与增量补丁见 `reports/aw88461-marco-triage-r72-20261210.md`（产物目录 `patches/upstream/aw88461-followup-20261210/`，旧名 v4 作废）。
> 收口独立复核（产出方之外重跑）：aw88461 系列 10 枚 + 3 封回信见 `reports/aw88461-followup-review-r72-20261210.md`（抓出 6 枚缺 SoB / 回信 References 接错线程，均已修）；本轮闭包读数见 `reports/r72-close-audit-20261210.md`（设备 `dpkg -V` 空、doctor FAIL=0、零外发；唯一 cannot-verify = 会话 `systemctl --user` 不可达）。


> **📚 第七十三轮续（OSK 事件）指针**：phoc issue #436 的「拖拽滚动弹 OSK」经代码面证伪（上游 `v0.59.0`/`main` 全树 `im_activate` 零命中，现象来自我们本地 T98 补丁）⇒
> 逐句判定与撤回稿见 `reports/osk-code-logic-r73-20261210.md`（`out/gitlab-r73-phoc/reply-guidog-draft.md`）；T120 上机读数（配件 ②折叠拖展开 PASS / ③鼠标点输入框弹 OSK PASS / ①展开态拖拽 SKIP 且几何被拒）见 `reports/t120-device-verify-r73-20261210.md`。
> **A/B/C 三面真机实测（18:08–18:13）**：发行版原件 `0f2b6bd8` = 拖拽期 OSK **保持隐藏**（稠密采样 0）、T98 `82c0c595` = **弹起**（采样 8）、T114 `345d1e64` = 保持隐藏
> ⇒ 现象只存在于我们自己的 T98 补丁。**窄缺口也查清了**：用 OSK 自己的 `SetVisible(false)` 自隐（与 phosh `osk-manager.c:105` 同一调用、不动焦点）后，
> 三面 tap 同一输入框都能把面板请回（s1c）；而拖拽只在 T98 弹回（s1d：A 0 / B 12 / C 0）⇒ 原设想的缺口不成立、不立项。
> 读数与限制（拖拽在编辑器里是选区不是滚动；能请回的机制未定因）见
> `reports/osk-repro-stock-r73-20261210.md`（驱动 `scripts/osk-face-run.sh`、原始件 `out/osk-r73-manual/{A,B,C}/`）；前半段 lane 的诚实复盘（含发行版件双源 sha 链）= `reports/osk-repro-stock-r73-20261210-lane.md`。
> **⏭ 下一轮（第七十四轮）派发必须带 ATL 路线**（用户 2026-12-10 明确交办「下一轮派发的时候带上 atl 路线」）：
> 入口 = `reports/atl-capability-coverage-r49-20261208.md`（ran_ok 12/16 覆盖面与分母）+ `reports/atl-gap-r69-20261209.md`（`setTransitionGroup` 收口后的新缺口）
> + `TASKS/dim/D*.md` 里 ATL 维度行；必须给的是「下一个能力缺口 → 可实现/语义不可达判词 + 判据（同一前缀只差 jar 的 before/after verdict 对）」。
> **📚 第七十四轮（2026-12-10 晚）指针**：「Firefox 对注入触摸完全不响应」已查清 = **本脚本坐标映射漏了 Transform 270 的 x 轴镜像**（`lg2ph` 少了 `NAT_W-`）；
> 决定性取证 = `WAYLAND_DEBUG=1 firefox` 收到了 `wl_touch.down/up` + 自建标定页计数/滚动/地址栏聚焦弹 OSK，报告 `reports/firefox-touch-injection-r74-20261210.md`、
> 新坑 `PITFALLS #895`；工具改动 = `scripts/osk-retrigger-probe.sh`（`lg2ph`/`ph2lg` + transform 解析 + selftest 10/10）与标定页 `scripts/touch-probe.html`。
> **⇒ 不要按「Firefox 触摸 bug」立项**；r73 三面结论不受影响（只把「上滑拖拽」口径改成实际为向下拖）。
> **H36 已发（用户放行「h36 可以发」）**：phoc#436 撤回式回帖已贴（note **2962674**，`2026-12-10T12:39:21Z`，201 + 回读逐字相等），
> 书记 `out/gitlab-r74/SENT.md`；**未自行关 issue**（关闭权交回维护者，他 ack 后才 `state_event=close`）。
> **ATL 路线（r74 lane 交付，用户 12-10 交办）**：缺口 = `flower_finder` 出窗首帧自杀（`Resources$NotFoundException 0x7f07009a`）；
> 判词 = **可实现、已实现**（根因 = ATL 拿 `minSdkVersion(21)` 当资源限定符 SDK ⇒ 所有 `-vNN(NN>21)` 永不命中；修 `RESOURCES_SDK_INT = max(minSdk,targetSdk)`，
> 并补上被暴露的 API 30 签名 `WindowInsets.inset(IIII)`）；before/after verdict 对 = 同前缀只差 `api-impl.jar`：
> `service=3 signal=1 atl_rc=134`（SIGABRT、`colors=1`）→ `service=0 signal=0 atl_rc=124`（正常寿命、`colors=619`）；
> 报告 `reports/atl-gap-r74-20261210.md`、补丁 `patches-userland/atl-r74-20261210/`、重跑入口 `scripts/atl-api-impl-patch.sh`（`atl-sandbox.sh --atl-arg` 可透传）。
> 零回归 = 5 枚对照 APK 与 r71 逐项相同。**下一个候选**：`PiliNara` 长尾（`android.graphics` 整面桩化，立项量级）、
> OpenXR 两枚（缺宿主 runtime，非 ATL）、`sample_unity_app`（既定不自研 WSI）。
> **同轮另两条 lane 的读数**：`reports/d10-monitor-r74-20261210.md`（48 h 收信分诊与 bot-review rc=1 逐条判读）·
> `reports/aw88461-marco-reply-r74-20261210.md`（Marco AI 腔投诉的文风审计门与两枚驱动增量，零外发）。
> **📚 第七十三轮（2026-12-10，6 lane + 1 补派，零外发）指针**：Mobian 7.3 基线定案与 quilt 化备料（`reports/round-73-summary-20261210.md`，含 11 枚 patch 树级等价判据）·
> `Pipeline #1161145` 陈旧件判读与 `abi-compliance-checker` 不阻塞合并的实证、谁在等谁表见 `reports/phosh-pipeline-r73-20261210.md`（含 H25/H26 现态）。
> **📚 第七十七轮（2026-12-11 15:0x–17:4x，4 lane + elden8 上机 + phoc 隔离门；一页 = `reports/round-77-summary-20261211.md`）**：
> lane U 帧序列采样器 `scripts/ux-capture.sh`（`--selftest` 32 PASS）、A 卡片滑清定因（libhandy snap 点靠速度投影 ⇒ 鼠标 6/7 弹回）+ 补丁、
> B OSK 下滑两条根因（`MIN_Y_VELOCITY 1000` 拦鼠标 / docked 无条件写 `screen-keyboard-enabled=false`）、C 外接键盘收敛出件（phoc `a9ea1617` + stevia `bbd507ef` + schema `d6cdc639`，上机 = H42）；
> elden8 已上机（`daba3194…`，行为 = H41）；phoc 隔离门过（在役 `acfd3d9e` 不崩 / 旧件 `109518b4` 崩 / 候选不崩，`PITFALLS #904`）；
> 验收机判化立项 = `TASKS/next/T127.md`（≈70% 动作面可下沉，缺件 `ds-probe`/`uhid-kbd`/`cursor-capture`）；`gate.sh --all` **PASS=22 / FAIL=0 / SKIP=0**，`check-doctor` FAIL=0 / WARN=18。
> **📚 第七十八轮（2026-12-11 17:4x 派发）**：派单 = `.pi/plans/2026-12-11-第七十八轮/{PLAN.md,gate.sh}` ——
> T127 D1 出件（`ds-probe`+`uhid-kbd`，读数 = `reports/t127-d1-tools-r78-20261211.md`）/ E5 触屏标定修 `device-ctl`（`PITFALLS #895` 镜像支）/ aw88461 v2 替换件备料（台账 B23）/ D10 通信（12-12 ping-06 + bot 扫）/ 前摄取帧（gc08a8→csiphy4→csid1→vfe1_rdi0→`/dev/video3`，读数 = `reports/camera-front-r78-20261211.md`）。
> **📚 第八十轮（2026-12-11 20:2x–21:0x，4 lane 全主机侧；设备不可用；一页 = `reports/round-80-summary-20261211.md`）**：
> ① 内核私有改动收束：`kernel-local-ledger --check` **1→0**、候选表 21 行（可上游化 7 / 无上游路径 9 / 需上机 4）、备料 1 件 = `patches/upstream/r80-q6apm-check-20261211/`（门全绿，未发）；
> ② phosh 外接键盘语义 = **不需要新协议语义**（`zphoc_device_state_v1 keyboard=4 since=2` 已在，缺 stevia 候选栏档 / grab / phoc uinput 判据），草案 `out/phosh-extkbd-r80/{ISSUE-stevia,ISSUE-phosh,ISSUE-phoc}.md`；
> ③ 用户态 divert 15 行分流（等上游 10 / 上游可投 3 / 永久本地 2；phoc !830、stevia !344、phosh !2013 实已 closed）；
> ④ 多项目跟踪 13 行（droidloom **v0.1.0-64** 触发已成立；§7 漂移 9 处已同步）；`gate.sh --all` **PASS=41 / FAIL=0 / SKIP=0**。

> **★2026-12-05 第十五轮 → 第二十五轮（一天 11 轮）的逐轮叙事已逐字下沉**（原 `TASKS/NEXT.md` 20–84 行，零删改）→ `sessions/2026-12-05-§4-轮次叙事下沉.md`；抽段区间、sha 对与回滚见 `reports/doc-trim4-20261205.md`。本节只留开放项与指针。

**12-05 收口后仍开放的项（短表；一行 = 现口径 + 指针；逐轮过程全文在上面那行指针里）**

| 项 | 现口径（2026-12-05 第二十五轮收口） | 指针 |
|---|---|---|
| **T108** | **前提被推翻并收口**：ATL 输入无 ABI 缺陷（App 只用 `AMotionEvent_*`/`AInputEvent_*` 访问器）；同轮音频改判 **audible** | `reports/atl-input-r25-20261205.md` · `scripts/atl-audio-probe.sh` |
| **T105** | **★2026-12-09 第六十九轮：覆盖面 11/16 → 12/16**（`setTransitionGroup(Z)V` 桩已实现，spic 转 `ran_ok`；`Restarter` 只出判词，见 `reports/atl-gap-r69-20261209.md`）。ATL 线在跑：默认档 5 枚全 `5-window ran_ok`、真墙①②③已跨过；剩 Unity `0xd8`（守卫只改死法、不改寿命） ；**★2026-12-07 第四十七轮：P0 链产物端到端打通**（P0 前缀缺的两枚 libandroid 访问器补丁已编进：step4 幂等上补丁 + `atl-wrap-repro --check` 缺项=0 判据；`ndk_sample_endless_tunnel` 3-native→**5-window/ran_ok**，阴性对照仍 3-native）| `TASKS/next/T105.md` · `reports/atl-capability-r22-20261205.md` · `reports/atl-p0-e2e-r47-20261207.md` |
| **T57** | 🟢 **2026-12-07 第四十轮收口（取证完成、无可行过法）**：属性面 5 键 + 内核串 A/B + mounts 切片 + SELinux 可达性 + syscall 面全阴性；剩余三格（uname 数值段 / maps 逐事件复读 / libbinder 重编）均裁定不投 | `TASKS/next/T57.md` §「第四十轮 L0 处置」 · `reports/limbus-r36-localversion-ab-20261206.md` |
| **WCN7861（D14）** | **v3 永久退役（被 v4 取代）**：v4 于 `2026-12-07T05:22:22Z` 已投（`Result: 250`、lore 200、patchwork `15060414` `new`），做法 = 既有 `qcom,wcn7850-bt.yaml` 里加 fallback 对 + 对 WCN7861 强制 `firmware-name`，**驱动零改动** ⇒ v3 的 1/2（新建 yaml）与 2/2（`hci_qca` 加匹配项）都不再需要，「解冻三条件」作废。后续 = Luiz von Dentz 已于 `2026-12-07T20:28Z` 回信（3×`[Medium]`，`reports/comm-lane-r63-20261208.md` §1.3）⇒ v5 已备料（`patches/upstream/wcn7861-bt-v5-20261208/`），发送日 2026-12-15（`out/mail-20261209/CALENDAR.tsv`） | `patches/upstream/wcn7861-bt-v3-20261205/` · `reports/wcn7861-bt-ci-20261205.md` · `reports/comm-lane-r34-20261206.md`（通信 lane：质询未答、sashiko `[Medium]` 灌错固件）· `reports/wcn7861-reply-draft-r34-20261206.md`（第三十四轮：答复稿结论=可复用 wcn7850 compatible，v4 只改 binding，风格门 GREEN，未发） |
| **WCN7861 v4（D14）** | ~~**v4 单补丁已备料（未发）**~~ ⇒ **作废（`2026-12-07T05:22:22Z` 已投，patchwork `15060414`；2026-12-08 起由 v5 取代，见上一行）**：只改 `qcom,wcn7850-bt.yaml`（fallback 对 + `firmware-name` 必填，答 sashiko Medium），dt_binding_check 按诊断文本判绿；57/58/59 升级脚本同轮退役 | `patches/upstream/wcn7861-bt-v4-20261206/` · `reports/r35-wcn7861-v4-prep-and-legacy-retire-20261206.md` |
| **droidloom 61 转正** | ✅ **已转正（用户 2026-12-06 批准）**：同窗口二次全跑 14/14 PASS（audio/ime/camera AE/持久性 3/3），设备现态 release=61、Android 17、`cell.json` 53、`--failed=0`、boot_id 未变；55 退为回滚目标（备份 `/root/droidloom-backup-61-20261206-165509`）。首次跑曾 abrupt 复位 ⇒ 6 组判别 0 复位、按间歇/硬件面挂账。**余项已清（第三十六轮）** = 主机重启后四判据全绿（`release=61`/`adb=device`/`cell.json` 53 条 sha 不变/`diff-recipe rc=0`、boot_id `8e4e77db…`→`7be0fca0…`、10 s ready）⇒ 转正线闭环，55 仅作回滚目标 | `reports/droidloom-61-promotion-batch1-20261206.md` · `reports/droidloom-61-reboot-20261206.md` · `PITFALLS/sessions/859-61转正窗口被abrupt复位打断-停cell后色带-无panic.md` |
| **T110** | **★2026-12-09 第六十九轮现查：上游零推进**（仍 `0.1.0-63`、`origin/main` 距离 0、`#106` 零回复）⇒ retire **0** / keep **7** / unknown **0** 不变。**droidloom 下游补丁台账（常设 lane，2026-12-06 立）**：22 行对账到上游 61/63 ⇒ retire 15（其中只有 6 件是「上游已含」，9 件是实验阴性）/ keep 7 / unknown 0；仅存 2 枚源码补丁在 63 上仍缺（text-input `held`、键路由 `key_target`，后者 `#74` 已被上游拒收）；首选投递 = Debian 打包回帖 `#106` | `TASKS/next/T110.md` · `reports/droidloom-patch-audit-r36-20261206.md` |
| **T82** | binding 台账按可修性重分档 45 行；6 枚 `examples:` 排序补丁走 `patches/local/`（不进上游） | `TASKS/next/T82.md` · `reports/t82-binding-batch-r24-20261205.md` |
| **D10 / bot 两面** | 常设：窗 3h47m 人类增量 0；`scripts/mailctl.py` 的 IMAP SEARCH `OR` 真 bug 已修（selftest 9→23） | `TASKS/dim/D10.md` · `reports/mailctl-search-fix-20261205.md` |

> **📚 2026-12-03 各轮（待测项收口轮 / 第三 / 第四 / 第五轮）已逐字下沉** → `sessions/2026-12-05-§4-轮次叙事下沉.md` §B（sha 对：`reports/doc-trim4-20261205.md`）。

### 4.0 维度总表（**唯一派发入口**，2026-11-21 建立）

> 一行 = 一个「大方向」。**派子代理先读本表**：按维度派、不同维度可并行（主机侧），同维度内 ≤2 lane；
> 设备串行由**机械脚本**保证，不靠人工排班（2026-12-04 用户裁定更新，旧口径「需设备的一律由主会话串行执行」作废）：设备 lane 走 `scripts/device-job.sh`（整笔持锁 + journal + `--resume`）或 `scripts/device-lock.sh`（lib 单点锁），子代理可直接上机；`adb`/`fastboot` 一律带 `-s <serial>`。每 lane 交付物必须落 `reports/` + 一句可复核判据。
> 详细沿革（11-18 → 11-21 六个长块）已逐字下沉 → `TASKS/sessions/2026-11-21-§4待办区块下沉.md`。
> **★历次 §4 增量叙事（11-21 → 11-25，6 块）已下沉**：逐字原文在 `TASKS/sessions/2026-11-27-TASKS-4-久积叙事下沉.md`；当前待办只读本表与 §4.0a。
>
> **★常设 lane（用户 2026-11-23 定；★2026-12-02 增「机器人评审」一项）**：每轮并行派发**至少一条通信 lane（D10）** —— 查邮件 INBOX + 我方在 **Mobian（gitlab.com/mobian1/*、salsa.debian.org/Mobian-team/*、droid-juicer MR）** 与 **phosh/phoc（gitlab.gnome.org/World/Phosh/*）** 的 MR/issue 回复；**只读，不回复不外发**（发信/推 MR 仍按 §7 逐次放行）。
> **★机器人评审 = 每轮必扫（用户 2026-12-02 要求）**：sashiko-bot / lkp / syzbot 的回复**不进** patchwork comments（`PITFALLS #814`），2026-12-02 那轮就是用户先发现、我们才去看的。
> 机检入口 = `python3 scripts/bot-review-check.py --series patches/upstream/<系列>`（`--series-dir patches/upstream` 全扫；`--selftest` 77/77；退出码 1 = 有未处理 [High] / 3 = [Medium]/[Low] / 2 = 扫描不完整）；
> 处理完用 `--record <key> --note …` 登记 key（只追加，不改旧行）。**频率：同一系列 ≥30 min 才重扫一次（用户 2026-12-06 裁定：本机资源优先；`--series-dir` 全扫一次 ≈80 次 lore 请求，别连跑）**，重扫时用 `--cache-ttl 1800`；**出 [High] 当轮处理，不许攒**（可先判读+登记处置，再随下一版修）。只扫**真投过**的系列（`logs/sent-*` 或 `SENT.md`）；只有 dry-run 的系列记「未投递」不算未核。
> **✅ 覆盖缺口已修（2026-12-06 第三十六轮工具 lane）**：`patch_mids()` 增**第 4 来源**（`out/` 真发记录反查，判据 a 本地定位 + b 入口信 Subject 比对 + c 取不到就不归属），归属结论落 `versions/bot-review-sent-mids.tsv`（下一轮零反查；`--no-sent-records` 一键退回改前行为）。全扫未核 **41 → 33（消 8、新增 0）**；同一趟**新暴露 48 条存量未处理结论**（High 11，均为 2026-10/11 的老线程，逐系列见报告）⇒ 退出码从 2 变 1，属**真红不是假红**。残余 33 条**没有一条是第 4 来源漏的**：类 A 6 条（目录里有真发记录但来源 1/2 的文件名/裸 MID 形态读不到，如 `dsi-phy-muxes-v2` 的 `logs/40-sent.txt`）、类 B 19 条（自述未投递/冻结/草稿 ⇒ 应按「未投递」而非「未核」，要改口径）、类 C 8 条（无任何自述证据，需人工判）。另查清：原列的 `elden-dts-v12-20261201`/`wcn7861-bt-binding-20261204` **从未投递**（不是假缺口），只有 `pstore-ram-initrd-overlap-20261116` 属真缺口且已归属成功。判读与复现命令 → `reports/bot-review-mid-coverage-r36-20261206.md`。
> **★ 同轮二次收口（`reports/bot-review-unverified-close-r36-20261206.md`）**：未核 **33 → 20**，另把 **10 条「未投递」**从「未核」里摘出来（读系列 README/SEND 自述，单列计数、**不计入 rc=2**，且只在「一条 MID 都取不到」时才启用）；类 A 6 条全消（`40-sent.txt` 形态 + 全角冒号裸 MID）。`--self-test` **81/81**（+4 条，变异对照：关掉未投递判定 ⇒ 79/81 红在两条）；顺带清掉 mdss-v5 两条新增未处理（v6 已修）⇒ **未处理 0**。残余 20 条 = 类别 C（既无 MID 也无自述；4 条有候选但 judge-c 拒、16 条无候选）⇒ 下轮逐条 lore `?q=` 现查（每轮 ≤10 请求，串行），查到就补 `logs/sent-*.txt`，查不到就在该系列 README 写「未投递」。
> **★2026-12-06 同轮 [High] triage 读数（本行 = 最新）**：r36b 的 **High 11 条全部判读并登记**（true-fixed 8 / true-open 2 / false-positive 1；2 条 true-open 修法 >30 行且其一「修已在飞」⇒ 本轮不改代码，归 M2/P3 与 M2 新单枚）；复扫 `--series-dir patches/upstream --cache-ttl 1800` 读数 **未处理 0（High 0 / Medium 0 / Low 0）**，`未核 33` 与覆盖结论同前；报告 → `reports/bot-review-triage-r36-20261206.md`。
> **D10 逐轮读数 → `TASKS/dim/D10.md`**（2026-11-30 的 g/h/i/j/k/l/m/n/o/p/q 各轮：窗口、判定词、全账路径都在该文件的「复扫轮次读数」表；本表不复述，避免两处漂移。**常设 lane 硬规则见上一行**）。
> **📚 12-01 / 12-02 的「四条 lane 产物」叙事块已逐字下沉** → `sessions/2026-12-05-§4-轮次叙事下沉.md` §C。
> **★2026-11-26 拆分**：本表只留「号 / 维度 / 状态 / 详情」；**开放项、需设备、权威指针逐行在 `TASKS/dim/D##.md`**
> （每份 = 拆分前原行逐字；索引 = `TASKS/dim/README.md`）。要看某维度的现状全文就点进去，别在本表里塞长文。

| # | 维度 | 状态 | 详情 |
|---|---|---|---|
| — | **已收口 48 项（前批 29 + 本批 19：T6、T38、T46–T48、T50、T52–T55、T59、T61–T66、T68）原文逐字下沉** | ✅ | `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` |
| **D1** | 设备日常化与运维 | ✅ | `TASKS/dim/D1.md` |
| **D2** | 上游化（主线 + Mobian） | — | `TASKS/dim/D2.md` |
| **D3** | 输入法与桌面体验 | ✅ | `TASKS/dim/D3.md` |
| **D4** | 安卓共存 / G2 | — | `TASKS/dim/D4.md` |
| **D5** | 脚本与工具卫生 | ✅ | `TASKS/dim/D5.md` |
| **D6** | 文档与踩坑精简 | — | `TASKS/dim/D6.md` |
| **D7** | UEFI / Gunyah（非主线） | — | `TASKS/dim/D7.md` |
| **D8** | G3 x86 / Steam | — | `TASKS/dim/D8.md` |
| **D10** | 通信跟踪（常设，每轮必派） | — | `TASKS/dim/D10.md` |
| **D9** | 主机稳定性与取证 | — | `TASKS/dim/D9.md` |
| **D11** | 设备发热 / 功耗 | — | `TASKS/dim/D11.md` |
| **D12** | 会话整体重启风险（Firefox「崩溃」真因） | ✅ | `TASKS/dim/D12.md` |
| **D13** | Phosh 边缘侧滑返回手势 | 🟡 **手感已正常（用户 2026-11-28 确认；★2026-11-30 追加：横竖屏转换场景真手指验收通过）；剩余 = 动画 + 事件不透传，二者都归 phoc** ⇒ 上游 MR **已转 `Draft:`**（维护者裁「`back` 在 Linux 无概念 ⇒ 先立 Wayland 协议/工具包层，代码后补」，见 T35/T37） | `TASKS/dim/D13.md` |
| **D14** | 数据线(SDP) 充电限流 100 mA ⇒ 净放电 | ✅（2026-11-28 ③ 反向接法上机结项：PD 9 V/1.3 A 供电成立，顺手修 `charge-watch` 两处误动作） | `TASKS/dim/D14.md` |
| **D15** | 每次输入测试都拉起新的 Firefox 窗（用户 2026-11-25 报） | 🟢 | `TASKS/dim/D15.md` |
| **D16** | 我们自己 patch 过的 systemd 单元没部署到设备（`verify.sh` 的 5 条 FAIL 背后） | ✅（2026-11-27 晚：传感器竞态固化成 `elden-sensorproxy-sync` + deploy §19 四件判据，真重启与失败路径双验） | `TASKS/dim/D16.md` |
| **D17** | 开机早期两个 A/B 守护单元都踩「块设备还没枚举」 | ✅（2026-11-28 父代理复核本 boot journal：`qbootctl-mark: slot b marked successful (after 0 x 2s wait)` + `ab-mark-successful` 读到 `_b` 零写盘幂等，无 FAIL 单元） | `TASKS/dim/D17.md` |
| **D18** | 自研「键盘设置」GUI（用户 2026-11-25 提：震动强度 / 词库引擎 / 按键声音 / 自定义功能键） | 🟡 | `TASKS/dim/D18.md` |
> **D18 上游化评估（2026-11-30）**：`archive/20261219-reports-old/d18-upstream-eval-20261130.md` —— 震动强度的 udev 规则在 Debian sid `feedbackd 0.8.11-1` 里已有（我们的只是 trixie 0.8.2 的 workaround）；按键声音是上游内容缺口；词库引擎/功能键该去贡献 MR 而非新开 issue。 **落地**：设备 feedbackd 已升 0.8.11-1 并删掉本机 udev workaround（`archive/20261219-reports-old/feedbackd-0811-upgrade-20261130.md`）。
| **D20** | 下载通道（rayburst/aria2）GitHub release 302+SAS hang | 🟢 过时（2026-11-28 用户裁决：不再跟踪，删待办项；原取证留档） | `TASKS/dim/D20.md` |
| **D19** | 无人值守上机闭环（BL ⇄ Linux） | ✅ | `TASKS/dim/D19.md` |
| **D21** | Gunyah 线现状 （拓展项，用户 2026-11-26 要求「至少一个 lane 负责 gunyah」） | ✅ | `TASKS/dim/D21.md` |
| **D22** | 核实「传感器驱动有问题」这个说法（用户 2026-11-26 要求单独 lane 核实） | ✅ | `TASKS/dim/D22.md` |
| **D23** | 崩溃取证通道（用户 2026-11-26「先修取证」） | ❌ **关闭（2026-12-01 用户裁决：kdump 实测 4 轮无 vmcore ⇒ 测不到就不要了）**；保留降级能力 = 串口抓「崩溃前」输出 + journal boot 边界 | `TASKS/dim/D23.md`、`archive/20261219-reports-old/d23-kdump-20261201.md` |
| **D24** | droidloom 附属仓库整理 + 上游缺陷/社区分叉评估（用户 2026-11-26 设常设 lane；**首轮已收口 2026-11-26，待办见行内**） | 🟡 第三轮已收口（J1 5/6 在位、004 已补回、上游 55 零成本）；横竖屏根因已锁 ⇒ 上游 #79 + 本机 `T73`；**2026-12-04 `#74`/`#79` 均已回帖**（读数取 55，`#79` 给出旋转证据、`#74` 报本机复现不出）；余 = 等 base > 0.1.0-49 再复测 57+ | `TASKS/dim/D24.md`、`archive/20261219-reports-old/droidloom-7479-device-20261204.md` |
| **D25** | 应用网格长按菜单：标记「适合移动应用」+ 卸载（用户 2026-11-30 需求；**两项在机可用 + 真删已验证 + 标记项已投上游 !2013**） | ✅ 2026-11-30 收口（用户实测卸载 Zutty 真删；标记项 MR [phosh !2013](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013) pipeline 18/18 绿） | `TASKS/dim/D25.md` |
| **D26** | 真机交互抽检（**常驻**，用户 2026-12-10 交办：模拟日常与开发情景、定期抽检） | 🟡 在跑（机检 `ux-probe.sh` + user 级 6 h timer；首轮 PASS 12/FAIL 1/SKIP 2，FAIL=S4 orientation=undefined） | `TASKS/dim/D26.md` · `TASKS/UX-FIELD.md` |

**维度互斥/依赖**：D1 必须先于 D7（ESP 在机的面）；D3④ 与 D1 共用一次上机窗；D4 与 D1 争同一收发窗口（**分时**）；D2 的 G7 与 D4 不可同轮（都要 a/b 槽控制权）。


### 4.0a★ 2026-11-27 本轮收口（含 #### 4.0a★N 夜间增量；原文逐字已下沉）

> 本节原文逐字下沉 → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §B（2026-11-29 拆分，零改写）。

### 4.0a 现役待办（2026-12-08 第六十三轮时点；**唯一权威 = 本节 + 各行指针**）

> 只列「下一步可执行」的项；已完成项不在这里复述（它们在各维度文件与 `reports/`）。每条 ≤ 半天，除非标注。
> **★2026-11-29「对齐最新」路线指针块（T61，19 行）已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §C。

| # | 待办（一句话） | 状态 | 指针 |
|---|---|---|---|
| — | **已收口 48 项（前批 29 + 本批 19：T6、T38、T46–T48、T50、T52–T55、T59、T61–T66、T68）原文逐字下沉** | ✅ | `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` |
| **T55** | droidloom 里 OSK 退格失效 | ✅ **2026-12-03 用户真机验收三条全过**（Android `⌫` 删、Android `Enter` 生效、桌面 foot `⌫` 仍删）。根因 = OSK 编辑键发 vk 私有顺序码 174（`PITFALLS #826`）；修件 `bc9f7ed0…` 在机 | `TASKS/next/T55.md`、`archive/20261219-reports-old/t55-fixb-device-20261203.md` |
| **T7** | 上游 DTS v10 在飞（v11 仅 cover 备料） | 🟡 **判据更新（2026-12-06 D10 现查）**：v10 `1/2` 已 Applied（`65f5541`）、板级 DTS 本体也已 Applied（`ca0eb21c`，内容是 **v7**）⇒ 「12-10 静默才 ping」**作废**；现未知量 = **v10 `2/2` delta 要不要发**（patchwork `15024580` 仍 `new`；先做完 `D12` 逐 hunk 比对，不得重投 v10）⇒ **12-06 14:04Z 已实发 delta**（`Result: 250`×2，MID `<20261206140441.3420706-1/-2>`，全账系列 `SENT.md`）⇒ 现只等归档/patchwork/评审 | `TASKS/next/T7.md` |
| **T44** | droidloom 用户态「直接 Ubuntu 编译」立项 | ✅ **2026-12-05 用户验收通过**（真手指输入/Android ⌫/应用切换正常） | `TASKS/next/T44.md` |
| **T49** | 宿主 OSK 数字键盘没有「切回 9 键」入口 | ✅ **2026-12-03 用户验收通过**（🌐 布局菜单 → `Keypad`；9 键入口常显补丁在机） | `TASKS/next/T49.md` |
| **T51** | 自建原生 apk 包管理器 | ✅ **验收通过（12-03 机判+点选；12-05 用 `~/下载/elden-gui-test.apk` 实测 cell 内装/卸提示窗）** | `TASKS/next/T51.md` |
| **T41** | Mobian 上游化通道 | 🟡 账号/分支就绪：fork `mobian-sm8750-7.2`=48bccc69 已推（基线 v7.2.15，+41197/−719），issue #61 已追问 MR 目标分支/LTS 代次/Source 命名/quilt-vs-树内；余 = 等维护者回复后开 MR | `TASKS/next/T41.md` |
| **T28** | phosh：输入法弹窗「键盘意图」上游化 | 🟡 P2 件已出并留在役（T2/T5 协议层 PASS ×2）；**★2026-12-09 第六十九轮：断点落到函数+行号** = `phoc_input_popup_update_position()`（`input-popup.c:83`）三个早退 `:90/:95/:102` 任一命中 ⇒ x/y 恒 (0,0) 且 `text_input_rectangle` 永不发（T3 缺席同源）；真桌面最可能门D（focused surface 是 layer-shell）或 `relay.c:231` 门A ⇒ 已给一条可上机区分实验（`reports/t28-relay-r69-20261209.md`）；余 = 该实验 + 人工解锁一次后按报告「一条龙」复跑 | `TASKS/next/T28.md` |
| **T29** | phosh 手势交互/视觉打磨 + 上游化（U1–U6 已起草，逐件待裁） | ✅ 2026-11-30 收口（U1 已投 gmobile !131 且标题对齐 commit 前缀、U2 用户否掉、U3/U4 `pending_accept`=48 设备 px 已取齐并在机验证、U5 挂协议层、U6b 不发） | `TASKS/next/T29.md` |
| **T35** | D13 吞事件 + 返回动画走上游 | ⏸ 等 phoc #125 维护者回复（MR 已转 Draft） | `TASKS/next/T35.md` |
| **T36** | D13 人手验收 3 项 | ✅ **2026-12-03 全部通过**（横竖屏侧边返回 + OSK 弹出时左缘滑动 + 全屏视频内滑动；机判入口 `gesture-apk-flows` 同轮通） | `TASKS/next/T36.md`、`archive/20261219-reports-old/t36-e2e-20261202-b.md` |
| **T57** | Limbus 被 AppSealing 判 root（判据指到 /proc/self/mou… | ✅ 已收口（取证期）⇒ 原文逐字见归档 §1；**★2026-12-09 第六十九轮：路线裁决 = 推荐放弃在 droidloom 上过关**，四条剩余路线（image identity/props、cell mount 残 31 条、完整性/GMS、放弃）各带推翻条件（`reports/limbus-verdict-r69-20261209.md`） | `TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md` §1 |
| **T58** | 输入法语音输入 | ✅ **2026-12-03 用户裁定：采用之前的实测结果**（无人 E2E PASS + OSK 语音键桥协议级 PASS + 真人口述曾上词）；当前设备无可用声音 I/O 期间不重测 | `TASKS/next/T58.md` |
| **T60** | phosh 系 0.46→0.59 对齐（已由 T66 整批上机） | ✅ 2026-11-29 晚收口（父代理复跑 ime-single-stack C1–C9 FAIL=0） | `TASKS/next/T60.md` |
| **T67** | 内核 LTS 重放（仅作 Mobian MR 前置）：主机侧已出件、未上机 | 🟡 **主机侧已出件 + 2026-12-03 已上机首验（零写盘）**：引导面 GOOD（`uname -r = 7.2-sm8750`、磁盘根、1494 模块与 UTS 配对、`--failed=0`、context fault=0），**显示面 BAD**（无 card0、`msm_dpu` 绑定行 0 vs 基线 10、phosh=0）⇒ **2026-12-03 16:5x 已翻绿**（T101 的 `0004`+`0005` 修完后同一类件上机：card0/DSI-1 connected/面板绑定/msm_dpu=10/phoc=1/回归 7P0F3S + **用户人眼确认无竖带**）⇒ 「已上机验证」成立，但证据必须写明含 `0004`+`0005`，不是 11-29 pristine 件（`archive/20261219-reports-old/t101-dsc-device-20261203.md`）；余 = Mobian MR 投递（§7 逐次批准）+ LTS 件 reboot 卡 droidloom 收尾。原下一步口径保留：T101 草案（initcall_debug/dyndbg 取 probe 返回值 + 换 7.3.6 DTB 对照）。原「T41 前置」已解除 | `TASKS/next/T67.md`、`archive/20261219-reports-old/t67-lts72-device-20261203.md` |
| **T69** | 跟上游内核差量（a830 已进 mainline：A 类可删 ~330 行 / B 类 8 处适配） | 🟡 B1 chip id 已上机（vk199）；**B3 已做（2026-12-01 只读取证：fuse `0xe8`=232 ⇒ speedbin 2，`supported_hw=BIT(2)`）**；chip id 口径**已定案 = `0x44050001`（2026-12-01 用户裁决，Mesa 侧走回移、已在机 vk199）** | `TASKS/next/T69.md`；**★2026-12-03 对 v7.4-rc4 重放判定（只读+草案，未编译未上机）**：A 类全部成立且多出 1 处（`a8xx_gpu.c` CGC 写）；B 类 10 项（8 项需动作）在「fuse 0xE8=232 ⇒ bin2」前提下**全部照抄上游**；C 类 5 项里 4 项仍必须本地（gdsc flag / PCIe ACTIVE_WAKEUP / board zap firmware-name / gpuss 冷却），C3 跟上游删；3 枚草案 `git apply --check` 通过 | `TASKS/next/T69.md`、`archive/20261219-reports-old/a830-upstream-diff-20261129.md`、`archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md` |
| **T70** | Mesa 缺 Adreno 830v1 表项 ⇒ 解锁 GPU chip id 0x44050001 | ✅ 2026-11-29 晚收口（5001 上机 + vk199 持久化，830v1 硬件渲染） | `TASKS/next/T70.md` |
| **T56** | §7 M 系列 5 条漂移已逐行合并 | 🟢 已结项（事实消解）：五行已合并；~~①补 ping/作废重做待用户裁决~~ → 2026-12-01 收敛 = A2 v3 已于 2026-11-29T09:19Z 实投（`archive/20261219-reports-old/battmgr-v17-send-20261129.md`，MID `20261129091917.1324744-1`）⇒ 二元不再存在；余 = 等维护者，12-09 时间闸后再议 ping | `TASKS/next/T56.md` |
| **T71** | 设备 apt 更新（安全档） | ✅ 2026-11-29 晚已执行（116 升/0 删；自编件与内核不受影响） | `TASKS/next/T71.md` |
| **T37** | 四处上游线程跟进（常设 D10 顺带）：gmobile !131 review、droidloom #69 表态、phoc… | 🟡 常设跟踪；已投 fd.o #343（opened）+ 酷安 2 篇；gmobile `!131` 标题已对齐；`stevia!344` 已 closed 搬 #127；余 = `phoc!829` 归档复核（等协议层结论）+ `phoc#125` 搬运待裁。**手势协议外部参考与 keysym 否决记录**（pointer-gestures 三阶段先例、phoc `layer_surface_effects_v1`、river、at-spi）= `archive/20261219-reports-old/gesture-protocol-references-20261201.md` | `TASKS/next/T37.md` |
| **T72** | 自编 phoc 0.59 的 Xwayland 路径被编成构建 staging 目录 ⇒ 设备无 X11 | ✅ 2026-11-30 收口：正解 = wrapper 加 `WLR_XWAYLAND=/usr/bin/Xwayland`（phoc 0.59 **无** `xwayland-path` meson 选项，`XWAYLAND_PATH` 编在 wlroots 0.20 subproject）；`xwayland` 已进 `deploy-desktop-shell.sh` PKGS、`verify.sh` 加 F3 判据、规避软链已删、两轮重启复核 | `TASKS/next/T72.md` |
| **T79** | 上游评审风格整改（guidog 关闭 phosh!2013 并点名：先问落点 / 砍噪声 / 人工把关） | 🟡 5 件已落地：语境提取报告 + 技能 `upstream-pr-etiquette` + 4 MR 审计 + 评审归档表 + issue 标签面；**投递已由用户手工完成并复核**（`p-m-s#143` 落地、`stevia!344` closed 且搬 #127、`phosh!2005` 描述+commit trailer 齐）；余 = `phoc#125` 搬运/关 MR 待裁；**历史回帖逐条归档（9 对象 / 12 条，真值非「30+」）= `archive/20261219-reports-old/t79-reply-archive-20261201.md`，表在 `patches-userland/upstream/review-log.md`**；**p-m-s#143 已被关闭（撞 2023 的 #26）⇒ 投前查重硬门 = `--find` + 技能 §1.6 + `PITFALLS #802`**；`stevia#127` 已取证（6 格矩阵实做 4 格 / 0 复现 / 旧前提被推翻）= `archive/20261219-reports-old/stevia-127-trace-20261201.md`，回帖草稿待放行；**★2026-12-01T17:0xZ 时效性核查（live）**：polish-pack 7 件中 **3 件失效**（`stevia-344-description.md`、`pms-issue.md`、`comment-before-edit.md` 半失效）+ **phosh!2005 优先级变了**（`guidog` 11-30T21:13Z 给了 **4 条代码级 inline**，我方 0 回 ⇒ 先答代码再谈描述）⇒ 修正后余量 = ~~① 回 phosh!2005 4 条 inline~~ **2026-12-01T10:09Z 已办**（commit `d08d1247` 推到 `monitor-power-mode-unavailable`、描述补 addendum、回帖 note `2952911`；pipeline 1156439 跑中）② `phoc#125` 等用户裁 ③ `stevia#127` 补 Wayland trace + 最小复现客户端（明细表 = `TASKS/next/T79.md` 末节；未回台账 = `review-log.md` B.2） | `TASKS/next/T79.md` |
| **T80** | 设备自动化调试/控制基础设施（消灭「只能物理按钮/真人手指」） | 🟡 `device-ctl` v2+put/get（selftest 72/72）+ `device-regression.sh`（--ui 10 PASS）+ P1 接入 4 文件；GTK4 行激活、cc 切页视觉耗时、**「听见」三段判据**均已打穿（PASS/FAIL/SKIP 三态上机）；余 = 撕屏取证与音色听感（归人）+ 两条工具缺口；**★2026-12-03 AT-SPI 语义点选试点已做**：`a11y-act` 纯语义点击**成立**（实测打开 Hidden Apps，无坐标）、GTK4 行 action 为空**仍不可语义激活**（#799 同源）、第三方 app 有 extents 而 phosh 自身无 ⇒ 建议立项 `a11y-click`(extents→tap) 与 `device-ctl kill-by-name` | `TASKS/next/T80.md`、`archive/20261219-reports-old/t80-atspi-pilot-20261203.md`、`reports/acceptance-automation-r28-20261206.md`（触屏/音频/输入法自动化验收 + tap 坐标修复）；**★2026-12-07 第四十四轮：`a11y-click` 已接入统一入口**（`device-ctl a11y-click NAME --origin DX,DY …`，中转 `scripts/a11y-click.py`，无 `--yes` rc=3、`.py` 的 rc 4/5/6/7 原样透传；selftest 95/95；上机正控 `window_clicks` absent→1→2、负控四档不动；已知边界 = 子节点 extents x/y 恒 0，只有 window 级矩形可信）= `reports/a11y-click-r44-20261207.md` |
| **T81** | 部署脚本的裸 `scp` 切 `device-ctl put`（#800 防呆下沉到部署路径） | ✅ 2026-11-30 20:36 结项：§16/§13/§25/`--install-uinput` 四处全切；`deploy --check` MISS=0、6 件设备 sha 与仓内对齐、两处阴性对照（0 字节源 ⇒ 该节 `no`、旧件不被破坏） | `TASKS/next/T81.md` |
| **T73** | droidloom 旋转后合成空间/窗口不跟随（用户 2026-11-30 报）：上游 issue **#79** + 候选修复已贴；本机补丁已出件 | ✅ **2026-12-09 第六十九轮：release 61 上不复现**（旋转每步触发 `xdg_toplevel.configure`、`mBounds` `1902×2898 ↔ 3039×1761`、两向截图无拉伸、90→normal→90 逐项一致；判据脚本 `scripts/droidloom-rotation-check.sh` 可复算，对 12-04 旧读数仍判 RED）⇒ `reports/droidloom-rotation-r69-20261209.md`。历史：🟡 补丁出件（抽取单测 3/3）；**未上机**（composer 是 Soong-only，本机无 AOSP 树）；PR 通道被拒；**2026-12-04 已按作者要求回帖**（截图+`WAYLAND_DEBUG`+`logs -n 300`，`xdg_toplevel.configure`=0 ⇒ 主因落在 phoc 不重配 maximized 窗口，`issuecomment-7407615450`）；57+ 复测受阻 base-49 | `TASKS/next/T73.md`、`archive/20261219-reports-old/droidloom-7479-device-20261204.md` |
| **T74** | 凭据真源 = keyring：fd.o/GNOME/salsa 三个 PAT 都在位且 200；fd.o #343 回帖被 spam 风控挡 | 🟡 凭据已核（三面 200）；**fd.o #343 实质回复已投出**（网页路径 note `3818137` + API note `3818229`，07:37Z，报备 `out/mail-20261130/SENT.md`）；余 = 等对方回应 + 出 `wp_navigation_intent_v1` interface XML RFC | `TASKS/next/T74.md` |
| **T75** | 状态栏下拉亮度条偶发丢色（调节正常） | ✅ **结案：设计行为**（自动亮度开 ⇒ `has-origin=FALSE` ⇒ 不画填充；上游 `cfb5bf4c` 有意） | `TASKS/next/T75.md` |
| **T76** | 设置交互（实为 gnome-control-center 48.4）：首行恒高光 / 切页延迟 / 点太快只高亮不切换 | 🟡 ① `:hover` 残留（设计）② **已机判×2**：建面板 8–141 ms（中位 15–25）+ 换页视觉落定中位 158–211 ms（净 50–110，通道 103）⇒ **cc 侧不足以解释「明显延迟」** ③ **已结案 = 8 px 拖动阈值**（25/25 不丢，阳性对照会红）；余 = 真手指触摸链 / OSK layer、phosh 快速设置 revealer 排队（另一套判据） | `TASKS/next/T76.md` |
| **T77** | 震动强度 UI 入口 | ✅ **入口已恢复**：应用网格「Mobile Settings → Feedback → Haptic strength」；控制面 `feedbackd max-haptic-strength`(0–1)；第二入口自研「键盘设置」；未做小项 = 应用网格重复「键盘设置」两份 .desktop（删旧份或 NoDisplay，并改 `deploy §23` 判据为「只有一份」） ；**★2026-12-07 第四十五轮：网格去重已真正落到设备**（v0 `.desktop` 与仓内 sha 对齐 `db82cfd7…`、`NoDisplay=true`、§23⑤ 可见条目 = 1、负控翻回 `false` ⇒ 2 条会红）⇒ 「未做小项」结项，余仅「震动等级手感」归人 | `TASKS/next/T77.md`、`reports/kbd-grid-dedup-r45-20261207.md` |
| **T78** | 装/自编 `phosh-mobile-settings`（震动强度面板缺席的真因） | ✅ **已上机 `0.55.0-elden1`**；用户实测 Feedback 面板正常；余 = 震动等级手感（用户「后面调」） | `TASKS/next/T78.md` |
| **T82** | 板级 DT/驱动上游规范**差集**（合规 ≠ 完整）—— 行内叙事已逐字下沉 | 🟡 门禁 + 台账已落地（读数与余项见 §B-1） | `TASKS/next/T82.md`；原文逐字见 `TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md` §B-1 |
| **T83** | 私有固件 blob 可替代性分级（20 件 = A 7 / G 5 / H 8；总 12–20 人日） | 🟡 零成本 3 件已备件：`scripts/firmware-swap-a-class.sh`（`--check/--apply/--rollback/--selftest` 全绿，本轮只 dry-run）＋上游候选件 sha 表；**两处更正** = vpu35_p4 裸名是 WHENCE Link 别名、上游件是 QC **test key** 签名（「可分发 ≠ 可直接换」）、skl_hda 属 dpkg 不 unlink；**A 类 haptic 已变我方产物**（`tools/fwgen/aw86927-waveform.py` parse→emit 逐字节相等，4 profile 过驱动校验链）；BDF 容器可裁剪/重打包（2.25 MB→113 KB，载荷逐字节同）+ **新发现**：容器里 board 名是 `device=1107` 而本机 PCI `17cb:110e`（精确匹配 `core.c:353-357`）⇒ 光改 `board_api1_only=false` 无效；**ACF 命题消解**：原件 1792 B **本身就是仅 REG**（4 段全 `data_type=4 ACF_SEC_TYPE_HDR_REG`，无 DSP 段），`tools/fwgen/aw88461-acf.py verify` = `emit(reg)` 逐字节等于原件（sha `9f2a14b4…`）；驱动 `aw88395_lib.c:562/:1140`、`aw88461.c:233-249` 无 DSP 必填。**haptic 已真上机**（设备件改 `7f81d4b1…`，备份在 `/root/fw-backup-20261201/`，rebind 后无 `-EILSEQ`，manifest 记 `selfmade`）；**BDF 判明当前内核不可行**（`board_api1_only=true` + 容器名 `17aa/e0e6`≠实机 `17cb/110e`）；**ACF 为 no-op**（与原件同 sha）；余 = BDF 需先改内核+重做容器 | `TASKS/next/T83.md` |
| **T84** | phosh 触屏交互缺口补齐，第一步 = 旋转意图「建议按钮」（3–5 人日，不加新协议） | 🟡 第一步落地（host 侧）：`wt/t84-rotation-suggest/` 纯三态机（`rotation-suggest.c/.h`，|pitch|≥40°/300 ms/|z|<0.85 g/5 s 超时）+ manager 第三态（锁定仍跑传感器）+ `suggested-transform` 属性；`scripts/rotate-suggest-test.sh` 基线 7/7 + `--selftest` 三种坏配置全转红；**UI 第二步已落**（`PhoshRotateButton` 继承 `PhoshLayerSurface` TOP 层 + 锚点几何纯函数，机判 **23 checks 全 PASS**、两种写反注入全红；全量 meson 仍缺 `libecal-2.0-dev` 等 dev 包）；**已对上上游需求件**：phosh `#1165`「Add a Rotate Button」open（2026-03-24），已在 #1165 回帖（note `2953074`，988 字符）；余 = 设备窗 + 等维护者答复落点 | `TASKS/next/T84.md` |
| **T85** | 触屏协议/意图基础设施：跟 `xdg-nav`（fd.o #343 + Guido 已表态）与触觉/取消语义缺口 | 🟡 RFC 草案已出：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml`（**wayland-scanner 三连绿**，父代理删掉了多余的 global `destroy` event）+ `README-rfc.md`/`CHANGES-needed.md` + 7 组查重（HTTP 码记录）；**原型已出**：`0001-phoc-xdg-nav-v1-server-prototype.patch`（7 文件 +601 行，父代理 `git apply --check` 干净，三单元 ninja 零错；全量 ninja 卡存量 wlroots text-input 不匹配）+ `demo/mininav.c`（父代理实编 **DEMO BUILD OK**，需 `xdg-shell` 生成码 + `--libs` 后置）；**原型已出并过风格/门禁**：phoc `xdg-nav` 服务端原型补丁（apply 干净）+ `demo/mininav.c` 实编通过；余 = 等 agx ack（fd.o #343 notes 匿名 401，需登录复核） | `TASKS/next/T85.md` |
| **T86** | nt36536 系列在本机 **probe 不起来**：板 DT 缺 `reset-gpios` + `vcc`/`iovcc`，而系列 core 强制 `devm_gpiod_get("reset")` ⇒ 已发 v2 在唯一 in-tree 用户上不可运行（热插拔实测 `failed to request reset GPIO: -2`） | 🟡 **两处已定因**：① DT 缺 `reset-gpios`/`vcc`-`iovcc` 而 core 强制 `devm_gpiod_get("reset")`；② **patch 0003 的 SPI 读帧**（`spi_write_then_read` 两段 transfer vs 本地单枚全双工 `len+1`）⇒ trim 读回 tx 字节、`fw_identify` `-ENODEV` 且静默。✅ **2026-12-03 定因收口**：**v3/v4/v5 已实发**（v5 7/7 250，旧「已发 v2」前提作废）；vendor DT 取证完成（live `fdt` 12 条属性 + `dtbo_a` entry 51 的 11 条属性）⇒ **`reset-gpios`/`vcc`/`iovcc` 在设备上根本不存在 ⇒ A（板 DT 补全）无对象 = B（驱动 optional）**；v6 备件已出（7 枚只改 Subject/changelog，code 段与 v5 逐字节相同）但**先不发**（v5 才 1 天、维护者无意见）。余 = 真手指 `evtest` 验收（= `TASKS/HUMAN.md` H5，设备窗项）；原并行的「OSK 四类真人样本」（H6）**已作废**（2026-12-08 L0 裁定，断点在 phoc input-method relay，判据见 `reports/g1-38-osk-autoshow-relay-20261206.md`） | `TASKS/next/T86.md`、`热插拔验证报告（`reports/` 下 `nt36536-patch7-hotplug` 前缀，lane 完成后落盘）` |
| **T87** | OSK 没有「收起」入口 | ✅ **2026-12-03 用户裁定：暂不需要收起键**（下滑手势 + DBus 已够；T1/T3/T4 取证已完成） | `TASKS/next/T87.md` |
| **T88** | 桌面栈基线对齐到官方包 | 🟡 **2026-12-03 用户裁决：长期基线 = 对齐发行版全量包**，并以此重提 Mobian 设备支持请求；不需要备份介质；mesa 能直接用高版本就不 hold。**查重+备料已完**（Mobian 全组无第三方 sm8750 先例、上游已转 7.3 线、payload 惯例 = `debian/patches/<soc>/` quilt；唯一零决策贡献 = `droid-juicer` 缺 `lenovo,*` 配置）⇒ **待你放行投递** | `TASKS/next/T88.md`、`archive/20261219-reports-old/mobian-device-request-20261203.md`；**★2026-12-03T03:18Z 已投（新 PAT）**：`#61` 标题+正文改为 forky 全量基线（PUT 200，update `03:18:25Z`）+ 评论 note `841141`（201）；旧 PAT 已删。余 = 等维护者选定 7.2/7.3 与先后顺序，以及 `droid-juicer` `lenovo,elden.toml`（gitlab.com，可独立提）；**★2026-12-03 droid-juicer 半程**：`lenovo,elden.toml` 已按 manifest 16 件写出（DT compatible `lenovo,elden` 已核）；**★12:0x 源码定因完成 + 两处事实更正**：`partition` 走 `/dev/disk/by-partlabel/<p>`（A/B 先看 `/dev/mapper/<p>_<slot>`），super 机型须写 `dynpart = "super"`（工具自己起 `make-dynpart-mappings`），destination = `/lib/firmware{,/updates}`；**「liblp 不可读」是 `scripts/android-super.py` 对块设备取 `st_size=0` 的 bug（已修，回退 lseek）**；live `vendor_a` 只有 1/16 件、原厂清单同样没有那 15 件 ⇒ 16 件出处本机无法复核；已落 `lenovo,elden.toml`（加 dynpart、origin 补到 `firmware/<子目录>`）+ `MR-DESCRIPTION.md`（含「机制已验/整表未验」）⇒ **未 push、未开 MR**；全账 `archive/20261219-reports-old/droid-juicer-source-analysis-20261203.md`、`archive/20261219-reports-old/droid-juicer-elden-20261203.md` §5 |
| **T89** | **GPU（Adreno 830）主线 Mesa 不认 chip id `0x44050001`**：forky `mesa 26.2.7` 打 1 行 device-table 补丁后本机重编并替换 2 个文件 | ✅ 2026-12-02 21:00 收口：`GL renderer: Adreno (TM) 830v1`、`unsupported GPU id` 计数 0、`systemctl --failed` 空；关键坑（soname 必须 `26.2.7-1`）= `PITFALLS #820`；余 = 上游化（受「暂不发信」限制） | `TASKS/next/T89.md` |
| **T90** | **电源键无法点亮屏幕**（phosh 0.59 无 shell 侧 unblank：`on_power_button_pressed()` 按下分支空转、全树无 `AddUserActiveWatch` 消费端；点亮只靠外部 `SetActive(false)`，本机补偿件 `elden-unblank` 订阅的 watch **一次性** ⇒ 第一次能亮、之后不亮） | ✅ **已上机（2026-12-02 22:0x）**；**2026-12-05 用户确认电源键唤醒正常**，遗留「熄屏时触摸唤醒」拆台账 `D13`（低优先级）：修件（每次 fire 重新武装）部署 + 服务重启；实机注入 `KEY_POWER` 三连过（`fires` 1→5、`dpms` 随按键正确翻转、每次重新武装新 id）；顺带 `mem_sleep` 钉死 s2idle（`/etc/tmpfiles.d/elden-mem-sleep.conf`）；**触摸：定因后按用户裁定不做规避** —— phoc 0.59 熄屏时 `handle_touch_down()` 先 `return` 再 `notify_activity` ⇒ 触摸被整条丢弃（`PITFALLS #822`）；加 evdev 源实测真机 `event4` 熄屏期 0 事件（空转）⇒ 已撤，补偿件回 D-Bus 单源；正解 = 上游换两行顺序（发信暂停期不投）；风险 R1（启用 droidloom 时旧 `zwlr_output_power_v1` 死 proxy 回流） | `TASKS/next/T90.md`、`archive/20261219-reports-old/power-key-wake-triage-20261202.md` |
| **T91** | **T88 P3 未收尾**：`/usr/local` 残留 4 类自编 stevia **数据件**（布局/completer/23 个 .mo/metainfo = 27 路径），在 `XDG_DATA_DIRS` 上**遮蔽包内件**（`/usr/local/share` 先于 `/usr/share`） | ✅ **已清理（2026-12-02 22:0x）**：27 路径 → 1 条（只留包内没有的 `zh_CN` `.mo`，白名单到期改 **2027-03-31**）；备份 `/root/pre-forky/t91-20261202-220223/`；OSK 重启用包内 `layouts.json` 正常；门禁 `FAIL=0 WARN=1` | `TASKS/next/T91.md`、`scripts/doctor/43-desktop-baseline.py`、`archive/20261219-reports-old/desktop-baseline-gate-20261202.md` |
| **T92** | phoc 0.59-rebase 件上机验收 + §43 门 B6 的 divert 登记口径 | ✅ **已上机（2026-12-03）**：B6 改「本地 divert 必须登记 `versions/local-bins.tsv`」（selftest 13/13、`--only 43` FAIL=0 WARN=3）；首轮件因 `libgnome-desktop-3.so.20` ABI 缺口回滚（PITFALLS #823），lane H5 重编后 `9e422d7b…` 上机 = greetd/phoc/phosh/OSK 全起、`dpkg -V` 干净、`wlr-randr` 八档可选、`grim` 91 KB、§43 FAIL=0 WARN=5（两条已登记 divert）；**余** = 新开 T97（syncobj 未广告）；**P8 已于 2026-12-03 11:5x 判 PASS**（三档 40/80/160，接受点后 `Geometry y` 与 `619+(off−accept_off)` ±1、无 16 px 跳变；口径更正 = draggable 面实为 `phosh home`，stevia `osk` 面不在表 ⇒ 新开 T100） | `TASKS/next/T92.md`、`archive/20261219-reports-old/phoc-059-rebase-device-20261203.md` |
| **T93** | stevia 0.59 rebase 件编译与上机 | ✅ **2026-12-03 用户验收通过**（H1 按键音 / H2 触觉手感均过；单栈 C1–C9 绿） | `TASKS/next/T93.md`、`archive/20261219-reports-old/stevia-059-rebase-device-20261203.md` |
| **T94** | droidloom 54→55 上机 | ✅ **2026-12-03 结项**：八判据 **8/8**（会话重启后复跑仍 8/8）、17 个应用、adb device；途中修 3 件（`/` 0775 ⇒ `chmod 755`、判据 6 `comm` 15 字符截断、root adb key 对齐）+ 一次硬复位（无 panic，重跑自愈） | `TASKS/next/T94.md`、`archive/20261219-reports-old/droidloom-55-upgrade-20261203.md` |
| **T101** | LTS 7.2.15 重放件在设备上 **DRM 不起**（`msm_drv` 未完成 probe：`/sys/class/drm` 无 card0、`msm_dpu` 绑定行 0 vs 基线 10、驱动确已编入、DT 节点在） | 🟡 **已定因 + 修了第一层（2026-12-03）**：**payload 少编了面板驱动**（源码在树里、`Kconfig`/`Makefile`/`config.elden` 三处全缺 ⇒ 面板 bridge 恒 -ENODEV ⇒ `dsi_dev_probe()` 按设计 `return 0` 且不 `component_add` ⇒ DPU 主控 incomplete ⇒ 无 `card0`）；补登记后**画面出来了但四条竖带（2/4 带乱码）** ⇒ 第二层 = **7.2.15 缺 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（4-slice 面板被拆成 4 个包）**，已 backport（树 `68aea16116fd` + `patches/replay-20261229-lts/0005-*.patch`）；✅ **2026-12-03 16:5x 结项**：成对件（`out/boot-elden-lts72-dsc-20261203.img` + `out/lts72-dsc-modules-20261203.tar.gz`，UTS `7.2.15-sm8750+`、1494 `.ko`）零写盘上机，**机器判据全绿**（`card0`/`card0-DSI-1 connected`/`panel-novatek-nt36536` 绑定/`msm_dpu`=10/phoc=1/`--failed`=0/回归 7P0F3S），**人眼判据 PASS：用户现场确认屏幕正常、无四条竖带** ⇒ 竖带根因 = 7.2.15 DSC 路径 `slice_per_pkt` 硬编码 1，`0005` backport 成立；trial `20261203T090006Z-t101-dsc-lts72-20261203`（PASS）、报告 `archive/20261219-reports-old/t101-dsc-device-20261203.md`。**余**（不阻塞）：LTS 件 shutdown 与 droidloom 收尾互锁仍在（本件回程走 sysrq-b）。`grim` 看不出打包错已登记 `PITFALLS #830` —— `panel-novatek-nt36536.c` 源码在 7.2.15 树里，但同级 `Kconfig`/`Makefile` **没有 `DRM_PANEL_NOVATEK_NT36536` 符号**、`config.elden` 也没开 ⇒ 驱动未编 ⇒ 面板 bridge 恒 -ENODEV ⇒ `dsi_dev_probe()` 按设计 `return 0` 且不 `component_add` ⇒ DPU master `incomplete components` ⇒ 无 `card0`。修法 = 补两处登记 + config=y 后重编重测（判据 = `card0-DSI-1` 出现 + `bound ae94000.dsi`） | `TASKS/next/T101.md`、`archive/20261219-reports-old/t67-lts72-device-20261203.md` |
| **T102** | cell 出网不持久（只有 `10.177.0.0/30`、无默认路由、`ping` 100% 丢包；11-26 三步修复不跨重启）+ APK 全链「一条命令」未上机 | ✅ **2026-12-04 06:0x 二次独立复现收口**（新 boot `17f6ea35…`，`uptime` 3 min）：`droidloom-cell-net` = enabled/active(exited)/`NRestarts=0`，boot 时 apply 即「check 全绿（① 路由 ② 出网 ③ adb）」；手工 `DL_WAIT_EGRESS=1 … check` rc=0 三连全绿；落位件与仓内 sha 三方一致（`23d4360d…` / `fcc71198…`）；`device-regression` **7P/0F/3S**；APK 全链一条命令 `--go apk-roundtrip --make-apk` **PASS**（149→150→149、残留 0，`apk-gui` SKIP=cell 内窗口宿主看不见）。报告 `archive/20261219-reports-old/t102-cellnet-persistence-20261204.md`（含时钟口径：无 RTC，boot 前 journal 时间戳是 fake-hwclock 假时） | `TASKS/next/T102.md`、`archive/20261219-reports-old/t102-cellnet-persistence-20261204.md` |
| **T113** | G2 C2 第二道门：droidloom cell 到 Google 的出网通路（PI verdict 的唯一环境性阻断） | ✅ **2026-12-09 第七十轮收口（真读数）**：cell→`droidguard.googleapis.com:443` **通**（阴性对照直连 8 s Timeout/0 B ⇒ 阳性 TLS 1.3 + Google 证书），SPIC 回 **`deviceRecognitionVerdict: []`**（含 `MEETS_*`=0、`NO_INTEGRITY`，logcat `requestIntegrityToken() finished`，对比 r69b 的 `-17`）；**阻断②打掉、阻断①（无 TEE）结构性不变**（有读数仍进不了 DEVICE 档）；回滚核实 = `net-selfheal --check` rc=0 / release 61 / 包数 139 / gms 0 / nft 6 原表；工具 `scripts/cell-egress-proxy.sh`（apply/revert/check/selftest） | `TASKS/next/T113.md`、`reports/t113-egress-r70-20261209.md` |
| **T100** | OSK 键盘面自身没有 draggable 注册（`ns 'osk'` 查表恒 NULL；T92 P8 取证副产品） | ✅ **2026-12-04 归属取证结项 = 注册缺失在 stevia 侧（非 phoc 缺陷）**：stevia 0.59 全树无 `zphoc_layer_shell_effects_v1` 引用（grep rc=1）、phoc `layer-shell-effects.c` 里 `namespace` 出现 **0** 次（表只由客户端 `get_draggable_layer_surface` 主动进入）⇒ `ns 'osk'` 结构上不可能在表里，且 stevia 自洽（键盘进出场走 bottom margin + exclusive-zone）⇒ 不影响 T92 P8 判据；余一条不阻塞 = 拖 home 把手时 osk 是否被 `phoc_layer_shell_arrange` 重排（需设备插桩） | `TASKS/next/T100.md`、`archive/20261219-reports-old/t100-osk-draggable-20261204.md` |
| **T95** | GitLab 三条回复现状核对与投递 | ✅ **2026-12-03 全部闭环**（用户本轮授权投递后由父代理执行）：stevia cleanup **MR !348** 已开（分支 `input-surface-drop-dead-keypad-callback`@`86aac6e`，描述已写）+ phosh `#1329` 基座结论 **note `2955276`**（外发前现跑 §43 门 rc=0）。余 = 等维护者 | `TASKS/next/T95.md`、`archive/20261219-reports-old/stevia-127-cleanup-mr-20261203.md`、`archive/20261219-reports-old/phosh-1329-reply-draft-20261203.md` |
| **T96** | `m8-mdss-v6` 两条 sashiko 处置 + 批量机检吞条目 | ✅ **2026-12-03 结项**：Medium 事实成立（性质 = 需澄清，补一句 message）、Low 成立（改 `MDSS core INT2 reset`）；工具漏报定因 = `dedupe()` 身份撞 v5 已登记实例 + key 含入口 mid，改机器人自身 Message-ID 后 `--self-test` 22/22、单系列 rc=0 | `TASKS/next/T96.md`、`archive/20261219-reports-old/mdss-v6-bot-triage-20261203.md` |
| **T97** | phoc 0.59 rebase 后 syncobj 未广告 | ✅ **结项：前提不成立**（假红）—— 设备 forky 后没有 `wayland-info`，补装 `wayland-utils` 后 `wp_linux_drm_syncobj_manager_v1` = **1**（58 globals），patch 6 工作正常 | `TASKS/next/T97.md`、`archive/20261219-reports-old/osk-user-feedback-20261203.md` §4 |
| **T98** | foot 里下滑收起 OSK 后再点输入框不回 | ✅ **2026-12-03 用户真机验收通过**（修法 = phoc+stevia 两件套，机判 P1–P5 全 PASS） | `TASKS/next/T98.md`、`archive/20261219-reports-old/t98-device-acceptance-20261203.md` |
| **T99** | 词库缺口：整串匹配不到就没候选（`kkkk`→坎坎坷坷 这类 CC-CEDICT 没有的词） | ✅ **2026-12-03 结项**：jieba 四字格富化（+2 980 条，已过滤口语/生僻/非 L1 字）→ 新词库上机；设备判据 `kkkk`→**坎坎坷坷**、`sjds`→神经毒素、`zhongguo`/`dddd` 前 5 不变、单次 26–42 ms（<60）、+4.31%（shards+aux）；回滚件 `/root/pinyin-backup-20261203.tar` | `TASKS/next/T99.md`、`archive/20261219-reports-old/pinyin-lexicon-enrich-20261203.md` |

| **T103** | `send-preflight.sh` 的 G1 基线恒 `v7.3.6-base v7.3.6`（mainline），而 DRM 系系列的基线是 `drm-misc-next` ⇒ **结构性假红**（panel core v2 首次 preflight 即 G1 FAIL，实际补丁干净） | ✅ **2026-12-04 结项（推导 + 三反例实测）**：实现 = 显式 `--tree` > 系列 `BASELINE.tsv` 的 `tree_ref` > mainline（不可判即 **rc=2**，绝不静默回落）；验收 = `--self-test` **5/5** 两遍 rc=0、「正例」`--series drm-panel-failed-state-v6-20261204` 不给 `--tree` ⇒ `VERDICT: OK` 且 receipt `baseline_tag=drm-misc-next+a5646fb8…`、`baseline_source=BASELINE.tsv tree_ref=drm-misc@drm-misc-next`、无 `v7` 基线；「反例」无 `BASELINE.tsv` / 两行 `tree_ref` 不一致 / 别名无本地克隆 **三例全 rc=2 且含 `undeterminable`**（门未跑）⇒ 会红会绿都会拒 | `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`、`archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`、`archive/20261219-reports-old/drm-misc-next-tree-20261204.md` |
| **T105** | 原生（无 Android 镜像）运行时选型落地：**选 ATL 自编**，ACL/Wined… | ✅ 已收口 ⇒ 原文逐字见归档 §3 | `TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md` §3 |
| **T107** | ATL 真墙①余项 = OpenSLES 面（7 枚符号，非 wrap 表）；两枚 libandroid 缺口已补 | 🟡 真墙①已跨过（真库沙箱档 ran_ok + audible RMS=5174.4）；余 = 上游缺口 issue/MR（需批准）+ shim 转正 ；**★2026-12-07 第四十五轮：`atl-p0-build.sh --step 5` 已接**（编上游 `libopensles-standalone`→装前缀→`--check` 判据，默认链 1→5）| `TASKS/next/T107.md`、`reports/atl-p0-step5-r45-20261207.md` |
| **T109** | **ATL 上游化常设 lane**（用户 2026-12-06 指派）：把 `patches-userland/atl-*` 尽量回流，防下游补丁堆积 | 🟡 台账现查 **11 行**（该提 3 / 不提 8，含 2 条撞上游在途件）；**第 1 单已实发**：`android_translation_layer` **MR !368**（`libandroid` 两枚输入访问器，CI lint success）；**第 2 单也已发**：**MR !369**（Vulkan 空句柄校验，用户裁定 = 拒绝路线，CI success）⇒ 台账 3 条「该提」全部发完；余 = 只看维护者回复（要改就按 review-chain 出改版） | `TASKS/next/T109.md` · `reports/atl-upstream-r36-20261206.md` · `reports/atl-upstream-send-r36-20261206.md` |
| **T106** | **定期检查 Mobian CI**（salsa `xuqianhui/qcom-linux… | ✅ 已收口 ⇒ 原文逐字见归档 §4 | `TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md` §4 |
| **T104** | droidloom 58 上机后 **cell 起不来**（`Android 未 ready… | ✅ 已收口 ⇒ 原文逐字见归档 §2 | `TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md` §2 |

> **路由（2026-11-29 拆分）**：开放项正文（原行逐字）= `TASKS/next/T##.md`（索引 `TASKS/next/README.md`）；已收口行（本轮 19 行 + 前批 29 行）= `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` / `2026-11-29-§4.0a收口项下沉.md`。历史引用 `TASKS/NEXT.md T##` / §4.0a 由此跳转。

> **📚 「手势三件账（2026-11-28 归拢）」已逐字下沉** → `sessions/2026-12-05-§4-轮次叙事下沉.md` §F。

### 4.1 常设项（每轮/每收尾都做，不占维度）
- **H1 资产清理**（⚠️ 本节 H1/H2 是**本 §4 内部编号**，与 `TASKS/HUMAN.md` 的 H1（WCN7861 v4 放行）/ H2（arm-smmu）**无关**；同理 `PROGRESS.md`/`TASKS/GAPS.md` 的「q24 h1」是 Q24 DT 臂试验号）—— 正文 = `RESOURCES/README.md` §3；**2026-11-25 用户授权轮已实删 79 G**（`/tmp` 本项目 8 件 + `build/` 链接产物，`/` 82%→73%），执行记录与「明确不删」清单 = `archive/20261219-reports-old/disk-cleanup-20261125.md`，取证 = `archive/20261219-reports-old/tmp-forensics-20261125.md` / `archive/20261219-reports-old/build-residue-verify-20261125.md`；`out-archive.py` KEEP 表同日修正（vk189/vk192 免误归档）。
- **phosh 系升级决策（2026-11-29，综合 4 lane）**：**不全量更新**。A 全对齐被 N 实测阻断（trixie 增量 `apt -s` = exit 100 / 12 条 Breaks，aptitude 首解 3 升/35 新/**66 删**；硬约束 = `Breaks: gsd<<49` + `Breaks: phosh-osk-stub`，glibc 不是门槛 max 2.39）；
  B 分层技术上可行（K：phoc 0.59 静态嵌 wlroots 0.20.2 / stevia 0.59 / gmobile 0.7.5 三件交叉编全绿）；**推荐 = phosh 留 0.46 + 按件选升（gmobile 0.7.5 最低成本、stevia 0.59 收益最大、phoc 0.59 只作设备窗实验）+ 上游化走补丁投 main**。N 的 podman 依赖真值见 `archive/20261219-reports-old/phosh059-podman-feasibility-20261129.md`（18 deb 已落 `out/phosh059-sid-debs/`）；全账 `archive/20261219-reports-old/phosh-upgrade-decision-20261129.md`。
- **Limbus 线（2026-11-29 定因更正 + 两轮实验）**：真判据 = AppSealing `Root_Detection=1`（ErrCode 20059）而非模拟器检测，时间线与 SIGALRM 看门狗、6 个假说裁决见 `archive/20261219-reports-old/limbus-logo-exit-20261129.md`；
  prop 伪装六键全部生效但引入 PackageManager 解析副作用（已回滚）见 `archive/20261219-reports-old/limbus-prop-experiment-20261129.md`；两篇合起来是 limbus 线的唯一取证件。
- **H2 完整性巡检** —— `bash scripts/check-doctor.sh`（FAIL=0）+ 镜像基线复算**必须走 O_DIRECT**（`PITFALLS #513`）+ 仓 `git fsck`；WARN 逐条归类到「本轮修 / 已登记豁免」；**reports/ 孤儿只以专职门 `python3 scripts/reports-orphan-check.py --check`（doctor §33，FAIL 级）为准，§8f 只是粗筛（只 WARN、绿了不算无孤儿）**。
- **需要物理 POR 的样本一律排在最后**（用户在机旁时一次做完）。

### 4.2 收尾轮次纪律（2026-10-23 用户定，仍有效）

- **需要物理 POR 的样本一律排在最后**（用户在机旁断电/开机时一次做完），其间只做不重启的项。
- TF 卡（G1-6/Q10）已收口出列；**Q28 补采样与 Q32 已于 2026-10-24 收口**，其余「需要 POR」项全部关闭 ⇒ 现无待取 POR 样本；判据备查 → 归档。

> **📚 原 §4.9–§4.16（2026-11-29 → 12-04 的报告指针 / 通信两轮，共 109 行）已逐字下沉** → `sessions/2026-12-05-§4-轮次叙事下沉.md` §D；「每篇报告都有指针」仍成立：该下沉件在 `scripts/reports-orphan-check.py` 的 all 语料内（`TASKS/sessions/**`）。

### 4.17 2026-12-11 夜批立项（整机硬挂取证后续 + 平板夜批部署）

> 来源：2026-12-11 22:44:50 整机硬挂事件（`PITFALLS #909` / `reports/abrupt-reset-20261211-2244.md`）。用户当日硬截止 23:58（外部断电）。

| 项 | 内容 | 状态 | 入口 |
|---|---|---|---|
| **A1** | **ramoops `record_size=0x100000`**：现 `record_size=0`，panic/Oops 连 dmesg 都不落盘（硬挂仍抓不到）。改板级 DTS + 零写盘 RAM boot 验证 | 立项·待做（需批上机） | `reports/abrupt-reset-20261211-2244.md` §6 |
| **A2** | **vk205 vs vk202 soak 对照**：vk205 至今 **2/2 次运行都零标记硬挂**（99 s / 12 h 35 m），用回滚件做长时间静置对照判「内核回归 vs 随机硬件面」 | 立项·待做（占设备数小时） | 同上 §6.7 |
| **A3** | **iio-sensor-proxy 限速 + phoc 设备表膨胀核查**：~50 Hz 刷 journald（3 G/12 h）；同一 boot 277 个虚拟 input（`ydotoold` 重建 262 次，root 侧重复服务已 mask） | 立项·待做 | 同上 §5 |
| **A4** | **平板夜批自动化（已落地）**：`night-agents.timer`（`OnCalendar=2026-12-12 00:32 CST`，`Persistent=true`）⇒ `night-agents.service` ⇒ `~/bin/night-agents.sh`，顺序给 `~/projects/{Median,piliplus,pi-hub}` 各起一个 `pi -p`（模型 `custom.ustc-pool/ustc-dsf`，各 ≤3 h，日志 `~/night-agents/logs/`）；三仓已从 PC 同步（136/160/87 MB，git 完整） | **已部署·已武装** | 设备侧 `~/bin/night-agents.sh` |

**夜批待办（未准备完的依赖）**：① Flutter `pub` 缓存（PC `~/.pub-cache` 3.8 G）与 Flutter SDK 未同步到平板 ⇒ 代理跑 `flutter pub get`/`dart analyze` 需网络；② 平板直连 github 不通（实测），出网只能走平板自己的 mihomo 或 PC 借道 ⇒ brief 里已限定「只允许 pub get 这一种联网动作」；③ 次日回收：`~/night-agents/logs/{summary,median,piliplus,pi-hub}.log`。

**2026-12-12 本轮报告指针**（每行 ≤2 篇；供孤儿门）：
- 事故与发送门（1/2）：`reports/incident-accidental-m8-send-20261212.md`（M8 v7 误发事实与防线）
- 事故与发送门（2/2）：`reports/send-gate-audit-20261212.md`（发送门审计与阴性控制）
- 发送门复核（1/2）：`reports/send-gate-unify-verify-20261212.md`（统一入口独立复核矩阵）
- 发送门复核（2/2）：`reports/aw88461-v2-review-verify-20261212.md`（aw88461 v2 改稿复核）
- 探索与清点（1/3）：`reports/dpu-stability-explore-20261212.md`（DPU 取证现状与下一步）
- 探索与清点（2/3）：`reports/g2-open-items-20261212.md`（G2 剩余项与 binder 缺口）
- 探索与清点（3/3）：`reports/m-series-open-items-20261212.md`（M 系列到期项与冲突）
- 派工候选：`reports/todo-sweep-20261212.md`（下一批 lane 候选与 gate）
- 下一轮 lane（1/2）：`reports/iio-rate-and-phoc-inputbloat-20261212.md`（设备只读取证读数）
- 下一轮 lane（2/2）：`reports/cursor-capture-g4a-20261212.md`（光标截屏出件）
- 下一轮 lane（补齐）：`reports/stevia-344-verdict-20261212.md`（stevia 取证与转 deb 清单）
- 门面归类：`reports/warn-triage-20261212.md`（WARN 19 条逐条归类）
- 机器人评审三态：`reports/bot-review-triage-r85-20261212.md`（36 条逐条判词与 record 清单）
- WARN 清账与管理层精简：`reports/warn-cleanup-and-index-slim-20261212.md`（doctor 20→16 / INDEX 66 KB→30 KB 逐字下沉 / DEVICE 现态纠偏 vk206）
- 拆门禁耦合（一）：`reports/warn-register-decoupling-20261212.md`（WARN 16→0：统一台账 `versions/doctor-warn-register.tsv` + 处理器自证；到期自动退回 warn）
- 拆门禁耦合（二）：`reports/plans-flatten-decoupling-20261212.md`（`.pi/plans` 92→34 目录、§56 A4 只拦新造、§58 canary 判据从恒 SKIP 救活）
- 按域局部检查 + 会话归档：`reports/domain-check-and-sessions-archive-20261212.md`（`check-doctor --domain` 6 域 64 门 / `.pi/sessions` 1.2 G→448 M，7 天窗口 + §65 门）
