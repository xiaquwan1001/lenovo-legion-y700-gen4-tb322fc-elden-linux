#!/bin/sh
# firmware-swap-a-class.sh — T83「A 类零成本减负」三件的可回滚换装脚本（2026-12-01）。
#
# 范围（件表 = 上游判据见 reports/firmware-blob-reimplementation-feasibility-20261201.md §0/§1；
#       本轮落地与实测证据见 reports/t83-a-class-firmware-swap-20261201.md）：
#   ① qcom/vpu/vpu35_p4.mbn        ← 上游 qcom/vpu/vpu35_p4_s7.mbn（WHENCE: Link vpu35_p4.mbn -> vpu35_p4_s7.mbn）
#   ② qcom/sm8750/gen80000_zap.mbn ← 上游同名同路径件（同尺寸 12088、不同 build）
#   ③ skl_hda_dsp_generic-tplg.bin ← 上游无此路径；Debian alsa-topology-conf 1.2.5.1-3 包文件，本机内核零请求 ⇒ 可移除
#
# 用法：
#   scripts/firmware-swap-a-class.sh --check              # 默认。只读设备 sha/size，逐件给 verdict，不写任何东西
#   scripts/firmware-swap-a-class.sh --apply              # 计划（dry-run）：列出备份/替换/移除动作，不动设备
#   scripts/firmware-swap-a-class.sh --apply --yes        # 真执行（设备窗）：备份 + 两侧 sha 复核 + 失败原子回滚
#   scripts/firmware-swap-a-class.sh --rollback           # 按设备 ledger 回滚（dry-run）
#   scripts/firmware-swap-a-class.sh --rollback --yes     # 真回滚：逐件复原并复核 sha
#   scripts/firmware-swap-a-class.sh --selftest           # mktemp 夹具自检（不联网不碰设备）
#
# verdict：
#   same              设备件 sha == 候选件 sha（或 remove 件已不在）⇒ 无需动作
#   replace           设备件 sha != 候选件 sha，且候选件 sha/size == 脚本内登记值 ⇒ 可换
#   remove-candidate  无候选件（上游无此路径 + 无驱动请求 + 发行版包文件）⇒ 可移除
#   absent            设备上无此文件：replace 件 = 待决策(rc=1)；remove 件 = 已达成
#   ERROR-candidate   候选件缺失/被篡改（sha 或 size 与登记值不符）⇒ rc=1，--apply 拒绝执行
#
# 退出码：0 = 全绿；1 = 有 ERROR/待决策/apply 或 rollback 失败；2 = 参数或环境错；77 = 设备不可达（诚实 SKIP，不当 PASS）。
# 不变量：
#   · --check 只发只读命令（sha256sum/stat/ls）；--apply 前置必须 --check 全绿。
#   · 备份目录固定 $FW_BACKUP_DIR（默认 /root/fw-backup-20261201/），cp -a 保留权限/mtime，并写 ledger.tsv（rel·before·after·UTC·action）。
#   · 替换 = 同目录写入 .new 再 mv（同一文件系统内原子改名）；任一步失败先原子回滚本件，再回滚本轮已改的件。
#   · 删除类不 unlink：把原件搬进备份目录（quarantine），回滚 = 搬回。
#   · 不改 versions/firmware-manifest.tsv（台账建议 diff 见报告 §5）。
# 环境变量：FW_SSH（默认 elden-root）、FW_DEV_ROOT（默认 /lib/firmware）、
#           FW_ARTIFACT_DIR（默认 <仓根>/reports/artifacts/t83）、FW_BACKUP_DIR（默认 /root/fw-backup-20261201）、
#           FW_TABLE_FILE（覆盖内置件表，仅 selftest 用）、FW_DEV_STUB=1（设备侧命令改本机执行，仅 selftest 用）、
#           FW_ALLOW_DPKG_REMOVE=1（允许搬走 dpkg 拥有的文件；默认守卫生效 = SKIP）。

# shellcheck disable=SC2034  # 件表末两列（upath/note）只供人读，脚本不消费——read 仍要占位
set -u

SELFDIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELFDIR/.." && pwd)
FW_SSH="${FW_SSH:-elden-root}"
FW_DEV_ROOT="${FW_DEV_ROOT:-/lib/firmware}"
FW_ARTIFACT_DIR="${FW_ARTIFACT_DIR:-$REPO/reports/artifacts/t83}"
FW_BACKUP_DIR="${FW_BACKUP_DIR:-/root/fw-backup-20261201}"
SSH_OPTS="-o BatchMode=yes -o ConnectTimeout=10"
TMPD=""

info() { printf '[info] %s\n' "$*"; }
pass() { printf '[ ok ] %s\n' "$*"; }
warn() { printf '[warn] %s\n' "$*"; }
fail() { printf '[FAIL] %s\n' "$*"; }

cleanup() { [ -n "$TMPD" ] && rm -rf "$TMPD"; }
trap cleanup EXIT INT TERM

# ---------- 件表（真源；sha/size = 上游件登记值，与报告 §3 表格逐字对应）----------
# 列：rel|候选件文件名(- = 无候选)|候选 sha256(-)|候选 size(-)|上游路径|备注
a_class_table() {
  cat <<'EOF'
qcom/vpu/vpu35_p4.mbn|vpu35_p4_s7.mbn|26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc|2409160|qcom/vpu/vpu35_p4_s7.mbn|WHENCE: Link qcom/vpu/vpu35_p4.mbn -> vpu35_p4_s7.mbn
qcom/sm8750/gen80000_zap.mbn|gen80000_zap.mbn|0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf|12088|qcom/sm8750/gen80000_zap.mbn|同路径同尺寸，不同 build；签链 = QC SecTools test（见报告 §3.2）
skl_hda_dsp_generic-tplg.bin|-|-|-|(无)|alsa-topology-conf 1.2.5.1-3 包文件；本机内核零请求
EOF
}

rows() { # 输出件表到 stdout
  if [ -n "${FW_TABLE_FILE:-}" ]; then cat "$FW_TABLE_FILE"; else a_class_table; fi
}

# ---------- 设备访问 ----------
dev_sh() { # dev_sh '<sh code>'
  # </dev/null：ssh 会吞掉调用方 while-read 的 stdin（实测漏读件表第 2/3 行），必须隔断
  if [ "${FW_DEV_STUB:-}" = "1" ]; then sh -c "$1" </dev/null; else ssh $SSH_OPTS "$FW_SSH" "$1" </dev/null; fi
}
dev_reachable() {
  [ "${FW_DEV_STUB:-}" = "1" ] && return 0
  dev_sh 'true' >/dev/null 2>&1
}
dev_sha() { dev_sh "sha256sum '$FW_DEV_ROOT/$1' 2>/dev/null | cut -d' ' -f1"; }
dev_size() { dev_sh "stat -c %s '$FW_DEV_ROOT/$1' 2>/dev/null"; }
# 包管理归属（只读）：实测 dpkg -S 不吃 /lib/... 全路径（/lib -> usr/lib 合并后台账记的是 /usr/lib/...），
# 所以按裸文件名匹配；命中行形如 "alsa-topology-conf: /usr/lib/firmware/x.bin"。
dev_dpkg_owner() { dev_sh "dpkg -S '$(basename "$1")' 2>/dev/null | head -1"; }
dev_push() { # dev_push <local> <abs-path-on-dev>
  if [ "${FW_DEV_STUB:-}" = "1" ]; then
    mkdir -p "$(dirname "$2")" && cp "$1" "$2"
  else
    scp $SSH_OPTS -q "$1" "$FW_SSH:$2" </dev/null
  fi
}

# 原子落位片段：同目录写 .new → 设权限 → mv 覆盖（同一文件系统内 rename）。
# 属主 chown 允许失败（夹具/非 root 环境），但 mode 644 与 mv 的原子性必须成立。
place_sh() { # place_sh <src_abs> <rel>
  printf "install -m 644 '%s' '%s/%s.new' && { chown root:root '%s/%s.new' 2>/dev/null || true; } && mv -f '%s/%s.new' '%s/%s'" \
    "$1" "$FW_DEV_ROOT" "$2" "$FW_DEV_ROOT" "$2" "$FW_DEV_ROOT" "$2" "$FW_DEV_ROOT" "$2"
}

cand_ok() { # cand_ok <local_cand> <expect_sha> <expect_size> <rel>  → 0 合格
  _c=$1 _es=$2 _ez=$3 _rel=$4
  [ "$_es" = "-" ] && return 0
  [ -f "$_c" ] || { fail "$_rel：候选件缺失 $_c"; return 1; }
  _as=$(sha256sum "$_c" | cut -d' ' -f1)
  _az=$(wc -c < "$_c" | tr -d ' ')
  [ "$_as" = "$_es" ] || { fail "$_rel：候选件 sha 与登记值不符 cand=$_as table=$_es"; return 1; }
  [ "$_az" = "$_ez" ] || { fail "$_rel：候选件 size 与登记值不符 cand=$_az table=$_ez"; return 1; }
  return 0
}

# ---------- --check ----------
do_check() {
  _tf="$TMPD/rows"
  rows > "$_tf"
  _rc=0
  printf '%-34s %-16s %-9s %-9s %s\n' 'PATH(/lib/firmware)' 'VERDICT' 'dev_size' 'cand_size' 'dev_sha / cand_sha'
  printf '%-34s %-16s %-9s %-9s %s\n' '---------------------------------' '---------------' '--------' '--------' '----------------'
  while IFS='|' read -r rel cand esha esize upath note; do
    [ -n "$rel" ] || continue
    dsha=$(dev_sha "$rel")
    dsize=$(dev_size "$rel")
    [ -n "$dsize" ] || dsize='-'
    if [ "$cand" = "-" ]; then
      if [ -z "$dsha" ]; then
        printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'same(absent)' "$dsize" '-' 'already removed'
      else
        owner=$(dev_dpkg_owner "$rel")
        printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'remove-candidate' "$dsize" '-' \
          "$dsha${owner:+  [dpkg: $owner]}"
      fi
      continue
    fi
    cfile="$FW_ARTIFACT_DIR/$cand"
    if ! cand_ok "$cfile" "$esha" "$esize" "$rel" 2>/dev/null; then
      printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'ERROR-candidate' "$dsize" "$esize" "$dsha / (cand bad)"
      _rc=1; continue
    fi
    csha=$(sha256sum "$cfile" | cut -d' ' -f1)
    if [ -z "$dsha" ]; then
      printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'absent' '-' "$esize" "- / $csha"
      _rc=1
    elif [ "$dsha" = "$csha" ]; then
      printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'same' "$dsize" "$esize" "$dsha"
    else
      printf '%-34s %-16s %-9s %-9s %s\n' "$rel" 'replace' "$dsize" "$esize" "$dsha / $csha"
    fi
  done < "$_tf"
  return $_rc
}

# ---------- 计划（rel|action|before_sha|after_sha|cand_file）----------
plan_into() { # plan_into <outfile>
  rows > "$TMPD/rows_p"
  : > "$1"
  while IFS='|' read -r rel cand esha esize upath note; do
    [ -n "$rel" ] || continue
    dsha=$(dev_sha "$rel")
    if [ "$cand" = "-" ]; then
      [ -n "$dsha" ] && printf '%s|quarantine|%s|-|-\n' "$rel" "$dsha" >> "$1"
      continue
    fi
    cfile="$FW_ARTIFACT_DIR/$cand"
    cand_ok "$cfile" "$esha" "$esize" "$rel" >/dev/null 2>&1 || continue
    [ -n "$dsha" ] || continue
    csha=$(sha256sum "$cfile" | cut -d' ' -f1)
    [ "$dsha" = "$csha" ] && continue
    printf '%s|replace|%s|%s|%s\n' "$rel" "$dsha" "$csha" "$cand" >> "$1"
  done < "$TMPD/rows_p"
}

# ---------- --apply ----------
do_apply() {
  if ! do_check >/dev/null 2>&1; then
    fail '--apply 前置失败：--check 未全绿（候选件缺失/篡改，或 replace 件在设备上缺席）⇒ 拒绝执行'
    return 1
  fi
  plan_into "$TMPD/plan"
  if [ ! -s "$TMPD/plan" ]; then pass '无待动件（全部 same / 已移除）——nothing to do'; return 0; fi

  info "计划（备份目录 $FW_BACKUP_DIR；动作前 cp -a 备份 + sha 两侧复核）："
  while IFS='|' read -r rel act bsha asha cand; do
    printf '  %-34s %-11s before=%s after=%s\n' "$rel" "$act" "$bsha" "$asha"
  done < "$TMPD/plan"

  if [ "$APPLY_YES" != "1" ]; then
    info 'dry-run：未动设备。真执行加 --yes（设备窗执行；判据见报告 §4）。'
    return 0
  fi

  dev_sh "mkdir -p '$FW_BACKUP_DIR' && touch '$FW_BACKUP_DIR/ledger.tsv'" || { fail "建备份目录失败 $FW_BACKUP_DIR"; return 1; }
  utc=$(date -u +%Y%m%dT%H%M%SZ)
  : > "$TMPD/done"
  rc=0

  while IFS='|' read -r rel act bsha asha cand; do
    [ -n "$rel" ] || continue
    info "== $rel（$act）"

    # ① 备份 + 备份 sha 复核
    if ! dev_sh "mkdir -p '$FW_BACKUP_DIR/$(dirname "$rel")' && cp -a '$FW_DEV_ROOT/$rel' '$FW_BACKUP_DIR/$rel'"; then
      fail "$rel：备份失败"; rc=1; break
    fi
    bsha2=$(dev_sh "sha256sum '$FW_BACKUP_DIR/$rel' | cut -d' ' -f1")
    if [ "$bsha2" != "$bsha" ]; then fail "$rel：备份 sha 复核不符 backup=$bsha2 dev=$bsha"; rc=1; break; fi
    pass "$rel：备份 OK → $FW_BACKUP_DIR/$rel（$bsha）"

    if [ "$act" = "replace" ]; then
      tmp="/tmp/t83-upload-$utc-$(basename "$rel")"
      if ! dev_push "$FW_ARTIFACT_DIR/$cand" "$tmp"; then fail "$rel：上传失败"; rc=1; break; fi
      usha=$(dev_sh "sha256sum '$tmp' | cut -d' ' -f1")
      if [ "$usha" != "$asha" ]; then fail "$rel：上传件 sha 复核不符 upload=$usha expect=$asha"; dev_sh "rm -f '$tmp'"; rc=1; break; fi
      # ② 同目录 .new + mv 原子落位
      if ! dev_sh "$(place_sh "$tmp" "$rel")"; then
        fail "$rel：落位失败"; dev_sh "rm -f '$FW_DEV_ROOT/$rel.new' '$tmp'"; rc=1; break
      fi
      dev_sh "rm -f '$tmp'"
      # ③ 落位后复核（不符 ⇒ 原子回滚本件）
      asha2=$(dev_sha "$rel")
      if [ "$asha2" != "$asha" ]; then
        fail "$rel：落位后 sha 不符 disk=$asha2 expect=$asha ⇒ 回滚本件"
        dev_sh "$(place_sh "$FW_BACKUP_DIR/$rel" "$rel")"
        rc=1; break
      fi
    else
      # quarantine：搬进备份目录（不 unlink）。DPKG 拥有的文件默认不动——
      # 搬走 = 破坏包完整性（dpkg -V 报缺），且 upgrade 会静默回填；要动必须显式 FW_ALLOW_DPKG_REMOVE=1。
      owner=$(dev_dpkg_owner "$rel")
      if [ -n "$owner" ] && [ "${FW_ALLOW_DPKG_REMOVE:-0}" != "1" ]; then
        warn "$rel：SKIP（dpkg 拥有：$owner）——搬走会破坏包完整性，建议只从「不可分发 blob」账里剔除；真要移除加 FW_ALLOW_DPKG_REMOVE=1 并配 dpkg-divert"
        continue
      fi
      if ! dev_sh "mv -f '$FW_DEV_ROOT/$rel' '$FW_BACKUP_DIR/$rel'"; then fail "$rel：搬运失败"; rc=1; break; fi
      if [ -n "$(dev_sha "$rel")" ]; then fail "$rel：搬运后设备上仍存在"; rc=1; break; fi
      asha2='-'
    fi

    dev_sh "printf '%s\t%s\t%s\t%s\t%s\n' '$rel' '$bsha' '$asha2' '$utc' '$act' >> '$FW_BACKUP_DIR/ledger.tsv'"
    printf '%s\n' "$rel" >> "$TMPD/done"
    pass "$rel：$act 完成（before=$bsha after=$asha2）"
  done < "$TMPD/plan"

  if [ "$rc" != 0 ]; then
    warn '本轮有件失败 ⇒ 回滚本轮已改件（按 done 清单）'
    if [ -s "$TMPD/done" ]; then
      for rel in $(sed '1!G;h;$!d' "$TMPD/done"); do
        if dev_sh "$(place_sh "$FW_BACKUP_DIR/$rel" "$rel")"; then
          pass "回滚 $rel → $(dev_sha "$rel")"
        else
          fail "回滚 $rel 失败（人工介入：$FW_BACKUP_DIR/$rel）"
        fi
      done
    fi
    return 1
  fi
  pass 'apply 完成：按报告 §4 四步判据验收；不满意立即 --rollback --yes'
  return 0
}

# ---------- --rollback ----------
do_rollback() {
  led=$(dev_sh "cat '$FW_BACKUP_DIR/ledger.tsv' 2>/dev/null")
  if [ -z "$led" ]; then fail "无 ledger：$FW_BACKUP_DIR/ledger.tsv（没 apply 过？）"; return 1; fi
  info "ledger（$FW_BACKUP_DIR/ledger.tsv）："
  printf '%s\n' "$led" | while IFS= read -r l; do printf '  %s\n' "$l"; done
  if [ "$APPLY_YES" != "1" ]; then info 'dry-run：未动设备。真回滚加 --yes。'; return 0; fi
  rc=0
  printf '%s\n' "$led" | cut -f1 > "$TMPD/led_rels"
  for rel in $(sed '1!G;h;$!d' "$TMPD/led_rels"); do
    bsha=$(printf '%s\n' "$led" | awk -F'\t' -v p="$rel" '$1==p{print $2; exit}')
    if ! dev_sh "mkdir -p '$(dirname "$FW_DEV_ROOT/$rel")' && $(place_sh "$FW_BACKUP_DIR/$rel" "$rel")"; then
      fail "$rel：回滚落位失败"; rc=1; continue
    fi
    asha=$(dev_sha "$rel")
    if [ "$asha" != "$bsha" ]; then fail "$rel：回滚后 sha 不符 disk=$asha expect=$bsha"; rc=1; continue; fi
    pass "$rel：已复原（$asha）"
  done
  return $rc
}

# ---------- --selftest ----------
do_selftest() {
  T=$(mktemp -d /tmp/t83-selftest.XXXXXX) || { fail 'mktemp 失败'; return 2; }
  trap 'rm -rf "$T"' EXIT INT TERM
  TMPD="$T/run"; mkdir -p "$TMPD"
  FW="$T/firmware"; ART="$T/art"; BAK="$T/backup"
  mkdir -p "$FW/qcom/vpu" "$FW/qcom/sm8750" "$ART" "$BAK"
  _fail=0
  chk() { if [ "$1" = 0 ]; then pass "selftest: $2"; else fail "selftest: $2（rc=$1）"; _fail=1; fi; }

  # 夹具：same（两侧同字节）/ replace（设备旧、候选新）/ remove（无候选）
  printf 'fixture-same\n' > "$ART/c_same.bin"; cp "$ART/c_same.bin" "$FW/qcom/vpu/a_same.bin"
  printf 'fixture-new\n'  > "$ART/c_rep.bin";  printf 'fixture-old\n' > "$FW/qcom/sm8750/a_rep.bin"
  printf 'fixture-doomed\n' > "$FW/a_rm.bin"
  s_same=$(sha256sum "$ART/c_same.bin" | cut -d' ' -f1); n_same=$(wc -c < "$ART/c_same.bin" | tr -d ' ')
  s_rep=$(sha256sum "$ART/c_rep.bin" | cut -d' ' -f1);   n_rep=$(wc -c < "$ART/c_rep.bin" | tr -d ' ')
  T1="$T/table1.tsv"
  {
    printf 'qcom/vpu/a_same.bin|c_same.bin|%s|%s|(fixture)|same 夹具\n' "$s_same" "$n_same"
    printf 'qcom/sm8750/a_rep.bin|c_rep.bin|%s|%s|(fixture)|replace 夹具\n' "$s_rep" "$n_rep"
    printf 'a_rm.bin|-|-|-|(无)|remove 夹具\n'
  } > "$T1"

  FW_DEV_STUB=1 FW_DEV_ROOT="$FW" FW_ARTIFACT_DIR="$ART" FW_BACKUP_DIR="$BAK" FW_TABLE_FILE="$T1" APPLY_YES=1

  echo '--- 正例 1：--check 三类 verdict'
  _o=$(do_check); _rc=$?
  printf '%s\n' "$_o"
  chk "$_rc" '--check 三类 verdict rc=0'
  printf '%s\n' "$_o" | grep -q 'a_same.bin.*same'      && pass 'selftest: verdict same'      || { fail 'selftest: verdict same 缺失'; _fail=1; }
  printf '%s\n' "$_o" | grep -q 'a_rep.bin.*replace'    && pass 'selftest: verdict replace'   || { fail 'selftest: verdict replace 缺失'; _fail=1; }
  printf '%s\n' "$_o" | grep -q 'a_rm.bin.*remove-candidate' && pass 'selftest: verdict remove-candidate' || { fail 'selftest: verdict remove-candidate 缺失'; _fail=1; }

  echo '--- 正例 2：--apply --yes（备份 + 落位 + ledger + quarantine）'
  do_apply >/dev/null 2>&1; _rc=$?
  chk "$_rc" '--apply 执行 rc=0'
  _a=$(sha256sum "$FW/qcom/sm8750/a_rep.bin" | cut -d' ' -f1)
  [ "$_a" = "$s_rep" ] && pass 'selftest: 落位后设备件 == 候选件' || { fail "selftest: 落位后 sha=$_a ≠ $s_rep"; _fail=1; }
  [ -f "$BAK/qcom/sm8750/a_rep.bin" ] && pass 'selftest: 原件已备份' || { fail 'selftest: 未备份'; _fail=1; }
  [ -f "$BAK/qcom/vpu/a_same.bin" ] && { fail 'selftest: same 件被无谓改动'; _fail=1; } || pass 'selftest: same 件未动'
  grep -q 'a_rep.bin' "$BAK/ledger.tsv" 2>/dev/null && pass 'selftest: ledger 有记录' || { fail 'selftest: ledger 缺记录'; _fail=1; }
  [ -f "$FW/a_rm.bin" ] && { fail 'selftest: remove 件未 quarantine'; _fail=1; } || pass 'selftest: remove 件已 quarantine'
  [ -f "$BAK/a_rm.bin" ] && pass 'selftest: quarantine 件落在备份目录' || { fail 'selftest: quarantine 件丢了'; _fail=1; }

  echo '--- 正例 3：幂等（再 check + plan 应为空）'
  _o=$(do_check); _rc=$?
  printf '%s\n' "$_o"
  chk "$_rc" '二次 --check rc=0'
  plan_into "$T/plan_idem"
  [ -s "$T/plan_idem" ] && { fail "selftest: plan 非空（应幂等）"; _fail=1; } || pass 'selftest: plan 为空（幂等）'

  echo '--- 正例 4：--rollback --yes 复原'
  do_rollback >/dev/null 2>&1; _rc=$?
  chk "$_rc" '--rollback 执行 rc=0'
  _old=$(printf 'fixture-old\n' | sha256sum | cut -d' ' -f1)
  _b=$(sha256sum "$FW/qcom/sm8750/a_rep.bin" | cut -d' ' -f1)
  [ "$_b" = "$_old" ] && pass 'selftest: 回滚后 == 原件' || { fail "selftest: 回滚后 sha=$_b ≠ 原件 $_old"; _fail=1; }
  [ -f "$FW/a_rm.bin" ] && pass 'selftest: quarantine 件已搬回' || { fail 'selftest: quarantine 件未搬回'; _fail=1; }

  echo '--- 负例 1：候选件 sha 与登记值不符（模拟下载被篡改）必须 rc=1'
  T2="$T/table2.tsv"
  awk -F'|' 'BEGIN{OFS="|"} $1=="qcom/sm8750/a_rep.bin"{$3="0000000000000000000000000000000000000000000000000000000000000000"} {print}' "$T1" > "$T2"
  grep -q '^qcom/sm8750/a_rep.bin|c_rep.bin|0000' "$T2" || { fail 'selftest: 错 sha 夹具构造失败'; _fail=1; }
  _o=$(FW_TABLE_FILE="$T2" do_check 2>&1); _rc=$?
  [ "$_rc" = 1 ] && pass 'selftest: 错 sha ⇒ rc=1' || { fail "selftest: 错 sha 应 rc=1，实得 $_rc"; _fail=1; }
  printf '%s\n' "$_o" | grep -q 'ERROR-candidate' && pass 'selftest: 报 ERROR-candidate' || { fail 'selftest: 未报 ERROR-candidate'; _fail=1; }
  FW_TABLE_FILE="$T2" do_apply >/dev/null 2>&1; _rc=$?
  [ "$_rc" = 1 ] && pass 'selftest: 错 sha 时 --apply 拒绝（rc=1）' || { fail "selftest: 错 sha 时 --apply 应拒绝 rc=1，实得 $_rc"; _fail=1; }

  echo '--- 负例 2：候选件缺失必须 rc=1'
  mv "$ART/c_rep.bin" "$T/c_rep.bak"
  FW_TABLE_FILE="$T1" do_check >/dev/null 2>&1; _rc=$?
  [ "$_rc" = 1 ] && pass 'selftest: 候选缺失 ⇒ rc=1' || { fail "selftest: 候选缺失应 rc=1，实得 $_rc"; _fail=1; }
  mv "$T/c_rep.bak" "$ART/c_rep.bin"

  echo
  if [ "$_fail" = 0 ]; then pass 'SELFTEST PASS'; return 0; else fail 'SELFTEST FAIL'; return 1; fi
}

# ---------- main ----------
MODE=check
APPLY_YES=0
for a in "$@"; do
  case "$a" in
    --check) MODE=check ;;
    --apply) MODE=apply ;;
    --rollback) MODE=rollback ;;
    --selftest) MODE=selftest ;;
    --yes) APPLY_YES=1 ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) fail "未知参数 $a（--check/--apply/--rollback/--selftest/--yes）"; exit 2 ;;
  esac
done

if [ "$MODE" = "selftest" ]; then do_selftest; exit $?; fi

TMPD=$(mktemp -d /tmp/t83-swap.XXXXXX) || { fail 'mktemp 失败'; exit 2; }

if ! dev_reachable; then
  fail "设备不可达（ssh $FW_SSH）——按项目口径诚实 SKIP（77），不当 PASS"
  exit 77
fi

case "$MODE" in
  check) do_check; exit $? ;;
  apply) do_apply; exit $? ;;
  rollback) do_rollback; exit $? ;;
esac
