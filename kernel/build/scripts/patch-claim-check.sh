#!/usr/bin/env bash
# patch-claim-check.sh — 修前向门禁：补丁 commit message 里的论断必须能在 pristine 上游树里找到。
#
# 为什么存在（2026-12-01）：
#   0002 被 Luca Weiss 拒："all three claims are completely bogus … you run this on a
#   completely different source tree"；0001 被 Konrad Dybcio 拒："this is slop"。
#   根因：claim 是对着本地 payload 树（kernel/cache/build/daily，含 replay 补丁）写的，
#   而 pristine v7.3.6 的 leds-qcom-flash.c 对 power-supplies|battery-* 零命中。
#
# 判据口径：
#   pristine = geekidos-linux 仓库的 v7.3.6-base tag（无该 tag 时回退 v7.3.6）。
#   本地 payload 树（kernel/cache/build/daily 等）**不算**证据，--local-tree 只用来诊断
#   "为什么写补丁的人以为它存在"（= 循环自证）。
#
# 能力边界：本脚本判不了语义（行号对不对得上论断、属性该不该声明），
#   只判"证据能否在 pristine 树里找到"：文件/行存在性 + 字符串零命中检查。
#
# in-tree 消费者检查（2026-12-01 恢复条件③）：
#   0001 vdda-supply 的事实全真但被 Konrad 判 "slop… brings no practical benefit"：
#   上游没有任何板级 DT 真正用这个属性。--consumer-property 在 pristine 树的
#   arch/*/boot/dts/**/*.dts* 里 grep 该属性；计数 = 0 ⇒ FAIL（除非
#   --allow-no-consumer="<理由>"，降为 [warn] 并写进输出）。
#   --consumers <binding-or-prop> 是 --consumer-property 的别名（传属性名或
#   binding 路径均可，均按属性名字符串在 DTS 里找；不做语义解析）。
#   作用域（2026-12-01 裁决 A）：`--consumer-compatible <compat>`（可多次，命中任一即算，
#   子串匹配）把计数限制在 compatible 含该串的 DTS 节点内；判定只看 scoped 数。
#   全局命中照打但标 [info]（前 5 个命中含其 compatible），不进判定——通用属性
#   （如 vdda-supply）在别的子系统节点上有大量假阳性命中，别误当消费者。
#   未给 --consumer-compatible 时退回全局计数判 FAIL（对通用属性会被假阳性掩盖，
#   binding 类补丁应带作用域）。消费者检测口径：属性在 compatible 节点块内，
#   或属性所在节点是 `&label { }` / `name { }` override、其 label/节点名在树上解析到
#   带 matching compatible 的节点（dtsi 定义 + 板级 `&label { prop }` 也算消费者）。
#   边界：这是纯文本/块级扫描，不做 phandle 语义；跨文件 label 解析只认
#   "label: name@... { compatible = ... }" 的定义形态。include 闭包按 basename 传递求
#   多跳（板 dts → pmic/modem dtsi → SoC dtsi 这种三段链是上游常态，2026-12-02 修）；
#   override 文件必须经 include 链真的包含定义文件才算消费者，否则同名 label 会串台。
#   --auto-consumers 配合 --patch：对 commit message 里的 *-supply 与补丁在
#   Documentation/devicetree/bindings/** 中新增的属性名自动跑一次。
#   边界：这是纯字符串扫描——属性以 regex/枚举形态出现在 DTS、或消费者在
#   arch 之外（如 examples/）都判不到；全自动只覆盖这两个来源，其余仍需显式传参。
#
# 用法:
#   patch-claim-check.sh --patch <file.patch> [--tree <pristine-dir>]
#                        [--grep <token>]... [--local-tree <dir>] [--self-test]
# 退出码: 0 全绿; 1 有 FAIL; 2 环境不满足（树/补丁缺失、worktree 建不出来）。
set -u

# pre-commit hook 会导出 GIT_DIR/GIT_INDEX_FILE 等（PITFALLS #874）：本脚本只在显式 -C/路径上工作，
# 继承 hook 环境会让 `worktree add` 拿父仓的 index 而建不出树 ⇒ 入口处一律剥掉。
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH

SELF="$(readlink -f "$0")"
PRISTINE_SRC=/home/xuqianhui/y700-elden/kernel/cache/src/geekidos-linux
# 长期单例（tree-lease `--ttl 0`）：pristine 树按 tag 跨轮复用、不参与自动回收。
# 旧路径 /tmp/patch-claim-check-pristine 仍然可用（PATCH_CLAIM_TREE 覆盖）。
TREE_LEASE="${PATCH_CLAIM_LEASE:-$(dirname "$SELF")/tree-lease.sh}"
TREES_ROOT="${PATCH_CLAIM_TREES_ROOT:-${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}}"
ACTIVE_DIR="$TREES_ROOT/active"
DEFAULT_TREE="${PATCH_CLAIM_TREE:-$ACTIVE_DIR/patch-claim-pristine}"
LEASE_TTL="${PATCH_CLAIM_TREE_TTL:-0}"
PRISTINE_TAGS="v7.3.6-base v7.3.6"

PATCH=""
TREE=""
LOCAL_TREE=""
SELF_TEST=0
ALLOW_NO_CONSUMER=""
AUTO_CONSUMERS=0
declare -a GREPS=() CONSUMER_PROPS=() CONSUMER_COMPS=()

usage() { sed -n '2,27p' "$0"; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --patch) PATCH="${2:?}"; shift 2;;
    --tree) TREE="${2:?}"; shift 2;;
    --local-tree) LOCAL_TREE="${2:?}"; shift 2;;
    --grep) GREPS+=("${2:?}"); shift 2;;
    --consumer-property) CONSUMER_PROPS+=("${2:?}"); shift 2;;
    --consumer-compatible) CONSUMER_COMPS+=("${2:?}"); shift 2;;
    --consumers) CONSUMER_PROPS+=("${2:?}"); shift 2;;
    --allow-no-consumer) ALLOW_NO_CONSUMER="${2:?}"; shift 2;;
    --auto-consumers) AUTO_CONSUMERS=1; shift;;
    --self-test) SELF_TEST=1; shift;;
    -h|--help) usage;;
    *) echo "unknown arg: $1" >&2; exit 2;;
  esac
done

fail=0
say() { echo "$*"; }
pass() { say "[ok]   $*"; }
fail_line() { say "[FAIL] $*"; fail=1; }

active_tag() { # $1 = 树路径 → 若它就在 $ACTIVE_DIR/<tag> 下则打印 tag（否则 rc=1）
  local p="$1" t
  case "$p" in "$ACTIVE_DIR"/*) ;; *) return 1 ;; esac
  t="${p#"$ACTIVE_DIR"/}"
  case "$t" in */*|"") return 1 ;; esac
  printf '%s' "$t"
}

lease_renew() { # 树已在 ⇒ 有租约就续（心跳）；没租约只提示，不凭空造（tree-lease 没有 adopt）
  local tag
  tag=$(active_tag "$DEFAULT_TREE") || return 0
  if [ -e "$TREES_ROOT/.leases/$tag.lease" ]; then
    TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" renew "$tag" >/dev/null 2>&1 || true
  else
    echo "patch-claim-check: 提示：$DEFAULT_TREE 在 active/ 但没有 lease 登记（tree-lease list 会报 unregistered）；删掉它重跑或手工 tree-lease take 补登记" >&2
  fi
  return 0
}

resolve_tree() {
  # $1 = 期望的树目录（可能为空）→ echo 解析后的 pristine 目录，失败返回非 0
  if [ -n "$1" ]; then
    [ -d "$1" ] || { echo "tree not a directory: $1" >&2; return 2; }
    echo "$1"; return 0
  fi
  if [ -d "$DEFAULT_TREE" ]; then lease_renew; echo "$DEFAULT_TREE"; return 0; fi
  local tag wt_tag
  for tag in $PRISTINE_TAGS; do
    if git -C "$PRISTINE_SRC" rev-parse -q --verify "$tag" >/dev/null 2>&1; then
      if wt_tag=$(active_tag "$DEFAULT_TREE"); then
        mkdir -p "$ACTIVE_DIR"
        if TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" take "y700-elden:patch-claim-check" "$wt_tag" \
             --base "$PRISTINE_SRC" --sha "$tag" --ttl "$LEASE_TTL" >/dev/null 2>&1; then
          echo "$DEFAULT_TREE"; return 0
        fi
        continue
      fi
      # 兼容：PATCH_CLAIM_TREE 指到 active/ 之外（如旧的 /tmp 路径）⇒ 老路建树，不登记
      mkdir -p "$(dirname "$DEFAULT_TREE")"
      if git -C "$PRISTINE_SRC" worktree add --detach "$DEFAULT_TREE" "$tag" >/dev/null 2>&1; then
        echo "$DEFAULT_TREE"; return 0
      fi
    fi
  done
  echo "cannot materialize pristine tree from $PRISTINE_SRC (tags: $PRISTINE_TAGS)" >&2
  return 2
}

# commit message = 补丁里第一个独立 "---" 行之前的内容（0004 的披露块在 --- 之后，不计）
commit_msg() { sed '1,/^---$/d' "$1" | sed 's/^/\x01/' >/dev/null; awk 'BEGIN{d=0} /^---$/{d=1; exit} {print}' "$1"; }

# 从 commit message 提取 file.ext:NNN[-MMM] 引用（排除 URL 里的冒号）
extract_refs() { commit_msg "$1" | grep -oP '(?<!/)\b[A-Za-z0-9_][A-Za-z0-9_./-]*\.[A-Za-z0-9]+:[0-9]+(-[0-9]+)?' | sort -u; }

# 从 Subject + commit body 提取反引号/双引号包裹的标识符（auto-grep，能力有限：
# 只扫无空白的 token，属性名/函数名形态；含空格的散文引语一律忽略）
extract_backticks() {
  commit_msg "$1" | grep -oP '(?<=`)[^`]+(?=`)|(?<=")[^"]+(?=")' \
    | grep -P '^[A-Za-z0-9][A-Za-z0-9,._+-]*$' | sort -u
}

grep_token() { # $1=tree $2=token → 输出命中, rc=0 有命中
  grep -rn --exclude-dir=.git --binary-files=without-match -F -e "$2" "$1" 2>/dev/null
}

check_ref() { # $1=tree $2=local-tree $3=path:line[-end]
  local ref="$3" path line end p nl
  path="${ref%%:*}"
  line="${ref##*:}"; line="${line%%-*}"
  end="$line"; case "${ref##*:}" in *-*) end="${ref##*-}";; esac
  p="$1/$path"
  if [ ! -f "$p" ]; then
    # commit message 里可能只写 basename，在 pristine 树里按文件名解析唯一路径
    p=$(find "$1" -path "$1/.git" -prune -o -name "${path##*/}" -type f -print 2>/dev/null | head -1)
  fi
  if [ -f "$p" ]; then
    say "       (resolved: ${p#"$1"/})"
    nl=$(wc -l < "$p")
    if [ "$line" -ge 1 ] && [ "$line" -le "$nl" ]; then
      pass "ref $ref exists in pristine:"
      sed -n "${line},${end}p" "$p" | sed 's/^/       | /'
    else
      fail_line "ref $ref: line $line out of range (file has $nl lines)"
    fi
  else
    fail_line "ref $ref: file missing in pristine tree"
    if [ -n "$2" ]; then
      local lp
      lp=$(find "$2" -path "$2/.git" -prune -o -name "${path##*/}" -type f -print 2>/dev/null | head -1)
      if [ -n "$lp" ]; then
        say "       -> present only in LOCAL tree $lp (circular self-verification: claim written against payload tree)"
        sed -n "${line},${line}p" "$lp" 2>/dev/null | sed 's/^/       local | /'
      fi
    fi
  fi
}

DTS_SUBDIRS="${DTS_SUBDIRS:-arch/arm64/boot/dts/qcom}"   # 默认只扫 qcom 板级 DT（全树扫描 = 2000+ 文件 × awk，实测 >300 s，见 kernel/build/archive/20261219-reports-old/patch-claim-consumers-20261201.md）
dts_dirs() { # $1=tree → 空格分隔的待扫目录
  local d out=""
  for d in $DTS_SUBDIRS; do [ -d "$1/$d" ] && out="$out $1/$d"; done
  echo "$out"
}
dts_grep() { # $1=tree $2=prop → 输出待扫目录下 dts/dtsi 中的命中（file:line）
  # 注释行不算消费者：属性名只出现在 /* … */ 或 // 注释里时不得计入（否则花体字注释能给绿判）
  find $(dts_dirs "$1") -name '*.dts' -o -name '*.dtsi' -o -name '*.dts.S' 2>/dev/null \
    | xargs -r grep -H -n -F -e "$2" 2>/dev/null \
    | grep -vE '^[^:]*:[0-9]+:[[:space:]]*(//|/\*|\*)' \
    | sed "s#^$1/##"
}

# pass A: 收集 "label: name@x { compatible = ...; }" 与裸节点名 → compatible 映射
# pass B: 逐行扫描，属性命中时判定其所在节点（块内 compatible 或 label/节点名解析）是否 matching
# $1=tree $2=prop $3=comps(空格分隔,可空) → 输出 scoped 命中 file:line:text
dts_node_awk() { # 共用的节点栈扫描 awk 主体；$1=flush模式(map|scan)
  cat <<'AWKEOF'
      /^[[:space:]]*compatible[[:space:]]*=/ && n > 0 {
        s = $0; sub(/^[[:space:]]*compatible[[:space:]]*=[[:space:]]*/, "", s)
        gsub(/["\t;]/, "", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
        comp[n] = comp[n] " " s; havecomp[n] = 1
      }
      /^[[:space:]]*([A-Za-z0-9_$-]+:[[:space:]]*)?[&/@A-Za-z0-9_$,@.-]+[[:space:]]*\{/ {
        hdr = $0; gsub(/^[[:space:]]+/, "", hdr); gsub(/[[:space:]]*\{.*$/, "", hdr)
        n++; hdrs[n] = hdr; comp[n] = ""; havecomp[n] = 0
      }
AWKEOF
}

dts_grep_scoped() {
  # pass A: 收集每文件 label/节点名→compatible 定义 + include 边（basename 级）；
  # pass B: 命中行的节点若块内有 matching compatible，或其 &label/节点名经
  #   include 闭包解析到 matching compatible 的定义（跨文件 dtsi+板级 override），
  #   记为 scoped 命中。per-file 解析避免跨 SoC 同名 label（如 pcie0）串台。
  local tree="$1" prop="$2" comps="$3" f map
  map=$(mktemp) || return 2
  find $(dts_dirs "$tree") -name '*.dts' -o -name '*.dtsi' 2>/dev/null | while read -r f; do
    {
      dts_node_awk
      cat <<'AWKEOF'
      {
        tmp = $0; gsub(/[^{}]/, "", tmp)
        m = length(tmp)
        for (i = 1; i <= m; i++) {
          if (substr(tmp, i, 1) == "}") {
            if (n > 0 && havecomp[n]) {
              h = hdrs[n]; lbl = h; nm = h
              if (h ~ /^&/) { lbl = substr(h, 2); nm = "" }
              else if (match(h, /^([A-Za-z0-9_$-]+):[[:space:]]*/)) {
                lbl = substr(h, 1, RLENGTH - 1); nm = substr(h, RLENGTH + 1)
              }
              sub(/:$/, "", lbl)
              gsub(/[[:space:]]/, "", lbl); if (lbl != "") print "D" file "\t" lbl "\t" comp[n] >> MAPF
              gsub(/[[:space:]]/, "", nm); if (nm != "") print "D" file "\t" nm "\t" comp[n] >> MAPF
            }
            n--
          }
        }
      }
      /^[[:space:]]*(#include|\/include\/)[[:space:]]*["<]?([^">]+)[">]?/ {
        inc = $0; sub(/^[[:space:]]*(#include|\/include\/)[[:space:]]*["<]?/, "", inc)
        sub(/[">].*$/, "", inc); sub(/.*\//, "", inc)
        if (inc != "") print "I" file "\t" inc >> MAPF
      }
AWKEOF
    } | awk -v MAPF="$map" -v file="${f#"$tree"/}" -f /dev/stdin "$f" 2>/dev/null || true
  done
  find $(dts_dirs "$tree") -name '*.dts' -o -name '*.dtsi' 2>/dev/null | while read -r f; do
    {
      cat <<'AWKEOF'
      NR == FNR {
        t = substr($1, 1, 1)
        if (t == "D") {
          df = $1; sub(/^D/, "", df); key = $2
          $1 = ""; $2 = ""; sub(/^[[:space:]]*[[:space:]]/, "", $0)
          gsub(/^[[:space:]]+/, "", $0)
          def[key] = def[key] df "|" $0 ";;"
        } else {
          df = $1; sub(/^I/, "", df); sub(/.*\//, "", df); to = $2
          inc[df] = inc[df] " " to " "
        }
        next
      }
      function closure(ff,   seen, todo, out, base, a, k, i) {
        b = ff; sub(/.*\//, "", b)
        out = " " b " "; todo = b "\n"; seen = " " b " "
        while (todo != "") {
          i = index(todo, "\n")
          if (i > 0) { base = substr(todo, 1, i - 1); todo = substr(todo, i + 1) }
          else { base = todo; todo = "" }
          gsub(/^[ \t]+|[ \t]+$/, "", base)
          if (base in inc) {
            k = split(inc[base], a, " ")
            for (i = 1; i <= k; i++) if (a[i] != "" && index(seen, " " a[i] " ") == 0) {
              seen = seen a[i] " "; out = out a[i] " "; todo = todo a[i] "\n"
            }
          }
        }
        return out
      }
      function scoped(ff,   cs, k, ki, h, lab, nm, ent, ne, i, dcomp, dfile, cl) {
        if (comps == "") return 1
        if (havecomp[n] && comp[n] != "") {
          k = split(comps, cs, " "); for (ki = 1; ki <= k; ki++)
            if (index(comp[n], cs[ki])) return 1
        }
        h = (n > 0 ? hdrs[n] : "")
        lab = h; nm = h
        if (h ~ /^&/) { lab = substr(h, 2); nm = "" }
        else if (match(h, /^([A-Za-z0-9_$-]+):[[:space:]]*/)) {
          lab = substr(h, 1, RLENGTH - 1); nm = substr(h, RLENGTH + 1)
        }
        sub(/:$/, "", lab); gsub(/[[:space:]]/, "", lab)
        sub(/:$/, "", nm); gsub(/[[:space:]]/, "", nm)
        cl = closure(ff)
        ne = split(def[lab] def[nm], ent, ";;")
        for (i = 1; i <= ne; i++) {
          if (ent[i] == "") continue
          dfile = ent[i]; dcomp = ent[i]
          sub(/\|.*$/, "", dfile); sub(/^[^\|]*\|/, "", dcomp)
          sub(/.*\//, "", dfile)
          if (index(cl, " " dfile " ") == 0) continue
          k = split(comps, cs, " "); for (ki = 1; ki <= k; ki++)
            if (index(dcomp, cs[ki])) return 1
        }
        return 0
      }
AWKEOF
      dts_node_awk
      cat <<'AWKEOF'
      {
        tmp = $0; gsub(/[^{}]/, "", tmp)
        m = length(tmp)
        for (i = 1; i <= m; i++) if (substr(tmp, i, 1) == "}") n--
      }
      index($0, prop) {
        cl_t = $0; sub(/^[[:space:]]+/, "", cl_t)
        if (cl_t ~ /^(\/\/|\/\*|\*)/) next
        if (scoped(file)) print file ":" FNR ":" $0
      }
AWKEOF
    } | awk -v MAPF="$map" -v prop="$prop" -v comps="$comps" -v file="${f#"$tree"/}" -f /dev/stdin "$map" "$f" 2>/dev/null
  done
  rm -f "$map" 2>/dev/null
}

node_comp_of() { # $1=tree $2=file $3=line → 打印该命中行所在节点的 compatible（[info] 用）
  sed -n "1,$3p" "$1/$2" | awk '
    /^[[:space:]]*compatible[[:space:]]*=/ {
      s = $0; sub(/^[[:space:]]*compatible[[:space:]]*=[[:space:]]*/, "", s)
      gsub(/["\t;]/, "", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); last = s
    }
    END { if (last != "") print last }
  '
}

check_consumer() { # $1=tree $2=prop $3=tag
  local hits n scoped s n_s f ln rest cc cs
  hits=$(dts_grep "$1" "$2")
  n=$(say "$hits" | grep -c .)
  if [ "${#CONSUMER_COMPS[@]}" -gt 0 ]; then
    cs="${CONSUMER_COMPS[*]}"
    scoped=$(dts_grep_scoped "$1" "$2" "$cs")
    n_s=$(say "$scoped" | grep -c .)
    say "       (info: global '$2' hits in ANY DTS node: $n — informational only, not the verdict)"
    if [ "$n" -gt 0 ]; then
      say "$hits" | head -5 | while IFS= read -r hl; do
        f="${hl%%:*}"; rest="${hl#*:}"; ln="${rest%%:*}"
        say "       info $(node_comp_of "$1" "$f" "$ln" | head -1) <- $hl"
      done
    fi
    if [ "$n_s" -gt 0 ]; then
      pass "$3 consumer-property '$2' scoped to [$cs]: $n_s in-tree consumer hit(s), first 5:"
      say "$scoped" | head -5 | sed 's/^/       /'
    elif [ -n "$ALLOW_NO_CONSUMER" ]; then
      say "[warn] $3 consumer-property '$2': 0 in-tree consumers on [$cs] nodes (--allow-no-consumer: $ALLOW_NO_CONSUMER)"
    else
      fail_line "$3 consumer-property '$2': 0 in-tree consumers on [$cs] nodes (no matching board DT actually uses it)"
    fi
  elif [ "$n" -gt 0 ]; then
    pass "$3 consumer-property '$2': $n in-tree DTS consumer hit(s), first 5:"
    say "$hits" | head -5 | sed 's/^/       /'
    say "       (note: unscoped count on a generic prop can be masked by false positives; binding patches should pass --consumer-compatible)"
  elif [ -n "$ALLOW_NO_CONSUMER" ]; then
    say "[warn] $3 consumer-property '$2': 0 in-tree DTS consumers (--allow-no-consumer: $ALLOW_NO_CONSUMER)"
  else
    fail_line "$3 consumer-property '$2': 0 in-tree DTS consumers in $1/arch/*/boot/dts (no board DT actually uses it)"
  fi
}

# 从补丁 diff 中提取 Documentation/devicetree/bindings/** 新增的属性名（'+' 行的 '<name>:' 形态）
extract_binding_props() { # $1=patch
  awk '
    /^diff --git a\// { inb = ($0 ~ /Documentation\/devicetree\/bindings\//) }
    inb && /^\+[[:space:]]*[a-zA-Z0-9,#@._-]+:[[:space:]]*$/ {
      s = $0; sub(/^\+[[:space:]]*/, "", s); sub(/:[[:space:]]*$/, "", s); print s
    }' "$1" \
    | grep -v -x -e 'properties' -e 'patternProperties' -e 'required' -e 'description' \
        -e 'type' -e 'enum' -e 'items' -e 'oneOf' -e 'anyOf' -e 'allOf' -e 'not' \
        -e 'default' -e 'const' -e 'additionalProperties' -e 'dependencies' \
        -e 'minItems' -e 'maxItems' -e '\$ref' | sort -u
}

check_grep() { # $1=tree $2=local-tree $3=token $4=tag(auto/explicit)
  local hits
  hits=$(grep_token "$1" "$3")
  if [ -n "$hits" ]; then
    pass "$4 grep '$3' found in pristine:"
    say "$hits" | head -5 | sed 's/^/       /'
    [ "$(say "$hits" | wc -l)" -gt 5 ] && say "       ... ($(say "$hits" | wc -l) hits total)"
  else
    fail_line "$4 grep '$3': ZERO hits in pristine tree"
    if [ -n "$2" ]; then
      local lh
      lh=$(grep_token "$2" "$3")
      [ -n "$lh" ] && { say "       -> but found in LOCAL tree $2 (circular self-verification):"; say "$lh" | head -5 | sed 's/^/       local /'; }
    fi
  fi
}

run_checks() { # $1=patch $2=tree $3=local-tree ; sets global fail
  local ref tok
  say "== patch-claim-check: $(basename "$1")"
  say "== pristine tree: $2"
  while IFS= read -r ref; do
    [ -n "$ref" ] && check_ref "$2" "$3" "$ref"
  done < <(extract_refs "$1")
  while IFS= read -r tok; do
    [ -n "$tok" ] && check_grep "$2" "$3" "$tok" "[auto-backtick]"
  done < <(extract_backticks "$1")
  local g
  for g in "${GREPS[@]}"; do
    check_grep "$2" "$3" "$g" "[explicit]"
  done
  local cp
  for cp in "${CONSUMER_PROPS[@]}"; do
    check_consumer "$2" "$cp" "[explicit]"
  done
  if [ "$AUTO_CONSUMERS" -eq 1 ]; then
    local sup
    while IFS= read -r sup; do
      [ -n "$sup" ] && check_consumer "$2" "$sup" "[auto-supply]"
    done < <(commit_msg "$1" | grep -oP '\b[a-zA-Z0-9,_-]+-supply\b' | sort -u)
    local bp
    while IFS= read -r bp; do
      [ -n "$bp" ] && check_consumer "$2" "$bp" "[auto-binding-prop]"
    done < <(extract_binding_props "$1")
  fi
  if [ "$fail" -eq 0 ]; then say "== RESULT: PASS (rc 0)"; else say "== RESULT: FAIL (rc 1)"; fi
}

self_test() {
  local d rc
  d=$(mktemp -d) || exit 2
  CLEANUP_DIR=$d
  trap 'rm -rf "$CLEANUP_DIR"' EXIT
  mkdir -p "$d/pristine/drivers/foo" "$d/local/drivers/foo"
  printf 'line one\nupstream_symbol_here\nline three\n' > "$d/pristine/drivers/foo/real.c"
  printf 'x\n' > "$d/pristine/README"
  printf 'local_only_property\n' > "$d/local/drivers/foo/real.c"
  cat > "$d/good.patch" <<'EOF'
From: t <t@t>
Subject: [PATCH] test good

See drivers/foo/real.c:2 for upstream_symbol_here.
---
diff --git a/x b/x
EOF
  cat > "$d/bad-file.patch" <<'EOF'
From: t <t@t>
Subject: [PATCH] test bad file

See drivers/foo/ghost.c:10 for the claim.
---
diff --git a/x b/x
EOF
  say "---- self-test case 1: pristine real file+line => rc 0"
  fail=0; GREPS=(); CONSUMER_PROPS=(); run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 2: nonexistent file ref => rc 1"
  fail=0; GREPS=(); CONSUMER_PROPS=(); run_checks "$d/bad-file.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 3: --grep token only in local tree => rc 1 + hint"
  fail=0; GREPS=("local_only_property"); CONSUMER_PROPS=(); run_checks "$d/good.patch" "$d/pristine" "$d/local"; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 4: --grep real upstream symbol => rc 0"
  fail=0; GREPS=("upstream_symbol_here"); CONSUMER_PROPS=(); run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  mkdir -p "$d/pristine/arch/arm64/boot/dts/qcom"
  printf 'vdda-phy-supply = <&pm8550_l1>;\n' > "$d/pristine/arch/arm64/boot/dts/qcom/board.dts"
  say "---- self-test case 5: consumer-property with in-tree DTS consumer => rc 0"
  fail=0; GREPS=(); CONSUMER_PROPS=("vdda-phy-supply"); run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 6: consumer-property with NO DTS consumer => rc 1"
  fail=0; GREPS=(); CONSUMER_PROPS=("vdda-supply-does-not-exist"); ALLOW_NO_CONSUMER=""; run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 7: same + --allow-no-consumer => rc 0 with [warn]"
  fail=0; GREPS=(); CONSUMER_PROPS=("vdda-supply-does-not-exist"); CONSUMER_COMPS=(); ALLOW_NO_CONSUMER="test waiver: no board uses it yet"
  run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; ALLOW_NO_CONSUMER=""; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  # fake pcie/override 形态：compatible 在 dtsi 型定义，属性在 &label override + 无关节点
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/board.dts" <<'EOF'
/ {
	model = "fake board";
};

pcie0: pci@1c08000 {
	compatible = "qcom,sm8550-pcie";
};
EOF
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/extra.dts" <<'EOF'
#include "board.dts"

&pcie0 {
	vddpe-3v3-supply = <&vreg_nvme>;
};

mdss_dsi0: dsi@ae94000 {
	vdda-supply = <&vreg_l3e>;
};
EOF
  say "---- self-test case 8: scoped no consumer (global [info] >0 but other nodes) => rc 1"
  out=$(fail=0; GREPS=(); CONSUMER_PROPS=("vdda-supply"); CONSUMER_COMPS=("qcom,pcie-"); ALLOW_NO_CONSUMER=""; run_checks "$d/good.patch" "$d/pristine" ""; echo "RC=$fail")
  rc=$(say "$out" | sed -n 's/^RC=//p'); say "rc=$rc (expect 1)"
  echo "$out" | grep -q '\[info\|info:' || { say "SELF-TEST FAILED: missing [info] global line"; return 1; }
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 9: scoped consumer via &label override form => rc 0"
  fail=0; GREPS=(); CONSUMER_PROPS=("vddpe-3v3-supply"); CONSUMER_COMPS=("qcom,sm8550-pcie"); ALLOW_NO_CONSUMER=""
  run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  CONSUMER_COMPS=()
  # 多跳 include 链（板 dts → mid dtsi → SoC dtsi）+ 板级 `&label { }` override：
  # link-board 经 2 层 include 才到 soc-snd（定义 label），orphan-board 没有 include
  # 任何定义文件（只能靠跨文件同名 label 串台，不算消费者）。
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/soc-snd.dtsi" <<'EOF'
snd: sound@7702000 {
	compatible = "fake,sndcard";
};
EOF
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/mid-layer.dtsi" <<'EOF'
#include "soc-snd.dtsi"
EOF
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/link-board.dts" <<'EOF'
#include "mid-layer.dtsi"

&snd {
	widgets = "Speaker", "Speaker Top";
};
EOF
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/orphan-board.dts" <<'EOF'
&snd {
	pin-switches = "Speaker Top";
};
EOF
  say "---- self-test case 10: &label override through 2-hop include chain => rc 0"
  fail=0; GREPS=(); CONSUMER_PROPS=("widgets"); CONSUMER_COMPS=("fake,sndcard"); ALLOW_NO_CONSUMER=""
  run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 11: &label override in a file that includes nothing => rc 1"
  fail=0; GREPS=(); CONSUMER_PROPS=("pin-switches"); CONSUMER_COMPS=("fake,sndcard"); ALLOW_NO_CONSUMER=""
  run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 12: prop name only in a comment inside a matching node => rc 1"
  cat > "$d/pristine/arch/arm64/boot/dts/qcom/comment-only-board.dts" <<'EOF'
#include "soc-snd.dtsi"

&snd {
	/* spkr-vdd-supply would go here, but the codec is self-powered */
	model = "comment-only";
};
EOF
  fail=0; GREPS=(); CONSUMER_PROPS=("spkr-vdd-supply"); CONSUMER_COMPS=("fake,sndcard"); ALLOW_NO_CONSUMER=""
  run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  CONSUMER_COMPS=()
  say "---- self-test: all 12 cases OK"
  return 0
}

if [ "$SELF_TEST" -eq 1 ]; then
  self_test
  exit $?
fi

[ -n "$PATCH" ] || { echo "--patch required" >&2; exit 2; }
[ -f "$PATCH" ] || { echo "patch not found: $PATCH" >&2; exit 2; }
TREE=$(resolve_tree "$TREE") || exit $?

run_checks "$PATCH" "$TREE" "$LOCAL_TREE"
exit $fail
