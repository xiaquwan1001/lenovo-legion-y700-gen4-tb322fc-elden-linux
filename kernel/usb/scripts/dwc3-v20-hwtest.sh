#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# dwc3-v20-hwtest.sh — Unified host CLI for dwc3 v20 WP3 autonomous hardware testing.
#
# Subcommands:
#   prepare  Build & verify the v20 WP3 candidate bundle (Image.gz + board DTB + full
#            matching modules tarball + header-v2 boot.img + DTB audit + QEMU 4/4).
#   deploy   One-shot safe deployment onto production Linux: installs /lib/modules/<UTS>
#            (atomic swap + readback SHA) and a UTS-guarded systemd collector service
#            that ONLY runs on the v20 test kernel (zero effect on production).
#            Optional --boot chains directly into `boot`.
#   boot     Zero-flash b-slot-guarded RAM boot (`fb-boot.sh`) into the v20 test kernel.
#            Requires explicit SER=<SN> (or --serial <SN>) per PITFALLS #371.
#   status   Read-only live coverage check on the running v20 device (USB or WLAN).
#   collect  Pull persistent logs from /var/tmp/dwc3-v20-hwtest/ (after rebooting back
#            to production or live) and run the authoritative v20 WP3 scorer.
#   cleanup  Remove v20 modules and collector service from the device (refuses if still
#            booted into the v20 kernel).
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/../../.." && pwd)

SERIES_DIR="$ROOT/kernel/dwc3/usb/drafts/dwc3-v20-20270102"
SUPPORT_DIR="$SCRIPT_DIR/dwc3-v20-hwtest"
COLLECTOR_SH="$SCRIPT_DIR/dwc3-v20-hwtest-collector.sh"
EVAL_PY="$SCRIPT_DIR/dwc3-v20-hwtest-eval.py"

BASE_COMMIT="4282ca8931bb8199f569bb2bb46752b22b6b31f4"
DEFAULT_BASE_TREE="${V20_BASE_TREE:-/tmp/dwc3-v20-base}"
DEFAULT_WORK_TREE="${V20_WORK_TREE:-/tmp/dwc3-v20-hwtest-build}"
DEFAULT_BUNDLE_DIR="$ROOT/device/out/dwc3-v20-hwtest/bundle"
DEFAULT_RUNS_DIR="$ROOT/device/out/dwc3-v20-hwtest/runs"
DEFAULT_CONFIG_BASE="$ROOT/kernel/build/patches/config-s2-rust-binder-20261212-snapshot"
DEFAULT_RAMDISK="$ROOT/device/out/ramdisk-vk181-working.cpio.gz"
SLIM_INITRD="$ROOT/device/out/initramfs-slim.cpio.gz"

SERVICE_NAME="dwc3-v20-hwtest.service"
REMOTE_LIB_DIR="/usr/local/lib/dwc3-v20-hwtest"
REMOTE_LOG_DIR="/var/tmp/dwc3-v20-hwtest"

_CLEANUP_DIRS=()
_cleanup_tmp() {
	local d
	if [ "${#_CLEANUP_DIRS[@]}" -gt 0 ]; then
		for d in "${_CLEANUP_DIRS[@]}"; do
			if [ -n "$d" ]; then
				rm -rf "$d"
			fi
		done
	fi
	return 0
}
trap _cleanup_tmp EXIT

usage() {
	cat <<'EOF'
Usage: kernel/usb/scripts/dwc3-v20-hwtest.sh <subcommand> [options]

Subcommands:
  prepare [--base-tree DIR] [--work-tree DIR] [--bundle-dir DIR] [--clean] [--skip-qemu]
      Build v20 4-patch series + elden board DTS + matching modules + boot.img,
      verify DTB graph & schema, verify mkbootimg unpack & O_DIRECT SHA256,
      and run QEMU full-chain 4/4 smoke test.

  deploy  [--bundle-dir DIR] [--target root@IP] [--boot] [--serial SN] [--no-lock]
      One-shot safe deploy to running production Linux:
        1. Install full /lib/modules/<v20-UTS> (atomic swap + SHA readback)
        2. Install UTS-guarded systemd collector (no-op on production kernel)
      With --boot, immediately chains into b-slot-guarded RAM boot.

  boot    --serial SN [--bundle-dir DIR] [--target root@IP] [--force] [--no-lock]
      Zero-flash RAM boot into the v20 test kernel via b-slot guard (`fb-boot.sh`).
      Can also pass serial via SER=<SN> env var.

  status  [--target root@IP]
      Read-only check of live WP3 coverage checklist on the tablet.

  collect [--bundle-dir DIR] [--target root@IP] [--boot-id ID] [--out-dir DIR]
          [--from-dir LOCAL_LOG_DIR] [--recovery FILE] [--no-lock]
      Harvest logs from /var/tmp/dwc3-v20-hwtest/ and run automated WP3 scoring
      (emits report.md, verdict.json, cover-letter-snippet.txt).

  cleanup [--bundle-dir DIR] [--uts UTS] [--target root@IP] [--purge-logs] [--no-lock]
      Remove systemd collector service and /lib/modules/<v20-UTS> from the tablet.
EOF
}

die() {
	echo "[dwc3-v20-hwtest] ERROR: $*" >&2
	exit 1
}

log() {
	echo "[dwc3-v20-hwtest] $*"
}

ssh_run() {
	local target=$1
	shift
	timeout -k 2 30 ssh -n \
		-o BatchMode=yes \
		-o ConnectTimeout=8 \
		-o ServerAliveInterval=5 \
		-o ServerAliveCountMax=2 \
		-o StrictHostKeyChecking=no \
		-o UserKnownHostsFile=/dev/null \
		-o LogLevel=ERROR \
		"$target" "$@"
}

scp_put() {
	local src=$1 target=$2 dst=$3
	timeout -k 2 30 scp -q \
		-o BatchMode=yes \
		-o ConnectTimeout=8 \
		-o StrictHostKeyChecking=no \
		-o UserKnownHostsFile=/dev/null \
		-o LogLevel=ERROR \
		"$src" "${target}:${dst}"
}

acquire_lock_if_needed() {
	local no_lock=$1
	[ "$no_lock" = "1" ] && return 0
	# shellcheck disable=SC1091
	source "$ROOT/device/scripts/lib-device-lock.sh"
	device_lock_acquire
}

read_bundle_field() {
	local manifest=$1 key=$2
	python3 - "$manifest" "$key" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
val = data
for part in sys.argv[2].split("."):
    val = val[part]
print(val)
PY
}

verify_bundle_checksums() {
	local bdir=$1
	[ -f "$bdir/manifest.json" ] || die "bundle manifest missing: $bdir/manifest.json (run prepare first)"
	[ -f "$bdir/SHA256SUMS" ] || die "bundle SHA256SUMS missing: $bdir/SHA256SUMS"
	( cd "$bdir" && sha256sum -c SHA256SUMS >/dev/null ) || die "bundle SHA256SUMS verification FAILED in $bdir"
}

cmd_prepare() {
	local base_tree="$DEFAULT_BASE_TREE"
	local work_tree="$DEFAULT_WORK_TREE"
	local bundle_dir="$DEFAULT_BUNDLE_DIR"
	local clean=0
	local skip_qemu=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--base-tree) base_tree=$2; shift 2 ;;
			--work-tree) work_tree=$2; shift 2 ;;
			--bundle-dir) bundle_dir=$2; shift 2 ;;
			--clean) clean=1; shift ;;
			--skip-qemu) skip_qemu=1; shift ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown prepare arg: $1" ;;
		esac
	done

	[ -d "$base_tree/.git" ] || [ -f "$base_tree/.git" ] || die "base git tree not found: $base_tree"
	[ -f "$DEFAULT_CONFIG_BASE" ] || die "config base missing: $DEFAULT_CONFIG_BASE"
	[ -f "$DEFAULT_RAMDISK" ] || die "ramdisk missing: $DEFAULT_RAMDISK"
	[ -f "$SUPPORT_DIR/board-dts-4282ca89.patch" ] || die "board DTS patch missing: $SUPPORT_DIR/board-dts-4282ca89.patch"
	[ -f "$SUPPORT_DIR/hwtest.fragment" ] || die "hwtest.fragment missing: $SUPPORT_DIR/hwtest.fragment"

	# Verify base commit exists in base_tree
	git -C "$base_tree" rev-parse --verify "${BASE_COMMIT}^{commit}" >/dev/null 2>&1 \
		|| die "base commit $BASE_COMMIT not found in $base_tree"

	# Prepare worktree cleanly
	if [ "$clean" = "1" ] && [ -e "$work_tree" ]; then
		log "removing existing worktree $work_tree (--clean)"
		git -C "$base_tree" worktree remove --force "$work_tree" 2>/dev/null || rm -rf "$work_tree"
	fi

	if [ ! -e "$work_tree" ]; then
		log "creating detached worktree $work_tree at $BASE_COMMIT"
		git -C "$base_tree" worktree add --detach "$work_tree" "$BASE_COMMIT"
	else
		log "reusing existing worktree $work_tree (resetting tracked files to $BASE_COMMIT)"
		git -C "$work_tree" reset --hard "$BASE_COMMIT" >/dev/null
		git -C "$work_tree" clean -fd arch/arm64/boot/dts/qcom Documentation/devicetree/bindings/usb drivers/usb/roles >/dev/null
	fi

	# Apply the 4 upstream v20 candidate patches
	local patches=(
		"$SERIES_DIR"/v20-0001-*.patch
		"$SERIES_DIR"/v20-0002-*.patch
		"$SERIES_DIR"/v20-0003-*.patch
		"$SERIES_DIR"/v20-0004-*.patch
	)
	[ "${#patches[@]}" -eq 4 ] || die "expected 4 v20 patches in $SERIES_DIR"
	for p in "${patches[@]}"; do
		[ -f "$p" ] || die "missing patch: $p"
		log "applying $(basename "$p")"
		git -C "$work_tree" apply "$p"
	done

	# Apply WP3 test-only board DTS overlay
	log "applying board-dts-4282ca89.patch (WP3 hwtest board DTS)"
	git -C "$work_tree" apply "$SUPPORT_DIR/board-dts-4282ca89.patch"

	# Configure kernel cleanly (NEVER bare make!)
	cp "$DEFAULT_CONFIG_BASE" "$work_tree/.config"
	export KDIR="$work_tree"
	# shellcheck disable=SC1091
	source "$ROOT/device/scripts/env-build.sh"

	# Apply hwtest.fragment using kernel's own scripts/config + kbuild olddefconfig
	while IFS= read -r line; do
		case "$line" in
			""|\#*)
				if [[ "$line" =~ ^#\ (CONFIG_[A-Za-z0-9_]+)\ is\ not\ set$ ]]; then
					"$work_tree/scripts/config" --file "$work_tree/.config" --disable "${BASH_REMATCH[1]}"
				fi
				;;
			CONFIG_*=\"*\")
				_k=${line%%=*}
				_v=${line#*=}
				_v=${_v#\"}
				_v=${_v%\"}
				"$work_tree/scripts/config" --file "$work_tree/.config" --set-str "$_k" "$_v"
				;;
			CONFIG_*=y)
				"$work_tree/scripts/config" --file "$work_tree/.config" --enable "${line%%=*}"
				;;
			CONFIG_*=m)
				"$work_tree/scripts/config" --file "$work_tree/.config" --module "${line%%=*}"
				;;
			CONFIG_*=n)
				"$work_tree/scripts/config" --file "$work_tree/.config" --disable "${line%%=*}"
				;;
		esac
	done < "$SUPPORT_DIR/hwtest.fragment"

	log "running olddefconfig via kbuild()"
	kbuild olddefconfig >/dev/null

	# Verify mandatory Kconfig symbols survived olddefconfig
	for sym in CONFIG_ARCH_QCOM CONFIG_USB_HS_MUX CONFIG_MUX_GPIO CONFIG_TYPEC_MUX_FSA4480 \
		CONFIG_USB_ROLE_SWITCH CONFIG_MULTIPLEXER CONFIG_USB_DWC3 CONFIG_USB_DWC3_DUAL_ROLE \
		CONFIG_USB_DWC3_QCOM CONFIG_USB_CONFIGFS_NCM CONFIG_KPROBES CONFIG_KRETPROBES CONFIG_KPROBE_EVENTS; do
		grep -q "^${sym}=y$" "$work_tree/.config" || die "required Kconfig missing after olddefconfig: ${sym}=y"
	done

	# Build Image.gz + board DTB + full modules via build-kernel.sh
	log "building Image.gz, qcom/sm8750-lenovo-elden.dtb, and modules via build-kernel.sh"
	KDIR="$work_tree" bash "$ROOT/kernel/build/scripts/build-kernel.sh" \
		Image.gz qcom/sm8750-lenovo-elden.dtb modules

	local uts
	uts=$(make -s -C "$work_tree" ARCH=arm64 kernelrelease)
	log "built UTS=$uts"

	# Assert critical non-inlined symbols exist in System.map for kprobes/kretprobes
	local smp="$work_tree/System.map"
	local req_syms=(
		usb_hs_mux_probe
		usb_hs_mux_set_role
		usb_role_switch_set_role
		usb_role_switch_register_group
		mux_control_deselect
		mux_control_select_delay
		mux_gpio_probe
		mux_gpio_set
		fsa4480_probe
		dwc3_set_role
		__dwc3_set_mode
		dwc3_gadget_exit
		dwc3_gadget_init
		dwc3_host_exit
		dwc3_host_init
		dwc3_set_prtcap
		dwc3_core_soft_reset
		dwc3_qcom_set_role_notifier
	)
	for sym in "${req_syms[@]}"; do
		grep -qE "[[:space:]]${sym}\$" "$smp" || die "required symbol missing in System.map: $sym"
	done
	log "System.map kprobe/kretprobe symbol assertions: ${#req_syms[@]}/${#req_syms[@]} PASS"

	# Verify board DTB topology & schema
	local dtb="$work_tree/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb"
	local img_gz="$work_tree/arch/arm64/boot/Image.gz"
	[ -f "$dtb" ] || die "DTB missing: $dtb"
	[ -f "$img_gz" ] || die "Image.gz missing: $img_gz"

	log "auditing board DTB graph via hs-mux-h2-dtb.py"
	mkdir -p "$bundle_dir"
	python3 "$SCRIPT_DIR/hs-mux-h2-dtb.py" "$dtb" > "$bundle_dir/dtb-audit.txt"
	if fdtget "$dtb" /soc@0/usb@a600000 port-select-gpios >/dev/null 2>&1; then
		die "stale port-select-gpios found in board DTB!"
	fi

	log "validating DT bindings + board DTB via dt_binding_check & hs-mux-schema-test.py"
	kbuild CHECK_DTBS=y DT_SCHEMA_FILES=usb/usb-hs-mux.yaml dt_binding_check >/dev/null
	python3 "$SCRIPT_DIR/hs-mux-schema-test.py" \
		"$work_tree/Documentation/devicetree/bindings" \
		--board "$dtb" > "$bundle_dir/schema-audit.txt"

	# Pack header-v2 boot.img and verify readback
	local boot_img="$bundle_dir/boot-elden-dwc3v20-hwtest.img"
	local cmdline="console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b"
	export SOURCE_DATE_EPOCH
	SOURCE_DATE_EPOCH=$(stat -c %Y "$img_gz")

	log "packing $boot_img (header v2)"
	python3 "$ROOT/device/scripts/mkbootimg.py" \
		--header_version 2 \
		--os_version 15.0.0 --os_patch_level 2025-08 \
		--kernel "$img_gz" \
		--ramdisk "$DEFAULT_RAMDISK" \
		--dtb "$dtb" \
		--cmdline "$cmdline" \
		--base 0x00000000 \
		--kernel_offset 0x00008000 \
		--ramdisk_offset 0x01000000 \
		--second_offset 0x00f00000 \
		--tags_offset 0x00000100 \
		--dtb_offset 0x01f00000 \
		--pagesize 4096 \
		-o "$boot_img"

	# Unpack readback verification
	local unpack_dir
	unpack_dir=$(mktemp -d /tmp/v20-unpack.XXXXXX)
	_CLEANUP_DIRS+=("$unpack_dir")
	python3 "$ROOT/device/scripts/mkbootimg.py" --unpack "$boot_img" --unpack-dir "$unpack_dir" >/dev/null
	local k_sha r_sha d_sha uk_sha ur_sha ud_sha
	k_sha=$(sha256sum "$img_gz" | awk '{print $1}')
	r_sha=$(sha256sum "$DEFAULT_RAMDISK" | awk '{print $1}')
	d_sha=$(sha256sum "$dtb" | awk '{print $1}')
	uk_sha=$(sha256sum "$unpack_dir/kernel" | awk '{print $1}')
	ur_sha=$(sha256sum "$unpack_dir/ramdisk" | awk '{print $1}')
	ud_sha=$(sha256sum "$unpack_dir/dtb" | awk '{print $1}')
	[ "$k_sha" = "$uk_sha" ] || die "boot.img kernel unpack SHA mismatch!"
	[ "$r_sha" = "$ur_sha" ] || die "boot.img ramdisk unpack SHA mismatch!"
	[ "$d_sha" = "$ud_sha" ] || die "boot.img dtb unpack SHA mismatch!"
	log "mkbootimg --unpack readback SHA256: kernel/ramdisk/dtb 3/3 MATCH"

	local boot_sha
	boot_sha=$(python3 "$ROOT/device/scripts/odirect-sha.py" --tsv --require-odirect "$boot_img" 2>/dev/null | awk -F'\t' 'NR==1{print $3}' || true)
	if [ "${#boot_sha}" -ne 64 ]; then
		log "WARN: O_DIRECT SHA unavailable on filesystem; falling back to sha256sum"
		boot_sha=$(sha256sum "$boot_img" | awk '{print $1}')
	fi

	# Stage full matching modules tarball via deploy-modules.sh --stage
	local mod_stage="$bundle_dir/.mod-stage"
	rm -rf "$mod_stage"
	log "staging full modules tarball for $uts via deploy-modules.sh --stage"
	local stage_out
	stage_out=$(bash "$ROOT/kernel/build/scripts/deploy-modules.sh" \
		--from "$work_tree" --uts "$uts" --stage "$mod_stage")
	printf '%s\n' "$stage_out"
	local mod_tar_staged mod_ko_count
	mod_tar_staged=$(printf '%s\n' "$stage_out" | awk -F= '/^STAGE_TAR=/{print $2}')
	mod_ko_count=$(printf '%s\n' "$stage_out" | awk -F= '/^STAGE_KO=/{print $2}')
	[ -s "$mod_tar_staged" ] || die "staged modules tarball missing"
	local mod_tar="$bundle_dir/modules-${uts}.tar.gz"
	mv -f "$mod_tar_staged" "$mod_tar"
	rm -rf "$mod_stage"
	local mod_sha
	mod_sha=$(sha256sum "$mod_tar" | awk '{print $1}')
	cp -f "$dtb" "$bundle_dir/sm8750-lenovo-elden.dtb"

	# QEMU full-chain 4/4 smoke test
	local qemu_status="SKIPPED"
	if [ "$skip_qemu" = "0" ]; then
		[ -f "$SLIM_INITRD" ] || die "slim initrd missing for QEMU: $SLIM_INITRD"
		local tmp_img="$unpack_dir/Image"
		gzip -dc "$img_gz" > "$tmp_img"
		log "running QEMU full-chain smoke test (BOOT_WAIT=120)"
		BOOT_WAIT=120 bash "$ROOT/device/scripts/qemu-full-chain-smoke.sh" \
			"$tmp_img" "$SLIM_INITRD" | tee "$bundle_dir/qemu-smoke.log"
		grep -q "FULL-CHAIN PASS" "$bundle_dir/qemu-smoke.log" || die "QEMU full-chain smoke did NOT pass!"
		qemu_status="PASS_4_OF_4"
	fi

	# Write manifest.json and SHA256SUMS
	python3 - "$bundle_dir/manifest.json" "$uts" "$BASE_COMMIT" "$boot_img" "$boot_sha" \
		"$mod_tar" "$mod_sha" "$mod_ko_count" "$k_sha" "$d_sha" "$r_sha" "$qemu_status" "$cmdline" <<'PY'
import json, pathlib, sys, time
out = pathlib.Path(sys.argv[1])
data = {
    "created_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "uts": sys.argv[2],
    "base_commit": sys.argv[3],
    "boot_img": pathlib.Path(sys.argv[4]).name,
    "boot_img_sha256": sys.argv[5],
    "modules_tar": pathlib.Path(sys.argv[6]).name,
    "modules_tar_sha256": sys.argv[7],
    "modules_ko_count": int(sys.argv[8]),
    "kernel_gz_sha256": sys.argv[9],
    "dtb_sha256": sys.argv[10],
    "ramdisk_sha256": sys.argv[11],
    "qemu_smoke": sys.argv[12],
    "cmdline": sys.argv[13],
}
out.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY

	(
		cd "$bundle_dir"
		sha256sum "$(basename "$boot_img")" "$(basename "$mod_tar")" sm8750-lenovo-elden.dtb > SHA256SUMS
	)

	log "DONE prepare: bundle=$bundle_dir uts=$uts modules=$mod_ko_count qemu=$qemu_status"
}

cmd_deploy() {
	local bundle_dir="$DEFAULT_BUNDLE_DIR"
	local target="${TAB:-root@192.168.7.1}"
	local do_boot=0
	local serial="${SER:-}"
	local no_lock=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--bundle-dir) bundle_dir=$2; shift 2 ;;
			--target) target=$2; shift 2 ;;
			--boot) do_boot=1; shift ;;
			--serial) serial=$2; shift 2 ;;
			--no-lock) no_lock=1; shift ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown deploy arg: $1" ;;
		esac
	done

	verify_bundle_checksums "$bundle_dir"
	local uts mod_tar
	uts=$(read_bundle_field "$bundle_dir/manifest.json" uts)
	mod_tar="$bundle_dir/$(read_bundle_field "$bundle_dir/manifest.json" modules_tar)"
	[ -f "$mod_tar" ] || die "modules tar missing: $mod_tar"
	[ -f "$COLLECTOR_SH" ] || die "collector script missing: $COLLECTOR_SH"

	acquire_lock_if_needed "$no_lock"

	local cur_uts slot_info
	cur_uts=$(ssh_run "$target" 'uname -r' | tr -d '\r\n') || die "cannot reach $target via ssh"
	slot_info=$(ssh_run "$target" 'qbootctl -a 2>/dev/null || grep -o "androidboot.slot_suffix=[^ ]*" /proc/cmdline || true')
	log "target=$target running uts=$cur_uts ($slot_info)"

	# 1. Deploy full matching /lib/modules/<v20-UTS> via deploy-modules.sh --bundle
	log "deploying /lib/modules/$uts (atomic swap + SHA readback)"
	DEPLOY_ANY_UTS=1 bash "$ROOT/kernel/build/scripts/deploy-modules.sh" \
		--bundle "$mod_tar" --uts "$uts" --target "$target"

	# 2. Install UTS-guarded collector script + systemd service (zero impact on production!)
	local tmp_dir
	tmp_dir=$(mktemp -d /tmp/v20-deploy.XXXXXX)
	_CLEANUP_DIRS+=("$tmp_dir")

	printf '%s\n' "$uts" > "$tmp_dir/expected-uts"
	cat > "$tmp_dir/$SERVICE_NAME" <<EOF
[Unit]
Description=dwc3 v20 WP3 autonomous USB HS mux hardware test collector
ConditionKernelVersion=${uts}
After=local-fs.target systemd-udevd.service
Before=shutdown.target reboot.target

[Service]
Type=simple
ExecStart=/bin/sh ${REMOTE_LIB_DIR}/collector.sh
Restart=on-failure
RestartSec=2
KillSignal=SIGTERM
TimeoutStopSec=15

[Install]
WantedBy=multi-user.target
EOF

	ssh_run "$target" "mkdir -p '$REMOTE_LIB_DIR' '$REMOTE_LOG_DIR'"
	scp_put "$COLLECTOR_SH" "$target" "$REMOTE_LIB_DIR/collector.sh"
	scp_put "$tmp_dir/expected-uts" "$target" "$REMOTE_LIB_DIR/expected-uts"
	scp_put "$tmp_dir/$SERVICE_NAME" "$target" "/etc/systemd/system/$SERVICE_NAME"

	ssh_run "$target" "chmod 0755 '$REMOTE_LIB_DIR/collector.sh' && systemctl daemon-reload && systemctl enable '$SERVICE_NAME'"

	# Readback verification
	local l_sha r_sha r_uts enabled active
	l_sha=$(sha256sum "$COLLECTOR_SH" | awk '{print $1}')
	r_sha=$(ssh_run "$target" "sha256sum '$REMOTE_LIB_DIR/collector.sh' | awk '{print \$1}'" | tr -d '\r\n')
	r_uts=$(ssh_run "$target" "head -n 1 '$REMOTE_LIB_DIR/expected-uts'" | tr -d '\r\n')
	enabled=$(ssh_run "$target" "systemctl is-enabled '$SERVICE_NAME'" | tr -d '\r\n')
	active=$(ssh_run "$target" "systemctl is-active '$SERVICE_NAME' || true" | tr -d '\r\n')

	[ "$l_sha" = "$r_sha" ] || die "collector.sh readback SHA mismatch (local=$l_sha remote=$r_sha)"
	[ "$r_uts" = "$uts" ] || die "expected-uts readback mismatch (local=$uts remote=$r_uts)"
	[ "$enabled" = "enabled" ] || die "service not enabled: $enabled"
	if [ "$cur_uts" != "$uts" ] && [ "$active" = "active" ]; then
		die "collector unexpectedly active on non-v20 kernel $cur_uts!"
	fi

	log "VERIFIED deploy: /lib/modules/$uts ready, $SERVICE_NAME enabled (ConditionKernelVersion=$uts, active_now=$active)"

	if [ "$do_boot" = "1" ]; then
		cmd_boot --bundle-dir "$bundle_dir" --target "$target" --serial "$serial" --no-lock
	else
		cat <<EOF

One-shot deployment is COMPLETE (production kernel untouched; zero partition flash).
Whenever you are ready to start testing, run:
  SER=<FASTBOOT_SN> kernel/usb/scripts/dwc3-v20-hwtest.sh boot

After you finish plugging/unplugging on your own schedule and reboot back to production, run:
  kernel/usb/scripts/dwc3-v20-hwtest.sh collect
EOF
	fi
}

cmd_boot() {
	local bundle_dir="$DEFAULT_BUNDLE_DIR"
	local target="${TAB:-root@192.168.7.1}"
	local serial="${SER:-}"
	local force=0
	local no_lock=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--bundle-dir) bundle_dir=$2; shift 2 ;;
			--target) target=$2; shift 2 ;;
			--serial) serial=$2; shift 2 ;;
			--force) force=1; shift ;;
			--no-lock) no_lock=1; shift ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown boot arg: $1" ;;
		esac
	done

	[ -n "$serial" ] || die "need explicit fastboot serial: SER=<SN> or --serial <SN> (PITFALLS #371)"
	verify_bundle_checksums "$bundle_dir"
	local uts boot_img
	uts=$(read_bundle_field "$bundle_dir/manifest.json" uts)
	boot_img="$bundle_dir/$(read_bundle_field "$bundle_dir/manifest.json" boot_img)"
	[ -f "$boot_img" ] || die "boot.img missing: $boot_img"

	acquire_lock_if_needed "$no_lock"

	# If device is online via SSH, verify deployment + active slot _b before rebooting to fastboot
	if ssh_run "$target" 'true' >/dev/null 2>&1; then
		if [ "$force" != "1" ]; then
			ssh_run "$target" "[ -d '/lib/modules/$uts' ] && [ -f '/etc/systemd/system/$SERVICE_NAME' ]" \
				|| die "v20 modules or collector service not deployed yet (run \`deploy\` first)"
		fi
		local slot_txt
		slot_txt=$(ssh_run "$target" 'qbootctl -a 2>/dev/null || grep -o "androidboot.slot_suffix=[^ ]*" /proc/cmdline || true')
		case "$slot_txt" in
			*"_b"*|*"Active slot: b"*) : ;;
			*) die "refusing RAM boot: active slot is not _b ($slot_txt)" ;;
		esac
		log "device online on slot _b; rebooting to fastboot via to-fastboot.sh"
		TAB="$target" bash "$ROOT/device/scripts/to-fastboot.sh"
	else
		log "SSH not reachable at $target; assuming device is already in fastboot and running slot guard"
	fi

	log "booting $boot_img into RAM via b-slot-guarded fb-boot.sh (zero flash)"
	SER="$serial" bash "$ROOT/device/scripts/fb-boot.sh" "$boot_img"

	cat <<EOF

=== v20 RAM boot launched (zero flash; normal reboot returns to production) ===
Wait ~20 s for Linux + dwc3-v20-hwtest.service to start automatically.
Screen staying black is EXPECTED (headless usb-testing kernel) — DO NOT press power key.

Autonomous plug/unplug checklist (any order, take your time, no SSH needed):
  1. Long-edge device  : plug host USB-C cable into long edge (~10 s)
  2. Short-edge device : unplug long edge, wait ~3 s, plug into short edge (~10 s)
  3. Bidirectional swap: unplug short edge, wait ~3 s, plug back into long edge (~10 s)
  4. Long-edge host    : unplug cable, plug OTG peripheral (e.g. USB flash drive) into long edge (~10 s)
  5. Short-edge host   : unplug, wait ~3 s, plug OTG peripheral into short edge (~10 s)
  6. Overlap -EBUSY    : with one port active (e.g. long edge), ALSO plug a second partner
                         into the other port (~5 s) -> unplug the FIRST (owner) port while
                         leaving the second plugged (~5 s, verifies NO live handover) ->
                         unplug the second port (~3 s) -> re-plug the second port (~10 s,
                         verifies clean takeover after independent detach+reattach).

Optional live check (over USB or WLAN):
  kernel/usb/scripts/dwc3-v20-hwtest.sh status [--target root@<WLAN_IP>]

When finished, reboot normally (e.g. plug USB & run \`ssh root@192.168.7.1 'sync; systemctl reboot'\`),
then collect and auto-grade:
  kernel/usb/scripts/dwc3-v20-hwtest.sh collect
EOF
}

cmd_status() {
	local target="${TAB:-root@192.168.7.1}"
	while [ $# -gt 0 ]; do
		case "$1" in
			--target) target=$2; shift 2 ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown status arg: $1" ;;
		esac
	done
	ssh_run "$target" "printf 'uname=%s\nservice=%s\n\n' \"\$(uname -r)\" \"\$(systemctl is-active '$SERVICE_NAME' 2>/dev/null || true)\"; cat '$REMOTE_LOG_DIR/latest/progress.txt' 2>/dev/null || echo 'no progress.txt yet'"
}

cmd_collect() {
	local bundle_dir="$DEFAULT_BUNDLE_DIR"
	local target="${TAB:-root@192.168.7.1}"
	local boot_id=""
	local out_dir=""
	local from_dir=""
	local recovery_file=""
	local expected_uts=""
	local no_lock=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--bundle-dir) bundle_dir=$2; shift 2 ;;
			--target) target=$2; shift 2 ;;
			--boot-id) boot_id=$2; shift 2 ;;
			--out-dir) out_dir=$2; shift 2 ;;
			--from-dir) from_dir=$2; shift 2 ;;
			--recovery) recovery_file=$2; shift 2 ;;
			--expected-uts) expected_uts=$2; shift 2 ;;
			--no-lock) no_lock=1; shift ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown collect arg: $1" ;;
		esac
	done

	if [ -z "$expected_uts" ] && [ -f "$bundle_dir/manifest.json" ]; then
		expected_uts=$(read_bundle_field "$bundle_dir/manifest.json" uts)
	fi

	local ts
	ts=$(date -u +%Y%m%dT%H%M%SZ)
	[ -n "$out_dir" ] || out_dir="$DEFAULT_RUNS_DIR/$ts"
	mkdir -p "$out_dir"

	local raw_dir
	if [ -n "$from_dir" ]; then
		[ -d "$from_dir" ] || die "--from-dir not found: $from_dir"
		raw_dir="$from_dir"
		log "offline evaluation from $raw_dir"
	else
		acquire_lock_if_needed "$no_lock"
		raw_dir="$out_dir/raw"
		mkdir -p "$raw_dir"

		if [ -z "$boot_id" ]; then
			boot_id=$(ssh_run "$target" "readlink '$REMOTE_LOG_DIR/latest' 2>/dev/null || ls -1t '$REMOTE_LOG_DIR' | grep -v '^latest$' | head -n 1" | tr -d '\r\n')
		fi
		[ -n "$boot_id" ] || die "no test log directory found under $REMOTE_LOG_DIR on $target"
		log "harvesting boot_id=$boot_id from $target:$REMOTE_LOG_DIR/$boot_id"

		ssh_run "$target" "tar -czf - -C '$REMOTE_LOG_DIR/$boot_id' ." | tar -xzf - -C "$raw_dir"

		# Capture current host/device recovery snapshot
		recovery_file="$out_dir/recovery.txt"
		ssh_run "$target" "
			printf 'uts=%s\n' \"\$(uname -r)\"
			printf 'boot_id=%s\n' \"\$(head -n 1 /proc/sys/kernel/random/boot_id)\"
			qbootctl -a 2>/dev/null || true
			grep -o 'androidboot.slot_suffix=[^ ]*' /proc/cmdline || true
			printf 'pstore_count=%s\n' \"\$(find /sys/fs/pstore -mindepth 1 2>/dev/null | wc -l)\"
			printf 'battery=%s\n' \"\$(cat /sys/class/power_supply/qcom-battmgr-bat/capacity 2>/dev/null || echo na)\"
		" > "$recovery_file"
		log "captured post-reboot snapshot: $recovery_file"
	fi

	local eval_args=(
		"$raw_dir"
		--json-out "$out_dir/verdict.json"
		--report-out "$out_dir/report.md"
		--cover-out "$out_dir/cover-letter-snippet.txt"
	)
	[ -n "$expected_uts" ] && eval_args+=(--expected-uts "$expected_uts")
	[ -n "$recovery_file" ] && [ -f "$recovery_file" ] && eval_args+=(--recovery "$recovery_file")

	set +e
	python3 "$EVAL_PY" "${eval_args[@]}"
	local rc=$?
	set -e

	log "artifacts saved under $out_dir (report.md, verdict.json, cover-letter-snippet.txt)"
	return "$rc"
}

cmd_cleanup() {
	local bundle_dir="$DEFAULT_BUNDLE_DIR"
	local uts=""
	local target="${TAB:-root@192.168.7.1}"
	local purge_logs=0
	local no_lock=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--bundle-dir) bundle_dir=$2; shift 2 ;;
			--uts) uts=$2; shift 2 ;;
			--target) target=$2; shift 2 ;;
			--purge-logs) purge_logs=1; shift ;;
			--no-lock) no_lock=1; shift ;;
			-h|--help) usage; exit 0 ;;
			*) die "unknown cleanup arg: $1" ;;
		esac
	done

	if [ -z "$uts" ] && [ -f "$bundle_dir/manifest.json" ]; then
		uts=$(read_bundle_field "$bundle_dir/manifest.json" uts)
	fi

	acquire_lock_if_needed "$no_lock"

	local cur_uts
	cur_uts=$(ssh_run "$target" 'uname -r' | tr -d '\r\n') || die "cannot reach $target"
	if [ -n "$uts" ] && [ "$cur_uts" = "$uts" ]; then
		die "refusing cleanup while still running v20 test kernel ($cur_uts); reboot to production first"
	fi

	log "disabling and removing $SERVICE_NAME and $REMOTE_LIB_DIR on $target"
	ssh_run "$target" "
		systemctl disable --now '$SERVICE_NAME' 2>/dev/null || true
		rm -f '/etc/systemd/system/$SERVICE_NAME'
		rm -rf '$REMOTE_LIB_DIR'
		systemctl daemon-reload
	"

	if [ -n "$uts" ]; then
		log "removing /lib/modules/$uts on $target"
		ssh_run "$target" "rm -rf '/lib/modules/$uts'"
	fi

	if [ "$purge_logs" = "1" ]; then
		log "purging $REMOTE_LOG_DIR on $target (--purge-logs)"
		ssh_run "$target" "rm -rf '$REMOTE_LOG_DIR'"
	else
		log "kept $REMOTE_LOG_DIR on device (pass --purge-logs to delete)"
	fi

	log "DONE cleanup on $target"
}

main() {
	[ $# -gt 0 ] || { usage; exit 2; }
	local sub=$1
	shift
	case "$sub" in
		prepare) cmd_prepare "$@" ;;
		deploy)  cmd_deploy "$@" ;;
		boot)    cmd_boot "$@" ;;
		status)  cmd_status "$@" ;;
		collect) cmd_collect "$@" ;;
		cleanup) cmd_cleanup "$@" ;;
		-h|--help|help) usage ;;
		*) die "unknown subcommand: $sub" ;;
	esac
}

main "$@"
