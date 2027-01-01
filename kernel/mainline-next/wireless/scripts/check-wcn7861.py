"""Offline vk216 H04 review fixture. No Linux tree, DTB, device or network."""

import csv
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
ART = ROOT / 'kernel/build/reports/artifacts'
B01 = ART / 'daily-elden-20261230T152154Z/B01'
H04 = ART / 'daily-elden-20261230T044140Z/H04'
V6 = ROOT / ('kernel/dts/drafts/wcn7861-bt-v6-20261215/'
             '0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch')


def verified(path, digest):
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f'input changed: {path.name}')
    return data.decode()


def added(patch):
    return '\n'.join(s[1:] for s in patch.splitlines() if s.startswith('+') and not s.startswith('+++'))


def check_paths(patch):
    stats = subprocess.check_output(['git', 'apply', '--numstat', '-'], input=patch, text=True, cwd=ROOT)
    files = {}
    for line in stats.splitlines():
        plus, minus, path = line.split('\t')
        assert path not in files
        files[path] = (int(plus), int(minus))
    rows = (H04 / 'decisions.tsv').read_text().splitlines()[1:]
    assert len(files) == len(rows) == 23 and files.keys() == {r.split('\t')[1] for r in rows}
    groups = {'PMU': ('/regulator/', 'drivers/power/', 'include/linux/pwrseq/'),
              'PCIe': ('/bindings/pci/', '/bindings/net/wireless/', 'drivers/pci/', 'drivers/phy/'),
              'Peach': ('drivers/net/wireless/',), 'BT': ('/bluetooth/',)}
    for name, tokens in groups.items():
        paths = [p for p in files if any(t in p for t in tokens)]
        plus, minus = zip(*(files.pop(p) for p in paths))
        print(f'{name}: {len(paths)} paths +{sum(plus)}/-{sum(minus)}')
    assert not files


def check_pcie(clk, src):
    assert clk.count('GENPD_FLAG_ACTIVE_WAKEUP') == 2
    assert src.count('device_set_awake_path(dev);') == 2
    assert 'pci17cb,110e  # WCN7861' in src and '.compatible = "pci17cb,110e"' in src
    assert re.search(r'#define PEACH_DEVICE_ID\s+0x110e\b', src)
    assert 'PCI_VDEVICE(QCOM, PEACH_DEVICE_ID)' in src
    msi = src.split('ath12k_peach_msi_config = {')[1].split('};')[0]
    assert '.total_vectors = 32,' in msi and '.total_users = 4,' in msi
    rows = re.findall(r'\.name = "(\w+)", \.num_vectors = (\d+), \.base_vector = (\d+)', msi)
    assert [name for name, _, _ in rows] == ['MHI', 'CE', 'WAKE', 'DP']
    vectors = [i for _, n, base in rows for i in range(int(base), int(base) + int(n))]
    assert vectors == list(range(32))
    print('H01/H04 additions: GDSC=2 awake_path=2; 110e binding/pwrctrl/wifi7; MSI 0..31')


def mapping(dts, prop):
    block = dts.split(prop + ' =', 1)[1].split(';', 1)[0]
    pairs = [s.split(':') for s in re.findall(r'"([^"]+)"', block)]
    assert len(dict(pairs)) == len(pairs)
    return dict(pairs)


def header(src, dts, v6):
    # Only the new lines of these pinned patches, not a reconstructed DTB.
    pmu = dts.split('wcn7861-pmu {')[1].split('vreg_wlan_pmu_rfa_cmn:')[0]
    wifi = dts.split('wifi@0 {')[1].split('};')[0]
    bt = dts.split('bluetooth {')[1].split('};')[0]
    supplies = [dict(re.findall(r'([\w-]+)-supply = <&(\w+)>;', s)) for s in (pmu, wifi, bt)]
    inputs, wlan, uart = supplies
    assert list(map(len, supplies)) == [7, 9, 7] and len(set(inputs.values())) == 6
    assert inputs['vdd'] == inputs['vdddig'] and uart.items() <= wlan.items()
    assert uart['vddaon'] + ': ldo1 {' in dts and 'pci17cb,110e' in wifi
    assert '"qcom,wcn7861-bt", "qcom,wcn7850-bt"' in bt
    assert 'firmware-name = "brhbtnv20.bin", "brhbtfw20.tlv";' in bt
    rails = mapping(pmu, 'qcom,vreg-pdc-map')
    pins = mapping(pmu, 'qcom,pmu-vreg-map')
    assert len(rails) == 4 and len(pins) == 10 and set(pins.values()) == rails.keys()
    assert pmu.count('{class: wlan_pdc,') == 4
    print('H08 additions: inputs=7/6 distinct; WLAN/BT=9/7 shared ldo1; PDC=4 pins=10 rails=4')

    def section(start, end):
        assert src.count(start) == 1, start
        pos = src.index(start)
        return src[pos:src.index(end, pos) + len(end)]

    for tag in ('PMU_PIN_NAME_LEN', 'QMP_MSG_LEN'):
        yield section('#define PWRSEQ_QCOM_WCN_' + tag, '\n')
    for tag in ('pmu_param', 'map', 'pdc_vote'):
        yield section('struct pwrseq_qcom_wcn_' + tag + ' {', '\n};')
    for name, table in [('rails', rails), ('pins', pins)]:
        yield 'static struct pwrseq_qcom_wcn_map ' + name + '[] = {'
        for key, value in table.items():
            yield f'{{"{key}", "{value}"}},'
        yield '};'
    yield section('static const char *\npwrseq_qcom_wcn_map_find(', '\n}')
    yield section('static int pwrseq_qcom_wcn_adjust_voltage(', '\n}')
    for func in ('vote_index', 'send_voltage', 'apply_ol_cpr'):
        yield section('static int\npwrseq_qcom_wcn_' + func + '(', '\n}')
    for name, block in [('V6', v6), ('H08', bt)]:
        speed, = re.findall(r'max-speed = <(\d+)>;', block)
        yield f'#define {name}_SPEED {speed}'
    yield 'static int guard(const struct uart *qcadev) {'
    yield section('if (qcadev->btsoc_type == QCA_WCN7861 &&', ');')
    yield 'return 0; }'


def main():
    if not __debug__:
        raise RuntimeError('run without -O')
    with (B01 / 'series.tsv').open() as stream:
        series = {row['order']: row for row in csv.DictReader(stream, delimiter='\t')}
    clk, h04, board = (verified(ROOT / series[n]['path'], series[n]['sha256']) for n in ('1', '8', '24'))
    assert series['8']['sha256'] == '279d52307c0e34086ddb8c2a2c0a2fc7977ad17978f61967a4af252fc463dbeb'
    v6 = verified(V6, 'de060aa31c110df0abf2176216334a4f14d843e20cb9b14b4b1c3af350de792a')
    check_paths(h04)
    check_pcie(added(clk), added(h04))
    tmp = Path(subprocess.check_output(['mktemp', '-d'], text=True).strip()).resolve()
    try:
        code = '\n'.join(header(added(h04), added(board), v6))
        (tmp / 'h04.h').write_text(code + '\n')
        subprocess.run(['cc', '-std=c11', '-Wall', '-Werror', '-I', str(tmp),
                        str(HERE / 'wcn7861-probe.c'), '-o', 'probe'], check=True,
                       cwd=tmp, env={**os.environ, 'TMPDIR': str(tmp)})
        subprocess.run(['./probe'], check=True, cwd=tmp)
    finally:
        shutil.rmtree(tmp)


if __name__ == '__main__':
    main()
