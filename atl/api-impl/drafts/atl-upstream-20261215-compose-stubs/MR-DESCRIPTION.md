Refs #130.

`androidx.compose.ui.platform.AndroidComposeView` calls `setTransitionGroup(Z)V` during init; the lookup resolves up to `android.view.ViewGroup`, which has `isTransitionGroup()` but no setter, so the app aborts with `NoSuchMethodError: No virtual method setTransitionGroup(Z)V` followed by `Fatal signal 6`.

`androidx.core.view.WindowInsetsCompat$Impl29.inset(IIII)` calls `WindowInsets.inset(int,int,int,int)` (API 30); `android.view.WindowInsets` here declares neither. Every inset getter in the stub returns 0 and `replaceSystemWindowInsets()` returns `this`, so a no-op `inset()` is consistent with the class.

Measured on the pinned tree b87f0455f with two sample APKs:

- `spic-v1.4.0`: before = `4-framework` / `NoSuchMethodError: setTransitionGroup(Z)V` + SIGABRT; after adding the `setTransitionGroup` stub = `5-window` / `ran_ok` (no `NoSuchMethodError` in the log).
- `views_widgets_samples_flower_finder`: after a separate resource-sdk fix, the next call fails with `NoSuchMethodError: inset(IIII)`; with both stubs = `5-window` / `ran_ok`, rendered window (619 colours), no `NoSuchMethodError`.

Regression: `scripts/atl-sandbox.sh --self-test` 15/15 and the baseline sample APKs keep their previous verdicts with the two stubs.

Assisted-by: pi coding agent (LLM)
