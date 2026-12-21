#!/usr/bin/env bash
# 2026-12-04 第八轮 gate：只看机可判的廉价锚点（L0 复核用）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 90

lane="${1:-all}"
if [ "$lane" = "--lane" ]; then lane="--lane ${2:-}"; fi

need() { [ -s "$1" ] || { echo "MISS: $1 缺失或空"; return 1; }; echo "ok: $1 ($(wc -c <"$1") B)"; }
has() { grep -qiE "$2" "$1" || { echo "MISS: $1 缺 $3"; return 1; }; echo "ok: $1 含 $3"; }

lane_a() {
  local r=0
  need reports/d10-monitor-20261204-c.md || r=1
  has reports/d10-monitor-20261204-c.md '零外发' '零外发声明' || r=1
  has reports/d10-monitor-20261204-c.md '窗口.*UTC' '窗口起止 UTC' || r=1
  has reports/d10-monitor-20261204-c.md 'IMAP' 'IMAP 面' || r=1
  need reports/bot-review-sweep-20261204-c.md || r=1
  has reports/bot-review-sweep-20261204-c.md 'self.?test|自检' 'self-test 读数' || r=1
  need archive/20261219-reports-old/bot-review-tooling-20261204.md || r=1
  python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())" || { echo "MISS: bot-review-check.py 语法"; r=1; }
  if timeout 300 python3 scripts/bot-review-check.py --self-test >/tmp/gate8-a-selftest.log 2>&1; then
    echo "ok: bot-review-check --self-test rc=0"
  else echo "MISS: bot-review-check --self-test 非 0（/tmp/gate8-a-selftest.log）"; r=1; fi
  return $r
}

lane_b() {
  local r=0
  need archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md || r=1
  bash -n scripts/send-preflight.sh || { echo "MISS: send-preflight.sh 语法"; r=1; }
  has archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md 'BASELINE\.tsv' 'BASELINE.tsv 依据' || r=1
  has archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md 'self.?test|自检' 'self-test 读数' || r=1
  need archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md || r=1
  # B3：镜像与出件
  local img; img=$(ls -1 out/t101-dbg-20261204/*.img 2>/dev/null | head -1)
  if [ -n "$img" ]; then echo "ok: $img ($(stat -c%s "$img") B)"; else echo "MISS: out/t101-dbg-20261204/*.img"; r=1; fi
  need archive/20261219-reports-old/t101-debug-img-20261204.md || r=1
  has archive/20261219-reports-old/t101-debug-img-20261204.md 'initcall_debug' 'initcall_debug cmdline' || r=1
  # 越界：在飞系列补丁冻结
  if git diff --quiet -- patches/upstream/; then echo "ok: 在飞补丁冻结"; else echo "MISS: patches/upstream 被改"; r=1; fi
  return $r
}

lane_c() {
  local r=0
  need archive/20261219-reports-old/droidloom-58-prep-20261204.md || r=1
  need archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md || r=1
  for s in scripts/droidloom-58-upgrade.sh scripts/droidloom-58-vendor-only.sh; do
    if [ -s "$s" ]; then sh -n "$s" && echo "ok: $s sh -n" || { echo "MISS: $s 语法"; r=1; }
    else echo "MISS: $s 缺失"; r=1; fi
  done
  has archive/20261219-reports-old/droidloom-58-prep-20261204.md 'timeout' 'timeout 轮询修法' || r=1
  has archive/20261219-reports-old/droidloom-58-prep-20261204.md 'grim' 'grim 判据处置' || r=1
  has archive/20261219-reports-old/droidloom-58-prep-20261204.md '零上机|未上机|不上机' '零上机声明' || r=1
  # 设备零写：本 lane 不许出现 device-ctl 写子命令的调用痕迹（只扫报告）
  if grep -qE 'device-ctl (put|flash|write|reboot)' archive/20261219-reports-old/droidloom-58-prep-20261204.md; then
    echo "WARN: 报告里出现设备写命令（人工看一眼是否为「L0 待执行」）"; fi
  return $r
}

lane_d() {
  local r=0
  need archive/20261219-reports-old/t105-atl-p0-20261204.md || r=1
  need scripts/atl-p0-build.sh || r=1
  bash -n scripts/atl-p0-build.sh 2>/dev/null && echo "ok: atl-p0-build.sh 语法" || { echo "MISS: atl-p0-build.sh 语法"; r=1; }
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'CONFIG_COMPAT' '题② 32 位取证' || r=1
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'wolfSSL|wolfssl' 'wolfSSL 步' || r=1
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'bionic_translation' 'bionic_translation 步' || r=1
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'art_standalone' 'art_standalone 步' || r=1
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'android_translation_layer|android-translation-layer' 'ATL 步' || r=1
  has archive/20261219-reports-old/t105-atl-p0-20261204.md 'dalvikvm' 'dalvikvm 判据' || r=1
  return $r
}

case "$lane" in
  --lane\ a) lane_a; exit $? ;;
  --lane\ b) lane_b; exit $? ;;
  --lane\ c) lane_c; exit $? ;;
  --lane\ d) lane_d; exit $? ;;
  all) ;;
  *) echo "用法: $0 [--lane a|b|c|d]"; exit 90 ;;
esac

rc=0
for f in lane_a lane_b lane_c lane_d; do $f || rc=1; done
if ! git diff --quiet -- TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md; then
  echo "MISS: 任务状态文件被 lane 改动"; rc=1
fi
echo "== 汇总: rc=$rc =="
exit $rc
