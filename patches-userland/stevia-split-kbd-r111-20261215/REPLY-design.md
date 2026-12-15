Went with a derivable base and a `PosOskSplitWidget` subclass
(`src/pos-osk-split-widget.c`). `PosOskWidget` only gained vfuncs for layout parsing,
key allocation, key location and key scale; plain layouts keep the regular grid and have
no split special casing. The split subclass overrides those and reads the `null` cluster
markers from the layout JSON.

Rebased into fixes (`Don't add NULL symbols…`), prep (`Make PosOskWidget derivable`, no
functional change) and feature (split layout + `us-split.json`). Tests in
`tests/test-osk-split-widget.c` cover the class relation, middle-stripe geometry, layer
switching, key lookup, fallback and unchanged plain layouts; `test-load-layouts` covers
loading `us-split.json`.

Assisted-by: pi coding agent (LLM)
