# Mu UEFI places the 64 MB GRUB initrd over the DTB no-map ramoops region

## Observed behaviour

Lenovo Y700 2024 (TB322FC, SM8750), active slot `_b`, Mu UEFI p71 payload
loaded by `fastboot boot`: GRUB on the ESP loads `/boot/Image`,
`/boot/initrd.img` (64,595,425 B) and `/boot/elden.dtb`. The initrd physical
range is `0xc1c10000-0xc59aa5e0` (0x3d9a5e0 bytes), which fully covers the DTB
`reserved-memory` node `ramoops@c2000000` (`reg = <0 0xc2000000 0 0x400000>`,
`no-map`, range `0xc2000000-0xc23fffff`).

With a guard kernel (pstore/ram refuses zones overlapping the live initrd),
dmesg shows the overlap and the boot continues to `/init`:

```
ramoops c2000000.ramoops: ignoring console zone 0xc2100000-0xc22fffff: it overlaps the initrd (0xc1c10000-0xc59aa5e0)
ramoops c2000000.ramoops: every zone overlaps the initrd; ramoops disabled for this boot
```

With the same enabled DTB and an unguarded kernel, the boot fails: ABL falls
back to `boot_b` (logfs `R68LOG n=3` confirms p71 loaded GRUB), and
`/sys/fs/pstore` has no record because the ramoops console overwrote it.
With `ramoops@c2000000 status=disabled` the unguarded kernel boots normally.

## Device and firmware

- Firmware: `uefi-preamble71-r1.img` sha256
  `9427e573280099a085e40db5925738c32616414eb7dc7eb1a23fc6d509e7fdcb`
  (67,194,880 B), built from `sunflower2333/mu_wide_platforms`
  `6b6ac42a7edcdef984497efe2280db5309eb0001` with p71 recipe (R54/R68/R76/R77/R78).
- ESP: LUN4 `vendor_boot_b`, FAT32 `ELDENSP`, image sha256 `af97b799…`;
  GRUB `/EFI/BOOT/BOOTAA64.EFI` reads `/boot/grub/grub.cfg` (sha256 `06c23a40…`).
- Guard kernel UTS: `7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff`;
  boot_id `948c9f76-51c9-4156-b1e3-7e94abb91abc`; cmdline includes
  `elden_bootmenu=grub elden_grub_token=20261226`.

## Steps

1. Set `ramoops@c2000000` status to `okay` in `/boot/elden.dtb`
   (`fdtput -t s prod-elden.dtb /reserved-memory/ramoops@c2000000 status okay`).
2. Boot p71 with active slot `_b`; let GRUB load `/boot/Image`,
   `/boot/initrd.img` and `/boot/elden.dtb`.
3. Read `dmesg | grep -i ramoops`.

Likely cause: firmware `AllocatePages` does not know Linux's DT
`reserved-memory`; possible fixes are GRUB allocating each `/reserved-memory`
range before loading initrd via LoadFile2, or firmware skipping those ranges.

Assisted-by: pi coding agent (LLM)
