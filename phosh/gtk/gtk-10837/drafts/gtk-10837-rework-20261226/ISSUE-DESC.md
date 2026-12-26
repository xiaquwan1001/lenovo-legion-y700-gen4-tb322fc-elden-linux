`GtkEntryCompletion`'s popup resizes itself in an endless loop as soon as the completion list has to scroll, i.e. when there are more than 10 matches. The popup's bottom edge jumps up and down once per frame and the row at the bottom of the list appears and disappears.

Nautilus' location bar is the user-visible victim: press Ctrl+L and type a prefix that matches more than 10 entries (e.g. `/home/<user>/` in a home directory with a dozen folders). The dropdown keeps twitching for as long as it is open, doing nothing.

## Cause

`_gtk_entry_completion_resize_popup()` in `gtk/deprecated/gtkentrycompletion.c`:

```c
gtk_tree_view_column_cell_get_size (completion->column, NULL, NULL, NULL, &height);
items = MIN (matches, 10);
gtk_scrolled_window_set_min_content_height (scroll, items * height);
gtk_popover_present (popup);
```

Once the list overflows, the `height` coming out of `gtk_tree_view_column_cell_get_size()` alternates between the cell renderer's minimum and its natural height on successive passes (22 px and 26 px here). That value is fed back into `min-content-height`, which re-triggers layout, which measures again and gets the other value — a two-state loop, one flip per frame. The popup height alternates between 228 and 268 px, exactly one row.

Both numbers, printed per state in the same run:

```
popup h   min_content_height   cell_get_size   treeview natural / rows
268       260                  22              274 / 11 = 24.91
228       220                  26              274 / 11 = 24.91
```

The tree view's own measured row height is stable; only `cell_get_size()` oscillates.

## Repro

Attached `ec_repro.py` (PyGObject, ~100 lines): a `GtkEntry` + `GtkEntryCompletion` set up exactly like Nautilus' location entry (`text-column` 0, a text cell renderer with `xpad` 6, `inline-completion` FALSE, `inline-selection` TRUE, `popup-single-match` TRUE) and a static `GtkListStore` that is filled once. Typing into the entry is enough to open the popup; the script prints the popup's size on every change.

Run it with `rows` matching-candidates:

* `rows <= 10`: the popup size changes twice (before/after mapping) and then stays put
* `rows >= 11`: ~420 size changes in 8 s, alternating between two heights

`logs/gtk4.22.4_N11_cellgetsize_vs_measure.log` is the raw output of the second case (with the extra `cell_get_size` / `measure()` columns).

## Where it comes from

`gtk_entry_size_allocate()` (gtk/gtkentry.c) calls `_gtk_entry_completion_resize_popup()`
on every allocation:

```c
  if (gtk_widget_get_realized (widget))
    {
      GtkEntryCompletion *completion = gtk_entry_get_completion (entry);
      if (completion)
        _gtk_entry_completion_resize_popup (completion);
    }
```

so as long as the popup is open, the popup is re-measured and re-presented every frame.
With an input that alternates between two values, that turns into a permanent visual loop.

Counted with temporary printf()s in a self-built 4.22.4, 8 s with the popup open and no
input at all: `changed=16` (the keystrokes typed), `timeout=1`, `complete=3`,
`resize_popup=400`. i.e. the resize calls do not come from the completion code itself,
they come from the entry's size allocation.

## Version information

* libgtk-4 **4.22.4** (Ubuntu package, and a self-built 4.22.4 from the release tarball):
  reproduces, `samples=413` for 11 rows, `samples=2` for 10 rows.
* libgtk-4 **4.18.5** (Ubuntu package, unpacked, loaded via `LD_LIBRARY_PATH`, verified in
  `/proc/self/maps`): reproduces the same way.
* I am **withdrawing** an earlier claim in this issue that 4.6.9, 4.20.1 and 4.24.1 also
  reproduce: my harness had a bug (the `LD_LIBRARY_PATH` export line was missing), so those
  three runs silently loaded 4.22.4. 4.6.9 and 4.20.1 cannot even be loaded on this system
  (missing `libtiff.so.5` and `libcpdb-frontend.so.2`), and 4.24.1 wants a newer pango
  (`undefined symbol: pango_font_description_set_width`), so I have no data for them.
* Themes: Adwaita, HighContrast and Yaru-dark all reproduce, so it is not a style issue.
* Tested on Wayland only. The loop is in GTK's own layout code.

## Possible fix

Derive the row height from the tree view's own natural height, which is stable, instead of
from `cell_get_size()`:

```c
  gtk_widget_get_preferred_size (completion->tree_view, &tree_req, NULL);
  if (matches > 0 && tree_req.height > 0)
    height = (tree_req.height + matches - 1) / matches;
  else
    gtk_tree_view_column_cell_get_size (completion->column, NULL, NULL, NULL, &height);
```

`tree_req` is already measured a couple of lines above; with 11 rows it gives a constant
25 px, so `items * height` stops changing and there is nothing to oscillate.

Note: `MAX (height, tree_req.height / matches)` is *not* enough — `cell_get_size()` reports
22 on one pass and 26 on the next, and the max of that with 24.91 still alternates.

I built 4.22.4 from the tarball with exactly this change and re-ran the repro:

| libgtk-4 | rows | popup size changes / 8 s |
|---|---|---|
| 4.22.4 as released | 10 | 2 |
| 4.22.4 as released | 11 | 413 |
| 4.22.4 + this patch | 10 | 2 |
| 4.22.4 + this patch | 11 | 2 |
| 4.22.4 + this patch | 30 | 2 |

The popup height with the patch is 258 px for 11 rows (10 rows fully visible, no clipped
row) instead of twitching between 228 and 268.

Note that the per-frame call from `gtk_entry_size_allocate()` remains after this patch
(it is idempotent then, and CPU in my repro drops from 12.7% to 8.8%). Short-circuiting
that call when nothing changed would be a separate, orthogonal improvement.

I'm aware that `GtkEntryCompletion` is deprecated and slated for replacement (#5689).
Filing this both as a data point for the replacement and for anyone who has to keep the
old widget working until then. Happy to send an MR with the change above.

AI disclosure: this report and the reproducer were drafted with an LLM-based coding assistant; I ran the reproducer and verified the measurements myself. The fix is in !10837.

## Attachments

* [ec_repro.py](/uploads/c4542459aab24ed137f485af0b754d2c/ec_repro.py)
* [gtk4.22.4_N11_cellgetsize_vs_measure.log](/uploads/6152e502acee02f80b3cbbd7d5a231cb/gtk4.22.4_N11_cellgetsize_vs_measure.log)
* [gtk4.22.4_N10_stable.log](/uploads/c095cf1e6c57b67abfcef976792f3c66/gtk4.22.4_N10_stable.log)
* [libverification.txt](/uploads/4f7030d6dc8985b80ad816871ba3c0bc/libverification.txt)
