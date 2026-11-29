#!/bin/sh
# droidloom 52→54 整包升级（宿主件 + runtime + images + package.json）
# 用法（在设备上以 root 运行；物料先由父代理 scp 到 /tmp/droidloom-54/）：
#   sh droidloom-54-upgrade.sh --dry-run    # 默认：只打印将执行的步骤，不动系统
#   sh droidloom-54-upgrade.sh --apply      # 执行升级；任一判据失败自动回滚
#   sh droidloom-54-upgrade.sh --rollback   # 回滚到最近一次备份
#
# 依据：reports/droidloom-54-device-window-20261129.md（ABI 8 vs 9 真因与回滚实测）
#       PITFALLS/sessions/612-droidloom-host-bins-need-matching-runtime.md
# 纪律：POSIX sh；不停系统级无关服务；备份先于任何写入。
set -eu

PKG_DIR=/tmp/droidloom-54          # 设备侧物料目录（scp 进来）
BACKUP_ROOT=/root
BACKUP=""
BIN=/usr/bin
LIB=/usr/lib/droidloom
SHARE=/usr/share/droidloom
USER_SVC=droidloom.service         # user 单元（cell）
SYS_SVC=droidloomd.service         # 系统单元（daemon）
HOST_BINS="droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server droidloomd droidloom-supervisor droidloomctl"

TARGET_USER=${TARGET_USER:-xuqianhui1001}
TARGET_UID=$(id -u "$TARGET_USER")
USERENV="XDG_RUNTIME_DIR=/run/user/$TARGET_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$TARGET_UID/bus"

# 用户单元必须打到桌面用户的 user manager（root 的 user session 没有合成器！）
usys() { runuser -u "$TARGET_USER" -- env $USERENV systemctl --user "$@"; }

log() { printf '[droidloom-54] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }

usage() {
  sed -n '2,10p' "$0"
  exit 2
}

latest_backup() {
  ls -d "$BACKUP_ROOT"/droidloom-backup-54-* 2>/dev/null | sort | tail -n 1
}

stop_all() {
  log "停止 cell（usys stop $USER_SVC）"
  usys stop "$USER_SVC" || true
  log "停止 droidloomd（systemctl stop $SYS_SVC）"
  systemctl stop "$SYS_SVC" || true
}

start_all() {
  log "启动 droidloomd"
  systemctl start "$SYS_SVC" || true
  usys reset-failed || true
  log "启动 cell（usys start $USER_SVC）"
  usys start "$USER_SVC" || log "WARNING: cell start 返回非零（继续走判据，失败会回滚）"
  log "等待 25 s 让 Android 起来"
  sleep 25
}

# $1 = 备份目录（已存在）
backup_all() {
  BACKUP="$1"
  mkdir -p "$BACKUP"
  log "备份 runtime/images/package.json/宿主件 -> $BACKUP"
  cp -a "$LIB/runtime" "$BACKUP/runtime"
  cp -a "$LIB/images" "$BACKUP/images"
  cp -a "$LIB/droidloom-package-helper" "$BACKUP/droidloom-package-helper" 2>/dev/null || true
  cp -a "$SHARE/package.json" "$BACKUP/package.json"
  for f in $HOST_BINS droidloom-package-helper; do
    [ -f "$BIN/$f" ] && cp -a "$BIN/$f" "$BACKUP/$f"
  done
  sha256sum "$BACKUP"/* > "$BACKUP/SHA256SUMS" 2>/dev/null || true
}

install_new() {
  log "安装 54 runtime/images/package.json（来自 $PKG_DIR）"
  [ -d "$PKG_DIR/runtime/usr" ] || die "缺 $PKG_DIR/runtime/usr（先 scp 解包）"
  [ -d "$PKG_DIR/image/usr" ] || die "缺 $PKG_DIR/image/usr（先 scp 解包）"
  # runtime 整目录替换（备份已在 backup_all 里），避免 52 残留与新树混装
  rm -rf "$LIB/runtime"
  cp -a "$PKG_DIR/runtime/usr/lib/droidloom/." "$LIB/"
  cp -a "$PKG_DIR/image/usr/lib/droidloom/." "$LIB/"
  # images 只换包内实际带的文件（2026-11-29 实测：image-54 只带 vendor.raw.img；
  #   system.img / product.img / system_ext.img 来自 base 包，不能删）
  if [ ! -f "$LIB/images/images/system.img" ]; then
    log "WARNING: images/images/system.img 缺失（base 包的系统镜像不在 image-54 里）"
  fi
  cp -a "$PKG_DIR/runtime/usr/share/droidloom/package.json" "$SHARE/package.json"
  # ⑤ 装我们的带补丁 54 宿主件（父代理放 /tmp/droidloom-54/host-bins/）
  log "安装带补丁 54 宿主件"
  for f in $HOST_BINS; do
    [ -f "$PKG_DIR/host-bins/$f" ] || die "缺 $PKG_DIR/host-bins/$f"
    install -m755 "$PKG_DIR/host-bins/$f" "$BIN/$f"
  done
  # package-helper：包内件（我们没有补丁版）
  if [ -f "$PKG_DIR/runtime/usr/bin/droidloom-package-helper" ]; then
    install -m755 "$PKG_DIR/runtime/usr/bin/droidloom-package-helper" "$BIN/droidloom-package-helper"
  fi
}

rollback() {
  BACKUP="$(latest_backup)"
  [ -n "$BACKUP" ] || die "找不到 $BACKUP_ROOT/droidloom-backup-54-*"
  log "回滚：从 $BACKUP 恢复"
  stop_all
  rm -rf "$LIB/runtime" "$LIB/images"
  cp -a "$BACKUP/runtime" "$LIB/runtime"
  cp -a "$BACKUP/images" "$LIB/images"
  [ -f "$BACKUP/droidloom-package-helper" ] &&
    cp -a "$BACKUP/droidloom-package-helper" "$LIB/droidloom-package-helper"
  [ -f "$BACKUP/package.json" ] &&
    cp -a "$BACKUP/package.json" "$SHARE/package.json"
  for f in $HOST_BINS droidloom-package-helper; do
    [ -f "$BACKUP/$f" ] && cp -a "$BACKUP/$f" "$BIN/$f"
  done
  start_all
  log "回滚后自检"
  check_all || log "WARNING: 回滚后仍有判据未过，人工介入（对照 $BACKUP/SHA256SUMS）"
  log "回滚完成"
}

# 七条判据；任一失败返回非零
check_all() {
  fail=0
  # 1) droidloomctl status = ready
  if runuser -u "$TARGET_USER" -- env $USERENV droidloomctl status 2>/dev/null | grep -qi ready; then
    log "判据1 PASS: droidloomctl status ready"
  else log "判据1 FAIL: droidloomctl status"; fail=1; fi
  # 2) adb 在线 10.177.0.2
  if adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then
    log "判据2 PASS: adb 10.177.0.2 device"
  else log "判据2 FAIL: adb devices"; fail=1; fi
  # 3) journal 无 ABI/error（近 40 行）
  if { journalctl -u "$SYS_SVC" -n 40 -o cat 2>/dev/null
       runuser -u "$TARGET_USER" -- env $USERENV journalctl --user -u "$USER_SVC" -n 40 -o cat 2>/dev/null; } |
      grep -qE 'ABI [0-9]+ != |panicked'; then
    log "判据3 FAIL: journal 有 ABI/error"; fail=1
  else log "判据3 PASS: journal 干净"; fi
  # 4) systemctl --failed 为空
  if [ -n "$(systemctl --failed --no-legend 2>/dev/null)" ]; then
    log "判据4 FAIL: systemctl --failed 非空"; fail=1
  else log "判据4 PASS: 无 failed unit"; fi
  # 5) package.json release = 54
  if grep -q '"release": *54' "$SHARE/package.json" 2>/dev/null ||
      grep -q '"release": 54' "$SHARE/package.json" 2>/dev/null; then
    log "判据5 PASS: package.json release=54"
  else log "判据5 FAIL: package.json"; fail=1; fi
  # 6) wayland 进程在
  if ps -eo comm | grep -cx droidloom-wayland >/dev/null; then
    log "判据6 PASS: droidloom-wayland 进程在"
  else log "判据6 FAIL: wayland 进程"; fail=1; fi
  # 7) 屏上 grim > 60KB
  sz=$(runuser -u "$TARGET_USER" -- env $USERENV grim /tmp/dl54-check.ppm >/dev/null 2>&1 &&
       wc -c < /tmp/dl54-check.ppm 2>/dev/null || echo 0)
  rm -f /tmp/dl54-check.ppm
  if [ "${sz:-0}" -gt 60000 ]; then
    log "判据7 PASS: grim ${sz}B"
  else log "判据7 FAIL: grim ${sz:-0}B"; fail=1; fi
  return $fail
}

MODE=dry-run
[ $# -le 1 ] || usage
case "${1:---dry-run}" in
  --dry-run) MODE=dry-run ;;
  --apply) MODE=apply ;;
  --rollback) MODE=rollback ;;
  *) usage ;;
esac

case "$MODE" in
  rollback)
    rollback
    ;;
  apply)
    [ "$(id -u)" = 0 ] || die "需 root"
    [ -d "$PKG_DIR/host-bins" ] || die "缺 $PKG_DIR/host-bins/"
    stop_all
    ts=$(date +%Y%m%d-%H%M%S)
    backup_all "$BACKUP_ROOT/droidloom-backup-54-$ts"
    install_new
    start_all
    if check_all; then
      log "升级成功；备份保留在 $BACKUP"
    else
      log "判据失败 -> 自动回滚"
      rollback
      die "升级失败已回滚"
    fi
    ;;
  *)
    log "DRY-RUN：将执行以下步骤（未改动系统）："
    log " 1. systemctl --user stop $USER_SVC"
    log " 2. systemctl stop $SYS_SVC"
    log " 3. 备份 $LIB/{runtime,images,droidloom-package-helper} $SHARE/package.json + 8 宿主件 -> $BACKUP_ROOT/droidloom-backup-54-<ts>/"
    log " 4. cp -a $PKG_DIR/runtime/usr/lib/droidloom/. + $PKG_DIR/image/usr/lib/droidloom/. + package.json 到位"
    log " 5. install 8 个带补丁 54 宿主件（$PKG_DIR/host-bins/）"
    log " 6. start $SYS_SVC + $USER_SVC，等 25 s"
    log " 7. 七判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=54 / wayland 进程 / grim>60KB），失败自动回滚"
    log "物料检查："
    for d in runtime image host-bins; do
      if [ -d "$PKG_DIR/$d" ]; then log "  $PKG_DIR/$d: OK"; else log "  $PKG_DIR/$d: 缺（dry-run 不阻塞）"; fi
    done
    ;;
esac
