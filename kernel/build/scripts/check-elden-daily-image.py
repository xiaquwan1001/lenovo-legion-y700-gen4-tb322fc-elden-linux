#!/usr/bin/env python3
"""离线筛掉 elden 日常镜像的已知错配；不替代模块、实机或取证专项验收。

只查 Android v2 成品的 DTB 与内嵌 IKCONFIG 的 ARM64 Image[.gz]。
按本板内建驱动策略查匹配串/芯片号：缺失是预警，出现不证明 probe。
"""
import argparse
from pathlib import Path
import re
import struct
import sys
import zlib

import libfdt

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'device/scripts'))
from mkbootimg import read_image


# vk212 日常配置。模块项只要求启用，不把 .ko 当作 Image 的一部分。
BUILTINS = {
    'DRM_PANEL_NOVATEK_NT36536': 'csot,pp8807hb1-1',
    'TOUCHSCREEN_NOVATEK_NVT36XXX_SPI': 'novatek,nt36536-ts',
    'POWER_SEQUENCING_QCOM_WCN': 'qcom,wcn7861-pmu',
    'BT_HCIUART_QCA': 'qcom,wcn7861-bt',
    'INPUT_AW86927': 'awinic,aw86937',
    'SND_SOC_AW88461': 'awinic,aw88461',
    'SND_SOC_QDSP6_APM': 'qcom,q6apm',
    'SND_SOC_SC8280XP': 'qcom,sm8750-sndcard',
}
CAMERA = ('VIDEO_QCOM_CAMSS', 'VIDEO_GC08A8', 'VIDEO_GT9764', 'VIDEO_S5KJNS')
NOT_FOUND = -libfdt.NOTFOUND
OPTIONAL = (libfdt.NOTFOUND,)


def enabled(dt, node=0):
    status = dt.getprop(node, 'status', quiet=OPTIONAL)
    if status != NOT_FOUND and status.as_str() not in ('okay', 'ok'):
        return
    compat = dt.getprop(node, 'compatible', quiet=OPTIONAL)
    if compat != NOT_FOUND:
        yield node, compat.as_stringlist()
    child = dt.first_subnode(node, quiet=OPTIONAL)
    while child >= 0:
        yield from enabled(dt, child)
        child = dt.next_subnode(child, quiet=OPTIONAL)


def gaps(image, dt):
    start = image.index(b'IKCFG_ST\x1f\x8b') + len(b'IKCFG_ST')
    config = zlib.decompress(image[start:], 31).decode()
    cfg = dict(re.findall(r'^CONFIG_(\w+)=(.+)$', config, re.M))
    nodes = dict(enabled(dt))
    if 'lenovo,elden' not in nodes.get(0, ()):
        raise ValueError('not an elden DTB')
    # vk215: changing just this node made the difference between no
    # initramfs trace and a bootable image. Do not rely on a driver blacklist.
    wdt = dt.path_offset('/soc@0/watchdog@16410000', quiet=OPTIONAL)
    if wdt in nodes or any('qcom,apss-wdt-sm8750' in group for group in nodes.values()):
        yield 'DTB: enabled elden APSS watchdog (vk215 early boot regression)'
    for symbol in ('DRM_MSM_DSI', 'ATH12K', 'BATTERY_QCOM_BATTMGR'):
        if cfg.get(symbol) != 'y':
            yield f'CONFIG_{symbol} != y'
    for symbol, name in BUILTINS.items():
        groups = [group for group in nodes.values() if name in group]
        if not groups:
            yield f'DTB: no enabled {name}'
        if cfg.get(symbol) != 'y':
            yield f'CONFIG_{symbol} != y'
        else:
            for group in groups:
                if not any(s.encode() + b'\0' in image for s in group):
                    yield f'Image: no compatible string for {name} (including fallbacks)'
                    break
    for node, group in nodes.items():
        if 'qcom,sm8750-pmic-glink' in group and dt.hasprop(node, 'qcom,battery-current-inverted'):
            if b'qcom,battery-current-inverted\0' not in image:
                yield 'Image: no match for DT property qcom,battery-current-inverted'
    for symbol in CAMERA:
        if cfg.get(symbol) not in ('m', 'y'):
            yield f'CONFIG_{symbol} not enabled'

    gpu = dt.path_offset('/soc@0/gpu@3d00000', quiet=OPTIONAL)
    ids = [s for s in nodes.get(gpu, ()) if re.fullmatch(r'qcom,adreno-4405000[01]', s)]
    if cfg.get('DRM_MSM') != 'y' or not ids:
        yield 'need built-in DRM_MSM and enabled A830 DT node'
    else:
        # ADRENO_CHIP_IDS is a u32 array, not an ASCII compatible string.
        chip = int(ids[0].split('-')[-1], 16)
        if struct.pack('<I', chip) not in image:
            yield f'Image: no u32 for DT chip ID 0x{chip:08x}'
        zap = dt.subnode_offset(gpu, 'zap-shader', quiet=OPTIONAL)
        if zap < 0 or not dt.hasprop(zap, 'firmware-name'):
            yield 'DTB: missing GPU zap-shader firmware-name'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('boot', type=Path)
    args = parser.parse_args()
    try:
        _, parts, header = read_image(args.boot)
        if header['header_version'] != 2:
            raise ValueError('expected Android boot header v2')
        image = parts['kernel']
        if image.startswith(b'\x1f\x8b'):
            image = zlib.decompress(image, 31)
        problems = list(gaps(image, libfdt.Fdt(parts['dtb'])))
    except (OSError, ValueError, struct.error, zlib.error, libfdt.FdtException) as exc:
        parser.error(str(exc))
    for problem in problems:
        print('FAIL:', problem)
    print(f'{args.boot.name}: {len(problems)} static gap(s); runtime untested')
    return int(bool(problems))


if __name__ == '__main__':
    sys.exit(main())
