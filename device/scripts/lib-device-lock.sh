# lib-device-lock.sh — the SINGLE source of the tablet device lock.
#
# Source this and call device_lock_acquire() instead of copy-pasting the flock
# block into every device-touching script (the old pattern; see audit
# .pi/plans/2026-10-07-造轮子审计.md §1.2).
#
# Usage:
#   . "$(dirname "$0")/lib-device-lock.sh"   # from scripts/*.sh
#   . "$(dirname "$0")/scripts/lib-device-lock.sh"   # from root-level scripts
#   device_lock_acquire
#
# Env:
#   TAB / TABLET   ssh target (default root@192.168.7.1); TAB wins
#   DEVICE_LOCK    lock file path (default /tmp/elden-device-<tab>.lock)
#   LOCK_WAIT      seconds to wait for the lock (default 300)
#   DEVICE_LOCK_HELD=1  set by this function; nested callers skip re-locking
#
# The lock is held for the life of the calling shell (fd 9), so every child
# (ssh/fastboot/…) inherits it.
# device_lock_path — 锁文件路径的**唯一**计算口径。
# 存在的理由（PITFALLS #834，2026-12-04 实测）：`device/scripts/device-lock.sh` 旧实现用
#   `$(echo "$TAB" | tr -c 'A-Za-z0-9' '_')`，`echo` 的尾换行也被替换成下划线 ⇒ 得到
#   `/tmp/elden-device-root_192_168_7_1_.lock`，而本库用 `printf '%s'` 得到 `…_1.lock`。
#   两条路径 = 两把锁 ⇒ device-lock.sh 的持有者与 device-ctl/device-regression 完全**不互斥**
#   （`/tmp` 里两个锁文件同时存在即证据）。所以路径只许在这里算，别处一律调本函数。
device_lock_path() {
	_dlp_tab=${TAB:-${TABLET:-root@192.168.7.1}}
	printf '%s' "${DEVICE_LOCK:-/tmp/elden-device-$(printf '%s' "$_dlp_tab" | tr -c 'A-Za-z0-9' '_').lock}"
}

device_lock_acquire() {
	[ "${DEVICE_LOCK_HELD:-0}" = 1 ] && return 0
	_dl_lock=$(device_lock_path)
	exec 9>>"$_dl_lock"
	flock -w "${LOCK_WAIT:-300}" 9 || {
		echo "[lock] device busy — another agent holds it" >&2
		exit 1
	}
	DEVICE_LOCK_HELD=1
	export DEVICE_LOCK_HELD
}
