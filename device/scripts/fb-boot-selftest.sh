#!/bin/bash
# fb-boot-selftest.sh — 离线自检 fastboot boot 槽闸（device/scripts/lib-fastboot.sh fb_boot_guard）
#
# 不碰设备：用临时假 fastboot 桩返回 getvar current-slot 的 a/b，断言：
#   active=b               → 放行（rc=0）
#   active=a               → 拒绝（rc=1）且提示 slot-switch.sh b
#   active=a + FB_ALLOW_ACTIVE_A=1 → 放行
#   getvar 无回显            → 拒绝
# 用法：bash device/scripts/fb-boot-selftest.sh
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d /tmp/fb-boot-selftest.XXXXXX) || exit 1
trap 'rm -rf "$tmp"' EXIT
cat >"$tmp/fastboot" <<'EOF'
#!/bin/sh
slot_file=$FAKE_SLOT_FILE
[ -f "$slot_file" ] || { echo "no slot" >&2; exit 1; }
slot=$(cat "$slot_file")
case "$*" in
	*getvar\ current-slot*) printf 'current-slot: %s\nFinished. Total time: 0.001s\n' "$slot" ;;
	*getvar\ product*)      printf 'product: elden_prc_wifi\nFinished. Total time: 0.001s\n' ;;
	*)                      echo "fake fastboot: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$tmp/fastboot"

pass=0 total=0
run_case() { # run_case <name> <slot|-> <want_rc> <allow_a> <out_pattern>
	local name=$1 slot=$2 want=$3 allow=$4 pat=$5 out rc
	if [ "$slot" = - ]; then rm -f "$tmp/slot"; else printf '%s' "$slot" >"$tmp/slot"; fi
	out=$(FB_BIN="$tmp/fastboot" FAKE_SLOT_FILE="$tmp/slot" SER=FAKESN \
		FB_ALLOW_ACTIVE_A="$allow" bash -c '. "$1"; fb_boot_guard' _ "$ROOT/device/scripts/lib-fastboot.sh" 2>&1)
	rc=$?
	total=$((total + 1))
	if [ "$rc" != "$want" ] || { [ -n "$pat" ] && ! printf '%s' "$out" | grep -q -- "$pat"; }; then
		echo "[fb-boot-selftest] $name FAIL (rc=$rc want=$want, 缺 '$pat')"
		printf '%s\n' "$out" | sed 's/^/    | /'
	else
		pass=$((pass + 1)); echo "[fb-boot-selftest] $name PASS"
	fi
}
run_case "active-b-allow"        b 0 0 ''
run_case "active-a-refuse"       a 1 0 'slot-switch.sh b'
run_case "active-a-override"     a 0 1 'FB_ALLOW_ACTIVE_A=1'
run_case "no-slot-refuse"        - 1 0 '读不到 current-slot'
echo "[fb-boot-selftest] $pass/$total PASS"
[ "$pass" = "$total" ]
