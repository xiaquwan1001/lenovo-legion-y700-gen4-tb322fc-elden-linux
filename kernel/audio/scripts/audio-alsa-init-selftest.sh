#!/bin/bash
# audio-alsa-init-selftest.sh — 离线自测 audio-alsa-init.sh（打桩 amixer + ASOUND_DIR，不依赖真机）
#
# 覆盖 aw88461 v4 0006 控件改名（Left/Right PCM Playback Volume）后的兼容性：
#   ①新名卡（v4 内核）只写新名、0 WARN
#   ②只有旧名卡（旧内核）回退旧名、0 WARN
#   ③新旧名并存时优先新名、不写旧名
#   ④坏值（非整数）⇒ 每条音量控件打 WARN、不静默成功（阴性对照）
#   ⑤控件缺失 ⇒ 两条 WARN、rc 仍 0
#   ⑥声卡不在位 ⇒ 提示 not present、rc 0
#
# 用法：bash kernel/audio/scripts/audio-alsa-init-selftest.sh [audio-alsa-init.sh 路径]
set -u

SUT=${1:-$(cd "$(dirname "$0")" && pwd)/audio-alsa-init.sh}
[ -r "$SUT" ] || { echo "selftest: cannot read $SUT" >&2; exit 2; }

TMP=$(mktemp -d /tmp/aai-selftest.XXXXXX)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/asound/card0" "$TMP/state"
echo Y700 > "$TMP/asound/card0/id"

cat > "$TMP/bin/amixer" <<'EOF'
#!/bin/bash
# 打桩 amixer：-c <card> [-q] {cset name=... VAL | controls | cget numid=N}
printf 'call: %s\n' "$*" >> "$STUB_LOG"
while [ $# -gt 0 ]; do
	case "$1" in
		-c) shift 2 ;;
		-q) shift ;;
		*) break ;;
	esac
done
sub=${1:-}; shift || true
case "$sub" in
	cset)
		name=${1#name=}; val=${2:-}
		numid=$(awk -F'\t' -v n="$name" '$2==n {print $1; exit}' "$STUB_CONTROLS")
		[ -n "$numid" ] || exit 1
		case "$val" in
			on|off) ;;
			*[!0-9]*|'') exit 1 ;;
			*) { [ "$val" -ge 0 ] && [ "$val" -le 1023 ]; } || exit 1 ;;
		esac
		printf '%s\n' "$val" > "$STUB_STATE/$numid"
		printf 'ok: cset %s %s\n' "$name" "$val" >> "$STUB_LOG"
		exit 0 ;;
	controls)
		while IFS=$'\t' read -r n name _; do
			[ -n "$n" ] && printf "numid=%s,iface=MIXER,name='%s'\n" "$n" "$name"
		done < "$STUB_CONTROLS"
		exit 0 ;;
	cget)
		n=${1#numid=}
		if [ -f "$STUB_STATE/$n" ]; then
			v=$(cat "$STUB_STATE/$n")
		else
			v=$(awk -F'\t' -v n="$n" '$1==n {print $3; exit}' "$STUB_CONTROLS")
		fi
		printf '  : values=%s\n' "$v"
		exit 0 ;;
	*) exit 1 ;;
esac
EOF
chmod +x "$TMP/bin/amixer"

pass=0 total=0
# run_case <name> <controls: new|old|both|none> <volume> <expect_warns> <expect_rc> <expect_marker|-> [asound_missing]
run_case() {
	local name=$1 ctrls=$2 vol=$3 exp_warn=$4 exp_rc=$5 exp_marker=$6 missing=${7:-0}
	local rc out err warn marker ok=1
	total=$((total + 1))
	: > "$TMP/controls"; : > "$TMP/log"; rm -f "$TMP"/state/*
	printf '9\tSECONDARY_MI2S_RX Audio Mixer MultiMedia1\toff\n' >> "$TMP/controls"
	case "$ctrls" in
		new)
			printf '1\tLeft PCM Playback Volume\t1012\n2\tRight PCM Playback Volume\t1012\n' >> "$TMP/controls" ;;
		old)
			printf '1\tLeft Playback Volume\t1023\n2\tRight Playback Volume\t1023\n' >> "$TMP/controls" ;;
		both)
			printf '1\tLeft PCM Playback Volume\t1012\n2\tRight PCM Playback Volume\t1012\n3\tLeft Playback Volume\t1023\n4\tRight Playback Volume\t1023\n' >> "$TMP/controls" ;;
		none) : ;;
	esac
	local asound="$TMP/asound"
	[ "$missing" = 1 ] && asound="$TMP/no-such-asound"
	PATH="$TMP/bin:$PATH" \
	ASOUND_DIR="$asound" ALSA_CARD=0 ALSA_PLAYBACK_VOLUME="$vol" \
	STUB_CONTROLS="$TMP/controls" STUB_LOG="$TMP/log" STUB_STATE="$TMP/state" \
	sh "$SUT" playback >"$TMP/out" 2>"$TMP/err"
	rc=$?
	out=$(cat "$TMP/out"); err=$(cat "$TMP/err")
	warn=$(grep -c 'WARN' "$TMP/err" || true)

	[ "$rc" = "$exp_rc" ] || { ok=0; echo "  rc=$rc expect=$exp_rc"; }
	if [ "$missing" = 1 ]; then
		case "$err" in *"not present"*) ;; *) ok=0; echo "  missing-card message absent: $err" ;; esac
	else
		[ "$warn" = "$exp_warn" ] || { ok=0; echo "  warn=$warn expect=$exp_warn; stderr: $err"; }
	fi
	if [ "$exp_marker" != "-" ]; then
		marker=$(printf '%s\n' "$out" | grep -o 'mm1\[[^]]*\] L\[[^]]*\] R\[[^]]*\]' || true)
		[ "$marker" = "$exp_marker" ] || { ok=0; echo "  marker='$marker' expect='$exp_marker'"; }
	fi
	if [ "$ok" = 1 ]; then
		pass=$((pass + 1)); echo "[selftest] $name PASS"
	else
		echo "[selftest] $name FAIL"; sed 's/^/           | /' "$TMP/out" "$TMP/err" "$TMP/log"
	fi
}

run_case "new-name-v4"    new 400 0 0 "mm1[on] L[400] R[400]"
grep -q '^ok: cset Left PCM Playback Volume 400$' "$TMP/log" || { echo "[selftest] new-name wrote wrong control"; exit 1; }

run_case "old-name-fallback" old 400 0 0 "mm1[on] L[400] R[400]"
grep -q '^ok: cset Left Playback Volume 400$' "$TMP/log" || { echo "[selftest] old-name fallback did not write old control"; exit 1; }
grep -q '^ok: cset Left PCM Playback Volume' "$TMP/log" && { echo "[selftest] old-name unexpectedly wrote new control"; exit 1; }

run_case "both-prefer-new" both 400 0 0 "mm1[on] L[400] R[400]"
grep -q '^ok: cset Left PCM Playback Volume 400$' "$TMP/log" || { echo "[selftest] both did not prefer new control"; exit 1; }
grep -q '^ok: cset Left Playback Volume' "$TMP/log" && { echo "[selftest] both wrote old control too"; exit 1; }

run_case "bad-value-warns" new bogus 2 0 "mm1[on] L[1012] R[1012]"
grep -q '^ok: cset Left' "$TMP/log" && { echo "[selftest] bad value silently succeeded"; exit 1; }

run_case "missing-controls" none 400 2 0 "mm1[on] L[] R[]"
run_case "card-absent" none 400 0 0 "-" 1

echo "== audio-alsa-init selftest $pass/$total PASS =="
[ "$pass" = "$total" ]
