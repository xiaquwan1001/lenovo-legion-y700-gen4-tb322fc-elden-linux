# draft-20261219 — local Draft-MR staging package for wayland-protocols #343

**NOT SENT (零外发).** Nothing in this directory has been posted, pushed,
forked, mailed or turned into a merge request. No device actions were taken.
It exists so that a future Draft MR (or a #343 description edit) is a
mechanical copy-and-paste step once the user approves outbound work.

Source of truth for the protocol text =
`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`
(2026-12-08, 186 lines, sha256
`be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b`).
Design recap: pure per-surface `wp_navigation_intent_v1` object on
`wl_surface` (no shell dependency) + `intent(direction)` event +
`set_availability(direction, availability)` request; 4 requests / 1 event /
3 enums; no phase/progress/serial/time.

## Contents

| file | what it is |
|---|---|
| `navigation-intent-v1.xml` | **byte-identical copy** of `xdg-nav-v2.xml` renamed to the upstream file-name convention (`<stem>-v1.xml`, no namespace prefix). Interfaces `wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1`. Target path if staging/wp_ is chosen: `staging/navigation-intent/navigation-intent-v1.xml`. |
| `xx-navigation-intent-v1.xml` | experimental variant: mechanical `wp_` → `xx_` rename (7 lines, see `mechanical-rename.md`), same text otherwise. Target path: `experimental/xx-navigation-intent/xx-navigation-intent-v1.xml`. |
| `README-protocol` | per-protocol `README` required by upstream (`Maintainers:` list); copy next to the XML as `README` in the MR. |
| `meson-entry.txt` | `meson.build` dictionary entries for both paths (experimental `'xx-navigation-intent'` / staging `'navigation-intent'`). |
| `mechanical-rename.md` | exact line-by-line `wp_` → `xx_` list, upstream naming checks, and the staging-vs-experimental disclaimer text swap. |
| `commit-message.txt` | Subject + body draft (experimental subject primary; staging subject alternative), `Signed-off-by`, AI disclosure sentence. |
| `mr-description.md` | Draft MR title(s) + body (1200 chars / 22 lines, inside the 1200/30 hard line; r143 lane B revised from 1199/22, title now `Draft: xx-navigation-intent-v1: add navigation intent protocol` + staging alt). |
| `issue-343-description-amendment.md` | checked §1.6 replacement text for the #343 description, list of inconsistencies found and the fixed ready-to-paste 4-paragraph text. |

Scanner outputs and sha256 manifests live in `out/wayland-343-20261219/`;
the round report is `reports/wayland-343-draft-mr-prep-20261219.md`.

## Which copy to submit (naming / namespace plan)

- The 2026-12-03 report recommends **Path A = `experimental/` with `xx_`
  interfaces** (GOVERNANCE §2.1.1.1: experimental protocols use the `xx`
  namespace and no `wp`/`xdg`/`ext`; §2.3.1: two-week review on the author's
  request unless NACK/WAIT; §2.2.1: valid XML + proposal MR, no implementation
  quota). That is the retained local stance (reconcile report §1 I3), so
  `xx-navigation-intent-v1.xml` is the primary MR payload.
- **Path B = `staging/` with `wp_` interfaces** stays available because the
  namespace/prefix is a maintainer choice; `navigation-intent-v1.xml` is the
  wp_ text and `mechanical-rename.md` lists the exact delta between the two
  copies. Note both copies currently carry the **experimental** disclaimer
  paragraph ("testing phase … extension"), which matches `xx-zones`; for
  Path B swap in the staging disclaimer quoted in `mechanical-rename.md`.
- Both copies pass `wayland-scanner --strict` in all five modes (rc=0, see
  `out/wayland-343-20261219/scanner-run.txt`).

## Relation to older local drafts

| file | status |
|---|---|
| `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml` (11-29) | superseded (xdg_surface + `phase`/`serial`) |
| `patches-userland/wayland-protocols-nav-intent-20261201/wp-navigation-intent-v1.xml` | superseded (carries begin/update/end + `capabilities` event; README banner added 2026-12-19) |
| `patches-userland/wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml` | intermediate 12-03 draft |
| `patches-userland/wayland-protocols-nav-20261203/experimental/xx-navigation-intent/xx-navigation-intent-v1.xml` | earlier `xx_` variant of the 12-03 draft (older text; superseded by `xx-navigation-intent-v1.xml` here) |
| `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml` (12-08) | **canonical**; `navigation-intent-v1.xml` here is a byte-identical copy |

## AI disclosure position

`wayland-protocols` has **no explicit AI policy** as of 2026-12-19 (README.md,
GOVERNANCE.md, MEMBERS.md and `.gitlab/merge_request_templates/New protocol.md`
read at `main`; there is no `CONTRIBUTING.md`). Per convention the draft
discloses in a plain sentence in the commit body and in the MR description
(no invented trailer). If maintainers state a policy later, follow it.

## What is still pending before any submission (all need user approval)

1. #343 description amendment (`issue-343-description-amendment.md`) — outbound edit.
2. Draft MR on wayland-protocols (Path A payload) — needs fork/branch/push.
3. `reports/wayland-343-reconcile-toolkit-plan-20261219.md` §2–§3 toolkit
   work (GTK/Qt) is separate and unaffected by this package.

## Honest boundary

Local files only. No GitLab comment/MR/description change, no push, no fork,
no email. Only read-only GETs were made to `gitlab.freedesktop.org`
(issue #343 + raw repo files) to timestamp-check notes and verify upstream
conventions/policy.
