#!/bin/bash
# Build an unsigned, local-only ATL fixture. No installation or device commands.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
sdk=${ANDROID_SDK_ROOT:-${ANDROID_HOME:?set ANDROID_SDK_ROOT or ANDROID_HOME}}
platform=$sdk/platforms/android-35/android.jar
tools=$sdk/build-tools/${BUILD_TOOLS_VERSION:-36.0.0}
mkdir -m 700 "${1:?new output directory}"
cd "$1"
mkdir classes dex
javac -nowarn -source 8 -target 8 -bootclasspath "$platform" -d classes "$here/Probe.java"
"$tools/d8" --lib "$platform" --min-api 19 --output dex classes/org/example/dismissprobe/*.class
"$tools/aapt2" link -o probe.apk --manifest "$here/AndroidManifest.xml" -I "$platform"
(cd dex && zip -q -X ../probe.apk classes.dex)
unzip -tq probe.apk
sha256sum probe.apk
