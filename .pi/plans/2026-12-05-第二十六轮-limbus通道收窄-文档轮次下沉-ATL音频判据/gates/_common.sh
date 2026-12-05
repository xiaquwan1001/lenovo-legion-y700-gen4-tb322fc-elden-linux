#!/usr/bin/env bash
# 2026-12-05 第二十六轮 gate 共享库：a=limbus 通道收窄 / b=文档轮次下沉 / c=ATL 音频判据+MediaCodec 缺口
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c"

# ---------------------------------------------------------------- lane a
lane_a() {
  echo "== lane a：limbus 通道收窄（只读取证 + 判决矩阵）=="
  local rep="reports/limbus-channels-r26-20261205.md"
  local out="out/limbus-r26-20261205"
  local ch="$out/channels.tsv"

  # A1 静态不变量
  [ -s "$rep" ] && ok "A1 报告存在 $rep" || fail "A1 缺报告 $rep"
  [ -s "$ch" ] && ok "A1 channels.tsv 存在" || fail "A1 缺 $ch"
  grep -qF '不给「哪条触发 20059」的结论' "$rep" \
    && ok "A1 报告写明边界（通道命中 ≠ 判据）" || fail "A1 报告缺边界声明"

  # A2 通道矩阵：≥4 行，每行 verdict ∈ {in-window,out-of-window,undecided}
  if [ -s "$ch" ]; then
    local n bad
    n=$(awk -F'\t' 'NR>1 && NF>=3 {c++} END{print c+0}' "$ch")
    [ "$n" -ge 4 ] && ok "A2 通道行数 $n ≥ 4" || fail "A2 通道行数 $n < 4"
    bad=$(awk -F'\t' 'NR>1 && NF>=3 {if ($NF !~ /^(in-window|out-of-window|undecided)$/) b++} END{print b+0}' "$ch")
    [ "$bad" -eq 0 ] && ok "A2 verdict 取值合法" || fail "A2 $bad 行 verdict 越界"
    grep -q 'in-window' "$ch" && ok "A2 至少一条 in-window/out-of-window 判定" || fail "A2 通道表全 undecided（无判决力）"
  else
    fail "A2 缺 $ch"
  fi

  # A3 readlink / ptrace / inotify 三份原始件（.tsv 或 .txt）至少两份非空
  local got=0 f
  for f in fd-readlink-targets ptrace-child inotify-watch; do
    if compgen -G "$out/${f}.*" >/dev/null && [ -s "$(compgen -G "$out/${f}.*" | head -1)" ]; then
      got=$((got+1)); ok "A3 原件 $f 非空"
    fi
  done
  [ "$got" -ge 2 ] && ok "A3 原始件 $got/3" || fail "A3 原始件不足（$got/3）"

  # A4 判定时间窗读数（hackTime 区间必须与 .hkr 原件同源）
  if compgen -G "$out/hkr-*" >/dev/null; then
    ok "A4 .hkr 原件已落盘"
  else
    fail "A4 缺 $out/hkr-* 原件"
  fi

  # A5 阴性对照有牙：neg 必须记录 verdict=0 命中或诚实 SKIP+理由
  if [ -s "$out/neg.tsv" ]; then
    if grep -qF 'hits	0' "$out/neg.tsv"; then ok "A5 NEG 对照进程命中 0"; 
    elif grep -qF 'status	SKIP' "$out/neg.tsv" && awk -F'\t' '$1=="reason"{exit !($2!="")}' "$out/neg.tsv"; then
      skip "A5 NEG 诚实 SKIP（理由已写）"
    else fail "A5 NEG 既非 0 命中也非带理由 SKIP"; fi
  else
    fail "A5 缺 $out/neg.tsv（阴性对照没跑）"
  fi

  # A6 设备零写盘声明 + 锁窗
  grep -qE '锁窗|device-lock' "$rep" && ok "A6 锁窗/设备串行记录在" || fail "A6 报告缺锁窗记录"
  grep -qE '零写盘|未写分区|零分区' "$rep" && ok "A6 零写盘声明在" || fail "A6 报告缺零写盘声明"
}

# ---------------------------------------------------------------- lane b
lane_b() {
  echo "== lane b：文档轮次下沉（INDEX §0 / TASKS/NEXT §4）=="
  local sink_idx="archive/topics/INDEX-§0-20261205-轮次下沉.md"
  local sink_next="TASKS/sessions/2026-12-05-§4-轮次叙事下沉.md"
  local rep="reports/doc-trim4-20261205.md"
  local out="out/doc-trim4"

  [ -s "$rep" ] && ok "B1 报告存在 $rep" || fail "B1 缺报告 $rep"
  [ -s "$sink_idx" ] && ok "B1 INDEX 下沉件存在" || fail "B1 缺 $sink_idx"
  [ -s "$sink_next" ] && ok "B1 NEXT 下沉件存在" || fail "B1 缺 $sink_next"

  # B2 逐字证明：下沉件 sha 与「从 git HEAD 原段抽出」的 sha 相同（moved, not rewritten）
  if [ -s "$out/verbatim-proof.tsv" ]; then
    awk -F'\t' 'NR>1{if ($2=="" || $2!=$3) bad++} END{exit (bad+0>0)}' "$out/verbatim-proof.tsv" \
      && ok "B2 逐字搬运证明：抽出段 sha == 下沉件 sha" || fail "B2 逐字证明不成立（有改写）"
    [ "$(awk 'NR>1{c++}END{print c+0}' "$out/verbatim-proof.tsv")" -ge 2 ] \
      && ok "B2 两条下沉都带证明" || fail "B2 证明行不足 2"
  else
    fail "B2 缺 $out/verbatim-proof.tsv"
  fi

  # B3 体量判据（现基线：INDEX 112131 B / NEXT 98682 B）
  local ib nb
  ib=$(wc -c < INDEX.md); nb=$(wc -c < TASKS/NEXT.md)
  [ "$ib" -le 90000 ] && ok "B3 INDEX.md $ib B ≤ 90000" || fail "B3 INDEX.md 仍 $ib B（>90000）"
  [ "$nb" -le 55000 ] && ok "B3 TASKS/NEXT.md $nb B ≤ 55000" || fail "B3 TASKS/NEXT.md 仍 $nb B（>55000）"
  # ★ 长度口径（2026-12-06 父代理钉死，别改）：`awk length()` 在 UTF-8 locale 下数**字符**，
  #   门限 20000 是按**字符**定的（超长行 = 可读性问题）。同一遍在 `LC_ALL=C` 下是**字节**，
  #   中文 3 B/字 ⇒ 读数约 2.2×（2026-12-05 实测 INDEX 19 051 字符 / 42 028 字节）。
  #   两道读数一起打印，避免下一轮有人「换算成字节」后把门改成永远红或永远绿。
  local long_chars long_bytes
  long_chars=$(awk 'length($0)>300{s+=length($0)}END{print s+0}' INDEX.md)
  long_bytes=$(LC_ALL=C awk 'length($0)>300{s+=length($0)}END{print s+0}' INDEX.md)
  [ "$long_chars" -le 20000 ] && ok "B3 INDEX >300 字符行累计 $long_chars ≤ 20000（字节口径 $long_bytes，非门限）" \
    || fail "B3 INDEX 超长行累计（字符）$long_chars > 20000"
  # 余量提示：文件体积门贴顶时先下沉再追加（2026-12-05 实测 NEXT 只剩 43 B）
  local nb_margin
  nb_margin=$((55000 - $(wc -c < TASKS/NEXT.md)))
  [ "$nb_margin" -ge 500 ] && ok "B3 NEXT 余量 ${nb_margin} B ≥ 500" \
    || skip "B3 NEXT 余量仅 ${nb_margin} B（< 500）—— 下次追加前先下沉一段，别把门撞红"

  # B4 指针与开放项没被一起搬走
  grep -q 'INK-§0-20261205-轮次下沉' INDEX.md && ok "B4 INDEX 留指针" || fail "B4 INDEX 缺下沉指针"
  grep -q '2026-12-05-§4-轮次叙事下沉' TASKS/NEXT.md && ok "B4 NEXT 留指针" || fail "B4 NEXT 缺下沉指针"
  grep -q 'T105' TASKS/NEXT.md && grep -q 'T57' TASKS/NEXT.md \
    && ok "B4 开放项/卡片指针仍在" || fail "B4 NEXT 的开放项被误删"

  # B5 数字/文档门不退化
  bash scripts/check-progress-counts.sh --selftest >/dev/null 2>&1 \
    && ok "B5 check-progress-counts --selftest rc=0" || fail "B5 progress-counts selftest 红"
  bash scripts/check-doc-assets.sh >/dev/null 2>&1 \
    && ok "B5 check-doc-assets rc=0" || fail "B5 check-doc-assets 红"
  ~/.pi/agent/bin/docs-health --brief 2>/dev/null | grep -q ' 0 FAIL' \
    && ok "B5 docs-health 0 FAIL" || fail "B5 docs-health 有 FAIL"

  # B6 只读分析件：TASKS/sessions 剩余孤儿名单
  [ -s "$out/sessions-orphans.tsv" ] && ok "B6 孤儿名单在" || fail "B6 缺 $out/sessions-orphans.tsv"

  # B7 无整件删除（md 只许 M/A）
  local d
  d=$(git status --porcelain -- '*.md' | awk '$1 ~ /^D/ {c++} END{print c+0}')
  [ "$d" -eq 0 ] && ok "B7 无 md 整件删除" || fail "B7 有 $d 个 md 被整件删除"
}

# ---------------------------------------------------------------- lane c
lane_c() {
  echo "== lane c：ATL 音频判据常态化 + MediaCodec 缺口取证 =="
  local rep="reports/atl-audio-matrix-r26-20261205.md"
  local mrep="reports/atl-mediacodec-gap-r26-20261205.md"
  local out="out/atl-r26-20261205"
  local sym="$out/mediacodec-symbols.tsv"

  [ -s "$rep" ] && ok "C1 音频矩阵报告存在" || fail "C1 缺 $rep"
  [ -s "$mrep" ] && ok "C1 MediaCodec 报告存在" || fail "C1 缺 $mrep"
  [ -s "$sym" ] && ok "C1 symbols.tsv 存在" || fail "C1 缺 $sym"

  # C2 symbols 表：≥10 行且 present/missing 都出现（不能全 present 也不能全 missing）
  if [ -s "$sym" ]; then
    local n
    n=$(awk -F'\t' 'NR>1 && NF>=2{c++}END{print c+0}' "$sym")
    [ "$n" -ge 10 ] && ok "C2 符号行 $n ≥ 10" || fail "C2 符号行 $n < 10"
    grep -qP '\tpresent\b' "$sym" && grep -qP '\tmissing\b' "$sym" \
      && ok "C2 present/missing 两态都有" || fail "C2 present/missing 未同时出现（判据无对照）"
  else
    fail "C2 缺 $sym"
  fi

  # C3 音频 gate 脚本 + 自检（含 NEG）
  local sc=scripts/atl-audio-matrix.sh
  [ -s "$sc" ] && ok "C3 $sc 已落盘" || fail "C3 缺 $sc"
  if [ -s "$sc" ]; then
    timeout -k 20 600 bash "$sc" --self-test >"$out/selftest.log" 2>&1
    local rc=$?
    [ "$rc" -eq 0 ] && ok "C3 self-test rc=0" || fail "C3 self-test rc=$rc"
    grep -qE 'PASS=[1-9][0-9]*' "$out/selftest.log" && ok "C3 self-test 有 PASS 计数" || fail "C3 self-test 无 PASS 计数"
    grep -qE 'FAIL=0' "$out/selftest.log" && ok "C3 FAIL=0" || fail "C3 自检有 FAIL"
    grep -qiE 'NEG' "$out/selftest.log" && ok "C3 自检含 NEG 项" || fail "C3 自检无 NEG（无判别力证据）"
  fi

  # C4 真跑矩阵：5 行且 tunnel 行有 audio verdict=audible
  local tsv
  tsv=$(ls -t "$out"/matrix-*.tsv 2>/dev/null | head -1)
  if [ -n "${tsv:-}" ] && [ -s "$tsv" ]; then
    local rows
    rows=$(awk -F'\t' 'NR>1{c++}END{print c+0}' "$tsv")
    [ "$rows" -ge 5 ] && ok "C4 矩阵 $rows 行" || fail "C4 矩阵只有 $rows 行"
    grep -q 'ran_ok' "$tsv" && ok "C4 有 ran_ok 行" || fail "C4 无 ran_ok"
    # ★ 必须按 **audio 列的字面值**判（2026-12-05 父代理造坏实测：初版用 `grep -qi audible`，
    #   而 audio_note 里的阈值名 `AUDIBLE_RMS=200` 大小写不同也能被 `-i` 命中 ⇒
    #   把唯一的 audible 行改成 silent 依旧绿 —— 典型「判据宽度吃掉被判对象」。
    local aud aud_ok
    aud=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++) if($i=="audio") c=i; next} c && $c=="audible"{n++} END{print n+0}' "$tsv")
    aud_ok=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++){if($i=="audio")c=i; if($i=="attribution")a=i} next} c && $c=="audible" && a && $a=="ran_ok"{n++} END{print n+0}' "$tsv")
    [ "${aud:-0}" -ge 1 ] && ok "C4 audio 列字面值 audible（$aud 行）" \
      || fail "C4 无任何 audio 列 = audible 的行（备注里的 AUDIBLE_RMS 不算）"
    [ "${aud_ok:-0}" -ge 1 ] && ok "C4 audible 行同时 ran_ok（$aud_ok 行）" \
      || fail "C4 audible 行不同时 ran_ok"
  else
    fail "C4 缺 $out/matrix-*.tsv（没真跑）"
  fi

  # C5 基线前缀未被改
  if [ -s "$out/baseline-md5.before.tsv" ] && [ -s "$out/baseline-md5.after.tsv" ]; then
    cmp -s "$out/baseline-md5.before.tsv" "$out/baseline-md5.after.tsv" \
      && ok "C5 基线前缀 md5 前后一致" || fail "C5 基线前缀被改（before/after 不一致）"
  else
    fail "C5 缺 baseline-md5 before/after"
  fi
}
