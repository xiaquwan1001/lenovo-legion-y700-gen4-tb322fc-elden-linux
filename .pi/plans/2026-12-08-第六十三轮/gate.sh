#!/usr/bin/env bash
# 第六十三轮 lane gate —— 只判「产物存在 + 边界未破 + 判据数字在场」。
# 退出码：0 = 全绿；1 = 缺产物/边界破；2 = 用法错。
set -u
cd "$(dirname "$0")/../../.." || exit 2
rc=0
say() { printf '%s\n' "$*"; }

need() { # need <path> <label>
  if [ -s "$1" ]; then say "OK   $2  ($1, $(wc -c <"$1") B)"; else say "FAIL $2 缺 $1"; rc=1; fi
}
need reports/mail-style-audit-20261208.md "G-A 过去的信审计报告"
need reports/repo-slim-exec-20261208.md   "G-B 精简执行报告"
need reports/comm-lane-r63-20261208.md    "G-C 通信巡检报告"
need reports/gate-health-r63-20261208.md  "G-D 门禁体检报告"

# 边界：改动只允许出现在产出面
bad=$(git -c core.quotepath=false status --porcelain | cut -c4- | grep -v -E \
  '^(reports/(README\.md|artifacts/|(mail-style-audit|repo-slim-exec|comm-lane-r63|gate-health-r63|wcn7861-bt-v5-prep)-?[^/]*\.md)|out/comm-lane-r63/|scripts/msg-style-check\.py|scripts/doctor/(59|60)-[^/]+\.sh|scripts/check-doctor\.sh|\.pi/plans/2026-12-08-第六十三轮/|\.pi/trash/|logs/(archive-20261208/)?|packaging/debian/\.work|versions/bot-review-handled\.tsv|out/d23-kdump-20261201/SHA256SUMS\.tsv|patches/upstream/wcn7861-bt-v5-20261208/|PITFALLS/(README\.md|sessions/872-)|TASKS/sessions/2026-12-08-第六十三轮\.md|\.pi/sessions/)' || true)
if [ -n "$bad" ]; then say "FAIL 越界改动:"; printf '%s\n' "$bad"; rc=1; else say "OK   工作区改动都在允许面内"; fi

# A：检查器自测必须绿
if [ -f scripts/msg-style-check.py ]; then
  if python3 scripts/msg-style-check.py --selftest >/tmp/g63-msgstyle.log 2>&1; then
    say "OK   msg-style-check --selftest 通过（$(grep -c '^selftest: ' /tmp/g63-msgstyle.log) 例）"
  else
    say "FAIL msg-style-check --selftest 未过（/tmp/g63-msgstyle.log）"; rc=1
  fi
fi

# D 的 P0：doctor 子门必须全部可执行（#872）——查盘上模式位（git 里的模式位在 commit 时随 chmod 入库）
nonx=$(find scripts/doctor -maxdepth 1 -type f \( -name '*.sh' -o -name '*.py' \) ! -perm -u+x | wc -l)
if [ "$nonx" -ne 0 ]; then
  say "FAIL doctor 子门有 $nonx 件缺 +x（#872）："; find scripts/doctor -maxdepth 1 -type f ! -perm -u+x | head
  rc=1
else
  say "OK   doctor 子门全部可执行（$(find scripts/doctor -maxdepth 1 -type f \( -name '*.sh' -o -name '*.py' \) | wc -l) 件）"
fi

# B：精简回收量（跨轮累计口径，见 PLAN.md 裁定）
say "INFO logs=$(du -sh logs | cut -f1) packaging/debian=$(du -sh packaging/debian | cut -f1) df=$(df -h /home | awk 'NR==2{print $4" free"}')"

say "---- gate rc=$rc"
exit $rc
