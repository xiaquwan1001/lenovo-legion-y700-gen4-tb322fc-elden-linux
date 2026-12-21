# libssc v0.4.4 — B34 patches (spin / UAF / GError)

Upstream: <https://codeberg.org/DylanVanAssche/libssc> tag `v0.4.4` (commit `0cf77b9`, 2026-06-27),
the source of Debian trixie's `libssc2 0.4.4-2.1` installed on the device
(`libssc.so.2` sha256 `c45bc140…`). Upstream `#129` (GError propagation) and `#133` were merged
after v0.4.4 and are not in the release.

| file | what | evidence |
|---|---|---|
| `0001-sensor-fix-use-after-free-on-failed-enable-disable.patch` | `libssc-sensor.c`: `sensor_open_ready()` / `sensor_close_ready()` called `g_task_return_error(task, error)` and then `g_debug("...: %s", error->message)`. The error is owned by the task from that point; when the task completes synchronously (nested main-context dispatch) the propagated error is freed in the ready chain, so the following `g_debug` reads freed memory. Log before handing the error over. | **real SIGSEGV core**: fault injection on the device produced `SIGSEGV_MAPERR` (coredump `b39aa66d…`, pid 157079, 1.2 MiB) with top frames `__vasprintf_chk <- g_log <- libssc+0x9744`, format `"Sensor enable request failed: %s"`. Device disassembly (`device/out/denial-sensors-20261218/libssc.dis.txt`): `0x9718 bl g_task_return_error` then `0x9728 ldr x0,[sp]` / `0x9738 ldr x3,[x0,#8]` / `0x9740 bl g_log`. Host ASAN reproduction: `artifacts/probe-uaf-sync.c` → `heap-use-after-free` (`artifacts/probe-uaf-sync-output.txt`). |
| `0002-sensor-propagate-GError-from-open-close-ready.patch` | `libssc-sensor-{accelerometer,compass,gyroscope,light,magnetometer,proximity}.c`: the 12 `<type>_{open,close}_ready()` failure branches completed the task with `g_task_return_boolean(task, FALSE)` and dropped the `GError` (local `g_autoptr`), so `*_sync()` returned FALSE/NULL with `*error` left NULL. Propagate the error when present (`g_task_return_error(task, g_steal_pointer(&error))`), keep the boolean fallback otherwise. | Upstream `#129` ("iio-sensor-proxy crashes (SIGSEGV on error->message) when the SLPI briefly does not answer"); source read of both v0.4.4 and iio 3.9 (`drv-ssc-*.c` dereferences `error->message` on FALSE). |
| `0003-common-block-in-main-context-while-waiting.patch` | `libssc-common.c`: `ssc_common_wait_sync_context()` calls `g_main_context_iteration(default, FALSE)` — with `may_block=FALSE` a missing async reply means a tight zero-timeout `ppoll()` loop at ~100% of one CPU core. Change to `TRUE`: block until a source is dispatched, then re-check `finished`. Wait-until-complete semantics unchanged; **no timeout** is added (returning early would leave a stack `SyncContext` referenced by a still-pending callback). | **strace/gdb**: 186,605 `ppoll` in 3.082 s and 393,021 in 11.046 s, 99.99% of syscall time; main thread `ppoll <- g_main_context_iteration <- libssc+0x8314 <- ssc_sensor_proximity_open_sync+0x5c <- iio+0xd8a4`; 12-20 instance consumed 3h24m25.853s CPU / 3h24m52.940s wall (99.8%). Disassembly `+0x830c` loads `w1=#0`. |

Apply order is 0001..0003 on tag `v0.4.4`.

## Verification (2026-12-21)

- Patches apply cleanly to a pristine `v0.4.4` archive (`patch -p1`).
- Cross build for trixie arm64 (`/tmp/b34-fix/sccbuild`, meson + `protoc-gen-c 1.5.1`,
  sysroot = cached trixie root + arm64 debs incl. `libqmi-glib-dev 1.36.0`): compile rc=0,
  including the in-tree tests and mocking server.
- `tests-no-service` run under `qemu-aarch64 -L <sysroot>`: `ok 1 /libssc/sensor/no-service`.
- `artifacts/probe-uaf-sync.c` (ASAN): heap-use-after-free on `error->message` after
  `g_task_return_error` when the completion callback propagates+frees the error — matches
  the device core ordering.

Not done: installing the rebuilt `libssc.so.2` on the device (no deployment this round);
no `.deb` is rebuilt here: the packaged build needs Debian's `debian/` directory, so a
proper package has to be built from Debian's source (`apt-get source libssc`, version
`0.4.4-2.1`) with these patches applied.
