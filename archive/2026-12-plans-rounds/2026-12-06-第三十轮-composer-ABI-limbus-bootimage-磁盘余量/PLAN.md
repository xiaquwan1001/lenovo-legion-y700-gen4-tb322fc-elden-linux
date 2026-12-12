# PLAN: 2026-12-06 第三十轮 — droidloom 61 composer ABI 差分 / limbus bootimage 单键 / 磁盘与文档余量

> 承接第二十九轮交接（HEAD `104925dc94`，工作区 clean）。本轮 **3 lane 并行**：a 主机离线、b 设备（独占锁）、c 主机离线。
> **零外发**（不发信、不加 issue/MR）。**不改** `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*`（父代理收口时同步）。
> 设备写面只允许 lane b 在 device-lock 窗内进行，且必须自带 trap 回滚。

## 0. 开工实测（父代理，2026-12-06 12:35 CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`104925dc94`，`git status --porcelain` = 0 行 | `git log --oneline -1` / `git status --short` |
| 设备 | 在线 Linux，内核 `7.3.6-debug-vk189-suspend-…`，`droidloomctl status` = `Android is ready`，`release=55` | `scripts/device-ctl who`、`ssh elden 'droidloomctl status'` |
| 设备锁 | `free` | `scripts/device-lock.sh --status` |
| 盘 | `/` 937G 已用 711G 可用 179G（80%）；`reports/artifacts` 1.1G、`.pi/sessions` 1.2G、`SESSIONS/archive` 127M | `df -h /`、`du -sh` |
| 物料 | 61 composer dylib 在 `~/.cache/pi-tmp/dl61/pkg/image/…/lib64/`；55 composer 已从设备只读取回（`eb3787b0…` / 103 864 B） | 见 `out/droidloom-composer-abi-20261206/` |
| limbus 前置 | 在役 supervisor 可逐字节复现（`scripts/droidloom-supervisor-repro.sh`，ROOTCAUSE = rust-lld）；源码树 `development.rs` = `536c1287…`（在役件状态） | `sha256sum build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs` |

## 1. lane 表

| lane | 内容 | 文件边界 | gate | 资源 |
|---|---|---|---|---|
| **a** | droidloom 61 起不来的定因件：composer dylib 55 vs 61 的 ABI/依赖差分（`readelf -d`/`nm -D`/`objdump -T`/`.dynsym` 版本需求/DT_NEEDED 与 55 runtime 树存在性），给出可检验结论，落 T104 §下一步 的证据 | `out/droidloom-composer-abi-20261206/**`、`reports/droidloom-composer-abi-r30-20261206.md` | `gate.sh --lane a` | 无 |
| **b** | limbus 单键实验：只加 `ro.bootimage.build.fingerprint`（值 = `ro.build.fingerprint`）存在性，按 T57 末节流程「前置门 → 单键 → `.hkr` 三判据 → 逐字节回滚 → 阴性对照」；**必须**先证 getprop 面上该键真变非空，否则判 INVALID 回滚 | `build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs`（改后必须还原）、`out/limbus-bootimage-r30-20261206/**`、`patches-userland/droidloom-single-key-bootimage-20261206/**`、`reports/limbus-singlekey-bootimage-r30-20261206.md` | `gate.sh --lane b` | **device-lock 独占**、build-slot |
| **c** | 磁盘/文档余量：复跑 `out/repo-slim2-r29/slim-artifacts.py` 第三刀（压剩余未被引用老件）；`SESSIONS/archive`（127M）**父代理裁决 = 不移**（`session-archive.py --check` 被 doctor §41 硬接，`mode_check` 用仓内相对路径解析 238 行；移出即 §41 红，第十八轮已实测回滚）；收尾 `reports-index --check`/`reports-orphan-check --check`/`docs-health --brief` | `reports/artifacts/**`（只压未跟踪未被引用件）、`out/repo-slim3-r30/**`、`reports/repo-slim3-r30-20261206.md` | `gate.sh --lane c` | 无 |

## 2. 判据要点（机器部分见 `gate.sh`）

- **a**：`abi.tsv` ≥10 行且含 `verdict` 列；两个输入 sha 记录在案；报告必须回答三问 —— ① DT_NEEDED 是否新增/改（逐条列出，且 61 独有依赖在 55 runtime 树里是否存在）；② 导出符号/版本（`nm -D`、`objdump -T` 的 `GLIBCXX_`/`VERS_`/AIDL 版本串）有无差异；③ 结论（`ROOTCAUSE:` 一行）与**可检验的下一步**。禁「推测即结论」，每条必须有命令。
- **b**：实验件与在役件**只差预期一个键**（`nm --defined-only`/`.text`/`.rodata` 段差表 + `objdump -d` 限定函数差异，非整文件巨变）；部署后 `getprop ro.bootimage.build.fingerprint` **非空且 = `ro.build.fingerprint`**（否则 INVALID）；改前/改后/回滚后三次 `resolve-activity` 全解析；`.hkr` 三判据（`Root_Detection`/`ErrCode`/`hackingDetectedTimeFromLaunch`）+ kill 计数 + 存活秒；回滚后 `/usr/bin/droidloom-supervisor` sha = `0f175d5c…` 逐字节、cell ready、阴性对照仍 20059；源码树 `development.rs` 回 `536c1287…` 且 `git status` 与开工同。
- **c**：`df` 差值同向且 ≥100 MiB（`reclaim3.tsv` 合计可用分配块口径）；**无 git 跟踪件删除**（`git status --porcelain | grep '^ D '` = 0）；每个压缩件有 sha + 还原命令；`SESSIONS/ARCHIVE-INDEX.tsv` 与 `SESSIONS/archive` **都保留在仓内**且 `session-archive --check` rc=0（§41 绿）；`reports-index --check` / `reports-orphan-check --check` rc=0、`docs-health --brief` 0 FAIL。

## 3. 边界

- 不发邮件、不改 `SENT.md`、不跑 `SEND.sh --send` / `mailctl` / SMTP 探针。
- lane b 只在 `/usr/bin/droidloom-supervisor` 一个文件上写；不碰 `droidloomd`、vendor、images、`pm clear`、分区。
- lane b **必须**在 driver 脚本里 `trap` 兜底回滚（EXIT/INT/TERM），并在 90 s 内无人推进时也回滚；设备和 question 视为「已回滚」才算 lane 通过。
- lane c 不删任何 git 跟踪件；`SESSIONS/archive` **保留仓内**（§41 硬门要求现场，见 lane c 决策件）；`.pi/sessions` **不动**（需用户裁决）。
- 三 lane 文件边界互斥；父代理收口时同步 `TASKS/next/T57.md`、`TASKS/next/T104.md`、`reports/README.md` 生成器。

## 4. 复核（父代理，不看 findings 正文只看判据）

| lane | 复跑 | 抽样 |
|---|---|---|
| a | `gate.sh --lane a` | 亲自 `sha256sum` 两个 dylib；抽 3 行 `abi.tsv` 与报告对照；`readelf -d` 复跑 1 条 DT_NEEDED |
| b | `gate.sh --lane b` + 设备现查 `sha256sum /usr/bin/droidloom-supervisor`、`getprop`、`droidloomctl status` | 抽 `.hkr` 原件与新件对照；抽 driver 日志时间线 |
| c | `gate.sh --lane c` + `du`/`df` 复算 | 抽 2 件出仓/压缩件 sha 与清单对照；`git status` 无 ` D ` |

## 5. 结果（收口时填写）

### 派发记录（2026-12-06 12:41 CST）

- workflow run = `f07d66e0-af90-4d0e-9903-263012838a16`；脚本 `dispatch.js`；3 lane 并行（a 离线 / b 设备 / c 离线）。
- 子代理 = `worker`（tools inherit），model = `custom.ustc-pool/ustc-dsf`。
- 网关中断 2 次（lane a 一次、lane b 一次，`APIConnectionError`）→ 均由父代理 `resume` 同会话续跑（未换模型、未重派新工单）；lane b 另有 1 次 steer（runner 已自行跑对，未起第四笔）。

### 5.1 结果（2026-12-06 13:2x CST，父代理独立复跑）

| lane | gate rc | 关键读数（父代理复跑/抽样） |
|---|---|---|
| **a** | **0** | 两个 composer dylib sha 亲测一致；DT_NEEDED 3 条两侧逐字同、61 独有且 55 树缺失 SONAME = 0；导出 64→69（+5 全为新 `Composer` 刷新率方法）、UND 36→37（+`memcmp@LIBC`，3 处 PLT 调用全在新方法内）；`.text` +2368 B（92% 来自新导出+既有导出 st_size）；**反方向硬不兼容** = 61 `composer_aidl` 导入 `Composer::{active_rate,modes}` 而 55 composer 无 |
| **b** | **0** | run3 键真生效（`16a` 静态预证 + `16b` 部署后自证逐字符 match；`17-diff` 只目标键+重启噪声）；判据 **NEGATIVE**（`Root_Detection=1`/`20059`/`hackTime 81 ms`/kill 3/首个空 pidof 3.61 s）；阴性对照同型；回滚 `0f175d5c…` + `cmp` identical、`droidloomd` 未动、源码树 `536c1287…`、cell ready；run1/run2 = INVALID-1 各留审计目录 |
| **c** | **0** | `SESSIONS/archive` 依裁决保留（`archive-decision.txt` 含 §41 绿证 238 行/月桶 2 + 第十八轮回滚原话）；artifacts 第三刀 `candidates=0`（160 候选最小压缩比 0.9961）⇒ 回收 0 B；无跟踪件删除；三门绿（index 1195 / orphan 0 / docs-health 0 FAIL） |

### 5.2 复跑命令

```sh
bash .pi/plans/2026-12-06-第三十轮-composer-ABI-limbus-bootimage-磁盘余量/gate.sh --all   # rc=0
ssh elden-root 'sha256sum /usr/bin/droidloom-supervisor'   # 0f175d5c…
ssh elden 'droidloomctl status'                            # cell u1001 …; Android is ready
```
