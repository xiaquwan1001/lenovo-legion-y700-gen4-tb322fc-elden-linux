#!/usr/bin/env bash
# fetch-x86-assets.sh — 主机侧下载 Win-x86 转译 PoC 所需离线资产
# 用法: bash gaming/steam-x86/scripts/fetch-x86-assets.sh [rootfs|hangover|box64|all]
# 落点: X86_ASSETS_DIR（默认 <repo>/pkgs-x86，已被 .gitignore 排除；可按环境变量覆盖）
# 教训: github 直连/代理会时间反转且静默卡死 → 双路径 + precheck + 超时。
# 2026-12-28：去掉写死个人路径 $HOME/y700-elden；box64 分支原先 grep -A1 取不到 Filename
#   （Packages 条目 Package 与 Filename 隔多行）→ 改为按 stanza 解析并校验 SHA256。
set -eu
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
DIR="${X86_ASSETS_DIR:-$REPO_ROOT/pkgs-x86}"
mkdir -p "$DIR"
cd "$DIR"

# 代理只走显式配置，不再默认连本机个人代理端口（直连优先，失败才回退）
PROXY="${X86_PROXY:-${HTTP_PROXY:-${HTTPS_PROXY:-}}}"

get() {  # get <url> <out> <sha256(optional)>
  local u="$1" o="$2" s="${3:-}" ok=0
  echo "== $o"
  if [ -s "$o" ] && { [ -z "$s" ] || echo "$s  $o" | sha256sum -c - >/dev/null 2>&1; }; then
    echo "  exists: $o"
    [ -n "$s" ] && echo "  sha256 OK"
    ls -lh "$o"
    return 0
  fi
  # 先直连，失败再代理（仅当配置了代理）
  curl -L --http1.1 --retry 2 --retry-delay 2 -C - --connect-timeout 12 --max-time 600 --noproxy '*' -o "$o" "$u" && ok=1
  if [ "$ok" = 0 ] && [ -n "$PROXY" ]; then
    curl -L --http1.1 --retry 2 --retry-delay 2 -C - --connect-timeout 12 --max-time 600 -x "$PROXY" -o "$o" "$u" && ok=1
  fi
  if [ "$ok" = 0 ]; then echo "download failed: $u" >&2; return 1; fi
  if [ -n "$s" ]; then
    echo "$s  $o" | sha256sum -c - || { echo "sha256 mismatch: $o" >&2; return 1; }
    echo "  sha256 OK"
  fi
  ls -lh "$o"
}

ROOTFS_URL="https://cdimage.ubuntu.com/ubuntu-base/releases/24.04/release/ubuntu-base-24.04.5-base-arm64.tar.gz"
ROOTFS_SHA="a91d5a93010193712d346d761372b7c9db6dfcf093893161c64ca107f05914f2"
HANGOVER_URL="https://github.com/AndreRH/hangover/releases/download/hangover-11.16/hangover_11.16_ubuntu2404_noble_arm64.tar"
HANGOVER_DEB13="https://github.com/AndreRH/hangover/releases/download/hangover-11.16/hangover_11.16_debian13_trixie_arm64.tar"
BOX64_PKGS="https://pi-apps-coders.github.io/box64-debs/debian/Packages"

fetch_box64() {
  local pkgs="$DIR/Packages" latest ver fn sha
  rm -f "$pkgs"
  curl -sS --http1.1 --max-time 30 --noproxy '*' -o "$pkgs" "$BOX64_PKGS" || {
    [ -n "$PROXY" ] || return 1
    curl -sS --http1.1 --max-time 30 -x "$PROXY" -o "$pkgs" "$BOX64_PKGS"
  }
  # 取 Packages 中 box64-generic-arm 的最高版本 stanza
  latest="$(awk '
    /^Package: /{pkg=$2}
    /^Version: /{ver=$2}
    /^Filename: /{fn=$2}
    /^SHA256: /{sha=$2}
    /^$/ {if (pkg=="box64-generic-arm" && fn!="") print ver"\t"fn"\t"sha; pkg=""; ver=""; fn=""; sha=""}
    END  {if (pkg=="box64-generic-arm" && fn!="") print ver"\t"fn"\t"sha}
  ' "$pkgs" | sort -V | tail -1)"
  [ -n "$latest" ] || { echo "box64-generic-arm not found in Packages" >&2; return 1; }
  IFS=$'\t' read -r ver fn sha <<EOF
$latest
EOF
  echo "box64-generic-arm version=$ver"
  get "https://pi-apps-coders.github.io/box64-debs/debian/${fn#./}" "$(basename "$fn")" "$sha"
}

case "${1:-all}" in
  rootfs) get "$ROOTFS_URL" "ubuntu-base-24.04.5-base-arm64.tar.gz" "$ROOTFS_SHA";;
  hangover) get "$HANGOVER_URL" "hangover_11.16_ubuntu2404_noble_arm64.tar";;
  box64) fetch_box64;;
  all)
    get "$ROOTFS_URL" "ubuntu-base-24.04.5-base-arm64.tar.gz" "$ROOTFS_SHA"
    get "$HANGOVER_URL" "hangover_11.16_ubuntu2404_noble_arm64.tar"
    ;;
  *) echo "usage: $0 {rootfs|hangover|box64|all}" >&2; exit 2;;
esac
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only asset fetch（不碰设备/无 Linux 面板）\n'
