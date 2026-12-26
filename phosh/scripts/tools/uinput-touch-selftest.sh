#!/usr/bin/env bash
# uinput-touch-selftest.sh — uinput-touch 多点/脚本化升级的 host 离线自检（不碰设备、不开 /dev/uinput）。
#   usage: phosh/scripts/tools/uinput-touch-selftest.sh
# 覆盖：--host 构建 → 二进制 --selftest → 旧子命令 dry-run 向后兼容 → script 正/阴事件序列 →
#       INPUT_PROP_DIRECT / 默认 mode 尺寸静态断言。
set -u
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/../../.." && pwd)
SRC="$SCRIPT_DIR/uinput-touch.c"
BIN="$ROOT/device/out/tools/uinput-touch-host"

pass=0; total=0
ok() { total=$((total + 1)); pass=$((pass + 1)); echo "[selftest] $1 PASS"; }
bad() { total=$((total + 1)); echo "[selftest] $1 FAIL: $2"; }
check() { # check <name> <want_rc> <pattern> -- cmd...
	local name=$1 want=$2 pat=$3; shift 4
	local out rc
	out=$("$@" 2>&1); rc=$?
	if [ "$rc" != "$want" ]; then
		bad "$name" "rc=$rc want=$want"
		printf '%s\n' "$out" | sed 's/^/           | /'
		return
	fi
	if [ -n "$pat" ] && ! printf '%s\n' "$out" | grep -q -- "$pat"; then
		bad "$name" "输出缺 '$pat'"
		printf '%s\n' "$out" | sed 's/^/           | /'
		return
	fi
	ok "$name"
}

echo "== uinput-touch host 构建 =="
if ! bash "$SCRIPT_DIR/uinput-touch-build.sh" --host >/tmp/uinput-touch-selftest-build.log 2>&1; then
	echo "[selftest] host-build FAIL"; cat /tmp/uinput-touch-selftest-build.log; exit 1
fi
rm -f /tmp/uinput-touch-selftest-build.log
[ -x "$BIN" ] && ok "host-build-artifact" || { bad "host-build-artifact" "缺 $BIN"; exit 1; }

echo "== 静态断言（源码） =="
if grep -q 'UI_SET_PROPBIT, INPUT_PROP_DIRECT' "$SRC" && grep -q 'static int SW = 1904, SH = 3040;' "$SRC"; then
	ok "source-keeps-direct-and-1904x3040"
else
	bad "source-keeps-direct-and-1904x3040" "缺 INPUT_PROP_DIRECT 或默认尺寸不是 1904x3040"
fi

echo "== 二进制 --selftest（协议/脚本/坏输入） =="
out=$("$BIN" --selftest 2>/dev/null); rc=$?
if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q 'selftest PASS'; then
	ok "binary-selftest"
	printf '%s\n' "$out" | grep -v '^\[selftest\] .* PASS$' | sed 's/^/  /'
else
	bad "binary-selftest" "rc=$rc"
	printf '%s\n' "$out" | sed 's/^/           | /'
fi

echo "== 旧子命令 dry-run 向后兼容（不碰 /dev/uinput） =="
check "dry-tap" 0 'EV EV_ABS ABS_MT_SLOT 0' -- "$BIN" --dry-run tap 100 200
check "dry-tap-tracking-1" 0 'EV EV_ABS ABS_MT_TRACKING_ID 1' -- "$BIN" --dry-run tap 100 200
check "dry-long-press" 0 'SLEEP 900' -- "$BIN" --dry-run long-press 100 200 900
check "dry-swipe" 0 'EV EV_ABS ABS_MT_POSITION_X' -- "$BIN" --dry-run swipe 100 200 300 400 4
check "dry-hold-swipe" 0 'EV EV_ABS ABS_MT_SLOT 0' -- "$BIN" --dry-run hold-swipe 100 200 300 400 0 4
check "dry-hold-arc" 0 'EV EV_SYN SYN_REPORT 0' -- "$BIN" --dry-run hold-arc 100 200 300 400 0 4
check "usage-no-args" 2 'usage:' -- "$BIN"
check "usage-unknown-cmd" 2 'usage:' -- "$BIN" frobnicate 1 2
check "usage-argc" 2 'usage:' -- "$BIN" --dry-run swipe 1 2 3
# 越界坐标必须拒绝（rc=2）
out=$("$BIN" --dry-run tap 99999 10 2>&1); rc=$?
[ "$rc" = 2 ] && ok "dry-oob-rejected" || bad "dry-oob-rejected" "rc=$rc want=2"
# VS_W/VS_H 覆盖生效（缩放分母变化）
o1=$("$BIN" --dry-run tap 100 200 2>/dev/null | grep -m1 ABS_MT_POSITION_X)
o2=$(VS_W=2000 VS_H=3040 "$BIN" --dry-run tap 100 200 2>/dev/null | grep -m1 ABS_MT_POSITION_X)
[ "$o1" != "$o2" ] && ok "env-vs-w-h-override" || bad "env-vs-w-h-override" "VS_W/VS_H 未生效"

echo "== script 正/阴（多 slot 并发 + 脚本化轨迹） =="
TMP=$(mktemp -d /tmp/uinput-touch-selftest.XXXXXX) || exit 1
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/multi.script" <<'EOF'
# T4 风格：同一会话 down / 多步 move / up，两 slot 并发
down 0 200 300
sleep 40
down 1 800 300
move 0 220 300
move 0 240 300
up 0
move 1 780 300
up 1
EOF
out=$("$BIN" --dry-run --step-ms 0 script "$TMP/multi.script" 2>&1); rc=$?
n_slot0=$(printf '%s\n' "$out" | grep -c 'ABS_MT_SLOT 0')
n_slot1=$(printf '%s\n' "$out" | grep -c 'ABS_MT_SLOT 1')
n_btn1=$(printf '%s\n' "$out" | grep -c 'BTN_TOUCH 1')
n_btn0=$(printf '%s\n' "$out" | grep -c 'BTN_TOUCH 0')
n_dbl=$(printf '%s\n' "$out" | grep -c 'BTN_TOOL_DOUBLETAP 1')
if [ "$rc" = 0 ] && [ "$n_slot0" -ge 2 ] && [ "$n_slot1" -ge 2 ] && [ "$n_btn1" = 1 ] && [ "$n_btn0" = 1 ] && [ "$n_dbl" = 1 ]; then
	ok "script-multitouch-dry-run"
else
	bad "script-multitouch-dry-run" "rc=$rc slot0=$n_slot0 slot1=$n_slot1 btn1=$n_btn1 btn0=$n_btn0 dbl=$n_dbl"
fi
# 键盘（stdin）输入 + tap/drag 糖
out=$(printf 'tap 10 20\ndrag 10 20 30 40 4 10\n' | "$BIN" --dry-run --step-ms 0 script - 2>&1); rc=$?
if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q 'ABS_MT_TRACKING_ID -1'; then
	ok "script-stdin-sugar"
else
	bad "script-stdin-sugar" "rc=$rc"
fi
# 阴性：move 无 down / 未 down 就 up / 重复 down / 越界 / 语法错 / 缺文件
for case in \
	"move-without-down:move 0 10 20" \
	"up-without-down:up 0" \
	"double-down:down 0 10 20
down 0 30 40" \
	"oob:down 0 99999 20" \
	"syntax:down 0 x 20"; do
	name=${case%%:*}; body=${case#*:}
	printf '%s\n' "$body" > "$TMP/bad.script"
	out=$("$BIN" --dry-run script "$TMP/bad.script" 2>&1); rc=$?
	if [ "$rc" != 0 ] && ! printf '%s\n' "$out" | grep -q 'EV '; then
		ok "negative-$name"
	else
		bad "negative-$name" "rc=$rc（应非 0 且无事件输出）"
	fi
done
out=$("$BIN" --dry-run script "$TMP/does-not-exist.script" 2>&1); rc=$?
[ "$rc" != 0 ] && ok "negative-missing-file" || bad "negative-missing-file" "rc=$rc"

echo "== 确认无设备调用（PATH 打桩 ssh/adb/fastboot/device-ctl） =="
mkdir -p "$TMP/stubbin"
for tool in ssh adb fastboot device-ctl; do
	cat > "$TMP/stubbin/$tool" <<EOF
#!/bin/sh
echo "$tool" >> "$TMP/called"
exit 99
EOF
	chmod +x "$TMP/stubbin/$tool"
done
PATH="$TMP/stubbin:$PATH" "$BIN" --selftest >/dev/null 2>&1
PATH="$TMP/stubbin:$PATH" "$BIN" --dry-run tap 100 200 >/dev/null 2>&1
PATH="$TMP/stubbin:$PATH" "$BIN" --dry-run script "$TMP/multi.script" >/dev/null 2>&1
if [ ! -e "$TMP/called" ]; then
	ok "no-device-call"
else
	bad "no-device-call" "被调用：$(tr '\n' ' ' < "$TMP/called")"
fi

echo "[uinput-touch-selftest] $pass/$total PASS"
[ "$pass" = "$total" ]
