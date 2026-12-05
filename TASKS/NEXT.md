## 4. 下一步（按顺序，含并行项）

> **本节只列开放项，一行一句结论 + 指针。** 历史裁决、已收口条目、N1/N2 全过程与旧编号 1–11 条**逐字**下沉 →
> `sessions/2026-11-03-TASKS-§4-待办沿革.md`（2026-11-03 前的 §4 全文，零删改）；
> **2026-11-14 的第二轮压缩**（19 个长块 → 结论+指针）沉到 `sessions/2026-11-14-TASKS-4-沿革下沉.md`（逐块 `§4-N`）。
> 功能状态只在 §1 任务行维护；未解/未收口只读 §0 与 §5；上游投递队列以 §7 为准。

> **★2026-11-21（全天增量）①–⑨ 过程叙事已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §E（2026-11-29 拆分，零改写）。

⑨ S5 取证件两侧能造（boot/vendor_boot v4 cmdline 改写器 + doctor §27）、fastboot 假 MISS 修掉（#699）。

**当前口径（2026-10-06 立，2026-11-03 复核）**

- **本轮主线** = 尽可能覆盖硬件驱动；判据 =「命令 + 原始输出」可复现。
- **本轮不投入**：Q24（2026-10-23 停止采样——根因已指名、日常线免疫，只读 §5 Q24）。UEFI/G1-29 已于 2026-11-01 恢复推进；G1-26/27/28 已出列。
- **迭代通道**：`fastboot boot`（零写盘）/ `--flash`；**kexec 定位 = 不需显示/网络的调试快环**（K3 裁决）——`mask=1` 全链零掉电、目标内核能起（写盘 marker + `nokaslr` 实证），但带磁盘根时死于 Q28 同源 bonded DSI 初始化，且 `0154` 对 kexec 机制性无效 ⇒ **本机 kexec 拿不到显示**；工程侧见 §7 M9，全过程见归档。
- **内核基线**：`clean/base`（= vk64 内核源 `d02658e63`，tag `baseline/clean-base`）为唯一功能基线；分界与旧树处置见归档。
- **boot_b 形态 / 上机纪律 / 归因分层**：只在 `DEVICE/README.md` §1.1、`PITFALLS` #3/#115 维护，本文件不复述。

- **★2026-12-05 第二十五轮（2 lane，gate a/b 全 rc=0；账 = `.pi/plans/2026-12-05-第二十五轮-ATL输入实测-prefix探测-WCN7861v3备料/`）**：
  - **T108 前提被推翻 + 收口（lane a）**：ATL 输入**没有 ABI 缺陷**——App 只用 `AMotionEvent_*`/`AInputEvent_*` 访问器、不读结构体；
    上一轮的「跳表只认 6..13」是索引/条件码读错（索引=`type`，`sub 6; ja` 只排 `type>6`，1/2/3 正是 Down/Up/Move）。
    `atl-audio-probe.sh --run tunnel --tap` = **audible（RMS=4632.4，rc=0）**，无 `--tap` = **silent（RMS=0.0，rc=1）**；
    工具件：sandbox 默认前缀探测 wrap、probe `--tap`（xdotool/XTEST）+ parec 优先、shim 加 Enqueue 计数（self-test 仍 14/0）⇒ `reports/atl-input-r25-20261205.md`、PITFALLS **#844/#845/#846**
  - **WCN7861 v3 备料（lane b，未发）**：只改 1/2 subject 加 `Bluetooth:` 前缀 + cover 说明 MAINTAINERS；两枚正文与 v2 逐字节同，
    `msg-style GREEN`、`SEND.sh --dry-run` 3 封通过 ⇒ `patches/upstream/wcn7861-bt-v3-20261205/`
- **★2026-12-05 第二十四轮（6 lane，gate a–f 全 rc=0，父代理逐条独立重跑；账 = `.pi/plans/2026-12-05-第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding/`）**：
  - **limbus syscall 面（lane a，设备窗）= 「未观测通道命中」**：`/proc/self/maps` openat **19** + maps fd 复读 **1130**（单 tid）/ **1181**（全体 fd 82）；`ptrace` **3**（自瞄 fork 子进程，`NSpid` 实证）；`inotify` 1+1；`/system/build.prop` **0**（属性走 `/dev/__properties__` 86 事件）；另命中 `unshare(CLONE_NEWNS)` 2 + `mount` 15 + `/proc/self/fd` 全表枚举；阴性对照 phoc 通道命中 **0 行**。**口径修正：`Thread-3` 只有 10 个 syscall，不是判定线程 ⇒ 按进程族看**。边界：通道命中 ≠ 判据 ⇒ `reports/limbus-syscall-r24-20261205.md`、`TASKS/next/T57.md`
  - **ATL 音频（lane b）= shim 升级为真实现（机判 audible）+ 端到端阻塞在输入 ABI**：10 符号 + libpulse-simple，`--self-test` **PASS=14 FAIL=0**（S6 真连 null-sink **RMS=3327.2**）；probe 仍 `silent` 的根因 = App 只在 PlayTone 时 Enqueue、进 PlayScene 需点击，而 **ATL `AInputEvent` 24B vs App 期望 ≥44B** ⇒ **新卡 T108**（最小修法包已就绪）⇒ `reports/atl-audio-r24-20261205.md`、`TASKS/next/T105.md`
  - **droidloom 61/base 差异（lane c，只读）= 差异面定位到 X（集合级）**：`droidloom-android-init`/`servicemanager` 55/59/61 **逐字节同** ⇒ property service 本体无包内差异；59↔61 仅 **9 件**；`#67` 的 health 修**未进任何发布包**；单文件定罪需真机 #67 口径 ⇒ `reports/droidloom-61-base-diff-20261205.md`、`TASKS/dim/D24.md`
  - **T82 binding（lane d）= 台账可修性重分档 + 6 枚 local hygiene 补丁**：45 行重分档（in-flight 18 / wontfix 9 / fix-dts 7 / draft-ready 6 / upstream-dep 4 / artifact 1），**只改 binding 可消的只剩 5 行**；6 枚 `examples:` 属性排序补丁（内核 `dt-check-style --mode=strict` **14→0**，语义不变 6/6 指纹同），走 `patches/local/`（**不进上游**，投真树 `git apply -p4`）⇒ `reports/t82-binding-batch-r24-20261205.md`、`TASKS/next/T82.md`
  - **D10 + bot（lane e，只读）**：窗 3h47m；人类增量 **0**、17 对象 0、patchwork 26 枚 comments 0；**keyring 可读 ⇒ IMAP 实读不是 SKIP**（唯一 SKIP = salsa PAT 401）；bot 全扫 rc=1 / 68 目标 / 未处理 11（1 High/2 Medium/7 Low/1 `[-]`）；唯一真增量 = **bluez.test.bot 对 WCN7861 v2 的 CI** ⇒ `reports/d10-monitor-20261205-e.md`、`reports/bot-review-sweep-20261205-r24-c.md`
  - **WCN7861 v2 CI 判读（父代理）**：`reports/wcn7861-bt-ci-20261205.md` —— 三项 FAIL 全是格式/元数据（CheckPatch **0 errors** 只 1 MAINTAINERS warning；GitLint B1 = git 生成的 `create mode` 行 88>80；SubjectPrefix 缺 `Bluetooth: `），**其余 9 项 PASS**；v3 只需改 1 个 subject 前缀 + cover 说明，**未发**
  - **工具真 bug（lane f）**：`scripts/mailctl.py` 的 IMAP SEARCH `OR` 是二元运算符，旧代码多词拼成一串 ⇒ 单关键词 BAD（`search` 整个不可用）、多词被服务端当**隐式 AND** 静默漏检；修 = 左嵌套 OR + `imap_quote()` 转义 + `imap_kw_wellformed()` 发送前自检，另加 `--field subject|from|any`；selftest **9→23**（含 3 NEG + 1 正对照）⇒ `reports/mailctl-search-fix-20261205.md`、PITFALLS 候选
  - **新增 PITFALLS**：#841 `pw-record --target` 静默回退默认 monitor（假 audible/假 silent）、#842 pipewire-pulse 对不存在 `PULSE_SINK` 静默回退（不能当 NEG）、#843 ftrace 每 CPU 环缓冲 256 MB ⇒ 设备硬复位（归因未证，按规则 12 不深挖）
- **★2026-12-05 第二十三轮（4 lane，gate a–d 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第二十三轮-maps内容面-N5-gmu-ATL音频-上游落点审计/`）**：
  - **limbus maps 面（lane a）= 不可判定 + 抓到品牌条**：`/vendor/overlay/DroidloomFrameworkDisplayOverlay.apk` + idmap 在 6 份 maps 全文各命中 3 行；旧「0 命中」是小写 grep 漏检 ⇒ **PITFALLS #840**；推理边界写明（有品牌串不足以定罪）⇒ `reports/limbus-maps-content-20261205.md`
  - **N5 gmu（lane b）= 驱动 quirk**：`GMU_BYTE_OFFSET` 归一化 ⇒ 两个 DT 形态功能等价，**板 DTS 可直接用上游 `0x3d6c000/0x32000`，无需再上机**；latent = legacy SPTPRAC 路径（a8xx 不可达）⇒ `reports/n5-gmu-dt-20261205.md`
  - **ATL 音频（lane c）= 首次机判 `silent`**：`scripts/atl-audio-probe.sh`（null-sink 采集 + RMS 三态 + 静音反例自检）；tunnel `ran_ok` 但 RMS=0、根因 `SL_RESULT_FEATURE_UNSUPPORTED` ⇒ `reports/atl-audio-r23-20261205.md`
  - **上游落点审计（lane d）**：10 项 = 还在 8 / 投错 1（camss 漏 Mauro）/ 已被做掉 1（M1-U6）/ 转移 0；lore 403 无判别力 ⇒ 用 vger 索引；明日重发需用户点头 + 申请单 ⇒ `reports/upstream-target-audit-20261205.md`
- **★2026-12-05 第二十二轮（4 lane，gate a–d 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第二十二轮-limbus如何过-ATL能力面-droidloom61-上游全盘/`）**：
  - **limbus「如何通过」（lane a）= 属性面结案、仍无可用路线**：静态 `.rodata` 明文只剩 ~17 条（键名/su 黑名单运行时解密）；uprobe 抓到 `Thread-3` 读 **6 个 `ro.*` + 7 个非 ro 键**；`ro.build.version.incremental` 单变量阴性（**2 个可见键**，非严格，修正初稿「1 键」说法）；剩余 maps 内容 / 未观测 syscall / libbinder 重编三面**未验证** ⇒ `reports/limbus-appsealing-howto-20261205.md`
  - **ATL 能力面（lane b）= 11 行矩阵 + shim 边界守卫**：非法 mutex 指针早拒（`EINVAL`，+40/−0）⇒ shim 内 SIGSEGV 消除、归因回 libunity；**不改运行寿命**（三档都 `atl_rc=10`、都 `5-window ran_ok`），对照实验证明死法只会后移（0xd8 → 0x150）⇒ `reports/atl-capability-r22-20261205.md`、`patches-userland/atl-20261205-r22/`
  - **droidloom 61 上机（lane c）= 与 57/58/59 同困**：装包成功但 `Android is ready`/adb ~40 min 全不绿（`waiting for Android's property service to respond`）⇒ 自动+手动回滚，设备守 **55**；上游 `#67` 仍 open、base 仍 `0.1.0-49`（阻塞点）⇒ `reports/droidloom-61-device-20261205.md`、`scripts/droidloom-61-upgrade.sh`
  - **上游全盘一页（lane d）**：真进 torvalds 0 / 进 next 1 系列 3 枚 / qcom for-next 3 件（M3-DTS 1/2+2/2、M10）/ 在飞 8 / 135 目录 198 枚；12-09 四项动作被发信频率政策挡（备而不发）⇒ `reports/upstream-status-20261205.md`
- **★2026-12-05 第二十一轮（3 lane，gate a–c 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第二十一轮-libbinder内容面-ATL-0xd8-通信复核/`）**：
  - **limbus `libbinder` 内容面（lane a）= 该面不可用等长替换法测**：`DROIDLOOM_CELL`(14 B)/`u:r:droidloom_unconfined:s0`(27 B) 等长中性化（文件 985760 B 不变、`cmp -l`=33、sha `82165e0e…`→`a630b620…`）后 **cell 起不来**（20 min 无 `Android is ready`、supervisor 静默消失）⇒ 立即回滚（sha 逐字节同）、判「不可用此法测」；阴性对照 `Root_Detection=1`/20059/kill 2/存活 **4.01 s**（基线 3.98 s）⇒ `reports/limbus-libbinder-surface-20261205.md`
  - **ATL `fault 0xd8` 定因（lane b）**：崩点 `libpthread_bio.so.0 0x3d71` = `bionic_pthread_mutex_lock+64` ⇒ `pthread_wrapper/libpthread.c:501`；根因 = `libunity.so` `SwappyVk_setAutoSwapInterval()` 遍历到的 swappy 记录 `+0x28` 为 NULL → `+0x8` → `+0xd0` = `0xd8`；**不影响窗口路径、但截断运行寿命**（`exit(10)`，`atl_rc=10`）；默认档 5 枚全 `5-window ran_ok` 不回归 ⇒ `reports/atl-pthread-0xd8-20261205.md`、`scripts/atl-pthread-probe.sh`；**L0 复跑还修了一条判据噪声**：宿主显存占满时 GSK 自己的 `vkCreateDevice` 失败被计成 App 的 vulkan 失败（5-window 被降级成 3-native，窗口其实出了），四次对照 3/5 → lavapipe 5/5 → 修后同条件 5/5 → 显存空载补测 5/5，改动 = `atl-run.sh`+`atl-sandbox.sh` 正则加 `Gdk-WARNING|Gtk-WARNING`（PITFALLS #838 补充）
  - **D10 + 上游到期复核（lane c，只读）**：窗内人类/机器人/需我方动作增量均 **0**；A2/P3/`pas dtbfw`/camss **四项 12-09 按期 ping**（未进 torvalds 与 next）；IMAP 因 keyring 锁写 SKIP ⇒ `reports/d10-monitor-20261205-d.md`、`reports/upstream-recheck-20261205.md`
- **★2026-12-05 第二十轮（4 lane，gate a–d 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第二十轮-limbus三键-ATL默认档-sessions指针-DTS-delta/`）**：
  - **limbus 剩余三键全阴性（lane a）**：fingerprint brand（`Lenovo`→`google`，严格单变量 1 行）/ `ro.build.flavor`（→`TB322FC-user`，1 行）/ `ro.product.device`（→`TB322FC`，暴露 3 个可见键、非严格单变量）—— 三条改完 `.hkr` 均 `Root_Detection=1`/`20059`/kill 2/存活 0.52–0.56 s ⇒ **品牌类键都不是判据**；阴性对照仍 kill；回滚 sha 全回 `0f175d5c…` ⇒ `reports/limbus-keys3-20261205.md`
  - **ATL 默认档 5/5 全绿（lane b）**：`native_window.c` 两 hunk 空句柄校验 ⇒ 默认档（无 `ATL_DIRECT_EGL`）5 枚全 `5-window ran_ok`（含 `sample_unity`）；A/B 证明 `fault addr 0x968`（`XGetWindowAttributes+21`）被该补丁消掉；**默认档不必建 X11 子窗**；残留 `libpthread_bio` `fault 0xd8`（不致命，另立卡）⇒ `reports/atl-default-arch-20261205.md`
  - **sessions 指针迁移（lane c）**：329 条合规指针上移到 `TASKS/sessions/README-trim3.md` ⇒ **164 篇出仓**（`~/elden-cache/trim3/20261205/`，账 164 行 + 回滚脚本）；reports 孤儿仍 0（1150 篇）⇒ `reports/trim3-pointer-20261205.md`
  - **DTS v10 delta 备料（lane d，零外发）**：1 枚 delta（`sm8750-lenovo-elden.dts | 13 ++++++++++---` = 4 条 `vin*-supply` + 注释）+ 一页 cover；四门 = apply 0 offset / checkpatch **0E/0W/0C** / msg-style **GREEN** / dtbs_check 新增诊断 **0**；`SEND.sh --dry-run` 2 封 OK，**未发** ⇒ `reports/dts-delta-prep-20261205.md`
- **★2026-12-05 第十九轮（4 lane，gate a–d 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第十九轮-limbus单键-ATL-Vulkan-WSI-精简2-上游批次/`）**：
  - **limbus 单键实验（lane a）**：前置门过；**只改 `ro.product.name`（`bind_product_properties()` 一行）⇒ `.hkr` `Root_Detection` 仍 1 / 20059 / 存活 1.1 s / kill 2→2（与基线逐项同值）⇒ 该键不是判据**（属性面由「加强」收窄，非整面否证）；回滚逐字节核实；剩余单键矩阵 = fingerprint 前两段 / flavor / device ⇒ `reports/limbus-single-key-20261205.md`、`patches-userland/droidloom-single-key-product-name-20261205/`。
  - **ATL 真墙③（lane b）**：`sample_unity` `3-native/vulkan` → **`5-window ran_ok`**，矩阵 **5/5 全 ran_ok**（跨过条件 = ATL `ATL_DIRECT_EGL=1` 支）；定因 = `libandroid/native_window.c:299`（默认档不建子窗）+ `:417-423`（不校验就送 ICD）+ `:458`（caps 直转 ⇒ `XGetWindowAttributes(NULL,0)` 崩，`si_addr=0x968` 与 T105 tombstone 一致）；两 hunk 修法已出报告**未应用**；新增 `scripts/atl-vulkan-wsi.sh`（351 行，自检 17 PASS）⇒ `reports/atl-vulkan-wsi-20261205.md`。
  - **精简第二轮（lane c）**：281 件 2.66 MB 出仓（sessions 172 + reports 109）→ `~/elden-cache/trim2/20261205/`；`PITFALLS` 索引正文压缩 −53.3 KB 而**台账行 469 不变**（最长行 577→499 B）；reports 9 组并篇；`doc-assets` 豁免 +62 行均带出仓理由与回滚；sessions 孤儿仅动 172/354（其余是 reports 孤儿门唯一指针源，下轮做指针迁移）⇒ `reports/trim2-20261205.md`。
  - **上游 12-09 批次（lane d，零外发）**：**elden DTS v10 `1/2` 已 applied（`65f5541efa94`）**，applied 的 `2/2` 是 **v7 内容**（`ca0eb21c2777`），v10 `2/2` 仍有 `+vin12/vin34/vin5/vin7-supply` 真增量 ⇒ **12-10 发 delta**；A2 静默 43.0 天 / P3 18 天 / `pas dtbfw` 39.0 天 / camss 33.0 天（linuxtv 系列 **32920** 更正）；pstore 12-14 复评；命令草案已备**未发** ⇒ `reports/upstream-batch-20261209-20261205.md`。
- **★2026-12-05 第十八轮（4 lane，gate a–d 全 rc=0，父代理独立重跑；账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`）**：
  - **仓库精简（lane a = lean-audit 收尾顺序步 1/4）**：`runs/laneBootAnalyze`(266 MB)+`runs/laneDeviceV3`(226 MB)+`SESSIONS/archive`(127 MB) 移出仓 → `~/elden-cache/trim/20261205/`（`runs/` 493 MB→1.8 MB = **净出仓 491 MB**，零 rm；`SESSIONS/archive` 127 MB **父代理复核时回滚回仓**（移出后 doctor §41 归档索引↔磁盘判红，该门依赖月桶在现场））；`out-archive.py` 23 件 1495.9 MiB → `backup/out-history-20261205/`（同盘 rename，**净释放 0**）；41 个 `.pi/plans` 孤儿出仓；账 `versions/trim-20261205.tsv` 44 行 + 逐目录 MANIFEST 280 行，回滚 `scripts/trim-20261205-rollback.sh --dry-run` ok=44；门 `check-doc-assets` rc=0 / `check-progress-counts --selftest` rc=0 / `docs-health` 0 FAIL / `vk-identity --all` **C 2→C 2**（降级比对非漂移）；`check-doctor` FAIL 7→6（修掉 reports/README 过期），**新增 0** ⇒ `reports/trim-20261205.md`。
  - **文档核实（lane b，47 处 file:line）**：**INDEX 双 §0** 定因（:92 现行 / :208 陈旧）⇒ 父代理把 2026-12-02 版逐字下沉 `archive/topics/INDEX-§0-沿革-20261202.md`（INDEX 575→426 行）；`D14「未发」被 `SENT.md` 推翻`（v2 250×3 实发）与 `T107`/`G2 C9` 两处过时台账已刷；**`docs/architecture.md` 不是本仓死链**（上游 droidloom 仓引用，勿修）⇒ `reports/doc-verify-20261205.md`。
  - **ATL 真墙② 跨过（性质 = 判据假阳性）**：`gles3jni` `3-native/gl` → **`5-window ran_ok`**（960×540 实渲染 16 061 色）；根因 = 夹具 `attribute()` 把 GLThread「surface 到手前的正常等待」（`mHaveEglContext: false … mWaitingForSurface: true`）当 GL 失败（与 #838 同类）⇒ 新 **`PITFALLS #839`**；EGL 桩定死后端面 `x11`/`surfaceless`/`atl-indirect` PASS、`gbm` FAIL（NVIDIA EGL + Mesa gbm 驱动面）；矩阵 4/4 `ran_ok`，tunnel 无 shim 对照仍 `native_symbol` ⇒ `reports/atl-gles-surface-20261205.md`、`scripts/atl-gles-surface.sh`（386 行，`--self-test` 12 PASS 含 3 NEG）。
  - **limbus 反作弊启动（lane d，设备零写盘，锁窗 13:17:41–13:19:54 CST）**：属性面**加强**（app 与 `getprop` 同一 property area：`property_info` 同 inode 307、`r--s` 同设备 00:54；约 25 个品牌实键明文可读，`getprop` 665 键含 68 行品牌）；maps 文本面**削弱**（活进程 414725 与 fork-only 子进程 414740 的 maps `grep -c droidloom` 均 0）；子进程面**削弱**（`sched_process_exec` 全程 0 次，无 popen/execve）；下一步**只做一条** = 只改 `ro.product.name`（前置门 `resolve-activity`，判据 `.hkr` `Root_Detection` 翻 0 ∧ 存活 >60 s）⇒ `reports/limbus-t57-next-20261205.md`、`out/limbus-t57-20261205/`。
- **★2026-12-05 第十七轮（4 lane，gate a–d 全 rc=0；账 = `.pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/`；用户常设授权「备料+编译上机+简洁草案+可复现+diff+可回滚，不必请示」）**：
  - **ATL 真墙①跨过**：现成 `libOpenSLES` 不存在 ⇒ thin shim（7 枚符号，沙箱内挂载）⇒ `ndk_sample_endless_tunnel` **`5-window ran_ok`**（无 shim 对照 `native_symbol/rc=134`）；矩阵 4 枚 = `demo_app ran_ok` / `gles3jni gl` / `sdl2 ran_ok` / `tunnel ran_ok` = `reports/atl-opensles-20261205.md`、`TASKS/next/T107.md`。
  - **判据修复**：归因把 GSK 良性 `vkQueuePresentKHR … VK_SUBOPTIMAL_KHR` 当 Vulkan 失败（4 枚全误判）⇒ `atl-run.sh` + `atl-sandbox.sh` 两处同修 = `PITFALLS #838`。
  - **WCN7861 v2 备料**：`patches/upstream/wcn7861-bt-v2-20261205/`（cover + binding 例 `max-speed`→`3200000` + driver 逐字节同 v1）；四道门 `PREFLIGHT_OK` / checkpatch 0 ERROR / `msg-style VERDICT: GREEN` / `dt_binding_check` rc=0；sashiko 两封逐条回复草案；**已于 2026-12-05T05:00:48Z 实发 250×3**（台账 D14 结项，`patches/upstream/wcn7861-bt-v2-20261205/SENT.md`） = `reports/wcn7861-v2-20261205.md`。
  - **设备取证把机器人口径推翻一半**：现役 fork 终态主机 **8000000**（tracefs）、控制器收 `0x15`=8 Mbps，214 KB TLV 下载全绿；缺陷只在 mainline 侧（无 8 Mbps case、`host_set_baudrate` void 丢 rc） = `reports/wcn7861-baud-evidence-20261205.md`。回信已去掉「无速率码可发」的过强断言。
  - **常设两面**：窗 ≈1 h 06 min，三箱 0 新信、GitLab/GitHub 0 人类增量、bot 全扫 66/未处理 7 与上轮差 0 = `reports/d10-monitor-20261205-c.md` / `reports/bot-review-sweep-20261205-c.md`。
- **★2026-12-05 第十六轮（5 lane，gate a–e 全 rc=0；账 = `.pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/`）**：
  - **ATL P2 落地**（用户「至少一个继续 atl 路线」）：`scripts/atl-sandbox.sh`（bwrap：前缀 ro-bind + per-apk 可写区 + 断网需显式 `--net`）+ `scripts/atl-desktop.sh`（`.desktop` 装/卸 + `--residue` rc0/1/2）；`demo_app` 沙箱内 `stage=5-window/ran_ok/window_hit=1`（实渲染截图）、装→卸残留 0；两脚本 `--self-test` 7/8 各含 NEG = `reports/atl-p2-sandbox-20261205.md`。
  - **ATL 真墙①定因（不是 wrap 表缺一行）**：tunnel 的 `failed to link libgame.so` = **9 枚缺符号**（报错原文被 fake logd 的 INFO 阈值吃掉，需 `ANDROID_LOG_TAGS='*:v'`）；两枚 `libandroid` API 缺口已补（缺项 9→7，`patches-userland/atl-20261205/`），余 7 枚全在 OpenSLES 面 ⇒ 立项 `TASKS/next/T107.md` = `reports/atl-native-wrap-20261205.md`。
  - **D12 裁定（way 留到下一条会话的那条）**：v10 2/2 相对已合入 v7 只差 2 hunk / +10 −3 行（注释 + `pmic@2f` 4 条 `vin*-supply`，功能差 0 三层取证）⇒ **不发 delta**，折进下一版板 DTS 必含项；台账「3708 vs 4021 B」口径纠正 = v9-0002 vs v10-0002（v7=3741）= `reports/d12-dts-v7-v10-20261205.md`。
  - **D10 增量**：人类 10 封（给我方 2 = Bjorn 两条 `Applied`，上轮已入账）；sashiko 在刚投的 WCN7861 上 **1×[High]（真）+ 1×[Medium] + 5×[Low]** ⇒ `reports/d10-monitor-20261205-b.md`。
  - **bot 全扫 rc=2→1**：66 目标 / 未核 38 / 结论 68 / 未处理 7，全部集中在 WCN7861 系列；`[High]` 两次独立判真且**本机板 DTS 也写 `max-speed=<8000000>`**（`build/daily/.../sm8750-lenovo-elden.dts:3042`）⇒ 台账 **D14**（v2 respin，外发需批准）= `reports/bot-review-sweep-20261205-b.md`。
- **★2026-12-05 第十五轮（5 lane，gate a–e 全 rc=0；账 = `.pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/`）**：
  - 门禁拆分工具化（`scripts/round-gate-split.sh` + `round-new.sh` 产 split 形态；十四轮 7 lane 拆分前后 rc 7/7 一致）= `reports/round-gate-split-20261205.md`。
  - 双 DM 修复**跨重启成立**（gdm-greeter 84→0、`--quick` 8P/0F/2S）= `reports/device-reboot-verify-20261205.md`。
  - WCN7861 **驱动侧 consumer 备料**（1 行 `qcom,wcn7861-bt`，四树 grep 0/0、lore 3/0、patchwork 0）= `reports/wcn7861-bt-driver-20261205.md`。
  - D10 通信（人类 2 条 = M10 Applied `6b032524be1` + aw86927 `Tested-by`）= `reports/d10-monitor-20261205.md`。
  - bot 全扫 64/64、未处理 0（纯覆盖债）= `reports/bot-review-sweep-20261205.md`。
  - **2026-12-05 用户在场追加**：WCN7861 成对系列**已投**（3 封 250，lore 3/3）= `patches/upstream/wcn7861-bt-20261205/SENT.md`；**M3-DTS 与 M10 均 Applied**（板绑定 `65f5541e` / 板 DTS `ca0eb21c`(v7) / ADSP `6b032524be1`）；Mobian CI（D8）结项（子流水线 success + 2 枚 arm64 deb）。
  - **下一步（用户 2026-12-05 裁定：留给下一条会话）**：`D12` v7(已合入) vs v10 2/2 逐 hunk 裁定（发 delta 或不做）；doctor §46 `wifi-ipv4` 启动早期假红已修（`PITFALLS #837`，`D10` done）。

> **★2026-12-03 待测项收口轮（父代理 + 5 lane）**：本轮四件读数各自落档，指针如下（每行一个报告，便于各自复核）。
> - **D10 人类面 b 轮**（窗 9 h 50 min：人类 1 条 = Mark Brown 指 `audio-graph.yaml` 措辞；GitLab 14 对象零增量；需我方动作 2 条硬待批）= `reports/d10-monitor-20261203-b.md`。
> - **D10 b 轮两条硬待批的投递侧备料（2026-12-03 lane，**零外发**：未建 MR、未评论、未发信）**：stevia `#127` cleanup MR 的补丁 + 六道门（含交叉整树编译与「二进制逐字节不变」等价证明）+ 标题正文与查重 = `reports/stevia-127-cleanup-mr-20261203.md`。
> - **phosh `#1329`「换不换基座」的实质答复草稿**（109 词、结论 = 已换 Debian forky 官方元包、不换 BengalOS，逐条附仓内证据）= `reports/phosh-1329-reply-draft-20261203.md`。
> - **D10 c 轮**（窗 33 min：人类 0 条，三文件夹 EXISTS 与 b 轮逐一相同 ⇒ 通道正常、无人催）= `reports/d10-monitor-20261203-c.md`。
> - **机器人评审全扫 a 轮**（空缓存 56 条结论 / 未处理 0，rc=2 = 1 系列无 MID 可核；本轮修两处工具假红）= `reports/bot-review-sweep-20261203.md`。
> - **机器人评审全扫 b 轮**（a 轮分类纠错 + 34 个「未核」里 9 个其实投过；[High]/[Medium] 逐条判真伪）= `reports/bot-review-sweep-20261203-b.md`。
> - **D10 d 轮**（窗 3 h 26 min：人类 0 条 / 需我方动作新增 0 条（b 轮 3 条结转全在等对方）/ bot 全扫 rc=2·未处理 0，但 56 条里 51 条靠旧口径 key 兜住 ⇒ 记台账 key 迁移债；另更正任务书 `phosh#127` 应为 salsa `qcom-linux#61`）= `reports/d10-monitor-20261203-d.md`。
> **★2026-12-03 16:4x–17:1x 第三轮（父代理设备窗 + 3 主机 lane）**：
> - **T101 结项**（设备窗，零写盘 `fastboot boot`）：LTS 7.2.15 成对件上机，机器判据全绿（`card0-DSI-1 connected`、面板绑定、`msm_dpu`=10、phoc=1、回归 7P0F3S），**人眼 PASS = 用户现场确认无四条竖带** ⇒ `slice_per_pkt=1` 硬编码为唯一根因、`0005` DSC backport 成立；回程走 `sysrq-b`，trial `20261203T090006Z-t101-dsc-lts72-20261203`。证据 = `reports/t101-dsc-device-20261203.md`（含「截图看不出打包错」判据口径）。
> - **仓库卫生三件**（lane）：reports 索引 5 篇未入 → 0（只走生成器）、`PITFALLS` URL 编码死链 1 → 0、T70 备料件 `a830-chip-id.patch` 从 cache 复制入仓（sha 相同，cache 今天曾整目录消失） = `reports/repo-hygiene-20261203.md`。
> - **开工即红的门已修**：`Y700-elden-linux` 软链目标整目录消失 ⇒ `check-layout.sh` FAIL（pre-commit 恒红）；按 `versions/cache-ledger.tsv` regen 口径重 clone 后 PASS（entries=47），`mesa-26.1.6/a830-chip-id.patch` 仍在位。
> - **D10 e 轮**（窗 4 h 06 min：16 个 GitLab/GitHub 对象人类**零增量**、需外发新增 0；窗内唯一「外部来信」= 我方自己的 probe MR !1 触发的 CI 失败通知）= `reports/d10-monitor-20261203-e.md`。
> - **机器人评审 c 轮**（self-test 24/24、全扫 rc=2 未处理 0；覆盖缺口补核 22 条未登记，**活的 High 仅 1 条** = m2 gamma LUT 越界读；key 迁移债 51/56 可机械收敛）= `reports/bot-review-sweep-20261203-c.md`。
> - **「不编译 AOSP 用安卓包」= 已成立的既成事实 + 一条 8 步流程**：droidloom release 54 跑着、16 个应用、Android 位全来自上游预编译 `base`+`image`；真缺口只有三个 =（① 没有一页带判据的装包命令序列 ② **cell 出网是坏的**（只有 `10.177.0.0/30`、无默认路由、`ping` 100% 丢包，修复不跨重启） ③ 身份天花板只到某一档）；备选 = ATL in Alpine chroot（真·零 Android 镜像）= `reports/android-no-aosp-executable-route-20261203.md`。
> **★2026-12-03 21:3x–22:4x 第四轮（L0 只调度；5 域级 lane + 1 外发核验 + 1 独立复核，账 = `.pi/plans/2026-12-03-第四轮-域级派发/`）**：
> - **A 上游化可发性**（`reports/upstream-ready-check-20261203.md`）：mainline **7.4.0-rc5** / next-20261202，21/21 `apply` rc=0；**Neil Armstrong 今天对 panel v3 给 2×`Reviewed-by` + 4/4 否决「This is a hack, fix it in the core instead」**（最紧，需选案：回信说 core `drm_panel_prepare/enable` 为 void，或撤 4/4 另开 v4 做 core）。
> - **B D10 f 轮**（`reports/d10-monitor-20261203-f.md`，窗 ≈5 h 04 min）：人类 6 条 = Neil 3 封邮件 + fd.o `#343` 3 条 note（`RAOF` 质疑牵连合成器 / `agx` 指描述链接 404 + `nav-back` 事件 vs 手势两分法）；robot 侧 droidloom `#79` 我方补丁被采纳并致谢。
> - **C 机器人评审 d 轮**（`reports/bot-review-sweep-20261203-d.md`）：self-test 24/24；全扫 rc=2（未处理 0 / 未核 34）；m2 gamma LUT 越界读**真缺陷**（`dpu_crtc.c:825/831`，修件在飞 ≈16 天）；key 迁移债 51/56 已出映射。顺手修 `gate.sh` 的 `cd ../..` 深度 bug。
> - **D droidloom**（`reports/droidloom-issue48-20261203.md`）：83 issue / 31 open / 10 簇（人工判读）/ 38 forks / 15 有自有提交；三态 = **只继续投 `#58`、停 `#65`（已闭环）、其余当实验**；每数字配 `gh api` 命令。
> - **E cell-net 部署门**（`reports/cell-net-deploy-gate-20261203.md`）：`--check` MISS=6 与改动前逐行一致（无回归），单 hunk 纯追加 203 行；设备侧 5 项诚实标「门里不判」。
> - **外发修补 3 件**（核验 `reports/outbound-review-20261203.md`、裁决 `reports/droid-juicer-g-e3-decisions-20261203.md`）：stevia `!348` 假证据句已删（`86aac6e`→`1605171`，树不变）；droid-juicer 采纳 `!46` 口径并补 VPU 改名（`b8795b9` + note `4387231095`）；G-E3 **不发厂商函**（驱动 `firmware-name` 可选 + distro non-free）。
> - **独立复核**（`reports/round4-verification-20261203.md`）：gate rc=0、5 lane 抽样全复现、外发对账零出入、**P0/P1 = 0**。
> - **在跑**：上游文稿 lane（`out/mail-20261203/` panel 4/4 两版 + 5 封 ping）、投递落点审计（「真静默 vs 投错位置」）。
> - **待人工/待外发总清单** = `reports/pending-approvals-20261203.md`（A 裁决 2 条 / B 邮件 7 份 / C issue 4 处 / D 设备与凭据 4 项）。
> **★2026-12-03 23:2xZ 第五轮（父代理收 blob 漂移门禁 lane + 接线裁决）**：
> - **门禁验收通过**（`reports/upstream-blob-drift-gate-20261203.md`，父代理独立复跑）：`bash -n` rc=0、`--self-test` 3/3（会绿/会红/不可核不给绿）、真实断面 4 类齐全（未漂 rc=0 / 漂 rc=1 / drm-misc 匿名 302 ⇒ `unverified:html-body` rc=2 / 换树 `gregkh-usb@usb-next` 立刻红）、`--write-baseline` 两态（全可核 ⇒ 写 rc=0；含不可核 ⇒ ABORT 不落盘 rc=2）。
> - **接线裁决**：**不接 `check-doctor`**（全量 193 行 3–5 min 且强依赖网络，rc=2 在二元门里没有位置；要接也只能做成显式联网档 + 只跑在飞子集）；改接 **`send-preflight.sh` 的 opt-in G7**（`--with-blob-drift`：rc=1 拒发、rc=2 默认 `[warn]`；`--blob-drift-strict`：rc=2 也判红），**默认关**（实测无开关时 G7 命中 0 行），`send-preflight --self-test` 回归 **4/4**。commit `81eabb106e`。
> - **未做**：逐系列补 `BASELINE.tsv`（`--write-baseline` 会把现值钉成基线 ⇒ 对已漂的 76 行等于把漂移合法化，只许对「确认要换基线」的件写）；全量扫 rc=1 含作废 draft 与 userland 系列，**不代表 76 处要 rebase**，投递前用 `--series` 点名（在飞子集读数 = 15 未漂 / 5 漂，现役副本 `rebase-20261201/*` 5/5 未漂）。
### 4.0 维度总表（**唯一派发入口**，2026-11-21 建立）

> 一行 = 一个「大方向」。**派子代理先读本表**：按维度派、不同维度可并行（主机侧），同维度内 ≤2 lane；
> 设备串行由**机械脚本**保证，不靠人工排班（2026-12-04 用户裁定更新，旧口径「需设备的一律由主会话串行执行」作废）：设备 lane 走 `scripts/device-job.sh`（整笔持锁 + journal + `--resume`）或 `scripts/device-lock.sh`（lib 单点锁），子代理可直接上机；`adb`/`fastboot` 一律带 `-s <serial>`。每 lane 交付物必须落 `reports/` + 一句可复核判据。
> 详细沿革（11-18 → 11-21 六个长块）已逐字下沉 → `TASKS/sessions/2026-11-21-§4待办区块下沉.md`。
> **★历次 §4 增量叙事（11-21 → 11-25，6 块）已下沉**：逐字原文在 `TASKS/sessions/2026-11-27-TASKS-4-久积叙事下沉.md`；当前待办只读本表与 §4.0a。
>
> **★常设 lane（用户 2026-11-23 定；★2026-12-02 增「机器人评审」一项）**：每轮并行派发**至少一条通信 lane（D10）** —— 查邮件 INBOX + 我方在 **Mobian（gitlab.com/mobian1/*、salsa.debian.org/Mobian-team/*、droid-juicer MR）** 与 **phosh/phoc（gitlab.gnome.org/World/Phosh/*）** 的 MR/issue 回复；**只读，不回复不外发**（发信/推 MR 仍按 §7 逐次放行）。
> **★机器人评审 = 每轮必扫（用户 2026-12-02 要求）**：sashiko-bot / lkp / syzbot 的回复**不进** patchwork comments（`PITFALLS #814`），2026-12-02 那轮就是用户先发现、我们才去看的。
> 机检入口 = `python3 scripts/bot-review-check.py --series patches/upstream/<系列>`（`--series-dir patches/upstream` 全扫；`--self-test` 5/5；退出码 1 = 有未处理 [High] / 3 = [Medium]/[Low]）；
> 处理完用 `--mark-done <台账>` 登记 key。**判据：投出后 ≥10 min 的每一轮都跑一次；出 [High] 当轮处理，不许攒。**
> **D10 逐轮读数 → `TASKS/dim/D10.md`**（2026-11-30 的 g/h/i/j/k/l/m/n/o/p/q 各轮：窗口、判定词、全账路径都在该文件的「复扫轮次读数」表；本表不复述，避免两处漂移。**常设 lane 硬规则见上一行**）。
> **★2026-12-01 并行工作面派发**：按「文件互斥 + 维度隔离」派 4 lane —— D10 通信只读巡检 / N2 panel 4 枚重放（D2）/ M4-c 回 Loic 回帖草稿（D2）/ N6 `gate-upstream-dtbs.sh`（D5）；账与验收口径 = `.pi/plans/2026-12-01-并行工作面派发.md`。**设备面**（T36/T49/T51/T44/T55/T73 上机）本轮不做：设备当前在 Android（HWELS 5.10.43），切 Linux 需物理 BL 流程。
> **★2026-12-02 四条 lane 产物（父代理已独立复跑）**：① **门禁分级固化**（lane A）：新接 5 个子门 38–42（repo 边界 / 订阅台账 / 风格标定 / 会话归档 / 投递预检），ALL 35→40 / FAST 19→23，`--fast` FAIL=0 WARN=3 且总墙钟 2.74 s（改前 2.98–3.11 s）；断面 `reports/gate-matrix-20261202.tsv` + `reports/gate-matrix-refresh-20261202.md` ② **§7 停工令③ 缺口已闭**（lane B）：`&label {}` 跨文件 override（真因 = include 闭包只走一跳）+ 「注释行不算消费者」收紧，`--self-test` 12/12、0001 仍 rc=1、0003 转 rc=0 ⇒ **暂停令撤销**（`TASKS/UPSTREAM.md` §7），`reports/patch-claim-override-20261202.md` ③ **D10 增量**（lane C）：窗内人类 0；补录 Konrad 裁定 G-E3 走 (b)（解锁第 7 枚）+ Mark Brown 对 0003 的流程异议（推翻旧口径），`reports/d10-monitor-20261202.md` ④ **未发送件风格整改**（lane D）：7 系列 cover 重写，27 枚 `.patch` sha 不变，系列 RED 残余全在 commit prose（下一版 punch list），`reports/style-remediation-20261202.md`。
> **★2026-12-01 四条 lane 产物（父代理已独立复跑）**：① `reports/d10-monitor-20261201-b.md`（通信增量：人类 2 条 / 需我方动作 1 条 = `phosh!2005` 4 条代码级评审）② `archive/topics/patches-upstream/novatek-nt36536-panel-v1-20261201/` + `reports/n2-panel-replay-20261201.md`（panel 4 枚：父代理独立 worktree 复跑 apply **4/4 rc=0**、checkpatch **0E/0W/0C ×4**、`SEND.sh --dry-run` **5 封 OK**；**未发**）③ `out/mail-20261201/m4c-camss-reply.txt` + `reports/m4c-loic-reply-draft-20261201.md`（Loic 4 条意见：已处理 2 / 未处理 1 / 需澄清 1，**不需要改代码**；**未发**）。
> **2026-12-01 06:1x 只读巡检**（本轮增量 = `guidog` 在 p-m-s `#26` 给出落点裁决「新 panel + 每 app 子页 + 恢复默认按钮」；`gmobile!131` 已被 merged；`aw88461` 收到 sashiko-bot 5 条自动评审；11 个对象零增量）：`reports/d10-monitor-20261201.md`。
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
> **D18 上游化评估（2026-11-30）**：`reports/d18-upstream-eval-20261130.md` —— 震动强度的 udev 规则在 Debian sid `feedbackd 0.8.11-1` 里已有（我们的只是 trixie 0.8.2 的 workaround）；按键声音是上游内容缺口；词库引擎/功能键该去贡献 MR 而非新开 issue。 **落地**：设备 feedbackd 已升 0.8.11-1 并删掉本机 udev workaround（`reports/feedbackd-0811-upgrade-20261130.md`）。
| **D20** | 下载通道（rayburst/aria2）GitHub release 302+SAS hang | 🟢 过时（2026-11-28 用户裁决：不再跟踪，删待办项；原取证留档） | `TASKS/dim/D20.md` |
| **D19** | 无人值守上机闭环（BL ⇄ Linux） | ✅ | `TASKS/dim/D19.md` |
| **D21** | Gunyah 线现状 （拓展项，用户 2026-11-26 要求「至少一个 lane 负责 gunyah」） | ✅ | `TASKS/dim/D21.md` |
| **D22** | 核实「传感器驱动有问题」这个说法（用户 2026-11-26 要求单独 lane 核实） | ✅ | `TASKS/dim/D22.md` |
| **D23** | 崩溃取证通道（用户 2026-11-26「先修取证」） | ❌ **关闭（2026-12-01 用户裁决：kdump 实测 4 轮无 vmcore ⇒ 测不到就不要了）**；保留降级能力 = 串口抓「崩溃前」输出 + journal boot 边界 | `TASKS/dim/D23.md`、`reports/d23-kdump-20261201.md` |
| **D24** | droidloom 附属仓库整理 + 上游缺陷/社区分叉评估（用户 2026-11-26 设常设 lane；**首轮已收口 2026-11-26，待办见行内**） | 🟡 第三轮已收口（J1 5/6 在位、004 已补回、上游 55 零成本）；横竖屏根因已锁 ⇒ 上游 #79 + 本机 `T73`；**2026-12-04 `#74`/`#79` 均已回帖**（读数取 55，`#79` 给出旋转证据、`#74` 报本机复现不出）；余 = 等 base > 0.1.0-49 再复测 57+ | `TASKS/dim/D24.md`、`reports/droidloom-7479-device-20261204.md` |
| **D25** | 应用网格长按菜单：标记「适合移动应用」+ 卸载（用户 2026-11-30 需求；**两项在机可用 + 真删已验证 + 标记项已投上游 !2013**） | ✅ 2026-11-30 收口（用户实测卸载 Zutty 真删；标记项 MR [phosh !2013](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013) pipeline 18/18 绿） | `TASKS/dim/D25.md` |

**维度互斥/依赖**：D1 必须先于 D7（ESP 在机的面）；D3④ 与 D1 共用一次上机窗；D4 与 D1 争同一收发窗口（**分时**）；D2 的 G7 与 D4 不可同轮（都要 a/b 槽控制权）。


### 4.0a★ 2026-11-27 本轮收口（含 #### 4.0a★N 夜间增量；原文逐字已下沉）

> 本节原文逐字下沉 → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §B（2026-11-29 拆分，零改写）。

### 4.0a 现役待办（2026-11-28 收尾时点；**唯一权威 = 本节 + 各行指针**）

> 只列「下一步可执行」的项；已完成项不在这里复述（它们在各维度文件与 `reports/`）。每条 ≤ 半天，除非标注。
> **★2026-11-29「对齐最新」路线指针块（T61，19 行）已逐字下沉** → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §C。

| # | 待办（一句话） | 状态 | 指针 |
|---|---|---|---|
| — | **已收口 48 项（前批 29 + 本批 19：T6、T38、T46–T48、T50、T52–T55、T59、T61–T66、T68）原文逐字下沉** | ✅ | `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` |
| **T55** | droidloom 里 OSK 退格失效 | ✅ **2026-12-03 用户真机验收三条全过**（Android `⌫` 删、Android `Enter` 生效、桌面 foot `⌫` 仍删）。根因 = OSK 编辑键发 vk 私有顺序码 174（`PITFALLS #826`）；修件 `bc9f7ed0…` 在机 | `TASKS/next/T55.md`、`reports/t55-fixb-device-20261203.md` |
| **T7** | 上游 DTS v10 在飞（v11 仅 cover 备料） | ⏸ upstream-gated（v10 在飞，v11 仅 cover 备料、不可发）；观察判据 = 至 2026-12-10 仍静默且 `qcom.yaml` 未取件 ⇒ 发一封 ping | `TASKS/next/T7.md` |
| **T44** | droidloom 用户态「直接 Ubuntu 编译」立项 | ✅ **2026-12-05 用户验收通过**（真手指输入/Android ⌫/应用切换正常） | `TASKS/next/T44.md` |
| **T49** | 宿主 OSK 数字键盘没有「切回 9 键」入口 | ✅ **2026-12-03 用户验收通过**（🌐 布局菜单 → `Keypad`；9 键入口常显补丁在机） | `TASKS/next/T49.md` |
| **T51** | 自建原生 apk 包管理器 | ✅ **验收通过（12-03 机判+点选；12-05 用 `~/下载/elden-gui-test.apk` 实测 cell 内装/卸提示窗）** | `TASKS/next/T51.md` |
| **T41** | Mobian 上游化通道 | 🟡 账号/分支就绪：fork `mobian-sm8750-7.2`=48bccc69 已推（基线 v7.2.15，+41197/−719），issue #61 已追问 MR 目标分支/LTS 代次/Source 命名/quilt-vs-树内；余 = 等维护者回复后开 MR | `TASKS/next/T41.md` |
| **T28** | phosh：输入法弹窗「键盘意图」上游化 | 🟡 P2 件已出并留在役（T2/T5 协议层 PASS ×2）；未闭合 = 可视层（屏上无 popup）+ T3 `text_input_rectangle` 未达；余 = 人工解锁一次后按报告「一条龙」复跑 | `TASKS/next/T28.md` |
| **T29** | phosh 手势交互/视觉打磨 + 上游化（U1–U6 已起草，逐件待裁） | ✅ 2026-11-30 收口（U1 已投 gmobile !131 且标题对齐 commit 前缀、U2 用户否掉、U3/U4 `pending_accept`=48 设备 px 已取齐并在机验证、U5 挂协议层、U6b 不发） | `TASKS/next/T29.md` |
| **T35** | D13 吞事件 + 返回动画走上游 | ⏸ 等 phoc #125 维护者回复（MR 已转 Draft） | `TASKS/next/T35.md` |
| **T36** | D13 人手验收 3 项 | ✅ **2026-12-03 全部通过**（横竖屏侧边返回 + OSK 弹出时左缘滑动 + 全屏视频内滑动；机判入口 `gesture-apk-flows` 同轮通） | `TASKS/next/T36.md`、`reports/t36-e2e-20261202-b.md` |
| **T57** | Limbus 被 AppSealing 判 root（判据指到 /proc/self/mounts） | 🟡 R0/R1 两轮阴性已排除 SELinux 与 mounts 文本；剩余候选按可测性 = ① bionic 属性面（共享内存，syscall 不可见）② `/proc/self/maps` 品牌串 ③ popen 子进程 / A 类文件内容 | `TASKS/next/T57.md` |
| **T58** | 输入法语音输入 | ✅ **2026-12-03 用户裁定：采用之前的实测结果**（无人 E2E PASS + OSK 语音键桥协议级 PASS + 真人口述曾上词）；当前设备无可用声音 I/O 期间不重测 | `TASKS/next/T58.md` |
| **T60** | phosh 系 0.46→0.59 对齐（已由 T66 整批上机） | ✅ 2026-11-29 晚收口（父代理复跑 ime-single-stack C1–C9 FAIL=0） | `TASKS/next/T60.md` |
| **T67** | 内核 LTS 重放（仅作 Mobian MR 前置）：主机侧已出件、未上机 | 🟡 **主机侧已出件 + 2026-12-03 已上机首验（零写盘）**：引导面 GOOD（`uname -r = 7.2-sm8750`、磁盘根、1494 模块与 UTS 配对、`--failed=0`、context fault=0），**显示面 BAD**（无 card0、`msm_dpu` 绑定行 0 vs 基线 10、phosh=0）⇒ **2026-12-03 16:5x 已翻绿**（T101 的 `0004`+`0005` 修完后同一类件上机：card0/DSI-1 connected/面板绑定/msm_dpu=10/phoc=1/回归 7P0F3S + **用户人眼确认无竖带**）⇒ 「已上机验证」成立，但证据必须写明含 `0004`+`0005`，不是 11-29 pristine 件（`reports/t101-dsc-device-20261203.md`）；余 = Mobian MR 投递（§7 逐次批准）+ LTS 件 reboot 卡 droidloom 收尾。原下一步口径保留：T101 草案（initcall_debug/dyndbg 取 probe 返回值 + 换 7.3.6 DTB 对照）。原「T41 前置」已解除 | `TASKS/next/T67.md`、`reports/t67-lts72-device-20261203.md` |
| **T69** | 跟上游内核差量（a830 已进 mainline：A 类可删 ~330 行 / B 类 8 处适配） | 🟡 B1 chip id 已上机（vk199）；**B3 已做（2026-12-01 只读取证：fuse `0xe8`=232 ⇒ speedbin 2，`supported_hw=BIT(2)`）**；chip id 口径**已定案 = `0x44050001`（2026-12-01 用户裁决，Mesa 侧走回移、已在机 vk199）** | `TASKS/next/T69.md`；**★2026-12-03 对 v7.4-rc4 重放判定（只读+草案，未编译未上机）**：A 类全部成立且多出 1 处（`a8xx_gpu.c` CGC 写）；B 类 10 项（8 项需动作）在「fuse 0xE8=232 ⇒ bin2」前提下**全部照抄上游**；C 类 5 项里 4 项仍必须本地（gdsc flag / PCIe ACTIVE_WAKEUP / board zap firmware-name / gpuss 冷却），C3 跟上游删；3 枚草案 `git apply --check` 通过 | `TASKS/next/T69.md`、`reports/a830-upstream-diff-20261129.md`、`reports/t69-gpu-rc4-replay-20261203.md` |
| **T70** | Mesa 缺 Adreno 830v1 表项 ⇒ 解锁 GPU chip id 0x44050001 | ✅ 2026-11-29 晚收口（5001 上机 + vk199 持久化，830v1 硬件渲染） | `TASKS/next/T70.md` |
| **T56** | §7 M 系列 5 条漂移已逐行合并 | 🟢 已结项（事实消解）：五行已合并；~~①补 ping/作废重做待用户裁决~~ → 2026-12-01 收敛 = A2 v3 已于 2026-11-29T09:19Z 实投（`reports/battmgr-v17-send-20261129.md`，MID `20261129091917.1324744-1`）⇒ 二元不再存在；余 = 等维护者，12-09 时间闸后再议 ping | `TASKS/next/T56.md` |
| **T71** | 设备 apt 更新（安全档） | ✅ 2026-11-29 晚已执行（116 升/0 删；自编件与内核不受影响） | `TASKS/next/T71.md` |
| **T37** | 四处上游线程跟进（常设 D10 顺带）：gmobile !131 review、droidloom #69 表态、phoc… | 🟡 常设跟踪；已投 fd.o #343（opened）+ 酷安 2 篇；gmobile `!131` 标题已对齐；`stevia!344` 已 closed 搬 #127；余 = `phoc!829` 归档复核（等协议层结论）+ `phoc#125` 搬运待裁。**手势协议外部参考与 keysym 否决记录**（pointer-gestures 三阶段先例、phoc `layer_surface_effects_v1`、river、at-spi）= `reports/gesture-protocol-references-20261201.md` | `TASKS/next/T37.md` |
| **T72** | 自编 phoc 0.59 的 Xwayland 路径被编成构建 staging 目录 ⇒ 设备无 X11 | ✅ 2026-11-30 收口：正解 = wrapper 加 `WLR_XWAYLAND=/usr/bin/Xwayland`（phoc 0.59 **无** `xwayland-path` meson 选项，`XWAYLAND_PATH` 编在 wlroots 0.20 subproject）；`xwayland` 已进 `deploy-desktop-shell.sh` PKGS、`verify.sh` 加 F3 判据、规避软链已删、两轮重启复核 | `TASKS/next/T72.md` |
| **T79** | 上游评审风格整改（guidog 关闭 phosh!2013 并点名：先问落点 / 砍噪声 / 人工把关） | 🟡 5 件已落地：语境提取报告 + 技能 `upstream-pr-etiquette` + 4 MR 审计 + 评审归档表 + issue 标签面；**投递已由用户手工完成并复核**（`p-m-s#143` 落地、`stevia!344` closed 且搬 #127、`phosh!2005` 描述+commit trailer 齐）；余 = `phoc#125` 搬运/关 MR 待裁；**历史回帖逐条归档（9 对象 / 12 条，真值非「30+」）= `reports/t79-reply-archive-20261201.md`，表在 `patches-userland/upstream/review-log.md`**；**p-m-s#143 已被关闭（撞 2023 的 #26）⇒ 投前查重硬门 = `--find` + 技能 §1.6 + `PITFALLS #802`**；`stevia#127` 已取证（6 格矩阵实做 4 格 / 0 复现 / 旧前提被推翻）= `reports/stevia-127-trace-20261201.md`，回帖草稿待放行；**★2026-12-01T17:0xZ 时效性核查（live）**：polish-pack 7 件中 **3 件失效**（`stevia-344-description.md`、`pms-issue.md`、`comment-before-edit.md` 半失效）+ **phosh!2005 优先级变了**（`guidog` 11-30T21:13Z 给了 **4 条代码级 inline**，我方 0 回 ⇒ 先答代码再谈描述）⇒ 修正后余量 = ~~① 回 phosh!2005 4 条 inline~~ **2026-12-01T10:09Z 已办**（commit `d08d1247` 推到 `monitor-power-mode-unavailable`、描述补 addendum、回帖 note `2952911`；pipeline 1156439 跑中）② `phoc#125` 等用户裁 ③ `stevia#127` 补 Wayland trace + 最小复现客户端（明细表 = `TASKS/next/T79.md` 末节；未回台账 = `review-log.md` B.2） | `TASKS/next/T79.md` |
| **T80** | 设备自动化调试/控制基础设施（消灭「只能物理按钮/真人手指」） | 🟡 `device-ctl` v2+put/get（selftest 72/72）+ `device-regression.sh`（--ui 10 PASS）+ P1 接入 4 文件；GTK4 行激活、cc 切页视觉耗时、**「听见」三段判据**均已打穿（PASS/FAIL/SKIP 三态上机）；余 = 撕屏取证与音色听感（归人）+ 两条工具缺口；**★2026-12-03 AT-SPI 语义点选试点已做**：`a11y-act` 纯语义点击**成立**（实测打开 Hidden Apps，无坐标）、GTK4 行 action 为空**仍不可语义激活**（#799 同源）、第三方 app 有 extents 而 phosh 自身无 ⇒ 建议立项 `a11y-click`(extents→tap) 与 `device-ctl kill-by-name` | `TASKS/next/T80.md`、`reports/t80-atspi-pilot-20261203.md` |
| **T81** | 部署脚本的裸 `scp` 切 `device-ctl put`（#800 防呆下沉到部署路径） | ✅ 2026-11-30 20:36 结项：§16/§13/§25/`--install-uinput` 四处全切；`deploy --check` MISS=0、6 件设备 sha 与仓内对齐、两处阴性对照（0 字节源 ⇒ 该节 `no`、旧件不被破坏） | `TASKS/next/T81.md` |
| **T73** | droidloom 旋转后合成空间/窗口不跟随（用户 2026-11-30 报）：上游 issue **#79** + 候选修复已贴；本机补丁已出件 | 🟡 补丁出件（抽取单测 3/3）；**未上机**（composer 是 Soong-only，本机无 AOSP 树）；PR 通道被拒；**2026-12-04 已按作者要求回帖**（截图+`WAYLAND_DEBUG`+`logs -n 300`，`xdg_toplevel.configure`=0 ⇒ 主因落在 phoc 不重配 maximized 窗口，`issuecomment-7407615450`）；57+ 复测受阻 base-49 | `TASKS/next/T73.md`、`reports/droidloom-7479-device-20261204.md` |
| **T74** | 凭据真源 = keyring：fd.o/GNOME/salsa 三个 PAT 都在位且 200；fd.o #343 回帖被 spam 风控挡 | 🟡 凭据已核（三面 200）；**fd.o #343 实质回复已投出**（网页路径 note `3818137` + API note `3818229`，07:37Z，报备 `out/mail-20261130/SENT.md`）；余 = 等对方回应 + 出 `wp_navigation_intent_v1` interface XML RFC | `TASKS/next/T74.md` |
| **T75** | 状态栏下拉亮度条偶发丢色（调节正常） | ✅ **结案：设计行为**（自动亮度开 ⇒ `has-origin=FALSE` ⇒ 不画填充；上游 `cfb5bf4c` 有意） | `TASKS/next/T75.md` |
| **T76** | 设置交互（实为 gnome-control-center 48.4）：首行恒高光 / 切页延迟 / 点太快只高亮不切换 | 🟡 ① `:hover` 残留（设计）② **已机判×2**：建面板 8–141 ms（中位 15–25）+ 换页视觉落定中位 158–211 ms（净 50–110，通道 103）⇒ **cc 侧不足以解释「明显延迟」** ③ **已结案 = 8 px 拖动阈值**（25/25 不丢，阳性对照会红）；余 = 真手指触摸链 / OSK layer、phosh 快速设置 revealer 排队（另一套判据） | `TASKS/next/T76.md` |
| **T77** | 震动强度 UI 入口 | ✅ **入口已恢复**：应用网格「Mobile Settings → Feedback → Haptic strength」；控制面 `feedbackd max-haptic-strength`(0–1)；第二入口自研「键盘设置」；未做小项 = 应用网格重复「键盘设置」两份 .desktop（删旧份或 NoDisplay，并改 `deploy §23` 判据为「只有一份」） | `TASKS/next/T77.md` |
| **T78** | 装/自编 `phosh-mobile-settings`（震动强度面板缺席的真因） | ✅ **已上机 `0.55.0-elden1`**；用户实测 Feedback 面板正常；余 = 震动等级手感（用户「后面调」） | `TASKS/next/T78.md` |
| **T82** | 板级 DT/驱动上游规范**差集**（合规 ≠ 完整）：纯上游 schema 下 `CHECK_DTBS` 诊断 **45** 条（日常线自带 binding 只剩 1 条）、`dt-check-style --strict` 914 条 | 🟡 门禁 + 台账已落地：`scripts/gate-board-dts-pure-upstream.sh`（run A=1/run C=45 实跑一致，ratchet 基线 + `--selftest` + doctor ALL 档 37 子门）+ `versions/dt-conformance-ledger.tsv` 45 行（修法分布 upstream-dep 25 / fix-binding 13 / fix-dts 6）+ 3 枚安全 binding 草案（run C 45→41）；**已实发 3 枚 binding**（`out/mail-20261202/`，3/3 `Result: 250`，0001 lore 归档已核；Subject 误带 `1/3..3/3` 已记 `PITFALLS #812`）；另 0004 dwc3 usb-psy-name 已备；**风险已爆**：三枚 binding 中 0002 被 Luca Weiss 拒（claim 循环自证）、0001 被 Konrad 判 slop、0004 撞 Venkat 重复 ⇒ 已 withdraw/认收/撤回，并加投递暂停与 claim/preflight/approval/G5 四道门（`PITFALLS #813/#814`）；余 = 13 缺 schema/1 根 compatible（upstream-dep）、D18–D21 等 dwc3 v17 合入后复测、**7 条 fix-dts 计划已出**（`reports/t82-fixdts-deviceplan-20261201.md`：QEMU 全判不了 ⇒ 需上机 + 探针，估 3–4 冷起轮/2.5–3 人日，优先 D28/D29）、5 条 wontfix-binding（需驱动+binding 联合系列） | `TASKS/next/T82.md`、`reports/t82-fixdts-prep-20261203.md` ；**★2026-12-03 备件已出**：D03/D15+D16/D28+D29 三枚 DT 补丁（`patches-userland/dt-fixdts-20261203/`）在纯上游 schema 下诊断 **45→40**（消失 5 条 = 本批，新增 0；run A 无回归），逐枚归因与设备窗探针在 `reports/t82-fixdts-prep-20261203.md`；余 = 上机冷起验证（MX 是否必需 / 音频 SMMU 流 / 显示 SMMU）；**★2026-12-03 12:0x 已上机（零写盘 fastboot boot，生产同代 ramdisk）**：**0003 判 FAIL（新增 10 条 stream 0x800 SMMU fault，基线 0 ⇒ 回滚）**、**0002 不得落地（新增 `q6apm-dai … SMR mask 0x80 out of range for SMMU (0x2)`，音频半边 SKIP）**、0001 现象正常（root 挂上、clk/ufs 0 失败）；另记一次未定因整机复位（无 pstore/panic）⇒ `reports/t82-fixdts-device-20261203.md`；**★2026-12-03 13:4x 0001-only 冷起复验 = GOOD**（12 样本×60 s：boot_id 恒定、context fault=0、SMR=22=基线、clk/ufs fail=0、`--failed`=0、回归 8P/0F/2S；音频 SKIP 且定因 = droidloom 音频桥常驻把 monitor 地板抬到 −37 dBFS）⇒ `reports/t82-0001-coldboot-device-20261203.md`、trial `20261203T045821Z-t82-0001-coldboot-20261203.json`；**★2026-12-04 06:2x 0003 复测 = PASS（根因已定死 + 修法上机验证）**：0003 判红不是 DT 写法错，而是本机 fork 的 `arm_smmu_map_boot_framebuffer()`（`arm-smmu.c:1165-1218`，来自 `3a3f694f2`）只认 `qcom,sm8750-dpu` 这个 master、`memory-region` 只从父节点取 ⇒ 0003 把 master 换成 mdss 后恒等映射被早退 ⇒ splash 物理区落进无页表域（`fsr=0x402` TF、`cbfrsynra` SID=`0x800` = mdss）；修正件 `patches-userland/dt-fixdts-20261203/0004-*.patch`（fork-local，不作上游件）+ 0003 成对编 `out/boot-elden-t82-0003-0004-20261204.img`（`5f3f2f6a…`，UTS 钉死在机串）**零写盘 `fastboot boot` 上机 = 0 条 context fault**（改前同 DT 10 条）、dmesg 出现 `platform ae00000.display-subsystem: boot framebuffer mapped before SID switch`、`card0-DSI-1 connected`/`msm_dpu` 绑定/`phoc`=1/`--failed`=0/回归 **7P0F3S**；回程 sysrq-b 已回生产 boot_b（DT 复核 = mdss 无 iommus、DPU 有 ⇒ 确为生产 DT）。结论：**0003 可落地但必须与 0004 同伴（内核先、DT 后）**；0002 仍「不得落地」；0001 本轮未打（单变量）。trial `20261203T222346Z-t82-0003-0004-retest-20261204.json`（PASS）、`reports/t82-0003-0004-device-20261204.md`；设备已回生产 boot_b；**★2026-12-04 19:4x 台账收口（C4 结项）**：0001 冷起 GOOD / 0002 **不做**（内核侧 vk200 已把 `SMR mask out of range` 22→0，DT 不再放宽）/ 0003 与 0004 **必须成对**（内核先、DT 后）/ 0004 = fork-local 不作上游件；余项（13 缺 schema、5 wontfix-binding、D18–D21 等 dwc3 v17）见 `TASKS/next/T82.md` ★2026-12-04 收口结论节 + `reports/t82-ledger-close-20261204.md`；**★2026-12-04 20:2x 余项细化（第十三轮 lane d）**：`reports/t82-remaining-ledger-20261204.md` —— 13 条缺 schema = **等上游 12**（D02/D04/D05/D06/D08/D11/D13/D22/D25/D26/D27/D42，各由在飞系列承载）+ **可自造 1**（D07 `wcn7861-bt`，无任何上游系列 ⇒ 须按 §7 立项）；5 条 wontfix-binding（D09/D10/D30/D31/D32+D33）逐条给了「需哪个联合件 / 不做会怎样」；**arm-smmu 判定（父代理 20:3x 复核后口径）**：上游 pristine `arm-smmu-qcom.c:450-529` **已有**「导入固件有效 SMR」的循环（`arm-smmu.c:2113` 有 `preserved %d boot mapping` 日志），差别只在「保 BYPASS vs 保固件活翻译」⇒ fork 形态（跳过 reset + `qcom,sm8750-dpu` 平台硬编码 + DT 新属性）不可投；但由此出现**不依赖 fork ABI 的窄改候选**：上游 `arm_smmu_test_smr_masks()` 只用一个空闲 SMR 测宽、不并入已导入的固件 mask，而 attach 校验 `mask & ~smr_mask_mask` 会拒（`arm-smmu.c:1524-1526`）⇒ 候选 = 导入时 `smr_mask_mask |= smrs[i].mask`（已登记台账 **D9**，备料可自主、投递需 §7 批准）；证据与更正 = `reports/preserve-abi-upstream-research-20261204.md` §更正A/B/C、`reports/m-series-preserve-mask-prep-20261204.md` §更正1-3 |
| **T83** | 私有固件 blob 可替代性分级（20 件 = A 7 / G 5 / H 8；总 12–20 人日） | 🟡 零成本 3 件已备件：`scripts/firmware-swap-a-class.sh`（`--check/--apply/--rollback/--selftest` 全绿，本轮只 dry-run）＋上游候选件 sha 表；**两处更正** = vpu35_p4 裸名是 WHENCE Link 别名、上游件是 QC **test key** 签名（「可分发 ≠ 可直接换」）、skl_hda 属 dpkg 不 unlink；**A 类 haptic 已变我方产物**（`tools/fwgen/aw86927-waveform.py` parse→emit 逐字节相等，4 profile 过驱动校验链）；BDF 容器可裁剪/重打包（2.25 MB→113 KB，载荷逐字节同）+ **新发现**：容器里 board 名是 `device=1107` 而本机 PCI `17cb:110e`（精确匹配 `core.c:353-357`）⇒ 光改 `board_api1_only=false` 无效；**ACF 命题消解**：原件 1792 B **本身就是仅 REG**（4 段全 `data_type=4 ACF_SEC_TYPE_HDR_REG`，无 DSP 段），`tools/fwgen/aw88461-acf.py verify` = `emit(reg)` 逐字节等于原件（sha `9f2a14b4…`）；驱动 `aw88395_lib.c:562/:1140`、`aw88461.c:233-249` 无 DSP 必填。**haptic 已真上机**（设备件改 `7f81d4b1…`，备份在 `/root/fw-backup-20261201/`，rebind 后无 `-EILSEQ`，manifest 记 `selfmade`）；**BDF 判明当前内核不可行**（`board_api1_only=true` + 容器名 `17aa/e0e6`≠实机 `17cb/110e`）；**ACF 为 no-op**（与原件同 sha）；余 = BDF 需先改内核+重做容器 | `TASKS/next/T83.md` |
| **T84** | phosh 触屏交互缺口补齐，第一步 = 旋转意图「建议按钮」（3–5 人日，不加新协议） | 🟡 第一步落地（host 侧）：`wt/t84-rotation-suggest/` 纯三态机（`rotation-suggest.c/.h`，|pitch|≥40°/300 ms/|z|<0.85 g/5 s 超时）+ manager 第三态（锁定仍跑传感器）+ `suggested-transform` 属性；`scripts/rotate-suggest-test.sh` 基线 7/7 + `--selftest` 三种坏配置全转红；**UI 第二步已落**（`PhoshRotateButton` 继承 `PhoshLayerSurface` TOP 层 + 锚点几何纯函数，机判 **23 checks 全 PASS**、两种写反注入全红；全量 meson 仍缺 `libecal-2.0-dev` 等 dev 包）；**已对上上游需求件**：phosh `#1165`「Add a Rotate Button」open（2026-03-24），已在 #1165 回帖（note `2953074`，988 字符）；余 = 设备窗 + 等维护者答复落点 | `TASKS/next/T84.md` |
| **T85** | 触屏协议/意图基础设施：跟 `xdg-nav`（fd.o #343 + Guido 已表态）与触觉/取消语义缺口 | 🟡 RFC 草案已出：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml`（**wayland-scanner 三连绿**，父代理删掉了多余的 global `destroy` event）+ `README-rfc.md`/`CHANGES-needed.md` + 7 组查重（HTTP 码记录）；**原型已出**：`0001-phoc-xdg-nav-v1-server-prototype.patch`（7 文件 +601 行，父代理 `git apply --check` 干净，三单元 ninja 零错；全量 ninja 卡存量 wlroots text-input 不匹配）+ `demo/mininav.c`（父代理实编 **DEMO BUILD OK**，需 `xdg-shell` 生成码 + `--libs` 后置）；**原型已出并过风格/门禁**：phoc `xdg-nav` 服务端原型补丁（apply 干净）+ `demo/mininav.c` 实编通过；余 = 等 agx ack（fd.o #343 notes 匿名 401，需登录复核） | `TASKS/next/T85.md` |
| **T86** | nt36536 系列在本机 **probe 不起来**：板 DT 缺 `reset-gpios` + `vcc`/`iovcc`，而系列 core 强制 `devm_gpiod_get("reset")` ⇒ 已发 v2 在唯一 in-tree 用户上不可运行（热插拔实测 `failed to request reset GPIO: -2`） | 🟡 **两处已定因**：① DT 缺 `reset-gpios`/`vcc`-`iovcc` 而 core 强制 `devm_gpiod_get("reset")`；② **patch 0003 的 SPI 读帧**（`spi_write_then_read` 两段 transfer vs 本地单枚全双工 `len+1`）⇒ trim 读回 tx 字节、`fw_identify` `-ENODEV` 且静默。✅ **2026-12-03 定因收口**：**v3/v4/v5 已实发**（v5 7/7 250，旧「已发 v2」前提作废）；vendor DT 取证完成（live `fdt` 12 条属性 + `dtbo_a` entry 51 的 11 条属性）⇒ **`reset-gpios`/`vcc`/`iovcc` 在设备上根本不存在 ⇒ A（板 DT 补全）无对象 = B（驱动 optional）**；v6 备件已出（7 枚只改 Subject/changelog，code 段与 v5 逐字节相同）但**先不发**（v5 才 1 天、维护者无意见）。余 = 真手指 `evtest` 验收 | `TASKS/next/T86.md`、`热插拔验证报告（`reports/` 下 `nt36536-patch7-hotplug` 前缀，lane 完成后落盘）` |
| **T87** | OSK 没有「收起」入口 | ✅ **2026-12-03 用户裁定：暂不需要收起键**（下滑手势 + DBus 已够；T1/T3/T4 取证已完成） | `TASKS/next/T87.md` |
| **T88** | 桌面栈基线对齐到官方包 | 🟡 **2026-12-03 用户裁决：长期基线 = 对齐发行版全量包**，并以此重提 Mobian 设备支持请求；不需要备份介质；mesa 能直接用高版本就不 hold。**查重+备料已完**（Mobian 全组无第三方 sm8750 先例、上游已转 7.3 线、payload 惯例 = `debian/patches/<soc>/` quilt；唯一零决策贡献 = `droid-juicer` 缺 `lenovo,*` 配置）⇒ **待你放行投递** | `TASKS/next/T88.md`、`reports/mobian-device-request-20261203.md`；**★2026-12-03T03:18Z 已投（新 PAT）**：`#61` 标题+正文改为 forky 全量基线（PUT 200，update `03:18:25Z`）+ 评论 note `841141`（201）；旧 PAT 已删。余 = 等维护者选定 7.2/7.3 与先后顺序，以及 `droid-juicer` `lenovo,elden.toml`（gitlab.com，可独立提）；**★2026-12-03 droid-juicer 半程**：`lenovo,elden.toml` 已按 manifest 16 件写出（DT compatible `lenovo,elden` 已核）；**★12:0x 源码定因完成 + 两处事实更正**：`partition` 走 `/dev/disk/by-partlabel/<p>`（A/B 先看 `/dev/mapper/<p>_<slot>`），super 机型须写 `dynpart = "super"`（工具自己起 `make-dynpart-mappings`），destination = `/lib/firmware{,/updates}`；**「liblp 不可读」是 `scripts/android-super.py` 对块设备取 `st_size=0` 的 bug（已修，回退 lseek）**；live `vendor_a` 只有 1/16 件、原厂清单同样没有那 15 件 ⇒ 16 件出处本机无法复核；已落 `lenovo,elden.toml`（加 dynpart、origin 补到 `firmware/<子目录>`）+ `MR-DESCRIPTION.md`（含「机制已验/整表未验」）⇒ **未 push、未开 MR**；全账 `reports/droid-juicer-source-analysis-20261203.md`、`reports/droid-juicer-elden-20261203.md` §5 |
| **T89** | **GPU（Adreno 830）主线 Mesa 不认 chip id `0x44050001`**：forky `mesa 26.2.7` 打 1 行 device-table 补丁后本机重编并替换 2 个文件 | ✅ 2026-12-02 21:00 收口：`GL renderer: Adreno (TM) 830v1`、`unsupported GPU id` 计数 0、`systemctl --failed` 空；关键坑（soname 必须 `26.2.7-1`）= `PITFALLS #820`；余 = 上游化（受「暂不发信」限制） | `TASKS/next/T89.md` |
| **T90** | **电源键无法点亮屏幕**（phosh 0.59 无 shell 侧 unblank：`on_power_button_pressed()` 按下分支空转、全树无 `AddUserActiveWatch` 消费端；点亮只靠外部 `SetActive(false)`，本机补偿件 `elden-unblank` 订阅的 watch **一次性** ⇒ 第一次能亮、之后不亮） | ✅ **已上机（2026-12-02 22:0x）**；**2026-12-05 用户确认电源键唤醒正常**，遗留「熄屏时触摸唤醒」拆台账 `D13`（低优先级）：修件（每次 fire 重新武装）部署 + 服务重启；实机注入 `KEY_POWER` 三连过（`fires` 1→5、`dpms` 随按键正确翻转、每次重新武装新 id）；顺带 `mem_sleep` 钉死 s2idle（`/etc/tmpfiles.d/elden-mem-sleep.conf`）；**触摸：定因后按用户裁定不做规避** —— phoc 0.59 熄屏时 `handle_touch_down()` 先 `return` 再 `notify_activity` ⇒ 触摸被整条丢弃（`PITFALLS #822`）；加 evdev 源实测真机 `event4` 熄屏期 0 事件（空转）⇒ 已撤，补偿件回 D-Bus 单源；正解 = 上游换两行顺序（发信暂停期不投）；风险 R1（启用 droidloom 时旧 `zwlr_output_power_v1` 死 proxy 回流） | `TASKS/next/T90.md`、`reports/power-key-wake-triage-20261202.md` |
| **T91** | **T88 P3 未收尾**：`/usr/local` 残留 4 类自编 stevia **数据件**（布局/completer/23 个 .mo/metainfo = 27 路径），在 `XDG_DATA_DIRS` 上**遮蔽包内件**（`/usr/local/share` 先于 `/usr/share`） | ✅ **已清理（2026-12-02 22:0x）**：27 路径 → 1 条（只留包内没有的 `zh_CN` `.mo`，白名单到期改 **2027-03-31**）；备份 `/root/pre-forky/t91-20261202-220223/`；OSK 重启用包内 `layouts.json` 正常；门禁 `FAIL=0 WARN=1` | `TASKS/next/T91.md`、`scripts/doctor/43-desktop-baseline.py`、`reports/desktop-baseline-gate-20261202.md` |
| **T92** | phoc 0.59-rebase 件上机验收 + §43 门 B6 的 divert 登记口径 | ✅ **已上机（2026-12-03）**：B6 改「本地 divert 必须登记 `versions/local-bins.tsv`」（selftest 13/13、`--only 43` FAIL=0 WARN=3）；首轮件因 `libgnome-desktop-3.so.20` ABI 缺口回滚（PITFALLS #823），lane H5 重编后 `9e422d7b…` 上机 = greetd/phoc/phosh/OSK 全起、`dpkg -V` 干净、`wlr-randr` 八档可选、`grim` 91 KB、§43 FAIL=0 WARN=5（两条已登记 divert）；**余** = 新开 T97（syncobj 未广告）；**P8 已于 2026-12-03 11:5x 判 PASS**（三档 40/80/160，接受点后 `Geometry y` 与 `619+(off−accept_off)` ±1、无 16 px 跳变；口径更正 = draggable 面实为 `phosh home`，stevia `osk` 面不在表 ⇒ 新开 T100） | `TASKS/next/T92.md`、`reports/phoc-059-rebase-device-20261203.md` |
| **T93** | stevia 0.59 rebase 件编译与上机 | ✅ **2026-12-03 用户验收通过**（H1 按键音 / H2 触觉手感均过；单栈 C1–C9 绿） | `TASKS/next/T93.md`、`reports/stevia-059-rebase-device-20261203.md` |
| **T94** | droidloom 54→55 上机 | ✅ **2026-12-03 结项**：八判据 **8/8**（会话重启后复跑仍 8/8）、17 个应用、adb device；途中修 3 件（`/` 0775 ⇒ `chmod 755`、判据 6 `comm` 15 字符截断、root adb key 对齐）+ 一次硬复位（无 panic，重跑自愈） | `TASKS/next/T94.md`、`reports/droidloom-55-upgrade-20261203.md` |
| **T101** | LTS 7.2.15 重放件在设备上 **DRM 不起**（`msm_drv` 未完成 probe：`/sys/class/drm` 无 card0、`msm_dpu` 绑定行 0 vs 基线 10、驱动确已编入、DT 节点在） | 🟡 **已定因 + 修了第一层（2026-12-03）**：**payload 少编了面板驱动**（源码在树里、`Kconfig`/`Makefile`/`config.elden` 三处全缺 ⇒ 面板 bridge 恒 -ENODEV ⇒ `dsi_dev_probe()` 按设计 `return 0` 且不 `component_add` ⇒ DPU 主控 incomplete ⇒ 无 `card0`）；补登记后**画面出来了但四条竖带（2/4 带乱码）** ⇒ 第二层 = **7.2.15 缺 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（4-slice 面板被拆成 4 个包）**，已 backport（树 `68aea16116fd` + `patches/replay-20261229-lts/0005-*.patch`）；✅ **2026-12-03 16:5x 结项**：成对件（`out/boot-elden-lts72-dsc-20261203.img` + `out/lts72-dsc-modules-20261203.tar.gz`，UTS `7.2.15-sm8750+`、1494 `.ko`）零写盘上机，**机器判据全绿**（`card0`/`card0-DSI-1 connected`/`panel-novatek-nt36536` 绑定/`msm_dpu`=10/phoc=1/`--failed`=0/回归 7P0F3S），**人眼判据 PASS：用户现场确认屏幕正常、无四条竖带** ⇒ 竖带根因 = 7.2.15 DSC 路径 `slice_per_pkt` 硬编码 1，`0005` backport 成立；trial `20261203T090006Z-t101-dsc-lts72-20261203`（PASS）、报告 `reports/t101-dsc-device-20261203.md`。**余**（不阻塞）：LTS 件 shutdown 与 droidloom 收尾互锁仍在（本件回程走 sysrq-b）。`grim` 看不出打包错已登记 `PITFALLS #830` —— `panel-novatek-nt36536.c` 源码在 7.2.15 树里，但同级 `Kconfig`/`Makefile` **没有 `DRM_PANEL_NOVATEK_NT36536` 符号**、`config.elden` 也没开 ⇒ 驱动未编 ⇒ 面板 bridge 恒 -ENODEV ⇒ `dsi_dev_probe()` 按设计 `return 0` 且不 `component_add` ⇒ DPU master `incomplete components` ⇒ 无 `card0`。修法 = 补两处登记 + config=y 后重编重测（判据 = `card0-DSI-1` 出现 + `bound ae94000.dsi`） | `TASKS/next/T101.md`、`reports/t67-lts72-device-20261203.md` |
| **T102** | cell 出网不持久（只有 `10.177.0.0/30`、无默认路由、`ping` 100% 丢包；11-26 三步修复不跨重启）+ APK 全链「一条命令」未上机 | ✅ **2026-12-04 06:0x 二次独立复现收口**（新 boot `17f6ea35…`，`uptime` 3 min）：`droidloom-cell-net` = enabled/active(exited)/`NRestarts=0`，boot 时 apply 即「check 全绿（① 路由 ② 出网 ③ adb）」；手工 `DL_WAIT_EGRESS=1 … check` rc=0 三连全绿；落位件与仓内 sha 三方一致（`23d4360d…` / `fcc71198…`）；`device-regression` **7P/0F/3S**；APK 全链一条命令 `--go apk-roundtrip --make-apk` **PASS**（149→150→149、残留 0，`apk-gui` SKIP=cell 内窗口宿主看不见）。报告 `reports/t102-cellnet-persistence-20261204.md`（含时钟口径：无 RTC，boot 前 journal 时间戳是 fake-hwclock 假时） | `TASKS/next/T102.md`、`reports/t102-cellnet-persistence-20261204.md` |
| **T100** | OSK 键盘面自身没有 draggable 注册（`ns 'osk'` 查表恒 NULL；T92 P8 取证副产品） | ✅ **2026-12-04 归属取证结项 = 注册缺失在 stevia 侧（非 phoc 缺陷）**：stevia 0.59 全树无 `zphoc_layer_shell_effects_v1` 引用（grep rc=1）、phoc `layer-shell-effects.c` 里 `namespace` 出现 **0** 次（表只由客户端 `get_draggable_layer_surface` 主动进入）⇒ `ns 'osk'` 结构上不可能在表里，且 stevia 自洽（键盘进出场走 bottom margin + exclusive-zone）⇒ 不影响 T92 P8 判据；余一条不阻塞 = 拖 home 把手时 osk 是否被 `phoc_layer_shell_arrange` 重排（需设备插桩） | `TASKS/next/T100.md`、`reports/t100-osk-draggable-20261204.md` |
| **T95** | GitLab 三条回复现状核对与投递 | ✅ **2026-12-03 全部闭环**（用户本轮授权投递后由父代理执行）：stevia cleanup **MR !348** 已开（分支 `input-surface-drop-dead-keypad-callback`@`86aac6e`，描述已写）+ phosh `#1329` 基座结论 **note `2955276`**（外发前现跑 §43 门 rc=0）。余 = 等维护者 | `TASKS/next/T95.md`、`reports/stevia-127-cleanup-mr-20261203.md`、`reports/phosh-1329-reply-draft-20261203.md` |
| **T96** | `m8-mdss-v6` 两条 sashiko 处置 + 批量机检吞条目 | ✅ **2026-12-03 结项**：Medium 事实成立（性质 = 需澄清，补一句 message）、Low 成立（改 `MDSS core INT2 reset`）；工具漏报定因 = `dedupe()` 身份撞 v5 已登记实例 + key 含入口 mid，改机器人自身 Message-ID 后 `--self-test` 22/22、单系列 rc=0 | `TASKS/next/T96.md`、`reports/mdss-v6-bot-triage-20261203.md` |
| **T97** | phoc 0.59 rebase 后 syncobj 未广告 | ✅ **结项：前提不成立**（假红）—— 设备 forky 后没有 `wayland-info`，补装 `wayland-utils` 后 `wp_linux_drm_syncobj_manager_v1` = **1**（58 globals），patch 6 工作正常 | `TASKS/next/T97.md`、`reports/osk-user-feedback-20261203.md` §4 |
| **T98** | foot 里下滑收起 OSK 后再点输入框不回 | ✅ **2026-12-03 用户真机验收通过**（修法 = phoc+stevia 两件套，机判 P1–P5 全 PASS） | `TASKS/next/T98.md`、`reports/t98-device-acceptance-20261203.md` |
| **T99** | 词库缺口：整串匹配不到就没候选（`kkkk`→坎坎坷坷 这类 CC-CEDICT 没有的词） | ✅ **2026-12-03 结项**：jieba 四字格富化（+2 980 条，已过滤口语/生僻/非 L1 字）→ 新词库上机；设备判据 `kkkk`→**坎坎坷坷**、`sjds`→神经毒素、`zhongguo`/`dddd` 前 5 不变、单次 26–42 ms（<60）、+4.31%（shards+aux）；回滚件 `/root/pinyin-backup-20261203.tar` | `TASKS/next/T99.md`、`reports/pinyin-lexicon-enrich-20261203.md` |

| **T103** | `send-preflight.sh` 的 G1 基线恒 `v7.3.6-base v7.3.6`（mainline），而 DRM 系系列的基线是 `drm-misc-next` ⇒ **结构性假红**（panel core v2 首次 preflight 即 G1 FAIL，实际补丁干净） | ✅ **2026-12-04 结项（推导 + 三反例实测）**：实现 = 显式 `--tree` > 系列 `BASELINE.tsv` 的 `tree_ref` > mainline（不可判即 **rc=2**，绝不静默回落）；验收 = `--self-test` **5/5** 两遍 rc=0、「正例」`--series drm-panel-failed-state-v6-20261204` 不给 `--tree` ⇒ `VERDICT: OK` 且 receipt `baseline_tag=drm-misc-next+a5646fb8…`、`baseline_source=BASELINE.tsv tree_ref=drm-misc@drm-misc-next`、无 `v7` 基线；「反例」无 `BASELINE.tsv` / 两行 `tree_ref` 不一致 / 别名无本地克隆 **三例全 rc=2 且含 `undeterminable`**（门未跑）⇒ 会红会绿都会拒 | `reports/upstream-preflight-tree-ref-20261204.md`、`reports/preflight-tree-ref-accept-20261204.md`、`reports/drm-misc-next-tree-20261204.md` |
| **T105** | 原生（无 Android 镜像）运行时选型落地：**选 ATL 自编**，ACL/Winedroid/Lunaria·Stubuika 已按「可自编 / 无结构死路 / 单 App 自洽」三判据出列 | ✅ **P0 四步全绿（2026-12-04 三轮）**：wolfSSL(`--enable-jni`) / `bionic_translation` / **`art_standalone` rc=0**（`dex2oat` 链接坑 = 脚本绝对路径 + `libunwind8` runtime）/ **`android_translation_layer` rc=0 + demo APK 出窗 PASS**（`vscreen` headless sway，未碰 `:0`，截图实渲染）；`scripts/atl-p0-build.sh --step 1..4` 可复现；决策② 32 位已取证（设备 `CONFIG_COMPAT=y`）⇒ 先 arm64-only。**★2026-12-04 P1 已做（第九轮 lane C）**：夹具 `scripts/atl-run.sh`（六类归因 + 三态退出码 0/1/2 + **内置 `:0` 隔离断言**：`env -u WAYLAND_DISPLAY -u DISPLAY` ×2 + `REFUSE` + `GDK_BACKEND=x11`，`--help` 自述）；**6 枚真实 APK 全在 `vscreen lob-remake` headless 里跑到 lifecycle**（`demo_app`/`gd_29` = `5-window` ran_ok、`gles3jni`/`sdl2` = `3-native` GL 无 EGL surface、`ndk_tunnel` = `native_symbol` `libgame.so` 链接失败 SIGABRT、`sample_unity` = `vulkan` ATL `bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR` 崩）⇒ 真墙三处 = 原生库 wrap 表、GLES/SurfaceView 呈现、Vulkan WSI；**★2026-12-04 用户「全部按推荐做」⇒ 8 条决策已逐条落字**（`TASKS/next/T105.md` §2：ART/ATL pin 值 + 年评节奏、arm64-only、不自研 Vulkan WSI、MediaCodec 改「解码可见性」、WebView 双档、多进程不支持、沙箱 bwrap、GPL 分发形态）；**剩** = 上述三处真墙的实现（原记：**余** = 8 条先决决策其余 6 条落字 + 真实 APK 三档验证） | `TASKS/next/T105.md`、`reports/t105-atl-p0-20261204.md`、`reports/android-native-runtime-selection-20261204.md` |
| **T106** | **定期检查 Mobian CI**（salsa `xuqianhui/qcom-linux` #120653 分支 `mobian-sm8750-7.2`）是否仍红；用户 2026-12-04 报「昨晚 CI 依然失败」 | 🟡 常设跟踪项（每轮只读取证一次）：**2026-12-04 现查 = 新错（504 已不复现）**：最新 pipeline **1229028**（2026-12-03T13:22Z，simple-ci 路径）⇒ 子 1229030 的 `build-arm64-cross`（10766710，5364 s）failed，首错 `dpkg-genbuildinfo: error: binary build with no binary artifacts found` ⇒ simple-ci cross 未传 `-a arm64`（host=amd64）⇒ arm64-only control 下 `dh_listpackages` 空。历史根因（gbp 路径）= `pull.py` L180 无条件 `fetch --tags` ⇒ 60 s `HTTP 504`，仍存在于 gbp pipeline。余 = ① 每轮取证 ② issue 草稿 1 条已备（待批：packaging-tools simple-ci `-a arm64`）③ MR 投递前本项必须先绿。**★2026-12-04 20:2x 定因收口（第十三轮 lane a）**：`reports/t106-mobian-ci-20261204.md` —— 首错逐字 `dpkg-genbuildinfo: error: binary build with no binary artifacts found`（job 10766710 / pipeline 1229028），trace 里可见 `dpkg-buildpackage: info: host architecture amd64` 与 `for package in ; do`（空包表）；修复点 = Mobian packaging-tools 仓 的 `ci/simple-ci.yml` 给 `dpkg-buildpackage` 加 `--host-arch=${BUILD_ARCH}`，我们无该仓写权 ⇒ 走「fork packaging-tools + 本仓 `ci_config_path` 指过去」⇒ 已登记台账 **D8**（需用户批准 salsa 外部写） | `TASKS/next/T106.md`、`reports/t106-mobian-ci-20261204.md`、`reports/mobian-ci-gbp-tags-rootcause-20261203.md` |
| **T104** | droidloom 58 上机后 **cell 起不来**（`Android 未 ready`、`adb` 空），已自动回滚 55；成因未定 | 🆕 **57/58/59 三档全挂、55 正常（2026-12-04 设备窗）**：皆停在 `Android boot phase`（runtime 起、framework 不完成 boot；57 用官方件也如此）⇒ 边界在 55→57，唯一常量 = base 代次（上游仅 `0.1.0-49`）；已投 `denialwm/droidloom#67` 评论 `7402031127`。原记：：我方件 / 官方-only / `KEEP_IMAGES=1`（保留 55 images）三种变量全部停在 `Android boot phase`（property service 无响应）⇒ **排除判据假阴性、排除 image/vendor、排除我方补丁**；上游 `droidloom-base` 至今只有 `0.1.0-49` ⇒ 阻塞点 = base 代次，本机继续停在 55。原记：：我方 3 件与官方-only 两种形态都未 ready ⇒ 与 `local:` 提交无关、59 与 58 同命运；新线索 = apply 后 ~10 s 内 journal 已有 `InputFlinger/clipboard/notifications/media` connected，而 `droidloomctl status` 从不报 ready ⇒ 嫌疑转为就绪判据假阴性**（下一步 = 每次 poll 原文落日志 + 改用 journal/adb 独立信号）。已确证：`droidloomd` 起、`supervisor: ADB connected`、**无 ABI 撞车**；两处判据工具缺陷（`grim` 报 `no supported format found` ⇒ 判据 7 恒红；`droidloomctl status` 未 ready 时单次阻塞 250 s ⇒ 轮询卡死）。**下一轮五步**（官方-only 58 对照 / 非阻塞等待 / 判据 7 换读数 / 只换 runtime 保留 55 vendor / 物料重传）见报告 | `reports/droidloom-58-device-20261204.md`、`reports/droidloom-rebase-58-20261204.md` |

> **路由（2026-11-29 拆分）**：开放项正文（原行逐字）= `TASKS/next/T##.md`（索引 `TASKS/next/README.md`）；已收口行（本轮 19 行 + 前批 29 行）= `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` / `2026-11-29-§4.0a收口项下沉.md`。历史引用 `TASKS/NEXT.md T##` / §4.0a 由此跳转。

- **手势三件账（2026-11-28 归拢）**：`reports/d13-gesture-leniency-20261128.md`（放宽阈值后的手感与死区实测）、`reports/droidloom-osk-keypad-hide-20261128.md`（OSK 弹出与键盘自隐的证据链）、`reports/gesture-animation-feasibility-20261128.md`（动画可行性 + 上游 2023 立场）；维护者否掉「先交手势 MR」后结论仍有效，只是交付顺序变了。

### 4.1 常设项（每轮/每收尾都做，不占维度）
- **H1 资产清理** —— 正文 = `RESOURCES/README.md` §3；**2026-11-25 用户授权轮已实删 79 G**（`/tmp` 本项目 8 件 + `build/` 链接产物，`/` 82%→73%），执行记录与「明确不删」清单 = `reports/disk-cleanup-20261125.md`，取证 = `reports/tmp-forensics-20261125.md` / `reports/build-residue-verify-20261125.md`；`out-archive.py` KEEP 表同日修正（vk189/vk192 免误归档）。
- **phosh 系升级决策（2026-11-29，综合 4 lane）**：**不全量更新**。A 全对齐被 N 实测阻断（trixie 增量 `apt -s` = exit 100 / 12 条 Breaks，aptitude 首解 3 升/35 新/**66 删**；硬约束 = `Breaks: gsd<<49` + `Breaks: phosh-osk-stub`，glibc 不是门槛 max 2.39）；
  B 分层技术上可行（K：phoc 0.59 静态嵌 wlroots 0.20.2 / stevia 0.59 / gmobile 0.7.5 三件交叉编全绿）；**推荐 = phosh 留 0.46 + 按件选升（gmobile 0.7.5 最低成本、stevia 0.59 收益最大、phoc 0.59 只作设备窗实验）+ 上游化走补丁投 main**。N 的 podman 依赖真值见 `reports/phosh059-podman-feasibility-20261129.md`（18 deb 已落 `out/phosh059-sid-debs/`）；全账 `reports/phosh-upgrade-decision-20261129.md`。
- **Limbus 线（2026-11-29 定因更正 + 两轮实验）**：真判据 = AppSealing `Root_Detection=1`（ErrCode 20059）而非模拟器检测，时间线与 SIGALRM 看门狗、6 个假说裁决见 `reports/limbus-logo-exit-20261129.md`；
  prop 伪装六键全部生效但引入 PackageManager 解析副作用（已回滚）见 `reports/limbus-prop-experiment-20261129.md`；两篇合起来是 limbus 线的唯一取证件。
- **H2 完整性巡检** —— `bash scripts/check-doctor.sh`（FAIL=0）+ 镜像基线复算**必须走 O_DIRECT**（`PITFALLS #513`）+ 仓 `git fsck`；WARN 逐条归类到「本轮修 / 已登记豁免」；**reports/ 孤儿只以专职门 `python3 scripts/reports-orphan-check.py --check`（doctor §33，FAIL 级）为准，§8f 只是粗筛（只 WARN、绿了不算无孤儿）**。
- **需要物理 POR 的样本一律排在最后**（用户在机旁时一次做完）。

### 4.2 收尾轮次纪律（2026-10-23 用户定，仍有效）

- **需要物理 POR 的样本一律排在最后**（用户在机旁断电/开机时一次做完），其间只做不重启的项。
- TF 卡（G1-6/Q10）已收口出列；**Q28 补采样与 Q32 已于 2026-10-24 收口**，其余「需要 POR」项全部关闭 ⇒ 现无待取 POR 样本；判据备查 → 归档。
---


## 4.9 2026-11-29 第二批产出指针（原文逐字已下沉）

> 本节原文逐字下沉 → `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` §D（2026-11-29 拆分，零改写）。



### 4.10 本轮报告指针（2026-12-02 夜间轮，一行一份、附用途）

- D10 d 轮巡检读数（13.2 h 窗口、人类 10 条、需动作 7 条）：`reports/d10-monitor-20261202-d.md`
- GitLab 三条回复草稿与现状核对：`reports/gitlab-d-round-replies-20261202.md`
- 四封 Linux 上游回信草案与发/不发建议（3 封已实发，Mark Brown 并入首封）：`reports/d-round-reply-drafts-20261202.md`

### 4.11 报告指针（2026-12-03 遗留 lane + 2026-12-04 第六轮，一行一份）

> 只为让"每篇报告都有指针"成立（`scripts/reports-orphan-check.py --check` 判据，单行 ≤4 个报告名）；状态与裁决仍只在上面的表里。

- `reports/mobian-ci-failure-20261203.md` — CI 两条失败的根因、归属与修法（只读调研，证据在 `out/mobian-ci-20261203/`）
- `reports/mobian-ci-failure-20261203-b.md` — lane B 对同两条 pipeline 的只读复核与复现口径
- `reports/mobian-ci-gbp-tags-rootcause-20261203.md` — 504 的最终根因 = `gbp pull` 无条件 `git fetch --tags`
- `reports/mobian-ci-actions-20261203.md` — 按推荐处理的执行状态：做了什么 / 卡在哪 / 还差什么
- `reports/droidloom-cell-net-persist-20261203.md` — T102-1 持久化件的机制取证与三步安装/回退口径
- `reports/drm-panel-core-prep-20261203.md` — drm/panel core 侧失败态备料（未外发，`SEND.sh` 硬编码 exit 99）
- `reports/upstream-drafts-20261203.md` — 上游文稿 lane 的草稿清单与零外发声明
- `reports/handoff-20261203-round4.md` — 第四轮收尾的交接附件（关键项 + 指针）
- `reports/wayland-229-wm-gestures-20261203.md` — `staging/wm-gestures` !229 与我方缺口的关系判定（互补不替代）
- `reports/wayland-343-raof-challenge-20261203.md` — RAOF 对 #343 质疑的技术判定与回帖草稿
- `reports/wayland-343-redescription-20261203.md` — 按 guidog 二分法重考虑后的描述精简重写
- `reports/wayland-nav-protocol-draft-20261203.md` — `wp_navigation_intent_v1` 协议草案与评审说明
- `reports/wayland-public-discussion-plan-20261203.md` — 公开讨论投放方案（服务 #343 与后续 XML RFC）
- `reports/wayland-sponsor-choice-20261203.md` — sponsor 候选对比与建议（依据上游 MEMBERS/GOVERNANCE）
- `reports/d10-monitor-20261204-a.md` — 第六轮 D10 g 轮：窗 8 h 13 min 人类零增量、IMAP keyring 锁死如实标盲区
- `reports/bot-review-sweep-20261204.md` — 第六轮机器人评审 e 轮：self-test 24/24、补扫 6 条历史 High 定性后 0 条需动代码
- `reports/t82-preserve-mask-20261204.md` — preserve-boot-mappings 下 SMR mask 定宽的 fork-local 补丁出件（方案取舍 + 四道门）
- `reports/t82-preserve-mask-device-20261204.md` — 同一件上机 = PASS（SMR 越界 22→0、fastrpc cb 全部有 iommu 组、回归 7P0F3S）
- `reports/panel-core-v4-sashiko-20261204.md` — panel core v1（patchwork 15051099）sashiko 3 条逐条判真 + v2 修法四道门 + 台账纠偏
- `reports/t82-0002-smmu-smr-20261204.md` — 0002 定性：`SMR mask 0x80 out of range` 源于 fork 的 `qcom,preserve-boot-mappings` 跳过 mask 定宽 ⇒ 裁决「0002 不做」
- `reports/upstream-status-refresh-20261204.md` — §7 M 系列 + 待批清单当期刷新（四桶表、12-09/10 触发未到期、panel core v4 已发）
- `reports/t82-0003-0004-device-20261204.md` — 0003+0004 成对件零写盘上机 = PASS（0 fault / fb map 行在 / 回生产 DT 复核）
- `reports/t82-0003-smmu-stream-20261204.md` — T82 0003 判红根因 = 本机 fork 的 `arm_smmu_map_boot_framebuffer()` 平台特例 + 修正补丁 0004
- `reports/t82-0003-0004-build-20261204.md` — 0003+0004 成对引导件出件（重编 Image.gz、UTS 钉死在机串、三段 sha 对账）、
  以及同批上机报告的指针见 §4.11 下一行
- `reports/t80-tool-gaps-20261204.md` — `device-ctl kill-by-name` 与 `a11y-click.py` 两条工具缺口（含反例与设备侧读数）
- `reports/t102-cellnet-persistence-20261204.md` — T102 二次独立复现：新 boot 上 cell 出网三连绿 + APK 全链一条命令 PASS
- `reports/d10-monitor-20261204-b.md` — D10 h 轮巡检 + IMAP 三箱全对账（窗内 0/0/0，更正 a 轮「唯一真增量 1 封」为 4 封）
- `reports/bot-review-sweep-20261204-b.md` — 机器人评审 f 轮：全扫 rc 由 2 翻 3 的唯一成因 = 新系列 15051099 三条未登记，逐条判真
- `reports/bot-review-series-backfill-20261204.md` — 机器人评审工具新增 patchwork 全量 series 反查（默认关闭、默认输出逐行不变、带反例）
- `reports/send-approval-fixes-20261204.md` — send-approval 两处缺陷修复：receipt 优先取最新 PREFLIGHT_OK、空收件人时用 get_maintainer 出拟收件人
- `reports/upstream-rebase-prep-20261204.md` — §7 四件漂移件 rebase 备料：7 枚在 mainline 007722b8 重放，四件裁决全 keep
- `reports/android-native-runtime-selection-20261204.md` — 无 AOSP 镜像的原生运行时选型（ATL 入选 + 三条判据打分 + 8 条先决决策），对应 T105

### 4.12 报告指针（2026-12-04 第八轮：分层派发 L0→4 L1→L2，一行一份）

> 同 4.11 口径：只为「每篇报告都有指针」（`scripts/reports-orphan-check.py --check`，单行 ≤4 个报告名）；状态与裁决只在上面的表里。

- `reports/d10-monitor-20261204-c.md` — lane A：D10 c 轮巡检（窗 83 min，人类 0 条；panel v2 patchwork `15052584`；lore 面经 L0 复测更正为已归档）
- `reports/bot-review-sweep-20261204-c.md` — lane A：机器人评审 c 轮全扫（v2 上 1 条 `[Medium]` race 判成立，触发 v6 修件）
- `reports/bot-review-tooling-20261204.md` — lane A：`bot-review-check.py` 空 body 误报分离 + key 迁移债机检（self-test 34→39）
- `reports/panel-v6-sashiko-medium-race-20261204.md` — lane：panel core v2 的 sashiko `[Medium]` 修件备料（core 侧持锁修法，`[PATCH v3]` 单枚，待批）
- `reports/upstream-preflight-tree-ref-20261204.md` — lane B：preflight 的 G1 树改由 `BASELINE.tsv.tree_ref` 推导（不可判即 rc=2，self-test 4→5）
- `reports/upstream-blob-baseline-plan-20261204.md` — lane B：66 系列 blob 基线分类（可钉 5 / 待 rebase 10 / 作废 33 / 无需 16 / 已有 2），未写盘
- `reports/t101-debug-img-20261204.md` — lane B：T101 调试镜像（`initcall_debug` + msm dyndbg）出件与 cmdline 回读；L0 裁定暂不上机
- `reports/droidloom-58-prep-20261204.md` — lane C：58 升级/判据工具三处缺陷修 + base 代次现查 + vendor-only 变体 + L0 设备实测暴露的 `timeout as_user` bug
- `reports/droidloom-issues-reply-prep-20261204.md` — lane C：`#74/#79/#58` 回复要点备料（待 L0 拿到 58/59 设备读数后才可发）
- `reports/droidloom-7479-device-20261204.md` — 父代理设备窗：`#74`/`#79` 复测读数（旋转截图 + presenter `WAYLAND_DEBUG` + `xdg_toplevel.configure`=0；tap/key 抓包）并已回帖（`#79` `issuecomment-7407615450`、`#74` `issuecomment-7407618505`）
- `reports/mobian-ci-check-20261204.md` — T106：Mobian CI 现查（504 已不复现，新错 = `build-arm64-cross` 缺 `-a arm64`）+ issue 草稿待批
- `reports/t105-atl-p0-20261204.md` — lane D：T105 P0 自编链首轮（step1/2 PASS、step3 art 链接失败、step4 NOT RUN、决策②取证）
- `.pi/plans/2026-12-04-第八轮-派发/VERIFY-A-B-C-20261204.md` — 独立验收 L1：gate 全跑 + 每 lane 抽样 + 6 条偏差（P1 = lore 404 事实错，已由 L0 更正）
- `reports/droidloom-59-device-20261204.md` — 59 上机两次 apply 均未 ready（官方-only 亦然）+ 判据假阴性线索与下一步最小实验
- `reports/droidloom-rebase-59-20261204.md` — 追上游 59：`elden-rebase-59`（`7015879` + 3 个 `local:`，保住 3/退役 5 全为上游已含）+ 交叉编件三件（max GLIBC_2.39）+ 上机执行单
- `reports/droidloom-59-ready-probe-20261204.md` — 59 升级脚本就绪判据改版：poll 原文落日志 + journal/adb 独立主信号（selftest 7→9，含两条会红反例）
- `scripts/droidloom-rb-fetch.py`（新）：rayburst/aria2 JSON-RPC 下载 + sha256 校验，替代手拼 curl/aria2c（实测 57 runtime 11.5 MB 一致）

### 4.13 报告指针（2026-12-04 第九轮：3 主题 lane + 3 杂活/门 lane + 1 复核，一行一份）

- `reports/d10-monitor-20261204-d.md` — lane A：D10 d 轮（窗 2 h 57 min，人类 7 封全非我方 To/Cc、人类 note 0）
- `reports/bot-review-sweep-20261204-d.md` — lane A：bot 全扫 61 目标 / 35 未核 / 登记后未处理 0（rc=2 不完整，不当绿）
- `reports/upstream-rebase-gates-20261204.md` — lane B：`rebase-20261204` 7 枚四道门 + 可发判定（现可发 0 枚，卡降频与撞车）
- `reports/panel-v3-send-rereview-20261204.md` — lane B：panel v3 四 helper 持锁行号现查 + sashiko 两条 Low 判真与回信要点
- `reports/gate-user-display-leak-20261204.md` — lane F：新门 `45-user-display-leak.py` 判据/三态/墙钟/盲区（对应 PITFALLS #833）
- `reports/t105-atl-p1-20261204.md` — lane C：T105 P1 六枚真实 APK 分阶段读数 + 六类归因 + 6 条决策草案
- `reports/pending-approvals-20261204.md` — 当前一页：待裁决 3 / 待外发 7 / 待设备 4 / 门债 4 + 本轮已做完 7 项
- `reports/round9-verification-20261204.md` — lane H 独立复核：gate 全跑 + 每 lane 抽 2 数复跑 + 越界专查（P0=0 P1=0 P2=4，四条已由 L0 就地修）

### 4.14 报告指针（2026-12-04 第十轮：4 lane = T101 否证 / vk 账债 / D10 / bot 全扫）

- `reports/t101-lts72-qmpphy-gap-20261204.md` — lane A：**否证**「`88e8000` PHY 未 match」假前提（同日志 `returned 0`；DP 第 47 次 `returned 0`）；两树逐函数等价 ⇒ 无缺件
- `reports/vk-ledger-debt-20261204.md` — lane B：`--only 05` **FAIL 20→0**（18 `uts_dup*` 逐件登记例外 + 7 件 t82-* 补登记 + 身份表最小补 15 行）
- `reports/d10-monitor-20261204-e.md` — lane C：D10 e 轮（窗 1 h 14 min，人类 0 / 机器人 0；窗内唯一变化 = 我方 2 个外发动作）
- `reports/bot-review-sweep-20261204-e.md` — lane D：bot 全扫 61 目标 / 未核 35 / 未处理 0；43 条 High·Medium 逐条取证（41 真 / 2 误报）；key 迁移债归零
- `.pi/plans/2026-12-04-第十轮-派发/PLAN.md` — 本轮 PLAN + `gate.sh`（lane a/b/c/d 四档，父代理独立复跑）
- `reports/audio-boot-race-20261204.md` — 音频「驱动全丢」定因 = 启动期 ACP 探测竞态（非驱动丢失）+ 修复件（wait/selfheal）+ 设备侧待重启收口

### 4.15 报告指针（2026-12-04 第十一轮：音频自愈验收 / vk200 落账 / 设备部署门）

- `reports/device-deployed-gate-20261204.md` — lane G：新门 `scripts/check-device-deployed.py` + doctor §46（「设备部署 = 进度最新且功能最全」：在机 vk ≥ 账本末行 + 13 项功能矩阵；只进 ALL、需 ssh、设备不可达诚实 SKIP）；真机首跑 **PASS 13/13**，并修掉首跑暴露的 `video-nodes` 假红（class 目录里 32 个 `v4l-subdev*` 没有 /dev 节点）
- `reports/vk200-preserve-mask-20261204.md` — lane K：vk200 落账（件 sha `4947b447…`、出处链实测 = pristine 树 + 单补丁、零模块部署、`--only 05` FAIL=0）；**上机持久化 boot_b**：`SMR mask` 越界 22→**0**、iommu group 26→35、fastrpc cb 0→15、回归 8P/0F/2S
- `reports/audio-selfheal-acceptance-20261204.md` — 父代理设备窗：音频自愈交接时**一次也没生效**（`After=wireplumber` 停序自杀 / `restart` 无 `--no-block` 卡死 / 坏态下 `wpctl status` 15 s）×3 处修好；`sysrq` 重启后**零人工干预**即有 Speaker+Mic，`pw-record` 实采 1.1 MB；含假 `wpctl` 阴性对照

### 4.16 通信两轮（12-04 f 轮，2026-12-04 08:1xZ 收口）

- **★`stevia!348` 已合入上游 `main`**（`2026-12-04T07:46:39.867Z`，`merged_by=marge-bot`，`sha=6e3df67d`，`guidog` 先回 `Thanks!` 并指派 marge）⇒ 今年首条「我方 MR 合入」。L0 用 `glab api` 独立复核同值。**账误更正**：这次合入的就是 `stevia#127` 的 cleanup MR 本身（`!348`，作者我方、−19 行），不存在「另一个待重基的 cleanup MR」；合并后的 fork 分支已删（`keypad-backspace-delete-surrounding`＝旧 `!344` 仍在，待清理决策）。
- `reports/d10-monitor-20261204-f.md` — D10 f 轮（窗 06:56:38Z→08:16:34Z，人类 3 / 机器人 0 / 需动作 9，外发需批 3；零外发、零设备）
- `reports/outbound-batch-20261204.md` — 对外批：panel v3 回信（已发、lore 3 封）、stevia 分支清理、账误更正、`#343` 评论（note 3831233）、panel v4 与 `#343` XML 两件备料
- `reports/bot-review-sweep-20261204-f.md` — bot 全扫 f 轮（self-test 39/39、61 目标 / 未核 35 / 未处理 0；43 条 High·Medium 结论 41 真 2 误报 0 未裁；新增 0 关闭 0）；台账两处 `v4 未发` 旧note 已按 f 轮 finding 就地更正
- **panel core v4 已备料**（`patches/upstream/drm-panel-failed-state-v8-20261204/`，补丁 sha `7fe52c8e…`）：只改 commit 第三段措辞 + `drm_panel.h` 的 `@follower_lock` doc，C 侧 hunk 与 v3 逐字节一致；四道门绿（apply rc=0 / msg-style GREEN / preflight `VERDICT: OK` / checkpatch strict `0E0W0C 123 lines`）。**未发**：等维护者对 2026-12-04T09:04:59Z 回信（MID `<20261204090459.1019182-1-…>`）的答复；答复=要 v4 才走 `send-approval --request` → 用户核对 → `--approve` → `SEND.sh --yes`。
- **`#343` 状态+两个待定项已评论**（note `3831233`，2026-12-04T09:11:15Z）：XML 草案 = `patches/upstream/wayland-nav-343-20261204/`（`xdg-nav-intent-v1.xml` 155 行，`wayland-scanner` 三态全 rc=0，查重 0 重叠），问维护者 ① 前缀 `xdg_` vs `wp_` ② availability 归属层；**ack 后才建 Draft MR（需批）**。
