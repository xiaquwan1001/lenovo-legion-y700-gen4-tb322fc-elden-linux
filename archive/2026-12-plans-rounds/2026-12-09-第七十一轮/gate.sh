#!/usr/bin/env bash
# gate.sh — 第七十一轮 lane 门禁（三态：0 PASS / 1 FAIL / 2 用法错）
# 用法: gate.sh [--lane a|b|c|d|all] [--verbose]
# 纪律: 门禁只读产物、不修产物；缺件 = FAIL（不 SKIP，因为四条 lane 都是本轮必须交付的）。
set -u
cd "$(dirname "$0")/../../.." || exit 2
ROOT=$(pwd)
LANE=all
VERB=0
while [ $# -gt 0 ]; do
  case "$1" in
    --lane) LANE=${2:-all}; shift 2 ;;
    --verbose) VERB=1; shift ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done
P=0; F=0
ok()   { P=$((P+1)); echo "PASS  $*"; }
bad()  { F=$((F+1)); echo "FAIL  $*"; }
note() { [ "$VERB" = 1 ] && echo "      $*"; return 0; }

R=$ROOT/reports
OUT=$ROOT/out/atl-r71

# ---------- 公共不变量 ----------
common() {
  # 1) 零实发：send-log.tsv sha 与开工基线一致（基线由 L0 落 .pi/plans/<slug>/sendlog.sha）
  local base=$ROOT/.pi/plans/2026-12-09-第七十一轮/sendlog.sha
  if [ -f "$base" ]; then
    if sha256sum -c "$base" >/dev/null 2>&1; then ok "common/零实发 send-log.tsv sha 未变"; else bad "common/send-log.tsv 变了（本轮禁止实发）"; fi
  else bad "common/缺 sendlog.sha 基线"; fi
  # 2) 禁止面：主台账/UPSTREAM/G1/G2 不得被改；以下三处是 L0 收尾专属写面：
  #    versions/out-artifacts.tsv（造件账本）、TASKS/HUMAN.md（H 条目）、INDEX.md（§0 状态）。
  #    PITFALLS 面自成一套：README = 生成件、sessions/ 下可新增条目，前提是 pitfalls-index --check 自洽。
  local touched pf
  touched=$(git status --porcelain -- INDEX.md TASKS/README.md TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md TASKS/HUMAN.md PITFALLS versions 2>/dev/null \
    | grep -vE 'versions/out-artifacts.tsv$|TASKS/HUMAN.md$|INDEX.md$' || true)
  pf=$(printf '%s\n' "$touched" | grep 'PITFALLS/' || true)
  touched=$(printf '%s\n' "$touched" | grep -v 'PITFALLS/' || true)
  if [ -n "$pf" ]; then
    # 允许：README 被重生成（M）、sessions/ 下新增文件（?? 或 A），且索引自洽
    bad_pf=$(printf '%s\n' "$pf" | grep -vE 'PITFALLS/README\.md$' | grep -vE 'PITFALLS/sessions/' || true)
    if [ -n "$bad_pf" ]; then
      touched="$touched
$bad_pf"
    elif [ -f scripts/pitfalls-index.py ] && python3 scripts/pitfalls-index.py --check >/dev/null 2>&1; then
      note "PITFALLS：README 重生成 + sessions/ 新增条目，索引自洽（不计入禁止面）"
    else
      touched="$touched
$pf"
    fi
  fi
  touched=$(printf '%s\n' "$touched" | grep -c . >/dev/null; printf '%s\n' "$touched" | grep . || true)
  if [ -z "$touched" ]; then ok "common/禁止面（主台账/UPSTREAM/G1/G2）未改；L0 写面（INDEX/HUMAN/out-artifacts）与 PITFALLS 合规"; else bad "common/禁止面被改: $touched"; fi
  # 3) lane b 对 TASKS/next/T89.md 只允许追加：不得删行（count 不减）
  local t89=$ROOT/TASKS/next/T89.md
  local now; now=$(wc -l < "$t89")
  local base_lines=85
  if [ "$now" -ge "$base_lines" ]; then ok "common/T89.md 行数未减（$now >= $base_lines）"; else bad "common/T89.md 被删行（$now < $base_lines）"; fi
}

# ---------- lane a: ATL ----------
lane_a() {
  local rep; rep=$(ls -1 "$R"/atl-*r71*.md 2>/dev/null | head -1)
  if [ -n "${rep:-}" ] && [ -s "$rep" ]; then
    ok "a/报告存在 $rep ($(wc -c < "$rep") B)"
    grep -q '判词' "$rep" && ok "a/报告含判词" || bad "a/报告缺判词表"
    # 三件事必须各有小节
    for k in "PiliNara" "limbus" "Restarter\|生命周期\|Lifecycle"; do
      grep -qi "$k" "$rep" && ok "a/覆盖 $k" || bad "a/缺 $k 小节"
    done
  else bad "a/缺报告 reports/atl-*r71*.md"; fi
  # 产物面
  if [ -d "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then ok "a/产物目录 out/atl-r71 非空"; else bad "a/out/atl-r71 为空"; fi
  [ -s "$OUT/verdict.txt" ] && ok "a/out/atl-r71/verdict.txt 非空" || bad "a/缺/空 out/atl-r71/verdict.txt"
  # APK sha256 + 版本必须落盘（可复现）
  if [ -f "$OUT/apk/SHA256SUMS" ] && [ -s "$OUT/apk/SHA256SUMS" ]; then ok "a/APK sha256 已落盘"; else bad "a/缺 out/atl-r71/apk/SHA256SUMS"; fi
  # 截图（窗口证据）
  if ls "$OUT"/*.png >/dev/null 2>&1 || ls "$OUT"/*/*.png >/dev/null 2>&1; then ok "a/有截图证据"; else bad "a/缺截图（窗口证据）"; fi
  # 阴性对照必须显式写出
  grep -qi '阴性对照' "${rep:-/dev/null}" && ok "a/有阴性对照" || bad "a/缺阴性对照"
}

# ---------- lane b: Turnip ----------
lane_b() {
  local rep=$R/turnip-upstream-r71-20261209.md
  if [ -s "$rep" ]; then ok "b/报告存在 ($(wc -c < "$rep") B)"; else bad "b/缺 $rep"; fi
  local n; n=$(grep -oE 'https?://[^ )>"]+' "$rep" 2>/dev/null | sort -u | wc -l)
  if [ "$n" -ge 5 ]; then ok "b/来源链接 $n 条 (>=5)"; else bad "b/来源链接仅 $n 条 (<5)"; fi
  if grep -q 'freedreno_devices' "$rep" 2>/dev/null && grep -qE '0xffff44050001|0x44050001' "$rep" 2>/dev/null; then ok "b/chip id 现查（表名+id 同现）"; else bad "b/chip id 现查不足（需 freedreno_devices 与 0x…0001 同现）"; fi
  grep -qi '判词\|结论' "$rep" 2>/dev/null && ok "b/含判词" || bad "b/缺判词"
  local _tl _from; _tl=$(wc -l < TASKS/next/T89.md); _from=$(( _tl * 3 / 4 ))
  if tail -n +$((_from+1)) TASKS/next/T89.md | grep -q '^## .*\(r71\|第七十一轮\|2026-12-09\)'; then ok "b/T89.md 末 25% 已追加现查节"; else bad "b/T89.md 末 25% 未追加现查节"; fi
}

# ---------- lane c: 风格矩阵 ----------
lane_c() {
  local rep=$R/reviewer-style-matrix-r71-20261209.md
  if [ -s "$rep" ]; then ok "c/矩阵报告存在 ($(wc -c < "$rep") B)"; else bad "c/缺 $rep"; fi
  local rows; rows=$(grep -cE '^\| *[^ -][^|]*\|' "$rep" 2>/dev/null || echo 0)
  local names; names=$(grep -oE '^\| *\*\*[A-Za-z][^*]+' "$rep" 2>/dev/null | sort -u | wc -l)
  if [ "${rows:-0}" -ge 4 ] && [ "${names:-0}" -ge 3 ]; then ok "c/矩阵 $rows 行 / $names 个不同真人"; else bad "c/矩阵行数 $rows 或去重真人 $names 不足（需 >=4 行且 >=3 人）"; fi
  # 每个真人必须有证据指针（MID / note_ / 文件路径）
  local ev; ev=$(grep -oE 'note_[0-9]+|<[0-9]{8,}[^>]*@[^>]*>|reports/[a-z0-9./-]+\.md|out/[a-z0-9./-]+' "$rep" 2>/dev/null | sort -u | wc -l)
  if [ "$ev" -ge 4 ] && grep -qE 'note[_ ]?`?[0-9]{4,}|[0-9]{7}' "$rep" 2>/dev/null; then ok "c/证据指针 $ev 条 (>=4，含 note id/mid 数字串)"; else bad "c/证据指针 $ev 条或缺 note id"; fi
  local d=$ROOT/out/mail-r71
  local nf; nf=$(find "$d" -name 'reply*.txt' 2>/dev/null | wc -l)
  if [ "$nf" -ge 2 ]; then ok "c/草稿 $nf 封 (>=2)"; else bad "c/草稿仅 $nf 封"; fi
  # 草稿长度硬线：<= 40 行 且 <= 2400 字符
  local badlen=0 f l c
  for f in $(find "$d" -name 'reply*.txt' 2>/dev/null); do
    l=$(wc -l < "$f"); c=$(wc -m < "$f")
    if [ "$l" -gt 40 ] || [ "$c" -gt 2400 ]; then echo "      超线: $f (${l}L/${c}C)"; badlen=$((badlen+1)); fi
  done
  [ "$badlen" -eq 0 ] && ok "c/草稿长度均在硬线内" || bad "c/$badlen 封草稿超长"
  # 必须有 sent/un-sent 判定（未发状态可核）
  if [ -s "$d/STATUS.tsv" ]; then ok "c/out/mail-r71/STATUS.tsv 存在"; else bad "c/缺 out/mail-r71/STATUS.tsv（每封发/未发判定）"; fi
}

# ---------- lane d: 其他待办 ----------
lane_d() {
  local rep=$R/hygiene-r71-20261209.md
  if [ -s "$rep" ]; then ok "d/报告存在 ($(wc -c < "$rep") B)"; else bad "d/缺 $rep"; fi
  # 点名 4 文件：残留 -j26 必须为 0 或被 exempt 覆盖
  local ex=$ROOT/out/hygiene-r71/exemptions.tsv left=0 hit f
  for f in scripts/deploy-v4l2loopback.sh scripts/rambuild.sh scripts/gunyah-rm-bringup.sh scripts/gate-upstream-dtbs.sh scripts/gate-board-dts-pure-upstream.sh; do
    hit=$(grep -c -- '-j26' "$f" 2>/dev/null || true)
    if [ "${hit:-0}" -gt 0 ]; then
      if [ -f "$ex" ] && grep -q "^${f}:" "$ex"; then note "attested-exempt $f"; else echo "      残留 -j26: $f ($hit)"; left=$((left+hit)); fi
    fi
  done
  [ "$left" -eq 0 ] && ok "d/点名脚本无未豁免的裸 -j26" || bad "d/仍有 $left 处未豁免裸 -j26"
  # 机检读数落盘（FAIL 必须 0）
  if [ -s "$ROOT/out/hygiene-r71/check-doctor.txt" ]; then
    # 只认最终汇总行（2026-12-09 r71 修正：旧写法会被各门 selftest 里的 "FAIL=0" 假绿）
    if grep -qE '^== 汇总: FAIL=0 ' "$ROOT/out/hygiene-r71/check-doctor.txt"; then ok "d/check-doctor 汇总 FAIL=0"; else bad "d/check-doctor 汇总非 FAIL=0（见 out/hygiene-r71/check-doctor.txt 末尾）"; fi
  else bad "d/缺 out/hygiene-r71/check-doctor.txt"; fi
}

# ---------- lane e: 自动旋转失效（设备，先只读） ----------
lane_e() {
  local rep=$R/sensor-autorotate-r71-20261209.md
  if [ -s "$rep" ]; then ok "e/报告存在 ($(wc -c < "$rep") B)"; else bad "e/缺 $rep"; fi
  # 必须指到既有加固脚本（文件+命令）
  grep -qE 'deploy-ssc-sensors\.sh|check-doctor\.sh|device-regression\.sh' "$rep" 2>/dev/null && ok "e/已指名体检脚本" || bad "e/未指名体检脚本"
  [ -s "$ROOT/out/sensor-r71/hardening-check.log" ] && ok "e/体检原始日志存在" || bad "e/缺 out/sensor-r71/hardening-check.log"
  # 分层证据：五层面至少各一个关键词
  local k n=0
  for k in 'qrtr\|svc 400' 'iio-sensor-proxy' 'HasAccelerometer' 'orientation-lock' 'transform'; do
    if grep -qi "$k" "$rep" 2>/dev/null; then n=$((n+1)); else echo "      缺层: $k"; fi
  done
  [ "$n" -eq 5 ] && ok "e/五层面均有证据" || bad "e/分层证据不足（$n/5）"
  # 判词 + 处置边界声明
  grep -qi '判词' "$rep" 2>/dev/null && ok "e/含判词" || bad "e/缺判词"
  grep -qi 'hexagonrpcd' "$rep" 2>/dev/null && ok "e/已声明 hexagonrpcd 禁令" || bad "e/未声明 hexagonrpcd 禁令"
  grep -qE '^##+ .*设备改动' "$rep" 2>/dev/null && ok "e/有设备改动清单（锚定标题）" || bad "e/缺锚定的「设备改动」标题"
  # 只读证据：原始命令日志
  [ -s "$ROOT/out/sensor-r71/ro.log" ] && ok "e/只读原始日志存在" || bad "e/缺 out/sensor-r71/ro.log"
}

case "$LANE" in
  a) common; lane_a ;;
  b) common; lane_b ;;
  c) common; lane_c ;;
  d) common; lane_d ;;
  e) common; lane_e ;;
  all) common; lane_a; lane_b; lane_c; lane_d; lane_e ;;
  *) echo "未知 lane: $LANE" >&2; exit 2 ;;
esac
echo "---- PASS=$P FAIL=$F lane=$LANE"
[ "$F" -eq 0 ] || exit 1
exit 0
