#!/bin/sh
# hexagonrpc PR #31 clean-rework (0caaeaa) 上机 + 畸形 RPC 专项 — 设备侧 POSIX sh（由 host wrapper 经 device-ctl put 下发）
# 复用 20261224 重构轮的 snapshot/env-enter/prep/attach/restore/env-restore 流程，
# 新增 phase `malformed`：在 patched 服务运行中执行 aarch64 静态 listener 畸形 RPC 桩测
# （main 矩阵 + 2 个诊断 probe）并复核服务存活/泄漏判据（NRestarts/PID/failed/journal 反例串）。
# 测试基线：elden-sensorspd disabled/inactive、hexagonrpcd* masked、同 boot 尚未 attach。
# 注意：同一 boot 只允许 attach 一次（PITFALLS #741）；本脚本自身不 reboot（由 host wrapper 触发并校验新 boot）。
#
# 阶段：
#   status / snapshot / baseline-enter / baseline-verify /
#   prep / prep-verify / attach / malformed / restore /
#   baseline-restore / baseline-restore-verify
# 目录约定（本轮唯一，避免与旧备份冲突）：
#   BK   = /var/lib/hrpcd-pr31-rework-20261226            prep 的备份（restore 后删除）
#   SNAP = /var/lib/hrpcd-pr31-rework-20261226-snapshot   改设备前的只读快照（baseline-restore-verify 成功后删除）
set -u

BIN=/usr/local/bin/hexagonrpcd-patched
ROOT=/var/lib/hrpcd-root
OVL=/var/lib/hexagonrpc
BK=/var/lib/hrpcd-pr31-rework-20261226
SNAP=/var/lib/hrpcd-pr31-rework-20261226-snapshot
PHASE=${1:-status}

die() { echo "ERR: $*" >&2; exit 1; }
say() { echo "== $*"; }
sha_of() { sha256sum "$1" | cut -d' ' -f1; }
svc_active() { systemctl is-active --quiet "$1" 2>/dev/null; }
boot_id() { cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo unknown; }
hex_masked_ok() {
	for u in hexagonrpcd.service hexagonrpcd-adsp-sensorspd.service; do
		[ "$(systemctl is-enabled "$u" 2>/dev/null || true)" = "masked" ] || return 1
	done
	return 0
}
state_env_get() { # state_env_get <file> <key>
	[ -f "$1" ] || { echo ""; return 0; }
	sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1
}

phase_status() {
	say "boot_id=$(boot_id)"
	uname -r 2>/dev/null || true
	uptime 2>/dev/null || true
	echo "sensorspd_enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)"
	echo "sensorspd_active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)"
	echo "sync_enabled=$(systemctl is-enabled elden-sensorproxy-sync.service 2>/dev/null || true)"
	echo "sync_active=$(systemctl is-active elden-sensorproxy-sync.service 2>/dev/null || true)"
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	echo "hexagonrpcd_enabled=$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)"
	echo "hexagonrpcd_adsp_enabled=$(systemctl is-enabled hexagonrpcd-adsp-sensorspd.service 2>/dev/null || true)"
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
	echo "snapshot_exists=$([ -e "$SNAP" ] && echo yes || echo no)"
	echo "journal_entries_this_boot=$(journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null | grep -c . || true)"
	[ -e /dev/fastrpc-adsp ] && echo "fastrpc_node=present $(stat -c '%A %U:%G' /dev/fastrpc-adsp)" || echo "fastrpc_node=ABSENT"
	[ -r /sys/class/remoteproc/remoteproc0/state ] && echo "remoteproc0=$(cat /sys/class/remoteproc/remoteproc0/state)" || true
}

phase_snapshot() {
	[ -e "$SNAP" ] && die "snapshot dir already exists: $SNAP (inspect/remove manually before taking a new snapshot)"
	say "snapshot current device state (no functional change)"
	mkdir -p "$SNAP" || die "mkdir $SNAP failed"
	bid=$(boot_id)
	uts=$(uname -r 2>/dev/null || echo unknown)
	en_sensorspd=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)
	ac_sensorspd=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)
	en_sync=$(systemctl is-enabled elden-sensorproxy-sync.service 2>/dev/null || true)
	ac_iio=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)
	en_hex=$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)
	en_hexadsp=$(systemctl is-enabled hexagonrpcd-adsp-sensorspd.service 2>/dev/null || true)
	echo "$bid" > "$SNAP/boot-id.pre" || die "write boot-id.pre failed"
	echo "$uts" > "$SNAP/uts.pre" || die "write uts.pre failed"
	cat > "$SNAP/state.env" <<EOF
SNAP_BOOT_ID=$bid
SNAP_UTS=$uts
SNAP_SENSORSPD_ENABLED=$en_sensorspd
SNAP_SENSORSPD_ACTIVE=$ac_sensorspd
SNAP_SYNC_ENABLED=$en_sync
SNAP_IIO_ACTIVE=$ac_iio
SNAP_HEXAGONRPCD_ENABLED=$en_hex
SNAP_HEXAGONRPCD_ADSP_ENABLED=$en_hexadsp
EOF
	{
		echo "boot_id=$bid"
		echo "uts=$uts"
		echo "date_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		echo "uptime_sec=$(cut -d. -f1 /proc/uptime 2>/dev/null || echo unknown)"
		echo "sensorspd_enabled=$en_sensorspd"
		echo "sensorspd_active=$ac_sensorspd"
		echo "sync_enabled=$en_sync"
		echo "iio_active=$ac_iio"
		echo "hexagonrpcd_enabled=$en_hex"
		echo "hexagonrpcd_adsp_enabled=$en_hexadsp"
		echo "failed_count=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
		echo "journal_entries_this_boot=$(journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null | grep -c . || true)"
		echo "remoteproc0=$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null || echo unknown)"
		[ -e /dev/fastrpc-adsp ] && echo "fastrpc_adsp=present" || echo "fastrpc_adsp=ABSENT"
	} > "$SNAP/state.txt" || die "write state.txt failed"
	[ -f "$BIN" ] || die "missing $BIN"
	[ -d "$ROOT" ] || die "missing $ROOT"
	cp -a "$BIN" "$SNAP/hexagonrpcd-patched.bin" || die "snapshot binary failed"
	sha_of "$SNAP/hexagonrpcd-patched.bin" > "$SNAP/bin.sha" || die "write bin.sha failed"
	(cd "$ROOT" && find . -type f -exec sha256sum {} + | LC_ALL=C sort -k2) > "$SNAP/root-manifest.sha256" || die "snapshot root manifest failed"
	tar -cf "$SNAP/root.tar" -C "$ROOT" . || die "snapshot root tar failed"
	if [ -d "$OVL" ]; then
		(cd "$OVL" && find . -type f -exec sha256sum {} + | LC_ALL=C sort -k2) > "$SNAP/overlay-manifest.sha256" || true
		tar -cf "$SNAP/overlay.tar" -C "$OVL" . || die "snapshot overlay tar failed"
	else
		touch "$SNAP/overlay.absent"
	fi
	journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null > "$SNAP/sensorspd-journal-boot.log" || true
	echo "snapshot_root_files=$(wc -l < "$SNAP/root-manifest.sha256")"
	echo "snapshot_overlay_files=$(find "$OVL" -type f 2>/dev/null | wc -l)"
	echo "SNAPSHOT_DONE dir=$SNAP"
}

phase_baseline_enter() {
	[ -d "$SNAP" ] || die "missing snapshot dir $SNAP (run snapshot first)"
	[ -f "$SNAP/boot-id.pre" ] || die "missing $SNAP/boot-id.pre"
	hex_masked_ok || die "hexagonrpcd* not masked (refuse to touch)"
	boot_id > "$SNAP/boot-id.at-enter" || die "write boot-id.at-enter failed"
	cur_en=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)
	say "disable + stop elden-sensorspd (current enabled=$cur_en)"
	if [ "$cur_en" != "disabled" ]; then
		timeout -k 5 30 systemctl disable --now elden-sensorspd.service || die "systemctl disable --now elden-sensorspd failed"
	fi
	timeout -k 5 30 systemctl stop elden-sensorspd.service || true
	timeout -k 5 30 systemctl reset-failed elden-sensorspd.service || true
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "sensorspd not disabled after disable"
	! svc_active elden-sensorspd.service || die "sensorspd still active after stop"
	echo "pre_reboot_boot_id=$(cat "$SNAP/boot-id.pre")"
	echo "BASELINE_ENTER_DONE enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true) active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true); host must reboot and verify new boot"
}

phase_baseline_verify() {
	[ -d "$SNAP" ] || die "missing snapshot dir $SNAP"
	pre=$(cat "$SNAP/boot-id.at-enter" 2>/dev/null || true)
	[ -n "$pre" ] || pre=$(cat "$SNAP/boot-id.pre" 2>/dev/null || true)
	[ -n "$pre" ] || die "missing $SNAP/boot-id.at-enter"
	now=$(boot_id)
	[ "$pre" != "$now" ] || die "boot_id unchanged after baseline-enter: $now (device did not reboot)"
	uts_pre=$(cat "$SNAP/uts.pre" 2>/dev/null || true)
	uts_now=$(uname -r 2>/dev/null || echo unknown)
	if [ -n "$uts_pre" ] && [ "$uts_now" != "$uts_pre" ]; then
		die "kernel changed across baseline reboot: before=$uts_pre now=$uts_now"
	fi
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "sensorspd not disabled on new boot"
	! svc_active elden-sensorspd.service || die "sensorspd active on new boot"
	hex_masked_ok || die "hexagonrpcd* not masked on new boot"
	[ -r /sys/class/remoteproc/remoteproc0/state ] || die "missing remoteproc0 state"
	[ "$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)" = "running" ] || die "remoteproc0 not running"
	[ -e /dev/fastrpc-adsp ] || die "missing /dev/fastrpc-adsp (wrong kernel/DT?)"
	[ "$(systemctl is-enabled elden-sensorproxy-sync.service 2>/dev/null || true)" = "enabled" ] || die "elden-sensorproxy-sync not enabled"
	if [ -e "$BK" ]; then
		die "backup dir $BK already exists before prep"
	fi
	if journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null | grep -q .; then
		die "elden-sensorspd already has journal entries this boot: same-boot second attach forbidden (#741)"
	fi
	# boot 后 iio-sensor-proxy 会先自起并在 90s 左右退出；等待它退出，避免抢在 sync 前开传感器（12-21 首跑 B35）。
	waited=0
	max=${WAIT_IIO_SECS:-240}
	while svc_active iio-sensor-proxy.service && [ "$waited" -lt "$max" ]; do
		sleep 5
		waited=$((waited + 5))
	done
	if svc_active iio-sensor-proxy.service; then
		die "iio-sensor-proxy still active after ${max}s (wait for boot-time instance to exit)"
	fi
	echo "new_boot_id=$now uts=$uts_now iio_wait_secs=$waited"
	echo "failed_count=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	printf '%s\n' "$now" > "$SNAP/baseline-verified" || die "write baseline-verified failed"
	echo "BASELINE_VERIFY_OK"
}

phase_prep() {
	say "preconditions"
	[ -f "$BIN" ] || die "missing $BIN"
	[ -d "$ROOT" ] || die "missing $ROOT"
	[ -d "$SNAP" ] || die "missing snapshot dir $SNAP (run snapshot/baseline-enter/baseline-verify first)"
	[ -f "$SNAP/baseline-verified" ] || die "baseline not verified (run baseline-verify after fresh reboot)"
	pre=$(cat "$SNAP/boot-id.pre" 2>/dev/null || true)
	cur=$(boot_id)
	[ -n "$pre" ] && [ "$cur" != "$pre" ] || die "still on pre-change boot_id=$cur (baseline-enter reboot required)"
	[ "$(cat "$SNAP/baseline-verified" 2>/dev/null || true)" = "$cur" ] || die "baseline-verified boot_id mismatch (current=$cur; rerun baseline-verify)"
	[ -e "$BK" ] && die "backup dir already exists: $BK (restore first or inspect manually)"
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "elden-sensorspd not disabled (refuse to touch non-baseline device)"
	! svc_active elden-sensorspd.service || die "elden-sensorspd already active"
	hex_masked_ok || die "hexagonrpcd* not masked"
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
	hex_masked_ok || die "hexagonrpcd* not masked before attach"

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
	# 重构后 overlay 镜像基准 = <ovl>/persist/sensors/...：声明项（DIR/sns_reg_version/parsed_file_list.csv）
	# 落在 registry/ 下（无旧 registry/registry 嵌套）；DSP 新建的未声明 registry 文件（fstempfile / sns_ccd_* /
	# qsh_camera.dbg_flags 等）也允许落在 registry/ 下——判据用「未声明文件数 >= 1」而不是写死某一个固件文件名。
	for spec in \
		"$OVL/persist/sensors/cam_registry_dump.txt:>0" \
		"$OVL/persist/sensors/registry/parsed_file_list.csv:>0" \
		"$OVL/persist/sensors/registry/DIR:3" \
		"$OVL/persist/sensors/registry/sns_reg_version:9"; do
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
	undeclared=0
	for f in "$OVL/persist/sensors/registry"/*; do
		[ -f "$f" ] || continue
		case "$(basename "$f")" in
			DIR|sns_reg_version|parsed_file_list.csv) continue ;;
		esac
		undeclared=$((undeclared + 1))
	done
	if [ "$undeclared" -ge 1 ]; then
		echo "ok undeclared_registry_files=$undeclared"
	else
		echo "FAIL undeclared_registry_files=$undeclared (want >=1)"; ATTACH_OK=0
	fi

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
	hex_masked_ok || ATTACH_OK=0

	if [ "${ATTACH_OK:-1}" = "1" ]; then
		echo "ATTACH_RESULT=PASS"
		return 0
	else
		echo "ATTACH_RESULT=FAIL"
		return 1
	fi
}

phase_malformed() {
	[ -d "$BK" ] || die "missing backup dir (run prep + attach first)"
	[ "$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)" = "active" ] || die "elden-sensorspd not active (run attach first)"
	before_boot=$(cat "$BK/boot-id.before")
	now_boot=$(boot_id)
	[ "$before_boot" = "$now_boot" ] || die "boot_id changed before malformed test: before=$before_boot now=$now_boot"
	[ -x /tmp/hrpcd-test_listener_malformed ] || die "missing /tmp/hrpcd-test_listener_malformed"

	MAL_OK=1
	pid_before=$(systemctl show -p ExecMainPID --value elden-sensorspd.service 2>/dev/null || true)
	echo "testbin_sha=$(sha_of /tmp/hrpcd-test_listener_malformed)"
	echo "malformed_pre_pid=$pid_before NRestarts=$(systemctl show -p NRestarts --value elden-sensorspd.service 2>/dev/null || true) failed=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	[ -n "$pid_before" ] && [ "$pid_before" != "0" ] || { echo "FAIL bad ExecMainPID before malformed: $pid_before"; MAL_OK=0; }

	# 本脚本自身是独立桩进程：被测 listener 代码来自 0caaeaa 同源编译，不向运行中的
	# daemon 注入消息（FastRPC 反向隧道只能由 DSP 发起），只并行验证活服务健康。
	say "run malformed RPC matrix (main; expect rc=0)"
	sh -c 'ulimit -c 0 2>/dev/null || true; exec timeout -k 5 60 /tmp/hrpcd-test_listener_malformed main' > /tmp/hrpcd-malformed-main.log 2>&1
	main_rc=$?
	echo "malformed_main_rc=$main_rc"
	cat /tmp/hrpcd-malformed-main.log
	[ "$main_rc" = "0" ] || MAL_OK=0

	say "run diagnostic probes (not pass criteria; record rc)"
	sh -c 'ulimit -c 0 2>/dev/null || true; exec timeout -k 5 30 /tmp/hrpcd-test_listener_malformed nin0' > /tmp/hrpcd-malformed-nin0.log 2>&1
	nin0_rc=$?
	echo "probe_nin0_rc=$nin0_rc"
	cat /tmp/hrpcd-malformed-nin0.log
	sh -c 'ulimit -c 0 2>/dev/null || true; exec timeout -k 5 30 /tmp/hrpcd-test_listener_malformed outbuf-short' > /tmp/hrpcd-malformed-outbuf-short.log 2>&1
	short_rc=$?
	echo "probe_outbuf_short_rc=$short_rc"
	cat /tmp/hrpcd-malformed-outbuf-short.log

	say "service health after malformed harness"
	now_boot=$(boot_id)
	[ "$now_boot" = "$before_boot" ] || { echo "FAIL boot_id changed during malformed test: before=$before_boot now=$now_boot"; MAL_OK=0; }
	pid_after=$(systemctl show -p ExecMainPID --value elden-sensorspd.service 2>/dev/null || true)
	nr=$(systemctl show -p NRestarts --value elden-sensorspd.service 2>/dev/null || true)
	act=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)
	failed=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)
	echo "malformed_post_pid=$pid_after NRestarts=$nr active=$act failed=$failed"
	[ "$pid_after" = "$pid_before" ] || { echo "FAIL service pid changed: before=$pid_before after=$pid_after"; MAL_OK=0; }
	[ "$nr" = "0" ] || { echo "FAIL NRestarts=$nr want 0"; MAL_OK=0; }
	[ "$act" = "active" ] || { echo "FAIL service not active: $act"; MAL_OK=0; }
	[ "$failed" = "0" ] || { echo "FAIL failed units=$failed want 0"; MAL_OK=0; }
	hex_masked_ok || { echo "FAIL hexagonrpcd* not masked"; MAL_OK=0; }

	journalctl -b -u elden-sensorspd.service --no-pager -q 2>/dev/null > /tmp/hrpcd-malformed-journal.log
	for pat in \
		"Could not open /mnt/vendor/persist/sensors/registry/sns_reg_version" \
		"Could not open /mnt/vendor/persist/sensors/registry/parsed_file_list.csv" \
		"Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing" \
		"sns_registry_4" "crash detected" "fatal error received" "PDM:" \
		"Refusing to remove/rename" "signature mismatch" "unsupported handle" \
		"unsupported method" "handles are not supported" "expected extended method ID" \
		"Input buffers larger than" "Could not allocate error output buffers" \
		"Could not fetch next FastRPC message" "Expected more input buffers"; do
		n=$(grep -cF -- "$pat" /tmp/hrpcd-malformed-journal.log || true)
		echo "$n :: $pat"
		[ "$n" = "0" ] || MAL_OK=0
	done

	say "sensors alive after malformed harness"
	for p in HasAccelerometer HasAmbientLight HasProximity; do
		v=$(busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p" 2>&1 || true)
		echo "$p: $v"
		case "$v" in *"b true"*) ;; *) MAL_OK=0 ;; esac
	done
	timeout -k 3 12 ssccli --sensor accelerometer --timeout 3 2>&1 | head -5 | tee /tmp/hrpcd-ssccli-after.log
	cnt=$(grep -c 'Accelerometer sensor measurement' /tmp/hrpcd-ssccli-after.log || true)
	echo "accelerometer_lines_after=$cnt"
	[ "$cnt" -ge 1 ] || MAL_OK=0
	echo "remoteproc0=$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null || echo unknown)"

	if [ "$MAL_OK" = "1" ]; then
		echo "MALFORMED_RESULT=PASS probes=(nin0_rc=$nin0_rc outbuf_short_rc=$short_rc)"
		return 0
	else
		echo "MALFORMED_RESULT=FAIL (main_rc=$main_rc)"
		return 1
	fi
}

phase_restore() {
	say "stop services"
	systemctl stop elden-sensorspd.service elden-sensorproxy-sync.service iio-sensor-proxy.service >/dev/null 2>&1 || true
	systemctl reset-failed elden-sensorspd.service >/dev/null 2>&1 || true

	if [ ! -d "$BK" ]; then
		die "missing backup dir $BK; cannot restore automatically (snapshot if present: $SNAP)"
	fi

	say "restore binary"
	if [ -f "$BK/hexagonrpcd-patched.bak" ]; then
		cp -a "$BK/hexagonrpcd-patched.bak" "$BIN" || die "restore binary failed"
		chmod 0755 "$BIN" || true
		want=$(cat "$BK/bin.before.sha")
		got=$(sha_of "$BIN")
		[ "$want" = "$got" ] || die "restored binary sha mismatch: want=$want got=$got"
		echo "binary_restored sha=$got"
	elif [ -f "$SNAP/bin.sha" ] && [ "$(sha_of "$BIN" 2>/dev/null)" = "$(cat "$SNAP/bin.sha")" ]; then
		echo "binary_untouched old_sha=$(cat "$SNAP/bin.sha")"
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
		elif [ -e "$f" ]; then
			echo "kept_untouched=$f size=$(stat -c %s "$f")"
		else
			die "no backup/marker for $f"
		fi
	done

	say "restore overlay"
	if [ -d "$BK/overlay.bak" ]; then
		if [ -d "$OVL" ]; then
			rm -rf "$OVL" || die "remove test overlay failed"
		fi
		mv "$BK/overlay.bak" "$OVL" || die "restore overlay backup failed"
		chown -R fastrpc:fastrpc "$OVL" 2>/dev/null || true
		echo "overlay_restored files=$(find "$OVL" -type f 2>/dev/null | wc -l)"
	elif [ -f "$BK/overlay.absent" ]; then
		rm -rf "$OVL"
		echo "overlay_left_absent=1"
	elif [ -d "$OVL" ]; then
		echo "overlay_untouched files=$(find "$OVL" -type f 2>/dev/null | wc -l)"
	else
		die "no overlay backup/marker"
	fi

	say "verify -R manifest unchanged"
	MF="$BK/root-manifest.before"
	[ -f "$MF" ] || MF="$SNAP/root-manifest.sha256"
	[ -f "$MF" ] || die "no root manifest in $BK or $SNAP"
	(cd "$ROOT" && LC_ALL=C sha256sum -c "$MF" > /tmp/hrpcd-manifest-check.log 2>&1)
	mrc=$?
	mok=$(grep -c ': OK$' /tmp/hrpcd-manifest-check.log || true)
	mfail=$(grep -vc ': OK$' /tmp/hrpcd-manifest-check.log || true)
	echo "manifest_rc=$mrc ok=$mok fail=$mfail"
	[ "$mrc" = "0" ] || { head -20 /tmp/hrpcd-manifest-check.log; die "restored -R tree differs from backup manifest"; }

	say "verify baseline state (test baseline: disabled/inactive)"
	echo "sensorspd_enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)"
	echo "sensorspd_active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true)"
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	echo "hexagonrpcd_enabled=$(systemctl is-enabled hexagonrpcd.service 2>/dev/null || true)"
	echo "hexagonrpcd_adsp_enabled=$(systemctl is-enabled hexagonrpcd-adsp-sensorspd.service 2>/dev/null || true)"
	echo "failed_count=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
	ls -l "$BIN"
	echo "restored_bin_sha=$(sha_of "$BIN")"
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "disabled" ] || die "sensorspd not disabled after restore"
	! svc_active elden-sensorspd.service || die "sensorspd still active after restore"
	hex_masked_ok || die "hexagonrpcd* not masked after restore"
	! svc_active iio-sensor-proxy.service || die "iio-sensor-proxy still active after restore"
	echo "restore_target=test-baseline(sensorspd=disabled/inactive, hexagonrpcd*=masked)"

	say "clean temp files + backup dir (snapshot kept for production baseline restore)"
	rm -f /tmp/hrpcd-pr31-device-test.sh /tmp/hrpcd-test_overlay /tmp/hrpcd-test_apps_std /tmp/hrpcd-test_listener_malformed /tmp/hrpcd-overlay-after.tar /tmp/hrpcd-journal-attach.log /tmp/hrpcd-ssccli.log /tmp/hrpcd-ssccli-after.log /tmp/hrpcd-manifest-check.log /tmp/hrpcd-malformed-main.log /tmp/hrpcd-malformed-nin0.log /tmp/hrpcd-malformed-outbuf-short.log /tmp/hrpcd-malformed-journal.log
	rm -rf "$BK" || die "clean backup dir failed"
	echo "RESTORE_OK"
}

phase_baseline_restore() {
	[ -d "$SNAP" ] || die "missing snapshot dir $SNAP (cannot determine original production baseline)"
	[ -f "$SNAP/state.env" ] || die "missing $SNAP/state.env"
	if [ -e "$BK" ]; then
		die "backup dir $BK still exists; run restore first"
	fi
	orig_en=$(state_env_get "$SNAP/state.env" SNAP_SENSORSPD_ENABLED)
	say "restore production baseline (original sensorspd enabled=$orig_en)"
	case "$orig_en" in
	enabled)
		timeout -k 5 30 systemctl enable elden-sensorspd.service || die "systemctl enable elden-sensorspd failed"
		;;
	disabled)
		say "original sensorspd was disabled; leaving disabled"
		;;
	*)
		die "unsupported original sensorspd enabled state: $orig_en"
		;;
	esac
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "$orig_en" ] || die "sensorspd enabled state mismatch after arm"
	hex_masked_ok || die "hexagonrpcd* not masked"
	printf '%s\n' "$(boot_id)" > "$SNAP/restore-armed.boot-id" || die "write restore-armed.boot-id failed"
	echo "restore_arm_boot_id=$(cat "$SNAP/restore-armed.boot-id")"
	echo "BASELINE_RESTORE_ARMED enabled=$orig_en; host must reboot and verify production baseline"
}

phase_baseline_restore_verify() {
	[ -d "$SNAP" ] || die "missing snapshot dir $SNAP"
	old_b=$(cat "$SNAP/restore-armed.boot-id" 2>/dev/null || true)
	[ -n "$old_b" ] || die "missing $SNAP/restore-armed.boot-id"
	now=$(boot_id)
	[ "$old_b" != "$now" ] || die "boot_id unchanged after baseline-restore arm: $now (device did not reboot)"
	uts_pre=$(cat "$SNAP/uts.pre" 2>/dev/null || true)
	uts_now=$(uname -r 2>/dev/null || echo unknown)
	if [ -n "$uts_pre" ] && [ "$uts_now" != "$uts_pre" ]; then
		die "kernel changed across production restore: before=$uts_pre now=$uts_now"
	fi
	orig_en=$(state_env_get "$SNAP/state.env" SNAP_SENSORSPD_ENABLED)
	[ "$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)" = "$orig_en" ] || die "sensorspd enabled mismatch: want=$orig_en got=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true)"
	waited=0
	max=${WAIT_ACTIVE_SECS:-90}
	if [ "$orig_en" = "enabled" ]; then
		while ! svc_active elden-sensorspd.service && [ "$waited" -lt "$max" ]; do
			sleep 5
			waited=$((waited + 5))
		done
		svc_active elden-sensorspd.service || die "sensorspd not active after ${max}s post-restore"
	fi
	nr=$(systemctl show -p NRestarts --value elden-sensorspd.service 2>/dev/null || true)
	[ "$nr" = "0" ] || die "sensorspd NRestarts=$nr (want 0)"
	failed=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)
	[ "$failed" = "0" ] || die "failed units=$failed after production restore"
	[ -d "$ROOT" ] || die "missing $ROOT"
	(cd "$ROOT" && LC_ALL=C sha256sum -c "$SNAP/root-manifest.sha256" > /tmp/hrpcd-restore-manifest.log 2>&1)
	mrc=$?
	mok=$(grep -c ': OK$' /tmp/hrpcd-restore-manifest.log || true)
	mfail=$(grep -vc ': OK$' /tmp/hrpcd-restore-manifest.log || true)
	echo "manifest_rc=$mrc ok=$mok fail=$mfail"
	[ "$mrc" = "0" ] || { head -20 /tmp/hrpcd-restore-manifest.log; die "root manifest differs from snapshot"; }
	want_bin=$(cat "$SNAP/bin.sha" 2>/dev/null || true)
	got_bin=$(sha_of "$BIN")
	if [ -n "$want_bin" ] && [ "$want_bin" != "$got_bin" ]; then
		die "binary sha mismatch after production restore: want=$want_bin got=$got_bin"
	fi
	echo "bin_sha=$got_bin (matches snapshot=$want_bin)"
	echo "overlay_files=$(find "$OVL" -type f 2>/dev/null | wc -l)"
	[ -e /dev/fastrpc-adsp ] || die "missing /dev/fastrpc-adsp"
	[ "$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)" = "running" ] || die "remoteproc0 not running"
	echo "sensorspd_enabled=$(systemctl is-enabled elden-sensorspd.service 2>/dev/null || true) active=$(systemctl is-active elden-sensorspd.service 2>/dev/null || true) NRestarts=$nr"
	echo "iio_active=$(systemctl is-active iio-sensor-proxy.service 2>/dev/null || true)"
	for p in HasAccelerometer HasAmbientLight HasProximity; do
		echo "$p: $(busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p" 2>&1 || true)"
	done
	echo "failed_count=$failed"
	rm -f /tmp/hrpcd-restore-manifest.log
	rm -rf "$SNAP" || die "clean snapshot dir failed"
	echo "BASELINE_RESTORE_VERIFY_OK"
}

case "$PHASE" in
	status) phase_status ;;
	snapshot) phase_snapshot ;;
	baseline-enter) phase_baseline_enter ;;
	baseline-verify) phase_baseline_verify ;;
	prep) phase_prep ;;
	prep-verify) phase_prep_verify ;;
	attach) ATTACH_OK=1; phase_attach ;;
	malformed) phase_malformed ;;
	restore) phase_restore ;;
	baseline-restore) phase_baseline_restore ;;
	baseline-restore-verify) phase_baseline_restore_verify ;;
	*) die "unknown phase: $PHASE" ;;
esac
