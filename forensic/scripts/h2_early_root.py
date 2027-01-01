"""B14: compare text transcripts only. No collector, ledger, or launch decision."""

from hashlib import sha256
import re
from uuid import UUID


class Refused(ValueError):
    pass


STAGES = ('pre', 'ram', 'post')
# A model path only; not an installation location.
FILE = '/var/lib/b14-example/round'


def need(ok, reason):
    if not ok:
        raise Refused(reason)


def lines(raw):
    need(type(raw) is str and raw.endswith('\n') and
         re.fullmatch(r'(?:[!-~]+(?: [!-~]+)*\n)+', raw), 'text framing')
    return [line.split(' ') for line in raw.splitlines()]


def hex_id(s, size):
    need(re.fullmatch('[0-9a-f]{%d}' % size, s) and int(s, 16), 'hex identity')


def uid(s):
    need(re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', s)
         and UUID(s).int, 'full UUID')


def number(s):
    need(re.fullmatch('[1-9][0-9]{0,18}', s), 'positive decimal')
    return int(s)


def mount_unique(s):
    # UFS2: statx has a single ID output field. A mountinfo ID cannot be
    # substituted for the separately requested STATX_MNT_ID_UNIQUE result.
    need(re.fullmatch('[1-9][0-9]{0,19}', s) and 2**31 < int(s) < 2**64,
         'unique mount ID')


def path(s):
    # Do not decode or normalize an unsupported mountinfo pathname into a match.
    need(s.startswith('/') and '\\' not in s and
         (s == '/' or not {'', '.', '..'}.intersection(s[1:].split('/'))), 'path')


def lun_digest(controller, unit, lun, capacity, logical):
    """B16 model: independent unit identity, not the SCSI host index or diskseq."""
    path(controller)
    need(controller.startswith('/sys/devices/'), 'controller path')
    hex_id(unit, 64)
    need(re.fullmatch('[0-7]', lun), 'ordinary LUN 0..7')
    need(logical == '4096' and number(capacity) % 8 == 0, '4K LUN capacity')
    record = f'B16 {controller} {unit} {lun} {capacity} {logical}\n'
    return sha256(record.encode('ascii')).hexdigest()


def parent_lun(parent, name, part, start, size, node_seq, sys_seq):
    """Reconcile sysfs parentage and disk generation within this boot only."""
    need(len(parent) == 6, 'parent record')
    resolved, scsi, seq, capacity, logical, unit = parent
    number(seq)
    need(seq == node_seq == sys_seq, 'disk generation')
    first, count = number(start), number(size)
    need(first % 8 == count % 8 == 0 and first + count <= number(capacity),
         'partition in 512-byte units')
    path(scsi)
    m = re.fullmatch(r'(.+)/host(0|[1-9][0-9]*)/target\2:0:0/\2:0:0:([0-7])', scsi)
    need(m and re.fullmatch('sd[a-z]+' + part, name) and
         resolved == f'{scsi}/block/{name.removesuffix(part)}/{name}', 'SCSI parent chain')
    return lun_digest(m[1], unit, m[3], capacity, logical)


def writable(opts):
    flags = opts.split(',')
    need(flags[0] == 'rw' and len(set(flags)) == len(flags) and
         not {'', 'ro', 'bind', 'rbind'}.intersection(flags), 'rw direct mount')


def mounts(rows):
    """Restricted, unescaped mountinfo; never select the first of stacked roots."""
    parents, roots = {}, []
    for fields in rows:
        need(len(fields) >= 10 and fields[-4] == '-' and
             all(re.fullmatch(r'(?:shared|master|propagate_from):[1-9][0-9]*|unbindable', x)
                 for x in fields[6:-4]), 'mountinfo format')
        mid, parent, dev, subtree, target, opts = fields[:6]
        need(max(number(mid), number(parent)) < 2**31, 'legacy mount ID')
        need(mid not in parents, 'duplicate mount ID')
        parents[mid] = parent
        need(re.fullmatch(r'(0|[1-9][0-9]{0,3}):(0|[1-9][0-9]{0,6})', dev), 'dev_t')
        major, minor = map(int, dev.split(':'))
        need(major < 4096 and minor < 2**20, 'dev_t range')
        path(subtree)
        path(target)
        if target == '/':
            roots.append(fields)
        else:
            need(target != FILE and not FILE.startswith(target + '/'), 'covered path')
    need(len(roots) == 1, 'unique /')
    root = roots[0]
    need(root[1] not in parents and root[3] == '/' and root[-3] == 'ext4', 'whole ext4')
    writable(root[5])
    writable(root[-1])
    need(sum(r[2] == root[2] or r[-2] == root[-2] for r in rows) == 1,
         'other root device mount')
    for mid in parents:
        seen = set()
        while mid != root[0]:
            need(mid in parents and mid not in seen, 'mount graph')
            seen.add(mid)
            mid = parents[mid]
    return root[0], root[2], root[-2]


def lu_naa(page, wwid):
    """Narrow offline model: one LU-associated registered NAA, not a page hash.

    The text rendering is a consistency check on the same cache, not a second
    authority. Unknown designators aren't a reason to guess at an identifier.
    """
    need(type(page) is bytes and type(wwid) is bytes and 4 < len(page) <= 4096 and
         page[:2] == b'\x00\x83' and int.from_bytes(page[2:4], 'big') == len(page)-4,
         'not a complete direct-access page 83')
    offset, found = 4, []
    while offset < len(page):
        header = page[offset:offset+4]
        need(len(header) == 4 and header[2] == 0 and header[3], 'descriptor header')
        offset += 4
        val = page[offset:offset+header[3]]
        need(len(val) == header[3], 'descriptor length')
        offset += len(val)
        if header[:2] == b'\x02\x00':  # vendor-specific, never an LU binding
            continue
        need(header[:2] in (b'\x01\x03', b'\x61\x93') and
             (val[0] >> 4, len(val)) in ((5, 8), (6, 16)), 'unsupported identifier')
        if header[1] == 3:  # LU; 0x93 is a SAS target port
            found.append(val)
    need(len(found) == 1 and wwid == b'naa.' + found[0].hex().encode() + b'\n',
         'missing, ambiguous or inconsistent LU NAA')
    return found[0]


def naa_digest(scsi, seq, evidence):
    """Only for paired cached page/wwid transcripts from the same SCSI LU."""
    need(len(evidence) == 7 and evidence[0] == scsi and evidence[1] == evidence[6] == seq and
         evidence[2:4] == evidence[4:6], 'SCSI path, generation or cache drift')
    page, wwid = evidence[2:4]
    need(re.fullmatch('[0-9a-f]{10,8192}', page) and re.fullmatch('[0-9a-f]{42}|[0-9a-f]{74}', wwid)
         and len(page) % 2 == 0, 'VPD encoding')
    naa = lu_naa(bytes.fromhex(page), bytes.fromhex(wwid))
    return sha256(b'B17 LU NAA\x00' + naa).hexdigest()


def check(expected, samples, *, profile='B14'):
    """Independent host plan + ordered boot receipts vs three tagged transcripts.

    Return None on consistency only. Every exception means no attribution.
    """
    plan = lines(expected)
    need(profile in ('B14', 'B17') and len(plan) == 4 and len(plan[0]) == 9 and
         plan[0][0] == profile, 'plan')
    _, challenge, board, disk, part, start, size, guid, fs = plan[0]
    hex_id(challenge, 32)
    hex_id(board, 64)
    hex_id(disk, 64)
    need(board != disk, 'independent board and LUN bindings')
    for n in (part, start, size):
        number(n)
    uid(guid)
    uid(fs)
    need(type(samples) in (list, tuple) and len(samples) == 3, 'three stages')
    identities = {challenge, guid.replace('-', ''), fs.replace('-', '')}
    for stage, receipt, sample in zip(STAGES, plan[1:], samples):
        need(len(receipt) == 5 and receipt[0] == stage, 'ordered receipt')
        _, boot, uts, image, args = receipt
        uid(boot)
        identities.add(boot.replace('-', ''))
        hex_id(image, 64)
        hex_id(args, 64)
        need(re.fullmatch('[a-zA-Z0-9_.+-]{1,64}', uts), 'UTS')
        by_kind, table = {}, []
        for row in lines(sample):
            need(len(row) >= 5 and row[:3] == [stage, challenge, boot], 'source round')
            kind, data = row[3], row[4:]
            if kind == 'mi':
                table.append(data)
            else:
                need(kind not in by_kind, 'duplicate source')
                by_kind[kind] = data
        sources = {'host', 'cmd', 'origin', 'view', 'root', 'file', 'node', 'sys', 'probe', 'parent'}
        if profile == 'B17':
            sources.add('vpd')
        need(by_kind.keys() == sources, 'source set')
        need(by_kind['host'] == [board, uts, image], 'host binding')
        cmd = by_kind['cmd']
        need(sha256((' '.join(cmd) + '\n').encode()).hexdigest() == args, 'cmdline digest')
        need(not set("\"'\\*?[]").intersection(''.join(cmd)), 'ambiguous cmdline')
        selectors = [x for x in cmd if x.partition('=')[0] in
                     ('elden_root', 'ubuntu_root', 'root', 'androidboot.slot_suffix')]
        need(sorted(selectors) == ['androidboot.slot_suffix=_b', 'elden_root=LABEL=linux'],
             'root request or slot')
        mid, dev, node = mounts(table)
        major, minor = dev.split(':')
        need(major != '0' and re.fullmatch('/dev/sd[a-z]+' + part, node), 'direct partition')
        # B15: after umount + mount, the same mountinfo ID can be reused.
        # Compare both ID spaces within one boot and PID 1 mount namespace.
        origin = by_kind['origin']
        need(len(origin) == 7 and origin[:5] == ['mount', '/newroot', mid, dev, node],
             'mount origin')
        unique, ns = origin[5:]
        mount_unique(unique)
        number(ns)
        need(by_kind['view'] == ['pid1', str(len(table)), mid, ns], 'mount view')
        need(by_kind['root'] == ['/', mid, dev, fs, unique, ns] and
             by_kind['file'] == [FILE, mid, dev, fs, unique, ns], 'fd identity')
        block, sys = by_kind['node'], by_kind['sys']
        need(block[:-1] == [node, 'block', dev], 'block st_rdev')
        need(sys[:-1] == [node[5:], major, minor, 'partition', part, start,
                          size, guid], 'partition mapping')
        parent = by_kind['parent']
        if profile == 'B17':
            # In this profile there is no caller-supplied unit hash or fallback.
            need(len(parent) == 5, 'NAA parent record')
            parent = [*parent, naa_digest(parent[1], parent[2], by_kind['vpd'])]
        need(parent_lun(parent, sys[0], part, start, size, block[-1], sys[-1]) == disk,
             'external LUN binding')
        need(parent[-1] != board, 'independent storage identity')
        need(by_kind['probe'] == [dev, 'ext4', 'linux', fs, guid], 'block probe')
    need(len(identities) == 6, 'reused identity')
    need(plan[1][2:4] == plan[3][2:4] and plan[1][2] != plan[2][2] and
         plan[1][3] != plan[2][3], 'production/RAM roles')
