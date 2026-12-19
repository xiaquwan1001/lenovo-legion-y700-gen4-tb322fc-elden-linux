# PLAN: 2026-12-09 第六十九轮 — 六个方向并行（ATL / phosh-phoc / droidloom / limbus-反作弊 / 设备 / D10）

拍板（L0，2026-12-09 12:4x CST）：用户交办「各个方向的，比如 atl、phosh、droidloom、limbus 游戏反作弊等等」⇒ 本轮开 **6 条 lane**，
每条只做「主机侧可自主推进且判据可复核」的一段；**零实发**（除 D10 只读跟踪与 B14 前置复核），**设备只一条 lane 持锁**。
**用户侧现状**：主机有 Steam 版 Limbus（Proton）在跑（112% CPU，`ps` 现查）⇒ 所有 lane **不建可见窗口**（一律 `vscreen`）、
不抢 GPU（lane a 只跑 2 枚 APK，不做 16 枚全语料重跑）、重活先 `build-slot`/`mem-slot`。

## 0. 开工读数（L0 现查，2026-12-09T04:3xZ）

| 项 | 读数 | 来源 |
|---|---|---|
| 主机负载 | 负载 1.28/4.38/6.67；内存可用 16801 MB；建议 `-j18`；build-slot 已预约 14/26（僵尸占位，可疑） | `host-load`（12:39:36） |
| 设备 | 在线 Linux，`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk200）；cell `u1001` running / `Android is ready`；`droidloomctl` 在 | `scripts/device-ctl who` + `ssh elden droidloomctl status` |
| 外发 | 12-09 已有 2 封（01:55Z tplg / 03:23Z 回 Loic）；B14 回 Konrad **已批准、定 2026-12-10T00:10Z**（本轮不实发） | `versions/send-log.tsv`、`TASKS/HUMAN.md` H24 |
| 工作区 | clean（`git status --porcelain` 空） | L0 实测 |
| 已知出口坑 | `glab api` 直连 = **HTTP 406**（代理 IPv4 被 CDN 拒）⇒ GitLab 读走 CERNET IPv6 出口（`PITFALLS #866`） | L0 本轮实测 + `PITFALLS` |

## 1. lane 表（文件面互斥；设备只有 e 持锁）

| lane | 域 | 标签:模型 | 允许写的文件面 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | ATL 能力缺口收口：`setTransitionGroup`（java_class）+ flower_finder `Restarter`（system_service）；跟读 `!368/!369` | impl-worker:custom.ustc-pool/ustc-glm | `patches-userland/atl-*/**`（新目录 `atl-gap-r69-20261209/`）、`scripts/atl-*`、`reports/atl-gap-r69-*.md`、`out/atl-gap-r69/**`、`~/.local/atl-*`（前缀） | `gate.sh --lane a` | 无设备；`build-slot`＋`mem-slot`；**只跑 2 枚 APK**；`vscreen` 投虚拟屏 |
| **b** | phosh/phoc：`!2018`/`!2013`/`phoc#125`/`phosh#1165` 只读跟进 + T28 IME relay 断点函数级定因（源码级），有评审则出改版并过真构建 | impl-worker:custom.ustc-pool/ustc-qwen | `wt/t84-rotation-suggest/**`、`patches-userland/phoc-ime-popup-20261129/**`、`reports/{phosh,phoc,t28}-r69-*.md`、`build/phosh-fork-*` | `gate.sh --lane b` | 无设备；GitLab 读走 IPv6；真构建用 `sudo -n /usr/local/sbin/elden-chroot-build`；`build-slot` |
| **c** | droidloom：上游现查（>63 / #106 / #100 / 新 issue）+ T110 台账复核 + T73 旋转判据脚本化（`--check`/`--selftest`，供设备 lane 复跑） | android-compat:custom.ustc-pool/ustc-dsf | `scripts/droidloom-rotation-check.sh`（新）、`reports/droidloom-*-r69-*.md`、`out/droidloom-r69/**` | `gate.sh --lane c` | 无设备（只读 GitHub `gh`）；不 push |
| **d** | limbus 反作弊路线裁决 + G2 C2 完整性（PI/SafetyNet/Widevine）取证面与命令清单 | android-compat:custom.ustc-pool/ustc-dsf | `reports/{limbus-g2-integrity,limbus-verdict}-r69-*.md`、`out/limbus-r69/**` | `gate.sh --lane d` | 无设备（读仓内报告 + apk/工具）；需设备项写成 `TASKS/HUMAN.md` 候选句 |
| **e** | 设备 lane（独占锁）：T73 旋转复测（cell 61 基线）+ cell 完整性现状只读读数 | physical-exec:custom.ustc-pool/ustc-glm | `reports/droidloom-rotation-r69-*.md`、`out/dl-rot-r69/**`、`scripts/device-*`（只修 bug）、`patches/local/droidloom-*`（仅备份记录） | `gate.sh --lane e` | **独占设备**（`scripts/device-lock.sh` / `device-job.sh`）；**零写盘**；`wlr-randr`/`droidloomctl` 形态按 `archive/20261219-reports-old/droidloom-7479-device-20261204.md` §2 坑；改动前备份、收尾还原 |
| **f** | D10 通信（常设）：邮件增量 + 我方 GitLab/GitHub 线程回复态势 + bot-review 一次 + B14 12-10 前置复核（**不实发**） | mail-io:custom.ustc-pool/ustc-dsf | `out/mail-20261209/**`（只读优先）、`out/gitlab-20261209-r69/**`、`reports/{d10-monitor,comm-lane}-r69-*.md`、`versions/bot-review-sent-mids.tsv`（只经脚本） | `gate.sh --lane f` | 无设备；零实发；GitLab 读走 IPv6 |

**禁止面（全部 lane）**：不 `git push`、不 `git commit`（L0 统一）；不改 `INDEX.md` / `TASKS/**` / `PITFALLS/**` / `AGENTS.md` / `versions/`（除 lane f 经脚本写的台账行）；
不动别的 lane 的文件面；不删 `backup/`；**不建可见窗口**（`vscreen` 唯一入口）；**不杀用户的 Steam/Limbus 进程**；
外发一律先问（例外：D10 只读跟踪、ATL/GitLab 回帖已在常设授权内 —— 但**本轮裁定：一律只准备不外发**，外发留给下一轮）。

## 2. lane 任务书要点

### a — ATL 缺口收口（只 2 枚 APK，不做全语料）
1. 输入 = `out/atl-coverage-r49-20261208/gaps.tsv` 第 3/4 行（`spic-v1.4.0` 缺 `AndroidComposeView.setTransitionGroup(Z)V`；`flower_finder` 的 androidx `Restarter` 初始化阶段断言）+ `reports/atl-capability-coverage-r49-20261208.md` §表。
2. 做法：先在 ATL 源码树里**定位这两处到底属谁的层**（`libandroid` NDK 面 vs Java 框架桩层 vs 缺系统服务），给出「可实现 / 语义不可达」判词；**最多实现 1 处**（优先 `setTransitionGroup`，它是有明确签名的 setter），另一处若不可达就写判词，不许硬凑。
3. 判据：改前/改后各跑同一枚 APK（`spic`），贴 `verdict.txt` + `raw/atl.log` 关键行；`scripts/atl-sandbox.sh --self-test` PASS=15 FAIL=0 不许退；`atl-wrap-repro.sh --check` 缺项不增加。
4. 上游面只读：`!368`（`LINKER_DIE_AT_RUNTIME` 讨论）与 `!369`（Vulkan 空句柄）现查评论 ⇒ 有新意见只写「下一动作建议」，**本轮不回帖**。
5. 资源：`build-slot take y700-elden:atl-r69 --jobs 8`（结束 `drop`）、`mem-slot take y700-elden:atl-r69 --mb 4096`；所有 GUI 走 `vscreen lob-remake -- …`。

### b — phosh/phoc
1. 只读跟进（GitLab 经 IPv6 出口，直连 406 要如实记）：`phosh!2018`（我方 rotation-suggest）最新评论/pipeline、`phosh#1165`、`phosh!2013`、`phoc#125`；把「谁在等谁」写成 4 行表。
2. T28 断点定因（源码级，不出设备）：`phoc` 的 IM relay 链（`handle_text_input_enable` → `relay->input_method` → `activate_osk`）与 stevia 渲染侧，**为什么 popup 建起来但屏上无 popup、`text_input_rectangle` 未到达**；产出「函数 + 行号 + 最小下一个实验」，判据必须是可上机单条命令。
3. 若 `!2018` 有新的评审意见 ⇒ 按 review-chain 出改版并跑 `sudo -n /usr/local/sbin/elden-chroot-build …` 或 `scripts/build-phosh-fork-tests.sh --detach` 的真构建（判据 `RESULT: PASS`、`meson test Ok/Fail`）；无意见就只写跟进表。
4. 禁止：不改设备、不 push、不发 MR 评论。

### c — droidloom
1. 上游现查：`gh` 读 `denialwm/droidloom` 最新 release/tag（是否 >`v0.1.0-63`）、`origin/main` 头、`#106`/`#100`/`#74`/`#79`/`#65` 状态与评论数；结论 = 「有无可动作项」一句。
2. `TASK/next/T110` 的 keep 7 逐条在最新上游 `git grep` 复核（retire/keep/unknown），台账数字现算。
3. T73 判据脚本化：写 `scripts/droidloom-rotation-check.sh`（`--check` 读一段现成读数判「拉伸/裁切」，`--selftest` 用合成样本造红造绿、`--help`），供 e lane 与下一轮复用；脚本自测必须能造红。
4. 有 Soong/构建需求一律写「需 AOSP 树」判词，不假装编过。

### d — limbus 反作弊 + G2 完整性（判词与取证面，不碰设备）
1. 结论输入：`reports/limbus-appsealing-static-r49-20261208.md`（免重编路 = 0）、`TASKS/next/T57.md`（已收口）、`TASKS/ANDROID-COMPAT.md` §1 C2、`archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md`、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`。
2. 产出 A：**limbus 路线裁决**——把「还剩哪几条路（重建 image 的 identity/props 面、cell mount 面、GMS/完整性面、放弃）」各写清：代价、判据、**推翻条件**，并给一条**推荐 + 一条不做**（不许含糊「以后再说」）。
3. 产出 B：**G2 C2 完整性取证面清单**——Play Integrity / SafetyNet / Widevine 在 droidloom 上「现在能测什么、用什么命令测、读数落在哪」；对本机已装 cell 的 GMS/DRM 现状只写「待 e lane 读数」的占位，不臆测数值。
4. 需要人/需设备的事项各写一行候选（给 L0 收口进 `TASKS/HUMAN.md`，lane 自己不写该文件）。
5. 禁止：不 launch limbus、不碰 cell、不改 supervisor、不重编 image。

### e — 设备（独占，零写盘优先）
1. 起点读数（改前）：`droidloomctl status`、`grep -o '"release": [0-9]*' /usr/share/droidloom/package.json`、`wlr-randr --json`（transform/scale/enabled）、`loginctl list-sessions`、`ps -eo comm` 计数。
2. T73 旋转复测（cell 61 基线；2026-12-04 的阻塞 = base ≤49 已解除）：开一枚窗口、`wlr-randr --output DSI-1 --transform normal` ↔ `90`，读 `dumpsys window displays` 的 Android 显示尺寸、窗口 `mBounds`、`xdg_toplevel.configure` 行数（presenter `WAYLAND_DEBUG=1` 或轮转日志）、`grim` 截图；判据 = **是否非等比拉伸 / 旧方向窗口**，每步贴原始读数；**阴性对照** = 改回原 transform 后现象复原。
3. 完整性只读读数（喂 d lane）：`dumpsys media.drm`（DRM 安全级别/GMS Widevine 等级）、`pm list packages | grep -Ei 'gms|vending|gmscore'`、`getprop | grep -Ei 'attest|tee|verifiedboot'`、`dumpsys package com.google.android.gms | head`（只读取值）。
4. 写盘纪律：`window-mode` 改配置必须 **先备份 → 记忆属主 1001 → 收尾逐字节还原**（`archive/20261219-reports-old/droidloom-7479-device-20261204.md` §2 坑）；不重装、不清数据、不改 slot、不重启设备；需要重启就说「需用户许可」。
5. 收尾：`device-ctl who` 回 vk200、`slot-switch.sh status` 记读数、离散读数落 `out/dl-rot-r69/`。

### f — D10 通信（零实发）
1. INBOX 增量（人类/机器人分开计数）+ 我方在飞系列（bindings/DTS/wcn7861/aw86927/tplg/battmgr）人类回复现查。
2. GitLab/GitHub 线程态势：`!2018`、`#1165`、`!2013`、`phoc#125`、Mobian `#61`、`droid-juicer !46`、`droidloom #106` —— 只读，记「有无新回复 + 类型」。
3. `bot-review-check.py --series-dir patches/upstream --cache-ttl 1800` **本日一次**；`[High]` 当轮判读并登记处置（只经脚本写 `versions/bot-review-*`）。
4. B14 前置复核（**不实发**）：`send-rate --check --date 2026-12-10 …`、`send-approval --status`、`out/mail-20261209/gate.sh`，把 12-10T00:10Z 实发序列写成 5 步 RUNBOOK 复核句（真 MID 只认 `--send` stdout）。
5. 禁止：任何 `--send`、任何 MR/issue 评论。

## 3. 收口（L0）
1. L0 独立复跑（规则 7）：`gate.sh --all`；另亲手重跑 lane e 的一条设备读数 + lane c 的脚本 selftest + lane f 的 `out/mail-20261209/gate.sh`。
2. SSOT：`INDEX.md` §0（r69 一段）、`TASKS/NEXT.md` §4.0a 指针、`TASKS/next/{T105,T109,T110,T28,T73}.md` / `TASKS/dim/{D4,D24}.md` 增量、
   `TASKS/ANDROID-COMPAT.md` C2、`TASKS/HUMAN.md`（新增需人项）、`PITFALLS`（有新坑才加）。
3. 报告：`reports/round-69-summary-20261209.md`；过程 = `TASKS/sessions/2026-12-09-第六十九轮.md`。
4. `scripts/check-doctor.sh` 全量 FAIL=0（WARN 逐条归类）+ 工作区 clean + 提交。
