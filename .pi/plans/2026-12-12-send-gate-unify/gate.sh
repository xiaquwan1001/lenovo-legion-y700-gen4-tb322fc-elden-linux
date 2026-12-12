#!/bin/bash
# gate: 统一入口自测（零外发：本地 SMTP sink）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
timeout -k 10 600 bash scripts/send/selftest.sh
