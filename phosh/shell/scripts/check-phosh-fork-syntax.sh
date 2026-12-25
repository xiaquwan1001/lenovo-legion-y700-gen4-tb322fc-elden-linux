#!/bin/bash
# check-phosh-fork-syntax.sh — 用 chroot 里既有 phosh 构建的 compile_commands 给宿主 gcc 做 -fsyntax-only
#
# 用途：无人值守会话没有 root（不能 chroot），但仍要证明 fork 源树的 C 改动可编译。
# 做法：把 chroot 构建（/opt/elden/arm64-sid/build-phosh-upstream/build）里 rotation-manager.c
# 的编译命令逐字搬出来，只把 /usr 与源树路径换成 chroot / fork 路径，然后宿主 gcc -fsyntax-only。
# 局限：生成头（phosh-enums.h / dbus / wl proto）来自 chroot 那次构建的版本，不是 fork 现生成；
#       本检查只证明「语法/类型可用」，不代替 chroot 里的 meson/ninja 真构建。
#
# 用法：phosh/shell/scripts/check-phosh-fork-syntax.sh <phosh 源树> [源文件相对路径...]
#   默认源文件 = src/rotation-manager.c
# 退出码：0 = 全部通过；1 = 编译失败；2 = 环境缺失（诚实 SKIP）
set -euo pipefail

CHROOT_DIR=${CHROOT_DIR:-/opt/elden/arm64-sid}
BUILD_DIR=${BUILD_DIR:-$CHROOT_DIR/build-phosh-upstream/build}
SRC=${1:-}
shift || true
FILES=("$@")
if [ -z "$SRC" ]; then
  echo "usage: $0 <phosh-src-dir> [file...]" >&2
  exit 2
fi
[ "${#FILES[@]}" -eq 0 ] && FILES=("src/rotation-manager.c")

SRC=$(cd -- "$SRC" && pwd)
[ -f "$BUILD_DIR/compile_commands.json" ] || { echo "SKIP: 缺 $BUILD_DIR/compile_commands.json" >&2; exit 2; }

python3 - "$BUILD_DIR" "$SRC" "${FILES[@]}" <<'PY'
import json, os, shlex, subprocess, sys

build_dir, src, files = sys.argv[1], sys.argv[2], sys.argv[3:]
cc = json.load(open(os.path.join(build_dir, 'compile_commands.json')))
entry = next((e for e in cc if e['file'].endswith('src/rotation-manager.c')), None)
if entry is None:
    print('SKIP: compile_commands.json 里没有 rotation-manager.c 条目', file=sys.stderr)
    sys.exit(2)

args = shlex.split(entry['command'])
flags, skip = [], False
for a in args:
    if skip:
        skip = False
        continue
    if a in ('-o', '-MF', '-MQ', '-c'):
        skip = True
        continue
    if a.startswith('-MD'):
        continue
    a = a.replace('/usr/include', '/opt/elden/arm64-sid/usr/include')
    a = a.replace('/usr/lib/aarch64-linux-gnu', '/opt/elden/arm64-sid/usr/lib/aarch64-linux-gnu')
    a = a.replace('-I../phosh', '-I' + src)
    flags.append(a)

# subprojects (libcall-ui / gvc) only exist in the chroot source tree
_chroot_root = os.environ.get('CHROOT_DIR', '/opt/elden/arm64-sid')
_chroot_phosh = os.path.join(_chroot_root, 'build-phosh-upstream')
for extra in (
        os.path.join(_chroot_phosh, 'phosh', 'subprojects', 'libcall-ui', 'src'),
        os.path.join(_chroot_phosh, 'phosh', 'subprojects', 'gvc'),
        os.path.join(_chroot_phosh, 'build', 'subprojects', 'libcall-ui', 'src'),
        os.path.join(_chroot_phosh, 'build', 'subprojects', 'gvc')):
    if os.path.isdir(extra):
        flags.append('-I' + extra)

rc = 0
for f in files:
    path = f if os.path.isabs(f) else os.path.join(src, f)
    proc = subprocess.run(['gcc', '-fsyntax-only'] + flags[1:] + [path],
                          cwd=build_dir, capture_output=True, text=True)
    # 源树里没有 subprojects（libcall-ui/gvc）时 gcc 只报缺 include dir 警告，不算错
    err = '\n'.join(l for l in proc.stderr.splitlines()
                    if 'missing-include-dirs' not in l and l.strip())
    print(f'{"FAIL" if proc.returncode else "OK"} {f}')
    if err:
        print(err)
    rc = rc or proc.returncode
sys.exit(rc)
PY
