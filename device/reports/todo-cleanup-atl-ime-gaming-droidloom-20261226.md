# todo 清理扫描 · ATL / IME / gaming(limbus) / droidloom（2026-12-26）

> 范围：四条路线（`atl/`、`ime/`、`gaming/`、`droidloom/`）下的 **route-plan** 与 **2026-12-2x 最新 reports** 里的
> 待办 / 待测 / 待查 / 待上机 / 未上机 / 未证实 / 未解 / TODO 条目，逐条判定并分流（host / device / human / upstream）。
> 边界：**host-only**（零设备写、零 ssh/adb 写、零 git commit/push、零外发、未删任何旧报告）；
> 仅新增本报告 + taskboard draft 单；四条路线的旧报告/补丁**未改**。
> 扫描口径：`find` 定向四条路线（不走仓根 `grep -rn`）→ `grep -nE 'TODO|待办|待测|待查|待上机|未上机|未证实|未解|未收口|待人工|待裁|待放行|待后续'`
> 命中 99 行 / 32 份文件（route-plan 4 份 + 2026122x/2026123x 报告 28 份）；另按 `TRAJECTORY.md` 的「未收口项」补 12 条已归档到
> `*/archive/20261219-reports-old/` 的历史条目（避免漏掉只在旧报告里存在的未收口项）。

## 0. 数字结论（分类计数）

| 路线 | 条目 | 已收口 | 已过期 | 上游等待 | 主机可推进 | 需上机 | 需人工裁决 |
|---|---:|---:|---:|---:|---:|---:|---:|
| ATL（路线 1） | 26 | 5 | 2 | 4 | 5 | 3 | 7 |
| IME/OSK（路线 4） | 16 | 6 | 2 | 1 | 3 | 4 | 0 |
| gaming（Limbus/rootcap + Steam） | 27 | 11 | 1 | 0 | 9 | 2 | 4 |
| droidloom（路线 2 重部署 + 上游跟读） | 13 | 8 | 0 | 2 | 1 | 2 | 0 |
| **合计** | **82** | **30** | **5** | **7** | **18** | **11** | **11** |

- **taskboard draft 单：新建 20 张 → 去重后本批 live 18 张**（ATL 5 / IME 5 / gaming 5 / droidloom 3）；另 2 张与他 lane 单重叠，合并后取消（见 §3 去重记录）；并回填 2 张他 lane 已建单（`t-20261226-c48902`、`t-20261226-d9b3d8`）的 spec/level。
- **本批顺手修的文件**：`atl/webview/scripts/atl-webview-dialogs.sh`（`--self-test` fixture 路径修正，前一子代理 503 中断前落盘，本批只核对保留未回退；见 §1）。
- **需上机 11 条**、**需人工裁决 11 条**，清单见 §4（不含他 lane 已建单的跨路线项，跨路线指针见 §5）。

## 1. 本批顺手修的文件（核对 + 自检）

| 文件 | 改动 | 状态 |
|---|---|---|
| `atl/webview/scripts/atl-webview-dialogs.sh:1042` | `self_test()` 的 `sbgate` fixture 多建一级 `$gate/atl/runtime/scripts`（脚本迁移到 `atl/webview/scripts/` 后 gate 探旧路径，缺目录会让 P2-1 环境门 case 误红） | `bash -n` rc=0；`--self-test` **81/81 PASS rc=0**（本报告 §0 命令有读数） |
| `atl/TRAJECTORY.md` | 补 12-26 8 个 open MR 本地整改 / `!368` `!369` 只读复核结论（6 行改 2 行） | 与 `atl/open-mrs-rework-20261226/atl-open-mrs-rework-20261226.md` 一致 |
| `gaming/TRAJECTORY.md` | 未决栏写实：KSU 12-25 两轮上机读数、门序 G0–G10 降为历史口径 | 与 `limbus-rootcap-{route,run,complete}-20261225.md` 一致 |
| `ime/TRAJECTORY.md` | 新增「路线 4 收口进度（2026-12-20 路线）」一行（N1/N3 已收口、#57 note、N4/N5/延迟未收口） | 与 `ime/…/NEXT-STEPS.md` §5 一致 |

> 前 4 条为 503 中断的前一子代理遗留改动；本轮**只核对未回退**，并跑自检确认自洽。

## 2. 四条路线逐条判定

> 判定词只用六类：**已收口 / 已过期 / 上游等待 / 主机可推进 / 需上机 / 需人工裁决**。
> 「下一步归属」列：`host` / `device` / `human` / `upstream`；`task` 列给出 taskboard id（`—` = 无单）。

### 2.1 ATL（路线 1）

| # | 条目 | 来源 file:line | 判定 | 归属 | 证据 / 指针 | task |
|---|---|---|---|---|---|---:|
| A1 | `!373` 3 条 resolvable 线程未 resolve（+ 描述含本机路径/表格） | `atl/reports/route-plan-20261220-atl.md:81`；`atl/open-mrs-rework-20261226/atl-open-mrs-rework-20261226.md:41` | 需人工裁决 | human | 12-26 已出 resolve 命令 + 描述改稿（`mr373/thread-replies.md`、`MR-DESCRIPTION.reworked.md`），**外发 0 执行** | t-20261226-a4f30e |
| A2 | `!373` 描述改稿后 U7 WARN（1315 > 1200 软线） | `atl/open-mrs-rework-20261226/atl-open-mrs-rework-20261226.md:119` | 主机可推进 | host | 可选再压缩；随外发单前置 | t-20261226-a4f30e |
| A3 | `!374` commit message 仍 10 行/2 段、口径无回执 | `route-plan:79`；`rework:42` | 需人工裁决 | human | Mis012 12-18「overly verbose」；建议稿为 agent 文案须作者逐字重写 | t-20261226-a4f30e |
| A4 | `!374` 是否拆两 MR / 描述缺 `Signed-off-by:` | `rework:126` | 需人工裁决 | human | 本轮未动其描述（未证实项） | t-20261226-a4f30e |
| A5 | `!375` 冗长 + 「must be fully human-written」+ 线程未 resolve | `route-plan:80`；`rework:43` | 需人工裁决 | human | 回帖草稿 + resolve 命令已备（`mr375/`） | t-20261226-a4f30e |
| A6 | `!376` message 9 行弱 R3 观察、0 评论 | `route-plan:82`；`rework:44` | 上游等待 | upstream | 无硬命中；可选 `COMMIT-MESSAGE.txt` 仅在作者决定改时 push | — |
| A7 | `!368`/`!369` 等待；`!368` 曾 `merge_status=unchecked` | `route-plan:73-84`；`atl/TRAJECTORY.md:34` | 已收口 | — | 12-26 只读复核：均在 `master@2db81583` 上、无冲突/无未 resolve 线程/无需整改（`open-mrs-rework-20261226/mr368/README.md`、`mr369/README.md`） | — |
| A8 | `!379` 设计：主线程嵌套 `GMainLoop` 30 s 是否可接受 | `rework:114`；`rework:53-55` | 上游等待 | upstream | 描述已显式提问并引 `!377`（同类被否先例）；无回执 | — |
| A9 | `!379` 真机「弹窗→点击→JS 回值」闭环 | `rework:45,115`；`device/reports/device-tests-atl-gtk-misc-20261226.md:17,93` | 需上机 | device | arm64 只证到「弹窗出现、超时未点击」；点击闭环仅 x86 同源构建（xdotool） | t-20261226-c48902 |
| A10 | `!383` `setOnDismissListener` 点击（dismiss）回调闭环 | `rework:46,115`；`atl/reports/atl-mr383-dismiss-test-plan-20261226.md:255-272`；`atl/runtime/reports/researcher-atl-accelerace-gaps-20261222.md:440` | 需上机 | device | arm64 dialog-path 已 PASS（删 println 后 +5/−0）；测法 R1 AT-SPI `DoAction` / R2 `weston --backend=vnc` + 宿主点击 | t-20261226-c48902 |
| A11 | `!383` 是否转 ready（Draft 就绪度） | `rework:87-95` | 需人工裁决 | human | 建议「可以转 ready」，前提是接受 dismiss 点击未证边界 | t-20261226-a4f30e |
| A12 | 待放行外发 0 执行（push×5 / 描述 PUT×3 / resolve×3 / 回帖×3 / 转 ready×1） | `rework:32-33,83-101` | 需人工裁决 | human | 全量命令在 `OUTBOUND-COMMANDS.md`，标「待放行」 | t-20261226-a4f30e |
| A13 | 外发前置：dedup/probe/flood 为 12-22 快照未刷新；gate receipt TTL 4h 已过期 | `rework:127-130,16-18` | 主机可推进 | host | 重跑 `upstream-gate check` + 刷新快照（外发前必做） | t-20261226-a4f30e |
| A14 | S2：16 枚全语料重基线（r104 之后未跑） | `route-plan:123-129`；`atl/webview/reports/atl-nits-20261222.md:220` 类同行 | 主机可推进 | host | 现行口径只能写「推断严格 13/16」；判据见 route-plan S2 | t-20261226-56ef54 |
| A15 | S3：`resources-sdk-from-targetSdk` 以 issue 问口径 | `route-plan:133-142` | 已收口 | — | 已投 **#131**（2026-12-20，12 行/1196 字符，gate rc=0）：`atl/runtime/drafts/atl-resources-sdk-issue-20261220/SENT.md` | — |
| A16 | S4：第三方 `!359` 跟踪，本仓 r110/r116/r121 待其合并后退役/回帖 | `route-plan:143-153`；`atl/TRAJECTORY.md:35` | 上游等待 | upstream | 按 #802 不新开；`!359` 仍 opened/`need_rebase` | — |
| A17 | `atl-webview-client-r135-20261222` 缺独立 after 证据 + `!359` 未合 | `atl/TRAJECTORY.md:31` | 上游等待 | upstream | 与 A16 同源；补丁留本地 | — |
| A18 | S5：真 OpenXR runtime（monado/loader）新容积 | `route-plan:152-161` | 需人工裁决 | human | 需批准下载/构建改变宿主环境；r96 已判「伪造返回值」死路 | t-20261226-164342 |
| A19 | 红线 `redline-check.py` rc=1（`reports/atl-maintainer-reply-r133-20261219.md:5` 1 hit） | `route-plan:169-185` | 已收口 | — | 源仓现查 `REDLINE OK: 43 files / 100 hits <= frozen baseline (45 allowlisted paths)` rc=0 | — |
| A20 | WebView 能力矩阵余项（`loadUrl` http(s)、并发 `evaluateJavascript`、`removeJavascriptInterface`） | `route-plan:45`（§1.2 行） | 已过期 | — | r133 §5 新规：无真实 APK 卡点不立项；dialogs 面已由 `!379`/`!383` 覆盖 | — |
| A21 | MediaCodec 完整 NDK 面（23 `AMediaCodec_*` + 14 `AMediaFormat_*` 恒返回桩） | `route-plan:53` | 已过期 | — | 已定论不列下一步（语料零需求）；只保「解码可见性」判据 | — |
| A22 | 多进程 / 32 位 / Vulkan 真 WSI 三定论不做 | `route-plan:58,60,66` | 已收口 | — | T105 §2 决策⑥/②/③ 已定论；`!370` 非我方待办 | — |
| A23 | 未合入 MR 的真机行为（`!373` arm64 解码探针、`!374`/`!375`/`!376`） | `rework:108-112` | 需上机 | device | 低优先；设备已有 `/opt/atl-arm64`（`atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`） | t-20261226-5ec399 |
| A24 | audit-p2 二复 P2-1/P2-2：`atl-p2-fixes-20261222.md` allowlist 数字 off-by-one（−16 vs −17、7 篇 vs 8 篇）+ P2-7 三项加固未登记 | `atl/reports/reviewer-atl-audit-p2-rereview-20261222.md:90-115` | 主机可推进 | host | 仅改字；`--update` 幂等、allowlist 本身正确 | t-20261226-8b0052 |
| A25 | audit-p2 二复 P2-3：`trajectory-check.py --selftest` 非 git 树抛 traceback | `atl/reports/reviewer-atl-audit-p2-rereview-20261222.md:118-122` | 主机可推进 | host | 可选 `try/except`；主仓/克隆内 `SELFTEST pass=6 fail=0`（本报告 §0 命令） | t-20261226-8b0052 |
| A26 | 「平板 aarch64 无 ATL 运行时、全部证据是宿主 x86」 | `atl/runtime/reports/researcher-atl-accelerace-gaps-20261222.md:441` | 已收口 | — | 12-22 已建 arm64 运行时并跑通 Accelerrace（`atl-arm64-accelerace-real-apk-20261222.md` §0/§3）；12-26 真机 dialog-path PASS | — |

### 2.2 IME/OSK（路线 4）

| # | 条目 | 来源 file:line | 判定 | 归属 | 证据 / 指针 | task |
|---|---|---|---|---|---|---:|
| I1 | N1：两仓 stevia 补丁 0.46→0.59 映射（11/11 判词） | `ime/reports/route-plan-20261220-ime-osk.md:134-139`；`ime/TRAJECTORY.md:31` | 已收口 | — | `ime/reports/ime-osk-patch-inventory-20261220.md` | — |
| I2 | N2：`stevia` pipe 选词协议提案包（U1 旧路线） | `route-plan:141-149` | 已过期 | — | 方向已改走正式 D-Bus completer（`ime/stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/README.md`）；pipe 草案留档不投 | — |
| I3 | N3：上游只读复核（`!348` 已 merged、`#436`/`!830` 已关） | `route-plan:151-156` | 已收口 | — | `ime/reports/ime-osk-upstream-recheck-20261220.md:54-55`（裁定不得再投 cleanup、不得复用旧结论） | — |
| I4 | 正式 D-Bus completer 提案等维护者回复（`#57` note `2973691`；`#131` 保持 closed 未碰） | `ime/stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/NEXT-STEPS.md:1-14,5.1` | 上游等待 | upstream | 设计未定；`#57` 无人工新评论 | — |
| I5 | 正式 D-Bus completer 离线 mock 判据（六条行为） | `NEXT-STEPS.md:3`（§3 第二 bullet） | 主机可推进 | host | 同 `scripts/stevia-formal-ime-proto-selftest.sh` 形态；不连真 D-Bus/不碰设备 | t-20261226-86b9d7 |
| I6 | U1：真机 D-Bus 往返延迟 / 连打手感 | `ime/stevia-formal-ime/reports/stevia-formal-ime-57-comment-20261222.md:21,102,106`；`NEXT-STEPS.md:4` | 需上机 | device | 本轮 `device-ctl` 不可用；离线 mock 不等于真机延迟 | t-20261226-0903c8 |
| I7 | N4：判据脚本 stock 0.59 / overlay 两态适配 | `route-plan:158-163`；`ime/TRAJECTORY.md:31` | 主机可推进 | host | `ime-single-stack.sh`/`osk-flows.sh`/`ime-text-input-capture.sh` 硬编码 trixie/overlay | t-20261226-da2eaf |
| I8 | N5：`stevia #120` 外接键盘 grab 前置设计笔记（投/不投待裁） | `route-plan:165-168`；`ime/TRAJECTORY.md:31` | 主机可推进 | host | 只读笔记；投递「投/不投」需人工放行 | t-20261226-383f8b |
| I9 | 设备根迁移断层：trixie overlay（自编 stevia/phoc 补丁/helper/gschema/语音桥）是否落到新根 **[未证实]** | `route-plan:192,233-235` | 已收口 | — | 12-21 现查：sid 官方 `phosh-osk-stevia(-uim) 0.59.0-1` + `uim-pinyin 2.0.0-3`，无 stevia overlay（`ime/zh-ime/reports/tablet-mobian-phosh-ime-20261221.md` §1/§3） | — |
| I10 | 「0.59 下 RIME schema 缺失」 | `ime/archive/20261219-reports-old/ime-059-schema-align-20261130.md:28-34,86-88` | 已收口 | — | 判据改按 `mobi.phosh.osk.Completers.Rime` 现态探测，缺 schema ⇒ SKIP 不计 FAIL；12-21 起改走 `fcitx5-rime` + `uim:cn` | — |
| I11 | T49 真手指验证（数字键盘回不到面板 + 布局菜单键） | `ime/zh-ime/patches/zh-ime-rime-20261123/BUILD.md:17-18`；`ime/TRAJECTORY.md:29` | 需上机 | device | 主机已核：`device/out/stevia-mr350-r111-20261215/stevia/src/ui/keypad.ui`（main `d9e43aa`）**无** `layout-menu` 键 ⇒ 缺口在 0.59 仍在；补丁 rebase 归 armlinux-phosh | t-20261226-36ef1d |
| I12 | 语音键面板点击（→ `elden-vosk-bridge` 127.0.0.1:2700） | `route-plan:36,70,192`；`ime/archive/…/osk-flows-20261201.md:118` | 需上机 | device | 新根是否装了语音桥未查（随 I9 一并标「当前根未装」）；判据看 VAD/result 而非连接建立 | t-20261226-36ef1d |
| I13 | foot 等非文本客户端收起后回调 / 收起后重弹 | `ime/archive/20261219-reports-old/t98-ime-deactivate-20261203.md:17,183,225` | 需上机 | device | t98 P1 仍需真手指下滑读数（`SetVisible false` 等价路径不能替代） | t-20261226-36ef1d |
| I14 | `phoc #436` / `!830` 上游争议与撤回稿 | `route-plan:90`；`ime/reports/ime-osk-upstream-recheck-20261220.md:54-55` | 已收口 | — | 均已 closed（12-11 我方关）；不得重开、不得复用旧结论 | — |
| I15 | 上游 osk-stub 更名 stevia 后补丁 rebase（短命资产） | `route-plan:19,33`；`ime/TRAJECTORY.md:29` | 已过期 | — | 10 枚 0.46 补丁基线过期；现根是官方 0.59 包，不再投 | — |
| I16 | 真机中文上屏（fcitx5-rime / stevia+uim-pinyin） | `ime/zh-ime/reports/tablet-mobian-phosh-ime-20261221.md:14-16,42-45` | 已收口 | — | fcitx5 end-to-end `nihao space enter` → `你好`；OSK 点候选 → target `TEXT=6 你好` | — |

### 2.3 gaming（Limbus/rootcap + Steam）

| # | 条目 | 来源 file:line | 判定 | 归属 | 证据 / 指针 | task |
|---|---|---|---|---|---|---:|
| G1 | 12-20 门序 G0–G10 | `gaming/limbus/reports/route-plan-20261220-limbus-zuxos-prep.md`（全文）；`gaming/TRAJECTORY.md:32` | 已过期 | — | G1–G7 已由 12-25 两轮上机覆盖；门序文档留作历史口径，现行执行单 = `limbus-rootcap-route-20261225.md` | — |
| G2 | capex 盘面矛盾（12-19 只读 `e-i/rb` vs 复位记载） | `route-plan-20261220-limbus-zuxos-prep.md:324` | 已收口 | — | 根因 = LP extents 非连续 LBA，旧 E-I 把 r3/r4 写进 `system_ext_a`（`limbus-rootcap-route-20261225.md:75`） | — |
| G3 | a 槽能否进桌面 / `sys.boot_completed=1` 从未取得 | `route-plan:325` | 已收口 | — | 12-25 已取得 `sys.boot_completed=1`、`slot=_a`（`route-20261225.md:142` P1；`gaming/TRAJECTORY.md:29`） | — |
| G4 | `metadata` 现值 `0aa4d38c…` 来源未定 | `route-plan:326` | 已收口 | — | Factory data reset 后正常进桌面；`metadata` 回 pre 值仍失败已排除其为唯一变量（`Android/android-aslot-redeploy-20261225.md:64,95`） | — |
| G5 | `vendor_a` 3 个 debug 块的检测面影响 | `route-plan:327`；`route-20261225.md:77,455` | 需人工裁决 | human | 用户已裁**暂不回退**；残留面 = vendor `build.prop` + `init.qcom.usb.rc` 文本 | t-20261226-47480d（既有） |
| G6 | KSU 被检出风险（外证 NeoZygisk #110 未确认） | `route-plan:328`；`route-20261225.md:452` | 已收口 | — | 12-25 两轮（KSU root 在位）`Kill Process`=0、存活 70 s 进前台标题页（`limbus-rootcap-complete-20261225.md:0`） | — |
| G7 | SELinux 对 tracefs 写 / `/proc/<pid>/mem` 读完全未取证 | `route-plan:329`；`route-20261225.md:452` | 已收口 | — | 12-25 已跑通：ftrace 539,375 行归一 `verdict=OK`；R4 snapshot + 定向 dump 9 region/12.5 MiB，Enforcing 未改 | — |
| G8 | 是否允许安装 APK（U-APK 待裁） | `route-plan:77,302`；`route-20261225.md:192` | 已收口 | — | 12-25 第二轮已用 Limbus 1.122.0 + 从 vivo 只读拉取 19 GiB 资源、用户完成 Google 登录 | — |
| G9 | KSU root 在 a 槽 ZUXOS **[未证实]** | `route-20261225.md:450` | 已收口 | — | 12-25 `KSU root uid=0`（`limbus-rootcap-complete-20261225.md:3`；`gaming/TRAJECTORY.md:29`） | — |
| G10 | KernelSU-Next Manager APK 缺件（缺件阻塞） | `route-20261225.md:150,453` | 已收口 | — | 已装（同上 `uid=0` 读数） | — |
| G11 | GPT canonical 口径（18 项双轨 vs Denial 16 项） | `route-20261225.md:130-136,454` | 需人工裁决 | human | (A) 固化 18 项 / (B) 标注 Denial 为历史布局 + 加 `restore` 硬门；裁定前禁任何 Denial `restore*` | t-20261226-2d0aad（既有） |
| G12 | GPT 护栏 DRIFT 假警报与 `restore` 红线 | `route-20261225.md:116-128` | 已收口 | — | 执行口径已定：只信 `android-ksu-flash.sh §2b` + 12-25 dump；禁 Denial `restore*`（脚本改动归 G11 单） | — |
| G13 | LUN0 清单与 Android 侧文档不一致（无 `eldenesp`、`linux17` 直抵 123871226） | `route-20261225.md:457` | 主机可推进 | host | 文档对账；任何写表/写盘前必须现 dump 现查 | t-20261226-2d0aad（既有） |
| G14 | `boot_b` attr byte6 = `0x77`（文档记原厂 `0xf3`） | `route-20261225.md:456` | 主机可推进 | host | 低优先只读核对/记档，不写不动 | — |
| G15 | R2 在 KernelSU 下的判词 **[未证实]** | `route-20261225.md:452` | 已收口 | — | 12-25 两轮 R0–R2 通过（`gaming/TRAJECTORY.md:29`） | — |
| G16 | R3 部分通过（需手工 enable 事件） | `limbus-rootcap-complete-20261225.md:55-60`；`limbus-rootcap-run-20261225.md:138`（§11 #3） | 主机可推进 | host | 现查确认：`probes-stock-r121.spec` 有 **0 条** `ENABLE` 行 ⇒ `--place` 不会写 enable | t-20261226-10f750 |
| G17 | R4 全量 dump 超 256 MiB cap（Unity 2.47 GiB）⇒ 改手工定向 dump | `complete:42`；`run:144`（§11 #7） | 主机可推进 | host | `device-mem-dump.sh` 无定向 pattern 模式 | t-20261226-10f750 |
| G18 | `device-window-sampler` 不认截断 comm、`preflight` syscalls 必 3 FAIL、`host-parse-trace` 含空格 task 记 malformed | `run:141-144`（§11 #4/#5/#6） | 主机可推进 | host | 现查：`host-parse-trace.py:23` 仍 `(?P<task>\S+)`；`device-preflight.sh:68-71` syscalls；`run:139` 需传 `n.LimbusCompany` | t-20261226-10f750 |
| G19 | `android-ksu-flash.sh` §2b 大小写敏感 + §2c product 硬比 `TB322FC`（ABL 返 `elden_prc_wifi`） | `run:138`（§11 #1/#2）；`Android/scripts/android-ksu-flash.sh:131-138,157` | 主机可推进 | host | 现查仍未修（无 `tr 'A-F' 'a-f'`、`:157` 硬比） | t-20261226-10f750 |
| G20 | runblocks 路径漂移 6 处 + `r1.sh:4` 硬编码个人家目录 | `route-20261225.md:296-320` | 主机可推进 | host | 现查仍在：`device/out/limbus-rootcap-r121-20261217/runblocks/r1.sh:11` 指 `$ROOT/scripts/…` | t-20261226-5ee41a |
| G21 | ErrCode 70036 成因 + 无 `.hkr` | `complete:42`；`run:146-152` | 需上机 | device | 候选 = 包名黑名单命中 1 项（`com.rifsxd.ksunext`）；未做单变量 | t-20261226-d9b3d8（与他 lane 单合并） |
| G22 | R5a–R5f 单变量注入 + R6 droidloom 环境修（逐项批准） | `route-20261225.md:266-276,424` | 需人工裁决 | human | 全部待裁，且依赖 R2/R3/R4 有点位 | t-20261226-10a322 |
| G23 | KSU 刷写前置 P2：批准写 `vbmeta_a`/`init_boot_a` + 允许重启进 fastboot | `route-20261225.md:145` | 已收口 | — | 12-25 已刷并拿到 root（G9） | — |
| G24 | P7：是否再走一次 EDL `--backup-only` + 写后读回 | `route-20261225.md:148` | 需人工裁决 | human | 非必须（已有 pre 备份）；属执行窗口现裁项 | —（窗口现裁） |
| G25 | Steam/Proton：真登录/2FA、下载游戏、Proton 启动游戏 | `gaming/TRAJECTORY.md:30` | 需上机 | device | 原生 ARM64 Steam 只到登录界面（日志级）；需人 + 网络窗口 | t-20261226-850072 |
| G26 | x86 层（box64/wine/FEX）按 r91 选型重建 | `gaming/TRAJECTORY.md:31` | 主机可推进 | host | 历史 PoC 环境已不存在 | t-20261226-8739cc |
| G27 | 启动器 standalone Xwayland + OSK 入口（短期绕行已验证）；正式修 = `-Dxwayland=enabled` 重建 phoc | `gaming/TRAJECTORY.md:33` | 主机可推进 | host（armlinux-phosh / 设备主仓） | 正式修不属本仓四路线，只留指针 | — |

### 2.4 droidloom（路线 2 重部署 + 上游跟读）

> 注：droidloom 的 route-plan 只存在于不入库的源仓树
> `droidloom/external/projects/armlinux-droidloom/reports/route-plan-20261220-droidloom-redeploy.md`（`.gitignore` 排除），
> 主仓侧最新报告 = `droidloom/reports/droidloom-upstream-follow-r127-20261217.md` 与 `droidloom/audio/reports/droidloom-issue130-followup-20261221.md`。

| # | 条目 | 来源 file:line | 判定 | 归属 | 证据 / 指针 | task |
|---|---|---|---|---|---|---:|
| D1 | 路线 2 Stage 0–12 重部署门序 | `droidloom/external/projects/armlinux-droidloom/reports/route-plan-20261220-droidloom-redeploy.md`（全文） | 已收口 | — | Stage 12 回归 **7 PASS / 0 FAIL / 1 WARN（环境）**（`droidloom-67-redeploy-20261220.md:191-200`） | — |
| D2 | Stage 8 cell-net WARN（校园网拦裸 IP 探针） | `droidloom-67-redeploy-20261220.md:14,201` | 已收口 | — | 用户 12-20 裁「保留原样」并登记 `droidloom-cellnet-warn-decision-20261220.md` | — |
| D3 | Stage 11 音频播放节点 / PCM **[未证实]** | `droidloom-67-redeploy-20261220.md:172-173,199` | 已收口 | — | §15.1 B-A-B 三臂：B3 rms=77.70 FAIL / A3 rms=970.16 PASS / B4 rms=86.13 FAIL（`droidloom-67-audio-pcm-20261220.md`） | — |
| D4 | P6 合成器 `wp_linux_drm_syncobj_manager_v1` 全局无（`wayland-info` 缺失）**[未证实]** | `route-…-droidloom-redeploy.md:30`；`droidloom-67-redeploy-20261220.md:194` | 已收口 | — | Stage 7 证无 `bind failure`（走 DMA-BUF fence 回退，不重编 phoc） | — |
| D5 | 新根传感器保持安全态；是否具备 libssc/代理面 **[未证实]** | `route-…-droidloom-redeploy.md:297` | 需上机 | device | 启用宿主传感器守护有整机复位前科 ⇒ 需用户在场 + 单独窗口 | t-20261226-8bd3a3 |
| D6 | 开机自启（跨 reboot）未验 | `droidloom-67-redeploy-20261220.md:201` | 已收口 | — | §15.1 旁证：15:31 干净重启后 `droidloomd` boot 后 10.3 s 自动 active、cell `boot_completed=1` | — |
| D7 | 中文输入未验（Trime APK 不在机） | `droidloom-67-redeploy-20261220.md:201` | 需上机 | device | Stage 9 已装 `com.android.droidloom.ime/.HostInputMethod` + Fossify keyboard | t-20261226-435c54 |
| D8 | 是否升 `v0.1.0-67`（待裁） | `droidloom/reports/droidloom-upstream-follow-r127-20261217.md:106,138-141` | 已收口 | — | 已升并上机：`release=67`、8/8 PASS（`droidloom/local-patches/reports/droidloom-67-land-r128-20261217.md:0`）；`droidloom/scripts/droidloom-67-upgrade.sh` 在位 | — |
| D9 | 四条 open issue `#106`/`#119`/`#121`/`#130` 全零回复；`#106` 草稿未发 | `r127:115-126` | 上游等待 | upstream | 按 T110 纪律（同仓每轮 ≤1、不催）不发；出现维护者回复再起下一轮 | — |
| D10 | 跟读 `#136`（`xdg_toplevel suspended`）与 67 `background` 开关交集 | `r127:143` | 上游等待 | upstream | 待 `#136` 维护者回复或 68 发布说明含 `suspended`/workspace | — |
| D11 | 音频判据 `--min-rms 100` 与当前本底（~45–115）贴近，`B2 rms=113.52` 会越阈值 | `droidloom-67-redeploy-20261220.md:246`（§15.1 判据口径备注） | 主机可推进 | host | 脚本 `droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh` 本轮未改 | t-20261226-47d19c |
| D12 | `audio-share-client.service` 污染 sink monitor（干净 A/B 需临时停） | `droidloom-67-redeploy-20261220.md:245` | 已收口 | — | 已记录并复原（`active`、`pw-cat` 回列） | — |
| D13 | 67 未构建/未上机（r127 限制） | `r127:130` | 已收口 | — | r128 已 `cargo build --release --locked` rc=0 并上机 PASS | — |

## 3. 新建 taskboard draft 单（`--draft`，`--key todo-cleanup:20261226:<slug>`）

| route | task id | level | key | 标题 |
|---|---|---|---:|---:|---|
| ATL | `t-20261226-a4f30e` | p1 | `atl-open-mrs-outbound` | [human] ATL 8 open MR 本地整改外发放行（push×5/描述PUT×3/resolve×3/回帖×3/!383 转 ready） |
| ATL | `t-20261226-56ef54` | p2 | `atl-coverage-rebaseline-16` | 主机 ATL 16 枚全语料重基线（r104 后未重跑） |
| ATL | `t-20261226-164342` | p3 | `atl-openxr-runtime-volume` | [human] ATL OpenXR 真 runtime（S5）新容积评估与批准 |
| ATL | `t-20261226-8b0052` | p3 | `atl-rework-doc-hygiene` | 主机 ATL 整改文档卫生（audit-p2 复核 P2-1/P2-2/P2-3） |
| ATL | `t-20261226-5ec399` | p3 | `atl-unmerged-mr-device-verify` | [device] ATL 未合入 MR 行为改动真机验证（!373/!374/!375/!376） |
| ATL | `t-20261226-c48902`（他 lane 建，本批补 spec/升 p2） | p2 | — | [device] ATL !383 listener 点击闭环（dismiss 回调）人工补测 |
| IME | `t-20261226-da2eaf` | p2 | `ime-n4-metrics-dual-state` | 主机 IME 判据脚本 N4：stock 0.59 / overlay 两态适配 |
| IME | `t-20261226-86b9d7` | p3 | `ime-completer-dbus-mock` | 主机 IME 正式 D-Bus completer 离线 mock 判据（六条行为） |
| IME | `t-20261226-0903c8` | p3 | `ime-dbus-latency-device` | [device] stevia #57 正式 D-Bus completer 真机往返延迟（U1） |
| IME | `t-20261226-36ef1d` | p3 | `ime-059-era-device-checks` | [device] IME 0.59 现根三件复核：T49 数字键盘 + 语音键 + 收起后重弹 |
| IME | `t-20261226-383f8b` | p3 | `ime-n5-stevia-120-grab` | [human] IME N5：stevia #120 外接键盘 grab 前置设计笔记 |
| gaming | `t-20261226-10f750` | p2 | `limbus-rootcap-suite-defects` | 主机 gaming/limbus rootcap 套件 8 条缺陷修复 |
| gaming | `t-20261226-10a322` | p2 | `limbus-r5-r6-decision` | [human] Limbus R5a–R5f 单变量注入与 R6 droidloom 环境修逐项裁决 |
| gaming | `t-20261226-5ee41a` | p3 | `limbus-runblocks-path-drift` | 主机 limbus runblocks 路径漂移与硬编码家目录修复 |
| gaming | `t-20261226-850072` | p2 | `gaming-steam-proton-device` | [device] Steam/Proton 真登录/2FA、下载游戏、Proton 启动游戏 |
| gaming | `t-20261226-8739cc` | p3 | `gaming-x86-layer-rebuild` | 主机 gaming x86 兼容层（box64/wine/FEX）按 r91 选型重建 |
| gaming | `t-20261226-d9b3d8`（他 lane 建，本批补 spec/升 p2） | p2 | — | ZUXOS Play Integrity verdict=[] 归因 + ErrCode 70036 未证实 |
| droidloom | `t-20261226-47d19c` | p3 | `droidloom-audio-judge-threshold` | 主机 droidloom `check-audio-output.sh --min-rms 100` 判据收紧 |
| droidloom | `t-20261226-8bd3a3` | p3 | `droidloom-cell-sensors-window` | [device] droidloom cell 传感器面启用（需用户在场单独窗口） |
| droidloom | `t-20261226-435c54` | p3 | `droidloom-cell-cn-ime` | [device] droidloom cell 中文输入未验（Trime APK 不在机） |

**去重记录（本批建后取消 2 张）**

| 取消的 task | 原因 | 合并到 |
|---|---|---|
| `t-20261226-1ffc5a`（`atl-mr383-dismiss-click-closure`） | 他 lane 12-26 已建同内容单；同日还有 in-flight 只读探针 `device/reports/artifacts/atl-dialog-click-closure-20261226/probe-step0.sh` | `t-20261226-c48902`（本批把 spec 扩成两测法并升到 p2） |
| `t-20261226-e1f36d`（`limbus-70036-rootcause`） | 与 `t-20261226-d9b3d8`（同一 70036 未证实项）重叠 | `t-20261226-d9b3d8`（本批并入 gaming/limbus 12-25 读数 + 候选单变量，升 p2） |

**引用的既有单（未重复建）**：`t-20261226-2d0aad`（android-gpt-canonical，覆盖 G11/G13）、
`t-20261226-47480d`（android-vendor-a-stock，覆盖 G5）。

## 4. 需上机 / 需人工裁决清单

### 4.1 需上机（11 条，下一步归属 device）

| 条目 | task | 一句话 | 是否需人在场/风险 |
|---|---|---|---|
| A9 `!379` 真机点击→JS 回值闭环 | t-20261226-c48902 | arm64 只证到「弹窗出现、超时未点击」 | 需输入注入（或人工点屏）；只写 `/opt/atl-arm64` + `/tmp` 并恢复 stock jar |
| A10 `!383` dismiss listener 点击回调闭环 | t-20261226-c48902 | 同上单；测法 R1 AT-SPI / R2 weston vnc | 同上；已有 in-flight 只读探针，执行前去重 |
| A23 未合入 MR 真机行为（!373/!374/!375/!376） | t-20261226-5ec399 | 低优先，仅当被接受或需 arm64 反证 | 低 |
| I6 `#57` D-Bus completer 真机往返延迟（U1） | t-20261226-0903c8 | 每键延迟/连打手感无测量 | 前置：设计先落地 |
| I11 T49 数字键盘真手指验证 | t-20261226-36ef1d | 主机已证上游 0.59 `keypad.ui` 无 layout-menu，补丁归 armlinux-phosh | 需真手指 |
| I12 语音键面板点击（vosk bridge） | t-20261226-36ef1d | 新根是否有桥未查；判据看 VAD/result | 低 |
| I13 收起后重弹（t98 P1 真手指） | t-20261226-36ef1d | `SetVisible false` 不能替代真手指下滑 | 需真手指 |
| G21 AppSealing ErrCode 70036 + 无 `.hkr` | t-20261226-d9b3d8 | 候选 = 包名黑名单命中 `com.rifsxd.ksunext`；未做单变量 | 需 PASS baseline + 设备窗口批准 |
| G25 Steam/Proton 真登录/2FA、下载、启动 | t-20261226-850072 | 现有只到登录界面（日志级） | 需人（账号/2FA）+ 网络窗口 |
| D5 droidloom cell 传感器面启用 | t-20261226-8bd3a3 | 宿主 FastRPC 守护有整机复位前科 | **需用户在场 + 单独窗口** |
| D7 droidloom cell 中文输入 | t-20261226-435c54 | Trime APK 不在机，Fossify 已装 | 低 |

### 4.2 需人工裁决（11 条，下一步归属 human）

| 条目 | task | 待裁问题 |
|---|---|---|
| A1 `!373` resolve 3 线程 + 描述改稿外发 | t-20261226-a4f30e | 是否放行 resolve / PUT description |
| A3 `!374` commit message 人工逐字重写 | t-20261226-a4f30e | Mis012「fully human-written」口径；agent 文案不可代笔 |
| A4 `!374` 是否拆两 MR / 补 `Signed-off-by:` | t-20261226-a4f30e | 拆或补 |
| A5 `!375` commit message 人工逐字重写 + 回帖 + resolve | t-20261226-a4f30e | 硬门；回帖草稿待确认 |
| A11 `!383` 是否转 ready | t-20261226-a4f30e | 接受「dismiss 点击未证」边界则转 ready，否则留 Draft |
| A12 待放行外发整包（push×5 / PUT×3 / resolve×3 / 回帖×3 / 转 ready×1） | t-20261226-a4f30e | 外发门（同仓每轮 ≤1 的口径见 T109） |
| A18 S5 真 OpenXR runtime 新容积 | t-20261226-164342 | 是否批准下载/构建 runtime（改变宿主环境） |
| G5 `vendor_a` 3 个 debug 块是否回写原厂 | t-20261226-47480d | 已裁「暂不回退」，是否要改 |
| G11 GPT canonical 口径（18 项双轨 vs Denial 16 项） | t-20261226-2d0aad | (A) 固化 18 项 / (B) Denial 标历史 + `restore` 硬门 |
| G22 R5a–R5f 单变量注入 + R6 droidloom 环境修 | t-20261226-10a322 | 逐项批准（含 R5e environ 自曝高） |
| G24 是否再走一次 EDL `--backup-only` + 写后读回 | —（窗口现裁） | 已有 pre 备份，非必须 |

## 5. 边界 / 未覆盖（跨路线指针，不重复建单）

- **本批未做**：零设备写、零 ssh/adb 写、零 API 现查（issue/MR 状态取 12-17 / 12-26 报告快照，未重新拉远端）、零外发、
  未改四条路线任何既有报告/补丁/脚本（只新增本报告 + taskboard draft 单）。
- **跨路线项（他 lane 已建单，本报告只留指针）**：
  - GTK `!10837` 与 droid-juicer `!46` 的未上机/未证实（`device/reports/device-tests-atl-gtk-misc-20261226.md:13-14,94-95`）→ 不属本四路线。
  - 传感器主路线（iio-sensor-proxy/libssc/rate 属性）→ `tools todo-cleanup:20261226:sensors-*` 系列单。
  - Android/ZUXOS 主题（vendor_a、GPT canonical、E 门接线）→ `tools todo-cleanup:20261226:android-*` 系列单。
  - `integrity/` 的 Play Integrity verdict=[] / 70036 → 已与本批 G21 合并到 `t-20261226-d9b3d8`。
- **未纳入扫描的面**：四条路线的 `pitfalls/sessions/`、`archive/` 里 2026-12-19 之前的历史报告（除 `TRAJECTORY.md` 点名的
  未收口项已按 I9–I15 补扫）、`*/external/` 里的上游源码树（只读引用，不作为 item 源）。

## 6. 复现命令（本批实际执行，读数见下）

```bash
cd /home/xuqianhui/y700-elden
git status --short && git diff --stat                      # 核对前一子代理遗留改动（保留未回退）
git diff -- atl/TRAJECTORY.md gaming/TRAJECTORY.md ime/TRAJECTORY.md \
            atl/webview/scripts/atl-webview-dialogs.sh     # 4 文件 diff 核对
bash -n atl/webview/scripts/atl-webview-dialogs.sh; echo rc=$?
timeout 600 bash atl/webview/scripts/atl-webview-dialogs.sh --self-test | tail -3

# 扫描面（定向四路线，不用仓根 grep -rn）
find atl ime gaming droidloom -type d -name external -prune -o -type f \
  \( -name '*2026122*' -o -name '*2026123*' -o -name 'route-plan-*' \) -print | sort
grep -nE 'TODO|待办|待测|待查|待上机|未上机|未证实|未解|未收口|待人工|待裁|待放行|待后续' <上述文件> | wc -l   # 99 行

# 主机只读核验（判定依据）
cd atl/external/projects/armlinux-atl && python3 tools/redline-check.py; echo rc=$?
cd atl/external/projects/armlinux-atl && python3 tools/trajectory-check.py --selftest | tail -2
grep -n "layout-menu" device/out/stevia-mr350-r111-20261215/stevia/src/ui/keypad.ui
grep -c '^ENABLE ' device/out/limbus-rootcap-r121-20261217/probes-stock-r121.spec
grep -n 'partition-size\|product' Android/scripts/android-ksu-flash.sh | sed -n '1,14p'
grep -n 'LINE_RE' -A2 gaming/limbus/scripts/limbus-rootcap/host-parse-trace.py
sed -n '1,20p' device/out/limbus-rootcap-r121-20261217/runblocks/r1.sh
```

| 命令 | 读数 |
|---|---|
| `bash -n atl/webview/scripts/atl-webview-dialogs.sh` | SYNTAX_OK（rc=0） |
| `atl-webview-dialogs.sh --self-test` | `SELF-TEST PASS: 81/81 对照符合契约（含判红阴性对照）` rc=0 |
| `tools/redline-check.py`（atl 源仓） | `REDLINE OK: 43 files / 100 hits <= frozen baseline (45 allowlisted paths)` rc=0 |
| `tools/trajectory-check.py --selftest`（atl 源仓） | `SELFTEST pass=6 fail=0` |
| `grep layout-menu …/stevia/src/ui/keypad.ui` | 0 命中（main `d9e43aa`，2026-12-15） |
| `grep -c '^ENABLE ' probes-stock-r121.spec` | **0** |
| `android-ksu-flash.sh` §2b/§2c | `:131-138` 无小写归一；`:157` 硬比 `TB322FC` |
| `host-parse-trace.py:23` | `(?P<task>\S+)` 未改 |
| `runblocks/r1.sh:4,11` | `ROOT` 默认个人家目录；`:11` 仍 `$ROOT/scripts/limbus-rootcap/…` |
