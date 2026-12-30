stevia osk-widget: opt-in split (two thumb) layout for #72: left/right clusters, gap.

`osk-widget` gained a "spacer" key use (units, not drawn); layouts can set a wider "width". `us-split.json` places keys left/right of an expandable spacer at all 4 levels; menu shows `English (US) (Split)`, picked there, not auto-selected. No `PosOskSplitWidget`, no JSON `null` markers, no NULL-symbol fix; non-xkb layouts load directly.

On device (4 orientations, injected touch): geometry 17/17, key hits 58/58, long-press 93 pass / 2 skipped, key-drag 79/79. Skips are observations, not zero assertions: central spring hold logged 20 POS_IS_OSK_KEY assertions across 4 orientations (still present); AT-SPI probe added separate assertions. Key drag on: crossing keys commits the key left (q to w types qw); entering a spacer cancels only the current key. Off: crossing cancels. Untested: real thumbs, multi-finger, touch cancel, vertical out-of-bounds drags, auto rotation. `meson test` 14/14.

Open: menu entry vs. auto wide layout; key sizing.

Closes: https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM)
