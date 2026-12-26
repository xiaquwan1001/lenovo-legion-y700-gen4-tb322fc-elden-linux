#!/bin/bash
# SEND.sh —— pstore/ram initrd overlap v2（规格真源 = SEND.conf；入口 = send-gate.sh）
# 保留 TO/CC 变量供 mail-sub-check.py --preflight 解析列表收件人。
TO="kees@kernel.org,tony.luck@intel.com,gpiccoli@igalia.com"
CC="viro@zeniv.linux.org.uk,brauner@kernel.org,jack@suse.cz,linux-fsdevel@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
