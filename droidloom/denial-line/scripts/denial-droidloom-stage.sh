#!/bin/bash
# denial-droidloom-stage.sh — 宿主侧驱动：把 droidloom 67 物料下发到 Denial 根并（可选）跑安装
# 用法（整笔建议在 device-lock 内）：
#   device/scripts/device-lock.sh -w 900 bash droidloom/denial-line/scripts/denial-droidloom-stage.sh stage     # 只下发 + 核 sha + dry-run
#   device/scripts/device-lock.sh -w 1800 bash droidloom/denial-line/scripts/denial-droidloom-stage.sh apply    # stage + apply
#   device/scripts/device-lock.sh -w 600 bash droidloom/denial-line/scripts/denial-droidloom-stage.sh check     # 只读判据
#   device/scripts/device-lock.sh -w 600 bash droidloom/denial-line/scripts/denial-droidloom-stage.sh rollback  # 回退
# env：TAB 目标；PKG 设备侧物料目录（默认 /root/droidloom-d67，非 /tmp：本机 /tmp 是 6.9G tmpfs）
set -u
TAB=${TAB:-root@192.168.7.1}
R=${R:-out/denial-droidloom-20261218}
PKG=${PKG:-/root/droidloom-d67}
DL=${DL:-out/droidloom-67/dl}
BINS=${BINS:-out/droidloom-67/runtime-bins}
BASE_PKG=${BASE_PKG:-$HOME/下载/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst}
mkdir -p "$R"

say() { printf '\n===== %s (%s) =====\n' "$*" "$(date -u +%FT%TZ)"; }
ssh_() { timeout -k 5 600 ssh -o ConnectTimeout=10 "$TAB" "$@" 2>&1; }

MODE=${1:-stage}

if [ "$MODE" = check ]; then
  say "check（只读判据）" | tee -a "$R/07-check.txt"
  ssh_ "cd $PKG && PKG_DIR=$PKG sh $PKG/denial-droidloom-install.sh --check" | tee -a "$R/07-check.txt"
  rc=${PIPESTATUS[0]}
  echo "CHECK_RC=$rc" | tee -a "$R/07-check.txt"
  exit "$rc"
fi

if [ "$MODE" = rollback ]; then
  say "rollback" | tee -a "$R/09-rollback.txt"
  ssh_ "cd $PKG && PKG_DIR=$PKG sh $PKG/denial-droidloom-install.sh --rollback" | tee -a "$R/09-rollback.txt"
  rc=${PIPESTATUS[0]}
  echo "ROLLBACK_RC=$rc" | tee -a "$R/09-rollback.txt"
  ssh_ "systemctl --failed --no-legend | wc -l; ls -ld /usr/lib/droidloom /etc/droidloom /var/lib/droidloom 2>&1; ls /usr/bin/droidloom* 2>&1; stat -c '%a %n' /etc; cat /etc/subuid /etc/subgid" | tee -a "$R/09-rollback.txt"
  exit "$rc"
fi

say "1. 建物料目录 + 下发（$PKG）" | tee -a "$R/03-stage.txt"
if [ "${SKIP_STAGE:-0}" = 1 ]; then
  echo "SKIP_STAGE=1 ⇒ 跳过下发" | tee -a "$R/03-stage.txt"
else
  ssh_ "install -d -m 700 $PKG $PKG/host-bins"
  for f in "$DL/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst" "$DL/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst" "$BASE_PKG"; do
    b=$(basename "$f")
    t0=$(date +%s)
    [ -f "$f" ] || { echo "MISSING $f" | tee -a "$R/03-stage.txt"; exit 1; }
    scp -q "$f" "$TAB:$PKG/$b" && echo "scp OK $b ($(stat -c%s "$f") B, $(( $(date +%s) - t0 )) s)" | tee -a "$R/03-stage.txt"
  done
  for f in droidloomd droidloom-wayland droidloom-supervisor SHA256SUMS; do
    scp -q "$BINS/$f" "$TAB:$PKG/host-bins/$f" && echo "scp OK host-bins/$f" | tee -a "$R/03-stage.txt"
  done
  scp -q device/out/droidloom-67/cell-spec-arm64.json "$TAB:$PKG/cell-spec-arm64.json"
  scp -q droidloom/scripts/droidloom-cell-override.sh "$TAB:$PKG/droidloom-cell-override.sh"
  scp -q droidloom/denial-line/scripts/denial-droidloom-install.sh "$TAB:$PKG/denial-droidloom-install.sh"
  echo "scp OK cell-spec-arm64.json / droidloom-cell-override.sh / denial-droidloom-install.sh" | tee -a "$R/03-stage.txt"
fi

say "2. 设备侧核 sha" | tee -a "$R/03-stage.txt"
ssh_ "set -e; cd $PKG; sha256sum *.pkg.tar.zst; cd host-bins && sha256sum -c SHA256SUMS; sh -n $PKG/denial-droidloom-install.sh && echo 'sh -n OK'" | tee -a "$R/03-stage.txt"

say "3. 设备侧 dry-run（零写入）" | tee -a "$R/04-dryrun.txt"
ssh_ "cd $PKG && PKG_DIR=$PKG sh $PKG/denial-droidloom-install.sh --dry-run" | tee -a "$R/04-dryrun.txt"
dry=${PIPESTATUS[0]}
echo "DRYRUN_RC=$dry" | tee -a "$R/04-dryrun.txt"
[ "$dry" = 0 ] || { echo "dry-run 失败，停"; exit 1; }
if [ "$MODE" = stage ]; then echo "STAGE OK（未 apply）"; exit 0; fi

say "4. 设备侧 apply（装 + setup + 起服务 + 判据）" | tee -a "$R/05-apply.txt"
ssh_ "cd $PKG && PKG_DIR=$PKG sh $PKG/denial-droidloom-install.sh --apply" | tee -a "$R/05-apply.txt"
rc=${PIPESTATUS[0]}
echo "APPLY_RC=$rc" | tee -a "$R/05-apply.txt"

say "5. apply 后即时读数" | tee -a "$R/05-apply.txt"
ssh_ "echo '--- package.json'; tr -d '\n' < /usr/share/droidloom/package.json; echo; \
echo '--- failed(system)'; systemctl --failed --no-legend | wc -l; \
echo '--- units'; systemctl is-active droidloomd.service; \
echo '--- phase log'; tail -8 /root/denial-droidloom-phase.log 2>/dev/null; \
echo '--- backups'; ls -d /root/droidloom-backup-d67-* 2>/dev/null; \
echo '--- sha host-bins'; sha256sum /usr/bin/droidloomd /usr/bin/droidloom-wayland /usr/bin/droidloom-supervisor; \
echo '--- droidloomctl status'; timeout -k 3 25 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus droidloomctl status 2>&1 | head -10; \
echo '--- adb'; timeout -k 3 20 adb devices 2>&1 | head -6" | tee -a "$R/05-apply.txt"
echo "SESSION_DONE rc=$rc"
exit "$rc"
