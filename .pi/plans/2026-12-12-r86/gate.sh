#!/bin/bash
# gate: 第八十六轮四 lane 验收（只读/主机侧；设备 lane 需锁，单独跑）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
echo "== S send-gate selftest"; timeout -k 10 300 bash scripts/send/selftest.sh | tail -2
echo "== S 系列 check（aw88461-v2，需 receipt 绿）"; timeout -k 10 300 bash scripts/send-gate.sh check --series patches/upstream/aw88461-v2-20261220 --tree "${HOME}/elden-cache/src/sound-for-7.5" --base f8943fa8851c --no-rcpt 2>&1 | tail -3
echo "== D droidloom-64 --check"; test -x scripts/droidloom-64-upgrade.sh && timeout -k 10 120 bash scripts/droidloom-64-upgrade.sh --check | tail -3 || echo "MISSING scripts/droidloom-64-upgrade.sh"
echo "== A ATL 报告与改前/改后判据"; test -f reports/atl-gap-r86-20261212.md && grep -c "verdict" reports/atl-gap-r86-20261212.md || echo "MISSING reports/atl-gap-r86-20261212.md"
echo "== P 设备（需锁）由 lane 单独跑 device-regression --quick"
echo "== doctor"; timeout -k 10 300 bash scripts/check-doctor.sh 2>&1 | grep -E "^== 汇总"
