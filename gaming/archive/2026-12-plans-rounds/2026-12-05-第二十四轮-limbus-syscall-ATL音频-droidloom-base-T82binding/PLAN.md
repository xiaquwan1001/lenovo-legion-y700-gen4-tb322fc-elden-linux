# PLAN: 2026-12-05 第二十四轮 — limbus 非属性通道（syscall 面）+ ATL 音频真出声 + droidloom base/61 差异取证 + T82 binding 分批修 + 常设两面

> 骨架 = `scripts/round-new.sh`（lane a–e）。账 = `.pi/plans/2026-12-05-第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding/`。
> 用户本轮需求原文：「我们规划任务并派发。邮件已经预约明早再发」。
> **本轮零外发**：Linux 上游仍在发信频率政策（`TASKS/UPSTREAM.md` §发信频率政策，2026-12-02 用户裁决）。
> **明早 08:00 已有 pi-auto 预约**（`sch-20261205-236ac9` = 上游 ping 重发备料）⇒ 本轮**不碰**该主题，避免双做。

## 0. 开工实测（父代理，2026-12-05 20:1x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `fc3645a0e8`，worktree clean，`HEAD`=`origin/main`=`github/main` | `git log --oneline -1`、`git status --short` |
| 上一轮 | 第二十三轮 4 lane gate a–d 全 rc=0；doctor FAIL=0 / WARN=18（全 C 类） | `.pi/plans/2026-12-05-第二十三轮-…/STATUS.md` |
| 设备 | 在线 Linux；cell `Android is ready`（release **55**）；`systemctl --failed` 空；设备锁 **free**；adb 侧仅 `MDX5T20730009849`（P40pro 他人机，禁碰） | `scripts/device-ctl who`、`scripts/device-lock.sh --status` |
| 上游 | 落点审计 10 项 = 还在 8 / 投错 1 / 已被做掉 1 / 转移 0；12-09 四项未进树 | `reports/upstream-target-audit-20261205.md` |
| 候选来源 | `TASKS/next/T57.md`（剩余面 R5）、`TASKS/next/T105.md`（能力面行 5 = 🔴 silent）、`TASKS/next/T82.md`（binding 台账）、`TASKS/dim/D24.md`（droidloom 常设）。**T91 已结项（2026-12-02 已清理）⇒ 不进本轮** | 各文件尾节 |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-dsf2` | `reports/limbus-syscall-r24-20261205.md`、`out/limbus-syscall-r24-20261205/` | `gate.sh --lane a` | **唯一设备窗**（整笔持锁，`LOCK_WAIT=1800`） |
| b | worker | `custom.ustc-pool/ustc-glm` | `scripts/atl-opensles-shim.sh`（唯一允许改的既有脚本）、`out/atl-audio-r24-20261205/`、`reports/atl-audio-r24-20261205.md`、`patches-userland/atl-opensles-audio-20261205/` | `gate.sh --lane b` | vscreen `lob-remake`（宿主，无设备） |
| c | researcher | `custom.ustc-pool/ustc-glm` | `reports/droidloom-61-base-diff-20261205.md`、`out/droidloom-61-base-diff-20261205/` | `gate.sh --lane c` | 无（只读主机；需设备只读时等 lane a marker） |
| d | worker | `custom.ustc-pool/ustc-dsf2` | `patches/upstream/binding-fixes-r24-20261205/`、`reports/t82-binding-batch-r24-20261205.md`、`out/t82-binding-r24-20261205/` | `gate.sh --lane d` | 无（宿主编译/校验重） |
| e | researcher | `custom.ustc-pool/ustc-dsf2` | `reports/d10-monitor-20261205-e.md`、`reports/bot-review-sweep-20261205-r24-c.md`、`out/d10-r24-20261205/` | `gate.sh --lane e` | 无（只读） |
| f | worker | `custom.ustc-pool/ustc-dsf2` | `scripts/mailctl.py`（唯一允许改的既有脚本）、`reports/mailctl-search-fix-20261205.md` | `gate.sh --lane f` | 无（只读 IMAP） |

**设备串行协议**：本轮只有 a 动设备；a 收尾**必须** `touch /tmp/elden-r24-laneA.done`（c 若需设备只读查询，先等该 marker，最长 60 min，等不到写 SKIP）。

## 2. 各 lane 判据要点

### a — limbus「非属性通道 / syscall 面」只读取证（T57 §4 R5）
1. 目标：判定线程（上轮 uprobe 抓到的 `Thread-3`，每代固定读 6 个 `ro.*` + 7 个非 ro 键）在启动窗口内**实际下发的 syscall 集**，与 AppSealing 静态清单点名的通道（`/proc/self/maps` open/read、`/system/build.prop`、`ptrace`、`inotify`）对照。
2. 手法（只读零改动）：ftrace `sys_enter`（必要时只挂判定线程 tid）抓 app 主进程与 fork 子进程的 syscall 名/参数（path 类参数尽量抓），原始件落 `out/limbus-syscall-r24-20261205/`；用完 `tracing_on=0` + 清 filter/kprobe，给 `TRACE_CLEANED` 证据。
3. 判据（四态之一，逐条指回命令输出）：**「未观测通道命中」**（列出静态清单点名但属性面覆盖不到的 syscall，给计数）/ **「只有属性通道」**（syscall 集与属性读一一对应）/ **「不可判定」**（写明缺什么）/ **「方法无效」**（阴性对照失败）。
4. 阴性对照：对**同窗口内无关进程**（如 `phoc`）抓同一 filter ⇒ 必须为空/明显不同；否则判「方法无效」。
5. 硬线：设备锁整窗、零分区零槽位、`ssh root@192.168.7.1` / `adb -s 10.177.0.2:5555`、`MDX5T…` 禁碰、设备侧脚本 POSIX sh + `ps -eo comm | grep -cx`、外部命令 `timeout -k`；收尾 `touch /tmp/elden-r24-laneA.done` + 释放锁。

### b — ATL 音频「真出声」（T105 能力面行 5 / T107 余项）
1. 现状：shim `slCreateEngine` 恒返回 `SL_RESULT_FEATURE_UNSUPPORTED`(12) ⇒ `atl-audio-probe.sh` 机判 `silent`（RMS=0）。
2. 做法：在 `scripts/atl-opensles-shim.sh` 里补最小实现 —— `slCreateEngine` 成功、`CreateOutputMix`/`CreateAudioPlayer` 可用、`Enqueue`/`Play` 把 PCM **真写到宿主输出**（ALSA `default` 或 PipeWire 原生；二选一并在报告写依据）；仍只经 `atl-sandbox.sh --opensles` 挂载（不 install 系统、不写 ATL 基线前缀）。
3. 判据：`scripts/atl-audio-probe.sh`（阈值不改）在沙箱内跑 `ndk_sample_endless_tunnel`，三态必须是 **`audible`（rc=0）**；附 RMS/峰值/非静音帧比表 + wav md5 + 时长。
4. 不回归：`scripts/atl-opensles-shim.sh --self-test` 仍 PASS；无 shim 对照仍 `silent`/`native_symbol`；默认档矩阵至少 `demo_app` + `tunnel` 两枚不回归。
5. 硬线：GUI 只 `vscreen exec lob-remake`，**禁 `:0`**；`~/.local/atl-*` 基线前缀只读；`timeout -k`；不 git commit/push；零外发。

### c — droidloom「61 装得上但 property service 不响应」差异面取证（D24 / G2 C12）
1. 目标：把上游「装包成功 + adb 在线但 `Android is ready` 永不出现、ctl 停 `waiting for Android's property service to respond`」的**包内可证差异**定位出来 —— 为「继续投/换 base/回帖 #67」供料，不预设结论。
2. 手法（只读）：取 `v0.1.0-61` 发布包与 aarch64 base `0.1.0-49`，与**在机可用的 55 组合**做三路比对：① 文件清单/大小/sha（尤其 `system/bin/init*`、`libpropertyinfoparser*`、`property_contexts`、`selinux`、`build.prop`、apex）；② 启动链（init → property_service → apexd → zygote）里哪一环二进制度与 55 不同；③ 上游 `#67`/release notes 对 base/60/61 的原话。
3. 判据（四态之一）：**「差异面定位到 X（文件 + sha/大小 + 依据）」** / **「无包内差异 ⇒ 需真机读数（给最小读数清单）」** / **「不可判定（缺包/缺权限）」** / **「已被上游修（给 release/commit）」**。
4. 硬线：只读（不写设备、不装包、不回帖）；设备只读查询须等 lane a marker；不碰 `TASKS/**`。

### d — T82 UAPI binding 台账「分批修」第一刀（上游化路径）
1. 目标：从 `TASKS/next/T82.md` 的 45 行台账里挑**不改语义**的一批（≥5 条，优先能机判的），逐条出 patch + 前后对照。
2. 判据：① 每枚 hunk 原文落 `patches/upstream/binding-fixes-r24-20261205/`（含 `BASELINE.tsv`）；② 每枚补丁应用后 `dt_binding_check`/`dt-validate` **新增诊断 = 0**，且补丁前至少 1 条真实诊断（否则不算「修」）；③ `checkpatch.pl --strict` 0 error；④ 台账更新建议写报告 §台账。
3. 阴性对照：门必须能红 —— 一条故意写坏的 yaml 跑同一校验必须报错。
4. 硬线：不改 `TASKS/**`；`timeout -k`；零外发。

### e — 常设两面：D10 通信跟踪 + 机器人评审全扫（只读）
1. D10：窗 ≥1 h；三箱（INBOX/Junk/Sent）UID 法与增量、GitLab/GitHub 对象人类增量、patchwork 在飞系列状态；IMAP keyring 锁 ⇒ 写 **SKIP（不是绿）**。
2. bot 全扫：`--self-test` + 全扫，报 `rc` / 目标数 / 未核 / 未处理；与上一轮（未处理 0 / key-migration 114 key）比差。
3. 判据：两份报告存在 + 每面 ≥2 条命令读数；增量差 0 与非 0 都如实；**不回复、不推 patchwork state、零外发**。
4. 硬线：只读；`timeout -k`；GitLab API 走 `--noproxy '*'`（PITFALLS）。

## 3. 不改动声明

- 各 lane 不碰领域层 SSOT（`INDEX.md` / `TASKS/**` / `DEVICE/**` / `PITFALLS/**`）；父代理收口时同步。
- 设备动作只有 lane a（串行、整笔锁、零写盘）；其它 lane 不得 ssh/adb 写设备。
- 外发（补丁/信件/MR 评论/patchwork state）**一律不做**。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理（L0 四锚点：越界 diff / gate 退出码 / 产物+哈希 / 抽样） | 独立重跑 `gate.sh --lane a` + 抽 2 条 syscall 读数回查原始 trace 件 | rc + syscall 表行数 + 阴性对照读数 |
| b | 父代理 + 独立复核 | 重跑 `gate.sh --lane b` + 抽 `--self-test` + 亲跑一次 `atl-audio-probe.sh` | rc + RMS/峰值 + 三态 |
| c | 父代理 | 重跑 gate + 抽 2 个 sha/大小回查包 | rc + 差异面条数 |
| d | 父代理 | 重跑 gate + 抽 2 枚补丁 `git apply --check` + 亲跑校验器 | rc + 0E 计数 |
| e | 父代理 | 重跑 gate + 抽 2 条读数现查 | rc + 增量数字 |

**阴性对照（门必须会红）**：a 的无关进程对照；b 的无 shim 对照；c 的「无差异」分支要能落 SKIP（不得假绿）；d 的坏 yaml；e 的 `--self-test` 含 NEG。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 20:1x | — | 骨架生成 | `scripts/round-new.sh` |
| 2026-12-05 20:1x | — | 只派一个设备窗（a） | 设备串行；其余候选（T91 已结项、T90/D13 需用户按键）均不需设备 |
| 2026-12-05 20:5x | d | 裁决 **A + 三条收窄**：① lint 规则只能来自 dtschema/checkpatch 自带约束 + 阳性/阴性双对照；② 产物改 `patches/local/binding-desc-r24-20261205/`，声明「不进上游，只证不回归」；③ 不硬凑 5 枚，主产物改「45 行台账可修性重分档表」（`out/t82-binding-r24-20261205/ledger-triage.tsv` ≥40 行）；报告必须原话写「这批不消 run C 诊断」 | 子代理实测：dtschema 2026.9 对 property description 非强制、run A 板级仅 1 条根 compatible 诊断 ⇒ 原「补丁前必有 1 条真实诊断」对 description-only 不成立；B（真消 run C 诊断）需改上游 binding 且与 0001–0004/在飞系列重复，本轮无写树 |
| 2026-12-05 21:0x | f | **追加 lane f**：修 `scripts/mailctl.py` 的 IMAP SEARCH 语法真 bug（`OR` 二元运算符缺操作数 ⇒ 单/多关键词搜索全 BAD） | 用户指令「真 bug（工具缺陷）派子代理修」+ 父代理实测 traceback（`SEARCH command error: BAD [b'Parse command error']`） |
