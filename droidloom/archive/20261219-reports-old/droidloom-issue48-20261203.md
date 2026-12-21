# D24 — droidloom 上游 open issue 内容级聚类 + forks 现查 + 三态建议（2026-12-03）

> 域级 lane D / 2026-12-03 第四轮（夜轮）/ 角色 = worker（L1）。
> 产物 = 本文件（`archive/20261219-reports-old/droidloom-issue48-20261203.md`），lane D 的 gate 指定文件；其余文件不改、不写。
> 前序 = `archive/20261219-reports-old/droidloom-upstream-cluster-20261127.md`（11-27 首轮）。本轮只做**现查 + 对账 + 草拟**，**不清发**。
> 零外发声明：本轮 0 次 GitHub 写 API、0 条 issue/PR/评论；见 §1 的时间与命令口径。

## 0. 三句话结论（给 L0 的裁决输入）

| 我方已定因缺陷 | 本轮证据 | 三态建议 |
|---|---|---|
| **D1 cell 无网：SSID 被永久禁用 + DHCP 把 DNS 硬编码成 1.1.1.1 / 8.8.8.8** | `#48` 已 **12-03T09:21:39Z closed**，bot 明确「Fixed in 55ceff2, in release 57」；但 `main` 的 `runtime/droidloom-supervisor/src/development_network.rs:29-33` 仍是 `LEASE ... dns: [1.1.1.1, 8.8.8.8]`（现查原文），即**只修了 SSID 重连，没修 DNS 硬编码**。`#58` 12-03 09:32Z 的回复仍把「host resolvers in the lease」列为 *on our list* | **继续投**；但只做 **#58 追加 + 57 复测**，暂不新开（fork 已有 `2712d37` 的精确修法） |
| **D2 IME 占位：占位 IME `showSoftInput` 永远失败、输一个字后键盘收回且唤不出** | **`#65` 就是这条**：11-27T14:01:51Z 开出，11-28T17:02:27Z closed，bot 说「fixed in release 52, denialwm/droidloom@b30e8d8」；xiaquwan1001 11-28T22:25 复测 **confirmed fixed**。`#34` 11-28 closed（release 50，键盘高度），`#43` 11-28 closed（release 50，AZERTY） | **停**（不要再开同名 issue）；升到 **52+** 复测即可。`#69`/`#74` 是 **57 里的相邻问题**，见下 |
| **D3 全屏 + per-app 窗口：App 被原本保存的 1440x2400 freeform 尺寸裁住** | `#36`（permission popup 未复现）11-28 closed；**新 `#83` 12-01 开**：`mBounds=1807x1952` vs toplevel `3049x2033`，0 评论、0 label，形态与「窗口尺寸没跟到 task」一致；`#79`（rotation 固定 extent）bot 12-03 说收 `63d0443` 进 57，但 issue 仍 open | **只当实验**；先回 `#83` 附我方数据并升 57 复测，**不新开**（`#36` 已关且 `#83` 已占位） |

一句话：**D1 继续投（只投 #58）、D2 停（#65 已闭环）、D3 只当实验（#83 一条回复）**。

## 1. 取数窗口、命令与「零外发」

- 仓库：`denialwm/droidloom`，默认 `main`；本轮 `pushed_at = 2026-12-03T09:21:33Z`，`updated_at = 2026-12-03T11:29:23Z`，`forks_count = network_count = 38`，`stars = 654`，`size = 5335`。
- 取数时间窗：**2026-12-03T13:55Z–14:02Z（UTC）**；对照窗口 = **2026-11-27T03:21Z（首轮取数）→ 2026-12-03T12:06Z（本轮）**。
- 全部 API 是 **GET**：`gh api repos/...`、`/issues?state=all&per_page=100`、`/issues/N/comments`、`/commits?per_page=25`、`/releases?per_page=5`、`/forks?per_page=100&sort=newest`、`/compare/main...fork:branch`。**0 次 POST / PATCH / PUT / DELETE；0 条评论、0 个 issue、0 个 PR、0 个 fork/release 操作。**
- GitHub 写 API 和 `git clone` 均未使用；只读数据落在 `/tmp`，已删除。**没有把任何上游内容复制进仓内工作区。**
- 诚实边界：`#48` 里确有一条 **xiaquwan1001 2026-11-27T14:45:11Z** 的既有评论（bot 12-03T09:31:57Z 回复并关闭）。它**不是本轮产物**；首轮报告 11-27T03:48Z 已收口，这条评论在收口后出现。因本任务硬禁止外发，本轮只把它当既有状态，不更新、不回复、不引用为「本轮投稿」。
- 本 lane 只新增本文件。`git status` 里的其他 M/??（`TASKS/UPSTREAM.md`、`patches-userland/**`、`scripts/deploy-desktop-shell.sh` 等）属其他 lane，本 lane 未触碰。

## 2. 上游总量变化：11-27 → 12-03（数字先摆清楚）

| 项 | 11-27 首轮 | 12-03 本轮 | 变化 / 判据 |
|---|---|---|---|
| issue 总数 | 62 | **83** | +21（编号 `#1–#84`，`#3` 不存在；83 条 = 31 open + 52 closed，自洽） |
| open | 33 | **31** | -2：新增 21 条，但同期关闭 23 条 |
| closed | 29 | **52** | +23；`closed_at >= 2026-11-27` 的正好 23 条 |
| open 中零评论 | 21 / 33 | **14 / 31** | 零回复比例 64% → 45%；`#12 #47 #54 #55 #57 #62 #66 #69 #71 #73 #76 #82 #83 #84` |
| 新建 issue（11-27 之后） | — | **21** | 13 仍 open（`#64 #66 #67 #69 #71 #73 #74 #76 #79 #81 #82 #83 #84`），8 已 closed（`#65 #68 #70 #72 #75 #77 #78 #80`） |
| 上游 HEAD / release | `4df8af9` = 0.1.0-51；我方基线 = 0.1.0-49 | **`24ad42d` = 0.1.0-57**（12-03T09:13:24Z） | 上游 6 天 6 个包版本（51→57）；我方 49 落后 8 个版本 |
| release 资产 | 首轮无结论 | `0.1.0-57` 的 `droidloom-{image,runtime}-0.1.0-57-{aarch64,x86_64}.pkg.tar.zst` + source 都可读 | 57 已是可复测版本 |

本轮最关键的三个变化（按对我方三条的影响排序）：

1. **`#48` 关闭且 bot 给出确切修复**：`SystemUI` 在每次 cell 启动时把已禁用的 “Droidloom” 网络重新以「用户选中过」的方式加入，并保存 `noInternetAccessExpected`；bot 说「Checked with the cell's internet blocked on the host … it rejoins, keeps its address and adb, stays enabled across restarts, and validates once the internet is back. Fixed in 55ceff2, in release 57.」⇒ D1 的「永久禁用」半已解；「DNS 硬编码」半**没解**（§3-D1 给原文）。
2. **`#65` = 我方 D2 的逐字复现**：11-27T14:01:51Z 开出，11-28T17:02:27Z closed；注释 4 条，修复 `b30e8d8`，release 52；xiaquwan1001 11-28T22:25 复测 confirmed fixed。⇒ 11-27 报告 §4-C3 的「应新开」建议已由上游自己完成并闭环，**不再新开**。
3. **`#79/#75/#77/#80` 同日进入 fix/关闭（`#79` 仍 open）**：`#79`（rotation 拉伸）由 xiaquwan1001 的 candidate fix 收进 12-03 release 57（`63d0443`），issue 仍 open；`#75`（Host OSK raw evdev）fixed in 57；`#74` bot 让「retest 57」，并把主因指到已 closed 的 `#75`。⇒ 57 是 D2/D3 必升的最低版本。

## 3. open issue 内容级聚类：31 条 → 10 簇（簇和 = 31）

> 聚类口径 = **正文里的失效层 + 失效机制**，不是标题匹配；逐条读过 31 条正文（`/tmp` 本地全文，已删）。簇和校验：11+3+2+7+2+2+1+1+1+1 = 31。

| 簇 | 条数 | issue | 内容共性（失效层 / 机制） | 与我方三条的相关性 |
|---|---|---|---|---|
| **C1 发行版 / 打包 / 桌面整合** | **11** | `#6 #14 #21 #25 #47 #51 #52 #58 #71 #82 #84` | 同一失效层 = **上游只发 Arch / 单一 release 页**；机制 = 其它发行版/通用包自己造 glue：NixOS（`#6 #21`）、Fedora/Ubuntu（`#25 #58`）、immutable（`#51`）、universal format（`#14`）、AppImage（沿用 `#51/#14`）、Play 认证（`#82`）、.desktop category（`#84`） | **D1 强相关（`#58`）**；D3 只与 `#84` 桌面 category 弱相关；`#47` GUI 与三条无关 |
| **C2 窗口 task bounds / display extent** | **3** | `#76 #79 #83` | 同一失效层 = **Android task 的 window/display 空间与宿主最终 configure 不一致**；三个机制：① `#79` composer 在 `Configure` 里 `get_or_insert` 冻结首次 extent（fix 已进 57）；② `#83` fullscreen→windowed→fullscreen 后 `mBounds` 停在 `1807x1952`，宿主是 `3049x2033`；③ `#76` 全屏请求被转发到显示器，而不是留在 Wayland 窗口内 | **D3 强相关（`#83`）**；`#79` 的 fix 已进 57，`#76` 是相反的产品诉求 |
| **C3 IME / OSK / 键盘呈现** | **2** | `#69 #74` | 共同前提 = **宿主只画一个 OSK/IME 窗口，Android 侧对「谁该有焦点」的假设不一致**；`#69` = 图形 Android IME（Trime/Fossify）在宿主无窗口，Android 却说 `mInputShown=true`；`#74` = 宿主 OSK 的 BackSpace/Enter 走 `wl_keyboard` focus，触摸不移动 focus ⇒ 键落错窗口 | **D2 强相关**；`#69` 是 D2 的反面（图形 IME 不出窗口是设计边界），`#74` 是 D2 的下一层 |
| **C4 GPU / 加速 / 兼容 / 原生桥** | **7** | `#12 #44 #54 #62 #64 #66 #73` | 不同失效件：`#12` IJM 抽 x86_64 loader；`#44` NVIDIA 内核态 forwarding；`#54` Panfrost minigbm 后端缺；`#62` 按宿主 GPU 选后端；`#64` KeyMint nonsecure / RKP；`#66` stylus + 硬件 codec（FFT fork 24 commits）；`#73` Teto/Scudo + AVProVideo + ACE | 与我方三条**无因果交集**（我方 Adreno + 原生 bridge；`#12` 只作同族类先例，不作同因） |
| **C5 启动 / health HAL** | **2** | `#67 #81` | 同一失效层 = **Android 起不来，system_server/health HAL 卡死**；`#67` 是 race + 一行 rc fix（branch `bit-shift-io/droidloom` `barbet-health-hal-interface`）；`#81` 是 system_server 每 8 s 崩、缺 host 日志 | 与我方三条无关；只作「上游 fix 可只在 1 条 commit / 1 个 patch」的样本 |
| **C6 通知 / 系统点击** | **2** | `#35 #53` | `#35` alarms/notifications 不触发；`#53` 点通知后机器变响、5 min 无输出（CachyOS）；共同前提 = 宿主通知桥没有确定失效点 | 与我方三条无关 |
| **C7 游戏输入映射** | **1** | `#37` | 键鼠→触摸 mapper，目标 = 游戏用 Droidloom | 与我方 D2/D3 无直接交集 |
| **C8 CPU 指令集** | **1** | `#22` | 无 MOVBE 的 x86_64 CPU 永远起不来；维护者已长答「自建 plain x86-64 半，未排期」 | 与 arm64（我方）无关；但示范了维护者长答格式 |
| **C9 共享文件夹 / 卸载残留** | **1** | `#57` | 5 个 idmapped submount 覆盖 `installd mStorageMounts`；3/3 app 未清，34.45 GiB 残留 | 与我方三条无关 |
| **C10 刷新 / 直接层缓冲** | **1** | `#55` | 5 缓冲 BLAST vs `kSparesPerLayer=3` / `kSpareBytes=96 MiB` ⇒ 每帧 100% miss | D3 的下游后果候选，但**未取证**（我方无 perf 基线） |

**簇级二值判断**：31 条中，**强相关只有 3 簇**：C2 的 `#83`（D3）、C3 的 `#69/#74`（D2）、C1 的 `#58`（D1）。其余 28 条是不同失效层（GPU/兼容、boot、打包、通知、游戏映射、CPU 指令集、共享目录、缓冲 perf），**不等于「上游 open 的都与我们同因」**。

## 4. 我方三条已定因缺陷 ↔ 上游当前条目对照（同因判定 + 草拟候选）

> 「同因」判据 = **失效层 + 机制** 一致；不是标题/现象像。三态结论来自本轮证据，不来自社区传言。
> **本轮只草拟，不建 issue、不发评论、不回复、不 @。**

### D1 — cell 无网（SSID 永久禁用 + DHCP lease 的 DNS = 1.1.1.1 / 8.8.8.8）

| 上游条目 | 内容 / 最近活动 | 同因？ | 结论 |
|---|---|---|---|
| **`#48`** open→**closed** 12-03T09:21:39Z，2 评论 | 三份独立 dumps 都是同一持久态：`NETWORK_SELECTION_DISABLED_NO_INTERNET_PERMANENT`；bot：重启后**每次启动都重新 join 已禁用的 Droidloom**、保存 `noInternetAccessExpected`、保持地址和 adb、跨重启 enabled。**Fixed in 55ceff2, in release 57** | **部分同因（只对 root cause 1）**：失效层 = `WifiProvisioning` 的 `DONE` 位 + `enableNetwork(id,false)`；机制 = 首次检查失败后永不重查。**不含 DNS 硬编码**（见右列） | **不新开**；`#48` 已闭，复测 57 即可 |
| `main` 现查（非 issue） | `development_network.rs:29-33` 仍是 `LEASE ... dns: [Ipv4Addr(1,1,1,1), Ipv4Addr(8,8,8,8)]`，注释还写“public resolvers so the cell does not depend on the host's resolver”；11-27 报告已读到同一行 | **不是同因，是我方 root cause 2**：`#48` 的 bot 只修了「重新 join」，没有修「lease 的 DNS 是硬编码」 | **值得新开**（候选，不是本轮）；先升 57 复测，再决定是否开「host resolvers / configurable DNS」 |
| **`#58`** open，11-27T09:32Z updated 12-03 09:32:02Z，1 评论 | bot 12-03T09:32:02Z：已收 `e22c6ff`（`runuser`）进 57；`--forward-signals` 移除、**host resolvers in the lease**、launch/install start、ready=user0 unlocked、APK desktop entry、hide loop devices **都仍需 device + thought**。`docs/EB-*`/Ubuntu packaging 是本 fork 的 glue | 与 D1 的「DNS 走宿主 resolver」**部分同因**，但 `#58` 是兼容报告，不是我方最小复现 | **值得回复**（只追加我方 campus 数据点；不是新开） |

**退役 / 判据（我方 D1）**
- 判据 A：`adb shell dumpsys wifi` 的 DNS ≠ `1.1.1.1 / 8.8.8.8`（或 `Resolvers` 来自宿主 resolv.conf）⇒ D1 安全网成立。
- 判据 B：`nft list ruleset` 内不再需要 `dl_dns_redirect` 私有表 ⇒ 说明上游 lease 已带宿主 resolver，本地绕行可退役。
- 判据 C：`main` 的 `development_network.rs:29-33` 不再是硬编码，或 `cell.json` 有 `network.dns` 配置项 ⇒ 新开 issue 才有接受面。
- **不退役**：`e22c6ff` 只解决 runuser，不解决 DNS；`55ceff2` 只解决 rejoin，不解决 DNS。两个现有 fix 都不能让我方判据 A/B 通过。

### D2 — IME 占位：`showSoftInput` 永远失败、输一个字后键盘收回且唤不出

| 上游条目 | 内容 / 最近活动 | 同因？ | 结论 |
|---|---|---|---|
| **`#65`** created 11-27T14:01:51Z → **closed 11-28T17:02:27Z** | **逐字同因**：标题 = “Placeholder IME: showSoftInput always fails (onFailed at PHASE_IME_ON_SHOW_SOFT_INPUT_TRUE) and no keyboard is drawn (0.1.0-49 and 0.1.0-51)”；body = placeholder `HostInputMethod`、`ImeTracker onFailed at PHASE_IME_ON_SHOW_SOFT_INPUT_TRUE`、图形 IME 绕行。bot：`b30e8d8` “The keyboard opens after an app restarts its text field”；fixed in **52**。xiaquwan1001 11-28T22:25 **confirmed fixed on 52**（11 位数字逐个输入成功） | **同因（双方都是「hide 后不再 show」）** | **停**；不新开。升 52+ 复测即可。首轮 11-27 报告 §4-C3 的「应新开」已被上游自己执行并闭环 |
| **`#34`** closed 11-28T22:44:41Z | bot：host 从 release 50（`2199b37`）开始把宿主键盘高度告诉 Android，App 在 OSK 上方排布；「Release 53 still shows the input box under the keyboard, reopen.」 | **不同因**：`#34` 是键盘高度 / OSK 占位，不是我方的 `showSoftInput` 会话状态 | **不碰**；已 closed |
| **`#43`** closed 11-28T14:59:57Z | fixed in release 50；AZERTY→QWERTY；宿主 layout 传给 Android | 不同因（layout ≠ editor session） | **不碰** |
| **`#69`** open 11-28，0 评论 | **新失效层**：Android 认为 `mInputShown=true` / `mImeWindowVis=3`，但宿主 `grim` 无 IME 窗口、`wlrctl toplevel list` 只有 App；Trime/Fossify 等**图形 IME 永远不出窗口**，只有 bundled headless IME + host OSK 可用。正文请求：若不在 scope，文档 / doctor 应写明 | **不是同因**：这是 D2 的**相反层面**（图形 IME 在宿主无窗口 = 设计边界）；`showSoftInput` 失败是 headless IME 的会话状态。`#69` 是文档/scheme 问题 | **值得回复**；不新开（只问我方架构是否 out of scope） |
| **`#74`** open 11-29，1 评论 12-03T09:36Z | bot：宿主 OSK 的 BackSpace 到错窗口；主因可能是已 closed 的 **`#75`**（`Key injection forwards raw evdev codes`），fixed in **57**；「retest on release 57」 | **相邻，不同因**：`#74` 是 `wl_keyboard` focus / `raw evdev`；我方 D2 是 `showSoftInput` 后的 re-enable | **值得回复**（只回 57 复测结果，不新开） |
| **`#75`** closed 12-03T09:21:37Z | fixed in 57；raw evdev codes → XKB 转换 | 不同因（keymap 层，不是 IME editor session） | **不碰** |

**关键更正**：11-27 报告 §4-C3 把「`showSoftInput` 零命中 ⇒ 应新开」写入候选；12-03 现查显示上游 **11-27T14:01Z 已自己开出 `#65`**，并在 **52** 修复。该结论现改为「**不新开**」。另外，`#36` 不是 D2 的同因件（`#36` 是 permission popup 点击偏移；11-28 23:56 closed 为 *couldn't reproduce*），不要再引用为 IME 的同因先例。

### D3 — 全屏 + per-app 窗口：App 被 freeform 尺寸裁住

| 上游条目 | 内容 / 最近活动 | 同因？ | 结论 |
|---|---|---|---|
| **`#83`** open 12-01T10:52:20Z，0 评论 | 不背单词：宿主 fullscreen 后 Android task 回到 windowed；App 只填 `3049×2033` 窗口的 `1807×1952`，右下留黑。`mBounds=Rect(0,0,1807,1952)`；出现在 fullscreen → windowed → fullscreen 的交班 | **部分同因**：同失效层 = **task bounds 与宿主 toplevel 尺寸不一致**；机制不同（`#83` 是尺寸保存/交班，我方是 per-app freeform 初始尺寸），不能当逐字同因 | **值得回复**（只附我方 `1440x2400` / `1902x3039` 两组数据；不新开，#83 已占同失效层） |
| **`#79`** open 11-30 → fix 已进 57（issue 仍 open） | xiaquwan1001 11-30 的 candidate：`pin_android_display_extent()` 改成 `*extent = Some((w,h))`；12-03 bot：已收 `63d0443` 进 57；但 GLES pass 只画 Android bootstrap display，**app windows 不由它决定**；floating/maximized 窗口在 Plasma 上已 reflow 不拉伸 | **不是完全同因**：`#79` 是 composer display extent，冻结于首次 configure；我方是 task 的 window size / mBounds。`#79` 的修法对 `#83` 只是**必要不充分** | **不新开**；只把 `#79` 的 57 修复当“先升 57”的理由 |
| **`#76`** open 11-29，0 评论 | 桌面模式建议：Android task 的 fullscreen request 不要默认转发成宿主 `xdg_toplevel` fullscreen；Coolapk 看图片时整个窗口全屏。提议在 desktop 模式提供 opt-in；私有协议 `TASK_FULLSCREEN` 只应任务内 immersive | **不同诉求**：`#76` 要的是**关闭 forwarding**；我方 D3 要的是 **task bounds 跟随宿主**。若实现 `#76`，我方 per-app freeform 反而更明显 | **不碰**；只作“维护者会把 per-app/fullscreen 分开谈”的口风证据 |
| **`#36`** closed 11-28T23:56Z | bot 两轮：`#36` 是 permission popup 点击落点偏低，**无法复现**；不是 IME，不是 bounds | **不同因** | **不碰** |
| `docs/desktop-integration.md`（main，实测） | “`window-mode` supports per-app preferences”；`droidloomctl start --mode mobile`；`Reixo0@698e495` 另有 phone-layout fullscreen，**未进 main** | 设计能力已文档化 | **不新开**；提「per-app 尺寸缺失」会被文档打回 |

**D3 的裁决**：**只当实验**。原因锚点 = ① `#83` 12-01 才开、0 评论、同失效层但不同机制；② `#79` 的修法已进 57，但 bot 自陈 “matters less than expected”，app windows 不走这个 GLES pass；③ `docs/desktop-integration.md` 把 per-app 写成 capabilities，而非 bug。故本轮**不新开**，只在 57 复测后给 `#83` 一条带判据的回复。

### 候选清单（**只草拟，不提交**）

| 候选 | 动作 | 判据 / 锚点 |
|---|---|---|
| **值得回复 `#58`** | 追一条我方 campus 网络数据：`www.google.com` / `gstatic` 都 204，但 `1.1.1.1/8.8.8.8` UDP/53 全 timeout，只有校内 resolver 可达；57 上 `55ceff2` 让 disabled 网络重新 join，**仍不能解析** | `main` `development_network.rs:29-33` 硬编码原文；`curl --noproxy '*' -w '%{http_code}'` 的 204 与 `busybox nslookup` 的 timeout 对照；`nft list ruleset | grep -c dl_dns_redirect` 重启后 0 |
| **值得回复 `#83`** | 附两组窗口数据：`1440x2400` in `3049x2033`、`1902x3039` in `3049x2033`，加 `window-policy-v1.json` 的 per-app 记录；**只草拟，不发** | `#83` body 的 `1807x1952` / `3049x2033` 与我方同失效层；`dumpsys activity activities` 的 `mBounds` + `grim` 截图 |
| **值得回复 `#74`** | 只回「57 复测后 BackSpace/Enter 是否落对窗口」，附 BackSpace 走 `zwp_text_input_v3` / `wl_keyboard` 的 trace；不新开 | `#74` bot 原文「retest on release 57」；`#75` fixed in 57；11-28 我方原判「placeholder IME 不恢复」的一半在 `#75` |
| **值得回复 `#69`** | 只问我方架构：headless `HostInputMethod` 是否把图形 IME 排除在 scope；若在 scope，文档/doctor 应说明「只有 headless + host OSK」 | `#69` body 的 `img`、`grim`、`wlrctl toplevel list` 与我方 0.1.0-49 实测；`docs/architecture.md` 的“never shows a window” |
| **值得新开（条件性，本轮不建）** | 只有 57 复测后 D1 仍失败，才开「lease 硬编码 1.1.1.1/8.8.8.8；校园网只给校内 resolver ⇒ cell 重新 join 后 app 仍无 DNS」 | `#48` 已 closed 且只修 rejoin；`55ceff2` 不 touch lease；`2712d37` 77/12 在 fork 给出对照；`a3d6aba` 88/2 + `dns_forwarder.rs` 573 是另一条路 |
| **不新开** | D2 的 `#65` 与本轮 11-27 报告是同一条；D2 的 `showSoftInput` 已被 52 修。D3 的 `#83` 已开，`#36` 已 closed；不开重复条目 | `#65` closed 11-28T17:02Z；`#83` open 12-01T10:52Z；`#36` closed 11-28T23:56Z |

## 5. forks 现查：总数 / 近 3 个月活跃 / 各自改了什么

**API 与数字（12-03T13:56Z–14:00Z，全部 200）**

- `GET /repos/denialwm/droidloom/forks?per_page=100&sort=newest` → **38** 条；`created_at` 最早 `2026-09-06`，最晚 `2026-12-03T10:36Z`；**38 个都在近 3 个月**（仓库 09-06 才建）。
- `forks_count = network_count = 38`（不靠 forks 页面折叠）。
- **有自有提交的 fork = 15 个**；**默认分支 ahead>0 = 11 个**；**只在非默认分支有码 = 4 个**（oodzchen、FFT-infra、xiaquwan1001、bit-shift-io）。
- **同一天（12-03）有 push = 3 个**：`Jorel101294`、`j-a-sunny`、`Twig6943`（前两个都是 0/0 的 57 快照；Twig 是 AppImage WIP）。
- **11-30 之后有 push = 8 个**：`Jorel101294`、`j-a-sunny`、`Twig6943`、`EvilBorsch`、`oodzchen`、`FFT-infra`、`Reixo0`、`xiaquwan1001`。
- **11-27 之后新增 fork = 9 个**：`Jorel101294`、`j-a-sunny`、`Twig6943`、`xiaquwan1001`、`PublicStaticVoidSassi`、`leonis-linux`、`bit-shift-io`、`Gibbz`、`duy150905`。
- **相对上游 `24ad42d`（57），38 个全部 behind ≥0；ahead 最大 = `Reixo0` 45、`EvilBorsch` 43、`Ujhhgtg` 39。** 即：两个大 fork 都**在还 rebase 债**（behind 185 / 98）。

| fork | 默认 / 关键分支 | pushed_at | ahead / behind（vs 57） | 改了什么（现查文件级） | 跟不跟 |
|---|---|---|---|---|---|
| **`EvilBorsch/droidloom`** | `eb/main`，16 个分支 | 12-02T22:57Z | **43 / 98**，50 文件 | **43 条 = Ubuntu arm64 支持 + 运行态修复集**：`201000a` runuser `/usr/sbin`、`5380af3` 不用 `unshare --forward-signals` 快停、`eadc0f7/78f23ce/8d57978` Ubuntu sysroot/rebuild、`759f6c1/7927a07/6b47d5e` EB-BUILD；**`2712d37` = 宿主 resolvers 进 lease**（`development_network.rs +77/−12`、`dhcp_responder.rs +57/−22`、`development.rs +28/−56`）；`e20c4cb` launch 起 stopped、`1805815` Android 自有 app 进 launcher、`8f37ec6` 隐藏 loop devices、`9add222` launch/install text、`a856d4d` ready=user0 unlocked、`66ef5ac` 160 dpi per unit scale。`upstream-pr` = **24 / 124**，38 文件，是 `eb/main` 的较小子集 | **跟（cherry-pick 级，尤其 `2712d37`）**；整包否：43/50 且 behind 98 |
| **`Reixo0/droidloom`** | `main` + `sync-20261114` | 11-30T19:48Z | **45 / 185**，150 文件 | 设备线 + 功能线混在一起：`nx809j` device profile、`Audio` 宿主麦克风、`Location` 宿主 GPS、`NFC`、`Camera` 宿主 camera、`Sensors`、`audio` roles、`SystemUI` fullscreen 通知、`presenter` 无 app 时用宿主刷新、`Hardware video decoding` 宿主 V4L2 Codec2、`SurfaceFlinger` 两全屏窗口 spare、`droidloom-wayland` 快速上报；11-17 以后又接 `ADB 30s`、`Network one radio`、`media artwork`、`Mesa 26.2.8`、`terminal apps hidden bars`。behind 185 = 两个发行周期 | **不跟**（45/150，与上游 19/123 重叠大；behind 185，且不属于我方三条） |
| **`Ujhhgtg/droidloom`** | `main` | 09-13T10:16Z | **39 / 319**，37 文件 | **仅一条线**：外部 V4L2 camera provider（Camera1 HIDL + VINTF + buffer count + sparse closure + CI artifact/network + yasm），`3021ba0` 是 merge main；**37 个文件全部是 camera / CI / build**，无 UI/IME/display 改动 | **不跟**；停在 09-13，behind 319 |
| **`dev-kenn/droidloom`** | `main`，5 分支 | 11-19T11:18Z | **13 / 133**，5 文件 | **键盘/鼠标→触摸映射器**：按钮、摇杆、鼠标视角、多点触控/ aim keys（`71539eb`…`abf9320`）、随机 touch offset（`29b103a`、`cdce6b9`）；`08c0a94` media transport；`2da0667` droidloomctl app + info/uninstall；`b4ef461` 把 Android launcher 排除出 Terminate；**`f5a2472` 把 mapper 整体移除**，所以最终只剩 3 类小改 | **不跟**；改动已 revert，且方向与我方相反（我方正需要映射器） |
| **`FFT-infra/droidloom`** | `research/r56-sheng-features` | 12-01T13:43Z | **24 / 25**，60 文件 | **#66 的参考实现**：`zwp_tablet_seat_v2/zwp_tablet_tool_v2` 原生 stylus（压力/倾斜/橡皮/笔键）+ Qualcomm Iris `/dev/video0` decode `/dev/video1` encode + `media_codecs_c2.xml`（avc/hevc/vp9/av1 + avc enc）+ AOSP patches；**不是**我方三条的修法 | **只当实验（只读参考 #66）**；不整包跟 |
| **`oodzchen/droidloom`** | `feat/fedora-desktop` 34 + 4 小分支；main 0/152 | 12-02T07:14Z | **34 / 104**，155 文件 | **Fedora 桌面 + 宿主 DNS 转发**：`feat/fedora-desktop` 含 `a3d6aba feat(supervisor): forward cell DNS through host gateway by default`（`development_network.rs +88/−2`、新 `dns_forwarder.rs +573`、主 `df72bc9`），`eb0b246` 同步 Android display density、`8d010fa` Fedora spec 清 media、`803d4d9` Plasma 通知重试、`844d2ff` 桌面目录、`acd4c21` execmem SELinux；`pr/host-selinux-kernel-config` 2 / 124，5 文件；`pr/fedora-rpm-packaging` 2 / 124，10；`pr/wayland-toplevel-icon` 1 / 124，6；`pr/camera-blob-write` 1 / 152，1。**34 条里真正的 D1 DNS 修法只有 `a3d6aba` 一条** | **跟（cherry-pick `a3d6aba`）**；不整包跟：155 文件、34/104 |
| **`gotakllc/droidloom`** | `main` | 11-26T20:17Z | **1 / 104**，26 文件 | 维护者另一落脚点：**`4e995f2 Add native windowing and robust ATAK integration`**（Windows/libdecor/titles + `20040d4` multicast、`8f4d7b9` network policy、Debian packaging 9 文件）。其中 `WifiProvisioning +64/−23` 是 `#48` 的另一修法，但 55ceff2 已进 57 ⇒ 非必需 | **不跟**；官方 55ceff2 已覆盖同类点 |
| **`yigexuanmu/droidloom-nix`** | `main` / `nvidia-video-nvk` | 11-21T14:34Z | **7 / 124** 或 **13 / 124**，10/38 文件 | Nix flake + NOS module（`system_heap` 加载、Vulkan loader）与 NVIDIA Vulkan Video（NVK over RM、H.264 Codec2 引擎）——仍停在 GPU fault | **不跟**；非我方发行版 |
| **`bintis/droidloom`** | `main` | 11-17T12:57Z | **4 / 313**，19 文件 | **Nix flake 重复 `pharra`**：`flake.nix`、`nix/*`、docs、`droidloom-applications`；4 commits = nix 化 | **不跟**；与 #21 重复 |
| **`pharra/droidloom`** | `main` / `nixos-flake-support` | 11-12T15:43Z | **2 / 219**，14 文件 / **2 / 219**，17 文件 | NixOS flake support：`flake.nix`、`nix/cell-spec.jq`、`nix/configure.*`、`droidloom-cpu-placement`、`adb/apk/diagnostics`；2 commits = NixOS 化 | **不跟**；已被 #21 先占，且非我方 |
| **`Twig6943/droidloom`** | `main` | 12-03T07:19Z | **4 / 25**，5 文件 | **AppImage WIP（#14）**：`138c47c Add AppImage (WIP)`、`fc4c2d2 REALLY WIP`、`793f378`、`091799f` 都是 WIP；5 文件 = workflow + hooks + applications | **只当实验**；WIP 不跟，等 #14 定 |
| **`xiaquwan1001/droidloom`** | `composer-follow-latest-configure` | 11-30T01:11Z | **1 / 25**，1 文件 | **#79 的 candidate**：`1e53484` 只改 `graphics/droidloom-composer-aidl/src/denial.rs` 的 `pin_android_display_extent` —— 已由 bot 收成 `63d0443` 进 57；是 formation 的修法，不是 task bounds | **不跟**；57 已含 |
| **`bit-shift-io/droidloom`** | `barbet-health-hal-interface` | 11-27T22:48Z | **1 / 98**，2 文件 | **#67 的参考 branch**：`bad9e77` 声明 `init` 的 `interface aidl android.hardware.health.IHealth/default`，加 `tools/droidloom-update/src/android.rs`；1 commit = boot fix | **不跟**；#67 已有官方修法在 `hardware/interfaces` 之外 |
| **`alghiffaryfa19/droidloom`** | `main` | 11-26T20:21Z | **2 / 104**，1 文件 | 只有 `.github/workflows/ship.yml`，2 commits = CI | **不跟**；非代码 |
| **`starfoxdot64/droidloom`** | `main` | 10-26 | **1 / 289**，3 文件 | `docs/BUILDING.md`、`docs/KNOWN_ISSUES.md`、`tools/droidloom-update/src/assemble.rs` | **不跟**；纯 docs/tool |
| **`Jorel101294/droidloom`、`j-a-sunny/droidloom`** | `main` | 12-03 | **0 / 0** | 原样 `24ad42d`（57） | **不跟**；零自有提交 |
| **其余 23 个 0-ahead fork** | `main` | 09-13…11-28 | **0 / behind** | 只有上游快照或 0 代码：`Gibbz`、`PublicStaticVoidSassi`、`leonis-linux`、`duy150905`（1 天）等 | **不跟**；0 自有提交 |

**「跟不跟」二值 = 跟（cherry-pick 级），整包跟 = 否**

**跟的三条硬理由（全部现查）**
1. **D1 的 DNS 精确修法已经在两个 fork 里，且不在上游 `main`**：`EvilBorsch@2712d37`（`development_network.rs +77/−12`，`dhcp_responder.rs +57/−22`，`development.rs +28/−56`）把宿主 `/run/systemd/resolve/resolv.conf` / `/etc/resolv.conf` 的 resolvers 放进 lease，公开版只做 fallback；`oodzchen@a3d6aba` 则新增 `dns_forwarder.rs` 573 行 + `development_network.rs` 88/2，经 `10.177.0.1:53` 转发。**我方 `main` 的 `LEASE` 仍是硬编码**（`24ad42d`，`development_network.rs:29-33` 现查）。
2. **57 已经能给我方判据**：`55ceff2` 让 disabled 网络在每次启动时重新 join（`#48` 闭环），`63d0443` 让 composer 的 extent 跟最新 `Configure`（`#79` fix 进 57，issue 仍 open），`b30e8d8` 修 IME restart（`#65` 闭环）。**只要三个 commit 里有两个是 D1/D3 的上游修复**；我方能拿它们做「先升级 + 再比 patch」的窗口。
3. **冲突面可控（量化）**：`EvilBorsch` 43 条里真正的 D1 修法只有 **3 个文件**（`development_network.rs`、`dhcp_responder.rs`、`development.rs`）；`oodzchen` 的 DNS 修法只有 **1 条 commit / 3 个文件**；`2712d37` 的 D1 相关部分 = 2 个文件 + 1 个 dhcp；其余 30+ 条是 packaging/docs/tools/camera/window 的胶水。**rebase 成本 = 2 个文件套，远小于上 fork 全量。**

**不整包跟的三条理由（全部现查）**
1. **两个大 fork 都在还 rebase 债**：`EvilBorsch` behind 98、50 文件 / 43 ahead；`Reixo0` behind 185、150 文件 / 45 ahead；`oodzchen` behind 104、155 文件 / 34 ahead。上游 6 天 6 个包（51→57），整包跟 = 每周重贴 2 次 sign 包。
2. **Download 体积**：`EvilBorsch` 的 43 条大量是 Ubuntu/`tools`/`docs` 胶水，且 `releases` 里**没有它的 `.deb` 资产**（现查 `assets=181` 全是上游 `packages` tag，不是 fork 发布）⇒ 真要用它得自建 sysroot（首轮已量 342 MB）或 903 MB `droidloom-base`，触任务「不下载 >1 GiB」红线；不如取 3 条 patch。
3. **`EvilBorsch` 与 `oodzchen` 的 DNS 修法互不覆盖同一行**：`2712d37` 改 `development_network.rs` 的 `LEASE` + `dhcp_responder`；`a3d6aba` 新起 `dns_forwarder.rs` 并把 lease 指向 `10.177.0.1`。两者都是「host resolver」但一个读宿主 resolv.conf、一个走 host forwarder；**整包跟只会取到一个，cherry-pick 两个能对照取舍**。

## 6. 两周最小行动清单（每条 ≤ 半天；带判据；标设备 / 发帖）

| # | 动作 | 通过判据 | 需设备 | 需发帖 | 预算 |
|---|---|---|---|---|---|
| **A1** | 升到 `0.1.0-57`（image + runtime）并复测 D1/D2/D3 各一条固定命令：D1 `dumpsys wifi` + `/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml`；D2 Xiaohongshu 电话框 + `logcat -b all -d`；D3 不背单词 fullscreen 交班 + `dumpsys activity activities \| grep mBounds` | D1：`SelectionStatus` 不再是 `NETWORK_SELECTION_PERMANENTLY_DISABLED`，或 `hasEverValidatedInternetAccess=true` 维持一个 session；D2：电话框 11 位逐键输入，`onFailed at PHASE_IME` = 0；D3：`mBounds` = 宿主窗口尺寸 | **是** | 否 | 2 h |
| **A2** | 回/记 `#58` 的 DNS 分支：不再用 `1.1.1.1/8.8.8.8`，拿 `2712d37` 读宿主 resolvers；在 `/tmp` 做 3 个文件 `git apply --check` 对 57 | 3 个 patch 在 `24ad42d` 上 `git apply --check` 全过；`dumpsys wifi` 的 `DNS` 指向校园 resolver（我方实测） | 否 | **是（需用户点头）** | 2 h |
| **A3** | 对 `oodzchen@a3d6aba` 做同样 1 条 commit 对照（DNS forwarder vs host resolvers）：只读 `gh api .../commits/a3d6aba` 和 3 文件 diff，不 clone | 选一：`2712d37` 静态 resolv.conf 能覆盖我方校园网；否则 `a3d6aba` host forwarder 才能覆盖「nameserver 是 127.0.0.53 stub」的宿主 | 否 | 否 | 1 h |
| **A4** | 回 `#83`（只草拟，不提交）：两帧 + `dumpsys activity activities` + `grim`，标注 0.1.0-57；给 `#83` 一条「same bounds family, fullscreen transition」的判据 | 有两张窗口截图和两次 `mBounds` 数字；`#83` 的 `1807x1952 / 3049x2033` 能被直接对照 | **是** | **是** | 1 h |
| **A5** | 把 `#48` 的初判 `#36`/`#34` 从 D2/D3 「引用」中移除；把 11-27 报告的 C1/C2/C3 证据表重打分（`#65` now 同因，`#58` 继续、`#83` 新） | 报告 §7 有 3 条更正；本文件 §7 逐条对得上 issue/commit 状态 | 否 | 否 | 1 h |
| **A6** | 复算本轮 issue/fork 三个数字与簇和：`gh api` 脚本一次跑 6 个端点，结果写 5 行校验 | 38 / 15 / 11 / 31 / 10 与 §2、§5 表一致；簇和 = 31 | 否 | 否 | 0.5 h |
| **A7** | 不碰 `TASKS/UPSTREAM.md`、`patches/**`、`scripts/deploy-desktop-shell.sh`；本 lane 只写本报告；在 gate 前截图 `git status --porcelain` | lane d gate rc=0；越界文件 = 无 | 否 | 否 | 0.2 h |

**分组**：**不需设备 + 不需发帖 = A2 / A3 / A5 / A6 / A7**；**需设备 = A1 / A4**；**需发帖（用户点头） = A2 的 `#58`、A4 的 `#83`**。全部 ≤ 半天，合计 8.7 h。

## 7. 对 11-27 首轮报告的更正（重要）

| # | 11-27 报告结论 | 12-03 现查 | 处置 |
|---|---|---|---|
| 1 | `#48` 0 评论、「未证」；首轮 C-1 拟追加 | `#48` 已由 xiaquwan1001 11-27T14:45 追加，bot 12-03 09:31 回复并 closed，**Fixed in 55ceff2 / release 57** | ⛔ 改「停（只复测）」，不再新开 |
| 2 | IME `showSoftInput` 全 62 条零命中 ⇒ **应新开 issue**（首轮 §4-C3） | `#65` 11-27T14:01:51Z 已开出，逐字同因，52 修复；11-28T22:25 xiaquwan1001 **confirmed fixed** | ⛔ 改「停（不新开）」；升 52+ |
| 3 | D3 的上游映射引用 `#36`（permission popup 偏移） | `#36` 11-28T23:56 closed：bot「couldn't reproduce」，要求版本/DE/截图无回音 ⇒ **不是我们 D3 的同因** | ⛔ 删除 `#36` 引用；D3 改对 `#83` |
| 4 | forks 29 / ahead>0 10 / forks HTML 页 14 | **38 个 fork**；`/forks?per_page=100` 返回 38；`ahead>0 = 15`（11 default + 4 branch-only） | ✅ 统一为 38 / 15 / 11 |
| 5 | `oodzchen` main 0/152，5 个分支；`feat/fedora-desktop` **16 / 48**，**暂不跟** | `feat/fedora-desktop` **34 / 104**，155 文件；新增 **`a3d6aba`** DNS forwarder 88+573 行，正好命中 D1 | ⛔ 改「跟（cherry-pick `a3d6aba`）」；仍不整包 |
| 6 | `EvilBorsch` 24 / 20，`Reixo0` 41 / 81，`oodzchen` 16 / 48 | `EvilBorsch` **43 / 98**、`Reixo0` **45 / 185**、`oodzchen` **34 / 104**、`FFT-infra` **24 / 25**；上游 51→57 | ✅ 更新 §5 数字 |
| 7 | 「IME 主因未定，性能未定」 | `#65` 已闭环；性能仍**未取证**（`#55` 是 144 Hz 缓存，不是我方 perf 基线） | ✅ D2 已定；性能保留未定 |

## 8. 未取证 / 残余风险（诚实标注）

1. **本轮未上设备**：D1/D2/D3 三个判定主要基于上游 12-03 的 fresh comments/commits（`#48`、`#65`、`#79`、`#75`）和 11-26/11-27 本机测量；用户手上的 57 复测尚未做。A1/A4 未做之前，**D1/D2/D3 的「真修好」仍是推断**。
2. **fork 的「改了什么」= 标题 + 文件级 stat + 抽样 patch**：`2712d37`、`a3d6aba`、`63d0433`、`55ceff2`、`b30e8d8` 读了关键 patch；其余 30 个 commits 只按标题/文件汇总，不保证没有 IME/display 暗改。
3. **`#48` 有三个根因混写**：SSID 永久禁用、`WifiProvisioning` 不重查、DNS 硬编码。`55ceff2` 只闭环第一个；不要因此认为「D1 全好」。
4. **`#83` 与 `#79` 的关系**：`#79` 是 composer display extent（固定首次 configure），`#83` 是 task `mBounds` 交班。`#79` 的修法 57 **不能**修 `#83`；给 `#83` 回复时不能把两个混成一条。
5. **FFT-infra 只是 #66 的参考实现**：60 文件的 stylus + codec 集成，不是 57 的 release 资产；不要当作「官方已在做我方 D2/D3」。
6. **`Twig6943` AppImage WIP** 4 commits 都叫 “wip/REALLY WIP”，未发布；4 条 ahead 的 `5 文件` 只能只当实验，不进 `patches/local` 候选。
7. **`Reixo0`/`Ujhhgtg` 的 feature 面**：45/150 文件、39/37 文件，先后被 bot 或 57 覆盖一部分；只引用「其中 `698e495` phone fullscreen」（#14）和「camera provider 已闭环」，不引用其实现形态。

## 9. 可复跑命令与 Sources（URL + UTC 时间）

### 9.1 关键命令（全部只读）

```sh
cd /home/xuqianhui/y700-elden
gh api "repos/denialwm/droidloom" --jq '{open_issues_count,forks_count,stargazers_count,pushed_at}'
gh api "repos/denialwm/droidloom/issues?state=all&per_page=100" --paginate > /tmp/all.json
gh api "repos/denialwm/droidloom/issues/65" --jq '{state,closed_at,comments}'
gh api "repos/denialwm/droidloom/issues/65/comments" --jq '.[]|.body'
gh api "repos/denialwm/droidloom/commits/55ceff2" --jq '.files[]|"\(.filename) +\(.additions) -\(.deletions)"'
gh api "repos/denialwm/droidloom/contents/runtime/droidloom-supervisor/src/development_network.rs?ref=main" --jq .content | base64 -d | grep -n 'LEASE\|dns: '
gh api "repos/denialwm/droidloom/commits/2712d37" --jq '.files[]|"\(.filename) +\(.additions) -\(.deletions)"'
gh api "repos/denialwm/droidloom/compare/main...oodzchen:droidloom:feat/fedora-desktop" --jq '{ahead_by,behind_by,files:(.files|length)}'
gh api "repos/denialwm/droidloom/forks?per_page=100&sort=newest" > /tmp/forks.json
jq -r '.[]|"\(.full_name)\t\(.created_at)\t\(.pushed_at)"' /tmp/forks.json
gh api rate_limit --jq '.rate|{remaining,limit,reset}'
```

### 9.2 Sources（本轮取数，URL + 取数时间）

- 仓库元数据（38 forks / 31 open / 654 stars / pushed `2026-12-03T09:21:33Z`）：<https://api.github.com/repos/denialwm/droidloom>（2026-12-03T13:57Z）
- 全量 issue（83 条，31 open、52 closed；21 条 11-27 后新建）：<https://api.github.com/repos/denialwm/droidloom/issues?state=all&per_page=100>（13:58Z）
- `#48` closed 12-03T09:21:39Z，2 评论、修复 `55ceff2`：<https://api.github.com/repos/denialwm/droidloom/issues/48>
- `#65` open→closed 11-27T14:01:51Z / 11-28T17:02:27Z，`b30e8d8` release 52：<https://api.github.com/repos/denialwm/droidloom/issues/65>
- `#58` 12-03T09:32:02Z bot：`e22c6ff`（runuser）已进 57，其余 device+thought：<https://api.github.com/repos/denialwm/droidloom/issues/58>
- `#79` open，`63d0443` 的 fix 已进 57；`#74` 12-03T09:36Z bot retest 57，指到 `#75`；`#83` 12-01 0 评论：<https://api.github.com/repos/denialwm/droidloom/issues/79>、<https://api.github.com/repos/denialwm/droidloom/issues/74>、<https://api.github.com/repos/denialwm/droidloom/issues/83>
- 提交：`24ad42d Package release 57`（12-03T09:13:24Z）；`55ceff2 SystemUI joins a disabled Droidloom network again at each start`（12-01T14:31:37Z，60 文件 +? 实际 `WifiProvisioning +57/−2`）；`63d0443 Composer: the display extent follows the latest configure`（12-01T15:23:50Z）；`b30e8d8 The keyboard opens after an app restarts its text field`（11-27T11:26Z，4 文件）：<https://api.github.com/repos/denialwm/droidloom/commits>
- release 57 assets（image/runtime aarch64+x86_64、source）：<https://api.github.com/repos/denialwm/droidloom/releases>（13:58Z）
- forks 38：<https://api.github.com/repos/denialwm/droidloom/forks?per_page=100&sort=newest>（13:59Z）
- fork compare：`EvilBorsch` 43/98（50 文件）、`Reixo0` 45/185（150 文件）、`oodzchen feat/fedora-desktop` 34/104（155 文件）、`FFT-infra research/r56-sheng-features` 24/25（60 文件）、`Ujhhgtg` 39/319（37 文件）、`dev-kenn` 13/133（5 文件）、`2712d37` 3 文件、`a3d6aba` 4 文件：<https://api.github.com/repos/denialwm/droidloom/compare/main...{fork}:{branch}>（14:00Z）
- 本仓前序：`archive/20261219-reports-old/droidloom-upstream-cluster-20261127.md`（11-27T03:21–03:48Z）与 `TASKS/dim/D24.md`（开放项 ②③）

### 9.3 取数自洽校验

- issue 计数：`#1–#84`，`#3` 不存在 ⇒ **83**；31 open + 52 closed = 83 ✅；簇和 11+3+2+7+2+2+1+1+1+1 = **31** ✅。
- fork 计数：`forks` 返回 38 条、`forks_count`=38 ✅；15 个有自有提交；ahead 最大 45。
- `#48` 只有 rejoin 修，DNS 仍硬编码：`55ceff2` 文件列表 = `WifiProvisioning.java` 1 个文件，不 touch `development_network.rs`；`development_network.rs:29-33` 仍 `1.1.1.1/8.8.8.8` ✅。
- `#65` 是 IME 逐字同因：正文含 `showSoftInput` / `PHASE_IME_ON_SHOW_SOFT_INPUT_TRUE` / `0.1.0-49 and 0.1.0-51`；52 修复 ✅。
- 越界：`gate.sh --lane d` 只要求本文件 ≥2000 B；本轮只新增本文件 ✅。

## 10. 父指令补：每个数字 → 命令 / 未核原因

> 2 分钟补记；只读 GET；本轮仍 0 外发。命令都在 `/tmp` 结果上跑过，数据已删。

| 数字 | 命令（复跑即可） | 状态 |
|---|---|---|
| **83 总数** | `gh api "search/issues?q=repo:denialwm/droidloom+is:issue" --jq .total_count` | 实测 = 83 ✅ |
| **31 open / 52 closed** | `gh api "repos/denialwm/droidloom/issues?state=all&per_page=100" --paginate \| jq '[.[]\|select(.state=="open")]\|length'` / `select(.state=="closed")` | 实测 31 / 52 ✅ |
| **21 条 11-27 后新建** | 同上一份 JSON：`jq '[.[]\|select(.created_at>="2026-11-27T03:48Z")]\|length'` | 实测 21 ✅ |
| **13 new open / 8 new closed** | 同上加 `state` 条件 | 实测 13 / 8 ✅ |
| **23 closed since 11-27** | 同上：`select(.state=="closed" and .closed_at>="2026-11-27")` | 实测 23 ✅ |
| **14 条零评论** | 同上：`select(.state=="open" and .comments==0)` | 实测 14 ✅ |
| **10 簇 / 簇和 31** | 簇 = **未核**：内容级聚类必须人工读 31 条正文，GitHub API 无「簇」字段；31 的原始数由上面的 `issues?state=all` 给出。原因 = **不是取不到原始条目，而是取不到机器可复现的聚类判读**。 | 未核（人工） + 31 命令可复跑 |
| **38 fork 总数** | `gh api "repos/denialwm/droidloom/forks?per_page=100&sort=newest" --jq length` | 实测 38 ✅ |
| **9 个新 fork（11-27 后）** | 同上：`jq '[.[]\|select(.created_at>="2026-11-27")]\|length'` | 实测 9 ✅ |
| **3 个同日 push** | 同上：`jq '[.[]\|select(.pushed_at\|startswith("2026-12-03"))]\|length'` | 实测 3 ✅ |
| **15 个有自有提交 / 11 default ahead** | 逐 fork：`for f in $(…/forks \| jq -r '.[].full_name'); do gh api "repos/denialwm/droidloom/compare/main...$f:main" --jq '[.ahead_by,.behind_by]'; done` | 实测 15 / 11 ✅ |
| **4 个只在支线有码** | 上一条把 `main` 换成各 fork 的 `default_branch`；输出 `ahead_by>0` 但默认分支 0 = 4（oodzchen、FFT-infra、xiaquwan1001、bit-shift-io） | 实测 4 ✅ |
| **EvilBorsch 43 / 98；Reixo0 45 / 185；oodzchen 34 / 104；FFT 24 / 25** | `gh api "repos/denialwm/droidloom/compare/main...EvilBorsch:droidloom:eb/main" --jq '[.ahead_by,.behind_by]'`；其余同式替换 fork/branch | 实测 ✅ |
| **#48 fix 55ceff2 进 57** | `gh api repos/denialwm/droidloom/commits/55ceff2 --jq '.commit.message'` | 实测 ✅ |
| **#65 fix 52 / b30e8d8** | `gh api repos/denialwm/droidloom/issues/65 --jq '{state,closed_at,comments}'` + `/commits/b30e8d8` | 实测 ✅ |
| **#79 是否由 57 修** | `gh api repos/denialwm/droidloom/issues/79 --jq '{state,closed_at,updated_at}'` | **未核**：issue 仍 open、0 closed_at；bot 只说收了 patch 进 57，不能证明 57 资产已发布且已关闭。原因 = 无 independent runtime/API 证据，等 A1 设备复测。 |
| **#83 是否由 57 修** | `gh api repos/denialwm/droidloom/issues/83 --jq '{state,comments,labels}'` | **未核**：12-01 才开、0 评论、0 label；没有 fix commit，不把它当「57 已修」。原因 = 上游没给修法与复现，不能凭形态推断。 |
| **我方 D1/D2/D3 在 57 上是否真修好** | `droidloomctl --version` + `adb shell dumpsys wifi`；`adb shell dumpsys input_method`；`adb shell dumpsys activity activities` | **未核（无设备）**：本轮 0 设备操作，拿不到 57 的现场日志；原因 = 硬禁设备写且 8 分钟收敛，不在无证据时判「真修好」。 |
| **gate lane d** | `bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh --lane d` | 实测 rc=0（41667 B ≥ 2000 B，含 forks 现查）✅ |
