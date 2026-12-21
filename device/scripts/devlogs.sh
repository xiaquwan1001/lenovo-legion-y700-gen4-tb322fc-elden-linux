#!/usr/bin/env bash
# devlogs.sh — runtime log capture for feature bring-up/verification.
#
# Channels available on this device (2026-10-03):
#   * kernel printk -> ttyGS0 (USB ACM0 on host) + tty0  => host serial capture
#   * ramoops/pstore (reserved 4 MiB, console_size 2 MiB) => survives a hard reset
#   * userspace: /run/{phosh,elogind,seatd,dbus,sshd}.log, /var/log/kmsg-*.log
#
# Usage (run on the host):
#   device/scripts/devlogs.sh pull [tag]     collect a device snapshot -> device/logs/devlogs-<tag>-<ts>/
#   device/scripts/devlogs.sh pstore         show ramoops/pstore records (post-reset crash log)
#   device/scripts/devlogs.sh tail           live-follow device dmesg
#   device/scripts/devlogs.sh serial [secs]  capture host serial console (ttyACM0); 0 = until killed
#   device/scripts/devlogs.sh watch [secs] [interval]  repeatedly `pull` to catch a transient event
#
# Env: TAB=root@192.168.7.1
set -u
cd "$(dirname "$0")/../.."
TAB="${TAB:-root@192.168.7.1}"
# 2026-11-18 审计 R4 P1-12：无 BatchMode（首次连接会等密码提示 ⇒ 挂死）；`pull` 把
# dmesg + /var/log/*.log **全量**拉回来且无超时 ⇒ 弱链路/大日志时能挂十几分钟。
# 现：BatchMode + ServerAlive + 超时；快照按行数截断（每段尾部 REMOTE_TAIL 行）。
SSH=(timeout -k 5 "${DTO:-120}" ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no \
     -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=10 -o ServerAliveCountMax=3 -o LogLevel=ERROR "$TAB")
REMOTE_TAIL=${REMOTE_TAIL:-2000}
mkdir -p logs

# One remote invocation that prints an annotated snapshot.  Kept as a single
# SSH call so the whole snapshot is consistent (and to avoid SSH churn).
_remote_snapshot() {
	"${SSH[@]}" "REMOTE_TAIL=$REMOTE_TAIL sh -s" <<'EOS'
echo "### date"; date
echo "### uname"; uname -a
echo "### uptime"; uptime
echo "### boot_id"; cat /proc/sys/kernel/random/boot_id
echo "### cmdline"; cat /proc/cmdline
echo "### power/state"; cat /sys/power/state 2>/dev/null; echo
 echo "### power/mem_sleep"; cat /sys/power/mem_sleep 2>/dev/null; echo
echo "### dmesg"; dmesg | tail -n "${REMOTE_TAIL:-2000}"
for f in /run/*.log; do [ -f "$f" ] || continue; echo "### $f"; tail -n "${REMOTE_TAIL:-2000}" "$f"; done
for f in /var/log/kmsg-*.log /var/log/*.log; do [ -f "$f" ] || continue; echo "### $f"; tail -n "${REMOTE_TAIL:-2000}" "$f"; done
echo "### pstore"; ls -la /sys/fs/pstore 2>/dev/null
for f in /sys/fs/pstore/*; do [ -f "$f" ] || continue; echo "### pstore:$f"; cat "$f"; done
EOS
}

cmd_pull() {
	local tag="${1:-manual}" ts out
	ts="$(date +%Y%m%d-%H%M%S)"
	out="device/logs/devlogs-${tag}-${ts}"
	mkdir -p "$out"
	echo "[devlogs] -> $out"
	if ! _remote_snapshot >"$device/out/device-snapshot.txt" 2>"$device/out/ssh.err"; then
		echo "[devlogs] SSH snapshot failed:"; cat "$device/out/ssh.err" >&2; return 1
	fi
	# Split out the big ones for convenience.
	awk '/^### dmesg$/{f=1;next} /^### /{f=0} f' "$device/out/device-snapshot.txt" >"$device/out/dmesg.txt"
	grep -E '^### (uname|uptime|boot_id|power/state|power/mem_sleep)$' -A1 "$device/out/device-snapshot.txt" >"$device/out/summary.txt"
	# Raw phosh/elogind, extracted from the snapshot.
	sed -n '/^### \/run\/phosh\.log$/,/^### \/run\//p' "$device/out/device-snapshot.txt" | sed '$d' >"$device/out/phosh.log"
	sed -n '/^### \/run\/elogind\.log$/,/^### \/run\//p' "$device/out/device-snapshot.txt" | sed '$d' >"$device/out/elogind.log"
	printf 'boot_id:  '; sed -n '/^### boot_id$/{n;p}' "$device/out/summary.txt"
	printf 'dmesg:    '; wc -l <"$device/out/dmesg.txt"; printf 'phosh:    '; wc -l <"$device/out/phosh.log"
}

cmd_pstore() {
	echo "== /sys/fs/pstore on $TAB =="
	"${SSH[@]}" 'ls -la /sys/fs/pstore; for f in /sys/fs/pstore/*; do [ -f "$f" ] || continue; echo "===== $f"; cat "$f"; done'
}

cmd_tail() {
	exec "${SSH[@]}" 'dmesg -w'
}

cmd_serial() {
	local secs="${1:-0}"
	exec device/scripts/serial-log.sh "$secs"
}

cmd_watch() {
	local secs="${1:-120}" interval="${2:-10}" end tag
	local b0 b1
	b0="$("${SSH[@]}" cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
	echo "[watch] boot_id=$b0 for ${secs}s, pull every ${interval}s"
	end=$(( $(date +%s) + secs ))
	while [ "$(date +%s)" -lt "$end" ]; do
		cmd_pull "watch" || true
		sleep "$interval"
		b1="$("${SSH[@]}" cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
		[ "$b1" != "$b0" ] && { echo "[watch] RESET detected: $b0 -> $b1"; b0="$b1"; }
	done
}

case "${1:-}" in
	pull)   shift; cmd_pull "${1:-manual}" ;;
	pstore) shift; cmd_pstore ;;
	tail)   shift; cmd_tail ;;
	serial) shift; cmd_serial "${1:-0}" ;;
	watch)  shift; cmd_watch "${1:-120}" "${2:-10}" ;;
	*) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
