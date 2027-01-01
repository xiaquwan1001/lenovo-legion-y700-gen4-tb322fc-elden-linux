#!/usr/bin/env python3
"""Host-only decoder/simulator for the Android seccomp BPF filters embedded in
libandroid_runtime.so (bionic/libc/seccomp/seccomp_policy.cpp).

Usage:
  analyze-libandroid-runtime-seccomp.py <libandroid_runtime.so> [--dump]

Reads only the given file; prints symbol addresses, array contents, the full
BPF program as built by _set_seccomp_filter(), and a syscall simulation.
No network, no writes.
"""
import hashlib
import struct
import sys

AUDIT_ARCH_AARCH64 = 0xC00000B7
AUDIT_ARCH_ARM = 0x40000028
SECCOMP_RET_ALLOW = 0x7FFF0000
SECCOMP_RET_TRAP = 0x00030000
SECCOMP_RET_KILL_PROCESS = 0x80000000
SECCOMP_RET_ERRNO = 0x00050000

FILTER_NAMES = {
    0: "app (FilterType::APP=0)",
    1: "app_zygote (FilterType::APP_ZYGOTE=1)",
    2: "system (FilterType::SYSTEM=2)",
}


def read_elf_sections(b):
    if b[:4] != b"\x7fELF" or b[4] != 2 or b[5] != 1:
        raise SystemExit("not a 64-bit little-endian ELF")
    e_shoff = struct.unpack_from("<Q", b, 0x28)[0]
    e_shentsize = struct.unpack_from("<H", b, 0x3A)[0]
    e_shnum = struct.unpack_from("<H", b, 0x3C)[0]
    e_shstrndx = struct.unpack_from("<H", b, 0x3E)[0]
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        name, typ, flags, addr, offset, size, link, info, align, entsize = struct.unpack_from(
            "<IIQQQQIIQQ", b, off
        )
        secs.append(dict(name_off=name, type=typ, addr=addr, offset=offset, size=size,
                         link=link, entsize=entsize))
    shstr = secs[e_shstrndx]

    def cstr(start):
        end = b.index(b"\x00", start)
        return b[start:end].decode("utf-8", "replace")

    for s in secs:
        s["name"] = cstr(shstr["offset"] + s["name_off"])
    return secs


def parse_dynsym(b, secs):
    dynsym = next(s for s in secs if s["name"] == ".dynsym")
    strtab = secs[dynsym["link"]]
    syms = {}
    n = dynsym["size"] // 24
    for i in range(n):
        off = dynsym["offset"] + i * 24
        st_name, st_info, st_other, st_shndx, st_value, st_size = struct.unpack_from("<IBBHQQ", b, off)
        if st_name:
            start = strtab["offset"] + st_name
            name = b[start:b.index(b"\x00", start)].decode("utf-8", "replace")
        else:
            name = ""
        syms[name] = dict(value=st_value, size=st_size, info=st_info, shndx=st_shndx)
    return syms


def vaddr_to_off(secs, vaddr, size=1):
    for s in secs:
        if s["addr"] and s["addr"] <= vaddr < s["addr"] + s["size"]:
            if vaddr + size <= s["addr"] + s["size"]:
                return s["offset"] + (vaddr - s["addr"])
    raise SystemExit(f"vaddr {vaddr:#x} not in any section")


def decode_array(b, secs, syms, name):
    sym = syms[name]
    off = vaddr_to_off(secs, sym["value"], sym["size"])
    raw = b[off:off + sym["size"]]
    if len(raw) != sym["size"] or sym["size"] % 8:
        raise SystemExit(f"{name}: bad size")
    ins = [struct.unpack_from("<HBBI", raw, i * 8) for i in range(sym["size"] // 8)]
    size_sym = syms.get(name + "_size")
    size_val = None
    if size_sym:
        so = vaddr_to_off(secs, size_sym["value"], 8)
        size_val = struct.unpack_from("<Q", b, so)[0]
    return sym, raw, ins, size_val


def disasm(ins, start_idx=0):
    lines = []
    for i, (code, jt, jf, k) in enumerate(ins):
        idx = start_idx + i
        if code == 0x20:
            tgt = {0: "seccomp_data.nr (offset 0)",
                   4: "seccomp_data.arch (offset 4)"}.get(k, f"seccomp_data+{k} (arg?)")
            mn = f"LD.W ABS {tgt}"
        elif code == 0x15:
            mn = f"JEQ {k:#x} jt={jt} jf={jf}"
        elif code == 0x35:
            mn = f"JGE {k:#x} jt={jt} jf={jf}"
        elif code == 0x06:
            action = {SECCOMP_RET_ALLOW: "ALLOW", SECCOMP_RET_TRAP: "TRAP",
                      0x80000000: "KILL_PROCESS"}.get(k, f"RET {k:#x}")
            mn = f"RET {action} ({k:#x})"
        else:
            mn = f"op={code:#x} jt={jt} jf={jf} k={k:#x}"
        lines.append(f"{idx:4d} [local {i:3d}]: {mn}")
    return lines


def build_program(primary_ins, secondary_ins):
    """Reproduce _set_seccomp_filter() from bionic/libc/seccomp/seccomp_policy.cpp."""
    f = [(0x20, 0, 0, 4),
         (0x15, 2, 0, AUDIT_ARCH_AARCH64),
         (0x15, 1, 0, AUDIT_ARCH_ARM),                     # patched below
         (0x06, 0, 0, SECCOMP_RET_TRAP)]
    offset_to_secondary = len(f) - 2                       # == 2
    f.append((0x20, 0, 0, 0))                              # ExamineSyscall (nr)
    f.extend(primary_ins)
    f.append((0x06, 0, 0, SECCOMP_RET_TRAP))               # Disallow primary
    jump = len(f) - offset_to_secondary - 1
    if not 0 <= jump <= 255:
        raise SystemExit(f"jump {jump} > 255")
    f[offset_to_secondary] = (0x15, jump, 0, AUDIT_ARCH_ARM)
    f.append((0x20, 0, 0, 0))                              # ExamineSyscall (nr)
    f.extend(secondary_ins)
    f.append((0x06, 0, 0, SECCOMP_RET_TRAP))               # Disallow secondary
    return f


def seccomp_data_word(off, nr=0, arch=AUDIT_ARCH_AARCH64, args=(0, 0, 0, 0, 0, 0)):
    if off == 0:
        return nr & 0xFFFFFFFF
    if off == 4:
        return arch & 0xFFFFFFFF
    if 16 <= off < 16 + 6 * 8:
        n = (off - 16) // 8
        return (args[n] >> (32 if (off - 16) % 8 else 0)) & 0xFFFFFFFF
    raise SystemExit(f"unsupported seccomp_data load offset {off}")


def run_bpf(prog, nr, arch=AUDIT_ARCH_AARCH64, args=(0, 0, 0, 0, 0, 0)):
    A = 0
    pc = 0
    trace = []
    for _ in range(10000):
        if not 0 <= pc < len(prog):
            raise SystemExit(f"pc out of range {pc} / {len(prog)}")
        code, jt, jf, k = prog[pc]
        trace.append(pc)
        if code == 0x20:
            A = seccomp_data_word(k, nr=nr, arch=arch, args=args)
            pc += 1
        elif code == 0x15:
            pc += 1 + (jt if A == (k & 0xFFFFFFFF) else jf)
        elif code == 0x35:
            pc += 1 + (jt if A >= (k & 0xFFFFFFFF) else jf)
        elif code == 0x06:
            return k, trace
        else:
            raise SystemExit(f"unsupported opcode {code:#x} at {pc}")
    raise SystemExit("simulation loop")


def action_name(v):
    if v == SECCOMP_RET_ALLOW:
        return "SECCOMP_RET_ALLOW (0x7fff0000)"
    if v == SECCOMP_RET_TRAP:
        return "SECCOMP_RET_TRAP (0x00030000)"
    return f"0x{v:08x}"


def main():
    args = sys.argv[1:]
    if not args:
        raise SystemExit(__doc__)
    path = args[0]
    dump = "--dump" in args[1:]
    b = open(path, "rb").read()
    print(f"file: {path}")
    print(f"size: {len(b)} bytes")
    print(f"sha256: {hashlib.sha256(b).hexdigest()}")
    secs = read_elf_sections(b)
    syms = parse_dynsym(b, secs)
    print()
    print("=== relevant dynamic symbols ===")
    for name in sorted(syms):
        if "seccomp" in name or "_filter" in name:
            s = syms[name]
            print(f"  {name:40s} value={s['value']:#010x} size={s['size']}")

    arrays = {}
    for arch in ("arm64", "arm"):
        for kind in ("app", "app_zygote", "system"):
            nm = f"{arch}_{kind}_filter"
            if nm not in syms:
                print(f"  [skip] {nm} not present")
                continue
            sym, raw, ins, size_val = decode_array(b, secs, syms, nm)
            print()
            print(f"=== {nm} @ vaddr {sym['value']:#x} ({sym['size']} B = {len(ins)} sock_filter) "
                  f"sha256={hashlib.sha256(raw).hexdigest()} size_var={size_val}")
            arrays[(arch, kind)] = ins
            from collections import Counter
            print("    opcode histogram:", {f"0x{k:04x}": v for k, v in sorted(Counter(x[0] for x in ins).items())})
            if dump:
                for line in disasm(ins):
                    print("    " + line)

    for kind in ("app", "app_zygote", "system"):
        p = arrays.get(("arm64", kind))
        s = arrays.get(("arm", kind))
        if p is None or s is None:
            continue
        prog = build_program(p, s)
        idx = {"app": 0, "app_zygote": 1, "system": 2}[kind]
        print()
        print(f"=== full BPF program for {FILTER_NAMES[idx]} "
              f"({len(prog)} instructions, primary arm64 + secondary arm)")
        if dump:
            for line in disasm(prog):
                print("    " + line)
        arg_loads = [i for i, (c, jt, jf, k) in enumerate(prog) if c == 0x20 and k not in (0, 4)]
        print(f"    argument-load instructions: {len(arg_loads)} {arg_loads}")
        for label, nr, arch, a in [
            ("AARCH64 socket(AF_NETLINK=16,SOCK_RAW=3,0) __NR_socket=198", 198, AUDIT_ARCH_AARCH64, (16, 3, 0)),
            ("AARCH64 nr=16", 16, AUDIT_ARCH_AARCH64, (0, 0, 0)),
            ("AARCH64 nr=41 (x86_64 socket, not arm64)", 41, AUDIT_ARCH_AARCH64, (0, 0, 0)),
        ]:
            ret, trace = run_bpf(prog, nr=nr, arch=arch, args=a)
            print(f"    {label}: nr={nr} -> {action_name(ret)}  (path len={len(trace)})")
        allowed = []
        for nr in range(0, 2048):
            ret, _ = run_bpf(prog, nr=nr, arch=AUDIT_ARCH_AARCH64)
            if ret == SECCOMP_RET_ALLOW:
                allowed.append(nr)
        print(f"    AARCH64 allow set: {len(allowed)} syscall numbers in [0,2047]; "
              f"socket(198) in allow set: {198 in allowed}; "
              f"sendto(206) in allow set: {206 in allowed}; "
              f"sendmsg(211) in allow set: {211 in allowed}")
        allowed_arm = []
        for nr in range(0, 512):
            ret, _ = run_bpf(prog, nr=nr, arch=AUDIT_ARCH_ARM)
            if ret == SECCOMP_RET_ALLOW:
                allowed_arm.append(nr)
        print(f"    ARM compat allow set: {len(allowed_arm)} syscall numbers in [0,511]; "
              f"arm socket(281) in allow set: {281 in allowed_arm}")
        denied = sorted(set(range(0, 512)) - set(allowed))
        print(f"    AARCH64 denied in [0,511] ({len(denied)}): {denied[:40]}{' ...' if len(denied)>40 else ''}")


if __name__ == "__main__":
    main()
