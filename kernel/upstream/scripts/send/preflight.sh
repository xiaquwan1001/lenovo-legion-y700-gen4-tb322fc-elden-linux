#!/usr/bin/env bash
# send-preflight.sh — 投递前组合预检（恢复条件②，TASKS/UPSTREAM.md §7）。
#
# 为什么存在（2026-12-01）：
#   12-02 三枚 binding 被拒/判废（PITFALLS #813：claim 只许对 pristine 树取证），
#   §7 暂停令的恢复条件② = 「claim 校验输出接进发送预检（缺件即拒发）」。
#   本脚本把六道门串成一次调用，产出可 grep 的 receipt，供 SEND 模板强制引用。
#
# 七道门（G1–G3/G5 逐枚补丁跑，G4/G6/G8 每个系列跑一次）：
#   G1 git apply --check   —— 在基线树（优先级：显式 --tree > --series 的 BASELINE.tsv tree_ref
#                             （本地克隆映射表 = mainline/drm-misc/broonie/sound，2026-12-12 扩；
#                             无映射/不一致/无文件 = rc=2，不静默回落 mainline，2026-12-04）>
#                             默认 mainline v7.3.6-base（缺失回退 v7.3.6，--base 覆盖））的
#                             临时/缓存 worktree 上验证可干净应用；
#                             基线 tag 解析失败 = 环境问题（rc=2），不是补丁问题。
#   G2 patch-claim-check   —— scripts/patch-claim-check.sh --patch（恢复条件①的脚本）；
#                             任何 rc=1 ⇒ 整体拒发。
#   G3 checkpatch.pl       —— pristine 树里的 checkpatch.pl --no-tree --strict，
#                             补丁从 stdin 喂（PITFALLS #725）；只 ERROR 判红，WARNING 只记录。
#   G4 mail-rcpt-check.py  —— 可选（--send-sh <SEND.sh> 时），逐收件人 RCPT 预检（#803 面）。
#   G5 msg-style-check.py  —— commit message 风格门（判据 = Konrad Dybcio 原话，规则书
#                             .pi/skills/upstream-kernel-style/SKILL.md）：逐枚补丁跑
#                             python3 scripts/msg-style-check.py <patch>，按它的 VERDICT 行判：
#                             RED ⇒ 判红（整个 preflight 失效）；WARN ⇒ 只记 [warn] 并写进
#                             receipt，不判红；GREEN ⇒ [ok]；无 VERDICT 行 = 脚本/环境异常，判红。
#                             --allow-verbose=<理由> = 人工豁免：G5 的 RED 降为 [warn]，理由原样
#                             印进 stdout 与 receipt（空理由 = 拒，rc=2）。同一豁免也传给 G10 的 K1
#                             （cpg --waive K1=<理由>，同一后端同一文本；见 T141），其余门照旧判。
#                             注意：豁免后 receipt 里仍保留 G5 自己的 `VERDICT: RED` 原文（审计用），
#                             所以 receipt 可能出现两行 VERDICT；SEND 模板只认 `VERDICT: FAIL` 与
#                             `PREFLIGHT_OK` 行，判定不受影响。
#   G6 mail-sub-check.py   —— 列表订阅状态门（PITFALLS #815）：读该系列 SEND.sh 的列表收件人，
#                             任一列表在 versions/mail-subscriptions.tsv 里不是 confirmed/not-needed
#                             ⇒ 判红（nonmember hold 会静默扣审，SMTP 仍 250）。rc=2（无 SEND.sh/
#                             表非法）= 未判定，只记 [warn]，不计入 verdict。
#   G7 upstream-blob-drift —— **opt-in**（`--with-blob-drift`），判据脚本
#                             scripts/upstream-blob-drift.sh：rc=1（drift/gone）⇒ 判红（原样重投
#                             会被拒或冲突，先 rebase）；rc=2（不可核：网络/匿名树 302/无记录）
#                             默认只 [warn]（网络门不得默认把发送路径变红），加
#                             `--blob-drift-strict` 则判红（「整轮没判到」不许当绿）。
#                             默认不跑：离线/断网时 preflight 行为不变。
#   G8 send-rate           —— 收件人频率闸（**默认硬门**，2026-12-05 事故 + 2026-12-10 节奏层）：
#                             判据脚本 scripts/send/rate.py（旧名 scripts/send-rate.py = deprecated wrapper），口径 = ① 每人域 / 每邮件列表 / 每**系列族**
#                             每天最多 1 次投递（UTC 日界）；② 同一**目标子系统列表** 7 天内 ≤2 次、
#                             同系列族两版间隔 ≥2 天（广播列表 lkml/devicetree/arm-msm/dri-devel/
#                             arm-kernel 不计）；③ 答复（mail-*/reply-*）不占上述额度，只按地址 ≤3 封/天。
#                             台账 versions/send-log.tsv 由 logs/sent-*.txt 回填。rc=1 ⇒ 拒发。
#                             事故原文：同日 3 小时给同一批收件人重投 v2，Marcel Holtmann：
#                             「you were told multiple times you send too many versions the same day」；
#                             节奏层原文：Marco Giunta「you sent 3 series in the span of 2 days.
#                             Please don't do that. … give actual humans time to look into the code
#                             before resubmitting, unless something is seriously broken.」
#   G11 upstream-dup-check —— 发前重复性门（2026-12-18 camss v3 撞 `e7c03fedf123a` 后立）：
#                             判据脚本 scripts/upstream-dup-check.py，查两面：① 按改动路径查维护者树
#                             （versions/dup-check-trees.tsv 映射的 GitLab API，最近提交 message 含 hunk
#                             函数名 ⇒ 重复）；② lore 按「函数名 + 正文特色标识符」搜外部 `[PATCH`
#                             （排除本方作者）。RED ⇒ 判红（拒发）；无映射/网络不可达/夹具空 ⇒ WARN
#                             不计入 verdict（不假绿）；`--dup-allow=<理由>` 把 RED 降 [warn]（审计），
#                             `--no-dup-check` 回滚跳过本门。
#   G9 upstream-clean-check —— 「干净上游补丁」门（2026-12-17，r127 lane A；用户第 1 项定义）：
#                             判据脚本 scripts/upstream-clean-check.py（一次跑待发件的集合，按它的
#                             VERDICT 行判）。RED = prep/feat/patch 混枚（一枚里既机械改动又功能/修旧）、
#                             本地私有改动（patches/local、config.elden、绝对家路径、通用代码里的机型串、
#                             非上游夹具）、复述维护者原话（非回答语境）、无测试数据的断言（works/passes/
#                             usable 而无命令/数字）、超前宣称未发布补丁（无 MID/sha）⇒ 判红。
#                             WARN = 必填叙述项缺项（测试环境/原代码定位/改了什么/测试结果/回退降级）
#                             ⇒ 只记 [warn] 写进 receipt，不判红；`--clean-strict` 才把叙述项缺项判红。
#                             rc=2（仅 warn）/ 无 VERDICT 行 ⇒ [warn]，不计入 verdict。
#                             `--no-clean-check` 跳过本门（回退开关；G1–G8 语义不变）。
#
# 用法:
#   scripts/send-preflight.sh --series <patches/upstream/某目录> [--tree <pristine>]
#                             [--base <tag>] [--send-sh <SEND.sh>] [--no-rcpt]
#                             [--allow-verbose=<理由>] [--with-blob-drift] [--blob-drift-strict]
#                             [--clean-strict] [--no-clean-check]
#                             [--dup-allow=<理由>] [--no-dup-check]
#   scripts/send-preflight.sh --patch <file.patch> [--patch ...] [同上选项]
#   系列名 = --series 的目录 basename（--patch 模式须用 --name 显式给）。
# 退出码: 0 = 全绿可发; 1 = 有门 FAIL（拒发）; 2 = 环境不满足（树/tag/脚本缺失）。
#
# receipt = reports/artifacts/send-preflight/<系列名>-<UTC>.txt
#   含：每门的完整命令行、原始输出尾 20 行、总体 verdict、脚本自身 sha256。
#   绿色 receipt 末尾有一行 `PREFLIGHT_OK <系列名> <receipt路径> <UTC> <sha256>`；
#   红色 receipt 对应行是 `PREFLIGHT_FAIL ...`（★红门绝不印 PREFLIGHT_OK，否则 SEND 模板放行）。
#   SEND 模板判据 = PREFLIGHT_OK 行存在 + receipt 全文不含 VERDICT: FAIL + 时间戳 < 24 h。
#   --self-test：钉住「FAIL ⇒ exit 1 且无 PREFLIGHT_OK」与「伪造 VERDICT: FAIL receipt ⇒ 模板 exit 1」，
#   以及 G5 的两条：判红系列 ⇒ rc=1，同系列 --allow-verbose ⇒ G5 降 [warn] 且理由原样出现。
#   以及基线树推导（2026-12-04）：BASELINE.tsv tree_ref=drm-misc@drm-misc-next ⇒ 不得解析到
#   mainline 基线（本地树在 = rc=0 且 receipt 含 drm-misc-next；本地树缺 = rc=2 undeterminable）。
set -u

REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in repo" >&2; exit 2; }
# 之后的 git 调用一律走显式 -C/路径；pre-commit hook 导出的 GIT_DIR/GIT_INDEX_FILE 会让
# `worktree add` 拿父仓的 index 而建不出树（PITFALLS #874）⇒ 入口处剥掉（REPO 已在上行取好）。
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH
CLAIM_CHECK="$REPO/kernel/build/scripts/patch-claim-check.sh"
RCPT_CHECK="$REPO/kernel/upstream/scripts/mail-rcpt-check.py"
RATE_CHECK="$(dirname "$(readlink -f "$0")")/rate.py"   # 2026-12-12：实件与 preflight 同目录（scripts/send/）
MSG_STYLE="$REPO/kernel/upstream/scripts/msg-style-check.py"
CLEAN_CHECK="$REPO/kernel/upstream/scripts/upstream-clean-check.py"   # G9（2026-12-17）：干净上游补丁门
PRISTINE_SRC=/home/xuqianhui/elden-cache/src/geekidos-linux
# apply worktree = 每 base tag 一棵的**长期单例缓存**（tree-lease `--ttl 0`，在 active/ 下即 §62 ③
# 白名单内）。旧路径 /tmp/send-preflight-apply-<tag> 不再新建（既有树不碰，换回旧行为：
# SEND_PREFLIGHT_APPLY_ROOT=/tmp）。
TREE_LEASE="${SEND_PREFLIGHT_TREE_LEASE:-$REPO/kernel/build/scripts/tree-lease.sh}"
TREES_ROOT="${TREE_LEASE_ROOT:-$HOME/elden-cache/trees}"
ACTIVE_DIR="$TREES_ROOT/active"
APPLY_ROOT="${SEND_PREFLIGHT_APPLY_ROOT:-$ACTIVE_DIR}"
BASE_TAGS="v7.3.6-base v7.3.6"   # 顺序回退；--base 显式给时只试一个
RECEIPT_DIR="${SEND_PREFLIGHT_RECEIPT_DIR:-$REPO/device/reports/artifacts/send-preflight}"

# 补丁路径绝对化（2026-12-12，lane S）：scripts/send/gate.sh 传 --series 用的是**绝对路径**，
# $PATCHES 里就是绝对路径；旧代码在 G1 一律拼 "$REPO/$p" ⇒ 绝对路径被二次前缀（/repo//repo/…）
# ⇒ G1 恒「无法打开补丁」结构性假红（gate 这条路 4 个系列全红，2026-12-12 复核 FAIL 3.4/3.5 的真因之一）。
abs_patch() { case "$1" in /*) printf '%s\n' "$1" ;; *) printf '%s\n' "$REPO/$1" ;; esac; }

SELF_TEST=0
SERIES="" NAME="" TREE="" ORIG_TREE="" BASE="" SEND_SH="" NO_RCPT=0 ALLOW_VERBOSE=""
BLOB_DRIFT=0 BLOB_DRIFT_STRICT=0
NO_CLEAN_CHECK=0 CLEAN_STRICT=0
NO_DUP_CHECK=0 DUP_ALLOW=""
NO_CROSS_GATE="${ELDEN_NO_CROSS_GATE:-0}"
DRIFT_CHECK="$REPO/kernel/upstream/scripts/upstream-blob-drift.sh"
declare -a PATCHES=()

usage() { sed -n "2,$(( $(grep -n '^set -u' "$0" | cut -d: -f1) - 1 ))p" "$0"; exit 2; }
while [ $# -gt 0 ]; do
  case "$1" in
    --series) SERIES="${2:?}"; shift 2;;
    --patch) PATCHES+=("${2:?}"); shift 2;;
    --name) NAME="${2:?}"; shift 2;;
    --tree) TREE="${2:?}"; ORIG_TREE="$TREE"; shift 2;;
    --base) BASE="${2:?}"; shift 2;;
    --send-sh) SEND_SH="${2:?}"; shift 2;;
    --no-rcpt) NO_RCPT=1; shift;;
    --with-blob-drift) BLOB_DRIFT=1; shift;;
    --blob-drift-strict) BLOB_DRIFT=1; BLOB_DRIFT_STRICT=1; shift;;
    --clean-strict) CLEAN_STRICT=1; shift;;
    --no-clean-check) NO_CLEAN_CHECK=1; shift;;
    --no-dup-check) NO_DUP_CHECK=1; shift;;
    --dup-allow=*) DUP_ALLOW="${1#*=}"; shift
                    [ -n "$DUP_ALLOW" ] || { echo "--dup-allow needs a non-empty reason" >&2; exit 2; };;
    --no-cross-gate) NO_CROSS_GATE=1; shift;;
    --cross-gate) NO_CROSS_GATE=0; shift;;
    --allow-verbose=*) ALLOW_VERBOSE="${1#*=}"; shift
                       # 豁免理由空 = 拒：不许 --allow-verbose= 空转成「静默放行」。
                       [ -n "$ALLOW_VERBOSE" ] || { echo "--allow-verbose needs a non-empty reason" >&2; exit 2; };;
    --self-test) SELF_TEST=1; shift;;
    -h|--help) usage;;
    *) echo "unknown arg: $1" >&2; usage;;
  esac
done

# ---- --self-test：钉住两个曾经存在的放行洞（2026-12-01 父代理复核）----
# 例1：FAIL 系列 ⇒ rc=1 且 stdout+receipt 均无 PREFLIGHT_OK（红门不得印 OK）。
# 例2：伪造含 VERDICT: FAIL 的 receipt ⇒ SEND 模板 exit 1（模板不靠 OK 行单独放行）。
# 例2（2026-12-12 改）：SEND-TEMPLATE.sh 退役成指针 ⇒ 判据改测 **gate 的 receipt 判据**：
#   临时 git 沙盒里伪造一份「含 VERDICT: FAIL 但末尾照样写 PREFLIGHT_OK」的 send-gate receipt
#   ⇒ scripts/send/gate.sh send 必须 exit 1（证明判定不靠 OK 行单独放行）。
if [ "$SELF_TEST" = 1 ]; then
  # 自测隔离：不写仓内 artifacts / 仓内 upstream-gate 状态（话题证据只由真跑产生）
  ST_TMP=$(mktemp -d /tmp/send-preflight-selftest.XXXXXX)
  trap 'rm -rf "$ST_TMP"' EXIT
  export CPG_STATE_DIR="${CPG_STATE_DIR:-$ST_TMP/upstream-gate}"
  export SEND_PREFLIGHT_RECEIPT_DIR="$ST_TMP/receipts"
  RECEIPT_DIR="$SEND_PREFLIGHT_RECEIPT_DIR"
  mkdir -p "$RECEIPT_DIR" "$CPG_STATE_DIR"
  S="kernel/dts/drafts/board-dts-conformance-20261201"   # 已知 0002 判红
  [ -d "$S" ] || { echo "self-test: missing $S" >&2; exit 2; }
  out=$("$0" --name selftest-fail --series "$S" --no-rcpt --base v7.3.6 2>&1); rc=$?
  if [ $rc -ne 1 ]; then echo "self-test FAIL(1): expected rc=1, got $rc"; exit 1; fi
  if echo "$out" | grep -q 'PREFLIGHT_OK'; then echo "self-test FAIL(1): FAIL 输出含 PREFLIGHT_OK"; exit 1; fi
  receipt=$(echo "$out" | grep -oP 'receipt: \K.*' | tail -1)
  if grep -q 'PREFLIGHT_OK' "$receipt"; then echo "self-test FAIL(1): receipt 含 PREFLIGHT_OK"; exit 1; fi
  echo "self-test 1/4 ok: FAIL 系列 rc=1 且无 PREFLIGHT_OK"
  # 例2：临时 git 沙盒里伪造红 receipt，验 gate 的 receipt 判据（见上方注释）
  T=$(mktemp -d /tmp/send-preflight-selftest.XXXXXX)
  git init -q "$T"
  mkdir -p "$T/patches/upstream/tpl" "$T/device/reports/artifacts/send-gate"
  cat > "$T/patches/upstream/tpl/SEND.conf" <<'CONF'
SERIES_NAME=tpl
TO="tpl@example.org"
CC="tpl-list@example.org"
CONF
  cat > "$T/patches/upstream/tpl/0001-tpl.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
Subject: [PATCH 1/1] demo: probe

Probe.

---
PATCH
  NOW=$(date -u +%Y%m%dT%H%M%SZ); R="device/reports/artifacts/send-gate/tpl-$NOW.txt"
  printf '# send-gate receipt\nseries: tpl\nseries_name: tpl\ndate_utc: %s\nVERDICT: FAIL\nPREFLIGHT_OK tpl %s/%s %s\n' \
    "$NOW" "$T" "$R" "$NOW" > "$T/$R"
  GATE="$(dirname "$(readlink -f "$0")")/gate.sh"
  if (cd "$T" && bash "$GATE" send --series patches/upstream/tpl >/dev/null 2>&1); then
    echo "self-test FAIL(2): 伪造 VERDICT: FAIL receipt 竟被 gate send 放行"; rm -rf "$T"; exit 1
  fi
  rm -rf "$T"
  echo "self-test 2/4 ok: 伪造 VERDICT: FAIL receipt ⇒ gate send exit 1"

  # 例3：已知 msg-style 判红的系列（wl2868c-v5：cover/0002 均 RED）⇒ G5 计入 verdict
  #      ⇒ rc=1 且 stdout+receipt 无 PREFLIGHT_OK。
  #      夹具取**归档**路径：2026-12-02 代次归档把该系列移进 archive/topics/patches-upstream/，
  #      旧路径只剩 MOVED-TO stub（无 .patch ⇒ preflight rc=2）。归档件必不再发、内容冻结，
  #      比指向在飞系列更适合当夹具（在飞系列一被改绿、自检就会假红）。
  S5="kernel/dts/archive/topics/patches-upstream/wl2868c-v5-20261102"
  [ -d "$S5" ] || { echo "self-test: missing $S5" >&2; exit 2; }
  out=$("$0" --name selftest-g5-red --series "$S5" --no-rcpt --base v7.3.6 2>&1); rc=$?
  if [ $rc -ne 1 ]; then echo "self-test FAIL(3): expected rc=1, got $rc"; exit 1; fi
  if echo "$out" | grep -q 'PREFLIGHT_OK'; then echo "self-test FAIL(3): 输出含 PREFLIGHT_OK"; exit 1; fi
  if ! echo "$out" | grep -q '^\[FAIL\] G5 msg-style'; then echo "self-test FAIL(3): G5 未记 [FAIL]"; exit 1; fi
  receipt=$(echo "$out" | grep -oP 'receipt: \K.*' | tail -1)
  if grep -q 'PREFLIGHT_OK' "$receipt"; then echo "self-test FAIL(3): receipt 含 PREFLIGHT_OK"; exit 1; fi
  echo "self-test 3/4 ok: msg-style 判红系列 ⇒ G5 记 [FAIL]、rc=1、无 PREFLIGHT_OK"

  # 例4：同系列 + --allow-verbose=<理由> ⇒ G5 不再判红（降 [warn]），理由必须原样出现在
  #      stdout 与 receipt；rc 取决于其它门（本例该系列 G1/G3 另有红，故仍为 1）。
  REASON='历史已投件，不改'
  out=$("$0" --name selftest-g5-allow --series "$S5" --no-rcpt --base v7.3.6 --allow-verbose="$REASON" 2>&1); rc=$?
  if echo "$out" | grep -q '^\[FAIL\] G5 msg-style'; then echo "self-test FAIL(4): 豁免后 G5 仍判红"; exit 1; fi
  if ! echo "$out" | grep -q '^\[warn\] G5 msg-style'; then echo "self-test FAIL(4): G5 未降为 [warn]"; exit 1; fi
  if ! echo "$out" | grep -qF "$REASON"; then echo "self-test FAIL(4): stdout 未原样打印豁免理由"; exit 1; fi
  receipt=$(echo "$out" | grep -oP 'receipt: \K.*' | tail -1)
  if ! grep -qF "$REASON" "$receipt"; then echo "self-test FAIL(4): receipt 未含豁免理由"; exit 1; fi
  if [ $rc -eq 2 ]; then echo "self-test FAIL(4): rc=2（环境），豁免后不应变为环境错误"; exit 1; fi
  echo "self-test 4/4 ok: --allow-verbose 把 G5 RED 降为 [warn] 并在 stdout+receipt 原样打理由（本例 rc=$rc，取决于其它门）"

  # 例5：BASELINE.tsv(tree_ref=drm-misc@drm-misc-next) 的系列**不得**解析到 mainline 基线
  #（2026-12-04 假红根因：恒 v7.3.6 ⇒ drm_panel.c 两树分叉 ⇒ G1 结构性 FAIL）。
  #   本地树在  ⇒ rc=0 且 receipt 的 tree/baseline_tag 都含 drm-misc-next；
  #   本地树缺  ⇒ rc=2 且输出含 undeterminable（不许静默回落 mainline）。
  S7="kernel/display/drafts/drm-panel-failed-state-v5-20261204"
  [ -d "$S7" ] || { echo "self-test: missing $S7" >&2; exit 2; }
  out=$("$0" --name selftest-baseline-tree --series "$S7" --no-rcpt 2>&1); rc=$?
  if [ -d "$HOME/elden-cache/src/drm-misc-next/.git" ]; then
    receipt=$(echo "$out" | grep -oP 'receipt: \K.*' | tail -1)
    if [ $rc -ne 0 ]; then echo "self-test FAIL(5): 本地 drm-misc-next 在，期望 rc=0，got $rc：$(echo "$out" | tail -5)"; exit 1; fi
    if ! grep -q '^tree: .*drm-misc-next' "$receipt"; then echo "self-test FAIL(5): receipt tree 未含 drm-misc-next"; exit 1; fi
    if ! grep -q '^baseline_tag: drm-misc-next+' "$receipt"; then echo "self-test FAIL(5): receipt baseline_tag 未含 drm-misc-next"; exit 1; fi
    if grep -q '^baseline_tag: v7' "$receipt"; then echo "self-test FAIL(5): drm-misc 系列竟解析到 mainline 基线"; exit 1; fi
    echo "self-test 5/5 ok: BASELINE.tsv tree_ref=drm-misc@drm-misc-next ⇒ 解析到 drm-misc-next 树（rc=0）"
    # 例6：G10 阴控 —— PATH 里没有 cpg ⇒ 必 [FAIL] G10、rc=1、无 PREFLIGHT_OK（不许降级为 warn）。
    NEWPATH=$(printf '%s' "$PATH" | tr ':' '\n' | grep -vE '/(\.pi/agent|\.local)/bin' | paste -sd:)
    out=$(PATH="$NEWPATH" "$0" --name selftest-g10-nocpg --series "$S7" --no-rcpt 2>&1); rc=$?
    if [ $rc -ne 1 ]; then echo "self-test FAIL(6): 缺 cpg 期望 rc=1，got $rc"; exit 1; fi
    if ! echo "$out" | grep -q '^\[FAIL\] G10'; then echo "self-test FAIL(6): 缺 cpg 未记 [FAIL] G10"; exit 1; fi
    if echo "$out" | grep -q 'PREFLIGHT_OK'; then echo "self-test FAIL(6): 缺 cpg 输出含 PREFLIGHT_OK"; exit 1; fi
    receipt=$(echo "$out" | grep -oP 'receipt: \K.*' | tail -1)
    if grep -q 'PREFLIGHT_OK' "$receipt"; then echo "self-test FAIL(6): 缺 cpg receipt 含 PREFLIGHT_OK"; exit 1; fi
    if ! grep -q 'CROSSGATE_RESULT: FAIL' "$receipt"; then echo "self-test FAIL(6): receipt 缺 CROSSGATE_RESULT: FAIL"; exit 1; fi
    echo "self-test 6/8 ok: 缺 cpg ⇒ G10 [FAIL]、rc=1、无 PREFLIGHT_OK（阴控 0→1）"
    # 例7：回滚开关 --no-cross-gate 必须真跳 G10（默认开、可回滚），其余门仍判。
    out=$("$0" --name selftest-g10-rollback --series "$S7" --no-rcpt --no-cross-gate 2>&1); rc=$?
    if [ $rc -ne 0 ]; then echo "self-test FAIL(7): --no-cross-gate 期望 rc=0，got $rc"; exit 1; fi
    if echo "$out" | grep -q 'G10 cross-project-gate'; then echo "self-test FAIL(7): --no-cross-gate 仍跑了 G10"; exit 1; fi
    if ! echo "$out" | grep -q '^PREFLIGHT_OK'; then echo "self-test FAIL(7): 回滚后缺 PREFLIGHT_OK"; exit 1; fi
    echo "self-test 7/8 ok: --no-cross-gate 回滚开关生效（G10 被跳过，其余门绿）"
    # 例8：T141 —— --allow-verbose 的豁免必须接到 G10 K1；阴控（不给豁免）G10 必红。
    out=$("$0" --name selftest-g10-k1-red --series "$S5" --no-rcpt --base v7.3.6 2>&1); rc=$?
    if ! echo "$out" | grep -q '^\[FAIL\] G10'; then echo "self-test FAIL(8): 未给豁免时 G10 K1 未判红"; exit 1; fi
    out=$("$0" --name selftest-g10-k1-waive --series "$S5" --no-rcpt --base v7.3.6 --allow-verbose="$REASON" 2>&1); rc=$?
    if echo "$out" | grep -q '^\[FAIL\] G10'; then echo "self-test FAIL(8): 给了 --allow-verbose 后 G10 仍判红"; exit 1; fi
    if ! echo "$out" | grep -q '^\[ok\]   G10'; then echo "self-test FAIL(8): 给了 --allow-verbose 后 G10 未转绿"; exit 1; fi
    echo "self-test 8/8 ok: --allow-verbose 豁免接到 G10 K1（阴控：无豁免 G10 RED；给豁免 G10 绿）"
  else
    if [ $rc -ne 2 ]; then echo "self-test FAIL(5): 本地树缺，期望 rc=2，got $rc"; exit 1; fi
    if ! echo "$out" | grep -q undeterminable; then echo "self-test FAIL(5): rc=2 但输出未含 undeterminable"; exit 1; fi
    echo "self-test 5/5 ok: 本地 drm-misc-next 缺 ⇒ rc=2 且输出含 undeterminable（未静默回落 mainline）"
    echo "self-test 6-8/8 skipped: 本地 drm-misc-next 树缺（G10 阴控/回滚例需该基线）"
  fi
  if ! python3 "$REPO/kernel/upstream/scripts/upstream-dup-check.py" --selftest; then
    echo "self-test FAIL(dup): upstream-dup-check.py --selftest 未全绿"; exit 1
  fi
  echo "self-test ok: G11 upstream-dup-check 6 项自证通过（含阴控：缺夹具/坏夹具/无映射不绿）"
  exit 0
fi

if [ -n "$SERIES" ]; then
  [ -d "$SERIES" ] || { echo "series dir not a directory: $SERIES" >&2; exit 2; }
  NAME=${NAME:-$(basename "$SERIES")}
  while IFS= read -r p; do PATCHES+=("$p"); done < <(ls "$SERIES"/*.patch 2>/dev/null | sort)
  # 2026-12-12：部分系列把件放在 series/ 子目录（aw88461-v2-20261220 起），根目录为空时回退一层。
  if [ "${#PATCHES[@]}" -eq 0 ] && [ -d "$SERIES/series" ]; then
    while IFS= read -r p; do PATCHES+=("$p"); done < <(ls "$SERIES"/series/*.patch 2>/dev/null | sort)
  fi
  [ "${#PATCHES[@]}" -gt 0 ] || { echo "no .patch files in $SERIES (also checked $SERIES/series)" >&2; exit 2; }
fi
[ "${#PATCHES[@]}" -gt 0 ] || { echo "nothing to check: give --series or --patch" >&2; usage; }
[ -n "$NAME" ] || { echo "--patch mode requires --name" >&2; exit 2; }
for p in "${PATCHES[@]}"; do [ -f "$p" ] || { echo "patch missing: $p" >&2; exit 2; }; done

[ -f "$CLAIM_CHECK" ] || { echo "missing $CLAIM_CHECK" >&2; exit 2; }
[ -f "$MSG_STYLE" ] || { echo "missing $MSG_STYLE" >&2; exit 2; }
if [ -n "$SEND_SH" ]; then [ -f "$SEND_SH" ] || { echo "send-sh missing: $SEND_SH" >&2; exit 2; }
fi

# ---- G1 基线树推导：显式 --tree 最高优先；其次系列 BASELINE.tsv 的 tree_ref；最后才 mainline ----
# 根因（archive/20261219-reports-old/drm-misc-next-tree-20261204.md）：DRM 系系列 BASELINE.tsv 记 tree_ref =
# drm-misc@drm-misc-next，而本脚本曾恒用 mainline v7.3.6 ⇒ 两树 drm_panel.c 已分叉，G1 结构性假红。
# 规则：未给 --tree/--base 且 --series 有 BASELINE.tsv 时按 tree_ref 选树；别名无本地克隆映射、
# 多行 tree_ref 不一致、或无 BASELINE.tsv ⇒ rc=2（树不可判），**绝不静默回落 mainline**
#（回落 mainline 正是假红成因）。显式 --tree/--base 仍最高优先，语义不变。
TREE_FROM_BASELINE=0
RESET_REF=""
BASELINE_SOURCE=""
if [ -n "$SERIES" ] && [ -z "$TREE" ] && [ -z "$BASE" ]; then
  BL_TSV="$SERIES/BASELINE.tsv"
  if [ ! -f "$BL_TSV" ]; then
    echo "baseline tree undeterminable: $NAME 无 BASELINE.tsv，请给 --tree/--base 或补 BASELINE.tsv" >&2
    exit 2
  fi
  refs=$(awk -F'\t' 'NF>=3 && $1 !~ /^#/ && $2 != "" { print $2 }' "$BL_TSV" | sort -u)
  if [ -z "$refs" ]; then
    echo "baseline tree undeterminable: $NAME 的 BASELINE.tsv 无 tree_ref 列，请给 --tree/--base 或补 BASELINE.tsv" >&2
    exit 2
  fi
  if [ "$(printf '%s\n' "$refs" | wc -l)" -gt 1 ]; then
    echo "baseline tree undeterminable: $NAME 的 BASELINE.tsv tree_ref 不一致（$(printf '%s' "$refs" | tr '\n' ' ')）——不要猜，请给 --tree/--base 或修 BASELINE.tsv" >&2
    exit 2
  fi
  ref=$refs; repo=${ref%%@*}; branch=${ref#*@}
  # tree_ref 里的 `+sha+sha` 是用来说明上游两个提交的备注，不是分支名 ⇒ 取第一段当分支名
  # （broonie/sound 的 `for-7.5+2f1e8c7f7cd3+e316e097ee60`）。
  alias_branch=${branch%%+*}
  bl_tree=""
  # 别名 → 本地克隆映射表（2026-12-12 扩：broonie/sound，见 BASELINE.tsv「本地代理件」行）。
  # 只登记**确已存在的本地克隆**；未登记的别名照旧 rc=2（不猜、不回落 mainline ⇒ 不产假绿/假红）。
  case "$repo" in
    torvalds|mainline)
      # mainline 类：走现 PRISTINE_SRC + 旧 BASE_TAGS 逻辑（不覆盖 --base 默认 tag）
      BASELINE_SOURCE="BASELINE.tsv tree_ref=$ref（mainline ⇒ PRISTINE_SRC + BASE_TAGS）" ;;
    drm-misc)
      bl_tree="$HOME/elden-cache/src/drm-misc-next" ;;
    broonie/sound)
      # 本地代理件 = sound-for-7.5 的 HEAD（BASELINE.tsv 记 f8943fa8851c；HEAD 前进时以当日
      # `git -C <tree> log -1` 现读为准，仍走 G1 真 apply ⇒ 判据不比显式 --tree/--base 松）。
      bl_tree="${SEND_PREFLIGHT_SOUND_TREE:-$HOME/elden-cache/src/sound-for-7.5}" ;;
    *)
      echo "baseline tree undeterminable: $NAME 的 tree_ref=$ref 别名 $repo 无本地克隆映射，请给 --tree/--base 或先克隆该树" >&2
      exit 2 ;;
  esac
  if [ -n "$bl_tree" ]; then
    # 本地树可以是普通仓（.git 目录）也可以是 linked worktree（.git 文件）⇒ 用 git 现问，不靠目录形状。
    if ! git -C "$bl_tree" rev-parse --git-dir >/dev/null 2>&1; then
      echo "baseline tree undeterminable: $NAME 的 tree_ref=$ref，本地无克隆 $bl_tree（可跑 scripts/fetch-drm-misc-next.sh 取，或给 --tree/--base）" >&2
      exit 2
    fi
    bl_sha=$(git -C "$bl_tree" rev-parse HEAD 2>/dev/null) || { echo "cannot read HEAD of $bl_tree" >&2; exit 2; }
    TREE=$bl_tree; TREE_FROM_BASELINE=1
    BASE_TAG="${alias_branch}+${bl_sha}"   # receipt 可读性：baseline_tag 同时含树名与 commit
    RESET_REF=$bl_sha
    BASELINE_SOURCE="BASELINE.tsv tree_ref=$ref（本地树 $bl_tree，基线 = HEAD $bl_sha）"
  fi
fi

# ---- 解析基线 tag 并准备 apply worktree（缓存复用，同 patch-claim-check 口径）----
if [ -n "$BASE" ] && [ "$TREE_FROM_BASELINE" = 0 ]; then BASE_TAGS="$BASE"; fi
if [ "$TREE_FROM_BASELINE" = 1 ]; then
  : # BASE_TAG/RESET_REF 已在推导段定好（本地树的 HEAD，不在 PRISTINE_SRC 里解析）
elif [ -n "$TREE" ] && [ "$TREE" != "$PRISTINE_SRC" ]; then
  # 显式 --tree：tag/ref 必须**在该树里**解析（2026-12-06 修：此前不论 --tree 一律在 PRISTINE_SRC
  # 里找 tag ⇒ 给别的树（如 qcom for-next）时恒 `cannot resolve baseline tag(s)` rc=2，
  # 也就是说「用显式树做 preflight」这条路根本走不通，只能等别名映射（见 T103 只修了 BASELINE 分支）。
  BASE_TAG=""
  for t in $BASE_TAGS; do
    if git -C "$TREE" rev-parse -q --verify "${t}^{commit}" >/dev/null 2>&1; then BASE_TAG=$t; break; fi
  done
  [ -n "$BASE_TAG" ] || { echo "cannot resolve baseline tag(s) [$BASE_TAGS] in --tree $TREE" >&2; exit 2; }
  RESET_REF=$(git -C "$TREE" rev-parse -q --verify "${BASE_TAG}^{commit}")
  BASELINE_SOURCE="显式 --tree $TREE @ ${BASE_TAG} (${RESET_REF})"
else
  BASE_TAG=""
  for t in $BASE_TAGS; do
    if git -C "$PRISTINE_SRC" rev-parse -q --verify "$t" >/dev/null 2>&1; then BASE_TAG=$t; break; fi
  done
  [ -n "$BASE_TAG" ] || { echo "cannot resolve baseline tag(s) [$BASE_TAGS] in $PRISTINE_SRC" >&2; exit 2; }
fi

APPLY_WT_DEFAULT="$APPLY_ROOT/send-preflight-apply-$BASE_TAG"   # §421 的相等比较用它（别写死 /tmp）
APPLY_WT="$APPLY_WT_DEFAULT"
if [ ! -d "$APPLY_WT" ]; then
  if [ -n "$TREE" ]; then
    [ -d "$TREE" ] || { echo "tree not a directory: $TREE" >&2; exit 2; }
    APPLY_WT=$TREE
  else
    # tag 里有 '/' 等（base 可能是分支名）或根被改到 active/ 之外 ⇒ 不登记，老路建树
    APPLY_TAG="send-preflight-apply-$BASE_TAG"
    case "$APPLY_TAG" in *[!A-Za-z0-9._-]*|"") APPLY_TAG="" ;; esac
    if [ -n "$APPLY_TAG" ] && [ "$APPLY_ROOT" = "$ACTIVE_DIR" ]; then
      mkdir -p "$ACTIVE_DIR"
      TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" take "y700-elden:send-preflight" "$APPLY_TAG" \
        --base "$PRISTINE_SRC" --sha "$BASE_TAG" --ttl 0 >/dev/null 2>&1 \
        || { echo "cannot materialize apply worktree at $BASE_TAG" >&2; exit 2; }
    elif ! git -C "$PRISTINE_SRC" worktree add --detach "$APPLY_WT" "$BASE_TAG" >/dev/null 2>&1; then
      echo "cannot materialize apply worktree at $BASE_TAG" >&2; exit 2
    fi
  fi
fi
if [ -z "$TREE" ]; then TREE=$APPLY_WT; fi
# 外部 --tree 必须是干净的（2026-12-06）：脏树上的 apply --check 会被上一轮残留骗成假红，
# 而「真应用」再往上叠会污染用户的树 ⇒ 拒跑，让人先处理。
if [ -n "$ORIG_TREE" ] && [ "$TREE" = "$ORIG_TREE" ]; then
  _dirty=$(git -C "$TREE" status --porcelain 2>/dev/null | wc -l)
  if [ "${_dirty:-0}" -ne 0 ]; then
    echo "external --tree is not clean ($_dirty paths): $TREE" >&2
    echo "  preflight 会在这里真 apply；脏树既会假红也会被写脏 ⇒ 先 git -C $TREE checkout -- . / stash 再跑" >&2
    exit 2
  fi
fi
CHECKPATCH="$TREE/scripts/checkpatch.pl"
[ -f "$CHECKPATCH" ] || { echo "checkpatch.pl not found in $TREE" >&2; exit 2; }

# ---- 跑门 ----
UTC=$(date -u +%Y%m%dT%H%M%SZ)
mkdir -p "$RECEIPT_DIR"
RECEIPT="$RECEIPT_DIR/$NAME-$UTC.txt"
SHA=$(sha256sum "$0" | awk '{print $1}')
FAIL=0
: > "$RECEIPT"
say() { echo "$*" | tee -a "$RECEIPT"; }

say "# send-preflight receipt"
say "series: $NAME"
say "date_utc: $UTC"
say "baseline_tag: $BASE_TAG"
say "tree: $TREE"
if [ -n "$BASELINE_SOURCE" ]; then say "baseline_source: $BASELINE_SOURCE"; fi
say "patches: ${#PATCHES[@]}"
for p in "${PATCHES[@]}"; do say "  $(basename "$p")"; done
if [ -n "$ALLOW_VERBOSE" ]; then say "allow_verbose: $ALLOW_VERBOSE"; fi
say ""

# G1 的模式：单枚 = 对 pristine 逐枚查；**系列 = 累积**（多枚补丁天然互相依赖，
# 逐枚对 pristine 查会把 2/3/5/6 这类「依赖前一枚」的件全判红 —— 2026-12-02 实测
# nt36536-ts 系列 7 枚里 4 枚假红，而 git send-email 发的是累积序列）。
G1_MODE=single
if [ "${#PATCHES[@]}" -gt 1 ]; then
  if [ -z "$(git -C "$TREE" status --porcelain 2>/dev/null)" ]; then
    G1_MODE=cumulative
  else
    say "[warn] G1 累积模式跳过：$TREE 不干净（$(git -C "$TREE" status --porcelain | wc -l) 项）⇒ 退回逐枚对 pristine 查（依赖系列会假红）"
    printf '%s\n' "[warn] G1 累积模式跳过：tree 不干净" >> "$RECEIPT"
  fi
fi
say "--G1 mode: $G1_MODE"
APPLIED=()

for p in "${PATCHES[@]}"; do
  bn=$(basename "$p")
  say "===== $bn ====="
  # cover letter 没有 diff 体：G1（apply）与 G3（checkpatch）对它均无意义，且上游也从不 checkpatch
  # 一个 cover（2026-12-02 实测：panel v3 因这一条被 G1「输入中没有合法补丁」+ G3「Does not appear
  # to be a unified-diff format patch」判红 ⇒ 整系列 PREFLIGHT_FAIL，而 4 枚真补丁全绿）。
  # G5（msg-style）**仍要查 cover** —— cover 的标题长度/段落数正是该门要抓的东西。
  case "$bn" in
    *cover-letter*|0000*)
      is_cover=1 ;;
    *)
      is_cover=0 ;;
  esac

  # G1 git apply --check（cumulative 模式下：先对「已应用前序」的树查，过了就真应用，末尾统一回退）
  say "--G1 git apply --check"
  if [ "$is_cover" = 1 ]; then
    say "[ok]   G1 跳过 cover letter（无 diff 体，不可 apply；不是缺陷）"
  elif [ "$G1_MODE" = cumulative ]; then
    say "\$ git -C $TREE apply --check $(abs_patch "$p")   # 累积（已应用 ${#APPLIED[@]} 枚）"
    if out=$(git -C "$TREE" apply --check "$(abs_patch "$p")" 2>&1); then
      say "[ok]   G1 applies clean on $BASE_TAG（累积第 $(( ${#APPLIED[@]} + 1 )) 枚）"
      if git -C "$TREE" apply "$(abs_patch "$p")" >/dev/null 2>&1; then
        APPLIED+=("$p")
      else
        say "[FAIL] G1 git apply（--check 过了但真应用失败）"; FAIL=1
      fi
    else
      say "[FAIL] G1 git apply --check（累积）"; printf '%s\n' "$out" | tee -a "$RECEIPT" | tail -20 >/dev/null
      FAIL=1
    fi
  else
    say "\$ git -C $TREE apply --check $(abs_patch "$p")"
    if out=$(git -C "$TREE" apply --check "$(abs_patch "$p")" 2>&1); then
      say "[ok]   G1 applies clean on $BASE_TAG"
    else
      say "[FAIL] G1 git apply --check"; printf '%s\n' "$out" | tee -a "$RECEIPT" | tail -20 >/dev/null
      FAIL=1
    fi
  fi

  # G2 claim check（恢复条件①的脚本；rc=1 ⇒ 拒发，rc=2 ⇒ 环境）
  say "--G2 patch-claim-check"
  say "\$ scripts/patch-claim-check.sh --patch $p${TREE:+ --tree $TREE}"
  claim_args=(--patch "$p")
  if [ -n "$TREE" ]; then claim_args+=(--tree "$TREE"); fi
  out=$("$CLAIM_CHECK" "${claim_args[@]}" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  if [ $rc -eq 0 ]; then say "[ok]   G2 claim check rc=0"
  elif [ $rc -eq 1 ]; then say "[FAIL] G2 patch-claim-check rc=1 ⇒ 拒发（PITFALLS #813）"; FAIL=1
  else say "[FAIL] G2 patch-claim-check rc=$rc（环境不满足）"; FAIL=1; fi

  # G3 checkpatch（stdin 喂，PITFALLS #725；只 ERROR 判红）
  say "--G3 checkpatch.pl --no-tree --strict"
  if [ "$is_cover" = 1 ]; then
    say "[ok]   G3 跳过 cover letter（checkpatch 对无 diff 的邮件必报『not a unified-diff patch』）"
  else
  say "\$ $CHECKPATCH --no-tree --strict - < $p"
  out=$("$CHECKPATCH" --no-tree --strict - < "$p" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  if printf '%s\n' "$out" | grep -q '^ERROR:'; then
    say "[FAIL] G3 checkpatch ERROR（WARNING 不判红）；ERROR 原文："
    # ERROR 原文必须进 stdout 与 receipt，否则无法定位（2026-12-01 父代理复核指出）
    printf '%s\n' "$out" | grep '^ERROR:' | head -20 | tee -a "$RECEIPT"
    FAIL=1
  else
    say "[ok]   G3 checkpatch 无 ERROR"
  fi
  fi

  # G5 msg-style（commit message 风格门，判据 = Konrad 原话 / SKILL 规则书；按它的 VERDICT 行判）
  say "--G5 msg-style-check"
  say "\$ python3 scripts/msg-style-check.py $p"
  out=$(python3 "$MSG_STYLE" "$p" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  g5v=$(printf '%s\n' "$out" | grep -oE '^VERDICT: (RED|WARN|GREEN)' | tail -1 | awk '{print $2}')
  if [ -z "$g5v" ]; then
    say "[FAIL] G5 msg-style-check rc=$rc 未输出 VERDICT 行（脚本/环境异常）"; FAIL=1
  elif [ "$g5v" = RED ]; then
    if [ -n "$ALLOW_VERBOSE" ]; then
      say "[warn] G5 msg-style 判红已人工豁免（--allow-verbose），理由: $ALLOW_VERBOSE"
    else
      say "[FAIL] G5 msg-style 判红（判据 = .pi/skills/upstream-kernel-style/SKILL.md）；判红项："
      FAIL=1
    fi
    # 判红项原文必须进 stdout 与 receipt（否则无法定位，也无从审计豁免）
    printf '%s\n' "$out" | grep -E '^   RED:' | head -10 | sed 's/^   /       /' | tee -a "$RECEIPT"
  elif [ "$g5v" = WARN ]; then
    say "[warn] G5 msg-style 判 warn（不判红，仅记入 receipt）；warn 项："
    printf '%s\n' "$out" | grep -E '^   WARN:' | head -10 | sed 's/^   /       /' | tee -a "$RECEIPT"
  else
    say "[ok]   G5 msg-style 绿"
  fi
  say ""
done

# ---- G1 累积模式收尾：恢复 $TREE 到 pristine ----
# 用 reset --hard + clean 而不是逆序 apply -R：实测逆序回退在「改名为新文件 + 新文件」混合的
# 系列上会中途失配（2026-12-02 nt36536-ts 系列：0007 回退失败，留下 9 项残留）。
# 只在**我们自己建的**缓存 worktree 上做（$APPLY_WT 由本脚本创建、$TREE 未由 --tree 指定），
# 用户 --tree 指定的树一律不动，只报警。
if [ "${#APPLIED[@]}" -gt 0 ]; then
  if [ "$TREE" = "$APPLY_WT" ] && { [ "$APPLY_WT" = "$APPLY_WT_DEFAULT" ] || [ "$TREE_FROM_BASELINE" = 1 ]; }; then
    # 累积模式会把补丁真应用进树；BASELINE 推导的树虽然来自缓存，也是我们自动选的，
    # 同样必须恢复 pristine（否则下一轮 G1 会看到脏树退回逐枚，甚至累积假绿）。
    git -C "$TREE" reset --hard -q "${RESET_REF:-$BASE_TAG}" >/dev/null 2>&1
    git -C "$TREE" clean -fdq >/dev/null 2>&1
    if [ -z "$(git -C "$TREE" status --porcelain 2>/dev/null)" ]; then
      say "[ok]   G1 累积回退完成（$TREE 已恢复 pristine）"
    else
      say "[warn] G1 回退后 $TREE 仍不干净（$(git -C "$TREE" status --porcelain | wc -l) 项）"
      printf '%s\n' "[warn] G1 回退后 tree 不干净" >> "$RECEIPT"
    fi
  else
    # 外部 --tree（用户显式指定）：不能 reset --hard（会误删用户树里的东西）⇒ 只回退**本脚本 apply 过的路径**。
    # 2026-12-06 修：此前只 warn「请手查残留」，实测把补丁真留在 qcom-for-next 树上 ⇒ 下一轮 G1 直接 FAIL。
    _revert=0
    for _p in "${APPLIED[@]}"; do
      while IFS= read -r _f; do
        [ -n "$_f" ] || continue
        git -C "$TREE" checkout -q -- "$_f" 2>/dev/null && _revert=$((_revert + 1))
      done < <(sed -n 's|^+++ b/\(.*\)$|\1|p' "$_p" 2>/dev/null | grep -v '^/dev/null$')
    done
    _left=$(git -C "$TREE" status --porcelain 2>/dev/null | wc -l)
    if [ "${_left:-0}" -eq 0 ]; then
      say "[ok]   G1 外部 tree 回退完成（$_revert 个路径已 checkout 回 pristine）"
    else
      say "[warn] G1 外部 tree 回退后仍有 $_left 项未回退（可能含系列新建的文件，见 git status）"
      printf '%s\n' "[warn] G1 外部 tree 回退后仍不干净（$_left 项）" >> "$RECEIPT"
    fi
  fi
fi

# G4 可选收件人预检
if [ -n "$SEND_SH" ] && [ "$NO_RCPT" = 0 ]; then
  say "===== G4 mail-rcpt-check ====="
  say "\$ python3 scripts/mail-rcpt-check.py --from-send-sh $SEND_SH"
  out=$(python3 "$RCPT_CHECK" --from-send-sh "$SEND_SH" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  if [ $rc -eq 0 ]; then say "[ok]   G4 rcpt check 无 REJECTED"
  elif [ $rc -eq 1 ]; then say "[FAIL] G4 有 REJECTED 收件人 ⇒ 拒发"; FAIL=1
  else say "[warn] G4 rc=$rc（用法/环境）——不计入 verdict，人工复核"; fi
  say ""
fi

# G6 列表订阅状态（PITFALLS #815）：列表侧 nonmember hold 会**静默扣审**（SMTP 仍 250、归档 0 命中），
# 既有门全都看不见。判据表 = versions/mail-subscriptions.tsv；rc=1 ⇒ 拒发（先订阅 + 拿 Welcome 回执）；
# rc=2（系列无 SEND.sh / 表非法）= 未能判定，只 warn 不计入 verdict（避免误伤只发给个人的系列）。
SUB_CHECK="$REPO/kernel/upstream/scripts/mail-sub-check.py"
if [ -n "$SERIES" ] && [ -f "$SUB_CHECK" ]; then
  say "===== G6 mail-sub-check（列表订阅状态，#815）====="
  say "\$ python3 scripts/mail-sub-check.py --preflight $SERIES"
  out=$(python3 "$SUB_CHECK" --preflight "$SERIES" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  if [ $rc -eq 0 ]; then say "[ok]   G6 列表订阅状态全 confirmed/not-needed"
  elif [ $rc -eq 1 ]; then say "[FAIL] G6 有列表未确认订阅 ⇒ 拒发（先订阅 + 拿 Welcome 回执）；未确认项："
    printf '%s\n' "$out" | grep '^\[FAIL\]' | head -10 | sed 's/^/       /' | tee -a "$RECEIPT"; FAIL=1
  else say "[warn] G6 rc=$rc（无 SEND.sh/表缺失等，订阅状态未判定）——不计入 verdict，人工复核"; fi
  say ""
fi

# G7 上游件基线漂移（opt-in）：把 12-03 报告 §R0/§R1/§R15 的「recorded blob vs 上游当前 blob」
# 人肉比对固化成门。默认不跑 = 网络依赖不进默认发送路径（离线时 preflight 判据不漂）。
# rc 语义照 drift 脚本自己的三态：0 = 未漂；1 = 漂了/文件没了 ⇒ 拒发；2 = 不可核。
if [ "$BLOB_DRIFT" = 1 ]; then
  if [ -z "$SERIES" ]; then
    say "===== G7 upstream-blob-drift ====="
    say "[warn] G7 需要 --series（本门按系列目录取 index 记录）——跳过"
    printf '%s\n' "[warn] G7 skipped: no --series" >> "$RECEIPT"
  elif [ ! -x "$DRIFT_CHECK" ] && [ ! -f "$DRIFT_CHECK" ]; then
    say "===== G7 upstream-blob-drift ====="
    say "[FAIL] G7 判据脚本缺失（$DRIFT_CHECK）⇒ 无法判定，按拒发处理"
    printf '%s\n' "[FAIL] G7 missing $DRIFT_CHECK" >> "$RECEIPT"; FAIL=1
  else
    say "===== G7 upstream-blob-drift（基线漂移，opt-in）====="
    say "\$ bash scripts/upstream-blob-drift.sh --check --series $SERIES --max-seconds 240"
    out=$(timeout -k 5 300 bash "$DRIFT_CHECK" --check --series "$SERIES" --max-seconds 240 2>&1); rc=$?
    printf '%s\n' "$out" | tail -30 >> "$RECEIPT"
    case $rc in
      0) say "[ok]   G7 无漂移（recorded == 目标树当前 blob）" ;;
      1) say "[FAIL] G7 上游件已漂 ⇒ 拒发（先 rebase 再谈可发）；漂移/消失项："
         printf '%s\n' "$out" | awk -F'\t' 'NF>=6 && ($6=="drift" || $6=="gone")' | head -10 | sed 's/^/       /' | tee -a "$RECEIPT"
         FAIL=1 ;;
      2) if [ "$BLOB_DRIFT_STRICT" = 1 ]; then
           say "[FAIL] G7 不可核（rc=2，--blob-drift-strict）⇒ 拒发：漂移未被排除"
           printf '%s\n' "$out" | awk -F'\t' 'NF>=6 && index($6,"unverified:")==1' | head -10 | sed 's/^/       /' | tee -a "$RECEIPT"
           FAIL=1
         else
           say "[warn] G7 不可核（rc=2）——未判定，不计入 verdict（加 --blob-drift-strict 可判红）；不可核项："
           printf '%s\n' "$out" | awk -F'\t' 'NF>=6 && index($6,"unverified:")==1' | head -10 | sed 's/^/       /' | tee -a "$RECEIPT"
         fi ;;
      *) say "[warn] G7 rc=$rc（脚本/环境异常）——不计入 verdict，人工复核" ;;
    esac
    say ""
  fi
fi

# G8 发信频率（2026-12-05 事故：同一 UTC 日给同一域发 v1/v2 两版，Marcel Holtmann 当面点名；
# 2026-12-10 追加节奏层：Marco Giunta 点名「两天三系列」）：判据脚本 scripts/send/rate.py ——
# ① 每人域 / 每列表 / 每系列族 每天 ≤1 次；② 同一目标子系统列表 7 天内 ≤2 次、同系列族两版间隔 ≥2 天
# （广播列表不计）；③ 答复不占上述额度。
# 台账 = versions/send-log.tsv（从 logs/sent-*.txt 回填，不靠人记）；本门每次先跑一次
# `--backfill`（dry-run，不写盘）让读数取最新，再 `--check`。rc=1 ⇒ 拒发；rc=2（无 SEND.sh/
# 台账缺失）= 未判定，只 warn 不计入 verdict（与 G6 同口径；有 SEND.sh 时不会走到这里）。
if [ -n "$SERIES" ] && [ -f "$RATE_CHECK" ]; then
  say "===== G8 send-rate（每域/列表/系列族 每天 ≤1；目标列表 7 天 ≤2；同族间隔 ≥2 天）====="
  say "\$ python3 scripts/send/rate.py --backfill   # dry-run：从 logs/sent-*.txt 补读数"
  bf=$(python3 "$RATE_CHECK" --backfill 2>&1 | head -3); printf '%s\n' "$bf" >> "$RECEIPT"
  printf '%s\n' "$bf" | sed 's/^/       /'
  say "\$ python3 scripts/send/rate.py --check --from-send-sh $SEND_SH"
  out=$(python3 "$RATE_CHECK" --check --from-send-sh "$SEND_SH" 2>&1); rc=$?
  printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
  printf '%s\n' "$out" | tail -20 | sed 's/^/       /'
  case $rc in
    0) say "[ok]   G8 频率键今日均未用满（可发）" ;;
    1) say "[FAIL] G8 频率/节奏门拦：同日同域/列表/系列族已发过、或目标列表 7 天内已 2 次、或同族两版间隔不足 2 天（Marco 口径）⇒ 拒发；确实要发（对方要求加快/真坏了）用 --override-reason 记审计"; FAIL=1 ;;
    *) say "[warn] G8 rc=$rc（无 SEND.sh/台账不可读）——未判定，不计入 verdict，人工复核" ;;
  esac
  say ""
fi

# G9 干净上游补丁（2026-12-17，r127 lane A；用户第 1 项定义）：判据脚本
# scripts/upstream-clean-check.py —— 一次跑待发的整组件（系列语义：cover 可提供系列级
# 测试证据，fix 应在 prep/cleanup 之前）。三态照 G5 的口径：VERDICT RED ⇒ [FAIL]；
# WARN（必填叙述项缺项）⇒ [warn] 只记不拦；--clean-strict 把叙述项缺项也升为判红。
# 缺脚本/环境错（rc=2 且无 VERDICT）⇒ 只 [warn]，不把发送路径变红。
if [ "$NO_CLEAN_CHECK" = 0 ]; then
  if [ ! -f "$CLEAN_CHECK" ]; then
    say "===== G9 upstream-clean-check ====="
    say "[warn] G9 判据脚本缺失（$CLEAN_CHECK）——未判定，不计入 verdict"
    printf '%s\n' "[warn] G9 missing $CLEAN_CHECK" >> "$RECEIPT"
    say ""
  else
    say "===== G9 upstream-clean-check（干净上游补丁门）====="
    clean_args=(--name "$NAME")
    for p in "${PATCHES[@]}"; do clean_args+=(--patch "$p"); done
    if [ "$CLEAN_STRICT" = 1 ]; then clean_args+=(--strict-narrative); fi
    say "\$ python3 scripts/upstream-clean-check.py ${clean_args[*]}"
    out=$(timeout -k 5 60 python3 "$CLEAN_CHECK" "${clean_args[@]}" 2>&1); rc=$?
    printf '%s\n' "$out" | tail -20 >> "$RECEIPT"
    g9v=$(printf '%s\n' "$out" | grep -oE '^VERDICT: (RED|WARN|GREEN)' | tail -1 | awk '{print $2}')
    case $rc in
      0) say "[ok]   G9 upstream-clean-check 绿" ;;
      1) say "[FAIL] G9 upstream-clean-check 判红（干净口径：prep/feat/patch 混枚、本地私有改动、复述维护者、无测试数据的断言、超前宣称）；判红项："
         printf '%s\n' "$out" | grep -E '^   RED:' | head -10 | sed 's/^   /       /' | tee -a "$RECEIPT"
         FAIL=1 ;;
      *) if [ "${g9v:-}" = WARN ]; then
           say "[warn] G9 upstream-clean-check 仅 warn（必填叙述项缺项；不判红，--clean-strict 可判红）；warn 项："
           printf '%s\n' "$out" | grep -E '^   WARN:' | head -6 | sed 's/^   /       /' | tee -a "$RECEIPT"
         else
           say "[warn] G9 upstream-clean-check rc=$rc（脚本/环境异常）——未判定，不计入 verdict，人工复核"
         fi ;;
    esac
    say ""
  fi
fi

# G11 发前重复性（2026-12-18 camss v3 撞 e7c03fedf123a 后新增）。
# 真生产接线：默认开；RED ⇒ FAIL；无映射/网络不可达（rc=2）⇒ [warn] 未判定不计入 verdict；
# --dup-allow=<理由> 把 RED 降 [warn]（理由写进 stdout/receipt）；--no-dup-check 回滚跳过。
DUP_CHECK="$REPO/kernel/upstream/scripts/upstream-dup-check.py"
if [ "$NO_DUP_CHECK" = 0 ]; then
  if [ ! -f "$DUP_CHECK" ]; then
    say "===== G11 upstream-dup-check ====="
    say "[FAIL] G11 判据脚本缺失（$DUP_CHECK）⇒ 无法判定重复性，按拒发处理"
    printf '%s\n' "[FAIL] G11 missing $DUP_CHECK" >> "$RECEIPT"
    FAIL=1
  else
    say "===== G11 upstream-dup-check（维护者树 + lore 函数名查重）====="
    dup_args=(--name "$NAME")
    for p in "${PATCHES[@]}"; do dup_args+=(--patch "$p"); done
    say "\$ python3 scripts/upstream-dup-check.py ${dup_args[*]}"
    out=$(timeout -k 5 240 python3 "$DUP_CHECK" "${dup_args[@]}" 2>&1); rc=$?
    printf '%s\n' "$out" | tail -30 >> "$RECEIPT"
    g11v=$(printf '%s\n' "$out" | grep -oE '^VERDICT: (RED|WARN|GREEN)' | tail -1 | awk '{print $2}')
    case $rc in
      0) say "[ok]   G11 upstream-dup-check 绿（维护者树与 lore 未见重复）" ;;
      1)
         if [ -n "$DUP_ALLOW" ]; then
           say "[warn] G11 upstream-dup-check 判红已人工豁免（--dup-allow），理由: $DUP_ALLOW"
           printf '%s\n' "$out" | grep -E '^   RED:' | head -10 | sed 's/^   /       /' | tee -a "$RECEIPT"
         else
           say "[FAIL] G11 upstream-dup-check 判红（维护者树已有等价提交或 lore 有外部同形补丁）⇒ 拒发；判红项："
           printf '%s\n' "$out" | grep -E '^   RED:' | head -10 | sed 's/^   /       /' | tee -a "$RECEIPT"
           FAIL=1
         fi ;;
      *) if [ "${g11v:-}" = GREEN ]; then
           say "[ok]   G11 upstream-dup-check 绿"
         else
           say "[warn] G11 upstream-dup-check rc=$rc（无维护者树映射/网络不可达/无函数符号：未判定，不计入 verdict，人工复核）；未判定项："
           printf '%s\n' "$out" | grep -E '^   WARN:' | head -6 | sed 's/^   /       /' | tee -a "$RECEIPT"
         fi ;;
    esac
    say ""
  fi
fi

# G10 跨项目门禁（cpg upstream check --profile y700-kernel）：真生产接线。
# 默认开；--no-cross-gate / ELDEN_NO_CROSS_GATE=1 一键回滚。失败不允许降级为 warn。
if [ "$NO_CROSS_GATE" = 0 ]; then
  say "===== G10 cross-project-gate（跨项目通用门禁）====="
  CG_BIN=$(command -v cpg 2>/dev/null || true)
  if [ -z "$CG_BIN" ]; then
    say "[FAIL] G10 找不到 cpg（跨项目门禁未安装/不在 PATH）⇒ 拒发；回滚用 --no-cross-gate"
    printf '%s\n' "CROSSGATE_RESULT: FAIL" >> "$RECEIPT"
    FAIL=1
  else
    CG_TAG=${NAME:-series}
    CG_RECEIPT="$RECEIPT_DIR/$CG_TAG-crossgate-$UTC.json"
    cg_args=(upstream check --profile y700-kernel --channel kernel-mail --kind patch
             --exit-style cpg --json --receipt-file "$CG_RECEIPT")
    if [ -n "$SERIES" ]; then
      cg_args+=(--series "$SERIES")
    elif [ "${#PATCHES[@]}" -eq 1 ]; then
      cg_args+=(--patch "${PATCHES[0]}" --name "$NAME")
    else
      say "[FAIL] G10 多枚 --patch 模式未给 --series，无法做系列级门禁 ⇒ 拒发"
      FAIL=1
    fi
    # T141：--allow-verbose 的冻结文本豁免必须同源接到 G10 的 K1（同一后端同一文本）。
    if [ -n "$ALLOW_VERBOSE" ]; then
      cg_args+=(--waive "K1=$ALLOW_VERBOSE")
    fi
    say "\$ $CG_BIN ${cg_args[*]}"
    cg_out=$(timeout -k 5 120 "$CG_BIN" "${cg_args[@]}" 2>&1); cg_rc=$?
    printf '%s\n' "$cg_out" | grep -vE '^VERDICT:' | head -12 | sed 's/^/       /' | tee -a "$RECEIPT"
    if [ "$cg_rc" -eq 0 ]; then
      say "[ok]   G10 cross-project-gate 绿"
      printf '%s\n' "CROSSGATE_RESULT: PASS" >> "$RECEIPT"
    else
      say "[FAIL] G10 cross-project-gate rc=$cg_rc（FAIL/SKIP/环境错均拒发；回滚 --no-cross-gate）"
      printf '%s\n' "CROSSGATE_RESULT: FAIL" >> "$RECEIPT"
      FAIL=1
    fi
    if [ -f "$CG_RECEIPT" ]; then
      cg_sha=$(sha256sum "$CG_RECEIPT" | awk '{print $1}')
      say "cross_gate: $CG_RECEIPT $cg_sha"
    fi
  fi
  say ""
fi

say "===== verdict ====="
if [ $FAIL -eq 0 ]; then say "VERDICT: OK（全部门绿，可进入 SEND 流程）"
else say "VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）"; fi
say "script_sha256: $SHA"
# 绿/红单行标记（SEND 模板判据 = OK 行存在 + receipt 无 VERDICT: FAIL + <24h）。
# ★ FAIL 时**不得**出现 PREFLIGHT_OK 字样（stdout 与 receipt 都不能）：模板 grep 的是
#   PREFLIGHT_OK，红门若也印 OK 行 = 红门放行（2026-12-01 父代理复核发现的放行洞）。
if [ $FAIL -eq 0 ]; then
  say "PREFLIGHT_OK $NAME $RECEIPT $UTC $SHA"
else
  say "PREFLIGHT_FAIL $NAME $RECEIPT $UTC $SHA"
fi

echo "receipt: $RECEIPT"
exit $FAIL
