In stevia's osk-widget: add an opt-in split (two thumb) layout variant for wider screens, closing
#72 — keys sit in a left and a right cluster with an empty stripe in between so one doesn't have to
reach across the whole screen.

Layout JSON spells out all rows; `null` marks where a row switches to the right cluster, `@...@`
entries expand to the usual function keys. Key size and centre stripe come from the surface
geometry, falling back to the plain layout when there isn't enough room. `us-split.json` is the
first layout using this, shown as `English (US) (Split)` in the layout menu of `us`; it is picked
from the menu rather than switched on automatically (say if you'd prefer the latter).

Measured on a 240 px high surface: 4 rows, 53 px keys, a-row staggered by half a key, 36% of the
width free in the middle. Builds clean with `meson --werror`, `meson test` passes, geometry checked
by a static script.

Assisted-by: pi coding agent (LLM)
