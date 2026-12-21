#!/usr/bin/env python3
"""Awinc AW86927/AW86937 RAM-waveform firmware generator (y700-gen4-haptic.bin).

The aw86927 driver loads this blob with request_firmware() and copies
everything from file offset 4 onwards into the chip SRAM starting at the
base address stored in the header (aw86927_ram_load(), aw86927.c:761-839).
The file therefore is:

  off 0   __be16  checksum     sum(byte[2:]) & 0xffff
  off 2   __be16  base address SRAM address of the first copied byte (>= 0x800)
  off 4   u8      version      first SRAM byte; opaque to the driver
  off 5   N x (__be16 start, __be16 end)
                               SRAM address of each waveform, inclusive end;
                               N = (first - base - 1) / 4 where "first" is the
                               start address of waveform 1
  off 5+4N        payload      waveform samples, two's complement, contiguous

Sample values are the drive magnitude, two's complement. Profiles either
reuse the table the upstream driver already writes to this chip
(aw86927_waveform[], aw86927.c:226-237) or synthesise the same shape:
round(amplitude * sin(i / 16.25)) - that documented formula is only an
approximation of the upstream table (70 of 102 samples differ by +1), so the
upstream bytes are the authority for "sine".

Commands:
  parse  FILE [--json]                     dump header + waveform table
  emit   --out FILE (--in FILE | --spec J | --profile NAME)
                                           re-serialise / build a blob
  gen    --profile NAME --out FILE         build an uncalibrated blob
  verify --blob FILE [--against FILE]      driver check chain (byte compare
                                           against the vendor blob if given)
"""

import argparse
import hashlib
import json
import math
import sys

RAM_BASE_ADDR = 0x800
# aw86927_ram_load(): sram_end = model == AW86927 ? 0x1000 : 0x2000
SRAM_END = {"aw86927": 0x1000, "aw86937": 0x2000, "aw86938": 0x2000}
# vendor blob byte at file offset 4; the driver never looks at it
VENDOR_VERSION = 0x85
# samples per waveform in the upstream table, kept for synthesised profiles
SINE_POINTS = 102
SINE_DIVISOR = 16.25
# aw86927_waveform[], aw86927.c:226-237 -- what the upstream driver writes
# into SRAM when no firmware-name property is present
UPSTREAM_SINE = bytes([
    0x00, 0x05, 0x0a, 0x0f, 0x14, 0x1a, 0x1f, 0x23, 0x28, 0x2d, 0x31, 0x35,
    0x39, 0x3d, 0x41, 0x44, 0x47, 0x4a, 0x4c, 0x4f, 0x51, 0x52, 0x53, 0x54,
    0x55, 0x55, 0x55, 0x55, 0x55, 0x54, 0x52, 0x51, 0x4f, 0x4d, 0x4a, 0x47,
    0x44, 0x41, 0x3d, 0x3a, 0x36, 0x31, 0x2d, 0x28, 0x24, 0x1f, 0x1a, 0x15,
    0x10, 0x0a, 0x05, 0x00, 0xfc, 0xf6, 0xf1, 0xec, 0xe7, 0xe2, 0xdd, 0xd8,
    0xd4, 0xcf, 0xcb, 0xc7, 0xc3, 0xbf, 0xbc, 0xb9, 0xb6, 0xb4, 0xb1, 0xb0,
    0xae, 0xad, 0xac, 0xab, 0xab, 0xab, 0xab, 0xab, 0xac, 0xae, 0xaf, 0xb1,
    0xb3, 0xb6, 0xb8, 0xbc, 0xbf, 0xc2, 0xc6, 0xca, 0xce, 0xd3, 0xd7, 0xdc,
    0xe1, 0xe6, 0xeb, 0xf0, 0xf5, 0xfb,
])
PROFILES = ("sine", "sine-formula", "sine3", "sine4")


class FormatError(Exception):
    pass


class Waveform:
    def __init__(self, start, samples):
        self.start = start
        self.samples = bytes(samples)

    @property
    def end(self):
        return self.start + len(self.samples) - 1


class Blob:
    def __init__(self, base, version, waveforms, payload=None):
        self.base = base
        self.version = version
        self.waveforms = waveforms
        self.payload = b"" if payload is None else bytes(payload)

    @property
    def table_bytes(self):
        return 4 * len(self.waveforms)


def sine_samples(amplitude, points=SINE_POINTS):
    """Two's complement drive magnitude, same curve as the driver's table."""
    return bytes(round(amplitude * math.sin(i / SINE_DIVISOR)) & 0xFF
                 for i in range(points))


def profile_waveforms(name, amplitude=None):
    if name == "sine":
        if amplitude is not None:
            raise FormatError("profile 'sine' is the upstream table; use "
                              "'sine-formula' to synthesise an amplitude")
        return [UPSTREAM_SINE]
    if name == "sine-formula":
        return [sine_samples(84 if amplitude is None else amplitude)]
    if name in ("sine3", "sine4"):
        peak = 84 if amplitude is None else amplitude
        levels = (0.5, 0.75, 1.0) if name == "sine3" else (0.25, 0.5, 0.75, 1.0)
        return [sine_samples(round(peak * scale)) for scale in levels]
    raise FormatError(f"unknown profile {name!r} (known: {', '.join(PROFILES)})")


def build(waveforms, base=RAM_BASE_ADDR, version=VENDOR_VERSION):
    """Lay the waveforms out contiguously right after the header/table."""
    first = base + 1 + 4 * len(waveforms)
    placed, addr = [], first
    for samples in waveforms:
        placed.append(Waveform(addr, samples))
        addr += len(samples)
    blob = Blob(base, version, placed)
    blob.payload = b"".join(w.samples for w in placed)
    return blob


def parse(data):
    if len(data) < 9:
        raise FormatError(f"too short for a header + one waveform: {len(data)} B")
    base = int.from_bytes(data[2:4], "big")
    version = data[4]
    first = int.from_bytes(data[5:7], "big")
    if first <= base or (first - base - 1) % 4:
        raise FormatError(
            f"first waveform address 0x{first:x} does not follow the table "
            f"after base 0x{base:x} (needs (first-base-1) %% 4 == 0)")
    count = (first - base - 1) // 4
    table_end = 4 + 1 + 4 * count
    if table_end > len(data):
        raise FormatError(f"waveform table of {count} entries overruns the file")
    # payload byte i sits at SRAM address base + table_end - 4 + i
    origin = base + table_end - 4
    waveforms = []
    for i in range(count):
        off = 5 + 4 * i
        start = int.from_bytes(data[off:off + 2], "big")
        end = int.from_bytes(data[off + 2:off + 4], "big")
        if end < start:
            raise FormatError(f"waveform {i + 1} 0x{start:x}..0x{end:x} "
                              f"has end < start")
        lo = table_end + start - origin
        hi = lo + end - start + 1
        if start < origin or lo < table_end or hi > len(data):
            raise FormatError(
                f"waveform {i + 1} 0x{start:x}..0x{end:x} falls outside the "
                f"payload (0x{origin:x}..0x{base + len(data) - 5:x})")
        waveforms.append(Waveform(start, data[lo:hi]))
    return Blob(base, version, waveforms, data[table_end:])


def emit(blob):
    body = bytearray(blob.base.to_bytes(2, "big"))
    body.append(blob.version)
    for wave in blob.waveforms:
        body += wave.start.to_bytes(2, "big")
        body += wave.end.to_bytes(2, "big")
    payload = blob.payload
    if not payload:
        payload = b"".join(w.samples for w in blob.waveforms)
    body += payload
    checksum = sum(body) & 0xFFFF
    return checksum.to_bytes(2, "big") + bytes(body)


def addr_of_payload(blob):
    """SRAM address of the first payload byte (== first waveform address)."""
    return blob.base + 1 + 4 * len(blob.waveforms)


def driver_check(data, model="aw86937", waveform_index=1):
    """Replay aw86927_ram_load()'s validation chain. Returns error strings."""
    errors = []
    sram_end = SRAM_END[model]
    if len(data) < 9 or len(data) > sram_end - RAM_BASE_ADDR:
        return [f"length {len(data)} B outside 9..{sram_end - RAM_BASE_ADDR} "
                f"for {model}"]
    checksum = sum(data[2:]) & 0xFFFF
    base = int.from_bytes(data[2:4], "big")
    first = int.from_bytes(data[5:7], "big")
    if checksum != int.from_bytes(data[0:2], "big"):
        errors.append(f"checksum 0x{int.from_bytes(data[0:2], 'big'):04x} "
                      f"!= computed 0x{checksum:04x}")
    if base < RAM_BASE_ADDR:
        errors.append(f"base 0x{base:x} below 0x{RAM_BASE_ADDR:x}")
    if base + len(data) - 4 > sram_end:
        errors.append(f"payload end 0x{base + len(data) - 4:x} above SRAM "
                      f"end 0x{sram_end:x} for {model}")
    if first <= base:
        errors.append(f"first waveform 0x{first:x} not above base 0x{base:x}")
    elif (first - base - 1) % 4:
        errors.append(f"first waveform 0x{first:x} not 4-byte aligned after "
                      f"the table ((first-base-1) % 4 != 0)")
    elif first >= base + len(data) - 4:
        errors.append(f"first waveform 0x{first:x} past the payload end "
                      f"0x{base + len(data) - 4:x}")
    count = (first - base - 1) // 4
    if waveform_index > count:
        errors.append(f"waveform_index {waveform_index} > {count} waveforms")
    if errors:
        return errors
    off = 5 + (waveform_index - 1) * 4
    start = int.from_bytes(data[off:off + 2], "big")
    end = int.from_bytes(data[off + 2:off + 4], "big")
    if start < first:
        errors.append(f"selected waveform start 0x{start:x} below first "
                      f"0x{first:x}")
    if end < start:
        errors.append(f"selected waveform end 0x{end:x} < start 0x{start:x}")
    if end >= base + len(data) - 4:
        errors.append(f"selected waveform end 0x{end:x} past the last copied "
                      f"byte 0x{base + len(data) - 5:x}")
    return errors


def check_all(data, blob, model):
    """A new blob is only useful if every waveform index the DT may name works."""
    errors = []
    for index in range(1, max(len(blob.waveforms), 1) + 1):
        errors += [f"waveform_index {index}: {err}"
                   for err in driver_check(data, model, index)]
    return errors


def summary(blob, data):
    lines = [
        f"size            {len(data)} B",
        f"checksum        stored 0x{int.from_bytes(data[0:2], 'big'):04x} "
        f"computed 0x{sum(data[2:]) & 0xFFFF:04x}",
        f"base            0x{blob.base:04x}",
        f"version         0x{blob.version:02x}",
        f"waveforms       {len(blob.waveforms)}",
        f"payload         {len(blob.payload)} B at 0x"
        f"{addr_of_payload(blob):04x}",
        f"sha256          {hashlib.sha256(data).hexdigest()}",
    ]
    expect = addr_of_payload(blob)
    for i, wave in enumerate(blob.waveforms, 1):
        lines.append(f"  [{i:>2}] 0x{wave.start:04x}..0x{wave.end:04x} "
                     f"{len(wave.samples):>5} B")
        if wave.start != expect:
            lines.append(f"       ^ gap/overlap: expected 0x{expect:04x}")
        expect = wave.end + 1
    if expect != addr_of_payload(blob) + len(blob.payload):
        lines.append(f"  last waveform ends at 0x{expect - 1:04x}, payload ends "
                     f"at 0x{addr_of_payload(blob) + len(blob.payload) - 1:04x}: "
                     f"{addr_of_payload(blob) + len(blob.payload) - expect} "
                     f"trailing B")
    return "\n".join(lines)


def blob_to_json(blob):
    return {
        "base": blob.base,
        "version": blob.version,
        "payload_hex": blob.payload.hex(),
        "waveforms": [{"start": w.start, "end": w.end,
                       "samples_hex": w.samples.hex()} for w in blob.waveforms],
    }


def blob_from_spec(spec):
    base = spec.get("base", RAM_BASE_ADDR)
    version = spec.get("version", VENDOR_VERSION)
    entries = spec["waveforms"]
    if "payload_hex" in spec:
        blob = Blob(base, version, [
            Waveform(e["start"], bytes.fromhex(e["samples_hex"])) for e in entries
        ])
        blob.payload = bytes.fromhex(spec["payload_hex"])
        return blob
    if all("samples_hex" in e for e in entries):
        waveforms = [bytes.fromhex(e["samples_hex"]) for e in entries]
        return build(waveforms, base, version)
    waveforms = []
    for e in entries:
        if "samples_hex" in e:
            waveforms.append(bytes.fromhex(e["samples_hex"]))
        else:
            waveforms.append(sine_samples(e.get("amplitude", 84),
                                          e.get("points", SINE_POINTS)))
    return build(waveforms, base, version)


def read(path):
    with open(path, "rb") as handle:
        return handle.read()


def write(path, data):
    with open(path, "wb") as handle:
        handle.write(data)
    print(f"wrote {path}: {len(data)} B sha256 {hashlib.sha256(data).hexdigest()}")


def cmd_parse(args):
    data = read(args.file)
    blob = parse(data)
    if args.json:
        print(json.dumps(blob_to_json(blob), indent=1))
        return 0
    print(summary(blob, data))
    return 0


def cmd_emit(args):
    if args.input:
        blob = parse(read(args.input))
        print(f"re-serialising {args.input} from its parsed model")
    elif args.spec:
        with open(args.spec, "r", encoding="utf-8") as handle:
            blob = blob_from_spec(json.load(handle))
        print(f"building from spec {args.spec}")
    elif args.profile:
        blob = build(profile_waveforms(args.profile, args.amplitude))
        print(f"building profile {args.profile!r}")
    else:
        raise SystemExit("emit needs --in, --spec or --profile")
    data = emit(blob)
    errors = check_all(data, blob, args.model)
    if errors:
        for err in errors:
            print(f"driver check: {err}", file=sys.stderr)
        return 1
    write(args.out, data)
    print(summary(parse(data), data))
    return 0


def cmd_gen(args):
    blob = build(profile_waveforms(args.profile, args.amplitude),
                 args.base, args.version)
    data = emit(blob)
    errors = check_all(data, blob, args.model)
    if errors:
        for err in errors:
            print(f"driver check: {err}", file=sys.stderr)
        return 1
    write(args.out, data)
    print(summary(parse(data), data))
    return 0


def cmd_verify(args):
    data = read(args.blob)
    errors = driver_check(data, args.model, args.waveform_index)
    print(f"driver check chain ({args.model}, waveform_index "
          f"{args.waveform_index}): {len(errors)} error(s)")
    for err in errors:
        print(f"  FAIL {err}")
    blob = parse(data)
    print(summary(blob, data))
    if args.against:
        ref = read(args.against)
        same = ref == data
        print(f"byte compare: {args.blob} vs {args.against}")
        print(f"  size   {len(data)} vs {len(ref)}")
        print(f"  sha256 {hashlib.sha256(data).hexdigest()}")
        print(f"         {hashlib.sha256(ref).hexdigest()}")
        if not same:
            for i, (a, b) in enumerate(zip(data, ref)):
                if a != b:
                    print(f"  first difference at offset {i}: "
                          f"0x{a:02x} != 0x{b:02x}")
                    break
            print("  result IDENTICAL" if same else "  result DIFFERENT")
            return 1
        print("  result IDENTICAL (byte for byte)")
    return 1 if errors else 0


def main(argv=None):
    parser = argparse.ArgumentParser(
        description=__doc__.splitlines()[0],
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="blob layout documented in the module docstring")
    sub = parser.add_subparsers(dest="command", required=True)

    p_parse = sub.add_parser("parse", help="dump header and waveform table")
    p_parse.add_argument("file")
    p_parse.add_argument("--json", action="store_true")
    p_parse.set_defaults(func=cmd_parse)

    p_emit = sub.add_parser("emit", help="serialise a blob")
    p_emit.add_argument("--out", required=True)
    p_emit.add_argument("--in", dest="input",
                        help="re-serialise this blob's parsed model")
    p_emit.add_argument("--spec", help="JSON spec (see README)")
    p_emit.add_argument("--profile", help="named waveform profile")
    p_emit.add_argument("--amplitude", type=int,
                        help="override the profile's sine amplitude")
    add_check_args(p_emit)
    p_emit.set_defaults(func=cmd_emit)

    p_gen = sub.add_parser("gen", help="build an uncalibrated blob")
    p_gen.add_argument("--profile", required=True)
    p_gen.add_argument("--out", required=True)
    p_gen.add_argument("--amplitude", type=int)
    p_gen.add_argument("--base", type=lambda v: int(v, 0), default=RAM_BASE_ADDR)
    p_gen.add_argument("--version", type=lambda v: int(v, 0),
                       default=VENDOR_VERSION)
    add_check_args(p_gen)
    p_gen.set_defaults(func=cmd_gen)

    p_verify = sub.add_parser("verify", help="replay the driver check chain")
    p_verify.add_argument("--blob", required=True)
    p_verify.add_argument("--against", help="reference blob for a byte compare")
    add_check_args(p_verify)
    p_verify.set_defaults(func=cmd_verify)

    args = parser.parse_args(argv)
    try:
        return args.func(args)
    except FormatError as err:
        print(f"format error: {err}", file=sys.stderr)
        return 2


def add_check_args(parser):
    parser.add_argument("--model", default="aw86937",
                        choices=sorted(SRAM_END))
    parser.add_argument("--waveform-index", type=int, default=1)


if __name__ == "__main__":
    sys.exit(main())
