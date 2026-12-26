# hexagonrpc PR #31 重构：用户决策落地、B variant 备料、上机验证与生产基线恢复（2026-12-24）

- 状态：**已上机通过**（attach=`ATTACH_RESULT=PASS`；restore=`RESTORE_OK`；生产基线 `BASELINE_RESTORE_VERIFY_OK`；快照/备份已清理）。**未投递**（外发草稿未发布）。
- 设备：本机平板 TB322FC/elden（`ssh 192.168.7.1`），测试全程在既有 kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 上跑；**未切 bootloader、未换 kernel**。
- 前序报告：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261223.md`（HEAD `72e90cb`，基线 `3702396`）
- 默认 A 工作树：`/tmp/hexagonrpc-pr31-refactor`（HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`，tree `b542c72b…`，未改动、无 staged）
- B variant：分支 `variant-b-deferred-truncate` / 工作树 `/tmp/hexagonrpc-pr31-variant-b` / commit `60b097ebc5cfab7fc38e9cac11b2494add49a3f9`（父 `72e90cb`，tree `4afa501b…`）

## 1. 用户决策（已落盘）

| # | 主题 | 决策 | 落点 |
|---|---|---|---|
| 1 | `w` 截断 | 基线 A（不截断）；B deferred truncate 独立 variant 备料；外发草稿明确不选 C 并说明原因（TB322FC：`fstempfile` 6851→699 B、accelerometer/proximity 丢失） | `patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/`；`drafts/hexagonrpc-pr31-refactor-review-20261224.md` §1/§2 |
| 2 | `registry/registry` 形态 | 保持目录形态（固件当目录用：`registry/DIR`、`sns_odp_config_params.bin` 等）；当文件写返回 `-EISDIR` 保持兼容 | 草稿 §1/§2 |
| 3 | whiteout | 暂不加（A）；研究子代理已回填：公开上游无维护者要求 whiteout（lumag PR #21 原话 `-ENOPERM`+SCREAM logs、z3ntu 草案同形），保持 A；仅当日志出现 lower-only remove/rename 且伴随 DSP assert/reset 才考虑 B | 草稿 §1/§2/§3；本报告 §6 |
| 4 | 512 KiB inline inbuf | 保持现状（缓冲已外提），不改分页 | 草稿 §1/§2 |
| 5 | 树/路径变化 | 接受 `/vendor/etc/sensors/registry/config` 移除与 overlay 镜像基准 `<ovl>/persist/sensors/...`；同步上机脚本判据 | `reports/artifacts/hexagonrpc-pr31-refactor-20261224/device-device.sh` |
| 6 | listener 错误 outbuf 形状 | 等上机测试，本轮不改；本轮真机 attach 未触发异常/无 crash（见 §4.5） | 草稿 §2/§3 已回填 |

## 2. Variant B（deferred truncate，默认不启用）

- 语义：`apps_std` 对 `w`/`w+` 向 overlay 传 `O_TRUNC`；`hexagonfs_mapped` 打开宿主文件仍不带 `O_TRUNC`，在 `mapped_ctx` 记 `truncate_pending`，首次 `mapped_write` 前 `ftruncate(fd, 0)` 一次并清标志。`a`/`a+` 走 `O_APPEND`；`r+` 可写不截断；`hexagonfs_openat_write(flags=0)` 维持 A 语义。
- 提交：`60b097e` `variant B: defer w truncate until the first write`；补丁 `patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/0001-variant-B-defer-w-truncate-until-the-first-write.patch`（对 `72e90cb` `git apply --check` 通过）。
- 改动文件：`hexagonrpcd/apps_std.c`、`hexagonrpcd/hexagonfs_mapped.c`、`README.md`、`hexagonrpcd/hexagonrpcd.1`、`tests/test_overlay.c`、`tests/test_apps_std.c`。
- 新增测试：
  - `tests/test_overlay.c:test_deferred_truncate`：`O_TRUNC` 打开不写保留旧内容；首次写替换（`new`+`123` 仅截断一次）；再次 `O_TRUNC` 重开写再替换（`bye!`）；`O_APPEND` 追加不受影响（`bye!END`）。
  - `tests/test_apps_std.c:test_modes_deferred_truncate`：方法 19/34/36 × 模式 `w`（不写保留 `original`）、`w`（写 `hi` 替换）、`w+`（写 `x` 再替换）、`a`（追加 `!`→`x!`）、`r+`（写 `R`→`R!`）。
  - 旧 A 用例（`test_copy_up_and_overlay_first`、`open_matrix` 等）全部保留并通过。
- 测试数字（x86_64，`/tmp/pr31-variant-b-build`）：
  - `ninja` 56 目标 rc=0，日志 `grep -ci warning` = **0**。
  - `meson test --print-errorlogs`：**Ok: 6 / Fail: 0**（iobuffer、hexagonfs、rpcd_builder、hexagonrpc、apps_std、overlay）。
  - `MALLOC_PERTURB_=1`、`MALLOC_PERTURB_=255` 阴性对照同样 **Ok: 6 / Fail: 0**。
- 状态：**未上机验证，默认不启用**；默认 HEAD `72e90cb` 未变。

## 3. 外发 review/PR 草稿

- 路径：`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`（原无 hexagonrpc/pr31 草稿，新建）。
- 内容：英文可外发 comment/cover 草稿（无问候/meta 套话；按 existing file types 重构、overlay 在 mapped 后端、无 vpath/global overlay、A 基线、不选 C 及 TB322FC 6851→699 B/accel+prox 证据、`registry/registry` 目录设计、B 备料未启用、whiteout 调研结论（保持 A，引 lumag/z3ntu 原话）、512 KiB 保持、上机证据已回填）；中文决策记录与待回填项。
- **未发布**；外发前需用户确认。

## 4. 上机备料与上机结果（已上机通过）

### 4.1 脚本

- 目录：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/`（`device-test.sh`、`device-device.sh`、`README.md`、`runs/`）。
- phase 集合（本轮重构/新增）：
  - `status`（只读）
  - `snapshot`（只读状态捕获：binary sha / `-R` 491 文件 manifest+tar / overlay tar / boot-id / uts / 当 boot journal -> `$SNAP`）
  - `env-enter`（`baseline-enter`：disable+stop `elden-sensorspd` -> 重启等新 boot -> `baseline-verify`）与 `env-verify`（重启后单独跑 `baseline-verify`，用于 reboot 等待超时后补验）
  - `prep`（备份 binary/overlay/DIR/sns_reg_version + 空 overlay + 下发新 binary/prep-verify + 两个静态单测）
  - `attach`（单次 attach 检查：overlay 文件与尺寸、7 条 journal 反例串=0、三传感器属性 true、accelerometer>=1、NRestarts=0、failed=0）
  - `restore`（恢复 binary/两个 `-R` 文件/overlay，`-R` manifest 491 校验，删 `$BK`，保留 `$SNAP`）
  - `env-restore`（按快照恢复生产基线 `sensorspd enabled` -> 重启等新 boot -> `baseline-restore-verify` -> 删 `$SNAP` + /tmp 临时件）
- **跨 reboot 修复（本轮）**：设备 `/tmp` 重启即清；`do_env_enter()` 与 `do_env_restore()` 原先在 `reboot_and_wait_new_boot` 后直接 `dctl ssh ... /tmp/hrpcd-pr31-device-test.sh`，导致 `runs/20261224T113517/baseline-restore-verify.log` 报 `sh: 0: cannot open /tmp/hrpcd-pr31-device-test.sh: No such file`。现两个 phase 在重启成功后、验证阶段前均重新 `dctl put $DEVSCR /tmp/hrpcd-pr31-device-test.sh --mode 755`（日志项 `put-device-script-after-reboot`）；dry-run 输出与文件头注释/README 同步说明。其余 phase 不跨 reboot（`all` 的失败回滚在同一 boot 内）。
- 与旧 `hexagonrpc-pr31-20261221/` 差异：
  - `device-test.sh`：`OUT` 改到 `device/out/hexagonrpc-pr31-refactor-20261224`，标题/注释提交号 `7eeb885`->`72e90cb`，phase 扩展为上述集合。
  - `device-device.sh`：overlay 判据基准从 `$OVL/mnt/vendor/persist/sensors/...` 改为 `$OVL/persist/sensors/...`；判据 = 4 条声明项尺寸（`cam_registry_dump.txt>0`、`parsed_file_list.csv>0`、`DIR=3`、`sns_reg_version=9`）+ `undeclared_registry_files >= 1`（早期 111726 那次 attach FAIL 就是旧写死 5 文件判据 `registry/fstempfile`/`registry/registry/DIR` 与重构后形态不符，改判据后 113421 PASS）；journal 反例串里的 DSP 可见路径 `/mnt/vendor/persist/...`（6 处）保持未改。
  - 目录名本轮专属：`BK=/var/lib/hrpcd-pr31-refactor-20261224`、`SNAP=/var/lib/hrpcd-pr31-refactor-20261224-snapshot`；`prep` 对已有 `BK` fail-closed。
- 语法检查：`bash -n device-test.sh`、`sh -n device-device.sh` 通过（含本轮修复后复查）。

### 4.2 aarch64 交叉产物

目录：`device/out/hexagonrpc-pr31-refactor-20261224/`（源码 `src-static` 来自 `git archive 72e90cb`，仅 `libhexagonrpc/meson.build` 临时 `shared_library`→`library` 静态链入，不入提交）。

| 产物 | 大小 | sha256 | 说明 |
|---|---:|---|---|
| `hexagonrpcd-patched.static` | 151144 B | `fdbf6097f940ff25c2c8ed2d50df8d6687fa4f3facd761c382161a1128517b1b` | aarch64 release/static；NEEDED 仅 `libc.so.6`、`ld-linux-aarch64.so.1` |
| `test_overlay.aarch64.static` | 784712 B | `b8ff28348813fb0b8e614186862e83e880fdee4ecf354305c4acf81f9dcad11e` | aarch64 静态；`qemu-aarch64` rc=0 |
| `test_apps_std.aarch64.static` | 788000 B | `e3676bdc0b7a6e84e7fe389a208f5569b73cc00865d81c22b9bba4c4f153cac2` | aarch64 静态；`qemu-aarch64` rc=0 |

- 另存：`aarch64.txt`、`meson-setup.log`、`ninja-build.log`、`test_overlay-build.log`、`test_apps_std-build.log`、`qemu-test_overlay.log`、`qemu-test_apps_std.log`、`sha256.txt`、`build-info.txt`、`src-static/`、`build/`。
- warning 记录（如实）：
  - `meson` 交叉 release 构建日志共 **16** 条 warning：与 2026-12-21 旧日志重复的 14 条（`test_hexagonfs.c`/`rpcd.c` `read()` 返回值、`libhexagonrpc/hexagonrpc.c` maybe-uninitialized）＋ 2 条 `test_overlay.c:193,880` `-Wstringop-truncation`（release 优化触发，已在 `72e90cb` 的测试代码中存在）。
  - 本改造涉及的生产文件（`hexagonfs*.c`/`apps_std.c` 等）在该日志中 **0 warning**；x86 构建（20261223 报告 §2.1）与 B variant 构建均为 0 warning。
  - 两个静态测试二进制以 `-O0 -Wall -Wextra -Wpedantic -Wno-unused-parameter` 编译，各自日志 0 warning。
- `qemu-aarch64` 实跑：`test_overlay.aarch64.static` rc=0；`test_apps_std.aarch64.static` rc=0（输出见 `qemu-test_*.log`；仅 qemu-user，不代表真机）。

### 4.3 dry-run 结果

命令：
```sh
bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/device-test.sh --dry-run all
```
输出摘要（rc=0，未碰设备）：
- `local_binary=.../hexagonrpcd-patched.static sha256=fdbf6097…`
- `local_test=.../test_overlay.aarch64.static sha256=b8ff2834…`
- `device_script=.../device-device.sh sha256=5be4ce4f…`
- sequence：`put device-device.sh -> /tmp/hrpcd-pr31-device-test.sh` → `prep`（依赖+备份+空 overlay）→ `put hexagonrpcd-patched.static` → `prep-verify EXPECT_NEW_SHA=fdbf6097…` → `put test_overlay.aarch64.static` 并运行（expect rc=0）→ `attach`（当时 dry-run 文本写 5 overlay 文件；后来判据改为 4 声明项 + `undeclared>=1`，对应 `device-device.sh` sha `9fc9f9ab…`）→ `get overlay-after.tar` → `restore` → `dry-run OK`。

### 4.4 上机执行记录（2026-12-24，全程 `device-lock.sh` 持锁）

kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（全程未换 kernel、未切 BL）。

| 阶段 | run 目录（`runs/`） | 结果 |
|---|---|---|
| snapshot | `20261224T111125` | `SNAPSHOT_DONE`；snapshot root_files=491、overlay=4；boot_id `67d6e643-d586-4c4f-8e08-e9f792eea7ba`；原基线 `sensorspd enabled/active`、`sync enabled`、`hexagonrpcd* masked`、`failed=0`、`remoteproc0=running` |
| env-enter | `20261224T111145`、`20261224T112129` | `BASELINE_ENTER_DONE`（sensorspd disabled/inactive）；reboot 等待 180/300 s 内未拿到新 boot_id（宿主一度不可达）；后用 `env-verify` 补验 |
| env-verify | `20261224T111605`、`20261224T113415` | `BASELINE_VERIFY_OK`；`new_boot_id=957453a0-ef1d-4704-aa73-dca4f09ca758`、`iio_wait_secs=0`、`failed_count=0` |
| prep/attach/restore（首轮） | `20261224T111726` | `prep`/`restore` 成功；`attach`=`ATTACH_RESULT=FAIL`（仅因旧写死 5 文件判据不符重构后形态：`FAIL missing .../registry/fstempfile`、`.../registry/registry/DIR`）；随后改判据为 4 声明项 + `undeclared>=1` 重跑 |
| **prep/attach/restore（最终）** | **`20261224T113421`** | `PREP_DONE` -> `PREP_VERIFY_OK` -> 两个静态单测 rc=0 -> **`ATTACH_RESULT=PASS`** -> `RESTORE_OK` -> `DONE phase=all attach_rc=0 restore_rc=0` |
| env-restore | `20261224T113517` | `BASELINE_RESTORE_ARMED enabled=enabled`；reboot 212 s 拿到新 boot_id `cd0469bb-1bbb-42ac-84c8-dfe41d6d4c79`；首次 `baseline-restore-verify` 因 `/tmp` 脚本丢失失败（rc=2）-> 修脚本并重跑：**`BASELINE_RESTORE_VERIFY_OK`** -> 清理 `/tmp` 临时件 |

### 4.5 关键数字（`runs/20261224T113421` + `runs/20261224T113517`）

- **attach**（`device-attach.log`）：`ATTACH_RESULT=PASS`；overlay 12 个文件、0 个失败：声明项 `cam_registry_dump.txt=18628`、`parsed_file_list.csv=15719`、`registry/DIR=3`、`registry/sns_reg_version=9`，未声明 registry 文件 **7**（`qsh_camera.dbg_flags` 295、`sns_ccd_v4_0…ccd_te0_sensor0` 880、`sns_ccd_v6_0…ccd_cd0_sensor0` 524、`…ccd_gmd_sensor0` 755、`…ccd_gmd_sensor1` 699、`…ccd_te1_sensor0` 880、`…ccd_te1_sensor1` 1239）；7 条 journal 反例串计数全 **0**；`sync_rc=0`；`iio_active=active`；`HasAccelerometer/HasAmbientLight/HasProximity` 均 `b true`；`accelerometer_lines=5`；`failed_count=0`；`NRestarts=0`；`remoteproc0=running`；`hexagonrpcd*` 保持 masked。
- **prep/restore**：`root_manifest_files=491`；`overlay_backup=4`；新 binary sha `fdbf6097f940ff25c2c8ed2d50df8d6687fa4f3facd761c382161a1128517b1b`（151144 B）；旧 binary sha **`55ac86a038f7fe326049deb7846cc9769536b3df22c1f95cf245d81c7a9c76f2`**（68704 B）；restore `manifest_rc=0 ok=491 fail=0`；`overlay_restored files=4`；`restored_bin_sha=55ac86a0…`；`RESTORE_OK`。
- **生产基线恢复验证**（`baseline-restore-verify-rerun.log`）：`manifest_rc=0 ok=491 fail=0`；`bin_sha=55ac86a0…`（matches snapshot）；`overlay_files=4`；`sensorspd_enabled=enabled active=active NRestarts=0`；`iio_active=active`；三属性均 `b true`；`failed_count=0`；**`BASELINE_RESTORE_VERIFY_OK`**（成功后脚本删 `$SNAP`）。
- **最终状态**（`final-status.log`，boot_id `cd0469bb-1bbb-42ac-84c8-dfe41d6d4c79`）：`sensorspd enabled/active`、`sync enabled`、`iio active`、`hexagonrpcd* masked`、`failed=0`、`bin_sha=55ac86a0…`、`root_files=491`、`overlay_entries=4`、`backup_exists=no`、`snapshot_exists=no`、`remoteproc0=running`、`fastrpc_node=present`；`/tmp/hrpcd*` 已清空（`NO_TMP_HRPCD_FILES`）。
- **设备侧静态单测**：`device-test-overlay` rc=0（含 6 条 `Refusing to remove/rename …: it only exists in the read-only tree` 预期日志）；`device-test-apps-std` rc=0。
- **`Refusing to remove/rename` 在真机 daemon 日志中未出现**：`journal-attach.log` 里 `grep -c Refusing` = **0**（即 attach 期间 DSP 未对 `-R`-only 文件调 `fremove`/`frename`；该串只出现在两个模拟单测的预期输出里）。

## 5. 未验证 / 待回填

1. **真机 attach 已过，但测试条件需注明**：本次在既有 kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 上的新 boot 跑（未切 BL、未换 kernel），不代表其它 kernel/固件版本。
2. **B variant（未上机，未启用）**：deferred truncate 仅在主机 x86 测试验证；本轮 attach 日志未出现 lower-only remove/rename，暂无转 B 的触发证据（判据见 §6），保持 A。
3. **whiteout**：研究结论已回填到草稿与本报告 §6；保持 A（未实现）。
4. **listener 错误 outbuf 形状**：本轮真机 attach 未触发异常/无 crash（服务 `active`、`NRestarts=0`、journal 反例串=0）；未构造畸形 RPC 专项测试，仍属未专项覆盖。
5. **`registry/registry` 当文件写**：仍 `-EISDIR`，按用户决策保持。
6. **release 交叉构建 2 条 `test_overlay.c` `-Wstringop-truncation`**：来自 `72e90cb` 现有测试代码，未在默认 HEAD 上改动；如需清理另开 commit。
7. **`test_apps_std.aarch64.static` 已接入设备流程**：本轮 `prep` 实际下发并在设备上跑过，rc=0（此前仅主机 qemu）。
8. **未投递、未发上游评论**：外发草稿待用户确认与上机证据回填后由用户决定。

## 6. whiteout 调研结论（回填）

来源：并行研究子代理（`e6721655-5e09-4bc5-91db-faea50d58ce1_researcher_output.md` 摘要；公开引用以原文链接为准，不把内部 review 说法当公开上游立场）。

- **公开上游无维护者要求 whiteout**：
  - lumag（PR #21，2026-05-27）：对 `/usr/share/qcom` 原件被 unlink 时“just error out and return `-ENOPERM` and SCREAM to the logs”（[pull/21#issuecomment-4558878429](https://github.com/linux-msm/hexagonrpc/pull/21#issuecomment-4558878429)）。
  - z3ntu 草案（PR #21，2026-03-25）：只删 overlay 副本、lower-only 删除直接报错作起步方案，whiteout 式能力列为后续（[pull/21#issuecomment-4124623447](https://github.com/linux-msm/hexagonrpc/pull/21#issuecomment-4124623447)）。
  - flamingradian 在 PR #31 两次反对“新 file type / 复杂 overlay”（`discussion_r4728000684`、`issuecomment-8010205481`）；下游仓（omarchy-mobile、home-manager、nixos-xiaomi-sweet、pocketblue）均未实现 whiteout。
- **当前 A 语义**：lower-only `remove`/`rename` 返 `-EPERM` 并在日志打 `Refusing to remove/rename …: it only exists in the read-only tree`；overlay 副本删除/改名后 lower 原件重新可见（`tests/test_overlay.c:415` 明文断言）；README/man 已写明。
- **本轮实测**：真机 attach journal 中该用例 0 次（`Refusing` 只出现在两个模拟单测里）。
- **决定**：**保持 A**。仅当后续日志出现 lower-only remove/rename（`Refusing … read-only tree`）**且**伴随 DSP assert/reset 或 registry 初始化/传感器异常时，才考虑以独立后续 PR 补 B（deleted marker）。
- 备注：“reviewer 指出无 whiteout 时 lower 原件会重现”在公开 GitHub 未找到出处（搜索 0 结果）；上面把“行为事实”与“维护者要求”分开写。

