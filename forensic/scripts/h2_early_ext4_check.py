#!/usr/bin/env python3
"""Offline ext4 layout check. Only synthetic files; damage is in memory only."""

import subprocess
import sys
import tempfile
from pathlib import Path

# Prefer system e2fsprogs over Android platform-tools. No external image argument.
ENV = {"LC_ALL": "C", "PATH": "/usr/sbin:/sbin:/usr/bin:/bin"}
WIDTH = 256
SIZE = 32 * 1024 * 1024


def run(*args):
    p = subprocess.run(args, env=ENV, text=True, capture_output=True, check=True)
    if args[-1] == "-V":
        return (p.stdout + p.stderr).strip()
    # debugfs can return zero even when the requested command failed.
    for line in p.stderr.splitlines():
        if not line.startswith("debugfs "):
            raise RuntimeError(line)
    return p.stdout


def check(root, requested):
    src = root / "src"
    src.mkdir()
    files = {
        "seed": (WIDTH, b"S\0\0"),
        "packed": (WIDTH, b"SCE"),
        "apart": (4096, b"SCE"),
    }
    for name, (stride, labels) in files.items():
        data = bytearray(2 * stride + WIDTH)
        for i, label in enumerate(labels):
            data[i * stride:i * stride + WIDTH] = bytes([label]) * WIDTH
        (src / name).write_bytes(data)

    image = root / "scratch.ext4"
    with image.open("xb") as f:
        f.truncate(SIZE)
    opts = ["-b", str(requested)] if requested else []
    run("mke2fs", "-q", "-t", "ext4", "-E", "nodiscard", *opts, "-d", src, image)

    def debug(command):
        return run("debugfs", "-R", command, image)  # no -w; preserve file contents

    stats = dict(line.split(":", 1) for line in debug("stats").splitlines() if ":" in line)
    block = int(stats["Block size"])
    features = stats["Filesystem features"].split()
    if (block not in (1024, 2048, 4096) or requested not in (None, block)
            or "has_journal" not in features or "needs_recovery" in features
            or stats["Filesystem state"].strip() != "clean"):
        raise ValueError("unexpected block size, journal or filesystem state")
    print(f"bytes={SIZE} requested={requested or 'auto'} block={block} state=clean")
    print("features:", *features)
    directory = int(debug("bmap / 0"))
    if directory <= 0:
        raise ValueError("missing root directory block")
    print(f"root directory logical=0 fs_block={directory}")
    for name, (stride, labels) in files.items():
        if debug(f"cat /{name}").encode("ascii") != (src / name).read_bytes():
            raise ValueError(f"file read mismatch: {name}")
        offsets = [i * stride for i in range(3)]
        logical = [pos // block for pos in offsets]
        mapping = {n: int(debug(f"bmap /{name} {n}")) for n in set(logical)}
        physical = [mapping[n] for n in logical]
        if (min(physical) <= 0 or directory in physical
                or len(set(physical)) != (3 if name == "apart" else 1)):
            raise ValueError(f"unexpected bmap: {name} {physical}")
        with image.open("rb") as f:
            blocks = {}
            for n in set(physical):
                f.seek(n * block)
                blocks[n] = bytearray(f.read(block))
                if len(blocks[n]) != block:
                    raise ValueError("short block")

        def matches():
            return "".join(
                "1" if blocks[n][pos % block:pos % block + WIDTH] == bytes([label]) * WIDTH else "0"
                for n, pos, label in zip(physical, offsets, labels)
            )

        if matches() != "111":
            raise ValueError(f"unexpected slot contents: {name}")
        print(f"{name} offsets={offsets} logical={logical} fs_blocks={physical} match=111")
        if name == "seed":
            continue
        # Counterfactual: mix an old first 512 B with a new suffix.
        # These are two synthetic payloads, not two writes to the same inode.
        last = blocks[physical[2]]
        if name == "packed":
            saved = last[:512]
            last[:512] = (src / "seed").read_bytes()[:512]
            mixed = matches()
            last[:512] = saved
            if mixed != "101":
                raise ValueError("unexpected splice result")
            print(f"RAM model: old_first_512_new_suffix={mixed}")
        # Two hypothetical loss scopes, not a crash or an ext4 write test.
        start = offsets[2] % block
        last[start:start + WIDTH] = bytes(WIDTH)
        narrow = matches()
        last[:] = bytes(block)
        wide = matches()
        if narrow != "110" or wide != ("110" if name == "apart" else "000"):
            raise ValueError("unexpected loss scope")
        print(f"RAM model: zero_event_slot={narrow} zero_event_block={wide}")


if __name__ == "__main__":
    if len(sys.argv) != 1:
        raise SystemExit("no arguments allowed")
    for tool in ("mke2fs", "debugfs"):
        print(run(tool, "-V"))
    for size in (None, 1024, 4096):
        with tempfile.TemporaryDirectory(prefix="h2-ext4-") as tmp:
            check(Path(tmp), size)
