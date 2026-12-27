#!/bin/sh
# check-ime-candidates.sh — 中文候选条自检（OSK pipe completer 离线基测，只读设备）
#
# 判据（`ime/archive/20261219-reports-old/ime-candidates-sjd-20261202.md` §2）：v3 时代简拼串（`sj`/`sjd`/`d`/`wmen`…）返回空或垃圾，
# v4 起必须返回真词。本脚本按**会话用户身份**跑在役 `/usr/local/bin/elden-pinyin-completer`，
# 断言「简拼必须 ≥1 个候选」+「期望词必须在候选里」（只断言出现，不断言排序：换词库后排序会变）。
#
# 用法：bash ime/zh-ime/scripts/check-ime-candidates.sh [user@host]   # 默认 root@192.168.7.1
#       rc=0 全过/SKIP；rc=1 有断言失败；rc=2 环境不可用
# 2026-12-27 N4：[stock] = gsettings/协议接线（stock 0.59 也判）；[overlay] = 本地 pipe helper 词库（官方四包无该件 ⇒ SKIP 不误红）
set -u
TARGET=${TARGET:-${1:-root@192.168.7.1}}
SSH="ssh -o BatchMode=yes -o ConnectTimeout=8 $TARGET"
E=${E:-/usr/local/bin/elden-pinyin-completer}
ROOT=${ROOT:-$(cd "$(dirname "$0")/../../.." && pwd)}
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
# 收尾统一屏态终态：只读探针收尾仍按统一口径熄屏并读回 drm_dpms=Off；非本机目标禁止对其熄屏。
teardown_screen() {
  if [ "$TARGET" != "root@192.168.7.1" ]; then
    echo "screen_teardown=N/A (TARGET=$TARGET 非本机目标，禁止对其熄屏)"
    return 0
  fi
  if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then echo "screen_teardown=FAIL reason=missing-helper"; return 4; fi
  _to="$ROOT/device/out/check-ime-teardown-$(date -u +%Y%m%dT%H%M%SZ)"
  _tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$_to" 2>&1)
  _trc=$?
  printf '%s\n' "$_tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
  return "$_trc"
}

$SSH true 2>/dev/null || { echo "check-ime: 设备不可达：$TARGET" >&2; echo "screen_teardown=N/A (设备不可达)"; exit 2; }

# 会话用户 = uid>=1000 且 home 在 /home 下的第一个账号（本机 = xuqianhui1001/1001）
info=$($SSH "getent passwd | awk -F: '\$3>=1000 && \$3<65534 && \$6 ~ /^\\/home\\// {print \$3, \$6; exit}'")
[ -n "$info" ] || { echo "check-ime: 找不到会话用户" >&2; exit 2; }
UIDN=${info%% *}; UHOME=${info#* }
echo "check-ime: [stock] user uid=$UIDN home=$UHOME target=$TARGET"

# 引擎件与数据件在位（overlay：stock 官方四包无本地 helper ⇒ SKIP）
if ! $SSH "[ -x $E ]"; then
  echo "check-ime: [overlay] SKIP 引擎不在位：$E（stock 0.59 官方四包无本地 pipe helper，不误红）"
  teardown_screen || true
  exit 0
fi
naux=$($SSH "ls /usr/share/elden-pinyin/aux/*.json 2>/dev/null | wc -l")
echo "check-ime: [overlay] aux 分片 $naux 个"
[ "$naux" -ge 20 ] || echo "check-ime: WARN aux 不全（简拼排序会退化到字母序）"

# 以会话用户身份跑引擎（与 OSK 的 spawn 环境同口径：HOME/XDG_RUNTIME_DIR）
run() {
  $SSH "printf '%s' '$1' | setpriv --reuid=$UIDN --regid=$UIDN --init-groups \
    env XDG_RUNTIME_DIR=/run/user/$UIDN HOME=$UHOME $E"
}

fail=0
# 简拼向量：必须 ≥1 候选；期望词必须出现
for spec in \
  "sj|收集,涉及,数据" \
  "sjd|时间点,数据段" \
  "djs|大奖赛,倒计时" \
  "zjk|张家口,找借口" \
  "wmen|我们" \
  "d|的,到,都" \
  ; do
  vec=${spec%%|*}; want=${spec#*|}
  out=$(run "$vec")
  n=$(printf '%s\n' "$out" | grep -c . || true)
  if [ "$n" -lt 1 ]; then
    echo "check-ime: [overlay] FAIL '$vec' 候选数 = 0（应为真候选）"; fail=1; continue
  fi
  miss=""
  for w in $(printf '%s' "$want" | tr ',' ' '); do
    printf '%s\n' "$out" | grep -qxF "$w" || miss="$miss $w"
  done
  if [ -n "$miss" ]; then
    echo "check-ime: [overlay] FAIL '$vec' 缺期望词:$miss（实际 $n 个：$(printf '%s' "$out" | head -3 | tr '\n' ' ')…）"
    fail=1
  else
    echo "check-ime: [overlay] ok   '$vec' n=$n 前3=$(printf '%s' "$out" | head -3 | tr '\n' ' ')"
  fi
done

# 全拼向量：必须命中首选词
for spec in "nihao|你好" "zhongguo|中国" "shouji|手机" "xuexi|学习"; do
  vec=${spec%%|*}; want=${spec#*|}
  first=$(run "$vec" | head -1)
  if [ "$first" = "$want" ]; then
    echo "check-ime: [overlay] ok   '$vec' 首选=$first"
  else
    echo "check-ime: [overlay] FAIL '$vec' 首选=$first（应 $want）"; fail=1
  fi
done

# gsettings 接线（会话身份才读得到真值；root 读的是 schema 默认值）
gs() { $SSH "setpriv --reuid=$UIDN --regid=$UIDN --init-groups env \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UIDN/bus XDG_RUNTIME_DIR=/run/user/$UIDN \
  HOME=$UHOME gsettings get $1 $2"; }
comp=$(gs mobi.phosh.osk.Completers default)
cmd=$(gs mobi.phosh.osk.Completers.Pipe command)
mode=$(gs mobi.phosh.osk completion-mode)
echo "check-ime: [stock] gsettings default=$comp command=$cmd completion-mode=$mode"
[ "$comp" = "'pipe'" ] || { echo "check-ime: [stock] FAIL Completers default 不是 'pipe'"; fail=1; }
[ "$cmd" = "'$E'" ] || { echo "check-ime: [stock] FAIL Pipe command 不是 $E"; fail=1; }

[ "$fail" = 0 ] && { teardown_screen || true; echo "==== check-ime: [stock+overlay] FAIL=0 ===="; exit 0; }
teardown_screen || true
echo "==== check-ime: FAIL=$fail ===="; exit 1
