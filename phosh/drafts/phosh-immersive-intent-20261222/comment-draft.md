# phosh#966 incremental comment — SENT (note 2973966, 2026-12-22)

- Target: `World/Phosh/phosh#966` (`https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966`)
- Form: reply/comment (attach to existing issue; no new issue)
- Status: **SENT** — note id `2973966`, `2026-12-22T09:54:28.593Z`, author `xuqianhui1001`; see `SENT.md`.
- Gate inputs: `--attach-decision attach:https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966`, `comment-draft.md` body below.
- Self-check: 12 lines / 842 chars, single topic, references `src/render.c:690-703`, `src/cursor.c:787-856`, `phoc!752`, AI disclosure; `upstream-gate check --kind reply --offline` rc=0 (FAIL=0, WARN: U1/U10).

## Body (draft)

```text
On the immersive case behind "We could remember app fullscreen state": today
`xdg_toplevel.set_fullscreen` hides both bars, edge swipe reveals them transiently
(phoc src/render.c:690-703, src/cursor.c:787-856), and phoc!752 keeps fullscreen
across focus switches. Before proposing code: is a page that wants the whole
screen meant to use set_fullscreen (unset on leaving), or do you want a separate
per-toplevel "hide bars" state? If set_fullscreen is enough, is the remaining
gap per-app memory across launches (#966), or also hiding only the top or bottom
bar? And is this phosh/phoc-only, or does partial hiding/insets need a protocol
addition (covered-edge inset for transient bars vs overlay without reflow)?
I'd propose the phosh/phoc side after you confirm the layer and state model.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```
