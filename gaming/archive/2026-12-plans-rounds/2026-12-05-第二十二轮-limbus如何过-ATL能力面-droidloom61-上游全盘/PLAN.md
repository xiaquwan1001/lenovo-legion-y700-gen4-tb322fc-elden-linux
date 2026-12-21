# PLAN: 2026-12-05 第二十二轮 — limbus 反作弊「如何过」 + ATL 能力面补充 + droidloom 61 跟进测试 + 上游化全盘进度

> 骨架 = `scripts/round-new.sh`（lane a–d）。账 = `.pi/plans/2026-12-05-第二十二轮-limbus如何过-ATL能力面-droidloom61-上游全盘/`。
> 用户本轮需求原文（四条）：① limbus 反作弊校验如何通过；② ATL 转换层的能力面补充；③ droidloom 跟进上游并测试；④ 全盘上游化进度。
> 常设授权覆盖 备料/编译/上机/简洁草案/可复现/diff+回滚；**两闸仍在**：外发 `scripts/send-approval.sh`、写槽位/设备 `device-lock`。
> **本轮零外发**（发信频率政策生效中：`TASKS/UPSTREAM.md` §发信频率政策，2026-12-02 用户裁决）。

## 0. 开工实测（父代理，2026-12-05 18:1x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `3078b3e607`，worktree clean | `git log --oneline -1`、`git status --short` |
| 上一轮 | 第二十一轮 gate a–c 全 rc=0（父代理独立重跑）；补测提交 `3078b3e607` | `.pi/plans/2026-12-05-第二十一轮-.../` |
| 设备 | 在线 Linux（内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`）；cell `Android is ready`；设备锁 **free**；adb 两台均非本机（`MDX5T…` = P40pro 禁碰） | `scripts/device-ctl who`、`scripts/device-lock.sh --status` |
| 网关 | blue/4010 active、health 200、近 15 min 429=0 / 502=0 | `ustc-pool status` |
| 资源 | LOAD OK busy 8%、内存可申请 18863 MB、构建槽位 26 空闲 | `host-load --brief`、`build-slot avail` |
| limbus 基线 | 属性面 5 键全阴性；libbinder 内容面「不可用等长替换法测」（cell 起不来，已回滚）；mounts 面 R1 阴性；SELinux 不可达；maps 文本 0 命中 | `TASKS/next/T57.md` 尾三节、`reports/limbus-libbinder-surface-20261205.md` §6 |
| ATL 基线 | 默认档 5/5 `5-window ran_ok`（`native_window.c` 两 hunk）；残留 `0xd8` 已定因到 libunity swappy → bionic mutex | `reports/atl-default-arch-20261205.md`、`reports/atl-pthread-0xd8-20261205.md` |
| droidloom 基线 | 设备在 **release 55**（58/59 因就绪判据假阴性自动回滚）；上游最新 **`v0.1.0-62`**、aarch64 base 镜像仍停 `0.1.0-49`；就绪判据已改为 journal 主信号 + adb 备用 | `TASKS/dim/D24.md`、`archive/20261219-reports-old/droidloom-59-ready-probe-20261204.md`、`archive/20261219-reports-old/droidloom-61-62-rebase-20261204.md` |
| 上游 | 12-09 四项（A2/P3/pas/camss）到期动作：全部「按期 ping、不提前、不取消」；`archive/20261219-reports-old/upstream-status-20261125.md` 已 10 天未更新 | `reports/upstream-recheck-20261205.md` |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-glm` | `out/limbus-howto-20261205/`、`reports/limbus-appsealing-howto-20261205.md`、`patches-userland/droidloom-appsealing-identity-20261205/` | `gate.sh --lane a` | **设备第一窗**（整笔持锁，`LOCK_WAIT=1800`） |
| b | worker | `custom.ustc-pool/ustc-dsf2` | `out/atl-r22-20261205/`、`reports/atl-capability-r22-20261205.md`、`patches-userland/atl-20261205-r22/`、`scripts/atl-mutex-probe.sh`(新) | `gate.sh --lane b` | vscreen `lob-remake`（宿主，无设备） |
| c | worker | `custom.ustc-pool/ustc-glm` | `out/droidloom-61-r22/`、`reports/droidloom-61-device-20261205.md`、`scripts/droidloom-61-upgrade.sh`(新) | `gate.sh --lane c` | **设备第二窗**（等 marker 后持锁，`LOCK_WAIT=5400`） |
| d | researcher | `custom.ustc-pool/ustc-dsf2` | 只读；`reports/upstream-status-20261205.md`、`out/upstream-r22-20261205/` | `gate.sh --lane d` | 无 |
| P | 收口 | — | SSOT + commit/push | `close-txn.sh` | — |

**设备串行协议（硬线）**：a 与 c 都碰设备，**a 先跑**。a 无论成功失败，收尾必须
`touch /tmp/elden-r22-laneA.done` 并把锁窗写进报告；c 动设备前必须先等到该 marker
（`timeout -k 5 10800 sh -c 'while [ ! -e /tmp/elden-r22-laneA.done ]; do sleep 20; done'`），
未等到则只交主机侧件并写 SKIP，不得抢跑。理由 = droidloom 升级会把 cell 基线 55 → 61，污染 a 的 `.hkr` 基线。

## 2. 各 lane 判据要点

### a — limbus 反作弊「如何通过」（把判定依据从「猜键」变成「读出 AppSealing 实际读什么」）
1. **静态面（只读，先做）**：从设备只读拉取 `/home/xuqianhui1001/dl-apps/limbus/{base.apk,split_config.arm64_v8a.apk}`，定位 AppSealing 引擎库（已知 `lib/arm64-v8a/libcovault-appsec.so`，1 774 064 B）与 dex，用 `strings`/`readelf`/`objdump` 枚举**检测面字符串**：属性键（`ro.*`/`init.svc.*`）、路径（`su`、`magisk`、`/proc/self/maps`、`frida`）、root 判定词。产出「AppSealing 实际检测清单」表（字符串 + 库内偏移 + 判据）。**结论必须是清单，不是猜测。**
2. **动态面（设备窗，单次 launch）**：用 **uprobe**（`/sys/kernel/tracing/uprobe_events`，bionic `__system_property_find` / `__system_property_get` 在 app 进程 libc 内）抓「判定窗口内被读到的属性键名」——T57 遗留 bionic 属性面的唯一可观测口径（共享内存读看不到 syscall，但 uprobe 在函数入口）。用完 `TRACE_CLEANED` 写回，零写盘。
3. **对账**：静态清单 ∩ 动态读取集 ∩ 现有 getprop 值 ⇒ 出「**通过路线**」：每条给 `当前值 / 目标值 / 改哪里（`development.rs` 行号或 `identity.rs`）/ 预期判据 / 风险 / 回滚`。至少一条「本轮可验证」；若时间允许做一条单变量实测（前置门 `resolve-activity` → 改 → launch → `.hkr Root_Detection` ∧ kill 计数 ∧ 存活秒 → 阴性对照 → 回滚）。
4. **诚实口径**：未实测路线一律写「未验证」，不得声称「已可通过」；`.hkr` 只有 23 键、判据不落盘（T57 lane G）必须复述。
5. 硬线：零分区/零槽位写入、无 `pm clear`、无重装、`adb -s 10.177.0.2:5555`；`MDX5T…` 禁碰；进程查法 `ps -eo comm | grep -cx`；报告写锁窗 + 回滚 sha + marker。

### b — ATL 转换层能力面补充
1. **能力面矩阵（先出表，后动手）**：逐项「现状 / 判据命令 / 缺口 / 补法 / 成本」——至少覆盖：Vulkan WSI（已跨）、GLES/SurfaceView（已跨）、原生库 wrap（OpenSLES shim 已跨）、**pthread/mutex 面（`0xd8`）**、音频（AudioTrack / OpenSLES 播放链）、输入（`#74` 直投 InputFlinger 的 ATL 侧等效）、剪贴板/通知、MediaCodec 解码可见性、WebView、多进程、32 位。
2. **本轮落地一处真缺口**：修 `0xd8` 类崩溃——在 `src/bionic_translation` 的 `pthread_wrapper` 里对 `bionic_mutex_t *` 做**指针合法性/对齐自检**（非法即 `EINVAL`/受控报错，不再解引用），使 libunity swappy 空记录这类上游 bug 不炸进程。改动落 `patches-userland/atl-20261205-r22/`（`.patch` + README + 回滚方式），**不直接改基线前缀**（另建 `~/.local/atl-20261205-r22`）。
3. 判据：修后 `sample_unity_app` 默认档**不再 SIGSEGV、不再 `atl_rc=10` 提前退**（走满 60 s 或 `ran_ok`）；同前缀 5 枚矩阵仍全 `5-window ran_ok`；**阴性对照** = 不装补丁的旧前缀仍崩在 `0xd8`（A/B 各一次，命令与日志落盘）。
4. 硬线：GUI 只走 `vscreen exec lob-remake`，禁 `:0`；`~/.local/atl-20261204` 与 `atl-20261205-patched` 只读；外部命令一律 `timeout -k`。

### c — droidloom 跟进上游并测试（靶 = `v0.1.0-61`；现查若 62+ 含相关改动再改判并写明）
1. **上游增量**：`gh` 只读现查 release/tag（≥62）、我方相关 issue（`#48` `#58` `#67` `#74` `#75` `#79`）状态与最新人类回帖；给「哪一版值得上机」一句话判定（依据 = 与 55 的差异是否含我们缺的能力）。
2. **上机件**：`scripts/droidloom-61-upgrade.sh`（自 59 副本派生，沿用已修好的就绪判据：journal `Android is ready` 主信号 + ctl 备选 + adb 备用；`--check`/`--selftest` 必过；helper 004 判据必须保留——上游 55/61 的 helper 仍无我方 `/usr/sbin/runuser` 改动）。备份目录显式落 `/root/droidloom-backup-<rel>-<ts>`。
3. **上机判据（≥5 条，逐条 PASS/FAIL 落表）**：① `release` = 目标版；② cell ready；③ `adb -s 10.177.0.2:5555` device；④ `systemctl --failed` 空；⑤ `#79` 旋转（旋转后窗口重配，`xdg_toplevel` 计数不再 0）；⑥ `#48`/DNS（lease 是否含宿主 resolvers ⇒ 能否删本机 nft 表）；⑦ `#74` 复测（直投 InputFlinger / 落字）；⑧ 挂起态 `droidloomctl logs` 可读。
4. **失败即自动回滚并核实**（回滚后 cell ready + 在役三件 sha 回 55 值 + `systemctl --failed` 空）；不得停在坏版本。
5. 硬线：设备锁整窗、零分区/零槽位写入、`adb -s`、`MDX5T…` 禁碰；不 `pm clear`/不重装用户 app（升级换 runtime/image，先备份再动）。

### d — 全盘上游化进度（只读 + 现查数字）
1. 新建 **`reports/upstream-status-20261205.md`**（取代 `-20261125` 成「当前一页」）：M1–M12 + G-E1/E2/E3 + N2–N6 逐行「状态 / 最新代次 / 上次动作 / 谁欠 / 复启条件 / 指针」。
2. **数字现查**（每条给命令与读数，禁抄）：`patches/upstream/` 目录数与补丁数、已进 mainline/next 的系列数（逐系列树内 marker）、在飞系列数与静默天数（patchwork/lore API）、12-09 四项现态。
3. **政策面**：`TASKS/UPSTREAM.md` §发信频率政策（12-02 起 Linux 上游暂不发）对每项的影响逐条写「被挡 / 不受限」；12-09 到期动作在该政策下的处置（申请单可备、不发）。
4. **缺口台账**：N1–N6 逐条现状（N1=G-E3 已投到 v5、N2 已投 v3、N6 门已交付并有反样本），给「下一件最该做的」排序 + 理由。
5. 判据：每个数字都能在 `out/upstream-r22-20261205/` 找到对应命令输出件；**gate 会独立重算 `patches/upstream` 计数并与报告比对**（不符即红）。只读：不回复、不外发、不 push、不改 `TASKS/**`。

## 3. 不改动声明

- 零外发（四 lane 全集）；lane d 只读上游 API。
- 设备只 a、c 两窗，串行协议见 §1；两窗都零分区/零槽位写入。
- GUI 仅 lane b（`vscreen exec lob-remake`）；禁 `:0` 建窗。
- 各 lane 不碰 SSOT 主干（`TASKS/**`、`INDEX.md`、`AGENTS.md`），不 `git commit`/`git push`。

## 4. 复核安排（父代理收口时）

| lane | 复核（L0 只核廉价锚点 + 独立重跑 gate） |
|---|---|
| a | 独立重跑 gate；亲核 `libcovault` strings 抽 3 条真命中；亲核 uprobe 日志时间戳落在 launch 窗内；亲核 `.hkr` 现值与存活秒；核 marker 与锁窗 |
| b | 独立重跑 gate；亲看 patch（mutex 自检是否真改行为而非掩盖）；亲跑默认档 5 枚矩阵；亲核 A/B 两日志 |
| c | 独立重跑 gate；亲核 `release`、三件 sha、回滚证据；抽 1 条上游 issue 读数回查 |
| d | 独立重算 `patches/upstream` 两数字并比对；抽 3 条树内 marker 回查；核 12-09 四项 |

**阴性对照（必须会红）**：报告桩必红（gate 内置）；a 把「未验证路线写成已通过」必须被拦；b 「未装补丁仍崩」必须复现；c 「回滚不核实」判红；d 「数字与现算不符」判红。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 18:2x | — | 4 lane（a/b/d 并行起，c 排队等设备） | 用户四条需求各一 lane；设备是唯一串行资源 |
| 18:2x | a | 先静态（strings）后动态（uprobe），不再逐键猜 | 5 键单变量已全阴性、逐键 ≈10 min、判定依据不落盘 |
| 18:2x | a | 不重编 cell 镜像、不动 image | 2026-11-28 用户裁决（AOSP 侧改动出列）+ libbinder 面教训 |
| 18:2x | b | 修 `0xd8` 落 ATL 侧而非改 libunity | libunity 闭源；ATL 缺的正是「非法指针别炸进程」 |
| 18:2x | c | 靶 = 61（现查若 62+ 有相关改动再改判），不上 58/59 | D24 第三轮判定 + 59 就绪判据假阴性已修 |
| 18:2x | d | 只出报告不写 SSOT、不外发 | 发信频率政策 + L0 收口统一改台账 |
