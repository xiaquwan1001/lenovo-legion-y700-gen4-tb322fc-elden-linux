#!/bin/sh
# 只读探针 v2：GTK !10837 与 droid-juicer !46 的设备可测性（不写设备、不改服务、不跑抽取）
set -u
echo "=== identity ==="
date -u +%FT%TZ
uname -r
head -2 /etc/os-release
echo
echo "=== GTK !10837 (gtk/deprecated/gtkentrycompletion.c _gtk_entry_completion_resize_popup) ==="
dpkg-query -W -f='${Package} ${Version} ${Status}\n' libgtk-4-1 libgtk-4-common gir1.2-gtk-4.0 libadwaita-1-0 libgtk-4-dev gtk-4-examples 2>&1
L=/usr/lib/aarch64-linux-gnu/libgtk-4.so.1
ls -la "$L" /usr/lib/aarch64-linux-gnu/libgtk-4.so.1.* 2>&1
echo "gtk_symbol_entry_completion_defined=$(nm -D --defined-only "$L" 2>/dev/null | grep -c 'gtk_entry_completion_')"
echo "gtk_resize_popup_exported=$(nm -D --defined-only "$L" 2>/dev/null | grep -c '_gtk_entry_completion_resize_popup')"
echo "gtk_tree_view_col_cell_get_size_exported=$(nm -D --defined-only "$L" 2>/dev/null | grep -c 'gtk_tree_view_column_cell_get_size')"
echo "--- test harness / dev surface ---"
ls -la /usr/include/gtk-4.0 2>&1 | head -3
for b in gtk4-demo gtk4-demo-application gtk4-widget-factory gtk4-builder-tool gtk4-encode-symbolic-svg; do
	printf 'bin_%s=%s\n' "$b" "$(command -v "$b" 2>/dev/null || echo absent)"
done
for t in gcc meson ninja pkg-config; do printf 'tool_%s=%s\n' "$t" "$(command -v "$t" 2>/dev/null || echo absent)"; done
pkg-config --exists gtk4 2>/dev/null; echo "pkgconfig_gtk4_rc=$?"
ls /usr/bin | grep -i -E '^gtk' 2>/dev/null | head -10 || true
echo "--- who links libgtk-4.so.1 (lib consumers, read-only) ---"
ls -la /usr/lib/aarch64-linux-gnu/libgtk-4.so.1.2400.1 2>&1
echo "--- process state that depends on system GTK ---"
echo "phoc_n=$(ps -eo comm | grep -cx phoc || true) phosh_n=$(ps -eo comm | grep -cx phosh || true)"
echo
echo "=== droid-juicer !46 (configs/lenovo,elden.toml extraction face) ==="
echo "which=$(command -v droid-juicer 2>&1 || true)"
ls -la /usr/bin/droid-juicer 2>&1
dpkg-query -W -f='${Package} ${Version} ${Status}\n' droid-juicer 2>&1
find /usr /opt /usr/local /etc -maxdepth 4 -iname '*droid-juicer*' 2>/dev/null | head -20
echo "--- unit ---"
systemctl show -p LoadState,UnitFileState,ActiveState,FragmentPath droid-juicer.service 2>&1
ls -la /etc/systemd/system/droid-juicer.service 2>&1
systemctl is-enabled droid-juicer.service 2>&1
systemctl is-active droid-juicer.service 2>&1
echo "droid_juicer_proc=$(ps -eo comm | grep -cx droid-juicer || true)"
echo "--- configs ---"
ls -la /usr/share/droid-juicer/ /usr/share/droid-juicer/configs/ 2>&1
echo "--- source partitions (by-partlabel, read-only) ---"
for p in modem_a modem_b bluetooth_a bluetooth_b vendor_a vendor_b persist; do
	printf 'part_%s=%s\n' "$p" "$(ls -l /dev/disk/by-partlabel/$p 2>/dev/null | sed 's/.*-> //' || echo absent)"
done
echo "--- mounts touching modem/bluetooth/vendor ---"
grep -E 'modem|bluetooth|vendor|/dev/sde' /proc/mounts 2>/dev/null | head -10 || echo none
echo "--- target firmware dirs (read-only) ---"
ls -la /usr/lib/firmware/ath12k/PEACH/hw2.0/ 2>&1 | head -12
ls -la /usr/lib/firmware/qcom/vpu/ 2>&1 | head -8
ls -la /usr/lib/firmware/qca/ 2>&1 | head -8
echo "=== end ==="
