#!/bin/bash
# run-sw.sh — host-side runner for the phoc !838 multi-output software fixture
# (draft §3 S1–S7, §5 P0-a…P0-g, §6). The hardware track (H2) lives in
# hil-dp-switch.sh.
#
#   run-sw.sh                      # default = --selftest (offline, no device)
#   run-sw.sh --selftest           # offline self-test (no ssh/device-ctl calls)
#   run-sw.sh --dry-run [MODE...]  # print plan only, no device access
#   run-sw.sh --run MODE...        # real device run: lock -> put -> run -> get -> assert
#
# MODE: P0-a P0-b P0-c P0-d P0-f P0-g S1 S2 S3 S3b S4 S5 S6 S7
#       (groups: p0, s1-s4, s5-s6, all)
#
# Env overrides: PHOC_MO_BUILD=0002b|0001|main, PHOC_MO_OUTPUTS (S1, default 2),
#   PHOC_MO_ROUNDS (S6, default 5), PHOC_MO_PARENT_MODE (topology B parent
#   custom mode), PHOC_BIN_HOST / PHOC_LIB_HOST (bypass the build profile),
#   PHOC_MO_TAG, PHOC_MO_EVIDENCE_DIR, PHOC_MO_BASE (device work root),
#   PHOC_MO_ARTIFACTS, PHOC_MO_WORK, PHOC_MO_SCHEMA_XML, PHOC_MO_GSCHEMAS,
#   PROBE_OUT, DEVICE_CTL, PHOC_MO_USR_PHOC_SHA (stock /usr/bin/phoc readback).
#
# Device access only happens under --run: device/scripts/lib-device-lock.sh
# (fd 9) is held for the whole batch and every remote call goes through
# device/scripts/device-ctl (put/ssh/get) with an explicit S_TIMEOUT.
set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELF_DIR/../../../.." && pwd)
SELF=$SELF_DIR/$(basename "$0")
ASSERT_PY=$SELF_DIR/assert-multioutput.py
DEVICE_SCRIPT=$SELF_DIR/device-phoc-nested.sh
HIL_SCRIPT=$SELF_DIR/hil-dp-switch.sh
PROBES_DIR=$(cd "$SELF_DIR/../probes" && pwd)
DC=${DEVICE_CTL:-$REPO/device/scripts/device-ctl}
LOCK_LIB=${DEVICE_LOCK_LIB:-$REPO/device/scripts/lib-device-lock.sh}

BASE=${PHOC_MO_BASE:-/tmp/phoc-838-mo}
ART_ROOT=${PHOC_MO_ARTIFACTS:-$REPO/phosh/phoc/reports/artifacts}
WORK_ROOT=${PHOC_MO_WORK:-$REPO/device/out/phoc-838-mo-sw}
BACKUP_DIR=${PHOC_MO_BIN_DIR:-$REPO/phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/backup}
# "--build main" control (no 0001 => one global layout transaction). P0-h host
# check (2026-12-26): /opt/elden/arm64-sid/build-phoc-src0591/build/src/phoc
# (7443112 B, not stripped) exports phoc_layout_transaction_get_default and has
# no phoc_output_get_layout_transaction / *_get_generation, i.e. it is a
# global-transaction build; pass it via PHOC_BIN_HOST=... (self-contained, no
# libwlroots NEEDED). Its exact commit is still unverified, so it is not the
# default here.
MAIN_CONTROL=${PHOC_MO_MAIN_CONTROL:-$REPO/device/out/phoc-838-main-control/phoc}
SCHEMA_XML=${PHOC_MO_SCHEMA_XML:-/tmp/phoc-838-rework-20261226/data/mobi.phosh.phoc.gschema.xml}
PROBE_OUT=${PROBE_OUT:-$REPO/device/out/phoc-838-mo-probes}
# stock Debian phoc 0.59.0-1 readback baseline (r126 §1)
USR_PHOC_SHA=${PHOC_MO_USR_PHOC_SHA:-0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882}

BUILD=${PHOC_MO_BUILD:-0002b}
N_OUT=${PHOC_MO_OUTPUTS:-2}
ROUNDS=${PHOC_MO_ROUNDS:-5}
PARENT_MODE=${PHOC_MO_PARENT_MODE:-1904x1520}
TAG_OVERRIDE=${PHOC_MO_TAG:-}
EVID_OVERRIDE=${PHOC_MO_EVIDENCE_DIR:-}
SCENARIO_TIMEOUT=${PHOC_MO_SCENARIO_TIMEOUT:-300}

ALL_MODES="P0-a P0-b P0-c P0-d P0-f P0-g S1 S2 S3 S3b S4 S5 S6 S7"
P0_MODES="P0-a P0-b P0-c P0-d P0-f P0-g"

DRY=0

usage() {
	sed -n '2,24p' "$SELF"
}

# --- helpers ------------------------------------------------------------------
say() { printf '%s\n' "$*"; }

mode_known() {
	case " $ALL_MODES " in
	*" $1 "*) return 0 ;;
	*) return 1 ;;
	esac
}

expand_modes() { # args -> one mode per line
	local m
	for m in "$@"; do
		case $m in
		p0) printf '%s\n' $P0_MODES ;;
		s1-s4) printf '%s\n' S1 S2 S3 S3b S4 ;;
		s5-s6) printf '%s\n' S5 S6 ;;
		all) printf '%s\n' $ALL_MODES ;;
		*) printf '%s\n' "$m" ;;
		esac
	done
}

needs_probes() { # mode -> probe names (one per line)
	case $1 in
	P0-c|P0-g|S1|S2|S3|S3b|S4|S5|S6) say phoc-layer-stall ;;
	esac
	case $1 in
	S5|S6) say wlr-ftl-close ;;
	esac
	return 0
}

resolve_phoc_bin() {
	case $BUILD in
	0002b) printf '%s\n' "${PHOC_BIN_HOST:-$BACKUP_DIR/phoc-838-0001-0002b}" ;;
	0001) printf '%s\n' "${PHOC_BIN_HOST:-$BACKUP_DIR/phoc-838-0001}" ;;
	main) printf '%s\n' "${PHOC_BIN_HOST:-$MAIN_CONTROL}" ;;
	*) printf '%s\n' "${PHOC_BIN_HOST:-}" ;;
	esac
}

resolve_phoc_lib() {
	printf '%s\n' "${PHOC_LIB_HOST:-$BACKUP_DIR/libwlroots-0.20.so}"
}

# check_prereqs MODE BIN LIB -> rc 0 ok, messages on stderr
check_prereqs() {
	local mode=$1 bin=$2 lib=$3 rc=0 p
	if [ ! -f "$bin" ]; then
		if [ "$BUILD" = main ]; then
			echo "prereq: main control build missing: $bin (draft §5 P0-h: build main 01b6fde in chroot or set PHOC_BIN_HOST)" >&2
		else
			echo "prereq: missing phoc binary: $bin" >&2
		fi
		rc=1
	fi
	[ -f "$lib" ] || { echo "prereq: missing libwlroots: $lib" >&2; rc=1; }
	[ -f "$DEVICE_SCRIPT" ] || { echo "prereq: missing $DEVICE_SCRIPT" >&2; rc=1; }
	[ -f "$ASSERT_PY" ] || { echo "prereq: missing $ASSERT_PY" >&2; rc=1; }
	if [ -z "${PHOC_MO_GSCHEMAS:-}" ]; then
		[ -f "$SCHEMA_XML" ] || { echo "prereq: missing schema xml $SCHEMA_XML (set PHOC_MO_SCHEMA_XML or PHOC_MO_GSCHEMAS)" >&2; rc=1; }
		command -v glib-compile-schemas >/dev/null 2>&1 || { echo "prereq: glib-compile-schemas not found on host" >&2; rc=1; }
	else
		[ -f "$PHOC_MO_GSCHEMAS" ] || { echo "prereq: PHOC_MO_GSCHEMAS=$PHOC_MO_GSCHEMAS not a file" >&2; rc=1; }
	fi
	for p in $(needs_probes "$mode"); do
		[ -x "$PROBE_OUT/$p" ] || { echo "prereq: missing probe $PROBE_OUT/$p (run probes/build-probes.sh)" >&2; rc=1; }
	done
	return $rc
}

prepare_schema() { # workdir
	local work=$1
	mkdir -p "$work/schemas" "$work/schemas-src"
	if [ -n "${PHOC_MO_GSCHEMAS:-}" ]; then
		cp "$PHOC_MO_GSCHEMAS" "$work/schemas/gschemas.compiled"
		return 0
	fi
	cp "$SCHEMA_XML" "$work/schemas-src/mobi.phosh.phoc.gschema.xml" || return 1
	glib-compile-schemas --targetdir="$work/schemas" "$work/schemas-src" || return 1
}

# --- device access wrappers (print-only under --dry-run) -----------------------
dctl() { # device-ctl args...
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl %s\n' "$*"
		return 0
	fi
	"$DC" "$@" >/dev/null
}

dctl_get() { # remote path local path
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl get %s %s\n' "$1" "$2"
		return 0
	fi
	"$DC" get "$1" "$2" >/dev/null
}

dssh() { # timeout_secs remote command
	local tmo=$1
	shift
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl ssh (S_TIMEOUT=%s) %s\n' "$tmo" "$*"
		return 0
	fi
	S_TIMEOUT=$tmo "$DC" ssh "$@"
}

# --- one mode -----------------------------------------------------------------
run_one() {
	local mode=$1
	local tag=$mode
	if [ -z "$TAG_OVERRIDE" ] && [ "$N_OUT" != 2 ] && [ "$mode" = S1 ]; then
		tag="$mode-n$N_OUT"
	fi
	[ -n "$TAG_OVERRIDE" ] && tag=$TAG_OVERRIDE

	local bin lib work evid
	bin=$(resolve_phoc_bin)
	lib=$(resolve_phoc_lib)
	work=$WORK_ROOT/$STAMP/$mode-$tag
	if [ -n "$EVID_OVERRIDE" ]; then
		evid=$EVID_OVERRIDE
	elif [ -n "$TAG_OVERRIDE" ]; then
		evid=$EVID_ROOT/$TAG_OVERRIDE
	else
		evid=$EVID_ROOT/$mode
	fi

	say "== mode=$mode build=$BUILD tag=$tag base=$BASE"
	if [ "$DRY" = 1 ]; then
		check_prereqs "$mode" "$bin" "$lib" ||
			say "[dry-run] (prerequisite gap reported above; plan printed anyway)"
	else
		check_prereqs "$mode" "$bin" "$lib" || return 3
	fi

	if [ "$DRY" = 1 ]; then
		printf '[dry-run] prepare schema: glib-compile-schemas --targetdir=%s/schemas %s\n' "$work" "$work/schemas-src"
	else
		mkdir -p "$work"
		prepare_schema "$work" || { echo "prereq: schema compile failed" >&2; return 3; }
	fi

	dssh 60 "mkdir -p $BASE/bin $BASE/schemas $BASE/run"
	dctl put "$bin" "$BASE/phoc" --mode 755
	dctl put "$lib" "$BASE/libwlroots-0.20.so"
	dctl put "$work/schemas/gschemas.compiled" "$BASE/schemas/gschemas.compiled" --mode 644
	dctl put "$DEVICE_SCRIPT" "$BASE/device-phoc-nested.sh" --mode 755
	local p
	for p in $(needs_probes "$mode"); do
		dctl put "$PROBE_OUT/$p" "$BASE/bin/$p" --mode 755
	done

	local envs="PHOC_MO_TAG=$tag PHOC_MO_OUTPUTS=$N_OUT PHOC_MO_ROUNDS=$ROUNDS PHOC_MO_PARENT_MODE=$PARENT_MODE"
	dssh "$SCENARIO_TIMEOUT" "$envs sh $BASE/device-phoc-nested.sh $mode"

	local tar=$BASE/out-$tag.tar
	dssh 60 "cd $BASE/run/$tag && tar cf $tar out && ls -l $tar"
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl get %s %s\n' "$tar" "$work/out.tar"
		printf '[dry-run] tar xf %s -C %s\n' "$work/out.tar" "$evid"
		printf '[dry-run] python3 %s --evidence %s --mode %s --build %s --usr-phoc-sha %s --out %s/summary.json\n' \
			"$ASSERT_PY" "$evid" "$mode" "$BUILD" "$USR_PHOC_SHA" "$evid"
		printf '[dry-run] device-ctl ssh (S_TIMEOUT=60) rm -rf %s; check absent\n' "$BASE"
		say "screen_teardown=N/A (nested/headless phoc fixture: 不驱动物理面板)"
		return 0
	fi

	mkdir -p "$evid"
	# 屏态终态：本夹具为 nested/headless phoc 隔离场景，不驱动物理面板 → 显式记 N/A + 原因
	printf 'screen_teardown=N/A\nscreen_teardown_reason=host-side nested/headless phoc fixture（不驱动物理面板；live 会话屏态不受本夹具控制）\n' \
		> "$evid/screen-teardown.txt"
	say "screen_teardown=N/A (nested/headless phoc fixture: 不驱动物理面板)"
	local arc=0
	if ! dctl_get "$tar" "$work/out.tar"; then
		echo "fetch: device-ctl get failed for $tar" >&2
		arc=1
	elif ! tar xf "$work/out.tar" -C "$evid"; then
		echo "fetch: tar xf failed for $work/out.tar" >&2
		arc=1
	else
		say "-- fetched evidence into $evid"
		python3 "$ASSERT_PY" --evidence "$evid" --mode "$mode" --build "$BUILD" \
			--usr-phoc-sha "$USR_PHOC_SHA" --out "$evid/summary.json"
		arc=$?
		say "-- assert rc=$arc"
	fi

	# the device work root is only a scratch area; evidence is already on the host
	dssh 60 "rm -rf $BASE; [ -e $BASE ] && echo base_present || echo base_absent"
	return $arc
}

# --- selftest -----------------------------------------------------------------
selftest() {
	local rc=0 out
	ok() { printf 'ok   %s\n' "$1"; }
	bad() { printf 'FAIL %s\n' "$1"; rc=1; }

	bash -n "$SELF" >/dev/null 2>&1 && ok "bash -n run-sw.sh" || bad "bash -n run-sw.sh"
	sh -n "$DEVICE_SCRIPT" >/dev/null 2>&1 && ok "sh -n device-phoc-nested.sh" || bad "sh -n device-phoc-nested.sh"
	bash -n "$PROBES_DIR/build-probes.sh" >/dev/null 2>&1 && ok "bash -n probes/build-probes.sh" || bad "bash -n probes/build-probes.sh"
	if [ -f "$HIL_SCRIPT" ]; then
		bash -n "$HIL_SCRIPT" >/dev/null 2>&1 && ok "bash -n hil-dp-switch.sh" || bad "bash -n hil-dp-switch.sh"
	else
		bad "hil-dp-switch.sh missing"
	fi
	command -v python3 >/dev/null 2>&1 || { bad "python3 not found"; return 1; }
	if out=$(python3 "$ASSERT_PY" --selftest 2>&1); then
		ok "assert-multioutput.py --selftest ($out)"
	else
		bad "assert-multioutput.py --selftest: $out"
	fi
	if out=$(bash "$PROBES_DIR/build-probes.sh" --selftest 2>&1); then
		ok "build-probes.sh --selftest ($out)"
	else
		printf 'skip build-probes.sh --selftest (%s)\n' "$out"
	fi

	# dry-run must print a full plan and never call device-ctl
	for m in S1 S5 P0-a; do
		out=$(DEVICE_CTL=/nonexistent/device-ctl bash "$SELF" --dry-run "$m" 2>&1)
		if [ $? -ne 0 ]; then
			bad "--dry-run $m rc!=0: $out"
			continue
		fi
		printf '%s' "$out" | grep -q "\[dry-run\] device-ctl put .*/device-phoc-nested.sh" ||
			{ bad "--dry-run $m: no device-phoc-nested.sh put in plan"; continue; }
		printf '%s' "$out" | grep -q "device-phoc-nested.sh $m" ||
			{ bad "--dry-run $m: scenario command missing"; continue; }
		printf '%s' "$out" | grep -q "assert-multioutput.py --evidence .* --mode $m" ||
			{ bad "--dry-run $m: assert command missing"; continue; }
		ok "--dry-run $m plan"
	done
	if out=$(DEVICE_CTL=/nonexistent/device-ctl bash "$SELF" --dry-run all 2>&1); then
		n=$(printf '%s' "$out" | grep -c "^== mode=")
		[ "$n" = 14 ] && ok "--dry-run all covers 14 modes" || bad "--dry-run all modes=$n (want 14)"
	else
		bad "--dry-run all rc!=0"
	fi

	# no personal paths / serials hardcoded in this fixture's scripts
	local pat="/ho""me/[a-zA-Z0-9]|[x]uqianhui|192\.168\.7\.1"
	if grep -rnE --exclude-dir=__pycache__ --exclude='*.pyc' "$pat" "$SELF_DIR" "$PROBES_DIR" >/dev/null 2>&1; then
		bad "hardcoded personal path/serial in scripts:"
		grep -rnE --exclude-dir=__pycache__ --exclude='*.pyc' "$pat" "$SELF_DIR" "$PROBES_DIR" | sed 's/^/     /'
	else
		ok "no hardcoded personal path/serial"
	fi

	if [ "$rc" = 0 ]; then
		say "run-sw.sh --selftest: OK"
	else
		say "run-sw.sh --selftest: FAIL"
	fi
	say "screen_teardown=N/A (host-only selftest: 无 Linux 面板)"
	return $rc
}

# --- CLI ----------------------------------------------------------------------
ACTION=
MC=()
while [ $# -gt 0 ]; do
	case $1 in
	--selftest) ACTION=selftest ;;
	--dry-run) ACTION=dry ;;
	--run) ACTION=run ;;
	--build) BUILD=${2:-}; shift ;;
	--tag) TAG_OVERRIDE=${2:-}; shift ;;
	--evidence-dir) EVID_OVERRIDE=${2:-}; shift ;;
	--outputs) N_OUT=${2:-}; shift ;;
	--rounds) ROUNDS=${2:-}; shift ;;
	-h|--help) usage; exit 0 ;;
	-*) echo "run-sw.sh: unknown option $1" >&2; usage >&2; exit 2 ;;
	*) MC+=("$1") ;;
	esac
	shift
done

if [ -z "$ACTION" ]; then
	if [ ${#MC[@]} -eq 0 ]; then
		ACTION=selftest
	else
		ACTION=dry
	fi
fi

if [ "$ACTION" = selftest ]; then
	selftest
	exit $?
fi

case $BUILD in
0002b|0001|main) : ;;
*) echo "run-sw.sh: bad --build $BUILD (0002b|0001|main)" >&2; exit 2 ;;
esac

if [ ${#MC[@]} -eq 0 ]; then
	MC=(all)
fi
MODES=()
while IFS= read -r m; do
	[ -n "$m" ] || continue
	if ! mode_known "$m"; then
		echo "run-sw.sh: unknown mode '$m' (known: $ALL_MODES)" >&2
		exit 2
	fi
	MODES+=("$m")
done < <(expand_modes "${MC[@]}")

STAMP=$(date -u +%Y%m%dT%H%M%SZ)
EVID_ROOT=${EVID_OVERRIDE:-$ART_ROOT/phoc-838-multioutput-sw-$STAMP}

if [ "$ACTION" = dry ]; then
	DRY=1
else
	DRY=0
	[ -f "$DC" ] || { echo "run-sw.sh: device-ctl not found: $DC" >&2; exit 3; }
	[ -f "$LOCK_LIB" ] || { echo "run-sw.sh: lock lib not found: $LOCK_LIB" >&2; exit 3; }
	# shellcheck source=/dev/null
	. "$LOCK_LIB"
	device_lock_acquire || exit 1
fi

RC_ALL=0
for m in "${MODES[@]}"; do
	run_one "$m"
	rc=$?
	if [ "$rc" != 0 ]; then
		RC_ALL=$rc
	fi
done
exit "$RC_ALL"
