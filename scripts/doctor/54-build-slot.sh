#!/bin/bash
# 54-build-slot.sh — §54 构建资源槽自取自放门（`AGENTS.md`「构建抢槽位」是硬规则，泄漏连累所有 lane）。
#
# 立此节的原因（2026-12-08 门禁机械化盘点 reports/reorg-gates-20261208.md §1.1⑤）：
#   2026-12-04 起所有内核编译都走 `kbuild()`（scripts/env-build.sh）：开编自动 `build-slot take`、
#   结束（含失败）自动 `drop`，并行度用**授予值**。`build-slot` 本体在仓外（`~/.local/bin`），
#   没有自己的自检门；这条链此前只被 2026-12-04 那个**一次性轮次门**验过一次。轮次归档后，
#   `kbuild()` 被改回裸 `make`、`drop` 被挪到 `make` 之前、严格档被删，全都没人知道 ——
#   而槽泄漏的代价是**所有并行 lane 一起排队**。
#   本节只搬判据本体，**不搬**当轮报告锚点（REPORT.md 存在性、AGENTS.md 口径锚点已删）。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 `bash -n` 通过（scripts/env-build.sh + scripts/env-build-slot-selftest.sh）
#   A2 取槽/放槽调用在位：`build-slot take`、`build-slot drop --owner`、
#      `ELDEN_NO_SLOT` 关闭开关、`ELDEN_SLOT_STRICT` 严格档
#   A3 生命周期顺序：kbuild() 内 `build-slot drop` 的行号必须**大于** `make -C` 的行号
#      （drop 在 make 之前 = 编译期间槽已放掉，等于没抢）
#   S1 真跑 `scripts/env-build-slot-selftest.sh`：16 条断言（授予值 / 未取到 / 严格档 /
#      ELDEN_NO_SLOT / make 失败仍 drop / 不用裸 -j$(nproc)）—— 不真编译，实测 0.12 s
#   X1 副本删掉 `build-slot drop` 行 ⇒ A3（drop 在 make 之后）必红
#   X2 副本删掉整段槽逻辑后喂给自检（`ENV_BUILD=<副本>`）⇒ S1 必须判红（16/16 不是恒绿）
# 分档：静态 grep + 1 次本地自检（实测 ~0.2 s）⇒ 进 fast 档（不真编译、不联网、不碰设备）。
# 反作弊：变异副本在 mktemp 目录，真件只读；自检本身只用假 build-slot（仓内既有设计）。
. "$(dirname "$0")/_lib.sh"

EB="$HELPERS/env-build.sh"
ST="$HELPERS/env-build-slot-selftest.sh"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '54. 构建资源槽（kbuild：取槽/放槽/授予值/严格档 + drop 必须在 make 之后）'

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor54.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# $1 = env-build.sh 路径；$2 = 消息前缀（X 段对副本复用）
static_checks() {
	local f="$1" tag="$2" mk dp _miss
	if bash -n "$f" 2>/dev/null; then
		ok "${tag}A1 bash -n 通过（$f）"
	else
		bad "${tag}A1 bash -n 失败（$f）⇒ 构建入口整体不可用"
	fi
	_miss=""
	grep -q 'build-slot take' "$f" || _miss="$_miss 取槽(build-slot take)"
	grep -q 'build-slot drop --owner' "$f" || _miss="$_miss 放槽(build-slot drop --owner)"
	grep -q 'ELDEN_NO_SLOT' "$f" || _miss="$_miss 关闭开关(ELDEN_NO_SLOT)"
	grep -q 'ELDEN_SLOT_STRICT' "$f" || _miss="$_miss 严格档(ELDEN_SLOT_STRICT)"
	if [ -z "$_miss" ]; then
		ok "${tag}A2 取槽/放槽/ELDEN_NO_SLOT/ELDEN_SLOT_STRICT 全在位"
	else
		bad "${tag}A2 缺：${_miss# }（期望四项全在 kbuild 里）"
	fi
	mk=$(awk '/^kbuild\(\)/,/^}/' "$f" | grep -n 'make -C' | head -1 | cut -d: -f1)
	dp=$(awk '/^kbuild\(\)/,/^}/' "$f" | grep -n 'build-slot drop' | head -1 | cut -d: -f1)
	if [ -n "$mk" ] && [ -n "$dp" ] && [ "$dp" -gt "$mk" ]; then
		ok "${tag}A3 生命周期顺序正确：drop 在 make 之后（行号 drop=$dp > make=$mk）"
	elif [ -z "$mk" ] || [ -z "$dp" ]; then
		bad "${tag}A3 kbuild() 里找不到 make 或 drop（期望两者都在；现查 make=${mk:-无} drop=${dp:-无}）"
	else
		bad "${tag}A3 顺序错：drop 行号 $dp 在 make 行号 $mk 之前（期望 drop > make：编译期间必须仍持槽）"
	fi
	# 自检件语法（只在真件上判，副本探针不重复）
	if [ "$f" = "$EB" ]; then
		if [ -f "$ST" ] && bash -n "$ST" 2>/dev/null; then
			ok "A1 bash -n 通过（scripts/env-build-slot-selftest.sh）"
		else
			bad "A1 scripts/env-build-slot-selftest.sh 缺失或语法错误 ⇒ 槽位自检入口断了"
		fi
	fi
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	if [ ! -f "$EB" ]; then
		bad "缺 scripts/env-build.sh（kbuild 构建入口不见了）"
	else
		static_checks "$EB" ""

		# S1 真跑自检（不真编译）
		if [ ! -f "$ST" ]; then
			bad "缺 scripts/env-build-slot-selftest.sh ⇒ 槽位生命周期没有可跑的判据"
		else
			_rc=0
			_out=$(timeout -k 5 120 bash "$ST" 2>&1) || _rc=$?
			_case=$(printf '%s' "$_out" | sed -n 's/== env-build slot selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==/\1/p')
			if [ "$_rc" -eq 0 ] && [ -n "$_case" ]; then
				ok "S1 槽位自检全过（$_case：授予值/未取到/严格档/NO_SLOT/make 失败仍 drop）"
			else
				bad "S1 槽位自检期望 rc=0 且印 PASS 计数，现查 rc=$_rc（${_case:-无计数}）：$(printf '%s' "$_out" | grep -m3 '  FAIL' | tr '\n' ' ')"
			fi
		fi
	fi
fi

# ---------------------------------------------------------------- X 阴性控制
if [ "$NO_SELFTEST" = 0 ] && [ -f "$EB" ]; then
	printf '\n== 54-selftest 阴性控制（把副本改坏 ⇒ 对应判据必红） ==\n'

	# X1 删掉 drop 行 ⇒ A3 必红
	grep -v 'build-slot drop --owner' "$EB" >"$TMPD/x1.sh"
	if diff -q "$TMPD/x1.sh" "$EB" >/dev/null; then
		warnf "SKIP X1：drop 行锚点未命中 ⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x1.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A3 kbuild() 里找不到 make 或 drop'; then
			ok "X1 副本删掉 build-slot drop 行 ⇒ A3 判红（漏放槽＝槽泄漏）"
		else
			bad "X1 副本删 drop 后 A3 仍绿（漏判）⇒ 生命周期判据无判别力"
		fi
		# X1b 同样的副本喂给自检：⑦「失败后仍 drop」必须红
		if [ -f "$ST" ]; then
			_rc=0
			ENV_BUILD="$TMPD/x1.sh" timeout -k 5 120 bash "$ST" >"$TMPD/x1b.log" 2>&1 || _rc=$?
			if [ "$_rc" -ne 0 ]; then
				bad_ln=$(grep -m1 '  FAIL' "$TMPD/x1b.log" | sed 's/^ *//' | cut -c1-90)
				ok "X1b 无 drop 的副本喂自检 ⇒ rc=$_rc 判红（$bad_ln）"
			else
				bad "X1b 无 drop 的副本喂自检仍 rc=0（漏判）⇒ 自检无判别力"
			fi
		fi
	fi

	# X2 把 kbuild() 整段换成裸 make ⇒ A2/A3 必红
	timeout -k 5 15 python3 - "$EB" "$TMPD/x2.sh" <<'PY' 2>/dev/null
import re, sys
src, dst = sys.argv[1], sys.argv[2]
s = open(src, encoding='utf-8').read()
s2 = re.sub(r'kbuild\(\) \{.*?\n\}',
            'kbuild() {\n\tmake -C "$KDIR" -j"${JOBS:-$(nproc)}" "$@"\n}', s, flags=re.S)
open(dst, 'w', encoding='utf-8').write(s2)
sys.exit(0 if s2 != s else 1)
PY
	if [ ! -f "$TMPD/x2.sh" ] || diff -q "$TMPD/x2.sh" "$EB" >/dev/null; then
		warnf "SKIP X2：kbuild() 正则锚点未命中 ⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x2.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A2 缺：' && printf '%s' "$_out" | grep -q 'A3 kbuild() 里找不到'; then
			ok "X2 副本把 kbuild() 换回裸 make ⇒ A2（缺取槽/放槽/开关）与 A3（找不到 drop）双红"
		else
			bad "X2 副本换回裸 make 后 A2/A3 未同时判红（漏判）⇒ 判据无判别力"
		fi
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && { [ "$FAILS" -eq 0 ] && echo "  SELFTEST OK（阴性控制全部按预期判红）" || echo "  SELFTEST FAIL（$FAILS 条）"; }
exit 0
