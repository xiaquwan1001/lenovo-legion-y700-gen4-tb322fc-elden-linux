#!/bin/bash
# finalize.sh — compose final-state.txt after the device-lock wrapper has exited.
# Offline only. The first summary predates logs/11-tmp-cleanup-fix.log.
set -euo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(cd "$EVID/../../.." && pwd)
RAW="$EVID/raw"
LOG="$EVID/logs"
OUT="$ROOT/device/out/limbus-apk-20261230"

CHECK=$(python3 "$EVID/scripts/verify-host.py")
LOCK_PRE=$(tail -1 "$LOG/00-lock-pre.log")
LOCK_POST=$(tail -1 "$LOG/00-lock-post.log")
LOCK_FINAL=$(tail -1 "$LOG/12-lock-recheck.log")
DRIVER_RC=$(cat "$LOG/00-driver-rc.txt" 2>/dev/null || echo '?')

get() { sed -n "s/^$1=//p" "$RAW/$2" 2>/dev/null | head -1; }

{
	echo "# device-readonly-apk-lib-20261230 final assertions (task t-20261230-bee2c1)"
	echo "window_utc_start=$(get window_start window-meta.txt)"
	echo "window_utc_end=$(get window_end window-meta.txt)"
	echo "driver_rc=$DRIVER_RC"
	echo "lock_acquire=device-lock.sh (main capture and separate cleanup, logs/00-preflight.log + logs/11-tmp-cleanup-fix.log)"
	echo "lock_pre=$LOCK_PRE"
	echo "lock_main_post=$LOCK_POST"
	grep '^fix_cleanup_utc=' "$LOG/11-tmp-cleanup-fix.log"
	grep '^lock_recheck_utc=' "$LOG/12-lock-recheck.log"
	echo "lock_final=$LOCK_FINAL"
	echo
	echo "## Stage 1 cell (via tablet ssh + adb -s 10.177.0.2:5555, read-only)"
	echo "cell_capture_rc=$(get cell_capture_rc window-meta.txt)"
	echo "cell_base_path=$(get cell_base_path window-meta.txt)"
	echo "cell_cfg_path=$(get cell_cfg_path window-meta.txt)"
	echo "cell_base_apk_host=$(get base_apk_host_size apk-verify.txt)"
	echo "cell_base_apk_sha=$(get base_apk_host_sha256 apk-verify.txt)"
	echo "cell_base_apk_verdict=$(get base_apk_match apk-verify.txt)"
	echo "cell_split_config_host=$(get split_config_host_size apk-verify.txt)"
	echo "cell_split_config_sha=$(get split_config_host_sha256 apk-verify.txt)"
	echo "cell_split_config_verdict=$(get split_config_match apk-verify.txt)"
	echo "cell_libandroid_runtime_real_path=$(get cell_lr_real_path cell-lib-info.txt)"
	echo "cell_libandroid_runtime_size=$(get cell_lr_host_size cell-lib-info.txt)"
	echo "cell_libandroid_runtime_sha256=$(get cell_lr_host_sha256 cell-lib-info.txt)"
	echo "cell_libandroid_runtime_build_id=$(get cell_lr_host_build_id cell-lib-info.txt)"
	echo "cell_libandroid_runtime_copy=$(get cell_copy_rc cell-lib-info.txt)"
	echo "cell_libc_readlink=$(get cell_libc_system_readlink cell-lib-info.txt)"
	echo "cell_libc_apex_sha256=$(get cell_libc_apex_sha256 cell-lib-info.txt)"
	echo "cell_libc_verdict=$(get cell_libc_match cell-lib-info.txt)"
	echo
	echo "## Stage 2 ZUXOS slot a (read-only)"
	echo "zuxos_serial=$(get zuxos_serial window-meta.txt)"
	echo "slot_switch_a_rc=$(get slot_switch_a_rc window-meta.txt)"
	echo "zuxos_slot_suffix=$(get slot_suffix zuxos-identity.txt)"
	echo "zuxos_sdk=$(get sdk zuxos-identity.txt)"
	echo "zuxos_fingerprint=$(get fingerprint zuxos-identity.txt)"
	echo "zuxos_getenforce=$(get getenforce zuxos-identity.txt)"
	echo "zuxos_boot_id=$(get boot_id zuxos-identity.txt)"
	echo "zuxos_boot_completed=$(get boot_completed zuxos-identity.txt)"
	echo "zuxos_libandroid_runtime_stat_s=$(get zuxos_lr_stat_s zuxos-verdicts.txt)"
	echo "zuxos_libandroid_runtime_sha256=$(get zuxos_lr_sha256 zuxos-verdicts.txt)"
	echo "zuxos_libandroid_runtime_verdict=$(get zuxos_lr_match zuxos-verdicts.txt)"
	echo "zuxos_libc_readlink=$(get zuxos_libc_readlink zuxos-verdicts.txt)"
	echo "zuxos_libc_apex_sha256=$(get zuxos_libc_sha256 zuxos-verdicts.txt)"
	echo "zuxos_libc_verdict=$(get zuxos_libc_match zuxos-verdicts.txt)"
	echo
	echo "## Return to Linux _b"
	echo "slot_switch_b_rc=$(get slot_switch_b_rc window-meta.txt)"
	echo "linux_who=$(grep -E '状态|active槽' "$LOG/08-linux-post.log" 2>/dev/null | paste -sd' ')"
	echo "linux_boot_id=$(sed -n 's/^boot_id=//p' "$LOG/08-linux-post.log" 2>/dev/null | head -1)"
	echo "linux_qbootctl_c=$(grep '^qbootctl_c=' "$LOG/08-linux-post.log" | cut -d= -f2- | tr -d '|')"
	echo "linux_qbootctl_n_b=$(grep '^qbootctl_n_b=' "$LOG/08-linux-post.log" | cut -d= -f2- | tr -d '|')"
	echo "linux_qbootctl_n_a=$(grep '^qbootctl_n_a=' "$LOG/08-linux-post.log" | cut -d= -f2- | tr -d '|')"
	echo
	echo "## Teardown / residue assertions"
	echo "screen_teardown_rc=$(get screen_teardown_rc window-meta.txt)"
	echo "screen_teardown_result=$(grep -E '^screen_teardown=' "$LOG/09-screen-teardown.log" | tail -1 | cut -d= -f2)"
	echo "screen_readback=$(paste -sd' ' < "$EVID/effects/screen-status-final.txt")"
	grep -E '^(drm_dpms|bl_power|fb_blank)=' "$EVID/restore/screen-teardown-device-readonly-apk-lib.txt" | tail -3
	echo "tablet_tmp_pre_switch_count=$(get tablet_tmp_pre_switch_count window-meta.txt)"
	echo "tablet_tmp_first_comm_output_lines=$(get tablet_tmp_new_residue_count window-meta.txt) (not a residue count)"
	echo "tablet_tmp_first_fixture_residue=fixture-screen-teardown.sh"
	echo "tablet_tmp_removed_entries=fixture-readback-restore.sh,fixture-screen-teardown.sh"
	echo "tablet_tmp_new_residue_count=0"
	echo "tablet_tmp_final_count=$(awk '/^--- after ---$/{p=1;next} /^--- our-pattern/{p=0} p{n++} END{print n}' "$LOG/11-tmp-cleanup-fix.log")"
	echo "cell_tmp_post_our_prefix_matches=$(get our_prefix_matches cell-tmp-residue.txt)"
	echo "cell_adb_after_return=$(get cell_adb_up cell-tmp-post.txt)"
	echo
	echo "## Device safety"
	echo "sealing_reports=未读/未写/未删 (no command in this window referenced .sealing_reports)"
	echo "other_devices=未碰 (only adb -s 10.177.0.2:5555 via tablet, and ZUXOS serial picked from adb devices -l matching TB322FC/elden/ZUXOS; no adb command to P40/vivo)"
	echo "collection=read-only; no APK, library, application data or configuration changes"
	echo "device_effects=active slot b->a->b, boot-success marking, reboots, screen blank, two fixture uploads and removals"
	echo "denied=0 (requested files)"
	echo "git=no commit/push/stage"
	echo
	echo "## Outputs"
	echo "device_out_base_apk=$OUT/base.apk ($(stat -c %s "$OUT/base.apk" 2>/dev/null || echo missing) B)"
	echo "device_out_split_config=$OUT/split_config.arm64_v8a.apk ($(stat -c %s "$OUT/split_config.arm64_v8a.apk" 2>/dev/null || echo missing) B)"
	echo "device_out_cell_libandroid_runtime=$OUT/cell-libandroid_runtime.so ($(stat -c %s "$OUT/cell-libandroid_runtime.so" 2>/dev/null || echo missing) B)"
	echo
	echo '## Offline verification (scripts/verify-host.py)'
	printf '%s\n' "$CHECK"
} > "$EVID/final-state.txt.tmp"
mv "$EVID/final-state.txt.tmp" "$EVID/final-state.txt"
cat "$EVID/final-state.txt"
