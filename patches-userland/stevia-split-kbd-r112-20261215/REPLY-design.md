Sorry for the loose communication and thanks for the patience — I was hesitant to put out an unfinished draft, but you are right that the goal and the design should come first.

What I want is simple: a wide-screen-friendly split layout along the lines of Android IMEs. Keys are grouped in a left and a right cluster with empty space in between, and function keys are placed where both thumbs can reach. Layout first, the rest is secondary.

The current MR overbuilt this (AI-generated extra work): a derived `PosOskSplitWidget` and an unrelated NULL-symbol fix. I want to step back to the core:

- **Layout, not a new widget**: split layouts are regular layout files like `us-split.json`. A row is just left cluster, a spring key, right cluster; the staggered row gets a small spacer. No split-specific code path.
- **Spring**: a non-interactive spacer key with a spring/flex factor takes the free width in a row and pushes the clusters to the edges. Generic layout handling only gains that spacer/spring; rows without one keep the current grid.
- **Configuration**: no new GSettings key. Selection is the existing layout list/menu, like other layout variants.
- **Selection**: the split variant shows up in the layout menu of its base layout (`English (US)` / `English (US) (Split)`) and is chosen by the user. I did not make it switch automatically on landscape; that could be a follow-up if wanted.
- **Layout sets**: not a parallel set for every layout. One opt-in file for now (`us-split.json`); other layouts can add one when needed, or we can generate it from the base layout if keeping a copy is too much maintenance.
- **When offered**: for now only in the layout menu, not imposed by purpose/hints.

I'll rework the branch along these lines: regular layout data + minimal generic spring/spacer support and tests, drop the subclass and unrelated commits. Does that match what you had in mind, or would you prefer a different shape for the spring?

Assisted-by: pi coding agent (LLM)
