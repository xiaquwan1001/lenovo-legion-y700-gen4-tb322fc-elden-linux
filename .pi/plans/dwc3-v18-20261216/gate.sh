#!/bin/bash
# dwc3 v18 rework（2026-12-16）门禁：只接线 gatekit，判据与原手抄版一致。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
. "$HOME/.pi/agent/bin/gatekit.sh"
gk_init "dwc3-v18-20261216 gate"
for f in \
  "$ROOT/reports/dwc3-v18-thinh-correspondence-20261216.md" \
  "$ROOT/reports/dwc3-v18-rework-20261216.md" \
  "$ROOT/reports/dwc3-v18-hwtest-plan-20261216.md"; do
  if [ -s "$f" ]; then ok "report:$(basename "$f")"; else ko "report:$(basename "$f")" "MISS $f"; fi
done
if [ -d "$ROOT/wt/dwc3-v18-usb-testing/.git" ] || [ -f "$ROOT/wt/dwc3-v18-usb-testing/.git" ]; then
  ok "worktree-usb-testing" "HEAD $(timeout -k 10 30 git -C "$ROOT/wt/dwc3-v18-usb-testing" rev-parse --short HEAD 2>/dev/null || true)"
else
  ko "worktree-usb-testing" "MISS worktree wt/dwc3-v18-usb-testing"
fi
finish
