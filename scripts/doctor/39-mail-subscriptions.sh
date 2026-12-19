#!/bin/bash
# 39-mail-subscriptions.sh — §39 邮件列表订阅台账门（PITFALLS #815 的机制化）。
#
# 立此节的原因（2026-12-02 lane A）：2026-12-01 的 #815 事故（aw88461 9 封全被非成员扣审、SMTP
#   照样回 250）落成 scripts/mail-sub-check.py + versions/mail-subscriptions.tsv，但没接进
#   check-doctor ⇒ 台账只在当天跑过一次；之后加列表忘改状态、把 confirmed 写成无证据、
#   黑名单与表打架都不会有人知道，下一次投递就再赔 9 封。
#
# 接口（★被委托件**没有** `--check` 子命令，实际接口 = --list/--all/--verify/--preflight/--selftest）：
#   本门用 `--all`：只读台账 + 打印每列表状态/证据 + 汇总行，**不联网、不发信**（--verify 才联网，
#   本节不调）。耗时 ≈ 0.03 s。
#
# 三态（被委托件 docstring 的退出码）+ 本节分诊：
#   rc=0（全部 confirmed|not-needed）→ [ok]
#   rc=2（表本身非法：列数/status 非法/confirmed 缺证据/读不到表）→ [FAIL]（表坏了就是判据失效）
#   rc=1（有列表非 confirmed/not-needed）→ 看是哪种：
#     · unconfirmed>0 ⇒ [FAIL] 并点名（这是「该投的列表没订上」，就是 #815 原场景）
#     · 只有 unknown ⇒ [warn] 并点名（无 per-list 判据可查：如归档路径迁移后 lore 无该列表、
#       freedesktop 归档面不可查 —— 判据未核，不是绿，也不是红；与 §36 设备不可达同一口径）
#   其余 rc / 超时 → [warn]（判据未核，不是绿）
#
# 反作弊（两个方向，照 §24/§37 口径）：
#   ① 喂坏台账：把首条数据行的 status 改成 `maybe` 经 `--subs <副本>` 喂进去 ⇒ 必须 rc=2；
#      真台账全程只读（副本在 mktemp 里）。
#   ② 被委托件自带 --selftest（19 条阴性 + 4 条阳性对照，含「lore 命中但地址不是本人」
#      「网络不可达 ⇒ unknown/rc=5」）⇒ 必须 PASS，证明判定器本身不是空转。
#
# 耗时：--all 0.03 s + --selftest 0.05 s + 坏台账 0.03 s ⇒ 纳入 fast。
. "$(dirname "$0")/_lib.sh"

section '39. 邮件列表订阅台账（versions/mail-subscriptions.tsv，PITFALLS #815）'

CHK="$HELPERS/mail-sub-check.py"
SUBS="$ROOT/versions/mail-subscriptions.tsv"

if [ ! -f "$CHK" ]; then
  bad "scripts/mail-sub-check.py 缺失（本门的真值实现）→ 恢复它再跑"
  exit 0
fi
if [ ! -f "$SUBS" ]; then
  bad "versions/mail-subscriptions.tsv 缺失（订阅台账）→ 恢复它（口径见 archive/20261219-reports-old/mail-channel-hardening-20261201.md）"
  exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
  warnf "SKIP：环境缺 python3，订阅台账判据未核（不是绿）"
  exit 0
fi

# ---- 反作弊①：坏台账（status 非法）必须 rc=2 ----
_badt=$(mktemp "${TMPDIR:-/tmp}/mail-subs-bad.XXXXXX") || { bad "反作弊准备失败：无法建临时文件"; exit 0; }
trap 'rm -f "$_badt"' EXIT INT TERM
awk -F'\t' 'BEGIN{OFS="\t"} !/^#/ && NF>=3 && !done { $3="maybe"; done=1 } { print }' "$SUBS" > "$_badt"
_rc=0; _out=$(timeout 60 python3 "$CHK" --all --subs "$_badt" 2>&1) || _rc=$?
if [ "$_rc" -eq 2 ]; then
  ok "反作弊①通过（副本里把首条数据行 status 改成 maybe ⇒ rc=2：$(printf '%s' "$_out" | grep -m1 '订阅表非法' | cut -c1-120)）"
else
  bad "反作弊①失败（坏 status 的台账仍 rc=$_rc，门在空转）：$(printf '%s' "$_out" | tail -1 | cut -c1-120)"
fi
rm -f "$_badt"; trap - EXIT INT TERM

# ---- 反作弊②：被委托件自带 --selftest ----
_rc=0; _out=$(timeout 120 python3 "$CHK" --selftest 2>&1) || _rc=$?
NEG=$(printf '%s\n' "$_out" | grep -c '^  \[ok\]   阴性' || true)
POS=$(printf '%s\n' "$_out" | grep -c '^  \[ok\]   阳性' || true)
if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q 'selftest: PASS'; then
  ok "反作弊②通过（被委托件 --selftest PASS：阴性 ${NEG:-0} 条 / 阳性对照 ${POS:-0} 条）"
else
  bad "反作弊②失败（被委托件 --selftest rc=$_rc，判定器失效）：$(printf '%s' "$_out" | grep -iE 'fail|NOT caught' | head -2 | tr '\n' ' ')"
fi

# ---- 现有台账实跑（只读，不联网）----
_rc=0; _out=$(timeout 60 python3 "$CHK" --all 2>&1) || _rc=$?
SUM=$(printf '%s\n' "$_out" | grep -m1 '^== .* 个列表：' || true)
case "$_rc" in
  0)
    ok "订阅台账全绿：${SUM#== }"
    ;;
  1)
    if [ -z "$SUM" ]; then
      bad "订阅台账判红（rc=1）但输出无汇总行 ⇒ 判据形态变了：$(printf '%s' "$_out" | head -2 | tr '\n' ' ')"
    else
      UNCONF=$(printf '%s' "$SUM" | sed -n 's/.*unconfirmed=\([0-9]*\).*/\1/p')
      UNKNOWN=$(printf '%s' "$SUM" | sed -n 's/.*unknown=\([0-9]*\).*/\1/p')
      UNCONF_NAMES=$(printf '%s\n' "$_out" | awk '$1 ~ /@/ && $3=="unconfirmed" {print $1}' | tr '\n' ' ')
      UNKNOWN_NAMES=$(printf '%s\n' "$_out" | awk '$1 ~ /@/ && $3=="unknown" {print $1}' | tr '\n' ' ')
      if [ "${UNCONF:-0}" -gt 0 ]; then
        bad "订阅台账有 ${UNCONF} 个列表 unconfirmed（#815 原场景：会静默扣审）：${UNCONF_NAMES}"
      fi
      if [ "${UNKNOWN:-0}" -gt 0 ]; then
        warnf "订阅台账 ${UNKNOWN} 个列表 unknown（无 per-list 判据可查 ⇒ 判据未核，不是绿）：${UNKNOWN_NAMES}"
      fi
      if [ "${UNCONF:-0}" -eq 0 ] && [ "${UNKNOWN:-0}" -eq 0 ]; then
        bad "订阅台账判红（rc=1）但 unconfirmed=0 unknown=0（汇总：${SUM#== }）⇒ 判据形态变了，别当绿"
      fi
    fi
    ;;
  2)
    bad "订阅台账本身非法（rc=2）：$(printf '%s' "$_out" | grep -m1 '订阅表非法' | cut -c1-160)"
    ;;
  *)
    warnf "订阅台账判据异常退出（rc=$_rc，124=超时）⇒ 判据未核，不是绿：$(printf '%s' "$_out" | tail -1 | cut -c1-120)"
    ;;
esac
exit 0
