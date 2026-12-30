#!/usr/bin/env bash
# Host-only H02 verification. Invoke from project root before returning the tree.
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
test "$TASK" = H02
export LC_ALL=C
export A="$PWD/kernel/build/reports/artifacts/daily-$RUN"
export E="$A/$TASK" T="$PWD/kernel/cache/trees/active/daily-$RUN-$TASK"
export W="$PWD/device/out/daily-$RUN/$TASK"
export PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH"
command -v build-slot >/dev/null || exit 1
git -C "$T" diff --check
git -C "$T" diff --cached --quiet
git diff --cached --quiet -- "$E" "kernel/display/patches/daily-$RUN/$TASK" "kernel/haptics/patches/daily-$RUN/$TASK"
python3 -B - <<'PY'
import csv, hashlib, json, os, re, subprocess
from pathlib import Path
import dtschema
from jsonschema import Draft7Validator as Validator

A,E,T,W=(Path(os.environ[x]) for x in ('A','E','T','W'))
H=A/'H00'
def run(*args): return subprocess.check_output(args,text=True)
def sha(f): return hashlib.sha256(Path(f).read_bytes()).hexdigest()
def rows(f):
    with open(f) as fp: items=list(csv.DictReader(fp,delimiter='\t'))
    assert items and all(None not in r and all(r.values()) for r in items), f
    return items
base='38d060ca77529cafec597c5858bb937b4a774b27'
assert run('git','-C',T,'rev-parse','HEAD').strip()==base
owned=[(r['series'],r['path']) for f in ['owners.tsv','additional.tsv'] for r in rows(H/f) if r['owner']=='H02']
decisions=rows(E/'decisions.tsv'); series=rows(E/'series.tsv')
assert list(decisions[0])==['series','path','decision','anchor','reason']
assert [(r['series'],r['path']) for r in decisions]==owned
assert all(r['decision'] in ['用上游','移植','已替代','不适用'] for r in decisions)
paths={p for _,p in owned}
assert len(owned)==7 and len(paths)==6
assert {s[3:] for s in run('git','-C',T,'status','--porcelain','-uall').splitlines()}==paths
assert list(series[0])==['order','path','sha256'] and [r['order'] for r in series]==['1','2']
changed=[]
for row in series:
    patch=Path(row['path']); assert not patch.is_absolute() and sha(patch)==row['sha256']
    assert 'Signed-off-by:' not in patch.read_text()
    changed.extend(line.split('\t')[2] for line in run('git','apply','--numstat',patch).splitlines())
assert sorted(changed)==sorted(paths)
for name in paths: assert sha(T/name)==sha(W/'replay-isolated'/name)
print('H00 decisions 7/7; unique paths 6/6; patches 2/2 hashes; isolated replay 6/6 byte-identical; no staged changes in H02')
assert len(rows(E/'dt-needs.tsv'))==12
assert [r['role'] for r in rows(E/'input.tsv')]==['touch','left','right','virtual-control']
print('TSVs: 12 DT needs; 3 physical roles + 1 exclusion; headers and fields present')

# Deliberately test only the compatible and firmware conditions. No DTB here.
root=T/'Documentation/devicetree/bindings/input'
aw=dtschema.DTSchema(str(root/'awinic,aw86927.yaml')).fixup()
nt=dtschema.DTSchema(str(root/'touchscreen/novatek,nt36536-ts.yaml')).fixup()
a,b,c='awinic,aw86927','awinic,aw86937','awinic,aw86938'
for schema,values,expected in [(aw,[b,a],True),(aw,[b],False),(aw,[a,b],False),
    (aw,[a],True),(aw,[c,a],True),(nt,['novatek,nt36536-ts'],True),(nt,['novatek,nt36536'],False)]:
    actual=Validator(schema['properties']['compatible']).is_valid(values)
    print('compatible fragment',values,'accepted=',actual,'expected=',expected)
    assert actual==expected
for compat,fw,expected in [([b,a],False,False),([b,a],True,True),([a],False,True)]:
    obj={'compatible':compat}
    if fw: obj['firmware-name']=['awinic/y700-gen4-haptic.bin']
    actual=Validator({'allOf':aw['allOf']}).is_valid(obj)
    print('firmware conditional',compat,'present=',fw,'accepted=',actual,'expected=',expected)
    assert actual==expected
print('Synthetic schema fragment checks 10/10 (not dtbs_check)')

cfg=[s for s in (E/'config.fragment').read_text().splitlines() if s.startswith('CONFIG_')]
assert len(cfg)==len(set(cfg))==14
for name in ['.config','include/config/auto.conf']:
    lines=(T/name).read_text().splitlines()
    for line in cfg+['CONFIG_ARM64_BTI_KERNEL=y','CONFIG_ANDROID_BINDER_IPC_RUST=y','CONFIG_QCOM_GENI_SE=y','CONFIG_QCOM_GPI_DMA=y','CONFIG_DRM_PANEL_NOVATEK_NT36536=y']:
        assert lines.count(line)==1, (name,line)
    print(name,sha(T/name),'14/14 fragment + BTI/Rust Binder/GENI/GPI/panel=y')
print('UTS (local object build only):',(T/'include/config/kernel.release').read_text().strip())
for part in ('config','objects','dirs'):
    log=(W/f'{part}.raw.log').read_text()
    diagnostics=[x for x in log.splitlines() if re.search(r'\b(warning|error|fatal):|警告|错误',x,re.I)]
    assert not diagnostics,diagnostics
    print(part,'compiler diagnostics:',len(diagnostics))
for folder,drv,init,strings,refs in [
    ('touchscreen','novatek-nvt36xxx-spi','nvt36xxx',['novatek,nt36536-ts','NVTCapacitiveTouchScreen'],['devm_drm_panel_add_follower','input_mt_init_slots']),
    ('misc','aw86927','aw86927',['awinic,aw86937','awinic,aw86927','aw86927-haptics'],['regmap_noinc_read','regmap_noinc_write','input_ff_create_memless'])]:
    obj=T/'drivers/input'/folder/(drv+'.o'); arc=obj.parent/'built-in.a'
    assert obj.stat().st_size>0 and run('aarch64-linux-gnu-ar','t',arc).splitlines().count(str(obj))==1
    print(obj.relative_to(T),'bytes=',obj.stat().st_size,'sha256=',sha(obj),'archive count=1')
    cmd=(obj.parent/('.'+obj.name+'.cmd')).read_text().splitlines()[0]
    assert ' -DMODULE ' not in cmd and '-mbranch-protection=pac-ret+bti' in cmd
    header=run('aarch64-linux-gnu-readelf','-h',obj)
    assert 'AArch64' in header and 'REL (Relocatable file)' in header
    assert '.initcall6.init' in run('aarch64-linux-gnu-readelf','-WS',obj)
    assert 'BTI, PAC' in run('aarch64-linux-gnu-readelf','-n',obj)
    symbols=run('aarch64-linux-gnu-nm',obj).splitlines()
    assert any('__initcall__' in s and s.endswith(init+'_driver_init6') for s in symbols)
    assert any(s.endswith(' t '+init+'_probe') for s in symbols)
    assert not any(s.endswith(' init_module') for s in symbols)
    for name in ['input_register_device','devm_request_threaded_irq','request_firmware']+refs:
        assert any(s.endswith(' U '+name) for s in symbols),name
    text=run('aarch64-linux-gnu-strings','-a',obj).splitlines()
    assert all(s in text for s in strings)
    print('  AArch64 REL / BTI, PAC / .initcall6.init / no -DMODULE / probe / IRQ / FW / input:',*strings,*refs)
owner='elden:'+os.environ['RUN']+'-H02'
assert not [l for l in json.loads(run('build-slot','json'))['leases'] if l['owner']==owner]
print('H02 build-slot owner leases=0; tree retained:',T.name)
PY
