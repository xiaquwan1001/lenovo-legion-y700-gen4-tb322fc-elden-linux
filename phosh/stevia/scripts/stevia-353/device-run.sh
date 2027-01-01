#!/bin/sh
# Sent as a whole file by device-window.sh; root, private /tmp cwd, outer lock held.
set -eu
umask 077
export LC_ALL=C
base=$PWD
case $base in /tmp/stevia-353.????????) ;; *) exit 2;; esac
mode=$1
out=$base/data
mkdir "$out"
fail() { echo "STOP: $*" >&2; exit 1; }
sess=$(loginctl show-seat seat0 -p ActiveSession --value)
uid=$(loginctl show-session "$sess" -p User --value)
[ "$uid" -gt 0 ] || fail seat
user=$(id -nu "$uid")
rt=/run/user/$uid
unit=mobi.phosh.OSK.service
tag=${base##*/}
app=org.example.$(printf '%s' "$tag" | tr '.-' '__')
foot1=$tag-foot1.service
foot2=$tag-foot2.service
capunit=$tag-cap.service
lab=$rt/$tag
dropdir=$rt/systemd/user/$unit.d
drop=$dropdir/zz-$tag.conf
u() { runuser -u "$user" -- env XDG_RUNTIME_DIR="$rt" WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/bus" "$@"; }
sys() { u systemctl --user "$@"; }
prop() { sys show "$unit" -p "$1" --value; }
visible() { u busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible; }
screensaver() { u busctl --user call org.gnome.ScreenSaver /org/gnome/ScreenSaver org.gnome.ScreenSaver GetActive; }
owned() { u busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s sm.puri.OSK0; }
sha() { sha256sum "$1" | cut -c1-64; }
proc() { ps -eo pid,comm | awk -v name="$1" '$2==name {print $1}'; }
mono() { cut -d' ' -f1 /proc/uptime; }
utc() { date -u +%T.%6N; }
cursor() { journalctl -b -q -n1 --show-cursor --no-pager -o cat | awk '/^-- cursor: /{c=$3} END{if(!c)exit 1;print c}'; }
source_list() { u gsettings get org.gnome.desktop.input-sources sources; }
rotation_lock() { u gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock; }
focus() { u wlrctl toplevel find "app_id:$app" state:active; }
geom() {
    u wlr-randr | awk '/^[^[:space:]]/ {n++; name=$1} /Enabled:/ {e=$2} /current/ {m=$1} /Transform:/ {t=$2} /Scale:/ {s=$2}
        END {if(n!=1 || name!="DSI-1" || e!="yes" || m!="1904x3040" || s!="3.199219" || t!~/^(normal|90|180|270)$/)exit 1; print t,s}'
}
transform() { u wlr-randr --output DSI-1 --transform "$1"; }
state() {
    date -u +%FT%TZ
    uname -r
    printf 'boot='; head -1 /proc/sys/kernel/random/boot_id
    echo "session=$sess uid=$uid socket=wayland-0 phoc=$(proc phoc) phosh=$(proc phosh) foot=$(proc foot)"
    dpkg-query -W phoc libgtk-3-0t64 libwayland-client0 phosh-osk-stevia
    sha256sum /usr/bin/phosh-osk-stevia /usr/bin/phoc /proc/"$phoc"/exe /proc/"$phosh"/exe /usr/local/bin/uinput-touch
    sys show "$unit" -p FragmentPath -p DropInPaths -p ExecStart -p MainPID -p NRestarts -p ActiveState
    echo "exe=$(sha /proc/$(prop MainPID)/exe) dbus=$(owned) count=$(ps -eo comm | grep -cx phosh-osk-stevi)"
    echo "rotation=$(rotation_lock) sources=$(source_list) visible=$(visible)"
    printf 'dpms='; head -1 /sys/class/drm/*-DSI-1/dpms
    printf 'bl_power='; head -1 /sys/class/backlight/*/bl_power
    u wlr-randr
}
# Compare stable identity, not the deliberately restarted OSK PID. No titles or env dump.
invariants() {
    uname -r; head -1 /proc/sys/kernel/random/boot_id
    echo "seat=$(loginctl show-seat seat0 -p ActiveSession --value) phoc=$(proc phoc) phosh=$(proc phosh) foot=$(proc foot)"
    sha256sum /usr/bin/phosh-osk-stevia /usr/bin/phoc /proc/"$phoc"/exe /proc/"$phosh"/exe
    sys show "$unit" -p FragmentPath -p DropInPaths -p NRestarts -p ActiveState
    prop ExecStart | cut -d';' -f1-2
    sys cat "$unit" | sha256sum
    for file in $(prop FragmentPath) $(prop DropInPaths); do sha256sum "$file"; done
    echo "exe=$(sha /proc/$(prop MainPID)/exe) count=$(ps -eo comm | grep -cx phosh-osk-stevi)"
    echo "rotation=$(rotation_lock) sources=$(source_list) visible=$(visible)"
    u wlrctl toplevel list | sort | sha256sum
    dpkg-divert --list | grep -E '/usr/bin/(phoc|phosh-osk-stevia)$' || :
    apt-mark showhold | sort
    systemctl --failed --no-legend --plain | sort
    sys --failed --no-legend --plain | sort
}
check_osk() {
    sys is-active -q "$unit" && [ "$(prop MainPID)" = "$pid" ] && [ "$(prop NRestarts)" = 0 ] &&
        [ "$(owned)" = "u $pid" ] && [ "$(ps -eo comm | grep -cx phosh-osk-stevi)" = 1 ] &&
        [ "$(sha /proc/"$pid"/exe)" = "$1" ]
}
check_scene() {
    [ "$(loginctl show-session "$sess" -p LockedHint --value)" = no ] || fail locked
    [ "$(loginctl show-seat seat0 -p ActiveSession --value)" = "$sess" ] || fail seat
    [ "$(proc phoc)" = "$phoc" ] && [ "$(proc phosh)" = "$phosh" ] || fail desktop
    [ "$(prop MainPID)" = "$pid" ] && [ "$(prop NRestarts)" = 0 ] || fail restarted
    focus || fail focus
    [ "$(visible)" = "b $2" ] || fail "visibility $2"
    actual=$(geom) || fail output
    [ "$actual" = "$1 3.199219" ] || fail "geometry: $actual"
    [ "$(rotation_lock)" = true ] && [ "$(source_list)" = "[('xkb', 'us')]" ] || fail settings
}
restore() {
    ret=$?
    trap - EXIT INT TERM HUP
    set +e
    bad=0
    echo "restore start rc=$ret"
    if [ -e "$out/capstarted" ]; then sys stop "$capunit" >/dev/null 2>&1 || :; fi
    if [ -e "$out/foot1" ]; then sys stop "$foot1" >/dev/null 2>&1 || :; sleep 1; fi
    if [ -e "$out/foot2" ]; then sys stop "$foot2" >/dev/null 2>&1 || :; sleep 1; fi
    if [ -e "$out/override" ]; then
        u rm -f -- "$drop" || bad=1
        sys daemon-reload && sys restart "$unit" || bad=1
        sleep 2
        pid=$(prop MainPID)
        check_osk "$origsha" || bad=1
    fi
    if [ -s "$out/orientation" ]; then
        orig=$(head -1 "$out/orientation")
        transform "$orig" || bad=1
        sleep 2
        [ "$(geom)" = "$orig 3.199219" ] || bad=1
    fi
    if [ -e "$out/lab" ]; then
        # Keep raw evidence in root's private directory; never follow user symlinks.
        for dir in "$lab"/*-run; do
            [ -d "$dir" ] || continue
            dest=$out/${dir##*/}
            mkdir -p "$dest"
            for f in "$dir"/*.log; do
                [ -f "$f" ] && [ ! -L "$f" ] || continue
                cp -P "$f" "$dest/" || bad=1
            done
            if [ -d "$dir/capture" ]; then
                mkdir -p "$dest/capture"
                for f in "$dir/capture"/*; do
                    [ -f "$f" ] && [ ! -L "$f" ] || continue
                    cp -P "$f" "$dest/capture/" || bad=1
                done
            fi
        done
        if [ -f "$lab/foot.log" ]; then cp -P "$lab/foot.log" "$out/" || bad=1; fi
        u rm -rf -- "$lab" || bad=1
        [ ! -e "$lab" ] && [ ! -e "$drop" ] || bad=1
    fi
    if [ -e "$out/new-dropdir" ]; then u rmdir "$dropdir" || bad=1; fi
    if [ -e "$out/new-userdir" ]; then u rmdir "$rt/systemd/user" || bad=1; fi
    if [ -e "$out/ready" ]; then
        state >"$out/post.txt" || bad=1
        invariants >"$out/after" || bad=1
        cmp "$out/before" "$out/after" || bad=1
        [ "$(owned)" = "u $(prop MainPID)" ] || bad=1
        journalctl -b -q --no-pager --after-cursor="$first" _PID="$phoc" -o short-monotonic >"$out/phoc.log" || bad=1
        journalctl -b -q --no-pager --after-cursor="$first" SYSLOG_IDENTIFIER=systemd-coredump -o short-monotonic | wc -l >"$out/core-count"
        [ "$(head -1 "$out/core-count")" = 0 ] || ret=1
    fi
    echo "restore_bad=$bad experiment_rc=$ret"
    [ "$bad" = 0 ] || exit 1
    touch "$base/restored"
    exit "$ret"
}
trap restore EXIT
trap 'exit 130' INT TERM HUP
phoc=$(proc phoc); phosh=$(proc phosh)
[ "$(ps -eo comm | grep -cx phoc)" = 1 ] && [ "$(ps -eo comm | grep -cx phosh)" = 1 ] || fail desktop
[ -S "$rt/wayland-0" ] && [ "$(stat -c %u:%a "$rt")" = "$uid:700" ] || fail runtime
[ "$(loginctl show-session "$sess" -p LockedHint --value)" = no ] || fail locked
[ "$(loginctl show-session "$sess" -p Class --value)" = user ] || fail class
[ "$(dpkg-query -W -f='${Version}' phoc)" = 0.59.0-1 ] || fail phoc
[ "$(dpkg-query -W -f='${Version}' libgtk-3-0t64)" = 3.24.52-3 ] || fail gtk
[ "$(sha /proc/"$phoc"/exe)" = 0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882 ] || fail phoc-sha
[ "$(source_list)" = "[('xkb', 'us')]" ] && [ "$(rotation_lock)" = true ] || fail settings
[ "$(visible)" = 'b false' ] || fail original-visibility
[ "$(prop ExecStart | cut -d';' -f1-2)" = '{ path=/usr/bin/phosh-osk-stevia ; argv[]=/usr/bin/phosh-osk-stevia --allow-replacement ' ] || fail argv
origsha=$(sha /usr/bin/phosh-osk-stevia); pid=$(prop MainPID)
check_osk "$origsha" || fail original
state >"$out/pre.txt"
invariants >"$out/before"
first=$(cursor)
touch "$out/ready"
[ ! -e "$lab" ] && [ ! -e "$drop" ] && [ ! -L "$drop" ] || fail collision
findmnt -no OPTIONS -T "$rt" >"$out/mount"
if grep -qw noexec "$out/mount"; then fail noexec; fi
u mkdir -m700 "$lab"
touch "$out/lab"
for a in A C; do
    u mkdir -m700 "$lab/$a"
    install -o "$uid" -m700 "$a" "$lab/$a/phosh-osk-stevia"
    [ "$(sha "$lab/$a/phosh-osk-stevia")" = "$(awk -v a="$a" '$2==a{print $1}' files.sha256)" ] || fail "$a sha"
    u ldd "$lab/$a/phosh-osk-stevia" >"$out/$a.ldd"
    if grep -q 'not found' "$out/$a.ldd"; then fail ldd; fi
done
sha256sum --strict -c files.sha256 >"$out/hashes"
install -o "$uid" -m600 gschemas.compiled "$lab/gschemas.compiled"
[ "$(sha "$lab/gschemas.compiled")" = "$(sha gschemas.compiled)" ] || fail schema
if [ "$mode" = capture ]; then
    sha256sum --strict -c tools.sha256 >"$out/tools-hash" || fail tools-sha
    install -o "$uid" -m700 jitter-capture "$lab/jitter-capture"
    [ "$(sha "$lab/jitter-capture")" = "$(awk '$2=="jitter-capture"{print $1}' tools.sha256)" ] || fail jitter-sha
fi
migration=$(u env GSETTINGS_SCHEMA_DIR="$lab" gsettings get mobi.phosh.osk schema-migration)
echo "$migration" >"$out/migration"
[ "${migration#uint32 }" -gt 0 ] || fail migration
if [ ! -d "$rt/systemd/user" ]; then u mkdir -m700 "$rt/systemd/user"; touch "$out/new-userdir"; fi
if [ ! -d "$dropdir" ]; then u mkdir -m700 "$dropdir"; touch "$out/new-dropdir"; fi
[ "$(stat -c %u "$dropdir")" = "$uid" ] && [ "$(realpath "$dropdir")" = "$dropdir" ] || fail dropdir
u busctl --user call org.gnome.ScreenSaver /org/gnome/ScreenSaver org.gnome.ScreenSaver SetActive b false
sleep 1
# LockedHint is false even on the real phosh lockscreen; require the explicit SA answer.
if [ "$(screensaver)" != 'b false' ]; then
    u busctl --user call org.gnome.ScreenSaver /org/gnome/ScreenSaver org.gnome.ScreenSaver SetActive b false
    sleep 2
fi
[ "$(screensaver)" = 'b false' ] || fail locked
[ "$(loginctl show-session "$sess" -p LockedHint --value)" = no ] || fail locked
u wlr-randr >"$out/awake.txt"
geometry=$(geom) || fail awake
echo "${geometry% *}" >"$out/orientation"
transform normal
sleep 1
[ "$(geom)" = 'normal 3.199219' ] || fail normal
startfoot() {
    funit=$1; markfile=$2; shift 2
    u systemd-run --user -q --collect --unit="$funit" -p RuntimeMaxSec=16min "$@" \
        /usr/bin/foot --app-id="$app" --title="$tag" --working-directory=/tmp /usr/bin/sleep 950
    touch "$out/$markfile"
    i=0
    while ! focus; do
        i=$((i+1)); [ "$i" -le 10 ] || {
            { u wlrctl toplevel list; echo screensaver=$(screensaver); } >"$out/foot-windows" 2>&1 || :
            fail foot
        }
        sys is-active -q "$funit" || fail foot-unit
        u wlrctl toplevel focus "app_id:$app" >/dev/null 2>&1 || :
        sleep 1
    done
    sleep 1
    echo "foot=$(sys show "$funit" -p MainPID --value)" >>"$out/feet"
}
startfoot "$foot1" foot1
# Each block starts from a new OSK process. Keep layout diagnostics identical in
# both arms, and enable protocol logging only for explicitly traced blocks.
launch() {
    arm=$1; trace=$2; name=$3-run
    echo "$(utc) BEGIN $name trace=$trace"
    dest=$out/$name; log=$lab/$name
    mkdir "$dest"; u mkdir -m700 "$log"
    bin=$lab/$arm/phosh-osk-stevia
    focus || fail focus
    [ "$(geom)" = 'normal 3.199219' ] || fail normal
    {
        printf '[Service]\nExecStart=\nExecStart=%s --allow-replacement\n' "$bin"
        printf 'Environment=GSETTINGS_SCHEMA_DIR=%s\n' "$lab"
        printf 'Environment="G_MESSAGES_DEBUG=pos-input-surface phosh-layer-surface"\n'
        if [ "$trace" = 1 ]; then echo Environment=WAYLAND_DEBUG=client; fi
        printf 'StandardOutput=append:%s/layout.log\nStandardError=append:%s/osk.log\n' "$log" "$log"
    } >"$dest/override.conf"
    touch "$out/override"
    u tee "$drop" <"$dest/override.conf" >/dev/null
    cmp "$dest/override.conf" "$drop"
    sys daemon-reload
    prop DropInPaths | grep -Fq "$drop" || fail drop-in
    prop ExecStart | grep -Fq "argv[]=$bin --allow-replacement ;" || fail ExecStart
    sys cat "$unit" | grep -E '^(ExecStart|StandardOutput|StandardError)=' >"$dest/effective"
    sys restart "$unit"
    pid=$(prop MainPID)
    sleep 1
    check_osk "$(sha "$bin")" || fail exe
    tr '\0' '\n' <"/proc/$pid/environ" | grep -E '^(POS_DEBUG|WAYLAND_DEBUG|GSETTINGS_SCHEMA_DIR|WAYLAND_DISPLAY|G_MESSAGES_DEBUG)=' >"$dest/env"
    grep -Fxq "GSETTINGS_SCHEMA_DIR=$lab" "$dest/env" || fail schema-dir
    grep -Fxq POS_DEBUG=force-completion "$dest/env" || fail options
    grep -Fxq WAYLAND_DISPLAY=wayland-0 "$dest/env" || fail display
    [ "$(grep -c '^WAYLAND_DEBUG=' "$dest/env" || :)" = "$trace" ] || fail debug
    if [ "$trace" = 1 ]; then grep -Fxq WAYLAND_DEBUG=client "$dest/env" || fail debug; fi
    printf 'start\t0\n' >"$dest/steps.tsv"
    sleep 4
    check_scene normal true
    grep 'Switched to layout' "$log/layout.log" | tail -1 | grep -Eq "'(Terminal|终端)'" || fail layout
    grep 'Configured osk' "$log/layout.log" | tail -1 | grep -Eo '595x[0-9]+' >"$dest/size" || fail height
    printf '%s %s %s %s\n' "$pid" "$(sha /proc/"$pid"/exe)" "$(prop NRestarts)" "$(head -1 "$dest/size")" >"$dest/identity"
    cpu=$(prop CPUUsageNSec)
    begin=$(cursor)
    echo "$begin" >"$dest/begin"
    opened=$(mono)
    printf 'step\tstart\tutc\trc\tend\tactual\tscale\tvisible\tpid\n' >"$dest/actions.tsv"
}
mark() {
    bytes=$(wc -c <"$log/osk.log")
    printf '%s\t%s\n' "$1" "$bytes" >>"$dest/steps.tsv"
}
watch() {
    journalctl -b -q --no-pager --after-cursor="$begin" _PID="$phoc" -o short-monotonic >"$dest/phoc.log"
    if grep -Eiq 'protocol error|error in client communication|invalid buffer|not divisible|segmentation fault' "$dest/phoc.log" ||
        grep -Eiq 'wl_display#[0-9]+\.error\(|protocol error|not divisible|assertion failed' "$log/osk.log"; then fail protocol; fi
    if [ "$arm" = C ] && grep -Eq 'Timeout \(3000ms\)|phoc_layout_transaction_notify_layer_configured: assertion' "$dest/phoc.log"; then fail "C transaction $name"; fi
}
step() {
    label=$1; target=$2; show=$3; delay=$4
    printf '%s begin %s\n' "$label" "$(cursor)" >>"$dest/cursors"
    mark "$label"; t0=$(mono); wall=$(utc); rc=0
    case $label in
        hide|remap) u busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b "$show" || rc=$?;;
        key*)
            # Terminal row 1, third key, paired with the isolated 595x950 test.
            # device-ctl touch_native normal: round((149,778) * 3.199219).
            focus && [ "$(visible)" = 'b true' ] && [ "$(geom)" = 'normal 3.199219' ] || fail key-target
            u env VS_W=1904 VS_H=3040 uinput-touch tap 477 2489 || rc=$?;;
        *) transform "$target" || rc=$?;;
    esac
    [ "$rc" = 0 ] || fail "$label rc=$rc"
    # Leave room for readback on the same device; schedule from the actual start.
    sleep "$(awk -v t="$t0" -v n="$(mono)" -v d="$delay" 'BEGIN{x=t+d-n-0.38; if(x<0)x=0; printf "%.3f\n",x}')"
    check_scene "$target" "$show"
    watch
    printf '%s end %s\n' "$label" "$(cursor)" >>"$dest/cursors"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$label" "$t0" "$wall" "$rc" "$(mono)" "${actual% *}" "${actual#* }" "$show" "$pid" >>"$dest/actions.tsv"
    sleep "$(awk -v t="$t0" -v n="$(mono)" -v d="$delay" 'BEGIN{x=t+d-n; if(x<0)x=0; printf "%.3f\n",x}')"
}
endrun() {
    cpu_end=$(prop CPUUsageNSec)
    echo "$opened $(mono) $cpu $cpu_end" >"$dest/cpu"
    sleep 3.6
    check_scene normal true
    check_osk "$(sha "$bin")" || fail changed
    mark stop
    watch
    cursor >"$dest/end"
    to=$(grep -c 'Timeout (3000ms)' "$dest/phoc.log" || :)
    as=$(grep -c 'phoc_layout_transaction_notify_layer_configured: assertion' "$dest/phoc.log" || :)
    echo "$(utc) END $name timeout=$to assert=$as cpu_ns=$((cpu_end-cpu))"
    touch "$dest/done"
}
rotate() {
    launch "$1" "$2" "$1-$3"
    i=0
    for t in $4; do step "$i-$t" "$t" true "$5"; i=$((i+1)); done
    endrun
}
start_capture() {
    capdir=$log/capture
    u mkdir -m700 "$capdir" || fail capture-mkdir
    if sys is-active -q "$capunit" 2>/dev/null; then fail capture-collision; fi
    u systemd-run --user -q --collect --unit="$capunit" -p RuntimeMaxSec=90 \
        -p "StandardOutput=append:$capdir/capture.log" \
        -p "StandardError=append:$capdir/capture.log" \
        -- "$lab/jitter-capture" --out-dir "$capdir" --duration 34 --max-frames 0 \
           --sha fingerprint --dump none || fail capture-start
    touch "$out/capstarted"
    i=0
    while [ ! -s "$capdir/capture-meta.tsv" ]; do
        i=$((i+1)); [ "$i" -le 50 ] || fail capture-meta; sleep 0.1
    done
    sys is-active -q "$capunit" || fail capture-unit
    echo "$(utc) CAPTURE START $name" >"$dest/capture-window"
}
check_capture() {
    i=0
    while sys is-active -q "$capunit" 2>/dev/null; do
        i=$((i+1)); [ "$i" -le 100 ] || fail capture-timeout; sleep 0.5
    done
    sys is-active -q "$capunit" 2>/dev/null && fail capture-still-running
    capdir=$log/capture
    [ -s "$capdir/frames.tsv" ] || fail capture-noframes
    [ "$(wc -l < "$capdir/frames.tsv")" -gt 1 ] || fail capture-noframes
    if grep -q '^FAILED' "$capdir/frames.tsv"; then fail capture-failed; fi
    grep -Fxq frame_clock=CLOCK_MONOTONIC "$capdir/capture-meta.tsv" || fail capture-meta
    grep -Fq 'failures=0' "$capdir/capture-meta.tsv" || fail capture-meta-failures
    grep -Eq '^n_frames=[1-9][0-9]*$' "$capdir/capture-meta.tsv" || fail capture-nframes
    echo "$(utc) CAPTURE END $name frames=$(($(wc -l < "$capdir/frames.tsv")-1))" >>"$dest/capture-window"
}
rotate_cap() {
    launch "$1" 0 "$1-$3"
    if [ "$2" = 1 ]; then
        start_capture
        sleep 1
    fi
    i=0
    for t in $4; do step "$i-$t" "$t" true "$5"; i=$((i+1)); done
    endrun
    if [ "$2" = 1 ]; then check_capture; fi
}
keys8() {
    grep -Eq '^595x24[0-9]$' "$dest/size" || fail key-geometry
    before=$(grep -Ec 'zwp_text_input_v3#[0-9]+\.commit_string\("e"\)' "$lab/foot.log" || :)
    for i in 1 2 3 4 5 6 7 8; do
        step "key$i" normal true 1.2
        sent=$(grep -Ec 'zwp_input_method_v2#[0-9]+\.commit_string\("e"\)' "$log/osk.log" || :)
        seen=$(grep -Ec 'zwp_text_input_v3#[0-9]+\.commit_string\("e"\)' "$lab/foot.log" || :)
        echo "$i $sent $((seen-before))" >>"$dest/keys"
        [ "$sent" = "$i" ] && [ "$((seen-before))" = "$i" ] || fail "input $i"
    done
    endrun
}
forward='90 270 normal 90 normal 180 normal 270 90 180 normal'
reverse='180 90 270 normal 180 normal 90 normal 270 90 normal'
case $mode in
    smoke)
        rotate A 0 smoke '90 270 normal' 3.5
        if [ ! -e "$out/foot2" ]; then
            sys stop "$foot1"; sleep 1
            startfoot "$foot2" foot2 --setenv=WAYLAND_DEBUG=client -p "StandardError=append:$lab/foot.log"
        fi
        launch A 1 A-trace
        step hide normal false 3.5
        step hidden90 90 false 3.5
        step remap 90 true 3.5
        step visible0 normal true 3.5
        endrun
        launch C 1 C-keys
        keys8
        exit 0;;
    matrix)
        for a in A C; do rotate "$a" 0 base1 "$forward" 3.5; done
        for a in C A; do rotate "$a" 0 base2 "$forward" 3.5; done
        for a in A C; do rotate "$a" 1 forward "$forward" 3.5; done
        for a in C A; do rotate "$a" 1 reverse "$reverse" 3.5; done
        for a in A C; do rotate "$a" 1 fast "$reverse" 1.5; done
        exit 0;;
    capture)
        capseq='90 normal 180 270 180 normal'
        while read -r arm cap name; do
            [ -n "$arm" ] || continue
            rotate_cap "$arm" "$cap" "$name" "$capseq" 4.2
        done <<'EOF'
A 0 off1
C 0 off1
A 1 on1
C 1 on1
C 0 off2
A 0 off2
C 1 on2
A 1 on2
EOF
        exit 0;;
    life) :;;
    *) fail mode;;
esac
# Trace the receiving client only in the separate life/key blocks.
sys stop "$foot1"; sleep 1
startfoot "$foot2" foot2 --setenv=WAYLAND_DEBUG=client -p "StandardError=append:$lab/foot.log"
for pair in A1 C1 C2 A2; do
    a=${pair%?}
    launch "$a" 1 "$a-life${pair#?}"
    step hide normal false 3.5
    step hidden90 90 false 3.5
    step remap 90 true 3.5
    step visible0 normal true 3.5
    endrun
    launch "$a" 1 "$a-keys${pair#?}"
    keys8
done
