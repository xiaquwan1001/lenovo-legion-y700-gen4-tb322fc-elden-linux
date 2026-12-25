#!/usr/bin/env bash
# t120-drag-probe.sh — T120 最小修（phosh home.c 展开态 drag_mode）判据探针
#
# 用法:
#   t120-drag-probe.sh --check      机检：补丁/源树/构建读数三查（三态退出码）
#   t120-drag-probe.sh --selftest   自证：对基线（造红）与已修源（造绿）各判一次
#   t120-drag-probe.sh --help
#
# 退出码: 0 = 全部判据通过; 1 = 有判据失败; 2 = 用法/环境错
# 判据核心（本修的唯一行为面）:
#   phosh:src/home.c update_drag_handle() 不再把「已展开 + 无运行活动」降级为
#   PHOSH_DRAG_SURFACE_DRAG_MODE_NONE —— 折叠/展开全程保持 HANDLE，指针用户才能
#   拖动抽屉收起 overview。
set -u

PHOSH_SRC=${PHOSH_SRC:-$HOME/y700-elden/device/out/phosh-t120-r73/src}
PATCH_DIR="$HOME/y700-elden/phosh/shell/patches/phosh-T120-drag-r73"
BUILD_LOG=${BUILD_LOG:-$HOME/y700-elden/device/out/phosh-t120-r73-build.log}
PASS=0; FAIL=0

ok()   { printf 'PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf 'FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }

# has_none_downgrade <home.c 路径>: 0 = 仍含 NONE 降级（红），1 = 已移除（绿）
has_none_downgrade() {
	grep -q 'PHOSH_DRAG_SURFACE_DRAG_MODE_NONE' "$1" 2>/dev/null \
		&& grep -q 'has_running_activities' "$1" 2>/dev/null
}

cmd_check() {
	local patch
	patch=$(ls "$PATCH_DIR"/0001-*.patch 2>/dev/null | head -1)
	[ -n "$patch" ] || { bad "补丁不在: $PATCH_DIR/0001-*.patch"; finish; }
	ok "补丁在: $patch"

	# 源树已含修复 = 补丁可对当前源树反向 dry-run
	if patch -p1 -R --dry-run -d "$PHOSH_SRC" < "$patch" >/tmp/t120-check-rev.log 2>&1; then
		ok "源树含修复（补丁可反向 dry-run: $PHOSH_SRC）"
	else
		bad "源树不含修复或补丁不匹配（$PHOSH_SRC，见 /tmp/t120-check-rev.log）"
	fi

	# 构建读数（有日志才判，缺日志不算失败）
	if [ -f "$BUILD_LOG" ]; then
		if grep -q 'RESULT: PASS' "$BUILD_LOG"; then ok "构建读数 RESULT: PASS ($BUILD_LOG)"
		else bad "构建读数非 PASS ($BUILD_LOG)"; fi
	else
		printf 'SKIP  构建日志不在: %s（未编译不阻塞机检）\n' "$BUILD_LOG"
	fi
	finish
}

cmd_selftest() {
	local tmp; tmp=$(mktemp -d)
	local patch; patch=$(ls "$PATCH_DIR"/0001-*.patch 2>/dev/null | head -1)
	[ -n "$patch" ] || { bad "补丁不在，无法自证"; finish; }
	# 从当前源树反向出干净基线；fixed = 现源树副本
	mkdir -p "$tmp/base/src"
	cp "$PHOSH_SRC/src/home.c" "$tmp/base/src/home.c"
	patch -p1 -R -d "$tmp/base" < "$patch" >/dev/null 2>&1 \
		|| bad "基线提取失败（反向 dry-run 未过）"
	cp "$PHOSH_SRC/src/home.c" "$tmp/fixed.c"
	if has_none_downgrade "$tmp/base/src/home.c"; then
		ok "造红: 基线含 NONE 降级 → 判红"
	else
		bad "造红失败: 基线未检出 NONE 降级（基线提取有问题）"
	fi
	if has_none_downgrade "$tmp/fixed.c"; then
		bad "造绿失败: 修复后源树仍检出 NONE 降级"
	else
		ok "造绿: 修复后源树 → 判绿"
	fi
	rm -rf "$tmp"
	finish
}

finish() {
	printf 'PASS=%d FAIL=%d\n' "$PASS" "$FAIL"
	[ "$FAIL" -eq 0 ]
	exit $?
}

case "${1:-}" in
	--check)    cmd_check ;;
	--selftest) cmd_selftest ;;
	--help|-h)
		sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
		exit 0 ;;
	*) printf '用法: %s --check|--selftest|--help\n' "$0" >&2; exit 2 ;;
esac
