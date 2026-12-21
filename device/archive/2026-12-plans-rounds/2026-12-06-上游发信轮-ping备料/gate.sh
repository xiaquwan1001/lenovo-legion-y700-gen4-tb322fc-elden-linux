#!/usr/bin/env bash
# out/mail-20261209/gate.sh —— 12-09 上游 ping 备料轮的**拆分门禁**（8 条独立判据）。
#
# 只读本地文件 + 跑本地脚本：不联网、不发信、不写台账（唯一例外 = D7 的 /tmp 台账副本）。
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法/环境错。
#   用法：bash gate.sh              # 跑 D1–D8 全门禁
#          bash gate.sh --self-test  # 对 D1/D3/D4 的故意坏样本自证（三条都红才 PASS）
set -uo pipefail

# REPO = 向上找到含 versions/send-log.tsv 的那一层（本脚本放在 .pi/plans/<轮次>/ 或 out/mail-*/ 都能跑）
_selfdir=$(cd "$(dirname "$0")" && pwd)
REPO=$_selfdir
while [ "$REPO" != "/" ] && [ ! -f "$REPO/versions/send-log.tsv" ]; do REPO=$(dirname "$REPO"); done
[ -f "$REPO/versions/send-log.tsv" ] || { echo "gate: 找不到仓库根（versions/send-log.tsv）" >&2; echo "== gate rc=2 =="; exit 2; }
MAILDIR="${MAILDIR:-$REPO/out/mail-20261209}"
SNAPSHOT="$MAILDIR/logs/rate-stats-20261206.txt"
SENDRATE="$REPO/scripts/send-rate.py"
LEDGER="$REPO/versions/send-log.tsv"
FROZEN="patches/upstream/wcn7861-bt-v3-20261205"
DRAFT_NAMES=(
  ping-01-a2-battmgr.txt
  ping-02-p3-gamma-lut.txt
  ping-03-camss-loic.txt
  ping-04-dwc3-v17.txt
)
P3_DRAFT="ping-03-camss-loic.txt"
NEG_DATE="2026-12-09"

FAILS=0
ok()    { echo "ok:   $*"; }
fail()  { echo "FAIL: $*"; FAILS=$((FAILS + 1)); }

die_usage() { echo "gate: $*" >&2; echo "== gate rc=2 =="; exit 2; }

# ---------------------------------------------------------------- 元数据抽取
# 从四份草稿的正文抓：计划日 / 系列名 / To / Cc（抓不到输出空字段，由调用方判 FAIL）。
# 输出 TSV：文件 \t 计划日 \t 系列 \t To \t Cc
draft_meta() {
  python3 - "$@" <<'PY'
import re, sys, pathlib
for path in sys.argv[1:]:
    try:
        text = pathlib.Path(path).read_text(encoding="utf-8")
    except OSError:
        print("\t".join([path, "", "", "", ""]))
        continue
    d = re.search(r'(?:计划|不得早于) (2026-12-\d\d)', text)
    s = re.search(r'--series ([A-Za-z0-9._-]+)', text)
    hdr = re.search(r'^To:(.*?)^Subject:', text, re.S | re.M)
    to = cc = ""
    if hdr:
        blk = hdr.group(1)
        i = blk.find("\nCc:")
        if i >= 0:
            to, cc = blk[:i], blk[i + 4:]
        else:
            to = blk
    flat = lambda x: " ".join(x.split())
    print("\t".join([path, d.group(1) if d else "", s.group(1) if s else "", flat(to), flat(cc)]))
PY
}

# ---------------------------------------------------------------- D1
# 四份草稿齐全 + 非空（≥ 2000 B）+ 首行 `STATUS: DRAFT（未投）` 开头。
d1_scan() {
  local dir=$1 f sz bad=0
  for f in "${DRAFT_NAMES[@]}"; do
    if [ ! -f "$dir/$f" ]; then fail "D1 缺草稿 $dir/$f"; bad=1; continue; fi
    sz=$(wc -c <"$dir/$f")
    if [ "$sz" -lt 2000 ]; then fail "D1 $f 只有 $sz B（要求 ≥ 2000 B）"; bad=1; fi
    if ! head -1 "$dir/$f" | grep -q '^STATUS: DRAFT（未投）'; then
      fail "D1 $f 首行不是 'STATUS: DRAFT（未投）' 开头：$(head -1 "$dir/$f")"; bad=1
    fi
  done
  [ "$bad" -eq 0 ] && ok "D1 四份草稿齐全、均 ≥ 2000 B、首行均为 'STATUS: DRAFT（未投）'"
  return "$bad"
}

# ---------------------------------------------------------------- D3
# 零外发证据：目录下不得出现 SENT.md / sent-*.log / APPROVAL-REQUEST*.md。
d3_scan() {
  local dir=$1 bad=0 p
  for p in "$dir"/SENT.md "$dir"/sent-*.log "$dir"/APPROVAL-REQUEST*.md; do
    if [ -e "$p" ]; then fail "D3 本轮只备稿，却出现外发/审批痕迹：${p#$REPO/}"; bad=1; fi
  done
  [ "$bad" -eq 0 ] && ok "D3 out/mail-20261209/ 无 SENT.md / sent-*.log / APPROVAL-REQUEST*.md"
  return "$bad"
}

# ---------------------------------------------------------------- D4
# 真台账 = 只读快照不变性：现读 `--stats --days 7` 末行必须与快照里同名末行
# （`-- 近 7 天 N 个键 / M 条事件`，快照文件尾部另有一行日志自己的 rc=0）逐字相同。
d4_check() {
  local snap=$1 live lrc snap_last
  if [ ! -f "$snap" ]; then fail "D4 快照缺失：$snap"; return 1; fi
  live=$(python3 "$SENDRATE" --stats --days 7 2>&1); lrc=$?
  live=$(printf '%s\n' "$live" | tail -1)
  snap_last=$(grep -E '^-- 近 [0-9]+ 天 ' "$snap" | tail -1)
  if [ -z "$snap_last" ]; then fail "D4 快照里找不到 '-- 近 N 天 …' 末行：${snap#$REPO/}"; return 1; fi
  if [ "$lrc" -ne 0 ]; then fail "D4 'send-rate.py --stats --days 7' rc=$lrc"; return 1; fi
  if [ "$live" != "$snap_last" ]; then
    fail "D4 台账被改动：现读末行『$live』≠ 快照末行『$snap_last』（快照 $snap）"
    return 1
  fi
  ok "D4 stats 末行与快照逐字相同：$live（${snap#$REPO/}）"
  return 0
}

# ---------------------------------------------------------------- D2
d2_check() {
  local bad=0 f dates=()
  for f in "${DRAFT_NAMES[@]}"; do
    if ! grep -q 'send-rate\.py --check' "$MAILDIR/$f"; then
      fail "D2 $f 正文没有 'send-rate.py --check' 频率读数行"; bad=1
    fi
    if ! grep -q 'rc=0' "$MAILDIR/$f"; then
      fail "D2 $f 正文没有 'rc=0' 预读声明"; bad=1
    fi
  done
  local line d
  while IFS=$'\t' read -r line d _; do
    [ -n "$d" ] && dates+=("$d")
  done < <(draft_meta "${DRAFT_NAMES[@]/#/$MAILDIR/}")
  local uniq
  uniq=$(printf '%s\n' "${dates[@]}" | sort -u | wc -l)
  if [ "${#dates[@]}" -ne 4 ] || [ "$uniq" -lt 4 ]; then
    fail "D2 计划日未凑满 4 个互不相同的日期（抓到 ${#dates[@]} 个：${dates[*]:-无} / 去重 ${uniq} 个）"; bad=1
  fi
  [ "$bad" -eq 0 ] && ok "D2 四份均带 'send-rate.py --check' + 'rc=0' 预读；计划日去重 = ${dates[*]}"
  return "$bad"
}

# ---------------------------------------------------------------- D5
# 逐稿频率读数可复算：按各自计划日、草稿正文抓到的 To/Cc/系列重跑 --check，四条全 rc=0。
d5_check() {
  local p date series to cc bad=0 n=0
  while IFS=$'\t' read -r p date series to cc; do
    n=$((n + 1))
    if [ -z "$date" ] || [ -z "$series" ] || [ -z "$to" ]; then
      fail "D5 ${p##*/} 抓不全判据输入：date='${date}' series='${series}' to='${to}'"; bad=1; continue
    fi
    python3 "$SENDRATE" --check --date "$date" --to "$to" --cc "$cc" --series "$series" >/dev/null 2>&1
    local rc=$?
    if [ "$rc" -ne 0 ]; then
      fail "D5 ${p##*/} 计划日 $date / 系列 $series 重跑 --check rc=$rc（应 0）"; bad=1
    else
      ok   "D5 ${p##*/} --date $date --series $series → rc=0"
    fi
  done < <(draft_meta "${DRAFT_NAMES[@]/#/$MAILDIR/}")
  [ "$n" -eq 4 ] || { fail "D5 只跑了 $n 条（应 4 条）"; bad=1; }
  return "$bad"
}

# ---------------------------------------------------------------- D6
d6_check() {
  local bad=0 dirty
  dirty=$(cd "$REPO" && git status --porcelain "$FROZEN/" 2>&1)
  if [ -n "$dirty" ]; then
    fail "D6 冻结目录有改动：$(printf '%s' "$dirty" | tr '\n' ';')"; bad=1
  fi
  if ! grep -q '冻结，不发' "$REPO/$FROZEN/README.md" 2>/dev/null; then
    fail "D6 $FROZEN/README.md 不再含 '冻结，不发'"; bad=1
  fi
  [ "$bad" -eq 0 ] && ok "D6 $FROZEN/ 未改动（git porcelain 空）+ README 仍含 '冻结，不发'"
  return "$bad"
}

# ---------------------------------------------------------------- D7
# 负控（判据自证）：台账副本上记一条 12-09 的 P3 收件面 → 判 12-09 必须 rc=1；
# 同一副本上判无关收件人 → 必须 rc=0（阳性对照）。两条都对才 ok。
d7_check() {
  local tmp p date series to cc rc_neg rc_pos bad=0
  tmp=$(mktemp -d /tmp/gate-d7-XXXXXX) || { fail "D7 mktemp 失败"; return 1; }
  cp "$LEDGER" "$tmp/send-log.tsv" || { fail "D7 台账副本失败"; rm -rf "$tmp"; return 1; }
  python3 "$SENDRATE" --ledger "$tmp/send-log.tsv" --record --series X \
    --to linux-pm@vger.kernel.org \
    --cc 'sre@kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org' \
    --when "${NEG_DATE}T00:30:00Z" >/dev/null 2>&1
  local rec=$?
  if [ "$rec" -ne 0 ]; then fail "D7 负控造数失败：--record rc=$rec"; rm -rf "$tmp"; return 1; fi

  p=""; date=""; series=""; to=""; cc=""
  while IFS=$'\t' read -r p date series to cc; do
    [ "${p##*/}" = "$P3_DRAFT" ] && break
  done < <(draft_meta "$MAILDIR/$P3_DRAFT")
  if [ -z "$series" ] || [ -z "$to" ]; then
    fail "D7 抓不到 P3 收件面（series='${series}' to='${to}'）"; rm -rf "$tmp"; return 1
  fi

  python3 "$SENDRATE" --ledger "$tmp/send-log.tsv" --check --date "$NEG_DATE" \
    --to "$to" --cc "$cc" --series "$series" >/dev/null 2>&1
  rc_neg=$?
  python3 "$SENDRATE" --ledger "$tmp/send-log.tsv" --check --date "$NEG_DATE" \
    --to luca.weiss@fairphone.com --series some-unrelated >/dev/null 2>&1
  rc_pos=$?

  [ "$rc_neg" -eq 1 ] || { fail "D7 负控未拦：P3 收件面判 $NEG_DATE 得 rc=$rc_neg（应 1）"; bad=1; }
  [ "$rc_pos" -eq 0 ] || { fail "D7 阳性对照被误拦：fairphone.com/无关系列 得 rc=$rc_pos（应 0）"; bad=1; }
  [ "$bad" -eq 0 ] && ok "D7 负控：P3 面 @${NEG_DATE} → rc=1（拦）；无关收件人 → rc=0（放）"
  rm -rf "$tmp"
  return "$bad"
}

# ---------------------------------------------------------------- D8
# 草稿里每个 <...@mail.ustc.edu.cn> MID 都必须能在 reports/ out/ patches/ 的 md/txt 里逐字找到。
d8_check() {
  local bad=0 m hits mids
  mids=$(grep -oh '<[^<>@ ]*@mail\.ustc\.edu\.cn>' "$MAILDIR"/ping-*.txt 2>/dev/null | sort -u)
  if [ -z "$mids" ]; then fail "D8 草稿里抓不到任何 MID 锚点（判据无从成立）"; return 1; fi
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    hits=$(cd "$REPO" && grep -rlF --include='*.md' --include='*.txt' -- "$m" reports out patches 2>/dev/null | head -3 | tr '\n' ' ')
    if [ -z "$hits" ]; then
      fail "D8 MID 无出处：$m（reports/ out/ patches/ 的 md/txt 里一次都没出现）"; bad=1
    else
      ok   "D8 $m ← ${hits%% }"
    fi
  done <<<"$mids"
  return "$bad"
}

# ---------------------------------------------------------------- self-test
# 只自证 D1/D3/D4 三条能对坏样本判红（并顺带确认好样本是绿的，防「恒红」）。
self_test() {
  local tmp bad=0
  tmp=$(mktemp -d /tmp/gate-selftest-XXXXXX) || die_usage "mktemp 失败"
  mkdir -p "$tmp/good" "$tmp/bad-status" "$tmp/bad-sent" "$tmp/bad-stats"

  local f
  for f in "${DRAFT_NAMES[@]}"; do
    { printf 'STATUS: DRAFT（未投）—— 计划 2026-12-09（自测合成样本）\n'
      printf 'send-rate.py --check … 预读 rc=0\n'
      head -c 2100 /dev/zero | tr '\0' 'x'; printf '\n'; } >"$tmp/good/$f"
    cp "$tmp/good/$f" "$tmp/bad-status/$f"
  done
  printf 'NOT-A-STATUS-LINE: 首行被判据要求破坏\n' >"$tmp/bad-status/${DRAFT_NAMES[2]}"
  { head -c 2100 /dev/zero | tr '\0' 'x'; printf '\n'; } >>"$tmp/bad-status/${DRAFT_NAMES[2]}"

  cp "$tmp/good/${DRAFT_NAMES[0]}" "$tmp/bad-sent/${DRAFT_NAMES[0]}"
  : >"$tmp/bad-sent/SENT.md"
  : >"$tmp/bad-sent/sent-20261209T000000Z.log"

  sed 's|^-- 近 [0-9]* 天 .*|-- 近 7 天 99 个键 / 88 条事件|' "$SNAPSHOT" >"$tmp/bad-stats/rate-stats-20261206.txt"
  cp "$SNAPSHOT" "$tmp/good-stats.rate-stats-20261206.txt"
  if grep -qxF -e "$(grep -E '^-- 近 [0-9]+ 天 ' "$SNAPSHOT" | tail -1)" \
            <(grep -E '^-- 近 [0-9]+ 天 ' "$tmp/bad-stats/rate-stats-20261206.txt"); then
    echo "self-test FAIL: 坏样本构造失败（stats 末行未被改过）"
    rm -rf "$tmp"; echo "== gate rc=1 =="; return 1
  fi

  echo "-- self-test：好样本必须绿（防恒红）"
  local base=$FAILS
  d1_scan "$tmp/good"      && echo "   (good D1 green)" || bad=1
  d3_scan "$tmp/good"      && echo "   (good D3 green)" || bad=1
  d4_check "$tmp/good-stats.rate-stats-20261206.txt" && echo "   (good D4 green)" || bad=1
  [ "$FAILS" -eq "$base" ] || { echo "self-test: 好样本被判红（判据恒红，无效）"; bad=1; }

  echo "-- self-test：三条坏样本必须红"
  if d1_scan "$tmp/bad-status"; then echo "self-test: D1 坏样本（缺 STATUS 行）未判红"; bad=1
  else echo "   (bad D1 red as expected)"; fi
  if d3_scan "$tmp/bad-sent"; then echo "self-test: D3 坏样本（多余 SENT.md/sent-*.log）未判红"; bad=1
  else echo "   (bad D3 red as expected)"; fi
  if d4_check "$tmp/bad-stats/rate-stats-20261206.txt"; then
    echo "self-test: D4 坏样本（被改过的 stats 末行）未判红"; bad=1
  else echo "   (bad D4 red as expected)"; fi

  rm -rf "$tmp"
  if [ "$bad" -ne 0 ]; then echo "self-test FAIL"; echo "== gate rc=1 =="; return 1; fi
  echo "self-test PASS"
  echo "== gate rc=0 =="
  return 0
}

# ---------------------------------------------------------------- main
[ $# -eq 0 ] && set -- --run

for arg in "$@"; do
  case "$arg" in
    --self-test) MODE=self-test ;;
    --run)       MODE=${MODE:-run} ;;
    -h|--help)   sed -n '2,7p' "$0"; echo "== gate rc=0 =="; exit 0 ;;
    *)           die_usage "未知参数 '$arg'（只支持 --run / --self-test / --help）" ;;
  esac
done

[ "$MODE" = self-test ] && { self_test; exit $?; }

# 环境（缺件 = 用法/环境错 rc=2，不算判据 FAIL）
command -v python3 >/dev/null 2>&1 || die_usage "缺 python3"
[ -f "$SENDRATE" ] || die_usage "缺 $SENDRATE"
[ -f "$LEDGER" ]   || die_usage "缺 $LEDGER"
[ -d "$MAILDIR" ]  || die_usage "缺目录 $MAILDIR"
cd "$REPO" || die_usage "进不去 $REPO"

echo "gate: 12-09 上游 ping 备料轮拆分门禁 · repo=$REPO · UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "-- D1 四份草稿齐全/非空/STATUS"; d1_scan "$MAILDIR"
echo "-- D2 频率读数列 + 计划日互不相同"; d2_check
echo "-- D3 零外发证据";                d3_scan "$MAILDIR"
echo "-- D4 台账只读快照不变性";        d4_check "$SNAPSHOT"
echo "-- D5 逐稿 --check 可复算";       d5_check
echo "-- D6 冻结件不动";                d6_check
echo "-- D7 负控";                      d7_check
echo "-- D8 MID 锚点有出处";            d8_check

if [ "$FAILS" -gt 0 ]; then echo "== gate rc=1 ==（FAIL 行数 = $FAILS）"; exit 1; fi
echo "== gate rc=0 =="
exit 0
