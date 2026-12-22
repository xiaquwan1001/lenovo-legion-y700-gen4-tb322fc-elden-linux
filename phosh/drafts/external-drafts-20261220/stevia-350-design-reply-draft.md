# stevia !350 design reply draft (comment on the MR)

- Status: **NOT SENT** — local draft only. Awaiting independent review and user approval.
- Target: `World/Phosh/stevia!350` (Draft split-keyboard MR), replying to the design questions
  (six questions) and the recent three-variant / automatic-vs-explicit preference.
- Scope: design answers only. No ping, no branch rewrite, no MR description edit in this draft.
- Compliance checks: English, 19 lines / 1138 chars (reply hardline 22), no device model, no local path,
  `Assisted-by:` disclosure; reviewed 2026-12-20 (`upstream-gate check --no-receipt`: U7/U8/U18 pass).

## Body (draft)

```text
1. Implementation: split layouts are regular wide layouts with a spring factor,
   not a separate code path. A row is JSON data: [left keys][spring][right
   keys]; keys follow the key objects from !351.
2. Configuration: data only, no new GSettings key, no split branch in
   src/pos-input-surface.c.
3. Spring: fixed keys keep their normal width and the spring takes the rest,
   including the middle gap, so both clusters stay at the edges at any width.
4. Layouts: one opt-in JSON per base layout; this MR ships only
   src/layouts/us-split.json, kept as data, not generated.
5. Selection: explicit layout-menu entry (English (US) (Split)), not automatic;
   automatic wide layouts on wide screens is a separate topic.
6. When offered: only through the layout menu, per #72
   (https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72).

On PosOskSplitWidget: I'd try plain layout + spring/spacer keys first and drop
the derived class unless the generic code cannot express the geometry. The
branch still carries it; I will rewrite it once this design is agreed.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```
