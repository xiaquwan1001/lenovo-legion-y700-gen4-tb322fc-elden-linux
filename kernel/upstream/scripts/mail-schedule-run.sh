#!/usr/bin/env bash
# mail-schedule-run.sh — 按 kernel/upstream/versions/send-schedule.tsv 投递今日（UTC）已批准邮件。
# 由 systemd user timer（kernel/upstream/systemd-user/mail-schedule.*）每日调用一次；也可手动：
#   bash kernel/upstream/scripts/mail-schedule-run.sh --dry-run
# 规则：
#   - series：先现跑 send-gate check（--date 今日、--no-cross-gate；旧 upstream-gate/cpg 已退役），
#     绿后 send --yes（send 自带 fresh receipt + approved 指纹 + 当日频率三道门 + Result 250 记账）。
#   - reply ：approval --status 必须 approved；用 ~/.local/bin/send-mail-ustc.py --send 真发，成功后补记 send-log.tsv 的 manual 行。
# 幂等：send-log.tsv 已有当日同 series_name 则 skip。
set -uo pipefail
REPO=$(git rev-parse --show-toplevel) || exit 2
SCHED="$REPO/kernel/upstream/versions/send-schedule.tsv"
GATE="$REPO/kernel/upstream/scripts/send-gate.sh"
APP="$REPO/kernel/upstream/scripts/send/approval.sh"
SENDMAIL="$HOME/.local/bin/send-mail-ustc.py"
LEDGER="$REPO/kernel/upstream/versions/send-log.tsv"
LOGDIR="$REPO/device/out/mail-schedule"
mkdir -p "$LOGDIR"

DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1
TODAY="${MAIL_SCHEDULE_DATE:-$(date -u +%F)}"
[ -f "$SCHED" ] || { echo "缺 $SCHED" >&2; exit 2; }
rc=0

while IFS=$'\t' read -r day kind path base name; do
  case "${day:-}" in ''|\#*) continue ;; esac
  [ "$day" = "$TODAY" ] || continue
  if awk -F'\t' -v d="$TODAY" -v n="$name" 'index($1,d)==1 && $2==n {found=1} END{exit !found}' "$LEDGER"; then
    echo "SKIP $name（send-log 已有 ${TODAY} 记录）"
    continue
  fi
  log="$LOGDIR/${TODAY}-${name}.log"
  if [ "$kind" = series ]; then
    if [ "$DRY" = 1 ]; then echo "DRY series $name path=$path base=$base"; continue; fi
    args=(--series "$path" --no-cross-gate --date "$TODAY")
    [ -n "$base" ] && [ "$base" != "-" ] && args+=(--base "$base")
    echo "== $name check $(date -u +%FT%TZ)" | tee -a "$log"
    if ! bash "$GATE" check "${args[@]}" >>"$log" 2>&1; then
      echo "FAIL check $name（日志 $log）" | tee -a "$log"; rc=1; continue
    fi
    echo "== $name send $(date -u +%FT%TZ)" | tee -a "$log"
    if ! bash "$GATE" send --series "$path" --no-cross-gate --yes >>"$log" 2>&1; then
      echo "FAIL send $name（日志 $log；勿盲目重试，先读日志）" | tee -a "$log"; rc=1; continue
    fi
    echo "SENT $name"
  elif [ "$kind" = reply ]; then
    dir="$REPO/$path"; file="$dir/reply.txt"
    if [ "$DRY" = 1 ]; then echo "DRY reply $name file=$file"; continue; fi
    if ! bash "$APP" --status --series "$dir" --send-sh "$dir/SEND-REPLY.sh" 2>&1 | grep -q '^status: approved'; then
      echo "FAIL reply approval not approved: $name" | tee -a "$log"; rc=1; continue
    fi
    if ! out=$(python3 "$SENDMAIL" "$file" --send 2>&1); then
      printf '%s\n' "$out" >>"$log"; echo "FAIL reply send $name（日志 $log）" | tee -a "$log"; rc=1; continue
    fi
    printf '%s\n' "$out" >>"$log"
    mid=$(printf '%s\n' "$out" | sed -n 's/^Message-ID: //p' | head -1)
    python3 - "$file" "$LEDGER" "$name" "$mid" <<'PY'
import email, email.policy, sys, datetime, os
f, ledger, name, mid = sys.argv[1:5]
msg = email.parser.Parser(policy=email.policy.compat32).parsestr(open(f, encoding='utf-8').read().partition('\n\n')[0])
def addrs(h):
    return [a.strip() for a in (msg.get_all(h) or []) for a in ' '.join(map(str, msg.get_all(h) or [])).split(',') if a.strip()]
to, cc = addrs('To'), addrs('Cc')
def dom(a):
    m = email.utils.parseaddr(a)[1]
    return m.split('@', 1)[1].lower() if '@' in m else m
doms = sorted({dom(a) for a in to + cc})
rcpts = sorted({email.utils.parseaddr(a)[1] for a in to + cc if email.utils.parseaddr(a)[1]})
ts = datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
row = [ts, name, ','.join(doms), ','.join(rcpts), '1', mid or '-', 'manual']
with open(ledger, 'a', encoding='utf-8') as lh:
    lh.write('\t'.join(row) + '\n')
PY
    echo "SENT reply $name"
  else
    echo "FAIL unknown kind=$kind for $name" | tee -a "$log"; rc=1
  fi
done < "$SCHED"
exit $rc
