#!/bin/bash
# Text-only transport test. The probe runs in a separate tree with no device tools.
set -euo pipefail
root=$(cd "$(dirname "$0")/../../../.." && pwd)
rel=phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir -p "${rel%/*}" device/scripts bin
cp "$root/$rel" "$rel"
cp "$root/device/scripts/lib-ssh.sh" device/scripts/
export TRACE=$tmp/trace PATH="$tmp/bin:$PATH" TAB=root@fixture.invalid
unset DEV_UID PRIME_INDEX DEVICE_LOCK_HELD
for f in ssh scp adb fastboot; do
	# shellcheck disable=SC2016 # Expand TRACE in the stub process.
	printf '#!/bin/sh\necho forbidden >>"$TRACE"; exit 91\n' >"bin/$f"
done
# No image data or actual Python/PIL invocation: simulate only the metric.
cat >bin/python3 <<'EOF'
#!/bin/sh
printf 'metric\n' >>"$TRACE"
echo 0.02
EOF
cat >device/scripts/device-lock.sh <<'EOF'
#!/bin/bash
printf 'mock-lock\n' >>"$TRACE"
[[ $CASE != lock ]] || exit 3
exec "$@"
EOF
cat >device/scripts/device-ctl <<'EOF'
#!/bin/bash
set -eu
printf '%s\n' "$*" >>"$TRACE"
d=/tmp/gtk4-row.0123456789
case "$1:$2" in
	'ssh:mktemp -d /tmp/gtk4-row.XXXXXXXXXX') echo "$d" ;;
	"ssh:chmod 711 $d && install -d -m 700 -o 1001 $d/shots") ;;
	"ssh:rm -rf -- $d") [[ $CASE != cleanup ]] || exit 7 ;;
	"ssh:sh $d/dev.sh pointer 0 - prime $d/shots/prime") [[ $CASE != prime ]] || exit 3 ;;
	"ssh:sh $d/dev.sh pointer 2 - t1 $d/shots/t1") [[ $CASE != run ]] || exit 1 ;;
	put:*/uiclick)
		[[ $3 == "$d/uiclick" && $4 == --mode && $5 == 755 ]] || exit 94
		LC_ALL=C readelf -hW "$2" | grep -q 'Machine: *AArch64$'
		[[ $CASE != upload ]] || exit 5 ;;
	put:*/dev.sh)
		[[ $3 == "$d/dev.sh" && $4 == --mode && $5 == 600 ]] || exit 95
		sh -n "$2"
		if grep -Eq '/tmp/gtk4-row|@UID@|@BIN@|gcc|clang' "$2"; then exit 96; fi ;;
	"get:$d/shots/t1-focus.png"|"get:$d/shots/t1-after.png")
		[[ $CASE != download && $CASE != run ]] || exit 7
		printf 'placeholder\n' >"$3" ;;
	*) exit 97 ;;
esac
EOF
chmod +x bin/* device/scripts/device-ctl
run() {
	export CASE=$1
	local want=$2 rc=0
	shift 2
	: >"$TRACE"
	bash "$rel" --out out "$@" >result 2>err || rc=$?
	if [[ $rc != "$want" ]] || grep -Eq 'forbidden|gcc|clang|uiclick\.c' "$TRACE"; then
		printf 'FAIL %s rc=%s want=%s\n' "$CASE" "$rc" "$want" >&2
		tail -20 err "$TRACE" >&2
		exit 1
	fi
	case $CASE in
	build|zero|no_compiler) [[ ! -s $TRACE ]] ;;
	lock) grep -qx 'page_switch=fail lock_rc=3 dev_rc=missing prime_rc=none' err ;;
	*)
		[[ $(grep -cx 'mock-lock' "$TRACE") == 1 ]]
		[[ $(grep -Fxc 'ssh rm -rf -- /tmp/gtk4-row.0123456789' "$TRACE") == 1 ]]
		if [[ $CASE == ok ]]; then
			grep -qx metric "$TRACE"
			grep -q 'page_switch=ok' result
		else
			! grep -qx metric "$TRACE" || exit 1
		fi
		case $CASE in
		prime|run)
			! grep -q '^get ' "$TRACE" || exit 1
			if [[ $CASE == run ]]; then
				grep -qx 'page_switch=fail lock_rc=1 dev_rc=1 prime_rc=0' err
			else
				grep -qx 'page_switch=fail lock_rc=3 dev_rc=missing prime_rc=3' err
			fi ;;
		download) grep -qx 'page_switch=fail lock_rc=7 dev_rc=0 prime_rc=0' err ;;
		esac ;;
	esac
	echo "PASS $CASE rc=$rc"
}
run build 0 --build-only
sha256sum -c out/uiclick.sha256

# Run the generated POSIX sh in a subshell with text samples only.
mkdir -p out/shots
cat >out/servo-fixture.sh <<'EOF'
set -u
homes=0; pos=0; at_six=0
sleep() { :; }
timeout() { case "$*" in *' wtype '*) [ "$CASE" != wake ] ;; *) exit 90 ;; esac; }
setpriv() {
	while [ "$#" -gt 0 ]; do
		case "$1" in
		wlrctl) echo org.gnome.Settings; return ;;
		grim)
			# The second frame at k=6 is the independent pre-click sample.
			if [ "$homes:$pos" = 1:6 ]; then at_six=$((at_six+1)); fi
			echo "$homes:$pos" >"$2"; return ;;
		ydotool)
			[ "$2" != key ] || return 1
			[ "$2 $3" = 'mousemove --' ] || exit 91
			case "$4:$5" in
			-8000:-8000) homes=$((homes+1)); pos=0 ;;
			20:0) : ;;
			0:40|0:-40)
				[ "$CASE:$at_six" != move:2 ] || return 1
				pos=$((pos + $5/40)) ;;
			*) exit 92 ;;
			esac
			return ;;
		*/uiclick) echo "click=$homes:$pos" >>"$TRACE"; return ;;
		esac
		shift
	done
	exit 93
}
convert() {
	if [ "$CASE" = dim ] || [ "$CASE" = space ]; then
		case "$2" in
		-colorspace) if [ "$CASE" = dim ]; then echo 0.15; else echo 0.007; fi ;;
		*) echo 'srgb(40,40,44)' ;;
		esac
		return
	fi
	# Scan: k=3/4/6/8 hits 250/380/510/770. Replaying k=6 lands on 770.
	sample=none
	case "$homes:$pos" in
	1:3) sample=250 ;; 1:4) sample=380 ;; 1:6) sample=510 ;; 1:8) sample=770 ;;
	2:6) sample=770 ;; 2:4) sample=510 ;;
	esac
	case "$CASE:$pos" in
	reorder:2|lost:2) sample=510 ;;
	lost:6) sample=none ;;
	short:*) [ "$pos" -lt 6 ] || sample=none ;;
	shifted:5) sample=380 ;; shifted:6) sample=640 ;;
	esac
	# Drift/failure starts only on resampling, not during the scan itself.
	if [ "$at_six" -ge 2 ]; then
		case "$CASE" in
		gap|move)
			case "$pos" in 6) sample=770 ;; 5) sample=none ;; 4) sample=510 ;; esac ;;
		miss) sample=none ;;
		sample) return 1 ;;
		last) sample=none; [ "$pos" != 46 ] || sample=510 ;;
		down) sample=380; [ "$pos" != 7 ] || sample=510 ;;
		wrong) sample=380 ;;
		esac
	fi
	if [ "$3" = "%[pixel:p{600,$sample}]" ]; then echo 'srgb(61,61,64)'; else echo 'srgb(46,46,50)'; fi
}
. "${0%/*}/dev.sh"
EOF
servo() {
	export CASE=$1
	local want=$2 rc=0
	: >"$TRACE"
	sh -c '. out/servo-fixture.sh' out/dev.sh pointer 2 - t1 out/shots/t1 >servo.log || rc=$?
	grep -E '^servo_steps=|^target=|^pointer=|^preflight=' servo.log
	[[ $rc == "$want" ]]
	if [[ $want == 0 ]]; then
		[[ $(wc -l <"$TRACE") == 1 ]]
		grep -qx "click=$3" "$TRACE"
		local y=${6:-510}
		grep -qx "servo_steps=$4 target_y=$y hovered_y=$y corrections=$5" servo.log
	else
		[[ ! -s $TRACE ]]
		grep -Eq "^(target|pointer|preflight)=fail:$3" servo.log
	fi
	echo "PASS servo-$CASE rc=$rc"
}
servo stop 0 1:6 6 0
grep -qx 'scan=t1 k=6 hovered_y=510' servo.log
grep -qx 'scan_stop=idx=2 k=6' servo.log
grep -qx 'row_centers= 250 380 510' servo.log
grep -qx 'servo=t1 step=0 target_y=510 hovered_y=510 move_y=0' servo.log
[[ $(grep -c '^scan=' servo.log) == 7 ]]
servo reorder 0 1:6 6 0
grep -qx 'scan=t1 k=2 hovered_y=510' servo.log
grep -qx 'scan_stop=idx=2 k=6' servo.log
servo shifted 0 1:6 6 0 640
servo lost 1 not_reacquired
servo short 1 row_index_out_of_range
servo gap 0 1:4 6 2
grep -qx 'servo=t1 step=1 target_y=510 hovered_y=none move_y=-40' servo.log
servo down 0 1:7 6 1
servo last 0 1:46 6 40
servo move 1 move
servo sample 1 sample
servo miss 1 no_hover
servo wrong 1 wrong_row
servo wake 3 wtype
servo space 3 space
servo dim 3 locked_or_dim
export CASE=keyboard
: >"$TRACE"
sh -c '. out/servo-fixture.sh' out/dev.sh keyboard 2 - t1 out/shots/t1 >servo.log
grep -qx 'scan_stop=idx=0 k=3' servo.log
grep -qx 'focus_row_y=250 focus_k=3' servo.log
[[ $(<"$TRACE") == click=1:3 ]]
echo 'PASS keyboard rc=0'
run zero 2 --row 蓝牙 --repeat 0
HOME="$tmp/no-compiler" run no_compiler 6 --row 蓝牙
run ok 0 --row 蓝牙
# Reuse the same local directory: old output must never erase a transport failure.
for failure in lock upload prime run download cleanup; do
	run "$failure" 1 --row 蓝牙
done
