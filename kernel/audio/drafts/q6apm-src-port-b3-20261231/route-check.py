#!/usr/bin/env python3
"""Check the pinned sources and model GPR reply lookup. No DSP execution."""
import re
import subprocess as sp
import sys
import tempfile
from pathlib import Path

if not __debug__:
    sys.exit("Run without -O; assertions are the checks")

HERE = Path(__file__).resolve().parent
TREE = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parents[2] / 'cache/src/elden-75-window'
BASE = 'f69035c81d74357401522b7e4275fa6d7f482a85'
DAILY = '69c52fc0380212b626d5ee5d3fe4b1ee96a75790'
Q = 'sound/soc/qcom/qdsp6/'
DT = 'arch/arm64/boot/dts/qcom/'


def source(path, rev=BASE):
    return sp.check_output(['git', '-C', TREE, 'show', f'{rev}:{path}'], text=True)


def sender(code):
    return code.split('int q6apm_send_cmd_sync(', 1)[1].split('\n}', 1)[0]


original = source(Q + 'q6apm.c')
with tempfile.TemporaryDirectory() as tmp:
    c = Path(tmp) / Q / 'q6apm.c'
    c.parent.mkdir(parents=True)
    c.write_text(original)
    patch, = HERE.glob('*.patch')
    sp.run(['git', 'apply', '--check', patch], cwd=tmp, check=True)
    sp.run(['git', 'apply', patch], cwd=tmp, check=True)
    patched = c.read_text()

line = '\tpkt->hdr.src_port = gdev->svc.id;\n'
domain = '\tpkt->hdr.dest_domain = audioreach_gpr_dest_domain(gdev);'
assert domain in sender(original) and 'src_port' not in sender(original)
assert patched == original.replace(domain, line + domain, 1)
assert line + domain in sender(patched) and 'dest_port' not in sender(patched)
assert line + domain in sender(source(Q + 'q6apm.c', DAILY))

ar = source(Q + 'audioreach.c')
apr = source('drivers/soc/qcom/apr.c')
headers = source('include/dt-bindings/soc/qcom,gpr.h') + source(Q + 'audioreach.h')
assert re.search(r'__audioreach_alloc_pkt\(pkt_size, opcode, token, GPR_APM_MODULE_IID,\s*'
                 r'APM_MODULE_INSTANCE_ID, true\)', ar)
assert 'gdev && gdev->domain_id ? gdev->domain_id : GPR_DOMAIN_ID_ADSP' in headers
assert 'svc->id = svc_id;' in apr and 'idr_alloc(&apr->svcs_idr, svc, svc_id, svc_id + 1,' in apr
assert 'idr_find(&gpr->svcs_idr, hdr->dest_port)' in apr
assert patched.count('q6apm_send_cmd_sync(apm,') == 5
assert ar.count('q6apm_send_cmd_sync(') == 13
assert (patched + ar).count('graph->port->id') == 6
assert source(Q + 'q6prm.c').count('gdev->svc.id, GPR_PRM_MODULE_IID') == 3


def number(name):
    return int(re.search(r'^#define\s+' + name + r'\s+(\w+)', headers + apr, re.M)[1], 0)


def services(dts):
    pairs = re.findall(r'q6(apm|prm): service@(\d+)\s*\{\s*compatible = "qcom,q6\1";'
                       r'\s*reg = <(\w+)>;', dts)
    assert len(pairs) == len(re.findall(r'service@\w+\s*\{', dts)) == 2
    for _, unit, reg in pairs:
        assert int(unit, 16) == (int(reg) if reg.isdecimal() else number(reg))
    return {name: int(unit, 16) for name, unit, _ in pairs}


apm = number('GPR_APM_MODULE_IID')
prm = number('GPR_PRM_MODULE_IID')
remote = number('APM_MODULE_INSTANCE_ID')
amdb = number('GPR_AMDB_MODULE_IID')
dynamic = number('GPR_DYNAMIC_PORT_START')
assert (apm, prm, remote, amdb, dynamic) == (1, 2, 1, 3, 0x10000000)
for rev, soc in [(BASE, 'sm8650'), (BASE, 'sm8750'), (DAILY, 'sm8750')]:
    soc_dt = source(DT + soc + '.dtsi', rev)
    assert 'qcom,domain = <GPR_DOMAIN_ID_ADSP>;' in soc_dt
    default = services(soc_dt)
    assert default == {'apm': apm, 'prm': prm}
board = source(DT + 'sm8750-lenovo-elden.dts', DAILY)
assert all(f'/delete-node/ service@{port};' in board for port in default.values())
alternate = services(board)
assert alternate == {'apm': 3, 'prm': 7}

print('Model only: reply.dest_port = request.src_port, no DSP packets')
for label, ports in [('default', default), ('vk216', alternate)]:
    # One IDR per router. The graph port is a representative allocated ID.
    router = {port: client for client, port in ports.items()}
    router[dynamic] = 'graph'
    assert len(router) == 3
    for mode, src, expected in [('target', apm, label == 'default'),
                                ('draft', ports['apm'], True),
                                ('fixed-3', 3, label == 'vk216')]:
        owner = router.get(src)
        assert (owner == 'apm') == expected
        print(f'{label:7} {mode:7} {src}->{remote} reply: {owner or "miss"}')
    assert router[ports['prm']] == 'prm' and router[dynamic] == 'graph'
    assert (amdb in router) == (label == 'vk216')  # Exact ID already taken?
    if label == 'default':
        router[amdb] = 'amdb'
        assert router[3] == 'amdb'  # Fixed-3 would reach a different callback.
print('6/6 APM cases; PRM, graph and AMDB namespace checks passed')
