#!/usr/bin/env bash
# upstream-watch-install-units.sh —— 安装/启用 upstream-watch 的 systemd **user** timer（幂等）
#
# 用途：
#   把仓内 upstream/systemd-user/upstream-watch.{service,timer} 安装到
#   ${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/，daemon-reload，
#   enable --now upstream-watch.timer，并打印 is-enabled / list-timers 核验结果。
#   service 模板用 @REPO@ 占位仓库根：安装时按本脚本实际所在仓路径渲染，
#   不再写死 %h/y700-elden；安装后与渲染结果逐字节比对。
#   只动 user 级单元，不调用 sudo、不写 /etc/systemd/system。
#
# 用法：
#   upstream/scripts/upstream-watch-install-units.sh
#
# 退出码：0 成功（含重复执行的幂等路径）｜非零 任一安装/启用步骤失败
set -u

REPO=$(cd -- "$(dirname -- "$0")/../.." && pwd) || exit 4
SRC_DIR="$REPO/upstream/systemd-user"
DST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

for u in upstream-watch.service upstream-watch.timer; do
  if [ ! -s "$SRC_DIR/$u" ]; then
    echo "缺源单元文件: $SRC_DIR/$u" >&2
    exit 2
  fi
done

mkdir -p "$DST_DIR" || exit 4
TMP_DIR=$(mktemp -d) || exit 4
trap 'rm -rf "$TMP_DIR"' EXIT

render_service() {
  python3 - "$SRC_DIR/upstream-watch.service" "$TMP_DIR/upstream-watch.service" "$REPO" <<'PY'
import sys

src, dst, repo = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, encoding="utf-8").read()
if "@REPO@" not in text:
    sys.stderr.write("service 模板缺 @REPO@ 占位符: %s\n" % src)
    raise SystemExit(2)
out = text.replace("@REPO@", repo)
if "@REPO@" in out:
    sys.stderr.write("service 渲染后仍残留 @REPO@: %s\n" % src)
    raise SystemExit(2)
open(dst, "w", encoding="utf-8").write(out)
PY
}

render_service || exit 4
install -m 0644 "$TMP_DIR/upstream-watch.service" "$DST_DIR/upstream-watch.service" || exit 4
install -m 0644 "$SRC_DIR/upstream-watch.timer" "$DST_DIR/upstream-watch.timer" || exit 4
cmp -s "$TMP_DIR/upstream-watch.service" "$DST_DIR/upstream-watch.service" \
  || { echo "安装后 service 与渲染模板不一致" >&2; exit 4; }

systemctl --user daemon-reload || exit 4
systemctl --user enable --now upstream-watch.timer || exit 4

echo "is-enabled: $(systemctl --user is-enabled upstream-watch.timer 2>&1)"
echo "list-timers:"
systemctl --user list-timers --all 2>/dev/null | grep 'upstream-watch.timer' || true
echo "rendered repo: $REPO"
echo "installed: $DST_DIR/upstream-watch.{service,timer}"
