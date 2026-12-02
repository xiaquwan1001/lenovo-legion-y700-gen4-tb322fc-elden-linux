#!/bin/sh
# deploy.sh — stevia 0.59 overlay 上机部署（默认 dry-run；不碰设备除非 --apply）
# 用法:
#   ./deploy.sh                 # dry-run：只打印将执行的命令
#   ./deploy.sh --apply HOST    # 实际部署到 root@HOST
#   ./deploy.sh --rollback HOST # 回退：恢复 /usr/bin/phosh-osk-stub divert 原件 + 移除 /usr/local overlay
# 回退件基线：/usr/bin/phosh-osk-stub（0.46 divert 件，PITFALLS #654 机制保留原文件为 *.dpkg-dist 不受影响）
set -eu
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TAR="$DIR/payload/stevia-059-overlay.tar"
SUMS="$DIR/payload/SHA256SUMS"
MODE=dry; HOST=""
for a in "$@"; do
  case "$a" in
    --apply) MODE=apply ;;
    --rollback) MODE=rollback ;;
    *) HOST=$a ;;
  esac
done
[ -n "$HOST" ] || { echo "need HOST argument (e.g. root@192.168.7.1)"; exit 1; }
[ -f "$TAR" ] || { echo "missing $TAR"; exit 1; }

run() { echo "+ $*"; [ "$MODE" = dry ] || "$@"; }

case "$MODE" in
apply)
  # 0) 完整性
  (cd "$DIR/payload" && sha256sum -c SHA256SUMS)
  # 1) 上传 overlay
  run scp "$TAR" "$HOST:/tmp/stevia-059-overlay.tar"
  # 2) 落盘（/usr/local overlay，XDG 优先于 /usr/share，不覆盖包文件）
  run ssh "$HOST" 'tar -xf /tmp/stevia-059-overlay.tar -C / && rm /tmp/stevia-059-overlay.tar'
  # 3) 编译 gschema（mobi.phosh.osk）
  run ssh "$HOST" 'glib-compile-schemas /usr/local/share/glib-2.0/schemas/'
  # 4) 重启会话内 OSK（phosh 按需重拉）。注意 comm 截断到 15 字符 ⇒ `pkill -x phosh-osk-stevia`
  #    永远不中（实测 2026-12-02：文件换了、进程还是旧 inode）⇒ 一律用 -f + 字符组避免自匹配
  run ssh "$HOST" 'pkill -f "[p]hosh-osk-stevi" 2>/dev/null; pkill -f "[p]hosh-osk-stub" 2>/dev/null; true'
  # 5) 自检：新件在位 + aarch64 + 进程会由 phosh 拉起
  run ssh "$HOST" 'file /usr/local/bin/phosh-osk-stevia; sha256sum /usr/local/bin/phosh-osk-stevia'
  echo "APPLY done。冒烟：phosh 弹键盘后 ps -eo comm | grep phosh-osk-stevia；中文候选按 README §3 配 Pipe 后端。"
  ;;
rollback)
  run ssh "$HOST" 'rm -rf /usr/local/bin/phosh-osk-stevia /usr/local/share/phosh-osk-stevia /usr/local/share/applications/sm.puri.OSK0.desktop /usr/local/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml /usr/local/share/glib-2.0/schemas/mobi.phosh.osk.enums.xml /usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml /usr/lib/systemd/user/mobi.phosh.OSK.service'
  run ssh "$HOST" 'glib-compile-schemas /usr/local/share/glib-2.0/schemas/ 2>/dev/null; pkill -f "[p]hosh-osk-stevi" 2>/dev/null; pkill -f "[p]hosh-osk-stub" 2>/dev/null; true'
  echo "ROLLBACK done：/usr/local overlay 已移除，包内 /usr/bin/phosh-osk-stub（0.46 divert 件）回到现役。"
  ;;
esac
