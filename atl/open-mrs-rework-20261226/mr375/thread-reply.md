Thanks. I shortened the commit message to one line plus three lines on why src/libandroid/native_window.c:504 jumps to NULL without a loader; the tree builds clean (meson+ninja 144/144). Is that acceptable as a human-written message? If you prefer a subject only, I can drop the rest. Also, is XR_ERROR_FUNCTION_UNSUPPORTED the right result when the loader exists but has no such symbol?

Assisted-by: pi coding agent (LLM)
