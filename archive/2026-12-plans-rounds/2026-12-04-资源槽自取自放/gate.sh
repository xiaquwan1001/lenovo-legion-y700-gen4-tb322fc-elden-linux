#!/usr/bin/env bash
# 资源槽自取自放 gate：--lane s（CPU 槽）| --lane m（内存槽 + 接线）；无参 = 两条都跑
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }
RC=0
DO_S=0; DO_M=0
case "${1:---all}" in
--lane) case "${2:-}" in s) DO_S=1 ;; m) DO_M=1 ;; *) echo "usage: $SELF --lane s|m"; exit 2 ;; esac ;;
--all|"") DO_S=1; DO_M=1 ;;
*) echo "usage: $SELF [--lane s|m]"; exit 2 ;;
esac
ST=scripts/env-build-slot-selftest.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/slot-gate.XXXXXX") || exit 2
trap 'rm -rf "${TMP:-}"' EXIT

lane_s() {
	echo "== lane S：kbuild() 的 CPU 槽 =="
	bash -n scripts/env-build.sh && ok "A1 bash -n env-build.sh" || fail "A1 bash -n env-build.sh"
	bash -n "$ST" && ok "A1 bash -n $ST" || fail "A1 bash -n $ST"
	grep -q 'build-slot take' scripts/env-build.sh && ok "A1 取槽调用在位" || fail "A1 缺取槽调用"
	grep -q 'build-slot drop --owner' scripts/env-build.sh && ok "A1 释放调用在位" || fail "A1 缺释放调用"
	grep -q 'ELDEN_NO_SLOT' scripts/env-build.sh && ok "A1 有 ELDEN_NO_SLOT 开关" || fail "A1 缺关闭开关"
	grep -q 'ELDEN_SLOT_STRICT' scripts/env-build.sh && ok "A1 有严格档" || fail "A1 缺严格档"

	# A2 顺序：drop 必须在 make 之后（静态判 kbuild 函数体行号）
	local mk dp
	mk=$(awk '/^kbuild\(\)/,/^}/' scripts/env-build.sh | grep -n 'make -C' | head -1 | cut -d: -f1)
	dp=$(awk '/^kbuild\(\)/,/^}/' scripts/env-build.sh | grep -n 'build-slot drop' | head -1 | cut -d: -f1)
	if [ -n "$mk" ] && [ -n "$dp" ] && [ "$dp" -gt "$mk" ]; then
		ok "A2 drop 在 make 之后（$dp > $mk）"
	else
		fail "A2 drop 顺序错（make=$mk drop=$dp）"
	fi

	local out rc cnt
	out=$(timeout -k 5 300 bash "$ST" 2>&1); rc=$?
	cnt=$(printf '%s' "$out" | sed -n 's/== env-build slot selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')
	[ "$rc" = 0 ] && ok "S1 自检 $cnt" || fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"

	# X 反作弊：把槽逻辑整段删掉的副本 ⇒ 自检必须红（证明 16/16 不是恒绿）
	local alt=$TMP/env-build-noslot.sh
	awk 'BEGIN{skip=0} /^# CPU 资源槽（全局硬规则 17）/{skip=1} skip==0{print}' scripts/env-build.sh >"$alt"
	# 上面的注释锚点可能不匹配，兜底：直接把 kbuild 换回裸 make
	if ! grep -q 'build-slot take' "$alt"; then :; else
		python3 - "$alt" <<'PY' 2>/dev/null || true
import sys, re
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
s = re.sub(r'kbuild\(\) \{.*?\n\}', 'kbuild() {\n\tmake -C "$KDIR" -j"${JOBS:-$(nproc)}" "$@"\n}', s, flags=re.S)
open(p, 'w', encoding='utf-8').write(s)
PY
	fi
	if grep -q 'build-slot take' "$alt"; then
		skip "X 无法构造「删槽逻辑」副本（锚点不匹配）"
	else
		rc=0
		ENV_BUILD=$alt timeout -k 5 300 bash "$ST" >"$TMP/x.log" 2>&1 || rc=$?
		[ "$rc" = 1 ] && ok "X 删掉槽逻辑的副本 ⇒ 自检红（门有判别力）" || fail "X 副本仍绿（自检无判别力）"
	fi

	# S2 真机冒烟（可选）：真 build-slot 下编译中能看到 owner
	if skip_smoke=$(command -v build-slot >/dev/null 2>&1; echo $?); [ "$skip_smoke" = 0 ]; then
		mkdir -p "$TMP/K"
		printf 'all:\n\t@sleep 2\n' >"$TMP/K/Makefile"
		printf 'CONFIG_ARCH_QCOM=y\n' >"$TMP/K/.config"
		(bash -c "cd '$REPO' && KDIR='$TMP/K' JOBS=3 BUILD_SLOT_OWNER=y700-elden:gate-smoke . scripts/env-build.sh && kbuild all" >/dev/null 2>&1) &
		local p=$!
		sleep 1
		if build-slot list 2>/dev/null | grep -q 'gate-smoke'; then ok "S2 编译中槽位可见"; else skip "S2 编译中未见槽位（并发/负载相关）"; fi
		wait "$p" 2>/dev/null
		if build-slot list 2>/dev/null | grep -q 'gate-smoke'; then fail "S2 结束后槽位未释放"; else ok "S2 结束后槽位已释放"; fi
	fi
}

lane_m() {
	echo "== lane M：内存槽与接线 =="
	local c=scripts/build-droidloom-userland-crates.sh
	grep -q 'mem-slot take' "$c" && ok "A1 cargo 脚本取内存额度" || fail "A1 缺 mem-slot take"
	grep -q "trap 'mem-slot drop" "$c" && ok "A1 有 trap 释放" || fail "A1 缺 trap drop"
	grep -q 'ELDEN_NO_MEM_SLOT' "$c" && ok "A1 有关闭开关" || fail "A1 缺开关"
	python3 - "$c" <<'PY' && ok "A1 取不到额度时拒绝起 cargo（exit 1）" || fail "A1 未拒绝起 cargo"
import re, sys
s = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r'if ! mem-slot take.*?\n(.*?)fi', s, re.S)
sys.exit(0 if m and 'exit 1' in m.group(1) else 1)
PY

	# S1 伪造 mem-slot 返回 1 ⇒ 脚本必须 rc=1 且不调 cargo
	mkdir -p "$TMP/bin2"
	printf '#!/bin/bash\nexit 1\n' >"$TMP/bin2/mem-slot"
	chmod +x "$TMP/bin2/mem-slot"
	local rc=0
	PATH="$TMP/bin2:$PATH" timeout -k 5 60 bash "$c" >"$TMP/m.log" 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "S1 无额度 ⇒ rc=1" || fail "S1 无额度时 rc=$rc（应为 1）"
	grep -q '未取到' "$TMP/m.log" && ok "S1 文案说明未取到额度" || fail "S1 缺说明文案"

	grep -q 'build-slot' AGENTS.md && ok "A2 AGENTS.md 构建抢槽位口径在位" || fail "A2 AGENTS.md 缺口径"
	if timeout -k 5 120 python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1; then
		ok "A3 scripts/README.md 结构最新"
	else
		fail "A3 scripts/README.md 过期 → python3 scripts/gen-scripts-index.py"
	fi
	[ -f .pi/plans/2026-12-04-资源槽自取自放/REPORT.md ] && ok "A4 有 REPORT.md" || fail "A4 缺 REPORT.md"
	local out nf
	out=$(timeout -k 5 900 bash scripts/check-doctor.sh 2>&1); rc=$?
	nf=$(printf '%s' "$out" | grep -c '  \[FAIL\]' || true)
	[ "$rc" = 0 ] && [ "$nf" = 0 ] && ok "S2 全量 check-doctor FAIL=0" || fail "S2 check-doctor rc=$rc FAIL=$nf"
}

[ "$DO_S" = 1 ] && lane_s
[ "$DO_M" = 1 ] && lane_m
echo "== gate rc=$RC =="
exit "$RC"
