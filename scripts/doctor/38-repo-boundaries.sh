#!/bin/bash
# 38-repo-boundaries.sh — §38 repo 边界账门（versions/repo-boundaries.tsv ↔ 磁盘）。
#
# 立此节的原因（2026-12-02 lane A）：2026-12-01 六条新要求里的「子仓库/子树边界测绘」
#   落成 scripts/repo-boundary-check.py + versions/repo-boundaries.tsv（51 条路径），但没接进
#   check-doctor ⇒ 边界账只在当天跑过一次，之后路径被删/HEAD 漂/kind 写错都不会有人知道。
#   同一轮还发现一个「资产路径存在性」类的门（§13）只看文档引用，不看这份账本。
#
# 判据（被委托件三态 + 本节分诊）：
#   --check rc=0（N 行 / 0 failures）→ [ok]
#   --check rc=1 → 逐条看 FAIL 行：
#     · HEAD 不一致，且该行 kind=worktree、gitdir 就是**本仓主 .git**、记录 sha 是当前 HEAD 的
#       祖先 ⇒ [warn]「该行待重审（主线线性前进，非漂移）」—— 这类行不存在检测价值：
#       wt/t84-rotation-suggest 是本仓主 .git 的 worktree 且在 main 上，每提交一次 main 这行必然
#       过期；判红只会让人去 --update 掩盖真漂移（2026-12-02 父代理裁决 C）。
#     · 其余一切（非祖先 / sha 不存在 / 路径不存在 / kind 非法 / writable 非法 / 列数不对）⇒ [FAIL]
#   判据异常退出（rc≥2 / 超时）→ [warn]（判据未核，不是绿）。
#   注：--check 目前**不校验 upstream_remote 列**（被委托件没有这条判据），所以「remote 变了」
#   这类漂移本门看不见 —— 缺口写在 archive/20261219-reports-old/gate-matrix-refresh-20261202.md，不在这里假装覆盖。
#
# 反作弊（照 §24/§37 口径：门空转比没有门更糟）：在**镜像沙盒**里跑被委托件，喂三个坏样本，
#   每个都必须判红，且必须经本门同一套分诊（不是另写一套断言）：
#     ① 该行 head 改成不存在的 sha（全 0）      ② head 改成不在历史里的随机 sha（≠ 祖先）
#     ③ 该行 kind 改成 bogus-kind
#   沙盒 = mktemp 里 copy 被委托件 + 账本，其余顶层条目 symlink 进沙盒（账本路径全是相对仓根，
#   这样 51 条路径仍然解析到同一批真件），真账本全程只读、**绝不 --update**。
#   另外跑被委托件自带 --selftest（3 条阴性），证明它的检出器本身不是空转。
#
# 耗时：被委托件 --check 51 行 ≈ 0.1 s，自带 --selftest 0.03 s，三个坏样本各 ≈ 0.1 s ⇒ 纳入 fast。
. "$(dirname "$0")/_lib.sh"

section '38. repo 边界账（versions/repo-boundaries.tsv ↔ 磁盘 HEAD/kind/writable）'

CHECKER="$HELPERS/repo-boundary-check.py"
TSV="$ROOT/versions/repo-boundaries.tsv"

if [ ! -f "$CHECKER" ]; then
  bad "scripts/repo-boundary-check.py 缺失（本门的真值实现）→ 恢复它再跑"
  exit 0
fi
if [ ! -f "$TSV" ]; then
  bad "versions/repo-boundaries.tsv 缺失（边界账本）→ 恢复它（REPOS.md 有测绘口径）"
  exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
  warnf "SKIP：环境缺 python3，边界账判据未核（不是绿）"
  exit 0
fi

kind_of() { awk -F'\t' -v p="$1" '$1==p {print $2; exit}' "$2"; }

# 该路径是否就是**本仓主 .git** 的 worktree（共享 git ⇒ HEAD 随主线提交一起动）
main_git_worktree() {
  local p="$ROOT/$1" gd
  gd=$(env GIT_NO_LAZY_FETCH=1 git -C "$p" rev-parse --git-dir 2>/dev/null) || return 1
  case "$gd" in /*) ;; *) gd="$p/$gd" ;; esac
  [ "$(realpath -m "$gd")" = "$(realpath -m "$ROOT/.git")" ]
}

# 记录 sha → 当前 sha 是否线性前进（记录 sha 必须是当前 HEAD 的祖先）。
# ★GIT_NO_LAZY_FETCH=1 不是可选项：本仓是 promisor/partial clone，问 git 一个**不存在的**对象会
#   触发 lazy fetch 去 origin 要 —— 实测 `merge-base --is-ancestor deadbeef…` = 3.2 s，
#   `cat-file -e` = 31 s（且真联网）。设环境变量后同样是查不存在的对象，实测 0.00 s 直接报错。
#   祖先关系判错方向只会判红（不会误绿），所以这里拿不到答案就返回非 0 = 不是白名单 = FAIL。
is_linear_advance() {
  env GIT_NO_LAZY_FETCH=1 git -C "$ROOT/$1" merge-base --is-ancestor "$2" "$3" 2>/dev/null
}

# 分诊：把被委托件的输出逐行分类。stdout 每行 `FAIL|<msg>` / `WARN|<msg>`。
#   $1 = 被委托件输出文件, $2 = 读 kind 的账本（沙盒时是副本）
classify() {
  local line tbl cur path kind
  while IFS= read -r line; do
    case "$line" in
      'FAIL: HEAD 不一致: '*)
        tbl=$(printf '%s' "$line" | sed -n 's/.*表=\([^ ]*\) 现查=[^ ]* (\(.*\))$/\1/p')
        cur=$(printf '%s' "$line" | sed -n 's/.*现查=\([^ ]*\) (\(.*\))$/\1/p')
        path=$(printf '%s' "$line" | sed -n 's/.*(\(.*\))$/\1/p')
        kind=$(kind_of "$path" "$2")
        if [ "$kind" = worktree ] && main_git_worktree "$path" && is_linear_advance "$path" "$tbl" "$cur"; then
          printf 'WARN|该行待重审（主线线性前进，非漂移）：%s 表=%s 现查=%s\n' \
            "$path" "${tbl:0:12}" "${cur:0:12}"
        else
          printf 'FAIL|%s\n' "${line#FAIL: }"
        fi
        ;;
      'FAIL: '*) printf 'FAIL|%s\n' "${line#FAIL: }" ;;
      *) : ;;
    esac
  done < "$1"
}

# ---- 反作弊：镜像沙盒 + 三个坏样本 ----
_sbx=$(mktemp -d "${TMPDIR:-/tmp}/repo-boundaries-sbx.XXXXXX") || {
  bad "反作弊自检准备失败：无法建临时目录（判据未核）"; exit 0; }
cleanup() { rm -rf "$_sbx" 2>/dev/null; }
trap cleanup EXIT INT TERM
mkdir -p "$_sbx/scripts" "$_sbx/versions" || { bad "反作弊自检准备失败：mkdir"; exit 0; }
cp -f "$CHECKER" "$_sbx/scripts/repo-boundary-check.py" || { bad "反作弊自检准备失败：copy 被委托件"; exit 0; }
cp -f "$TSV" "$_sbx/versions/repo-boundaries.tsv" || { bad "反作弊自检准备失败：copy 账本"; exit 0; }
for e in "$ROOT"/*; do
  bn=${e##*/}
  case "$bn" in scripts|versions) continue ;; esac
  ln -s "$e" "$_sbx/$bn"
done

# 取一条真实 worktree 行走坏样本（账本里必然有；没有就说明账本结构变了）
_probe_path=$(awk -F'\t' '$2=="worktree" && $4!="(detached)" {print $1; exit}' "$_sbx/versions/repo-boundaries.tsv")
[ -n "$_probe_path" ] || _probe_path=$(awk -F'\t' '$2=="worktree" {print $1; exit}' "$_sbx/versions/repo-boundaries.tsv")
_set_field() {  # $1=行 path, $2=列号, $3=新值 —— 只改沙盒副本
  awk -F'\t' -v OFS='\t' -v p="$1" -v c="$2" -v v="$3" \
    '{ if ($1==p) $c=v; print }' "$_sbx/versions/repo-boundaries.tsv" > "$_sbx/new.tsv" \
    && mv -f "$_sbx/new.tsv" "$_sbx/versions/repo-boundaries.tsv"
}
_anti() {  # $1=样本名, $2=期望命中的 FAIL 片段
  local rc=0 vd="$_sbx/verdict.txt" nf
  timeout 120 python3 "$_sbx/scripts/repo-boundary-check.py" --check > "$_sbx/out.txt" 2>&1 || rc=$?
  classify "$_sbx/out.txt" "$_sbx/versions/repo-boundaries.tsv" > "$vd"
  nf=$(grep -c '^FAIL|' "$vd" || true)
  if [ "$rc" -eq 1 ] && [ "${nf:-0}" -gt 0 ] && grep -qF "$2" "$vd"; then
    ok "反作弊通过（$1 ⇒ rc=1 且判红：$(grep -m1 -F "$2" "$vd" | sed 's/^FAIL|//')）"
  else
    bad "反作弊失败（$1 ⇒ rc=$rc，FAIL 行 ${nf:-0} 条，未按预期判红；门在空转）"
  fi
}

if [ -z "$_probe_path" ]; then
  warnf "SKIP 反作弊：账本里没有 worktree 行可做坏样本（判据未核）"
else
  for probe in \
    "①不存在的 sha|0000000000000000000000000000000000000000|$_probe_path|表=0000000000000000000000000000000000000000" \
    "②不在历史里的 sha|deadbeefdeadbeefdeadbeefdeadbeefdeadbeef|$_probe_path|表=deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"
  do
    name=${probe%%|*}; rest=${probe#*|}
    sha=${rest%%|*}; rest=${rest#*|}
    path=${rest%%|*}; want=${rest#*|}
    cp -f "$TSV" "$_sbx/versions/repo-boundaries.tsv"
    _set_field "$path" 5 "$sha"
    _anti "$name" "$want"
  done
  cp -f "$TSV" "$_sbx/versions/repo-boundaries.tsv"
  _set_field "$_probe_path" 2 "bogus-kind"
  _anti "③kind 写错" "kind 非法: bogus-kind"
fi
trap - EXIT INT TERM; rm -rf "$_sbx" 2>/dev/null

# 被委托件自带阴性对照（3 条：路径不存在 / head 改错 / kind 非法）
_rc=0; _out=$(timeout 60 python3 "$CHECKER" --selftest 2>&1) || _rc=$?
if [ "$_rc" -eq 0 ]; then
  ok "被委托件 --selftest PASS（译文：$(printf '%s' "$_out" | grep -c '^ok(' ) 条阴性检出）"
else
  bad "被委托件 --selftest 失败（rc=$_rc）⇒ 检出器本身失效：$(printf '%s' "$_out" | grep -i fail | head -2 | tr '\n' ' ')"
fi

# ---- 现有账本实跑（真账本只读）----
_rc=0; _out=$(timeout 120 python3 "$CHECKER" --check 2>&1) || _rc=$?
ROWS=$(printf '%s\n' "$_out" | sed -n 's/^checked \([0-9]*\) rows, \([0-9]*\) failures$/\1/p')
FAILS=$(printf '%s\n' "$_out" | sed -n 's/^checked \([0-9]*\) rows, \([0-9]*\) failures$/\2/p')
case "$_rc" in
  0)
    ok "边界账 ${ROWS:-?} 行 / ${FAILS:-0} failures（路径/HEAD/kind/writable 全对账）"
    ;;
  1)
    if [ -z "$ROWS" ]; then
      bad "边界账判红（rc=1）但输出无 'checked N rows' 汇总行 ⇒ 判据形态变了：$(printf '%s' "$_out" | head -3 | tr '\n' ' ')"
    else
      _raw=$(mktemp "${TMPDIR:-/tmp}/repo-boundaries-raw.XXXXXX") || _raw=/dev/null
      _cls=$(mktemp "${TMPDIR:-/tmp}/repo-boundaries-cls.XXXXXX") || _cls=/dev/null
      printf '%s\n' "$_out" > "$_raw"
      classify "$_raw" "$TSV" > "$_cls"
      NF=$(grep -c '^FAIL|' "$_cls" || true); NF=${NF:-0}
      NW=$(grep -c '^WARN|' "$_cls" || true); NW=${NW:-0}
      if [ $((NF + NW)) -ne "$FAILS" ]; then
        bad "边界账 ${ROWS} 行 / ${FAILS} failures，但只归类了 $((NF + NW)) 条（FAIL=$NF WARN=$NW）⇒ 判据输出形态变了，别当绿：$(printf '%s' "$_out" | head -3 | tr '\n' ' ')"
      elif [ "$NF" -eq 0 ]; then
        while IFS='|' read -r k m; do [ "$k" = WARN ] && warnf "$m"; done < "$_cls"
        ok "边界账 ${ROWS} 行 / ${FAILS} failures，全落在「本仓主 .git 的 worktree 主线前进」白名单（见本节头注释；该行待重审）"
      else
        while IFS='|' read -r k m; do
          case "$k" in FAIL) bad "$m" ;; WARN) warnf "$m" ;; esac
        done < "$_cls"
        echo "         （真漂移 = 修磁盘或账本；本仓主 .git 的 worktree 行待重审时报给父代理，别用 --update 掩盖）"
      fi
      [ "$_raw" = /dev/null ] || rm -f "$_raw"
      [ "$_cls" = /dev/null ] || rm -f "$_cls"
    fi
    ;;
  *)
    warnf "边界账判据异常退出（rc=$_rc，124=超时）⇒ 判据未核，不是绿：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
    ;;
esac
exit 0
