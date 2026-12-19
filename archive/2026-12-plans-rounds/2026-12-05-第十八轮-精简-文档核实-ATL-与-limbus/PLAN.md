# PLAN: 2026-12-05 第十八轮 — 仓库精简 + 文档核实 + ATL 真墙② + limbus 反作弊启动

> 骨架 = `scripts/round-new.sh`（split 形态，lane a–d）。账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`。
> 用户本轮原话：「规划任务并派发。至少派发仓库精简、文档核实、atl线推进、limbus反作弊启动调查这四个」。
> 常设授权（`AGENTS.md` 2026-12-05 节）覆盖：备料 / 编译 / 上机 / 简洁草案 / 可复现 / diff+回滚，不逐次请示；
> **仍保留两闸**：真正外发内核补丁/信件前 `send-approval.sh --request`；写设备槽位走 `device-lock.sh` + 显式回滚。本轮**无任何外发动作**。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `87b33c9546`（「收尾：patchwork 复核 + D14 结项」），worktree clean | `git log --oneline -1` / `git status --short` |
| 体量 | 仓 53 GB（`du -sh .`）：`out/` 18 GB、`backup/` 23 GB、`runs/` 493 MB、`SESSIONS/archive` 127 MB | `du -sh out backup runs SESSIONS/archive` |
| 磁盘 | `/home` 937G 用 693G（78%），可用 197G | `df -h /home` |
| 精简台账 | `lean-audit-20261203.md` 已出 A–E 表；**收尾顺序步 1（runs 两 lane 492 MB + SESSIONS/archive 127 MB 出仓）零 md 断链**尚未执行 | `.pi/plans/lean-audit-20261203.md` §收尾顺序 |
| 文档体检 | `docs-health --brief` = **1 FAIL**（`y700-elden/AGENTS.md` 11 KB > 10 KB），177 文档 / 15 项目 | `~/.pi/agent/bin/docs-health --brief` |
| ATL 现态 | P0/P1/P2 全绿；真墙①（OpenSLES）shim 档跨过、矩阵 4/4；**真墙② = GLES/SurfaceView 无 EGL surface（`gles3jni` 仍 `3-native gl`）未动** | `reports/atl-opensles-20261205.md` / `archive/20261219-reports-old/t105-atl-p1-20261204.md` |
| limbus 现态 | T57：`Root_Detection=1`/`20059`；SELinux 与 mounts 文本两类假说**已否证**；剩余候选 = ① bionic 属性面（共享内存，syscall 不可见）② `/proc/self/maps` 品牌串 ③ popen 子进程 / A 类文件内容 | `TASKS/next/T57.md` / `archive/20261219-reports-old/t57-r1-mounts-20261130.md` |
| 设备 | 在线 Linux（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）；adb 侧仅有 P40pro（他人机，禁写） | `scripts/device-ctl who` |
| 资源 | 28 核 load 0.55，内存可申请 18231 MB，托管会话 0 | `pi-load --brief` |

判断：4 lane **全部可按常设授权自主推进**；只有 lane d 用设备（整笔持锁、只读）。

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-dsf2` | 移出件 `runs/laneBootAnalyze`、`runs/laneDeviceV3`、`SESSIONS/archive/`、`.pi/plans/` 孤儿、`out/*.img`（仅经 `out-archive.py --apply`）；新件 `versions/trim-20261205.tsv`、`reports/trim-20261205.md`、`scripts/trim-20261205-rollback.sh`；改 `PITFALLS/README.md`（只修死链一行）、`reports/README.md`（只经生成器） | `bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane a` | 无 | 无（磁盘 IO） |
| b | researcher | `custom.ustc-pool/ustc-glm` | 只读；新件 `reports/doc-verify-20261205.md`（可选 `reports/artifacts/doc-verify-20261205/`） | `... --lane b` | 无 | 无 |
| c | worker | `custom.ustc-pool/ustc-dsf2` | `scripts/atl-gles-surface.sh`(新)、`scripts/atl-sandbox.sh`(可改)、`scripts/atl-run.sh`(可改)、`patches-userland/atl-20261205/`(新增文件)、`out/atl-t108-20261205/`、`reports/atl-gles-surface-20261205.md` | `... --lane c` | 无 | vscreen `lob-remake`（独占） |
| d | researcher | `custom.ustc-pool/ustc-glm` | 只读；新件 `reports/limbus-t57-next-20261205.md`、`out/limbus-t57-20261205/` | `... --lane d` | 无（先取设备锁） | 设备锁 `scripts/device-job.sh`（整笔） |
| P（父代理） | 收口 | — | `TASKS/**`、`INDEX.md`、`PROGRESS.md`、`.pi/pending/ledger.jsonl`、git commit | `bash scripts/close-txn.sh` | a–d | — |

## 2. 各 lane 判据要点

### a — 仓库精简（只做「删/合并/下沉/冻结」，不做重构）

1. **步 1（必做，收益最大）**：`runs/laneBootAnalyze`（266 MB）+ `runs/laneDeviceV3`（226 MB）+ `SESSIONS/archive/`（127 MB）**移出仓**到 `~/elden-cache/trim/20261205/` 下保持相对路径；三者均被 `.gitignore` 覆盖（`/runs/`、`/SESSIONS/archive/`）⇒ 移动不动 git；**禁止删除**，附 `MANIFEST.tsv`（相对路径 / 字节 / sha256 / 原始 mtime）。
2. **步 4（低风险）**：`.pi/plans/` 无入站引用孤儿（口径按 lean-audit D 表反查命令**现算**，不照抄 40 件）→ 同法移出 + 名单进 MANIFEST；`PITFALLS/README.md` 的 `%20` 死链改真名。
3. **`out/*.img` 只走 `scripts/out-archive.py`**：先 dry-run 出清单，再 `--apply --date 20261205`；**前置/后置断言**：`python3 scripts/vk-identity.py --all` 的新鲜度读数前后**一致**（基线已实测 = `C 2` = 源树不在盘的降级比对，不是漂移；**不要追 C=0**）且**不重定向输出**；`bash scripts/check-doctor.sh` 不得新增 FAIL（§5d）。
4. **硬线**：`scripts/check-doc-assets.sh`、`scripts/check-progress-counts.sh`、`~/.pi/agent/bin/docs-health --brief` 三条前后对比**不得变差**（docs-health FAIL 数不得变 ≥2）；`reports/README.md` 只用 `scripts/reports-index.py` 生成，不手改；出 `scripts/trim-20261205-rollback.sh`（逐条 mv 回原位，幂等）。
5. 报告 `reports/trim-20261205.md` 必须带：每条动作前/后 `du -sh` 读数、门三条 rc、回滚命令、以及「没做什么/为什么」（例如 `TASKS/sessions/` 350 件孤儿本轮不动，留父代理裁定）。

### b — 文档核实（只出清单，不改任何文档）

六项，每项都要 file:line + 可复现命令，**不许给「大致」「应该」**：

1. `docs-health` 唯一 FAIL（`AGENTS.md` 11 KB > 10 KB）：给**具体**下沉方案（哪些行 → 移到 `rules/*.md` 或 `.pi/AGENT-OPS.md`，改后预估字节），父代理裁定后由父代理执行。
2. **最近 3 轮会话 vs 文档**：`scripts/recent-sessions.sh 3` + 各 `sessions/` 最新件，找「会话里做了 / 文档没写」与「文档写了 / 会话推翻」两类偏差（`AGENTS.md` §0 开工三件事口径）。
3. **SSOT 死链现查**：对 `INDEX.md`/`reports/README.md`/`TASKS/README.md`/`SESSIONS/README.md`/`PITFALLS/README.md`/`PROGRESS.md`/`REPOS.md` 的反引号路径做存在性检查，**只报真死链**（排除 `…`、`##`、`file:line` 书写形式）。
4. **数字对账**：`scripts/check-progress-counts.sh --selftest` rc、TASKS §0 表 vs G1/G2 行内标记、INDEX §0 数字三处是否同源。
5. **超长行/重复段**：`INDEX.md` 行 82（5166 B 日期块）与 `PITFALLS/README.md` 索引正文重复（61.4 KB）给现算字节与行号，并标注「lean-audit 已登记 / 是否仍成立」。
6. **事实抽样一致性**：`T107`（ATL 真墙①）、`T57`（limbus 定因）、`G2 C9` 三处「TASKS 台账 / reports / INDEX §0」说法是否一致，不一致逐条列出以谁为准（时间序裁决）。

### c — ATL 线推进（真墙②：GLES/SurfaceView 呈现）

1. **目标**：`gles3jni` 从 `3-native gl`（GLThread 拿不到 EGL surface）前进到 `5-window`；或给出**定因级**结论（ATL 侧具体 `file:line` 的缺口 + 上游路径），不许停在「试了几种环境变量都不行」。
2. 允许方向（按代价排）：`ATL_DIRECT_EGL` + surfaceless EGL（`EGL_PLATFORM_SURFACELESS_MESA`）/ `GtkGraphicsOffload` / sway headless 下 `wl_drm`+gbm 后端；先在 `out/atl-t108-20261205/` 里做**最小可复现桩**（C 或脚本），再改 `scripts/atl-*.sh` 夹具。
3. **不回归**：矩阵 4 枚（`demo_app`/`gles3jni`/`sample_sdl2_app`/`ndk_sample_endless_tunnel`）逐枚读数入 tsv；`demo_app` 与 `tunnel` 必须仍 `ran_ok`。
4. **真库 OpenSLES 转正评估**（顺手，不阻塞主目标）：把 `~/.local/atl-opensles-20261205` 经 `cfg.d` 映射进沙箱（不装系统），读数是「SDL2 后端 64 条 GL 行」是否可归因剥离（`ANDROID_LOG_TAGS` 或后端选择）。
5. 硬线：GUI 一律 `vscreen exec lob-remake`，`scripts/atl-run.sh` 的 `:0` 隔离断言不得削弱；`~/.local/atl-20261204` 只读；不装系统包（需要则先报父代理）。
6. 报告 `reports/atl-gles-surface-20261205.md`：stages 原文、失败调用栈、改了什么（`git diff --stat`）、回滚。

### d — limbus 反作弊启动调查（只读取证 + 实验设计）

背景：`Root_Detection=1`/`20059`；SELinux、mounts 文本、`/data/adb`、模拟器检测、USB 调试、调试器 hook 均已否证；判定执行体 = app 内 `Thread-3`，判定窗口 = launch 后 ~80–130 ms。

1. **候选排序（给可测性打分，不预设结论）**：① bionic 属性面（`__system_property_find` 走共享内存，syscall 不可见）② `/proc/self/maps` 品牌串 ③ popen 子进程 / A 类文件内容。
2. **本轮只读取证三件**：
   - **属性面**：从 cell 内读 `/dev/__properties__` 原始区（`strings` + 偏移）与 `getprop` 全量，列出**含 `droidloom`/`aosp_cf`/`cuttlefish` 字样的键**，并说明 app 进程与 `getprop` 视图是否同源（是否同一 property area）。
   - **maps 面**：静态清点 cell 内 app 依赖链加载的 `.so` 中**含品牌串的库**（`grep -al droidloom`），给候选清单与「谁会进 maps」的判据；能抓到活进程 maps 就抓（`/proc/<pid>/maps`），抓不到就写明为什么。
   - **子进程面**：kprobe/`sched_process_fork`/`execve` 归因到 app pid（只读 tracing，debugfs 临时位），给出判定线程是否 fork/popen。
3. **实验设计**：出「单变量矩阵」草案（先只改 `ro.product.name` 一个键；前置门 = `resolve-activity` 能解析 launcher；判据 = `.hkr` `Root_Detection` 翻 0 ∧ 存活 > 60 s ∧ 阴性对照仍 kill），并把上次六键同改导致的 PackageManager 副作用（launcher 不可解析）作为**必须先修的前置门**写清。
4. 硬线：**零写盘**（除 debugfs 临时位，重启自然恢复）；`adb` 一律 `-s <serial>`，cell 入口走 `ssh elden`；不 `pm clear`/不重装/不写分区；设备锁 `scripts/device-job.sh` 整笔持锁并在报告里写明锁的时间窗。
5. 报告 `reports/limbus-t57-next-20261205.md`：每条读数带命令与原文摘录；「哪些候选被削弱/加强」逐条给判据；**明确下一步只做一条**（父代理裁定后执行）。

## 3. 不改动声明

- **外发零动作**：本轮不投补丁/信件/MR/issue（lane c 的 OpenSLES 上游缺口只记录，不投）。
- 设备：仅 lane d，整笔持锁、只读 + debugfs 临时位；不写槽位/分区；`adb`/`fastboot` 一律 `-s <serial>`。
- GUI：仅 lane c，`vscreen exec lob-remake`，禁 `:0`。
- 各 lane 不碰领域层 SSOT（`INDEX.md`/`TASKS/**`/`versions/*`/ledger）；lane a 例外仅限新件 `versions/trim-20261205.tsv` 与 `PITFALLS/README.md` 死链一行。
- 不做 `git commit`/`git push`（父代理收口统一提交）。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane a` + 抽查两条 MANIFEST 行 sha256 + 确认外部归档目录实存 + `du -sh` 自洽 | 退出码 + 关键数字 |
| b | 父代理 | 报告内每条 file:line 抽 5 条回查；`check-progress-counts.sh --selftest` 亲自重跑 | 退出码 + 关键数字 |
| c | 父代理 | 独立重跑 `gate.sh --lane c` + 矩阵 tsv 逐行核对 + 抽一枚 APK 亲自 `atl-run.sh` | 退出码 + 关键数字 |
| d | 父代理 | 独立重跑 `gate.sh --lane d` + 抽查 kprobe 原始日志 + cell `getprop` 读数复核 | 退出码 + 关键数字 |

**阴性对照（门必须会红）**：每条 lane gate 内置桩产物必红；lane a 另加「伪造 MANIFEST 行（路径不存在）必须判红」；lane c 另加「无 shim 时 tunnel 仍须 `native_symbol`（既有对照复跑）」；lane d 另加「报告里的属性键若在 cell `getprop` 里不存在必须判红」。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 13:2x | — | 四 lane 并行派发，四件均为用户点名任务 | 用户原话 |
| 2026-12-05 13:2x | a | 只做 lean-audit 步 1 + 步 4 + `out-archive.py`；`TASKS/sessions/` 孤儿与 `PITFALLS` 索引去正文留父代理裁定 | 与 doc 门耦合最重 |
| 2026-12-05 13:2x | c | 主目标 = 真墙② 定因/跨过，OpenSLES 真库只做评估 | T105 剩余两墙里 GLES 更靠前 |
| 2026-12-05 13:2x | d | 本轮只读 + 设计，不做任何 cell 改动 | 上次六键同改触发 PM 副作用，需先修前置门 |
| 2026-12-05 14:3x | a | **回滚 `SESSIONS/archive` 移出**（127 MB 留仓），改判据 A4/A5 | 移出后 `check-doctor` §41「归档索引↔磁盘」判红（依赖月桶 `SHA256SUMS`/`ROLLBACK.sh` 现场 + `/resume` 读该索引）；净出仓改记 491 MB |
| 2026-12-05 14:3x | a | 步 1 由父代理直接执行、lane a 原 worker 因 O(n²) 孤儿反查卡死被中断后重派收尾 worker | 26 min 零动作；改「先 mv 三件、孤儿反查单遍 + 5 min 时间盒」 |
| 2026-12-05 14:3x | b | 其「`docs/architecture.md` 死链」判**假阳性**（= 上游 droidloom 仓文档引用），不修 | `docs/` 不在本仓；INDEX:332/PITFALLS:427 原文带「架构 `docs/architecture.md:419`」语境 |
| 2026-12-05 14:3x | — | 期间外部提交 `c043a354e9`（AGENTS.md 下沉到 `.pi/AGENT-OPS.md` §7）**非本轮产物**，但正好消灭 lane b 的第①项 FAIL | `git log -1 c043a354e9`；docs-health 1→0 FAIL |

## 6. 收口读数（父代理，2026-12-05 14:2x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| gate | a/b/c/d 全 **rc=0**（父代理独立重跑） | `bash .pi/plans/<slug>/gate.sh --all` |
| 提交 | `e2edcc0683`（本轮主体）+ `87aa9f4d8e`/`6f675ce65f`（HISTORY 派生件） | `git log --oneline -3` |
| 远端 | github/main = origin/main = `6f675ce65f`（领先 0） | `git ls-remote --heads <remote> main` |
| check-doctor | **rc=0**（fail=0 / warn=18） | `bash scripts/close-txn.sh` |
| 计数门 | `check-progress-counts.sh --selftest` rc=0（G1 36/38 · G2 10/13 未变） | 同上 |
| docs-health | 0 FAIL / 180 文档 / 14 项目 | `~/.pi/agent/bin/docs-health --brief` |
| 工作区 | clean | `git status --short` |

**已知非收敛（不是本轮引入）**：`scripts/gen-history.sh --check` 在任何提交之后都恒「落后 1 条」——日档由 git log 生成，最后一条提交的自身行不可能被自己包含。收尾时跑到 `--fix` 就够，不要为它追加提交（本轮实测追逐会产生无限提交链，已止于 3 条）。
