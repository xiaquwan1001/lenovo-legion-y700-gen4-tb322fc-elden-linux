#!/bin/bash
# 04-retired.sh — §4 已退场入口不得复辟（2026-10-04 清理）。
# 判据来源：archive/2026-10-04-retired-entrypoints/；机器层快捷入口从 ~/.local/bin 退场。
. "$(dirname "$0")/_lib.sh"

section '4. 已退场入口（2026-10-04 清理，见 archive/2026-10-04-retired-entrypoints/）'
for p in .pi/pi-messenger.json .pi/messenger \
         scripts/swarm.sh scripts/swarm-monitor.sh scripts/y700-swarm-reset.sh \
         scripts/y700-harness-restart.sh scripts/start-y700-harness.sh scripts/apply-swarm-patch.sh \
         patches/pi-messenger-swarm-detach-spawn.patch patches/pi-messenger-swarm-spawn.js.patched; do
  if [ -e "$p" ]; then bad "已退场资产又出现在活跃树: $p"; else ok "无 $p"; fi
done
for f in flashing eacndev lob-remake; do
  [ -e "$HOME/.local/bin/$f" ] && warnf "机器层快捷入口复辟: ~/.local/bin/$f（现役 = cd ~/y700-elden && pi）" || ok "无 ~/.local/bin/$f"
done

# ── 退役脚本台账（2026-12-08 仓库重整 lane C B0）──────────────────────────────
# 口径（实测定的，不是猜的）：本项目「RETIRED」= **保留文件 + 头注释标记**，不是删文件。
#   因此判据不是「文件不得存在」，而是两条：
#     R1 每条账行对应的脚本**必须仍带 `# RETIRED` 头标记**（标记被抹掉 = 静默复活）；
#     R2 退役件**不得被别的脚本的非注释行引用**（真调用会重新激活它；注释里的历史引用不算）。
#   静默退役的反向判据（自报 RETIRED 必须有账行）在 §24。
RETIRED_TSV="$ROOT/versions/retired-scripts.tsv"
if [ ! -f "$RETIRED_TSV" ]; then
  warnf "SKIP 退役脚本台账未建（$RETIRED_TSV）⇒ 「退役件不得回流」判据未核"
else
  n_checked=0; n_bad=0
  while IFS=$'\t' read -r rpath rdate rsup _rest; do
    case "$rpath" in ''|\#*) continue ;; path) continue ;; esac
    n_checked=$((n_checked + 1))
    if [ -f "$ROOT/$rpath" ] && ! grep -q '^# *RETIRED' "$ROOT/$rpath" 2>/dev/null; then
      bad "R1 退役标记被抹: $rpath（账记 $rdate 退役，头注释已无 RETIRED ⇒ 等于静默复活）"; n_bad=$((n_bad + 1))
    fi
    base=$(basename "$rpath")
    hit=$(find "$ROOT/scripts" -maxdepth 1 -type f \( -name '*.sh' -o -name '*.py' \) ! -name "$base" -print0 2>/dev/null \
          | xargs -0 grep -nF -- "$base" 2>/dev/null | grep -v ':[0-9]*:[[:space:]]*#' | head -1)
    if [ -n "$hit" ]; then
      bad "R2 退役件仍被活代码引用: $rpath ← $hit（要复活就改账行回现役，不要留双口径）"; n_bad=$((n_bad + 1))
    fi
  done < "$RETIRED_TSV"
  if [ "$n_checked" -gt 0 ] && [ "$n_bad" -eq 0 ]; then
    ok "退役脚本台账 $n_checked 行：标记在位、无活代码引用（versions/retired-scripts.tsv）"
  elif [ "$n_checked" -eq 0 ]; then
    warnf "SKIP 退役脚本台账 0 行可读（判据未核）"
  fi
fi
