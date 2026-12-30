#!/usr/bin/env bash
# host-x86-prefix-rebuild.sh — 在 x86_64 宿主机上重建/验证 aarch64 x86 兼容层 prefix（r91 主线 box64）
#
# 边界：host-only（零设备动作、零外发）；下载件落 X86_ASSETS_DIR（默认 <repo>/pkgs-x86，.gitignore 排除），
#       prefix 落 X86_OUT_DIR/glibc-rootfs（默认 <repo>/out，.gitignore 排除）。
# 为什么经 qemu-aarch64：宿主是 x86_64，box64 产物是 aarch64；宿主用 qemu-aarch64 用户态
#   （QEMU_LD_PREFIX=<prefix>，走系统 binfmt_misc 或直接 qemu）执行 box64 及其 x86_64 探针。
#   这是宿主侧「box64 能跑 x86_64 APP」的验证，真机 aarch64 验证属另轮（未上机）。
#
# 用法：
#   bash gaming/steam-x86/scripts/host-x86-prefix-rebuild.sh
#   EVIDENCE_DIR=gaming/steam-x86/reports/artifacts/<dir> bash ...（额外落版本/sha256/输出/退出码）
#
# 环境变量：
#   X86_ASSETS_DIR  默认 <repo>/pkgs-x86
#   X86_OUT_DIR     默认 <repo>/out
#   ROOTFS          默认 $X86_OUT_DIR/glibc-rootfs
#   PROBE_OUT       默认 $X86_OUT_DIR/x86-probe-x86_64
#   QEMU_AARCH64    默认 qemu-aarch64
#   BOX64_DEB       默认取 $X86_ASSETS_DIR/box64-generic-arm_*.deb 中版本最高者
set -euo pipefail
HERE="$(cd "$(dirname "$0")/../../.." && pwd)"
SCRIPTS="$HERE/gaming/steam-x86/scripts"
export X86_ASSETS_DIR="${X86_ASSETS_DIR:-$HERE/pkgs-x86}"
export X86_OUT_DIR="${X86_OUT_DIR:-$HERE/out}"
PREFIX="${ROOTFS:-$X86_OUT_DIR/glibc-rootfs}"
PROBE_OUT="${PROBE_OUT:-$X86_OUT_DIR/x86-probe-x86_64}"
PROBE_SRC="$SCRIPTS/x86-probe.c"
QEMU_BIN="${QEMU_AARCH64:-qemu-aarch64}"
EVIDENCE_DIR="${EVIDENCE_DIR:-}"
TIMEOUT_SECS="${PROBE_TIMEOUT:-60}"
BOX64_DEB="${BOX64_DEB:-}"

for c in "$QEMU_BIN" gcc sha256sum dpkg-deb curl tar; do
  command -v "$c" >/dev/null 2>&1 || { echo "missing required tool: $c" >&2; exit 2; }
done
[ -f "$PROBE_SRC" ] || { echo "missing probe source: $PROBE_SRC" >&2; exit 2; }
[ -z "$EVIDENCE_DIR" ] || mkdir -p "$EVIDENCE_DIR"

echo "== S1 rootfs (reuse win-x86-rootfs.sh build)"
ROOTFS="$PREFIX" bash "$SCRIPTS/win-x86-rootfs.sh" build ubuntu2404

echo "== S2 box64 asset (reuse fetch-x86-assets.sh box64)"
bash "$SCRIPTS/fetch-x86-assets.sh" box64
if [ -z "$BOX64_DEB" ]; then
  BOX64_DEB="$(ls -1 "$X86_ASSETS_DIR"/box64-generic-arm_*.deb 2>/dev/null | sort -V | tail -1 || true)"
fi
[ -n "$BOX64_DEB" ] && [ -s "$BOX64_DEB" ] || { echo "no box64 deb in $X86_ASSETS_DIR" >&2; exit 3; }
echo "box64_deb=$BOX64_DEB"

echo "== install box64 into prefix (dpkg-deb -x, 无需 root)"
dpkg-deb -x "$BOX64_DEB" "$PREFIX"
BOX64_BIN="$PREFIX/usr/local/bin/box64"
[ -x "$BOX64_BIN" ] || { echo "box64 binary missing: $BOX64_BIN" >&2; exit 4; }

echo "== compile x86_64 probe (static ELF)"
gcc -O2 -static -s "$PROBE_SRC" -o "$PROBE_OUT"
sha256sum "$PROBE_OUT"
cp -f "$PROBE_OUT" "$PREFIX/root/probe-x86_64"

echo "== box64 version"
# box64 --version 写到 stderr（2026-12-28 实测）→ 合并捕获
BOX64_VERSION="$(QEMU_LD_PREFIX="$PREFIX" BOX64_NOBANNER=1 "$BOX64_BIN" --version 2>&1 | head -1)"
echo "$BOX64_VERSION"
[[ "$BOX64_VERSION" == *"with Dynarec"* ]] || { echo "box64 version lacks Dynarec" >&2; exit 5; }

echo "== probe run (x86_64 -> box64 -> qemu-aarch64 on x86_64 host)"
run_probe() {  # run_probe <tag> [probe args...] -> 设置 LAST_RC
  local tag="$1"; shift
  local out err
  out="$(mktemp)"; err="$(mktemp)"
  QEMU_LD_PREFIX="$PREFIX" BOX64_NOBANNER=1 BOX64_LOG="${BOX64_LOG:-0}" \
    timeout -k 5 "$TIMEOUT_SECS" "$BOX64_BIN" "$PREFIX/root/probe-x86_64" "$@" \
    >"$out" 2>"$err" && LAST_RC=0 || LAST_RC=$?
  cat "$out"
  echo "${tag}_rc=$LAST_RC"
  if [ -s "$err" ]; then echo "-- stderr ($tag) --" >&2; cat "$err" >&2; fi
  if [ -n "$EVIDENCE_DIR" ]; then
    cp "$out" "$EVIDENCE_DIR/${tag}.stdout"
    cp "$err" "$EVIDENCE_DIR/${tag}.stderr"
    printf '%s\n' "$LAST_RC" > "$EVIDENCE_DIR/${tag}.rc"
  fi
  rm -f "$out" "$err"
}

run_probe probe
PROBE_RC="$LAST_RC"
run_probe probe-fail --fail
PROBE_FAIL_RC="$LAST_RC"

if [ -n "$EVIDENCE_DIR" ]; then
  {
    echo "host_uname=$(uname -srm)"
    echo "host_os=$(head -1 /etc/os-release)"
    echo "qemu=$("$QEMU_BIN" --version | head -1)"
    echo "box64_version=$BOX64_VERSION"
    echo "box64_deb=$BOX64_DEB"
    echo "prefix=$PREFIX"
    echo "probe_src_sha256=$(sha256sum "$PROBE_SRC" | awk '{print $1}')"
    if command -v file >/dev/null 2>&1; then
      echo "box64_file=$(file -b "$BOX64_BIN")"
      echo "probe_file=$(file -b "$PROBE_OUT")"
    fi
  } > "$EVIDENCE_DIR/versions.txt"
  {
    sha256sum "$BOX64_DEB"
    sha256sum "$BOX64_BIN"
    sha256sum "$PROBE_OUT"
    sha256sum "$PREFIX/root/probe-x86_64"
  } > "$EVIDENCE_DIR/sha256.txt"
fi

[ "$PROBE_RC" -eq 0 ] || { echo "probe exit code expected 0, got $PROBE_RC" >&2; exit 6; }
[ "$PROBE_FAIL_RC" -eq 7 ] || { echo "probe --fail exit code expected 7, got $PROBE_FAIL_RC" >&2; exit 6; }
echo "host_prefix=OK prefix=$PREFIX box64=$(echo "$BOX64_VERSION" | head -1) probe_rc=$PROBE_RC probe_fail_rc=$PROBE_FAIL_RC"
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only x86 prefix rebuild（不碰设备/无 Linux 面板）\n'
