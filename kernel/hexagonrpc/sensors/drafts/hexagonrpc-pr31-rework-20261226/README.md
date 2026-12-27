# hexagonrpc PR #31：clean series 备料（2026-12-26；2026-12-27 已外发）

> **2026-12-27 实际外发**：用户已推送 head `fa08e49` 并按精简规范改发 PR 正文/评论；本目录 `PR-BODY.md`、`COMMENT.md` 是投前旧稿，实际回读文本见 `SENT.md`。

- 上游：`linux-msm/hexagonrpc` PR **#31**（open），基线 `3702396`
- 旧 PR/fork head：`7eeb885ebd5c30413efa5a6d9d158eb420e1df41`（2026-12-21；12-24 评论声称的 rework 未推）
- 本地新 head：`0caaeaa31937a8d00b4007464b22090920ed8e74`（tree `a5d10ac2047786fb5f2698b6822fd3cc757b17e9`；基于 `3702396` 的 **5 commits**，5/5 带 `Signed-off-by` + `Assisted-by: pi`）
- 本地 clone/branch：`/tmp/hexagonrpc-pr31-rework-20261226` = `writable-overlay-rework`（旧工作树 `/tmp/hexagonrpc-pr31-refactor` 保留未动）
- 报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-20261226.md`（clean 系列/主机验证）、**`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`（新 head `0caaeaa` TB322FC 上机 PASS）**
- 外发状态：**2026-12-27 已外发**（推 head `fa08e49`；PR 正文/评论按精简规范更新，实际回读见 `SENT.md`；`COMMANDS.sh` 留作投前记录）

## 1. 只读复核（2026-12-26）

- `GET /repos/linux-msm/hexagonrpc/pulls/31`：`head=7eeb885…`、`state=open`、`draft=false`、`mergeable_state=unstable`、`updated_at=2026-12-24T08:10:05Z`；fork `xiaquwan1001/hexagonrpc` 分支 `writable-overlay` 同 sha（`2026-12-21T02:35:41Z`）。
- 评论 `8026085275`（我方 12-24，995 字符）声称 rework +「On device (TB322FC, PR head)」，但当时 head 未动；维护者 `8010205481`（flamingradian 12-23）「This still integrates poorly… / I honestly don't like LLM use…」。
- review thread：node id `PRRT_kwDOMoib2869GJZm`，首条 comment `4728000684`，`isResolved=false`、`path=hexagonrpcd/hexagonfs.c`、`line=478`。
- issue #33：`open`、`comments=0`、`updated_at=2026-12-24T10:03:17Z`。
- CI：`7eeb885` check-runs 仅 `DCO success`；`Build+test` run `50715563195` 为 `action_required`（fork 首次贡献待维护者审批）。

## 2. 最终可推系列（5 commits，clean 重建）

| # | commit | 主题 | 关键改动 |
|---|---|---|---|
| 1 | `5c0c96c` | `interface/apps_std: declare the file methods the sensors PD uses` | 方法 5/23/24/33/34/35/36 定义逐方法显式展开（不带宏），`apps_std.h` 声明 `const` |
| 2 | `6820097` | `listener: raise the encoded input buffer to 512 KiB` | 仅 `HRPC_INBUFS_MAX` + 缓冲区外提复用（fwrite registry blob 需要） |
| 3 | `a5a4ed4` | `listener: reply to invalid requests and keep serving` | 仅 invalid-request/signature-mismatch 分支：回错并继续循环；错误 outbuf 有 def 按 `OUT_BLOB`、无 def 零长；日志带 method id |
| 4 | `baa006e` | `host the writable overlay in the mapped file type` | rework 主体（mapped overlay、file_ops 写操作、`-O`、rpcd_builder 别名共享、apps_std 方法实现与 inbuf 下标/统一 open、docs、tests） |
| 5 | `0caaeaa` | `serve undeclared registry entries and no-slash dir fds` | `virt_overlay_dir` 未声明条目落盘、无尾斜杠目录双 dirfd、`/vendor/etc/sensors/registry/config` 移除说明、method 35 测试 |

### 2.1 清掉的无关 churn（相对旧 head/旧 rework）

| 审计项 | 处理 | 证据 |
|---|---|---|
| R1/R2 `apps_std.c` 整表改 C99 指定索引 | **还原 upstream 位置式表**：只把新方法填进 5/23/24/33/34/35/36 槽位并追加 32..36；对比 `3702396` 的 diff 仅新增方法槽位，无整表重写 | `git diff 3702396..HEAD -- hexagonrpcd/apps_std.c` |
| R1 `};` 后多余空行 | 删除，保留 upstream 单空行 | 同上 |
| R2 `hexagonfs_virt_dir.c` 无关 `malloc→calloc` | 还原：`open_declared_entry()`、`virt_dir_openat_write()` 用 `malloc`（四字段均显式赋值；`from_dirent` 失败即 free） | `git diff 72e90cb..HEAD -- hexagonrpcd/hexagonfs_virt_dir.c` |
| 同类硬化夹带 `hexagonfs.c:119 open_root` `calloc→malloc` | 一并还原（字段均显式赋值；新 `resolve_parent()` 的 `parts` 仍 `calloc`，属新代码） | `git diff 72e90cb..HEAD -- hexagonrpcd/hexagonfs.c` |
| `hexagonfs_mapped.c` `calloc` | **保留**：`mapped_ctx.writable` 需要在 `MALLOC_PERTURB_` 下确定性为 0（bb5c973 原由），理由成立 | 审计 R2 已认可 |
| R2 `listener.c` 混两主题 | 拆成 commit 2（512 KiB inbuf）与 commit 3（invalid/mismatch 回复继续服务，commit message 明确可独立 drop）；另备独立分支 `listener-resilience`（基于 `3702396`，2 patch）+ `listener-resilience/`，可单独投/回退 | `git log 3702396..listener-resilience`；patch 见 `listener-resilience/` |
| release `-Wstringop-truncation`（2 条，`tests/test_overlay.c`） | `strncpy`+手动补 NUL 改 `snprintf(..., sizeof(...), "%s", ent)` | `git diff 72e90cb..HEAD -- tests/test_overlay.c` |

新 head 与旧 rework `72e90cb` 的 tree 差异仅上述 4 文件（`apps_std.c`、`hexagonfs.c`、`hexagonfs_virt_dir.c`、`tests/test_overlay.c`）；行为无变更。5 枚 commit 均带 AI 披露段 + `Assisted-by: pi` + `Signed-off-by: Qianhui Xu`；旧 rework 8 枚缺少 trailer 的问题已消除。

## 2.2 新 head 上机证据（2026-12-26，TB322FC/elden，PASS）

- 报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`；备料/日志：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/`；构建产物（gitignored）：`device/out/hexagonrpc-pr31-rework-20261226/`。
- 被测提交：`0caaeaa…`（aarch64 release 静态构建 `hexagonrpcd-patched.static` 151144 B，sha256 `4bc00e33…`；kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 未变、未切 bootloader、未写分区/GPT/boot 槽/固件）。
- attach：**PASS** — 4 个按尺寸核对的 overlay 项全合（`cam_registry_dump.txt` 18628、`registry/parsed_file_list.csv` 15719、`registry/DIR` 3、`registry/sns_reg_version` 9）+ **7** 个未声明 registry 文件（`qsh_camera.dbg_flags` 与 6 个 `sns_ccd_*`，本轮无 `fstempfile`）；`HasAccelerometer/HasAmbientLight/HasProximity` 均 `b true`；`ssccli` accelerometer 5 行；`NRestarts=0`、`failed=0`、PID 13013 全程未重启；7 条 journal 反例串计数全 0。
- malformed listener：**PASS** — aarch64 静态桩（同源 `0caaeaa` 的 listener/iobuffer/apps_std/adsp_listener，stub transport）**23/23 PASS**（`requests=23 replies=23 impl_calls=7`）；活 daemon 前后同 PID 13013、`NRestarts=0`、`failed=0`，17 条 journal 反例串全 0。
- **issue #33 两条既有 OOB 仍复现**（本 head 未修）：`n_in=0` probe 设备 `rc=0`（主机 ASan `listener.c:107` 越界读，UB）；`n_out` 短缺 probe 设备 **`rc=139` SIGSEGV**（主机 ASan `listener.c:364` 越界写）。
- restore：stock binary 读回 sha `55ac86a0…`（68704 B，= snapshot）、`-R` manifest **491/491**（`fail=0`）、overlay 4 文件；生产基线重启后 `BASELINE_RESTORE_VERIFY_OK`（`sensorspd enabled/active NRestarts=0`、三属性 true、`failed=0`）；收尾 `tmp_hrpcd=0`、无新 core、无备份/快照目录残留。
- 未证实边界：AP 侧无法向 DSP 注入畸形 FastRPC，设备结论限于同源静态桩 + 活服务健康；上游 CI 未运行。

## 3. 本地验证数字（2026-12-26）

- 逐 commit 构建/测试（x86_64，每枚独立 build 目录）：5/5 `ninja` rc=0、`warning: ` 计数 **0**；`meson test`：commit 1–3 **Ok 3 / Fail 0**，commit 4–5 **Ok 6 / Fail 0**。
- 最终 head（`writable-overlay-rework`）x86_64 debug：`ninja` `[54/54]` rc=0、warnings **0**；`meson test` **Ok 6 / Fail 0**；`MALLOC_PERTURB_=1` 与 `=255` 均 **Ok 6 / Fail 0**。
- release 构建（x86_64 与 aarch64 cross，`-Dbuildtype=release`）：均 rc=0；warnings **14**（较 20261224 报告 16 条少 2 条＝`test_overlay.c` 两条已清）。14 条均为既有站点：`libhexagonrpc/hexagonrpc.c` 10 条 maybe-uninitialized、`hexagonrpcd/rpcd.c` 1 条 read 未用、`tests/test_hexagonfs.c` 3 条 read 未用；本 PR 新增/改动行 0 warning。
- `gcc -fanalyzer`（`hexagonfs.c`、`hexagonfs_mapped.c`、`hexagonfs_virt_dir.c`、`apps_std.c`、`listener.c`）：5/5 rc=0、无 stderr。
- `git diff --check` / 工作树 `git status --short`：无输出（无 staged/未提交）。
- 补丁可重建：`patch/0001..0005` 对 `3702396` 干净 `git am` 后 tree=`a5d10ac…`（=新 head）；`listener-resilience/0001..0002` 干净 `git am` 后 tree=`9deccd3…`（=独立分支）。

## 4. 外发草稿与门禁 preflight（已跑，均待放行）

- `PR-BODY.md`（2399 字符；sha256 `3a156fde…`，已回填新 head 上机读数与 issue #33 未解缺口）：`upstream-gate check --kind pr` **rc=0 / PASS=18 WARN=4 FAIL=0 SKIP=0**，receipt `receipts/20261226T042604Z-github-pr.json`（TTL 至 2026-12-26T08:26:04Z；**4h TTL，外发前若过期必须重跑**）。WARN：U1 落点组件名未逐字出现、U7 长度 2399>软线 1200、U10 无 Signed-off-by、U10 正文无 `#31`（均为 GitHub PR 常规警告）。
- `COMMENT.md`（英文更正评论，含 `Assisted-by:`；sha256 `dcf91044…`；保留前次误称 rework 已推的更正口径，并回填新 head 上机读数）：`upstream-gate check --kind reply` **rc=0 / PASS=15 WARN=5 FAIL=0 SKIP=1**，receipt `receipts/20261226T042625Z-github-reply.json`（TTL 至 2026-12-26T08:26:25Z）。SKIP=U13（本地 `scripts/mail-style-audit.py` 不存在）；U21 回复 lint PASS（已去掉裸本地 sha）。
- 投前证据（本次重跑）：`receipts/probe-linux-msm-hexagonrpc-20261226.json`（permissions `pull=true`、push=false）、`flood-…-20261226.json`（`my_merged_total=0 / prs_24h=0 / comments_24h=0 / comments_7d=4`）、`dedup-…-20261226.json`（20 命中）+ `dedup-…-with-files.json`（`files_fetched=true`、10 pulls；#31/#21 文件重叠已给 `--attach-decision`）。
- 建议执行顺序（详见 `COMMANDS.sh`）：① push 重写 fork `writable-overlay`（`--force-with-lease` 锁旧 head `7eeb885`）→ 回读 head == `0caaeaa`；② 更新 PR body 并回读；③ 发更正评论（明确前次评论的 rework 未推、新 head 已完成 TB322FC 上机且读数给出、issue #33 两条既有 OOB 仍复现）→ 回读；④ resolve thread `PRRT_kwDOMoib2869GJZm`；⑤ 看新 head 的 `Build+test` run（fork 首次审批只能维护者点，我方 pull-only 不能 approve，已在评论里请维护者批准）。
- 旧 `kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-20261127/SENT.md` 应在实际发送后追加本轮记录；`upstream/versions/upstream-watch.tsv` 未改（归 watch 子代理）。

## 5. 上机风险与未证实项

| 项 | 状态 | 说明 |
|---|---|---|
| 新 head 的 TB322FC 上机证据 | **已上机 PASS**（2026-12-26，单体 TB322FC） | 报告 `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`：attach PASS（4 项按尺寸 + 7 未声明 registry、三属性 true、accel 5 行、failed=0、NRestarts=0、journal 反例串全 0）、restore 读回 `55ac86a0…` + manifest 491/491、重启后 `BASELINE_RESTORE_VERIFY_OK`、收尾干净；未换 kernel/未写分区。仍为单设备单 kernel 结论 |
| listener 端到端（DSP 真机畸形 RPC 注入） | **未证实** | 设备侧仅 aarch64 静态桩（stub transport）23/23 矩阵 + 活 daemon 健康读数；真机 DSP 端到端畸形注入无法从 AP 发起 |
| issue #33 两处既有 OOB（`count_sizes4` / `alloc_outbufs4`） | **未解**（新 head 复现） | 3702396 起既有，本 PR 未修；主机 ASan `listener.c:107` 越界读 / `listener.c:364` 越界写；**新 head 设备 probe 复现**：`n_in=0` rc=0（UB）、`n_out` 短缺 **rc=139 SIGSEGV**；真机 DSP 注入未证实 |
| listener invalid-request 回复语义（commit 3） | 上机行为已证（静态桩 23/23）；**维护者接受度未证实** | 活 daemon 在桩跑前后同 PID/`NRestarts=0`/`failed=0`；maintainer 若不喜欢该容错语义可单独 drop commit 3（`listener-resilience` 备料可独立处理） |
| `w` 不截断 / `registry/registry` 目录 / 无 whiteout | **未证实** | 均为用户 12-24 决策的 A 基线，仍待维护者确认；B variant（deferred truncate）未上机、默认不启用 |
| release 剩余 14 条 warning | **未解**（既有） | `libhexagonrpc/hexagonrpc.c` 10、`rpcd.c` 1、`test_hexagonfs.c` 3；非本 PR 引入，未扩范围修改 |
| Build+test 上游 CI | **未上机/未运行** | 旧 run `action_required`；新 head push 后需维护者批准才会跑 |

## 6. 目录内容

- `patch/`：`0001`–`0005` = `git format-patch 3702396..0caaeaa`；`from-7eeb885-to-rework.diff` 仅作旧 head→新 head 对照，勿用于 `git am`。
- `listener-resilience/`：独立 `3702396..listener-resilience` 2 枚补丁（512 KiB inbuf + invalid-request 回复）。
- `PR-BODY.md`、`COMMENT.md`：英文待发草稿（`COMMENT.md` 为更正 + 新 head 说明 + 请求批准 Build+test）。
- `COMMANDS.sh`：待放行命令（默认拒绝执行，需 `UPSTREAM_GO=1`）。
- `receipts/`：gate preflight receipt 与 probe/flood/dedup 证据；`*T014249Z*`/`*T014518Z*`/`*T014530Z*` 与 `20261226T0424*/04254*/042607*/042612*` 为中间/已作废轮次，最终以 `20261226T042604Z-github-pr.json`、`20261226T042625Z-github-reply.json` 为准（TTL 至 2026-12-26T08:26Z）。
- `files-changed.txt`：18 个改动文件列表（供 U20 使用）。
