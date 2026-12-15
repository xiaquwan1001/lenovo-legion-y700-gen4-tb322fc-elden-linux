# limbus-rootcap device probe spec — STOCK TB322FC (stock 259, 6.6.118 GKI + SUSFS) TEMPLATE (device-equivalent)
# Format:
#   k:<name> <symbol> <fields...>              -> p:<name> ... appended to kprobe_events (arm64: $argN)
#   r:<name> <symbol> <fields...>              -> r:<name> ... appended to kprobe_events
#   u:<name> <libpath>:<0xoffset> [fields...]  -> p:<name> ... appended to uprobe_events
#   s:<group/event>                            -> enable /sys/kernel/tracing/events/<group/event>/enable
#
# PRE-GATE (R3): run on device (read-only) before --plan:
#   grep -wE 'do_sys_openat2|vfs_statx|do_faccessat' /sys/kernel/tracing/available_filter_functions
#   readelf -sW /apex/com.android.runtime/lib64/bionic/libc.so | \
#     grep -E '__system_property_(find|get|read_callback)'
#   (host: adb -s $SERIAL pull /apex/.../libc.so  or  su -c cat ...)
# Do NOT reuse T57 droidloom libc offsets blindly (0x9e230/0x9e290 etc. belong to another build).
# Uncomment + fill uprobe lines ONLY after recomputing offsets on the target build.

# --- file-access kprobes (r24 method) ---
k:rcap_openat2 do_sys_openat2 path=+0($arg1):ustring
k:rcap_statx vfs_statx path=+0($arg1):ustring
k:rcap_faccess do_faccessat path=+0($arg1):ustring

# --- syscall event enables (cheap, r24 method) ---
s:syscalls/sys_enter_openat
s:syscalls/sys_enter_statx
s:syscalls/sys_enter_faccessat

# --- bionic property uprobes (r28 method) — uncomment after offset recompute ---
# u:rcap_pfind /apex/com.android.runtime/lib64/bionic/libc.so:0x<OFFSET> key=+0(%x0):string
# u:rcap_pget /apex/com.android.runtime/lib64/bionic/libc.so:0x<OFFSET> key=+0(%x0):string
# u:rcap_preadcb /apex/com.android.runtime/lib64/bionic/libc.so:0x<OFFSET> key=+0(%x0):string
# u:rcap_pforeach /apex/com.android.runtime/lib64/bionic/libc.so:0x<OFFSET>
