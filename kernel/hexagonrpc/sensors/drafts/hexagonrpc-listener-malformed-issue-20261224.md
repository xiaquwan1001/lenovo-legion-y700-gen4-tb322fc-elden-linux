> **2026-12-27 已外发更新**：实际正文已删除 `Suggested direction` 句（其余现象/位置/未修声明保留）；实际回读见 `hexagonrpc-pr31-rework-20261226/SENT.md`。本文件为投前旧稿。

Writing malformed fread-style FastRPC requests to the hexagonrpcd listener hits two out-of-bounds accesses in count_sizes4/alloc_outbufs4; both exist at 3702396.

Observed on device (TB322FC, aarch64 musl, listener.c/iobuffer.c from 3702396 with a stub transport, 23-case matrix) and on host ASan/UBSan:
- fread (sc_method 4) with n_in=0, n_out=2: host ASan heap-buffer-overflow READ of size 8 at hexagonrpcd/listener.c:107 (count_sizes4 reads inbufs[0].p/.s unconditionally). On device the probe returned rc=0 with result=14 outbufs_len=24, i.e. it read stale heap bytes and did not crash.
- fread with n_in=1, n_out=1: host ASan heap-buffer-overflow WRITE of size 8 at hexagonrpcd/listener.c:364 (alloc_outbufs4 writes out[1].s/p past a 16-byte out array); on device the probe died with SIGSEGV (rc=139).

Minimal reading: count_sizes4 neither rejects zero inputs when the definition needs a prim input, nor verifies that REMOTE_SCALARS_OUTBUFS(sc) covers all outbufs the definition requires (OUT_BLOB is not counted); alloc_outbufs4 then indexes past the provided array. Suggested direction: validate counts against the definition before dispatch and reply AEE_EBADPARM when they do not match; no protocol change needed.

I did not change upstream code. I can send a patch for the listener validation if you want (separate from PR #31).

Assisted-by: pi coding agent (LLM) — reviewed and edited by the author.
