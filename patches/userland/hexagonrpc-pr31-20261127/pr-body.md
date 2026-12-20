The sensors PD rewrites its registry over apps_std on attach; without it the DSP asserts and resets the device (#19, #29). This adds the write side while keeping -R read-only: writes copy up into -O and reads of overlaid files come from there. The overlay reuses the existing mapped file type; apps_std only forwards observed methods.

New files created before any copy-up get their overlay parent directories, and rpcd_builder exposes all three entries under /persist/sensors/registry (registry, sns_reg_version, parsed_file_list.csv). 'w' does not truncate: the firmware reopens its registry repeatedly; measured O_TRUNC shrank fstempfile 6851 B to 699 B and lost accelerometer/proximity. -O must be creatable and writable by the daemon user.

Verified on TB322FC (SM8750P, mainline 7.3.1). Review fixes were hardware-tested on 2026-12-20 with empty overlay and DIR/sns_reg_version removed from -R: attach creates both files (3 B/9 B) with no open errors, plus cam_registry_dump.txt 18628 B and parsed_file_list.csv 15719 B; accelerometer/ambient light/proximity true, ssccli Z~9.7 m/s2, no crash. meson test 5/5, aarch64 build warning-free.

Assisted-by: pi
Related: #19, #21, #27, #29
