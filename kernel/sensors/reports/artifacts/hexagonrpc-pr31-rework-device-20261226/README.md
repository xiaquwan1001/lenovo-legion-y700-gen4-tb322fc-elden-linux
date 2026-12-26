# hexagonrpc PR #31 clean-rework (0caaeaa) 上机备料与证据（2026-12-26）

- 状态：**已上机通过**。报告：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`。
- 设备：TB322FC/elden（`root@192.168.7.1`），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（未换 kernel、未切 BL）。
- 上游源码：`/tmp/hexagonrpc-pr31-rework-20261226` branch `writable-overlay-rework` HEAD `0caaeaa31937a8d00b4007464b22090920ed8e74`（tree `a5d10ac2047786fb5f2698b6822fd3cc757b17e9`，5 commits，未改动、无 staged）。
- 产物（gitignored）：`device/out/hexagonrpc-pr31-rework-20261226/`
  - `hexagonrpcd-patched.static` 151144 B sha256 `4bc00e33c03e67e3996eb55968dacd96fceff5e13b3b02536e8906a58d40a22b`（aarch64 release；NEEDED `libc.so.6` + `ld-linux-aarch64.so.1`）
  - `test_overlay.aarch64.static` sha256 `a1f78a1ecdd1166315c5e6e31cdc11289a9503cf649aecbc6df81c2b3ef97628`
  - `test_apps_std.aarch64.static` sha256 `e72d6d5382be0a48a99449a0c915e87ffaf18cb5c074c9949ed30609d976d485`
  - `test_listener_malformed.aarch64.static` sha256 `37a6ef78166142e84acf5b9d904225a7276903e4f9b3a3f3bb07758474d4af32`（与 72e90cb 同源 listener.c/iobuffer.c/interface 未变，字节相同）
  - `test_listener_malformed.x86.asan` sha256 `b2f3ec53f595d0b40e801ddaaad94fc29d72f744d455429550ac9b55ea70dd01`
  - 构建日志：`meson-setup.log`、`ninja-build.log`、`test_overlay-build.log`、`test_apps_std-build.log`、`malformed-*-build.log`、`qemu-test_*.log`、`host-malformed-x86-asan-main.log`
- 文件：
  - `device-device.sh`：设备侧 POSIX sh（status/snapshot/baseline-enter/baseline-verify/prep/prep-verify/attach/malformed/restore/baseline-restore/baseline-restore-verify）。本轮专属 `BK=/var/lib/hrpcd-pr31-rework-20261226`、`SNAP=/var/lib/hrpcd-pr31-rework-20261226-snapshot`。
  - `device-test.sh`：宿主 wrapper（`--dry-run/--apply`；`all` = prep → attach → malformed → restore，失败自动 restore）。
  - `run-device-session.sh`：在**单个** `device-lock.sh -w 7200` 内串行 status→snapshot→env-enter→all→env-restore→status；本版同时 tee 到 stdout（便于长调用看进度）。
  - `test_listener_malformed.c`：复用 20261224 畸形 RPC 桩测 harness（未改）。
  - `host-checks.txt`：主机 ASan/UBSan、qemu-aarch64 预检读数。
  - `device-readings.txt`：设备关键日志逐字摘录（可入库证据）。
  - `runs/`：会话与各 phase 日志；`runs/20261226T114313-session.log` 为全会话日志；`runs/final-residual-check.log` 为收尾只读复查。

## 重跑方式（全部在 device-lock 内；需先持 taskboard device:1 租约）

```sh
device/scripts/device-lock.sh -w 7200 bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/run-device-session.sh
bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/device-test.sh --dry-run all
```

## 重新构建（主机侧）

```sh
OUT=device/out/hexagonrpc-pr31-rework-20261226
mkdir -p $OUT/src-static
git -C /tmp/hexagonrpc-pr31-rework-20261226 archive 0caaeaa31937a8d00b4007464b22090920ed8e74 | tar -x -C $OUT/src-static
cp device/out/hexagonrpc-pr31-refactor-20261224/aarch64.txt $OUT/aarch64.txt
# copy-only patch in src-static: libhexagonrpc/meson.build shared_library('hexagonrpc' -> library('hexagonrpc'
cd $OUT && meson setup build src-static --cross-file aarch64.txt -Dbuildtype=release \
  -Ddefault_library=static -Dlibexecdir=lib -Dprefix=/usr && ninja -C build
```

（静态单测与 malformed 编译命令见 `host-checks.txt` / 20261224 malformed README。）
