// pstore_pat.c -- r98 T134 ②: measure how much of the ramoops region survives a
// reset.  writes a deterministic LCG pattern into the pmsg zone's data area
// (far from the zone headers) or verifies it, and reports the error count.
//
// usage: insmod pstore_pat.ko mode=write|check [off=0x40000] [len=0x20000]
#include <linux/module.h>
#include <linux/io.h>
#include <linux/slab.h>
#include <linux/kernel.h>
#include <linux/moduleparam.h>

#define PP_BASE  0xc2000000UL
#define PP_TOTAL 0x400000UL
#define PMSG_OFF 0x300000UL

static int mode;		/* 0 = none, 1 = write, 2 = check */
static unsigned long off = 0x40000;
static unsigned long len = 0x20000;
module_param(mode, int, 0);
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

	if (!mode) { pr_info("pstore_pat: mode= not set\n"); return -EINVAL; }
	if (off + len > PP_TOTAL - PMSG_OFF) {
		pr_err("pstore_pat: off/len out of zone\n"); return -EINVAL;
	}
	v = ioremap(PP_BASE + PMSG_OFF + off, len);
	if (!v) { pr_err("pstore_pat: ioremap failed\n"); return -ENOMEM; }
	ref = kvzalloc(len, GFP_KERNEL);
	shadow = kvzalloc(len, GFP_KERNEL);
	if (!ref || !shadow) { iounmap(v); return -ENOMEM; }
	fill(ref, len);

	if (mode == 1) {
		memcpy_toio(v, ref, len);
		pr_info("pstore_pat: wrote %lu bytes pattern at %#lx (region +%#lx)\n",
			len, (unsigned long)(PP_BASE + PMSG_OFF + off),
			(unsigned long)(PMSG_OFF + off));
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
		pr_info("pstore_pat: check len=%lu badbytes=%zu badbits=%zu first_bad_off=%zd\n",
			len, badbytes, bad, (ssize_t)firstbad);
	}
	kvfree(ref); kvfree(shadow);
	iounmap(v);
	return 0;
}

static void __exit pp_exit(void) { }
module_init(pp_init);
module_exit(pp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("r98 T134 ramoops reset-survival pattern test");
