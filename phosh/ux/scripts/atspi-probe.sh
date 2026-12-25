#!/bin/bash
# atspi-probe.sh — host-side wrapper for phosh/ux/scripts/atspi-probe.py (AT-SPI tree on the tablet).
#
# The python part runs ON the device (python3 + Gio live there); this wrapper scp's it to
# /tmp, runs it under the device lock and a `timeout -k`, and drops every run into
# device/out/atspi-probe/<ts>/ (result.txt / stderr.txt / lock.log / meta.txt).
#
# usage:
#   phosh/ux/scripts/atspi-probe.sh [--list] [--grep NAME] [--actions-only] [--app APP]
#                          [--max-depth N] [--json]
#   phosh/ux/scripts/atspi-probe.sh --grep NAME --apply [--app APP]   # real DoAction 0 (whitelisted)
#   phosh/ux/scripts/atspi-probe.sh --path /org/a11y/atspi/accessible/N --apply [--app APP]
#                           # 按**精确 AT-SPI path** 点（无名图标按钮唯一可行的定位方式）
#
# Modes:
#   --list (default)        depth|app|role|name|actions|extents per node
#   --actions-only          only nodes that expose AT-SPI actions
#   --apply                 action mode: fire DoAction 0 on the first name match.
#                           Dry-run unless --apply; only app=phosh click actions pass
#                           the whitelist (else rc=3).
#
# Env: TAB (default root@192.168.7.1), DEV_TIMEOUT (60), LOCAL_TIMEOUT (120), OUT_ROOT.
# Exit codes come straight from atspi-probe.py: 0 ok, 2 usage, 3 whitelist refusal,
# 4 no match, 5 AT-SPI bus down, 6 matched node has no actions (GTK4 row, PITFALLS #799).
#
# 设备侧只写 /tmp/atspi-probe.py；任何 --apply 都受 .py 内白名单约束。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. "$ROOT/device/scripts/lib-ssh.sh"

TAB=${TAB:-root@192.168.7.1}
REMOTE_PY=/tmp/atspi-probe.py
PY_SRC=$ROOT/phosh/ux/scripts/atspi-probe.py
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/atspi-probe}
DEV_TIMEOUT=${DEV_TIMEOUT:-60}
LOCAL_TIMEOUT=${LOCAL_TIMEOUT:-120}
LOCK_WAIT=${LOCK_WAIT:-120}

MODE=list
ACTIONS_ONLY=0
APPLY=0
GREP_NAME=""
NODE_PATH=""
APP=""
MAX_DEPTH=8
JSON=""
BUS=""

while [ $# -gt 0 ]; do
	case "$1" in
		--list) MODE=list ;;
		--actions-only) ACTIONS_ONLY=1 ;;
		--grep) GREP_NAME=${2:?--grep needs a value}; shift ;;
		--name) MODE=action; GREP_NAME=${2:?--name needs a value}; shift ;;
		--path) MODE=action; NODE_PATH=${2:?--path needs a value}; shift ;;
		--apply) MODE=action; APPLY=1 ;;
		--app) APP=${2:?--app needs a value}; shift ;;
		--max-depth) MAX_DEPTH=${2:?--max-depth needs a value}; shift ;;
		--json) JSON=1 ;;
		--bus) BUS=${2:?--bus needs a value}; shift ;;
		-h|--help) sed -n '2,27p' "$0"; exit 0 ;;
		*) echo "atspi-probe: unknown argument: $1" >&2; exit 2 ;;
	esac
	shift
done

if [ "$MODE" = action ] && [ -z "$GREP_NAME" ] && [ -z "$NODE_PATH" ]; then
	echo "atspi-probe: --apply needs a node (--name NAME / --path PATH)" >&2
	exit 2
fi

# --- device argv (POSIX-quoted: the remote shell is dash) --------------------
posix_quote() { local s=$1; s=${s//\'/\'\\\'\'}; printf "'%s'" "$s"; }
DEV_ARGV=("$MODE")
if [ "$MODE" = action ]; then
	if [ -n "$NODE_PATH" ]; then DEV_ARGV+=(--path "$NODE_PATH"); else DEV_ARGV+=(--name "$GREP_NAME"); fi
	[ "$APPLY" = 1 ] && DEV_ARGV+=(--apply)
elif [ "$ACTIONS_ONLY" = 1 ]; then
	DEV_ARGV+=(--actions-only)
fi
if [ "$MODE" = list ] && [ -n "$GREP_NAME" ]; then DEV_ARGV+=(--grep "$GREP_NAME"); fi
[ -n "$APP" ] && DEV_ARGV+=(--app "$APP")
[ -n "$JSON" ] && DEV_ARGV+=(--json)
DEV_ARGV+=(--max-depth "$MAX_DEPTH")
[ -n "$BUS" ] && DEV_ARGV+=(--bus "$BUS")

DEV_CMD="timeout -k 5 $DEV_TIMEOUT python3 $REMOTE_PY"
for a in "${DEV_ARGV[@]}"; do DEV_CMD="$DEV_CMD $(posix_quote "$a")"; done

OUTDIR=$OUT_ROOT/$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUTDIR" || exit 2

export TAB REMOTE_PY PY_SRC OUTDIR DEV_CMD DEV_TIMEOUT SSH_OPTS LOCK_WAIT

INNER=$(cat <<'EOS'
set -u
printf 'mode_cmd=%s\n' "$DEV_CMD" > "$OUTDIR/meta.txt"
scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
	-o ConnectTimeout=8 "$PY_SRC" "$TAB:$REMOTE_PY" 2>>"$OUTDIR/meta.txt"
if [ $? -ne 0 ]; then
	printf 'scp_failed=1\n' >> "$OUTDIR/meta.txt"
	echo 5 > "$OUTDIR/rc"
	exit 0
fi
timeout -k 5 "$DEV_TIMEOUT" ssh $SSH_OPTS -n "$TAB" "$DEV_CMD" \
	>"$OUTDIR/result.txt" 2>"$OUTDIR/stderr.txt"
echo $? > "$OUTDIR/rc"
EOS
)

timeout -k 5 "$LOCAL_TIMEOUT" bash device/scripts/device-lock.sh bash -c "$INNER" >"$OUTDIR/lock.log" 2>&1
lock_rc=$?
rc=$(cat "$OUTDIR/rc" 2>/dev/null || echo 124)
printf 'lock_rc=%s rc=%s\n' "$lock_rc" "$rc" >> "$OUTDIR/meta.txt"

cat "$OUTDIR/result.txt" 2>/dev/null
cat "$OUTDIR/stderr.txt" 2>/dev/null >&2
echo "[atspi-probe] out=$OUTDIR rc=$rc" >&2
exit "$rc"
