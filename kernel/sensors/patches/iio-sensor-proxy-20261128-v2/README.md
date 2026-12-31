# iio-sensor-proxy 3.9-4elden — B34 follow-up patches (v2)

Upstream: <https://gitlab.freedesktop.org/hadess/iio-sensor-proxy> tag `3.9` (commit `0085ddf`).
Base: the three historical elden patches in `../iio-sensor-proxy-20261128/` (3.9-3elden),
applied unchanged first. The two patches here are on top of that base — apply order:

```
../iio-sensor-proxy-20261128/0001-claim-race-defer-Claim-until-discovery-finished.patch
../iio-sensor-proxy-20261128/0002-light-deadband-rate-limit-light-level-reports.patch
../iio-sensor-proxy-20261128/0003-light-smoothing-median-ema.patch
0001-ssc-guard-null-error-message.patch
0002-main-claim-during-driver-open.patch
```

| file | owner | what |
|---|---|---|
| `0001-ssc-guard-null-error-message.patch` | iio | `drv-ssc-{accel,light,compass,proximity}.c`: 11 `g_warning(... error->message)` sites become `error ? error->message : "UNKNOWN"` (the guard 3.9 already had at `drv-ssc-proximity.c` "Opening" only). libssc 0.4.4 completes failed open/close tasks with `g_task_return_boolean(task, FALSE)` and drops the `GError`, so the sync wrapper leaves `error == NULL`; 3.9 dereferences it. |
| `0002-main-claim-during-driver-open.patch` | iio | closes the remaining upstream #441 window on top of historical 0001: `DEVICE_FOR_TYPE(type)` is still NULL when a `Claim()` is dispatched while an earlier `driver_open()` is inside a blocking libssc sync wait. Guards `driver_set_polling(NULL, ...)` in `client_release()` and in the `Claim()` path, and starts polling after `driver_open()` returns if clients already claimed that type (so the queued invocation is answered). |

Reasoning, evidence and what is deliberately *not* patched (libssc's
`ssc_common_wait_sync_context()` has no timeout; its pure busy-wait is handled in
`../libssc-20261221/`, the no-timeout part is left upstream because an early return would
leave a stack `SyncContext` reachable from a still-pending async callback):
`../../../daily-next/platform/reports/iio-b34-fix-analysis-20261221.md`.

## Build

```sh
SRC_TREE=/path/to/iio-sensor-proxy.git \
  bash build-arm64-deb.sh /tmp/iio-patch-20261128-v2
```

`SRC_TREE` must be a git checkout with tag `3.9`; the script extracts the tag, applies the
five patches above, builds a merged trixie arm64 sysroot (symlink farm of
`$SYSROOT` = `$HOME/elden-cache/sysroot/trixie/root` + the arm64 debs listed in `DEBS`,
downloaded from `deb.debian.org` into `$DEB_DIR` when missing), cross-compiles with meson,
and assembles `artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb`.

Notes on the sysroot: the cached trixie root has glib/gio but no gudev/polkit/libssc
development files; trixie `main` no longer lists `libssc2`, Debian's pool still carries
`0.4.4-2.1` (the version installed on the device). `libssc.pc` is rewritten to drop the
`qmi-glib -> mbim-glib` Requires chain; `-Wl,--allow-shlib-undefined` covers
libssc.so.2's own NEEDED libraries, which resolve on the device at run time.

## Verification (this round, 2026-12-21)

`artifacts/verify-20261221.txt`:

- `artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb` — **47,472 B**,
  sha256 `8e201755de38299b2c4d78057192f9b948f3aa268fcf80c8ee1e844852dbb8b2`
- `artifacts/iio-sensor-proxy-3.9-4elden-arm64.bin` — **156,664 B**,
  sha256 `45d42e5c275bfe2b0cdcec7daf1705536b03daef965c71d8fde3f553bd813ffc`
- ELF aarch64 PIE; NEEDED 9/9 identical to the in-device 3.9-1 binary
  (`dbe9ee03…`); highest GLIBC symbol `2.38` (device has 2.41).
- `-Dwerror=true` cross build: rc=0 (no warnings in the patched tree).
- Static guard control: unguarded `", error->message);` sites in `src/drv-ssc-*.c`
  = **11** on the 3.9-3elden base, **0** on 3.9-4elden.
- Device deployment was **not** done (no package installed, no service restarted).
