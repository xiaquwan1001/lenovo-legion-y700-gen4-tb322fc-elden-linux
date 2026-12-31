#!/usr/bin/env python3
"""Compile the real kickoff loop in a tiny host fixture. No kernel build or hardware I/O."""
import argparse
from pathlib import Path
import subprocess
import tempfile

PRE = r'''
#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#define spin_lock_irqsave(lock, flags) ((flags) = 0)
#define spin_unlock_irqrestore(lock, flags) ((void)(flags))
#define set_bit(i, mask) (*(mask) |= (1u << (i)))
enum { ENC_ROLE_MASTER, ENC_ROLE_SLAVE, DPU_ENC_DISABLED, ENABLED, INTF_MODE_VIDEO, INTF_DSI, OTHER };
struct drm_encoder { int unused; };
struct dpu_encoder_phys;
struct dpu_hw_ctl {
    struct { uint32_t (*get_pending_flush)(struct dpu_hw_ctl *); } ops;
    unsigned bits;
};
struct kms { int *catalog; };
struct dpu_encoder_phys {
    int split_role, enable_state, intf_mode;
    struct dpu_hw_ctl *hw_ctl;
    struct kms *dpu_kms;
    struct { bool (*needs_single_flush)(struct dpu_encoder_phys *); } ops;
    unsigned kicks;
};
struct dpu_encoder_virt {
    struct drm_encoder base;
    struct dpu_encoder_phys *phys_encs[2], *cur_master;
    struct { int intf_type; } disp_info;
    unsigned num_phys_encs, frame_busy_mask[1];
};
static int dpu_sm8750_cfg, other;
static unsigned starts, written;
static bool legacy(struct dpu_encoder_phys *p) { (void)p; return true; }
static uint32_t read_mask(struct dpu_hw_ctl *c) { return c->bits; }
static void _dpu_encoder_trigger_start(struct dpu_encoder_phys *p) { (void)p; ++starts; }
static void _dpu_encoder_trigger_flush(struct drm_encoder *enc, struct dpu_encoder_phys *p, uint32_t extra) {
    (void)enc;
    ++p->kicks;
    written |= p->hw_ctl->bits | extra;
}
'''
POST = r'''
int main(void) {
    for (unsigned i = 0; i < 256; ++i) {
        bool sm = i & 1, dsi = i & 2, vid = i & 4, shared = i & 8;
        bool mon = i & 16, son = i & 32, reverse = i & 64, old = i & 128;
        if (old && sm) continue; /* legacy merge path is for DPU <5 */
        struct kms k = { sm ? &dpu_sm8750_cfg : &other };
        struct dpu_hw_ctl a = {{read_mask}, 0x4208c0u}, b = {{read_mask}, 0x80000000u};
        struct dpu_encoder_phys m = {ENC_ROLE_MASTER, mon ? ENABLED : DPU_ENC_DISABLED,
            vid ? INTF_MODE_VIDEO : OTHER, &a, &k, {old ? legacy : NULL}, 0};
        struct dpu_encoder_phys s = {ENC_ROLE_SLAVE, son ? ENABLED : DPU_ENC_DISABLED,
            m.intf_mode, shared ? &a : &b, &k, {old ? legacy : NULL}, 0};
        struct dpu_encoder_virt e = {.cur_master=&m, .num_phys_encs=2,
            .disp_info={dsi ? INTF_DSI : OTHER}};
        e.phys_encs[reverse] = &m;
        e.phys_encs[!reverse] = &s;
        starts = written = 0;
        _dpu_encoder_kickoff_phys(&e);
        unsigned want = (mon ? a.bits : 0) | (son ? s.hw_ctl->bits : 0);
        if (old && want) want |= a.bits;
        printf("%u %u %u %u %u %u\n", i, m.kicks, s.kicks, starts, e.frame_busy_mask[0], written);
        if (written != want || starts != 1 || e.frame_busy_mask[0] != (unsigned)mon << reverse) return 1;
    }
    return 0;
}
'''


def run(code, tmp):
    start = code.index('static void _dpu_encoder_kickoff_phys(struct dpu_encoder_virt *dpu_enc)\n{')
    end = code.index('\n}', start) + 2
    binary = Path(tmp) / 'check'
    subprocess.run(['cc', '-std=c11', '-Wall', '-Wextra', '-Werror', '-x', 'c', '-', '-o', binary],
                   text=True, input=PRE + code[start:end] + POST, check=True)
    return [tuple(map(int, row.split())) for row in subprocess.check_output([binary], text=True).splitlines()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path, help='vk216 dpu_encoder.c')
    args = parser.parse_args()
    patch = Path(__file__).resolve().parents[2] / 'patches/20261231-sm8750-dsi-shared-ctl.patch'
    with tempfile.TemporaryDirectory() as tmp:
        before = args.baseline.read_text()
        after = subprocess.check_output(['patch', '-s', '-o', '-', args.baseline.resolve(), patch],
                                        cwd=tmp, text=True)
        a, b = run(before, tmp), run(after, tmp)
    if len(a) != 192 or len(b) != len(a):
        raise ValueError('incomplete matrix')
    changes = []
    for x, y in zip(a, b):
        case = x[0]
        if case in (63, 127):
            if x[1:3] != (1, 1) or y != (*x[:2], 0, *x[3:]):
                raise ValueError((x, y))
            changes.append(case)
        elif x != y:
            raise ValueError((x, y))
    if changes != [63, 127]:
        raise ValueError(changes)
    print('192/192: 2 shared-CTL orderings 1+1 -> 1+0; 190 unchanged; masks, start, busy invariant')


if __name__ == '__main__':
    main()
