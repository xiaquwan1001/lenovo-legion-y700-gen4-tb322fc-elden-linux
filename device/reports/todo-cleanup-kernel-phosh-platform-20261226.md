# 待办清理：kernel / phosh / uefi / Android / distro / sensors-userspace / integrity / forensic / hostnet（2026-12-26）

> 性质：**host-only 只读扫描 + 文档与 taskboard draft 建单**。未碰设备（无 ssh/adb/fastboot/EDL/device-ctl）、
> 未 git commit/push、未外发评论/邮件、未删除旧报告；仅新增本报告与 taskboard draft 任务。
> 扫描口径：上述 9 个主题目录内（排除 `archive/` `external/` `reference/` `evidence/` 与 `kernel/cache/`）的
> route-plan、2026-12-2x 最新 reports、主题 README；逐条关键词 `待办|待测|待查|待上机|未上机|未证实|未解|TODO|待核|待定|待批|需上机|遗留|下一步|未做|未执行|未跑|待收口|待决`。
> 判定口径（五选一 + 两个收口态）：**已收口** / **已过期** / **仅上游等待** / **主机可推进** / **需上机** / **需人工裁决**。
> 下一步归属（四选一）：`host` / `device` / `human` / `upstream`。设备项标题在 taskboard 带 `[device]` 前缀；决策/放行带 `[human]`。
> 说明：本条表内「来源」为本次扫描读到的原文行号（file:line），行号以 2026-12-26 工作树为准。

## 0. 数字结论（先数字）

- 扫描文件：60 份关键文档（route-plan ×3、2026-12-2x 最新 reports ×49、主题 README ×8）+ 索引表；关键词命中 380 行（含重复/引用），去重归并成 **待办/待验条目 79 条**（见 §1–§9 表）。
- 判定分布（每条按首判）：**已收口 18**、**已过期 9**、**仅上游等待 6**、**主机可推进 13**、**需上机 16**、**需人工裁决 17**。
- 仍未收口（除去「已收口/已过期」）= **52 条**；新建 taskboard draft 任务 **45 个**（44 个挂在 §1–§9 条目，另 1 个为 out-of-route 的 ATL listener 点击闭环标注任务 `t-20261226-c48902`；3 条合并或纯上游等待的条目无独立任务）。
- 需上机/人工批次候选（§10）：**6 条**明确需人工在场/看屏/触摸/物理旋转/按键/录屏（HB-1…HB-6），另有 **13 条**需设备窗口/批准但无需看屏（见 §10 末行与 §1–§9 的「需上机」行）。
- 已过期/被新证据推翻的主要旧待办：route-plan-20261220 的 ZUXOS「C0/C1/C2 候选与 G0–G7 门序」及「禁用 --set-active」口径、`D22 重开需用户裁决`、`phosh!2005 待 rebase`、`无 RSTN 板路线`、`T89/T70 本地 Mesa 件`、PLAN 2026-11-21 的 7 处盘面前提。
- 仅上游等待（无需本仓动手，等回复/窗口）：elden-dts-v14（12-28 排期）、elden-dts-boot-draft（12-29）、dwc3 v18、pstore v2（12-27 窗口）、aw88461 v4 delta、droid-juicer !46。

---

## 1. 路线 kernel（含 kernel/sensors、audio、dts、usb、hexagonrpc、general）

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| K1 | iris 硬件解码：vk212+forky/sid 新根未复跑 framemd5 | `kernel/sensors/reports/route-plan-20261220-hw.md:29` | **需上机** | device | 该报告 §A.2 判据 A0–A4；`kernel/dts/reports/dts-hardware-audit-20261222.md:58` 同证未上机 | t-20261226-ef6020 |
| K2 | `versions/local-bins.tsv` 4 条 divert 旧账与新根漂移（主机只读核对） | `kernel/sensors/reports/route-plan-20261220-hw.md:166` | **主机可推进** | host | 12-25 交付已实测 phoc 为 stock 0.59.0-1（无 divert）；需 dpkg-divert/apt-mark 现查 | t-20261226-6328b5 |
| K3 | GPU chip id 5001 切回（0014/0017 临时降级清理） | `kernel/sensors/reports/route-plan-20261220-hw.md:13` | **主机可推进**（评估；刷写需另批） | host | Mesa 26.3.2 同时认 5000/5001 ⇒ 可选清理，须重编+刷 boot_b | t-20261226-6328b5 |
| K4 | T124 GPU hang 历史未结项 | `kernel/sensors/reports/route-plan-20261220-hw.md:180,294` | **需上机** | device | Mesa 26.3.2/vk212 上复现与否未取样 | t-20261226-8c761c |
| K5 | DTS audit 0019（iris firmware-name/WL2868C/BT/触觉/TNOC）未重建内核未上机 | `kernel/dts/reports/dts-hardware-audit-20261222.md:58` | **需上机** | device | 补丁 `kernel/dts/patches/local/dts-audit-20261222/`；上机判据同报告 §3 | t-20261226-3a67b0 |
| K6 | `elden-dts-v14-20261221` 待 12-28 投递（patchwork/bot 复核表空） | `kernel/dts/drafts/elden-dts-v14-20261221/SENT.md:5,30,36` | **仅上游等待** / 需人工放行 | human | v13 已于 12-21 发出（Result 250）；v14 改动为板级 firmware-name | t-20261226-1f71d7 |
| K7 | `elden-dts-boot-draft-20261216` 改期 12-29（12-25 频率门 BLOCKED、receipt 过期） | `kernel/dts/reports/elden-dts-boot-draft-timeliness-20261225.md:62,63` | **仅上游等待** | human | 当天须重跑 check/request/approve/send + 同日发已批 reply（`f30c29a9…`） | t-20261226-a660d9 |
| K8 | audioreach-topology PR #99 rework 外发（force-push/PR body/ping/CI） | `kernel/audio/reports/audioreach-topology-99-rework-20261226.md:94` | **需人工裁决**（外发放行） | human | 4 件全未执行；receipt TTL 4h；设备读数已回填 | t-20261226-07e863 |
| K9 | audioreach #99 新 tplg 开机加载路径（initramfs）持久生效 | `kernel/audio/reports/audioreach-topology-99-device-20261226.md:107` | **需上机**（写 boot 槽） | device | rootfs+card rebind 已上机 PASS；boot 加载件仍 stock | t-20261226-4875f4 |
| K10 | `audio-path-verdict.sh` mute 判据量错（宽带 RMS）+ 无执行位 + `audio-alsa-init` 控件名未同步 | `kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md:24`；`kernel/audio/reports/aw88461-v4-device-test-20261223.md:80` | **主机可推进** | host | 离线重算三次 12-26 跑：1 kHz 频带已消失，`muted` 抓到环境噪声故必红 | t-20261226-858630 |
| K11 | hexagonrpc PR #31 rework（0caaeaa）外发未执行 | `kernel/sensors/reports/hexagonrpc-pr31-rework-20261226.md:60` | **需人工裁决**（外发放行） | human | 设备报告 `hexagonrpc-pr31-rework-device-20261226.md:15-60` 已 PASS；待 push/PR 更新/reply | t-20261226-cf2e61 |
| K12 | hexagonrpc issue #33 listener OOB：单独 PR vs 并入 #31 | `kernel/sensors/reports/hexagonrpc-issue33-oob-analysis-20261226.md:232` | **需人工裁决** + host 实现 | human | 纯离线 ASan 复现 + scratch 补丁已验证；建议单独 PR（基于 3702396，两枚 commit） | t-20261226-0ea085 |
| K13 | dwc3 v18 投递：cover 占位已替换，待 send-gate check→排期→request→approve→send | `kernel/usb/reports/dwc3-v18-host-role-result-20261220.md:47` | **仅上游等待** / 需放行 | human | host-role 两 connector 实测 PASS；无 `SENT.md` | t-20261226-4f6bde |
| K14 | pstore ram-initrd overlap v2：卡同族频率门（12-27T05:11Z）或 override | `kernel/general/drafts/pstore-ram-initrd-overlap-v2-20261226/README.md:3` | **仅上游等待** | human | QEMU 4/4 + 真机 guard 证据齐；门全绿只卡 rate | t-20261226-aa600b |
| K15 | kexec 暖启 iris `.shutdown`/qcom_pas_shutdown 修复仅方案未实现 | `forensic/reports/kexec-quiesce-plan-20261224.md:11,185` | **主机可推进** | host | 根因已证（`modprobe qcom_iris` 单因复现 panic）；未证实被保护层级 | t-20261226-3e960c |
| K16 | aw88461 v4 delta 已 12-24 发出，等上游 | `kernel/audio/reports/aw88461-v4-device-test-20261223.md:3` | **仅上游等待** | upstream | `kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/SENT.md` | — |
| K17 | aw88461 v4 上机播放回归（含无 RSTN 板路线删除） | `kernel/audio/reports/aw88461-v4-device-test-20261223.md:3-16` | **已收口** | — | PASS：探针/播放/寄存器/dmesg/回程全绿；无 RSTN 路线按用户裁定删 | — |
| K18 | T89/T70 本地 Mesa 补丁/divert 待清理 | `kernel/sensors/reports/route-plan-20261220-hw.md:13` | **已过期**（26.3 已含 5001+lazyfix，不再需要） | — | 新根官方 Mesa 26.3.2-2 | — |
| K19 | iris 固件不可换（上游 vpu35_p4_s7 test-key 会 TZ -22） | `kernel/sensors/reports/route-plan-20261220-hw.md:79` | **已收口**（硬约束，保留） | — | T83 实测 + firmware-audit 120/120 | — |
| K20 | D22「重开需用户裁决/用户在场/清 overlay」 | `kernel/sensors/reports/d22-closure-20261221.md:1-5` | **已过期**（阶段二 12-20 已 PASS；唯一遗留 B34 已按用户裁收口） | — | 报告 §结论/§处置；`kernel/sensors/reports/hw-route3-exec-20261220.md:20` | — |
| K21 | 传感器阶段二（单变量 attach + enable/软重启） | `kernel/sensors/reports/d22-closure-20261221.md:7` | **已收口** | — | 12-20 15:25–15:34 PASS；三属性 true | — |
| K22 | audioreach #99 设备测试（新 tplg/裸 ALSA/声学/恢复 stock） | `kernel/audio/reports/audioreach-topology-99-device-20261226.md:15-30` | **已收口** | — | 已上机；默认 vol 0.18 声学不足判为环境边界；已恢复 stock 并读回 | — |
| K23 | hexagonrpc PR #31 新 head 设备测试 | `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md:15-60` | **已收口** | — | attach/malformed 23/23/restore/基线恢复全 PASS | — |
| K24 | mute_ctrl_ok 既有缺口（新/旧 tplg 均失败）原因 | `kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md:24` | **主机可推进**（并入 K10 修判据） | host | 根因已查实：阴性对照量宽带 RMS 碰环境噪声 | t-20261226-858630 |

## 2. 路线 phosh

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| P1 | phosh !2018 rework（b92b97a5）push + MR 描述 + note 回复（外发全未执行） | `phosh/shell/phosh-2018/reports/phosh-2018-rework-20261226.md:74`（外发在 §3）；同文件 §4 未解 | **需人工裁决**（外发放行） | human | 本地 7/7 PASS、restore 8/8；U4/U20 dedup 404 未过；check-style/asan 未解 | t-20261226-3b066b |
| P2 | phosh !2018 物理旋转机身 + 真实触摸 tap（人工门）与 inhibit 边界逐个真机 | `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md:82` | **需上机**（人工在场/看屏/触摸） | device | 自动阶段用 gdb 注入传感器+回调，**不等于**硬件通路；见 §10 | t-20261226-824bd9 |
| P3 | phosh-2018 设备测试脚本 cleanup 用 `dbus-run-session` 写回 orientation-lock 的遗留 | `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md:86` | **主机可推进** | host | run3 summary `orientation_lock_restored=false`；收尾已用会话总线写回 true（并入 P1 任务） | t-20261226-3b066b |
| P4 | phoc !838 0001 + 0002b 外发（push/描述/回复）与 U4 dedup 缺失 | `phosh/phoc/phoc-838/reports/t136-mr838-guidog-reply-20261226.md:15` | **需人工裁决**（外发放行） | human | 设备证据已回填；0002b depends on !838；dedup 404 | t-20261226-cd9e9b |
| P5 | OSK 3 s 事务超时归因：stock phoc 0.59 对照未上机、stevia ack 侧未证实、state-only commit 未上机 | `phosh/phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md:85` | **需上机** | device | 已证非 !838 引入；归属侧未定 | t-20261226-e5bb4c |
| P6 | phoc !838 多输出/热插拔（R2/R5/R6）未上机 | `phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md:45`（§7） | **需上机**（本机单 DSI-1 无外接屏，低可行） | device | 明确标记未上机；短周期内无外接输出条件 | — |
| P7 | pms !418 rework（4e27a1b2）外发 + Option B 构建/上机 + 维护者三问 | `phosh/pms/pms-418/reports/pms-418-rework-20261226.md:94,106-115` | **需人工裁决**（外发放行） | human | toast CRITICAL 已修并复测全绿（§7）；push 后 CI/merge_status 未证实 | t-20261226-286e85 |
| P8 | gcc-panels 三选一落点裁定（Debian 0.59.0-1 默认关闭 → Wi-Fi Settings 走空页面） | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:131` | **需人工裁决** | human | P0 能力缺口；用户裁定后实现 + 设备回归 | t-20261226-77a282 |
| P9 | 每应用 Portal / 通知权限节（MsPortalSection/MsNotificationSection）设计未定 | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:23`（F3/F4 见 §2.3） | **需人工裁决**（设计，等上游对齐） | upstream | 路由报告 F3/F4 明写设计未定前不写代码 | — |
| P10 | phosh 包缺口 P1/P2（phosh-tour/phosh-mobile-tweaks/slurp 等；squeekboard 冗余核查） | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:53-62` | **主机可推进**（先 apt-cache 核对；装包需窗口） | host (→device) | 12-20 后无更新；新根为 forky/sid | t-20261226-b5321d |
| P11 | stevia !350 rework 外发（push + 描述）+ alpine CI `so:libxml2` 基线红 | `phosh/stevia/stevia-350/reports/stevia-350-rework-20261226.md:157`（§6 未解见 :131-134） | **需人工裁决**（外发放行） | human | 5 条 guidog 线程未 resolve；alpine 基线红未解 | t-20261226-f5c106 |
| P12 | stevia !350 补测：竖屏 split / 真手指 / 长按候选 / KEY_DRAG；在役件与包不一致 | `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md:103-113` | **需上机**（人工/真手指） | device | 本轮仅横屏 transform 270 + 注入触摸；dpkg -V mismatch 遗留 | t-20261226-742db7 |
| P13 | GTK !10837 + issue #8610 合规整改外发 7 步（push/描述/评论/删附件） | `phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md:75` | **需人工裁决**（外发放行） | human | 本地 rebase 完成、代码 0 改动；merge_status/运行时未证实 | t-20261226-61f58f |
| P14 | GTK !10837 arm64/chroot 运行时验证（交叉构建 + qemu/Xvfb） | `phosh/gtk/gtk-10837/reports/gtk-10837-runtime-verification-plan-20261226.md:233-236` | **主机可推进** | host | x86_64 已改前/改后对照（473→1 次抖动）；arm64 未证实 | t-20261226-1945e1 |
| P15 | App 网格首滑抖动：人眼/录屏复核 + n=3/臂统计定因 | `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md:87` | **需上机**（人工/录屏；无录屏链路） | human | 单枚贡献部分证实；输入注入自身抖动风险 | t-20261226-a044f1 |
| P16 | wayland-protocols #343：Draft MR（experimental/xx_）+ #343 描述修正（等用户批） | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:156` | **需人工裁决**（外发放行） | human | 备料包 12-19 就绪未发；agx 无表态 | t-20261226-f2b041 |
| P17 | phosh !2005 power-save rebase/force-push（12-20 报告的 P0 解锁项） | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:147` | **已过期**（12-23 已 merged `75412416`） | — | `phosh/shell/phosh-2005/reports/phosh-2005-merged-20261223.md` | — |
| P18 | pms #26 / !418 一句链接评论 | `phosh/shell/reports/route-plan-20261220-phosh-mobian.md:148` | **已收口**（`pms-26-link-comment-20261223.md` 已发） | — | `phosh/pms/pms-26/reports/pms-26-link-comment-20261223.md` | — |
| P19 | phosh !2018 自动阶段设备证据 | `phosh/shell/phosh-2018/reports/phosh-2018-rework-20261226.md:74` | **已收口**（7/7 PASS + restore 8/8；旧 P0/P1 读数被取代） | — | `phosh-2018-rework-device-20261226.md` §3/§4 | — |
| P20 | pms !418 a11y 复验 v3（旧 head） | `phosh/reports/experiments-review-20261224.md:16` | **已过期**（被 12-26 rework 复测取代） | — | `pms-418-rework-device-20261226.md` §7 | — |

## 3. 路线 uefi

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| U1 | UEFI/GRUB 菜单部署 P1–P3（未上机；需裁定 payload/菜单形式/切 active/失去 TWRP） | `uefi/reports/uefi-dual-boot-survey-20261225.md:308`（§4 路线） | **需人工裁决** + **需上机**（看屏/按键/物理） | human+device | 报告 §4/§6；当前 active `_a`，BCB 会命中 `recovery_a` | t-20261226-a5dace |
| U2 | P0 主机备料：更新 grub.cfg（LABEL=linux）+ `/boot` 三件 + QEMU 预检 | `uefi/reports/uefi-dual-boot-survey-20261225.md:204,205` | **主机可推进** | host | esp4k.img 内 grub.cfg 过期用 linux17；`/boot` 空 | t-20261226-2a7ca2 |
| U3 | 旧 UEFI 脚本适配现盘（`/dev/sda18`=pstoreblk、无 eldenesp、LABEL=linux、vendor_boot_b、dtbo_a 守卫） | `uefi/reports/uefi-dual-boot-survey-20261225.md:318` | **主机可推进** | host | `uefi/README.md` 使用警告同列 5 个危险脚本 | t-20261226-bd63f1 |
| U4 | PLAN 2026-11-21 的 7 处盘面前提（recovery_b=TWRP 非原厂、vendor_boot_b 空 ESP、dtbo_b 非全 0 等） | `uefi/reports/uefi-dual-boot-survey-20261225.md:169-190`（§3.1 表） | **已过期**（由 12-25 调研纠正） | — | §3.1 对照表；新路线按现盘面修正 | — |

## 4. 路线 Android（原生 ZUXOS / a-b 槽 / super / GPT）

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| A1 | vendor_a 3 个 debug 块未回原厂（强制 adb / use_gadget_hal=0 / ro.adb.secure=0） | `Android/android-aslot-redeploy-20261225.md:147` | **需上机**（人工确认 adb 通道/可能需屏上操作） | device | 需按真实 LP extents 回写 LBA 3351335/3351337/3422683；回写后 adb 可能停 | t-20261226-47480d |
| A2 | LUN0 GPT canonical 裁决（现盘 18 项双轨 vs Denial 16 项）与护栏预期同步 | `Android/reports/android-native-consolidated-20261225.md:89,145` | **需人工裁决** | human | `elden-gpt-guard.py` 仍指 Denial canonical；`android-ksu-flash.sh` §2b 仍查 denial/userdata 尺寸 | t-20261226-2d0aad |
| A3 | 五条 E 执行门（GPT-COVERAGE/BACKUP-SUFFICIENCY/RC-PROPAGATION/POST-STATE/HIGHRISK）仍 plan-only | `Android/reports/android-line-history-followup-20261220.md:14` | **主机可推进** | host | selftest 47 cases 绿；生产接线 0 命中 | t-20261226-d3a96f |
| A4 | KSU root 在 a 槽 ZUXOS 从未在 userspace 验证（r121 仅到 recovery） | `Android/reports/android-native-consolidated-20261225.md:147` | **需上机** | device | KSU 套件 8/8 sha OK；12-21 手册前提已随 12-25 进桌面改变 | t-20261226-117083 |
| A5 | ZUXOS 残留报错：`liblogger.dylib.so` 周期性 linker error / seapp context 报错 | `Android/reports/android-native-consolidated-20261225.md:144` | **主机可推进**（未解，先主机查证；对照需设备） | host | 12-25 crash log 记录；是否原厂既有未定 | t-20261226-682e8f |
| A6 | ZUXOS C0/C1/C2 候选与 G0–G7 门序（route-plan 12-20） | `Android/reports/route-plan-20261220-zuxos.md:53-70` | **已过期**（12-25 已进桌面；根因=super LP extents 映射写错） | — | `Android/android-aslot-redeploy-20261225.md:1-11` | — |
| A7 | 「禁用 `fastboot --set-active`，只 qbootctl -s a」的 C0 口径 | `Android/reports/route-plan-20261220-zuxos.md:53` | **已过期**（12-25 实测手改 GPT 无效，单发 `--set-active` 才是可用原语） | — | `android-aslot-redeploy-20261225.md:36-40`；consolidated:14 | — |
| A8 | C4 原厂 rawprogram+patch0 + `fastboot -w` | `Android/reports/route-plan-20261220-zuxos.md:72` | **已收口**（永久禁止，硬断言） | — | 三次毁 Linux 根；当前 18 项表只清 userdata/metadata | — |
| A9 | 12-18 E-H/E-I 失败与大版本根因链 | `Android/reports/route-plan-20261220-zuxos.md:90-100` | **已收口**（12-25 修复后进桌面 `sys.boot_completed=1`） | — | `android-aslot-redeploy-20261225.md` §3.3-3.6 | — |
| A10 | 12-19 从 Denial 16 项恢复到 18 项双轨的过程未记录 | `Android/reports/android-native-consolidated-20261225.md:149` | **已过期**（不再阻塞当前路线） | — | 12-25 基线已按 18 项 dump | — |

## 5. 路线 distro

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| D1 | `elden-time-baseline.service` 阻塞 boot（oneshot + 200s 锁等待 + captiva 判据） | `hostnet/reports/time-baseline-captive-portal-investigation-20261219.md:78` | **已收口**（12-19 已在仓内落修：unit `Type=simple` + `RuntimeMaxSec=300`、`flock -n` 让位、time-sync 120 s 挂钟 + HTTP Date 兜底） | — | `distro/rootfs/debian/units-extra/elden-time-baseline.service:18,20`；`hostnet/scripts/elden-time-baseline.sh:134`；`hostnet/scripts/time-sync.sh:16,44` | —（冷启验证见 H1） |
| D2 | `mobian1/droid-juicer !46`（Lenovo elden 固件配置）等维护者合入 | `distro/mobian/README.md:10`；`distro/mobian/droid-juicer-elden-20261203/README.md` | **仅上游等待** | upstream | 合流定稿在库；无需本仓动作 | — |
| D3 | Mobian 7.3 打包脚手架 / 7.2 退役快照 | `distro/mobian/README.md:8-9` | **已收口**（归档留档，无开放 TODO） | — | 目录 README 无待办条目 | — |

## 6. 路线 sensors-userspace

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| S1 | 在机仍原版 iio-sensor-proxy 3.9-1 / libssc 0.4.4-2.1；3.9-4elden（#437+#441+空判）与 libssc 0.4.4+0001-0003 仅备料未部署 | `sensors-userspace/reports/iio-437-441-libssc-background-20261224.md:181` | **需上机**（部署窗口） | device | 建议作为独立桌面稳定性工作项 | t-20261226-6f9a88 |
| S2 | libssc 不处理 Message 130 错误事件 → `open_sync` 挂死；上游 issue 化决策 | `sensors-userspace/reports/libssc-message130-research-20261224.md:18-19` | **需人工裁决**（是否开 issue/拆两件） | human | 0803=INVALID_TYPE / 0802=NOT_SUPPORTED 已解码；上游无重复 | t-20261226-a60558 |
| S3 | iio 3.9 同 tick Claim+Release 25 s 超时（延迟应答数组未排空）上游未记录 | `sensors-userspace/reports/iio-claim-release-25s-20261224.md:16` | **需人工裁决**（是否上游报告） | human | 已在设备正向复现；非 #437/#441；3.9-3elden/4elden 与 !415 均不修 | t-20261226-7b3f9a |
| S4 | elden accel 固件 attributes 的 rate/stream-type 列表未证实（只读探测方案 A 未执行） | `sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md:20,101` | **需上机** | device | 方案 A 只做 SUID+GET_ATTRIBUTES（不 enable） | t-20261226-3b5354 |
| S5 | 固件 sample_rate / on-change 上机实验（低 rate 5/1 Hz 无效、100 Hz 有效、on-change 被拒） | `sensors-userspace/reports/libssc-firmware-rate-device-test-20261224.md:26-52` | **已收口**（已上机得结论） | — | 临时目录已清除、状态已恢复；后续能力缺口上游化见 S2 | — |
| S6 | iio-sensor-proxy 3.9 API/采样/功耗契约调研 | `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md:19` | **已收口**（调研报告） | — | 契约已落盘供 phosh/#1165 引用 | — |

## 7. 路线 integrity

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| I1 | droidloom cell 只读对照探针未在 Linux 分区实跑（对表 ZUXOS 基线） | `integrity/reports/limbus-risk-control-zuxos-20261225.md:135` | **需上机**（Linux 分区会话；切槽需批准门） | device | 探针脚本 `integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh` 就绪 | t-20261226-223d8b |
| I2 | ZUXOS Play Integrity verdict=[] 单变量归因未做 + ErrCode 70036 未证实 | `integrity/reports/limbus-risk-control-zuxos-20261225.md:142-144` | **需上机**（未解；主机设计单变量 + 设备取证） | device | 报告 §5；真 Play Store 已装且 verdict=[] | t-20261226-d9b3d8 |
| I3 | ZUXOS 29 项风控面只读采集 + Limbus 25 s 基线（Kill=0） | `integrity/reports/limbus-risk-control-zuxos-20261225.md:54` | **已收口** | — | `integrity/evidence/zuxos-risk-20261225/collect/checks.tsv` | — |
| I4 | 真 Play Store 安装与 SPIC 真实 verdict 采集 | `integrity/reports/limbus-risk-control-zuxos-20261225.md:37-51` | **已收口** | — | `pi-after-store2/spic-raw.json` | — |

## 8. 路线 forensic

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| F1 | kexec 暖启 panic 根因（`modprobe qcom_iris` / iris_open `memset(video@9c300000)` external abort） | `forensic/reports/kexec-warm-boot-panic-test-20261222.md:85,189` | **已收口**（根因证实；仅残留保护层级未证实） | — | kdump 暖启捕获 panic 栈；a/b 对照 `rmmod` 后不再 abort | — |
| F2 | kexec 退出侧 `.shutdown` quiesce 修复（仅方案） | `forensic/reports/kexec-quiesce-plan-20261224.md:11,185` | **主机可推进** | host | 同 K15 | t-20261226-3e960c |
| F3 | kdump D23 `--go` 全链触发未执行（重启级动作需批准） | `forensic/README.md:27`；`forensic/reports/kexec-warm-boot-panic-test-20261222.md:47` | **需人工裁决**（批准窗口） | human | `d23-kdump-run.sh` 默认 dry-run；-`likely`证据在 `/var/crash` 未删 | t-20261226-f4e11b |
| F4 | pstore 原 Mu UEFI/GRUB 固件分配路径未复现（缺 ESP+UEFI 链路） | `forensic/reports/pstore-uefi-grub-path-research-20261224.md:12,48` | **需人工裁决** + 需上机（写 GPT/切槽） | human+device | 唯一真复现路径要恢复 eldenesp + ESP；与 U1 联动 | t-20261226-3b39a0 |
| F5 | forensic-channel pstore 判据三态修复 + 夹具自证 | `forensic/reports/forensic-channel-pstore-fix-20261220.md:139` | **已收口**（selftest 夹具通过） | — | 脚本 `forensic/scripts/forensic-channel.sh --selftest` | — |

## 9. 路线 hostnet

| # | 条目 | 来源 file:line | 现状判定 | 下一步归属 | 证据指针 | task id |
|---|---|---|---|---|---|---|
| H1 | elden-time-baseline/time-sync 修复后真机冷启三场景验证未做 | `hostnet/reports/time-baseline-captive-portal-investigation-20261219.md:78` | **需上机**（冷启会中断当前会话/设备现态，需批准） | device | 脚本/unit 已在仓内改；无后续冷启报告 | t-20261226-311adf |
| H2 | `net-egress.sh` 临时路由（重启失效）与历史持久化讨论 | `hostnet/README.md:47` | **已过期/非待办**（历史设计讨论，无 12-2x 待办） | — | `device/archive/topics/NET-EGRESS-PLAN-2026-10-01.md` | — |
| H3 | `time-sync.sh` / `elden-time-baseline.sh` 代码修复本身 | `hostnet/README.md:32-33` | **已收口**（12-19 已落修并保留 doctor 锚点） | — | 同 D1 | — |

---

## 10. 需人工在场 / 看屏 / 触摸 / 物理旋转 / 按键 / 录屏 的 human/device 批次候选

> 以下为**不能由 host-only 自动流程闭环**的项；建议集中排一个带人在场的设备窗口批次（按窗口互斥资源 `device:1` 串行）。

| 批次候选 | 项 | 为何必须人工 | 来源/任务 |
|---|---|---|---|
| **HB-1** | [device] Android `vendor_a` 3 debug 块回写原厂 | 回写后 adb 可能停用/需屏上确认 USB 调试与桌面可用；需人在场兜底 | `Android/android-aslot-redeploy-20261225.md:147`；t-20261226-47480d |
| **HB-2** | [device] UEFI/GRUB 菜单部署（P0 备料后可进 P1–P3） | Mu UEFI 3×25 s 台阶/GRUB 菜单只能目视；需**看屏/拍照**与**音量键+电源键**操作；切 active 后 SSH/NCM 会断 | `uefi/reports/uefi-dual-boot-survey-20261225.md:308,§4.7`；t-20261226-a5dace |
| **HB-3** | [device] phosh !2018 物理旋转 + 真实触摸 tap 补测 | 需**手持物理旋转机身** normal/left-up/right-up/bottom-up 并**真手指点按旋转按钮**；并看屏核按钮位置/视觉；inhibit 边界需逐个真机 | `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md:82`；t-20261226-824bd9 |
| **HB-4** | [device] App 网格首滑抖动人工观感/录屏复核 | 设备无 `wf-recorder`/`kooha`，Wayland 录屏链路未就绪 ⇒ **人眼或外部录屏**判「不抽搐」 | `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md:87`；t-20261226-a044f1 |
| **HB-5** | [device] stevia !350 真手指/竖屏/长按候选/KEY_DRAG | 本轮只横屏 transform 270 + 注入触摸；**真手指落点手感/竖屏拇指可达性/长按候选**必须人工；且需看屏 | `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md:103-113`；t-20261226-742db7 |
| **HB-6** | [device] ATL !383 listener 点击闭环（out-of-route，按任务要求标注） | headless weston 无输入注入；需在真机对话框**点 OK/Cancel**看 listener 回调 | `device/reports/device-tests-atl-gtk-misc-20261226.md:17,62,93`；t-20261226-c48902 |
| 其他需上机（不需看屏，但需设备窗口/批准） | `sensors` 3.9-4elden/libssc 部署、`phoc` OSK 超时补测、`sensors` GET_ATTRIBUTES 探测、`dts` 0019 上机复验、`iris` framemd5 复跑、KSU root 验证、`integrity` droidloom 探针、`hostnet` 冷启三场景、`audioreach` boot 路径、`forensic` kdump/ESP | 需设备开启/窗口/重启；部分需用户批准（重启/切槽/写盘） | 见 §1–§9 各任务 |

## 11. 边界与未做（如实）

1. 本轮**未访问设备**（无 ssh/adb/fastboot/EDL/device-ctl）；所有「需上机」判定均按报告内「未上机/未证实」状态词，不代以推断。
2. **未做上游/外发**：所有 push/评论/patch 只建 draft 任务，动作留给人工放行门（`send-gate`/`upstream-gate`/用户 approve）。
3. 本轮扫描未逐一穷举**全部**历史 reports；按任务口径聚焦 route-plan、2026-12-2x 最新 reports、主题 README。其余旧报告里的旧待办若无新近证据，按「已过期/不再跟踪」处理并在表中点明。
4. 条目判定中的「已收口」只表示**本轮扫描的特定待办项**有后续证据闭合，不代表整条路线功能完全验收（例如 Android a 槽桌面已成功但仍含 vendor_a debug 块）。
5. taskboard 全部为 `--draft`（未 promote/未 claim），按 `todo-cleanup:20261226:<slug>` 幂等键建立；未改动其它已存在任务。
