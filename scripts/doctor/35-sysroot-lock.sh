#!/bin/bash
# 35-sysroot-lock.sh — §35 sysroot lock 一致门（T47：pkgs ↔ lock ↔ sysroot 三方对账）。
#
# 立此节的原因（2026-11-29，lane C / 工具门禁债）：T47 落地后（archive/20261219-reports-old/sysroot-t47-zeroroot-20261128.md）
#   依赖真源拆成两层 —— `rootfs/sysroot-trixie.pkgs`（72 项，表达「要什么」）与
#   `rootfs/sysroot-trixie.lock`（600 条 pkg=version，闭包+版本真源），但 lock 只靠
#   `scripts/sysroot-add.sh --check` 手跑保护，没有任何 doctor 门 ⇒ 手改/漂移/半途写入都会静默假绿。
#   本门的判定语义、反作弊三连实测与首战果（arch:all 漏锁）见 archive/20261219-reports-old/t47-sysroot-lock-gate-20261129.md。
# 判定（纯文本可判的直接判，需要 sysroot 证据的缺 sysroot 就诚实 SKIP，不当 PASS 也不误报）：
#   a) pkgs 每一项在 lock 里都有 `pkg=version` 行 —— 缺失 = FAIL（文本即可定案）；
#   b) lock 每行能由 pkgs 或依赖闭包解释：闭包离线不可算（apt -s 要联网取索引），唯一离线可得
#      的闭包证据 = <sysroot>/debs/*.deb 文件名（write_lock 与之 1:1 生成）。因此：
#        · 有 debs：lock 里不在清单也不在 debs 的行 = FAIL（死条目/手改残留）；debs 里不在
#          lock 的 = FAIL（lock 半途失效）；
#        · 无 debs：不在清单的行只 WARN —— 不判 FAIL 的理由：600 条里 528 条本是依赖闭包成员、
#          本来就不在 72 项清单里，按「不在清单」判 FAIL 会恒红（误报）；不判 ok 的理由：可能
#          是手改残留的死条目，静默放行就是假绿。WARN 进收尾轮逐条核对（AGENT-OPS §5）。
#   c) 行格式 `<pkg>=<version>`（Debian 包名字符集）、0 重复、按 glibc UTF-8 语序排序
#      （write_lock 由 bash glob `*_arm64.deb` 生成 ⇒ 排序 = 生成时 locale 的 collation；
#      实测 zh_CN/en_US.UTF-8 过、C 不过 —— 本文件 lock 即此序，故按「任一 UTF-8 collation
#      干净」判，候选序 = 当前 locale → en_US → zh_CN）；
#   d) sysroot 存在时抽检关键 .pc（Version 字段 ↔ lock 版本前缀匹配）+ 关键 .so 在位；
#      sysroot 不存在 = WARN SKIP（本仓库 worktree / 干净 clone 就没有 out/sysroot-trixie-arm64，
#      判 FAIL 会让全量 doctor 在没有 sysroot 的机器上恒红）。
#   追加（非破坏）：sysroot 目录属主 ≠ 当前 uid 时 WARN + 一句提示，**不 chown**
#      （out/sysroot-trixie-arm64 历史上是 root 属主，见 T47 报告 §4）。
# 自检口径（与 §28/§29/§34 一致）：每次运行都先跑内置 --selftest（mktemp 夹具，不联网、不
#   sudo、不碰真文件）：一致 ⇒ rc0；改版本 / 删一行 / 加不存在包 三种作弊 ⇒ 各自 FAIL 并点名。
#   反作弊若被删/被短路（夹具没变红）本门直接 FAIL —— 门自己绿了也不算数。
# 耗时：纯文本 ~0.05 s；有 sysroot 时多一遍 debs 目录扫描 + 若干 .pc 读取，仍 <1 s ⇒ ALL+FAST 都安全。
# 环境变量：SYSROOT=<dir>（默认 $ROOT/out/sysroot-trixie-arm64，与 sysroot-add.sh 同名同义）；
#   LOCK=<file>（默认 $ROOT/rootfs/sysroot-trixie.lock）。反作弊自测一律用临时副本，真文件只读。
. "$(dirname "$0")/_lib.sh"

section '35. sysroot lock 一致门（pkgs ↔ lock ↔ sysroot/debs，T47）'

PKGS_F="$ROOT/rootfs/sysroot-trixie.pkgs"
LOCK_F="${LOCK:-$ROOT/rootfs/sysroot-trixie.lock}"
SYSROOT_D="${SYSROOT:-$ROOT/out/sysroot-trixie-arm64}"

# ---------- 核心 checker（被真检查与自测共用；FAIL 行照打，返回 rc） ----------
# run_check <pkgs> <lock> <sysroot|''>   —— sysroot 传 '' = 按「无 sysroot」语义（b 走 WARN）
run_check() {
  local pkgs_f="$1" lock_f="$2" sysroot_d="$3"
  local rc=0 n=0 miss=0 badfmt=0 dup=0 lock_total=0 extra_fail=0 extra_warn=0
  [ -f "$pkgs_f" ] || { bad "缺清单：$pkgs_f"; return 1; }
  [ -f "$lock_f" ] || { bad "缺 lock：$lock_f（跑 bash scripts/sysroot-add.sh --lock-only 生成）"; return 1; }

  # ---- c) 逐行：格式 / 重复；顺带建 name→ver 表与文件序 ----
  local -A LOCK=()
  local -a ORDER=()
  local line ln=0 name ver
  while IFS= read -r line; do
    ln=$((ln + 1))
    case "$line" in ''|'#'*) continue ;; esac
    if [[ "$line" =~ ^([a-z0-9][a-z0-9+.-]*)=([^[:space:]=]+)$ ]]; then
      name=${BASH_REMATCH[1]} ver=${BASH_REMATCH[2]}
      if [ -n "${LOCK[$name]+x}" ]; then
        bad "lock 第 $ln 行重复条目：$name（已有 ${LOCK[$name]}，本行 $ver）"
        dup=$((dup + 1)); rc=1
      else
        LOCK[$name]=$ver; ORDER+=("$name")
      fi
    else
      bad "lock 第 $ln 行格式不合法（应为 <pkg>=<version>）：$line"
      badfmt=$((badfmt + 1)); rc=1
    fi
  done < "$lock_f"
  lock_total=${#ORDER[@]}

  # ---- c) 排序：glibc UTF-8 collation（write_lock 的 glob 序），候选 = 当前 locale → en_US → zh_CN ----
  local blob cur conv="" loc
  blob=$(printf '%s\n' "${ORDER[@]}")
  cur=${LC_ALL:-${LC_COLLATE:-${LANG%%.*}}}
  for loc in "$cur" en_US.UTF-8 zh_CN.UTF-8; do
    case "$loc" in ''|C|C.UTF-8|POSIX|posix) continue ;; esac
    if printf '%s' "$blob" | LC_ALL="$loc" sort -c 2>/dev/null; then conv="$loc"; break; fi
  done
  if [ -n "$conv" ]; then
    ok "lock 排序：$lock_total 条按 glibc UTF-8 语序干净（判定 collation = $conv）、重复 $dup、坏格式 $badfmt"
  else
    local firstbad
    firstbad=$(printf '%s' "$blob" | paste -d' ' - <(printf '%s' "$blob") | awk '$1 != $3 {print "sorted[" NR "]=" $1 " 但文件序[" NR "]=" $3; exit}')
    bad "lock 未按 UTF-8 语序排序（write_lock 的 glob 序；当前 locale=${cur:-C}）—— $firstbad；只可整文件重生成（--lock-only），勿手插行"
    rc=1
  fi

  # ---- a) pkgs → lock 覆盖（文本即可定案，缺 = FAIL） ----
  local -A PKGS_SET=()
  local p
  while IFS= read -r p; do
    [ -n "$p" ] && PKGS_SET[$p]=1
  done < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' -e '^[[:space:]]*#@group' "$pkgs_f" | tr -d '[:space:]')
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    n=$((n + 1))
    if [ -z "${LOCK[$p]+x}" ]; then
      bad "清单项缺 lock 行：$p（rootfs/sysroot-trixie.pkgs 有、rootfs/sysroot-trixie.lock 无）"
      miss=$((miss + 1)); rc=1
    fi
  done < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' -e '^[[:space:]]*#@group' "$pkgs_f" | sed 's/[[:space:]]//g')
  ok "清单↔lock 覆盖：$n/${n} 项全覆盖，缺失 $miss"

  # ---- b) lock → 清单/闭包 ----
  local debf b dn dv dv_arch nv
  local debs_n=0 debs_incomplete=0
  if [ -n "$sysroot_d" ] && [ -d "$sysroot_d/debs" ]; then
    local -A DEBS=()
    for debf in "$sysroot_d"/debs/*.deb; do
      [ -e "$debf" ] || continue
      b=${debf##*/}
      case "$b" in *_arm64.deb|*_all.deb) ;; *) continue ;; esac
      b=${b%.deb}; dv_arch=${b##*_}; nv=${b%_*}; dv=${nv##*_}; dn=${nv%_*}
      DEBS[$dn]=$dv
      if [ -z "${LOCK[$dn]+x}" ]; then
        bad "sysroot/debs 有而 lock 无：$dn=$dv（lock 半途失效 —— 重跑 bash scripts/sysroot-add.sh --lock-only）"
        rc=1
      elif [ "${LOCK[$dn]}" != "$dv" ]; then
        bad "sysroot/debs 与 lock 版本不一致：$dn debs=$dv lock=${LOCK[$dn]}"
        rc=1
      fi
    done
    # debs 只是「闭包曾经完整下载」的缓存，会被清理/半途删（本仓库 2026-11-29 实测只剩 25/662 件）。
    # deb 缓存 ≪ lock 条数时无法反证「死条目」：缺件可能只是缓存不全 ⇒ 只判 WARN，不判 FAIL（防恒红误报）；
    # 反向（debs 有而 lock 无/版本不一致）仍判 FAIL，因为那是 lock 真的半途失效。
    debs_n=${#DEBS[@]}
    if [ "$debs_n" -lt $(( lock_total * 9 / 10 )) ]; then
      debs_incomplete=1
    fi
    for name in "${ORDER[@]}"; do
      if [ -z "${DEBS[$name]+x}" ] && [ -z "${PKGS_SET[$name]+x}" ]; then
        if [ "$debs_incomplete" = 1 ]; then
          extra_warn=$((extra_warn + 1))
        else
          bad "lock 死条目（不在清单、debs 里也没件）：$name=${LOCK[$name]}"
          extra_fail=$((extra_fail + 1)); rc=1
        fi
      fi
    done
    if [ "$debs_incomplete" = 1 ]; then
      warnf "debs 缓存不完整（$debs_n 件 ≪ lock $lock_total 条）⇒ 闭包/死条目核验降级：$extra_warn 条 lock 行不在清单也无 deb 件，无法区分『缓存被清理』与『死条目』，不判 FAIL 也不判 ok（要核就补 debs 后重跑）"
    else
      ok "lock ↔ debs：lock $lock_total 条 ↔ debs $debs_n 件，死条目 $extra_fail"
    fi
  else
    for name in "${ORDER[@]}"; do
      [ -n "${PKGS_SET[$name]+x}" ] || extra_warn=$((extra_warn + 1))
    done
    if [ "$extra_warn" -gt 0 ]; then
      warnf "lock 有 $extra_warn 条不在清单（依赖闭包成员属正常，但无 sysroot/debs 可核，离线无法排除死条目 —— 不判 FAIL 防恒红误报，不判 ok 防假绿；有 sysroot 的机器上跑全量 doctor 即可核掉）"
    else
      ok "lock 不在清单的行：0"
    fi
  fi

  # ---- d) sysroot 抽检（.pc 版本前缀 ↔ lock + 关键 .so 在位）+ 属主非破坏检测 ----
  if [ -n "$sysroot_d" ] && [ -d "$sysroot_d/usr/lib/aarch64-linux-gnu" ]; then
    local pcdir="$sysroot_d/usr/lib/aarch64-linux-gnu/pkgconfig"
    local pcv lv hit=0 skip=0 badpc=0 pair pcfile
    for pair in glib-2.0:libglib2.0-dev gio-2.0:libgio-2.0-dev json-glib-1.0:libjson-glib-dev \
                wayland-client:libwayland-dev wlroots-0.18:libwlroots-0.18-dev libinput:libinput-dev \
                xkbcommon:libxkbcommon-dev gtk+-3.0:libgtk-3-dev libhandy-1:libhandy-1-dev \
                libpipewire-0.3:libpipewire-0.3-dev gbm:libgbm-dev; do
      pcfile=${pair%%:*}; name=${pair#*:}
      [ -n "${LOCK[$name]+x}" ] || { skip=$((skip + 1)); continue; }   # lock 没这个包（清单裁了）就别硬判
      if [ -f "$pcdir/$pcfile.pc" ] || [ -f "$sysroot_d/usr/share/pkgconfig/$pcfile.pc" ]; then
        pcv=$(sed -n 's/^Version:[[:space:]]*//p' "$pcdir/$pcfile.pc" "$sysroot_d/usr/share/pkgconfig/$pcfile.pc" 2>/dev/null | head -1)
        lv=${LOCK[$name]}
        case "$lv" in
          # deb 版本 = 上游基版（.pc 的 Version）+ 可选 +ds/+dfsg 重打包标记 + -修订号
          "$pcv"|"$pcv"-*|"$pcv"+*) hit=$((hit + 1)) ;;
          *) bad ".pc ↔ lock 版本对不上：$pcfile.pc=$pcv 但 lock ${name}=$lv"; badpc=$((badpc + 1)); rc=1 ;;
        esac
      else
        warnf ".pc 抽检缺件：$pcfile.pc 不在 sysroot（应属 ${name}）"
      fi
    done
    ok ".pc 抽检 ↔ lock：$hit 条版本一致，跳过 $skip（lock 无该包），不符 $badpc"
    local so badso=0
    for so in libglib-2.0.so.0 libwlroots-0.18.so libwayland-client.so.0 libinput.so.10; do
      [ -e "$sysroot_d/usr/lib/aarch64-linux-gnu/$so" ] || { bad "关键库缺件：usr/lib/aarch64-linux-gnu/$so"; badso=$((badso + 1)); rc=1; }
    done
    [ "$badso" -eq 0 ] && ok "关键库抽检：4/4 在位"
  elif [ -d "$sysroot_d" ]; then
    warnf "SKIP：sysroot $sysroot_d 存在但无 usr/lib/aarch64-linux-gnu（半建状态？）—— .pc/.so 抽检未核，不当 PASS"
  else
    warnf "SKIP：sysroot $sysroot_d 不存在（worktree/干净 clone 正常）—— b) 闭包核验与 d) 抽检未核，不当 PASS；上机态在主仓跑全量即核"
  fi

  # 属主非破坏检测：只报不改
  if [ -n "$sysroot_d" ] && [ -d "$sysroot_d" ]; then
    local ou
    ou=$(stat -c %u "$sysroot_d" 2>/dev/null || echo "?")
    if [ "$ou" != "$(id -u)" ]; then
      warnf "sysroot 属主 uid=$ou ≠ 当前 uid=$(id -u)（历史 chroot 产物，写不进去）→ 需用户执行一次 sudo chown -R $(id -un) '$sysroot_d' 或 rm -rf 后重建（本门不代改）"
    else
      ok "sysroot 属主 = 当前用户（uid=$ou）"
    fi
  fi

  return $rc
}

# ---------- 内置自检（反作弊夹具；每次运行都跑，不联网不 sudo 不碰真文件） ----------
# 返回 0 = 夹具四连（一致绿 + 三种作弊各自 FAIL 并点名）全符合预期
selftest() {
  local T; T=$(mktemp -d "${TMPDIR:-/tmp}/sysroot-lock-selftest.XXXXXX") || return 2
  trap 'rm -rf "$T"' RETURN
  mkdir -p "$T/sys/debs" "$T/sys/usr/lib/aarch64-linux-gnu/pkgconfig"
  # 夹具：清单 3 项 + 1 个纯依赖闭包成员（libdep0 不在清单，靠 debs 证据解释）
  cat > "$T/pkgs" <<'EOF'
#@group base
libc1
liba-dev
libb-dev
EOF
  : > "$T/sys/debs/libc1_2.36-1_arm64.deb"
  : > "$T/sys/debs/liba-dev_1.0-1_arm64.deb"
  : > "$T/sys/debs/libb-dev_2.0-1_arm64.deb"
  : > "$T/sys/debs/libdep0_0.9-1_arm64.deb"
  printf 'liba-dev=1.0-1\nlibb-dev=2.0-1\nlibc1=2.36-1\nlibdep0=0.9-1\n' > "$T/lock"
  printf 'Version: 1.0\n' > "$T/sys/usr/lib/aarch64-linux-gnu/pkgconfig/a.pc"
  : > "$T/sys/usr/lib/aarch64-linux-gnu/libglib-2.0.so.0"
  : > "$T/sys/usr/lib/aarch64-linux-gnu/libwlroots-0.18.so"
  : > "$T/sys/usr/lib/aarch64-linux-gnu/libwayland-client.so.0"
  : > "$T/sys/usr/lib/aarch64-linux-gnu/libinput.so.10"
  ln -sfn a.pc "$T/sys/usr/lib/aarch64-linux-gnu/pkgconfig/liba-dev.pc" 2>/dev/null || cp "$T/sys/usr/lib/aarch64-linux-gnu/pkgconfig/a.pc" "$T/sys/usr/lib/aarch64-linux-gnu/pkgconfig/liba-dev.pc"

  local out rc
  # 正例：一致 ⇒ 必须无 FAIL
  out=$(run_check "$T/pkgs" "$T/lock" "$T/sys" 2>&1); rc=$?
  if [ "$rc" -ne 0 ] || printf '%s' "$out" | grep -q '\[FAIL\]'; then
    bad "SELFTEST 正例误报：一致夹具被判红 → $(printf '%s' "$out" | grep '\[FAIL\]' | head -3 | tr '\n' ' ')"
    return 1
  fi
  # 反作弊 1：改版本号 ⇒ FAIL 且点名
  sed 's/^liba-dev=1.0-1$/liba-dev=9.9.9/' "$T/lock" > "$T/lock.v"
  out=$(run_check "$T/pkgs" "$T/lock.v" "$T/sys" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '\[FAIL\].*liba-dev'; then
    bad "SELFTEST 反作弊1失效：lock 版本被改（liba-dev 1.0-1→9.9.9）没点名 FAIL"; return 1
  fi
  # 反作弊 2：删一行（清单成员）⇒ FAIL 且点名
  grep -v '^libc1=' "$T/lock" > "$T/lock.d"
  out=$(run_check "$T/pkgs" "$T/lock.d" "$T/sys" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '\[FAIL\].*libc1'; then
    bad "SELFTEST 反作弊2失效：lock 删掉 libc1 行没点名 FAIL"; return 1
  fi
  # 反作弊 3：加一行不存在的包 ⇒ FAIL 且点名（有 debs 证据 = 死条目）
  { cat "$T/lock"; echo 'nosuchpkg=1.0'; } > "$T/lock.a"
  out=$(run_check "$T/pkgs" "$T/lock.a" "$T/sys" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '\[FAIL\].*nosuchpkg'; then
    bad "SELFTEST 反作弊3失效：lock 加 nosuchpkg=1.0 没点名 FAIL"; return 1
  fi
  return 0
}

# ---------- 装配 ----------
case "${1:-}" in
  --selftest) section '35. sysroot lock 门 · 自检（--selftest，只碰 mktemp 夹具）' ;;
esac

if selftest; then
  ok "自检通过：一致夹具绿 + 反作弊三连（改版本/删行/加不存在包）各自 FAIL 并点名"
else
  _st_rc=$?
  [ "$_st_rc" = 2 ] && bad "自检无法建 mktemp 夹具（判据未核，不当 PASS）"
  exit 1
fi

[ "${1:-}" = '--selftest' ] && exit 0

run_check "$PKGS_F" "$LOCK_F" "$SYSROOT_D"
exit $?
