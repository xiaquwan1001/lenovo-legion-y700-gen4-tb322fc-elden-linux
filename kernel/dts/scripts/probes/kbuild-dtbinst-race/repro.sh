#!/bin/sh
# kernel/dts/scripts/probes/kbuild-dtbinst-race/repro.sh
#
# Reproducer for scripts/Makefile.dtbinst parallel mkdir race:
# `make dtbs_install -jN` installs many dtbs whose recipes are
#   `install -D -m 0644 $< $@`
# Each recipe implicitly creates its leading destination directory.
# With make -jN, two recipes can race on the same missing directory and
# `install -D` fails with `cannot create directory ...: File exists`
# (observed with uutils coreutils 0.10.0 install; GNU install is
# believed tolerant, see kernel/dts/archive/20261219-reports-old/kbuild-dtbinst-race-20261129.md).
#
# Modes:
#   ./repro.sh [-j N] [-r ROUNDS] [--kernel-tree DIR]
#       Synthetic mode (default): build a fake dtb tree in `mktemp -d`
#       (no repo pollution) that drives the exact recipe pattern of
#       scripts/Makefile.dtbinst, run N rounds, print "ROUNDS rounds,
#       M failed" and the first raw error line of each failing round.
#       With --kernel-tree DIR, instead run the real
#       `make ARCH=arm64 dtbs_install INSTALL_DTBS_PATH=...` in DIR
#       (tree must already have dtbs built, i.e. arch/*/boot/dts/**.dtb).
#   ./repro.sh --selftest
#       High-parallel rounds + -j1 negative control; exit 0 iff the
#       race is observed at -jN AND -j1 has 0 failures.
#
# Everything under timeout -k; no device actions, no network.

set -u

jobs=8
rounds=10
kernel_tree=""

usage() { echo "usage: $0 [-j N] [-r ROUNDS] [--kernel-tree DIR] | --selftest" >&2; }

while [ $# -gt 0 ]; do
	case "$1" in
	-j)        jobs="$2"; shift 2 ;;
	-j[0-9]*)  jobs="${1#-j}"; shift ;;
	-r)        rounds="$2"; shift 2 ;;
	-r[0-9]*)  rounds="${1#-r}"; shift ;;
	--kernel-tree) kernel_tree="$2"; shift 2 ;;
	--reuse-work) reuse_work="$2"; shift 2 ;;  # internal (selftest)
	--selftest) selftest=1; shift ;;
	-h|--help) usage; exit 0 ;;
	*) usage; exit 2 ;;
	esac
done

# 8 vendor dirs x 12 dummy "dtbs" mimics the real qcom/allwinner/... shape.
ndirs=40
nfiles=30

run_one_round() {
	# $1 = -j value, $2 = log file, $3 = dst dir; returns make's exit status.
	j="$1" log="$2" dst="$3"
	# ARCH/CROSS_COMPILE are passed through from the environment when set,
	# so a real kernel tree resolves its dtbs_install target (ARCH=arm64).
	# shellcheck disable=SC2086
	timeout -k 5 120 make -C "$work" -j "$j" \
		${ARCH:+ARCH="$ARCH"} ${CROSS_COMPILE:+CROSS_COMPILE="$CROSS_COMPILE"} \
		INSTALL_DTBS_PATH="$dst" dtbs_install >"$log" 2>&1
}

synthetic_tree() {
	work="$1"
	mkdir -p "$work/dts"
	vi=0
	while [ "$vi" -lt "$ndirs" ]; do
		v=$(printf 'v%02d' "$vi")
		mkdir -p "$work/dts/$v"
		i=0
		while [ "$i" -lt "$nfiles" ]; do
			: > "$work/dts/$v/board$i.dtb"
			i=$((i + 1))
		done
		vi=$((vi + 1))
	done
	# Minimal tree mirroring scripts/Makefile.dtbinst (v7.4-rc4) recipe:
	cat > "$work/Makefile" <<'EOF'
export LC_ALL := C

dst := $(INSTALL_DTBS_PATH)
dtbs := $(shell cd dts && find . -name '*.dtb' | sed 's|^\./||')
quiet_cmd_dtb_install = INSTALL $@
# NOTE: no kbuild `cmd` wrapper here; call install directly (this file is
# standalone, and an undefined $(call cmd,...) would silently no-op).
$(dst)/%: dts/%
	install -D -m 0644 $< $@
__dtbs_install: $(addprefix $(dst)/, $(dtbs))
	@:
dtbs_install: __dtbs_install
.PHONY: __dtbs_install dtbs_install
EOF
}

if [ "${selftest:-0}" = 1 ]; then
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT
	work="$tmp/with-race"
	synthetic_tree "$work"
	count_failed() { echo "$1" | sed -n 's/^\([0-9][0-9]*\) failed$/\1/p'; }
hi=$(sh "$0" -j 16 -r 10 --reuse-work "$work" 2>&1)
	echo "$hi"
	low=$(sh "$0" -j 1 -r 3 --reuse-work "$work" 2>&1)
	echo "$low"
	hif=$(count_failed "$hi"); lof=$(count_failed "$low")
	[ -n "$hif" ] && [ "$hif" -gt 0 ] || { echo "SELFTEST FAIL: race not reproduced at -j16"; exit 1; }
	[ -n "$lof" ] && [ "$lof" -eq 0 ] || { echo "SELFTEST FAIL: -j1 negative control failed"; exit 1; }
	echo "SELFTEST OK: race reproducible at -j16, -j1 clean"
	exit 0
fi

if [ -n "${reuse_work:-}" ]; then
	work="$reuse_work"
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT
elif [ -n "$kernel_tree" ]; then
	[ -d "$kernel_tree/scripts" ] || { echo "no scripts/ under $kernel_tree" >&2; exit 2; }
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT
	work="$kernel_tree"
else
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT
	work="$tmp/tree"
	synthetic_tree "$work"
fi

failed=0
r=0
while [ "$r" -lt "$rounds" ]; do
	dst="$tmp/dst-$r"
	log="$tmp/log-$r"
	rm -rf "$dst"
	if ! run_one_round "$jobs" "$log" "$dst"; then
		failed=$((failed + 1))
		echo "round $r FAILED ($(grep -m1 -e 'cannot create' -e 'cannot stat' -e 'Error 1' -e 'Error 2' "$log"))"
	fi
	r=$((r + 1))
done
# Guard against vacuous runs (synthetic mode only): last round must actually
# have installed every file (an empty/short dst means the Makefile no-op'd).
if [ "$failed" -eq 0 ] && [ -z "$kernel_tree" ]; then
	expected=$((ndirs * nfiles))
	got=$(find "$dst" -name '*.dtb' 2>/dev/null | wc -l)
	if [ "$got" -ne "$expected" ]; then
		echo "ERROR: dst has $got/$expected files -- reproducer Makefile is broken"
		exit 3
	fi
fi
echo "$failed failed"
[ "$failed" -eq 0 ]
