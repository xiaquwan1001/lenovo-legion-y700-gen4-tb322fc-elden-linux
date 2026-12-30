#!/usr/bin/env bash
# Local build by default. --device runs only against an already enabled broker.
set -euo pipefail
case "$*" in ''|--device) ;; *) echo 'Usage: run.sh [--device]' >&2; exit 2 ;; esac
cd "$(dirname "$0")/../../../.."
probe=droidloom/camera/scripts/capture
sdk=${ANDROID_HOME:-$HOME/android-dev/sdk}
bt=${BUILD_TOOLS:-$sdk/build-tools/35.0.0}
jar=${ANDROID_JAR:-$sdk/platforms/android-35/android.jar}
umask 077
mkdir -p device/out/droidloom-webcam-check
w=$(mktemp -d "$PWD/device/out/droidloom-webcam-check/run.XXXXXXXX")
echo "evidence=$w"
mkdir "$w/classes"
trap 'rm -f -- "$w/debug.p12"' EXIT
javac --release 11 -classpath "$jar" -d "$w/classes" "$probe/Check.java"
"$bt/d8" --min-api 28 --lib "$jar" --output "$w" "$w"/classes/org/elden/webcamcheck/*.class
"$bt/aapt2" link -I "$jar" --manifest "$probe/AndroidManifest.xml" --min-sdk-version 28 \
    --target-sdk-version 35 -o "$w/base.apk"
(cd "$w" && zip -q base.apk classes.dex)
"$bt/zipalign" 4 "$w/base.apk" "$w/aligned.apk"
# One disposable local test identity. No production signing key.
export STORE_PASS
STORE_PASS=$(openssl rand -hex 16)
keytool -genkeypair -alias test -keystore "$w/debug.p12" -storepass:env STORE_PASS \
    -keyalg RSA -keysize 2048 -dname CN=CameraTest -validity 1
"$bt/apksigner" sign --ks "$w/debug.p12" --ks-pass env:STORE_PASS --out "$w/check.apk" "$w/aligned.apk"
rm -- "$w/debug.p12"; unset STORE_PASS
"$bt/apksigner" verify "$w/check.apk"
"$bt/aapt" dump permissions "$w/check.apk" | tee "$w/permissions.txt"
[[ $(grep '^uses-permission' "$w/permissions.txt") == "uses-permission: name='android.permission.CAMERA'" ]]
[[ ${1:-} == --device ]] || exit 0

: "${QEMU_ASSERT:?Set QEMU_ASSERT to the current qemu-full-chain-smoke serial-assert.txt}"
grep -qx 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' "$QEMU_ASSERT"
ctl=device/scripts/device-ctl
source device/scripts/lib-device-lock.sh
export LOCK_WAIT=0 S_TIMEOUT=190
device_lock_acquire
"$ctl" who | awk '/^adb / {hide=1} !hide' | tee "$w/who.txt" | grep '在线（Linux）.*host=elden'
expected=$(awk -F= '$1=="patched" {print $2}' droidloom/scripts/droidloom-camera-device.sh)
[[ $expected =~ ^[0-9a-f]{64}$ ]]
remote=$("$ctl" ssh 'mktemp -d /tmp/elden-preview.XXXXXXXX')
[[ $remote =~ ^/tmp/elden-preview[.][a-zA-Z0-9]{8}$ ]]
cleanup() {
    local rc=$?
    trap - EXIT INT TERM HUP
    "$ctl" ssh "rm -r -- '$remote'; test ! -e '$remote' && echo temporary_files_removed=yes" || rc=1
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
"$ctl" put "$probe/device.sh" "$remote/device.sh" --mode 600
"$ctl" put "$w/check.apk" "$remote/check.apk" --mode 600
"$ctl" ssh sh "$remote/device.sh" "$expected" | tee "$w/results.txt"
grep -qx 'result=PASS' "$w/results.txt"
