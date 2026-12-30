# H2-C1 late-restart QEMU-only witness

`h2_late.c` is a **disposable QEMU virt** out-of-tree module, not a device patch or deployment candidate. It registers a one-shot `KMSG_DUMP_SHUTDOWN` observer and publishes the exact `<0>[ts][T1] reboot: Restarting system` record to a QEMU `ivshmem-plain` BAR. The host validates PL011 truth, boot UUID, per-run challenge, window, CRC and QMP disposition.

- Design report: [forensic/reports/h2-c1-late-restart-20261230.md](../../../../forensic/reports/h2-c1-late-restart-20261230.md)
- Runner: [forensic/scripts/h2-late-qemu.py](../../../../forensic/scripts/h2-late-qemu.py)
- Offline mutation tests: [forensic/scripts/test-h2-late-qemu.py](../../../../forensic/scripts/test-h2-late-qemu.py)
- Minimal negative-control first process: [forensic/scripts/h2-late-pid1.c](../../../../forensic/scripts/h2-late-pid1.c)

Build against a local copy of the C1 tree with the repository wrapper; do not alter the C1 tree or deploy this module:

```sh
w=device/out/h2-late
mkdir -p "$w"
cp -a --reflink=auto /tmp/dwc3-h2-c1 "$w/k"
mkdir -p "$w/mod"
cp kernel/general/drafts/h2-late-qemu/{Kbuild,h2_late.c} "$w/mod/"
KDIR="$w/k" JOBS=1 bash kernel/build/scripts/build-kernel.sh M="$w/mod" modules
```

`MODULE_LICENSE("GPL")` is required only for the prototype's exported kernel APIs (`kmsg_dump_register`, etc.); checkpatch is clean. The module refuses any DT root other than `linux,dummy-virt`. No production device or QEMU default output channel should load it.
