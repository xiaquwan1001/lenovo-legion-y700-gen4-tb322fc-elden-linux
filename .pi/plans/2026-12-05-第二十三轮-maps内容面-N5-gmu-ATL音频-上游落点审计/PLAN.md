# PLAN: 2026-12-05 第二十三轮 — limbus maps 内容面 + N5 gmu 取证 + ATL 音频出声判据 + **上游落点审计（为 12-09 ping 前置）**

> 骨架 = `scripts/round-new.sh`（lane a–d）。账 = `.pi/plans/2026-12-05-第二十三轮-maps内容面-N5-gmu-ATL音频-上游落点审计/`。
> 用户本轮需求原文：①「可以派下一轮」②「ping 我们先派一个子代理看看目标上游到底还在不在、有没有投错或者转移，然后明天再考虑重发」。
> **本轮零外发**：Linux 上游仍在发信频率政策下（`TASKS/UPSTREAM.md` §发信频率政策，2026-12-02 用户裁决）；本轮的 lane d 只做**落点审计**，为明日重发决策供料，**不发送、不回复、不推 patchwork state**。

## 0. 开工实测（父代理，2026-12-05 19:2x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `d92a2bb395`，worktree clean，`HEAD`=`origin/main`=`github/main` | `git log --oneline -1`、`git status --short` |
| 上一轮 | 第二十二轮四 lane gate a–d 全 rc=0；doctor FAIL=0 / WARN=18（全 C 类） | `.pi/plans/2026-12-05-第二十二轮-.../STATUS.md` §4 |
| 设备 | 在线 Linux；cell `Android is ready`（**release 55**）；`systemctl --failed` 空；设备锁 **free**；adb 两台非本机（`MDX5T…` 禁碰） | `scripts/device-ctl who`、`scripts/device-lock.sh --status` |
| 网关 | 上一轮两次 `litellm.APIConnectionError`（lane b/d 首跑各一次，重派/父代理收口） | 本文件 §5 裁定 |
| 上游状态 | 12-09 四项（A2/P3/pas dtbfw/camss）未进树；真进 torvalds 0 / next 1 系列 3 枚 | `reports/upstream-status-20261205.md`、`reports/upstream-recheck-20261205.md` |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-glm` | `out/limbus-maps-r23-20261205/`、`reports/limbus-maps-content-20261205.md` | `gate.sh --lane a` | **设备第一窗**（整笔持锁，`LOCK_WAIT=1800`） |
| b | worker | `custom.ustc-pool/ustc-dsf2` | `out/n5-gmu-20261205/`、`reports/n5-gmu-dt-20261205.md` | `gate.sh --lane b` | **设备第二窗**（等 marker 后持锁，`LOCK_WAIT=5400`） |
| c | worker | `custom.ustc-pool/ustc-glm` | `out/atl-audio-r23-20261205/`、`reports/atl-audio-r23-20261205.md`、`scripts/atl-audio-probe.sh`(新) | `gate.sh --lane c` | vscreen `lob-remake`（宿主，无设备） |
| d | researcher | `custom.ustc-pool/ustc-dsf2` | 只读；`reports/upstream-target-audit-20261205.md`、`out/upstream-targets-20261205/` | `gate.sh --lane d` | 无 |
| P | 收口 | — | SSOT + commit/push | `close-txn.sh` | — |

**设备串行协议**：a 先跑；a 无论成败收尾必须 `touch /tmp/elden-r23-laneA.done`。b 动设备前必须先等到该 marker
（`timeout -k 5 10800 sh -c 'while [ ! -e /tmp/elden-r23-laneA.done ]; do sleep 20; done'`），等不到 → 只交主机侧件 + 写 SKIP。
理由：a 会重启/launch app 并抓 maps，b 需要干净基线（GPU/DT 读数），互不污染。

## 2. 各 lane 判据要点

### a — limbus `/proc/self/maps` 内容面（T57 §4 R2，零改动只读取证）
1. 只读：launch limbus → 在判定窗口（+0.1 s 起、SIGALRM +3.13 s 前）抓 **app 主进程与 fork 子进程**的 `/proc/<pid>/maps` **全文**（不只 grep 计数），以及 `/proc/<pid>/smaps` 的路径集合。
2. 对账三面：① 上一轮 uprobe 属性读集（`out/limbus-howto-20261205/uprobe-props.txt`）② 静态检测清单（`appsealing-strings.txt` 里的 `/proc/self/maps`、`/system/build.prop`、`ptrace`）③ 本轮 maps 全文里的**可疑条目**（droidloom 名、宿主路径、`/system/xbin`、非常见 mount）。
3. 判据：给「maps 内容是否是判据」的**判定或明确不可判定**（依据 = maps 里是否有 AppSealing 静态清单点名的路径/是否有 brand 泄漏 + 是否与既有 R1 mounts 阴性结论并行）；**不得**用「maps 干净」直接推断「不是判据」——必须写明推理边界（它在读取时可能只看 mount 属性而非路径文本）。
4. 若发现**可在零改动下验证的候选**（例如某个 maps 路径必然出现且可单变量脱敏），允许做**一次**单变量实测（前置门 `resolve-activity`；判据 `.hkr Root_Detection` ∧ kill 计数 ∧ 存活秒；阴性对照；回滚）。不做则明确写「本轮只读」。
5. 硬线：设备锁整窗、零分区零槽位、`adb -s 10.177.0.2:5555`、`MDX5T…` 禁碰、`ps -eo comm | grep -cx`、外部命令 `timeout -k`；**收尾 `touch /tmp/elden-r23-laneA.done`**。

### b — N5 `gmu@3d37000` 节点形态取证（台账 N5，零外发）
1. 目标：判「本板 DT 用 vendor 地址（0x68000 一侧）而上游 `sm8750.dtsi` 用 0x6c000」是**DT 差异**还是**驱动 quirk**；取证前不进 DT 系列。
2. 手法（只读 + 一次零写盘对照，不许改日常线 DT）：① 现查在机 DT 里 gmu 节点 reg/clock/opp 表全文；② 上游 `sm8750.dtsi` gmu 节点与 `a8xx_catalog.c` chip id/5 档 speedbin 对照；③ 若可行：用 `fastboot boot` 零写盘跑一枚**只改 gmu reg 的上游同形 DTB**，读 GPU 频率表/`devfreq` 档位与 `dmesg`（是否 probe 成功、是否 OOB/超时）；不可行则给「需上机」的显式 SKIP 与命令清单。
3. 判据：四态之一 —— 「DT 差异（reg 正确应为 0x6c000，证据=…）」「vendor 地址正确（上游节点另有含义，证据=…）」「驱动 quirk（同 DT 两驱动行为不同，证据=…）」「不可判定（缺什么）」。**每条都要能指回命令输出**。
4. 硬线：同 a（设备锁/marker/`adb -s`/零写盘；`fastboot boot` 属零写盘但需 `device-ctl` 口径）；不动 `TASKS/**`。

### c — ATL 音频「出声」判据（T105 能力面 #5，宿主侧）
1. 现状：OpenSLES thin shim 已让 tunnel 链接通过，但**出声未验**（「无声也 ran_ok」不可区分）。本轮把「出声」变成机判。
2. 做法：`scripts/atl-audio-probe.sh`（新）——在 `vscreen exec lob-remake` 里跑带音频的基准 APK，同时宿主侧 `pw-record`（或 `parec`）采集 10 s，计算 RMS/峰值；判据三态：`audible`（RMS ≥ 阈值且非纯静音）/`silent`（窗口出但没有可测音频）/`no-audio-graph`（宿主无 sink 或采集失败 ⇒ 环境问题，退出码 2）。
3. 判据与证据：脚本要 `bash -n` + `--help` rc=0 + **自检**（内置「人工造一段静音 ⇒ `silent`」的反例）；一次真跑结果落 `out/atl-audio-r23-20261205/`（wav 或原始 pcm md5 + 时长 + RMS 表）。
4. 硬线：GUI 只 `vscreen`，禁 `:0`；`~/.local/atl-*` 前缀只读；外部命令 `timeout -k`；不 git commit/push。

### d — **上游落点审计（明日 ping 决策供料）**
1. 覆盖对象：在飞/待发系列 ≥8 项 = A2 battmgr、P3 dpu gamma、`q6v5_pas` dtbfw（M1-U6，注意我方已撤回、撞车件由 Gopikrishna 在推）、camss v2、dwc3 v17、elden-dts v10-delta、G-E1 aw88461、G-E2 aw86937、G-E3 nt36536（v5）、M8 mdss v6。
2. 每项查五面、逐面给命令与读数：
   - **① 维护者树还在不在**：`curl -sSL -o /dev/null -w '%{http_code}' <维护者树 URL>/plain/<path>`（qcom/linux for-next、broonie/regulator、broonie/sound、sre/linux-power-supply、dmitry/linux-input、gregkh/usb、media_tree 等，按 `get_maintainer.pl` 现查）；
   - **② 投错没有**：`scripts/get_maintainer.pl`（或上游树内 `scripts/get_maintainer.pl`）现查该文件当前 maintainer + 应有列表；与我们实际投的 To/Cc 对照（SENT.md 里的收件人）；**列表存在性**用 lore 列表页 HTTP 状态（`https://lore.kernel.org/<list>/` 200/404）；
   - **③ 有没有转移**：文件是否已迁（`git log --follow` 式现查或上游树内 path 404 ⇒ 新路径）；subsystem 是否换树（MAINTAINERS 条目 T: 字段现查）；
   - **④ 有没有被别人做掉**：内容级 marker（三树 grep）+ lore/patchwork 同 hunk 在途件（关键词搜），若已有他人件 ⇒ 判「已被做掉」并给我方处置（撤/合流/放弃）；
   - **⑤ 明日重发的动作建议**：`重发 / 改投到 <list/tree> / 撤回 / 等 <人>`，一句话 + 依据。
3. 判据：每项必须落到四态之一 —— **「还在（落点正确，可 ping）」/「投错（给出正确落点）」/「转移（给新路径/新树）」/「已被做掉（给他人件 ID）」**；每项 ≥2 条命令读数；**只读**（不发信、不回复、不推 state）。
4. 硬线：`timeout -k` 全程；不改 `TASKS/**`、`patches/upstream/**`；输出件落 `out/upstream-targets-20261205/`。

## 3. 不改动声明

- 零外发（四 lane 全集）；lane d 只读上游 API/树/列表页。
- 设备只 a、b 两窗，串行见 §1；零分区零槽位写入（b 允许一次 `fastboot boot` 零写盘）；`MDX5T…` 禁碰。
- GUI 仅 lane c（`vscreen exec lob-remake`）；禁 `:0` 建窗。
- 各 lane 不碰 SSOT 主干，不 `git commit`/`git push`。

## 4. 复核安排（父代理收口时）

| lane | 复核（独立重跑 gate + 廉价锚点） |
|---|---|
| a | 亲核 maps 全文件里 3 条可疑路径；核 launch 时间戳与抓取时刻一致；核 marker 与锁窗 |
| b | 亲核 gmu 节点原文与上游对照各 1 处；核 `fastboot boot`（若用）无写盘证据 |
| c | 亲跑 `--help`/自检的静音反例；亲核 RMS 表与 wav 时长 |
| d | 抽 4 项回查（树 URL 状态码 + maintainer 现查 + 一条内容级 marker）；核「四态」没有含糊词 |

**阴性对照**：报告桩必红；a 若把「maps 干净」写成「不是判据」而无推理边界 ⇒ 判红；c 的静音反例必须能判 `silent`；d 若出现「大概/应该」式判定 ⇒ 判红（要求四态 + 命令）。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 19:2x | — | 4 lane：a/b 设备串行、c 宿主、d 只读审计 | 用户要「下一轮」+「先审 ping 目标是否还在/投错/转移」 |
| 19:2x | a | 只读为主，最多一次单变量 | 上一轮已把属性面打完；maps 面风险低但结论易过度推断 |
| 19:2x | b | 允许一次 `fastboot boot` 零写盘对照 | 只读读不出「DT 差异 vs 驱动 quirk」 |
| 19:2x | d | 五面（树/落点/转移/被做掉/建议），**不发信** | 用户：明天再考虑重发 |
