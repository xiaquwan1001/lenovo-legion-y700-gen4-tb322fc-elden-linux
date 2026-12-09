#!/bin/bash
# apply.sh — ath12k-rescan.service 修法安装/回滚工具（r68 lane b，2026-12-09）
#
# 修法 = 去掉 After=multi-user.target → After=systemd-udevd.service + ExecStartPre=/bin/sleep 20。
# 落件形态（实证修正，见同目录 ath12k-rescan-unit-README.md §1）：
#   systemd 依赖列表（After=）**不能经 drop-in 重置**（空赋值只重置 drop-in 自身贡献的条目，
#   主 unit 文件里的条目原样保留；2026-12-09 设备 systemd 262 实证）⇒
#   「去掉 After=multi-user.target」必须整件替换主 unit 文件（ath12k-rescan.service）。
#   10-order.conf（drop-in，只加 ExecStartPre）保留给「主 unit 已是修正版、只补 ExecStartPre」
#   的场景；**整件与 drop-in 勿同时安装**（ExecStartPre 会出现两次 = sleep 40），本脚本会拦。
#
# 边界（r68 派工单硬约束）：本脚本 **不调用任何 ssh/fastboot/设备持久写**；
# 只操作调用方显式给出的目标根目录（rootfs staging / 挂载点）。
#
# 用法：
#   ./apply.sh                          # dry-run（默认）：只打印将发生什么，不动任何文件
#   ./apply.sh --apply <TARGET_ROOT>    # 备份 + 安装到 <TARGET_ROOT>（unit 整件 + 回滚清单）
#   ./apply.sh --rollback <TARGET_ROOT> # 按 --apply 留下的备份恢复原 unit + 删 drop-in 目录
#
# 回滚判据（README 同款）：
#   ① <TARGET_ROOT>/etc/systemd/system/ath12k-rescan.service.d/ 为空（或不存在）；
#   ② 主 unit 文件 sha256 = 备份 MANIFEST.sha256 里 ath12k-rescan.service.orig 的值；
#   ③ 在以该根启动的系统上 `systemctl cat ath12k-rescan.service` 不再显示修正内容。
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
UNIT_NEW="$HERE/ath12k-rescan.service"
DROPIN="$HERE/10-order.conf"
UNIT_REL=etc/systemd/system/ath12k-rescan.service
DROPIN_DIR_REL=etc/systemd/system/ath12k-rescan.service.d

mode=dry; root=
case "${1:-}" in
  "") mode=dry ;;
  --apply) mode=apply; root=${2:-} ;;
  --rollback) mode=rollback; root=${2:-} ;;
  -h|--help) sed -n '2,32p' "$0"; exit 0 ;;
  *) echo "未知参数：$1（--help 看用法）" >&2; exit 2 ;;
esac

[ -f "$UNIT_NEW" ] || { echo "缺 $UNIT_NEW" >&2; exit 2; }

if [ -z "$root" ]; then
  if [ "$mode" = dry ]; then
    echo "[dry-run] 无 TARGET_ROOT，打印计划模板（给出 staging 根后可打印具体路径）："
    echo "  --apply 将："
    echo "    mkdir -p <TARGET>/root/ath12k-rescan-dropin-backup"
    echo "    cp -a <TARGET>/etc/systemd/system/ath12k-rescan.service -> …/ath12k-rescan.service.orig（原件备份）"
    echo "    cp $(basename "$UNIT_NEW") -> <TARGET>/etc/systemd/system/ath12k-rescan.service（整件替换：After=/ExecStartPre 修法）"
    echo "    sha256 清单 -> …/MANIFEST.sha256；不装 10-order.conf drop-in（叠加 = sleep 40）"
    echo "  --rollback 将：恢复备份原 unit + 清空/删除 etc/systemd/system/ath12k-rescan.service.d + sha256 判据自检"
    echo "（真执行 = ./apply.sh --apply <TARGET_ROOT>）"
    exit 0
  fi
  echo "用法错误：$mode 需要显式 <TARGET_ROOT>（本脚本不碰真机、不用 ssh/fastboot）" >&2
  exit 2
fi
case "$root" in
  /|/etc|/etc/systemd) echo "拒绝：TARGET_ROOT=$root 看起来是真机根（本脚本只接受 staging/挂载根）" >&2; exit 2 ;;
esac
[ -d "$root/etc/systemd/system" ] || { echo "$root 不像 Linux 根（缺 etc/systemd/system）" >&2; exit 2; }

UNIT="$root/$UNIT_REL"
DROPIN_DIR="$root/$DROPIN_DIR_REL"
BAK="$root/root/ath12k-rescan-dropin-backup"

do_apply() {
  [ -f "$UNIT" ] || { echo "目标根里没有主 unit：$UNIT（先确认 rootfs 形态）" >&2; exit 2; }
  if [ "$mode" = dry ]; then
    echo "[dry-run] 将执行："
    echo "  mkdir -p $BAK"
    echo "  cp -a $UNIT $BAK/ath12k-rescan.service.orig   # 原件备份"
    echo "  cp $UNIT_NEW -> $UNIT                          # 整件替换（After=/ExecStartPre 修法）"
    echo "  sha256 清单 -> $BAK/MANIFEST.sha256"
    echo "  （不安装 10-order.conf drop-in；整件已含 ExecStartPre，叠加会 sleep 40）"
    echo "（真执行 = ./apply.sh --apply <TARGET_ROOT>）"
    return 0
  fi
  if [ -d "$DROPIN_DIR" ] && ls "$DROPIN_DIR"/*.conf >/dev/null 2>&1; then
    echo "拒绝：$DROPIN_DIR 已有 drop-in（与整件叠加 = ExecStartPre×2）。先 --rollback 或手工清掉。" >&2
    exit 2
  fi
  mkdir -p "$BAK"
  [ -f "$BAK/ath12k-rescan.service.orig" ] || cp -a "$UNIT" "$BAK/ath12k-rescan.service.orig"
  cp "$UNIT_NEW" "$UNIT"
  sha256sum "$BAK/ath12k-rescan.service.orig" "$UNIT" > "$BAK/MANIFEST.sha256"
  echo "[apply] 已整件替换 $UNIT（原 unit 备份在 $BAK/ath12k-rescan.service.orig）"
  echo "回滚 = ./apply.sh --rollback $root"
}

do_rollback() {
  if [ "$mode" = dry ]; then
    echo "[dry-run] 将执行："
    echo "  rm -f $DROPIN_DIR/*.conf 2>/dev/null; rmdir $DROPIN_DIR 2>/dev/null（若空）"
    echo "  cp -a $BAK/ath12k-rescan.service.orig -> $UNIT（若备份存在）"
    echo "  sha256 -c $BAK/MANIFEST.sha256（回滚判据）"
    return 0
  fi
  if [ -d "$DROPIN_DIR" ]; then
    rm -f "$DROPIN_DIR"/*.conf 2>/dev/null || true
    rmdir "$DROPIN_DIR" 2>/dev/null || true
  fi
  if [ -f "$BAK/ath12k-rescan.service.orig" ]; then
    cp -a "$BAK/ath12k-rescan.service.orig" "$UNIT"
    sha256sum -c "$BAK/MANIFEST.sha256" 2>/dev/null | grep -v ': OK' || true
    echo "[rollback] 原 unit 已恢复（sha256 见 MANIFEST.sha256）"
  else
    echo "[rollback] 无 $BAK 备份，跳过 unit 恢复（drop-in 已清）" >&2
  fi
  # 回滚判据逐条自检
  local ok=1
  if [ -d "$DROPIN_DIR" ] && [ -n "$(ls -A "$DROPIN_DIR" 2>/dev/null)" ]; then
    echo "[rollback] 判据①未满足：drop-in 目录仍非空" >&2; ok=0
  fi
  if [ -f "$BAK/ath12k-rescan.service.orig" ]; then
    local a b; a=$(sha256sum "$UNIT" | cut -d' ' -f1); b=$(sha256sum "$BAK/ath12k-rescan.service.orig" | cut -d' ' -f1)
    [ "$a" = "$b" ] || { echo "[rollback] 判据②未满足：主 unit sha256 ≠ 备份" >&2; ok=0; }
  fi
  [ "$ok" = 1 ] && echo "[rollback] 回滚判据满足：drop-in 空/不存在 + 主 unit = 备份原值"
  [ "$ok" = 1 ]
}

case "$mode" in
  apply) do_apply ;;
  rollback) do_rollback ;;
  dry) do_apply ;;  # 默认 dry-run 走 apply 的打印分支
esac
