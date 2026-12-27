Reworked the stevia osk-widget branch (MR #350) along the "regular wide layout + spring"
lines, thanks for pushing back on the first version. Pushed now, rebased on current main.

`osk-widget` gained a "spacer" key use (`{"use": "spacer", "width": 1.0, "expand": true}`): key
units, not drawn, not pressable; an expandable spacer takes a row's free space, and a layout can
declare a wider `"width"`. `us-split.json` is a plain layout now: keys left and right of an
expandable spacer on all 4 levels, plus half-key spacers in row 2 for stagger. No `null` cluster
markers, no split geometry constants, no `PosOskSplitWidget`/vfuncs, NULL-symbol commit out
again; non-xkb layouts load directly, so `POS_TEST_LAYOUT=us-split` needs no test-only branch.
Function keys (shift/backspace/menu/123/enter) come from the existing common-key helpers now, so
`us-split.json` no longer spells them out or copies !351's key objects.

Measured on a phone (phosh, 950x595 logical, scale 3.2): menu picks `English (US) (Split)`; 4
rows, key pitch 55.9 logical, spring 396 (41.7%), two 2u spaces, shift/backspace 1.5u, enter 2u;
9-key tap flow exact, cross-key and spacer drags cancel, spacer taps insert nothing (0
critical/assertion, no coredump); restoring the old binary and `English (US)` works. Untested:
portrait split, real thumbs, long-press candidates, `key-drag` on. `meson test` 14/14 tests
(serial run; the new upstream char-popup slide test is flaky under parallel qemu load on main
too). The alpine build job is a known allow_failure infrastructure red (libxml2), not from here.

Two things for you to decide: 1) Selection: kept as a layout menu entry, no auto switch — want
wide layouts auto-selected in landscape, triggered by what (monitor aspect, surface height)?
2) Derived class: plain widget has the geometry now, so I dropped it; it gave square keys sized
from surface height instead of the unit grid — say if you'd rather have it back for key sizing.

Assisted-by: pi coding agent (LLM)
