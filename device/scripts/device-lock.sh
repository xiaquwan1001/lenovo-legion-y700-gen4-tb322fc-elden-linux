#!/bin/bash
# device-lock.sh — serialize exclusive access to the tablet across concurrent agents.
#
# The device is a single serial resource: two agents running mod-loop / kexec /
# fastboot at once produce garbage (interleaved rmmod, half-copied modules,
# two kernels loading).  Everything that touches the device must hold this lock.
#
# usage:
#   device/scripts/device-lock.sh <command...>          # run under the lock
#   device/scripts/device-lock.sh -w 900 <command...>   # wait up to 900s
#   device/scripts/device-lock.sh --status              # who holds it / is it free
#
# Env: TAB (default root@192.168.7.1), LOCK_WAIT (default 300s).
#
# To hold the lock for a whole agent turn, prefix the command:
#   device/scripts/device-lock.sh bash -c 'modprobe x; dmesg > /tmp/e'
# Scripts mod-loop.sh / kexec-boot.sh / to-fastboot.sh already self-lock, so
# they compose safely without an outer wrapper.
set -euo pipefail
. "$(dirname "$0")/lib-device-lock.sh"
TAB=${TAB:-root@192.168.7.1}
# 锁路径**只许**由 lib 计算（PITFALLS #834：旧实现用 $(echo …) 多一个尾随下划线 ⇒ 与本库是两个锁文件，
# 拿着 device-lock.sh 的锁去跑 device-ctl/device-regression 等于没锁）。
export TAB
LOCK=$(device_lock_path)
WAIT=${LOCK_WAIT:-300}

case "${1:-}" in
	--status)
		if flock -n "$LOCK" true 2>/dev/null; then echo "free ($LOCK)"; else
			echo "BUSY ($LOCK)"; [ -f "$LOCK" ] && cat "$LOCK" 2>/dev/null || true
		fi
		exit 0 ;;
	-w) WAIT=$2; shift 2 ;;
	-h|--help) sed -n '2,20p' "$0"; exit 0 ;;
	"") echo "usage: device-lock.sh [-w sec] <command...>" >&2; exit 2 ;;
esac

# Single source of truth: lib-device-lock.sh (holds fd 9 for our lifetime).
DEVICE_LOCK=$LOCK LOCK_WAIT=$WAIT
export DEVICE_LOCK LOCK_WAIT
device_lock_acquire
# holder 信息必须在**拿到锁之后**写：旧实现先 truncate+写入再等锁，
# 会把「最后排队的人」当成 holder（--status 不可信）。
printf 'holder pid=%s cmd=%s\n' "$$" "$*" > "$LOCK" 2>/dev/null || true
echo "[lock] acquired ($LOCK)"
"$@"
