# limbus-rootcap r127 host classifier package (U3/U4/U5)

Host-side companion for r127 lane E (`reports/limbus-rootcap-baseline-r127-20261217.md`).
Zero device action: these files are run on the host only, against text captured later
from a root Android target (or the droidloom cell).

| file | what |
|---|---|
| `host-u345-classify.py` | classifies one U3/U4/U5 sample and prints a verdict row (`HIT` / `CLEAN` / `RED`, exit 0 / 0 / 2). `--self-test` = 22 checks, including bad-value-must-red. |
| `SHA256SUMS` | `sha256sum -c` manifest for this package. |

## Usage

```sh
cd /home/xuqianhui/y700-elden
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py u3-environ <snapshot/environ> --out u3-verdict.tsv
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py u4-kernel <modules> <kallsyms> [sysmodule-list] --out u4-verdict.tsv
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py u5-mountstats <snapshot/mountstats> --out u5-verdict.tsv
```

Device-side sampling command blocks (not executed in r127) live in
`out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh` (`G0` / `U4` / `U3U5`).

## Rules encoded

- Bad input is always `RED` (exit 2): empty file, missing file, malformed `/proc/modules`
  or `/proc/kallsyms` lines, non-KEY=VALUE environ, text without `device ... mounted on ...`.
  A broken sample can never pass as `CLEAN`.
- Tokens flagged: `droidloom|elden|kernelsu|sukisu|apatch|magisk|zygisk|shamiko|riru|lsposed|frida|xposed`
  (plus `LD_PRELOAD` / `DROIDLOOM_CELL` keys for environ). Bare `rust` is deliberately not a token
  (r108 U4 pitfall: `trust` poisoning; kernel `rust_binder`/`rust_helper` are stock).
- Read-only analyzers only; no device, no ptrace, no `.sealing_reports` writes.

## Self-test (r127, host)

`SELFTEST result=PASS total=22 pass=22 fail=0` — log:
`out/limbus-rootcap-r127-20261217/logs/u345-classify.selftest.log`.
