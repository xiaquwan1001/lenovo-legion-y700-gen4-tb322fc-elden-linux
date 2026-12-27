#!/usr/bin/env bash
# mail-schedule-install-units.sh — 安装/启用已批准内核邮件定时投递的 systemd user timer（幂等）
set -u
REPO=$(cd -- "$(dirname -- "$0")/../../.." && pwd) || exit 4
SRC_DIR="$REPO/kernel/upstream/systemd-user"
DST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
for u in mail-schedule.service mail-schedule.timer; do
  [ -s "$SRC_DIR/$u" ] || { echo "缺源单元文件: $SRC_DIR/$u" >&2; exit 2; }
done
mkdir -p "$DST_DIR" || exit 4
TMP_DIR=$(mktemp -d) || exit 4
trap 'rm -rf "$TMP_DIR"' EXIT
python3 - "$SRC_DIR/mail-schedule.service" "$TMP_DIR/mail-schedule.service" "$REPO" <<'PY'
import sys
src, dst, repo = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, encoding="utf-8").read()
if "@REPO@" not in text:
    sys.stderr.write("service 模板缺 @REPO@ 占位符: %s\n" % src); raise SystemExit(2)
out = text.replace("@REPO@", repo)
if "@REPO@" in out:
    sys.stderr.write("service 渲染后仍残留 @REPO@: %s\n" % src); raise SystemExit(2)
open(dst, "w", encoding="utf-8").write(out)
PY
[ $? -eq 0 ] || exit 4
install -m 0644 "$TMP_DIR/mail-schedule.service" "$DST_DIR/mail-schedule.service" || exit 4
install -m 0644 "$SRC_DIR/mail-schedule.timer" "$DST_DIR/mail-schedule.timer" || exit 4
cmp -s "$TMP_DIR/mail-schedule.service" "$DST_DIR/mail-schedule.service" || exit 4
systemctl --user daemon-reload || exit 4
systemctl --user enable --now mail-schedule.timer || exit 4
echo "is-enabled: $(systemctl --user is-enabled mail-schedule.timer 2>&1)"
systemctl --user list-timers --all 2>/dev/null | grep 'mail-schedule.timer' || true
echo "rendered repo: $REPO"
echo "installed: $DST_DIR/mail-schedule.{service,timer}"
