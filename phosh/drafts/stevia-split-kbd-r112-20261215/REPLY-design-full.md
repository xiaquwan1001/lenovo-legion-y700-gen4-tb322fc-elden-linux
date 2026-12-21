Here is the full design proposal before I touch the code again.

**Goal.** A wide-screen split layout in the style of Android IMEs: keys in a left and a right cluster with an empty gap in the middle, function keys within thumb reach. Layout data first, nothing split-specific in the widget code.

**How it is represented.** Split layouts are regular layout files (one opt-in `us-split.json` for now). A row is just the left cluster, a spring/spacer key, and the right cluster. The staggered row uses a small fixed spacer for the half-key inset. The only generic addition to the layout parser/allocator is a non-interactive spacer key: either fixed width (units) or `spring` (takes the remaining row width, with an optional factor if more than one). Rows without a spring keep the current grid unchanged. No `null` cluster markers and no split branches in `PosOskWidget`.

**Geometry / spring.** Subtract margins, fixed key widths and fixed spacers from the row width; divide the remainder among spring keys by factor; clusters end up anchored at the screen edges. If the available space gets too small (e.g. narrow portrait), the row still lays out without overlapping — I'd keep the existing minimum-size fallback rather than a split special case.

**On `PosOskSplitWidget`.** My preference is to try plain layouts + the generic spring first, since that matches "regular wide layouts with some spring factor". If the stagger or hit-testing genuinely needs split-only geometry after that, I'd add a subclass on top of the generic path rather than split checks in the base class. Does that match what you had in mind, or do you already see a reason the subclass is needed?

**Configuration / selection.** No new GSettings key. The split variant appears in the existing layout menu of its base layout (`English (US)` / `English (US) (Split)`), with the same layout id/keymap so only geometry changes. Chosen by the user; I did not add automatic landscape switching (can be a follow-up with a setting if wanted).

**Layout sets.** Not a parallel set for every layout. One file (`us-split.json`) for now; other layouts can add one when needed, or we can generate it from the base layout later if maintaining copies turns out to be a burden.

**When offered.** Only in the layout menu for now, not forced by purpose/hints.

**Cleanup.** I'll drop the unrelated NULL-symbol commit from this MR (leave it to !351), revisit the `POS_TEST_LAYOUT` special case, and rebase onto !351's key-object format when it lands.

Assisted-by: pi coding agent (LLM)
