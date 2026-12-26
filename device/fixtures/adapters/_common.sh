# _common.sh — 夹具适配器共用小工具（被 adapters/*.sh source；host-only）
#
# 约定（device/drafts/fixture-platform-runner-20261226.md §5.0）：
#   * 适配器不自己取设备锁：继承 fixture-run.sh 的 device-lock（DEVICE_LOCK_HELD=1）。
#   * 设备访问只经 device-ctl / atspi-probe.sh / adb（android.sh 归属守卫后）转发。
#   * 证据落 $FIXTURE_OUT/<FIXTURE_OUT_SUBDIR>/{inputs,negative,effects,restore}。
#   * 路径从 $(dirname "$0") 派生，不写死个人家目录/序列号。

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
FIXTURE_ROOT=${FIXTURE_ROOT:-$ROOT/device/fixtures}
FIXTURE_OUT=${FIXTURE_OUT:-}
FIXTURE_DRY=${FIXTURE_DRY:-0}
FIXTURE_SUB=${FIXTURE_OUT_SUBDIR:-effects}
DEVICE_CTL=${FIXTURE_DEVICE_CTL:-${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}}
ATSPI_PROBE=$ROOT/phosh/ux/scripts/atspi-probe.sh
A11Y_CLICK=$ROOT/phosh/ux/scripts/a11y-click.py
export ATSPI_PROBE A11Y_CLICK

adapter_dry() { [ "$FIXTURE_DRY" = 1 ]; }

adapter_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

adapter_need_out() {
	[ -n "$FIXTURE_OUT" ] || { echo "adapter: FIXTURE_OUT 未设置" >&2; exit 2; }
}

adapter_ev_dir() {
	local sub=${1:-$FIXTURE_SUB}
	printf '%s/%s' "$FIXTURE_OUT" "$sub"
}

adapter_next_file() { # adapter_next_file <subdir> <prefix> <ext> -> 文件路径
	local sub=$1 prefix=$2 ext=$3 dir n
	dir=$(adapter_ev_dir "$sub")
	mkdir -p "$dir" || exit 1
	n=$(ls "$dir" 2>/dev/null | grep -c "^${prefix}-.*\\.${ext}$" 2>/dev/null || true)
	n=$((n + 1))
	printf '%s/%s-%d.%s' "$dir" "$prefix" "$n" "$ext"
}

adapter_write_text() { # <file> <text>
	local file=$1 text=${2:-}
	mkdir -p "$(dirname "$file")" || return 1
	printf '%s\n' "$text" > "$file"
}

adapter_write_json() { # <file> key=value...
	local file=$1
	shift
	mkdir -p "$(dirname "$file")" || return 1
	python3 - "$file" "$@" <<'EOPY'
import json, sys
path = sys.argv[1]
d = {}
for a in sys.argv[2:]:
    k, _, v = a.partition("=")
    d[k] = v
with open(path, "w") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
    f.write("\n")
EOPY
}

adapter_usage() { # <script> <first> <last>
	sed -n "$2,$3p" "$1" | sed 's/^# \{0,1\}//'
}
