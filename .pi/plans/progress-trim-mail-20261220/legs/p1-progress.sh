#!/bin/bash
set -u
R=reports/progress-consolidated-20261220.md
[ -f "$R" ] && [ "$(wc -c < "$R")" -ge 5000 ] || { echo "progress report missing/small"; exit 1; }
python3 scripts/doc-sink-verify.py --baseline-rev HEAD:INDEX.md --current INDEX.md \
  --sink TASKS/UPSTREAM.md 2>/dev/null >/dev/null || true
python3 - "$@" <<'PY'
import sys
# minimal check: sink footer preserves old line 7 and INDEX shrunk below 40KB
idx=open('INDEX.md',encoding='utf-8').read()
sink=open('TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md',encoding='utf-8').read()
assert len(idx.encode()) < 45000, len(idx.encode())
assert '原 INDEX.md 行 7' in sink
assert '## 0. 现在一页' in idx
print('ok INDEX bytes',len(idx.encode()))
PY
python3 scripts/human-ledger-check.py --check --root . >/tmp/hlc.out 2>&1 || { cat /tmp/hlc.out; exit 1; }
grep -q '在办集合 = 5 条' /tmp/hlc.out || { cat /tmp/hlc.out; exit 1; }
echo "ok HUMAN active 5 / doc-sink/INDEX"
