#!/bin/bash
# 49-serial-evidence.sh — check-doctor §49：设备串口取证通道必须「活着 + 新鲜 + 真跨过一次启动」。
#
# 立此节的原因（2026-12-06 第三十四轮，PITFALLS #853/#855）：
#   61 档主机重启（14:0x）事后要查「有没有 shutdown/panic 标记」，而文档里一直写着
#   「先接 pstore/串口落盘」——实际上 **`elden-serial-logger.service` 早已在役**（serial-fanout.sh，
#   只读 /dev/ttyACM0，日志 /var/log/elden-serial/ttyACM0.log），那次重启的尾巴就在日志里：
#   `serial closed … 14:02:57` 前最后一行是 surfaceflinger 反复退出，**没有任何 shutdown/panic**
#   ⇒ abrupt 类。教训：取证通道要先核实是否已在役，而不是按旧文档再「接一条」。
#   同时，通道的三种静默失效必须能被机检：
#     ① unit 停了（节点消失/被杀） ② 日志不新鲜（DD 层断开，cat 空转）③ 自上次开流以来没跨过启动
#   （重连逻辑坏了 ⇒ 看起来「没有输出」，实际是没采到）。
#
# 判据（只读、零设备写入；设备不在线 = 诚实 SKIP）：
#   A1 `scripts/check-doctor.sh` 的 ALL 含本门
#   A2 unit 存在且 active（`systemctl is-active elden-serial-logger`）
#   A3 日志存在、属主可读、mtime 新鲜（≤ LOG_FRESH_S，默认 600 s）；**三态（T129 方案 B，2026-12-12）**：
#      不新鲜 + 设备 SSH 可达 + A4 **非红** + fanout 进程在 ⇒ `warn`（设备空闲无 printk，通道证据齐全 ≠ 断）；
#      ★2026-12-12 r86 改写口径：原写「A4 绿」，但 A4 绿结构性要求「开流后真重启过并采到启动头」⇒
#      最常见的「设备已起、串口空闲、这轮没重启」恒不满足 ⇒ 静置 10 min 必然判红（实测 14:31 日志在 14:45 被判红）。
#      现口径 = A4 `ok`/`skip` 都算「非红」（skip = 本轮无从判断，不当作断流的证据），A4 `red` 仍必须判红。
#      不新鲜 + 上面任一不成立 ⇒ 仍 `FAIL`（「没消息」与「真断」同签名，缺证就不许降级）。
#   A4 三态（2026-12-07 收窄）：开流后 uptime 回绕（= 真重启）⇒ 必须出现内核启动头（缺失即红）；
#      开流后 uptime 没回绕（设备没重启过）⇒ 无从判断 ⇒ 诚实 SKIP（旧形状会因此常态假红，见 PITFALLS #863 相邻轮记录）
#   A5 反作弊：A3/A4 的判定函数对「陈旧日志」「无启动头日志」必须判红（判别力标定）；
#      T129 后补两条：A3 降级只有「三证齐全 + 不新鲜」这一个入口，缺任一证必须仍判红
# 设备端口不在（`/dev/ttyACM0` 不存在）= warn SKIP（rc 仍 0）：不是门坏了，是设备没插。
set -u
. "$(dirname "$0")/_lib.sh"

section '49. 设备串口取证通道在役且真跨过一次启动（PITFALLS #853/#855）'

CDR="$ROOT/scripts/check-doctor.sh"
LOG=${SERIAL_LOG:-/var/log/elden-serial/ttyACM0.log}
PORT=${SERIAL_PORT:-/dev/ttyACM0}
UNIT=${SERIAL_UNIT:-elden-serial-logger.service}
FRESH=${LOG_FRESH_S:-600}
FANOUT="$HELPERS/serial-fanout.sh"
# T129：A3 降级的三个外部证据（SSH 可达 / A4 绿 / fanout 进程在）。两个可覆盖项只为负例取证用，
# 生产跑不设环境变量 ⇒ 走真实默认值（覆盖 = 拿来伪造「进程不在 / 设备不可达」，不是放宽门）。
DEV_HOST=${SERIAL_DEVICE_HOST:-root@192.168.7.1}
FANOUT_MATCH=${SERIAL_FANOUT_MATCH:-'[s]erial-fanout[.]sh'}   # 字符组写法防 ps|grep 自匹配（PITFALLS：pkill-self-match）
# 收尾探针命令（TASKS/next/T129.md §1 方案 A 原文；WARN 文案里直接给出来，省一次来回诊断）
PROBE="scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 \"echo elden-serial-probe \$(date +%s) > /dev/kmsg\"'"

# ---- A1 接线 ----
if grep -q 'ALL=.*49-serial-evidence' "$CDR" 2>/dev/null; then
  ok "A1 接线在位（check-doctor ALL 含 49-serial-evidence.sh）"
else
  bad "A1 接 missing：scripts/check-doctor.sh 的 ALL 不含 49-serial-evidence.sh（门写了没人跑）"
fi

# ---- 纯判定函数（A5 用夹具复跑同一套逻辑）----
fresh_ok() {  # $1 = 日志文件；mtime 在 FRESH 秒内
  [ -f "$1" ] || return 1
  [ -r "$1" ] || return 1
  now=$(date +%s); mt=$(stat -c %Y "$1" 2>/dev/null) || return 1
  [ $((now - mt)) -le "$FRESH" ]
}
boot_marker_ok() {  # $1 = 日志文件；最近一次 `serial open` 之后有内核启动头
  # 边界：logrotate 可能把「开流标记」与「启动头」劈到相邻两份文件（无标记时，接受文件头 200 行内的启动头）
  [ -f "$1" ] || return 1
  awk '
    /^===== serial open / { seen=1; found=0; next }
    ( /^\[[ ]*0\.000000\]/ || /Booting Linux/ || /Linux version [0-9]/ ) {
      if (seen) found=1; else if (NR <= 200) found=1
    }
    END { exit(found ? 0 : 1) }
  ' "$1"
}

device_reachable() {  # 设备 SSH 可达（只读 true；不可达 = 降级条件缺一证）
  timeout -k 2 12 ssh -o BatchMode=yes -o ConnectTimeout=8 "$DEV_HOST" true >/dev/null 2>&1
}
fanout_alive() {  # 写日志的 serial-fanout.sh 进程在（不是看 unit 状态：unit active 但进程死了同样读不到）
  ps -eo args= 2>/dev/null | awk -v pat="$FANOUT_MATCH" '$0 ~ pat { n++ } END { exit(n ? 0 : 1) }'
}
a3_verdict() {  # $1=fresh $2=reachable $3=a4_ok $4=fanout（各 0/1）⇒ 打印 ok|warn|fail
  # 三态唯一入口：降级只能从「不新鲜 + 三证齐全」这一支走，判别力由 A5 标定（缺证 ⇒ fail）
  if [ "$1" = 1 ]; then printf 'ok\n'; return; fi
  if [ "$2" = 1 ] && [ "$3" = 1 ] && [ "$4" = 1 ]; then printf 'warn\n'; return; fi
  printf 'fail\n'
}
a3_missing() {  # $1=reachable $2=a4_ok $3=fanout ⇒ 降级缺哪几证（写进 FAIL 文案，一次诊断到位）
  m=''
  [ "$1" = 1 ] || m="$m 设备SSH不可达"
  [ "$2" = 1 ] || m="$m A4红（重启过却无启动头）"
  [ "$3" = 1 ] || m="$m fanout进程不在"
  printf '%s\n' "${m# }"
}
uptime_wrap_ok() {  # $1 = 日志文件；最近一次 `serial open` 之后内核 uptime 回绕过（= 设备真重启过）
  # 为什么需要它（2026-12-07 第三十九轮）：A4 原来的形状是「自开流以来必须有启动头」，
  # 而开流可能发生在**设备没重启**的普通重连之后（实测 2026-12-06T19:28:11 那次）⇒ 门只能一直红，
  # 红了也不代表通道坏，等于把「还没重启」误报成「重连逻辑空转」。三态口径：
  #   uptime 回绕（真重启）+ 无启动头 ⇒ 红（这就是要抓的：重连逻辑没采到）；
  #   uptime 回绕 + 有启动头 ⇒ 绿；
  #   uptime 没回绕 ⇒ 本轮无从判断 ⇒ 诚实 SKIP（不是绿也不是红）。
  # 判据只用日志里的内核时间戳 `[  62053.223185]`：相邻两行 uptime 递减 > 1 s 即回绕。
  [ -f "$1" ] || return 1
  awk '
    /^===== serial open / { seen=1; prev=-1; next }
    seen && match($0, /^\[[ ]*[0-9]+\.[0-9]+\]/) {
      u = substr($0, 2, RLENGTH - 2) + 0
      if (prev >= 0 && u < prev - 1) { wrap = 1 }
      prev = u
    }
    END { exit(wrap ? 0 : 1) }
  ' "$1"
}

# ---- A2 unit ----
if systemctl cat "$UNIT" >/dev/null 2>&1; then
  st=$(systemctl is-active "$UNIT" 2>/dev/null || true)
  if [ "$st" = active ]; then
    ok "A2 $UNIT active（serial-fanout 在役）"
  else
    bad "A2 $UNIT 状态=$st（串口取证通道停摆）"
  fi
else
  if [ -e "$PORT" ]; then
    bad "A2 设备串口在（$PORT）但没有 $UNIT ⇒ 重启前后无落盘（旧纪律里的「先接串口」= 现在就要接）"
  else
    warnf "A2 无 $UNIT 且无 $PORT：设备未接（SKIP）"
  fi
fi

# ---- A3/A4 日志 ----
if [ ! -e "$PORT" ]; then
  warnf "A3/A4 设备串口 $PORT 不在：跳过日志判据（诚实 SKIP）"
else
  if [ -f "$LOG" ] && [ -r "$LOG" ]; then
    sz=$(stat -c %s "$LOG" 2>/dev/null || echo 0)
    # A4 三态先算：A3 的降级判据要用 A4 结果（boot_marker_ok/uptime_wrap_ok 都是纯函数，避免重复 awk）
    if boot_marker_ok "$LOG"; then a4=ok
    elif uptime_wrap_ok "$LOG"; then a4=red
    else a4=skip; fi
    fresh=0; fresh_ok "$LOG" && fresh=1
    # 只在「不新鲜」（需要判是否降级）时才付 SSH / 进程探测的代价：新鲜 = 三态已定
    reach=0; fan=0
    if [ "$fresh" = 0 ]; then
      device_reachable && reach=1
      fanout_alive    && fan=1
    fi
    # ★2026-12-12 r86：降级判据从「A4 绿」改为「A4 非红」——A4 绿结构性要求一次重启，
    # 会让「设备已起、串口空闲、本轮未重启」的常态恒红；A4 red（回绕过却无启动头）仍是硬红。
    a4ok=0;  [ "$a4" != red ] && a4ok=1
    case $(a3_verdict "$fresh" "$reach" "$a4ok" "$fan") in
      ok)   ok "A3 日志新鲜（$LOG，${sz} B，mtime $(stat -c %y "$LOG" | cut -d. -f1)）" ;;
      warn) warnf "A3 日志 ${FRESH}s 内无写入，但通道证据齐全（设备 SSH 可达 + A4 非红（$a4）+ fanout 进程在）⇒ 设备空闲无 printk 与「真断」可区分，判 WARN；收尾前发一条探针即可刷新：$PROBE（T129）" ;;
      *)    bad "A3 日志不新鲜（$LOG，最后写入 $(stat -c %y "$LOG" 2>/dev/null | cut -d. -f1)；阈值 ${FRESH}s）且降级条件不成立（缺：$(a3_missing "$reach" "$a4ok" "$fan")）⇒ 判红" ;;
    esac
    case "$a4" in
      ok)  ok "A4 最近一次开流之后采到过内核启动头（A4 口径：$LOG）" ;;
      red) bad "A4 开流之后内核 uptime 回过绕（= 真重启过）却没有启动头 ⇒ 重连逻辑可能只在空转，重启证据会丢" ;;
      *)   open_at=$(grep -a -oE '^===== serial open .*[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+' "$LOG" | tail -1 |
                   grep -aoE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+')
           warnf "A4 自最近一次开流（${open_at:-未知}）以来 uptime 未回绕 = 设备这段时间没重启过 ⇒ 本条无从判断（诚实 SKIP，等下次重启）" ;;
    esac
  else
    bad "A3/A4 日志缺失或不可读：$LOG（由 $FANOUT 写入，0644 给非 dialout 读，PITFALLS #359）"
  fi
fi

# ---- A5 反作弊：判定函数必须有判别力 ----
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT INT TERM
cat > "$tmpd/good.log" <<'EOF'
===== serial open /dev/ttyACM0 2026-12-06T14:03:21+08:00 =====
[    0.000000][    T0] Booting Linux on physical CPU 0x0000000000
[    0.000000][    T0] Linux version 7.3.6-debug
===== serial closed /dev/ttyACM0 (rc=0) 2026-12-06T15:00:00+08:00 =====
EOF
cat > "$tmpd/bad.log" <<'EOF'
===== serial open /dev/ttyACM0 2026-12-06T14:03:21+08:00 =====
[62053.223185][T1018492] init: process with updatable components 'surfaceflinger' exited 4 times before boot completed
[   38.100000][    T1] ueventd: coldboot took 3s
EOF
cat > "$tmpd/wrap.log" <<'EOF'
===== serial open /dev/ttyACM0 2026-12-06T14:03:21+08:00 =====
[62053.223185][T1018492] surfaceflinger exited
[    1.456789][    T1] ueventd: coldboot took 3s
EOF
cat > "$tmpd/noopen.log" <<'EOF'
===== serial open /dev/ttyACM0 2026-12-06T14:03:21+08:00 =====
[62053.223185][T1018492] surfaceflinger exited
[62054.000001][T1018492] surfaceflinger exited
EOF
# 开流之后真重启过（uptime 回绕）但没有启动头 ⇒ 必须判红；有启动头 ⇒ 必须判绿
if boot_marker_ok "$tmpd/bad.log"; then
  bad "A5 反作弊失败：无启动头日志被判绿（A4 没判别力）"
elif boot_marker_ok "$tmpd/good.log"; then
  ok "A5 反作弊通过（无启动头 ⇒ A4 红；有启动头 ⇒ A4 绿）"
else
  bad "A5 反作弊失败：带启动头的好样本被判红（A4 过严，会常态假红）"
fi
# 三态口径（2026-12-07 加）：回绕判据自己也要会红/会绿，否则「诚实 SKIP」会变成永久静默
if uptime_wrap_ok "$tmpd/wrap.log" && ! boot_marker_ok "$tmpd/wrap.log"; then
  ok "A5 回绕判别力通过（回绕 + 无启动头 ⇒ 判红那一支成立）"
else
  bad "A5 回绕判别力失败：回绕样本没被认出来（诚实 SKIP 会掩盖真重启）"
fi
if uptime_wrap_ok "$tmpd/noopen.log"; then
  bad "A5 回绕判据过宽：没回绕的样本被当成重启过（会常态假红）"
else
  ok "A5 回绕判据不过宽（uptime 单调递增 ⇒ 不判重启）"
fi
# 边界：启动头在「最后一次开流标记」之前（>200 行）且标记后 uptime 回绕 ⇒ 仍要红（标记前的不算）
for i in $(seq 1 250); do echo "noise $i"; done > "$tmpd/late.log"
printf '[    0.000000] Booting Linux\n===== serial open /dev/ttyACM0 x =====\n[999.1][T1] noise\n[  2.0][T1] after reboot\n' >> "$tmpd/late.log"
if boot_marker_ok "$tmpd/late.log"; then
  bad "A5 反作弊失败：启动头在开流标记之前（>200 行）仍被判绿（A4 判别力不足）"
else
  ok "A5 边界判别力通过（标记后的启动头才算）"
fi
touch -d '2 hours ago' "$tmpd/good.log" 2>/dev/null || true
if fresh_ok "$tmpd/good.log"; then
  bad "A5 反作弊失败：2 小时前的日志被判新鲜（A3 没判别力）"
else
  ok "A5 新鲜度判别力通过（2 h 前 = 不新鲜）"
fi
# T129：A3 可以降 warn 之后，必须证明「降级只有一个入口」。正例 = 三证齐全 + 不新鲜 ⇒ warn；
# 负例 = 三证各缺一 ⇒ 仍 fail（否则「杀 fanout / 拔网线」会悄悄从红变黄，真断不再被报）。
if [ "$(a3_verdict 1 0 0 0)" = ok ] && [ "$(a3_verdict 0 1 1 1)" = warn ]; then
  ok "A5 A3 三态正例通过（新鲜 ⇒ ok；不新鲜 + 三证齐全 ⇒ warn）"
else
  bad "A5 A3 三态失败：正例判定漂了（新鲜/三证齐全没按口径出 ok/warn）"
fi
for c in "0 0 1 1:设备SSH不可达" "0 1 0 1:A4红（重启过却无启动头）" "0 1 1 0:fanout进程不在"; do
  facts=${c%%:*}; label=${c#*:}
  set -- $facts
  got=$(a3_verdict "$1" "$2" "$3" "$4")
  if [ "$got" = fail ]; then
    ok "A5 A3 降级负例通过（$label ⇒ 仍 FAIL，不降 warn）"
  else
    bad "A5 A3 降级负例失败（$label 判成 $got）⇒ 真断会被当成设备空闲"
  fi
done
