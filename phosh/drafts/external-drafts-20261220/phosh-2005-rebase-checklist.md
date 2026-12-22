# phosh!2005 — local rebase + push checklist

- Status: **NOT PUSHED** — host-side preparation and local dry-run only. Push remains a human-gated outbound action.
- Target MR: `World/Phosh/phosh!2005` (fork branch `monitor-power-mode-unavailable`).
- Remote state at prep: `approved=true` (guidog, 2026-12-19T17:47:23Z), `detailed_merge_status=need_rebase`,
  `merge_status=can_be_merged`, `has_conflicts=false`, 0 unresolved.
- Target base: upstream `main` at `54706408bf1c37cf44e8b75929c62ca09e1938bc` (2026-12-19T18:32Z).
- Source branch head at prep: `521037e5246085a9c6217db21d1271f1b21ba214` (2 commits on old base `cb545cc5`).
- Diff scope: only `src/monitor/monitor.c` (+43 / -9 over old base).

## 1. Local dry-run validation (done this turn, in a clean temporary repo, no push)

Commands used conceptually (clean temp dir; fetched only read-only refs from fork and upstream):

```sh
TMP=$(mktemp -d /tmp/phosh2005-rebase.XXXXXX)
git init -q "$TMP"
git -C "$TMP" fetch -q git@gitlab.gnome.org:xuqianhui1001/phosh.git \
  refs/heads/monitor-power-mode-unavailable:refs/heads/mr
git -C "$TMP" fetch -q git@gitlab.gnome.org:World/Phosh/phosh.git \
  refs/heads/main:refs/heads/upstream-main
git -C "$TMP" switch -q -c rebase-check mr
git -C "$TMP" -c user.name=validate -c user.email=validate@local rebase upstream-main
git -C "$TMP" log --oneline -4
git -C "$TMP" diff --stat upstream-main..HEAD
git -C "$TMP" diff --name-only upstream-main..HEAD
git -C "$TMP" range-diff cb545cc5..mr upstream-main..HEAD
```

Observed results:

- Rebase applied both commits cleanly, **0 conflicts**.
- Rebased commit set (temporary hashes, local only): `f89ec526` + `9b1f8f03`; upstream base `54706408`.
- `git diff --name-only upstream-main..HEAD` → `src/monitor/monitor.c` only.
- `git diff --stat upstream-main..HEAD` → `1 file changed, 43 insertions(+), 9 deletions(-)`.
- `range-diff cb545cc5..mr upstream-main..HEAD` → `1: = 1:`, `2: = 2:` (both commits patch-identical).
- Combined patch-id (old vs rebased): `5025fdd1cf99889aebcfbaab4aaea8b935d2bddd`, identical.
- Temp repo was under `/tmp`; no push, no upstream changes, existing working checkouts untouched.
- Not run in dry-run: full build, unit tests, or MR pipeline after rebase.

## 2. Preconditions to re-check before any push (human gate)

1. Re-fetch fork branch and upstream `main`; confirm branch head is still `521037e…` and record the
   current `main` head. If `main` advanced beyond `54706408`, rebase onto the new head and repeat the
   diff/range-diff checks in §1.
2. Re-check MR state read-only: `approved=true` if possible, `has_conflicts=false`, 0 unresolved,
   and no new review comments since `521037e`.
3. Confirm commit metadata policy: keep both commits, original messages, `Signed-off-by`, and
   `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` unchanged by rebase.
   Note: the existing second commit message contains a hardware-model test line; this is pre-existing
   content and is **not edited** by this rebase (flag for human decision if any scrub is wanted later).
4. Confirm no other files touched: `src/monitor/monitor.c` only; no unrelated formatting changes.
5. Create a local safety bundle before rebasing the real checkout:
   `git bundle create /tmp/phosh-2005-pre-rebase.bundle 521037e5246085a9c6217db21d1271f1b21ba214`.

## 3. Rebase commands on the real checkout (only after approval)

```sh
PHOSH_REPO=${PHOSH_REPO:?set to local phosh checkout with origin fork and upstream remote}
cd "$PHOSH_REPO"
git fetch origin monitor-power-mode-unavailable
git fetch upstream main
git rev-parse origin/monitor-power-mode-unavailable upstream/main
# safety branch before rewriting
git switch -c pre-rebase-2005 origin/monitor-power-mode-unavailable
git switch -c rebase-2005-20261220 origin/monitor-power-mode-unavailable
git rebase upstream/main
# verify
git log --oneline -3
git diff --stat upstream/main..HEAD
git diff --name-only upstream/main..HEAD
```

Expected: two commits on current `main`, only `src/monitor/monitor.c`, same +43/-9 content.

## 4. Push command (DO NOT RUN without explicit approval)

```sh
# replace 521037e... with the actually observed remote head from step 1
git -C "$PHOSH_REPO" push \
  --force-with-lease=refs/heads/monitor-power-mode-unavailable:521037e5246085a9c6217db21d1271f1b21ba214 \
  origin HEAD:refs/heads/monitor-power-mode-unavailable
```

After an approved push, read-only confirm:

```sh
curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/2005" \
  | jq '{sha,detailed_merge_status,head_pipeline:.head_pipeline.status}'
```

## 5. Rollback

- Before push: delete local safety/rebase branches; nothing remote changed.
- After an accidental push: force-push the old head back with a lease (still a human-approved outbound action):
  `git -C "$PHOSH_REPO" push --force-with-lease=refs/heads/monitor-power-mode-unavailable:<rebased-sha> origin 521037e5246085a9c6217db21d1271f1b21ba214:refs/heads/monitor-power-mode-unavailable`
- Or restore from the safety bundle: `git bundle verify /tmp/phosh-2005-pre-rebase.bundle`.
- Upstream `main` is never modified by this procedure.

## 6. Open items

- Push approval and actual send are **not done**.
- Build/CI on the rebased head is unverified locally; check the MR pipeline after an approved push.
- Whether to keep the pre-existing hardware-model line in the commit message is left unchanged for
  human review; no content rewrite was performed.
- 2026-12-20 independent review note: the rebase already rewrites both commits, so scrubbing the
  hardware-model line costs nothing extra if a human decides to drop it before the push; the
  disclosure must stay `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`
