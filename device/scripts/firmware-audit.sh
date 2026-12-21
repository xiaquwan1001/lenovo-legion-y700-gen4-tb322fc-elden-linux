#!/bin/sh
# firmware-audit.sh — 设备 /lib/firmware 手工注入件台账双向闸（P3 固件清单化 lane，2026-11-29）。
#
# 真源：device/versions/firmware-manifest.tsv（列 = path/sha256/size/source/added_date/replaceability/note）；
# 基准与判定来源 = device/archive/20261219-reports-old/align-firmware-inventory-20261129.md（dpkg -S 全未命中 ⇒ 100% 手工/vendor 注入）。
# 用法：
#   device/scripts/firmware-audit.sh --check    # 真闸：ssh 只读取设备 sha，双向对账（默认模式同 --check）
#   device/scripts/firmware-audit.sh --selftest # 只跑 mktemp 夹具自检，不联网不碰设备
# 退出码：0 = 双向一致；1 = 漂移（有 FAIL 行）；2 = 环境错（台账缺/坏）；77 = 设备不可达（诚实 SKIP，不当 PASS）。
# 判定：
#   ① 盘 → 表：设备 /lib/firmware 每个文件必须在台账且 sha256 一致（盘上多出的 = FAIL）；
#   ② 表 → 盘：台账每条必须在盘上且 sha256 一致（盘上缺/换字节 = FAIL）；
#   ③ 按 replaceability 分组输出计数摘要。
# 设备侧只用只读命令（find/xargs sha256sum），禁装禁删禁写。
# 环境变量：FW_SSH=<host>（默认 elden-root）；FW_MANIFEST=<file>（默认 <仓根>/versions/firmware-manifest.tsv）。
# 自检口径（与 doctor §28/§29/§34/§35 一致）：正例绿 + 三阴性对照（改 sha / 表多一行不存在文件 / 删一行表）各自判红。

set -u

SELFDIR=$(cd "$(dirname "$0")" && pwd)
FW_MANIFEST="${FW_MANIFEST:-$SELFDIR/../versions/firmware-manifest.tsv}"
FW_SSH="${FW_SSH:-elden-root}"
SSH_OPTS="-o BatchMode=yes -o ConnectTimeout=10"
HEADER='path	sha256	size	source	added_date	replaceability	note'

fail() { printf '[FAIL] %s\n' "$*"; }
info() { printf '[info] %s\n' "$*"; }
pass() { printf '[ok] %s\n' "$*"; }

# ---------- 核心对账：run_audit <manifest> <shafile> ----------
# shafile 行格式 = "<64hex><TAB><relpath>"。返回 0/1。
run_audit() {
  _m="$1"; _s="$2"
  _rc=0

  # ① 盘 → 表
  _disk_n=0 _noentry=0 _mismatch=0 _badline=0
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    _sha=${_line%%	*}
    _path=${_line#*	}
    case "$_sha" in
      [0-9a-f]*) ;;
      *) fail "盘侧行格式坏（应为 '<sha256><TAB><path>'）：$_line"; _badline=$((_badline+1)); _rc=1; continue ;;
    esac
    _disk_n=$((_disk_n + 1))
    _mrow=$(awk -F'\t' -v p="$_path" '$1==p{print $2; exit}' "$_m")
    if [ -z "$_mrow" ]; then
      fail "盘上有而台账无：$_path（手工新注入未记账？先补台账）"
      _noentry=$((_noentry + 1)); _rc=1
    elif [ "$_mrow" != "$_sha" ]; then
      fail "sha 不一致（盘上被换/损坏）：$_path 盘=$_sha 表=$_mrow"
      _mismatch=$((_mismatch + 1)); _rc=1
    fi
  done < "$_s"
  pass "① 盘→表：设备 $_disk_n 个文件，未记账 $_noentry，sha 不一致 $_mismatch，坏行 $_badline"

  # ② 表 → 盘
  _tab_n=0 _missing=0 _badfmt=0 _mm=0
  _hdr=$(head -n 1 "$_m")
  [ "$_hdr" = "$HEADER" ] || { fail "台账表头不符：$_hdr"; _rc=1; }
  while IFS= read -r _row; do
    [ -n "$_row" ] || continue
    case "$_row" in '#'*) continue ;; "$HEADER") continue ;; esac
    _nf=$(printf '%s\n' "$_row" | awk -F'\t' '{print NF}')
    [ "$_nf" -eq 7 ] || { fail "台账行列数=$_nf ≠7：$(printf '%s' "$_row" | cut -c1-60)…"; _badfmt=$((_badfmt + 1)); _rc=1; }
    _path=$(printf '%s\n' "$_row" | awk -F'\t' '{print $1}')
    _sha=$(printf '%s\n' "$_row" | awk -F'\t' '{print $2}')
    case "$_sha" in
      [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]*) ;;
      *) fail "台账 sha256 非法：$_path ($_sha)"; _badfmt=$((_badfmt + 1)); _rc=1; continue ;;
    esac
    _dup=$(awk -F'\t' -v p="$_path" '$1==p' "$_m" | wc -l)
    [ "$_dup" -gt 1 ] && { fail "台账重复条目：$_path ×$_dup"; _rc=1; }
    _tab_n=$((_tab_n + 1))
    _drow=$(awk -F'\t' -v p="$_path" '$2==p{print $1; exit}' "$_s")
    if [ -z "$_drow" ]; then
      fail "台账有而盘上无：$_path"
      _missing=$((_missing + 1)); _rc=1
    elif [ "$_drow" != "$_sha" ]; then
      fail "sha 不一致（台账过期）：$_path 台账=$_sha 盘=$_drow"
      _mm=$((_mm + 1)); _rc=1
    fi
  done < "$_m"
  pass "② 表→盘：台账 $_tab_n 条，盘上缺失 $_missing，sha 不一致 $_mm，坏行 $_badfmt"

  # ③ replaceability 分组摘要
  info "③ 台账按 replaceability 计数：$(awk -F'\t' 'NR>1 && $6!="replaceability"{c[$6]++} END{for (k in c) printf "%s=%d ", k, c[k]}' "$_m")"
  return $_rc
}

# 设备侧 sha 清单 → "<sha><TAB><path>"（去 /lib/firmware 前缀；只读命令）
dev_sha_list() {
  # 先单独取 ssh 状态（管道会掩掉 ssh 的失败，不诚实判 SKIP 会假绿/假红）
  _raw=$(mktemp "${TMPDIR:-/tmp}/fw-audit-raw.XXXXXX") || return 99
  ssh $SSH_OPTS "$FW_SSH" 'cd /lib/firmware && find . -type f -print0 | xargs -0 sha256sum' > "$_raw"
  _rc=$?
  [ $_rc -eq 0 ] && sed 's|  \./|	|' "$_raw"
  rm -f "$_raw"
  return $_rc
}

# ---------- --check：真设备 ----------
do_check() {
  [ -f "$FW_MANIFEST" ] || { fail "缺台账：$FW_MANIFEST"; exit 2; }
  _T=$(mktemp "${TMPDIR:-/tmp}/fw-audit.XXXXXX") || { fail "mktemp 失败"; exit 2; }
  trap 'rm -f "$_T"' EXIT INT TERM
  dev_sha_list > "$_T" 2>/dev/null || [ $? -eq 99 ] || {
    printf '[SKIP] 设备 %s 不可达（ssh 失败）—— 本次未核，不当 PASS\n' "$FW_SSH"
    exit 77
  }
  [ -s "$_T" ] || { fail "设备侧 sha 清单为空（ssh 通了但 find 无输出？）"; exit 1; }
  info "设备 = $FW_SSH:/lib/firmware，台账 = $FW_MANIFEST"
  run_audit "$FW_MANIFEST" "$_T"
}

# ---------- --selftest：mktemp 夹具，不联网 ----------
do_selftest() {
  _T=$(mktemp -d "${TMPDIR:-/tmp}/fw-audit-selftest.XXXXXX") || { fail "mktemp 失败"; return 2; }
  trap 'rm -rf "$_T"' EXIT INT TERM
  mkdir -p "$_T/dev/qcom/sm8750" "$_T/dev/qca"
  printf 'fw-a\n' > "$_T/dev/qcom/sm8750/adsp.mdt"
  printf 'fw-b\n' > "$_T/dev/qca/tmel.elf"
  ( cd "$_T/dev" && find . -type f -print0 | xargs -0 sha256sum | sed 's|  \./|	|' ) > "$_T/dev.sha"
  _ha=$(awk -F'\t' '$2=="qcom/sm8750/adsp.mdt"{print $1}' "$_T/dev.sha")
  _hb=$(awk -F'\t' '$2=="qca/tmel.elf"{print $1}' "$_T/dev.sha")
  _ghost=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
  _mk() {
    printf 'path\tsha256\tsize\tsource\tadded_date\treplaceability\tnote\n'
    printf 'qcom/sm8750/adsp.mdt\t%s\t5\tandroid-vendor:vendor_a:/vendor/firmware/qcom/sm8750/adsp.mdt\t2026-09-28\tupstream\tfixture\n' "$_ha"
    printf 'qca/tmel.elf\t%s\t5\tandroid-vendor:vendor_a:/vendor/firmware/qca/tmel.elf\t2026-10-28\tvendor-only\tfixture\n' "$_hb"
  }
  _mk > "$_T/ok.tsv"

  _st=0
  if run_audit "$_T/ok.tsv" "$_T/dev.sha" >/dev/null 2>&1; then
    pass "SELFTEST 正例：一致夹具绿"
  else
    fail "SELFTEST 正例误报：一致夹具被判红"; _st=1
  fi
  # 阴性1：改 sha（表里 adsp 的 sha 换掉）
  _mk | sed "s/^qcom\/sm8750\/adsp.mdt	[0-9a-f]*/qcom\/sm8750\/adsp.mdt	deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef/" > "$_T/tamper.tsv"
  if run_audit "$_T/tamper.tsv" "$_T/dev.sha" 2>&1 | grep -q 'sha 不一致'; then
    pass "SELFTEST 阴性1（改 sha）判红 ✓"
  else
    fail "SELFTEST 阴性1失效：改 sha 没判红"; _st=1
  fi
  # 阴性2：表多一行不存在的文件
  { _mk; printf 'qca/ghost.bin\t%s\t1\tunknown\tunknown\tunknown\tghost\n' "$_ghost"; } > "$_T/extra.tsv"
  if run_audit "$_T/extra.tsv" "$_T/dev.sha" 2>&1 | grep -q '台账有而盘上无：qca/ghost.bin'; then
    pass "SELFTEST 阴性2（表多 ghost 行）判红 ✓"
  else
    fail "SELFTEST 阴性2失效：表多一行不存在的文件没判红"; _st=1
  fi
  # 阴性3：删一行表（tmel 从表中消失，但盘上有）
  _mk | grep -v '^qca/tmel.elf' > "$_T/drop.tsv"
  if run_audit "$_T/drop.tsv" "$_T/dev.sha" 2>&1 | grep -q '盘上有而台账无：qca/tmel.elf'; then
    pass "SELFTEST 阴性3（删一行表）判红 ✓"
  else
    fail "SELFTEST 阴性3失效：删表行没判红"; _st=1
  fi
  return $_st
}

case "${1:---check}" in
  --check)  do_check ;;
  --selftest) do_selftest ;;
  -h|--help) sed -n '2,20p' "$0" ;;
  *) printf '用法: %s [--check|--selftest]\n' "$0" >&2; exit 2 ;;
esac
