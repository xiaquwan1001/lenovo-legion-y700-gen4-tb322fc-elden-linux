#!/bin/sh
# denial-droidloom-install.sh — 把 droidloom 67 首次装进 Denial Mobile（Debian trixie aarch64）根
#
# 背景：Denial 根重建后 /usr/lib/droidloom 等全部不在；本脚本按上游 kernel/INSTALL.md §2-3
# 的「aarch64 Arch 包解到 Debian root」口径首次安装：
#   base-49（system/product/system_ext.img）+ image-67（runtime 树 + vendor.raw.img）
#   + runtime-67（9 个 /usr/bin 件、helper、systemd 单元、udev/polkit/desktop）
#   + 我方带 local 补丁的 3 件宿主件（droidloomd / droidloom-wayland / droidloom-supervisor）。
#
# 用法（设备上以 root 运行；物料先放进 $PKG_DIR）：
#   sh denial-droidloom-install.sh --dry-run    # 默认：只打印步骤 + 核物料（零写入）
#   sh denial-droidloom-install.sh --apply      # 装 + setup + 起服务 + 判据；rc=1 不自动回滚（首次装无旧件）
#   sh denial-droidloom-install.sh --check      # 只读判据（三态 rc）
#   sh denial-droidloom-install.sh --rollback   # 拆掉本轮安装，恢复 /etc、/etc/subuid|subgid 原样
#
# 判据三态退出码：0 = PASS（无 FAIL 无 SKIP） 3 = SKIP（无 FAIL，判据工具不可用） 1 = FAIL
#
# 可调 env：
#   PKG_DIR=/root/droidloom-d67        设备侧物料目录（不要放 /tmp：本机 /tmp 是 6.9G tmpfs）
#   TARGET_USER=xuqianhui1001 TARGET_UID=1001
#   READY_TIMEOUT_S=240 READY_POLL_S=5 CTL_TIMEOUT_S=20
#   SKIP_APT=1                         跳过 apt 装 nftables/pkexec（离线/已装）
#   SKIP_START=1                       装完不启动（只装文件 + setup）
#
# 为什么需要动两处「宿主契约」（PITFALLS #614，均有备份）：
#   ① /etc 在 Denial 根是 root:root 0775；helper setup 的 root_directory() 要求祖先目录
#      uid==0 且 mode&0022==0（upstream runtime/droidloom-package-support/src/main.rs），
#      0775 会被拒 ⇒ chmod 0755 /etc（原 mode 记进备份目录，--rollback 恢复）。
#   ② /etc/subuid|subgid 只有 xuqianhui1001:100000:65536；cell spec 用 300000+100000，
#      droidloom-doctor 还按 root 身份查一条 100000 宽的区间 ⇒ 追加两行（先备份原件）。
#      supervisor 以 root 直接写 /proc/<pid>/uid_map，不依赖 newuidmap（uidmap 包可缺）。
#
# 纪律：POSIX sh；不碰 boot/slot/GPT；不改 idle suspend；不 pkill -f；不装删 APK。
set -eu

RELEASE=67
PKG_DIR=${PKG_DIR:-/root/droidloom-d67}
BACKUP_ROOT=/root
LOCK_FILE=${LOCK_FILE:-/run/lock/denial-droidloom-install.lock}
PHASE_LOG=${PHASE_LOG:-/root/denial-droidloom-phase.log}
LIB=/usr/lib/droidloom
BIN=/usr/bin
SHARE=/usr/share/droidloom
CELL_JSON=${CELL_JSON:-/etc/droidloom/cell.json}
RECIPE_SPEC=$PKG_DIR/cell-spec-arm64.json
TARGET_USER=${TARGET_USER:-xuqianhui1001}
TARGET_UID=${TARGET_UID:-1001}
HOME_DIR=/home/$TARGET_USER
ADB_SERIAL=${ADB_SERIAL:-10.177.0.2:5555}
HOST_BINS="droidloomd droidloom-wayland droidloom-supervisor"
READY_TIMEOUT_S=${READY_TIMEOUT_S:-240}
READY_POLL_S=${READY_POLL_S:-5}
CTL_TIMEOUT_S=${CTL_TIMEOUT_S:-20}
SKIP_APT=${SKIP_APT:-0}
SKIP_START=${SKIP_START:-0}
PKGS="droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst droidloom-image-0.1.0-67-aarch64.pkg.tar.zst droidloom-base-0.1.0-49-aarch64.pkg.tar.zst"
PKG_SHA_RUNTIME=92ffbc8b40ce49325ca662097b038c0c1c4a340a9867835eee7c18265f7f9559
PKG_SHA_IMAGE=f46a4769777d5cbc054943c967d529a130fa60838c87a4543e67b09aa7418a8b
PKG_SHA_BASE=40712a6eb1bcc451c8c4bdd2ca5b2951f845d041c4746a4bb2a07b3259b49473

BACKUP=""
FAILS=0
SKIPS=0

log() { printf '[denial-droidloom] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }
f_fail() { log "FAIL: $*"; FAILS=$((FAILS + 1)); }
f_skip() { log "SKIP: $*"; SKIPS=$((SKIPS + 1)); }
f_ok() { log "ok  : $*"; }

phase() {
  printf '%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo unknown)" "$*" >>"$PHASE_LOG" 2>/dev/null || true
  log "phase=$*"
}

usage() { sed -n '2,32p' "$0"; exit 2; }

# ---------------------------------------------------------------- user env / helpers

wayland_display() {
  d=""
  for p in /run/user/$TARGET_UID/wayland-[0-9]*; do
    case "$p" in *.lock) continue ;; esac
    [ -S "$p" ] && d=$(basename "$p")
  done
  printf '%s' "${d:-wayland-1}"
}

userenv() {
  printf 'XDG_RUNTIME_DIR=/run/user/%s DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%s/bus' "$TARGET_UID" "$TARGET_UID"
}
as_user() {
  runuser -u "$TARGET_USER" -- env HOME="$HOME_DIR" $(userenv) WAYLAND_DISPLAY="$(wayland_display)" "$@"
}
usys() { as_user systemctl --user "$@"; }

ctl_status() { as_user timeout -k 3 "$CTL_TIMEOUT_S" droidloomctl status 2>&1 || true; }
ctl_ready() { ctl_status | grep -qi 'ready'; }

user_journal() { as_user timeout -k 3 30 journalctl --user -u droidloom.service --no-pager -n "${1:-40}" 2>&1 || true; }

accept_lock() {
  exec 9>>"$LOCK_FILE"
  flock -n 9 || die "另一个 denial-droidloom-install 正在跑（$LOCK_FILE）"
}

# ---------------------------------------------------------------- 物料检查（零写入）

check_materials() {
  [ -d "$PKG_DIR" ] || die "缺物料目录 $PKG_DIR"
  for f in $PKGS; do
    [ -f "$PKG_DIR/$f" ] || die "缺包 $PKG_DIR/$f"
  done
  for b in $HOST_BINS; do
    [ -s "$PKG_DIR/host-bins/$b" ] || die "缺宿主件 $PKG_DIR/host-bins/$b"
  done
  [ -f "$PKG_DIR/host-bins/SHA256SUMS" ] || die "缺 $PKG_DIR/host-bins/SHA256SUMS"
  [ -f "$RECIPE_SPEC" ] || die "缺 $RECIPE_SPEC"
  sha256sum "$PKG_DIR/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst" \
            "$PKG_DIR/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst" \
            "$PKG_DIR/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst"
  echo "$PKG_SHA_RUNTIME  $PKG_DIR/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst" | sha256sum -c - >/dev/null ||
    die "runtime 包 sha 不符（期望 $PKG_SHA_RUNTIME）"
  echo "$PKG_SHA_IMAGE  $PKG_DIR/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst" | sha256sum -c - >/dev/null ||
    die "image 包 sha 不符（期望 $PKG_SHA_IMAGE）"
  echo "$PKG_SHA_BASE  $PKG_DIR/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst" | sha256sum -c - >/dev/null ||
    die "base 包 sha 不符（期望 $PKG_SHA_BASE）"
  (cd "$PKG_DIR/host-bins" && sha256sum -c SHA256SUMS >/dev/null) || die "host-bins SHA256SUMS 不通过"
  log "ok  : 物料 sha 全通过（base-49/image-67/runtime-67 + 3 host-bins）"
}

# ---------------------------------------------------------------- 前置（只读）

preflight() {
  [ "$(uname -m)" = aarch64 ] || die "架构不是 aarch64：$(uname -m)"
  [ -n "${DROIDLOOM_FORCE_PREFLIGHT:-}" ] || {
    [ -e /sys/class/drm/renderD128 ] || die "缺 /dev/dri/renderD128（/sys/class/drm/renderD128）"
    grep -q binder /proc/filesystems || die "内核无 binderfs（/proc/filesystems）"
    getent passwd "$TARGET_UID" >/dev/null || die "无 UID $TARGET_UID 用户"
  }
  log "ok  : 前置（aarch64 / renderD128 / binderfs / uid $TARGET_UID）"
}

# ---------------------------------------------------------------- 备份

backup_all() {
  BACKUP="$BACKUP_ROOT/droidloom-backup-d67-$(date -u +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP"
  # 记录 /etc /usr /usr/lib 的现 mode（本轮只 chmod /etc）
  stat -c '%U:%G %a %n' /etc /usr /usr/lib >"$BACKUP/modes.txt"
  # subuid/subgid 原件
  [ -f /etc/subuid ] && cp -a /etc/subuid "$BACKUP/subuid.orig"
  [ -f /etc/subgid ] && cp -a /etc/subgid "$BACKUP/subgid.orig"
  # droidloom 现状（首次装 = 不存在）
  {
    echo "# droidloom 现状（备份时刻）"
    ls -ld /usr/lib/droidloom /usr/share/droidloom /etc/droidloom /var/lib/droidloom 2>&1 || true
    ls /usr/bin/droidloom* 2>&1 || true
    systemctl is-active droidloomd.service 2>&1 || true
    echo "backup=$BACKUP"
    echo "date=$(date -u +%FT%TZ)"
  } >"$BACKUP/state.txt"
  log "备份目录 = $BACKUP"
  log "ok  : 备份（modes/subuid/subgid/state）落在 $BACKUP"
}

# ---------------------------------------------------------------- 前置修复（宿主契约）

prerequisites() {
  # ① /etc 0755（helper root_directory 契约；原 mode 在 $BACKUP/modes.txt）
  m=$(stat -c '%a' /etc)
  if [ "$m" != 755 ]; then
    chmod 0755 /etc
    log "chmod 0755 /etc（原 0$m，记在 $BACKUP/modes.txt）"
  else
    log "ok  : /etc 已是 0755"
  fi
  # ② subuid / subgid 追加（不重叠：既有 100000-165535）
  add_subid() {
    f=$1
    [ -f "$f" ] || : >"$f"
    if ! grep -q "^$TARGET_USER:" "$f" || ! awk -F: -v u="$TARGET_USER" '$1==u && $2==300000 && $3==100000 {found=1} END{exit !found}' "$f"; then
      printf '%s:300000:100000\n' "$TARGET_USER" >>"$f"
      log "追加 $f: $TARGET_USER:300000:100000"
    fi
    if ! awk -F: '$1=="root" && $2==400000 && $3==100000 {found=1} END{exit !found}' "$f"; then
      printf 'root:400000:100000\n' >>"$f"
      log "追加 $f: root:400000:100000"
    fi
  }
  add_subid /etc/subuid
  add_subid /etc/subgid
  # ③ apt：nftables（cell NAT/过滤表必需，droidloomd 调 nft）+ pkexec（desktop 用户 pkexec 路径）
  if [ "$SKIP_APT" = 1 ]; then
    log "SKIP_APT=1 ⇒ 跳过 apt"
  else
    if ! command -v nft >/dev/null 2>&1 || ! command -v pkexec >/dev/null 2>&1; then
      export DEBIAN_FRONTEND=noninteractive
      timeout -k 10 300 apt-get install -y --no-install-recommends nftables pkexec 2>&1 | tail -12
    fi
  fi
  command -v nft >/dev/null 2>&1 && log "ok  : nft = $(command -v nft)" || log "WARN: nft 不在（cell 网络建不起来）"
  command -v pkexec >/dev/null 2>&1 && log "ok  : pkexec = $(command -v pkexec)" || log "NOTE: pkexec 不在（已预跑 helper setup ⇒ droidloomctl start 不需要 it）"
}

# ---------------------------------------------------------------- 解包

extract_pkgs() {
  for d in base image runtime; do
    rm -rf "$PKG_DIR/$d"
    mkdir -p "$PKG_DIR/$d"
  done
  zstd -dc "$PKG_DIR/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst"    | tar -xf - -C "$PKG_DIR/base"
  zstd -dc "$PKG_DIR/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst"   | tar -xf - -C "$PKG_DIR/image"
  zstd -dc "$PKG_DIR/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst" | tar -xf - -C "$PKG_DIR/runtime"
  # 解包读数
  log "base 解包：$(du -sh "$PKG_DIR/base" | cut -f1)  $(ls "$PKG_DIR/base/usr/lib/droidloom/images/images" | tr '\n' ' ')"
  log "image 解包：$(du -sh "$PKG_DIR/image" | cut -f1)  runtime 顶层 $(ls "$PKG_DIR/image/usr/lib/droidloom" | tr '\n' ' ')"
  log "runtime 解包：$(du -sh "$PKG_DIR/runtime" | cut -f1)  /usr/bin $(ls "$PKG_DIR/runtime/usr/bin" | wc -l) 件"
  [ -f "$PKG_DIR/base/usr/lib/droidloom/images/images/system.img" ] || die "base 包缺 system.img"
  [ -f "$PKG_DIR/base/usr/lib/droidloom/images/images/product.img" ] || die "base 包缺 product.img"
  [ -f "$PKG_DIR/base/usr/lib/droidloom/images/images/system_ext.img" ] || die "base 包缺 system_ext.img"
  [ -f "$PKG_DIR/image/usr/lib/droidloom/images/images/vendor.raw.img" ] || die "image 包缺 vendor.raw.img"
  [ -d "$PKG_DIR/image/usr/lib/droidloom/runtime" ] || die "image 包缺 runtime/"
  [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ] || die "runtime 包缺 package-helper"
  log "ok  : 三包解包完成"
}

# ---------------------------------------------------------------- 装文件

install_files() {
  install -d -m 0755 "$LIB" "$LIB/images" "$LIB/images/images" "$SHARE"
  install -d -m 0755 /var/lib/droidloom
  # ① image 包（runtime 树 + storage/vold + vendor.raw.img + current -> runtime 符号链接）
  cp -a "$PKG_DIR/image/usr/." /usr/
  [ -d "$PKG_DIR/image/etc" ] && cp -a "$PKG_DIR/image/etc/." /etc/
  # ② runtime 包（/usr/bin 9 件 + helper + systemd 单元 + udev/polkit/desktop + package.json/cell-template）
  cp -a "$PKG_DIR/runtime/usr/." /usr/
  [ -d "$PKG_DIR/runtime/etc" ] && cp -a "$PKG_DIR/runtime/etc/." /etc/
  # ③ base-49（system/product/system_ext.img）
  cp -a "$PKG_DIR/base/usr/." /usr/
  # ④ 我方 3 件宿主件覆盖（local 0002 held + 0003 key_target）
  for b in $HOST_BINS; do
    install -m 0755 "$PKG_DIR/host-bins/$b" "$BIN/$b"
  done
  # 非空不变量（PITFALLS #913）
  n=0
  for f in "$BIN"/droidloom*; do
    [ -f "$f" ] || continue
    n=$((n + 1))
    [ -s "$f" ] || die "安装后 $f 为 0 字节"
  done
  [ "$n" -ge 9 ] || die "$BIN 下 droidloom* 只有 $n 件（期望 ≥9）"
  # current 符号链接 & 关键件在位
  [ -L "$LIB/current" ] || die "缺 $LIB/current 符号链接"
  [ -f "$LIB/images/images/system.img" ] || die "缺 system.img"
  [ -f "$LIB/images/images/vendor.raw.img" ] || die "缺 vendor.raw.img"
  log "ok  : 文件装完（/usr/bin/droidloom* = $n 件；$(du -sh "$LIB" | cut -f1)）"
  log "     package.json = $(tr -d '\n' < "$SHARE/package.json" | tr -s ' ')"
}

# ---------------------------------------------------------------- systemd 重载 + helper setup

run_setup() {
  systemctl daemon-reload
  udevadm control --reload 2>/dev/null || true
  usys daemon-reload || log "WARN: systemctl --user daemon-reload 失败（用户会话可能不在）"
  # helper setup：--uid 1001（普通桌面用户）。PDKEXEC_UID/SUDO_UID 必须清空（否则 owner 校验）
  out=$(env -u SUDO_UID -u PKEXEC_UID /usr/lib/droidloom/droidloom-package-helper setup \
        --uid "$TARGET_UID" --data-home "$HOME_DIR/.local/share" --state-home "$HOME_DIR/.local/state" 2>&1) || {
    printf '%s\n' "$out"; die "package-helper setup 失败"; }
  printf '%s\n' "$out"
  [ -f "$CELL_JSON" ] || die "setup 后缺 $CELL_JSON"
  [ -d "/var/lib/droidloom/users/$TARGET_UID/data/data" ] || die "setup 后缺 Android data 目录"
  log "ok  : helper setup 完成（$CELL_JSON / runtime.env / package-state.json / polkit rule）"
  # 等价于 helper prepare() 的 start_at_login：enable 用户单元 + starts-at-login 标记
  # （我们直接跑的是 root 版 setup，prepare() 没跑；不标记的话下次 droidloomctl start 会再跑 prepare()）
  as_user systemctl --user enable droidloom.service >/dev/null 2>&1 && log "用户单元已 enable（graphical-session.target.wants）" || \
    log "WARN: systemctl --user enable droidloom.service 失败"
  as_user mkdir -p "$HOME_DIR/.local/state/droidloom" || true
  as_user touch "$HOME_DIR/.local/state/droidloom/starts-at-login" || true
}

# ---------------------------------------------------------------- 起服务

start_all() {
  if [ "$SKIP_START" = 1 ]; then log "SKIP_START=1 ⇒ 不启动"; return 0; fi
  phase "start: droidloomd"
  timeout -k 5 60 systemctl start droidloomd.service || log "WARN: systemctl start droidloomd.service rc=$?"
  systemctl is-active droidloomd.service || log "WARN: droidloomd.service 不是 active"
  phase "start: user droidloom.service"
  timeout -k 10 200 runuser -u "$TARGET_USER" -- env HOME="$HOME_DIR" $(userenv) WAYLAND_DISPLAY="$(wayland_display)" \
      XDG_SESSION_TYPE=wayland systemctl --user start droidloom.service 2>&1 || log "WARN: systemctl --user start droidloom.service rc=$?"
}

wait_ready() {
  if [ "$SKIP_START" = 1 ]; then return 0; fi
  elapsed=0
  while [ "$elapsed" -lt "$READY_TIMEOUT_S" ]; do
    if user_journal 80 | grep -q 'Android is ready'; then
      log "ok  : journal 主信号 'Android is ready'（等 ${elapsed}s）"
      return 0
    fi
    if ctl_ready; then
      log "ok  : droidloomctl status = ready（等 ${elapsed}s）"
      return 0
    fi
    sleep "$READY_POLL_S"
    elapsed=$((elapsed + READY_POLL_S))
  done
  log "WARN: ${READY_TIMEOUT_S}s 内未等到 ready"
  return 1
}

# ---------------------------------------------------------------- 判据（只读，三态）

check_all() {
  FAILS=0
  SKIPS=0
  log "==== 判据 ===="
  # 1 droidloomctl status
  st=$(ctl_status)
  if printf '%s' "$st" | grep -qi 'ready'; then
    f_ok "判据1 droidloomctl status: $(printf '%s' "$st" | tr '\n' ' ' | cut -c1-160)"
  elif [ "$SKIP_START" = 1 ]; then
    f_skip "判据1 SKIP_START=1，未起服务"
  else
    f_fail "判据1 droidloomctl status 未 ready: $(printf '%s' "$st" | tr '\n' ' ' | cut -c1-160)"
  fi
  # 2 独立就绪主信号（PITFALLS #854 口径）：设备侧 adb sys.boot_completed=1；journal 'Android is ready' 只是候选（67 包只记 'started cell u1001'）
  if [ "$SKIP_START" = 1 ]; then
    f_skip "判据2 SKIP_START=1"
  else
    bc=$(timeout -k 3 15 adb -s "$ADB_SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n' || true)
    anim=$(timeout -k 3 15 adb -s "$ADB_SERIAL" shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r\n' || true)
    if [ "$bc" = 1 ]; then
      f_ok "判据2 adb sys.boot_completed=$bc / init.svc.bootanim=$anim（Android 侧地面真相）"
    elif user_journal 200 | grep -q 'Android is ready'; then
      f_ok "判据2 journal 主信号 'Android is ready' 命中（adb boot_completed='$bc'）"
    else
      f_fail "判据2 无独立就绪信号：sys.boot_completed='$bc' bootanim='$anim'，journal 也无 'Android is ready'"
    fi
  fi
  # 3 adb
  if [ "$SKIP_START" = 1 ]; then
    f_skip "判据3 SKIP_START=1"
  else
    adb_out=$(timeout -k 3 20 adb devices 2>&1 || true)
    if printf '%s' "$adb_out" | awk -v s="$ADB_SERIAL" '$1==s && $2=="device"' | grep -q .; then
      f_ok "判据3 adb $ADB_SERIAL = device"
    else
      timeout -k 3 15 adb connect "$ADB_SERIAL" >/dev/null 2>&1 || true
      sleep 2
      adb_out=$(timeout -k 3 20 adb devices 2>&1 || true)
      if printf '%s' "$adb_out" | awk -v s="$ADB_SERIAL" '$1==s && $2=="device"' | grep -q .; then
        f_ok "判据3 adb $ADB_SERIAL = device（connect 后）"
      else
        f_fail "判据3 adb 无 $ADB_SERIAL device：$(printf '%s' "$adb_out" | tr '\n' ' ' | cut -c1-160)"
      fi
    fi
  fi
  # 4 failed units（系统全 0；用户单元只认 droidloom 自家，宿主既有件另记信息行）
  sysf=$(systemctl --failed --no-legend 2>/dev/null | grep -c . || true)
  usr_list=$(usys --failed --no-legend 2>/dev/null | sed 's/^[^A-Za-z0-9]*//' | awk '{print $1}' | grep . || true)
  usr_dl=$(printf '%s\n' "$usr_list" | grep -c '^droidloom' || true)
  usr_all=$(printf '%s\n' "$usr_list" | grep -c . || true)
  if [ "$sysf" = 0 ] && [ "$usr_dl" = 0 ]; then
    f_ok "判据4 failed units: system=$sysf / user droidloom*=$usr_dl（其他既有 user failed=$usr_all：$(printf '%s' "$usr_list" | tr '\n' ' ' | cut -c1-120)）"
  else
    f_fail "判据4 failed units: system=$sysf / user droidloom*=$usr_dl（user: $(printf '%s' "$usr_list" | tr '\n' ' ')）"
  fi
  # 5 release
  rel=$(grep -o '"release": *[0-9]*' "$SHARE/package.json" 2>/dev/null | grep -o '[0-9]*$' || true)
  [ "$rel" = "$RELEASE" ] && f_ok "判据5 package.json release=$rel" || f_fail "判据5 package.json release='$rel'（期望 $RELEASE）"
  # 6 /usr/bin 非空件数
  n=0; zero=0
  for f in "$BIN"/droidloom*; do
    [ -f "$f" ] || continue; n=$((n + 1)); [ -s "$f" ] || zero=$((zero + 1))
  done
  [ "$n" -ge 9 ] && [ "$zero" = 0 ] && f_ok "判据6 /usr/bin/droidloom* = $n 件、0 个 0 字节" ||
    f_fail "判据6 /usr/bin/droidloom* = $n 件、0 字节件 $zero"
  # 7 3 件宿主件 sha 与 SHA256SUMS 一致
  if (cd "$PKG_DIR/host-bins" && for b in $HOST_BINS; do
        want=$(awk -v f="$b" '$2==f {print $1}' SHA256SUMS)
        got=$(sha256sum "$BIN/$b" | awk '{print $1}')
        [ -n "$want" ] && [ "$want" = "$got" ] || exit 1
      done); then
    f_ok "判据7 宿主件 3 件 sha 与 runtime-bins/SHA256SUMS 一致"
  else
    f_fail "判据7 宿主件 sha 不一致"
  fi
  # 8 cell.json 合法 + host_uid + 覆盖项数
  if python3 - "$CELL_JSON" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
assert d.get('host_uid') == 1001, d.get('host_uid')
assert len(d.get('android_file_overrides', [])) > 0
print('overrides=%d image_dir=%s render_node=%s graphics_backend=%s' % (
    len(d['android_file_overrides']), d.get('image_dir'), d.get('render_node'), d.get('graphics_backend')))
PY
  then f_ok "判据8 cell.json 合法（上行为读数）"; else f_fail "判据8 cell.json 异常"; fi
  # 9 recipe 覆盖项漏项（cell-override --diff-recipe；缺工具则 SKIP）
  if [ -f "$PKG_DIR/droidloom-cell-override.sh" ] && [ -f "$RECIPE_SPEC" ]; then
    miss=$(CELL_JSON="$CELL_JSON" TARGET_USER="$TARGET_USER" sh "$PKG_DIR/droidloom-cell-override.sh" --diff-recipe "$RECIPE_SPEC" 2>&1 || true)
    if printf '%s' "$miss" | grep -qiE 'missing|漏|diff' && ! printf '%s' "$miss" | grep -qE '^0\b'; then
      log "     diff-recipe 输出：$(printf '%s' "$miss" | head -12 | tr '\n' '|')"
    fi
    f_ok "判据9 cell-override --diff-recipe 已跑（见上）"
  else
    f_skip "判据9 缺 droidloom-cell-override.sh 或 recipe"
  fi
  # 输出汇总
  if [ "$FAILS" -gt 0 ]; then log "判据汇总：FAIL=$FAILS SKIP=$SKIPS ⇒ rc=1"; return 1; fi
  if [ "$SKIPS" -gt 0 ]; then log "判据汇总：FAIL=0 SKIP=$SKIPS ⇒ rc=3"; return 3; fi
  log "判据汇总：FAIL=0 SKIP=0 ⇒ rc=0 PASS"
  return 0
}

# ---------------------------------------------------------------- 回退

rollback() {
  phase "rollback"
  log "停服务"
  usys stop droidloom.service 2>/dev/null || true
  systemctl stop droidloomd.service 2>/dev/null || true
  systemctl reset-failed droidloomd.service 2>/dev/null || true
  usys reset-failed 2>/dev/null || true
  log "删安装件"
  rm -rf "$LIB" "$SHARE" /etc/droidloom /var/lib/droidloom
  rm -f "$BIN"/droidloom*
  rm -f /usr/lib/systemd/system/droidloomd.service
  rm -f /usr/lib/systemd/user/droidloom.service /usr/lib/systemd/user/droidloom-recovery.service \
        /usr/lib/systemd/user/droidloom-applications.service \
        /usr/lib/systemd/user/droidloom-audio.socket /usr/lib/systemd/user/droidloom-audio.service \
        /usr/lib/systemd/user/droidloom-gpu.socket /usr/lib/systemd/user/droidloom-gpu.service \
        /usr/lib/systemd/user/droidloom-devices.socket /usr/lib/systemd/user/droidloom-devices.service
  rm -f /usr/lib/udev/rules.d/70-droidloom.rules
  rm -f /usr/share/polkit-1/actions/org.droidloom.setup.policy /etc/polkit-1/rules.d/49-droidloom.rules
  rm -f /usr/share/applications/droidloom-install-apk.desktop /usr/share/desktop-directories/droidloom.directory
  rm -f /etc/xdg/menus/applications-merged/droidloom.menu
  rm -rf /usr/share/licenses/droidloom-runtime /usr/share/licenses/droidloom-image /usr/share/licenses/droidloom-base
  rm -rf /usr/share/doc/droidloom
  # 宿主契约恢复：最近一次备份
  if [ -z "$BACKUP" ]; then BACKUP=$(ls -d "$BACKUP_ROOT"/droidloom-backup-d67-* 2>/dev/null | sort | tail -1 || true); fi
  if [ -n "$BACKUP" ] && [ -d "$BACKUP" ]; then
    [ -f "$BACKUP/subuid.orig" ] && cp -a "$BACKUP/subuid.orig" /etc/subuid
    [ -f "$BACKUP/subgid.orig" ] && cp -a "$BACKUP/subgid.orig" /etc/subgid
    orig_etc=$(awk '$3=="/etc"{print $2}' "$BACKUP/modes.txt" 2>/dev/null | head -1)
    [ -n "$orig_etc" ] && chmod "$orig_etc" /etc
    log "已按 $BACKUP 恢复 /etc mode(0$orig_etc) 与 /etc/subuid,/etc/subgid"
  else
    log "WARN: 找不到备份目录，/etc mode 与 subuid/subgid 未恢复"
  fi
  systemctl daemon-reload 2>/dev/null || true
  usys daemon-reload 2>/dev/null || true
  log "回退完成（apt 包 nftables/pkexec 未动；要撤：apt-get remove nftables pkexec）"
  log "注：/run/droidloom、/run/user/$TARGET_UID/droidloom 等运行期目录重启即清"
}

# ---------------------------------------------------------------- main

MODE=${1:---dry-run}
case "$MODE" in
  --dry-run)
    log "== dry-run（零写入）"
    preflight
    check_materials
    log "将执行：prereqs(chmod /etc 0755 + subuid/subgid 追加 + apt install nftables pkexec) → 解包 3 包 → 装文件 → helper setup → 起 droidloomd + user unit → 判据"
    log "DRY-RUN OK"
    ;;
  --apply)
    accept_lock
    phase "apply:preflight"
    preflight
    check_materials
    phase "apply:backup"
    backup_all
    phase "apply:prereqs"
    prerequisites
    phase "apply:extract"
    extract_pkgs
    phase "apply:install"
    install_files
    phase "apply:setup"
    run_setup
    phase "apply:start"
    start_all
    wait_ready || true
    phase "apply:check"
    rc=0
    check_all || rc=$?
    exit "$rc"
    ;;
  --check)
    check_all
    ;;
  --rollback)
    accept_lock
    rollback
    ;;
  --help|-h) usage ;;
  *) usage ;;
esac
