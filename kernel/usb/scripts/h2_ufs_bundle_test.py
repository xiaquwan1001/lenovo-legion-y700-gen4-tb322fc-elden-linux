#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""A4.2/A4.4 synthetic offline regressions; no lab files, tools or hardware required."""
import gzip
import io
from pathlib import Path
import tarfile
from tempfile import TemporaryDirectory
import unittest

import h2_ufs_bundle as b


def listing(files):
    return ''.join(f'{b.sha(raw)}  {name}\n' for name, raw in files.items()).encode()


def archive(files, extra=()):
    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode='w:gz') as tar:
        for name in ('.', './kernel'):
            info = tarfile.TarInfo(name)
            info.type = tarfile.DIRTYPE
            tar.addfile(info)
        for name, raw in files.items():
            info = tarfile.TarInfo('./' + name)
            info.size = len(raw)
            tar.addfile(info, io.BytesIO(raw))
        for info in extra:
            tar.addfile(info)
    return data.getvalue()


def boot(kernel, cmd=b.CMD):
    return b.MKBOOT['compose'](page=4096, kernel_data=kernel, ramdisk_data=b'R', second_data=b'',
                               recovery_data=b'', dtb_data=b'D', kernel_addr=0x8000, ramdisk_addr=0x1000000,
                               second_addr=0xf00000, tags_addr=0x100, dtb_addr=0x1f00000, cmdline=cmd.decode())


class Bundle(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.image = self.root / 'Image'
        self.candidate = self.root / 'c1.img'
        self.config = ''.join(f'CONFIG_{s}=y\n' for s in b.REQUIRED).encode()
        image = self.make_image(self.config)
        self.image.write_bytes(image)
        self.kernel = gzip.compress(image)
        self.base = boot(self.kernel)
        self.delta = boot(self.kernel, b.CMD + b.DELTA)
        self.candidate.write_bytes(self.delta)
        self.pins = dict(b.VARIANTS['v1'])
        vermagic = self.pins['uts'] + b' SMP preempt mod_unload aarch64'
        self.ko = (b'\x7fELF\x02\x01\x01' + bytes(9) + b'\x01\0\xb7\0' + bytes(44) +
                   b'vermagic=' + vermagic + b'\0')
        self.mods = {'kernel/a.ko': self.ko, 'kernel/b.ko': self.ko + b'B',
                     'modules.order': b'kernel/a.ko\nkernel/b.ko\n',
                     'modules.builtin': b'foo', 'modules.builtin.modinfo': b'bar'}
        self.files = self.mods | dict.fromkeys(b.GENERATED, b'index')
        self.files['modules.dep'] = b'kernel/a.ko: kernel/b.ko\nkernel/b.ko:\n'
        self.pack = {self.pins['tar']: archive(self.files), b.WITNESS: self.ko + b'name=h2_blk_late\0',
                     b.LIST: listing(self.mods), self.pins['boot']: self.base,
                     'readback/kernel': self.kernel, 'readback/ramdisk': b'R', 'readback/dtb': b'D'}
        (self.root / 'readback').mkdir()
        for name, data in self.pack.items():
            (self.root / name).write_bytes(data)
        self.manifest = listing(self.pack)
        (self.root / 'SHA256SUMS').write_bytes(self.manifest)
        self.pins.update(modules=2, manifest=b.sha(self.manifest), image=b.sha(image),
                         config=b.sha(self.config), candidate=b.sha(self.delta))

    def make_image(self, config):
        return (bytes(56) + b'ARMdLinux version ' + self.pins_uts() + b' h2_late_commit\0h2_defer_ufs_shutdown\0'
                b'IKCFG_ST' + gzip.compress(config) + b'IKCFG_ED')

    @staticmethod
    def pins_uts():
        return b.VARIANTS['v1']['uts']

    def check(self):
        return b.audit(self.root, self.image, self.candidate, self.pins)

    def test_full_pair_and_input_pins(self):
        self.assertEqual(self.check(), 1)
        for name, raw in self.pack.items():
            with self.subTest(name=name):
                path = self.root / name
                path.write_bytes(raw + b'!')
                with self.assertRaises(ValueError):
                    self.check()
                path.write_bytes(raw)
        self.image.write_bytes(b'old')
        with self.assertRaisesRegex(ValueError, 'digest'):
            self.check()

    def test_wrong_witness_and_unsafe_names(self):
        for name in ('kernel/../a.ko', './kernel/a.ko', 'kernel//a.ko', '/kernel/a.ko'):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, 'invalid'):
                b.checksums(listing({name: self.ko}))
        pack = self.pack | {b.WITNESS: self.ko}
        (self.root / b.WITNESS).write_bytes(self.ko)
        (self.root / 'SHA256SUMS').write_bytes(listing(pack))
        self.pins['manifest'] = b.sha(listing(pack))
        with self.assertRaisesRegex(ValueError, 'witness'):
            self.check()

    def test_self_consistent_mixed_bundle(self):
        # Even a repacked tar with matching checksums must not redefine the manifest.
        mixed = self.files | {'modules.softdep': b'other'}
        pack = self.pack | {self.pins['tar']: archive(mixed)}
        (self.root / self.pins['tar']).write_bytes(pack[self.pins['tar']])
        (self.root / 'SHA256SUMS').write_bytes(listing(pack))
        with self.assertRaisesRegex(ValueError, 'SHA256SUMS'):
            self.check()

    def test_readback_must_match_embedded_bytes(self):
        pack = self.pack | {'readback/dtb': b'old'}
        (self.root / 'readback/dtb').write_bytes(b'old')
        (self.root / 'SHA256SUMS').write_bytes(listing(pack))
        self.pins['manifest'] = b.sha(listing(pack))
        with self.assertRaisesRegex(ValueError, 'readback'):
            self.check()

    def test_window_and_exact_token_even_if_candidate_hash_were_trusted(self):
        cases = [self.base, self.delta[:-1], self.delta + b'X']
        for token in (b' nosplash', b.DELTA * 2, b.DELTA + b' console=tty1'):
            cases.append(boot(self.kernel, b.CMD + token))
        for pos in (44, 63, 64, 575, 576, 608, 1632, 4095, 4096, -1):
            raw = bytearray(self.delta)
            raw[pos] ^= 1
            cases.append(bytes(raw))
        for i, raw in enumerate(cases):
            with self.subTest(i=i):
                self.pins['candidate'] = b.sha(raw)
                with self.assertRaises(ValueError):
                    b.boot_delta(self.base, raw, self.pins)
        self.pins['candidate'] = b.sha(b'other')
        with self.assertRaisesRegex(ValueError, 'digest'):
            b.boot_delta(self.base, self.delta, self.pins)

    def test_config_and_image(self):
        with self.assertRaisesRegex(ValueError, 'differs'):
            b.kernel_config(gzip.compress(b'old'), self.image, self.pins)
        for symbol in b.REQUIRED:
            cfg = self.config.replace(f'CONFIG_{symbol}=y'.encode(), f'CONFIG_{symbol}=m'.encode())
            image = self.make_image(cfg)
            self.image.write_bytes(image)
            self.pins.update(image=b.sha(image), config=b.sha(cfg))
            with self.subTest(symbol=symbol), self.assertRaisesRegex(ValueError, symbol):
                b.kernel_config(gzip.compress(image), self.image, self.pins)

    def test_variant_pins_modulate_vermagic_and_symbols(self):
        with self.assertRaisesRegex(ValueError, 'vermagic'):
            b.module(self.ko, self.pins | {'uts': b.VARIANTS['v2']['uts']})
        with self.assertRaisesRegex(ValueError, 'wrong kernel variant'):
            b.kernel_config(self.kernel, self.image, self.pins | {'symbols': b.VARIANTS['v2']['symbols']})

    def test_archive_members(self):
        for name in ('./kernel/a.ko', './kernel/../kernel/a.ko', './other', '/escape'):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, 'archive member'):
                b.module_tree(archive(self.files, [tarfile.TarInfo(name)]), listing(self.mods), self.pins)
        for name in ('modules.dep.bin', 'kernel/a.ko'):
            files = self.files.copy()
            del files[name]
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, 'incomplete'):
                b.module_tree(archive(files), listing(self.mods), self.pins)
            link = tarfile.TarInfo('./' + name)
            link.type = tarfile.SYMTYPE
            link.linkname = 'kernel/b.ko'
            with self.assertRaisesRegex(ValueError, 'archive member'):
                b.module_tree(archive(files, [link]), listing(self.mods), self.pins)

    def test_module_index_and_deps(self):
        for deps in (b'kernel/a.ko:\n', b'kernel/a.ko:\nkernel/a.ko:\n', b'kernel/a.ko: kernel/a.ko\nkernel/b.ko:\n',
                     b'kernel/a.ko: missing.ko\nkernel/b.ko:\n'):
            with self.subTest(deps=deps), self.assertRaisesRegex(ValueError, 'modules.dep'):
                b.module_tree(archive(self.files | {'modules.dep': deps}), listing(self.mods), self.pins)
        duplicate = {'modules.order': b'kernel/b.ko\nkernel/b.ko\n'}
        with self.assertRaisesRegex(ValueError, 'modules.order'):
            b.module_tree(archive(self.files | duplicate), listing(self.mods | duplicate), self.pins)
        with self.assertRaisesRegex(ValueError, 'duplicate'):
            b.module_tree(archive(self.files), listing(self.mods) * 2, self.pins)
        with self.assertRaisesRegex(ValueError, 'checksum mismatch'):
            b.module_tree(archive(self.files | {'kernel/b.ko': self.ko}), listing(self.mods), self.pins)

    def test_vermagic_and_arch(self):
        for bad in (self.ko.replace(b'preempt', b'other'), self.ko.replace(self.pins['uts'], b'old'),
                    self.ko * 2, self.ko.replace(b'\xb7', b'\x3e')):
            with self.subTest(ko=bad), self.assertRaises(ValueError):
                b.module(bad, self.pins)


if __name__ == '__main__':
    unittest.main()
