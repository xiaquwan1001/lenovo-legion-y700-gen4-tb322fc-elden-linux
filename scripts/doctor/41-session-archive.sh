#!/bin/bash
# 41-session-archive.sh — §41 旧会话归档索引一致门（ARCHIVE-INDEX.tsv ↔ 磁盘）。
#
# 立此节的原因（2026-12-02 lane A）：2026-12-01 的「会话精简」落成 scripts/session-archive.py
#   （抽标签 + 归档 + 索引 SESSIONS/ARCHIVE-INDEX.tsv，238 行 / 125.9 MiB + 860 MiB 未压缩），
#   但没接进 check-doctor。索引一旦与磁盘脱钩（搬了文件没重跑、手工删了归档件、月桶 SHA256SUMS
#   丢了），检索面就会指到不存在的路径 —— 而 /resume 与 scripts/sess.sh 都靠这份索引。
#
# 接口：`--check` 就是被委托件的现成子命令（索引 ↔ 磁盘一致性：路径存在 / 体积一致 /
#   归档后原址不得留双份 / 月桶必须有 SHA256SUMS + ROLLBACK.sh），rc=0 PASS / rc=1 FAIL。
#   本节另跑 `--selftest`（21 条断言，含安全线：EXDEV 拒动、路径越界拒动、归档根被 git 跟踪拒
#   --apply）—— 那是「绝不 rm / 绝不越界」的唯一机器证据。
#
# 三态：
#   --check rc=0 → [ok]（打印行数/已归档/月桶）
#   --check rc=1 → [FAIL] 逐条列 [bad] 行（点名路径与原因）
#   其余 rc / 超时 → [warn]（判据未核，不是绿）
#
# 反作弊（两个方向）：
#   ① 被委托件 --selftest（21 条断言）必须 FAIL=0；
#   ② 合成坏索引：mktemp 里造 root + 一行指向不存在路径的索引 ⇒ --check 必须 rc=1 且点名该行。
#      沙盒用 --root/--sessions-dir/--archive-root/--index 显式指向，真索引只读、真 SESSIONS/ 不动。
#
# 耗时：--check 0.03 s + --selftest 0.07 s + 坏样本 0.04 s ⇒ 实测 ~0.15 s，纳入 fast。
. "$(dirname "$0")/_lib.sh"

section '41. 旧会话归档索引一致（SESSIONS/ARCHIVE-INDEX.tsv ↔ 磁盘）'

ARC="$HELPERS/session-archive.py"
IDX="$ROOT/SESSIONS/ARCHIVE-INDEX.tsv"

if [ ! -f "$ARC" ]; then
  bad "scripts/session-archive.py 缺失（本门的真值实现）→ 恢复它再跑"
  exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
  warnf "SKIP：环境缺 python3，归档索引判据未核（不是绿）"
  exit 0
fi

# ---- 反作弊①：被委托件自带 --selftest（21 条断言）----
_rc=0; _out=$(timeout 180 python3 "$ARC" --selftest 2>&1) || _rc=$?
TALL=$(printf '%s' "$_out" | sed -n 's/^SELFTEST: \([0-9]*\) 条断言，FAIL=\([0-9]*\)$/\1 \2/p')
if [ "$_rc" -eq 0 ]; then
  ok "反作弊①通过（被委托件 --selftest：${TALL%% *} 条断言 FAIL=${TALL##* }，含 EXDEV/越界/被跟踪归档根三条安全线）"
else
  bad "反作弊①失败（--selftest rc=$_rc，${TALL:-?}）：$(printf '%s' "$_out" | grep -m1 '\[FAIL\]' | cut -c1-140)"
fi

# ---- 反作弊②：合成坏索引（指向不存在的归档件）⇒ 必须 rc=1 ----
_sbx=$(mktemp -d "${TMPDIR:-/tmp}/sess-arc-sbx.XXXXXX") || { bad "反作弊②准备失败：无法建临时目录"; exit 0; }
trap 'rm -rf "$_sbx"' EXIT INT TERM
mkdir -p "$_sbx/.pi/sessions" "$_sbx/SESSIONS/archive"
{
  printf 'date\tsession_id\ttags\tsummary\tbytes\tpath\n'
  printf '2026-01-01T00-00-00-000Z\tghost\tempty-session\t-\t42\tSESSIONS/archive/2026-01/ghost.jsonl\n'
} > "$_sbx/ARCHIVE-INDEX.tsv"
_rc=0
_out=$(timeout 60 python3 "$ARC" --root "$_sbx" --sessions-dir "$_sbx/.pi/sessions" \
       --archive-root "$_sbx/SESSIONS/archive" --index "$_sbx/ARCHIVE-INDEX.tsv" --check 2>&1) || _rc=$?
if [ "$_rc" -eq 1 ] && printf '%s' "$_out" | grep -q '\[bad\] 索引行指向不存在：SESSIONS/archive/2026-01/ghost.jsonl'; then
  ok "反作弊②通过（合成索引指向不存在的归档件 ⇒ --check rc=1 并点名：$(printf '%s' "$_out" | grep -m1 '\[bad\]' | cut -c1-100)）"
else
  bad "反作弊②失败（指向不存在路径的索引 rc=$_rc，未按预期判红 ⇒ 门在空转）：$(printf '%s' "$_out" | tail -1 | cut -c1-140)"
fi
rm -rf "$_sbx"; trap - EXIT INT TERM

# ---- 现有索引实跑 ----
if [ ! -f "$IDX" ]; then
  bad "SESSIONS/ARCHIVE-INDEX.tsv 缺失（归档索引本身不在）→ 跑 scripts/session-archive.py 重建"
  exit 0
fi
_rc=0; _out=$(timeout 180 python3 "$ARC" --check 2>&1) || _rc=$?
SUM=$(printf '%s\n' "$_out" | grep -m1 '^CHECK ' || true)
case "$_rc" in
  0)
    ok "归档索引一致：${SUM#CHECK }"
    ;;
  1)
    bad "归档索引与磁盘不一致（rc=1）：${SUM#CHECK }"
    printf '%s\n' "$_out" | grep '^  \[bad\]' | head -5 | sed 's/^ */         /'
    echo "         （修法：重跑 python3 scripts/session-archive.py 重建标签行；归档件丢失见 SESSIONS/archive/<月>/ROLLBACK.sh）"
    ;;
  *)
    warnf "归档索引判据异常退出（rc=$_rc，124=超时）⇒ 判据未核，不是绿：$(printf '%s' "$_out" | tail -1 | cut -c1-140)"
    ;;
esac
exit 0
