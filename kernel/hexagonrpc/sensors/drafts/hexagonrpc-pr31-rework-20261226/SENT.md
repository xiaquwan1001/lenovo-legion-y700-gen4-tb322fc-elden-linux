# SENT — hexagonrpc PR #31 rework 实际外发（2026-12-27）

- 上游：`linux-msm/hexagonrpc` PR **#31** <https://github.com/linux-msm/hexagonrpc/pull/31>
- 实际 head：`fa08e49ba3dfc7d58cf3529b9279eb3ddb74cb47`；标题：`hexagonrpcd: serve the write side of the file service from a copy-up overlay`
- 本文档记录 **2026-12-27 用户实际外发的精简版正文/评论**（从 GitHub API 回读，见下）。
- 本目录 `PR-BODY.md` / `COMMENT.md` 为投前备料**旧稿**（含过程叙事/逐条 B 数/sha256 等），已被本次实际外发版取代，勿再当现文引用。
- 规则落点：`upstream/etiquette/SKILL.md` §7「PR/MR 正文与 Issue 正文取舍」。

## 实际 PR 正文（回读，head `fa08e49`；2026-12-27T12:35Z 再次精简）

```markdown
The sensors PD rewrites its registry over apps_std on attach, else the
DSP resets the device (#19, #29). This adds the write side; -R stays
read-only: writes copy up into -O and reads come from there.

The overlay lives in the existing mapped file type
(hexagonrpcd/hexagonfs_mapped.c). hexagonfs.c keeps upstream's segment
walker (no global overlay, no vpath, no new file type). Mapped overlay
dirs keep lower/upper dirfds and copy up on write.

Behaviour:
- /persist/sensors and its registry subdir share one sensors directory.
  Declared entries (registry, sns_reg_version, parsed_file_list.csv) keep
  their semantics; undeclared ones (fstempfile, cam_registry_dump.txt)
  are writable under /persist/sensors/...
- 'w' does not truncate the overlay copy (O_TRUNC shrank fstempfile
  6851->699 B and lost accelerometer/proximity).
- registry/registry stays a directory.
- Lower-only files cannot be removed or renamed (-EPERM, matching #21);
  copied-up ones can.
- -O must be creatable and writable by the daemon user.

Listener: raise the encoded input buffer to 512 KiB for the registry
fwrite. Invalid or signature-mismatched requests reply with an error
instead of tearing down the tunnel; that commit is droppable.

Not fixed here, tracked in #33: n_in=0 OOB read, short n_out OOB write.

Testing: meson test 6/6 on x86_64; aarch64 release cross build passes.
On TB322FC: attach PASS (three sensor properties true, ssccli samples,
failed=0, NRestarts=0); restore read back the stock binary and 491/491
manifest files. Listener invalid-request harness: 23/23 (aarch64 static,
same sources).

Assisted-by: pi
Related: #19, #21, #27, #29
```

## 实际评论：Current-head verification（[comment 8114618091](https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-8114618091)，created 2026-12-27T07:14:21Z，updated 10:47:49Z）

```markdown
Current-head verification (fa08e49). Re-ran on the pushed head; an earlier
comment described an unpushed tree.

Device (TB322FC): attach PASS — 4 declared + 7 undeclared registry entries,
HasAccelerometer/HasAmbientLight/HasProximity true, ssccli samples,
failed=0, NRestarts=0. Restore: stock binary sha256 matched, 491/491
manifest files verified. Listener invalid-request harness 23/23 (aarch64
static, same sources; not a DSP end-to-end test).

#33 OOB gaps still reproduce on this head and are not fixed here.

Local: meson test 6/6 x86_64 (MALLOC_PERTURB_=1/255); aarch64 release
cross build passes.

@flamingradian Build+test is still action_required — would you be willing
to look at the new head? The overlay commit is baa006e (standalone); the
two listener commits are droppable.

Assisted-by: pi
```

## 实际评论：回复 flamingradian（[comment 8118404716](https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-8118404716)，2026-12-27T10:46:38Z）

```markdown
> Are you satisfied with this change? This still integrates poorly with the existing code.
> 
> I honestly don't like LLM use so I don't know if improving the code quality will help your contribution be merged, but I'm adding my thoughts just in case others with write access are open to properly reviewing this or if you find it easier to implement properly without an LLM.

@flamingradian On "integrates poorly": the new head (fa08e49) moves the
overlay into hexagonfs_mapped_ops — write/fsync/copy-up live there,
hexagonfs.c keeps upstream's segment walker, no new file type, no global
vpath/overlay layer. The earlier hexagonfs_overlay_ops and overlay.c are
gone. If the structure is still wrong, could you point at the specific
integration point? I'd rather fix that than guess.

On the LLM point: fair. I went back through the code myself to see
where it doesn't fit the existing structure, and trimmed the PR
comments. If there's a specific
integration point that's still wrong, I'd rather fix that than argue.

fa08e49 is the head now,
and the device numbers in my last comment were re-run on it. Build+test
is still action_required — would you be willing to look at the new head?
```

## 相关 Issue #33 实际外发（2026-12-27T12:37Z 更新）

- 上游：`linux-msm/hexagonrpc` issue **#33** <https://github.com/linux-msm/hexagonrpc/issues/33>
- 2026-12-27 更新已删 `Suggested direction: ...` 方案方向句，保留现象/位置/未修声明；当前正文如下：

```markdown
Writing malformed fread-style FastRPC requests to the hexagonrpcd listener hits two out-of-bounds accesses in count_sizes4/alloc_outbufs4; both exist at 3702396.

Observed on device (TB322FC, aarch64 musl, listener.c/iobuffer.c from 3702396 with a stub transport, 23-case matrix) and on host ASan/UBSan:
- fread (sc_method 4) with n_in=0, n_out=2: host ASan heap-buffer-overflow READ of size 8 at hexagonrpcd/listener.c:107 (count_sizes4 reads inbufs[0].p/.s unconditionally). On device the probe returned rc=0 with result=14 outbufs_len=24, i.e. it read stale heap bytes and did not crash.
- fread with n_in=1, n_out=1: host ASan heap-buffer-overflow WRITE of size 8 at hexagonrpcd/listener.c:364 (alloc_outbufs4 writes out[1].s/p past a 16-byte out array); on device the probe died with SIGSEGV (rc=139).

Minimal reading: count_sizes4 neither rejects zero inputs when the definition needs a prim input, nor verifies that REMOTE_SCALARS_OUTBUFS(sc) covers all outbufs the definition requires (OUT_BLOB is not counted); alloc_outbufs4 then indexes past the provided array. 
I did not change upstream code. I can send a patch for the listener validation if you want (separate from PR #31).

Assisted-by: pi coding agent (LLM) — reviewed and edited by the author.
```

## 与旧备料稿的主要删减（按 §7）

- 删 force-push / history rewritten / correction to previous comment / 未推树叙事。
- 删 Cleanup since the reworked tree 整段、逐项 B 数/sha256、14 pre-existing warnings、`reviewed and edited by the author`（正文保留一行 Assisted-by）。
- 删「On the review thread: it no longer applies」替维护者判定线程失效。
- 删「last commit split into three topics with no tree change」拆分细节。
- Behaviour 改为 5 条契约；Testing 压成一段；详细设备读数与两个 bug 确认放评论。
- 2026-12-27 12:35Z 再精简 Testing：删重复的「OOB gaps still reproduce」句与 `MALLOC_PERTURB_=1/255`、逐项 overlay 计数等细节。
