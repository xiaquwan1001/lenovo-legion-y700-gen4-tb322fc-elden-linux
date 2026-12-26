# hexagonrpc PR #31 clean-rework 报告（2026-12-26）

- 主题：`kernel/sensors`
- 上游：`linux-msm/hexagonrpc` PR **#31**（open） / issue **#33**（open）
- 基线：`3702396`（upstream main，PR base）
- 旧 PR/fork head：`7eeb885ebd5c30413efa5a6d9d158eb420e1df41`（2026-12-21；12-24 评论声称的 rework 未推）
- 本地新 head：`0caaeaa31937a8d00b4007464b22090920ed8e74`（tree `a5d10ac2047786fb5f2698b6822fd3cc757b17e9`；5 commits，5/5 带 `Signed-off-by` + `Assisted-by: pi`）
- 工作副本：`/tmp/hexagonrpc-pr31-rework-20261226`（branch `writable-overlay-rework`；独立分支 `listener-resilience`）；旧 `/tmp/hexagonrpc-pr31-refactor` 保留未动
- 备料：`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/`
- 设备报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`（新 head `0caaeaa` TB322FC 上机 **PASS**，2026-12-26）
- 状态：**本地整理与主机/设备验证完成；外发未执行（待用户放行）；上机证据与 issue #33 未解缺口已回填到待发草稿（gate preflight 已重跑）**

## 0. 只读复核（2026-12-26，未做任何外发写操作）

- `GET /repos/linux-msm/hexagonrpc/pulls/31`：`head=7eeb885…`、`state=open`、`draft=false`、`mergeable_state=unstable`、`updated_at=2026-12-24T08:10:05Z`；fork `xiaquwan1001/hexagonrpc:branches/writable-overlay` 同 sha（committer date `2026-12-21T02:35:41Z`）→ 12-24 评论所称 rework 仍未进入 PR head。
- 评论：flamingradian `8010205481`（12-23）「This still integrates poorly… / I honestly don't like LLM use…」；我方 `8026085275`（12-24）「Reworked… On device (TB322FC, PR head)…」。
- review thread：`PRRT_kwDOMoib2869GJZm`，首条 comment `4728000684`（flamingradian 11-28，要求用现有 file types 而非新 overlay type），`isResolved=false`、`isOutdated=false`、`path=hexagonrpcd/hexagonfs.c`、`line=478`。
- issue #33（我方 12-24 开）：`open`、`comments=0`、`updated_at=2026-12-24T10:03:17Z`。
- CI：`7eeb885` check-runs 仅 `DCO success`；`Build+test` run `50715563195` 结论 `action_required`（fork 首次贡献待维护者审批）。
- 本地证据：`/tmp/hexagonrpc-pr31-refactor` HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`（tree `b542c72b…`）完整无损；`72e90cb` 及原 16 枚补丁均在 `/tmp/hexagonrpc-pr31`/仓内 `kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/`。

## 1. 改动（clean 系列 5 枚）

| # | commit | 主题 | 作用 |
|---|---|---|---|
| 1 | `5c0c96c` | `interface/apps_std: declare the file methods the sensors PD uses` | 声明并显式展开方法 5/23/24/33/34/35/36（逐方法写法，无宏）；`apps_std.h` 改 `const` |
| 2 | `6820097` | `listener: raise the encoded input buffer to 512 KiB` | 仅 512 KiB inbuf 容量 + 外提复用（registry fwrite 需要） |
| 3 | `a5a4ed4` | `listener: reply to invalid requests and keep serving` | 仅 invalid-request / signature-mismatch 语义：回错并继续 loop；错误 outbuf 按 def `OUT_BLOB`，无 def 零长；日志带 method id；可独立 drop |
| 4 | `baa006e` | `host the writable overlay in the mapped file type` | rework 主体：overlay 收进 `hexagonfs_mapped`（`hexagonfs_mapped_path{lower,upper,or_empty}`）、`file_ops` 写操作 + `resolve_parent()`、`-O`/`rpcd_builder` 别名共享、apps_std 方法实现/inbuf 下标/统一 open、`apps_std_procs` 位置式表、docs、tests |
| 5 | `0caaeaa` | `serve undeclared registry entries and no-slash dir fds` | `virt_overlay_dir`（未声明条目落 `<ovl>/persist/sensors/...`）、无尾斜杠目录双 dirfd、`/vendor/etc/sensors/registry/config` 移除说明、method 35 测试 |

### 1.1 按审计 lane-c §2.1 R1/R2 清理的证据

| 审计发现 | 处置 | 验证 |
|---|---|---|
| `apps_std.c` 整表 C99 指定索引重写 | 还原 upstream 位置式 `apps_std_procs[]`，仅把新方法填入 5/23/24/33/34/35/36 槽位并追加 32..36；对比 `3702396` 的 hunk 只含新增方法槽位 + `n_procs=HRPC_ARRAY_SIZE` + `_Static_assert` | `git diff 3702396..HEAD -- hexagonrpcd/apps_std.c`（无整表重写） |
| `};` 后多 1 空行 | 删除，保留 upstream 单空行 | 同上 |
| `hexagonfs_virt_dir.c:77` 无关 `malloc→calloc` | 还原为 `malloc`（`open_declared_entry()` 与 `virt_dir_openat_write()`；四字段均显式赋值，失败路径 free） | `git diff 72e90cb..HEAD -- hexagonrpcd/hexagonfs_virt_dir.c` |
| 同类 `hexagonfs.c:119 open_root` `calloc→malloc` | 一并还原（字段均显式赋值；新代码 `resolve_parent()` 的 `parts` 保留 `calloc`） | `git diff 72e90cb..HEAD -- hexagonrpcd/hexagonfs.c` |
| `hexagonfs_mapped.c` `calloc` | 保留（`mapped_ctx.writable` 需确定性零初始化，`MALLOC_PERTURB_` 由 bb5c973 证明；审计 R2 认可） | 见 20261224 报告 |
| `listener.c` commit `4808b99` 混两主题 | 拆 commit 2（inbuf）与 commit 3（invalid/mismatch 回复）；另备独立分支 `listener-resilience`（基于 `3702396`）+ `listener-resilience/0001..0002.patch`；commit 3 message 明确可独立 drop | `git log 3702396..listener-resilience`；patch `git am` tree=`9deccd3…` |
| release `-Wstringop-truncation`（`test_overlay.c:193,880`） | 两处 `strncpy` 改 `snprintf(names[n], sizeof(names[n]), "%s", ent)` | release 构建 warnings 16→14（见 §2） |

新 head 与旧 rework `72e90cb` 的 tree diff 仅 4 文件（`apps_std.c` 表/空行、`hexagonfs.c`/`hexagonfs_virt_dir.c` `malloc`、`tests/test_overlay.c` `snprintf`）；行为不变。5 枚 commit 均带 AI 披露句 + `Assisted-by: pi` + `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`（旧 rework 8 枚缺 trailer 的问题已消除）。

## 2. 验证（2026-12-26，本机 x86_64 + aarch64 交叉）

| 项 | 命令/方法 | 结果 |
|---|---|---|
| 逐 commit 构建/测试 | 每枚 commit 独立 `meson setup` + `ninja` + `meson test`（x86_64） | 5/5 `ninja` rc=0、warning=**0**；commit 1–3 `Ok: 3 / Fail: 0`；commit 4–5 `Ok: 6 / Fail: 0` |
| 最终 head x86_64 debug | `meson setup /tmp/pr31-rework-build . && ninja -C …` | `[54/54]` rc=0；`grep -ci warning:` **0** |
| 单元测试 | `meson test -C /tmp/pr31-rework-build --print-errorlogs` | **Ok 6 / Fail 0**（iobuffer、hexagonfs、rpcd_builder、hexagonrpc、apps_std、overlay） |
| 扰动对照 | `MALLOC_PERTURB_=1`、`=255` 重跑 `meson test` | 两次均 **Ok 6 / Fail 0** |
| release x86_64 | `meson setup -Dbuildtype=release` + `ninja` | rc=0；warnings=**14**（全部既有站点：`libhexagonrpc/hexagonrpc.c` 10、`rpcd.c` 1、`test_hexagonfs.c` 3；`test_overlay.c` 2 条已消；本 PR 新增/改动行 0） |
| aarch64 cross release | `--cross-file device/out/hexagonrpc-pr31-20261221/aarch64.txt -Dbuildtype=release` + `ninja` | rc=0；warnings=**14**（同 x86_64 既有站点；`meson test` 交叉因无 qemu 包装 6 SKIP） |
| static analyzer | `gcc -fanalyzer -I . -I include -c` × `hexagonfs.c`/`hexagonfs_mapped.c`/`hexagonfs_virt_dir.c`/`apps_std.c`/`listener.c` | 5/5 rc=0、无 stderr |
| 补丁重建 | `git am patch/0001..0005` 于 `3702396`；`listener-resilience` 同法 | 分别得 tree `a5d10ac…`（= HEAD）与 `9deccd3857d05a5aa82b78b4f7d51fa610fdf50f` |
| 工作树卫生 | `git -C /tmp/… status --short`；`git diff --check` | 无输出（无 staged 文件） |

## 3. 待放行外发（未执行；精确命令见 `COMMANDS.sh`）

| 动作 | 命令/目标 | 前置门禁 |
|---|---|---|
| push fork `writable-overlay` | `git -C /tmp/hexagonrpc-pr31-rework-20261226 push --force-with-lease=writable-overlay:7eeb885ebd5c30413efa5a6d9d158eb420e1df41 origin writable-overlay-rework:writable-overlay`（origin=`https://github.com/xiaquwan1001/hexagonrpc.git`；失败回退 ssh `git@github.com:xiaquwan1001/hexagonrpc.git`） | 用户放行；`--force-with-lease` 锁旧 head |
| 回读 head | `gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '{head:.head.sha,...}'` | 必须 == `0caaeaa…` |
| PR body 更新 | `gh pr edit 31 --repo linux-msm/hexagonrpc --body-file …/PR-BODY.md` + 逐字节回读 | `upstream-gate check --kind pr` **rc=0 / PASS=18 WARN=4 FAIL=0**（receipt `receipts/20261226T042604Z-github-pr.json`，draft sha `3a156fde…`；TTL 至 2026-12-26T08:26:04Z，过期须重跑）；已回填新 head 上机读数与 issue #33 缺口 |
| 英文更正评论 | `gh pr comment 31 --repo linux-msm/hexagonrpc --body-file …/COMMENT.md` + 回读最新评论 | `upstream-gate check --kind reply` **rc=0 / PASS=15 WARN=5 FAIL=0 SKIP=1**（U13 后端缺失；receipt `receipts/20261226T042625Z-github-reply.json`，draft sha `dcf91044…`；TTL 至 2026-12-26T08:26:25Z）；保留“前次评论的 rework 未推”更正口径，并给出新 head 上机读数 |
| resolve thread | `gh api graphql -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}' -f id=PRRT_kwDOMoib2869GJZm` | 用户放行（新 head 已无新 overlay file type） |
| 请求/检查 Build+test | push 后 `gh api repos/linux-msm/hexagonrpc/actions/runs?head_sha=0caaeaa…`；fork PR 审批只能维护者点（我方 `permissions.push=false`，不能 approve；COMMENT.md 已明确请求） | 维护者点同意 |

- 投前证据（本次 2026-12-26 重跑）：`receipts/probe-linux-msm-hexagonrpc-20261226.json`（permissions pull-only）、`flood-…-20261226.json`（`my_merged_total=0 / prs_24h=0 / comments_24h=0 / comments_7d=4`）、`dedup-…-20261226.json`（20 命中）+ `dedup-…-with-files.json`（`files_fetched=true`、10 pulls；重叠 #31/#21 已给 `--attach-decision`）。
- 建议顺序：push → 回读 head → PR body → 更正评论 → resolve thread → 观察/请求 Build+test 审批。更正评论保留「前次评论的 rework 未推」口径，并回填**新 head `0caaeaa` 已在 TB322FC 上机**（attach PASS、restore 491/491、畸形桩 23/23、issue #33 两条既有 OOB 仍复现、DSP 端到端未证实）；listener 语义改动单独成 commit 可 drop。
- 发送后回填：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-20261127/SENT.md` 追加本轮 push/评论/receipt；`upstream/versions/upstream-watch.tsv` **未改**（归 watch 子代理）。

## 4. 上机风险与未证实项

| 项 | 状态 | 证据/说明 |
|---|---|---|
| 新 head `0caaeaa` 的 TB322FC 上机 | **已上机 PASS**（2026-12-26） | 报告 `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`：attach PASS（4 项按尺寸 + 7 未声明 registry、三属性 true、accel 5 行、failed=0、NRestarts=0、journal 反例串全 0）、restore 读回 `55ac86a0…`（68704 B）+ manifest 491/491、重启后 `BASELINE_RESTORE_VERIFY_OK`、收尾干净；仍为单设备/kernel `7.4.0-rc6-debug-vk189` 结论 |
| listener 端到端畸形 RPC（DSP 真机注入） | **未证实** | 设备侧仅 aarch64 静态桩（stub FastRPC transport，同源 `0caaeaa`）23/23 PASS + 活 daemon 健康读数（同 PID/NRestarts=0/failed=0）；无法从 AP 端注入真机 DSP 畸形请求 |
| issue #33 两处既有 OOB（`count_sizes4` 读 / `alloc_outbufs4` 写） | **未解**（新 head 复现） | `3702396` 起既有，本 PR 未修；主机 ASan 确定（`listener.c:107` 读 / `listener.c:364` 写）；**新 head 设备 probe 复现**：`n_in=0` rc=0（UB）、`n_out` 短缺 **rc=139 SIGSEGV**；#33 仍 open 0 评论 |
| listener invalid-request 回复语义（commit 3） | 上机行为已证（桩 23/23）；**维护者接受度未证实** | 新 head 上机期间活 daemon 同 PID/`NRestarts=0`/`failed=0`；若维护者不接受该容错语义，drop commit 3 即可，`listener-resilience/` 备料可独立处理 |
| `w` 不截断 / `registry/registry` 目录 / 无 whiteout | **未证实** | 用户 12-24 决策的 A 基线，待维护者确认；deferred-truncate B variant 默认不启用、未上机（独立补丁仍在 20261223 备料） |
| release 剩余 14 条 warning | **未解**（既有） | `libhexagonrpc/hexagonrpc.c` 10、`rpcd.c` 1、`test_hexagonfs.c` 3；非本 PR 引入，未扩范围修改 |
| Build+test 上游 CI | **未上机/未运行** | 旧 run `action_required`；新 head push 后仍需维护者批准，本地 meson 6/6 不能替代上游 CI |

## 5. 产物路径

- 报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-20261226.md`；设备测试报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`；设备证据：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/`（构建产物 `device/out/hexagonrpc-pr31-rework-20261226/`，gitignored）
- 备料目录：`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/`（`README.md`、`patch/0001..0005*.patch` + `from-7eeb885-to-rework.diff`、`listener-resilience/0001..0002*.patch`、`PR-BODY.md`、`COMMENT.md`、`COMMANDS.sh`、`files-changed.txt`、`receipts/`）
- 本地代码：`/tmp/hexagonrpc-pr31-rework-20261226`（`writable-overlay-rework`、`listener-resilience`；无 staged）
