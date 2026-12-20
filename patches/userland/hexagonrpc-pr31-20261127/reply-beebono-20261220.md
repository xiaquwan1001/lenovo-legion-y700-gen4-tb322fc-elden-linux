Both bugs are confirmed and fixed in the series, with regression tests:

1. hexagonrpcd/rpcd_builder.c:180 now uses count 3 for the registry directory. test_rpcd_builder checks that /persist/sensors/registry exposes registry, sns_reg_version and parsed_file_list.csv.
2. hexagonrpcd/hexagonfs.c:560 now creates missing overlay parent directories in hexagonfs_openat_write() before opening the file. test_overlay covers creating config/DIR in an empty overlay with no earlier copy-up.

meson test reports 5 tests passing, and the aarch64-linux-gnu-gcc build is warning-free. These two paths were not re-run on the TB322FC; the new unit tests are the coverage here.

Assisted-by: pi
