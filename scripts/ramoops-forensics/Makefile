obj-m := pstore_probe.o pstore_pat.o

# Out-of-tree build against the elden kernel tree/objdir.  Override on the
# command line, e.g.
#   make -C scripts/ramoops-forensics ARCH=arm64 \
#        CROSS_COMPILE="ccache aarch64-linux-gnu-" \
#        KDIR=$PWD/out/kernel-r98/wt OBJD=$PWD/out/kernel-r98/obj
KDIR ?= $(CURDIR)/../../out/kernel-r98/wt
OBJD ?= $(CURDIR)/../../out/kernel-r98/obj
M_DIR := $(CURDIR)

all:
	$(MAKE) -C $(KDIR) O=$(OBJD) M=$(M_DIR) modules
clean:
	$(MAKE) -C $(KDIR) O=$(OBJD) M=$(M_DIR) clean
