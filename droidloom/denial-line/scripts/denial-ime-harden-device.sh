#!/bin/sh
# denial-ime-harden-device.sh — Denial Mobile (fcitx5 + Rime) 输入法加固，设备侧 root 跑。
#
# 由 droidloom/denial-line/scripts/denial-ime-harden.sh scp 到设备 /tmp 再执行；幂等（可反复跑）。
# 做三件事：
#   1) Rime 切简体优先（default.custom.yaml：luna_pinyin_simp 置顶）并只列实际存在的方案，
#      消除 luna-pinyin 默认 schema_list 里 bopomofo/cangjie5/terra_pinyin 的 missing input schema 告警；
#   2) fcitx5 启动前守门（ExecStartPre）：把 profile 的 DefaultIM 与 Groups/0/Items/0 钉回 rime
#      （PITFALLS #619：fcitx5 退出会写回当前 IM，DefaultIM=keyboard-us 时新 IC 拿英文）；
#   3) 按 #619 的顺序（停 unit → kill 残留 → 写 profile → 起 unit）重启 fcitx5 让改动生效。
#
# 回退：把 *.bak-20261218 拷回、删 default.custom.yaml、去掉 unit 的 ExecStartPre 行、重启 fcitx5。
set -eu

UHOME=/home/xuqianhui1001
RIME="$UHOME/.local/share/fcitx5/rime"
FCONF="$UHOME/.config/fcitx5"
GUARD=/usr/local/libexec/fcitx5-profile-guard.sh
UNIT=/etc/systemd/user/fcitx5.service
TAG=bak-20261218

asuser() {
	setpriv --reuid=1001 --regid=1001 --init-groups \
		env HOME="$UHOME" XDG_RUNTIME_DIR=/run/user/1001 \
		WAYLAND_DISPLAY=wayland-1 \
		DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus "$@"
}

# ---------------------------------------------------------------- 1. Rime：简体优先 + 清理缺方案告警
mkdir -p "$RIME"
if [ -f "$RIME/default.custom.yaml" ] && [ ! -f "$RIME/default.custom.yaml.$TAG" ]; then
	cp "$RIME/default.custom.yaml" "$RIME/default.custom.yaml.$TAG"
fi
cat > "$RIME/default.custom.yaml" <<'EOF'
# Denial Mobile IME 加固（2026-12-18）：简体优先 + 只列已装方案。
# luna-pinyin 包默认 schema_list 还列了 bopomofo/bopomofo_tw/cangjie5/terra_pinyin（没装），
# 每次 rime 部署都报 "missing input schema" —— 这里重写清单消掉告警。
patch:
  schema_list:
    - schema: luna_pinyin_simp
    - schema: luna_pinyin
    - schema: luna_pinyin_fluency
    - schema: stroke
EOF
chown 1001:1001 "$RIME/default.custom.yaml"
chmod 600 "$RIME/default.custom.yaml"

# ---------------------------------------------------------------- 2. fcitx5 profile 守门（ExecStartPre）
mkdir -p /usr/local/libexec
cat > "$GUARD" <<'EOF'
#!/bin/sh
# fcitx5-profile-guard.sh — fcitx5 启动前把 profile 钉回 Rime 中文（PITFALLS #619）。
# fcitx5 退出会把当前 IM 写回 profile；DefaultIM=keyboard-us 时新 IC 会拿英文、Rime 不参与。
P="${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile"
[ -f "$P" ] || exit 0
TMP="$P.guard.$$"
awk '
/^\[Groups\/0\][ \t]*$/ { s="g"; print; next }
/^\[Groups\/0\/Items\/0\][ \t]*$/ { s="i0"; print; next }
/^\[/ { s="" }
s=="g" && /^DefaultIM=/ { print "DefaultIM=rime"; next }
s=="i0" && /^Name=/ { print "Name=rime"; next }
{ print }
' "$P" > "$TMP" && mv "$TMP" "$P"
EOF
chmod 0755 "$GUARD"

if [ -f "$UNIT" ]; then
	if ! grep -q "^ExecStartPre=$GUARD" "$UNIT"; then
		[ -f "$UNIT.$TAG" ] || cp "$UNIT" "$UNIT.$TAG"
		# 插在 [Service] 后第一行
		awk -v line="ExecStartPre=$GUARD" '
			{ print }
			/^\[Service\][ \t]*$/ && !done { print line; done=1 }
		' "$UNIT.$TAG" > "$UNIT"
	fi
fi

# ---------------------------------------------------------------- 3. 按 #619 顺序重启 fcitx5
asuser systemctl --user stop fcitx5.service >/dev/null 2>&1 || true
sleep 1.5
if pgrep -x fcitx5 >/dev/null 2>&1; then
	for p in $(pgrep -x fcitx5); do kill -9 "$p" 2>/dev/null || true; done
	sleep 1
fi
if pgrep -x fcitx5 >/dev/null 2>&1; then
	echo "FAIL: fcitx5 仍存活，放弃改 profile" >&2
	exit 1
fi

# profile：停干净后再写（此时 fcitx5 不会写回覆盖）
[ -f "$FCONF/profile" ] && { [ -f "$FCONF/profile.$TAG" ] || cp "$FCONF/profile" "$FCONF/profile.$TAG"; }
cat > "$FCONF/profile" <<'EOF'
[Groups/0]
# Group Name
Name=默认
# Layout
Default Layout=us
# Default Input Method
DefaultIM=rime

[Groups/0/Items/0]
# Name
Name=rime
# Layout
Layout=

[Groups/0/Items/1]
# Name
Name=keyboard-us
# Layout
Layout=

[GroupOrder]
0=默认
EOF
chown 1001:1001 "$FCONF/profile"
chmod 600 "$FCONF/profile"

asuser systemctl --user start fcitx5.service
sleep 4
echo "apply: done"
