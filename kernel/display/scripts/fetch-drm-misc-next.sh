#!/usr/bin/env bash
# fetch-drm-misc-next.sh — 取一棵可复现的 drm-misc-next 树，供 send-preflight.sh 的 G1 用正确基线判。
#
# 为什么存在（2026-12-04）：
#   DRM 系列（如 kernel/display/drafts/drm-panel-failed-state-v5-20261204）合并进的是 drm-misc-next，
#   其 BASELINE.tsv 的 tree_ref = drm-misc@drm-misc-next。send-preflight.sh 的默认 BASE_TAGS 恒
#   mainline（v7.3.6-base/v7.3.6），两树 drm_panel.c 已分叉 ⇒ DRM 系系列结构性假红（G1）。
#   本脚本只负责「按需取树 + 对账 blob」，不改 preflight 本体、不改补丁。
#
# 取树口径：
#   --depth 1 --filter=blob:none（promisor 部分克隆）+ sparse-checkout（cone）
#   只留 drivers/gpu/drm、include/drm、scripts（checkpatch.pl/spelling.txt）与顶层
#   Makefile/Kbuild/Kconfig 等 apply/checkpatch 必需件 ⇒ 树体积远小于整棵内核。
#   可重复执行：已有树就 fetch --depth 1 + reset --hard FETCH_HEAD，不重建。
#
# --check 模式：不联网，只校验树里 HEAD:<path> 的 blob 是否与 BASELINE.tsv 逐字一致。
#   rc: 0 = 全部一致；1 = 有不一致（或树缺失/sha 取不到）；2 = 用法/环境错误。
#
# 用法:
#   kernel/display/scripts/fetch-drm-misc-next.sh [--dest <dir>] [--branch <name>] [--baseline <tsv>]
#                                  [--check] [--no-sparse] [--timeout <sec>]
# 默认:
#   dest = ~/y700-elden/kernel/cache/src/drm-misc-next（不入仓）
#   branch = drm-misc-next
#   baseline = kernel/display/drafts/drm-panel-failed-state-v5-20261204/BASELINE.tsv
# 网络走默认代理 env（http_proxy 等）；每条网络命令都套 timeout -k。
set -uo pipefail

REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in repo" >&2; exit 2; }
REMOTE_URL=${DRM_MISC_URL:-https://gitlab.freedesktop.org/drm/misc/kernel.git}
DEST=${HOME}/y700-elden/kernel/cache/src/drm-misc-next
BRANCH=drm-misc-next
BASELINE="$REPO/kernel/display/drafts/drm-panel-failed-state-v5-20261204/BASELINE.tsv"
CHECK_ONLY=0
SPARSE=1
NET_TIMEOUT=900
KILL_AFTER=15
# cone 模式：sparse 目录的父目录里的文件（含仓根 Makefile/Kbuild/Kconfig）会自动留下。
SPARSE_DIRS="drivers/gpu/drm include/drm scripts"

usage() { sed -n '2,30p' "$0"; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dest) DEST="${2:?}"; shift 2;;
    --branch) BRANCH="${2:?}"; shift 2;;
    --baseline) BASELINE="${2:?}"; shift 2;;
    --check) CHECK_ONLY=1; shift;;
    --no-sparse) SPARSE=0; shift;;
    --timeout) NET_TIMEOUT="${2:?}"; shift 2;;
    -h|--help) usage;;
    *) echo "unknown arg: $1" >&2; usage;;
  esac
done

say() { echo "$*"; }
now() { date -u +%Y%m%dT%H%M%SZ; }
tmo() {
  local rc
  timeout -k "$KILL_AFTER" "$NET_TIMEOUT" "$@"; rc=$?
  # 124 = timeout(1) 超时；137 = 被 KILL_AFTER 的 SIGKILL 收掉
  if [ $rc -eq 124 ] || [ $rc -eq 137 ]; then
    say "!! 命令超时（timeout -k ${KILL_AFTER} ${NET_TIMEOUT}s）：$*" >&2
  fi
  return $rc
}

# ---- 读 BASELINE.tsv：path<TAB>tree_ref<TAB>blob（# 开头为注释）----
baseline_rows() {
  awk -F'\t' 'NF>=3 && $1 !~ /^#/ && $1 != "" { printf "%s\t%s\t%s\n", $1, $2, $3 }' "$BASELINE"
}

check_blobs() {
  local rows r=0
  rows=$(baseline_rows)
  if [ -z "$rows" ]; then
    say "!! $BASELINE 里没有可对账的行" >&2; return 2
  fi
  say "== blob 对账（tree: $DEST, baseline: ${BASELINE#$REPO/}）=="
  printf '%-32s %-12s %-42s %-42s %s\n' path tree_ref expected got verdict
  while IFS=$'\t' read -r path ref want; do
    got=$(git -C "$DEST" rev-parse -q --verify "HEAD:$path" 2>/dev/null)
    if [ "$got" = "$want" ]; then
      printf '%-32s %-12s %-42s %-42s %s\n' "$path" "${ref#*@}" "$want" "$got" MATCH
    else
      printf '%-32s %-12s %-42s %-42s %s\n' "$path" "${ref#*@}" "$want" "${got:-<missing>}" MISMATCH
      r=1
    fi
  done <<<"$rows"
  return $r
}

if [ ! -f "$BASELINE" ]; then
  say "!! baseline 不可读：$BASELINE" >&2; exit 2
fi

# ---- --check：只校验，不联网 ----
if [ "$CHECK_ONLY" = 1 ]; then
  if [ ! -d "$DEST/.git" ]; then
    say "!! 树不存在：$DEST（先不带 --check 跑一次取树）" >&2; exit 1
  fi
  say "tree: $DEST"
  say "head: $(git -C "$DEST" rev-parse HEAD 2>/dev/null)"
  check_blobs || exit 1
  say "CHECK_OK blob 与 BASELINE.tsv 全部一致"
  exit 0
fi

# ---- 取树 ----
t0=$(date +%s)
say "remote: $REMOTE_URL"
say "branch: $BRANCH"
say "dest:   $DEST"
say "start:  $(now)"

if [ ! -d "$DEST/.git" ]; then
  say "-- 新建树"
  mkdir -p "$(dirname "$DEST")" || exit 2
  git init -q "$DEST" || exit 2
  git -C "$DEST" remote add origin "$REMOTE_URL" || exit 2
  # 只取需要的 ref，别把整仓的 ref 都拉一遍
  git -C "$DEST" config remote.origin.fetch "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH"
  git -C "$DEST" config core.sparseCheckoutCone true
fi

say "-- fetch --depth 1 --filter=blob:none origin $BRANCH"
tmo git -C "$DEST" fetch --depth 1 --filter=blob:none origin "$BRANCH" || { say "!! fetch 失败 rc=$?" >&2; exit 1; }

if [ "$SPARSE" = 1 ]; then
  say "-- sparse-checkout（cone）: $SPARSE_DIRS"
  # shellcheck disable=SC2086
  tmo git -C "$DEST" sparse-checkout set --cone $SPARSE_DIRS || { say "!! sparse-checkout 失败 rc=$?" >&2; exit 2; }
fi

say "-- checkout -B $BRANCH FETCH_HEAD（按稀疏面取 blob，走网络）"
tmo git -C "$DEST" checkout -q --force -B "$BRANCH" FETCH_HEAD || { say "!! checkout 失败 rc=$?" >&2; exit 1; }
git -C "$DEST" reset -q --hard FETCH_HEAD || { say "!! reset 失败" >&2; exit 1; }

elapsed=$(( $(date +%s) - t0 ))
head_sha=$(git -C "$DEST" rev-parse HEAD)
say "head:   $head_sha（$BRANCH）"
say "size:   $(du -sh "$DEST" 2>/dev/null | awk '{print $1}')"
say "elapsed: ${elapsed}s"

dirty=$(git -C "$DEST" status --porcelain 2>/dev/null)
if [ -n "$dirty" ]; then
  say "!! 树不干净（$(printf '%s\n' "$dirty" | wc -l) 项）——G1 累积模式会退回逐枚" >&2
fi

check_blobs; rc=$?
if [ $rc -ne 0 ]; then
  say "!! blob 与 BASELINE.tsv 不一致（HEAD=$head_sha）：该系列基线已不是当前 $BRANCH 的 HEAD，" >&2
  say "   G1 仍可能假红；需按 BASELINE 记录的 commit 取，或先 rebase 系列。" >&2
  exit 1
fi
say "FETCH_OK $head_sha $BRANCH"
exit 0
