#!/bin/bash
# denial-ime-harden.sh — Denial Mobile (fcitx5 + Rime) 输入法加固 host 侧入口。
# Usage: bash droidloom/denial-line/scripts/denial-ime-harden.sh [apply|check] [TARGET]
#   TARGET default root@192.168.7.1. Default action = check（只读验收）。
#   apply = scp 设备侧脚本到 /tmp 并以 root 执行（幂等）。
# 判据（check）：fcitx5 active 且 1 实例；fcitx5-remote -n = rime；profile DefaultIM=rime 且 Items/0=rime；
#   default.custom.yaml 首方案 luna_pinyin_simp；kernel/cache/build/default.yaml 首方案 luna_pinyin_simp；
#   journal 里最后一次 fcitx5 启动以来无 "missing input schema"；unit 的 ExecStartPre 守门在位。
# Exit: 0 all pass; 1 any fail.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
ACTION=${1:-check}
TARGET=${2:-${TARGET:-root@192.168.7.1}}
SSH_OPTS=${SSH_OPTS:--o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR}
UHOME=/home/xuqianhui1001
rsh() { timeout -k 5 "${STMO:-25}" ssh $SSH_OPTS "$TARGET" "$@"; }
FAIL=0
row() { printf '%-5s %-34s %s\n' "$1" "$2" "$3"; [ "$1" = FAIL ] && FAIL=1; return 0; }

if [ "$ACTION" = apply ]; then
	echo "== scp device payload =="
	scp $SSH_OPTS "${ROOT}/droidloom/denial-line/scripts/denial-ime-harden-device.sh" "$TARGET:/tmp/denial-ime-harden-device.sh" || exit 1
	rsh 'sh /tmp/denial-ime-harden-device.sh' || exit 1
fi

echo "== denial-ime-harden ($ACTION) TARGET=$TARGET =="
U="setpriv --reuid=1001 --regid=1001 --init-groups env HOME=$UHOME XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
v=$(rsh "$U systemctl --user is-active fcitx5 2>&1"); [ "$v" = active ] && row PASS fcitx5-active "$v" || row FAIL fcitx5-active "$v"
v=$(rsh 'pgrep -x -U 1001 fcitx5 | wc -l'); [ "$v" = 1 ] && row PASS fcitx5-instances 1 || row FAIL fcitx5-instances "$v"
v=$(rsh "$U fcitx5-remote -n 2>&1"); [ "$v" = rime ] && row PASS current-im rime || row FAIL current-im "${v:-<empty>}"
v=$(rsh "awk -F= '/^DefaultIM=/{print \$2}' $UHOME/.config/fcitx5/profile")
[ "$v" = rime ] && row PASS profile-DefaultIM rime || row FAIL profile-DefaultIM "${v:-<none>}"
v=$(rsh "awk '/^\[Groups\\/0\\/Items\\/0\]/{f=1;next} f&&/^Name=/{print \$0;exit}' $UHOME/.config/fcitx5/profile")
[ "$v" = "Name=rime" ] && row PASS profile-Items0 rime || row FAIL profile-Items0 "${v:-<none>}"
v=$(rsh "awk '/^[ \t]*- schema:/{print \$3;exit}' $UHOME/.local/share/fcitx5/rime/default.custom.yaml 2>/dev/null")
[ "$v" = luna_pinyin_simp ] && row PASS custom-schema-topping luna_pinyin_simp || row FAIL custom-schema-topping "${v:-<none>}"
v=$(rsh "awk '/^  - schema:/{print \$3;exit}' $UHOME/.local/share/fcitx5/rime/build/default.yaml 2>/dev/null")
[ "$v" = luna_pinyin_simp ] && row PASS build-schema-topping luna_pinyin_simp || row FAIL build-schema-topping "${v:-<none>}"
v=$(rsh "L=\$(ps -o lstart= -p \$(pgrep -x fcitx5 | head -1)); journalctl _COMM=fcitx5 --since \"\$L\" --no-pager 2>/dev/null | grep -c 'missing input schema'")
[ "${v:-1}" = 0 ] && row PASS no-missing-schema 0 || row FAIL no-missing-schema "${v:-?}"
v=$(rsh "grep -c '^ExecStartPre=/usr/local/libexec/fcitx5-profile-guard.sh$' /etc/systemd/user/fcitx5.service")
[ "${v:-0}" -ge 1 ] && row PASS unit-guard "ExecStartPre ok" || row FAIL unit-guard "missing ExecStartPre"
echo "== result: $([ $FAIL -eq 0 ] && echo ALL-PASS || echo HAS-FAIL) =="
exit $FAIL
