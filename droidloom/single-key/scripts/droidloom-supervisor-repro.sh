#!/bin/bash
# droidloom-supervisor-repro.sh — 逐字节复现在役 `/usr/bin/droidloom-supervisor`（0f175d5c…）
#
# 为什么需要它：limbus 单键实验的前提是「实验件与在役件只差一个键」。2026-12-06 第二十八轮 lane e 用
#   `CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc` 重建，得到 7674b461…/2 422 600 B
#   （`.text` 只差 0.09%，symtab 22 345 vs 12 599），无法做对照。根因不是源码，是**链接器**：
#   在役件 `.comment` = `Linker: LLD 21.1.8 (/checkout/src/llvm-project/llvm 85a90d1…)`，即 rustc 1.93.0
#   toolchain 自带的 rust-lld；用 GNU ld（bfd）链出来就是 7674b461。换成 rust-lld 后逐字节相同。
#
# 复现配方（四个变量，缺一不可）：
#   1. 源码树 = `kernel/cache/build/droidloom-54-src` → 真实路径 `/home/xuqianhui/y700-elden/kernel/cache/build/droidloom-54-src`
#      （`build` 是符号链接；绝对路径进入 cargo `-C metadata`，换路径只改 `.llvm.<hash>` 符号后缀）；
#   2. 源码状态 = HEAD `bb527c6` + 7 个既有本地补丁（含 `droidloom/local-patches/patches/droidloom-r1-mounts-20261130/`，
#      在役件已含 R1）；`development.rs` sha256 = 536c1287…；
#   3. 工具链 = `rust-toolchain.toml` 钉的 1.93.0（rustup 自动选择），target = aarch64-unknown-linux-gnu；
#   4. 链接器 = 该 toolchain 的 rust-lld（gcc 驱动 + `-B<dir with ld.lld symlink> -fuse-ld=lld`），
#      交叉 glibc 用宿主 `aarch64-linux-gnu-gcc`（GLIBC 上限 2.39），**不带** trixie sysroot、**不 strip**。
#
# 用法：
#   bash droidloom/single-key/scripts/droidloom-supervisor-repro.sh --self-test   # 离线前置校验（不编译），rc=0 = 前置齐
#   bash droidloom/single-key/scripts/droidloom-supervisor-repro.sh --build       # 构建并落 device/out/droidloom-supervisor-repro/build/
#   bash droidloom/single-key/scripts/droidloom-supervisor-repro.sh --check       # 比对产物与期望 sha，写 diff.tsv
# 退出码：0 = 通过；1 = 失败/不符；2 = 用法错。
set -uo pipefail

REPO=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
OUT=${OUT:-$REPO/device/out/droidloom-supervisor-repro}
SRC=$REPO/kernel/cache/build/droidloom-54-src
SRC_CANON_EXPECTED=/home/xuqianhui/y700-elden/kernel/cache/build/droidloom-54-src
EXPECTED_SHA=0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76
EXPECTED_SIZE=3164608
EXPECTED_DEV_RS=536c128710ca0c0d131604592794fe2cbbe16ed455ccac46cc05f32656554827
TOOLCHAIN=1.93.0
JOBS=${JOBS:-8}
BIN=$OUT/build/droidloom-supervisor
TARGET_DIR=$OUT/target-origpath

RC=0
SLOT_ID=
ok()   { echo "  ok:   $*"; }
warn() { echo "  WARN: $*"; }
skip() { echo "  skip: $*"; }
bad()  { echo "  FAIL: $*"; RC=1; }

log() { mkdir -p "$OUT/logs"; }

# rust-lld 从 rustup toolchain 里取；gcc 驱动只负责按 gcc 参数格式转交
rust_lld() {
	local p
	for p in "$HOME/.rustup/toolchains/$TOOLCHAIN"-*/lib/rustlib/*/bin/rust-lld; do
		[ -x "$p" ] && { echo "$p"; return 0; }
	done
	return 1
}

write_wrapper() {
	local lld=$1 dir=$OUT/tools
	mkdir -p "$dir"
	ln -sf "$lld" "$dir/ld.lld"
	cat > "$dir/aarch64-lld-cc.sh" <<'EOS'
#!/bin/sh
# gcc 驱动 + rust-lld：-B 指向含 ld.lld 符号链接的目录，-fuse-ld=lld 让 gcc 调它
exec aarch64-linux-gnu-gcc -B"$(dirname -- "$0")" -fuse-ld=lld "$@"
EOS
	chmod +x "$dir/aarch64-lld-cc.sh"
	echo "$dir/aarch64-lld-cc.sh"
}

# ------------------------------------------------------------------ self-test
self_test() {
	echo "== self-test（离线，不编译）"
	[ -f "$REPO/AGENTS.md" ] && ok "仓库根 = $REPO" || bad "仓库根不对：$REPO"

	if [ -d "$SRC" ]; then
		ok "源码树存在：$SRC"
		local canon; canon=$(readlink -f "$SRC")
		if [ "$canon" = "$SRC_CANON_EXPECTED" ]; then
			ok "源码真实路径 = $canon（与在役件构建时一致）"
		else
			warn "源码真实路径 = $canon ≠ $SRC_CANON_EXPECTED（产物只会差 .llvm.<hash> 符号后缀）"
		fi
	else
		bad "缺源码树：$SRC"
	fi

	if command -v cargo >/dev/null 2>&1; then
		ok "cargo = $(timeout -k 5 30 cargo --version)"
	elif [ -x "$HOME/.cargo/bin/cargo" ]; then
		ok "cargo = $(PATH=$HOME/.cargo/bin:$PATH timeout -k 5 30 cargo --version)"
	else
		bad "找不到 cargo"
	fi
	[ -f "$SRC/rust-toolchain.toml" ] && grep -q "channel = \"$TOOLCHAIN\"" "$SRC/rust-toolchain.toml" \
		&& ok "rust-toolchain.toml 钉 $TOOLCHAIN" || bad "源码树缺 rust-toolchain.toml 或未钉 $TOOLCHAIN"
	[ -f "$SRC/Cargo.lock" ] && ok "Cargo.lock 在（--locked 可用）" || bad "缺 Cargo.lock"

	local lld; lld=$(rust_lld) || { bad "rustup toolchain $TOOLCHAIN 里没有 rust-lld"; return; }
	local ver; ver=$("$lld" -flavor gnu --version 2>/dev/null)
	case "$ver" in
		"LLD 21.1.8 (/checkout/src/llvm-project/"*) ok "rust-lld = $ver（与在役件 .comment 同源）" ;;
		*) bad "rust-lld 版本不符：$ver" ;;
	esac

	if ! command -v aarch64-linux-gnu-gcc >/dev/null 2>&1; then
		bad "缺 aarch64-linux-gnu-gcc（宿主交叉 gcc）"; return
	fi
	ok "交叉 gcc = $(timeout -k 5 30 aarch64-linux-gnu-gcc --version | head -1)"

	# 链接器探针：只验「gcc 驱动 + rust-lld」能出 .comment `Linker: LLD`，不算正式构建
	local wrap probe=$OUT/logs/self-test-probe.c probeout=$OUT/logs/self-test-probe
	wrap=$(write_wrapper "$lld")
	printf 'int main(void){return 0;}\n' > "$probe"
	if timeout -k 5 120 "$wrap" "$probe" -o "$probeout" 2>"$OUT/logs/self-test-probe.log" \
	   && timeout -k 5 30 readelf -p .comment "$probeout" | grep -q 'Linker: LLD 21.1.8 (/checkout/'; then
		ok "链接器探针通过（产物 .comment = Linker: LLD 21.1.8 …）"
	else
		bad "链接器探针失败（见 $OUT/logs/self-test-probe.log）"
	fi

	if [ -f "$SRC/runtime/droidloom-supervisor/src/development.rs" ]; then
		local dev; dev=$(sha256sum "$SRC/runtime/droidloom-supervisor/src/development.rs" | awk '{print $1}')
		if [ "$dev" = "$EXPECTED_DEV_RS" ]; then
			ok "development.rs = 536c1287…（R1 已打，在役件源码状态）"
		else
			warn "development.rs = ${dev:0:8}… ≠ 536c1287…（树被改过，产物不会等于 0f175d5c）"
		fi
	elif [ -d "$SRC" ]; then
		bad "缺 runtime/droidloom-supervisor/src/development.rs"
	fi

	local r1_patch=$REPO/droidloom/local-patches/patches/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch
	if [ ! -f "$r1_patch" ]; then
		skip "r1-mounts retired (T110 #17)"
	elif git -C "$SRC" apply --check -R "$r1_patch" 2>/dev/null; then
		ok "R1 mounts 补丁已在树里（reverse-check 通过）"
	elif [ -d "$SRC/.git" ]; then
		warn "R1 mounts 补丁不在树里：先 git apply droidloom/local-patches/patches/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch"
	fi

	local base=$REPO/device/out/limbus-howto-20261205/droidloom-supervisor-baseline
	if [ -f "$base" ]; then
		local bs; bs=$(sha256sum "$base" | awk '{print $1}')
		[ "$bs" = "$EXPECTED_SHA" ] && ok "在役件本地副本 = 0f175d5c…（$base）" || warn "本地副本 sha=$bs ≠ 期望"
	else
		warn "无在役件本地副本（$base），--check 只能用常量 sha 比对"
	fi
	[ -d "$HOME/.cargo/registry" ] && ok "cargo registry 缓存存在（--offline 可用）" || warn "无 ~/.cargo/registry"
}

# --------------------------------------------------------------------- build
build() {
	echo "== build → $OUT/build/droidloom-supervisor"
	log
	local lld wrap
	lld=$(rust_lld) || { bad "找不到 rust-lld"; return; }
	wrap=$(write_wrapper "$lld")
	mkdir -p "$OUT/build"

	if [ "${ELDEN_NO_SLOT:-0}" != 1 ] && command -v build-slot >/dev/null 2>&1; then
		SLOT_ID=$(build-slot take "y700-elden:droidloom-supervisor-repro" --jobs "$JOBS" 2>&1 | awk '/^TAKE/{for(i=1;i<=NF;i++) if($i ~ /^id=/){sub("id=","",$i); print $i}}')
		[ -n "$SLOT_ID" ] || { bad "拿不到 build-slot 额度（ELDEN_NO_SLOT=1 可跳过）"; return; }
		trap '[ -n "${SLOT_ID:-}" ] && build-slot drop "$SLOT_ID" >/dev/null 2>&1 || true' EXIT
		echo "  build-slot = $SLOT_ID（-j$JOBS）"
	fi

	(
		cd "$SRC" || exit 1
		export PATH="$HOME/.cargo/bin:$PATH"
		export CARGO_TARGET_DIR="$TARGET_DIR"
		export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$wrap"
		export CARGO_NET_OFFLINE=true
		timeout -k 30 2400 cargo build --release --locked --offline \
			--target aarch64-unknown-linux-gnu -p droidloom-supervisor --bin droidloom-supervisor -j"$JOBS"
	) >"$OUT/logs/build.log" 2>&1
	local rc=$?
	tail -3 "$OUT/logs/build.log"
	[ "$rc" -eq 0 ] || { bad "cargo build rc=$rc（$OUT/logs/build.log）"; return; }

	local built=$TARGET_DIR/aarch64-unknown-linux-gnu/release/droidloom-supervisor
	[ -f "$built" ] || { bad "缺产物 $built"; return; }
	cp -f "$built" "$BIN"
	record_sha
	check
}

record_sha() {
	local sha size dev canon
	sha=$(sha256sum "$BIN" | awk '{print $1}')
	size=$(stat -c%s "$BIN")
	dev=$(sha256sum "$SRC/runtime/droidloom-supervisor/src/development.rs" | awk '{print $1}')
	canon=$(readlink -f "$SRC")
	{
		echo "$sha  droidloom-supervisor"
		echo "# size=$size"
		echo "# tree=$canon @ $(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || echo '?')"
		echo "# development.rs=$dev"
		echo "# toolchain=$TOOLCHAIN target=aarch64-unknown-linux-gnu linker=rust-lld(LLD 21.1.8)"
		echo "# expected=$EXPECTED_SHA"
		echo "# built_at=$(date -Is)"
	} > "$OUT/build/sha256.txt"
	ok "sha256.txt 已写（sha=${sha:0:16}… size=$size）"
}

# --------------------------------------------------------------------- check
sec_size() { readelf -SW "$1" | awk -v s="$2" '$2==s{print $6}'; }
sec_dec()  { readelf -SW "$1" | awk -v s="$2" '$2==s{print strtonum("0x"$6)}'; }

check() {
	echo "== check"
	[ -f "$BIN" ] || { bad "缺产物 $BIN（先 --build）"; return; }
	local sha; sha=$(sha256sum "$BIN" | awk '{print $1}')
	local size; size=$(stat -c%s "$BIN")

	if [ "$sha" = "$EXPECTED_SHA" ]; then
		ok "逐字节复现：$sha（$size B）"
	else
		bad "sha 不符：$sha（$size B）≠ $EXPECTED_SHA"
	fi
	[ "$size" = "$EXPECTED_SIZE" ] && ok "size = $EXPECTED_SIZE" || bad "size=$size ≠ $EXPECTED_SIZE"

	local ref=$REPO/device/out/limbus-howto-20261205/droidloom-supervisor-baseline
	[ -f "$ref" ] || ref=$BIN   # 没有参照件时只输出自身读数
	local gnu=$OUT/target-gnuld/aarch64-unknown-linux-gnu/release/droidloom-supervisor

	local t=()
	t+=("段"$'\t'".text"$'\t'"$(sec_dec "$ref" .text)"$'\t'"$(sec_dec "$BIN" .text)")
	t+=("段"$'\t'".rodata"$'\t'"$(sec_dec "$ref" .rodata)"$'\t'"$(sec_dec "$BIN" .rodata)")
	t+=("段"$'\t'".gcc_except_table"$'\t'"$(sec_dec "$ref" .gcc_except_table)"$'\t'"$(sec_dec "$BIN" .gcc_except_table)")
	t+=("段"$'\t'".symtab size"$'\t'"$(sec_dec "$ref" .symtab)"$'\t'"$(sec_dec "$BIN" .symtab)")
	t+=("段"$'\t'".strtab size"$'\t'"$(sec_dec "$ref" .strtab)"$'\t'"$(sec_dec "$BIN" .strtab)")
	t+=("符号"$'\t'"nm --defined-only 计数"$'\t'"$(nm --defined-only "$ref" | wc -l)"$'\t'"$(nm --defined-only "$BIN" | wc -l)")
	t+=("符号"$'\t'"局部 'r' 符号"$'\t'"$(nm --defined-only "$ref" | awk '$2=="r"' | wc -l)"$'\t'"$(nm --defined-only "$BIN" | awk '$2=="r"' | wc -l)")
	t+=("大小"$'\t'"文件大小"$'\t'"$(stat -c%s "$ref")"$'\t'"$size")
	t+=("来源"$'\t'".comment Linker"$'\t'"$(readelf -p .comment "$ref" 2>/dev/null | grep -o 'Linker: LLD[^(]*' | head -1)"$'\t'"$(readelf -p .comment "$BIN" 2>/dev/null | grep -o 'Linker: LLD[^(]*' | head -1)")
	t+=("来源"$'\t'"max GLIBC"$'\t'"$(objdump -T "$ref" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1)"$'\t'"$(objdump -T "$BIN" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1)")

	mkdir -p "$OUT/build"
	{
		printf 'class\titem\treference_0f175d5c\trebuilt\tverdict\n'
		local row a b verdict
		for row in "${t[@]}"; do
			a=$(printf '%s' "$row" | cut -f3)
			b=$(printf '%s' "$row" | cut -f4)
			[ "$a" = "$b" ] && verdict=same || verdict=diff
			printf '%s\t%s\n' "$row" "$verdict"
		done
		if [ -f "$gnu" ]; then
			local gs; gs=$(sha256sum "$gnu" | awk '{print $1}')
			printf '对照组\t%s\t%s\t%s\t%s\n' "GNU ld 重建（r28 复算）" "$EXPECTED_SHA" "$gs" \
				"$([ "$gs" = "$EXPECTED_SHA" ] && echo same || echo diff)"
			printf '对照组\t%s\t%s\t%s\t%s\n' ".gcc_except_table（GNU ld）" "$(sec_dec "$ref" .gcc_except_table)" \
				"$(sec_dec "$gnu" .gcc_except_table)" "$([ "$(sec_dec "$ref" .gcc_except_table)" = "$(sec_dec "$gnu" .gcc_except_table)" ] && echo same || echo diff)"
			printf '对照组\t%s\t%s\t%s\t%s\n' ".symtab size（GNU ld）" "$(sec_dec "$ref" .symtab)" \
				"$(sec_dec "$gnu" .symtab)" "$([ "$(sec_dec "$ref" .symtab)" = "$(sec_dec "$gnu" .symtab)" ] && echo same || echo diff)"
		fi
	} > "$OUT/build/diff.tsv"
	ok "diff.tsv 已写（$(($(wc -l < "$OUT/build/diff.tsv") - 1)) 行）"
}

case "${1:---help}" in
	--self-test) self_test ;;
	--build)     build ;;
	--check)     check ;;
	-h|--help|"") sed -n '2,30p' "$0"; exit 0 ;;
	*) echo "usage: bash $0 [--self-test|--build|--check]" >&2; exit 2 ;;
esac
exit "$RC"
