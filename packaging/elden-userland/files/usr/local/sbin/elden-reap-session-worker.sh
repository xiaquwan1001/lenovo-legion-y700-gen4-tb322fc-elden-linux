#!/bin/sh
# elden-reap-session-worker.sh — 关机时收掉不响应 SIGTERM 的 `gnome-session-init-worker`
#
# 为什么要它（2026-12-08，PITFALLS #873）：phosh 会话的 `gnome-session-init-worker phosh`
# 在关机时**不响应 SIGTERM**，于是 `session-c1.scope` 的 stop job 要等满 `TimeoutStopUSec=1min30s`
# 才 SIGKILL。这 90 秒里屏幕只剩一个光标、电源键也被丢弃（HandlePowerKey=suspend 在关机中无效），
# 用户只能长按断电 —— 2026-12-08 那次就是这样丢了尾段 journal（在第 30 s 被物理断电）。
# 两次干净重启的读数是 90.05 s / 90.23 s，SIGKILL 后 2–4 ms 就续走 ⇒ 提前 KILL 是安全的。
#
# 口径：
#   * 只动这一个进程，别的会话进程一律不碰（不做 `--session` 之类宽匹配）；
#   * 先给 10 s 宽限（应用自己的 shutdown 通常已完成，日志里 `gnome-session-shutdown.target`
#     在进入这段前就已 reached）；
#   * 用字符组 `[g]nome-session-init-worker` 避免匹配到自己这条命令行（项目口径：pkill 自匹配）。
set -u
PATTERN='[g]nome-session-init-worker'

# --check：只报「会不会命中」，绝不杀（部署后在不重启的情况下验判据用）
if [ "${1:-}" = "--check" ]; then
    pids=$(pgrep -f "$PATTERN" 2>/dev/null | tr '\n' ' ')
    if [ -n "$pids" ]; then
        echo "elden-reap-session-worker: --check 命中 ${pids}（关机时会被 SIGKILL）"
        exit 0
    fi
    echo "elden-reap-session-worker: --check 当前无命中"
    exit 0
fi

i=0
while [ "$i" -lt 10 ]; do
    if ! pgrep -f "$PATTERN" >/dev/null 2>&1; then
        echo "elden-reap-session-worker: 无需处理（宽限第 ${i}s 已退出）"
        exit 0
    fi
    i=$((i + 1))
    sleep 1
done

pids=$(pgrep -f "$PATTERN" | tr '\n' ' ')
echo "elden-reap-session-worker: 10 s 宽限后仍存活，SIGKILL: ${pids:-none}"
pkill -KILL -f "$PATTERN" || true
exit 0
