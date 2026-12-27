#!/usr/bin/env bash
# ux-probe-timer.sh — 真机 UX 抽检的定时器装卸（常驻 lane 的「定期」那一半）
#
# 背景：`TASKS/UX-FIELD.md` 第 2 节。用户 2026-12-10 交办「把真机测试设为常驻，定期抽检交互体验」。
# 机检脚本 = `phosh/ux/scripts/ux-probe.sh`（只读），这里只负责让它每 6 h 自动跑一次 `--tick`，
# 留档到 `device/logs/ux-ticks/<UTC>.txt`（脚本内自带 30 天清理）。
#
# 用法：
#   phosh/ux/scripts/ux-probe-timer.sh install [--system]   # 默认装 user 级（不需要 root）；--system 装系统级（需 root）
#   phosh/ux/scripts/ux-probe-timer.sh remove  [--system]
#   phosh/ux/scripts/ux-probe-timer.sh status
#   phosh/ux/scripts/ux-probe-timer.sh run-now              # 立即跑一次 --tick（验证整链）
#
# 为什么默认 user 级：本仓会话以 uid 1000 跑、`systemctl --user` 可用而 sudo 在非交互会话里不可用；
# 探针只需要 ssh 到设备（uid 1000 已有 key），不需要 root 权限。
#
# 判据（install 后 `status` 必须同时满足）：① `ActiveState=active`
#   ② `NextElapseUSecRealtime` 非空 ③ `device/logs/ux-ticks/` 出现新文件（install 自带 run-now）。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
UNIT=elden-ux-probe
MODE_ARG=${2:-}

case "$MODE_ARG" in
--system) SCOPE=system ;;
*)        SCOPE=user ;;
esac

if [ "$SCOPE" = system ]; then
	UNITDIR=/etc/systemd/system
	SC() { systemctl "$@"; }
	NEEDROOT=1
else
	UNITDIR=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
	SC() { systemctl --user "$@"; }
	NEEDROOT=0
fi
SVC=$UNITDIR/$UNIT.service
TMR=$UNITDIR/$UNIT.timer

need_root() { [ "$NEEDROOT" -eq 0 ] || [ "$(id -u)" -eq 0 ] || { echo "系统级需要 root" >&2; exit 1; }; }

write_units() {
	mkdir -p "$UNITDIR"
	cat > "$SVC" <<EOF
[Unit]
Description=elden 真机 UX 抽检（phosh/ux/scripts/ux-probe.sh --tick）
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
WorkingDirectory=$ROOT
ExecStart=/usr/bin/env bash $ROOT/phosh/ux/scripts/ux-probe.sh --tick
TimeoutStartSec=300
EOF
	cat > "$TMR" <<EOF
[Unit]
Description=elden UX 抽检定时器（每 6 h）

[Timer]
OnBootSec=10min
OnUnitActiveSec=6h
AccuracySec=1min
Persistent=true

[Install]
WantedBy=timers.target
EOF
}

case "${1:-}" in
install)
	need_root
	write_units || exit 1
	SC daemon-reload && SC enable --now "$UNIT.timer" || exit 1
	echo "installed（$SCOPE）：$TMR —— 6h 一次；现在跑一次验证整链"
	"$0" run-now "$MODE_ARG"
	;;
remove)
	need_root
	SC disable --now "$UNIT.timer" 2>/dev/null
	rm -f "$SVC" "$TMR" && SC daemon-reload
	echo "removed（$SCOPE）：$SVC / $TMR（device/logs/ux-ticks/ 保留）"
	;;
run-now)
	SC start "$UNIT.service"; rc=$?
	echo "run-now: start $UNIT.service rc=$rc"
	echo "screen_teardown=N/A (只读探针定时器：不改变屏态/无 restore 阶段)"
	SC show "$UNIT.service" -p Result 2>/dev/null
	ls -1t "$ROOT"/device/logs/ux-ticks/*.txt 2>/dev/null | head -1
	;;
status)
	echo "== unit（$SCOPE）=="
	echo "screen_teardown=N/A (unit 安装器/只读定时探针：不改变屏态)"
	SC show "$UNIT.timer" -p ActiveState -p NextElapseUSecRealtime -p LastTriggerUSec 2>/dev/null || echo "（timer 未安装）"
	echo "== 最近留档 =="
	ls -1t "$ROOT"/device/logs/ux-ticks/*.txt 2>/dev/null | head -3 || echo "（无留档）"
	;;
*)
	sed -n '3,22p' "$0"; exit 2 ;;
esac
