#!/usr/bin/env bash
# scripts/send/gate.sh — 邮件投递唯一入口（TASKS/UPSTREAM.md §7；契约 = .pi/plans/2026-12-12-send-gate-unify/PLAN.md §1）。
#
# 为什么存在（2026-12-12 用户裁定：一个入口、一份状态）：
#   此前投递面 = `patches/upstream/<系列>/SEND.sh` 自己复制三道门（preflight receipt / 用户批准 /
#   频率），35 个副本质量不一 —— `aw88461-v2-20261220/SEND.sh --yes` 不读 receipt/批准/频率；
#   审批指纹不含 SEND.conf ⇒ 批准后改 CC 不失效。本脚本把三道门收成**一处硬序**，系列只留 3 行 shim。
#
# 系列规格 = `<系列目录>/SEND.conf`（shell KEY=value，本脚本直接 source）：
#   SERIES_NAME   频率门族名（send-rate 的 family: 键；不写 = 目录名）
#   TO / CC       收件面（逗号分隔；改这里 ⇒ 审批指纹 stale ⇒ 旧批准作废）
#   FROM          可选，真实 From 头（不写 = git send-email 默认身份）
#   PATCH_GLOB    可选，相对系列目录的 glob（不写 = 先根目录 *.patch，为空才回退 series/*.patch）
#   PATCH_VERSION 可选，投递版本号 N ⇒ 每封 Subject 必须含 `[PATCH vN`（版本没同步就判红）
#
# 子命令（退出码：0 通过 / 1 门拒 / 2 用法或环境错）：
#   check   跑 preflight 全门 + 频率门，写 receipt `reports/artifacts/send-gate/<dir>-<UTC>.txt`；
#           透传 preflight 参数：--tree <pristine> --base <tag> --allow-verbose=<理由>
#                                --with-blob-drift / --blob-drift-strict（G7 可选网络门）；
#           频率门可给 --date YYYY-MM-DD（默认今天；间隔层仍用真实 now，见 send-rate 已知脾气）。
#           绿 = 末尾 `PREFLIGHT_OK <SERIES_NAME> <receipt> <UTC>`，红 = 只印 `PREFLIGHT_FAIL`；不发信。
#           preflight 以 `--no-rcpt` 跑（SEND.sh 已退役成 shim，地址在 SEND.conf）；
#           要做 SMTP 收件人探针（G4）加 `--rcpt`（联网但不是发信）。
#   request 生成待发摘要（device/out/mail-<UTC日期>/APPROVAL-REQUEST-<名>-<指纹>.md）并记 pending。
#           回信先验整信严格回执，再展示全文和所有收件人；同版明确同意只登记一次。
#   approve 只有 `--by <user>` 且当前指纹 = 台账指纹才把 pending 改 approved（内容变了就拒）。
#   status  只读：receipt 新鲜度 + 批准状态 + 频率门三项读数。
#   send    **硬序、无 force**：① 新鲜 receipt（<24h、无 VERDICT: FAIL）② approval approved 且指纹一致
#           ③ 当天频率 clear ④ 批量 `git send-email` ⑤ 每封 `Result: 250` 断言 ⑥ 自动 record。
#           **默认 dry-run**（不真发）：不带 `--yes` = 只跑 ①–③ + `git send-email --dry-run`；
#           真发必须显式 `--yes`（与旧 SEND.sh 同口径：无参 = dry-run，--yes = 真发）。
#           2026-12-12 事故后硬化：`SEND_GATE_TEST=1` 时真发还必须给 `--smtp-server=<本地 sink>`，
#           否则直接 exit 2（全局 sendemail.* 会把信真发出去 —— 事故就是这么发生的）。
#   record  从发送日志补记频率台账（默认取最新 `<dir>-sent-*.txt`；`--log <path>` 指定）。
#   init    为系列生成 SEND.conf 骨架（已存在则拒，不覆盖）。
#   selftest 转发 scripts/send/selftest.sh（本地 SMTP sink；8 条阴性控制 + 1 条正例）。
#
# 用法:
#   scripts/send-gate.sh check  --series <dir> [--base <tag|sha>] [--tree <pristine>] [--allow-verbose=<理由>] [--with-blob-drift|--blob-drift-strict] [--date YYYY-MM-DD] [--rcpt]
#   scripts/send-gate.sh approve --series <dir> --by <user> [--confirmed-fingerprint <展示版回信指纹> --note <同意来源>]
#   scripts/send-gate.sh send --series patches/upstream/<dir> [--yes] [--dry-run]
#   scripts/send-gate.sh init --series <dir> --to <a,b> --cc <c,d> [--from <From 头>] [--name <SERIES_NAME>]
#   scripts/send-gate.sh record --series <dir> [--log <发送日志>]
#   scripts/send-gate.sh selftest
#
# 环境（自测/隔离开关，生产不需要）：
#   SEND_LOG_LEDGER       频率台账路径（默认 versions/send-log.tsv）
#   SEND_APPROVAL_LEDGER  批准台账路径（默认 versions/send-approvals.tsv；approval.sh 读）
#   SEND_GATE_SENDEMAIL_EXTRA  追加给 git send-email 的参数（自测用本地 SMTP sink）
set -uo pipefail

SELF_DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
PRE="$SELF_DIR/preflight.sh"
APP="$SELF_DIR/approval.sh"
RATE="$SELF_DIR/rate.py"

REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in a git repo" >&2; exit 2; }
# pre-commit hook 导出的 GIT_DIR/GIT_INDEX_FILE 会让后续 git 调用拿错仓（PITFALLS #874）。
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH

GATE_RECEIPT_DIR="$REPO/device/reports/artifacts/send-gate"
SEND_LOG_DIR="$GATE_RECEIPT_DIR/logs"
SEND_LOG_LEDGER="${SEND_LOG_LEDGER:-$REPO/kernel/upstream/versions/send-log.tsv}"

CMD=""; SERIES_ARG=""; DRY_RUN=1 RCPT_PROBE=0 YES=0
BY="" NOTE="" LOG_ARG="" CONFIRMED_FP=""
BASE_ARG="" TREE_ARG="" ALLOW_VERBOSE="" DATE_ARG=""
BLOB_DRIFT=0 BLOB_DRIFT_STRICT=0
NO_DUP_CHECK=0 DUP_ALLOW=""
NO_CROSS_GATE="${ELDEN_NO_CROSS_GATE:-0}"
OVERRIDE_REASON=""
INIT_TO="" INIT_CC="" INIT_FROM="" INIT_NAME=""

usage() { sed -n '2,/^set -uo pipefail/p' "$0" | sed '$d'; exit "${1:-2}"; }
env_err() { echo "❌ $*" >&2; exit 2; }      # 用法 / 环境
gate_refuse() { echo "❌ $*" >&2; exit 1; }  # 门拒（拒发）

while [ $# -gt 0 ]; do
  case "$1" in
    check|request|approve|status|send|record|init|selftest)
      [ -z "$CMD" ] || env_err "只接受一个子命令（已给 $CMD）"
      CMD=$1; shift ;;
    --series) SERIES_ARG="${2:?--series 需要目录}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --yes) YES=1; DRY_RUN=0; shift ;;
    --rcpt) RCPT_PROBE=1; shift ;;
    --confirmed-fingerprint) CONFIRMED_FP="${2:?缺展示版指纹}"; shift 2 ;;
    --by) BY="${2:?--by 需要用户名}"; shift 2 ;;
    --note) NOTE="${2:?--note 需要文本}"; shift 2 ;;
    --log) LOG_ARG="${2:?--log 需要路径}"; shift 2 ;;
    --base) BASE_ARG="${2:?--base 需要 git tag/commit}"; shift 2 ;;
    --tree) TREE_ARG="${2:?--tree 需要 pristine 树路径}"; shift 2 ;;
    --allow-verbose=*) ALLOW_VERBOSE="${1#*=}"; shift ;;
    --with-blob-drift) BLOB_DRIFT=1; shift ;;
    --blob-drift-strict) BLOB_DRIFT=1; BLOB_DRIFT_STRICT=1; shift ;;
    --no-dup-check) NO_DUP_CHECK=1; shift ;;
    --dup-allow=*) DUP_ALLOW="${1#*=}"; shift
                   [ -n "$DUP_ALLOW" ] || env_err "--dup-allow needs a non-empty reason" ;;
    --no-cross-gate) NO_CROSS_GATE=1; shift ;;
    --cross-gate) NO_CROSS_GATE=0; shift ;;
    --override-reason) OVERRIDE_REASON="${2:?--override-reason 需要理由}"; shift 2 ;;
    --override-reason=*) OVERRIDE_REASON="${1#*=}"; shift ;;
    --date) DATE_ARG="${2:?--date 需要 YYYY-MM-DD}"; shift 2 ;;
    --to) INIT_TO="${2:?--to 需要地址}"; shift 2 ;;
    --cc) INIT_CC="${2:?--cc 需要地址}"; shift 2 ;;
    --from) INIT_FROM="${2:?--from 需要 From 头}"; shift 2 ;;
    --name) INIT_NAME="${2:?--name 需要 SERIES_NAME}"; shift 2 ;;
    -h|--help) usage 0 ;;
    *) echo "unknown arg: $1" >&2; usage 2 ;;
  esac
done
[ -n "$CMD" ] || usage 2
[ -z "$CONFIRMED_FP" ] || [ "$CMD" = approve ] || env_err "--confirmed-fingerprint 仅用于 approve"
[ "$CMD" = selftest ] && exec bash "$SELF_DIR/selftest.sh"
[ -n "$SERIES_ARG" ] || env_err "缺 --series patches/upstream/<dir>"

# ---------- 系列规格 / 件发现 ----------
SERIES_DIR=""; SERIES_REL=""; DIRNAME=""; CONF=""
SERIES_NAME=""; TO=""; CC=""; FROM=""; PATCH_GLOB=""; PATCH_VERSION=""
ALLOW_EMPTY=0   # init 才能空：先立规格再放件
if [ "$CMD" = init ]; then ALLOW_EMPTY=1; fi
declare -a PATCHES=()

resolve_series() {
  local d
  if [ -d "$SERIES_ARG" ]; then d=$SERIES_ARG
  elif [ -d "$REPO/$SERIES_ARG" ]; then d=$REPO/$SERIES_ARG
  else env_err "series 目录不存在：$SERIES_ARG"; fi
  SERIES_DIR=$(cd "$d" && pwd) || env_err "进不去 $d"
  DIRNAME=$(basename "$SERIES_DIR")
  case "$SERIES_DIR" in
    "$REPO"/*) SERIES_REL=${SERIES_DIR#"$REPO"/} ;;
    *) SERIES_REL=$SERIES_DIR ;;
  esac
  CONF="$SERIES_DIR/SEND.conf"
  SERIES_NAME=$DIRNAME
  if [ ! -f "$CONF" ]; then
    [ "$ALLOW_EMPTY" = 1 ] && return 0
    echo "❌ 系列缺 SEND.conf：$SERIES_REL" >&2
    echo "   系列规格（TO/CC/SERIES_NAME/PATCH_GLOB）只写 SEND.conf；先 scripts/send-gate.sh init --series $SERIES_REL --to <a> --cc <b>" >&2
    exit 2
  fi
  # reply-* 只用审批脚本的数据解析器；不在这里执行 SEND.conf。
  if [[ $DIRNAME == reply-* ]]; then
    PATCH_GLOB=reply.txt
    return 0
  fi
  local cname cto ccc cfrom cglob cver
  { IFS= read -r cname; IFS= read -r cto; IFS= read -r ccc; IFS= read -r cfrom
    IFS= read -r cglob; IFS= read -r cver; } \
    < <(bash -c 'set +eu; . "$1" >/dev/null 2>&1; printf "%s\n" "${SERIES_NAME-}" "${TO-}" "${CC-}" "${FROM-}" "${PATCH_GLOB-}" "${PATCH_VERSION-}"' _ "$CONF") \
    || env_err "SEND.conf 读不出：$CONF"
  TO=$cto CC=$ccc FROM=$cfrom PATCH_GLOB=$cglob PATCH_VERSION=$cver
  [ -n "$cname" ] && SERIES_NAME=$cname
}

discover_patches() {
  local -a raw=()
  local f
  if [ -n "$PATCH_GLOB" ]; then
    while IFS= read -r f; do [ -n "$f" ] && raw+=("$SERIES_DIR/$f"); done \
      < <(cd "$SERIES_DIR" && compgen -G "$PATCH_GLOB" 2>/dev/null | sort)
  fi
  # 件发现（契约 §1）：根目录 *.patch 为空才回退 series/*.patch；顺序按文件名排序。
  if [ ${#raw[@]} -eq 0 ]; then
    while IFS= read -r f; do [ -n "$f" ] && raw+=("$SERIES_DIR/$f"); done \
      < <(cd "$SERIES_DIR" && compgen -G "*.patch" 2>/dev/null | sort)
  fi
  if [ ${#raw[@]} -eq 0 ] && [ -d "$SERIES_DIR/series" ]; then
    while IFS= read -r f; do [ -n "$f" ] && raw+=("$SERIES_DIR/$f"); done \
      < <(cd "$SERIES_DIR" && compgen -G "series/*.patch" 2>/dev/null | sort)
  fi
  [ ${#raw[@]} -gt 0 ] || {
    [ "$ALLOW_EMPTY" = 1 ] && return 1
    env_err "没有可投出件：$SERIES_REL（PATCH_GLOB=${PATCH_GLOB:-未设}，根目录与 series/ 都没有 .patch）"
  }
  mapfile -t PATCHES < <(printf '%s\n' "${raw[@]}" | sort -u)
  # cover 必须在首位（send-email 的邮件线程顺序靠它：00/N 打头）。
  local i cover=-1
  for i in "${!PATCHES[@]}"; do
    case "$(basename "${PATCHES[$i]}")" in *cover-letter*) cover=$i ;; esac
  done
  if [ "$cover" -gt 0 ]; then
    PATCHES=("${PATCHES[$cover]}" "${PATCHES[@]:0:$cover}" "${PATCHES[@]:$((cover + 1))}")
  fi
  for f in "${PATCHES[@]}"; do [ -f "$f" ] || env_err "投出件不存在：$f"; done
}

fp_now() { bash "$APP" --fingerprint --series "$SERIES_DIR" 2>/dev/null; }

# ---------- ① receipt ----------
# 最新一份「绿且新鲜」的 gate receipt：末尾 PREFLIGHT_ 行 = PREFLIGHT_OK <SERIES_NAME> ...、
# 全文无 `VERDICT: FAIL`、date_utc（缺则文件名里的 UTC）年龄 < 24 h。
receipt_latest() { # $1 = fresh|any
  local f last ts age
  [ -d "$GATE_RECEIPT_DIR" ] || return 1
  while IFS= read -r f; do
    last=$(awk -v n="$SERIES_NAME" '($1=="PREFLIGHT_OK"||$1=="PREFLIGHT_FAIL") && $2==n { l=$0 } END { if (l!="") print l }' "$f")
    if [ "$1" = fresh ]; then
      case "$last" in "PREFLIGHT_OK $SERIES_NAME "*) ;; *) continue ;; esac
      # 只看**非注释行**：本文件自己的头注释就写着判据串（`全文无 VERDICT: FAIL`），
      # 直接 grep 全文会把每份 receipt 都当成红件 ⇒ send 永远卡在 ①（2026-12-12 实测）。
      grep -v '^#' "$f" | grep -q 'VERDICT: FAIL' && continue
      ts=$(sed -n 's/^date_utc: \([0-9]\{8\}T[0-9]\{6\}Z\)$/\1/p' "$f" | head -1)
      [ -n "$ts" ] || ts=$(basename "$f" .txt | sed -n 's/.*-\([0-9]\{8\}T[0-9]\{6\}Z\)$/\1/p')
      [ -n "$ts" ] || continue
      age=$(( $(date -u +%s) - $(date -u -d "${ts:0:4}-${ts:4:2}-${ts:6:2} ${ts:9:2}:${ts:11:2}:${ts:13:2}" +%s 2>/dev/null || echo 0) ))
      [ "$age" -ge 0 ] && [ "$age" -lt 86400 ] || continue
    else
      [ -n "$last" ] || continue
    fi
    printf '%s\n' "$f"; return 0
  done < <(find "$GATE_RECEIPT_DIR" -maxdepth 1 -name "$DIRNAME-*.txt" -printf '%T@ %p\n' 2>/dev/null \
             | sort -rn | cut -d' ' -f2-)
  return 1
}

# ---------- ③ 频率 ----------
rate_check() { # 读 conf 收件面；stdout = 判定输出；rc = rate.py 退出码
  if [ -z "$TO$CC" ]; then
    echo "SEND.conf 未写 TO/CC ⇒ 频率门无法判定（不假绿）"
    return 2
  fi
  local -a rate_args=(--check --shadow-kind series --to "$TO" --cc "$CC" --series "$SERIES_NAME" --ledger "$SEND_LOG_LEDGER")
  [ -n "$DATE_ARG" ] && rate_args+=(--date "$DATE_ARG")
  [ -n "$OVERRIDE_REASON" ] && rate_args+=(--override-reason "$OVERRIDE_REASON")
  timeout -k 5 180 python3 "$RATE" "${rate_args[@]}" 2>&1
}

# ---------- ④ 发前断言（Subject 编号/版本、纯 ASCII）----------
subject_of() {
  awk '
    /^Subject: / { sub(/^Subject: /, ""); s = $0; f = 1; next }
    f && /^[ \t]/ { sub(/^[ \t]+/, " "); s = s $0; next }
    f { exit }
    END { if (f) print s }
  ' "$1"
}

assert_subjects() {
  local cover=0 n total i=0 p subj tag denom
  for p in "${PATCHES[@]}"; do
    case "$(basename "$p")" in *cover-letter*) cover=$((cover + 1)) ;; esac
  done
  total=$(( ${#PATCHES[@]} - cover ))
  for p in "${PATCHES[@]}"; do
    i=$((i + 1))
    subj=$(subject_of "$p")
    tag=$(printf '%s\n' "$subj" | grep -oE '\[PATCH[^]]*\]' | head -1)
    [ -n "$tag" ] || gate_refuse "$(basename "$p") 的 Subject 缺 [PATCH ...] 标注（PITFALLS #812）"
    if [ -n "$PATCH_VERSION" ]; then
      case "$tag" in
        "[PATCH v$PATCH_VERSION "*) ;;
        "[PATCH v$PATCH_VERSION]") ;;
        *) gate_refuse "$(basename "$p") Subject 版本与 SEND.conf PATCH_VERSION=$PATCH_VERSION 不符：$tag" ;;
      esac
    fi
    denom=$(printf '%s\n' "$tag" | sed -n 's/.*[0-9]\+ *\/ *\([0-9]\+\).*/\1/p')
    if [ -n "$denom" ]; then
      [ "$((10#$denom))" -eq "$total" ] \
        || gate_refuse "$(basename "$p") Subject 编号与系列枚数不符：$tag（本系列 $total 枚非 cover）"
    else
      [ "$total" -eq 1 ] \
        || gate_refuse "$(basename "$p") Subject 缺 n/N 编号：$tag（本系列 $total 枚非 cover；PITFALLS #812）"
    fi
  done
}

assert_ascii() {
  local p bad
  for p in "${PATCHES[@]}"; do
    bad=$(awk '/^---$/{exit} {print}' "$p" | LC_ALL=C grep -nP '[^\x00-\x7F]' | head -3)
    [ -z "$bad" ] || gate_refuse "$(basename "$p") 的 Subject/commit message 含非 ASCII 字符（上游要求纯 ASCII）：$bad"
  done
}

# ---------- 子命令 ----------
do_check() {
  mkdir -p "$GATE_RECEIPT_DIR"
  local utc; utc=$(date -u +%Y%m%dT%H%M%SZ)
  local receipt="$GATE_RECEIPT_DIR/$DIRNAME-$utc.txt"
  local pf_log rate_log; pf_log=$(mktemp) || env_err "mktemp 失败"; rate_log=$(mktemp) || env_err "mktemp 失败"

  local -a pf_args=(--series "$SERIES_DIR")
  [ "$RCPT_PROBE" = 1 ] && pf_args+=(--send-sh "$SERIES_DIR/SEND.sh")
  [ "$RCPT_PROBE" = 0 ] && pf_args+=(--no-rcpt)
  [ -n "$TREE_ARG" ] && pf_args+=(--tree "$TREE_ARG")
  [ -n "$BASE_ARG" ] && pf_args+=(--base "$BASE_ARG")
  [ -n "$ALLOW_VERBOSE" ] && pf_args+=(--allow-verbose="$ALLOW_VERBOSE")
  [ "$BLOB_DRIFT" = 1 ] && pf_args+=(--with-blob-drift)
  [ "$BLOB_DRIFT_STRICT" = 1 ] && pf_args+=(--blob-drift-strict)
  [ "$NO_DUP_CHECK" = 1 ] && pf_args+=(--no-dup-check)
  [ -n "$DUP_ALLOW" ] && pf_args+=(--dup-allow="$DUP_ALLOW")
  [ "$NO_CROSS_GATE" = 1 ] && pf_args+=(--no-cross-gate)
  echo "== check：$SERIES_REL（SERIES_NAME=$SERIES_NAME，${#PATCHES[@]} 件）"
  echo "   preflight：${pf_args[*]}（G4 收件人探针 = $([ "$RCPT_PROBE" = 1 ] && echo on || echo 'off（--rcpt 打开）')）"
  timeout -k 10 1800 bash "$PRE" "${pf_args[@]}" >"$pf_log" 2>&1; local pf_rc=$?

  local rate_rc=0
  rate_check >"$rate_log" 2>&1; rate_rc=$?

  local fp; fp=$(fp_now) || fp="（算不出：件缺失）"
  local fail=0
  [ "$pf_rc" -eq 0 ] || fail=1
  [ "$rate_rc" -eq 0 ] || fail=1

  {
    printf '# send-gate receipt — scripts/send/gate.sh check（唯一入口；契约 .pi/plans/2026-12-12-send-gate-unify/PLAN.md §1）\n'
    printf '# 判据 = 末尾 `PREFLIGHT_OK <SERIES_NAME> <receipt> <UTC>` + 全文（非注释行）无 VERDICT: FAIL + date_utc < 24 h\n'
    printf 'series: %s\n' "$DIRNAME"
    printf 'series_name: %s\n' "$SERIES_NAME"
    printf 'series_dir: %s\n' "$SERIES_REL"
    printf 'date_utc: %s\n' "$utc"
    printf 'fingerprint: %s\n' "$fp"
    printf 'patch_count: %s\n' "${#PATCHES[@]}"
    local p
    for p in "${PATCHES[@]}"; do printf '  %s\n' "${p#"$SERIES_DIR"/}"; done
    printf 'send_conf: %s\n' "$(relpath "$CONF")"
    printf 'preflight_cmd: bash %s %s\n' "$PRE" "${pf_args[*]}"
    printf 'preflight_rc: %s\n' "$pf_rc"
    printf 'rate_cmd: python3 %s --check --shadow-kind series --to <SEND.conf TO> --cc <SEND.conf CC> --series %s%s\n' \
      "$RATE" "$SERIES_NAME" "${DATE_ARG:+ --date $DATE_ARG}"
    printf 'rate_rc: %s\n' "$rate_rc"
    printf '\n---- preflight 输出（PREFLIGHT_* 行已剔除：本文件只认末尾那一行 verdict）----\n'
    grep -v '^PREFLIGHT_' "$pf_log" || true
    printf '\n---- send-rate ----\n'
    cat "$rate_log"
    printf '\n---- verdict ----\n'
    if [ "$fail" -eq 0 ]; then
      printf 'VERDICT: OK（preflight + 频率门全绿 ⇒ 可进入 request/approve → send）\n'
      printf 'PREFLIGHT_OK %s %s %s\n' "$SERIES_NAME" "$receipt" "$utc"
    else
      printf 'VERDICT: FAIL（preflight_rc=%s rate_rc=%s ⇒ 拒发）\n' "$pf_rc" "$rate_rc"
      printf 'PREFLIGHT_FAIL %s %s %s\n' "$SERIES_NAME" "$receipt" "$utc"
    fi
  } > "$receipt"

  grep -v '^PREFLIGHT_' "$pf_log" | tail -40 | sed 's/^/  /'
  sed 's/^/  /' "$rate_log"
  rm -f "$pf_log" "$rate_log"
  echo "receipt: $receipt"
  if [ "$fail" -eq 0 ]; then
    echo "PREFLIGHT_OK $SERIES_NAME $receipt $utc"
    exit 0
  fi
  echo "PREFLIGHT_FAIL $SERIES_NAME $receipt $utc"
  exit 1
}

relpath() {
  case "$1" in
    "$REPO"/*) printf '%s\n' "${1#"$REPO"/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

do_request() {
  echo "== request：$SERIES_REL（SERIES_NAME=$SERIES_NAME）"
  [[ $PATCH_GLOB == reply.txt ]] || echo "   指纹：$(fp_now || echo 算不出)"
  local -a args=(--request --series "$SERIES_DIR")
  [ -n "$NOTE" ] && args+=(--note "$NOTE")
  [ -n "$OVERRIDE_REASON" ] && args+=(--override-reason "$OVERRIDE_REASON")
  bash "$APP" "${args[@]}"
  exit $?
}

do_approve() {
  [ -n "$BY" ] || env_err "approve 需要 --by <用户名>（= 谁批的）"
  local -a args=(--approve --series "$SERIES_DIR" --by "$BY")
  [ -z "$CONFIRMED_FP" ] || args+=(--confirmed-fingerprint "$CONFIRMED_FP")
  [ -n "$NOTE" ] && args+=(--note "$NOTE")
  [ -n "$OVERRIDE_REASON" ] && args+=(--override-reason "$OVERRIDE_REASON")
  bash "$APP" "${args[@]}"
  exit $?
}

do_status() {
  local r
  echo "== status：$SERIES_REL（SERIES_NAME=$SERIES_NAME）"
  if r=$(receipt_latest fresh); then
    echo "✓ receipt：$r（绿且新鲜 <24 h）"
  else
    if r=$(receipt_latest any); then
      echo "✗ receipt：无新鲜绿件（最新一份：$r）⇒ 需 scripts/send-gate.sh check --series $SERIES_REL"
    else
      echo "✗ receipt：一份都没有 ⇒ 先 scripts/send-gate.sh check --series $SERIES_REL"
    fi
  fi
  echo "-- approval --"
  bash "$APP" --status --series "$SERIES_DIR"
  local app_rc=$?
  echo "-- rate --"
  rate_check | sed 's/^/  /'
  local rate_rc=$?
  echo "-- 结论：$( [ "$app_rc" -eq 0 ] && [ "$rate_rc" -eq 0 ] && r=$(receipt_latest fresh) \
    && echo '可发（三道门现态全绿）' || echo '不可发（见上；send 会逐门拒）')"
  exit 0
}

do_send() {
  echo "== send：$SERIES_REL（SERIES_NAME=$SERIES_NAME，${#PATCHES[@]} 件，$( [ "$DRY_RUN" = 1 ] && echo 'dry-run（默认；真发要 --yes）' || echo '真发 --yes' )）"
  echo "   TO: $TO"
  echo "   CC: $CC"
  echo "   指纹：$(fp_now || echo 算不出)"

  # 闸 0（2026-12-12 事故后硬化）：SEND_GATE_TEST=1 冒充“测试”但把信真发出去的路径一律先断。
  # 事故现场 = 临时仓里跑 send，git 的 sendemail.* 走**全局配置**（smtp.ustc.edu.cn）⇒ 4 封真信。
  if [ "${SEND_GATE_TEST:-0}" = 1 ] && [ "$DRY_RUN" = 0 ]; then
    case "${SEND_GATE_SENDEMAIL_EXTRA:-}" in
      *--smtp-server=*) ;;
      *) env_err "SEND_GATE_TEST=1 要求真发时给 --smtp-server=<本地 sink>（SEND_GATE_SENDEMAIL_EXTRA）；不给就是拿全局 sendemail.* 真发，拒绝" ;;
    esac
  fi

  # ① fresh receipt
  local receipt
  receipt=$(receipt_latest fresh) \
    || gate_refuse "① 缺新鲜 preflight receipt（要求 <24 h、含 PREFLIGHT_OK $SERIES_NAME、无 VERDICT: FAIL）⇒ 先 scripts/send-gate.sh check --series $SERIES_REL"
  echo "✓ ① receipt 绿且新鲜：$receipt"

  # ② approval：approved + 指纹一致（含 SEND.conf）
  local app_out app_rc
  app_out=$(bash "$APP" --status --series "$SERIES_DIR" 2>&1); app_rc=$?
  if [ "$app_rc" -ne 0 ]; then
    printf '%s\n' "$app_out" | sed 's/^/  /'
    gate_refuse "② 未获批准或批准后内容已变（approval --status rc=$app_rc）⇒ request/approve 后重来（approved 且指纹一致才可发）"
  fi
  echo "✓ ② 用户批准有效且指纹一致：$(printf '%s\n' "$app_out" | grep '^fingerprint:' | head -1)"

  # ③ 频率
  local rate_out
  rate_out=$(rate_check); local rate_rc=$?
  printf '%s\n' "$rate_out" | sed 's/^/  /'
  [ "$rate_rc" -eq 0 ] || gate_refuse "③ 频率门拒（rc=$rate_rc）：同日同域/列表/系列族已发过，或节奏层（目标列表 7 天 ≤2、同族间隔 ≥2 天）已满；等窗口滑过"
  echo "✓ ③ 频率门 clear（SERIES_NAME=$SERIES_NAME）"

  # ④ 发前断言（Subject 编号/版本、纯 ASCII）
  assert_subjects
  assert_ascii
  echo "✓ ④ Subject 编号/版本与 ASCII 断言通过"

  # ④b cross_gate receipt 绑定校验（仅当 receipt 含 cross_gate: 行；backward-compatible）
  local cg_line cg_receipt cg_sha cg_out
  cg_line=$(grep '^cross_gate:' "$receipt" | tail -1 || true)
  if [ -n "$cg_line" ]; then
    cg_receipt=$(printf '%s\n' "$cg_line" | awk '{print $2}')
    cg_sha=$(printf '%s\n' "$cg_line" | awk '{print $3}')
    [ -f "$cg_receipt" ] || gate_refuse "④b cross_gate receipt 不存在：$cg_receipt"
    [ "$(sha256sum "$cg_receipt" | awk '{print $1}')" = "$cg_sha" ] \
      || gate_refuse "④b cross_gate receipt sha 不符（篡改或旧 receipt）"
    cg_out=$(timeout -k 5 60 cpg upstream verify --receipt "$cg_receipt" --series "$SERIES_DIR" 2>&1) \
      || gate_refuse "④b cross_gate 校验失败：$cg_out"
    echo "✓ ④b cross_gate receipt 校验通过（series hash / TTL 一致）"
  fi

  # ⑤ 批量 git send-email
  local -a cmd=(git send-email --confirm=never --no-annotate)
  if [ -n "$FROM" ]; then cmd+=(--from="$FROM"); fi
  cmd+=(--to="$TO")
  if [ -n "$CC" ]; then cmd+=(--cc="$CC"); fi
  if [ -n "${SEND_GATE_SENDEMAIL_EXTRA:-}" ]; then
    local -a extra=()
    read -r -a extra <<< "$SEND_GATE_SENDEMAIL_EXTRA"
    cmd+=("${extra[@]}")
  fi
  mkdir -p "$SEND_LOG_DIR"
  local utc; utc=$(date -u +%Y%m%dT%H%M%SZ)
  local rc n
  if [ "$DRY_RUN" = 1 ]; then
    local dlog="$SEND_LOG_DIR/$DIRNAME-dry-run-$utc.txt"
    timeout -k 5 300 "${cmd[@]}" --dry-run "${PATCHES[@]}" >"$dlog" 2>&1; rc=$?
    grep -E '^(Subject|Message-ID|RCPT TO)' "$dlog" | sed 's/^/  /'
    if [ "$rc" -ne 0 ]; then tail -20 "$dlog"; gate_refuse "⑤ git send-email --dry-run 失败（rc=$rc）：$dlog"; fi
    echo "✓ ⑤ dry-run 通过（未发信、未写台账）：$dlog"
    if [ "$YES" != 1 ]; then
      echo "   提示：本次是默认 dry-run；确实要发才加 --yes（无 force 开关，三道门还得全绿）"
    fi
    exit 0
  fi
  local log="$SEND_LOG_DIR/$DIRNAME-sent-$utc.txt"
  timeout -k 10 1800 "${cmd[@]}" "${PATCHES[@]}" >"$log" 2>&1; rc=$?
  tail -6 "$log"
  n=$(grep -c '^Result: 250' "$log" || true)
  if [ "$rc" -ne 0 ] || [ "$n" -ne "${#PATCHES[@]}" ]; then
    gate_refuse "⑤ 发送未绿：rc=$rc，Result: 250 × $n（期望 ${#PATCHES[@]}）⇒ 不要盲目重试（PITFALLS #803），先读 $log 原文"
  fi
  echo "✓ ⑤ ${n} 封各自 Result: 250（$log）"

  # ⑥ 自动记录频率台账
  local rec_out rec_rc
  rec_out=$(timeout -k 5 120 python3 "$RATE" --record --from-log "$log" --series "$SERIES_NAME" \
    --ledger "$SEND_LOG_LEDGER" 2>&1); rec_rc=$?
  if [ "$rec_rc" -ne 0 ]; then
    printf '%s\n' "$rec_out" | sed 's/^/  /'
    gate_refuse "⑥ 邮件已发出，但频率台账记账失败（rc=$rec_rc）⇒ **不要重发**；先补记：scripts/send-gate.sh record --series $SERIES_REL --log $log"
  fi
  echo "✓ ⑥ $(printf '%s\n' "$rec_out" | head -1)"
  exit 0
}

do_record() {
  local log=$LOG_ARG
  if [ -z "$log" ]; then
    log=$(find "$SEND_LOG_DIR" -maxdepth 1 -name "$DIRNAME-sent-*.txt" -printf '%T@ %p\n' 2>/dev/null \
            | sort -rn | head -1 | cut -d' ' -f2-)
  fi
  [ -n "$log" ] && [ -f "$log" ] || env_err "找不到发送日志（$SEND_LOG_DIR/$DIRNAME-sent-*.txt）；用 --log <path> 指定"
  timeout -k 5 120 python3 "$RATE" --record --from-log "$log" --series "$SERIES_NAME" --ledger "$SEND_LOG_LEDGER"
  exit $?
}

do_init() {
  [ -f "$CONF" ] && env_err "SEND.conf 已存在：$(relpath "$CONF")（init 不覆盖；要改直接编辑）"
  [ -n "$INIT_TO" ] || env_err "init 需要 --to <地址,...>（收件面只写 SEND.conf）"
  [ -n "$INIT_CC" ] || env_err "init 需要 --cc <地址,...>（没有 Cc 就写 CC=\"\"）"
  local name=${INIT_NAME:-$DIRNAME}
  {
    printf '# SEND.conf —— %s 投递规格（scripts/send/gate.sh 读本文件；只写 KEY=value）\n' "$DIRNAME"
    printf '# 改 TO/CC/件集合 ⇒ 审批指纹 stale ⇒ 旧批准作废，重跑 check + request/approve。\n'
    printf 'SERIES_NAME=%s\n' "$name"
    printf 'TO="%s"\n' "$INIT_TO"
    printf 'CC="%s"\n' "$INIT_CC"
    if [ -n "$INIT_FROM" ]; then printf 'FROM="%s"\n' "$INIT_FROM"; else printf '#FROM="Name <addr@example.org>"\n'; fi
    printf '#PATCH_GLOB="series/0*.patch"\n'
    printf '#PATCH_VERSION=1\n'
  } > "$CONF"
  echo "✓ 写了 $(relpath "$CONF")（SERIES_NAME=$name）"
  echo "  下一步：① 填 TO/CC（逐字抄自 dry-run 通过的旧 SEND.sh 或真实发送记录）"
  echo "          ② scripts/send-gate.sh check --series $SERIES_REL"
  echo "          ③ scripts/send-gate.sh request --series $SERIES_REL → 把申请单呈给用户"
  echo "          ④ scripts/send-gate.sh approve --series $SERIES_REL --by <用户名> → send"
  exit 0
}

resolve_series
if [[ $PATCH_GLOB == reply.txt ]]; then
  case "$CMD" in
    request|approve) ;;
    check|send|record|init) env_err "原线程回信走 upstream-gate check --kind reply 与 mail-schedule-run.sh，不走补丁发送器" ;;
    status) exec bash "$APP" --status --series "$SERIES_DIR" ;;
  esac
fi
case "$CMD" in
  init) discover_patches || true ;;   # init 允许空件（先立规格再放件）
  *) discover_patches ;;
esac
case "$CMD" in
  check) do_check ;;
  request) do_request ;;
  approve) do_approve ;;
  status) do_status ;;
  send) do_send ;;
  record) do_record ;;
  init) do_init ;;
  *) usage 2 ;;
esac
