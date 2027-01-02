#!/bin/bash
# Offline only. Read the D4 build snapshot; patch two source copies in a NEW directory.
set -euo pipefail
umask 077
export TZ=UTC
[[ $# = 3 ]] || { echo "usage: $0 MERGED ATL_JAVA NEW_OUTPUT" >&2; exit 64; }
here=$(dirname "$(realpath "$0")")
base=$(realpath "$1")
libs=$(realpath "$2")
sdk=$(realpath "${ANDROID_SDK_ROOT:?set ANDROID_SDK_ROOT}")
tools=$sdk/build-tools/36.0.0
platform=$sdk/platforms/android-35/android.jar
src=src/api-impl/android/app
mkdir "$3"
cd "$3"
mkdir -p "$src" original observed apk dex
# The C source locates the existing flushed-by-stdbuf marker, not a .so identity check.
(
    cd "$base"
    sha256sum -c - <<'SUMS'
0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503  api-impl-rework.jar
cae8be9af030e9cc13610b04e64124dd1396b3ab197f06fa8910ac204d976b21  rework-hax.jar
6db5b484148f8ce8abe8b2a1deecde90d32a6cfd8bb939d3437525fe4eae08a1  src/src/api-impl/android/app/AlertDialog.java
a3224bd35b69ad56610e9cfffb2a38f99ae7073fb2c17250702c14fd00bda066  src/src/api-impl/android/app/Dialog.java
ad253db366647c91f876ca80b697d077eb2d15af4ef5e0e210941ca59e828750  src/src/api-impl-jni/app/android_app_Dialog.c
SUMS
)
(
    cd "$libs"
    sha256sum -c - <<'SUMS'
42e13e4e3057c56dadc52ab1158487b50112864266609868dd5540628d5b937a  core-all_classes.jar
fab795a124b961ad5a4dc9638c4d506940af85b0e26aded4bc61e14cd3649cc0  dx.jar
SUMS
)
cp "$base/src/$src/"{AlertDialog,Dialog}.java "$src/"
compile() {
    javac -nowarn -source 8 -target 8 -g -parameters -encoding UTF-8 -sourcepath '' \
        -bootclasspath "$libs/core-all_classes.jar" -cp "$base/rework-hax.jar" \
        -d "$1" "$src/"{AlertDialog,Dialog}.java
}
dx() { java -cp "$libs/dx.jar" com.android.dx.command.Main --dex "--output=$1" "$2"; }
compile original
classes=(original/android/app/*.class)
[[ ${#classes[@]} = 7 ]]
for f in "${classes[@]}"; do
    unzip -p "$base/rework-hax.jar" "${f#original/}" | cmp "$f" -
done
dx original/classes.dex "$base/rework-hax.jar"
unzip -p "$base/api-impl-rework.jar" classes.dex | cmp original/classes.dex -
echo 'matched: 7 classes and original classes.dex'
patch -F0 -p1 --batch --forward < "$here/observe.patch"
compile observed
patch -F0 -p1 --batch -R < "$here/observe.patch"
for f in "$src/"*.java; do cmp "$f" "$base/src/$f"; done
cp "$base/rework-hax.jar" observed-hax.jar
jar uf observed-hax.jar -C observed android/app
dx observed/classes.dex observed-hax.jar
# Preserve all existing non-dex entries. Fix the two new ZIP timestamps for readback.
cp "$base/api-impl-rework.jar" api-impl.jar
javac -nowarn -source 8 -target 8 -bootclasspath "$libs/core-all_classes.jar" \
    -cp observed-hax.jar -d apk "$here/Probe.java"
"$tools/d8" --lib "$platform" --min-api 19 --output dex apk/org/example/dismissprobe/*.class
"$tools/aapt2" link -o probe.apk --manifest "$here/../AndroidManifest.xml" -I "$platform"
touch -t 200001010000 observed/classes.dex dex/classes.dex
(cd observed && zip -q -X ../api-impl.jar classes.dex)
(cd dex && zip -q -X ../probe.apk classes.dex)
unzip -p api-impl.jar classes.dex | cmp observed/classes.dex -
unzip -p probe.apk classes.dex | cmp dex/classes.dex -
for f in api-impl.jar probe.apk; do
    unzip -tq "$f"
    echo "$f classes.dex: $(unzip -p "$f" classes.dex | sha256sum)"
done
sha256sum api-impl.jar probe.apk
