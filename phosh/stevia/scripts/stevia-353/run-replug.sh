#!/usr/bin/env bash
# Offline host only. Rebuild two private A copies and emit the 10-run report
# on stdout (including expected negative controls; check-replug.py exits 1).
set -euo pipefail
s=$(cd -- "$(dirname -- "$0")" && pwd)
p=$(cd "$s/../.." && pwd)
d=$(cd "$p/../../kernel/cache/build/stevia-353-20261229" && pwd)
t=$(mktemp -d /tmp/stevia-replug.XXXXXXXX)
trap 'rm -rf -- "$t"' EXIT
cd "$t"; ulimit -c 0
clean=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$t/home" TMPDIR="$t/home" XDG_DATA_DIRS=/opt/elden/arm64-sid/usr/share:/usr/share)
cp -a "$d"/{A,root,foot,click,cross.ini,links} .
mkdir home; cp -a A base
patch --batch --fuzz=0 -p1 -d A < "$p/patches/stevia-input-surface-20270101/input-surface.patch"
"${clean[@]}" python3 -B - "$d" "$t" <<'PY'
import sys
from pathlib import Path
p=Path('cross.ini'); assert sys.argv[1] in p.read_text()
p.write_text(p.read_text().replace(sys.argv[1],sys.argv[2]))
PY
for b in A base; do
  "${clean[@]}" meson setup build-$b "$b" --cross-file "$t/cross.ini" --wrap-mode=nodownload -Dtests=false >"setup-$b.log" 2>&1
  "${clean[@]}" ninja -C build-$b -j 8 src/phosh-osk-stevia data/gschemas.compiled >"compile-$b.log" 2>&1
done
"${clean[@]}" python3 -B "$s/replug.py"
{
  "${clean[@]}" meson --version
  "${clean[@]}" ninja --version
  aarch64-linux-gnu-gcc --version | head -1
  qemu-aarch64 --version | head -1
  sha256sum {base,A}/src/pos-app.c {base,A}/src/contrib/layersurface.c build-*/{src/phosh-osk-stevia,data/gschemas.compiled} root/usr/bin/{phoc,wlr-randr} foot/usr/bin/foot click replug-{run,hold}.py
  (cd "$p"; sha256sum patches/stevia-input-surface-20270101/input-surface.patch scripts/stevia-353/{run,busname-hold,life-analyse,check-input-surface,replug,check-replug}.py)
} > inputs.txt
sample() {
  local tag=$1 bin=A rc=0
  if [[ $tag == base-* ]]; then bin=base; fi
  "${clean[@]}" timeout -k 8 75 /usr/bin/python3 -B "$t/replug-run.py" "$t" "$t/$tag" A withdraw-name --trace-lifecycle --osk-bin "$t/build-$bin/src/phosh-osk-stevia" >"$tag.log" 2>&1 || rc=$?
  printf '%s\t%s\n' "$tag" "$rc" | tee -a status.tsv
}
for tag in fix-burst-1 fix-closed-1 fix-newim-1 fix-mapped-1 base-burst-1 \
           base-closed-1 base-healthy-1 fix-healthy-1 fix-closed-2 fix-newim-2; do
  sample "$tag"
done
rc=0
"${clean[@]}" python3 -B "$s/check-replug.py" "$t" events.txt >runs.tsv || rc=$?
for f in inputs.txt runs.tsv events.txt; do
  printf '\n== %s ==\n' "$f"
  if [[ -f $f ]]; then awk '1' "$f"; fi
done
exit "$rc"
