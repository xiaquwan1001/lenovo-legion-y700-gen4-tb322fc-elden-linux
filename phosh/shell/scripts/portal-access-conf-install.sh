#!/bin/bash
# portal-access-conf-install.sh — 路径 A：安装/回滚/校验派生 phosh-portals.conf（Access=gtk）
#
# 背景：phosh 0.59.0 的 Access 门户在「已有未关闭 prompt」时回 FALSE，被
# gdbus-codegen skeleton 翻成 UnknownMethod。路径 A 把 Access 后端切到 gtk
# （xdg-desktop-portal-gtk 1.15.3 实现 AccessDialog），不改包、不动 /usr/share 原件。
#
# 派生件：phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf
# 落点二选一（portals.conf(5) 优先级高者在先；xdp 不做多文件合并，必须整份）：
#   system = /etc/xdg-desktop-portal/phosh-portals.conf
#   user   = ${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/phosh-portals.conf
# 生效：写后必须 `systemctl --user restart xdg-desktop-portal`（本脚本不自动重启）。
# 回滚：删派生件（或恢复安装前备份）+ 重启 xdg-desktop-portal。
#
# 用法（零设备；--root 可在宿主机临时目录演练，不影响真实 /etc 与 $HOME）：
#   portal-access-conf-install.sh validate [--conf FILE] [--portals-dir DIR]
#   portal-access-conf-install.sh install  --scope system|user [--root DIR] [--conf FILE]
#   portal-access-conf-install.sh rollback --scope system|user [--root DIR]
#   portal-access-conf-install.sh status   --scope system|user [--root DIR]
# 退出码：0 = PASS/成功；1 = FAIL；2 = 用法/环境缺失。
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
DEFAULT_CONF="$REPO/phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf"
DEFAULT_PORTALS_DIR=${PORTALS_DIR:-/usr/share/xdg-desktop-portal/portals}

usage() { sed -n '2,28p' "$0"; exit 2; }

cmd=${1:-}; [ -n "$cmd" ] || usage; shift
scope=""; root=""; conf="$DEFAULT_CONF"; portals_dir="$DEFAULT_PORTALS_DIR"
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) scope=${2:-}; shift 2 ;;
    --root) root=${2:-}; shift 2 ;;
    --conf) conf=${2:-}; shift 2 ;;
    --portals-dir) portals_dir=${2:-}; shift 2 ;;
    -h|--help) usage ;;
    *) echo "未知参数: $1" >&2; usage ;;
  esac
done
root=${root%/}
if [ -n "$root" ]; then mkdir -p "$root"; root=$(cd -- "$root" && pwd); fi

target_for_scope() {
  case "$scope" in
    system) raw=/etc/xdg-desktop-portal/phosh-portals.conf ;;
    user)   raw="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/phosh-portals.conf" ;;
    *) echo "FAIL: --scope 必须是 system|user" >&2; exit 2 ;;
  esac
  printf '%s%s' "$root" "$raw"
}

validate_conf() {
  [ -f "$conf" ] || { echo "SKIP: conf 不存在: $conf" >&2; exit 2; }
  [ -d "$portals_dir" ] || { echo "SKIP: portals 目录不存在: $portals_dir" >&2; exit 2; }
  command -v python3 >/dev/null 2>&1 || { echo "SKIP: 缺 python3（conf parser）" >&2; exit 2; }
  python3 - "$conf" "$portals_dir" <<'PY'
import os, sys
conf, portals_dir = sys.argv[1], sys.argv[2]
try:
    import gi
    gi.require_version('GLib', '2.0')
    from gi.repository import GLib
except Exception as e:
    print(f"SKIP: 缺 python3-gi GLib ({e})", file=sys.stderr); sys.exit(2)

kf = GLib.KeyFile()
try:
    ok = kf.load_from_file(conf, GLib.KeyFileFlags.NONE)
except Exception as e:
    print(f"FAIL[parser]: GLib.KeyFile 解析失败: {e}"); sys.exit(1)
if not ok:
    print("FAIL[parser]: GLib.KeyFile 未加载"); sys.exit(1)
try:
    groups = kf.get_groups()[0]
except Exception as e:
    print(f"FAIL[parser]: 读 group 失败: {e}"); sys.exit(1)
print(f"PASS[parser]: GLib.KeyFile 解析成功 groups={groups}")
fail = 0
if 'preferred' not in groups:
    print("FAIL[parser]: 缺 [preferred] group"); fail = 1
keys = {}
if 'preferred' in groups:
    try:
        keys = {k: kf.get_value('preferred', k) for k in kf.get_keys('preferred')[0]}
    except Exception as e:
        print(f"FAIL[parser]: 读 keys 失败: {e}"); fail = 1
for k in sorted(keys):
    print(f"  {k}={keys[k]}")
if 'org.freedesktop.impl.portal.Access' not in keys:
    print("FAIL[parser]: 缺 org.freedesktop.impl.portal.Access"); fail = 1
else:
    val = keys['org.freedesktop.impl.portal.Access']
    toks = [t for t in val.replace(',', ';').split(';') if t]
    if not toks:
        print("FAIL[parser]: Access 后端列表为空"); fail = 1
    elif toks[0] != 'gtk':
        print(f"FAIL[parser]: Access 首后端={toks[0]!r} 不是 'gtk'（值={val!r}）"); fail = 1
    else:
        print(f"PASS[parser]: Access 首后端=gtk（值={val!r}）")
        p = os.path.join(portals_dir, toks[0] + '.portal')
        if not os.path.isfile(p):
            print(f"FAIL[target]: 缺后端 portal 文件 {p}"); fail = 1
        else:
            txt = open(p, encoding='utf-8').read()
            ifaces = ''
            for line in txt.splitlines():
                if line.startswith('Interfaces='):
                    ifaces = line.split('=', 1)[1]
                    break
            if 'org.freedesktop.impl.portal.Access' in ifaces.split(';'):
                print(f"PASS[target]: {p} 存在且 Interfaces 声明 org.freedesktop.impl.portal.Access")
            else:
                print(f"FAIL[target]: {p} 未声明 Access"); fail = 1
# 其它后端的目标文件存在性（none 跳过）
for k, v in sorted(keys.items()):
    if k == 'org.freedesktop.impl.portal.Access':
        continue
    for tok in [t for t in v.replace(',', ';').split(';') if t]:
        if tok == 'none':
            continue
        p = os.path.join(portals_dir, tok + '.portal')
        if not os.path.isfile(p):
            print(f"NOTE[target]: {k} 的后端 {tok} 在 {portals_dir} 无对应 .portal（{p} 不存在，设备侧可能有）")
        else:
            print(f"PASS[target]: {k} 后端 {tok} -> {p} 存在")
if 'default' not in keys:
    print("FAIL[parser]: 缺 default 键"); fail = 1
if fail:
    sys.exit(1)
print("PASS[conf]: 派生 phosh-portals.conf 解析 + Access=gtk 目标文件存在性检查通过")
PY
}

case "$cmd" in
  validate)
    validate_conf
    ;;
  install)
    [ -n "$scope" ] || { echo "缺 --scope system|user" >&2; exit 2; }
    validate_conf
    [ -f "$conf" ] || { echo "FAIL: 派生 conf 不存在: $conf" >&2; exit 1; }
    target=$(target_for_scope)
    dir=$(dirname -- "$target")
    mkdir -p "$dir"
    if [ -e "$target" ]; then
      if [ ! -e "$target.pre-portal-access.bak" ]; then
        cp -a -- "$target" "$target.pre-portal-access.bak"
        echo "backup: $target -> $target.pre-portal-access.bak"
      else
        echo "backup: 已存在 $target.pre-portal-access.bak（保留最早备份）"
      fi
    fi
    install -m 0644 -- "$conf" "$target"
    [ -f "$target" ] || { echo "FAIL: 安装后目标文件不存在: $target" >&2; exit 1; }
    echo "PASS[install]: target=$target"
    echo "sha256(conf)=$(sha256sum "$conf" | awk '{print $1}')"
    echo "sha256(target)=$(sha256sum "$target" | awk '{print $1}')"
    echo "next: systemctl --user restart xdg-desktop-portal"
    ;;
  rollback)
    [ -n "$scope" ] || { echo "缺 --scope system|user" >&2; exit 2; }
    target=$(target_for_scope)
    if [ -e "$target.pre-portal-access.bak" ]; then
      mv -f -- "$target.pre-portal-access.bak" "$target"
      echo "rollback: 恢复备份 $target"
    else
      rm -f -- "$target"
      echo "rollback: 删除派生件 $target"
    fi
    if [ -e "$target" ]; then
      echo "PASS[rollback]: target 恢复为安装前文件 sha256=$(sha256sum "$target" | awk '{print $1}')"
    else
      echo "PASS[rollback]: target 已不存在（absent）"
    fi
    echo "next: systemctl --user restart xdg-desktop-portal"
    ;;
  status)
    [ -n "$scope" ] || { echo "缺 --scope system|user" >&2; exit 2; }
    target=$(target_for_scope)
    if [ -f "$target" ]; then
      echo "status: exists target=$target sha256=$(sha256sum "$target" | awk '{print $1}')"
      if [ -f "$conf" ] && cmp -s -- "$conf" "$target"; then
        echo "status: MATCH 派生件"
      else
        echo "status: DIFFERS from $conf"
      fi
    else
      echo "status: absent target=$target"
    fi
    if [ -e "$target.pre-portal-access.bak" ]; then echo "status: backup=$target.pre-portal-access.bak"; fi
    ;;
  *) usage ;;
esac
