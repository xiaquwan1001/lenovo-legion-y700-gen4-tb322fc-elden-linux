#!/bin/bash
# gate: 下一轮四条 lane 的验收命令（只读/主机侧；设备 lane 单独持锁）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
echo "== G1 doctor"; timeout -k 10 300 bash scripts/check-doctor.sh | tail -2
echo "== G3 bot-review"; timeout -k 10 120 python3 scripts/bot-review-check.py --offline --series-dir patches/upstream | tail -2
echo "== G4 verify"; timeout -k 10 300 bash packaging/elden-userland/tools/verify.sh | tail -3
echo "== G5 (设备，需锁) 由 lane 单独跑 device-regression --quick"
