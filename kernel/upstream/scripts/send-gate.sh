#!/usr/bin/env bash
# scripts/send-gate.sh —— 邮件投递唯一入口（薄 wrapper）。
# 实件 = scripts/send/gate.sh；本文件只做转发（参数与退出码原样透传）。
# 契约见 .pi/plans/2026-12-12-send-gate-unify/PLAN.md §1；系列规格 = <系列目录>/SEND.conf。
exec bash "$(dirname "$(readlink -f "$0")")/send/gate.sh" "$@"
