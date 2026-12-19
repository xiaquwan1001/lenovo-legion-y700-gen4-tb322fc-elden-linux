#!/bin/sh
# phoc 0.59 上机部署/回滚脚本（y700-elden / TB322FC）
# 用法（在设备上以 root 运行；先整文件 scp 到 /tmp 再 sh）：
#   sh phoc-059-deploy.sh                 # dry-run（默认，只打印动作）
#   sh phoc-059-deploy.sh --apply         # 真装
#   sh phoc-059-deploy.sh --rollback      # 回滚到备份件
# 依赖：bundle 目录（默认 /root/phoc059-bundle）含 lib/ 7 件运行库 + phoc 主件。
# 在役判据：备份的现役 /usr/bin/phoc sha256 前缀须为 500e32cd（phoc 0.46+U3U4+!828，2026-11-29 在役件）。
set -u

BUNDLE=${BUNDLE:-/root/phoc059-bundle}
LIBDIR=${LIBDIR:-/usr/local/lib/phoc059}
BACKUPDIR=${BACKUPDIR:-/root/phoc-backup-phoc059}
SESSION_USER=${SESSION_USER:-}
SESSION_GROUP=${SESSION_GROUP:-}
MODE=dry
APPLY=0
ROLLBACK=0
[ "${1:-}" = "--apply" ] && APPLY=1
[ "${1:-}" = "--rollback" ] && ROLLBACK=1

log() { echo "[phoc059] $*"; }
die() { log "FATAL: $*"; exit 1; }

# ---- 会话用户探测（greetd → phosh 会话属主）----
detect_user() {
    if [ -n "$SESSION_USER" ]; then return 0; fi
    SESSION_USER=$(ps -o user= -C phosh | head -1 | tr -d ' ')
    [ -n "$SESSION_USER" ] || SESSION_USER=$(ps -eo user:32,comm | awk '$2=="phosh"{print $1; exit}')
    [ -n "$SESSION_USER" ] || SESSION_USER=$(ls -l /run/user 2>/dev/null | awk 'NR>1&&$NF+0>=1000{print $NF; exit}')
    [ -n "$SESSION_USER" ] || die "无法探测会话用户，请用 SESSION_USER=<user> 指定"
    SESSION_GROUP=$(id -gn "$SESSION_USER")
    log "会话用户 = $SESSION_USER ($SESSION_GROUP)"
}

# ---- 判据集合（全部通过返回 0）----
verify_session() {
    local rc=0
    sleep 20   # 等 greetd/phosh 起来
    # 1) phoc 进程在
    ps -eo comm | grep -qx phoc || { log "判据 FAIL: phoc 进程不在"; rc=1; }
    # 2) 桌面可截且非黑屏（grim 截图 >60KB）
    if [ "$rc" -eq 0 ]; then
        local uid gid
        uid=$(id -u "$SESSION_USER"); gid=$(id -g "$SESSION_USER")
        WD=$(ls -d "/run/user/$uid" 2>/dev/null) || WD=/run/user/$uid
        WDISP=$(ls /run/user/$uid 2>/dev/null | grep -m1 '^wayland-[0-9]\+$' || echo wayland-0)
        if su -s /bin/sh "$SESSION_USER" -c "WAYLAND_DISPLAY=$WDISP XDG_RUNTIME_DIR=$WD grim /tmp/phoc059-smoke.png" 2>/dev/null \
           && [ "$(wc -c < /tmp/phoc059-smoke.png 2>/dev/null || echo 0)" -gt 61440 ]; then
            log "判据 OK: grim 截图 $(wc -c < /tmp/phoc059-smoke.png) B"
        else
            log "判据 FAIL: grim 截图缺失或 <=60KB（疑似黑屏）"; rc=1
        fi
        rm -f /tmp/phoc059-smoke.png
    fi
    # 3) Android cell 起
    if [ "$rc" -eq 0 ]; then
        droidloomctl status 2>/dev/null | grep -q "Android is ready" \
            && log "判据 OK: droidloom Android is ready" \
            || { log "判据 FAIL: droidloomctl 非 ready"; rc=1; }
    fi
    # 4) wlr-randr scale=3
    if [ "$rc" -eq 0 ]; then
        local uid wd
        uid=$(id -u "$SESSION_USER"); wd=/run/user/$uid
        WDISP=$(ls /run/user/$uid 2>/dev/null | grep -m1 '^wayland-[0-9]\+$' || echo wayland-0)
        SC=$(su -s /bin/sh "$SESSION_USER" -c "WAYLAND_DISPLAY=$WDISP XDG_RUNTIME_DIR=$wd wlr-randr" 2>/dev/null \
             | awk '/Scale/{print $2; exit}')
        [ "$SC" = "3.000000" ] && log "判据 OK: wlr-randr Scale=$SC" \
            || { log "判据 FAIL: wlr-randr Scale='$SC' != 3"; rc=1; }
    fi
    # 5) 边缘手势服务 active
    if [ "$rc" -eq 0 ]; then
        systemctl is-active --quiet lisgd-edge-swipe \
            && log "判据 OK: lisgd-edge-swipe active" \
            || { log "判据 FAIL: lisgd-edge-swipe 非 active"; rc=1; }
    fi
    # 6) systemd 无 failed 单元
    if [ "$rc" -eq 0 ]; then
        [ -z "$(systemctl --failed --no-legend 2>/dev/null)" ] \
            && log "判据 OK: systemctl --failed 空" \
            || { log "判据 FAIL: systemctl --failed 非空"; systemctl --failed --no-legend; rc=1; }
    fi
    return $rc
}

do_backup() {
    mkdir -p "$BACKUPDIR"
    local cur sha
    cur=/usr/bin/phoc
    sha=$(sha256sum "$cur" | awk '{print $1}')
    log "现役 $cur sha256=$sha"
    case "$sha" in
        500e32cd*) : ;;
        *) die "现役 phoc sha=$sha 不是在役件 500e32cd…，拒绝覆盖（先人工核对）" ;;
    esac
    if [ ! -f "$BACKUPDIR/phoc-$sha" ]; then
        cp -a "$cur" "$BACKUPDIR/phoc-$sha" || die "备份失败"
        log "备份 → $BACKUPDIR/phoc-$sha"
    else
        log "备份已存在: $BACKUPDIR/phoc-$sha"
    fi
    # /usr/bin/phoc 若被 divert 过，原件在 phoc.dpkg-dist；一并记录
    [ -f /usr/bin/phoc.dpkg-dist ] && log "注意: /usr/bin/phoc.dpkg-dist 在位（divert elden-phoc-override），回滚不动它"
}

do_install() {
    [ -d "$BUNDLE/lib" ] || die "bundle 库目录缺失: $BUNDLE/lib"
    [ -f "$BUNDLE/phoc" ] || die "bundle 主件缺失: $BUNDLE/phoc"
    mkdir -p "$LIBDIR"
    for f in "$BUNDLE"/lib/*; do
        base=$(basename "$f")
        [ "$base" = "MANIFEST.sha256" ] && continue
        log "装库 $f → $LIBDIR/$base"
        install -m 0644 "$f" "$LIBDIR/$base" || die "装库失败 $base"
    done
    log "装主件 $BUNDLE/phoc → $LIBDIR/phoc"
    install -m 0755 "$BUNDLE/phoc" "$LIBDIR/phoc" || die "装主件失败"
    # /usr/bin/phoc 换成带 LD_LIBRARY_PATH 的 wrapper（私有库目录，不动系统全局库）
    log "替换 /usr/bin/phoc 为 wrapper"
    cat > /usr/bin/phoc.new <<EOF
#!/bin/sh
# phoc 0.59 wrapper（phoc-059-deploy.sh 生成）— 私有 sid 运行库走 LD_LIBRARY_PATH，不改全局
# 2026-11-30: wlroots 0.20 编译期 XWAYLAND_PATH 来自 staging 的 xwayland.pc（PITFALLS #787；
# phoc 0.59 无 xwayland-path meson 选项），运行期用 WLR_XWAYLAND 覆盖为设备在役 Xwayland。
exec env LD_LIBRARY_PATH=$LIBDIR\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH} WLR_XWAYLAND=/usr/bin/Xwayland $LIBDIR/phoc "\$@"
EOF
    chmod 0755 /usr/bin/phoc.new || die "chmod wrapper 失败"
    mv -f /usr/bin/phoc.new /usr/bin/phoc || die "替换 wrapper 失败"
    log "restart greetd"
    systemctl restart greetd
    if verify_session; then
        log "APPLY 成功: phoc 0.59 在役，全部判据通过"
    else
        log "判据失败 → 自动回滚"
        do_rollback
        exit 1
    fi
}

do_rollback() {
    local bak
    bak=$(ls "$BACKUPDIR"/phoc-500e32cd* 2>/dev/null | head -1)
    [ -n "$bak" ] || die "找不到备份件 $BACKUPDIR/phoc-500e32cd*"
    log "回滚: $bak → /usr/bin/phoc（覆盖 wrapper）"
    install -m 0755 "$bak" /usr/bin/phoc || die "回滚复制失败"
    log "restart greetd"
    systemctl restart greetd
    sleep 15
    ps -eo comm | grep -qx phoc && log "回滚 OK: phoc 进程在" || log "回滚后 phoc 进程未起——需 ssh 人工查 journalctl -b -u greetd"
    # 私有库目录保留（不影响系统；要彻底清理手动 rm -rf $LIBDIR）
    log "回滚完成。$LIBDIR 未删除，如需彻底清理: rm -rf $LIBDIR"
}

if [ "$ROLLBACK" -eq 1 ]; then
    do_rollback
    exit 0
fi

detect_user
do_backup
if [ "$APPLY" -eq 1 ]; then
    do_install
else
    log "DRY-RUN（--apply 才真装）。将执行："
    log "  1. 备份 /usr/bin/phoc → $BACKUPDIR/phoc-<sha>（sha 须 = 500e32cd…）"
    log "  2. 装 $BUNDLE/lib/* → $LIBDIR/；$BUNDLE/phoc → $LIBDIR/phoc"
    log "  3. /usr/bin/phoc ← wrapper（LD_LIBRARY_PATH=$LIBDIR）"
    log "  4. systemctl restart greetd；判据=phoc 进程/grim>60KB/droidloom ready/wlr-randr scale=3/lisgd-edge-swipe active/--failed 空"
    log "  5. 任一判据失败 → 自动 do_rollback（备份件覆盖回 /usr/bin/phoc + restart greetd）"
    [ -d "$BUNDLE/lib" ] && ls "$BUNDLE"/lib | sed 's/^/    bundle: /'
    [ -f "$BUNDLE/phoc" ] && log "    bundle 主件在位" || log "    ⚠ bundle 主件缺失（dry-run 也提示）"
fi
