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


def check(expected, samples):
    """Independent host plan + ordered boot receipts vs three tagged transcripts.

    Return None on consistency only. Every exception means no attribution.
    """
    plan = lines(expected)
    need(len(plan) == 4 and len(plan[0]) == 9 and plan[0][0] == 'B14', 'plan')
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
        need(by_kind.keys() == {'host', 'cmd', 'origin', 'view', 'root', 'file',
                                'node', 'sys', 'probe'}, 'source set')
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
        need(by_kind['node'] == [node, 'block', dev], 'block st_rdev')
        need(by_kind['sys'] == [node[5:], major, minor, 'partition', part, start,
                                size, guid, disk], 'partition mapping')
        need(by_kind['probe'] == [dev, 'ext4', 'linux', fs, guid], 'block probe')
    need(len(identities) == 6, 'reused identity')
    need(plan[1][2:4] == plan[3][2:4] and plan[1][2] != plan[2][2] and
         plan[1][3] != plan[2][3], 'production/RAM roles')
