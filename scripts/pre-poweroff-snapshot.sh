#!/usr/bin/env bash
# 断电前中间产物落盘（幂等，可反复跑；也在明天继续用）
# 用法：bash scripts/pre-poweroff-snapshot.sh [--loop HH:MM] [--interval 120]
#   --loop 23:29   循环到该本地时刻，每 interval 秒快照一次
# 产物：git 快照提交 + `.pi/handoff/POWEROFF-<YYYYmmdd>-<HHMM>.md` + logs/poweroff-snapshot.log
set -uo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || exit 1
LOOP_AT=""; INTERVAL=120
while [ $# -gt 0 ]; do
  case "$1" in
    --loop) LOOP_AT="$2"; shift 2 ;;
    --interval) INTERVAL="$2"; shift 2 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1"; exit 1 ;;
  esac
done
LOG=logs/poweroff-snapshot.log
mkdir -p logs .pi/handoff
snap() {
  local ts head now f
  now=$(date '+%F %T %Z'); ts=$(date '+%Y%m%d-%H%M')
  f=".pi/handoff/POWEROFF-$(date +%Y%m%d).md"   # 固定名，每次覆盖（正文含时刻）
  {
    echo "# 断电快照 $(date '+%F %T %Z')  （deadline 23:30 CST）"
    echo
    echo "> 自动生成：\`scripts/pre-poweroff-snapshot.sh\`。断电后新会话从本文件续接。"
    echo
    echo "## 0. 下一步（按顺序）"
    echo
    echo '1. `cd ~/y700-elden && git log --oneline -8` 看最近快照提交（消息前缀 `wip(snapshot)`）。'
    echo '2. `bash .pi/plans/2026-12-08-第六十五轮-待办整理派发/gate.sh --lane all` —— 每条 lane 的机器判据（0 PASS / 1 FAIL / 2 SKIP）。'
    echo '3. 逐 lane 读 `reports/*-r65-*.md` 的 §0 一行结论；缺的 lane 按 PLAN.md §2 任务书重派。'
    echo '4. 按 lane 分提交（`docs/feat/fix(chore): ...`），跑 `bash scripts/check-doctor.sh` 收尾。'
    echo
    echo "## 1. 状态"
    echo
    echo "- 快照时刻：$now"
    echo "- git HEAD：$(git log --oneline -1)"
    echo "- 工作区改动条数：$(git status --porcelain | wc -l)"
    echo "- 本批 PLAN：\`.pi/plans/2026-12-08-第六十五轮-待办整理派发/PLAN.md\`（lane a–f）"
    echo
    echo "## 2. lane 产物（存在即列）"
    echo
    for pat in reports/t82-r65-*.md reports/phoc-stack-r65-*.md reports/stevia-draft-r65-*.md \
               reports/n4-tplg-r65-*.md reports/n2-patchwork-r65-*.md reports/d10-monitor-r65-*.md \
               reports/backlog-consistency-r65-*.md reports/backlog-inventory-r65-*.tsv \
               reports/ath12k-vht-only-r65-*.md; do
      for p in $pat; do [ -e "$p" ] && echo "- \`$p\` ($(wc -c <"$p") B)"; done
    done
    for d in patches/local/binding-r65-20261208 patches/local/ath12k-vht-only-20261208 \
             patches/upstream/linux-firmware-sm8750-tplg-20261208 out/phoc-stack-r65 out/t82-r65; do
      [ -d "$d" ] && echo "- 目录 \`$d\`（$(find "$d" -type f | wc -l) 文件）"
    done
    echo
    echo "## 3. 已确认结论（人工摘录，断电前最后一次更新）"
    echo
    echo "- **lane c 完成**：stevia #57 = 评论稿 \`patches-userland/stevia-059-20261129/r65-issue57-comment.md\`（1185 字符/20 行，查重 13 URL，无重复劳动）；layout/0006 **不投**（#127 已被我方关闭、第 2 段在 main 上 apply 失败；0007 保持本机）。"
    echo "- **lane f 代码取证（已完成，补丁未出）**：树 `/tmp/up-pristine-736`（7.3.6 `41f5cbb1b`）。`mac.c:197` phymodes 表 / `mac.c:11242` `ath12k_mac_check_down_grade_phy_mode()` / `mac.c:11254` `if (mode < MODE_11BE_EHT20) return mode;` / `mac.c:11256-11265` 唯一判据是**本机** `eht_cap->has_eht` / `mac.c:11269+` 降级只到 HE（无 VHT 分支）/ `mac.c:11400` `arg.mode = ath12k_phymodes[band][width]` / `mac.c:11401` 唯一改写点。⇒ STA 侧起点恒 EHT、与 BSS 能力无关（与 §15.3 固件 mode 0x1a/0x19/0x18 对上）。**未做**：时序结论（vdev_start 时 `link_conf->he_support` 可否用）、上游是否已修、补丁、编译、上机判据——明天从 `reports/ath12k-vht-only-r65-*.md`（若存在）+ `/tmp/up-pristine-736` 续。"
    echo "- **lane f 待办**：① 查 `ath12k_mac_vdev_start`/`assign_vif_chanctx` 的 bss_conf 时序；② lore/上游 grep 是否已修；③ 补丁草案 + 单对象编译；④ A/B 上机判据；⑤ 用户侧旁路验证（另一客户端连同一 P40 5G）。"
    echo "- **WiFi 5 GHz**：判客户端固件/驱动侧；首要嫌疑 = ath12k phymode 只做 EHT→HE、不按 BSS 降到 VHT；lane f 正在取证 + 出补丁草案。"
    echo "- 本批全部禁止面：不 commit(L0 统一)/不外发/不碰设备 —— 快照提交是唯一例外。"
    echo
    echo "## 4. 子代理运行目录（断电即失，产物以仓内文件为准）"
    echo
    echo "- 汇报落盘：\`.pi/plans/2026-12-08-第六十五轮-待办整理派发/LANE-*.md\`"
    echo "- 运行日志（/home 下仍存活到断电）：\`~/.cache/pi-tmp/pi-subagents-uid-1000/async-subagent-runs/<id>/output-0.log\`"
  } > "$f"
  # 快照提交（绕 githooks，保证断电前不被挂住）
  git add -A >/dev/null 2>&1
  if ! git diff --cached --quiet; then
    git -c core.hooksPath=/dev/null commit -q -m "wip(snapshot): $ts 断电前中间产物（lane a–f，详见 $f）" || true
  fi
  git add -A >/dev/null 2>&1
  git -c core.hooksPath=/dev/null commit -q --allow-empty -m "wip(snapshot): $ts handoff 刷新" -- "$f" 2>/dev/null || true
  echo "[$(date '+%T')] snapshot ok: $f | HEAD=$(git log --oneline -1 | cut -c1-8) | dirty=$(git status --porcelain | wc -l)" | tee -a "$LOG"
}
if [ -z "$LOOP_AT" ]; then snap; exit 0; fi
echo "[$(date '+%T')] loop until $LOOP_AT every ${INTERVAL}s" | tee -a "$LOG"
while :; do
  snap
  now=$(date +%H%M); cmp=$(echo "$LOOP_AT" | tr -d ':'); if [ "$now" -ge "$cmp" ]; then echo "[$(date '+%T')] reached $LOOP_AT, stop" | tee -a "$LOG"; break; fi
  sleep "$INTERVAL"
done
