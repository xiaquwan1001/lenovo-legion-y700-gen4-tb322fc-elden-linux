# hexagonrpc PR #31（72e90cb）畸形 RPC 专项上机备料（2026-12-24）

- 状态：**已上机完成**；主矩阵 23/23 PASS，活服务健康判据 PASS，生产基线恢复 `BASELINE_RESTORE_VERIFY_OK`。结果见 `kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md`。
- 设备实跑：会话日志 `runs/20261224T164238-session.log`；关键 run 目录：
  - `runs/20261224T164239`：snapshot（设备时钟比宿主慢约 18 min，`snapshot-state.txt` 的 `date_utc` 以设备时钟为准）
  - `runs/20261224T164244`：env-enter（disable sensorspd + reboot + baseline-verify；reboot 212 s）
  - `runs/20261224T164815`：prep / attach / **malformed** / restore
  - `runs/20261224T164848`：env-restore（arm + reboot 211 s + baseline-restore-verify + cleanup）
  - `runs/20261224T165223`：最终 status
- 上游源码：`/tmp/hexagonrpc-pr31-refactor` HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`（**未改动**，无 staged）；harness 不进上游工作树。
- 产物（`device/out/hexagonrpc-pr31-malformed-rpc-20261224/`，gitignored）：
  - `test_listener_malformed.aarch64.static` sha256 `37a6ef78166142e84acf5b9d904225a7276903e4f9b3a3f3bb07758474d4af32`
  - `test_listener_malformed.x86.asan` sha256 `beaa2c4c0da18623a26ecf2f90b0cc22d184e0d9e5fb832e1be868a5655bb752`
  - `hexagonrpcd-patched.static` sha256 `fdbf6097f940ff25c2c8ed2d50df8d6687fa4f3facd761c382161a1128517b1b`（沿用 20261224 重构轮同源产物）
  - `test_overlay.aarch64.static` sha256 `b8ff28348813fb0b8e614186862e83e880fdee4ecf354305c4acf81f9dcad11e`
  - `test_apps_std.aarch64.static` sha256 `e3676bdc0b7a6e84e7fe389a208f5569b73cc00865d81c22b9bba4c4f153cac2`
- 文件：
  - `test_listener_malformed.c`：独立桩测 harness（同源编译 72e90cb 的 `listener.c`/`iobuffer.c`/`interface/apps_std.c`/`interface/adsp_listener.c`，stub `hexagonrpc()` 代替 `/dev/fastrpc-adsp`；模式 `main`/`nin0`/`outbuf-short`）。
  - `device-device.sh`：设备侧 POSIX sh（复用 20261224 重构轮 snapshot/env-enter/prep/attach/restore/env-restore，新增 `malformed` phase；本轮专用 `BK=/var/lib/hrpcd-pr31-malformed-20261224`、`SNAP=/var/lib/hrpcd-pr31-malformed-20261224-snapshot`）。
  - `device-test.sh`：宿主 wrapper（`--dry-run/--apply`，新增 `malformed` phase；`all` = prep → attach → malformed → restore）。
  - `run-device-session.sh`：在**单个** `device-lock.sh -w 7200` 内串行执行 status→snapshot→env-enter→all→env-restore→status 的会话脚本。
  - `host-checks.txt`：主机 x86 ASan/UBSan/LSan 与 qemu-aarch64 预检命令+读数。
  - `runs/`：各 phase 原始日志与快照（`snapshot-root-manifest.sha256` 等）。

## 重跑方式（全部在 device-lock 内）

```sh
device/scripts/device-lock.sh -w 7200 bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224/run-device-session.sh
# 或单阶段：
bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224/device-test.sh --dry-run all
bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224/device-test.sh --apply restore
```

## 重新构建 harness（主机侧）

```sh
SRC=/tmp/hexagonrpc-pr31-refactor
ART=kernel/sensors/reports/artifacts/hexagonrpc-pr31-malformed-rpc-20261224
OUT=device/out/hexagonrpc-pr31-malformed-rpc-20261224
# host ASan
gcc -fsanitize=address,undefined -fno-sanitize=alignment -g -O1 -Wall -Wextra -Wno-unused-parameter \
  -I$SRC/hexagonrpcd -I$SRC/include -o $OUT/test_listener_malformed.x86.asan \
  $ART/test_listener_malformed.c $SRC/hexagonrpcd/listener.c $SRC/hexagonrpcd/iobuffer.c \
  $SRC/hexagonrpcd/interface/apps_std.c $SRC/hexagonrpcd/interface/adsp_listener.c
# aarch64 static
~/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc -static -O2 -Wall -Wextra \
  -Wno-unused-parameter -I$SRC/hexagonrpcd -I$SRC/include \
  -o $OUT/test_listener_malformed.aarch64.static \
  $ART/test_listener_malformed.c $SRC/hexagonrpcd/listener.c $SRC/hexagonrpcd/iobuffer.c \
  $SRC/hexagonrpcd/interface/apps_std.c $SRC/hexagonrpcd/interface/adsp_listener.c
```

## 边界说明

- 真机运行中的 patched daemon 无法从 AP 侧注入畸形 RPC（FastRPC 反向隧道只能由 DSP 发起）。`malformed` phase 因此运行**独立 aarch64 静态桩进程**（与 72e90cb 同源 listener 代码）驱动畸形请求矩阵，同时在活服务运行期间前后比对 PID/NRestarts/failed/journal/传感器采样。
- 两个诊断 probe（`nin0`、`outbuf-short`）**不计入 PASS 判据**，只如实记录设备 rc：设备上 `nin0_rc=0`（未崩溃但主机 ASan 证实越界读）、`outbuf_short_rc=139`（SIGSEGV，主机 ASan 证实越界写）。详见报告 §4。
