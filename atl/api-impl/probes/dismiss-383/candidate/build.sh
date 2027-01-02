#!/bin/bash
# Build one uninstrumented pair and a common app. Never run the observed trace jar.
set -euo pipefail
umask 077
export TZ=UTC LC_ALL=C.UTF-8
[[ $# = 3 ]] || { echo "usage: $0 MERGED ATL_PREFIX NEW_OUTPUT" >&2; exit 64; }
here=$(dirname "$(realpath "$0")")
base=$(realpath "$1")
prefix=$(realpath "$2")
libs=$prefix/lib/x86_64-linux-gnu/java
sdk=$(realpath "${ANDROID_SDK_ROOT:?}")
tools=$sdk/build-tools/36.0.0
platform=$sdk/platforms/android-35/android.jar
guard=$here/../../../patches/atl-dismiss-reentry-20270102/guard.patch
mkdir "$3"
cd "$3"
mkdir home tmp A B classes apk dex
export HOME=$PWD/home TMPDIR=$PWD/tmp
sha256sum -c - <<SUMS
3570242b263420411f1361dcb5b927762bab22ab5bf788409124b48eb6bb066e  $prefix/bin/android-translation-layer
1634600a7a80cf559783f018d37833deb552018907a1502105726d7d866c8c6e  $libs/dex/android_translation_layer/natives/libtranslation_layer_main.so
4566663c3876e022b4fa4ced8c8697c4ab1688267f090114fd92d027b32e619b  $platform
4097ff9c46c185c6e7214da7fe9b1befb5adeea5cc9ca349270e0249904f9240  $tools/lib/d8.jar
1a6a396b9cd071f7040071fdd108718cb98c3c9f4960044f373b288993d19eb7  $tools/aapt2
SUMS
# Reuse the immutable reference build, including its SHA gates, 7 class and dex comparisons.
bash "$here/../trace/build.sh" "$base" "$libs" reference
sha256sum -c - <<'SUMS'
83d1be9c42496dceaf232f5e713829328491640a9be080e6a203acdc95adc61f  reference/api-impl.jar
f64c2f9eb1e7bced9012c09b5eb1b83ca9062e80fb0de17e277fa835df87f68b  reference/probe.apk
SUMS
cp "$base/api-impl-rework.jar" A/api-impl.jar
cp -r reference/src src
src=src/api-impl/android/app
patch -F0 -p1 --batch --forward < "$guard"
sha256sum -c - <<SUMS
6440545abc16750cd810f1324e6b703fb75dbc4e2a76a8c39f70a679cf97d732  $src/Dialog.java
SUMS
cmp "$src/AlertDialog.java" "$base/src/$src/AlertDialog.java"
javac -nowarn -source 8 -target 8 -g -parameters -encoding UTF-8 -sourcepath '' \
    -bootclasspath "$libs/core-all_classes.jar" -cp "$base/rework-hax.jar" \
    -d classes "$src/"{AlertDialog,Dialog}.java
patch -F0 -p1 --batch -R < "$guard"
for f in "$src/"*.java; do cmp "$f" "$base/src/$f"; done
# Keep the original class list, including all AlertDialog classes byte for byte.
files=(classes/android/app/*.class)
[[ ${#files[@]} = 7 ]]
for f in "${files[@]}"; do
    ref=reference/original/${f#classes/}
    [[ -f $ref ]]
    if [[ $f == */AlertDialog* ]]; then cmp "$f" "$ref"; fi
done
cp "$base/rework-hax.jar" candidate-hax.jar
jar uf candidate-hax.jar -C classes android/app
java -cp "$libs/dx.jar" com.android.dx.command.Main --dex --output=classes/classes.dex candidate-hax.jar
cp A/api-impl.jar B/api-impl.jar
touch -t 200001010000 classes/classes.dex
(cd classes && zip -q -X ../B/api-impl.jar classes.dex)
unzip -p B/api-impl.jar classes.dex | cmp classes/classes.dex -
python3 -IB - <<'PY'
from zipfile import ZipFile
with ZipFile('A/api-impl.jar') as a, ZipFile('B/api-impl.jar') as b:
    if (a.namelist() != b.namelist() or len(set(a.namelist())) != len(a.namelist()) or
            [k for k in a.namelist() if a.read(k) != b.read(k)] != ['classes.dex']):
        raise SystemExit('expected only classes.dex to change')
    print(f'{len(a.namelist())} jar entries: only classes.dex changed')
PY
# No candidate-only API, no trace methods and no change to the permissionless manifest.
javac -nowarn -source 8 -target 8 -bootclasspath "$libs/core-all_classes.jar" \
    -cp "$base/rework-hax.jar" -d apk "$here/Probe.java"
"$tools/d8" --lib "$platform" --min-api 19 --output dex apk/org/example/dismissprobe/*.class
"$tools/aapt2" link -o A/probe.apk --manifest "$here/../AndroidManifest.xml" -I "$platform"
touch -t 200001010000 dex/classes.dex
(cd dex && zip -q -X ../A/probe.apk classes.dex)
unzip -p A/probe.apk classes.dex | cmp dex/classes.dex -
cp A/probe.apk B/probe.apk
cmp A/probe.apk B/probe.apk
sha256sum -c - <<'SUMS'
0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503  A/api-impl.jar
6a5ddd815abfd2d6241982a5a1d31e3c83551f8d6d39f1e8b89569bb092fb181  B/api-impl.jar
38d5ac05389a039652e316377b512d044a59e89cbc3ad8deae6ad4b8344132f4  A/probe.apk
SUMS
