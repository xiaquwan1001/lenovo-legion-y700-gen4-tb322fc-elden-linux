#!/bin/bash
# 42-send-preflight.sh — §42 投递前组合预检门（send-preflight.sh 的接线与拒发能力）。
#
# 立此节的原因（2026-12-02 lane A）：2026-12-01 的 §7 恢复条件②「claim 校验输出接进发送预检」
#   落成 scripts/send-preflight.sh（六道门 G1–G6 串成一次调用，产出可 grep 的 receipt），
#   但没接进 check-doctor。投递模板（patches/upstream/SEND-TEMPLATE.sh）只认 receipt 末尾的
#   PREFLIGHT_OK 行 ⇒ 预检器一旦被改坏（比如红门也印 OK），SEND 模板就会放行 —— 这条链此前无门。
#
# 接口：`--self-test` 是现成的反作弊入口（例1 FAIL 系列 rc=1 且无 PREFLIGHT_OK；例2 伪造
#   `VERDICT: FAIL` receipt ⇒ 模板 exit 1；例3/例4 G5 判红与 --allow-verbose 降级）。
#   ★但它实测 **13.9 s**（每个例子都真跑一遍 preflight，含 checkpatch），占全量档总预算
#   （20 s）的一半以上；2026-12-01 的归档曾把例3 fixture 打断（旧路径只剩 README.md ⇒ rc=2），
#   2026-12-02 已把夹具改到归档路径（内容冻结、必不再发）⇒ --self-test 现态 **rc=0 / 4/4**。
#   即使已修绿，13.9 s 仍会让 full 档撞预算，所以本节默认**不跑** --self-test，改跑等价的廉价子集：
#   **纪律**：任何改动 scripts/send-preflight.sh / patches/upstream/SEND-TEMPLATE.sh 的提交，
#   必须手工跑一次 `FORCE=1 scripts/check-doctor.sh --only 42`（自检不是默认路径 ⇒ 不跑就等于没核）。
#     ① 语法与入口：`bash -n` + `--help`（usage() 按设计 exit 2）必须列出 G1–G6 六道门；
#     ② 拒发能力（三个坏输入各判红，rc=2，不许静默放过）：
#          · --series 指向不存在的目录        → "series dir not a directory"
#          · --series 指向没有 .patch 的目录  → "no .patch files"
#          · --allow-verbose=（空理由）       → "--allow-verbose needs a non-empty reason"
#     ③ 模板 guard 在位：patches/upstream/SEND-TEMPLATE.sh 存在且含 PREFLIGHT_OK 判据串。
#   FORCE=1（或 SEND_PREFLIGHT_SELFTEST=1）才真跑 --self-test，结果如实判红/判绿。
#
# 三态：
#   全部通过 → [ok]；坏输入被放过 / 语法坏 / 六门缺 → [FAIL]；
#   --self-test 被跳过 / 其 rc=2（环境不满足：fixture 系列已被归档）→ [warn]（判据未核，不是绿）。
#
# 耗时：本门默认路径实测 ~0.1 s（不进 fast —— 它守的是投递链，fast 档是纯文本入库前档；
#   且一旦 FORCE=1 就要 18 s）。只进 ALL 档。
. "$(dirname "$0")/_lib.sh"

section '42. 投递前组合预检（send-preflight.sh：六道门接线 + 拒发能力）'

PRE="$HELPERS/send-preflight.sh"
TPL="$ROOT/patches/upstream/SEND-TEMPLATE.sh"

if [ ! -f "$PRE" ]; then
  bad "scripts/send-preflight.sh 缺失（§7 恢复条件②的被委托件）→ 恢复它再跑"
  exit 0
fi

# ---- ① 语法 + 入口 + 六道门 ----
_rc=0
bash -n "$PRE" 2>/dev/null || _rc=$?
if [ "$_rc" -eq 0 ]; then
  ok "语法检查通过（bash -n）"
else
  bad "send-preflight.sh 语法错误（bash -n rc=$_rc）⇒ 投递预检整体不可用"
fi

_rc=0; _help=$(timeout 60 bash "$PRE" --help 2>&1) || _rc=$?
MISSING=""
for g in G1 G2 G3 G4 G5 G6; do
  # 不用 `printf | grep -q`：_lib.sh 开了 pipefail，_help 超 4 KiB 时 grep -q 提前退出会让
  # printf 吃 SIGPIPE(141)，并行负载下随机假阴性（2026-12-19 实测 8 并发 3/8 FAIL）。
  grep -q "^#   $g " <<<"$_help" || MISSING="$MISSING $g"
done
if [ "$_rc" -eq 2 ] && [ -z "$MISSING" ]; then
  ok "--help 列出 G1–G6 六道门（usage rc=2 是脚本自身契约）"
elif [ -z "$MISSING" ]; then
  bad "--help rc=$_rc（期望 2）⇒ 入口契约变了"
else
  bad "--help 缺这些门：${MISSING# }（六道门串成一次调用的前提被破坏）"
fi

# ---- ② 拒发能力：三个坏输入必须 rc=2 且点名原因 ----
_err_sample() {  # $1=样本名, $2=期望 stderr 片段, 其余=参数
  local name="$1" want="$2"; shift 2
  local rc=0 out
  out=$(timeout 60 bash "$PRE" "$@" 2>&1) || rc=$?
  if [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -qF -- "$want"; then
    ok "反作弊通过（$name ⇒ rc=2：$(printf '%s' "$out" | grep -m1 -F -- "$want" | cut -c1-90)）"
  else
    bad "反作弊失败（$name ⇒ rc=$rc，未按预期拒发/$want）⇒ 坏输入会被静默放过：$(printf '%s' "$out" | tail -1 | cut -c1-120)"
  fi
}

_tmpd=$(mktemp -d "${TMPDIR:-/tmp}/send-preflight-probe.XXXXXX") || { bad "反作弊准备失败：无法建临时目录"; exit 0; }
trap 'rm -rf "$_tmpd"' EXIT INT TERM
mkdir -p "$_tmpd/empty-series"
_err_sample "不存在的系列目录" "series dir not a directory" --name probe --series "$_tmpd/no-such-series" --no-rcpt
_err_sample "没有 .patch 的系列目录" "no .patch files" --name probe --series "$_tmpd/empty-series" --no-rcpt
_err_sample "空 --allow-verbose 理由" "--allow-verbose needs a non-empty reason" --allow-verbose= --series "$_tmpd/empty-series" --no-rcpt
rm -rf "$_tmpd"; trap - EXIT INT TERM

# ---- ③ 模板 guard 在位（红 receipt 不得被放行的判据串）----
if [ ! -f "$TPL" ]; then
  bad "patches/upstream/SEND-TEMPLATE.sh 缺失 ⇒ PREFLIGHT_OK 判据没有执行者"
elif grep -q 'PREFLIGHT_OK' "$TPL"; then
  ok "SEND 模板 guard 在位（patches/upstream/SEND-TEMPLATE.sh 含 PREFLIGHT_OK 判据）"
else
  bad "SEND 模板里找不到 PREFLIGHT_OK 判据 ⇒ receipt 放行链断了"
fi

# ---- ④ 全量 --self-test：默认跳过（18 s + 现态被归档打断），FORCE=1/SEND_PREFLIGHT_SELFTEST=1 才跑 ----
if [ "${FORCE:-0}" = 1 ] || [ "${SEND_PREFLIGHT_SELFTEST:-0}" = 1 ]; then
  _rc=0; _out=$(timeout 300 bash "$PRE" --self-test 2>&1) || _rc=$?
  case "$_rc" in
    0)
      ok "被委托件 --self-test PASS（$(printf '%s' "$_out" | grep -c '^self-test .* ok:' || true) 个用例）"
      ;;
    1)
      bad "被委托件 --self-test 判红（rc=1）：$(printf '%s' "$_out" | grep -m1 'self-test FAIL' | cut -c1-160)"
      ;;
    *)
      warnf "SKIP --self-test（rc=$_rc）：$(printf '%s' "$_out" | tail -1 | cut -c1-140)"
      ;;
  esac
else
  warnf "SKIP 全量 --self-test（13.9 s，占全量档总预算一半以上；现态 4/4 绿但夹具/改件后必须复核）⇒ 这一面本轮判据未核，不是绿；要跑：FORCE=1 scripts/doctor/42-send-preflight.sh"
fi
exit 0
