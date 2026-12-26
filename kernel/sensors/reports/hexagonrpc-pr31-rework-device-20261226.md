# hexagonrpc PR #31 clean-rework 新 head（0caaeaa）TB322FC 上机测试报告（2026-12-26）

- 状态：**已上机通过**（attach `ATTACH_RESULT=PASS`；malformed `MALFORMED_RESULT=PASS`；restore `RESTORE_OK`；生产基线 `BASELINE_RESTORE_VERIFY_OK`；收尾残留检查干净）。**未做任何上游外发**（不 push、不改 MR/issue/评论），未改待发草稿。
- 设备：本机平板 TB322FC/elden（`root@192.168.7.1`），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（两次重启后 `uname -r` 一致；未换 kernel、未切 bootloader、未写分区/GPT/boot 槽/固件）。
- 输入：`kernel/sensors/reports/hexagonrpc-pr31-rework-20261226.md`、`hexagonrpc-pr31-refactor-20261224.md`、`hexagonrpc-pr31-malformed-rpc-20261224.md`。
- 测试对象：`/tmp/hexagonrpc-pr31-rework-20261226` branch `writable-overlay-rework` HEAD **`0caaeaa31937a8d00b4007464b22090920ed8e74`**（tree `a5d10ac2047786fb5f2698b6822fd3cc757b17e9`，5 commits；工作树未改动、无 staged）。
- 备料/证据：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/`；构建产物（gitignored）：`device/out/hexagonrpc-pr31-rework-20261226/`。

## 0. 一句话结论（数字）

1. **新 head 在 TB322FC 上 attach/registry/属性/restore 与旧 rework 行为一致**：attach `PASS`（4 个声明 registry 项尺寸全合 + **7** 个未声明 registry 文件；7 条 journal 反例串全 0；三属性 `HasAccelerometer/HasAmbientLight/HasProximity` 均 `b true`；accelerometer 采样 **5** 行；`NRestarts=0`、`failed=0`、PID 13013 全程未重启）；`restore` 读回 stock binary sha **`55ac86a0…`**（68704 B）、`-R` manifest **491/491**、overlay **4** 文件；生产基线重启后 `BASELINE_RESTORE_VERIFY_OK`（manifest 491/491、三属性 true、`sensorspd enabled/active NRestarts=0`、`failed=0`）；收尾 `tmp_hrpcd=0`、无新 core、无备份/快照目录残留。
2. **listener invalid-request 行为（commit `a5a4ed4`）设备侧可测部分通过**：aarch64 静态桩测 **23/23 PASS**（`requests=23 replies=23 impl_calls=7`，`MALFORMED_LISTENER_CASES=23 FAILS=0`）；活 daemon 在同 PID/`NRestarts=0`/`failed=0`/17 条 journal 反例串全 0 下保持健康（详见 §4）。
3. **上游既有（非本 PR 引入）两条畸形 RPC 缺口仍复现**：`n_in=0` probe 设备 `rc=0`（主机 ASan 确认 `listener.c:107` 越界读，UB）；`n_out` 短缺 probe 设备 **`rc=139` SIGSEGV**（主机 ASan 确认 `listener.c:364` 越界写）— 与 2026-12-24 结论一致，本 head 未修，属 issue #33 范围（未解）。

## 1. 主机侧构建与预检（no device）

| 项 | 命令/方法 | 结果 |
|---|---|---|
| 源码导出 | `git -C /tmp/hexagonrpc-pr31-rework-20261226 archive 0caaeaa…` → `device/out/hexagonrpc-pr31-rework-20261226/src-static` | 成功；仅在副本里把 `libhexagonrpc/meson.build` 的 `shared_library` 改 `library`（静态链入，不入提交） |
| aarch64 release 交叉构建 | `meson setup build src-static --cross-file aarch64.txt -Dbuildtype=release -Ddefault_library=static -Dlibexecdir=lib -Dprefix=/usr` + `ninja -C build` | `[55/55]` rc=0；日志 warning **14**（全部既有站点：`libhexagonrpc/hexagonrpc.c` 10、`rpcd.c` 1、`test_hexagonfs.c` 3；本 PR 改动面 0） |
| 部署二进制 | `build/hexagonrpcd/hexagonrpcd` → `hexagonrpcd-patched.static` | **151144 B**，aarch64 ELF，NEEDED 仅 `libc.so.6`+`ld-linux-aarch64.so.1`；sha256 **`4bc00e33c03e67e3996eb55968dacd96fceff5e13b3b02536e8906a58d40a22b`** |
| 静态单测（aarch64） | `aarch64-linux-gnu-gcc -O0 -Wall -Wextra -Wpedantic -Wno-unused-parameter -D_FILE_OFFSET_BITS=64 -static`；`qemu-aarch64` | `test_overlay`（sha `a1f78a1e…`）build warnings 0、qemu rc=0；`test_apps_std`（sha `e72d6d53…`）build warnings 0、qemu rc=0 |
| 畸形 RPC harness（新 head 同源） | `test_listener_malformed.c` + 新 head 的 `listener.c`/`iobuffer.c`/`interface/apps_std.c`/`interface/adsp_listener.c`，x86 ASan+UBSan 与 aarch64 musl 静态 | 两者 build rc=0；主机 ASan `main` **23/23 PASS**；`qemu-aarch64 main` **23/23 PASS**；aarch64 二进制 sha `37a6ef78…`（与旧 rework 字节一致，因为相关源文件未变）；`nin0` ASan OOB READ `listener.c:107`、`outbuf-short` ASan OOB WRITE `listener.c:364`、qemu 分别 rc=0 / rc=139 |
| dry-run | `bash …/device-test.sh --dry-run all` | rc=0；确认 `OUT`/`BK`/`SNAP`/sha 与序列（未碰设备） |

证据：`device/out/hexagonrpc-pr31-rework-20261226/{meson-setup.log,ninja-build.log,test_overlay-build.log,test_apps_std-build.log,malformed-*-build.log,qemu-*.log,host-malformed-x86-asan-main.log,sha256.txt}`，摘要见 `artifacts/…/host-checks.txt`。

## 2. 设备会话与状态流转（全程一个 `device-lock.sh -w 7200` + taskboard `device:1` 租约）

- 设备互斥：先 `taskboard show t-20261226-f2b53c`、`claim --ttl 4h`（02:13Z 起被其它上机任务占锁，持续轮询至 **03:42:56Z** 才拿到租约；期间未碰设备）；会话在 `device-lock.sh -w 7200` 内串行跑 `run-device-session.sh`（内部 `device-ctl`，未裸 ssh 并发）。会话日志 `runs/20261226T114313-session.log`（03:43:13Z–03:51:52Z），`SESSION_RC=0`。
- 开工核对：`device-ctl who` = TB322FC/elden 在线（Linux）、active 槽 `_b`（Linux 槽）、kernel 如上。

| 阶段 | run 目录（`runs/`） | 关键读数 | 结果 |
|---|---|---|---|
| status（起始） | `20261226T114313` | boot `9adb4b17…`；`sensorspd enabled/active`、`sync enabled/inactive`、`iio active`、`hexagonrpcd* masked`、`failed=0`、`bin_sha=55ac86a0…`（68704 B）、`root_files=491`、`overlay_entries=4`、`remoteproc0=running` | 生产基线起始态 OK |
| snapshot | `20261226T114314` | `SNAPSHOT_DONE`；`snapshot_root_files=491`、`snapshot_overlay_files=4`；boot-id `9adb4b17…`；`hexagonrpcd-patched.bin` sha `55ac86a0…` | OK |
| env-enter | `20261226T114319` | 禁+停 `elden-sensorspd` → 重启 **139 s** → 新 boot `094d00bc-f2cf-416d-a6f0-f14bca17632b`；`iio_wait_secs=120`；`failed_count=0`；kernel 未变 | `BASELINE_VERIFY_OK` |
| prep | `20261226T114742` | `root_manifest_files=491`、`overlay_backup=4`；备份并移走 `-R` 的 `registry/DIR`、`registry/sns_reg_version`；空 overlay（`fastrpc:fastrpc 755`）；新 binary 落盘 `4bc00e33…`（151144 B）；`PREP_VERIFY_OK old_sha=55ac86a0…`；设备侧 `test_overlay` rc=0、`test_apps_std` rc=0 | OK |
| attach | `20261226T114742` | 见 §3；`ATTACH_RESULT=PASS` | **PASS** |
| malformed | `20261226T114742` | 见 §4；`MALFORMED_RESULT=PASS` | **PASS** |
| restore | `20261226T114742` | `binary_restored sha=55ac86a0…`；两 `-R` 文件恢复（DIR 3 B、sns_reg_version 9 B）；`overlay_restored files=4`；`manifest_rc=0 ok=491 fail=0`；测试基线 `sensorspd disabled/inactive`、`iio inactive`、`hexagonrpcd* masked`、`failed=0`；`RESTORE_OK` | OK |
| env-restore | `20261226T114815` | 恢复 `elden-sensorspd enabled` → 重启 **212 s** → 新 boot `91517fe6-5c08-4653-9cf1-d60557d338dd`；`manifest_rc=0 ok=491 fail=0`；`bin_sha=55ac86a0…`（matches snapshot）；`overlay_files=4`；`sensorspd_enabled=enabled active=active NRestarts=0`；`iio_active=active`；三属性 `b true`；`failed_count=0` | `BASELINE_RESTORE_VERIFY_OK` |
| final status | `20261226T115151` | boot `91517fe6…`；`sensorspd enabled/active`、`sync enabled/active`、`iio active`、`hexagonrpcd* masked`、`failed=0`、`bin_sha=55ac86a0…`、`root_files=491`、`overlay_entries=4`、`backup_exists=no`、`snapshot_exists=no`、`remoteproc0=running`、`fastrpc_node=present` | 生产基线已恢复 |
| 收尾只读复查 | `runs/final-residual-check.log` | `bk=no`、`snap=no`、新 core（11:40 后）=**0**、`hexagonrpcd-pat` 进程 =**1**（生产 sensorspd 下的 stock 二进制）、`sensorspd enabled/active`、`iio active`、`failed=0`、`bin_sha=55ac86a0…`、`overlay_files=4`、`root_files=491`；发现 final status 阶段重下的 `/tmp/hrpcd-pr31-device-test.sh`（`tmp_hrpcd=1`）→ 已删，复查 `tmp_hrpcd_after=0` | 干净 |

补注：`runs/final-residual-check.log` 首次写入时因远端命令里 `$(...)` 被宿主提前展开导致混入宿主数值（无效），已重跑设备侧只读命令并以正确读数重写该文件；上表数字来自重写后的设备读数。

## 3. attach 读数（`runs/20261226T114742/device-attach.log`）

- 服务：`systemctl start elden-sensorspd` 单次 attach（同 boot 首次，未第二 attach）；`ActiveState=active`、`Result=success`、`NRestarts=0`、`ExecMainStatus=0`；进程 `13013 fastrpc hexagonrpcd-pat /usr/local/bin/hexagonrpcd-patched -f /dev/fastrpc-adsp -d adsp -s -R /var/lib/hrpcd-root/ -O /var/lib/hexagonrpc`；`hexagonrpcd*` 保持 `masked`。
- overlay 形态（基准 `<ovl>/persist/sensors/...`）：共 **12** 个文件、0 FAIL。
  - 声明项：`cam_registry_dump.txt=18628`、`registry/parsed_file_list.csv=15719`、`registry/DIR=3`、`registry/sns_reg_version=9`。
  - 未声明 registry 文件 **7**：`qsh_camera.dbg_flags=295`、`sns_ccd_v4_0…ccd_te0_sensor0=880`、`sns_ccd_v6_0…ccd_cd0_sensor0=524`、`…ccd_gmd_sensor0=755`、`…ccd_gmd_sensor1=699`、`…ccd_te1_sensor0=880`、`…ccd_te1_sensor1=1239`（与 12-24 形态一致；无 `fstempfile`）。
- journal 反例串（7 条）计数全 **0**：`Could not open /mnt/vendor/persist/sensors/registry/sns_reg_version`、`…/parsed_file_list.csv`、`…/registry/registry/DIR for writing`、`sns_registry_4`、`crash detected`、`fatal error received`、`PDM:`；journal 仅 12 行（vendor config/ble/oemconfig/tppe/sns_odp_config_params 缺失等既有噪声）。
- 传感器：`sync_rc=0`；`iio_active=active`；`HasAccelerometer: b true`、`HasAmbientLight: b true`、`HasProximity: b true`；`ssccli` accelerometer `accelerometer_lines=5`；`failed_count=0`；`remoteproc0=running`。

## 4. listener invalid-request 行为（`runs/20261226T114742/device-malformed.log`）

- 可测边界同 12-24：真机运行中的 daemon 无法从 AP 侧注入畸形 RPC（FastRPC 反向隧道只能由 DSP 发起）。因此设备侧跑**独立 aarch64 静态桩**（`test_listener_malformed.aarch64.static`，sha `37a6ef78…`，同源编译 `0caaeaa` 的 listener/iobuffer/apps_std/adsp_listener，stub 传输代替 `/dev/fastrpc-adsp`），并在活 daemon 运行期间前后核对服务健康。
- 主矩阵 **23/23 PASS**（`main_rc=0`，`requests=23 replies=23 impl_calls=7`，`MALFORMED_LISTENER_TEST_OK`）：
  - 前置/def==NULL/参数分支 9 条：`handle_oob`(20)、`handles_in_args`/`handles_out_args`(14)、`def_null_method20`(20,len 0)、`def_null_nout2`(20,len 16,out `[0,0]`)、`impl_null_nout1`(20,len 8,out `[0]`)、`ext_method_missing_inbufs`(14)、`ext_method_short_word`(14,len 8)、`ext_method_oob`(20)。
  - signature mismatch/错误 outbuf 形状 9 条：`fread_mismatch_prim_short`(14,len 24,out `[8,0]`)、`fread_mismatch_nout0`(14,len 0)、`fwrite_mismatch_inbuf_size`(14,len 16,out `[8]`)、`fremove_mismatch_extra_outbuf`(14,len 8,out `[0]`)、`stat_ext_mismatch_inbuf_size`(14,len 104,out `[96]`)、`fopen_fd_ext_mismatch_path_len`(14,len 16,out `[8]`)、`fopen_env_fd_ext_mismatch_mode_len`(14,len 16,out `[8]`)。
  - 成功/边界 5 条：`fread_ok`、`fwrite_ok`、`stat_ext_ok`、`fopen_fd_ext_ok`、`fopen_env_fd_ext_ok` 均 result=0 且 outbuf 形状/长度正确；`fread_extra_outbuf` 接受（out `[8,5,0]`）；`fread_after_errors_ok` 错误后正常请求仍成功。末尾以 `inbufs_len=524289` 触发既有 fatal 退出路径（`main_rc=0` 前的 `driver: ret=-1`）。
  - 设备侧每次 invalid request 均按预期回错并继续服务（`replies=23`），无崩溃；日志行含 method id（`method 4: invoked with 1/2 buffers, signature mismatch` 等）。
- 诊断 probe（不计 PASS 判据，如实记录）：
  - `nin0_rc=0`：`OBS probe_nin0_fread result=14 outbufs_len=24`（主机 ASan 确认 `count_sizes4` `listener.c:107` 越界读；设备侥幸 rc=0，UB）。
  - `outbuf_short_rc=139`：**Segmentation fault**（`timeout` 报核心转储；因 `ulimit -c 0` 无 core 文件落地；主机 ASan 确认 `alloc_outbufs4` `listener.c:364` 越界写）。属 `3702396` 起既有缺陷、issue #33，未在本 head 修复。
- 活服务健康判据（harness 前/后，同 boot）：`malformed_pre_pid=13013 NRestarts=0 failed=0` → `malformed_post_pid=13013 NRestarts=0 active=active failed=0`（同 PID 未重启）；journal 17 条串计数全 **0**（原 7 条反例 + `Refusing to remove/rename`、`signature mismatch`、`unsupported handle`、`unsupported method`、`handles are not supported`、`expected extended method ID`、`Input buffers larger than`、`Could not allocate error output buffers`、`Could not fetch next FastRPC message`、`Expected more input buffers`）；三属性 `b true`；`accelerometer_lines_after=5`；`remoteproc0=running`。

## 5. 恢复验证（stock 读回）

1. `restore`（`runs/20261226T114742/device-restore.log`）：binary 读回 sha `55ac86a0…`（= 起始 `bin.before.sha` / snapshot `bin.sha`）；`registry/DIR`（3 B）与 `registry/sns_reg_version`（9 B）读回；overlay 恢复 4 文件；`-R` manifest `ok=491 fail=0`；测试基线 `sensorspd disabled/inactive`、`iio inactive`、`hexagonrpcd* masked`、`failed=0`；`RESTORE_OK`。
2. `env-restore`（`runs/20261226T114815/`）：`elden-sensorspd` 重新 `enable` → 重启 212 s → 新 boot `91517fe6…`；`baseline-restore-verify`：`manifest_rc=0 ok=491 fail=0`；`bin_sha=55ac86a0…` matches snapshot；`overlay_files=4`；`sensorspd_enabled=enabled active=active NRestarts=0`；`iio_active=active`；三属性均 `b true`；`failed_count=0`；`BASELINE_RESTORE_VERIFY_OK`（成功后删 `$SNAP`）。
3. `final status` + 收尾只读复查（`runs/20261226T115151/`、`runs/final-residual-check.log`）：`backup_exists=no`、`snapshot_exists=no`、`/tmp/hrpcd*` 清空（移除 final status 阶段重下的脚本后 `tmp_hrpcd_after=0`）、11:40 之后无新 core、`hexagonrpcd-pat` 进程 1 个（生产 sensorspd）、`failed=0`、kernel 未变、`remoteproc0=running`。
4. 设备锁：会话内由 `device-lock.sh` 自动释放，`--status` 收尾为 `free`；taskboard 任务租约在 `taskboard done` 释放。

## 6. 未证实 / 未解 / 边界

| 项 | 状态 | 说明 |
|---|---|---|
| DSP 端到端真实畸形 RPC（真机注入） | **未证实** | AP 侧无法注入 FastRPC 反向调用；本轮结论限于新 head listener 代码路径的设备 aarch64 静态桩（23/23）+ 活服务健康读数 |
| listener invalid-request 容错语义（commit 3）维护者接受度 | **未证实** | 上机行为已证；是否保留该 commit 待上游决定（可独立 drop） |
| issue #33 两条既有 OOB（`n_in=0` 读 / 短 `n_out` 写） | **未解** | 新 head 未改 `count_sizes4`/`alloc_outbufs4`；设备 `nin0_rc=0`（UB）、`outbuf_short_rc=139` SIGSEGV 与主机 ASan 一致 |
| 错误回复尾部未初始化 padding（`iobuffer.c` 既有观察） | **未解/观察项** | 本轮设备输出仍可见 `encoded_written < outbufs_len`（如 `def_null_nout2` 16 vs 8、`fread_extra_outbuf` 40 vs 33）；未扩范围修 |
| 测试条件局限 | 说明 | 仅既有 kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、TB322FC 单一设备；未换 kernel/固件/其它 SoC |
| release 交叉构建 14 条既有 warning | **未解**（既有） | 与 20261224 一致（`hexagonrpc.c` 10、`rpcd.c` 1、`test_hexagonfs.c` 3），本 PR 改动面 0 |
| `w` 不截断 / `registry/registry` 目录 / 无 whiteout / B variant | 说明 | 行为同旧 rework（A 基线）；本轮 attach journal `Refusing` 0 次，无 B 触发证据，未上机 B；未改相关代码 |
| 上游 CI（Build+test） | 未运行 | 本地验证不替代上游 CI；本任务无外发 |
| 新 head 二进制与旧 rework 二进制 sha 不同 | 说明 | 新 `4bc00e33…` vs 旧 `fdbf6097…`（大小同 151144 B；源码含 `apps_std.c` 位置式表等 churn，功能行为在本轮上机/单测一致） |

## 7. 证据指针

- 报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`
- 备料/证据目录：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/`
  - 脚本：`device-device.sh`、`device-test.sh`、`run-device-session.sh`、`test_listener_malformed.c`
  - 摘要：`README.md`、`host-checks.txt`、`device-readings.txt`
  - 会话/运行：`runs/20261226T114313-session.log`、`runs/20261226T114313/`（status）、`runs/20261226T114314/`（snapshot，含 `snapshot-root-manifest.sha256`、`snapshot-state.txt`、`snapshot-bin.sha`、`snapshot-overlay.tar`、`snapshot-root.tar`）、`runs/20261226T114319/`（env-enter）、`runs/20261226T114742/`（`device-prep.log`、`device-attach.log`、`device-malformed.log`、`malformed-main.log`、`malformed-nin0.log`、`malformed-outbuf-short.log`、`malformed-journal.log`、`journal-attach.log`、`ssccli.log`、`overlay-after.tar`、`device-restore.log`）、`runs/20261226T114815/`（env-restore）、`runs/20261226T115151/`（final status）、`runs/final-residual-check.log`
- 构建产物（gitignored）：`device/out/hexagonrpc-pr31-rework-20261226/`（`hexagonrpcd-patched.static` sha `4bc00e33…`、`test_overlay.aarch64.static`、`test_apps_std.aarch64.static`、`test_listener_malformed.aarch64.static`、`test_listener_malformed.x86.asan`、`sha256.txt`、`aarch64.txt`、`build/`、`src-static/`、日志）
- 工作树状态：`/tmp/hexagonrpc-pr31-rework-20261226` 未改动、无 staged；仓库内仅新增本报告与上述 artifacts（无 staged）。
