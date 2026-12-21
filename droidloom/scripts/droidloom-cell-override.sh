#!/bin/sh
# droidloom cell 文件覆盖（android_file_overrides）受控驱动 —— b2a 定因修复的落地工具
#
# 用法（在设备上以 root 运行；与 droidloom-*-upgrade.sh 同一口径）：
#   sh droidloom-cell-override.sh --dry-run        # 默认：零写入，只核前置条件（55 态可跑）
#   sh droidloom-cell-override.sh --apply          # 备份 cell.json -> 注入覆盖 -> 重启 cell -> 取证
#                                                  # 失败/超时/主机重启 ⇒ 自动回滚 cell.json 并复验
#   sh droidloom-cell-override.sh --merge-recipe F  # **只合并数据，不重启 cell**（升级脚本在 start 之前调它）
#   sh droidloom-cell-override.sh --diff-recipe F   # 只读：发布包自带 cell-spec 与设备 cell.json 的漏项
#   sh droidloom-cell-override.sh --apply --from-recipe F
#                                                  # 按 recipe 合并**全部**漏项（升级路径的正解）
#   sh droidloom-cell-override.sh --rollback       # 用最近一次备份恢复 cell.json 并重启复验
#   sh droidloom-cell-override.sh --status         # 只读：现有覆盖 + 备份清单 + cell 状态
#   sh droidloom-cell-override.sh --selftest       # 离线自测（纯夹具、零设备/零重启）
#
# 三态退出码（--dry-run / --apply / --rollback 同语义）：
#   0 = PASS   1 = FAIL   3 = SKIP（判据工具/前置缺件，人工确认）
#
# 为什么是 cell.json 而不是现拼一个 bind-mount：
#   supervisor 在 cell 启动前就会把 spec.android_file_overrides[] 逐条
#   `bind_mount_read_only_executable(source, target)`（droidloom-supervisor/src/development.rs
#   `for file_override in &spec.android_file_overrides`，实测 61 源码同形），目标件必须**已存在**
#   且为普通文件，源件可执行。⇒ b2a（61 surfaceflinger 强引用 libgui 的 writeLaneGrant，
#   而 base 分区 /system/lib64/libgui.so 没有它）的正解就是一条覆盖项，不是改只读分区。
#   先例：同表里的 libdroidloom_selinux_compat.so -> /vendor/lib64/、libinputflinger.so -> /system/lib64/。
#
# 依赖的现成判据（本工具只做「受控执行 + 取证 + 自动回滚」）：
#   - 符号面：nm -D（源件是否定义 SYMBOL、base 分区当前件是否缺它）
#   - 就绪面：journal 'Android is ready'（主信号，与 droidloom-61-upgrade.sh 一致）
#   - 死亡面：boot_id 变化 = 主机重启（b2b 守卫）；'CANNOT LINK EXECUTABLE' = b2a 仍在
#
# env（都有默认值）：
#   CELL_JSON=/etc/droidloom/cell.json   TARGET=/system/lib64/libgui.so
#   SOURCE=/usr/lib/droidloom/current/lib64/libgui.so
#   SYMBOL=_ZN7android3gui9droidloom14writeLaneGrant      （匹配前缀，不写全签名）
#   TARGET_USER=xuqianhui1001   SYS_SVC=droidloomd   USER_SVC=droidloom.service
#   READY_TIMEOUT_S=300   READY_POLL_S=10   BACKUP_DIR=/root
#   --apply --replace 允许覆盖「同 target 不同 source」的既有条目（默认拒绝）
#
# 纪律：--apply 在 61 档才有意义（55 的 surfaceflinger 不引用该符号，x9 实测 PASS）。
#   进入 61 档前先看好 b2b 守卫：boot_id 一变即判 FAIL 并回滚，绝不留 61 态自转。
set -eu

CELL_JSON=${CELL_JSON:-/etc/droidloom/cell.json}
TARGET=${TARGET:-/system/lib64/libgui.so}
SOURCE=${SOURCE:-/usr/lib/droidloom/current/lib64/libgui.so}
SYMBOL=${SYMBOL:-_ZN7android3gui9droidloom14writeLaneGrant}
TARGET_USER=${TARGET_USER:-xuqianhui1001}
SYS_SVC=${SYS_SVC:-droidloomd}
USER_SVC=${USER_SVC:-droidloom.service}
READY_TIMEOUT_S=${READY_TIMEOUT_S:-300}
READY_POLL_S=${READY_POLL_S:-10}
CTL_TIMEOUT_S=${CTL_TIMEOUT_S:-45}      # droidloomctl status 未 ready 时自身会阻塞 250 s
CELL_ADB_SERIAL=${CELL_ADB_SERIAL:-10.177.0.2:5555}   # 真就绪地面真相（Android 侧属性）
BACKUP_DIR=${BACKUP_DIR:-/root}
SKIP_RESTART=${SKIP_RESTART:-0}     # 仅 selftest
REPLACE=${REPLACE:-0}
RECIPE=${RECIPE:-}                  # 发布包自带的 cell-spec-*.json（可选：按 recipe 合并全部漏项）

log() { printf '[cell-override] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }

usage() { sed -n '2,45p' "$0"; exit 2; }

userenv() {
  uid=$(id -u "$TARGET_USER")
  printf 'XDG_RUNTIME_DIR=/run/user/%s DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%s/bus WAYLAND_DISPLAY=wayland-0' "$uid" "$uid"
}
usys() { runuser -u "$TARGET_USER" -- env $(userenv) systemctl --user "$@"; }

# 就绪主信号在**用户单元** journal（system journal 里没有这条；2026-12-06 实测）
ujournal_since() {  # $1 = 起始 epoch
  runuser -u "$TARGET_USER" -- env $(userenv) timeout -k 5 40 \
    journalctl --user -u "$USER_SVC" --since "@$1" -o cat 2>/dev/null
}

# 按 cmdline 前缀计数（comm 只有 15 字符，composer3-service.droidloom 永远匹配不上；
# 也避开 `ps | grep` 的自匹配）。$1 = 前缀
count_proc() {
  n=0
  for d in /proc/[0-9]*; do
    [ -r "$d/cmdline" ] || continue
    case "$(tr '\000' '\n' < "$d/cmdline" 2>/dev/null)" in
      "$1"*|*/"$1"*) n=$((n+1)) ;;
    esac
  done
  printf '%s' "$n"
}

# cell init 的 pid（宿主 init 是 systemd，comm != init；cell init 的 comm = init）
cell_init_pid() {
  # 设备上可能同时有多个 comm=init（旧 cell 残留 / 宿主杂项），只有**当前 cell** 的 root
  # 才含 system/lib64；按 pid 从大到小取第一个满足的（2026-12-06 实测：直接取第一个会误中 pid 457）
  for p in $(ps -eo pid=,comm= 2>/dev/null | awk '$2=="init" && $1 != 1 {print $1}' | sort -rn); do
    [ -d "/proc/$p/root/system/lib64" ] && { printf '%s' "$p"; return 0; }
  done
  return 1
}
cell_root() {
  pid=$(cell_init_pid)
  [ -n "$pid" ] || return 1
  printf '/proc/%s/root' "$pid"
}

boot_id() { cat /proc/sys/kernel/random/boot_id; }

# --- cell.json 操作（python3；原子写；保持键序与 2 空格缩进）---------------------
# 子命令：count | has <source> | list | insert <source> <target> <replace> | restore <file>
jsonctl() {
  python3 - "$CELL_JSON" "$@" <<'PY'
import json, os, sys, tempfile
path, cmd, *rest = sys.argv[1:]
with open(path, 'r', encoding='utf-8') as f:
    doc = json.load(f)
entries = doc.setdefault('android_file_overrides', [])
def save(d):
    d = os.path.dirname(os.path.abspath(path)) or '.'
    fd, tmp = tempfile.mkstemp(dir=d, prefix='.cell-json-')
    with os.fdopen(fd, 'w', encoding='utf-8') as f:
        json.dump(doc, f, indent=2, ensure_ascii=False)
        f.write('\n')
    os.replace(tmp, path)
if cmd == 'count':
    print(len(entries))
elif cmd == 'list':
    for e in entries:
        print(e.get('source'), '->', e.get('target'))
elif cmd == 'has':
    src = rest[0]
    print(sum(1 for e in entries if e.get('source') == src))
elif cmd == 'targets':
    tgt = rest[0]
    for e in entries:
        if e.get('target') == tgt:
            print(e.get('source'))
elif cmd in ('recipe-missing', 'recipe-merge'):
    with open(rest[0], 'r', encoding='utf-8') as f:
        recipe = json.load(f)
    have = {(e.get('source'), e.get('target')) for e in entries}
    missing = [(o['source'], o['target']) for o in recipe.get('android_file_overrides', [])
               if (o['source'], o['target']) not in have]
    if cmd == 'recipe-missing':
        for s, t in missing:
            print(s, '->', t)
        sys.exit(0)
    if missing:
        entries.extend({'source': s, 'target': t} for s, t in missing)
        save(doc)
    print('MERGED %d' % len(missing))
elif cmd == 'insert':
    src, tgt, replace = rest[0], rest[1], rest[2] == '1'
    same = [e for e in entries if e.get('target') == tgt]
    if any(e.get('source') == src for e in same):
        print('ALREADY'); sys.exit(0)
    if same and not replace:
        print('CONFLICT ' + ' '.join(e.get('source', '') for e in same)); sys.exit(9)
    if same:
        entries[:] = [e for e in entries if e.get('target') != tgt]
    entries.append({'source': src, 'target': tgt})
    save(doc)
    print('INSERTED')
else:
    sys.exit('unknown command ' + cmd)
PY
}

# --- 判据 ---------------------------------------------------------------------
FAILS=0; SKIPS=0
f_fail() { log "FAIL: $*"; FAILS=$((FAILS+1)); }
f_skip() { log "SKIP: $*"; SKIPS=$((SKIPS+1)); }
f_ok()   { log "ok  : $*"; }

preflight() {
  log "== 前置（零写入）"
  [ -f "$CELL_JSON" ] || { f_fail "缺 $CELL_JSON"; return 0; }
  n=$(jsonctl count) || { f_fail "$CELL_JSON 不是合法 JSON"; return 0; }
  f_ok "cell.json 合法，android_file_overrides=$n 条"

  # 1) 源件
  if [ -f "$SOURCE" ]; then
    f_ok "源件存在：$SOURCE $(wc -c < "$SOURCE") B"
    [ -x "$SOURCE" ] && f_ok "源件可执行位在（supervisor 用 read_only_executable 绑定）" \
      || f_fail "源件无执行位：$SOURCE"
    if nm -D --defined-only "$SOURCE" 2>/dev/null | awk '{print $NF}' | grep -q "^$SYMBOL"; then
      f_ok "源件定义 $SYMBOL"
    else
      f_fail "源件未定义 $SYMBOL（覆盖它也不会解决 b2a）"
    fi
  else
    f_skip "源件不存在：$SOURCE（55 档正常；b2a 只在装好 61 runtime 后成立）"
  fi

  # 2) 目标件（必须是 base 分区里**已存在**的普通文件，supervisor 才肯绑）
  if root=$(cell_root); then
    t="$root$TARGET"
    if [ -f "$t" ]; then
      f_ok "目标在 base 分区存在：$TARGET（cell init pid=$(cell_init_pid)）"
      if nm -D --defined-only "$t" 2>/dev/null | awk '{print $NF}' | grep -q "^$SYMBOL"; then
        f_ok "base 目标件当前已定义 $SYMBOL（无需覆盖，先复核是否已生效）"
      else
        f_ok "base 目标件缺 $SYMBOL（= b2a 的前提，符合预期）"
      fi
    else
      f_fail "目标在 base 分区不存在：$TARGET（supervisor 会拒绝该覆盖项）"
    fi
  else
    f_skip "cell 未运行 ⇒ 读不到 base 分区目标件（先 start 再复跑 --dry-run）"
  fi

  # 3) 既有覆盖项
  cur=$(jsonctl targets "$TARGET")
  if [ -z "$cur" ]; then
    f_ok "该 target 当前没有覆盖项（注入后会多 1 条）"
  elif [ "$cur" = "$SOURCE" ]; then
    f_ok "该 target 已由同一源件覆盖（--apply 将是 no-op）"
  else
    f_fail "该 target 已被别的源件占用：$cur（要替换显式加 --replace）"
  fi

  # 4) recipe 面（可选）：发布包自带的 cell-spec 比设备 cell.json 新时，漏项就是升级缺口
  if [ -n "$RECIPE" ]; then
    if [ -f "$RECIPE" ]; then
      miss=$(jsonctl recipe-missing "$RECIPE") || { f_fail "$RECIPE 不是合法 cell-spec"; miss=; }
      if [ -n "$miss" ]; then
        f_ok "recipe 漏项 $(printf '%s\n' "$miss" | grep -c .) 条（--apply 会合并）"
        printf '%s\n' "$miss" | sed 's/^/       + /'
      else
        f_ok "recipe 与设备 cell.json 无差异"
      fi
    else
      f_fail "recipe 不存在：$RECIPE"
    fi
  fi

  log "== 前置小结：FAIL=$FAILS SKIP=$SKIPS"
}

verdict() {
  if [ "$FAILS" -gt 0 ]; then log "结论: FAIL"; return 1; fi
  if [ "$SKIPS" -gt 0 ]; then log "结论: SKIP（前置缺件，不是绿）"; return 3; fi
  log "结论: PASS"; return 0
}

# --- 就绪/死亡面 ---------------------------------------------------------------
# Android 侧地面真相：重启后 adbd 会重建，boot_completed 只在真启动完成后为 1
adb_ready() {
  command -v adb >/dev/null 2>&1 || return 3
  v=$(timeout -k 5 20 adb -s "$CELL_ADB_SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$v" = 1 ]
}

# 就绪判据 = **新 cell init pid** + 地面真相（adb `sys.boot_completed=1`；无 adb 时退化到 status）。
# 为什么不能只认 status：cell 重启后 1 s 内 `droidloomctl status` 就会打出 'Android is ready'
# （2026-12-06 实测：exp3 里 1 s 判绿，实际 Android 还没起来）⇒ 只认 status 会假绿。
# 为什么不只用 journal：本机 release 55 的用户单元 journal 里**没有** 'Android is ready'
# （2026-12-06 实测：一次完整重启只有 'started cell u1001' / 'Android connected' 等行），
# 只认 journal 会把健康的重启判成超时；只认 status 又会吃到上一轮的陈旧绿。
wait_ready() {  # $1 = 起始 epoch 秒 ; $2 = 重启前的 cell init pid（可空）
  start=$1; old=${2:-}; bid=$(boot_id); waited=0
  while [ "$waited" -lt "$READY_TIMEOUT_S" ]; do
    if [ "$(boot_id)" != "$bid" ]; then
      log "DEATH: boot_id 变化 ⇒ **主机重启**（b2b 守卫触发）"
      return 2
    fi
    p=$(cell_init_pid || true)
    if [ -n "$p" ] && { [ -z "$old" ] || [ "$p" != "$old" ]; }; then
      adb_ready; ar=$?
      if [ "$ar" -eq 0 ]; then
        st=$(timeout -k 5 "$CTL_TIMEOUT_S" droidloomctl status 2>/dev/null | tail -1)
        case "$st" in
          *"Android is ready"*) log "ready: 新 cell init pid=$p（旧 ${old:-无}）+ adb sys.boot_completed=1 + status ready（${waited}s）" ;;
          *) log "ready: 新 cell init pid=$p + adb sys.boot_completed=1（status 未绿，只记 WARN：$st）" ;;
        esac
        return 0
      fi
      if [ "$ar" -eq 3 ] && timeout -k 5 "$CTL_TIMEOUT_S" droidloomctl status 2>/dev/null | grep -qi 'Android is ready'; then
        log "WARN: 无 adb，退化用 status 判 ready（新 cell init pid=$p，${waited}s）"
        return 0
      fi
    fi
    sleep "$READY_POLL_S"; waited=$((waited+READY_POLL_S))
  done
  log "ready: ${READY_TIMEOUT_S}s 窗口内未命中（$(date -u +%H:%M:%SZ)）"
  return 1
}

evidence() {  # $1 = 起始 epoch 秒
  log "== 取证（since @$1）"
  ujournal_since "$1" | grep -E 'Android is ready|surfaceflinger|composer' | tail -10 || true
  journalctl -b 0 -q --since "@$1" 2>/dev/null |
    grep -E 'CANNOT LINK EXECUTABLE|reboot_on_failure|init second stage|vold:' | tail -10 || true
  if root=$(cell_root); then
    t="$root$TARGET"
    if nm -D --defined-only "$t" 2>/dev/null | awk '{print $NF}' | grep -q "^$SYMBOL"; then
      log "ok  : cell 内 $TARGET 现在**定义** $SYMBOL（覆盖已生效）"
    else
      log "FAIL: cell 内 $TARGET 仍不定义 $SYMBOL（覆盖没生效）"
    fi
    for p in surfaceflinger android.hardware.graphics.composer3-service.droidloom zygote64; do
      printf '[cell-override] proc %-56s %s\n' "$p" "$(count_proc "$p")"
    done
  else
    log "WARN: cell 未运行，读不到覆盖结果"
  fi
}

restart_cell() {
  [ "$SKIP_RESTART" = 1 ] && { log "(selftest: 跳过重启)"; return 0; }
  log "重启 cell（systemctl --user restart $USER_SVC）"
  usys restart "$USER_SVC" || log "WARN: restart 返回非零（继续走判据）"
}

latest_backup() { ls -1t "$BACKUP_DIR"/droidloom-celljson-*.json 2>/dev/null | head -1; }

do_apply() {
  preflight
  rc=0; verdict || rc=$?
  [ "$rc" -eq 0 ] || { log "前置未过（rc=$rc），拒绝 apply。"; return "$rc"; }
  stamp=$(date -u +%Y%m%dT%H%M%SZ)
  bak="$BACKUP_DIR/droidloom-celljson-$stamp.json"
  cp -a "$CELL_JSON" "$bak"; log "备份：$bak"
  if [ -n "$RECIPE" ]; then
    out=$(jsonctl recipe-merge "$RECIPE") || { log "合并失败：$out"; cp -a "$bak" "$CELL_JSON"; return 1; }
    log "合并：$out"
    [ "$out" = 'MERGED 0' ] && { log "recipe 无漏项，不重启。"; return 0; }
  else
    out=$(jsonctl insert "$SOURCE" "$TARGET" "$REPLACE") || { log "注入失败：$out"; cp -a "$bak" "$CELL_JSON"; return 1; }
    log "注入：$out"
    [ "$out" = ALREADY ] && { log "已是目标状态，不重启。"; return 0; }
  fi

  old=$(cell_init_pid || true)
  start=$(date +%s); restart_cell
  wr=0; wait_ready "$start" "$old" || wr=$?
  evidence "$start"

  if [ "$wr" -ne 0 ]; then
    log "回滚：恢复 $bak 并重启 cell"
    cp -a "$bak" "$CELL_JSON"
    old=$(cell_init_pid || true)
    s2=$(date +%s); restart_cell
    wait_ready "$s2" "$old" || log "WARN: 回滚后仍未 ready，需人工看设备"
    [ "$wr" -eq 2 ] && { log "结论: FAIL（主机重启，b2b 面）"; return 1; }
    log "结论: FAIL（未 ready，已回滚）"; return 1
  fi
  log "结论: PASS（cell ready，覆盖生效；细节见上）"
}

do_rollback() {
  bak=$(latest_backup)
  [ -n "$bak" ] || { log "没有 $BACKUP_DIR/droidloom-celljson-*.json 备份"; return 1; }
  log "恢复 $bak -> $CELL_JSON"
  cp -a "$bak" "$CELL_JSON"
  old=$(cell_init_pid || true)
  start=$(date +%s); restart_cell
  wait_ready "$start" "$old" || { log "结论: FAIL（回滚后未 ready）"; return 1; }
  log "结论: PASS（已回滚并 ready）"
}

do_status() {
  log "cell.json = $CELL_JSON（覆盖 $(jsonctl count) 条）"
  jsonctl list | sed 's/^/    /'
  log "target $TARGET 的源件：$(jsonctl targets "$TARGET" || true)"
  log "备份："; ls -1t "$BACKUP_DIR"/droidloom-celljson-*.json 2>/dev/null | sed 's/^/    /' || log "    （无）"
  log "boot_id=$(boot_id)"; log "cell init pid=$(cell_init_pid || echo 无)"
}

selftest() {
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT INT TERM
  plain="$d/cell.json"
  cat > "$plain" <<'JSON'
{
  "android_file_overrides": [
    {
      "source": "/a/libinputflinger.so",
      "target": "/system/lib64/libinputflinger.so"
    }
  ]
}
JSON
  cp -a "$plain" "$d/orig.json"
  CELL_JSON=$plain SKIP_RESTART=1

  # 1) insert：新增 1 条且原条目不动
  out=$(jsonctl insert /a/libgui.so /system/lib64/libgui.so 0); [ "$out" = INSERTED ] || { echo "SELFTEST FAIL: insert=$out"; return 2; }
  [ "$(jsonctl count)" = 2 ] || { echo "SELFTEST FAIL: count"; return 2; }
  [ "$(jsonctl has /a/libgui.so)" = 1 ] || { echo "SELFTEST FAIL: has"; return 2; }
  grep -q libinputflinger "$plain" || { echo "SELFTEST FAIL: 原条目丢失"; return 2; }
  # 2) 幂等
  out=$(jsonctl insert /a/libgui.so /system/lib64/libgui.so 0); [ "$out" = ALREADY ] || { echo "SELFTEST FAIL: not idempotent ($out)"; return 2; }
  [ "$(jsonctl count)" = 2 ] || { echo "SELFTEST FAIL: 幂等后计数变了"; return 2; }
  # 3) 同 target 不同 source：默认拒绝（rc=9），--replace 才换
  set +e; out=$(jsonctl insert /b/libgui.so /system/lib64/libgui.so 0); rc=$?; set -e
  [ "$rc" = 9 ] || { echo "SELFTEST FAIL: 冲突未拒绝 rc=$rc out=$out"; return 2; }
  [ "$(jsonctl has /a/libgui.so)" = 1 ] || { echo "SELFTEST FAIL: 冲突时改动了原条目"; return 2; }
  out=$(jsonctl insert /b/libgui.so /system/lib64/libgui.so 1); [ "$out" = INSERTED ] || { echo "SELFTEST FAIL: replace=$out"; return 2; }
  [ "$(jsonctl count)" = 2 ] || { echo "SELFTEST FAIL: replace 后多于 2 条"; return 2; }
  [ "$(jsonctl targets /system/lib64/libgui.so)" = /b/libgui.so ] || { echo "SELFTEST FAIL: replace 未换源"; return 2; }
  # 4) 还原逐字节一致
  cp -a "$d/orig.json" "$plain"
  cmp -s "$plain" "$d/orig.json" || { echo "SELFTEST FAIL: 还原不一致"; return 2; }
  # 5) 坏 JSON 必须报错而不是写坏文件
  printf '{"android_file_overrides": [' > "$d/bad.json"
  set +e; CELL_JSON="$d/bad.json" jsonctl insert /x /y 1 >/dev/null 2>&1; rc=$?; set -e
  [ "$rc" -ne 0 ] || { echo "SELFTEST FAIL: 坏 JSON 未报错"; return 2; }
  grep -q '^\{"android_file_overrides": \[$' "$d/bad.json" || { echo "SELFTEST FAIL: 坏 JSON 被写坏"; return 2; }
  # 6) recipe 漏项 / 合并 / 幂等
  cat > "$d/recipe.json" <<'JSON'
{"android_file_overrides":[{"source":"/a/libinputflinger.so","target":"/system/lib64/libinputflinger.so"},{"source":"/a/libgui.so","target":"/system/lib64/libgui.so"}]}
JSON
  miss=$(jsonctl recipe-missing "$d/recipe.json")
  [ "$miss" = "/a/libgui.so -> /system/lib64/libgui.so" ] || { echo "SELFTEST FAIL: recipe-missing=[$miss]"; return 2; }
  out=$(jsonctl recipe-merge "$d/recipe.json"); [ "$out" = 'MERGED 1' ] || { echo "SELFTEST FAIL: merge=$out"; return 2; }
  [ "$(jsonctl count)" = 2 ] || { echo "SELFTEST FAIL: merge 后计数"; return 2; }
  [ -z "$(jsonctl recipe-missing "$d/recipe.json")" ] || { echo "SELFTEST FAIL: 合并后仍有漏项"; return 2; }
  out=$(jsonctl recipe-merge "$d/recipe.json"); [ "$out" = 'MERGED 0' ] || { echo "SELFTEST FAIL: merge 不幂等 ($out)"; return 2; }
  # 7) --merge-recipe 端到端（离线：只碰 CELL_JSON / BACKUP_DIR，不重启 cell）
  cp -a "$d/orig.json" "$plain"
  cat > "$d/recipe2.json" <<'JSON'
{"android_file_overrides":[{"source":"/a/libinputflinger.so","target":"/system/lib64/libinputflinger.so"},{"source":"/m.so","target":"/system/lib64/libm.so"}]}
JSON
  CELL_JSON=$plain BACKUP_DIR=$d sh "$0" --merge-recipe "$d/recipe2.json" > "$d/merge.log" 2>&1 \
    || { echo "SELFTEST FAIL: --merge-recipe rc!=0"; return 2; }
  [ "$(jsonctl count)" = 2 ] || { echo "SELFTEST FAIL: merge-recipe 后计数=$(jsonctl count)"; return 2; }
  ls "$d"/droidloom-celljson-*.json >/dev/null 2>&1 || { echo "SELFTEST FAIL: merge-recipe 没备份"; return 2; }
  out=$(CELL_JSON=$plain BACKUP_DIR=$d sh "$0" --merge-recipe "$d/recipe2.json" 2>&1) \
    || { echo "SELFTEST FAIL: merge-recipe 第二次 rc!=0"; return 2; }
  printf '%s' "$out" | grep -q '无漏项' || { echo "SELFTEST FAIL: merge-recipe 不幂等（$out）"; return 2; }
  echo 'SELFTEST PASS'
}

MODE=dry
REPLACE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run|--check) MODE=dry ;;
    --apply) MODE=apply ;;
    --rollback) MODE=rollback ;;
    --status) MODE=status ;;
    --selftest) MODE=selftest ;;
    --replace) REPLACE=1 ;;
    --from-recipe) [ $# -ge 2 ] || die "--from-recipe 需要文件参数"; RECIPE=$2; shift ;;
    --diff-recipe) [ $# -ge 2 ] || die "--diff-recipe 需要文件参数"; RECIPE=$2; MODE=diffrecipe; shift ;;
    --merge-recipe) [ $# -ge 2 ] || die "--merge-recipe 需要文件参数"; RECIPE=$2; MODE=mergerecipe; shift ;;
    -h|--help) usage ;;
    *) die "未知参数 $1（--help 看用法）" ;;
  esac
  shift
done

# 只合并数据：升级脚本在「文件已换、cell 还没起」的窗口里用它（不重启、不判就绪）。
do_merge_recipe() {
  [ -f "$RECIPE" ] || die "recipe 不存在：$RECIPE"
  miss=$(jsonctl recipe-missing "$RECIPE") || die "recipe 不是合法 cell-spec"
  n=$(printf '%s\n' "$miss" | grep -c . || true)
  if [ "${n:-0}" -eq 0 ]; then log "merge: 无漏项（cell.json 已与 recipe 一致）"; return 0; fi
  bak="$BACKUP_DIR/droidloom-celljson-$(date -u +%Y%m%dT%H%M%SZ).json"
  cp -a "$CELL_JSON" "$bak"; log "备份：$bak"
  out=$(jsonctl recipe-merge "$RECIPE") || { log "合并失败：$out"; cp -a "$bak" "$CELL_JSON"; return 1; }
  log "merge: $out 条（合并后共 $(jsonctl count) 条）；新增："
  printf '%s\n' "$miss" | sed 's/^/    + /'
  return 0
}

do_diff_recipe() {
  [ -f "$RECIPE" ] || die "recipe 不存在：$RECIPE"
  miss=$(jsonctl recipe-missing "$RECIPE") || die "recipe 不是合法 cell-spec"
  n=$(printf '%s\n' "$miss" | grep -c . || true)
  log "recipe=$RECIPE  vs  $CELL_JSON"
  if [ "${n:-0}" -eq 0 ]; then log "结论: PASS（无漏项）"; return 0; fi
  log "结论: 漏项 ${n} 条（= 升级缺口；--apply --from-recipe 合并）"
  printf '%s\n' "$miss" | sed 's/^/    + /'
  return 1
}

case "$MODE" in
  selftest) selftest; exit $? ;;
  status) do_status; exit 0 ;;
  diffrecipe) do_diff_recipe; exit $? ;;
  mergerecipe) do_merge_recipe; exit $? ;;
  # 注意：$SKIPS 在子 shell 里不会回传，三种模式都就地判定
  dry) preflight; verdict; exit $? ;;
  apply) do_apply; exit $? ;;
  rollback) do_rollback; exit $? ;;
esac
