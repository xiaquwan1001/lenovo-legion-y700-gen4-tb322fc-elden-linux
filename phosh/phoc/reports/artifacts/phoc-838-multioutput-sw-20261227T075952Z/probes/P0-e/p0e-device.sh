#!/bin/sh
# p0e-device.sh — P0-e probe: nested wayland child close via wlr-ftl-close.
# POSIX sh, uploaded to /tmp/phoc-838-mo/p0e.sh and run as root; phoc/clients
# run as uid 1001 with isolated XDG dirs.
set -u
BASE=/tmp/phoc-838-mo
UID_RUN=1001
OUT=$BASE/run-p0e/out
rm -rf "$BASE/run-p0e"
mkdir -p "$BASE/run-p0e/xdg" "$BASE/run-p0e/state" "$BASE/run-p0e/home/.config" "$OUT"
chmod 700 "$BASE/run-p0e/xdg"
chown -R "$UID_RUN:$UID_RUN" "$BASE/run-p0e"

as_u() {
	setpriv --reuid="$UID_RUN" --regid="$UID_RUN" --init-groups -- "$@"
}
wclient() { # disp timeout cmd...
	d=$1; t=$2; shift 2
	as_u env WAYLAND_DISPLAY="$d" timeout -k 2 "$t" "$@"
}
export XDG_RUNTIME_DIR=$BASE/run-p0e/xdg
export XDG_STATE_HOME=$BASE/run-p0e/state
export XDG_CONFIG_HOME=$BASE/run-p0e/home/.config
export HOME=$BASE/run-p0e/home
export GSETTINGS_BACKEND=memory
export GSETTINGS_SCHEMA_DIR=$BASE/schemas
unset DISPLAY WAYLAND_DISPLAY XDG_SESSION_TYPE
printf '# p0e\n' > "$BASE/run-p0e/phoc.ini"

wait_sock() {
	i=0
	while [ "$i" -lt 100 ]; do
		[ -S "$XDG_RUNTIME_DIR/$1" ] && return 0
		sleep 0.1 2>/dev/null || sleep 1
		i=$((i + 1))
	done
	return 1
}

(cd "$BASE/run-p0e" && exec setpriv --reuid="$UID_RUN" --regid="$UID_RUN" --init-groups -- \
	env WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 \
	timeout -k 5 40 "$BASE/phoc" -v --socket mo-parent -C "$BASE/run-p0e/phoc.ini" \
	> "$OUT/phoc-p.log" 2>&1) &
PPID_=$!
echo "$PPID_" > "$OUT/phoc-p.pid"
wait_sock mo-parent || echo "parent_socket_timeout" > "$OUT/probe-p0e.txt"
wclient mo-parent 10 wlr-randr --output HEADLESS-1 --custom-mode 1904x1520 > "$OUT/parent-mode.txt" 2>&1
sleep 1

(cd "$BASE/run-p0e" && exec setpriv --reuid="$UID_RUN" --regid="$UID_RUN" --init-groups -- \
	env WAYLAND_DISPLAY=mo-parent WLR_BACKENDS=wayland WLR_WL_OUTPUTS=2 \
	timeout -k 5 40 "$BASE/phoc" -v --socket mo-c -C "$BASE/run-p0e/phoc.ini" \
	> "$OUT/phoc-c.log" 2>&1) &
CPID_=$!
echo "$CPID_" > "$OUT/phoc-c.pid"
wait_sock mo-c || echo "child_socket_timeout" >> "$OUT/probe-p0e.txt"
sleep 2
wclient mo-c 10 wlr-randr > "$OUT/randr-before.txt" 2>&1
echo "randr_before_rc=$?" >> "$OUT/randr-before.txt"
wclient mo-parent 10 wlrctl toplevel list > "$OUT/toplevels-before.txt" 2>&1
wclient mo-parent 10 "$BASE/bin/wlr-ftl-close" --list > "$OUT/ftl-list.txt" 2>&1
echo "ftl_list_rc=$?" >> "$OUT/ftl-list.txt"

wclient mo-parent 10 "$BASE/bin/wlr-ftl-close" --app-id wlroots \
	--title "wlroots - WL-2" --timeout 5 > "$OUT/ftl-close-wl2.txt" 2>&1
echo "close_rc=$?" >> "$OUT/ftl-close-wl2.txt"
sleep 2
wclient mo-c 10 wlr-randr > "$OUT/randr-after.txt" 2>&1
echo "randr_after_rc=$?" >> "$OUT/randr-after.txt"
wclient mo-parent 10 wlrctl toplevel list > "$OUT/toplevels-after.txt" 2>&1
{
	echo "child_alive=$(kill -0 "$CPID_" 2>/dev/null && echo yes || echo no)"
	echo "parent_alive=$(kill -0 "$PPID_" 2>/dev/null && echo yes || echo no)"
	# managed process is `timeout`; check the phoc comm under it
	echo "phoc_comm=$(ps -eo comm | grep -cx phoc)"
} > "$OUT/probe-p0e.txt"

kill -TERM "$CPID_" "$PPID_" 2>/dev/null
sleep 0.5
kill -KILL "$CPID_" "$PPID_" 2>/dev/null
sleep 0.5
echo "after_kill_phoc_comm=$(ps -eo comm | grep -cx phoc)" >> "$OUT/probe-p0e.txt"
echo "p0e done"
