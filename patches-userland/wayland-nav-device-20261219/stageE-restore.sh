#!/bin/sh
BAK=/root/bak-navintent-20261219
TAB=/usr/bin/phoc
SCHEMA_DIR=/usr/share/glib-2.0/schemas
SCHEMA_XML=$SCHEMA_DIR/mobi.phosh.phoc.gschema.xml
SCHEMA_BIN=$SCHEMA_DIR/gschemas.compiled
say() { echo "$*"; }
for p in $(ps -eo pid,comm | awk '$2=="nav-toy-gtk"{print $1}'); do kill "$p" 2>/dev/null; done
sleep 1
say "toy_after_kill=$(ps -eo comm | grep -cx nav-toy-gtk)"
cp -a "$BAK/phoc.stock" "$TAB.new" && chmod 0755 "$TAB.new" && mv -f "$TAB.new" "$TAB"
cp -a "$BAK/mobi.phosh.phoc.gschema.xml.stock" "$SCHEMA_XML"
cp -a "$BAK/gschemas.compiled.stock" "$SCHEMA_BIN"
systemctl reset-failed greetd 2>/dev/null
systemctl restart greetd
sleep 12
say "restored_phoc_sha=$(sha256sum "$TAB" | awk '{print $1}')"
say "restored_schema_sha=$(sha256sum "$SCHEMA_XML" "$SCHEMA_BIN" | tr '\n' ' ')"
say "schema_keys=$(gsettings list-keys mobi.phosh.phoc | tr '\n' ',')"
say "failed=$(systemctl --failed --no-legend | wc -l) phoc=$(ps -eo comm | grep -cx phoc) phosh=$(ps -eo comm | grep -cx phosh) wayland=$(ls /run/user/1001/wayland-0 2>/dev/null)"
say "uname=$(uname -r)"
say "divert=$(dpkg-divert --list | grep -c phoc || true) hold=$(apt-mark showhold | grep -cx phoc || true)"
