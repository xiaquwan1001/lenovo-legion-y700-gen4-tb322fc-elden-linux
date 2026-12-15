`test_layout` is the existing `POS_TEST_LAYOUT` env hook used by
`tools/screenshot-all-layouts.py` (`if (test_layout)` in
`pos_input_surface_constructed()` is unchanged from main). `insert_test_layout()` only
handles the new layout variant: `us-split` is not an xkb layout id, so it maps the
basename to the base xkb layout (`us`) and returns its `xkb:us:split` widget; all other
names still go through `insert_xkb_layout()`.

Assisted-by: pi coding agent (LLM)
