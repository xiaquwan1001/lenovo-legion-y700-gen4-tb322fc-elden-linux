# B1-B · Q6APM command errors and shared graph lifetime

**2 unsigned drafts, 2/2 replayed, 0 builds, 0 device runs.** Review
[1: ADSP readiness](0001-ASoC-qcom-qdsp6-q6apm-reject-failed-state-queries.patch)
independently of
[2: graph open and last put](0002-ASoC-qcom-qdsp6-q6apm-serialize-graph-opens-and-handle-errors.patch).
Both apply alone; use numerical order for the series. These are offline,
AI-assisted diffs with proposed messages, not attributed commits or mail.
No sign-off, approval, hardware result or Fixes attribution is implied.

## Source and duplicate check (2026-12-31 UTC)

- Target: `f69035c81d74357401522b7e4275fa6d7f482a85`. Comparison only:
  vk216 `69c52fc0380212b626d5ee5d3fe4b1ee96a75790`. Used explicit Git
  objects, not the checkout. Paths below are relative to
  `sound/soc/qcom/qdsp6/` unless qualified.
- Compared the target sources and the target-to-vk216 diff with the
  [r80 draft](../r80-q6apm-check-20261211/README.md),
  [H03 review](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/result.md)
  and [downstream review](../../../upstream/reports/vk216-downstream-review-20261231.md).
  Both unchecked calls remain in the target. The old combined patch still
  applies but is not safe to reuse. H03's object builds concern a different
  tree. The earlier Patchwork search is historical; no live checks of lore,
  maintainer trees or pending series here. Recheck before submission.
- No changes to service selection, routing, DAI, topology or board files.
  The only target files changed are `q6apm.c` and `q6apm.h`.

## 1. A failed query is not a positive state

Target `q6apm.c:145–163,958–970`: an allocation error is already returned
as a negative integer, which converts to true. A send error or timeout is
instead discarded, allowing an earlier positive `apm->state` to escape.
`audioreach.c:577–621` returns zero on success and negative errors including
`-ETIMEDOUT`. The state response updates the field in the callback. The
basic-result switch does not handle GET_SPF_STATE; do not assume it reports
an immediate DSP rejection for that opcode.

Patch 1 returns a command error before reading the field and checks the
signed helper result against zero. With no APM, allocation failure, failed
send, timeout or successful state 0, readiness is false. A successful positive
state yields true. This is a source-level case analysis. `q6prm.c:235–238`
can defer probe; the initial query in `apm_probe()` remains non-fatal.

**Separate lifetime issue:** unlike vk216, the target publishes `g_apm` before
component registration and population succeed, and does not serialize its
read with removal (`q6apm.c:911–936`). Probe failure can leave a stale pointer;
removal can race a query. Patch 1 assumes a live instance. It does not
address publication, teardown or multi-instance selection.

## 2. Why rollback requires exclusion

Target `q6apm.c:43–95,126–142,727–803`:

1. A inserts a pointer, unlocks, initializes its kref and sends GRAPH_OPEN.
   B can observe the pointer before kref initialization, or acquire a
   reference after initialization but before A sends. In the latter case,
   r80 removes and frees B's object if A's command fails. Removing the IDR
   entry only prevents **future** lookups.
2. B can also find a pointer, drop the lookup lock and stall before
   `kref_get()`. A's last put can then close, remove and free it. Even moving
   the get under that lock alone leaves a zero-count window while the
   release callback is running and the ID remains visible.

Patch 2 reuses the unused `cmd_lock` slot as a per-APM `graph_lock`. Initialize
it before publishing driver data. Initialize the kref before reserving the
ID; the entry cannot be acquired by another opener until unlock. On failure
remove it under the same lock, free the packet and graph, and propagate the
errno through the existing `ERR_CAST` path. No port has been allocated yet.
PCM, compressed and LPASS callers already check `IS_ERR`.

Unlike vk216's `kref_get_unless_zero()` / `-EBUSY` path, both puts (client
allocation/port unwind and normal close) take the mutex **before** decrement.
A racing get either increments a live count or waits for CLOSE and removal.
The release callback asserts lock ownership; the guard retains the mutex in
the APM, not in the graph being freed. There is no new transient busy error.
This serializes all graph IDs on one APM, including waits for the DSP.

Lock order is `graph_lock` then `apm->lock`: the synchronous sender takes the
latter itself. Reusing it for the entire open would recurse. The static
reply callback takes neither graph mutex nor a graph reference. The new
lock is not held across `gpr_free_port()` or its RX workqueue flush.

## Checks and remaining evidence

In isolated temporary copies, compared both replay inputs byte for byte
with `git show <target>:<path>`. Used a private scratch Git index for the
baseline only. All final commands below exited 0:

- For each patch in order: `git apply --check`, `git apply` and
  `git diff --check` against the initial files. Both final files matched
  the edited copies with `cmp`. Aggregate +40/−33; final Git blob IDs:
  `a2299a1b81458e293c37c6c74f51f19e3757527e` (C),
  `cc474e90f833acc782c9d5b7c4024e2049eece7b` (header).
  Also checked and applied patch 2 alone on fresh target files.
- Target `scripts/checkpatch.pl --no-tree --strict --no-signoff`: 25 and
  127 lines, each 0 errors / 0 warnings / 0 checks. Repeated with the target
  type-macro list after an initial missing-list notice.
  [msg-style-check.py](../../../upstream/scripts/msg-style-check.py) on
  both patches: GREEN (6 and 11 nonempty lines of prose).
- Text-only ordering checks on five copies (1 = matching code shape):

| Input | Return error and require positive state | Locked lookup, init before insert, rollback | Both puts via locked helper and asserted release |
|---|---:|---:|---:|
| Target | 0 | 0 | 0 |
| Target + r80 | 1 | 0 | 0 |
| Target + 1 | 1 | 0 | 0 |
| Target + 2 | 0 | 1 | 1 |
| Target + 1 + 2 | 1 | 1 | 1 |

**未证实 / 未上机 / 未部署.** No execution of kernel code. The table does
not exercise interleavings. Before relying on these drafts, build the
affected objects and test failed state queries after a positive response,
two simultaneous opens with a failed first OPEN, client/port allocation
failure, and last close versus reopen under lockdep and KASAN. Check lock
latency across IDs. The sender waits up to `5 * HZ` per command and matches
opcodes, not generations. Timeout does not prove remote rollback; a late
reply may overlap a retry. CLOSE errors are still ignored. This patch does
not pin topology data against unload (`topology.c:1093–1124`), serialize
`start_count`, or prove callback safety during service removal.
