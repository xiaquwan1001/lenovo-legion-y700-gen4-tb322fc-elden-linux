#!/usr/bin/env bash
# upstream-watch-install-units.sh —— 安装/启用 upstream-watch 的 systemd **user** timer（幂等）
#
# 用途：
#   把仓内 device/systemd-user/upstream-watch.{service,timer} 拷到
#   ${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/，daemon-reload，
#   enable --now upstream-watch.timer，并打印 is-enabled / list-timers 核验结果。
#   只动 user 级单元，不调用 sudo、不写 /etc/systemd/system。
#
# 用法：
#   device/scripts/upstream-watch-install-units.sh
#
# 退出码：0 成功（含重复执行的幂等路径）｜非零 任一安装/启用步骤失败
set -u

REPO=$(cd -- "$(dirname -- "$0")/../.." && pwd) || exit 4
SRC_DIR="$REPO/device/systemd-user"
DST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

for u in upstream-watch.service upstream-watch.timer; do
  if [ ! -s "$SRC_DIR/$u" ]; then
    echo "缺源单元文件: $SRC_DIR/$u" >&2
    exit 2
  fi
done

mkdir -p "$DST_DIR" || exit 4
install -m 0644 "$SRC_DIR/upstream-watch.service" "$DST_DIR/upstream-watch.service" || exit 4
install -m 0644 "$SRC_DIR/upstream-watch.timer" "$DST_DIR/upstream-watch.timer" || exit 4

systemctl --user daemon-reload || exit 4
systemctl --user enable --now upstream-watch.timer || exit 4

echo "is-enabled: $(systemctl --user is-enabled upstream-watch.timer 2>&1)"
echo "list-timers:"
systemctl --user list-timers --all 2>/dev/null | grep 'upstream-watch.timer' || true
echo "installed: $DST_DIR/upstream-watch.{service,timer}"
