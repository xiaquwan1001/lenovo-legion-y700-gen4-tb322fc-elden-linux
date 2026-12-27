entrycompletion: use a stable row height for the popup

`gtk_tree_view_column_cell_get_size()` reports the cell's minimum height on
some passes and its natural height on others. The value is fed into the
scrolled window's `min-content-height`, and `GtkEntry`'s size allocation
calls `_gtk_entry_completion_resize_popup()` on every frame, so whenever the
completion list has to scroll the popup keeps resizing itself: with more
than 10 matches its height alternates by one row, and the row at the bottom
appears and disappears on every frame.

Nautilus' location bar shows this as a dropdown that twitches permanently
while it is open (`Ctrl+L`, then type a prefix with more than 10 matches in
the current directory).

Derive the row height from the tree view's own natural height instead,
which is stable: with 11 rows it is a constant 25 px, so `items * height`
stops changing and there is nothing left to oscillate.

Reproducer and measurements are in #8610. With a 4.22.4 build carrying this
patch, the popup size changes twice (before/after mapping) for 10, 11 and 30
matches, where the unpatched build changes it ~410 times in 8 s for 11 rows.
CPU in the repro drops from 12.7% to 8.8%; the remaining ~8.8% is the
per-frame call from `gtk_entry_size_allocate()`, which is now idempotent and
could be short-circuited separately if it turns out to matter.

Verification scope: the 4.22.4 measurements above come from an x86_64
build; the branch head itself was built and run both on x86_64 4.25.2
(patched vs base main `9fae511e77`, Xvfb: base 473 popup height changes
in 8 s, patched 1) and on arm64 (Debian sid chroot, 1868/1872 meson-ninja
steps, both libs linked with identical NEEDED) and run against a live
phoc session on the tablet (11 matches, `DejaVu Sans 11` / `Cantarell 11`:
base 25-27 height changes in 10 s between 228 and 268 px, patched
constant 258 px, 1 initial change; `rowcalls` 80->1568 on base vs 106 on
patched). The system libgtk-4 was not replaced: each run used a
per-process `LD_LIBRARY_PATH` bundle, and the system library sha256 was
unchanged before/after. Not verified: the device stock GTK 4.24.1
baseline (popup was not mapped in that setup, so the 4.18.5 report
could not be re-checked there), headless weston (popup needs focus; no
input device), real keyboard/Nautilus input, and `-O2`/installed builds.
Details and raw readings: `phosh/gtk/gtk-10837/reports/gtk-10837-arm64-device-runtime-20261226.md`.

Rollback: this is a single hunk in one file, no API/ABI change, no state
added. Reverting it restores the previous popup height calculation exactly
(including the oscillation). The only behaviour change is that the popup is
up to `matches`-average minus cell-minimum pixels taller per row, i.e. rows
are no longer clipped by a few pixels.

AI disclosure: the patch and this description were drafted with an LLM-based
coding assistant; I reproduced the bug, measured both builds, reviewed the
final change and stand behind it myself.

Closes #8610
