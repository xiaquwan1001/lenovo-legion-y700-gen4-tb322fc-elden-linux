# PLAN: 2026-12-06 第二十八轮 — 仓库精简 / 通信两面核查 / ATL / droidloom / limbus / 自动化验收

> 需求原文（用户 2026-12-06）：「规划并派发任务，**排除外发邮件**。至少包括：仓库精简、邮件频率和收件人防重核查、
> 邮件投递目标复核、atl、droidloom、limbus 反作弊、自动化验收（触屏音频输入法等）建立与补完」。
> **外发 = 硬禁区**：本轮任何 lane 都不跑 `SEND.sh --send` / `send-approval --approve` / `mailctl` 发信路径、
> 不产生 `SENT.md`；邮件两面只做**只读核查 + 离线自检**（SMTP RCPT 探针也不在本轮，避免被误读成发信动作）。

## 0. 开工实测（父代理，2026-12-06 10:2x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`c3bb6f0a1b`，工作区 **clean**（0 未跟踪） | `git log --oneline -1` / `git status --porcelain` |
| 设备 | 本机平板**在线（Linux）**，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`；adb 侧只有 P40pro（**禁写**） | `scripts/device-ctl who` |
| 资源 | 负载 4.28 / 槽位空闲 0/26（建议 -j21）；内存可申 12 689 MB；PSI full 0.00 | `host-load` / `build-slot list` |
| 磁盘 | `/` 937 G，已用 709 G，剩 **181 G（80%）** | `df -h .` |
| 上一轮 | 第二十七轮 gate `--all` rc=0；设备已复原（锁屏、`--failed`=0） | `.pi/plans/2026-12-06-第二十七轮-…/PLAN.md` |
| 待发/在飞 | `out/mail-20261209/` 4 封 ping 草稿（零外发）；`send-log.tsv` 40 条事件 | `ls out/mail-20261209` / `scripts/send-rate.py --stats --days 7` |

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 |
|---|---|---|---|---|
| **a** | worker（主机，写） | `reports/repo-slim-r28-20261206.md`、`out/repo-slim-r28-20261206/`、`versions/out-artifacts.tsv`、`versions/layout.tsv`、`archive/`（经 `scripts/out-archive.py`）、`runs/` `SESSIONS/archive/` `.pi/sessions/` 的**出仓/归档** | `bash <本轮>/gate.sh --lane a` | 无 |
| **b** | worker（主机，只读+工具） | `reports/mail-rate-rcpt-audit-20261206.md`、`out/mail-audit-20261206/rate/`、`versions/send-log.tsv`、`scripts/send-rate.py`（只修 bug）、`scripts/mail-rcpt-dedup.py`（新建） | `bash <本轮>/gate.sh --lane b` | 无 |
| **c** | worker（主机，只读） | `reports/mail-target-review-20261206.md`、`out/mail-audit-20261206/targets/` | `bash <本轮>/gate.sh --lane c` | 无 |
| **d** | worker（主机 GUI 虚拟屏） | `reports/atl-gles-r28-20261206.md`、`out/atl-r28-20261206/`、`scripts/atl-*`（只加新脚本/修判据）、`patches-userland/atl-*` | `bash <本轮>/gate.sh --lane d` | `vscreen`（禁 `:0`）；build-slot（若自编） |
| **e** | worker（设备，只读） | `reports/limbus-singlekey-r28-20261206.md`、`out/limbus-r28-20261206/`、`patches-userland/droidloom-single-key-*-20261206/` | `bash <本轮>/gate.sh --lane e` | 设备锁（`device-lock.sh` / `device-job.sh`） |
| **f** | worker（主机分析 + 设备） | `reports/droidloom-generation-r28-20261206.md`、`out/droidloom-r28-20261206/`、`scripts/droidloom-*`（只加/修本轮用的） | `bash <本轮>/gate.sh --lane f` | 设备锁；串在 e 之后 |
| **g** | worker（设备 + 主机） | `reports/acceptance-automation-r28-20261206.md`、`out/acceptance-r28-20261206/`、`scripts/acceptance-automation.sh`（新建）、`scripts/device-ctl`（只修 tap 坐标） | `bash <本轮>/gate.sh --lane g` | 设备锁；串在 f 之后 |

> 设备 lane（e → f → g）**由 `runs.lanes` 在同一 lane 内串行**，主机 lane（a/b/c/d）并行；设备侧另需
> `scripts/device-lock.sh -w 300` 或 `scripts/device-job.sh`（runner 全程持锁）兜底，任何人不得裸连。

## 2. 各 lane 判据（机器可判部分见 `gate.sh`）

### a. 仓库精简（可执行回收，不是再出一份清单）
- 起点 = `.pi/plans/2026-12-02-仓库精简清单.md`（A/B/C 类）与 `.pi/plans/lean-audit-20261203.md`（A–E 表）。
- **只做零争议面**：`runs/` 两 lane（≈492 MB）、`SESSIONS/archive/`（≈127 MB）、`reports/artifacts` 重复组、
  `TASKS/sessions` 孤儿（先出名单）、`PITFALLS` 死链 1 条。**C 类（原厂证据/在机件/上游在跑）一律不动**。
- 工具：只走 `scripts/out-archive.py`（默认 dry-run，`--apply` 才动）与 `scripts/disk-cleanup-triage` 既有口径；
  **禁** `git gc --prune`、禁删入库文件、禁 `rm -rf` 目录（除 `runs/` 两 lane 的已归档产物）。
- 产物：`out/repo-slim-r28-20261206/reclaim.tsv`（`path<TAB>bytes<TAB>action<TAB>evidence`）+ 报告含前后 `df` 读数。
- 判据：**实测回收 ≥ 400 MB**；`reports-index.py --check` rc=0；`reports-orphan-check.py --check` rc=0；
  `docs-health --brief` 0 FAIL；所有出仓件在 `versions/out-artifacts.tsv` 或报告里有「可还原」一行。

### b. 邮件频率与收件人防重核查（零外发）
- 频率面：`scripts/send-rate.py --self-test`、`--stats --days 7`、`--backfill`（默认 dry-run）与真日志对账。
  **判据 = 每个「投递事件」都能指回一份 `sent-*.txt` 或 `SENT.md` 行**；漏记项（若有）用 `--record` 补记并写报告。
- 收件人防重面：对 `out/mail-20261209/*.txt` 与 `patches/upstream/*/SEND.sh` 建**规范地址集合**（解析折行）：
  ① To∩Cc = ∅；② 同一地址大小写/显示名归一后不得重复；③ 同一收件人域同日出现两次即红；④ 列表地址与个人域分开计。
  新建 `scripts/mail-rcpt-dedup.py`（`--check <文件…>` / `--self-test`，退出码 0/1/2），**只做静态集合，不联网**。
- 产物：`out/mail-audit-20261206/rate/stats.tsv`、`rate/reconcile.tsv`、`rate/dedup.tsv` + 报告。
- 判据：两个 `--self-test` rc=0；4 封 ping 草稿 `mail-draft-check.py` rc=0；dedup 全绿（或红项逐条给出为何是历史件）。

### c. 邮件投递目标复核（零外发）
- 对象：`out/mail-20261209/ping-*.txt` 4 封 + 在飞系列 `patches/upstream/*/SEND.sh`（只核对目标面）。
- 核对面：每封信的 To/Cc **逐地址**给出「为什么是它」：`MAINTAINERS` 的 `file:line` / `get_maintainer.pl` 输出 /
  系列 `BASELINE.tsv` 的 `tree_ref`；列表地址必须与补丁子系统匹配（arm-msm / devicetree / linux-kernel / 对应子系统列表）。
- **判据**：`out/mail-audit-20261206/targets/targets.tsv` ≥ 4 个系列 × 每系列 ≥ 3 行（`series<TAB>addr<TAB>role<TAB>source`），
  每个个人地址都有 `source`；报告给出「错配 / 缺收件人 / 多发列表」三列全 0，或逐条列红并给修正建议。
- 只读纪律：不得改草稿、不得改 `SEND.sh`；发现错误只写报告（修正由父代理裁）。

### d. ATL 第二处真墙（GLES / SurfaceView）
- 起点：`TASKS/next/T105.md` §5「① 原生库已跨过（T107 收口）② GLES/SurfaceView ③ Vulkan WSI」。
- 目标：把 `gles3jni` / `sample_sdl2_app` 的 `3-native gl` 变成**可判决**：要么 `5-window ran_ok`，
  要么给 `ROOTCAUSE: <文件:行> <一句机制>` + 原始错误日志（`out/atl-r28-20261206/gles-diag.txt`）。
- 纪律：只用 `vscreen exec <profile>`（禁 `:0`，PITFALLS #833）；`~/.local/atl-*` 前缀只读；自编要 `build-slot take/drop`。
- 判据：`out/atl-r28-20261206/summary.tsv` ≥ 6 行（`apk<TAB>stage<TAB>verdict<TAB>note`），**无回归**
  （`demo_app` 与 `sample_sdl2_app` 仍 `ran_ok`，`ndk_sample_endless_tunnel` 不退化）；`atl-sandbox.sh --self-test` rc=0；报告落盘。

### e. limbus 反作弊（AppSealing 20059）
- 起点：`TASKS/next/T57.md` 末两节（R0/R1 已否证 SELinux 与 mounts 文本；`ro.product.name` 单键阴性）。
- 本轮动作：继续**单变量矩阵**（fingerprint 前两段 / `ro.build.flavor` / `ro.product.device`）中的**下一条**，
  必须「前置门 `resolve-activity` → 单键改 → `.hkr` 三判据（`Root_Detection` / `20059` / 存活）→ 逐字节回滚」。
- 纪律：设备**只读优先**；要改 supervisor 只允许 `patches-userland/droidloom-single-key-*-20261206/` 内出件 + 设备临时替换，
  回滚须逐字节核对 sha；**不得**改宿主内核、不得 `pm clear`、不得重装 image。
- 判据：`out/limbus-r28-20261206/matrix.tsv` ≥ 5 行（`channel<TAB>decision<TAB>evidence`）；
  ≥ 3 件原始证据落盘；报告含 `TRACE_CLEANED` 与设备基线回读（`Root_Detection=1` / `20059`，除非真翻绿）。

### f. droidloom 代次排障（T104：55 正常，57+ 停在 Android boot phase）
- 起点：`TASKS/next/T104.md`、`archive/20261219-reports-old/droidloom-58-device-20261204.md`、`scripts/droidloom-{55,57,58,59,61}-upgrade.sh`、
  `scripts/droidloom-58-vendor-only.sh`。
- 主机侧先做：55 vs 57/58/61 的 runtime/base/image 三面差分（版本、ABI、property、init 序），先出**可判决表**再上机。
- 设备侧：按报告「五步」选最小变量（官方-only / 只换 runtime 保留 55 vendor / 非阻塞 ready 判据 + journal 独立信号），
  每步以「`Android is ready` + `adb -s <serial> state=device`」为判据；失败**自动回滚 55**并复验健康。
- 判据：`out/droidloom-r28-20261206/generations.tsv` ≥ 3 行（`gen<TAB>runtime<TAB>base<TAB>verdict<TAB>evidence`）；
  报告要么含 PASS 读数，要么含 `ROOTCAUSE:` + 判据工具修正；设备收尾 = 55 回滚后 `Android is ready` 且 `--failed`=0。

### g. 自动化验收（触屏 / 音频 / 输入法）建立与补完
- 建立：`scripts/acceptance-automation.sh`（`touch|audio|ime|--all|--self-test`，三态退出码 0/1/2，诚实 SKIP）。
- 触屏：修 `device-ctl tap` 坐标系（PITFALLS #849：点击落点按错误坐标轴），加**阳性/阴性对照**（点到靶子开、点空白不开）；
  判据 = 同一坐标两次读数一致 + AT-SPI/截图双证。
- 音频：复用 `tdd`（`scripts/audio-path-verdict.sh` / `atl-audio-probe.sh`）的「三段听见」判据，设备侧出声用 `parec` RMS 阈值；
  判据 = 有声档 RMS 超阈、静音档低于阈（NEG 必须红）。
- 输入法：复用 G1-38 的协议读数（`zwp_text_input_v3.enable()` vs IM 侧 `activate()`）+ `sm.puri.OSK0.SetVisible`；
  判据 = 自动弹出链最少给「客户端 enable + compositor activate」两条原始行或明确断点。
- 判据：脚本 `--self-test` rc=0；`out/acceptance-r28-20261206/run.tsv` ≥ 3 行全 PASS（或 SKIP 带原因）；
  `device-regression.sh --quick` 无回归；报告含复原读数。

## 3. 不改动声明

- **外发禁区**：不跑 `SEND.sh --send` / `send-approval` 批准 / `mailctl` 发信 / SMTP 探针；不产生 `SENT.md`。
- 领域 SSOT（`TASKS/README.md`、`TASKS/GAPS.md`、`TASKS/UPSTREAM.md`、`TASKS/NEXT.md`、`DEVICE/*`、`RESOURCES/*`、
  `INDEX.md`、`PITFALLS/*`）**本轮 lane 一律不写**，由父代理收口时同步。
- 设备：e 只读；f 允许 cell 重启/回滚（自动回滚 55）；g 只做非破坏性输入与音频采集，收尾复原
  （`idle-delay` / `lock-enabled` / `ignore-hw-keyboards` / OSK unit）；**禁** `pm clear`、重装、写账号、改 boot/槽位。
- 资源：任何构建/并发链接先 `build-slot take`，收工 `drop`；大内存任务先 `mem-slot take`。`adb`/`fastboot` 一律 `-s <serial>`。
- GUI：一律 `vscreen exec`，禁在用户 `:0` 建窗。

## 4. 复核安排（全局规则 7：复核不压 L0）

| lane | 复核者 | 方式 | 父代理必须回报 |
|---|---|---|---|
| a | 父代理 | 独立重跑 `gate.sh --lane a` + `du` 复算 reclaim.tsv 合计 + 抽 2 件出仓件回查 | rc + 回收 MB + 死链 0 |
| b | 父代理 | 重跑两个 `--self-test` + 亲自 parse 4 封草稿做 To/Cc 交集 | rc + 违规行数 |
| c | 父代理 | 重跑 gate + 抽 3 个地址回查 MAINTAINERS 行 | rc + 目标行数 + 错配数 |
| d | 父代理 | 重跑 gate + 亲自跑一次 `atl-sandbox.sh --self-test` + 抽 `summary.tsv` 行 | rc + ran_ok 数 + 墙状态 |
| e | 父代理 | 重跑 gate + 抽 2 件原始证据回查计数 + 设备基线回读 | rc + 矩阵行数 + `.hkr` 判据 |
| f | 父代理 | 重跑 gate + 设备侧亲自 `droidloomctl status`/`adb` 回读 | rc + 代次表 + 回滚健康 |
| g | 父代理 | 重跑 gate + 亲自跑 `acceptance-automation.sh --self-test` + 抽 run.tsv | rc + 三条判据读数 |

## 5. 回退

- a：`out-archive.py --apply` 的反向清单写在 reclaim.tsv 的 `evidence` 列（归档路径）；`versions/out-artifacts.tsv` 有行可还。
- b/c：只写报告/out 目录与新增工具，`git checkout -- <文件>` 即净。
- d：删 `out/atl-r28-20261206/` 与新脚本即净；`~/.local/atl-*` 全程只读。
- e：`patches-userland/droidloom-single-key-*-20261206/ROLLBACK` 记录 supervisor sha，逐字节还原。
- f：官方脚本自带回滚 55；额外核对 `droidloomctl status` + `--failed`。
- g：删 `scripts/acceptance-automation.sh` + `out/acceptance-r28-*`；`device-ctl` 改动 `git checkout --` 即净。

## 6. 结果（收口时填写）

（父代理收口后补：每 lane rc、关键读数、设备最终状态、门禁 `check-doctor`）

### 派发记录（2026-12-06 10:3x CST）

- 一次性 `runs.lanes` 派发：主机 lane a/b/c/d 并行；设备 lane e→f→g 在同一 lane 内串行。
- workflow run = `089426b4-a6ea-400c-bcb9-abde069ea549`；脚本 `dispatch.js`（同目录）。
- 子代理 = `worker`（`tools: inherit`），model = `custom.ustc-pool/ustc-dsf`。
- 父代理已 steer lane a：**不许动 `.pi/sessions/`**（pi 运行时），回收面改 out/ 去重 + reports/artifacts 压缩。

## 6.1 结果（2026-12-06 12:0x CST，父代理独立复跑）

| lane | gate rc | 关键读数（父代理复跑/抽样） | 报告 |
|---|---|---|---|
| **a** | **0**（a1–a7） | reclaim.tsv 合计 **1 461.8 MiB**；df 实测 **−1 381 335 040 B（−1 317.3 MiB）**；抽 1 组 17 个硬链接 `nlink=17/inode 同/sha256 同`；0 入库文件删改；orphan **0**（1187 篇）；docs-health **0 FAIL** | `reports/repo-slim-r28-20261206.md` |
| **b** | **0**（b1–b8） | `send-rate --self-test` 20/0；台账 40→**53** 条（13 条补记，`(utc,series)` 无重复）；抽 1 条补记与 `sent-20261117-121711.txt` 原文一致；4 封 ping dedup 全绿；`mail-rcpt-dedup --self-test` 13/0 | `reports/mail-rate-rcpt-audit-20261206.md` |
| **c** | **0**（c1–c9） | targets.tsv **69 行 / 8 系列**；4 封 ping 错配/缺收件人/多发列表 = **0/0/0**；在飞 SEND.sh = **3 缺 + 1 多 + 5 规范警告**；抽 `konrad.dybcio@oss…` 确为 non-canonical 警告 | `reports/mail-target-review-20261206.md` |
| **d** | **0**（d1–d7） | baseline **4/4 ran_ok**；gles3jni **100 160 色**（A/B 99 965 / 99 942）；旧判据回放 3→0；`atl-gles-surface --self-test` 12/0（S11 全黑窗 colors=1 反假绿） | `reports/atl-gles-r28-20261206.md` |
| **e** | **0**（e1–e6） | matrix 16 行 / 43 件证据；7 入口 uprobe **93 279** 事件；`foreach/find_nth/read = 0/0/0`；Thread-3 两代 Δ3.22 s；基线 `Root_Detection=1`/`20059`；在役件复现 BLOCKED | `reports/limbus-singlekey-r28-20261206.md` |
| **f** | **0**（f1–f5） | generations.tsv **16 行**；唯一充分变量 = `runtime/lib64/libdroidloom_composer.dylib.so`（x12 单件复现；宿主件/vendor/bin/framework 全排除）；设备回 55（adb device、`Android is ready`、`--failed=0`） | `reports/droidloom-generation-r28-20261206.md` |
| **g** | **0**（g1–g6） | touch/audio/ime 三条 **PASS**（正控 CLICKS 0→1→2 / 空白 2→2→2；tone_rms 5276.8 vs silent 0.0；client_enable=1 + show_input_panel=1）；`acceptance-automation --self-test` 11/11；`device-ctl --selftest` 87/87；`device-regression --quick` 8P/0F/2S；设备已复原（idle 300 / lock true / OSK Visible false / `--failed=0`） | `reports/acceptance-automation-r28-20261206.md` |

父代理同轮做的收口动作：
- 修 `scripts/send-rate.py --stats` 末行事件数（改为窗口内计数；`--self-test` 仍 20/20）。
- 新报告指针补进 `TASKS/dim/D10.md` / `TASKS/next/T57.md` / `TASKS/next/T105.md` / `TASKS/dim/D6.md` + lane-b 会话指针 ⇒ `reports-orphan-check --check` **0 孤儿**、`reports-index --check` 最新（1187）。
- lane b 的 10 组 archive 期未记事件：**裁定暂不补**（避免与既有行重复计数；证据面保留在 `rate/reconcile.tsv`）。
- lane d 的 `scripts/atl-run.sh` 判据改动已复核：旧正则把启动期 `mHaveEglContext: false` 当 GL 失败，回放证据 old=3 → new=0，自检含黑窗 NEG ⇒ 接受。
