# hexagonrpc PR #31（72e90cb）listener 畸形 RPC 专项上机测试 + B variant 上机判定（2026-12-24）

- 状态：**已上机完成**——设备侧 listener 畸形 RPC 主矩阵 **23/23 PASS**；活服务健康判据 **PASS**（同 PID、`NRestarts=0`、`failed=0`、journal 17 条反例/异常串计数全 0）；生产基线恢复 **`BASELINE_RESTORE_VERIFY_OK`**（manifest **491/491**、旧 binary sha **`55ac86a0…`**、`sensorspd`/`iio` active、`hexagonrpcd*` masked）。**本次专项未再外发、未改上游工作树、未刷盘、未改系统包**（PR #31 评论已于 2026-12-24T08:10Z 由 commit `392f4930ef` 发出，早于本专项会话 08:42Z）。
- 设备：TB322FC/elden（`root@192.168.7.1`），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（两次重启后均校验 kernel 未变、未切 BL）。
- 输入：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md` §3、`kernel/sensors/reports/hexagonrpc-pr31-variant-b-evaluation-20261224.md`。
- 备料/证据：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224/`（harness 源码、设备脚本、`host-checks.txt`、`runs/`）。

## 0. 一句话结论

1. **PR 改动的 listener 分支在设备上按预期回复并继续服务**：def==NULL、unsupported handle/method、handles 参数、扩展方法号缺失/过短、impl==NULL、inbuf 截断/尺寸不符/缺 outbuf（到 0）等 23 条构造消息全部返回预期 AEE 码与错误 outbuf 形状，随后正常请求仍被服务；运行中的 patched 服务未重启、未泄漏、journal 无反例串/Refusing/异常。
2. **专项测试额外证实 2 条上游既有（非本 PR 引入）的畸形 RPC 健壮性缺口**（详见 §4）：`n_in=0` 触发 `count_sizes4` 越界读；`n_out` 少于 def 所需（如 fread 传 `n_out=1`）`count_sizes4` 不拒绝、`alloc_outbufs4` 越界写并在设备静态进程实测 SIGSEGV。**需决定是否纳入本 PR 修复或另开 issue（本任务未改上游代码）。**
3. **B variant 不需要上机**：本次与上一轮 attach journal 均无 lower-only remove/rename（`Refusing` 0 次）、无 DSP assert/reset、无「`w` 打开不写」触发证据；B 仅在「`w` 打开不写」时优于 A，对「多次 `w` 打开且每次写」与 C 同风险，TB322FC 无该行为证据 ⇒ 保持 A、B 不上机，判据维持**未证实**。

## 1. 设备访问与边界

- 全部设备访问在**单个** `device/scripts/device-lock.sh -w 7200` 会话内串行（`run-device-session.sh` 内部经 `device-ctl`/继承锁；未裸 ssh 并发）。会话日志 `runs/20261224T164238-session.log`，宿主 UTC 08:42:38Z–08:52:24Z。
- 测试边界：**真机运行中的 patched daemon 无法从 AP 侧注入畸形 RPC**（FastRPC 反向隧道的调用方只能是 DSP；AP 侧只能以 client 调 DSP 的 `ADSP_LISTENER` 控制接口）。因此专项测试 = **设备上运行的 aarch64 静态桩进程**（同源编译 72e90cb 的 `hexagonrpcd/listener.c`、`iobuffer.c`、`interface/apps_std.c`、`interface/adsp_listener.c`，stub `hexagonrpcd` 传输替代 `/dev/fastrpc-adsp`，方法定义/索引与真实 `apps_std_procs[37]` 对齐）+ **同时活服务健康判据**（harness 前后 PID/NRestarts/failed/journal/传感器采样）。
- 未做（未证实）：DSP 端到端发出的真实畸形 RPC 场景；其它 kernel/固件/SoC；对上游代码的任何修改。

## 2. 设备侧结果（数字）

| 阶段 / run 目录 | 关键读数 | 结果 |
|---|---|---|
| status `runs/20261224T164238` | boot `5c74eb8d…`；`sensorspd enabled/active`、`sync enabled/active`、`iio active`、`hexagonrpcd* masked`、`failed=0`、`bin_sha=55ac86a0…`、`root_files=491`、`overlay_entries=4` | 生产基线起始态 OK |
| snapshot `runs/20261224T164239` | `SNAPSHOT_DONE`；`root-manifest` 491 行；overlay 4；boot-id 5c74eb8d…；`failed=0`、`remoteproc0=running`、`/dev/fastrpc-adsp present` | OK |
| env-enter `runs/20261224T164244` | disable+stop `elden-sensorspd`；reboot **212 s** → new boot `548c6dfc-322a-40c3-9600-99d9c6630194`；`iio_wait_secs=115`；`failed_count=0` | `BASELINE_VERIFY_OK` |
| prep/attach/malformed/restore `runs/20261224T164815` | `root_manifest_files=491`、`overlay_backup=4`、删 2 个 `-R` 文件；新 binary sha `fdbf6097…`（151144 B）、old sha `55ac86a0…`；两个静态单测 rc=0；**`ATTACH_RESULT=PASS`**（overlay 4 声明项 + 7 未声明 registry 文件、7 条 journal 反例串=0、`sync_rc=0`、`iio_active=active`、三属性 `b true`、`accelerometer_lines=5`、`failed=0`、`NRestarts=0`、PID 12737）；**`MALFORMED_RESULT=PASS`**（见 §2.1）；**`RESTORE_OK`**（binary `55ac86a0…`、overlay=4、`manifest_rc=0 ok=491 fail=0`、测试基线 disabled/inactive、masked） | PASS / OK |
| env-restore `runs/20261224T164848` | arm `enabled=enabled`；reboot **211 s** → new boot `c34dab08-08fe-47d5-b41b-f9c5c62f69b9`；`manifest_rc=0 ok=491 fail=0`；`bin_sha=55ac86a0…`（matches snapshot）；`overlay_files=4`；`sensorspd enabled/active NRestarts=0`；`iio_active=active`；三属性 `b true`；`failed_count=0` | `BASELINE_RESTORE_VERIFY_OK` |
| final status `runs/20261224T165223` + 收尾只读复查 | boot `c34dab08…`；`sensorspd enabled/active`、`iio active`、`hexagonrpcd* masked`、`failed=0`、`bin_sha=55ac86a0…`、`root_files=491`、`overlay_entries=4`、`backup_exists=no`、`snapshot_exists=no`、`remoteproc0=running`；`/tmp/hrpcd*` 已清空、无 core、无 `/var/lib/hrpcd-pr31-malformed*` | 生产基线已恢复 |

### 2.1 畸形 RPC 主矩阵（`malformed-main.log`，设备 aarch64 静态，rc=0）

23 条构造请求（`MALFORMED_LISTENER_CASES=23 FAILS=0`；`impl_calls=7`；末尾用超长 `inbufs_len=524289` 触发 listener 既有 fatal 退出路径，rc=-1）：

- **def==NULL / 前置分支（9）**：`handle_oob`（handle≥n_ifaces → AEE_EUNSUPPORTED, outbufs_len=0）、`handles_in_args`/`handles_out_args`（`sc&0xff` → AEE_EBADPARM, len=0）、`def_null_method20`（def==NULL → AEE_EUNSUPPORTED）、`def_null_nout2`（→ out 大小 `[0,0]`、len=16）、`impl_null_nout1`（def 有但 impl==NULL → def 按 NULL 处理，out `[0]`、len=8）、`ext_method_missing_inbufs`（rd 方法号缺 inbuf → AEE_EBADPARM）、`ext_method_short_word`（首字 2 B → EBADPARM，out `[0]`）、`ext_method_oob`（扩展方法号 99 ≥ n_procs → EUNSUPPORTED）。
- **signature mismatch / 错误 outbuf 形状（9）**：`fread_mismatch_prim_short`（fread def：2×OUT_BLOB 4 + OUT_BLOB_SEQ → 错误 out `[8,0]`，len=24，out[0] 8 B 全零）、`fread_mismatch_nout0`（`n_out=0` → EBADPARM，len=0）、`fwrite_mismatch_inbuf_size`（→ `[8]` 全零）、`fremove_mismatch_extra_outbuf`（def 无 OUT → `[0]`）、`stat_ext_mismatch_inbuf_size`（method 31 扩展 ID，13×OUT_BLOB 合计 96 → `[96]` 全零）、`fopen_fd_ext_mismatch_path_len`（method 34 → `[8]`）、`fopen_env_fd_ext_mismatch_mode_len`（method 36 → `[8]`）。
- **冒烟/恢复/边界观察（7）**：`fread_ok`、`fwrite_ok`、`stat_ext_ok`、`fopen_fd_ext_ok`、`fopen_env_fd_ext_ok` 成功（outbuf 形状/内容/标记全对）；`fread_extra_outbuf`（`n_out=3` 多于 def 所需 2 → 被接受，回 `[8,5,0]`）；`fread_after_errors_ok`（所有错误后正常调用仍成功）。

### 2.2 活服务判据（harness 前/后，同 boot）

- `malformed_pre_pid=12737 NRestarts=0 failed=0` → `malformed_post_pid=12737 NRestarts=0 active=active failed=0`（**同 PID，未重启**）。
- journal（`malformed-journal.log`，11 行）17 条串计数**全 0**：原 7 条反例串 + `Refusing to remove/rename` + `signature mismatch`/`unsupported handle`/`unsupported method`/`handles are not supported`/`expected extended method ID`/`Input buffers larger than`/`Could not allocate error output buffers`/`Could not fetch next FastRPC message`/`Expected more input buffers`。
- 三属性 `HasAccelerometer/HasAmbientLight/HasProximity: b true`；`ssccli` accelerometer `accelerometer_lines_after=5`；`remoteproc0=running`。

## 3. 主机侧复核（`artifacts/.../host-checks.txt`）

- x86_64 ASan+UBSan 构建 0 warning；`main` 矩阵 **23/23 PASS**（与设备一致）。
- LSan：仅报 **45 B / 3 allocations**，全部来自最后一条请求的 `returned` outbufs（`alloc_outbufs4`：calloc(2) 32 B + out[0] 8 B + out[1] 5 B）——listener 在 oversize fatal 退出前未走到循环顶部的 `iobuf_free(n_outbufs, returned)`；**非每请求泄漏**（前 22 条回复/解码缓冲均已释放；进程退出由 OS 回收）。属于 listener 退出路径的既有小尾巴，非本 PR 改动面。
- aarch64 静态二进制 `test_listener_malformed.aarch64.static` sha256 `37a6ef78166142e84acf5b9d904225a7276903e4f9b3a3f3bb07758474d4af32`；qemu-aarch64 预检与设备实跑一致（main rc=0、nin0 rc=0、outbuf-short rc=139）。

## 4. 发现（未解 / 上游既有；本 PR 未引入，需决策后续）

代码对照：`git diff 3702396..HEAD -- hexagonrpcd/listener.c` **未改动** `count_sizes4` 与 `alloc_outbufs4`（两处问题在 PR 基线 `3702396` 即存在；本 PR 把「signature mismatch 不再掀掉 listener」作为目标后，其覆盖不完整被本次专项放大暴露）。

1. **`n_in=0` 越界读（ASan 确定；设备 probe `nin0` rc=0 侥幸未崩）**
   - 构造：`sc_method=4`（apps_std_fread，def 需要 prim 输入）、`n_in=0`、`n_out=2`。
   - 主机 ASan：`heap-buffer-overflow READ of size 8` at `hexagonrpcd/listener.c:107`（`count_sizes4` 无条件读 `inbufs[0].p/.s`），来源 `inbuf_decode_start` 的 1-byte 区域（`n_inbufs=0` 的 `malloc(0)`）。
   - 设备 aarch64 musl：probe `nin0_rc=0`，越界读拿到垃圾值后碰巧走 mismatch 回 `result=14 (AEE_EBADPARM) outbufs_len=24`；属 UB，不保证各环境/HW 行为。
2. **outbuf 数量不足 → 越界写 + SIGSEGV（ASan 确定；设备 probe `outbuf-short` rc=139）**
   - 构造：`sc_method=4`（fread def 需 prim + 1 个 OUT_BLOB_SEQ，共 2 个 outbuf）、`n_in=1`（有效 prim）、**`n_out=1`**。
   - 根因：`count_sizes4` 只检查 OUT_BLOB_SEQ「够不够减」不检查最终耗尽（OUT_BLOB 也不计数），`n_out=1` 仍返回 0；随后 `alloc_outbufs4` 因 `OUT_BLOB` 存在把 `curr_outbuf` 设为 `&out[1]`，对 `n_out=1` 的 16-byte 数组写入 `out[1].s/p` → `heap-buffer-overflow WRITE of size 8` at `listener.c:364`（calloc 区域 0 bytes after）。
   - 设备 aarch64 musl：`probe_outbuf_short_rc=139`（`Segmentation fault`，`ulimit -c 0` 已禁 core）；即独立进程实测崩溃。若 DSP 发来此类少 outbuf 签名，真实 daemon 同一路径也会中招（PR 声称「回错误后继续」在此不成立）。
   - 建议修复方向（**未实施，待用户/维护者决定**）：在 `count_sizes4` 显式核算 def 所需 outbuf 总数（prim 是否存在 + OUT_BLOB_SEQ/OUT_TYPE_SEQ 数）与 `REMOTE_SCALARS_OUTBUFS(sc)` 相等，不等即 `reply_error(AEE_EBADPARM)`；并对 `n_in==0`（def 需要 prim 入参时）前置拒绝或 `count_sizes4` 入口 `if (!n_inbufs) return -1;`。上游既有问题，适合 PR 内一并修或另开 issue。
3. **错误回复尾部未初始化字节（观察项，非崩溃）**：零长 outbuf 条目在 `outbufs_calculate_size` 计 8 B（size 4 + 对齐 4），但 `outbufs_encode` 只写 4 B size、不清零 padding ⇒ `outbufs_len > encoded_written`：`def_null_nout2` 16 vs 8、`impl_null_nout1` 8 vs 4、`fremove_mismatch_extra_outbuf` 8 vs 4、`fread_extra_outbuf` 40 vs 33。来自未改动的 `iobuffer.c`，回复中会带未初始化堆字节；影响低（不越过 outbuf 边界），记录备查。
4. **UBSan 未对齐 4 字节 store（观察项）**：`iobuffer.c:219`（`outbufs_encode` 写 size 字段）在上一缓冲长度非 4 对齐时 store 到未对齐地址；x86/aarch64 可运行，属既有 UB。
5. **shutdown 泄漏（见 §3）**：仅在 fatal 退出 break 时最后一条 `returned` 未释放（45 B/3 allocs 测量值），进程退出回收。

## 5. B variant（deferred truncate `60b097e`）上机判定：**不需要上机（未证实）**

- **触发证据 = 无**：本轮 attach journal 11 行 + malformed 期间 journal 11 行中 `Refusing to remove/rename` **0 次**、`crash detected`/`fatal error received`/`PDM:` 等 DSP 异常串 **0 次**；overlay 形态与 12-24 上轮一致（4 声明项 + 7 未声明 registry 文件、无 `fstempfile`）；没有出现「`w` 打开但不写就关闭/重开」的可观测证据（daemon 无 open/write 序列日志，`HEXAGONRPC_VERBOSE` 未编入真机 binary）。
- **语义判定**（复核 `hexagonrpc-pr31-variant-b-evaluation-20261224.md`）：B 只在「`w` 打开后不写就关闭/重开」模式下优于 A；若固件是「多次 `w` 打开且每次都写入」，B 每次重开首次写前 `ftruncate(0)`，与 C（标准 `O_TRUNC`）同面丢前段数据，而 TB322FC 11-27 实测 C 导致 `fstempfile` 6851→699 B、accelerometer/proximity 丢失。区分这两种模式需要 DSP `open/write/close` 证据，目前没有。
- **判定**：**保持 A（不截断），B 作为独立条件备料留存，不上机、不进 PR #31 主系列、不做无依据扩张测试**。转入条件维持评估报告 §6（拿到 `w`-不写 重开证据 + 反例单测 + 强制重写 registry 的 A/B 对照 + `r+`/env 固件流量 + 上游接受度）。
- 本轮不新增 B 构建/上机动作；B 既有状态仍为「x86 6/6、未上机」（证据：`artifact...variant-b-20261224` 与评估报告）。

## 6. 证据指针

- 会话/脚本：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224/`
  - `test_listener_malformed.c`（sha256 `a28a7a37…`）、`host-checks.txt`（主机 ASan/UBSan/LSan/qemu 读数）、`device-readings.txt`（设备关键日志逐字摘录，可入库证据）、`device-device.sh`（`e1494692…`）、`device-test.sh`（`d6c81833…`）、`run-device-session.sh`、`README.md`
  - `runs/20261224T164238-session.log`、`runs/20261224T164239/`（snapshot 含 `snapshot-root-manifest.sha256`、`snapshot-state.txt`）、`runs/20261224T164244/`（env-enter）、`runs/20261224T164815/`（`device-attach.log`、`device-malformed.log`、`malformed-main.log`、`malformed-nin0.log`、`malformed-outbuf-short.log`、`malformed-journal.log`、`device-prep.log`、`device-restore.log`、`overlay-after.tar`、`journal-attach.log`、`ssccli.log`）、`runs/20261224T164848/`（`baseline-restore-verify.log`、`device-status-after.log`）、`runs/20261224T165223/device-status.log`
- 产物（gitignored）：`device/out/hexagonrpc-pr31-malformed-rpc-20261224/`（`test_listener_malformed.aarch64.static` `37a6ef78…`、`test_listener_malformed.x86.asan` `beaa2c4c…`、`hexagonrpcd-patched.static` `fdbf6097…`、`test_overlay.aarch64.static`、`test_apps_std.aarch64.static`）
- 前序：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`、`kernel/sensors/reports/hexagonrpc-pr31-variant-b-evaluation-20261224.md`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`（§3 已回填）

## 7. 未证实 / 未做 / 需决策

1. **DSP 端到端真实畸形 RPC 未构造**（AP 侧无法注入；需 DSP 侧或内核 fastrpc 测试桩）；本次结论限于 72e90cb listener 代码路径的桩测 + 活服务健康判据。
2. **§4 两条越界（n_in=0 / n_out-short）是否在本 PR 修**：未改上游代码；需用户/维护者决定（修 `count_sizes4` 的 outbuf 计数与空 inbuf 守卫，或登记 issue + 后续 PR）。
3. **测试覆盖限于既有 kernel `7.4.0-rc6-…-g0c176e8fd5eb`**，未换 kernel/固件/其它 SoC。
4. **B variant 上机判定**：无触发证据 ⇒ 未上机、未证实；判定依据为 journal/overlay 观测 + 语义分析，不含 DSP open/write 序列证据。
5. 草稿 §3 另两项（维护者确认 `w` 语义、release 交叉构建 warning）未在本任务范围内改动。
