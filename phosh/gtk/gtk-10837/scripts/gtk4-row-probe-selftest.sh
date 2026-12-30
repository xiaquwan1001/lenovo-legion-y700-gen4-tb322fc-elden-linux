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
		[[ $CASE != download ]] || exit 7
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
	*)
		[[ $(grep -cx 'mock-lock' "$TRACE") == 1 ]]
		[[ $(grep -Fxc 'ssh rm -rf -- /tmp/gtk4-row.0123456789' "$TRACE") == 1 ]]
		if [[ $CASE == ok ]]; then
			grep -qx metric "$TRACE"
			grep -q 'page_switch=ok' result
		else
			! grep -qx metric "$TRACE" || exit 1
		fi ;;
	esac
	echo "PASS $CASE rc=$rc"
}
run build 0 --build-only
sha256sum -c out/uiclick.sha256
run zero 2 --row 蓝牙 --repeat 0
HOME="$tmp/no-compiler" run no_compiler 6 --row 蓝牙
run ok 0 --row 蓝牙
# Reuse the same local directory: old output must never erase a transport failure.
for failure in upload prime run download cleanup; do
	run "$failure" 1 --row 蓝牙
done
