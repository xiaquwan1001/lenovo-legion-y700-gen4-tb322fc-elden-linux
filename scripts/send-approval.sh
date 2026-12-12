#!/usr/bin/env bash
# 已迁移：实件 = scripts/send/approval.sh（投递唯一入口是 scripts/send-gate.sh）。
# 本文件只是兼容 wrapper：打印 deprecation 到 stderr，然后原样转发参数 + 退出码。
echo "DEPRECATED: scripts/send-approval.sh → scripts/send/approval.sh（入口统一为 scripts/send-gate.sh request|approve --series <dir>；见 TASKS/UPSTREAM.md §7）" >&2
exec bash "$(dirname "$(readlink -f "$0")")/send/approval.sh" "$@"
