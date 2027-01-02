#!/usr/bin/env python3
"""B18 host only. One foreground exclusive lease; no remote file or raw receipt."""
import inspect
import os
from pathlib import Path
import re
import shlex
import subprocess as sp
import sys
import tempfile

import h2_early_root as b17

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / 'kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv'
CTL = ROOT / 'device/scripts/device-ctl'

# Fixed in-memory query. No block opens, shell interpolation of retrieved data,
# serial attributes, cmdline dumps, device enumeration or alternate identifiers.
QUERY = r'''
import os, re, signal, stat, sys
signal.alarm(5)
class Refused(ValueError): pass
def need(ok, why):
    if not ok: raise Refused(why)

def read(path, cap=128):
    with open(path, 'rb', buffering=0) as f:
        v = f.read(cap)
    need(v and len(v) < cap, 'empty or limit')
    return v

def snapshot():
    need(os.uname().release == uts and read('/proc/device-tree/compatible') ==
         b'lenovo,elden\0qcom,sm8750\0', 'board or kernel')
    boot = read('/proc/sys/kernel/random/boot_id')
    need(re.fullmatch(rb'[0-9a-f-]{36}\n', boot), 'boot')
    need(read('/sys/class/drm/card0-DSI-1/dpms') == b'Off\n' and
         read('/sys/class/backlight/aw99706-backlight/bl_power') == b'4\n', 'screen')
    dev = os.stat('/').st_dev
    key = '%d:%d' % (os.major(dev), os.minor(dev))
    node = os.stat(source, follow_symlinks=False)
    need(stat.S_ISBLK(node.st_mode) and node.st_rdev == dev, 'root node')
    with open('/proc/self/mountinfo','rb') as f:
        data = f.read(262145)
    need(len(data) <= 262144, 'mount limit')
    rows = [x.split() for x in data.decode('ascii').splitlines() if x.split()[4] == '/']
    need(len(rows) == 1 and rows[0][2:4] == [key, '/'] and
         rows[0][-4:-1] == ['-', 'ext4', source], 'mount')
    part = os.path.realpath('/sys/dev/block/' + key, strict=True)
    disk = os.path.dirname(part)
    lu = os.path.realpath(disk + '/device', strict=True)
    m = re.fullmatch(r'/dev/(sd[a-z]+)([1-9][0-9]*)', source)
    need(m and part == lu + '/block/' + m[1] + '/' + m[1] + m[2] and
         re.fullmatch(r'/sys/devices/.+/1d84000\.ufs/host(0|[1-9][0-9]*)/target\1:0:0/\1:0:0:[0-7]', lu), 'parent')
    need(read(part + '/dev') == (key+'\n').encode() and
         read(part + '/partition') == (m[2]+'\n').encode() and
         read(lu + '/type') == b'0\n', 'partition or LU type')
    seq = read(disk + '/diskseq')
    need(re.fullmatch(rb'[1-9][0-9]{0,18}\n', seq), 'diskseq')
    return boot, rows[0][0], key, part, lu, seq

def describe(p):
    i, kinds, n = 4, [], 0
    need(p[:2] == b'\0\x83' and int.from_bytes(p[2:4],'big') == len(p)-4, 'page')
    while i < len(p):
        h = p[i:i+4]
        need(len(h)==4 and h[3] and i+4+h[3] <= len(p), 'descriptor')
        if h[:3] == b'\x01\x03\0' and (p[i+4]>>4,h[3]) in ((5,8),(6,16)):
            n += 1
        kinds.append((h[1]>>4 & 3, h[1]&15, h[3]))
        i += 4+h[3]
    print('descriptors',len(kinds),'association/type/size',sorted(set(kinds))[:8],'LU_NAA',n)

stage = 'pre'
try:
    first = snapshot()
    print('pre board/kernel/root/parent/type0/diskseq/Off4 OK')
    pairs = []
    for i in (1,2):
        stage = 'page%d'%i
        page = read(first[4]+'/vpd_pg83',4097)
        print(stage,len(page))
        if i == 1: describe(page)
        else: need(page == pairs[0][0], 'page drift')
        stage = 'wwid%d'%i
        wwid = read(first[4]+'/wwid',1025)
        print(stage,len(wwid), next((x for x in ('naa','eui','t10') if wwid.startswith((x+'.').encode())), 'other'))
        pairs.append((page,wwid))
        if i == 2: need(pairs[0] == pairs[1], 'pair drift')
    stage = 'post'
    need(first == snapshot(), 'snapshot drift')
    print('post same boot/root/parent/diskseq/Off4 pair_equal')
    stage = 'B17'
    naa = lu_naa(page,wwid)
    print('B17 accepted NAA',naa[0]>>4,len(naa))
except Refused as e:
    print('stop',stage,str(e)); sys.exit(10)
except OSError as e:
    print('stop',stage,'errno',e.errno); sys.exit(11)
except Exception:
    print('stop',stage,'exception'); sys.exit(12)
'''


def run():
    os.chdir(ROOT)
    env = os.environ
    def output(*args):
        return sp.check_output(args, stderr=sp.DEVNULL, timeout=12, pass_fds=(9,)).decode().strip()
    tab, lock = output('bash','-ec', '. device/scripts/lib-ssh.sh; . device/scripts/lib-device-lock.sh; '
                       'unset DEVICE_LOCK; echo "$TAB"; device_lock_path').splitlines()
    if not (env['DEV_LEASE_MODE']=='exclusive' and env['DEVICE_LOCK_HELD']=='1' and
            env['DEVICE_LOCK']==lock==os.readlink('/proc/self/fd/9') and
            re.search(r'lock:.*FLOCK\s+ADVISORY\s+WRITE',Path('/proc/self/fdinfo/9').read_text()) and
            all(output('dev-lease','serial',t)==env['DEV_LEASE_SERIAL']==env['ELDEN_SERIAL']
                for t in ('y700','elden',tab))):
        sys.exit('lease mismatch')
    base = dict(row.split('\t',1) for row in BASE.read_text().splitlines())
    uts, source = base['UTS'],base['ROOT']
    if not (uts.endswith('-g0c176e8fd5eb') and base['SLOT']=='b' and re.fullmatch('/dev/sd[a-z]+[1-9][0-9]*',source)):
        sys.exit('baseline mismatch')
    with tempfile.TemporaryDirectory(dir=ROOT/'device/out',prefix='b18-') as tmp:
        env.update(DEVICE_CTL_OUT=tmp, FB_BIN='/bin/false', S_TIMEOUT='9')
        who = output(CTL,'who').split('adb 侧')[0]
        if not all(x in who for x in ('TB322FC/elden','在线（Linux）','内核='+uts+'  host=', 'active槽 : _b', 'ssh 目标 : '+tab+'（')):
            sys.exit('who mismatch')
        print('lease/aliases/fd9/who Linux _b D00 OK',flush=True)
        code = 'uts,source = %r\n'%((uts,source),) + inspect.getsource(b17.lu_naa) + QUERY
        res = sp.run([CTL,'ssh','/usr/bin/python3 -IBSu -c '+shlex.quote(code)],
                     stdout=sp.PIPE,stderr=sp.DEVNULL,timeout=16,pass_fds=(9,))
        lines = res.stdout.decode('ascii').splitlines()
        allowed = ('pre board/kernel/root/parent/type0/diskseq/Off4 OK',
                   'post same boot/root/parent/diskseq/Off4 pair_equal')
        for line in lines:
            if line not in allowed and not re.fullmatch(
                    r'page[12] [0-9]{1,4}|wwid[12] [0-9]{1,4} (naa|eui|t10|other)|'
                    r'descriptors [0-9]+ association/type/size [\[\]0-9, ()]+ LU_NAA [0-9]+|'
                    r'B17 accepted NAA [56] (8|16)|stop (pre|post|page[12]|wwid[12]|B17) '
                    r'(errno [0-9]{1,3}|exception|empty or limit|board or kernel|boot|screen|root node|'
                    r'mount limit|mount|parent|partition or LU type|diskseq|page|descriptor|page drift|'
                    r'pair drift|snapshot drift|not a complete direct-access page 83|descriptor header|'
                    r'descriptor length|unsupported identifier|missing, ambiguous or inconsistent LU NAA)',line):
                sys.exit('unexpected receipt')
            print(line)
        if not res.returncode and not (lines and lines[-1].startswith('B17 accepted NAA ')):
            sys.exit('missing receipt')
        return res.returncode


if __name__ == '__main__':
    try:
        sys.exit(run())
    except sp.TimeoutExpired:
        sys.exit('host timeout')
    except Exception:
        sys.exit('host gate error')
