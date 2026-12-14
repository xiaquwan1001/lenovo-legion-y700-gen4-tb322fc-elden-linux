// pstore_probe.c -- r98 T134 ② forensic: read the ramoops physical region,
// report each persistent_ram zone header (sig/start/size), search for needles,
// and (when DUMP_PATH is set) write the whole region to a file for offline
// analysis.  Read-only w.r.t. the ramoops region (ioremap + memcpy_fromio).
#include <linux/module.h>
#include <linux/io.h>
#include <linux/slab.h>
#include <linux/string.h>
#include <linux/kernel.h>
#include <linux/fs.h>
#include <linux/namei.h>

#define PP_BASE  0xc2000000UL
#define PP_TOTAL 0x400000UL
#define PP_DUMP  "/var/tmp/ramoops-region.bin"

struct pp_hdr { u32 sig; u32 start; u32 size; };

static const unsigned long pp_offs[] = { 0x0, 0x100000, 0x300000 };
static const char * const pp_names[] = { "dmesg", "console", "pmsg" };

static const char * const pp_needles[] = {
	"Kernel panic", "sysrq triggered crash", "r98pmsg", "r98kexec",
	"TESTPMSG", "panicmark", "Booting Linux", "elden: pon reason1",
};

static int pp_dump(const u8 *buf, size_t len)
{
	struct file *f;
	ssize_t w;

	f = filp_open(PP_DUMP, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (IS_ERR(f)) {
		pr_err("pprobe: open %s failed %ld\n", PP_DUMP, PTR_ERR(f));
		return PTR_ERR(f);
	}
	w = kernel_write(f, buf, len, &f->f_pos);
	filp_close(f, NULL);
	pr_info("pprobe: wrote %zd bytes to %s\n", w, PP_DUMP);
	return w == (ssize_t)len ? 0 : -EIO;
}

static int __init pp_init(void)
{
	void __iomem *v;
	u8 *shadow;
	int i, n;

	v = ioremap(PP_BASE, PP_TOTAL);
	if (!v) {
		pr_err("pprobe: ioremap %#lx failed\n", (unsigned long)PP_BASE);
		return -ENOMEM;
	}
	shadow = kvmalloc(PP_TOTAL, GFP_KERNEL);
	if (!shadow) { iounmap(v); return -ENOMEM; }
	memcpy_fromio(shadow, v, PP_TOTAL);

	for (i = 0; i < ARRAY_SIZE(pp_offs); i++) {
		struct pp_hdr h;
		memcpy(&h, shadow + pp_offs[i], sizeof(h));
		pr_info("pprobe: zone %-7s off=%#010lx sig=%#010x start=%u size=%u\n",
			pp_names[i], pp_offs[i], h.sig, h.start, h.size);
	}

	for (n = 0; n < ARRAY_SIZE(pp_needles); n++) {
		const char *nd = pp_needles[n];
		size_t l = strlen(nd), off, hits = 0;
		for (off = 0; off + l <= PP_TOTAL; off++)
			if (!memcmp(shadow + off, nd, l))
				hits++;
		pr_info("pprobe: needle %-24s hits=%zu\n", nd, hits);
	}

	for (i = 0; i < ARRAY_SIZE(pp_offs); i++)
		pr_info("pprobe: data[%s]=%*phN\n", pp_names[i], 48,
			shadow + pp_offs[i] + sizeof(struct pp_hdr));

	pp_dump(shadow, PP_TOTAL);

	kvfree(shadow);
	iounmap(v);
	return 0;
}

static void __exit pp_exit(void) { }

module_init(pp_init);
module_exit(pp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("r98 T134 ramoops region forensic probe");
