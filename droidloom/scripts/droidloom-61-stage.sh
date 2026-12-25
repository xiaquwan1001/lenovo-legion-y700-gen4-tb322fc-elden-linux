#!/bin/bash
# droidloom-61-stage.sh — 61 档升级「物料清单」的唯一入口：校验 → 生成清单 → （可选）下发设备。
#
# 为什么要有这个脚本（2026-12-06 第三十四轮，承接 #852 / 第三十三轮报告 §5.1）：
#   61 的发布包 recipe（`distro/packaging/cell-spec-arm64.json`，53 条 `android_file_overrides`）
#   **不在** image 包里 —— 它只存在于源码树。升级脚本 `droidloom-61-upgrade.sh --apply`
#   要靠它合并 `cell.json` 的覆盖项（`merge_cell_overrides()`）；缺件只 WARN，
#   而缺的覆盖项正是 b2a（`bin/installd`、`lib64/libgui.so`）。所以 recipe 与合并工具
#   必须和 runtime/image/host-bins 同等对待、一起进物料，不能靠人记得手拷。
#
# 用法（宿主侧）：
#   droidloom/scripts/droidloom-61-stage.sh --check     # 默认：只读校验本机物料源 + 打印清单（零设备）
#   droidloom/scripts/droidloom-61-stage.sh --mirror    # 在 device/out/droidloom-61/stage/ 落一份清单（含 recipe/工具副本）
#   droidloom/scripts/droidloom-61-stage.sh --push      # 下发到设备 /tmp/droidloom-61（经 device-ctl put，逐件 sha）
#   droidloom/scripts/droidloom-61-stage.sh --selftest  # 纯夹具自测（零设备/零网络，~1 s）
#
# 退出码：0 = 物料齐全（--push 时含设备侧对齐）；1 = 缺件/不符；2 = 用法错误。
# 环境可覆写（仅自测/换源用）：DL RECIPE BINS UP TOOL STAGE
set -u
ROOT=$(cd "$(dirname -- "$0")/../.." && pwd)

DL=${DL:-$HOME/.cache/pi-tmp/dl61}
RECIPE=${RECIPE:-$ROOT/kernel/cache/build/droidloom-61-src/packaging/cell-spec-arm64.json}
BINS=${BINS:-$ROOT/device/out/droidloom-61/runtime-bins}
UP=${UP:-$ROOT/droidloom/scripts/droidloom-61-upgrade.sh}
TOOL=${TOOL:-$ROOT/droidloom/scripts/droidloom-cell-override.sh}
STAGE=${STAGE:-$ROOT/device/out/droidloom-61/stage}
DEVICE=${DEVICE:-$ROOT/device/scripts/device-ctl}
DEV_PKG=${DEV_PKG:-/tmp/droidloom-61}
DEV_SCRIPT_DIR=${DEV_SCRIPT_DIR:-/tmp}
PERSIST_DIR=${PERSIST_DIR:-/root/droidloom-61-material}   # /tmp 是 tmpfs：复位后回滚还需要脚本/recipe

# 61 发布包的 GitHub release digest（droidloom/reports/droidloom-61-device-20261205.md §2 逐字）
EXPECT_RUNTIME=${EXPECT_RUNTIME:-2fbfebcf4783e83b72bdb2812f4bcb43f68884201d57d7233f05056b91856a4f}
EXPECT_IMAGE=${EXPECT_IMAGE:-02938bf84ea5b4e24dbc84ed5dfeb77c5d192362525657dbd6cec7f3866dc41d}
RUNTIME_ZST=${RUNTIME_ZST:-droidloom-runtime-0.1.0-61-aarch64.pkg.tar.zst}
IMAGE_ZST=${IMAGE_ZST:-droidloom-image-0.1.0-61-aarch64.pkg.tar.zst}
HOST_BINS=${HOST_BINS:-"droidloomd droidloom-wayland droidloom-supervisor"}

FAIL=0
ok()  { printf '[ok]   %s\n' "$*"; }
bad() { printf '[FAIL] %s\n' "$*"; FAIL=$((FAIL+1)); }
say() { printf '== %s\n' "$*"; }
die_usage() { printf 'usage: %s [--check|--mirror|--push|--selftest]\n' "$0" >&2; exit 2; }

sha_of() { sha256sum "$1" | cut -d' ' -f1; }

check_pkg() {  # $1=文件 $2=期望 sha $3=标签
	if [ ! -f "$1" ]; then bad "$3 缺件：$1"; return 1; fi
	got=$(sha_of "$1")
	if [ "$got" = "$2" ]; then ok "$3 sha256=$got"; else bad "$3 sha 不符：$got != $2（$1）"; return 1; fi
}

check_bins() {
	[ -d "$BINS" ] || { bad "host-bins 目录缺：$BINS"; return 1; }
	[ -f "$BINS/SHA256SUMS" ] || { bad "缺 $BINS/SHA256SUMS（无清单的文件集不可复核）"; return 1; }
	if (cd "$BINS" && sha256sum -c --quiet SHA256SUMS) >/dev/null 2>&1; then
		ok "host-bins 3 件与 SHA256SUMS 一致（$BINS）"
	else
		bad "host-bins 与 SHA256SUMS 不一致（$BINS）"; return 1
	fi
	for f in $HOST_BINS; do
		[ -x "$BINS/$f" ] || bad "host-bins/$f 不可执行"
	done
}

# recipe 是 b2a 修复的唯一数据来源：缺它 ⇒ 61 档会漏覆盖项。
check_recipe() {
	[ -f "$RECIPE" ] || { bad "recipe 缺件：$RECIPE（升级路径将跳过覆盖项合并，#852 会复发）"; return 1; }
	if ! command -v python3 >/dev/null 2>&1; then
		bad "无 python3，无法校验 recipe 结构"; return 1
	fi
	out=$(python3 - "$RECIPE" <<'PY' 2>&1
import json,sys
p=sys.argv[1]
try:
    d=json.load(open(p))
except Exception as e:
    print("BADJSON %s" % e); raise SystemExit(1)
ov=d.get("android_file_overrides")
if not isinstance(ov,list):
    print("NOOVERRIDES"); raise SystemExit(1)
pairs=[(o.get("source",""),o.get("target","")) for o in ov]
need={"/usr/lib/droidloom/current/bin/installd":"/system/bin/installd",
      "/usr/lib/droidloom/current/lib64/libgui.so":"/system/lib64/libgui.so"}
miss=[s for s,t in need.items() if (s,t) not in pairs]
if miss:
    print("MISSING %s" % ",".join(miss)); raise SystemExit(1)
pref=sum(1 for s,_ in pairs if s.startswith("/usr/lib/droidloom/"))
print("OK entries=%d droidloom_sources=%d" % (len(ov), pref))
PY
)
	case "$out" in
	OK*) ok "recipe 结构：$out（$RECIPE）" ;;
	*)   bad "recipe 不符：$out（$RECIPE）"; return 1 ;;
	esac
}

check_tool() {
	[ -f "$TOOL" ] || { bad "覆盖项工具缺：$TOOL"; return 1; }
	for m in --merge-recipe --diff-recipe --selftest; do
		grep -q -- "$m" "$TOOL" || bad "工具缺接口 $m（$TOOL）"
	done
	if sh "$TOOL" --selftest >/dev/null 2>&1; then
		ok "工具 --selftest 通过（$TOOL）"
	else
		bad "工具 --selftest 失败（$TOOL）"
	fi
	[ -f "$UP" ] || { bad "升级脚本缺：$UP"; return 1; }
	grep -q 'merge_cell_overrides' "$UP" || bad "升级脚本没有 merge_cell_overrides（#852 会复发）"
	grep -q 'cell-spec-arm64.json' "$UP" || bad "升级脚本不认 $DEV_PKG/cell-spec-arm64.json"
}

check_all() {
	FAIL=0
	say "包（GitHub release digest 逐字对照）"
	check_pkg "$DL/$RUNTIME_ZST" "$EXPECT_RUNTIME" "runtime-61" || true
	check_pkg "$DL/$IMAGE_ZST" "$EXPECT_IMAGE" "image-61" || true
	say "宿主件 / recipe / 工具"
	check_bins || true
	check_recipe || true
	check_tool || true
}

print_manifest() {
	say "设备侧物料布局（$DEV_PKG）"
	cat <<EOF
  $DEV_PKG/runtime/...            <- $RUNTIME_ZST（解包）
  $DEV_PKG/image/...              <- $IMAGE_ZST（解包）
  $DEV_PKG/host-bins/{$HOST_BINS}
  $DEV_PKG/cell-spec-arm64.json   <- $RECIPE   # b2a 修复数据（#852）
  $DEV_SCRIPT_DIR/droidloom-61-upgrade.sh
  $DEV_SCRIPT_DIR/droidloom-cell-override.sh   # 升级脚本用 \$SCRIPT_DIR 找它
  $PERSIST_DIR/{upgrade,override}.sh + cell-spec-arm64.json   # 持久副本（复位后 /tmp 丢，回滚靠它）
EOF
}

mirror() {
	check_all
	[ "$FAIL" -eq 0 ] || { printf '\n物料不齐（FAIL=%s），不落清单。\n' "$FAIL"; return 1; }
	mkdir -p "$STAGE"
	cp -f "$RECIPE" "$STAGE/cell-spec-arm64.json"
	cp -f "$TOOL" "$STAGE/droidloom-cell-override.sh"
	cp -f "$UP" "$STAGE/droidloom-61-upgrade.sh"
	cp -f "$BINS/SHA256SUMS" "$STAGE/host-bins.SHA256SUMS"
	{
		printf '# droidloom-61 物料清单（%s 生成）\n' "$(date -Is)"
		printf 'runtime %s %s\n' "$EXPECT_RUNTIME" "$RUNTIME_ZST"
		printf 'image   %s %s\n' "$EXPECT_IMAGE" "$IMAGE_ZST"
		printf 'recipe  %s %s\n' "$(sha_of "$RECIPE")" "cell-spec-arm64.json"
		printf 'tool    %s %s\n' "$(sha_of "$TOOL")" "droidloom-cell-override.sh"
		printf 'upgrade %s %s\n' "$(sha_of "$UP")" "droidloom-61-upgrade.sh"
	} > "$STAGE/MANIFEST.txt"
	ok "清单已落 $STAGE/MANIFEST.txt（含 recipe/工具副本，重启不丢）"
	print_manifest
}

push() {
	check_all
	[ "$FAIL" -eq 0 ] || { printf '\n物料不齐（FAIL=%s），拒绝下发。\n' "$FAIL"; return 1; }
	[ -x "$DEVICE" ] || { bad "缺 $DEVICE（下发经 device-ctl put）"; return 1; }
	n=0
	step() { n=$((n+1)); "$@" || { bad "第 $n 步失败：$*"; return 1; }; }
	step timeout -k 10 900 "$DEVICE" put "$DL/$RUNTIME_ZST" /tmp/droidloom-61-runtime.zst || return 1
	step timeout -k 10 900 "$DEVICE" put "$DL/$IMAGE_ZST" /tmp/droidloom-61-image.zst || return 1
	step timeout -k 10 120 "$DEVICE" ssh "mkdir -p $DEV_PKG/host-bins" || return 1
	for f in $HOST_BINS; do
		step timeout -k 10 300 "$DEVICE" put "$BINS/$f" "$DEV_PKG/host-bins/$f" --mode 755 || return 1
	done
	step timeout -k 10 120 "$DEVICE" put "$RECIPE" "$DEV_PKG/cell-spec-arm64.json" --mode 644 || return 1
	step timeout -k 10 120 "$DEVICE" put "$UP" "$DEV_SCRIPT_DIR/droidloom-61-upgrade.sh" --mode 755 || return 1
	step timeout -k 10 120 "$DEVICE" put "$TOOL" "$DEV_SCRIPT_DIR/droidloom-cell-override.sh" --mode 755 || return 1
	say "设备侧复核（包 sha / recipe 结构 / 解包）"
	step timeout -k 10 120 "$DEVICE" ssh "printf '%s  %s\n%s  %s\n' $EXPECT_RUNTIME /tmp/droidloom-61-runtime.zst $EXPECT_IMAGE /tmp/droidloom-61-image.zst | sha256sum -c -" || return 1
	step timeout -k 10 120 "$DEVICE" ssh "mkdir -p $DEV_PKG/runtime $DEV_PKG/image && tar --zstd -xf /tmp/droidloom-61-runtime.zst -C $DEV_PKG/runtime && tar --zstd -xf /tmp/droidloom-61-image.zst -C $DEV_PKG/image" || return 1
	step timeout -k 10 120 "$DEVICE" ssh "ls $DEV_PKG/runtime/usr $DEV_PKG/image/usr/lib/droidloom/images/images >/dev/null" || return 1
	# tmpfs 保险：复位后 /tmp 全丢，回滚只剩这里
	step timeout -k 10 120 "$DEVICE" ssh "mkdir -p $PERSIST_DIR && cp -a $DEV_SCRIPT_DIR/droidloom-61-upgrade.sh $DEV_SCRIPT_DIR/droidloom-cell-override.sh $DEV_PKG/cell-spec-arm64.json $PERSIST_DIR/ && sync" || return 1
	ok "设备侧物料就绪（$DEV_PKG + $DEV_SCRIPT_DIR 脚本；持久副本 $PERSIST_DIR）"
	print_manifest
}

selftest() {
	td=$(mktemp -d) || exit 1
	trap 'rm -rf "$td"' EXIT
	mkdir -p "$td/dl" "$td/bins" "$td/src"
	# 夹具：合法的 recipe + 2 个假包 + host-bins + 假工具/升级脚本
	python3 - "$td/src/cell-spec-arm64.json" <<'PY'
import json,sys
ov=[{"source":"/usr/lib/droidloom/current/bin/installd","target":"/system/bin/installd"},
    {"source":"/usr/lib/droidloom/current/lib64/libgui.so","target":"/system/lib64/libgui.so"}]
json.dump({"android_file_overrides":ov}, open(sys.argv[1],"w"))
PY
	for f in droidloomd droidloom-wayland droidloom-supervisor; do printf '#!/bin/sh\n' > "$td/bins/$f"; chmod +x "$td/bins/$f"; done
	(cd "$td/bins" && sha256sum droidloomd droidloom-wayland droidloom-supervisor > SHA256SUMS)
	printf 'x' > "$td/dl/x"
	rt_sha=$(sha_of "$td/dl/x"); cp "$td/dl/x" "$td/dl/rt"
	printf '#!/bin/sh\n# --merge-recipe --diff-recipe --selftest\ncase "$1" in --selftest) exit 0;; esac\nexit 0\n' > "$td/tool"
	printf '#!/bin/sh\n# merge_cell_overrides()\ncell-spec-arm64.json\n' > "$td/up"
	run() {  # $1 = 期望退出码标签
		env DL="$td/dl" RECIPE="$td/src/cell-spec-arm64.json" BINS="$td/bins" TOOL="$td/tool" UP="$td/up" \
			EXPECT_RUNTIME="$rt_sha" EXPECT_IMAGE="$rt_sha" \
			RUNTIME_ZST=rt IMAGE_ZST=rt HOST_BINS="droidloomd droidloom-wayland droidloom-supervisor" \
			bash "$0" --check >"$td/out.log" 2>&1
		printf '%s' "$?"
	}
	rc=$(run)
	if [ "$rc" = 0 ]; then echo '[ok]   selftest 正路：齐全物料 => rc=0'; else echo "[FAIL] selftest 正路 rc=$rc"; cat "$td/out.log"; return 1; fi
	# 负路 1：recipe 缺 ⇒ 必须 FAIL
	mv "$td/src/cell-spec-arm64.json" "$td/src/hold.json"
	rc=$(run)
	if [ "$rc" = 1 ] && grep -q 'recipe 缺件' "$td/out.log"; then echo '[ok]   selftest 负路 recipe 缺 => rc=1'; else echo "[FAIL] selftest 负路 recipe 缺 rc=$rc"; cat "$td/out.log"; return 1; fi
	# 负路 2：recipe 缺 b2a 两条覆盖项 ⇒ 必须 FAIL
	python3 - "$td/src/cell-spec-arm64.json" <<'PY'
import json,sys
json.dump({"android_file_overrides":[{"source":"/usr/lib/droidloom/current/lib64/libEGL.so","target":"/system/lib64/libEGL.so"}]}, open(sys.argv[1],"w"))
PY
	rc=$(run)
	if [ "$rc" = 1 ] && grep -q 'recipe 不符' "$td/out.log"; then echo '[ok]   selftest 负路 recipe 缺 b2a 覆盖项 => rc=1'; else echo "[FAIL] selftest 负路 b2a 覆盖项 rc=$rc"; cat "$td/out.log"; return 1; fi
	# 负路 3：host-bins sha 不符 ⇒ 必须 FAIL
	printf '#!/bin/sh\necho tampered\n' > "$td/bins/droidloom-supervisor"
	rc=$(run)
	if [ "$rc" = 1 ] && grep -q 'host-bins 与 SHA256SUMS 不一致' "$td/out.log"; then echo '[ok]   selftest 负路 host-bins 被改 => rc=1'; else echo "[FAIL] selftest 负路 host-bins rc=$rc"; cat "$td/out.log"; return 1; fi
	echo '[ok]   selftest 3 负路 + 1 正路全绿'
}

case "${1:---check}" in
	--check)    check_all; print_manifest ;;
	--mirror)   mirror ;;
	--push)     push ;;
	--selftest) selftest ;;
	-h|--help)  die_usage ;;
	*)          die_usage ;;
esac
if [ "$FAIL" -gt 0 ]; then printf '\nFAIL=%s\n' "$FAIL"; exit 1; fi
exit 0
