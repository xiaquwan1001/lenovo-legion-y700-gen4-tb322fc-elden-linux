#!/bin/bash
# tree-lease.sh — 一次性内核/上游树的「地契」登记簿（take / list / renew / release / gc；额外租约根 `--path`）。
#
# 为什么有它（device/reports/tmp-tree-policy-20261208.md §4）：agent 每建一棵干净树就 `git worktree add`
# 到 /tmp（74 份报告有足迹），建树动作里没有 owner/到期，收尾也没有触发点；/tmp 又不是 tmpfs
# （根盘普通目录），于是积到 228 GiB。本脚本照 `build-slot` 的形状只做**登记 + 回收**：
# 树的 checkout 仍由 git worktree 完成（旧 `scripts/lane.sh` 已因「两套 worktree 管理器打架」退役，
# 这里不重犯）。状态根放 `~/y700-elden/kernel/cache/trees/.leases/`（不放 /tmp：防止 /tmp 变 tmpfs 时
# 「有树无租」）。全量清单看一眼的入口 = `tree-lease list` 或 `ls ~/y700-elden/kernel/cache/trees/active`。
#
# 用法：
#   tree-lease take <owner> <tag> --base <repo> [--sha <committish>] [--ttl S] [--pid P] [--round R]
#       建 `~/y700-elden/kernel/cache/trees/active/<tag>`（git worktree add --detach）+ 写 lease。
#       owner 写「项目:任务」；--ttl 0 = 不自动回收（长期单例）；默认 TTL = 7 天（磁盘量级≠CPU）。
#   tree-lease list | brief | json      在租 + 过期 + 未登记的树
#   tree-lease renew <id> [--ttl S]     续租
#   tree-lease release <id>             worktree remove --force + 删 lease
#   tree-lease gc [--apply]             默认 dry-run；--apply 才删；含未提交改动的树一律跳过并点名
#   tree-lease --selftest               5 条阴控 + 1 条正控（临时 base 仓夹具，不碰真仓）
#
# 额外租约根（--path <root>，可重复；等价 env TREE_LEASE_EXTRA_ROOTS）：租约根随树根的地方
# 看不见（典型 = rambuild 的 `/dev/shm/elden`，LEASE_ROOT=$RAM_ROOT ⇒ lease 在 <root>/.leases）。
# list/brief/json/gc/renew/release 都接受 --path；<root>/.leases/<id>.lease 与 <root>/active/<tag>
# 按同一套判据处理。gc 只回收 --path 指到根里的过期/失踪租约，不动别的根。
# 建树仍只走 take（树根由 TREE_LEASE_ROOT 决定，rambuild 就是这么用的）。
#
# lease 文件 = TSV 一行（列固定，少列也按空读）：
#   id  tag  owner  round  created  ttl  pid  path  base
#   样例：aw86927-v5  aw86927-v5  y700-elden:aw86927-v5-r59  -  1796700000  604800  0
#         /home/xuqianhui/y700-elden/kernel/cache/trees/active/aw86927-v5
#         /home/xuqianhui/y700-elden/kernel/cache/src/geekidos-linux
# 过期判据：age > ttl（ttl=0 永不自动回收）或 pid≠0 且进程已消失超过 GRACE_SEC。
# 退出码：0 正常；1 运行失败（worktree add/remove 失败）；2 参数错误（含无 owner）。
#
# 测试用时钟覆盖：TREE_LEASE_NOW=<epoch>（只给 --selftest / 门夹具造「已过期」用，正常别设）。

set -uo pipefail

SELF_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
SELF="$SELF_DIR/$(basename -- "$0")"

TREES_ROOT="${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}"
# TREE_LEASE_DIR 只当「主根内的状态目录」用：只换 TREE_LEASE_ROOT 而忘了换 DIR 时，租约会被写进
# 另一个根的 .leases（自测 2026-12-08 实测到了）⇒ 不落在主根下就忽略并提示。
if [ -n "${TREE_LEASE_DIR:-}" ] && [ "${TREE_LEASE_DIR#"$TREES_ROOT"/}" = "$TREE_LEASE_DIR" ]; then
	printf 'tree-lease: 注意：TREE_LEASE_DIR=%s 不在 TREE_LEASE_ROOT=%s 下，改用根内 .leases\n' \
		"$TREE_LEASE_DIR" "$TREES_ROOT" >&2
	TREE_LEASE_DIR=""
fi
STATE_DIR="${TREE_LEASE_DIR:-$TREES_ROOT/.leases}"
ACTIVE_DIR="$TREES_ROOT/active"
GC_LOG="$TREES_ROOT/gc.log"
EXTRA_ROOTS="${TREE_LEASE_EXTRA_ROOTS:-}"   # 空格/冒号分隔的额外租约根

DEFAULT_TTL=604800     # 7 天（§5.2：白天建树/隔天再用是常态，不能照 CPU 槽位的 2 h）
GRACE_SEC=90           # pid 已死后再宽限（同 build-slot）

now_epoch() { if [ -n "${TREE_LEASE_NOW:-}" ]; then printf '%s' "$TREE_LEASE_NOW"; else date +%s; fi; }
human_age() { local s=$1; if [ "$s" -lt 60 ]; then echo "${s}s"; elif [ "$s" -lt 3600 ]; then echo "$((s/60))m"; elif [ "$s" -lt 86400 ]; then echo "$((s/3600))h"; else echo "$((s/86400))d"; fi; }
die() { printf 'tree-lease: %s\n' "$2" >&2; exit "$1"; }
lease_file() { printf '%s/%s.lease' "$STATE_DIR" "$1"; }
lease_get() { cut -f"$2" "$1" 2>/dev/null; }

# ---- 多租约根：主根（TREE_LEASE_ROOT / TREE_LEASE_DIR）在前，额外根来自 --path / env
leases_dir_of() { if [ "$1" = "$TREES_ROOT" ]; then printf '%s' "$STATE_DIR"; else printf '%s/.leases' "$1"; fi; }
active_dir_of() { if [ "$1" = "$TREES_ROOT" ]; then printf '%s' "$ACTIVE_DIR"; else printf '%s/active' "$1"; fi; }
roots_list() { # 去重、跳过不存在且无 .leases 的根；主根总是列出
  local r seen=" "
  for r in "$TREES_ROOT" $(printf '%s' "$EXTRA_ROOTS" | tr ':' ' '); do
    [ -n "$r" ] || continue
    case "$seen" in *" $r "*) continue ;; esac
    seen="$seen$r "
    printf '%s\n' "$r"
  done
}
add_extra_root() { # <root>：追加额外租约根（--path 用）
  [ -n "$1" ] || die 2 "--path 需要一个目录（租约根，其下有 .leases/）"
  [ -d "$1" ] || die 2 "--path 目录不存在：$1"
  case " $EXTRA_ROOTS " in *" $1 "*) return 0 ;; esac
  EXTRA_ROOTS="${EXTRA_ROOTS:+$EXTRA_ROOTS }$1"
}
resolve_lease() { # <id> ⇒ 在全部根里找一个 lease 文件；重名/找不到都报错
  local id="$1" r f hits=0 found=""
  while IFS= read -r r; do
    f="$(leases_dir_of "$r")/$id.lease"
    [ -e "$f" ] || continue
    hits=$((hits + 1)); found="$f"
  done < <(roots_list)
  [ "$hits" -lt 2 ] || die 2 "id '$id' 在多个租约根里同名（用 TREE_LEASE_ROOT 或 --path 指明根）"
  [ "$hits" -eq 1 ] || die 1 "无此 lease：$id"
  printf '%s' "$found"
}

# lease 状态：fresh / expired / pid-gone（后两者 = 可回收）
lease_state() {
  local f="$1" created ttl pid age
  created="$(lease_get "$f" 5)"; ttl="$(lease_get "$f" 6)"; pid="$(lease_get "$f" 7)"
  age=$(( $(now_epoch) - ${created:-0} ))
  if [ "${ttl:-0}" != "0" ] && [ "$age" -gt "${ttl:-$DEFAULT_TTL}" ]; then echo expired; return 0; fi
  if [ -n "${pid:-}" ] && [ "$pid" != "0" ] && ! kill -0 "$pid" 2>/dev/null && [ "$age" -gt "$GRACE_SEC" ]; then
    echo pid-gone; return 0
  fi
  echo fresh
}

git_common_dir() { # <base> ⇒ base 的公共 .git 目录绝对路径（worktree 的 .git 是文件，故走 rev-parse）
  local b="$1" d
  d="$(git -C "$b" rev-parse --git-common-dir 2>/dev/null)" || return 1
  case "$d" in
  /*) printf '%s' "$d" ;;
  *) printf '%s/%s' "$(cd "$b" && pwd -P)" "$d" ;;
  esac
}

with_lock() { # <base> <cmd...> — 对 <base>/.git 的 worktree registry 一把锁（§5.4，跨 base 不串行）
  local b="$1"; shift
  local d
  d="$(git_common_dir "$b")" || { "$@"; return $?; }
  if command -v flock >/dev/null 2>&1; then
    ( flock 9; "$@" ) 9>"$d/tree-lease.lock"
  else
    "$@"
  fi
}

# ---------------------------------------------------------------- take
do_take_locked() {
  local path="$1" base="$2" sha="$3"
  git -C "$base" worktree prune 2>/dev/null || true   # 清掉别人 rm -rf 留下的幽灵注册
  git -C "$base" worktree add --detach "$path" "$sha"
}

do_take() {
  local owner="" tag="" base="" sha="" ttl="$DEFAULT_TTL" pid=0 round="-"
  owner="${1:-}"; shift || true
  tag="${1:-}"; shift || true
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --base) base="${2:-}"; shift 2 || shift || true ;;
    --sha) sha="${2:-}"; shift 2 || shift || true ;;
    --ttl) ttl="${2:-}"; shift 2 || shift || true ;;
    --pid) pid="${2:-0}"; shift 2 || shift || true ;;
    --round) round="${2:-}"; shift 2 || shift || true ;;
    *) die 2 "take: 未知参数 $1" ;;
    esac
  done
  [ -n "$owner" ] || die 2 "take: 需要 <owner>（写成 项目:任务；无 owner 的 lease 判非法）"
  [ -n "$tag" ] || die 2 "take: 需要 <tag>"
  case "$tag" in *[!A-Za-z0-9._-]*) die 2 "take: <tag> 只允许 [A-Za-z0-9._-]（会当目录名与 lease id）：$tag" ;; esac
  [ -n "$base" ] || die 2 "take: 需要 --base <repo>"
  case "$ttl" in ''|*[!0-9]*) die 2 "take: --ttl 必须是非负整数" ;; esac
  case "$pid" in ''|*[!0-9]*) die 2 "take: --pid 必须是整数" ;; esac
  base="$(cd "$base" 2>/dev/null && pwd -P)" || die 2 "take: --base 不存在：$base"
  git -C "$base" rev-parse --git-dir >/dev/null 2>&1 || die 2 "take: --base 不是 git 仓库：$base"
  [ -n "$sha" ] || sha="HEAD"

  local path f
  path="$ACTIVE_DIR/$tag"
  f="$(lease_file "$tag")"
  [ ! -e "$f" ] || die 1 "take: tag '$tag' 已有 lease（先 release $(head -1 "$f" | cut -f1)，或换个 tag）"
  [ ! -e "$path" ] || die 1 "take: 目标路径已存在且不是本租约的树：$path（先人工确认再删）"
  mkdir -p "$STATE_DIR" "$ACTIVE_DIR" || die 1 "take: 无法创建 $STATE_DIR 或 $ACTIVE_DIR"

  with_lock "$base" do_take_locked "$path" "$base" "$sha" || die 1 "take: git worktree add 失败（base=$base sha=$sha）"
  # id = tag：同名 tag 天然唯一，`ls ~/y700-elden/kernel/cache/trees/.leases` 一眼可读
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$tag" "$tag" "$owner" "$round" "$(now_epoch)" "$ttl" "$pid" "$path" "$base" >"$f.tmp" &&
    mv "$f.tmp" "$f" || { rm -f "$f.tmp"; die 1 "take: 写 lease 失败：$f"; }
  printf 'TAKEN %s owner=%s ttl=%s %s\n' "$tag" "$owner" "$ttl" "$path"
}

# ---------------------------------------------------------------- renew / release
do_renew() {
  local id="${1:-}" ttl=""
  shift || true
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --ttl) ttl="${2:-}"; shift 2 || shift || true ;;
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) die 2 "renew: 未知参数 $1" ;;
    esac
  done
  [ -n "$id" ] || die 2 "renew: 需要 <id>"
  local f; f="$(resolve_lease "$id")"
  case "${ttl:-0}" in ''|*[!0-9]*) die 2 "renew: --ttl 必须是非负整数" ;; esac
  [ -n "$ttl" ] || ttl="$(lease_get "$f" 6)"
  awk -F'\t' -v OFS='\t' -v c="$(now_epoch)" -v t="$ttl" '{$5=c; $6=t; print}' "$f" >"$f.tmp" &&
    mv "$f.tmp" "$f" || die 1 "renew: 写 lease 失败：$f"
  printf 'RENEWED %s ttl=%s\n' "$id" "$ttl"
}

do_release() {
  local id=""
  local id_args=()
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) id_args+=("$1"); shift ;;
    esac
  done
  [ "${#id_args[@]}" -gt 0 ] || die 2 "release: 需要 <id>"
  local f path base
  f="$(resolve_lease "${id_args[0]}")"
  id="${id_args[0]}"
  path="$(lease_get "$f" 8)"; base="$(lease_get "$f" 9)"
  if [ -e "$path" ]; then
    if [ -n "$base" ] && git -C "$base" rev-parse --git-dir >/dev/null 2>&1; then
      with_lock "$base" git -C "$base" worktree remove --force "$path" 2>/dev/null || {
        printf 'tree-lease: release: worktree remove 失败（目录仍在：%s）；lease 保留，可重试或人工处理\n' "$path" >&2
        exit 1
      }
    else
      printf 'tree-lease: release: base 不可用（%s），只删目录不做 worktree remove\n' "${base:-空}" >&2
      rm -rf "$path"
    fi
  elif [ -n "$base" ] && git -C "$base" rev-parse --git-dir >/dev/null 2>&1; then
    with_lock "$base" git -C "$base" worktree prune 2>/dev/null || true
  fi
  rm -f "$f"
  printf 'RELEASED %s\n' "$id"
}

# ---------------------------------------------------------------- list / brief / json
list_rows() { # 每行：state<TAB>id<TAB>owner<TAB>age<TAB>ttl<TAB>pid<TAB>path<TAB>root
  local r f
  while IFS= read -r r; do
    for f in "$(leases_dir_of "$r")"/*.lease; do
      [ -e "$f" ] || continue
      local id owner created ttl pid path age
      id="$(lease_get "$f" 1)"; owner="$(lease_get "$f" 3)"; created="$(lease_get "$f" 5)"
      ttl="$(lease_get "$f" 6)"; pid="$(lease_get "$f" 7)"; path="$(lease_get "$f" 8)"
      age=$(( $(now_epoch) - ${created:-0} ))
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(lease_state "$f")" "$id" "$owner" "$age" "$ttl" "$pid" "$path" "$r"
    done
  done < <(roots_list)
}

do_list() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) die 2 "list: 未知参数 $1（只认 --path <root>）" ;;
    esac
  done
  printf '== 内核树 leases（%s；根 = %s）==\n' "$(date '+%F %T')" "$(printf '%s' "$(roots_list)" | paste -sd '、' -)"
  local state id owner age ttl pid path root n=0
  while IFS=$'\t' read -r state id owner age ttl pid path root; do
    [ -n "${id:-}" ] || continue
    n=$((n + 1))
    local flag=""
    [ "$state" = expired ] && flag=" ← 过期未回收（gc 可清）"
    [ "$state" = pid-gone ] && flag=" ← pid $pid 已不在（gc 可清）"
    [ "$ttl" = 0 ] && flag=" ← ttl=0（长期单例，不自动回收）"
    if [ ! -e "$path" ]; then flag="$flag ← 目录已失踪（gc 清 lease）"
    elif [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]; then
      flag="$flag ← 目录有未提交改动（gc 一律 SKIP，不回收）"
    fi
    printf '  %-10s %-24s owner=%-34s 已租 %-6s ttl=%-8s %s%s\n' \
      "$state" "$id" "$owner" "$(human_age "$age")" "$ttl" "$path" "$flag"
  done < <(list_rows)
  [ "$n" -eq 0 ] && echo "  （无 lease）"
  # active/ 下没有 lease 的目录：只报，不删（可能是别人手工建的树，交人工裁决）
  local d r
  while IFS= read -r r; do
    for d in "$(active_dir_of "$r")"/*/; do
      [ -d "$d" ] || continue
      [ -e "$(leases_dir_of "$r")/$(basename "$d").lease" ] && continue
      printf '  [unregistered] %s 没有 lease（只报不删）\n' "${d%/}"
    done
  done < <(roots_list)
  printf '结论：收尾跑 `tree-lease gc`（默认就是 dry-run，**没有** --dry-run 开关）确认可回收项；能删的再 `gc --apply`。\n'
}

do_brief() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) die 2 "brief: 未知参数 $1（只认 --path <root>）" ;;
    esac
  done
  local state id owner age ttl pid path root used=0 expired=0 gone=0
  while IFS=$'\t' read -r state id owner age ttl pid path root; do
    [ -n "${id:-}" ] || continue
    used=$((used + 1))
    case "$state" in expired) expired=$((expired + 1)) ;; pid-gone) gone=$((gone + 1)) ;; esac
  done < <(list_rows)
  printf 'TREES used=%s expired=%s pid-gone=%s root=%s | %s\n' "$used" "$expired" "$gone" "$TREES_ROOT" \
    "$([ $((expired + gone)) -gt 0 ] && echo "跑 tree-lease gc 回收" || echo '无过期租约')"
}

do_json() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) die 2 "json: 未知参数 $1（只认 --path <root>）" ;;
    esac
  done
  local state id tag owner round created ttl pid path base age r sep="" items="[" roots_json="[" rsep=""
  local f
  while IFS= read -r r; do
    roots_json+="${rsep}\"${r}\""; rsep=","
    for f in "$(leases_dir_of "$r")"/*.lease; do
      [ -e "$f" ] || continue
      id="$(lease_get "$f" 1)"; tag="$(lease_get "$f" 2)"; owner="$(lease_get "$f" 3)"
      round="$(lease_get "$f" 4)"; created="$(lease_get "$f" 5)"; ttl="$(lease_get "$f" 6)"
      pid="$(lease_get "$f" 7)"; path="$(lease_get "$f" 8)"; base="$(lease_get "$f" 9)"
      state="$(lease_state "$f")"; age=$(( $(now_epoch) - ${created:-0} ))
      items+="${sep}{\"id\":\"${id}\",\"tag\":\"${tag}\",\"owner\":\"${owner}\",\"round\":\"${round}\",\"created\":${created:-0},\"ttl\":${ttl:-0},\"pid\":\"${pid}\",\"ageSec\":${age},\"state\":\"${state}\",\"path\":\"${path}\",\"base\":\"${base}\",\"leaseRoot\":\"${r}\"}"
      sep=","
    done
  done < <(roots_list)
  items+="]"; roots_json+="]"
  printf '{"ts":"%s","root":"%s","roots":%s,"leases":%s}\n' "$(date -Iseconds)" "$TREES_ROOT" "$roots_json" "$items"
}

# ---------------------------------------------------------------- gc
gc_log() { local msg="$1" root="${2:-$TREES_ROOT}"; [ -d "$root" ] && printf '%s %s\n' "$(date -u +%FT%TZ)" "$msg" >>"$root/gc.log" 2>/dev/null || true; }

do_gc() {
  local apply=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
    --apply) apply=1; shift ;;
    --path) add_extra_root "${2:-}"; shift 2 || shift || true ;;
    *) die 2 "gc: 未知参数 $1（只认 --apply / --path <root>）" ;;
    esac
  done
  local f id state path base reason n=0 skipped=0 r
  for r in $(roots_list); do
  for f in "$(leases_dir_of "$r")"/*.lease; do
    [ -e "$f" ] || continue
    id="$(lease_get "$f" 1)"; path="$(lease_get "$f" 8)"; base="$(lease_get "$f" 9)"
    state="$(lease_state "$f")"
    reason=""
    if [ ! -e "$path" ]; then
      reason="dir-gone"
    elif [ "$state" = expired ]; then
      reason="expired"
    elif [ "$state" = pid-gone ]; then
      reason="pid-gone"
    fi
    [ -n "$reason" ] || continue
    # 未提交改动 = 硬跳过（§5.2 三重防线之二）；dir-gone 没有可查的树
    if [ "$reason" != dir-gone ] && [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]; then
      printf 'SKIP %s (%s：含未提交改动，不回收)\n' "$id" "$reason"
      skipped=$((skipped + 1))
      continue
    fi
    n=$((n + 1))
    if [ "$apply" != 1 ]; then
      printf 'DRY %s (%s：%s)\n' "$id" "$reason" "$path"
      continue
    fi
    if [ "$reason" = dir-gone ]; then
      if [ -n "$base" ] && git -C "$base" rev-parse --git-dir >/dev/null 2>&1; then
        with_lock "$base" git -C "$base" worktree prune 2>/dev/null || true
      fi
    else
      if [ -z "$base" ] || ! git -C "$base" rev-parse --git-dir >/dev/null 2>&1; then
        printf 'SKIP %s (%s：base 不可用，无法 worktree remove)\n' "$id" "$reason"
        continue
      fi
      if ! with_lock "$base" git -C "$base" worktree remove --force "$path" 2>/dev/null; then
        printf 'SKIP %s (%s：worktree remove 失败)\n' "$id" "$reason"
        continue
      fi
    fi
    rm -f "$f"
    gc_log "GC $id $reason $path" "$r"
    printf 'GC %s (%s：%s)\n' "$id" "$reason" "$path"
  done
  done
  if [ "$apply" = 1 ]; then
    printf '结论：gc --apply 回收 %s 条，跳过 %s 条（含未提交改动/base 不可用）。\n' "$n" "$skipped"
  else
    printf '结论：dry-run 可回收 %s 条，跳过 %s 条；确认后加 --apply。\n' "$n" "$skipped"
  fi
}

# ---------------------------------------------------------------- selftest
do_selftest() {
	# pre-commit hook 会注入 GIT_INDEX_FILE / GIT_DIR 等，夹具里的 `git init` 与 `worktree add`
	# 会继承它们而失败（2026-12-08 实测：hook 下 1/5，直接跑 5/5）⇒ 自测一律在干净 git 环境里跑。
	unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
	      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH
  local tmpd rc=0 pass=0 fail=0
  tmpd="$(mktemp -d "${TMPDIR:-/tmp}/tree-lease-selftest.XXXXXX")" || {
    echo "selftest: [FAIL] 无法建临时目录" >&2
    return 1
  }
  # shellcheck disable=SC2064
  trap "rm -rf '$tmpd'" EXIT INT TERM
  st_ok() { pass=$((pass + 1)); printf 'selftest: [ok]   %s\n' "$1"; }
  st_bad() { fail=$((fail + 1)); rc=1; printf 'selftest: [FAIL] %s\n' "$1"; }

  # 夹具 base：临时 bare 仓 + 一次 commit（不碰真仓）
  local base="$tmpd/base.git" tree commit
  git init -q --bare "$base" 2>/dev/null || { echo "selftest: [FAIL] git init 失败" >&2; return 1; }
  tree="$(git -C "$base" hash-object -t tree /dev/null)"
  commit="$(git -C "$base" -c user.email=selftest@example.com -c user.name=selftest commit-tree "$tree" -m init)"
  git -C "$base" update-ref HEAD "$commit"

  export TREE_LEASE_ROOT="$tmpd/trees"
  export TREE_LEASE_DIR="$tmpd/trees/.leases"
  mkdir -p "$TREE_LEASE_DIR" "$TREE_LEASE_ROOT/active"

  # P1 正控：take → lease + 树都在 → release → 两者都清掉
  if "$SELF" take "selftest:positive" pos --base "$base" --ttl 600 >/dev/null 2>&1 &&
    [ -e "$TREE_LEASE_DIR/pos.lease" ] && [ -d "$TREE_LEASE_ROOT/active/pos" ]; then
    if "$SELF" release pos >/dev/null 2>&1 && [ ! -e "$TREE_LEASE_DIR/pos.lease" ] && [ ! -e "$TREE_LEASE_ROOT/active/pos" ]; then
      st_ok "P1 正控 take→release 全链（树与 lease 各自消失）"
    else
      st_bad "P1 正控：release 后仍有残留（lease 或目录）"
    fi
  else
    st_bad "P1 正控：take 未建出 lease 或树"
  fi

  # N1 阴控：过期未释放 ⇒ gc 可回收（dry-run 点名且不删）
  TREE_LEASE_NOW=1000000 "$SELF" take "selftest:expired" exp --base "$base" --ttl 10 >/dev/null 2>&1
  local out
  out="$(TREE_LEASE_NOW=1000011 "$SELF" gc 2>&1)"
  if printf '%s\n' "$out" | grep -q '^DRY exp (expired'; then
    if [ -d "$TREE_LEASE_ROOT/active/exp" ]; then
      st_ok "N1 阴控：过期未释放 ⇒ gc dry-run 点名 exp，且未删树"
    else
      st_bad "N1 阴控：dry-run 就删了树（默认必须是只读）"
    fi
  else
    st_bad "N1 阴控：过期 lease 未被 gc 识别（输出：$(printf '%s' "$out" | head -1)）"
  fi

  # N2 阴控：无 owner ⇒ 判非法（rc=2，且不留下 lease/树）
  local rc2=0
  "$SELF" take "" noowner --base "$base" >/dev/null 2>&1 || rc2=$?
  if [ "$rc2" = 2 ] && [ ! -e "$TREE_LEASE_DIR/noowner.lease" ] && [ ! -e "$TREE_LEASE_ROOT/active/noowner" ]; then
    st_ok "N2 阴控：无 owner ⇒ rc=2 判非法（无残留）"
  else
    st_bad "N2 阴控：无 owner 没被拒（rc=$rc2）"
  fi

  # N3 阴控：目录失踪但 lease 在 ⇒ gc --apply 清 lease 并点名
  "$SELF" take "selftest:gone" gone --base "$base" --ttl 600 >/dev/null 2>&1
  rm -rf "$TREE_LEASE_ROOT/active/gone"
  out="$("$SELF" gc 2>&1)"
  if printf '%s\n' "$out" | grep -q '^DRY gone (dir-gone'; then
    out="$("$SELF" gc --apply 2>&1)"
    if printf '%s\n' "$out" | grep -q '^GC gone (dir-gone' && [ ! -e "$TREE_LEASE_DIR/gone.lease" ]; then
      st_ok "N3 阴控：目录失踪但 lease 在 ⇒ gc --apply 清 lease 并点名"
    else
      st_bad "N3 阴控：gc --apply 没清掉 dir-gone 的 lease"
    fi
  else
    st_bad "N3 阴控：dir-gone 未被识别"
  fi

  # N4 阴控：含未提交改动 ⇒ gc 必须跳过并点名
  TREE_LEASE_NOW=2000000 "$SELF" take "selftest:dirty" dirty --base "$base" --ttl 10 >/dev/null 2>&1
  printf 'wip\n' >"$TREE_LEASE_ROOT/active/dirty/untracked.txt"
  out="$(TREE_LEASE_NOW=2000011 "$SELF" gc --apply 2>&1)"
  if printf '%s\n' "$out" | grep -q '^SKIP dirty'; then
    if [ -d "$TREE_LEASE_ROOT/active/dirty" ] && [ -e "$TREE_LEASE_DIR/dirty.lease" ]; then
      st_ok "N4 阴控：含未提交改动 ⇒ gc 跳过并点名，树与 lease 都还在"
    else
      st_bad "N4 阴控：gc 仍删了含未提交改动的树"
    fi
  else
    st_bad "N4 阴控：含未提交改动的树没被跳过"
  fi

  # N5 阴控：额外租约根（--path）—— 根 2 里的过期租约，不给 --path 时看不见，给了 gc 才点名
  local root2="$tmpd/trees2"
  mkdir -p "$root2/.leases" "$root2/active"
  TREE_LEASE_ROOT="$root2" TREE_LEASE_DIR="$root2/.leases" TREE_LEASE_NOW=3000000 \
    "$SELF" take "selftest:extra" extra --base "$base" --ttl 10 >/dev/null 2>&1
  local no_path out2
  no_path="$(TREE_LEASE_NOW=3000011 "$SELF" list 2>&1)"
  out2="$(TREE_LEASE_NOW=3000011 "$SELF" gc --path "$root2" 2>&1)"
  if printf '%s\n' "$no_path" | grep -q ' extra '; then
    st_bad "N5 阴控：未给 --path 却看见了根 2 的 lease（默认根走漏）"
  elif printf '%s\n' "$out2" | grep -q '^DRY extra (expired'; then
    st_ok "N5 阴控：额外租约根 --path 生效（不给看不见 / 给了 gc 点名）"
  else
    st_bad "N5 阴控：gc --path 没看到根 2 的过期 lease（输出：$(printf '%s' "$out2" | head -1)）"
  fi
  "$SELF" release extra --path "$root2" >/dev/null 2>&1 || true

  # 清夹具（dirty 树带未提交改动，用 release --force 语义清掉后再删临时根）
  "$SELF" release dirty >/dev/null 2>&1 || true
  "$SELF" release exp >/dev/null 2>&1 || true

  printf 'selftest: %s/%s 通过（1 正控 + 5 阴控）\n' "$pass" "$((pass + fail))"
  return "$rc"
}

# ---------------------------------------------------------------- main
usage() { sed -n '2,40p' "$SELF"; }

cmd="${1:-list}"; shift || true
case "$cmd" in
take) do_take "$@" ;;
renew) do_renew "$@" ;;
release) do_release "$@" ;;
list) do_list "$@" ;;
brief) do_brief "$@" ;;
json) do_json "$@" ;;
gc) do_gc "$@" ;;
--selftest | selftest) do_selftest ;;
-h | --help | help) usage ;;
*) die 2 "未知命令：$cmd（take/list/brief/json/renew/release/gc/--selftest）" ;;
esac
