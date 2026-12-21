# limbus-rootcap probe spec (device-side ftrace)
# k:<name> <symbol> <fields...>   -> p:<name> <symbol> <fields> in kprobe_events (arm64: use $argN)
# r:<name> <symbol> <fields...>   -> r:<name> <symbol> <fields> in kprobe_events
# u:<name> <libpath>:<0xoffset> [fields...] -> p:<name> <libpath>:<offset> [fields] in uprobe_events
# s:<group/event>                 -> syscall/event enable (e.g. syscalls/sys_enter_openat)
# NOTE: uprobe offsets below are EXAMPLE values matching the T57 r28 droidloom libc layout.
#       Recompute on the target build with:
#         readelf -sW <libc.so> | grep -E '__system_property_(find|get|read_callback)'
#       and never copy droidloom offsets blindly (r108 plan §2 M2).
k:rcap_openat2 do_sys_openat2 path=+0($arg1):ustring
k:rcap_statx vfs_statx path=+0($arg1):ustring
k:rcap_faccess do_faccessat path=+0($arg1):ustring
s:syscalls/sys_enter_openat
u:rcap_pfind /apex/com.android.runtime/lib64/bionic/libc.so:0x9e230 key=+0(%x0):string
u:rcap_pget /apex/com.android.runtime/lib64/bionic/libc.so:0x9e290 key=+0(%x0):string
