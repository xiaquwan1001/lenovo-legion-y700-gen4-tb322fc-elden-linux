# libssc synchronous wait: single-variable host experiment (2026-12-28)

**Conclusion:** with a normal 250 ms asynchronous completion, changing only `g_main_context_iteration(..., FALSE)` to `TRUE` removed the busy-spin in the controlled host probe. The wait remained ~250 ms and returned successfully in all 4 ABBA runs; mean thread CPU time fell from **249,993.5 µs** to **43 µs**, and mean GLib poll calls from **836,549** to **1**. This is a host-only reproduction of the waiting mechanism, not a claim that the one-line change is ready for all libssc callers.

## Scope and controls

- Upstream repository: `DylanVanAssche/libssc`, commit `61d3f4676e2bc88f2b1465bba8c411abd96d6764` (`main` at the time of the experiment).
- Only variable: `g_main_context_iteration(g_main_context_default(), FALSE)` versus `TRUE` in `ssc_common_wait_sync_context()`; source, probe, compiler, GLib, and 250 ms reply timer were otherwise held constant.
- A: pristine upstream `main` (`FALSE`).
- B: only `kernel/sensors/patches/libssc-20261221/0003-common-block-in-main-context-while-waiting.patch` (`TRUE`). No timeout or error-handling change was added.
- Probe: real `src/libssc-common.c` and `src/libssc-common-private.h`, a `GTask` completed by `g_timeout_add(250, ...)`, thread CPU time from `CLOCK_THREAD_CPUTIME_ID`, wall time from monotonic clock, and a wrapped default-context `GPollFunc` counting total polls and `timeout=0` polls.
- Order: A, B, B, A, to reduce ordering effects.
- Host: x86_64, `cc` 15.2.0-16ubuntu1, GLib/GIO 2.88.0.

## Results

| arm | wait delay | thread CPU time | GLib poll calls | `timeout=0` calls | result |
|---|---:|---:|---:|---:|---|
| A / upstream | 250 ms | 250,000 µs | 841,049 | 841,049 | `reply=ok` |
| B / `0003` only | 250 ms | 69 µs | 1 | 0 | `reply=ok` |
| B / `0003` only | 250 ms | 17 µs | 1 | 0 | `reply=ok` |
| A / upstream | 250 ms | 249,987 µs | 832,049 | 832,049 | `reply=ok` |

Means by arm:

- A: **249,993.5 µs** thread CPU time; **836,549** GLib poll calls; all polls had zero timeout.
- B: **43 µs** thread CPU time; **1** GLib poll call; zero zero-timeout polls.
- B versus A: **99.9828% lower** thread CPU time and **99.99988% fewer** GLib poll calls in this probe.

The wall-clock wait was approximately 250 ms for every arm. All 4/4 runs asserted that the context finished, the expected `GTask` was returned, and the boolean result was successful.

## Reproduction

From the repository root:

```bash
bash sensors-userspace/scripts/libssc2-deb-20261228/sync-wait-ab.sh \
  /path/to/libssc-checkout \
  /path/to/unpacked-dev-headers/usr/include
```

The script pins and archives commit `61d3f4676e2bc88f2b1465bba8c411abd96d6764`, creates pristine and patched temporary trees without changing the checkout, compiles both arms, and runs them in ABBA order. The second argument must contain `libqmi-glib/`, `libqrtr-glib/`, and `libmbim-glib/` headers; `/usr/include` is sufficient on a host with those development packages.

The probe source is `sensors-userspace/scripts/libssc2-deb-20261228/sync-wait-probe.c`. The candidate patch is:

```text
kernel/sensors/patches/libssc-20261221/0003-common-block-in-main-context-while-waiting.patch
```

The recorded run below was reproduced on 2026-12-28 at 15:06:01–15:06:03 UTC against `/tmp/libssc-fork` and the unpacked headers at `/tmp/libssc-pathb-20261228/work/debs-x/usr/include`; it exited 0.

## Raw evidence

- Original 4-run output: `artifacts/libssc-sync-wait-single-variable-20261228/sync-wait-main-original.txt` (also retained in the combined ppoll artifact directory)
- Reproduced raw command output: `artifacts/libssc-sync-wait-single-variable-20261228/sync-wait-ab-rerun.txt`
- Call-site inventory: `artifacts/libssc-sync-wait-single-variable-20261228/call-sites.txt`
- Script: `scripts/libssc2-deb-20261228/sync-wait-ab.sh`
- Probe: `scripts/libssc2-deb-20261228/sync-wait-probe.c`

## Interpretation and limits

This isolates the busy polling behavior during a **normal delayed completion**. It does not prove that the candidate is safe when another thread owns or is concurrently using the default `GMainContext`, when a caller nests a main loop, or in every multi-threaded scheduling arrangement. It does not add a timeout and does not solve a firmware request that never produces a completion; the wait can still remain indefinite, but it no longer consumes a CPU core merely while waiting. Those cases require separate validation before a PR.

The upstream source inventory found **20 call sites** of this helper (22 matches including its declaration and definition), covering the synchronous client and sensor wrappers. This experiment does not treat the unrelated device-level three-patch ppoll comparison as a single-patch attribution.

## Upstream reporting boundary

This material supports an independent issue titled **“Synchronous APIs busy-spin while waiting for asynchronous completion”**, with references to #130 and #133. It should remain separate from #143/message 130. No issue, PR, or comment is sent by this report. The upstream request that humans write and test submissions still applies; any future report or PR must be edited and re-tested by the author, with AI assistance disclosed as appropriate.
