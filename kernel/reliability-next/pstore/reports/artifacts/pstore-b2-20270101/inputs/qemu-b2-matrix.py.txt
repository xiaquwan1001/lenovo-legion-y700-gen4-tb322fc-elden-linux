#!/usr/bin/env python3
"""Run the pstore B2 arm64 QEMU matrix for a prebuilt Image."""
import re
import struct
import subprocess
import sys
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit(f"usage: {sys.argv[0]} IMAGE OUT_DIR")

image = Path(sys.argv[1]).resolve()
out = Path(sys.argv[2]).resolve()
out.mkdir(parents=True, exist_ok=True)
qemu = "qemu-system-aarch64"
base_dtb = out / "virt-base.dtb"
base_dts = out / "virt-base.dts"
if not base_dtb.exists():
    subprocess.run(
        [qemu, "-M", "virt,acpi=off,dumpdtb=" + str(base_dtb), "-m", "2048",
         "-smp", "2", "-nographic", "-serial", "none"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60,
        check=False,
    )
    subprocess.run(
        ["dtc", "-I", "dtb", "-O", "dts", str(base_dtb), "-o", str(base_dts)],
        check=True, stderr=subprocess.DEVNULL,
    )


def make_dtb(name, addr):
    dts = out / (name + ".dts")
    dtb = out / (name + ".dtb")
    if dtb.exists():
        return dtb
    text = base_dts.read_text()
    node = f'''\n\tramoops@{addr:x} {{\n\t\tcompatible = "ramoops";\n\t\treg = <0x00 0x{addr:x} 0x00 0x20000>;\n\t\trecord-size = <0x10000>;\n\t}};\n'''
    dts.write_text(text.replace("\tchosen {", node + "\tchosen {", 1))
    subprocess.run(
        ["dtc", "-I", "dts", "-O", "dtb", str(dts), "-o", str(dtb)],
        check=True, stderr=subprocess.DEVNULL,
    )
    return dtb


config = b"p0.test = 1\n\0"
config += b"\0" * (-len(config) % 4)
bootconfig = config + struct.pack("<II", len(config), sum(config)) + b"#BOOTCONFIG\n"
assert len(bootconfig) == 36
cpio = subprocess.run(
    ["cpio", "--quiet", "-o", "-H", "newc"],
    input=b"", stdout=subprocess.PIPE, check=True,
).stdout.ljust(4096, b"\0")

cases = [
    ("only", bootconfig, 0x50000000, True, ""),
    ("only-keep", bootconfig, 0x50000000, True, "retain_initrd"),
    ("tail", cpio + bootconfig, 0x50001000, True, ""),
    ("tail-keep", cpio + bootconfig, 0x50001000, True, "retain_initrd"),
    ("away", bootconfig, 0x52000000, True, ""),
    ("none", b"", 0x50000000, False, ""),
]
for name, payload, ramoops, has_initrd, extra in cases:
    payload_path = out / (name + ".payload")
    if has_initrd:
        payload_path.write_bytes(payload)
    args = [
        qemu, "-M", "virt,acpi=off", "-cpu", "cortex-a72", "-m", "2048",
        "-smp", "2", "-nographic", "-no-reboot", "-nic", "none",
        "-kernel", str(image), "-dtb", str(make_dtb(name, ramoops)),
    ]
    cmd = "console=ttyAMA0,115200 earlycon=pl011,0x09000000 loglevel=8 panic=-1"
    if has_initrd:
        args += ["-device", f"loader,file={payload_path},addr=0x50000000,force-raw=on"]
        cmd += f" initrd=0x50000000,{len(payload)} bootconfig"
    if extra:
        cmd += " " + extra
    log = out / (name + ".serial.log")
    with log.open("w") as stream:
        subprocess.run(
            ["timeout", "-k", "2", "15"] + args + ["-append", cmd],
            stdout=stream, stderr=subprocess.STDOUT, check=False,
        )
    text = log.read_text(errors="replace")
    counts = {
        "refusal": len(re.findall(r"refusing ramoops .*overlaps initrd pages", text)),
        "registered": len(re.findall(r"pstore: Registered ramoops|ramoops: using ", text)),
        "run_init": len(re.findall(r"Run /init as init process", text)),
        "unpack_failed": len(re.findall(r"Initramfs unpacking failed|unpacking failed", text, re.I)),
        "panic_oops": len(re.findall(r"Kernel panic|Oops|Unable to handle", text)),
        "bootconfig": len(re.findall(r"Load bootconfig:", text)),
        "freed_4k": len(re.findall(r"Freeing initrd memory: 4K", text)),
    }
    print(name, len(payload), hex(ramoops), counts)
    for line in text.splitlines():
        if re.search(
            r"Load bootconfig:|ramoops|Unpacking initramfs|Freeing initrd|Run /init|"
            r"test:|Kernel panic|Oops|unpacking failed", line, re.I,
        ):
            print("  " + line)
