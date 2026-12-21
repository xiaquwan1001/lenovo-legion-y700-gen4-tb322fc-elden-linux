#!/bin/sh
# droidloom 58 vendor-only 变体（对照实验：只换 runtime + 3 件宿主件 + package.json + vendor.raw.img）
# 用法（在设备上以 root 运行；物料先由父代理 scp 到 /tmp/droidloom-58/，结构与 58 整包脚本相同）：
#   sh droidloom-58-vendor-only.sh --dry-run    # 默认：只打印将执行的步骤，不动系统
#   sh droidloom-58-vendor-only.sh --apply      # 执行；判据 rc=1 才自动回滚（rc=0/3 算成功）
#   sh droidloom-58-vendor-only.sh --rollback   # 回滚到最近一次本变体备份
#   sh droidloom-58-vendor-only.sh --check      # 只跑判据（只读），不动系统
#   sh droidloom-58-vendor-only.sh --selftest   # 离线自测（宿主、纯夹具、零设备/零网络）
#
# 【本变体语义（L0 裁定，别改范围）】只换：
#   - $LIB/runtime 整目录（58 官方 runtime）
#   - /usr/bin 下 58 官方全量 + 3 件我方覆盖（droidloomd / droidloom-wayland / droidloom-supervisor）
#   - $SHARE/package.json
#   - $LIB/images/images/vendor.raw.img（1 GiB，仅 TAKE_VENDOR=58 时）
# 【绝不碰】system.img / product.img / system_ext.img（base-49 的设备现役基镜像）：
#   这三件不在 image 包里（image 包只带 vendor.raw.img），保留即 = 继续 base-49 现役件；
#   判据 9 用 sha256 对照备份证明它们确实未被改动。
#
# TAKE_VENDOR（env，默认 58）——L0 用它做单变量对照：
#   TAKE_VENDOR=58   装 58 的 vendor.raw.img（缺物料则 die）
#   TAKE_VENDOR=keep 不碰设备现役 vendor（只换 runtime + 宿主件 + package.json 做对照）
#
# 备份目录 = $BACKUP_ROOT/droidloom-vendor-only-backup-58-<ts>/，前缀与整包脚本的
# droidloom-backup-58-* 刻意不重叠（两脚本的 latest_backup() 都按前缀捡目录，混前缀会互相捡错）。
#
# 判据三态退出码（与 C1 的 droidloom-58-upgrade.sh 同一语义）：
#   0 = PASS（无 FAIL 且无 SKIP）  3 = SKIP（无 FAIL 但判据工具不可用，人工确认）  1 = FAIL
# 等待逻辑与 C1 同口径（同一组 env）：
#   CTL_TIMEOUT_S    单次 droidloomctl status 的 timeout 上限，默认 20（未 ready 时 status 自身阻塞 250 s）
#   READY_TIMEOUT_S  cell ready 轮询总窗口，默认 180
#   READY_POLL_S     轮询间隔，默认 5；等待 = 连续 6 次非 ready 判失败，无固定 sleep
#
# 仅 selftest 用的 env：DROIDLOOMCTL_BIN / SELFTEST_NO_RUNUSER=1 / USERENV / SHOWTOPO_CMD /
#   DROIDLOOM_WAYLAND_INFO（语义与 droidloom-58-upgrade.sh 相同）。
#
# 2026-12-04 建（自 droidloom-58-upgrade.sh 派生；droidloom/archive/20261219-reports-old/droidloom-58-prep-20261204.md lane C / C2）：
#   与整包脚本的差别 = ① image 只取 vendor.raw.img，system/product/system_ext 保留 base-49；
#   ② 备份前缀 droidloom-vendor-only-backup-58-*；③ 新增判据 9（三基镜像 sha256 与备份一致）；
#   ④ TAKE_VENDOR=keep 档不装 vendor。
# 纪律：POSIX sh；备份先于任何写入。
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
TAKE_VENDOR=${TAKE_VENDOR:-58}     # 58 = 装 58 的 vendor.raw.img；keep = 不碰设备现役 vendor
IMAGES_SUBDIR="$LIB/images/images"
BASE_IMGS="system product system_ext"   # 判据 9 的三件 base-49 基镜像（绝不换）

TARGET_USER=${TARGET_USER:-xuqianhui1001}
READY_TIMEOUT_S=${READY_TIMEOUT_S:-180}
READY_POLL_S=${READY_POLL_S:-5}
CTL_TIMEOUT_S=${CTL_TIMEOUT_S:-20}
DROIDLOOMCTL_BIN=${DROIDLOOMCTL_BIN:-}
SELFTEST_NO_RUNUSER=${SELFTEST_NO_RUNUSER:-}
SHOWTOPO_CMD=${SHOWTOPO_CMD:-}
DROIDLOOM_WAYLAND_INFO=${DROIDLOOM_WAYLAND_INFO:-wayland-info}
USERENV=${USERENV:-}
userenv() {
  [ -n "$USERENV" ] ||
    USERENV="XDG_RUNTIME_DIR=/run/user/$(id -u "$TARGET_USER") DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u "$TARGET_USER")/bus WAYLAND_DISPLAY=wayland-0"
  printf '%s' "$USERENV"
}

as_user() {
  if [ "$SELFTEST_NO_RUNUSER" = 1 ]; then
    env $(userenv) "$@"
  else
    runuser -u "$TARGET_USER" -- env $(userenv) "$@"
  fi
}

usys() { as_user systemctl --user "$@"; }

log() { printf '[droidloom-58-vo] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }

usage() {
  sed -n '2,45p' "$0"
  exit 2
}

latest_backup() {
  ls -d "$BACKUP_ROOT"/droidloom-vendor-only-backup-58-* 2>/dev/null | sort | tail -n 1
}

# droidloomctl status 的唯一入口：统一套 timeout（与 C1 ctl_status 同口径）。
ctl_status() {
  if [ -n "$DROIDLOOMCTL_BIN" ]; then
    timeout "$CTL_TIMEOUT_S" "$DROIDLOOMCTL_BIN" status 2>/dev/null
  else
    as_user timeout -k 5 "$CTL_TIMEOUT_S" droidloomctl status 2>/dev/null
  fi
}

ctl_ready() { ctl_status | grep -qi ready; }

# 轮询等 ready：连续 6 次非 ready 判失败；总窗口 READY_TIMEOUT_S、间隔 READY_POLL_S。
wait_cell_ready() {
  consec=0
  interval=$READY_POLL_S
  [ "$interval" -ge 1 ] || interval=1
  max=$(( READY_TIMEOUT_S / interval + 1 ))
  i=0
  while [ "$i" -lt "$max" ]; do
    if ctl_ready; then
      log "cell ready（第 $((i * interval)) s）"
      return 0
    fi
    consec=$((consec + 1))
    if [ "$consec" -ge 6 ]; then
      log "WARNING: 连续 6 次非 ready（ctl 每次已套 timeout ${CTL_TIMEOUT_S}s）"
      return 1
    fi
    i=$((i + 1))
    [ "$i" -lt "$max" ] && sleep "$interval"
  done
  log "WARNING: ${READY_TIMEOUT_S}s 内未看到 ready"
  return 1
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
  log "等待 cell ready（轮询 ctl_ready，单次调用套 timeout ${CTL_TIMEOUT_S}s，窗口 ${READY_TIMEOUT_S}s / 间隔 ${READY_POLL_S}s）"
  wait_cell_ready || log "WARNING: 等待窗口内未 ready（继续走判据，失败会回滚）"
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
  log "安装 58 runtime/package.json（来自 $PKG_DIR）；TAKE_VENDOR=$TAKE_VENDOR"
  [ -d "$PKG_DIR/runtime/usr" ] || die "缺 $PKG_DIR/runtime/usr（先 scp 解包）"
  # 2026-12-06 修（第二十八轮 lane f）：旧实现 `rm -rf $LIB/runtime` 后用 runtime 包（只带
  # droidloom-package-helper）回填 ⇒ Android 运行时树被删空，本变体恒红。runtime 树归 image 包，
  # 本变体语义是「只换宿主件 + vendor」，所以 $LIB/runtime 一律不动。
  log "本变体不动 \$LIB/runtime（Android 运行时树归 image 包；vendor-only 语义 = 只换宿主件/vendor）"
  cp -a "$PKG_DIR/runtime/usr/share/droidloom/package.json" "$SHARE/package.json"
  # vendor-only：image 树里只取 vendor.raw.img；system/product/system_ext 绝不动
  if [ "$TAKE_VENDOR" = 58 ]; then
    v="$PKG_DIR/image/usr/lib/droidloom/images/images/vendor.raw.img"
    [ -f "$v" ] || die "缺 $v（TAKE_VENDOR=58 需 58 image 包解包树）"
    install -m644 "$v" "$IMAGES_SUBDIR/vendor.raw.img"
    log "已安装 58 的 vendor.raw.img（$IMAGES_SUBDIR/vendor.raw.img）"
  else
    log "TAKE_VENDOR=keep：不碰设备现役 vendor（$IMAGES_SUBDIR/vendor.raw.img 未动）"
  fi
  # 58 官方 runtime 的 /usr/bin 全量先装，再以 3 件我方覆盖（与整包脚本同口径）
  log "安装 58 官方 runtime /usr/bin 全量"
  for f in "$PKG_DIR"/runtime/usr/bin/*; do
    [ -f "$f" ] || continue
    install -m755 "$f" "$BIN/$(basename "$f")"
  done
  log "安装带补丁 58 宿主件（host-bins）"
  for f in $HOST_BINS; do
    [ -f "$PKG_DIR/host-bins/$f" ] || die "缺 $PKG_DIR/host-bins/$f"
    install -m755 "$PKG_DIR/host-bins/$f" "$BIN/$f"
  done
  [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ] ||
    die "缺 $PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper（58 官方 runtime 应自带）"
  check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ||
    die "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper 不含 /usr/sbin/runuser（包错代次）"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$BIN/droidloom-package-helper"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$LIB/droidloom-package-helper"
}

rollback() {
  BACKUP="$(latest_backup)"
  [ -n "$BACKUP" ] || die "找不到 $BACKUP_ROOT/droidloom-vendor-only-backup-58-*"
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
  crc=0
  check_all || crc=$?
  if [ "$crc" -eq 1 ]; then
    log "WARNING: 回滚后仍有判据 FAIL，人工介入（对照 $BACKUP/SHA256SUMS）"
  elif [ "$crc" -eq 3 ]; then
    log "回滚后判据有 SKIP（判据工具不可用），人工确认"
  fi
  log "回滚完成"
}

# 004 判据：helper 须为带 runuser-sbin-path 补丁的编译件（与 C1 同函数）
check_helper_004() {  # $1 = helper 文件路径
  [ -f "$1" ] || return 1
  strings "$1" 2>/dev/null | grep -q /usr/sbin/runuser
}

# 判据 1：droidloomctl status 含 ready（FAIL/SKIP 语义与 C1 相同：未 ready 输出 FAIL）
judge1() {
  if ctl_ready; then
    log "判据1 PASS: droidloomctl status ready"
    return 0
  fi
  log "判据1 FAIL: droidloomctl status"
  return 1
}

DISPLAY_RC_SKIP=2
# 判据 7：显示拓扑（与 C1 同写法：wlr-randr --json → wayland-info wl_output；都不可用 = SKIP）
check_display() {
  topo=""
  if [ -n "$SHOWTOPO_CMD" ]; then
    topo=$(sh -c "$SHOWTOPO_CMD" 2>/dev/null)
  elif command -v wlr-randr >/dev/null 2>&1; then
    topo=$(as_user timeout -k 5 "$CTL_TIMEOUT_S" wlr-randr --json 2>/dev/null)
  fi
  if [ -n "$topo" ] &&
     printf '%s\n' "$topo" | grep -Eq '"width"[": ]*[1-9]' &&
     printf '%s\n' "$topo" | grep -Eq '"height"[": ]*[1-9]'; then
    log "判据7 PASS: wlr-randr 显示拓扑（output 宽高非零）"
    return 0
  fi
  if command -v "$DROIDLOOM_WAYLAND_INFO" >/dev/null 2>&1; then
    topo=$(as_user timeout -k 5 "$CTL_TIMEOUT_S" "$DROIDLOOM_WAYLAND_INFO" 2>/dev/null | sed -n '/wl_output/,$p')
    if printf '%s\n' "$topo" | grep -Eq 'width: [1-9]'; then
      log "判据7 PASS: wayland-info wl_output（width 非零）"
      return 0
    fi
  fi
  log "判据7 SKIP: 显示拓扑工具不可用（wlr-randr / wayland-info 均取不到）"
  return "$DISPLAY_RC_SKIP"
}

tri_state() {  # $1 = fail(0/1)  $2 = skip(0/1)
  if [ "$1" -ne 0 ]; then
    echo 1
  elif [ "$2" -ne 0 ]; then
    echo 3
  else
    echo 0
  fi
}

# 判据 9（本变体专属）：三件 base-49 基镜像 sha256 与备份一致 = 证明只换了 vendor。
# 三态：PASS(0) / FAIL(1) / SKIP(2，无本变体备份时 —— --check 未先 --apply 属预期，不是 FAIL)。
check_base_imgs() {  # $1 = backup dir
  bd="$1/images/images"
  bad=0
  for f in $BASE_IMGS; do
    cur="$IMAGES_SUBDIR/$f.img"
    ref="$bd/$f.img"
    if [ ! -f "$ref" ]; then
      log "判据9 FAIL: 备份缺 $ref"
      bad=1
      continue
    fi
    if ! cmp -s "$cur" "$ref"; then
      log "判据9 FAIL: $cur 与备份不一致（base 基镜像被改！base-49 现役件不允许动）"
      bad=1
    fi
  done
  if [ "$bad" -eq 0 ]; then
    log "判据9 PASS: system/product/system_ext.img 与备份一致（只换了 vendor）"
  fi
  [ "$bad" -eq 0 ]
}

judge9() {  # $1 = backup dir（可为空串 = 无备份）
  if [ -z "$1" ]; then
    log "判据9 SKIP: 无本变体备份目录（--check 未先 --apply 时属预期）"
    return "$DISPLAY_RC_SKIP"
  fi
  if check_base_imgs "$1"; then
    return 0
  fi
  return 1
}

# 九条判据；返回 tri_state(fail, skip)。
check_all() {
  fail=0
  skip=0
  # 1) droidloomctl status = ready
  judge1 || fail=1
  # 2) adb 在线 10.177.0.2
  if adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then
    log "判据2 PASS: adb 10.177.0.2 device"
  else log "判据2 FAIL: adb devices"; fail=1; fi
  # 3) journal 无 ABI/error（近 40 行）
  if { journalctl -u "$SYS_SVC" -n 40 -o cat 2>/dev/null
       as_user journalctl --user -u "$USER_SVC" -n 40 -o cat 2>/dev/null; } |
      grep -qE 'ABI [0-9]+ != |panicked'; then
    log "判据3 FAIL: journal 有 ABI/error"; fail=1
  else log "判据3 PASS: journal 干净"; fi
  # 4) systemctl --failed 为空
  if [ -n "$(systemctl --failed --no-legend 2>/dev/null)" ]; then
    log "判据4 FAIL: systemctl --failed 非空"; fail=1
  else log "判据4 PASS: 无 failed unit"; fi
  # 5) package.json release = 58
  if grep -q '"release": *'"$RELEASE" "$SHARE/package.json" 2>/dev/null ||
      grep -q '"release": '"$RELEASE" "$SHARE/package.json" 2>/dev/null; then
    log "判据5 PASS: package.json release=$RELEASE"
  else log "判据5 FAIL: package.json"; fail=1; fi
  # 6) wayland 进程在（comm 截断成 droidloom-wayla ⇒ 前缀匹配，勿 grep -cx）
  if ps -eo comm | grep -cE '^droidloom-wayla' >/dev/null; then
    log "判据6 PASS: droidloom-wayland 进程在"
  else log "判据6 FAIL: wayland 进程"; fail=1; fi
  # 7) 显示拓扑（不可用 = SKIP）
  rc7=0
  check_display || rc7=$?
  if [ "$rc7" -eq 0 ]; then
    :
  elif [ "$rc7" -eq "$DISPLAY_RC_SKIP" ]; then
    skip=1
  else
    log "判据7 FAIL: 显示拓扑（rc=$rc7）"; fail=1
  fi
  # 8) helper 在位且含上游 runuser 修（58 官方件）
  if check_helper_004 "$LIB/droidloom-package-helper"; then
    log "判据8 PASS: helper 含 /usr/sbin/runuser"
  else log "判据8 FAIL: helper 不含 /usr/sbin/runuser（$LIB/droidloom-package-helper）"; fail=1; fi
  # 9) base-49 三基镜像与备份一致（本变体专属；无备份 = SKIP）
  rc9=0
  judge9 "$BACKUP" || rc9=$?
  if [ "$rc9" -eq 0 ]; then
    :
  elif [ "$rc9" -eq "$DISPLAY_RC_SKIP" ]; then
    skip=1
  else
    fail=1
  fi
  return "$(tri_state "$fail" "$skip")"
}

# ---- selftest（离线：宿主、纯夹具、零设备、零网络）----
selftest() {
  SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
  FIX="$SCRIPT_DIR/fake-pkg-droidloom-58"
  [ -d "$FIX" ] || { log "selftest FAIL: 缺夹具目录 $FIX"; return 1; }

  run_case_never_ready() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-never-ready"
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export CTL_TIMEOUT_S=1 READY_POLL_S=0 READY_TIMEOUT_S=3
    t0=$(date +%s)
    wait_cell_ready >/dev/null 2>&1 && exit 1
    out=$(judge1 2>&1) || true
    printf '%s\n' "$out" | grep -q '判据1 FAIL' || exit 1
    printf '%s\n' "$out" | grep -q 'SKIP' && exit 1
    t1=$(date +%s)
    [ $((t1 - t0)) -lt 15 ] || exit 1
  )

  run_case_helper_runuser() (
    if check_helper_004 "$FIX/fake-helper-no-runuser"; then exit 1; fi
    check_helper_004 "$FIX/fake-helper-with-runuser" || exit 1
  )

  run_case_display_skip() (
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export SHOWTOPO_CMD='exit 1' DROIDLOOM_WAYLAND_INFO=false
    rc=0
    check_display >/dev/null 2>&1 || rc=$?
    [ "$rc" -eq "$DISPLAY_RC_SKIP" ] || exit 1
    [ "$(tri_state 0 1)" = 3 ] || exit 1
  )

  run_case_display_pass() (
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export SHOWTOPO_CMD="printf '%s' '{\"output\":{\"modes\":[{\"width\":1902,\"height\":3039}]}}'"
    check_display >/dev/null 2>&1 || exit 1
  )

  run_case_tristate() (
    [ "$(tri_state 1 0)" = 1 ] || exit 1
    [ "$(tri_state 1 1)" = 1 ] || exit 1
    [ "$(tri_state 0 1)" = 3 ] || exit 1
    [ "$(tri_state 0 0)" = 0 ] || exit 1
  )

  run_case_ready_ctl() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-ready"
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    ctl_ready || exit 1
    wait_cell_ready >/dev/null 2>&1 || exit 1
  )

  # 本变体专属：判据 9 —— 三基镜像与备份一致 ⇒ PASS；被改 ⇒ FAIL；无备份 ⇒ SKIP(rc3)
  run_case_base_imgs() (
    td=$(mktemp -d)
    trap 'rm -rf "$td"' EXIT
    libdir="$td/images/images"
    mkdir -p "$libdir" "$td/backup/images/images"
    for f in $BASE_IMGS; do
      printf 'base-%s\n' "$f" > "$libdir/$f.img"
      cp "$libdir/$f.img" "$td/backup/images/images/$f.img"
    done
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export IMAGES_SUBDIR="$libdir"
    check_base_imgs "$td/backup" || exit 1            # 一致 ⇒ PASS
    printf 'tampered\n' > "$libdir/product.img"
    if check_base_imgs "$td/backup" >/dev/null 2>&1; then exit 1; fi   # 被改 ⇒ FAIL
    # 无备份 ⇒ 判据 9 SKIP（rc2），tri_state(0,1) = 3
    rc9=0
    judge9 '' >/dev/null 2>&1 || rc9=$?
    [ "$rc9" -eq "$DISPLAY_RC_SKIP" ] || exit 1
    [ "$(tri_state 0 1)" = 3 ] || exit 1
  )

  # 反例（L0 设备实测回归，2026-12-04）：ctl_status else 分支必须把 timeout 放在
  # 外部命令那一侧（timeout 不能 exec shell 函数 as_user）。PATH 注入假 droidloomctl
  # 真跑 else 分支：修复后即刻绿；改回旧写法 ⇒ 红。
  run_case_timeout_external() (
    td=$(mktemp -d)
    trap 'rm -rf "$td"' EXIT
    printf '#!/bin/sh\necho "Android is ready"\n' > "$td/droidloomctl"
    chmod +x "$td/droidloomctl"
    DROIDLOOMCTL_BIN=''
    PATH="$td:$PATH"
    export PATH SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1" CTL_TIMEOUT_S=5
    ctl_ready || exit 1
  )

  total=0
  okcnt=0
  for c in never_ready helper_runuser display_skip display_pass tristate ready_ctl timeout_external base_imgs; do
    total=$((total + 1))
    if "run_case_$c"; then
      okcnt=$((okcnt + 1))
      log "selftest [$c]: PASS"
    else
      log "selftest [$c]: FAIL"
    fi
  done
  log "== selftest $okcnt/$total PASS =="
  [ "$okcnt" -eq "$total" ]
}

MODE=dry-run
[ $# -le 1 ] || usage
case "${1:---dry-run}" in
  --dry-run) MODE=dry-run ;;
  --apply) MODE=apply ;;
  --rollback) MODE=rollback ;;
  --check) MODE=check ;;
  --selftest) MODE=selftest ;;
  *) usage ;;
esac

case "$MODE" in
  selftest)
    set +e
    selftest
    rc=$?
    set -e
    exit "$rc"
    ;;
  check)
    log "CHECK：只跑判据（未改动系统）；TAKE_VENDOR=$TAKE_VENDOR"
    set +e
    check_all
    crc=$?
    set -e
    [ "$crc" -eq 3 ] && log "有 SKIP（判据工具不可用/无本变体备份），人工确认；无 FAIL"
    exit "$crc"
    ;;
  rollback)
    rollback
    ;;
  apply)
    [ "$(id -u)" = 0 ] || die "需 root"
    [ "$TAKE_VENDOR" = 58 ] || [ "$TAKE_VENDOR" = keep ] || die "TAKE_VENDOR 只接受 58 或 keep（现值 $TAKE_VENDOR）"
    [ -d "$PKG_DIR/host-bins" ] || die "缺 $PKG_DIR/host-bins/"
    stop_all
    ts=$(date +%Y%m%d-%H%M%S)
    backup_all "$BACKUP_ROOT/droidloom-vendor-only-backup-58-$ts"
    install_new
    start_all
    crc=0
    check_all || crc=$?
    if [ "$crc" -eq 1 ]; then
      log "判据失败 -> 自动回滚"
      rollback
      die "vendor-only 变体失败已回滚"
    fi
    [ "$crc" -eq 3 ] && log "完成但判据有 SKIP（判据工具不可用/无备份），人工确认"
    log "vendor-only 变体成功（TAKE_VENDOR=$TAKE_VENDOR）；备份保留在 $BACKUP"
    ;;
  *)
    log "DRY-RUN（vendor-only 变体）：将执行以下步骤（未改动系统）；TAKE_VENDOR=$TAKE_VENDOR"
    log " 1. systemctl --user stop $USER_SVC"
    log " 2. systemctl stop $SYS_SVC"
    log " 3. 备份 $LIB/{runtime,images,droidloom-package-helper} $SHARE/package.json + 8 宿主件 -> $BACKUP_ROOT/droidloom-vendor-only-backup-58-<ts>/（前缀与整包脚本 droidloom-backup-58-* 不重叠）"
    log " 4. rm -rf $LIB/runtime 并 cp -a $PKG_DIR/runtime/usr/lib/droidloom/. 到位 + package.json"
    if [ "$TAKE_VENDOR" = 58 ]; then
      log " 5. TAKE_VENDOR=58：install 58 的 $IMAGES_SUBDIR/vendor.raw.img（仅此一件 image；system/product/system_ext.img 保留 base-49 现役件不动）"
    else
      log " 5. TAKE_VENDOR=keep：不碰 $IMAGES_SUBDIR/vendor.raw.img（只换 runtime 对照）"
    fi
    log " 6. install 58 官方 /usr/bin 全量 + 3 个带 local 提交的宿主件（$PKG_DIR/host-bins/）+ helper 双路径"
    log " 7. start $SYS_SVC + $USER_SVC，轮询 ctl_ready（单次调用套 timeout ${CTL_TIMEOUT_S}s；连续 6 次非 ready 判失败；窗口 READY_TIMEOUT_S=${READY_TIMEOUT_S}s / 间隔 READY_POLL_S=${READY_POLL_S}s）"
    log " 8. 九判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=$RELEASE / wayland 进程 / 显示拓扑 wlr-randr--json 或 wayland-info（不可用=SKIP）/ helper runuser 在位 / 本变体专属：system-product-system_ext.img sha256 与备份一致=只换了 vendor）；三态 rc：0=PASS 3=SKIP 1=FAIL；rc=1 才自动回滚"
    log "物料检查："
    for d in runtime host-bins; do
      if [ -d "$PKG_DIR/$d" ]; then log "  $PKG_DIR/$d: OK"; else log "  $PKG_DIR/$d: 缺（dry-run 不阻塞；--apply 会 die）"; fi
    done
    if [ "$TAKE_VENDOR" = 58 ]; then
      v="$PKG_DIR/image/usr/lib/droidloom/images/images/vendor.raw.img"
      if [ -f "$v" ]; then log "  $v: OK"; else log "  $v: 缺（TAKE_VENDOR=58 时 --apply 会 die；TAKE_VENDOR=keep 可不备 image 包）"; fi
    fi
    if [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ]; then
      if check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper"; then
        log "  helper（58 官方）: OK（/usr/sbin/runuser 命中）"
      else log "  helper（58 官方）: FAIL（不含 /usr/sbin/runuser，禁止 --apply）"; fi
    else log "  helper（58 官方）: 缺（--apply 会 die）"; fi
    ;;
esac
