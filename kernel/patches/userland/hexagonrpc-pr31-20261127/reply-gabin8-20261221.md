Fixed on the branch: hexagonrpcd/hexagonfs.c:194 now rejects any ".." segment in overlay_phys_path() with -EINVAL, so open-for-write, remove and rename all fail before touching the filesystem. test_overlay exercises all three on a path escaping next to -O; it failed before the fix (open returned fd 1 and created the file) and passes now, meson test 5/5. Thanks for the detailed report and test case.

Assisted-by: pi
