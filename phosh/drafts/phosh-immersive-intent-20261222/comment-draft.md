# phosh#966 incremental comment — NOT SENT

- Target: `World/Phosh/phosh#966` (`https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966`)
- Form: reply/comment (attach to existing issue; no new issue)
- Status: **NOT SENT** — local draft; awaits independent review and user approval.
- Gate inputs: `--attach-decision attach:https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966`, `comment-draft.md` body below.
- Self-check: 12 lines / 842 chars, single topic, references `src/render.c:690-703`, `src/cursor.c:787-856`, `phoc!752`, AI disclosure; `upstream-gate check --kind reply --offline` rc=0 (FAIL=0, WARN: U1/U10).

## Body (draft)

```text
On the immersive case behind "We could remember app fullscreen state": today
`xdg_toplevel.set_fullscreen` hides both bars, edge swipe reveals them transiently
(phoc src/render.c:690-703, src/cursor.c:787-856), and phoc!752 keeps fullscreen
across focus switches. Should a page that wants the whole screen use
set_fullscreen (unset on leaving), or do you want a separate per-toplevel
"hide bars" state? If set_fullscreen is enough, is the remaining gap per-app
memory across launches (#966), or also hiding only top or bottom bar? When bars
are transiently revealed over fullscreen content, should the client get a
covered-edge inset (GTK insets/xx-cutouts), or is overlay without reflow enough
for now? I'd propose the phosh/phoc side after you confirm the state model.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```
