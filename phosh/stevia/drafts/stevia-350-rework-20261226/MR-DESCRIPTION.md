stevia osk-widget: an opt-in split (two thumb) layout for #72 — left and right key clusters,
gap between.

Regular layout: `osk-widget` gained a "spacer" key use (key units, not drawn, not pressable) and
layouts can declare a wider "width". `us-split.json` puts keys left and right of an expandable
spacer at all 4 levels (plus half-key spacers in row 2) and shows up as `English (US) (Split)`
in the layout menu; picked there, not auto-selected.

No split widget code: no `PosOskSplitWidget` subclass/vfuncs, no JSON `null` markers, no
NULL-symbol fix; non-xkb layouts load directly.

On device (phosh, 950x595 logical @ 3.2): 4 rows, pitch 55.9, spring 396 (41.7%), two 2u
spaces, shift/backspace 1.5u, enter 2u; 9-key tap flow exact, cross-key/spacer drags cancel,
spacer taps inert (0 critical/assertion; screenshots/journalctl). Untested: portrait, real
thumbs, long-press, key-drag. `meson test` 14/14.

Open from review: menu entry vs. auto wide layout in landscape; unit-grid key sizing vs. square
keys from surface height.

Closes: https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM)
