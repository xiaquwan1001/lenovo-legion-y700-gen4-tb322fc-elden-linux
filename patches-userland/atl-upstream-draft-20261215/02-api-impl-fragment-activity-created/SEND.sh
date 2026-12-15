#!/usr/bin/env bash
# SEND.sh — 02 `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate` 一键投递（草案 → 上游 MR）
#
# **默认 dry-run**：只打印将执行的命令与 MR 载荷（不推分支、不建 MR、不发评论）。
# 只有显式加 `--yes` 才会真的 push 到 fork 并 POST MR。
#
# 三件事（只写 fork 分支，不动上游 default 分支）：
#   1) 在 clone 里从上游 master 的固定基线 `BASE_SHA` 起分支、`git am` 本目录补丁（= `git apply --check` 同源）；
#   2) `git push <fork> HEAD:refs/heads/<BRANCH>`；
#   3) 从 **fork 侧** 建 MR：`POST /projects/89936235/merge_requests` + `target_project_id=23475119`
#      （从目标仓发起会 403 —— T109 三条坑①）。
#
# 用法：
#   bash SEND.sh [--yes] [--clone <dir>] [--work <dir>]
#     --yes          真投递（需 glab 已登录、git 对 fork 有推权限）
#     --work <dir>   新 clone 落点（默认 out/atl-upstream-send-<UTC>/02-fragment-activity-created）
#     --clone <dir>  复用已有 clone（必须干净、含 BASE_SHA）
#   bash SEND.sh --help
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../.." && pwd)"

NAME="02-fragment-activity-created"
BRANCH="fix/fragment-activity-created"
TITLE="FragmentTransaction: defer onActivityCreated to Activity.onPostCreate"
BASE_SHA="2db81583224fa23503ef38ada9dcc25340a5652a"
UPSTREAM_URL="https://gitlab.com/android_translation_layer/android_translation_layer.git"
PROJECT_UPSTREAM=23475119
PROJECT_FORK=89936235
FORK_PUSH_URL="https://gitlab.com/xiaquwan1001/android_translation_layer.git"
PATCH="$HERE/0001-FragmentTransaction-defer-onActivityCreated-to-Activity-onPostCreate.patch"
DESC_SRC="$HERE/MR-DESCRIPTION.md"

YES=0
WORK="$REPO/out/atl-upstream-send-$(date -u +%Y%m%dT%H%M%SZ)/$NAME"
CLONE=""

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) awk 'NR>=1 && NR<=24' "$0" | grep '^#' | cut -c3-; exit 0 ;;
    --yes) YES=1; shift ;;
    --work) WORK="${2:?--work 需要值}"; shift 2 ;;
    --clone) CLONE="${2:?--clone 需要值}"; shift 2 ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

[ -f "$PATCH" ] || { echo "[env] 缺补丁: $PATCH" >&2; exit 2; }
[ -f "$DESC_SRC" ] || { echo "[env] 缺描述: $DESC_SRC" >&2; exit 2; }

# 只取 PASTE-BEGIN / PASTE-END 之间的正文（准入记录段不上 MR）
DESC_TMP="$(mktemp)"
trap 'rm -f "$DESC_TMP"' EXIT
awk '/^---PASTE-BEGIN---$/{f=1;next} /^---PASTE-END---$/{f=0} f' "$DESC_SRC" > "$DESC_TMP"
[ -s "$DESC_TMP" ] || { echo "[env] 描述里没有 PASTE-BEGIN/PASTE-END 块" >&2; exit 2; }
lines="$(awk 'END{print NR}' "$DESC_TMP")"; chars="$(wc -m < "$DESC_TMP")"
echo "[desc] $lines 行 / $chars 字符（硬线 ≤30 行 / ≤1200 字符）"
[ "$chars" -le 1200 ] || { echo "[gate] 描述超过 1200 字符（upstream-pr-etiquette 硬线）" >&2; exit 1; }

echo "[plan] base=$BASE_SHA branch=$BRANCH"
echo "[plan] 1) clone $UPSTREAM_URL -> ${CLONE:-$WORK} && git checkout -b $BRANCH $BASE_SHA && git am $PATCH"
echo "[plan] 2) git push $FORK_PUSH_URL HEAD:refs/heads/$BRANCH"
echo "[plan] 3) glab api --hostname gitlab.com -X POST projects/$PROJECT_FORK/merge_requests"
echo "          -f source_branch=$BRANCH -f target_branch=master -f target_project_id=$PROJECT_UPSTREAM"
echo "          -f title=\"$TITLE\" -F description=@<提取出的正文>"
echo "[plan] 投前提醒：同仓每轮 ≤1 条（!368/!369/!373/!374 在飞）；先看有没有维护者新回复"

if [ "$YES" != 1 ]; then
  echo "[dry-run] 未推分支、未建 MR。真投递：bash $0 --yes"
  echo "---- MR description payload ----"
  cat "$DESC_TMP"
  echo "---- end ----"
  exit 0
fi

# ---- 真投递 ----
DIR="${CLONE:-$WORK}"
if [ -z "$CLONE" ]; then
  [ -e "$DIR" ] && { echo "[env] clone 目标已存在: $DIR" >&2; exit 2; }
  mkdir -p "$(dirname "$DIR")"
  timeout -k 10 300 git clone --quiet "$UPSTREAM_URL" "$DIR"
fi
git -C "$DIR" fetch --quiet origin master
git -C "$DIR" cat-file -e "$BASE_SHA^{commit}" || { echo "[env] clone 里没有基线 $BASE_SHA" >&2; exit 2; }
git -C "$DIR" checkout --quiet -B "$BRANCH" "$BASE_SHA"
git -C "$DIR" am "$PATCH"
head_subj="$(git -C "$DIR" log -1 --format=%s)"
[ "$head_subj" = "$TITLE" ] || { echo "[env] commit subject 不符: $head_subj" >&2; exit 1; }
echo "[send] commit: $(git -C "$DIR" rev-parse HEAD)"

timeout -k 10 120 git -C "$DIR" push "$FORK_PUSH_URL" "HEAD:refs/heads/$BRANCH"
echo "[send] pushed $BRANCH to fork $PROJECT_FORK"

timeout -k 10 120 glab api --hostname gitlab.com -X POST "projects/$PROJECT_FORK/merge_requests" \
  -f source_branch="$BRANCH" -f target_branch=master -f target_project_id="$PROJECT_UPSTREAM" \
  -f title="$TITLE" -F description=@"$DESC_TMP" > "$HERE/MR-CREATE.json"
echo "[send] MR created:"; python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["iid"], d["web_url"])' "$HERE/MR-CREATE.json"
echo "[next] 立刻把 iid/URL/时间写进本目录 SENT.md（同轮报备）"
