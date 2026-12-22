# wayland-protocols #343 — read-only pre-send checklist (Draft MR / issue description amendment)

- Status: **NOT SENT** — read-only checklist only. This file does not copy the MR body,
  commit message, or issue description text; the existing package stays in the device repo.
- Source package (device repo, read-only): `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`
  and `out/wayland-343-20261219/`; prior report `reports/wayland-343-draft-mr-prep-20261219.md`.
- Host repo already has the canonical protocol spec: `patches/upstream/wayland-navigation-intent-20261129/`
  (check before any send action; this turn did not copy or modify it).

## 1. Package presence and integrity (read-only recheck)

| Item | Observed this turn | Check |
|---|---|---|
| Package directory | 9 files present (`README.md`, `README-protocol`, `meson-entry.txt`, `mechanical-rename.md`, `commit-message.txt`, `mr-description.md`, `issue-343-description-amendment.md`, `navigation-intent-v1.xml`, `xx-navigation-intent-v1.xml`) | PASS |
| `navigation-intent-v1.xml` sha256 | `be305b063f07a1fa77f5df5d0b6dbd92dc5b7b6a6a3a40507f0e465ed80ef60b` | matches canonical `xdg-nav-v2.xml` copy |
| `xx-navigation-intent-v1.xml` sha256 | `1a76a77b6661a5c9e34511e71f02f2b426734a8c6b5d492e98a40d620869fba5` | matches prior prep report |
| `README.md` / `mr-description.md` | current files changed after the first 12-19 prep snapshot (`README.md` sha `c98ac811…`, `mr-description.md` sha `48d1a65c…`; 22 lines) | **review note**: 12-19 report table lists older hashes for these two; a later revision note says r143 lane B revised the text; confirm final text before sending |
| scanner outputs | `out/wayland-343-20261219/` has 5 scanner modes × 2 XMLs + `run-scanner.sh`, `scanner-run.txt`, `package-sha256.txt` | present |
| scanner local version limit | local `wayland-scanner 1.24.0` < upstream `-Dtests=true` requirement 1.25.0 | upstream full meson test gate still unrun; only five-mode `--strict` is locally proven |

## 2. What needs review / decision before any send

1. **Path A vs Path B**: Path A = `experimental/xx-navigation-intent/` with `xx_` interface names;
   Path B = `staging/navigation-intent/` with `wp_` names. Local retained recommendation is Path A;
   confirm user approval and final choice once, then use only one path.
2. **Package drift**: confirm why `README.md` and `mr-description.md` hashes differ from the 12-19
   report snapshot (expected to be the r143 lane B revision; verify no accidental edit or stale text).
3. **MR body/title consistency with chosen path**: confirm the `Draft:` title, the `xx_`/`wp_` message
   names, and the disclosure sentence all match the chosen path. Do not reuse the other path's text.
4. **#343 description amendment shape**: the amendment file proposes replacing all three current
   paragraphs with a four-paragraph text (avoids duplicating paragraph 3). Confirm whether to apply
   it as a full replacement and whether to keep or adjust the one optional wording difference
   (the published "that swipe" sentence vs the XML's broader "the input" wording).
5. **Live issue state recheck (read-only)**: before post, re-read `#343` notes/description and confirm
   no new maintainer decision on namespace, per-surface model, or text; if changed, re-run this checklist.
6. **AI disclosure**: upstream wayland-protocols had no explicit AI policy at last read; existing
   drafts put a plain disclosure in commit body and MR description. Use the same wording as this
   batch: `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` (one line, commit
   tail + MR description), not a paragraph. Confirm reviewer accepts this form.
7. **No extra PR / implementation claims**: MR description only says a compositor prototype exists;
   if a real link is added at send time, confirm it contains no private/device identifiers.

## 3. Explicitly out of scope this turn

- No comment on `#343`, no issue description edit, no fork, no push, no MR creation, no mail, no device action.
- No copying of the package body into this repo; this file is only a checklist/index of what to verify.
