#!/bin/sh
# 只读设备探针：GTK / droid-juicer / ATL 部署存在性（不写设备、不改服务）
set -u
echo "=== identity ==="
date -u
uname -a
cat /etc/os-release 2>/dev/null | head -3
echo "=== ATL deployment ==="
ls -ld /opt/atl-arm64 /opt/atl-arm64/bin/android-translation-layer 2>&1
ls -la /opt/atl-arm64/bin /opt/atl-arm64/lib 2>/dev/null | head -30
JAR=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
ls -la "$JAR" 2>&1
[ -f "$JAR" ] && sha256sum "$JAR"
ls -la /opt/atl-arm64/lib/java/dex/android_translation_layer 2>&1
ls -la /opt/atl-arm64/lib/java/dex/android_translation_layer/api-impl.jar 2>&1
ls -la /opt/atl-arm64/lib/libspeechd.so.2 /opt/atl-arm64/lib/libspeechd.so.2.6.0 /opt/atl-arm64/lib/libvixl.so.5 /opt/atl-arm64/lib/libvixl.so.5.1.0 2>&1
for a in /home/xuqianhui1001/atl-accelerace.apk /tmp/atl-accelerace.apk; do ls -la "$a" 2>&1; [ -f "$a" ] && sha256sum "$a"; done
echo "weston=$(ps -eo comm | grep -cx weston || true) atl=$(ps -eo comm | grep -cx android-translation-layer || true)"
command -v weston runuser timeout 2>&1
echo "=== GTK ==="
dpkg-query -W -f='${Package} ${Version} ${Status}\n' libgtk-4-1 libgtk-4-common libgtk-4-bin gir1.2-gtk-4.0 libadwaita-1-0 2>&1
ls -la /usr/lib/aarch64-linux-gnu/libgtk-4.so.1* 2>&1
L=$(ls /usr/lib/aarch64-linux-gnu/libgtk-4.so.1 2>/dev/null | head -1)
if [ -n "$L" ]; then
  echo "gtk_symbol_entry_completion=$(nm -D --defined-only "$L" 2>/dev/null | grep -c gtk_entry_completion)"
  nm -D --defined-only "$L" 2>/dev/null | grep gtk_entry_completion | head -8
fi
command -v pkg-config >/dev/null 2>&1 && pkg-config --modversion gtk4 2>&1 || echo "pkg-config:absent"
ls -la /usr/bin/gtk4-demo /usr/bin/gtk4-demo-application /usr/bin/gtk4-widget-factory 2>&1
echo "=== droid-juicer ==="
command -v droid-juicer 2>&1
ls -la /usr/bin/droid-juicer 2>&1
dpkg-query -W -f='${Package} ${Version} ${Status}\n' droid-juicer 2>&1
timeout -k 3 5 droid-juicer --version 2>&1; echo "dj_version_rc=$?"
timeout -k 3 5 droid-juicer --help 2>&1 | head -25
echo "--- unit ---"
systemctl show -p LoadState,UnitFileState,ActiveState,FragmentPath droid-juicer.service 2>&1
ls -la /etc/systemd/system/droid-juicer.service 2>&1
systemctl is-enabled droid-juicer.service 2>&1
systemctl is-active droid-juicer.service 2>&1
echo "droid_juicer_proc=$(ps -eo comm | grep -cx droid-juicer || true)"
echo "--- configs ---"
ls -la /usr/share/droid-juicer/configs/ 2>&1
[ -f /usr/share/droid-juicer/configs/lenovo,elden.toml ] && sha256sum /usr/share/droid-juicer/configs/lenovo,elden.toml
echo "--- partitions/firmware ---"
ls -la /dev/disk/by-partlabel/ 2>&1 | grep -E "super|vendor|modem|bluetooth|persist" | head -20
ls -la /usr/share/qcom/sm8750/LENOVO/TB322FC/sensors 2>&1 | head -10
ls /usr/lib/firmware/ath12k/PEACH/hw2.0 2>&1 | head
echo "=== end ==="
