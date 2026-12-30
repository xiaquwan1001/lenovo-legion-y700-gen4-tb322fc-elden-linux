#!/usr/bin/env bash
# H07, read-only while the parent's H07 lease is active. Run at project root.
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
[[ $RUN == elden-20261230T044140Z && $TASK == H07 ]]
export LC_ALL=C
A=kernel/build/reports/artifacts/daily-$RUN; E=$A/$TASK
T=kernel/cache/trees/active/daily-$RUN-$TASK
if [[ ${1:-} == --objects ]]; then
    python3 -B - "$T" "$E" <<'PY'
from pathlib import Path
from datetime import datetime,timezone
from hashlib import sha256
from subprocess import check_output
import sys, re
tree, e = map(Path, sys.argv[1:])
log = (e/'build.log').read_text()
assert log.count('rc=0 end=') == 2
assert not re.search(r'warning:|error:|警告[:：]|错误[:：]',log,re.I)
targets = re.findall(r'^\[build\] targets: (.+)$',log,re.M)
assert len(targets) == 2 and targets[0] == 'olddefconfig'
objs = targets[1].split()
syms = '''pm8941_pwrkey_probe qcom_pon_probe pmic_spmi_probe ramoops_probe
persistent_ram_new psblk_generic_blk_write psz_pstore_write pstore_dump pstore_register_pmsg
initrd_phys_range start_kernel xbc_init __crash_kexec reserve_crashkernel_generic
__arm64_sys_kexec_file_load kimage_load_segment vpanic copy_oldmem_page load_other_segments image_load'''.split()
assert len(set(objs)) == len(objs) == len(syms) == 20
start = datetime.fromisoformat(log.splitlines()[0]).timestamp()
end = datetime.fromisoformat(log.splitlines()[-1]).timestamp()+1
print('target\tmode\tbytes\tmtime_utc\tsha256\telf\tsymbol')
for name,symbol in zip(objs,syms):
    p = tree/name
    st = p.stat()
    assert st.st_size > 0 and start <= st.st_mtime < end, name
    cc = [l.split() for l in log.splitlines() if l.split() and l.split()[-1]==name and l.split()[0]=='CC']
    module = name in ['fs/pstore/blk.o','fs/pstore/zone.o']
    assert cc == [['CC','[M]',name] if module else ['CC',name]], (name,cc)
    hdr = check_output(['aarch64-linux-gnu-readelf','-hn',p],text=True)
    assert 'ELF64' in hdr and re.search(r'Type:\s+REL\b',hdr) and 'AArch64 feature: BTI, PAC' in hdr
    nm = check_output(['aarch64-linux-gnu-nm','--defined-only',p],text=True)
    assert len(re.findall(r' [tT] '+symbol+'$',nm,re.M)) == 1, name
    print(name,'m' if module else 'y',st.st_size,datetime.fromtimestamp(st.st_mtime,timezone.utc).isoformat(),sha256(p.read_bytes()).hexdigest(),'AArch64 REL BTI PAC',symbol,sep='\t')
PY
    exit 0
fi
[[ $# == 0 ]]
date -u +%FT%TZ
get() { awk -F '\t' -v k="$1" '$1==k{print $2}' "$A/H00/source.tsv"; }
g() { git -C "$T" "$@"; }
BASE=38d060ca77529cafec597c5858bb937b4a774b27
PARENT=8e6c3adc3a617e5bc13163945af4cbece30ee0f3
[[ $(get BASE) == "$BASE" && $(get PARENT) == "$PARENT" ]]
[[ $(g rev-parse HEAD) == "$BASE" && $(g rev-parse HEAD^) == "$PARENT" ]]
[[ $(g rev-parse HEAD^{tree}) == "$(get BASE_TREE)" ]]
g rev-parse HEAD HEAD^ HEAD^{tree}
sha256sum "$A/H00/"{source,owners,additional}.tsv
awk -F '\t' '$1 ~ /^(0001|V3|PON|PSTORE_BLK|NO_MAP|CONFIG|REPLAY)$/ {print $3 "  " $2}' "$A/H00/source.tsv" | sha256sum --check
cmp <(cut -f1-3 "$A/H00/owners.tsv") "$(get REPLAY)"
[[ $(wc -l < "$A/H00/owners.tsv") == 157 ]]
[[ $(awk -F '\t' '$4=="H07"{n++}END{print n+0}' "$A/H00/owners.tsv") == 0 ]]
cmp <(awk -F '\t' '$3=="H07"{print $1 "\t" $2}' "$A/H00/additional.tsv" | sort) <(tail -n +2 "$E/decisions.tsv" | cut -f1-2 | sort)
for i in decisions dt-needs forensics series objects; do
    awk -F '\t' 'NR==1{n=NF} NF!=n || n<2 {exit 1} END{print FILENAME,NR-1,"rows",n,"columns"}' "$E/$i.tsv"
done
printf 'owners vs replay 156/156; H07 replay 0, additional 5; decisions matched\n'
v3=$(get V3); pon=drivers/input/misc/pm8941-pwrkey.c
files=(fs/pstore/ram.c include/linux/initrd.h init/initramfs.c)
cmp <(g diff --name-only HEAD^ HEAD) <(printf '%s\n' "${files[@]}")
g diff --abbrev=9 HEAD^ HEAD | cmp - "$v3"
g diff --abbrev=9 HEAD^ HEAD | sha256sum
sha256sum "$v3" kernel/general/drafts/pstore-ram-initrd-overlap-v2-20261226/000[12]-*.patch
g ls-tree HEAD^ -- "${files[@]}"; g ls-tree HEAD -- "${files[@]}" fs/pstore/blk.c
g diff --exit-code HEAD -- "${files[@]}" fs/pstore/blk.c
g apply -R --check "$PWD/$v3"; echo 'v3 reverse check rc=0'
rc=0; g apply --check "$PWD/$v3" 2>&1 || rc=$?
echo "v3 repeat forward control rc=$rc (expect 1)"; [[ $rc == 1 ]]
[[ $(grep -c '^bool initrd_phys_range(' "$T/init/initramfs.c") == 1 ]]
[[ $(grep -c '^static bool ramoops_overlaps_initrd(' "$T/fs/pstore/ram.c") == 1 ]]
[[ $(grep -c 'if (ramoops_overlaps_initrd(dev, cxt))' "$T/fs/pstore/ram.c") == 1 ]]
rc=0; g grep -nE 'ramoops_skip_zone|ignoring %s zone|every zone overlaps the initrd|range->end = __pa\(initrd_end\)' HEAD -- "${files[@]}" || rc=$?
[[ $rc == 1 ]]; echo 'v3 definitions=1 each, probe calls=1; v2-only signatures=0'
rc=0; g grep -nE 'initrd_phys_range|ramoops_overlaps_initrd|ramoops_skip_zone' HEAD^ -- "${files[@]}" || rc=$?
[[ $rc == 1 ]]; echo 'parent guard names=0'
for k in PON PSTORE_BLK; do g apply --cached --check "$PWD/$(get "$k")"; echo "legacy $k BASE index check rc=0"; done
[[ $(g diff --name-only HEAD) == "$pon" && $(wc -l < "$E/series.tsv") == 2 ]]
patch=kernel/build/patches/daily-$RUN/$TASK/0001-elden-pmk8550-cache-pon-reason.patch
[[ $(awk -F '\t' 'NR==2 && $1==1{print $2}' "$E/series.tsv") == "$patch" ]]
awk -F '\t' 'NR==2{print $3 "  " $2}' "$E/series.tsv" | sha256sum --check
g diff --binary --full-index HEAD -- "$pon" | cmp - "$patch"
g apply --check --cached "$PWD/$patch"; g apply -R --check "$PWD/$patch"
g diff --check; g diff --cached --exit-code; g diff --numstat HEAD
printf 'export=tree diff; index forward + working reverse rc=0; staged paths=0\n'
"$T/scripts/checkpatch.pl" --no-tree - < "$patch"
sha256sum "$T/$pon" "$T/fs/pstore/blk.c" "$T/.config"
python3 -B - "$T" "$(get PON)" "$E" <<'PY'
from pathlib import Path
import re,sys
t,legacy,e = map(Path,sys.argv[1:]); old = legacy.read_text()
new = (t/'drivers/input/misc/pm8941-pwrkey.c').read_text()
rx = r'#define (PON_GEN23_\w+)\s+(0x\w+)'
regs = re.findall(rx,new)
assert len(regs)==7 and regs==re.findall(rx,old)
reads = re.findall(r'pm8941_pon_read\(pwrkey, (PON_\w+),',new)
assert reads==[k for k,v in regs]+['PON_RT_STS']
show = new.split('static int pm8941_pon_reason_show(')[1].split('DEFINE_SHOW_ATTRIBUTE')[0]
assert not re.search(r'regmap_|pm8941_pon_read',show)
assert 'debugfs_create_file("reason", 0444,' in new
assert all(k in new for k in ('"lenovo,elden"','"qcom,pmk8350-pon"','subtype == PON_SUBTYPE_GEN3_HLOS'))
assert new.index('if (pr->cached)')<new.index('pm8941_pon_read(pwrkey, PON_')<new.index('pr->cached = true;')
assert 'zone.panic_write =' not in (t/'fs/pstore/blk.c').read_text()
print('PON offsets match:',*[v for k,v in regs],'+ RT_STS; show direct HW reads=0, mode 0444; generic blk panic_write assignments=0')
for reason in ('poff_reason','fault_reason','s3_reset'):
    key='static const char * const pm8941_'+reason+'_names[] = {'
    field=lambda x: x.split(key)[1].split('};')[0].replace('\n+','\n')
    assert field(new)==field(old)
    size=len('+'.join(re.findall(r'"([^"]+)"',field(new))))
    assert size<144
    print(reason,'same tokens; worst-case joined length',size,'<144')
conf=(t/'.config').read_text().splitlines(); auto=(t/'include/config/auto.conf').read_text().splitlines()
fragment=(e/'config.fragment').read_text().splitlines()
assert len(set(fragment))==len(fragment)==21
for line in fragment: assert conf.count(line)==1 and auto.count(line.replace('"',''))==1, line
for line in ['# CONFIG_BOOT_CONFIG_FORCE is not set','# CONFIG_BOOT_CONFIG_EMBED is not set','CONFIG_ANDROID_BINDER_IPC_RUST=y','CONFIG_PROC_VMCORE=y','CONFIG_CRASH_RESERVE=y']:
    assert line in conf; print(line)
print('fragment vs .config + include/config/auto.conf 21/21; kernel.release:',(t/'include/config/kernel.release').read_text().strip())
PY
for o in fs/pstore/ram init/initramfs init/main lib/bootconfig; do
    aarch64-linux-gnu-nm -A "$T/$o.o" | grep -E ' [UT] (initrd_phys_range|xbc_init)$'
done
cmp "$E/config.fragment" "$E/config.cfg"; cmp "$E/build.log" "$E/build.txt"
bash "$E/verify.sh" --objects | cmp - "$E/objects.tsv"
echo 'object rows revalidated: target->CC/CC [M], bytes, timestamp, SHA256, REL, BTI PAC, nm symbols; build diagnostics=0'
prod=device/reports/artifacts/forensic-channel-20261219/device-2123-console-pstore_blk-0.txt
orig=kernel/general/reports/artifacts/vk214-ondevice-20261230/prod-dtb-run2/candidate-dmesg.txt
sha256sum kernel/build/versions/kernel-src-archive.tsv "$prod" "$orig" distro/packaging/elden-userland/files/etc/modprobe.d/pstore_blk.conf
for f in "$prod" "$orig"; do
    echo "historical (not current-run) $f"
    grep -noE 'Linux version [^ ]+|elden: pon .*|pstore_zone: registered pstore_blk .*|pstore: Registered pstore_blk .*|pstore_blk: attached .*|\(12288 KiB\) nomap non-reusable adsp-rpc-remote-heap' "$f"
done
date -u +%FT%TZ
