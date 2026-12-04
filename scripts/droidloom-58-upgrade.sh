#!/bin/sh
# droidloom 55→58 整包升级（宿主件 + runtime + images + package.json）
# 用法（在设备上以 root 运行；物料先由父代理 scp 到 /tmp/droidloom-55/）：
#   sh droidloom-58-upgrade.sh --dry-run    # 默认：只打印将执行的步骤，不动系统
#   sh droidloom-58-upgrade.sh --apply      # 执行升级；任一判据失败自动回滚
#   sh droidloom-58-upgrade.sh --rollback   # 回滚到最近一次备份
#   sh droidloom-58-upgrade.sh --check      # 只跑判据（只读），不动系统
#
# 2026-12-04 建（自 55 脚本派生，reports/droidloom-rebase-58-20261204.md lane H §5）：
#   与 55 的差别：① 58 官方 runtime 的 /usr/bin 全量先装（上游 58 的 droidloom-applications /
#   droidloom-doctor 也在包内），再用我们带 3 条 local 提交的 3 件覆盖（droidloomd /
#   droidloom-wayland / droidloom-supervisor）；② helper 用 **58 官方件**（runuser-sbin-path
#   已由上游 e22c6ff 收取，不再需要我方 004 编译件），判据 8 改为「官方 helper 在双路径且
#   strings 含 /usr/sbin/runuser」；③ image 包只带 vendor.raw.img，system/product/system_ext
#   仍来自 base-49，不许删。
#   原脚本把 droidloom-package-helper 当「无补丁包内件」装上游原件（004-runuser-sbin-path
#   被抹）；58 起上游已收该修（e22c6ff），helper 直接用官方件，判据 8 仍校验双路径里的
#   strings 含 /usr/sbin/runuser（防错代次/错件被装进来）。
#
# 依据：reports/droidloom-54-device-window-20261129.md（ABI 8 vs 9 真因与回滚实测）
#       PITFALLS/sessions/612-droidloom-host-bins-need-matching-runtime.md
# 纪律：POSIX sh；不停系统级无关服务；备份先于任何写入。
set -eu

PKG_DIR=${PKG_DIR:-/tmp/droidloom-58}   # 设备侧物料目录（scp 进来；env 可覆写，供判据单测）
RELEASE=58
BACKUP_ROOT=/root
BACKUP=""
BIN=/usr/bin
LIB=/usr/lib/droidloom
SHARE=/usr/share/droidloom
USER_SVC=droidloom.service         # user 单元（cell）
SYS_SVC=droidloomd.service         # 系统单元（daemon）
HOST_BINS="droidloomd droidloom-wayland droidloom-supervisor"   # 只有这 3 件带我方 local 提交

TARGET_USER=${TARGET_USER:-xuqianhui1001}
# 用户环境惰性计算（宿主上无设备用户；dry-run/判据单测不依赖它）
USERENV=""
userenv() {
  [ -n "$USERENV" ] ||
    USERENV="XDG_RUNTIME_DIR=/run/user/$(id -u "$TARGET_USER") DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u "$TARGET_USER")/bus WAYLAND_DISPLAY=wayland-0"
  printf '%s' "$USERENV"
}

# 用户单元必须打到桌面用户的 user manager（root 的 user session 没有合成器！）
usys() { runuser -u "$TARGET_USER" -- env $(userenv) systemctl --user "$@"; }

log() { printf '[droidloom-58] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }

usage() {
  sed -n '2,16p' "$0"
  exit 2
}

latest_backup() {
  ls -d "$BACKUP_ROOT"/droidloom-backup-58-* 2>/dev/null | sort | tail -n 1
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
  # 25 s 是 55 的旧口径；58 首次起来实测 >25 s（2026-12-04 09:30 那次 ctl 未 ready / adb 未连，
  # 而 droidloomd 稍后自报 "ADB connected"，属等待不足 ⇒ 改成轮询 ctl ready，最多 180 s）。
  log "等待 cell ready（轮询 droidloomctl status，最多 180 s）"
  i=0
  while [ "$i" -lt 36 ]; do
    if runuser -u "$TARGET_USER" -- env $(userenv) droidloomctl status 2>/dev/null | grep -qi ready; then
      log "cell ready 于第 $((i*5)) s"
      break
    fi
    i=$((i+1)); sleep 5
  done
  [ "$i" -lt 36 ] || log "WARNING: 180 s 内未看到 ready（继续走判据）"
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
  for f in $HOST_BINS droidloom-package-helper droidloom-applications droidloom-doctor; do
    [ -f "$BIN/$f" ] && cp -a "$BIN/$f" "$BACKUP/$f"
  done
  sha256sum "$BACKUP"/* > "$BACKUP/SHA256SUMS" 2>/dev/null || true
}

install_new() {
  log "安装 58 runtime/images/package.json（来自 $PKG_DIR）"
  [ -d "$PKG_DIR/runtime/usr" ] || die "缺 $PKG_DIR/runtime/usr（先 scp 解包）"
  [ -d "$PKG_DIR/image/usr" ] || die "缺 $PKG_DIR/image/usr（先 scp 解包）"
  # runtime 整目录替换（备份已在 backup_all 里），避免 52 残留与新树混装
  rm -rf "$LIB/runtime"
  cp -a "$PKG_DIR/runtime/usr/lib/droidloom/." "$LIB/"
  cp -a "$PKG_DIR/image/usr/lib/droidloom/." "$LIB/"
  # images 只换包内实际带的文件（2026-11-29 实测：image-55 只带 vendor.raw.img（待上机核对，同 54 口径）；
  #   system.img / product.img / system_ext.img 来自 base 包，不能删）
  if [ ! -f "$LIB/images/images/system.img" ]; then
    log "WARNING: images/images/system.img 缺失（base 包的系统镜像不在 image-55 里）"
  fi
  cp -a "$PKG_DIR/runtime/usr/share/droidloom/package.json" "$SHARE/package.json"
  # ⑤a 先装 58 官方 runtime 的 /usr/bin 全量（代次一致，避免旧件残留；PITFALLS #612）
  log "安装 58 官方 runtime /usr/bin 全量"
  for f in "$PKG_DIR"/runtime/usr/bin/*; do
    [ -f "$f" ] || continue
    install -m755 "$f" "$BIN/$(basename "$f")"
  done
  # ⑤b 再用我们带 3 条 local 提交的件覆盖（只 3 件；与 58 源同代次）
  log "安装带补丁 58 宿主件（host-bins）"
  for f in $HOST_BINS; do
    [ -f "$PKG_DIR/host-bins/$f" ] || die "缺 $PKG_DIR/host-bins/$f"
    install -m755 "$PKG_DIR/host-bins/$f" "$BIN/$f"
  done
  # package-helper：58 官方件（上游 e22c6ff 已收 runuser-sbin-path），双路径一致写入
  # （真实调用路径 = /usr/lib/droidloom/droidloom-package-helper，droidloomctl.rs:533,552）。
  [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ] ||
    die "缺 $PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper（58 官方 runtime 应自带）"
  check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ||
    die "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper 不含 /usr/sbin/runuser（上游已收，若缺说明包错代次）"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$BIN/droidloom-package-helper"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$LIB/droidloom-package-helper"
}

rollback() {
  BACKUP="$(latest_backup)"
  [ -n "$BACKUP" ] || die "找不到 $BACKUP_ROOT/droidloom-backup-58-*"
  log "回滚：从 $BACKUP 恢复"
  stop_all
  rm -rf "$LIB/runtime" "$LIB/images"
  cp -a "$BACKUP/runtime" "$LIB/runtime"
  cp -a "$BACKUP/images" "$LIB/images"
  [ -f "$BACKUP/droidloom-package-helper" ] &&
    cp -a "$BACKUP/droidloom-package-helper" "$LIB/droidloom-package-helper"
  [ -f "$BACKUP/package.json" ] &&
    cp -a "$BACKUP/package.json" "$SHARE/package.json"
  for f in $HOST_BINS droidloom-package-helper droidloom-applications droidloom-doctor; do
    [ -f "$BACKUP/$f" ] && cp -a "$BACKUP/$f" "$BIN/$f"
  done
  start_all
  log "回滚后自检"
  check_all || log "WARNING: 回滚后仍有判据未过，人工介入（对照 $BACKUP/SHA256SUMS）"
  log "回滚完成"
}

# 004 判据：helper 须为带 runuser-sbin-path 补丁的编译件（独立函数，便于正反例单测）
check_helper_004() {  # $1 = helper 文件路径
  [ -f "$1" ] || return 1
  strings "$1" 2>/dev/null | grep -q /usr/sbin/runuser
}

# 八条判据；任一失败返回非零
check_all() {
  fail=0
  # 1) droidloomctl status = ready
  if runuser -u "$TARGET_USER" -- env $(userenv) droidloomctl status 2>/dev/null | grep -qi ready; then
    log "判据1 PASS: droidloomctl status ready"
  else log "判据1 FAIL: droidloomctl status"; fail=1; fi
  # 2) adb 在线 10.177.0.2
  if adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then
    log "判据2 PASS: adb 10.177.0.2 device"
  else log "判据2 FAIL: adb devices"; fail=1; fi
  # 3) journal 无 ABI/error（近 40 行）
  if { journalctl -u "$SYS_SVC" -n 40 -o cat 2>/dev/null
       runuser -u "$TARGET_USER" -- env $(userenv) journalctl --user -u "$USER_SVC" -n 40 -o cat 2>/dev/null; } |
      grep -qE 'ABI [0-9]+ != |panicked'; then
    log "判据3 FAIL: journal 有 ABI/error"; fail=1
  else log "判据3 PASS: journal 干净"; fi
  # 4) systemctl --failed 为空
  if [ -n "$(systemctl --failed --no-legend 2>/dev/null)" ]; then
    log "判据4 FAIL: systemctl --failed 非空"; fail=1
  else log "判据4 PASS: 无 failed unit"; fi
  # 5) package.json release = 55
  if grep -q '"release": *'"$RELEASE" "$SHARE/package.json" 2>/dev/null ||
      grep -q '"release": '"$RELEASE" "$SHARE/package.json" 2>/dev/null; then
    log "判据5 PASS: package.json release=$RELEASE"
  else log "判据5 FAIL: package.json"; fail=1; fi
  # 6) wayland 进程在
  #    注意：内核 comm 只有 15 字符，真进程名截断成 `droidloom-wayla` ⇒ 用前缀匹配，
  #    别写 `grep -cx droidloom-wayland`（2026-12-03 实测恒 0，与 T88 §43 B5 同类坑）。
  if ps -eo comm | grep -cE '^droidloom-wayla' >/dev/null; then
    log "判据6 PASS: droidloom-wayland 进程在"
  else log "判据6 FAIL: wayland 进程"; fail=1; fi
  # 7) 屏上 grim > 60KB
  sz=$(runuser -u "$TARGET_USER" -- env $(userenv) grim /tmp/dl55-check.ppm >/dev/null 2>&1 &&
       wc -c < /tmp/dl55-check.ppm 2>/dev/null || echo 0)
  rm -f /tmp/dl55-check.ppm
  if [ "${sz:-0}" -gt 60000 ]; then
    log "判据7 PASS: grim ${sz}B"
  else log "判据7 FAIL: grim ${sz:-0}B"; fail=1; fi
  # 8) helper 在位且含上游 runuser 修（58 官方件）
  if check_helper_004 "$LIB/droidloom-package-helper"; then
    log "判据8 PASS: helper 含 /usr/sbin/runuser"
  else log "判据8 FAIL: helper 不含 /usr/sbin/runuser（$LIB/droidloom-package-helper）"; fail=1; fi
  return $fail
}

MODE=dry-run
[ $# -le 1 ] || usage
case "${1:---dry-run}" in
  --dry-run) MODE=dry-run ;;
  --apply) MODE=apply ;;
  --rollback) MODE=rollback ;;
  --check) MODE=check ;;
  *) usage ;;
esac

case "$MODE" in
  check)
    log "CHECK：只跑判据（未改动系统）"
    check_all
    ;;
  rollback)
    rollback
    ;;
  apply)
    [ "$(id -u)" = 0 ] || die "需 root"
    [ -d "$PKG_DIR/host-bins" ] || die "缺 $PKG_DIR/host-bins/"
    stop_all
    ts=$(date +%Y%m%d-%H%M%S)
    backup_all "$BACKUP_ROOT/droidloom-backup-58-$ts"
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
    log " 3. 备份 $LIB/{runtime,images,droidloom-package-helper} $SHARE/package.json + 8 宿主件 -> $BACKUP_ROOT/droidloom-backup-58-<ts>/"
    log " 4. cp -a $PKG_DIR/runtime/usr/lib/droidloom/. + $PKG_DIR/image/usr/lib/droidloom/. + package.json 到位"
    log " 5. install 58 官方 /usr/bin 全量 + 3 个带 local 提交的宿主件（$PKG_DIR/host-bins/）+ helper 双路径"
    log " 6. start $SYS_SVC + $USER_SVC，等 25 s"
    log " 7. 八判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=$RELEASE / wayland 进程 / grim>60KB / helper runuser 在位），失败自动回滚"
    log "物料检查："
    for d in runtime image host-bins; do
      if [ -d "$PKG_DIR/$d" ]; then log "  $PKG_DIR/$d: OK"; else log "  $PKG_DIR/$d: 缺（dry-run 不阻塞）"; fi
    done
    if [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ]; then
      if check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper"; then
        log "  helper（58 官方）: OK（/usr/sbin/runuser 命中）"
      else log "  helper（58 官方）: FAIL（不含 /usr/sbin/runuser，禁止 --apply）"; fi
    else log "  helper（58 官方）: 缺 $PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper（--apply 会 die）"; fi
    ;;
esac
