#!/bin/bash
# env-build-slot-selftest.sh — device/scripts/env-build.sh 的 kbuild() 资源槽集成自检（不真编译）
#
# 方法：桩替 `build-slot`，用**临时迷你 Makefile**（只 echo MAKEFLAGS）跑真 `kbuild()`。
# 断言（阴性对照齐全，门必须会红）：
#   ① 默认取槽：take 被调用、并行度用**授予值**
#   ② 授予值 < 申请值 ⇒ 打印「实得 -jN」提示并改用授予值
#   ③ take rc=3（无余量）+ 非严格 ⇒ 打印 WARNING、按原 -j 编（不静默提速）
#   ④ take rc=3 + ELDEN_SLOT_STRICT=1 ⇒ rc=1 且**一次都没编**
#   ⑤ ELDEN_NO_SLOT=1 ⇒ 完全不调 build-slot
#   ⑥ make 失败时仍然 drop（槽位不泄漏）
#   ⑦ 源码不含裸 `-j$(nproc)`：kbuild 内必须用授予值
#
# 用法：bash device/scripts/env-build-slot-selftest.sh    退出码 0 = 全过 / 1 = 有 FAIL
# 接缝：ENV_BUILD=<path>（默认 device/scripts/env-build.sh）—— gate 的反作弊用它换成「删掉槽逻辑」的副本
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
ENV_BUILD=${ENV_BUILD:-$HERE/env-build.sh}
[ -f "$ENV_BUILD" ] || { echo "env-build-slot-selftest: 缺 $ENV_BUILD" >&2; exit 2; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/envbuild-slot-selftest.XXXXXX") || exit 1
trap 'rm -rf "${TMP:-}"' EXIT
PASS=0
TOTAL=0
chk() { TOTAL=$((TOTAL + 1)); if eval "$2"; then PASS=$((PASS + 1)); echo "  ok   $1"; else echo "  FAIL $1"; fi }

mkdir -p "$TMP/bin" "$TMP/K"
cat >"$TMP/bin/build-slot" <<'EOS'
#!/bin/bash
# 桩：记录调用，按 STUB_GRANT / STUB_TAKE_RC 作答
echo "$*" >>"${STUB_LOG:-/dev/null}"
case "$1" in
take)
	[ "${STUB_TAKE_RC:-0}" != 0 ] && exit "${STUB_TAKE_RC}"
	if [ "${STUB_RECEIPT:-}" = host ]; then
		[[ " $* " == *' --quiet '* ]] || printf 'TAKE id=123-45-test -j3 owner=%s（预算 26，剩余 23）\n' "$2"
	else
		printf '%s' "${STUB_GRANT:-7}"
	fi
	exit 0 ;;
drop) exit 0 ;;
*) exit 0 ;;
esac
EOS
chmod +x "$TMP/bin/build-slot"
printf 'all:\n\t@echo "MAKEFLAGS=$(MAKEFLAGS)"\n' >"$TMP/K/Makefile"
printf 'CONFIG_ARCH_QCOM=y\n' >"$TMP/K/.config"

run_kbuild() { # run_kbuild <extra env...> → 输出到 $TMP/out.<n>
	local n=$1
	shift
	: >"$TMP/log.$n"
	# 注意顺序：默认值写在 "$@" 之前，后面的显式赋值才能覆盖（env 是后写生效）
	STUB_LOG=$TMP/log.$n env PATH="$TMP/bin:$PATH" KDIR="$TMP/K" JOBS=9 \
		BUILD_SLOT_OWNER=y700-elden:selftest "$@" \
		bash -ec "cd '$REPO' && . '$ENV_BUILD' && kbuild all" >"$TMP/out.$n" 2>&1
	echo $? >"$TMP/rc.$n"
}

# ① 取槽：用授予值
run_kbuild 1 STUB_GRANT=4
chk "① take 被调用" 'grep -q "^take " "$TMP/log.1"'
chk "① 并行度用授予值 -j4" 'grep -q "MAKEFLAGS= -j4" "$TMP/out.1"'
chk "① 结束后 drop" 'grep -q "^drop " "$TMP/log.1"'

# ② 授予值 < 申请值 ⇒ 提示
run_kbuild 2 STUB_GRANT=3 JOBS=9
chk "② 打印「实得 -j3」" 'grep -q "实得 -j3" "$TMP/out.2"'
chk "② 用授予值编" 'grep -q "MAKEFLAGS= -j3" "$TMP/out.2"'

# ③ 无余量非严格 ⇒ 警告 + 原 -j
run_kbuild 3 STUB_TAKE_RC=3 JOBS=5
chk "③ WARNING 未取到槽位" 'grep -q "WARNING: build-slot 未取到槽位" "$TMP/out.3"'
chk "③ 仍按 -j5 编" 'grep -q "MAKEFLAGS= -j5" "$TMP/out.3"'
chk "③ 没拿到槽就不 drop" '! grep -q "^drop " "$TMP/log.3"'

# ④ 无余量严格 ⇒ 失败且不编
run_kbuild 4 STUB_TAKE_RC=3 ELDEN_SLOT_STRICT=1 JOBS=5
chk "④ 严格档 rc=1" '[ "$(cat "$TMP/rc.4")" = 1 ]'
chk "④ 严格档不编" '! grep -q "MAKEFLAGS=" "$TMP/out.4"'

# ⑤ ELDEN_NO_SLOT=1 ⇒ 完全不调
run_kbuild 5 ELDEN_NO_SLOT=1 JOBS=6
chk "⑤ 跳过槽位（无 take 调用）" '[ ! -s "$TMP/log.5" ]'
chk "⑤ 用请求值编" 'grep -q "MAKEFLAGS= -j6" "$TMP/out.5"'

# host-budget 的 --quiet 成功时无输出；同 owner 可能有多个租约。
run_kbuild host STUB_RECEIPT=host ELDEN_SLOT_STRICT=1
chk "host-budget 用授予值" 'grep -q "MAKEFLAGS= -j3" "$TMP/out.host"'
chk "host-budget 精确释放" 'grep -qx "drop 123-45-test" "$TMP/log.host"'
run_kbuild bad STUB_GRANT='TAKE id=x -j0 owner=x' ELDEN_SLOT_STRICT=1
chk "坏回执不启构建" '[ "$(cat "$TMP/rc.bad")" = 1 ] && ! grep -q "MAKEFLAGS=" "$TMP/out.bad"'

# ⑥ make 失败仍 drop（槽位不泄漏）
printf 'all:\n\t@echo "MAKEFLAGS=$(MAKEFLAGS)"\n\t@exit 1\n' >"$TMP/K/Makefile"
run_kbuild 6 STUB_GRANT=2
chk "⑥ make 失败 rc≠0" '[ "$(cat "$TMP/rc.6")" != 0 ]'
chk "⑥ 失败后仍 drop" 'grep -q "^drop " "$TMP/log.6"'

# ⑦ 源码判据：kbuild 里不得再裸 `-j${JOBS:-$(nproc)}`
chk "⑦ kbuild 不用裸 -j\$(nproc)" '! grep -q "make -C \"\$KDIR\" -j\"\${JOBS:-\$(nproc)}\"" "$ENV_BUILD"'
chk "⑦ kbuild 用 \$jobs 变量" 'grep -q "make -C \"\$KDIR\" -j\"\$jobs\"" "$ENV_BUILD"'

echo "== env-build slot selftest $PASS/$TOTAL PASS =="
[ "$PASS" = "$TOTAL" ]
