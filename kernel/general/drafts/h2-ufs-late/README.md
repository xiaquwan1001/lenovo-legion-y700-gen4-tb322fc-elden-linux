# H2-C1 UFS-defer late-restart block witness (experimental only)

Disposable C1 kernel variant + `h2_blk_late.ko` for the 2026-12-31 route-2
normal-reboot control. It does **not** deploy to production and does not prove
the fenced-reboot root cause.

- C1 variant patch: [kernel/usb/patches/h2-ufs-late/0001-h2-ufs-late-variant.patch](../../../usb/patches/h2-ufs-late/0001-h2-ufs-late-variant.patch)
- Deferred-shutdown replay patch on top of 0001 (host/QEMU only, UTS `ufs2`): [0002-h2-ufs-late-replay-deferred-shutdown.patch](../../../usb/patches/h2-ufs-late/0002-h2-ufs-late-replay-deferred-shutdown.patch) — [report](../../../reliability-next/usb-recovery/reports/h2-c1-ufs-deferred-shutdown-20270101.md); local ufs2 bundle byte audit — [A4.4](../../../reliability-next/usb-recovery/reports/h2-c1-ufs2-bundle-20270101.md)
- Module: [h2_blk_late.c](h2_blk_late.c), [Kbuild](Kbuild)
- QEMU runner and negative-control PID 1: [h2-ufs-late-qemu.py](../../../../forensic/scripts/h2-ufs-late-qemu.py), [h2-ufs-late-pid1.c](../../../../forensic/scripts/h2-ufs-late-pid1.c)
- [UFS-PCI comparison (A4.5)](../../../reliability-next/usb-recovery/reports/h2-c1-ufs-pci-20270101.md): `--ufs-pci` replaces virtio with a QEMU UFS LU and checks WLUN shutdown returns against controller commands. [Offline replay](../../../../forensic/scripts/test-h2-ufs-pci.py).
- [Two-guest UFS recovery (A4.6)](../../../reliability-next/usb-recovery/reports/h2-c1-ufs-recovery-20270101.md): [QEMU-only rehearsal](../../../../forensic/scripts/h2_ufs_recovery.py) on a generated 120 MiB partition. [Replay](../../../../forensic/scripts/test-h2-ufs-recovery.py) checks both restoration and refusal to overwrite changed neighbours.
- Device normal-reboot control runner: [hs-mux-h2-ufs-late.sh](../../../usb/scripts/hs-mux-h2-ufs-late.sh)
- Frame verifier: [h2-ufs-late-verify.py](../../../usb/scripts/h2-ufs-late-verify.py)
- Report: [dwc3-v19-h2-c1-a2-routes-20261231.md](../../../usb/reports/dwc3-v19-h2-c1-a2-routes-20261231.md)

The module stores a fresh host challenge and boot UUID in an ARM frame in a
dedicated block partition, captures the exact C1 PID 1 emergency record in a
kmsg_dump callback, and writes/fsyncs/readback-verifies the LINE frame from the
sleepable `h2_late_commit` hook after `kmsg_dump`. On the real device only a
no-fault normal reboot control was performed; the dedicated block `pstoredump`
was fully backed up and restored byte-for-byte.

Build (variant tree is disposable under `device/out/`):

```sh
cp -a --reflink=auto /tmp/dwc3-h2-c1 device/out/h2-ufs-late/k
# edit .config CONFIG_LOCALVERSION="-h2-c1-ufs1", apply the variant patch
KDIR=device/out/h2-ufs-late/k JOBS=8 bash kernel/build/scripts/build-kernel.sh Image.gz
KDIR=device/out/h2-ufs-late/k JOBS=8 bash kernel/build/scripts/build-kernel.sh modules
mkdir -p device/out/h2-ufs-late/mod
cp kernel/general/drafts/h2-ufs-late/{Kbuild,h2_blk_late.c} device/out/h2-ufs-late/mod/
KDIR=device/out/h2-ufs-late/k JOBS=1 bash kernel/build/scripts/build-kernel.sh M="$PWD/device/out/h2-ufs-late/mod" modules
```

QEMU validation (raw virtio-blk file, disposable initramfs):

```sh
python3 forensic/scripts/h2-ufs-late-qemu.py \
  device/out/h2-ufs-late/k/arch/arm64/boot/Image \
  device/out/h2-ufs-late/mod/h2_blk_late.ko \
  device/out/h2-ufs-late/qemu-final restart restart command poweroff no-time
```
