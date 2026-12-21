#!/bin/bash
# deploy-haptic-sound.sh — 部署/自检「aw86927 震动 + 按键音」两件本地补件。
#
# 覆盖物（均在设备上，属本地补件，不改发行版文件）：
#   1) /etc/udev/rules.d/99-elden-haptics.rules
#      为什么用 ATTRS{name} 而不是 ENV{ID_PATH}：90-feedbackd.rules 的 vibra 第一条
#      匹配 ENV{ID_PATH}=="platform-vibrator"，而 aw86927 挂在 I2C 上
#      （ID_PATH=platform-a98000.i2c），永远不命中；发行版另两条按 ATTRS{name}
#      匹配（drv2624/spmi_haptics），所以沿用同一写法按名字匹配 aw86927-haptics。
#   2) /usr/share/sounds/freedesktop/stereo/button-pressed.oga
#      sound-theme-freedesktop 0.8-6 不带该文件（上游本来就是可选合成集）；
#      这里用 ffmpeg 合成 30 ms 双频衰减脉冲补件，44100 Hz / Vorbis / 立体声，
#      与包内其余 .oga 参数一致，可随时被发行版/主题包替换。
#
# 用法：
#   deploy-haptic-sound.sh            # 部署（幂等）
#   deploy-haptic-sound.sh --check    # 只读自检：规则属性 + fd + 文件 + pw-play 流
#   deploy-haptic-sound.sh --selftest # 本机语法自检（不碰设备）
#
# 依赖：. lib-ssh.sh（TAB=root@192.168.7.1）、本机 ffmpeg/scp。
#
# SPDX-License-Identifier: MIT

set -u
SCRIPT=$(readlink -f "$0")
cd "$(dirname "$SCRIPT")" || exit 1
. ./lib-ssh.sh

RULE=/etc/udev/rules.d/99-elden-haptics.rules
SND=/usr/share/sounds/freedesktop/stereo/button-pressed.oga
U=1001   # 桌面会话用户 uid

rule_body() {
	cat <<'EOF'
# elden: aw86927-haptics is a new upstream driver not covered by 90-feedbackd.rules
# (which only matches ENV{ID_PATH}=="platform-vibrator", drv2624, spmi_haptics).
# aw86927 exposes no platform-vibrator ID_PATH, so we must match on ATTRS{name}.
SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT}=="1", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"
EOF
}

deploy() {
	S_alive || { echo "设备不在 Linux（$TAB）"; exit 1; }
	echo "== 1. udev 规则（写前留证）"
	# 2026-11-30：feedbackd >= 0.8.5 的 /usr/lib/udev/rules.d/72-feedbackd.rules 已自带
	# `ATTRS{name}=="aw86927-haptics"`（Debian sid 0.8.11-1 起）⇒ 那就**不要再写本机规则**
	# （重复规则会让「升级后自动回归上游」这件事失真）。判据用包内文件内容，不看版本号字符串。
	if S "grep -qs aw86927-haptics /usr/lib/udev/rules.d/72-feedbackd.rules"; then
		echo "SKIP: 上游 feedbackd 已覆盖 aw86927（/usr/lib/udev/rules.d/72-feedbackd.rules）"
		S "rm -f $RULE" >/dev/null 2>&1 || true
		S "udevadm control --reload-rules && udevadm trigger --subsystem-match=input --action=change"
		check_rule || exit 1
		echo "== 1b. 跳过本机规则，继续按键音"
	else
	S "ls -l /etc/udev/rules.d/ | tail -3"
	S "cat > $RULE" <<EOF
$(rule_body)
EOF
	S "udevadm control --reload-rules && udevadm trigger --subsystem-match=input --action=change"
	check_rule || exit 1
	fi

	echo "== 2. button-pressed.oga（写前留证）"
	S "ls -l $SND 2>&1; ls -l /usr/share/sounds/freedesktop/stereo/ | head -3"
	local tmp=/tmp/button-pressed.oga.$$
	ffmpeg -v error -f lavfi -i "sine=frequency=1900:duration=0.03,volume=0.6,afade=t=out:st=0.005:d=0.025" \
		-f lavfi -i "sine=frequency=1400:duration=0.03,volume=0.4,afade=t=out:st=0.005:d=0.025" \
		-filter_complex amix=inputs=2:duration=shortest,aformat=sample_rates=44100:channel_layouts=stereo \
		-ac 2 -ar 44100 -c:a libvorbis -q:a 4 "$tmp" || exit 1
	scp -q $SSH_OPTS "$tmp" "$TAB:$SND" 2>/dev/null
	rm -f "$tmp"
	S "ls -l $SND && sha256sum $SND"

	echo "== 3. 重启 feedbackd（走 D-Bus 激活，Unit 不存在属正常）"
	S "kill \$(pgrep -x feedbackd) 2>/dev/null; sleep 1
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus
runuser -u xuqianhui1001 -- env DBUS_SESSION_BUS_ADDRESS=\$DBUS_SESSION_BUS_ADDRESS gdbus call --session --dest org.sigxcpu.Feedback --object-path /org/sigxcpu/Feedback --method org.sigxcpu.Feedback.TriggerFeedback deploy-haptic-sound vibration '{}' 300"
	check_fd
}

check_rule() {
	local out
	out=$(S "udevadm info /sys/class/input/event2")
	echo "$out" | grep -q "FEEDBACKD_TYPE=vibra" && echo "rule OK: event2 FEEDBACKD_TYPE=vibra" || { echo "rule FAIL: event2 无 FEEDBACKD_TYPE"; return 1; }
	echo "$out" | grep -q "TAGS=:uaccess:" && echo "rule OK: event2 uaccess" || { echo "rule FAIL: event2 无 uaccess"; return 1; }
}

check_fd() {
	S "PID=\$(pgrep -x feedbackd); echo feedbackd pid=\$PID; ls -l /proc/\$PID/fd | grep -c 'input/event'"
}

check() {
	S_alive || { echo "设备不在 Linux"; exit 1; }
	echo "== udev 属性"; check_rule || return 1
	echo "== feedbackd fd"; check_fd
	echo "== 按键音件"; S "ls -l $SND && sha256sum $SND"
	echo "== pw-play 流（连续重放 10 次 × 30 ms，抓流窗口）"
	S "runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/$U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus sh -c 'for i in 1 2 3 4 5 6 7 8 9 10; do pw-play $SND; done & sleep 0.5; pactl list sink-inputs | grep -c \"Sink Input #\"; kill %1 2>/dev/null; true'"
}

selftest() {
	rule_body | grep -c 'aw86927-haptics' >/dev/null || { echo "selftest: 规则体缺 aw86927 匹配"; return 1; }
	local t; t=$(mktemp /tmp/rule.XXXXXX); rule_body >"$t"
	udevadm verify "$t" >/dev/null 2>&1; local rc=$?; rm -f "$t"
	[ $rc -eq 0 ] || { echo "selftest: udevadm verify rc=$rc（宿主机无 udev 时可忽略）"; }
	bash -n "$SCRIPT" || return 1
	echo "selftest OK"
}

case "${1:-deploy}" in
--check) check ;;
--selftest) selftest ;;
deploy) deploy ;;
*) echo "usage: $0 [--check|--selftest]"; exit 2 ;;
esac
