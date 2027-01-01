#!/usr/bin/env bash
# 定时器只处理当日（UTC）的已批准件。预演（同样跑门禁、落回执，不真发）：
# MAIL_SCHEDULE_DATE=YYYY-MM-DD bash kernel/upstream/scripts/mail-schedule-run.sh --dry-run
set -uo pipefail
REPO=$(git rev-parse --show-toplevel) || exit 2
cd "$REPO" || exit 2
SCHED="$REPO/kernel/upstream/versions/send-schedule.tsv"
GATE="$REPO/kernel/upstream/scripts/send-gate.sh"
APP="$REPO/kernel/upstream/scripts/send/approval.sh"
SENDMAIL="$HOME/.local/bin/send-mail-ustc.py"
LEDGER="$REPO/kernel/upstream/versions/send-log.tsv"
LOGDIR="$REPO/device/out/mail-schedule"
# systemd user 的 PATH 不一定包括交互式 cpg 入口。缺 cpg 由 G10 拒发。
export PATH="$REPO/kernel/upstream/cpg/bin:$PATH"
export SEND_LOG_LEDGER="$LEDGER" ELDEN_NO_CROSS_GATE=0
export SEND_APPROVAL_LEDGER="$REPO/kernel/upstream/versions/send-approvals.tsv"

TODAY=$(date -u +%F)
DRY=0
if [[ $# == 1 && $1 == --dry-run ]]; then
  DRY=1
  TODAY=${MAIL_SCHEDULE_DATE:-$TODAY}
elif [[ $# != 0 || -n ${MAIL_SCHEDULE_DATE:-} ]]; then
  echo '用法：mail-schedule-run.sh [--dry-run]（仅预演可指定 MAIL_SCHEDULE_DATE）' >&2; exit 2
fi
[[ $TODAY =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && -r $SCHED && -r $LEDGER ]] || exit 2
mkdir -p "$LOGDIR" || exit 2
exec 9>"$LOGDIR/runner.lock" || exit 2
flock -n 9 || { echo '排期执行中' >&2; exit 1; }

# 每个排期名唯一。上一日已发的不能靠改期重发；依赖则必须是今日的投递记录。
recorded() {
  awk -F'\t' -v n="$1" '$2==n {found=1} END{exit !found}' "$LEDGER"
}

# 只认 send-gate 在所有 Result: 250 成功后记录的系列，不以 manual 行或仅有排期为依据。
series_sent_today() {
  [[ ! -e $LOGDIR/$1.inflight ]] &&
    awk -F'\t' -v n="$1" -v day="$TODAY" '
      $2==n && index($1,day)==1 && $5>0 && $6~/^<.*>$/ && $7~/[-]sent-.*\.txt$/ {found=1}
      END{exit !found}' "$LEDGER"
}

run_series() {
  local args=(--series "$path" --date "$TODAY" --cross-gate) send=(--yes) status fp
  # --status 核对的是原台账路径；额外确认当前 glob 没有多出新件，且排期名就是记账名。
  status=$(bash "$APP" --status --series "$path") || { printf '%s\n' "$status"; return 1; }
  fp=$(bash "$APP" --fingerprint --series "$path") || return 1
  if ! grep -Fxq "fingerprint: $fp" <<<"$status" || ! grep -Fq ", SERIES_NAME $name)" <<<"$status"; then
    echo "FAIL approved set or series name mismatch: $name"; return 1
  fi
  if [[ -n $tree && $tree != - ]]; then
    # --tree 模式在当前 checkout 真 apply；只解析到对象不代表 HEAD 正确。
    [[ -d $tree && $(git -C "$tree" rev-parse --show-toplevel) == "$REPO/$tree" &&
       $(git -C "$tree" rev-parse HEAD) == "$base" ]] || { echo "FAIL tree=$tree expected=$base"; return 1; }
    args+=(--tree "$REPO/$tree")
  fi
  [[ -n $base && $base != - ]] && args+=(--base "$base")
  bash "$GATE" check "${args[@]}" || return 1
  if (( DRY )); then
    send=(--dry-run --date "$TODAY")
  else
    [[ $(date -u +%F) == "$TODAY" ]] || return 1
    touch "$pending" || return 1
  fi
  bash "$GATE" send --series "$path" --cross-gate "${send[@]}"
}

run_reply() (
  local status tmp file fp
  # 审批锁保护台账；只发送同一次快照，不能让检查后对工作文件的修改进入 SMTP。
  exec 8>"$REPO/device/out/mail-approval.lock" || return 1
  flock -s 8 || return 1
  tmp=$(mktemp -d) || return 1
  trap 'rm -rf -- "$tmp"' EXIT
  [[ ${path##*/} == "$name" && $name == reply-* ]] || return 1
  mkdir "$tmp/$name" || return 1
  file="$tmp/$name/reply.txt"
  cp -- "$path/reply.txt" "$path/SEND.conf" "$tmp/$name/" || return 1
  python3 kernel/upstream/scripts/mail-draft-check.py --reply-name "$name" "$file" || return 1
  fp=$(bash "$APP" --fingerprint --series "$tmp/$name") || return 1
  status=$(bash "$APP" --status --series "$path") || { printf '%s\n' "$status"; return 1; }
  grep -Fxq 'status: approved' <<<"$status" && grep -Fxq "fingerprint: $fp" <<<"$status" &&
    grep -Fxq "artifacts: $path/reply.txt" <<<"$status" || return 1
  "$REPO/kernel/upstream/cpg/bin/upstream-gate" verify --kernel-reply --draft "$file" \
    --receipt "$LOGDIR/$name.reply.json" || return 1
  python3 kernel/upstream/scripts/mail-sub-check.py --preflight "$tmp/$name/SEND.conf" || return 1
  python3 - "$file" "$LEDGER" "$name" "$TODAY" "$DRY" "$SENDMAIL" "$pending" <<'PY'
import datetime, email.parser, email.utils, re, subprocess, sys
from pathlib import Path
from kernel.upstream.scripts.send import rate

file, ledger, name, day, dry, sender, pending = sys.argv[1:]
with open(file, 'rb') as f:
    msg = email.parser.BytesHeaderParser().parse(f)
headers = msg.get_all('To', []) + msg.get_all('Cc', [])
rcpts = [a.lower() for _, a in email.utils.getaddresses(headers) if a]
blacklist = Path(ledger).with_name('mail-rcpt-blacklist.tsv').read_text().splitlines()
if set(rcpts) & {s.split('\t')[0].strip().lower() for s in blacklist} or len(rcpts) != len(set(rcpts)):
    sys.exit('blacklisted or duplicate recipient')
rcpts.sort()
if not rcpts or rate.event_kind(name) != 'reply':
    sys.exit('invalid reply name or recipients')
subprocess.run([sys.executable, rate.__file__, '--check', '--shadow-kind', 'reply', '--ledger', ledger,
                '--series', name, '--date', day, '--to', ','.join(rcpts)], check=True)
cmd = [sys.executable, sender, file]
if dry == '1':
    sys.exit(subprocess.call(cmd))  # send-mail-ustc.py 默认仅预演
if dry != '0' or datetime.datetime.now(datetime.timezone.utc).date().isoformat() != day:
    sys.exit('UTC date changed')
Path(pending).touch(exist_ok=False)
result = subprocess.run(cmd + ['--send'], stdout=subprocess.PIPE, text=True)
print(result.stdout, flush=True)
result.check_returncode()
mids = re.findall(r'^Message-ID: (<[^<>@\s]+@[^<>@\s]+>)$', result.stdout, re.M)
if len(mids) != 1 or any(r['msgid_first'] == mids[0] for r in rate.read_ledger(Path(ledger))):
    sys.exit('missing or ambiguous reply Message-ID; inspect log before retry')
row = dict(utc=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
           series=name, keys=sorted(rate.keys_for(rcpts, name)), addresses=rcpts,
           n_msg='1', msgid_first=mids[0], source='schedule:reply')
with open(ledger, 'a', encoding='utf-8') as f:
    f.write(rate.fmt_row(row) + '\n')
PY
)

run_item() {
  case "$kind" in
    series) run_series ;;
    reply) run_reply ;;
    *) echo "FAIL unknown kind=$kind for $name"; return 1 ;;
  esac
}

rc=0
declare -A preview=()
while IFS=$'\t' read -r day kind path base name tree after; do
  [[ $day == "$TODAY" ]] || continue
  [[ $name =~ ^[a-zA-Z0-9._-]+$ ]] || exit 2
  pending="$LOGDIR/$name.inflight"
  if [[ -e $pending ]]; then
    echo "FAIL $name（上次发送或记账未确认，先核对日志：$pending）"; rc=1; continue
  fi
  if recorded "$name"; then echo "SKIP $name（已有实发记录）"; continue; fi
  if [[ $kind == reply && -z $after ]]; then
    echo "FAIL $name（缺 after_series 列；独立回信须显式填 -）"; rc=1; continue
  fi
  if [[ -n $after && $after != - ]] && ! series_sent_today "$after" && [[ -z ${preview[$after]:-} ]]; then
    echo "FAIL $name（前置系列 $after 没有当日成功记录）"; rc=1; continue
  fi
  log="$LOGDIR/${TODAY}-${name}.log"
  if (( DRY )); then log="$LOGDIR/${TODAY}-${name}-dry.log"; fi
  echo "== $kind $name UTC=$TODAY tree=${tree:--} after=${after:--} log=$log"
  if ! run_item </dev/null >>"$log" 2>&1; then
    echo "FAIL $kind $name（先读日志，勿盲目重试）"; rc=1; continue
  fi
  if (( DRY )); then
    if [[ $kind == series ]]; then preview[$name]=1; fi
    echo "DRY $kind $name"
  elif recorded "$name"; then
    rm -f -- "$pending" || exit 1
    echo "SENT $kind $name"
  else
    echo "FAIL $name（发送后无当日记录，勿重发）"; rc=1
  fi
done < "$SCHED"
exit "$rc"
