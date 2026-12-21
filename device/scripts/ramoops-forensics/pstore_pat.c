// pstore_pat.c -- T134 ②: measure how much of a *physical* region survives a reset.
//
// 原来只为 ramoops（0xc2000000）写死；2026-12-14 起 `base`/`region` 变成参数，
// 同一件可复用到其它 reserved-memory 区（判据不变：写 LCG 图案 → 冷启动 → 读回比对）。
//
// usage:
//   insmod pstore_pat.ko mode=1 base=0x81a00000 total=0x40000 off=0x38000 len=0x8000
//   insmod pstore_pat.ko mode=2 base=0x81a00000 total=0x40000 off=0x38000 len=0x8000
//
// 兼容旧用法：不写 base/total 时仍是 ramoops 的默认（0xc2000000 / 0x400000，
// 但注意 ramoops 的 pmsg zone 偏移 PMSG_OFF 只在 base 为默认时自动生效 —— 其它区一律用 off= 绝对偏移）。
#include <linux/module.h>
#include <linux/io.h>
#include <linux/slab.h>
#include <linux/kernel.h>
#include <linux/moduleparam.h>

#define PP_BASE_DEF  0xc2000000UL
#define PP_TOTAL_DEF 0x400000UL
#define PMSG_OFF     0x300000UL		/* 仅 ramoops 默认布局下有意义 */

static int mode;			/* 0 = none, 1 = write, 2 = check */
static unsigned long base = PP_BASE_DEF;
static unsigned long total = PP_TOTAL_DEF;
static unsigned long off = 0x40000;
static unsigned long len = 0x20000;
static bool ramoops_layout = true;	/* base 被显式改了就关掉 pmsg 偏移 */
module_param(mode, int, 0);
module_param(base, ulong, 0);
module_param(total, ulong, 0);
module_param(off, ulong, 0);
module_param(len, ulong, 0);

static u32 lcg(u32 s) { return s * 1664525u + 1013904223u; }

static void fill(u8 *b, size_t n)
{
	u32 s = 0x12345678u;
	size_t i;

	for (i = 0; i < n; i++) {
		s = lcg(s);
		b[i] = (u8)(s >> 24);
	}
}

static int __init pp_init(void)
{
	void __iomem *v;
	u8 *ref, *shadow;
	size_t i, bad = 0, firstbad = (size_t)-1, badbytes = 0;
	unsigned long phys;

	if (!mode) { pr_info("pstore_pat: mode= not set\n"); return -EINVAL; }
	if (base != PP_BASE_DEF)
		ramoops_layout = false;
	if (off + len > total) {
		pr_err("pstore_pat: off+len out of region (total=%#lx)\n", total);
		return -EINVAL;
	}
	phys = base + (ramoops_layout ? PMSG_OFF : 0) + off;
	v = ioremap(phys, len);
	if (!v) { pr_err("pstore_pat: ioremap(%#lx,%lu) failed\n", phys, len); return -ENOMEM; }
	ref = kvzalloc(len, GFP_KERNEL);
	shadow = kvzalloc(len, GFP_KERNEL);
	if (!ref || !shadow) { iounmap(v); kvfree(ref); kvfree(shadow); return -ENOMEM; }
	fill(ref, len);

	if (mode == 1) {
		memcpy_toio(v, ref, len);
		pr_info("pstore_pat: wrote %lu bytes pattern at %#lx (base=%#lx off=%#lx)\n",
			len, phys, base, off);
	} else {
		memcpy_fromio(shadow, v, len);
		for (i = 0; i < len; i++) {
			u8 x = shadow[i] ^ ref[i];
			if (x) {
				if (firstbad == (size_t)-1) firstbad = i;
				badbytes++;
				while (x) { bad += x & 1; x >>= 1; }
			}
		}
		pr_info("pstore_pat: check base=%#lx off=%#lx len=%lu badbytes=%zu badbits=%zu first_bad_off=%zd\n",
			base, off, len, badbytes, bad, (ssize_t)firstbad);
	}
	kvfree(ref); kvfree(shadow);
	iounmap(v);
	return 0;
}

static void __exit pp_exit(void) { }
module_init(pp_init);
module_exit(pp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("T134 ② physical-region reset-survival pattern test (ramoops / xbl-dtlog / xbl-ramdump)");
