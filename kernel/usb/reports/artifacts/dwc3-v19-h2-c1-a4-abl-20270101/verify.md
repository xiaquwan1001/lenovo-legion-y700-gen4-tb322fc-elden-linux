# B2：仅离线复核

从仓库的 `kernel/usb` 运行下列命令。需要本机 B1/B2 两份私有目录、Python 3（开启断言）、GNU coreutils、mtools。不触碰设备，不挂载镜像，不执行原件中的命令。以 [登记摘要](window.txt) 校验两份清单，再核归属、FAT12 簇链、有效文件和 [46 条摘录](selected.tsv)；本样本以外的 FAT 布局不适用。最后一行应为 `checked selected rows 46 different LF rows 198`。

```sh
python3 -I - <<'PY'
from collections import Counter
from hashlib import sha256
from pathlib import Path
from subprocess import check_output, run
from uuid import UUID
import json, re, struct

art = Path('reports/artifacts/dwc3-v19-h2-c1-a4-abl-20270101')
logs = Path('../../device/logs')
b1, b2 = logs/'h2-a4-b1-20270101-ddc295', logs/'h2-a4-b2-20270101-2ad584'
hashes = {n:h for h,n in re.findall(r'^([0-9a-f]{64})  (\S+)$', (art/'window.txt').read_text(), re.M)}
for folder, name, count in ((b1, 'device/logs/'+b1.name+'/SHA256SUMS', 70), (b2, 'SHA256SUMS', 47)):
    data = (folder/'SHA256SUMS').read_bytes()
    assert sha256(data).hexdigest() == hashes[name] and len(data.splitlines()) == count
    run(['sha256sum', '-c', '--quiet', 'SHA256SUMS'], cwd=folder, check=True)
    print(folder.name, count)
for name, digest in hashes.items():
    if (b2/name).is_file():
        assert sha256((b2/name).read_bytes()).hexdigest() == digest
inputs = set(h for n,h in hashes.items() if n.startswith('device/out/') or n=='C1/candidate.img')
for folder in (b1,b2):
    assert {s.split()[0] for s in (folder/'inputs.sha256').read_text().splitlines()} == inputs
assert (b1/'C1/input.txt').read_bytes() == (b2/'C1/input.txt').read_bytes()
assert 'FULL-CHAIN PASS (4/4)' in (b2/'C1/qemu.txt').read_text()
identity = (b1/'id-before').read_text().splitlines()
leases = []
for side in ('before','after'):
    def read(key): return (b2/(key+'-'+side)).read_text()
    state = json.loads(read('status'))
    assert state['free']==1 and not state['leases'] and not state['queue']
    lease, = json.loads(read('held'))['leases']
    assert lease['state']=='held' and lease['run'] and lease['mode']=='read'
    assert 'androidboot.serialno='+lease['serial']==identity[4]
    leases.append((lease['id'],lease['pid']))
    assert re.search(r'FLOCK\s+ADVISORY\s+READ',read('lock'))
    assert read('link')==(b1/'link-before').read_text() and read('id').splitlines()==identity
    assert read('who').splitlines()[:4]==(b1/'who-before').read_text().splitlines()[:4]
assert leases[0]==leases[1] and (b2/'release.log').read_text().count('exclusive probe free')==2
assert 'run rc=0' in (b2/'release.log').read_text()
manifest = (b2/'manifest').read_text().splitlines()
names = set(manifest[0].split()[1:])
stems = sorted({n.rsplit('.',1)[0] for n in names})
assert len(stems)==20 and names=={s+ext for s in stems for ext in ('.meta','.img')}
print('retained btime range',stems[0][:10],stems[-1][:10])
selected = ['successor\tline\tfile_offset_hex\ttext']
rows, commands, tails = [], [], []
for stem, ram in [('1798791100-95498e7a','df67ec67'), ('1798792840-634a94c2','bcf466a1')]:
    bt, tag = stem.split('-')
    for ext in ('.meta','.img'):
        name = stem+ext
        size = (b2/name).stat().st_size
        assert f'regular {name} {size} {hashes[name]}' in manifest and 'local_match '+name in manifest
    meta = dict(s.split('=',1) for s in (b2/(stem+'.meta')).read_text().splitlines())
    js = [json.loads(s) for s in (b1/(tag+'.jsonl')).read_text().splitlines()]
    prev = json.loads((b1/(ram+'.jsonl')).read_text().splitlines()[-1])
    assert prev['__SEQNUM_ID']==js[0]['__SEQNUM_ID'] and int(prev['__SEQNUM'])+1==int(js[0]['__SEQNUM'])
    assert meta['btime']==bt and UUID(meta['boot_id']).hex.startswith(tag)
    assert {j['_BOOT_ID'] for j in js}=={UUID(meta['boot_id']).hex}
    assert meta['uname']==identity[2]==js[1]['MESSAGE'].split()[2]
    assert js[114]['MESSAGE']=='Kernel command line: '+meta['cmdline']
    assert all(s in meta['cmdline'].split() for s in identity[4:6])
    commands.append(meta['cmdline'].encode())
    target = '/var/log/elden-abl/'+stem
    msg = f'elden-abl-dump: wrote {target}.img (8388608 B) meta={target}.meta'
    (line, j), = [(i,j) for i,j in enumerate(js,1) if j.get('MESSAGE')==msg]
    delta = int(j['__REALTIME_TIMESTAMP']) - int(j['__MONOTONIC_TIMESTAMP'])
    assert delta//1000000==int(bt)
    print(tag,'rank',stems.index(stem)+1,'wrote line/seq/J_us/clock offset_us',line,j['__SEQNUM'],j['__MONOTONIC_TIMESTAMP'],delta)
    assert js[476]['MESSAGE'].endswith('pon reason1=0x0 reason2=0x0 reason3=0x0 warm_reset=0x0 fault1=0x0 fault2=0x0 pmic=poff:unknown')
    assert 's3_reset=0x0' in js[477]['MESSAGE']
    assert meta['pstore'].split()==(['console-pstore_blk-0'] if tag=='95498e7a' else [])
    print('pstore names',len(meta['pstore'].split()),'backend/archive J_us',
          [x['__MONOTONIC_TIMESTAMP'] for x in js if x.get('MESSAGE') in
           ('pstore: Registered pstore_blk as persistent store backend','archived console-pstore_blk-0')])

    # Only this observed FAT12 layout; reject different geometry or chains.
    image = b2/(stem+'.img')
    a = image.read_bytes()
    assert len(a)==8388608 and struct.unpack_from('<HBHBHH',a,11)==(4096,1,1,2,512,1280)
    assert struct.unpack_from('<H',a,22)==(1,) and a[510:512]==b'\x55\xaa'
    fat = a[4096:8192]
    assert fat==a[8192:12288]
    def nxt(n): return (struct.unpack_from('<H',fat,n*3//2)[0] >> (4*(n%2))) & 4095
    assert [nxt(i) for i in range(2,18)]==list(range(3,18))+[4095]
    assert not any(nxt(i) for i in range(18,2+1280-7))
    assert check_output(['mdir','-b','-i',image,'::']).strip().lower()==b'::/uefilog1.txt'
    entry = a[0x3040:0x3060]
    assert entry[:12]==b'UEFILOG1TXT ' and struct.unpack_from('<HI',entry,26)==(2,65536)
    tm, date = struct.unpack_from('<HH',entry,22)
    print('FAT date word, time h:m:s',date,tm>>11,(tm>>5)&63,2*(tm&31),'RTC',js[474]['MESSAGE'].split('clock to ')[1])
    d = check_output(['mtype','-i',image,'::/UEFILOG1.TXT'])
    assert d==a[0x7000:0x17000] and sha256(d).hexdigest()==hashes[image.name+'::/UefiLog1.txt']
    tails.append(sha256(a[0x17000:]).digest())  # opaque; never parse as logs
    t = d.rstrip(bytes(1))
    assert bytes(1) not in t and t.endswith(b'\r\n') and t.count(b'\r\n')==t.count(b'\n')==524
    for marker in (b'Format: Log Type',b'QC_IMAGE_VERSION_STRING',b'PM: Reset by',b'PM: Reset Type:',
                   b'UEFI Start',b'Booting from slot',b'Cmdline:',b'Start EBS'):
        assert t.count(marker)==1
    lines = t.split(b'\n')[:-1]
    rows.append(lines)
    def hits(pattern): return [i for i,s in enumerate(lines,1) if re.search(pattern,s,re.I)]
    print('text/pad',len(t),len(d)-len(t),'reset',hits(rb'reset'),'pon',hits(rb'(?<![a-z])pon(?![a-z])'),
          'wdog',hits(rb'wdog|wdt|watch.?dog|bark|bite'),'panic/crash',hits(rb'panic|crash'))
    assert hits(rb'PM: PON|PON by|PON reason|poff|warm.reset|watch.?dog|wdt|bite|bark')==[]
    assert hits(rb'panic|crash')==[500] and b'panic=15' in lines[499] and b'crashkernel=' in lines[499]
    assert lines[499]==b'Cmdline: '+commands[-1][:246]+b'Final RAM Partitions\r'
    for n in (24,33,102,103,117,119,121,122,123,139,140,143,155,204,209,243,267,296,357,436,442,523,524):
        offset = sum(len(s)+1 for s in lines[:n-1])
        selected.append(f'{tag}\t{n}\t{offset:#x}\t'+lines[n-1].rstrip().decode('ascii'))
assert selected==(art/'selected.tsv').read_text().splitlines()
assert commands[0]==commands[1] and len(commands[0])==611 and tails[0]==tails[1]
assert Counter(rows[0][378:389])==Counter(rows[1][378:389])
print('checked selected rows',len(selected)-1,'different LF rows',sum(x!=y for x,y in zip(*rows)))
PY
```
