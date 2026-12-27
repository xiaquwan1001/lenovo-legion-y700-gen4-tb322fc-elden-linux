Add an Applications panel listing user visible applications and a per application page. Per application settings groups are listed in one builder table (`src/ms-application-settings-section.c:154`). Adaptive section toggles the `mobi.phosh.shell force-adaptive` list via `ms_force_adaptive_update()` (`src/ms-util.c:179`); Reset to default resets the list and shows a toast.

Rows and page header show the localized application name and comment instead of the desktop file id. The per application page is a hidden AdwViewStackPage reused per application; the header bar shows a back button on it and the sidebar skips non-panel pages. The panel sets `content` (`src/ui/ms-applications-panel.ui:5`) so the MsPanel toast overlay exists.

Rebased onto current main. Build: 389/389 ninja targets; tests: 2/2 suites, 12 tests (`force-adaptive`, `application-sections`); `check-style.py` clean. Device tested (aarch64 Debian): panel list, per-application page, adaptive toggle write/undo, back, sidebar and Reset (`force-adaptive` -> `@as []`, toast "Adaptive marks reset to default" visible) pass, no CRITICAL/assertions; stock binary restored.

Closes #26.
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM)
