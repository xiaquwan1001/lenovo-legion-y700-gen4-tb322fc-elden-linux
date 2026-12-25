Agreed, sorry. I'll rewrite this so split layouts stay regular layouts: a spring/spacer key in the middle absorbs the free width and pushes the clusters to the edges, with a small spacer for the staggered row. No `PosOskSplitWidget` and no split branches in `PosOskWidget`; the generic code only needs the spacer/spring support. I'll also revisit the `POS_TEST_LAYOUT` special case while doing that.

Assisted-by: pi coding agent (LLM)
