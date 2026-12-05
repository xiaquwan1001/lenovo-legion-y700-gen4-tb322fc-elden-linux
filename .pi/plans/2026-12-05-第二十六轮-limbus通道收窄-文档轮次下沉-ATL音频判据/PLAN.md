# PLAN: 2026-12-05 第二十六轮 — limbus 通道收窄 / 文档轮次下沉 / ATL 音频判据常态化

> 生成器骨架 = `scripts/round-new.sh`；判据逐条填写在 `gates/_common.sh`（lane a/b/c）。
> 需求原文（用户 2026-12-05 22:4x）：「规划任务并派发……**现在先派发 limbus 反作弊线、文档整理线、atl 线**」；
> 另：**自 2026-12-06 早上起发信频率限制解禁**（可正常频率发信）⇒ 本轮三 lane 全部零外发，发信另开预约轮。

## 0. 开工实测（父代理，23:0x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`c20335f9c7`；工作区 1 个未跟踪 dry-run 日志（`patches/upstream/wcn7861-bt-v3-20261205/logs/`） | `git log --oneline -1` / `git status --porcelain` |
| 设备 | 本机平板在线（Linux，`7.3.6-debug-vk189-suspend-ga6726a2def8f`）；adb 侧只有 P40pro（禁写） | `scripts/device-ctl who` |
| 资源 | build-slot 空（可 -j26，本轮 c 只需 ≤6）；mem 已预约 0 | `host-load` / `build-slot list` |
| 文档门 | `docs-health --brief` = **0 FAIL / 0 WARN / 0 NOTE**（180 文档 / 14 项目） | `~/.pi/agent/bin/docs-health --brief` |
| 体量基线 | `INDEX.md` 467 行 / **112 131 B**（第 92 行单行 3577 B）；`TASKS/NEXT.md` 360 行 / **98 682 B**（12-05 一天 25 轮块逐字堆在 §4） | `wc -lc` / `awk '{print NR": "length($0)}'` |
| PITFALLS | 索引正文压缩已在 trim2 做完（>300B 行仅 5 条 / 2002 B，台账 476 行）⇒ 文档线不再动它 | `awk 'length($0)>300{…}'` |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | physical-exec（设备，串行） | `reports/limbus-channels-r26-20261205.md`、`out/limbus-r26-20261205/`、`TASKS/next/T57.md`（追加节）、`scripts/limbus-*.sh`（如需） | `bash .pi/plans/2026-12-05-第二十六轮-limbus通道收窄-文档轮次下沉-ATL音频判据/gate.sh --lane a` | 设备独占（`scripts/device-lock.sh`） | 设备锁 |
| b | doc-audit-lead | `archive/topics/INDEX-§0-20261205-轮次下沉.md`、`TASKS/sessions/2026-12-05-§4-轮次叙事下沉.md`、`reports/doc-trim4-20261205.md`、`out/doc-trim4/`、**仅限「已逐字搬走段落」的 `INDEX.md` / `TASKS/NEXT.md` 编辑** | `bash .pi/plans/2026-12-05-第二十六轮-limbus通道收窄-文档轮次下沉-ATL音频判据/gate.sh --lane b` | — | 无 |
| c | physical-exec（GUI 虚拟屏） | `scripts/atl-audio-matrix.sh`、`reports/atl-audio-matrix-r26-20261205.md`、`reports/atl-mediacodec-gap-r26-20261205.md`、`out/atl-r26-20261205/` | `bash .pi/plans/2026-12-05-第二十六轮-limbus通道收窄-文档轮次下沉-ATL音频判据/gate.sh --lane c` | `vscreen`（禁 `:0` 建窗） | build-slot `y700-elden:atl-r26 --jobs 4`（若需自编） |

## 2. 各 lane 的判据要点（可执行部分见 `gates/_common.sh`）

- **a（limbus，只读）**：把 r24 的「未观测通道命中」收窄成**可判决矩阵**：
  ① 4 类候选通道（`/proc/self/maps` 读 / `/proc/self/fd` readlink 枚举 / `ptrace` 自瞄子进程 / `unshare+mount` + `inotify`）逐条给
  `channel / syscall / count / target / in-window(判定窗 hackTime 81–132 ms) / out-of-window / undecided` 判决；
  ② 落三份原始件（readlink 目标集合、ptrace 子进程 cmdline+maps 归属、inotify watch 路径）；
  ③ `.hkr` 原件 + 时间轴对齐；④ 同窗**阴性对照进程**（r24 用 `phoc`，本轮可换任一非 AppSealing 进程，须写清是哪个）；
  ⑤ **只读取证，零写盘**；⑥ 明确边界：通道命中 ≠ 判据，不给「哪条触发 20059」的结论。
- **b（文档）**：把 12-05 一天 25 轮的逐字轮次叙事从 `INDEX.md` §0 与 `TASKS/NEXT.md` §4 **原样下沉**到
  `archive/topics/` 与 `TASKS/sessions/`，主干只留「本轮 3–5 行摘要 + 一行指针」；**逐字证明** =
  从 `git show HEAD:FILE` 抽出的原段 sha256 == 下沉件 sha256（`out/doc-trim4/verbatim-proof.tsv`）；
  体量判据：INDEX ≤ 90 000 B（现 112 131）、NEXT ≤ 55 000 B（现 98 682）、INDEX >300 B 行累计 ≤ 20 000 B；
  门不退化：`check-progress-counts --selftest` / `check-doc-assets` / `docs-health` / 无 md 整件删除；
  顺手（只读）：`TASKS/sessions` 剩余孤儿名单落 `out/doc-trim4/sessions-orphans.tsv`。
- **c（ATL）**：① 音频判据**常态化**——新 `scripts/atl-audio-matrix.sh`（复用 `atl-audio-probe.sh` 的阈值与 `parec` 优先采集，
  自检含 NEG），把「audible 读数」变成矩阵行的一列，一次跑出 5 行 `stage/归因/audio verdict`；
  ② **MediaCodec 面缺口取证**（只读）：`nm -D`/`readelf` 抓 ATL 前缀里 `AMediaCodec_*`/`AMediaExtractor_*`/`ANativeWindow_*` 的
  present/missing 清单（≥10 行，两态都要出现），判「整块未构造 vs 部分缺」并给成本；
  ③ 不回归：矩阵 ran_ok 保持、基线前缀 `~/.local/atl-20261204` + `~/.local/atl-wrap-20261205` md5 前后一致。

## 3. 不改动声明

- 领域层 SSOT：`TASKS/README.md`/`TASKS/GAPS.md`/`TASKS/UPSTREAM.md`/`DEVICE/*`/`RESOURCES/*` **本轮 lane 一律不写**（父代理收口时同步）。
- `INDEX.md` / `TASKS/NEXT.md` 的写入**仅限 lane b**，且仅限「已逐字搬走段落 + 一行指针」，并须带逐字证明与回滚命令。
- 设备：只有 lane a 上机，且**只读**（零分区写入、零重启；不得 `pm clear`/重装/写账号）；adb/fastboot 一律 `-s <serial>`。
- GUI：lane c 一律 `vscreen exec lob-remake`（禁在 `:0` 建窗，PITFALLS #833）。
- 外发：**本轮零外发**（发信解禁从 12-06 早上起，另开预约轮；WCN7861 v3 与 DTS delta 不在本轮）。

## 4. 复核安排（全局规则 7：复核不压 L0）

| lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理 | 独立重跑 `gate.sh --lane a` + 抽 2 个 kprobe 原件回查数字 | rc + 通道行数 + 阴性对照读数 |
| b | 父代理 | 独立重跑 `gate.sh --lane b` + 亲自 `sha256sum` 复算逐字证明 + 抽读下沉件首尾 | rc + INDEX/NEXT 字节 + sha 对比 |
| c | 父代理 | 独立重跑 `gate.sh --lane c` + 亲自跑一次 `atl-audio-matrix.sh --self-test` | rc + PASS/FAIL + 矩阵行 + audible RMS |

**阴性对照（门必须会红）**：本轮填写判据后，父代理对每条 lane 各做一次「故意造坏 ⇒ 红」（删读数件 / 改 sha / 打乱 verdict 取值），
读数记 `STATUS.md`。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 23:0x | L0 | limbus 本轮**不再做属性面/单键**（r19–r22 已全部否证），只收窄「非属性通道」 | `reports/limbus-syscall-r24-20261205.md`、`TASKS/next/T57.md` |
| 2026-12-05 23:0x | L0 | 文档线不再动 PITFALLS（trim2 已做），改做 INDEX §0 / NEXT §4 的轮次叙事下沉 | §0 体量基线 + `reports/trim2-20261205.md` |
| 2026-12-05 23:0x | L0 | 授权 lane b 写 `INDEX.md`/`TASKS/NEXT.md`（限逐字搬走段落），条件是逐字证明 + 回滚 + 父代理独立复算 | 单写者纪律的本轮局部豁免 |
| 2026-12-05 23:0x | L0 | ATL 本轮不碰 `0xd8`/真 swapchain（T109 出列项）、不碰 WebView；只做音频判据常态化 + MediaCodec 取证 | `reports/atl-capability-r22-20261205.md` §1 |
| 2026-12-05 23:0x | L0 | **发信解禁**（12-06 早）用预约轮执行，不塞进本轮 lane | 用户 2026-12-05 口头授权 |
| 2026-12-05 | — | 骨架生成 | `scripts/round-new.sh` |
