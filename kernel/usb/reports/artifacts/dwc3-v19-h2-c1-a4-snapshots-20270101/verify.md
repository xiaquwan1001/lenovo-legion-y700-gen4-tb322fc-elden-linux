# B4 离线复核

从 `kernel/usb` 执行。需要此机 Git 忽略的 A4.C 回退轮候选、B1、B2、B4 原件、Python 3（开启断言）、GNU coreutils 和 mtools。只核本批固定样本，不联网、不挂载、不调用任何设备命令，不运行私有目录内的命令文件。对照 [window.txt](window.txt) 与 [observations.txt](observations.txt)。dmesg 名中的 UUID 只在输出时缩写。

```bash
python3 -I -B - <<'PY'
import json, re, subprocess
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
from uuid import UUID

art = Path('reports/artifacts/dwc3-v19-h2-c1-a4-snapshots-20270101')
logs = Path('../../device/logs')
b1 = logs/'h2-a4-b1-20270101-ddc295'
b2 = logs/'h2-a4-b2-20270101-2ad584'
p = logs/'h2-a4-b4-20270101-891d3d'
window = (art/'window.txt').read_text()
hashes = {name: h for h, name in re.findall(r'^([a-f0-9]{64})  (\S+)', window, re.M)}
for name, base, count in [('B1', b1, 70), ('B2', b2, 47), ('B4', p, 52)]:
    sums = (base/'SHA256SUMS').read_bytes()
    assert sha256(sums).hexdigest() == hashes[name+'/SHA256SUMS']
    assert len(sums.splitlines()) == count
    subprocess.run(['sha256sum', '--quiet', '-c', 'SHA256SUMS'], cwd=base, check=True)
    items = (base/'inputs.sha256').read_text().splitlines()
    inputs = {Path(path).name: h for h,path in (line.split(maxsplit=1) for line in items)}
    assert inputs == {Path(n).name: hashes[n] for n in ('Image', 'ramdisk', 'C1/candidate.img')}
    assert (base/'C1/input.txt').read_bytes() == (p/'C1/input.txt').read_bytes()
    print(name, count, 'checksums; inputs match')
assert (p.stat().st_mode & 0o777) == 0o700
assert 'FULL-CHAIN PASS (4/4)' in (p/'C1/qemu.txt').read_text()
for name, digest in hashes.items():
    if (p/name).is_file():
        assert sha256((p/name).read_bytes()).hexdigest() == digest
assert (p/'ssh.policy').read_bytes() == (b2/'ssh.policy').read_bytes()
ident = (b1/'id-before').read_text().splitlines()
leases = set()
for side in ('before','after'):
    def read(key): return (p/(key+'-'+side)).read_text()
    dev, = [x for x in json.loads(read('devices')) if 'elden' in x['aliases']]
    status = json.loads(read('status'))
    assert dev['state']=='free' and status['free']==1 and status['leased']==0 and not status['queue']
    lease, = json.loads(read('held'))['leases']
    assert lease['mode']=='read' and lease['state']=='held' and lease['run']
    assert lease['owner']=='elden:B4-891d3d' and lease['serial']==dev['serial']
    leases.add((lease['pid'], lease['id']))
    assert re.search(r'FLOCK\s+ADVISORY\s+READ', read('lock'))
    assert read('link')==(b1/'link-before').read_text() and read('id').splitlines()==ident
    assert read('who').splitlines()[:4]==(b1/'who-before').read_text().splitlines()[:4]
    assert 'active槽 : _b' in read('who') and 'vk189' in read('who')
    assert ident[1].startswith('298bffb2-') and ident[3]=='Lenovo Legion Y700 Gen4'
    assert ident[4:]==['androidboot.serialno='+dev['serial'], 'androidboot.slot_suffix=_b']
assert len(leases)==1 and (p/'lock-before').read_bytes()==(p/'lock-after').read_bytes()
release = (p/'release.log').read_text()
assert 'run rc=0' in release and release.count('bridge exclusive probe ok')==2
assert (p/'offline').read_bytes()==(art/'offline.txt').read_bytes().split(b'B1 70/70;')[0]
assert all(s in window for f in ('window.log','release.log') for s in (p/f).read_text().splitlines())
print('QEMU 4/4; same production, read lease, fd9, bridge released')

# Complete boot IDs are read locally, never printed. Check both list snapshots in order.
def boots(side): return re.findall(r'\b[0-9a-f]{32}\b', (b1/('boots-'+side)).read_text())
ids = boots('before')
assert ids==boots('after') and len(ids)==len({k[:8] for k in ids})==96
journals = []
for tag, rank, count in [('df67ec67',87,1702), ('bcf466a1',93,4153)]:
    rows = [json.loads(s) for s in (b1/(tag+'.jsonl')).read_text().splitlines()]
    key, = {row['_BOOT_ID'] for row in rows}
    assert len(rows)==count and key==ids[rank-1] and key.startswith(tag)
    assert [i for i,r in enumerate(rows,1) if r['MESSAGE'].startswith(('Linux version ','Kernel command line: '))]==[2,116]
    journals.append(rows)
fallback, diag = journals
u, v = (str(UUID(rows[0]['_BOOT_ID'])) for rows in journals)
assert [u,v]==(p/'targets').read_text().splitlines()
manifest = (p/'manifest').read_text().splitlines()
dnames, = [s.split()[1:] for s in manifest if s.startswith('dmesg ')]
abl, = [s.split()[1:] for s in manifest if s.startswith('abl ')]
assert len(dnames)==len(set(dnames))==329
assert all(s=='dmesg-'+str(UUID(s[6:-4]))+'.txt' for s in dnames)
assert [i for i,k in enumerate(ids,1) if 'dmesg-'+str(UUID(k))+'.txt' not in dnames]==[87]
assert abl==(b2/'manifest').read_text().splitlines()[0].split()[1:]
stems = sorted({n.split('.')[0] for n in abl})
assert abl==[s+ext for s in stems for ext in ('.img','.meta')]
assert len(stems)==20 and all(re.fullmatch(r'[0-9]{10}-[a-f0-9]{8}',s) for s in stems)
assert [s[11:] for s in stems]==[k[:8] for k in ids[75:] if k!=ids[86]]
assert [s[:10] for s in (stems[0],stems[-1])]==['1798722218','1798793579']
assert not any(n.split('-')[1].startswith(u[:8]) for n in abl) and stems[16]=='1798792829-bcf466a1'
assert 'missing dmesg-'+u+'.txt' in manifest and 'missing '+u[:8] in manifest
stem = stems[16]
dname = 'dmesg-'+v+'.txt'
files = [dname, stem+'.meta', stem+'.img']
assert [s.split()[1] for s in manifest if s.startswith('regular ')]==files
for n in files:
    buf = (p/n).read_bytes()
    h = sha256(buf).hexdigest()
    assert f'regular {n} {len(buf)} {h}' in manifest and 'local_match '+n in manifest
    assert f'{h}  {n.replace(v,v[:8])}  {len(buf)}' in window
print('dmesg 329 names, B1 intersection 95/96; ABL 20 pairs identical names to B2; rank #87 absent in both; 3/3 local matches')

# Cross-check independently written headers, embedded kernel messages and B1 JSONL.
meta = (p/files[1]).read_bytes().splitlines()
assert len(meta)==6
m = dict(s.split(b'=',1) for s in meta)
d = (p/dname).read_bytes().split(b'\n')
assert len(d)==2118 and d[-1]==b'' and d[13]==b'--- dmesg ---'
assert d[1]==b'boot_id='+m[b'boot_id']==b'boot_id='+v.encode()
assert d[2]==b'cmdline='+m[b'cmdline'] and d[3]==b'uptime=18.90'
assert m[b'uname']==b'7.4.0-rc7-h2-c1-ufs2+' and m[b'btime']==stem[:10].encode()
cmd = m[b'cmdline']
assert len(cmd)==637 and cmd.split().count(b'plymouth.ignore-serial-consoles')==1
assert all(s.encode() in cmd.split() for s in ident[4:])
for rows in journals:
    assert d[15][26:]==rows[1]['MESSAGE'].encode() and d[15][26:].split()[2]==m[b'uname']
    assert d[129][26:]==rows[115]['MESSAGE'].encode()==b'Kernel command line: '+cmd
print('diagnostic UUID/UTS/637-byte cmdline match; dmesg lines 2,3,16,130')

# Only unique exact matches: time printed by dmesg -> source microseconds, no comparison with J.
source = defaultdict(list)
for i,x in enumerate(diag,1):
    if x['_TRANSPORT']=='kernel' and '_SOURCE_MONOTONIC_TIMESTAMP' in x and isinstance(x['MESSAGE'],str):
        source[int(x['_SOURCE_MONOTONIC_TIMESTAMP']),x['MESSAGE'].encode()].append(i)
counts, matched = Counter(), []
for n,s in enumerate(d[14:-1],15):
    stamp = re.fullmatch(rb'\[ *(\d+)\.(\d{6})\] \[.{8}\] (.*)',s)
    hits = source[int(stamp[1]+stamp[2]),stamp[3]]
    counts[len(hits)] += 1
    if len(hits)==1:
        line, = hits
        matched.append((n,line,int(diag[line-1]['__MONOTONIC_TIMESTAMP'])))
assert counts=={0:72,1:2029,2:2} and len({x[1] for x in matched})==2029
assert sum(row.endswith(d[2116][26:]) for row in d)==15
post = [x for x in matched if x[2]>int(diag[1703]['__MONOTONIC_TIMESTAMP'])]
assert len(post)==412 and post[0]==(1705,1750,8856869) and post[-1]==(2117,2225,18712478)
assert all(x[1]>1704 for x in post) and sorted(post,key=lambda x:x[2])==post
print('exact dmesg/source+body 2029/2103; unmatched 72; ambiguous 2; after diagnostic flush 412')

# Use the journal order and clocks of each boot separately.
assert fallback[-1]['MESSAGE'].startswith('Time spent on flushing')
assert fallback[-1]['__MONOTONIC_TIMESTAMP']=='8628183'
absent = ('abl-dump|elden-bootlog|Finished systemd-journal-flush|Started systemd-udevd|'
          'Reached target sysinit.target|Started ssh.service|Accepted publickey')
assert not any(re.search(absent, row['MESSAGE']) for row in fallback)
target = '/var/log/elden-abl/'+stem
msg = f'elden-abl-dump: wrote {target}.img (8388608 B) meta={target}.meta'
wrote, = [x for x in diag if x['MESSAGE']==msg]
assert wrote==diag[1896] and wrote['_SYSTEMD_UNIT']=='abl-dump.service'
assert (int(wrote['__REALTIME_TIMESTAMP'])-int(wrote['__MONOTONIC_TIMESTAMP']))//1000000==int(m[b'btime'])
print('boot line seq J_us source_us event')
for line, marker in [(1702,'fallback'),(1704,'Time spent on flushing'),(1732,'Finished systemd-journal-flush'),
                     (1734,'Started systemd-udevd'),(1750,'dmesg:1705'),(1859,'Reached target sysinit.target'),
                     (1886,'Starting abl-dump.service'),(1897,'elden-abl-dump: wrote'),(2225,'dmesg:2117'),
                     (2229,'Starting elden-bootlog.service'),(2264,'Finished abl-dump.service'),
                     (2270,'Finished elden-bootlog.service'),(2643,'Started ssh.service'),(2712,'Accepted publickey')]:
    x = (fallback if line==1702 else diag)[line-1]
    if marker=='fallback': marker='Time spent on flushing'
    if marker=='Accepted publickey': assert not any(marker in r['MESSAGE'] for r in diag[:line-1])
    if not marker.startswith('dmesg:'): assert marker in x['MESSAGE']
    print(x['_BOOT_ID'][:8], line, x['__SEQNUM'], x['__MONOTONIC_TIMESTAMP'], x.get('_SOURCE_MONOTONIC_TIMESTAMP','-'), marker)

# Read the active FAT file only; never interpret other sectors as logs.
img = p/files[2]
assert subprocess.check_output(['mdir','-b','-i',img,'::']).strip().lower()==b'::/uefilog1.txt'
fat = subprocess.check_output(['mtype','-i',img,'::/UefiLog1.txt'])
assert len(fat)==65536 and sha256(fat).hexdigest()==hashes[img.name+'::/UefiLog1.txt']
active = fat.rstrip(bytes(1))
assert len(active)==23746 and bytes(1) not in active and active.count(b'\n')==591
lines = active.split(b'\n')
assert b'PM: Reset by PSHOLD' in lines[101] and b'PM: Reset Type: Hard Reset' in lines[102]
assert lines[505:508]==[b'Handling Cmd: download:05368000\r',b'Download Finished\r',b'Handling Cmd: boot\r']
assert b'Booting from slot (_b)' in lines[511] and b'Start EBS' in lines[590]
assert lines[565]==b'Cmdline: '+cmd[:246]+b'Final RAM Partitions\r' and cmd[238:246]==b'plymouth'
old = logs/'h2-a4-c-20270101-c0/failed-C1-boot-1/candidate.img'
assert int('05368000',16)==old.stat().st_size==87457792
assert sha256(old.read_bytes()).hexdigest()==hashes['C1/candidate.img']
print('active UefiLog1.txt 65536 B; text 23746 B; 591 LF; download 87457792 B; cmdline prefix 246 B')
PY
```
