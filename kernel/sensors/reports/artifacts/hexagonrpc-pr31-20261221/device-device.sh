#!/bin/sh
# hexagonrpc PR #31 (7eeb885) 上机实验 — 设备侧 POSIX sh（由 host wrapper 经 device-ctl put 下发）
# 基线：elden-sensorspd disabled/inactive、hexagonrpcd* masked、同 boot 尚未 attach。
# 注意：同一 boot 只允许 attach 一次（PITFALLS #741）；本脚本不 reboot。
set -u

BIN=/usr/local/bin/hexagonrpcd-patched
ROOT=/var/lib/hrpcd-root
OVL=/var/lib/hexagonrpc
BK=/var/lib/hrpcd-pr31-20261221
PHASE=${1:-status}

die() { echo "ERR: $*" >&2; exit 1; }
say() { echo "== $*"; }
sha_of() { sha256sum "$1" | cut -d' ' -f1; }
svc_active() { systemctl is-active --quiet "$1" 2>/dev/null; }
boot_id() { cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo unknown; }

phase_status() {
	say "boot_id=$(boot_id)"
	uptime 2>/dev/null || true
	echo "sensorspd_enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)"
	echo "sensorspd_active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)"
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	echo "failed=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	if [ -f "$BIN" ]; then
		ls -l "$BIN"
		echo "bin_sha=$(sha_of "$BIN")"
	else
		echo "bin=ABSENT"
	fi
	if [ -f "$ROOT/sensors/sns_reg.conf" ]; then
		echo "sns_reg_conf_sha=$(sha_of "$ROOT/sensors/sns_reg.conf") size=$(stat -c %s "$ROOT/sensors/sns_reg.conf")"
	fi
	echo "root_files=$(find "$ROOT" -type f 2>/dev/null | wc -l)"
	for f in "$ROOT/sensors/registry/DIR" "$ROOT/sensors/registry/sns_reg_version"; do
		if [ -e "$f" ]; then
			echo "rootfile_present=$f size=$(stat -c %s "$f")"
		else
			echo "rootfile_absent=$f"
		fi
	done
	if [ -e "$OVL" ]; then
		echo "overlay_entries=$(find "$OVL" -type f 2>/dev/null | wc -l)"
		stat -c 'overlay_dir=%U:%G %a' "$OVL" 2>/dev/null || true
	else
		echo "overlay=ABSENT"
	fi
	echo "backup_exists=$([ -e "$BK" ] && echo yes || echo no)"
	echo "journal_entries_this_boot=$(journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null | grep -c . || true)"
	[ -e /dev/fastrpc-adsp ] && echo "fastrpc_node=present $(stat -c '%A %U:%G' /dev/fastrpc-adsp)" || echo "fastrpc_node=ABSENT"
	[ -r /sys/class/remoteproc/remoteproc0/state ] && echo "remoteproc0=$(cat /sys/class/remoteproc/remoteproc0/state)" || true
}

phase_prep() {
	say "preconditions"
	[ -f "$BIN" ] || die "missing $BIN"
	[ -d "$ROOT" ] || die "missing $ROOT"
	[ -e "$BK" ] && die "backup dir already exists: $BK (restore first or inspect manually)"
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "elden-sensorspd not disabled (refuse to touch non-baseline device)"
	! svc_active elden-sensorspd.service || die "elden-sensorspd already active"
	[ "$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)" = "masked" ] || die "hexagonrpcd.service not masked"
	[ -r /sys/class/remoteproc/remoteproc0/state ] || die "missing remoteproc0 state"
	[ "$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)" = "running" ] || die "remoteproc0 not running"
	[ -e /dev/fastrpc-adsp ] || die "missing /dev/fastrpc-adsp (wrong kernel/DT?)"
	[ -e "$OVL" ] && [ ! -d "$OVL" ] && die "$OVL exists but is not a directory (inspect manually)"
	# 2026-12-21 实测：boot 后 iio-sensor-proxy 会先于 attach 自起并在 90s 后自行退出；
	# 若它在 attach 窗口内仍活着，会抢在 sync 之前开传感器导致 HasProximity=false（B35 首跑仅此项红）。
	! svc_active iio-sensor-proxy.service || die "iio-sensor-proxy already active before prep (wait for boot-time instance to exit or stop it)"
	if journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null | grep -q .; then
		die "elden-sensorspd already has journal entries this boot: same-boot second attach forbidden (#741); reboot or use next boot"
	fi

	say "backup manifest + binary + overlay + two -R files"
	mkdir -p "$BK" || die "mkdir $BK failed"
	boot_id > "$BK/boot-id.before"
	cp -a "$BIN" "$BK/hexagonrpcd-patched.bak" || die "backup binary failed"
	sha_of "$BK/hexagonrpcd-patched.bak" > "$BK/bin.before.sha"
	(cd "$ROOT" && find . -type f -exec sha256sum {} + | LC_ALL=C sort -k2) > "$BK/root-manifest.before" || die "root manifest failed"
	echo "root_manifest_files=$(wc -l < "$BK/root-manifest.before")"
	if [ -e "$OVL" ]; then
		mv "$OVL" "$BK/overlay.bak" || die "backup overlay failed"
		echo "overlay_backup=$(find "$BK/overlay.bak" -type f 2>/dev/null | wc -l)"
	else
		touch "$BK/overlay.absent"
		echo "overlay_was_absent=1"
	fi
	for f in "$ROOT/sensors/registry/DIR" "$ROOT/sensors/registry/sns_reg_version"; do
		base=$(basename "$f")
		if [ -e "$f" ]; then
			cp -a "$f" "$BK/root-$base.bak" || die "backup $f failed"
			rm -f "$f" || die "remove $f failed"
			echo "removed_from_R=$f"
		else
			touch "$BK/root-$base.absent"
			echo "already_absent_from_R=$f"
		fi
	done
	mkdir -p "$OVL" && chown fastrpc:fastrpc "$OVL" && chmod 0755 "$OVL" || die "create empty overlay failed"
	echo "overlay_ready=0 files owner=$(stat -c '%U:%G %a' "$OVL")"
	[ "$(find "$OVL" -type f 2>/dev/null | wc -l)" = "0" ] || die "overlay not empty"
	echo "PREP_DONE"
}

phase_prep_verify() {
	[ -d "$BK" ] || die "missing backup dir"
	new_sha=${EXPECT_NEW_SHA:-}
	[ -n "$new_sha" ] || die "EXPECT_NEW_SHA not provided"
	got=$(sha_of "$BIN")
	[ "$got" = "$new_sha" ] || die "deployed binary sha mismatch: got=$got want=$new_sha"
	ls -l "$BIN"
	echo "bin_sha=$got"
	# smoke: usage path must not fail with loader/ELF error
	out=$(timeout -k 3 8 "$BIN" -h 2>&1 || true)
	printf '%s\n' "$out" | head -3
	if printf '%s\n' "$out" | grep -qi 'invalid ELF header\|error while loading shared libraries'; then
		die "deployed binary failed to load"
	fi
	[ "$(sha_of "$BK/hexagonrpcd-patched.bak")" = "$(cat "$BK/bin.before.sha")" ] || die "old binary backup changed"
	echo "PREP_VERIFY_OK old_sha=$(cat "$BK/bin.before.sha") new_sha=$got"
}

phase_attach() {
	[ -d "$BK" ] || die "missing backup dir (run prep first)"
	[ -f "$BK/boot-id.before" ] || die "missing boot-id.before"
	before_boot=$(cat "$BK/boot-id.before")
	now_boot=$(boot_id)
	[ "$before_boot" = "$now_boot" ] || die "boot_id changed before attach: before=$before_boot now=$now_boot (device rebooted/crashed)"
	! svc_active elden-sensorspd.service || die "elden-sensorspd already active before start"

	say "start elden-sensorspd (single attach; keep disabled)"
	start_ts=$(date +%s)
	echo "start_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	timeout -k 5 30 systemctl start elden-sensorspd.service || die "systemctl start failed"
	echo "start_utc_done=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	sleep 12

	say "check device still alive + service state"
	now_boot=$(boot_id)
	if [ "$now_boot" != "$before_boot" ]; then
		die "boot_id changed after start: before=$before_boot now=$now_boot (device reset/crash)"
	fi
	uptime 2>/dev/null || true
	systemctl show elden-sensorspd.service -p ActiveState -p SubState -p Result -p NRestarts -p ExecMainStatus -p ExecMainStartTimestamp 2>/dev/null || true
	ps -eo pid,user,comm,args 2>/dev/null | grep '[h]exagonrpcd' || true

	say "journal since start"
	journalctl -u elden-sensorspd.service -b --no-pager --since "@$start_ts" 2>/dev/null | tee /tmp/hrpcd-journal-attach.log
	for pat in \
		"Could not open /mnt/vendor/persist/sensors/registry/sns_reg_version" \
		"Could not open /mnt/vendor/persist/sensors/registry/parsed_file_list.csv" \
		"Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing" \
		"sns_registry_4" "crash detected" "fatal error received" "PDM:"; do
		n=$(grep -cF -- "$pat" /tmp/hrpcd-journal-attach.log || true)
		echo "$n :: $pat"
	done

	say "overlay files + sizes"
	find "$OVL" -type f -printf '%s %p\n' 2>/dev/null | sort -k2 || true
	find "$OVL" -type d -printf 'D %p\n' 2>/dev/null | sort -k2 || true
	for spec in \
		"$OVL/mnt/vendor/persist/sensors/cam_registry_dump.txt:>0" \
		"$OVL/mnt/vendor/persist/sensors/registry/fstempfile:>0" \
		"$OVL/mnt/vendor/persist/sensors/registry/parsed_file_list.csv:>0" \
		"$OVL/mnt/vendor/persist/sensors/registry/registry/DIR:3" \
		"$OVL/mnt/vendor/persist/sensors/registry/sns_reg_version:9"; do
		f=${spec%:*}; exp=${spec##*:}
		if [ -f "$f" ]; then
			sz=$(stat -c %s "$f")
			if [ "$exp" = ">0" ]; then
				[ "$sz" -gt 0 ] && echo "ok size=$sz $f" || { echo "FAIL size=$sz $f"; ATTACH_OK=0; }
			else
				[ "$sz" = "$exp" ] && echo "ok size=$sz $f" || { echo "FAIL size=$sz want=$exp $f"; ATTACH_OK=0; }
			fi
		else
			echo "FAIL missing $f"; ATTACH_OK=0
		fi
	done

	say "sensorproxy sync + sensors"
	if timeout -k 5 190 systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service; then
		echo "sync_rc=0"
	else
		echo "sync_rc=$?"; ATTACH_OK=0
	fi
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	for p in HasAccelerometer HasAmbientLight HasProximity; do
		v=$(busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p" 2>&1 || true)
		echo "$p: $v"
		case "$v" in *"b true"*) ;; *) ATTACH_OK=0 ;; esac
	done
	echo "--- accelerometer samples"
	timeout -k 3 12 ssccli --sensor accelerometer --timeout 3 2>&1 | head -5 | tee /tmp/hrpcd-ssccli.log
	cnt=$(grep -c 'Accelerometer sensor measurement' /tmp/hrpcd-ssccli.log || true)
	echo "accelerometer_lines=$cnt"
	[ "$cnt" -ge 1 ] || ATTACH_OK=0
	echo "failed_count=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	[ "$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)" = "0" ] || ATTACH_OK=0
	echo "remoteproc0=$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null || echo unknown)"

	# archive overlay for host evidence (best effort)
	tar -cf /tmp/hrpcd-overlay-after.tar -C "$OVL" . 2>/dev/null || true

	# re-check journal expected-absent counters after sync
	journalctl -u elden-sensorspd.service -b --no-pager --since "@$start_ts" 2>/dev/null > /tmp/hrpcd-journal-attach.log
	for pat in \
		"Could not open /mnt/vendor/persist/sensors/registry/sns_reg_version" \
		"Could not open /mnt/vendor/persist/sensors/registry/parsed_file_list.csv" \
		"Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing" \
		"sns_registry_4" "crash detected" "fatal error received" "PDM:"; do
		n=$(grep -cF -- "$pat" /tmp/hrpcd-journal-attach.log || true)
		[ "$n" = "0" ] || ATTACH_OK=0
	done
	[ "$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)" = "active" ] || ATTACH_OK=0
	[ "$(systemctl show -p NRestarts --value elden-sensorspd.service 2>/dev/null)" = "0" ] || ATTACH_OK=0

	if [ "${ATTACH_OK:-1}" = "1" ]; then
		echo "ATTACH_RESULT=PASS"
		return 0
	else
		echo "ATTACH_RESULT=FAIL"
		return 1
	fi
}

phase_restore() {
	say "stop services"
	systemctl stop elden-sensorspd.service elden-sensorproxy-sync.service iio-sensor-proxy.service >/dev/null 2>&1 || true
	systemctl reset-failed elden-sensorspd.service >/dev/null 2>&1 || true

	if [ ! -d "$BK" ]; then
		die "missing backup dir $BK; cannot restore baseline automatically"
	fi

	say "restore binary"
	if [ -f "$BK/hexagonrpcd-patched.bak" ]; then
		cp -a "$BK/hexagonrpcd-patched.bak" "$BIN" || die "restore binary failed"
		chmod 0755 "$BIN" || true
		want=$(cat "$BK/bin.before.sha")
		got=$(sha_of "$BIN")
		[ "$want" = "$got" ] || die "restored binary sha mismatch: want=$want got=$got"
		echo "binary_restored sha=$got"
	else
		die "missing $BK/hexagonrpcd-patched.bak"
	fi

	say "restore two -R files"
	for f in "$ROOT/sensors/registry/DIR" "$ROOT/sensors/registry/sns_reg_version"; do
		base=$(basename "$f")
		if [ -f "$BK/root-$base.bak" ]; then
			cp -a "$BK/root-$base.bak" "$f" || die "restore $f failed"
			echo "restored=$f size=$(stat -c %s "$f")"
		elif [ -f "$BK/root-$base.absent" ]; then
			rm -f "$f"
			echo "kept_absent=$f"
		else
			die "no backup/marker for $f"
		fi
	done

	say "restore overlay"
	if [ -d "$OVL" ]; then
		rm -rf "$OVL" || die "remove test overlay failed"
	fi
	if [ -d "$BK/overlay.bak" ]; then
		mv "$BK/overlay.bak" "$OVL" || die "restore overlay backup failed"
		chown -R fastrpc:fastrpc "$OVL" 2>/dev/null || true
		echo "overlay_restored files=$(find "$OVL" -type f 2>/dev/null | wc -l)"
	elif [ -f "$BK/overlay.absent" ]; then
		echo "overlay_left_absent=1"
	else
		die "no overlay backup/marker"
	fi

	say "verify -R manifest unchanged"
	(cd "$ROOT" && LC_ALL=C sha256sum -c "$BK/root-manifest.before" > /tmp/hrpcd-manifest-check.log 2>&1)
	mrc=$?
	mok=$(grep -c ': OK$' /tmp/hrpcd-manifest-check.log || true)
	mfail=$(grep -vc ': OK$' /tmp/hrpcd-manifest-check.log || true)
	echo "manifest_rc=$mrc ok=$mok fail=$mfail"
	[ "$mrc" = "0" ] || { head -20 /tmp/hrpcd-manifest-check.log; die "restored -R tree differs from backup manifest"; }

	say "verify baseline state"
	echo "sensorspd_enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)"
	echo "sensorspd_active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)"
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	echo "hexagonrpcd_enabled=$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)"
	echo "failed_count=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	ls -l "$BIN"
	echo "restored_bin_sha=$(sha_of "$BIN")"
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "sensorspd not disabled after restore"
	! svc_active elden-sensorspd.service || die "sensorspd still active after restore"
	[ "$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)" = "masked" ] || die "hexagonrpcd not masked after restore"
	! svc_active iio-sensor-proxy.service || die "iio-sensor-proxy still active after restore"

	say "clean temp files + backup dir"
	rm -f /tmp/hrpcd-pr31-device-test.sh /tmp/hrpcd-test_overlay /tmp/hrpcd-overlay-after.tar /tmp/hrpcd-journal-attach.log /tmp/hrpcd-ssccli.log /tmp/hrpcd-manifest-check.log
	rm -rf "$BK" || die "clean backup dir failed"
	echo "RESTORE_OK"
}

case "$PHASE" in
	status) phase_status ;;
	prep) phase_prep ;;
	prep-verify) phase_prep_verify ;;
	attach) ATTACH_OK=1; phase_attach ;;
	restore) phase_restore ;;
	*) die "unknown phase: $PHASE" ;;
esac
