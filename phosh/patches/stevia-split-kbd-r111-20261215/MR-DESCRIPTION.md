In stevia's osk-widget: add an opt-in split (two thumb) layout variant for wider screens,
closing #72 — keys sit in a left and a right cluster with an empty stripe in between so one
doesn't have to reach across the whole screen.

Plain layouts stay on PosOskWidget's regular grid; PosOskSplitWidget derives from it and only
overrides layout parsing, key allocation, key location and key scale. The layout JSON spells out
all keys (`null` marks the switch to the right cluster, function keys are key objects like in
!351). `us-split.json` is the first layout, shown as `English (US) (Split)` in the layout menu
of `us`; it is picked from the menu rather than switched on automatically (say if you'd prefer
the latter).

Split into fixes (`Don't add NULL symbols to the symbol list`), prep (`Make PosOskWidget
derivable`) and feature (`Add split (two thumb) layouts`). `meson test` passes, including new
tests for the split class, geometry/middle stripe, layer switching, key lookup, fallback and
plain layouts. On a 240 px high surface: 4 rows, 53 px keys, a-row staggered by half a key, 36%
of the width free in the middle.

Assisted-by: pi coding agent (LLM)
