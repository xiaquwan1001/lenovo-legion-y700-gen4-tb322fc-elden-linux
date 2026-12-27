#!/bin/sh
# inject.sh <uinput-touch args...> — run uinput-touch as desktop user (1001) with panel mode
U=xuqianhui1001
UDIR=/run/user/1001
VS_W=${VS_W:-1904}
VS_H=${VS_H:-3040}
exec runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	VS_W="$VS_W" VS_H="$VS_H" /usr/local/bin/uinput-touch "$@"
