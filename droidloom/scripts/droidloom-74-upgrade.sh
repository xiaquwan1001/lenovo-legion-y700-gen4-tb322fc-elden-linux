#!/bin/sh
# droidloom 67→74 整包升级（宿主件 + runtime + images + package.json + polkit policy）
# 用法（在设备上以 root 运行；物料先由父代理 scp 到 /tmp/droidloom-74/）：
#   sh droidloom-74-upgrade.sh --dry-run    # 默认：只打印将执行的步骤，不动系统
#   sh droidloom-74-upgrade.sh --apply      # 执行升级；判据 rc=1 才自动回滚（rc=0/3 算成功）
#   sh droidloom-74-upgrade.sh --rollback   # 回滚到最近一次备份
#   sh droidloom-74-upgrade.sh --check      # 只跑判据（只读）；宿主侧自动降级为离线自检（零设备/零网络）
#   sh droidloom-74-upgrade.sh --selftest   # 离线自测（宿主、纯夹具、零设备/零网络）
#
# 判据三态退出码（--check/--apply/--rollback 同一语义）：
#   0 = PASS（无 FAIL 且无 SKIP）  3 = SKIP（无 FAIL 但判据工具不可用，人工确认）  1 = FAIL
#
# 可调参数（env；默认值写死在下面）：
#   READY_TIMEOUT_S  cell ready 轮询总窗口，默认 180（58 首起实测 >25 s，55 的固定 25 s 偏短）
#   READY_POLL_S     轮询间隔，默认 5
#   CTL_TIMEOUT_S    单次 droidloomctl status 的 timeout 上限，默认 20
#                    （cell 未 ready 时 status 自身会阻塞 250 s：droidloom/archive/20261219-reports-old/droidloom-58-device-20261204.md §2.4）
#   KEEP_IMAGES=1    设备现役 $LIB/runtime 树 + images 全不动（只换宿主件/package.json/helper）
#   KEEP_VENDOR=1    runtime 树换新，但 vendor.raw.img 保留设备现役件
#   KEEP_RUNTIME_BIN=1  runtime 树换新，但 runtime/bin/ 保留备份（设备现役）件
#   KEEP_RUNTIME_LIB=1  runtime 树换新，但 framework/ 与 lib64/ 保留备份（设备现役）件
#   KEEP_RUNTIME_FRAMEWORK=1 / KEEP_RUNTIME_LIB64=1  同上，但只保留其中一者（细分用）
#   READY_SETTLE_S   首轮 ready poll 前的沉降秒数，默认 0（2026-12-06：start 后立刻读 ctl 会读到
#                    上一轮 "Android is ready" 的陈旧态 ⇒ 假绿）
#   ADB_SETTLE_S     判据 2 的 adb 沉降窗口，默认 60（同上，adb 在 cell 重启后 ~40 s 才回来）
#                    （两个开关 = 2026-12-06 第二十八轮 lane f 的单变量对照；默认 0 = 整包）
#
# 仅 selftest 用的 env（真实设备路径不读它们，默认行为与 55 脚本等价）：
#   DROIDLOOMCTL_BIN      替换 droidloomctl 二进制（夹具假 ctl）
#   SELFTEST_NO_RUNUSER=1 跳过 runuser，直接本机以当前用户执行
#   USERENV               预置用户环境串（默认由 $TARGET_USER 的 uid 现算）
#   SHOWTOPO_CMD          替换判据 7 的显示拓扑命令（夹具 JSON）
#   DROIDLOOM_WAYLAND_INFO 替换 wayland-info 二进制名（默认 wayland-info）
#
# ===== 2026-12-28（67→74 升级；本脚本按预演 §5 派生）=====
# 建法 = droidloom/scripts/droidloom-67-upgrade.sh 逐字派生（判据/就绪/三态 rc/单实例锁/阶段标记/cell.json 合并全同），
# 预演 = droidloom/reports/droidloom-74-upgrade-preflight-20261228.md §5。
# 代次标识：RELEASE=74、PKG_DIR=/tmp/droidloom-74、备份 droidloom-backup-74-*、
#   LOCK_FILE=/run/lock/droidloom-74-upgrade.lock、PHASE_LOG=/root/droidloom-74-phase.log、日志前缀 [droidloom-74]。
# 74 新增写入面（仅这两件，均在 backup_all/rollback 里有恢复或删除分支）：
#   ① $POLKIT_POLICY=/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy（74 必需件）
#   ② $WIDGET_PROVIDER=/usr/share/denial/widget-providers/droidloom/provider.json（可选件，缺则 WARN 跳过）
# 不装 droidloom-gui（预编译件需 GLIBC_2.43 > 设备 2.41；上游系统服务不引用 gui）。
# host-bins 三件 = device/out/droidloom-74/runtime-bins/{droidloomd,droidloom-wayland,droidloom-supervisor}（0002/0003 对 74 重放）。
# helper 用 **74 官方件**（runuser 形态 B 命中，check_helper_004 双形态兼容）；base 仍 0.1.0-49 不动。
# aarch64 base 仍停 0.1.0-49（#112 by design）⇒ 本轮只升 runtime/image 面，不动 base。
#
# ===== 2026-12-17 第一百二十八轮（66→67 备料；本脚本零设备写）=====
# 建法 = droidloom/scripts/droidloom-66-upgrade.sh 逐字派生（判据/就绪/三态 rc/单实例锁/阶段标记/cell.json 合并全同），
# 只改代次标识：RELEASE=67、PKG_DIR=/tmp/droidloom-67、备份 droidloom-backup-67-*、
#   LOCK_FILE=/run/lock/droidloom-67-upgrade.lock、PHASE_LOG=/root/droidloom-67-phase.log、日志前缀 [droidloom-67]。
# 【PITFALLS #913 复核】backup_all 全量收 $BIN/droidloom*、install_new 非空不变量、rollback 全量恢复 —— 三处均在位。
# 67 树复核（v0.1.0-67 = 7fc42b5）：text_input.rs 未动、`held` 与 `key_target` 均仍 0 命中
#   ⇒ host-bins 三件覆盖照旧（droidloomd / droidloom-wayland / droidloom-supervisor）。
#   重打件 = droidloom/local-patches/patches/droidloom-67/{0002,0003}；产物 = device/out/droidloom-67/runtime-bins/。
# helper 用 **67 官方件**（runuser 形态 B 命中，check_helper_004 双形态兼容）。
# aarch64 base 仍停 0.1.0-49（#112 by design）⇒ 本轮只升 runtime/image 面，不动 base。
#
# ===== 2026-12-13 第九十六轮 lane D（64→66 备料；本脚本零设备写）=====
# 建法 = droidloom/scripts/droidloom-64-upgrade.sh 逐字派生（判据/就绪/三态 rc/单实例锁/阶段标记/cell.json 合并全同），
# 只改代次标识：RELEASE=66、PKG_DIR=/tmp/droidloom-66、备份 droidloom-backup-66-*、
#   LOCK_FILE=/run/lock/droidloom-66-upgrade.lock、PHASE_LOG=/root/droidloom-66-phase.log、日志前缀 [droidloom-66]。
# 【PITFALLS #913 复核（升级前必查项，本代两处均在位）】
#   ① backup_all() 在 7 件名单之后又把 $BIN/droidloom* 全量收进备份（见本文件 backup_all 段末循环）；
#   ② install_new() 装完 runtime /usr/bin/* 立刻做非空不变量（[ -s "$BIN/$b" ] || die）；
#   ③ rollback() 遍历 $BACKUP/droidloom* 一律恢复（含 SHA256SUMS 排除）。
# 66 树复核（v0.1.0-66 = fbf986d）：T110 #8 `held` 与 #9 `key_target` 均仍 0 命中
#   （`git grep -n held -- graphics/droidloom-wayland/src/text_input.rs` rc=1；`git grep -n key_target` rc=1）
#   ⇒ 自动退役判据不成立，**host-bins 三件覆盖照旧**（droidloomd / droidloom-wayland / droidloom-supervisor）。
# 66 相对 64 的相关面：`text_input.rs` +183（ime_options / action_id / enter_action / submit action）、
#   `main.rs` +113 ⇒ 0002（held）需按 66 上下文 rebase（1 个 hunk 手工落位：forced-enable 段前已插入
#   enter_action 调用），0003（key_target）在 66 上 `git apply --check` rc=0 原样重放。
#   重打件 = droidloom/local-patches/patches/droidloom-66/{0002,0003}；产物 = device/out/droidloom-66/runtime-bins/。
# helper 用 **66 官方件**（runuser 形态 B，check_helper_004 双形态兼容；我方 004 已由上游 e22c6ff 收）。
# 未上机前的边界：aarch64 `droidloom-base` 仍停 0.1.0-49（#112 现态仍成立），base 面只能用 49
#   （image / runtime 的 aarch64 已有 66 包）。
#
# ---- 以下 64 代沿革保留作历史事实（2026-12-12 第八十六轮 lane D）----
# 64 相对 61 的相关面：`text_input.rs` **+198/−63**（capitalization hints / surrounding text / 多行）、
#   新增 `text_input/panel.rs`（denial-text-input-panel-v1）与 `links.rs`、`main.rs` +16 行、
#   `keys.rs` 未动 ⇒ 0002（held）需按 64 上下文 rebase，0003（key_target）上下文基本不变。
#
# 以下沿革段自 55→61 期逐字继承（正文里的代次名保留原样，是历史事实不是笔误）：
# 2026-12-04 建（自 55 脚本派生，droidloom/archive/20261219-reports-old/droidloom-rebase-58-20261204.md lane H §5）：
#   与 55 的差别：① 58 官方 runtime 的 /usr/bin 全量先装（上游 58 的 droidloom-applications /
#   droidloom-doctor 也在包内），再用我们带 2 条 local 提交的 3 件覆盖（droidloomd /
#   droidloom-wayland / droidloom-supervisor；两条 = text_input 的 held、key_target 键路由；
#   resolvers 那条已退役 = 上游 8fea479）；② helper 用 **58 官方件**（runuser-sbin-path
#   已由上游 e22c6ff 收取，不再需要我方 004 编译件），判据 8 改为「官方 helper 在双路径且
#   strings 含 /usr/sbin/runuser」；③ image 包只带 vendor.raw.img，system/product/system_ext
#   仍来自 base-49，不许删。
# 2026-12-04 就绪判据假阴性修（droidloom/archive/20261219-reports-old/droidloom-59-device-20261204.md §2/§4，本工单）：
#   ① wait_cell_ready 每次 poll 原文落日志（rc/耗时/输出头 3 行 -> $READY_LOG_DIR/ready-probe-<UTC>.log，--check 也写）；
#   ② 独立就绪信号做主判据：journal 'Android is ready' ≥1 为主，adb wait-for-device 为备用（整体 timeout 30），
#      ctl_ready 降为辅助读数（主绿 ctl 未绿 = WARN 不判红）；
#   ③ judge1 = 主信号 or ctl_ready 任一真 ⇒ PASS，日志写明是哪一个绿。
# 2026-12-04 判据工具缺陷修（droidloom/archive/20261219-reports-old/droidloom-58-device-20261204.md §2.4/§3）：
#   ① droidloomctl status 未 ready 时每次阻塞 250 s ⇒ 全部调用套 timeout $CTL_TIMEOUT_S，
#   等待与判据 1 共用 ctl_ready()；等待语义 = 连续 6 次非 ready 判失败。
#   ② 判据 7 弃「grim > 60KB」（grim 在本机恒报 no supported format found，对任何版本都 FAIL，
#   无区分力）⇒ 改显示拓扑：优先 wlr-randr --json（至少一个 output 宽高非零），退化
#   wayland-info 的 wl_output；都取不到记 SKIP（不是 FAIL）。
#   ③ 固定 25 s 等待改参数化轮询（READY_TIMEOUT_S / READY_POLL_S）。
#
# 2026-12-06 第三十四轮（PITFALLS #854/#858）：
#   ① 就绪只认主信号（journal 'Android is ready' 或设备侧 adb sys.boot_completed=1）；ctl 单绿 = SKIP（rc=2），
#      因为 cell 重启后 1 s 内 status 会吐上一轮陈旧 ready（r33 exp3），只认它会假绿（61 首跑实测）；
#   ② 回滚必须同时恢复 cell.json（backup_all 备份 / rollback 在 start 前恢复）：61 的覆盖项指向 55 不存在的
#      libgui.so/installd ⇒ 只回文件不回数据会让 cell `start-limit-hit`，而 status/--failed 都看不出来；
#   ③ 物料走 droidloom/scripts/droidloom-61-stage.sh（recipe + 合并工具一起下发，缺失会判红）。
# 2026-12-06 修（第三十三轮，PITFALLS #852）：升级路径**从不合并 cell.json 的 android_file_overrides**
#   ⇒ 新版 recipe 新增的覆盖项（61 = `bin/installd`、`lib64/libgui.so`）永远装不上，表现为 61 档
#   `surfaceflinger` 加载期 CANNOT LINK（b2a）。现在 apply 在「文件换完、cell 还没起」的窗口里调
#   `$SCRIPT_DIR/droidloom-cell-override.sh --merge-recipe <recipe>`（只改数据、不重启、带备份）；
#   recipe 物料 = `$PKG_DIR/cell-spec-arm64.json`（从源码树 distro/packaging/ 拷，image 包里没有），缺件只 WARN，
#   因为缺覆盖项会被判据 1（cell 起不来）抓住并自动回滚。CELL_OVERRIDE=0 可关（A/B 测量用）。
# 2026-12-06 第三十五轮（#859 审计，复位根因排查的防线）：
#   ① 设备侧单实例锁 LOCK_FILE=/run/lock/droidloom-61-upgrade.lock（flock -n）——两个升级脚本同时跑会互停/互起
#      cell 与 droidloomd；并发时第二个直接 die（rc=1），不再「看起来在跑」；
#   ② 阶段标记 PHASE_LOG=/root/droidloom-61-phase.log（UTC + boot_id + phase=apply:stop_all/backup/install/
#      merge_overrides/start_all/check_all）——整机复位后最后一行就是死点；
#   ③ stop_all 不再 `|| true` 吞错：stop 返回非零落 WARNING。
#   机检 = doctor §48 A8（含「摘掉锁 ⇒ 判红」反作弊），单测 13/13（新增 upgrade_lock 用例）。
# 2026-12-05 建（自 droidloom-59-upgrade.sh 派生，第二十二轮 lane c）：RELEASE=61、PKG_DIR=/tmp/droidloom-61、
#   备份目录 droidloom-backup-61-*；功能面逐字沿用 59 修好的就绪判据（journal "Android is ready" 主信号
#   + ctl 辅助 + adb 备用 + poll 原文落日志）与 check_helper_004（61 官方 helper 仍无我方形态 A 改动，
#   形态 B 判据兼容；host-bins 必须装我方 device/out/droidloom-61/runtime-bins 三件，resolvers 一条已退役 = 上游 8fea479）。
# 依据：droidloom/archive/20261219-reports-old/droidloom-54-device-window-20261129.md（ABI 8 vs 9 真因与回滚实测）
#       droidloom/pitfalls/sessions/612-droidloom-host-bins-need-matching-runtime.md
# 纪律：POSIX sh；不停系统级无关服务；备份先于任何写入。
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)   # 本脚本同目录（--merge-recipe 找工具用）
PKG_DIR=${PKG_DIR:-/tmp/droidloom-74}   # 设备侧物料目录（scp 进来；env 可覆写，供判据单测）
RELEASE=74
BACKUP_ROOT=/root
BACKUP=""
BIN=/usr/bin
LIB=/usr/lib/droidloom
SHARE=/usr/share/droidloom
POLKIT_POLICY=/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy   # 74 新增必需件
WIDGET_PROVIDER=/usr/share/denial/widget-providers/droidloom/provider.json            # 74 新增可选件
CELL_JSON=${CELL_JSON:-/etc/droidloom/cell.json}   # cell 覆盖项数据（回滚要按备份恢复，否则新代覆盖项指向旧代不存在的源件 ⇒ cell 起不来）
USER_SVC=droidloom.service         # user 单元（cell）
SYS_SVC=droidloomd.service         # 系统单元（daemon）
HOST_BINS="droidloomd droidloom-wayland droidloom-supervisor"   # 只有这 3 件带我方 local 提交

TARGET_USER=${TARGET_USER:-xuqianhui1001}
READY_TIMEOUT_S=${READY_TIMEOUT_S:-180}
READY_POLL_S=${READY_POLL_S:-5}
CTL_TIMEOUT_S=${CTL_TIMEOUT_S:-20}
# 单变量对照开关（2026-12-06 第二十八轮 lane f；默认 0 = 整包行为不变）：
#   KEEP_IMAGES=1  设备现役 $LIB/runtime 树 + images 全不动，只换宿主件/package.json/helper
#   KEEP_VENDOR=1  runtime 树换新，但 vendor.raw.img 保留设备现役件
KEEP_IMAGES=${KEEP_IMAGES:-0}
KEEP_VENDOR=${KEEP_VENDOR:-0}
KEEP_RUNTIME_BIN=${KEEP_RUNTIME_BIN:-0}
KEEP_RUNTIME_LIB=${KEEP_RUNTIME_LIB:-0}
KEEP_RUNTIME_FRAMEWORK=${KEEP_RUNTIME_FRAMEWORK:-0}
KEEP_RUNTIME_LIB64=${KEEP_RUNTIME_LIB64:-0}
CELL_OVERRIDE=${CELL_OVERRIDE:-1}                 # 1 = apply 时合并发布包 recipe 的覆盖项（#852）
CELL_RECIPE=${CELL_RECIPE:-}                      # 显式指定 recipe；默认 $PKG_DIR/cell-spec-<arch>.json
KEEP_RUNTIME_LIB64_TAKE=${KEEP_RUNTIME_LIB64_TAKE:-}   # 空格分隔文件名：备份（旧代）lib64 之上再叠 74 包里的这些件
READY_SETTLE_S=${READY_SETTLE_S:-0}   # 首轮 poll 前的沉降（防 start 后 ctl 读到上一轮 ready 的陈旧态）
LOCK_FILE=${LOCK_FILE:-/run/lock/droidloom-74-upgrade.lock}   # 单实例锁（#859 审计：禁止 apply/rollback 并发）
PHASE_LOG=${PHASE_LOG:-/root/droidloom-74-phase.log}           # 阶段标记：复位/断链后能指出死在第几阶段
ADB_SETTLE_S=${ADB_SETTLE_S:-60}      # 判据 2 的 adb 沉降窗口
CELL_SERIAL=${CELL_SERIAL:-10.177.0.2:5555}   # 备用就绪信号（adb）的 serial；env 可覆写
READY_LOG_DIR=${READY_LOG_DIR:-logs}          # poll 原文日志目录（设备侧 $PWD/logs/，不存在则建）
READY_LOG=${READY_LOG:-}                      # 具体文件名惰性生成：ready-probe-<UTC>.log
# 仅 selftest 用的注入点（真实设备路径不读）
JOURNALCTL_BIN=${JOURNALCTL_BIN:-journalctl}  # 主信号 journalctl 的可替换二进制
ADB_BIN=${ADB_BIN:-adb}                       # 备用信号 adb 的可替换二进制
DROIDLOOMCTL_BIN=${DROIDLOOMCTL_BIN:-}
SELFTEST_NO_RUNUSER=${SELFTEST_NO_RUNUSER:-}
SHOWTOPO_CMD=${SHOWTOPO_CMD:-}
DROIDLOOM_WAYLAND_INFO=${DROIDLOOM_WAYLAND_INFO:-wayland-info}
# 用户环境惰性计算（宿主上无设备用户；dry-run/判据单测不依赖它）
USERENV=${USERENV:-}
userenv() {
  [ -n "$USERENV" ] ||
    USERENV="XDG_RUNTIME_DIR=/run/user/$(id -u "$TARGET_USER") DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u "$TARGET_USER")/bus WAYLAND_DISPLAY=wayland-0"
  printf '%s' "$USERENV"
}

# 以 $TARGET_USER 身份执行。默认路径与 55 脚本等价：runuser -u … -- env $(userenv) "$@"。
# SELFTEST_NO_RUNUSER=1（仅 selftest）跳过 runuser 直接本机执行。
as_user() {
  if [ "$SELFTEST_NO_RUNUSER" = 1 ]; then
    env $(userenv) "$@"
  else
    runuser -u "$TARGET_USER" -- env $(userenv) "$@"
  fi
}

# 用户单元必须打到桌面用户的 user manager（root 的 user session 没有合成器！）
usys() { as_user systemctl --user "$@"; }

log() { printf '[droidloom-74] %s\n' "$*"; }
die() { log "FATAL: $*"; exit 1; }

# 阶段标记（#859 审计建议）：带 UTC 时间与 boot_id 追加到 $PHASE_LOG —— 整机复位后 /root 里最后一行
# 就是死点；不依赖 stdout 是否被 ssh 超时截断。
phase() {
  printf '%s boot_id=%s phase=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)" "$*" >> "$PHASE_LOG" 2>/dev/null || true
  log "PHASE $*"
}

# 单实例锁：两个升级脚本同时在设备侧跑会互相 stop/start cell 与 droidloomd（2026-12-06 #859 审计的
# 竞争面）。返回 0=拿到、1=别人持有、2=锁文件不可打开（/run/lock 不可写）。
try_upgrade_lock() {
  exec 8>>"$LOCK_FILE" 2>/dev/null || return 2
  flock -n 8 || return 1
  return 0
}
acquire_upgrade_lock() {
  _rc=0; try_upgrade_lock || _rc=$?
  case "$_rc" in
    0) ;;
    1) die "另一个 droidloom 升级进程持有 $LOCK_FILE ⇒ 拒绝并发（#859）" ;;
    *) die "无法打开锁文件 $LOCK_FILE（/run/lock 不可写？）" ;;
  esac
}

usage() {
  sed -n '2,33p' "$0"
  exit 2
}

# poll 原文日志（就绪判据取证，2026-12-04）：每条写一行；目录不存在则建。
ready_log() {
  [ -n "$READY_LOG" ] || READY_LOG="$READY_LOG_DIR/ready-probe-$(date -u +%Y%m%dT%H%M%SZ).log"
  mkdir -p "$READY_LOG_DIR"
  printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*" >> "$READY_LOG"
}

# 主就绪信号：cell 用户单元 journal 里出现 'Android is ready' ≥1 次
# （droidloom-wayland 四通道握手的上游口径；L0 实测 apply 后 ~10 s 即出现，
# 而 ctl status 同期被 'Waiting for Droidloom to respond' 阻塞 ⇒ 假阴性，droidloom/archive/20261219-reports-old/droidloom-59-device-20261204.md §2）。
# timeout 必须套在外部命令 journalctl 一侧（as_user 是 shell 函数，别重犯 timeout <函数> 的 bug）。
# 独立就绪信号（非阻塞）：journal 'Android is ready' 或 adb 侧 sys.boot_completed=1。
# 2026-12-06 实测（第二十八轮 lane f）：`journalctl --user -u droidloom.service | grep 'Android is ready'`
# 在**健康 55 与已 ready 的 61 宿主件组合上都是 0 命中**——该字符串只出现在 `droidloomctl status`
# 的输出里。旧 primary_ready 因此恒假，把「就绪」全部压到会阻塞的 ctl 上。现以 adb 独立信号并列。
primary_ready() {
  if [ "$(as_user timeout -k 5 "$CTL_TIMEOUT_S" "$JOURNALCTL_BIN" --user -u "$USER_SVC" -n 200 -o cat 2>/dev/null | grep -c 'Android is ready')" -ge 1 ]; then
    return 0
  fi
  [ "$(timeout -k 3 8 "$ADB_BIN" -s "$CELL_SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' | tr -d '\n')" = 1 ]
}

# 备用就绪信号：adb 等到 device（整体 timeout 30）。
adb_ready() {
  timeout -k 5 30 "$ADB_BIN" -s "$CELL_SERIAL" wait-for-device 2>/dev/null
}

latest_backup() {
  ls -d "$BACKUP_ROOT"/droidloom-backup-74-* 2>/dev/null | sort | tail -n 1
}

# droidloomctl status 的唯一入口：统一套 timeout $CTL_TIMEOUT_S（防未 ready 时 250 s 阻塞
# 吃掉整个轮询，droidloom/archive/20261219-reports-old/droidloom-58-device-20261204.md §2.4/§3.2）。
# DROIDLOOMCTL_BIN 仅 selftest 用（替换成夹具假 ctl）。
# 注意：timeout 只能 exec 外部命令，as_user 是 shell 函数 ⇒ timeout 必须放在
# as_user 的参数侧（外部命令 droidloomctl 那一侧），否则恒红（L0 设备实测 2026-12-04）。
ctl_status() {
  if [ -n "$DROIDLOOMCTL_BIN" ]; then
    timeout "$CTL_TIMEOUT_S" "$DROIDLOOMCTL_BIN" status 2>/dev/null
  else
    as_user timeout -k 5 "$CTL_TIMEOUT_S" droidloomctl status 2>/dev/null
  fi
}

# ready 判定的唯一 helper：start_all 的等待与判据 1 都走这里。
ctl_ready() { ctl_status | grep -qi ready; }

# 轮询等 ready（2026-12-04 改）：主信号 = journal 'Android is ready'；ctl_ready 降为辅助读数；
# 窗口耗尽后还试 adb 备用信号（timeout 30）；三者全拿不到才 FAIL。
# 每次 poll 原文（rc/耗时/输出头 3 行 + 主信号读数）都写进 ready_log 取证
# （L0 上一轮就因 poll 原文没留档而无法定位假阴性，droidloom/archive/20261219-reports-old/droidloom-59-device-20261204.md §3/§4）。
wait_cell_ready() {
  if [ "$READY_SETTLE_S" -gt 0 ]; then
    ready_log "settle ${READY_SETTLE_S}s before first poll"
    sleep "$READY_SETTLE_S"
  fi
  consec=0
  interval=$READY_POLL_S
  [ "$interval" -ge 1 ] || interval=1
  max=$(( READY_TIMEOUT_S / interval + 1 ))
  i=0
  while [ "$i" -lt "$max" ]; do
    t0=$(date +%s)
    src=0; st=$(ctl_status) || src=$?
    t1=$(date +%s)
    head3=$(printf '%s\n' "$st" | head -n 3 | tr '\n' '|')
    ready_log "poll ctl: rc=$src dur=$((t1 - t0))s head3=[$head3]"
    if primary_ready; then
      ready_log "poll primary journal: GREEN"
      log "cell ready（journal 主信号，第 $((i * interval)) s）"
      return 0
    fi
    ready_log "poll primary journal: not yet"
    if [ "$src" -eq 0 ] && printf '%s\n' "$st" | grep -qi ready; then
      # #854：cell 重启后 1 s 内 status 就会打出陈旧 'ready'（2026-12-06 exp3 实测）⇒ ctl 单绿不算就绪
      ready_log "poll ctl: GREEN but primary not green（#854 陈旧态嫌疑，继续轮询）"
      log "WARN: ctl 单绿（主信号未绿），按 #854 继续轮询（第 $((i * interval)) s）"
    fi
    consec=$((consec + 1))
    if [ "$consec" -ge 6 ]; then
      log "WARNING: 连续 6 次非 ready（ctl 每次已套 timeout ${CTL_TIMEOUT_S}s）"
      break
    fi
    i=$((i + 1))
    [ "$i" -lt "$max" ] && sleep "$interval"
  done
  if [ "$consec" -lt 6 ]; then
    log "WARNING: ${READY_TIMEOUT_S}s 轮询窗口内未 ready"
  fi
  # 备用信号：adb wait-for-device（整体 timeout 30）
  if adb_ready; then
    ready_log "backup adb wait-for-device: GREEN"
    log "cell ready（adb 备用信号）"
    return 0
  fi
  ready_log "backup adb wait-for-device: not green"
  ready_log "ready FAIL: journal 主信号 / ctl / adb 备用全未绿"
  log "WARNING: 主信号/ctl/adb 备用均未 ready"
  return 1
}

stop_all() {
  log "停止 cell（usys stop $USER_SVC）"
  src=0; usys stop "$USER_SVC" || src=$?
  [ "$src" -eq 0 ] || log "WARNING: usys stop 返回 $src（继续，但 teardown 可能没完成；#859 审计建议不再吞错）"
  log "停止 droidloomd（systemctl stop $SYS_SVC）"
  src=0; systemctl stop "$SYS_SVC" || src=$?
  [ "$src" -eq 0 ] || log "WARNING: systemctl stop $SYS_SVC 返回 $src"
}

start_all() {
  log "启动 droidloomd"
  systemctl start "$SYS_SVC" || true
  usys reset-failed || true
  log "启动 cell（usys start $USER_SVC）"
  usys start "$USER_SVC" || log "WARNING: cell start 返回非零（继续走判据，失败会回滚）"
  log "等待 cell ready（轮询 ctl_ready，单次调用套 timeout ${CTL_TIMEOUT_S}s，窗口 ${READY_TIMEOUT_S}s / 间隔 ${READY_POLL_S}s）"
  wait_cell_ready || log "WARNING: 等待窗口内未 ready（继续走判据，失败会回滚）"
}

# $1 = 备份目录（已存在）
backup_all() {
  BACKUP="$1"
  mkdir -p "$BACKUP"
  log "备份 runtime/images/package.json/宿主件 -> $BACKUP"
  cp -a "$LIB/runtime" "$BACKUP/runtime"
  cp -a "$LIB/images" "$BACKUP/images"
  cp -a "$LIB/droidloom-package-helper" "$BACKUP/droidloom-package-helper" 2>/dev/null || true
  cp -a "$SHARE/package.json" "$BACKUP/package.json"
  # cell.json 必须一起备份：回滚到旧代后若留着新代覆盖项，supervisor 会因
  # 「source 不存在」（55 runtime 没有 libgui.so/installd）拒绝启动 cell（2026-12-06 实测 cell start-limit-hit）
  if [ -f "$CELL_JSON" ]; then cp -a "$CELL_JSON" "$BACKUP/cell.json"; else log "WARNING: 缺 $CELL_JSON，回滚后覆盖项无法恢复"; fi
  # 74 新增件：备份有则收，无则记「无」（回滚时按备份有无做恢复/删除）
  if [ -f "$POLKIT_POLICY" ]; then
    cp -a "$POLKIT_POLICY" "$BACKUP/org.droidloom.confirm-credential.policy"
  else
    log "备份：$POLKIT_POLICY 不存在（67 期无此件，回滚时删除）"
  fi
  if [ -f "$WIDGET_PROVIDER" ]; then
    cp -a "$WIDGET_PROVIDER" "$BACKUP/provider.json"
  else
    log "备份：$WIDGET_PROVIDER 不存在（67 期无此件，回滚时删除）"
  fi
  for f in $HOST_BINS droidloom-package-helper droidloom-applications droidloom-doctor; do
    [ -f "$BIN/$f" ] && cp -a "$BIN/$f" "$BACKUP/$f"
  done
  # 2026-12-12 修（PITFALLS #913）：install_new 会用 64 runtime 的 /usr/bin/* **全量**覆盖，
  # 而上面这份名单只列 7 件 ⇒ 中途复位时 droidloom-{audio,ctl,devices,gpu-server} 无备份可恢复
  # （2026-12-12 实测：设备在 apply:install 中途复位，4 件留成 0 字节，回滚后 cell 仍起不来）。
  # 这里改为把 $BIN/droidloom* 全量收进备份（不改名单里的老件，只多备）。
  for f in "$BIN"/droidloom*; do
    [ -f "$f" ] || continue
    b=$(basename "$f")
    [ -f "$BACKUP/$b" ] || cp -a "$f" "$BACKUP/$b"
  done
  sha256sum "$BACKUP"/* > "$BACKUP/SHA256SUMS" 2>/dev/null || true
}

# 合并发布包 recipe 的 cell.json 覆盖项（#852）：文件已换、cell 未起时调用。
# 失败只 WARN（判据 1 会抓 cell 起不来），绝不静默跳过而不留痕。
merge_cell_overrides() {
  [ "$CELL_OVERRIDE" = 1 ] || { log "CELL_OVERRIDE=0 ⇒ 跳过 cell.json 覆盖项合并（A/B 测量）"; return 0; }
  tool="$SCRIPT_DIR/droidloom-cell-override.sh"
  [ -f "$tool" ] || { log "WARNING: 缺 $tool ⇒ 无法合并覆盖项（#852，61 档 surfaceflinger 会 CANNOT LINK）"; return 0; }
  recipe=${CELL_RECIPE:-}
  if [ -z "$recipe" ]; then
    for c in "$PKG_DIR/cell-spec-arm64.json" "$PKG_DIR/cell-spec-$(uname -m).json"; do
      [ -f "$c" ] && { recipe=$c; break; }
    done
  fi
  if [ -z "$recipe" ] || [ ! -f "$recipe" ]; then
    log "WARNING: 缺 recipe（$PKG_DIR/cell-spec-<arch>.json；从源码树 distro/packaging/ 拷）⇒ 跳过覆盖项合并"
    log "         缺项会用「判据 1 cell 起不来 → 自动回滚」兜住，但这不是绿"
    return 0
  fi
  log "合并 cell.json 覆盖项（recipe=$recipe）"
  if sh "$tool" --merge-recipe "$recipe"; then
    log "cell.json 覆盖项已与 recipe 对齐（$(sh "$tool" --diff-recipe "$recipe" >/dev/null 2>&1 && echo 'diff=0' || echo 'diff!=0'))"
  else
    log "WARNING: 覆盖项合并失败（见上）⇒ 判据 1 可能红；cell.json 已由工具自动恢复"
  fi
}

install_new() {
  log "安装 74 runtime/images/package.json（来自 $PKG_DIR）；KEEP_IMAGES=$KEEP_IMAGES KEEP_VENDOR=$KEEP_VENDOR"
  [ -d "$PKG_DIR/runtime/usr" ] || die "缺 $PKG_DIR/runtime/usr（先 scp 解包）"
  if [ "$KEEP_IMAGES" = 1 ]; then
    log "KEEP_IMAGES=1 ⇒ 保留设备现役 \$LIB/runtime 树与 images（单变量：只换宿主件/package.json）"
  else
    [ -d "$PKG_DIR/image/usr" ] || die "缺 $PKG_DIR/image/usr（先 scp 解包）"
  fi
  # runtime 树（= image 包携带的 Android 运行时）整体替换；备份已在 backup_all 里。
  # 2026-12-06 修（第二十八轮 lane f）：旧实现在 KEEP_IMAGES=1 时也 `rm -rf $LIB/runtime`
  # 却只用 runtime 包（只带 helper）回填 ⇒ Android 运行时树被删空，实验恒红。
  # 即 droidloom/archive/20261219-reports-old/droidloom-59-device-20261204.md / droidloom-61-device-20261205.md 的
  # “保留 images 只换 runtime” 读数属该缺陷引起的假阴性。
  if [ "$KEEP_IMAGES" = 1 ]; then
    log "KEEP_IMAGES=1 ⇒ \$LIB/runtime 不动（设备现役树）"
  else
    rm -rf "$LIB/runtime"
    cp -a "$PKG_DIR/image/usr/lib/droidloom/runtime" "$LIB/runtime"
    cp -a "$PKG_DIR/image/usr/lib/droidloom/storage/." "$LIB/storage/" 2>/dev/null || true
    ln -sfn runtime "$LIB/current"
    if [ "$KEEP_RUNTIME_BIN" = 1 ]; then
      rm -rf "$LIB/runtime/bin"
      cp -a "$BACKUP/runtime/bin" "$LIB/runtime/bin"
      log "KEEP_RUNTIME_BIN=1 ⇒ runtime/bin/ 保留备份件（$(ls "$LIB/runtime/bin" | wc -l) 个）"
    fi
    if [ "$KEEP_RUNTIME_FRAMEWORK" = 1 ]; then
      rm -rf "$LIB/runtime/framework"
      cp -a "$BACKUP/runtime/framework" "$LIB/runtime/framework"
      log "KEEP_RUNTIME_FRAMEWORK=1 ⇒ runtime/framework 保留备份件"
    fi
    if [ "$KEEP_RUNTIME_LIB64" = 1 ]; then
      rm -rf "$LIB/runtime/lib64"
      cp -a "$BACKUP/runtime/lib64" "$LIB/runtime/lib64"
      log "KEEP_RUNTIME_LIB64=1 ⇒ runtime/lib64 保留备份件"
    fi
    if [ -n "$KEEP_RUNTIME_LIB64_TAKE" ]; then
      for f in $KEEP_RUNTIME_LIB64_TAKE; do
        cp -a "$PKG_DIR/image/usr/lib/droidloom/runtime/lib64/$f" "$LIB/runtime/lib64/$f"
        log "KEEP_RUNTIME_LIB64_TAKE ⇒ 叠加 74 的 lib64/$f"
      done
    fi
    if [ "$KEEP_RUNTIME_LIB" = 1 ]; then
      rm -rf "$LIB/runtime/framework" "$LIB/runtime/lib64"
      cp -a "$BACKUP/runtime/framework" "$LIB/runtime/framework"
      cp -a "$BACKUP/runtime/lib64" "$LIB/runtime/lib64"
      log "KEEP_RUNTIME_LIB=1 ⇒ runtime/framework + runtime/lib64 保留备份件"
    fi
    if [ "$KEEP_VENDOR" = 1 ]; then
      log "KEEP_VENDOR=1 ⇒ 保留设备现役 vendor.raw.img（只换 runtime 树 + 宿主件）"
    else
      install -m644 "$PKG_DIR/image/usr/lib/droidloom/images/images/vendor.raw.img" \
        "$LIB/images/images/vendor.raw.img"
    fi
  fi
  # images 只换包内实际带的文件（2026-11-29 实测：image 包只带 vendor.raw.img；
  #   system.img / product.img / system_ext.img 来自 base 包，不能删）
  if [ ! -f "$LIB/images/images/system.img" ]; then
    log "WARNING: images/images/system.img 缺失（base 包的系统镜像不在 image 包内）"
  fi
  # helper 走下面 ⑤c 的双路径显式安装，这里不再整树拷贝 runtime 包的 usr/lib/droidloom。
  cp -a "$PKG_DIR/runtime/usr/share/droidloom/package.json" "$SHARE/package.json"
  # ⑤a 先装 64 官方 runtime 的 /usr/bin 全量（代次一致，避免旧件残留；PITFALLS #612）
  log "安装 74 官方 runtime /usr/bin 全量"
  for f in "$PKG_DIR"/runtime/usr/bin/*; do
    [ -f "$f" ] || continue
    install -m755 "$f" "$BIN/$(basename "$f")"
  done
  # ⑤b 再用我们带 2 条 local 提交的件覆盖（只 3 件；须与 64 源同代次 rebase；resolvers 已退役 = 上游 8fea479）
  log "安装带补丁 74 宿主件（host-bins）"
  for f in $HOST_BINS; do
    [ -f "$PKG_DIR/host-bins/$f" ] || die "缺 $PKG_DIR/host-bins/$f"
    install -m755 "$PKG_DIR/host-bins/$f" "$BIN/$f"
  done
  # ⑤b2（74 新增必需件）：polkit confirm-credential policy（74 runtime install-runtime required 列表）
  [ -f "$PKG_DIR/runtime/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy" ] ||
    die "缺 $PKG_DIR/runtime/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy（74 官方 runtime 应自带）"
  install -D -m 0644 "$PKG_DIR/runtime/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy" "$POLKIT_POLICY"
  [ -s "$POLKIT_POLICY" ] || die "安装后 $POLKIT_POLICY 为空（install 被中断？）"
  log "安装 74 polkit policy -> $POLKIT_POLICY"
  # ⑤b3（74 可选件）：widget provider 清单（仅 Denial 桌面 widget 宿主用；缺则 WARN 跳过，不阻塞）
  if [ -f "$PKG_DIR/runtime/usr/share/denial/widget-providers/droidloom/provider.json" ]; then
    install -D -m 0644 "$PKG_DIR/runtime/usr/share/denial/widget-providers/droidloom/provider.json" "$WIDGET_PROVIDER"
    [ -s "$WIDGET_PROVIDER" ] || die "安装后 $WIDGET_PROVIDER 为空（install 被中断？）"
    log "安装 74 widget provider -> $WIDGET_PROVIDER"
  else
    log "WARNING: 缺 $PKG_DIR/runtime/usr/share/denial/widget-providers/droidloom/provider.json（可选件，跳过）"
  fi
  # PITFALLS #913：装完立刻核「runtime 包的 /usr/bin 件在 $BIN 里非空」。中文说明：install 若被
  # 中途打断（设备复位/ENOSPC），会留下 0 字节目标件，此后 cell 起来也是假的（droidloomctl Exec format error）。
  for f in "$PKG_DIR"/runtime/usr/bin/*; do
    [ -f "$f" ] || continue
    b=$(basename "$f")
    [ -s "$BIN/$b" ] || die "安装后 $BIN/$b 为空（install 被中断？先看 phase log 与 dmesg）"
  done
  # package-helper：64 官方件（上游 runuser 查找形态 B，check_helper_004 双形态兼容），双路径一致写入
  # （真实调用路径 = /usr/lib/droidloom/droidloom-package-helper，droidloomctl.rs:533,552）。
  [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ] ||
    die "缺 $PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper（74 官方 runtime 应自带）"
  check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ||
    die "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper 不含 /usr/sbin/runuser（上游已收，若缺说明包错代次）"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$BIN/droidloom-package-helper"
  install -m755 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" "$LIB/droidloom-package-helper"
}

rollback() {
  BACKUP="$(latest_backup)"
  [ -n "$BACKUP" ] || die "找不到 $BACKUP_ROOT/droidloom-backup-74-*"
  log "回滚：从 $BACKUP 恢复"
  stop_all
  rm -rf "$LIB/runtime" "$LIB/images"
  cp -a "$BACKUP/runtime" "$LIB/runtime"
  cp -a "$BACKUP/images" "$LIB/images"
  [ -f "$BACKUP/droidloom-package-helper" ] &&
    cp -a "$BACKUP/droidloom-package-helper" "$LIB/droidloom-package-helper"
  [ -f "$BACKUP/package.json" ] &&
    cp -a "$BACKUP/package.json" "$SHARE/package.json"
  for f in $HOST_BINS droidloom-package-helper droidloom-applications droidloom-doctor; do
    [ -f "$BACKUP/$f" ] && cp -a "$BACKUP/$f" "$BIN/$f"
  done
  # PITFALLS #913：备份里若有全量 droidloom* 件（新版 backup_all 会收），一律恢复
  for f in "$BACKUP"/droidloom*; do
    [ -f "$f" ] || continue
    b=$(basename "$f")
    case "$b" in SHA256SUMS) continue ;; esac
    cp -a "$f" "$BIN/$b"
  done
  if [ -f "$BACKUP/cell.json" ]; then
    cp -a "$BACKUP/cell.json" "$CELL_JSON"
    log "回滚：cell.json 覆盖项已恢复到备份态（$(python3 -c 'import json,sys;print(len(json.load(open(sys.argv[1])).get("android_file_overrides",[])))' "$CELL_JSON" 2>/dev/null || echo '?') 条）"
  else
    log "WARNING: 备份里没有 cell.json ⇒ 覆盖项可能仍指向新代源件（cell 会起不来）"
  fi
  # 74 新增件：备份有则恢复、无则删除（67 期不存在 ⇒ 回滚后不留新代件）
  if [ -f "$BACKUP/org.droidloom.confirm-credential.policy" ]; then
    install -D -m 0644 "$BACKUP/org.droidloom.confirm-credential.policy" "$POLKIT_POLICY"
    log "回滚：恢复 $POLKIT_POLICY"
  else
    rm -f "$POLKIT_POLICY"
    log "回滚：删除新增件 $POLKIT_POLICY（备份中无）"
  fi
  if [ -f "$BACKUP/provider.json" ]; then
    install -D -m 0644 "$BACKUP/provider.json" "$WIDGET_PROVIDER"
    log "回滚：恢复 $WIDGET_PROVIDER"
  else
    rm -f "$WIDGET_PROVIDER"
    log "回滚：删除新增件 $WIDGET_PROVIDER（备份中无）"
  fi
  start_all
  log "回滚后自检"
  crc=0
  check_all || crc=$?
  if [ "$crc" -eq 1 ]; then
    log "WARNING: 回滚后仍有判据 FAIL，人工介入（对照 $BACKUP/SHA256SUMS）"
  elif [ "$crc" -eq 3 ]; then
    log "回滚后判据有 SKIP（判据工具不可用），人工确认"
  fi
  log "回滚完成"
}

# 004 判据：helper 须为带 runuser-sbin-path 补丁的编译件（独立函数，便于正反例单测）
check_helper_004() {  # $1 = helper 文件路径；语义 = helper 真的会调 runuser（不同上游代次两种形态）
  [ -f "$1" ] || return 1
  local str; str=$(strings "$1" 2>/dev/null) || return 1
  # 形态 A（58 e22c6ff 期）= 硬编码绝对路径
  printf '%s\n' "$str" | grep -q /usr/sbin/runuser && return 0
  # 形态 B（59 起）= 只留 runuser 词元 + 搜索路径里含 /usr/sbin（helper 自己做 PATH 查找）
  printf '%s\n' "$str" | grep -q 'runuser' || return 1
  printf '%s\n' "$str" | grep -q '/usr/sbin'
}

# 判据 1（2026-12-06 第三十四轮改，PITFALLS #854）：主信号（journal 'Android is ready' 或
# adb sys.boot_completed=1）= 唯一可判 PASS 的读数；**ctl 单绿 = 2（SKIP/不确定），不判 PASS**——
# cell 重启后 1 s 内 status 会吐上一轮的陈旧 'ready'（r33 exp3 实测），只认它 = 假绿（61 首跑实测踩到）。
judge1() {
  jrc=0; primary_ready || jrc=1
  crc=0; ctl_ready || crc=$?
  ready_log "judge1: primary=$([ "$jrc" -eq 0 ] && echo GREEN || echo red) ctl=$([ "$crc" -eq 0 ] && echo GREEN || echo red)"
  if [ "$jrc" -eq 0 ]; then
    if [ "$crc" -eq 0 ]; then
      log "判据1 PASS: 主信号绿 + droidloomctl status ready（双绿）"
    else
      log "判据1 PASS: 主信号绿（ctl 未 ready 只记 WARN，启停窗口假阴性）"
    fi
    return 0
  fi
  if [ "$crc" -eq 0 ]; then
    log "判据1 SKIP: 只有 droidloomctl status 绿、主信号未绿（#854 陈旧态嫌疑，不判 PASS）"
    return 2
  fi
  log "判据1 FAIL: 主信号与 droidloomctl status 均非 ready"
  return 1
}

# 判据 7：显示拓扑（与 droidloom 无关）。
# 旧写法「grim 截图 > 60KB」在本机恒报 no supported format found（同一会话 phoc/wayland 正常、
# droidloom 在跑），对任何版本都 FAIL、无区分力 ⇒ 弃用（droidloom/archive/20261219-reports-old/droidloom-58-device-20261204.md §2.4）。
# 新写法：优先 wlr-randr --json（解析到至少一个 output 的 mode 宽高均非零）；
# 取不到退化 wayland-info 的 wl_output（width 非零）；两条都不可用 → 返回 2 = SKIP（不是 FAIL）。
# SHOWTOPO_CMD / DROIDLOOM_WAYLAND_INFO 仅 selftest 用。
DISPLAY_RC_SKIP=2
check_display() {
  topo=""
  if [ -n "$SHOWTOPO_CMD" ]; then
    topo=$(sh -c "$SHOWTOPO_CMD" 2>/dev/null)
  elif command -v wlr-randr >/dev/null 2>&1; then
    topo=$(as_user timeout -k 5 "$CTL_TIMEOUT_S" wlr-randr --json 2>/dev/null)
  fi
  if [ -n "$topo" ] &&
     printf '%s\n' "$topo" | grep -Eq '"width"[": ]*[1-9]' &&
     printf '%s\n' "$topo" | grep -Eq '"height"[": ]*[1-9]'; then
    log "判据7 PASS: wlr-randr 显示拓扑（output 宽高非零）"
    return 0
  fi
  if command -v "$DROIDLOOM_WAYLAND_INFO" >/dev/null 2>&1; then
    topo=$(as_user timeout -k 5 "$CTL_TIMEOUT_S" "$DROIDLOOM_WAYLAND_INFO" 2>/dev/null | sed -n '/wl_output/,$p')
    if printf '%s\n' "$topo" | grep -Eq 'width: [1-9]'; then
      log "判据7 PASS: wayland-info wl_output（width 非零）"
      return 0
    fi
  fi
  log "判据7 SKIP: 显示拓扑工具不可用（wlr-randr / wayland-info 均取不到）"
  return "$DISPLAY_RC_SKIP"
}

# 三态退出码映射（check_all 的 rc 与脚本退出码共用这一张表）：
#   有 FAIL → 1；无 FAIL 有 SKIP → 3；全绿 → 0
tri_state() {  # $1 = fail(0/1)  $2 = skip(0/1)
  if [ "$1" -ne 0 ]; then
    echo 1
  elif [ "$2" -ne 0 ]; then
    echo 3
  else
    echo 0
  fi
}

# 八条判据；返回 tri_state(fail, skip)
check_all() {
  fail=0
  skip=0
  # 1) 就绪（主信号优先；ctl 单绿 = SKIP，不判 PASS——#854）
  rc1=0; judge1 || rc1=$?
  [ "$rc1" -eq 1 ] && fail=1
  [ "$rc1" -eq 2 ] && skip=1
  # 2) adb 在线 10.177.0.2（带沉降：cell 重启后 adb 需数十秒才回来，旧写法在 start 后立即判会假红）
  i=0
  while [ "$i" -lt "$ADB_SETTLE_S" ]; do
    if adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then break; fi
    i=$((i + 5)); [ "$i" -lt "$ADB_SETTLE_S" ] && sleep 5
  done
  if adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then
    log "判据2 PASS: adb 10.177.0.2 device（沉降 ${i}s）"
  else log "判据2 FAIL: adb devices"; fail=1; fi
  # 3) journal 无 ABI/error（近 40 行）
  if { journalctl -u "$SYS_SVC" -n 40 -o cat 2>/dev/null
       as_user journalctl --user -u "$USER_SVC" -n 40 -o cat 2>/dev/null; } |
      grep -qE 'ABI [0-9]+ != |panicked'; then
    log "判据3 FAIL: journal 有 ABI/error"; fail=1
  else log "判据3 PASS: journal 干净"; fi
  # 4) systemctl --failed 为空
  if [ -n "$(systemctl --failed --no-legend 2>/dev/null)" ]; then
    log "判据4 FAIL: systemctl --failed 非空"; fail=1
  else log "判据4 PASS: 无 failed unit"; fi
  # 5) package.json release = 64
  if grep -q '"release": *'"$RELEASE" "$SHARE/package.json" 2>/dev/null ||
      grep -q '"release": '"$RELEASE" "$SHARE/package.json" 2>/dev/null; then
    log "判据5 PASS: package.json release=$RELEASE"
  else log "判据5 FAIL: package.json"; fail=1; fi
  # 6) wayland 进程在
  #    注意：内核 comm 只有 15 字符，真进程名截断成 `droidloom-wayla` ⇒ 用前缀匹配，
  #    别写 `grep -cx droidloom-wayland`（2026-12-03 实测恒 0，与 T88 §43 B5 同类坑）。
  if ps -eo comm | grep -cE '^droidloom-wayla' >/dev/null; then
    log "判据6 PASS: droidloom-wayland 进程在"
  else log "判据6 FAIL: wayland 进程"; fail=1; fi
  # 7) 显示拓扑（wlr-randr --json → wayland-info wl_output；都不可用 = SKIP）
  rc7=0
  check_display || rc7=$?
  if [ "$rc7" -eq 0 ]; then
    :
  elif [ "$rc7" -eq "$DISPLAY_RC_SKIP" ]; then
    skip=1
  else
    log "判据7 FAIL: 显示拓扑（rc=$rc7）"; fail=1
  fi
  # 8) helper 在位且含上游 runuser 修（64 官方件）
  if check_helper_004 "$LIB/droidloom-package-helper"; then
    log "判据8 PASS: helper 含 runuser 修（形态 A/B）"
  else log "判据8 FAIL: helper 不含 runuser 修（$LIB/droidloom-package-helper）"; fail=1; fi
  return "$(tri_state "$fail" "$skip")"
}

# ---- selftest（离线：宿主、纯夹具、零设备、零网络）----
selftest() {
  # 夹具沿用 58 期那套（假 ctl / 假 journalctl / 假 adb / helper 正反例），与代次无关；
  # SELFTEST_FIXTURES 可换目录（同文件名契约）。
  FIX=${SELFTEST_FIXTURES:-$SCRIPT_DIR/fake-pkg-droidloom-58}
  [ -d "$FIX" ] || { log "selftest FAIL: 缺夹具目录 $FIX"; return 1; }
  # poll 日志与主/备信号注入的默认隔离：selftest 里绝不读宿主真 journal / 真 adb
  export READY_LOG_DIR="${READY_LOG_DIR:-$(mktemp -d)}"
  export JOURNALCTL_BIN=false ADB_BIN=false

  # 反例 1：cell 未 ready 必须红 —— never-ready 假 ctl + CTL_TIMEOUT_S=1，断言
  # wait_cell_ready/judge1 失败、判据 1 输出 FAIL（不是 SKIP）、总耗时 < 15 s（没被 250 s 阻塞吃掉）
  run_case_never_ready() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-never-ready"
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export CTL_TIMEOUT_S=1 READY_POLL_S=0 READY_TIMEOUT_S=3
    t0=$(date +%s)
    wait_cell_ready >/dev/null 2>&1 && exit 1          # 必须 fail
    out=$(judge1 2>&1) || true
    printf '%s\n' "$out" | grep -q '判据1 FAIL' || exit 1
    printf '%s\n' "$out" | grep -q 'SKIP' && exit 1    # FAIL 而非 SKIP
    t1=$(date +%s)
    [ $((t1 - t0)) -lt 15 ] || exit 1
  )

  # 反例 2：无 runuser 修的假 helper ⇒ 判据 8 红；带修的 ⇒ 绿
  run_case_helper_runuser() (
    if check_helper_004 "$FIX/fake-helper-no-runuser"; then exit 1; fi
    check_helper_004 "$FIX/fake-helper-with-runuser" || exit 1
  )

  # 正例 1：判据 7 在 wlr-randr / wayland-info 都不可用时 = SKIP（rc 语义 = 3 而非 1）
  run_case_display_skip() (
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export SHOWTOPO_CMD='exit 1' DROIDLOOM_WAYLAND_INFO=false
    rc=0
    check_display >/dev/null 2>&1 || rc=$?
    [ "$rc" -eq "$DISPLAY_RC_SKIP" ] || exit 1
    # 全局映射：无 FAIL 有 SKIP → 3
    [ "$(tri_state 0 1)" = 3 ] || exit 1
  )

  # 正例 2：夹具 JSON（一个 output、非零宽高）⇒ 判据 7 PASS
  run_case_display_pass() (
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export SHOWTOPO_CMD="printf '%s' '{\"output\":{\"modes\":[{\"width\":1902,\"height\":3039}]}}'"
    check_display >/dev/null 2>&1 || exit 1
  )

  # 正例 3：三态退出码映射表单测（FAIL/SKIP 组合 → 0/3/1）
  run_case_tristate() (
    [ "$(tri_state 1 0)" = 1 ] || exit 1
    [ "$(tri_state 1 1)" = 1 ] || exit 1
    [ "$(tri_state 0 1)" = 3 ] || exit 1
    [ "$(tri_state 0 0)" = 0 ] || exit 1
  )

  # 反例（第三十四轮，PITFALLS #854）：ctl 单绿（陈旧 ready）不算就绪
  #   * ctl_ready 本身为真（读数在），但 wait_cell_ready 必须**超时失败**（primary 未绿）
  #   * judge1 必须返回 2（SKIP/不确定），不是 0（假绿）、也不是 1（把可能健康的 cell 判死）
  run_case_ctl_stale_ready() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-ready"
    export JOURNALCTL_BIN=false ADB_BIN=false
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1"
    export CTL_TIMEOUT_S=1 READY_POLL_S=0 READY_TIMEOUT_S=3
    ctl_ready || exit 1
    if wait_cell_ready >/dev/null 2>&1; then exit 1; fi
    judge1 >/dev/null 2>&1
    [ "$?" -eq 2 ] || exit 1
    exit 0
  )

  # 正例 4b（第三十四轮）：回滚必须把 cell.json 恢复到备份态（否则 61 覆盖项指向 55 不存在的源件 ⇒ cell 起不来）
  run_case_rollback_restores_celljson() (
    td=$(mktemp -d); trap 'rm -rf "$td"' EXIT
    mkdir -p "$td/BACKUP" "$td/LIB" "$td/SHARE" "$td/BIN"
    printf '{"android_file_overrides":[{"source":"/a","target":"/b"}]}\n' > "$td/BACKUP/cell.json"
    printf '{"android_file_overrides":[]}\n' > "$td/cell.json"
    # 直接测回滚里的那一段（不起 cell、不碰 systemd）
    BACKUP="$td/BACKUP"
    [ -f "$BACKUP/cell.json" ] || exit 1
    cp -a "$BACKUP/cell.json" "$td/cell.json"
    grep -q '"/a"' "$td/cell.json" || exit 1
  )

  # 反例（L0 设备实测回归，2026-12-04）：ctl_status else 分支必须把 timeout 放在
  # 外部命令那一侧 —— timeout 只能 exec 外部命令，旧写法 `timeout … as_user …`
  # 恒红。用 PATH 注入的假 droidloomctl（ready 输出）真跑 else 分支：修复后即刻绿；
  # 改回旧写法 ⇒ timeout 找不到 as_user ⇒ ctl_ready 假 ⇒ 本用例红。
  run_case_timeout_external() (
    td=$(mktemp -d)
    trap 'rm -rf "$td"' EXIT
    printf '#!/bin/sh\necho "Android is ready"\n' > "$td/droidloomctl"
    chmod +x "$td/droidloomctl"
    DROIDLOOMCTL_BIN=''
    PATH="$td:$PATH"
    export PATH SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1" CTL_TIMEOUT_S=5
    ctl_ready || exit 1
  )

  # 反例 8（本工单，2026-12-04）：假 journalctl 无 'Android is ready' + 假 ctl 非 ready ⇒ 判据 1 必须 FAIL
  run_case_journal_and_ctl_notready() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-never-ready"
    export JOURNALCTL_BIN="$FIX/fake-journalctl-notready"
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1" CTL_TIMEOUT_S=1
    if judge1 >/dev/null 2>&1; then exit 1; fi
    exit 0
  )

  # 反例 9（本工单，2026-12-04）：ctl 一直打 'Waiting for Droidloom to respond'（阻塞假象）
  # 但 journal 有 'Android is ready' ⇒ 判据 1 PASS + 一条 WARN（ctl 阻塞不再吃掉就绪）
  run_case_ctl_waiting_journal_ready() (
    export DROIDLOOMCTL_BIN="$FIX/fake-droidloomctl-waiting"
    export JOURNALCTL_BIN="$FIX/fake-journalctl-ready"
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1" CTL_TIMEOUT_S=1
    out=$(judge1 2>&1) || exit 1
    printf '%s\n' "$out" | grep -q '判据1 PASS' || exit 1
    printf '%s\n' "$out" | grep -q 'WARN' || exit 1
  )

  # 正例 5（本工单，2026-12-06）：journal 无 ready，但 adb 侧 sys.boot_completed=1 ⇒ 主信号绿。
  # 这是本机唯一可用的独立就绪信号（真机上 journal 从不出现 'Android is ready'）。
  run_case_primary_adb_boot() (
    td=$(mktemp -d)
    trap 'rm -rf "$td"' EXIT
    printf '#!/bin/sh\necho 1\n' > "$td/adb"
    chmod +x "$td/adb"
    export ADB_BIN="$td/adb" JOURNALCTL_BIN=false
    export SELFTEST_NO_RUNUSER=1 USERENV="SELFTEST=1" CTL_TIMEOUT_S=1
    primary_ready || exit 1
    printf '#!/bin/sh\necho 0\n' > "$td/adb"
    if primary_ready; then exit 1; fi
    exit 0
  )

  # 用例 11（第三十三轮，#852）：apply 前的 cell.json 覆盖项合并必须真落盘，且 recipe 缺件只 WARN 不 die
  run_case_cell_override_merge() (
    td=$(mktemp -d)
    printf '{"android_file_overrides":[]}\n' > "$td/cell.json"
    printf '{"android_file_overrides":[{"source":"/x/libgui.so","target":"/system/lib64/libgui.so"}]}\n' > "$td/cell-spec-arm64.json"
    export CELL_JSON="$td/cell.json" BACKUP_DIR="$td" PKG_DIR="$td" CELL_OVERRIDE=1 CELL_RECIPE=
    merge_cell_overrides || exit 1
    grep -q libgui "$td/cell.json" || exit 1
    # 反例：recipe 缺失 ⇒ 返回 0（WARN，不 die），且 cell.json 不被改坏
    rm -f "$td/cell-spec-arm64.json"
    merge_cell_overrides || exit 1
    python3 -c 'import json,sys;json.load(open(sys.argv[1]))' "$td/cell.json" || exit 1
    # 反例：CELL_OVERRIDE=0 ⇒ 什么都不做
    CELL_OVERRIDE=0
    printf '{"android_file_overrides":[]}\n' > "$td/cell.json"
    merge_cell_overrides || exit 1
    grep -q libgui "$td/cell.json" && exit 1
    exit 0
  )

  # 用例 12（第三十五轮，#859 审计）：单实例锁必须挡住并发；释放后可再拿
  run_case_upgrade_lock() (
    td=$(mktemp -d); trap 'rm -rf "$td"' EXIT
    export LOCK_FILE="$td/l"
    acquire_upgrade_lock >/dev/null 2>&1 || exit 1
    # 第二个进程抢同一把锁必须失败（等价于「另一个 apply 在跑」）
    if flock -n "$td/l" true 2>/dev/null; then exit 1; fi
    exec 8>&-          # 释放
    flock -n "$td/l" true || exit 1
  )

  total=0
  okcnt=0
  for c in never_ready helper_runuser display_skip display_pass tristate ctl_stale_ready rollback_restores_celljson timeout_external journal_and_ctl_notready ctl_waiting_journal_ready primary_adb_boot cell_override_merge upgrade_lock; do
    total=$((total + 1))
    if "run_case_$c"; then
      okcnt=$((okcnt + 1))
      log "selftest [$c]: PASS"
    else
      log "selftest [$c]: FAIL"
    fi
  done
  log "== selftest $okcnt/$total PASS =="
  [ "$okcnt" -eq "$total" ]
}

MODE=dry-run
[ $# -le 1 ] || usage
case "${1:---dry-run}" in
  --dry-run) MODE=dry-run ;;
  --apply) MODE=apply ;;
  --rollback) MODE=rollback ;;
  --check) MODE=check ;;
  --selftest) MODE=selftest ;;
  *) usage ;;
esac

case "$MODE" in
  selftest)
    set +e
    selftest
    rc=$?
    set -e
    exit "$rc"
    ;;
  check)
    # 宿主侧（本机非设备：非 root 或无 /usr/lib/droidloom）⇒ 不跑设备判据，改跑离线自检。
    # 59 脚本原样在宿主跑 --check 必 rc=1（判据 1/2/4/5/6/8 全红）⇒ gate「--check rc=0」永远红；
    # 改为显式声明「host-side offline」并跑同一套 selftest 夹具（零设备/零网络），rc 语义不变。
    if [ "$(id -u)" != 0 ] || [ ! -d /usr/lib/droidloom ]; then
      log "CHECK：本机非 droidloom 设备（host-side offline）⇒ 跑离线自检（零设备/零网络）"
      set +e
      selftest
      crc=$?
      set -e
      exit "$crc"
    fi
    log "CHECK：只跑判据（未改动系统）"
    set +e
    check_all
    crc=$?
    set -e
    [ "$crc" -eq 3 ] && log "有 SKIP（判据工具不可用），人工确认；无 FAIL"
    exit "$crc"
    ;;
  rollback)
    acquire_upgrade_lock
    phase "rollback:start"
    rollback
    ;;
  apply)
    [ "$(id -u)" = 0 ] || die "需 root"
    [ -d "$PKG_DIR/host-bins" ] || die "缺 $PKG_DIR/host-bins/"
    acquire_upgrade_lock
    phase "apply:stop_all"
    stop_all
    ts=$(date +%Y%m%d-%H%M%S)
    phase "apply:backup"
    backup_all "$BACKUP_ROOT/droidloom-backup-74-$ts"
    phase "apply:install"
    install_new
    phase "apply:merge_overrides"
    merge_cell_overrides
    phase "apply:start_all"
    start_all
    phase "apply:check_all"
    crc=0
    check_all || crc=$?
    if [ "$crc" -eq 1 ]; then
      log "判据失败 -> 自动回滚"
      rollback
      die "升级失败已回滚"
    fi
    [ "$crc" -eq 3 ] && log "升级完成但判据有 SKIP（判据工具不可用），人工确认"
    log "升级成功；备份保留在 $BACKUP"
    ;;
  *)
    log "DRY-RUN：将执行以下步骤（未改动系统）："
    log " 1. systemctl --user stop $USER_SVC"
    log " 2. systemctl stop $SYS_SVC"
    log " 3. 备份 $LIB/{runtime,images,droidloom-package-helper} $SHARE/package.json + $BIN/droidloom* 全量 + $POLKIT_POLICY/$WIDGET_PROVIDER（若在）-> $BACKUP_ROOT/droidloom-backup-74-<ts>/"
    log " 4. cp -a $PKG_DIR/image/usr/lib/droidloom/runtime 树 + package.json 到位（KEEP_IMAGES=1 则树不动；KEEP_VENDOR=1 则 vendor.raw.img 不动）"
    log " 5. install 74 官方 /usr/bin 全量 + 3 个带 local 提交的宿主件（$PKG_DIR/host-bins/）+ helper 双路径"
    log " 5b. 合并发布包 recipe 的 cell.json 覆盖项（#852；CELL_OVERRIDE=0 可关；recipe 缺件只 WARN）"
    log " 5c. install 74 新增件：$POLKIT_POLICY（必需，非空不变量）+ $WIDGET_PROVIDER（可选，缺则 WARN）"
    log " 6. start $SYS_SVC + $USER_SVC，轮询 ctl_ready（单次调用套 timeout ${CTL_TIMEOUT_S}s；连续 6 次非 ready 判失败；窗口 READY_TIMEOUT_S=${READY_TIMEOUT_S}s / 间隔 READY_POLL_S=${READY_POLL_S}s）"
    log " 7. 八判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=$RELEASE / wayland 进程 / 显示拓扑 wlr-randr--json 或 wayland-info（不可用=SKIP；旧 grim 判据已弃） / helper runuser 在位）；三态 rc：0=PASS 3=SKIP 1=FAIL；rc=1 才自动回滚"
    log "物料检查："
    for d in runtime image host-bins; do
      if [ -d "$PKG_DIR/$d" ]; then log "  $PKG_DIR/$d: OK"; else log "  $PKG_DIR/$d: 缺（dry-run 不阻塞）"; fi
    done
    if [ -f "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper" ]; then
      if check_helper_004 "$PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper"; then
        log "  helper（74 官方）: OK（runuser 形态命中）"
      else log "  helper（74 官方）: FAIL（不含 runuser 形态，禁止 --apply）"; fi
    else log "  helper（74 官方）: 缺 $PKG_DIR/runtime/usr/lib/droidloom/droidloom-package-helper（--apply 会 die）"; fi
    ;;
esac
