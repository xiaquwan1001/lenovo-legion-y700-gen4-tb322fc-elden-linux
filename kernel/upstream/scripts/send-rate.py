#!/usr/bin/env python3
# DEPRECATED：实件 = scripts/send/rate.py（投递唯一入口是 scripts/send-gate.sh）。
# 本文件只是兼容 wrapper：打印 deprecation 到 stderr，然后原样转发参数 + 退出码。
import os
import sys

print("DEPRECATED: scripts/send-rate.py → scripts/send/rate.py（入口统一为 scripts/send-gate.sh；见 TASKS/UPSTREAM.md §7）",
      file=sys.stderr)
HERE = os.path.dirname(os.path.realpath(__file__))
TARGET = os.path.join(HERE, "send", "rate.py")
os.execv(sys.executable, [sys.executable, TARGET] + sys.argv[1:])
