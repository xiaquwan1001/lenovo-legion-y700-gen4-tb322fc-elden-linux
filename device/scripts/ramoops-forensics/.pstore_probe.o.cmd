savedcmd_pstore_probe.o := ccache aarch64-linux-gnu-gcc -Wp,-MMD,./.pstore_probe.o.d -nostdinc -I/home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include -I/home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated -I/home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include -I/home/xuqianhui/y700-elden/device/out/kernel-r99/obj/include -I/home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi -I/home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi -I/home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi -I/home/xuqianhui/y700-elden/device/out/kernel-r99/obj/include/generated/uapi -include /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler-version.h -include /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kconfig.h -include /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler_types.h -D__KERNEL__ -DARM64_S390_COMMON=1 -mlittle-endian -DCC_USING_PATCHABLE_FUNCTION_ENTRY -DKASAN_SHADOW_SCALE_SHIFT= -fshort-wchar -funsigned-char -fno-common -fno-PIE -fno-strict-aliasing -std=gnu11 -fms-extensions -mgeneral-regs-only -DCONFIG_CC_HAS_K_CONSTRAINT=1 -Wno-psabi -mabi=lp64 -fno-asynchronous-unwind-tables -fno-unwind-tables -mbranch-protection=pac-ret -Wa,-march=armv8.5-a -DARM64_ASM_ARCH='"armv8.5-a"' -DKASAN_SHADOW_SCALE_SHIFT= -fno-delete-null-pointer-checks -O2 -fno-allow-store-data-races -fstack-protector-strong -fno-omit-frame-pointer -fno-optimize-sibling-calls -ftrivial-auto-var-init=zero -fzero-init-padding-bits=all -fno-stack-clash-protection -fpatchable-function-entry=4,2 -fmin-function-alignment=8 -fstrict-flex-arrays=3 -fno-strict-overflow -fno-stack-check -fconserve-stack -fno-builtin-wcslen -Wall -Wextra -Wundef -Werror=implicit-function-declaration -Werror=implicit-int -Werror=return-type -Werror=strict-prototypes -Wno-format-security -Wno-trigraphs -Wno-frame-address -Wno-address-of-packed-member -Wmissing-declarations -Wmissing-prototypes -Wframe-larger-than=2048 -Wno-main -Wno-type-limits -Wno-dangling-pointer -Wvla-larger-than=1 -Wno-pointer-sign -Wcast-function-type -Wno-unterminated-string-initialization -Wno-array-bounds -Wno-stringop-overflow -Wno-alloc-size-larger-than -Wimplicit-fallthrough=5 -Werror=date-time -Werror=incompatible-pointer-types -Werror=designated-init -Wenum-conversion -Wunused -Wno-unused-but-set-variable -Wno-unused-const-variable -Wno-packed-not-aligned -Wno-format-overflow -Wno-format-truncation -Wno-stringop-truncation -Wno-override-init -Wno-missing-field-initializers -Wno-shift-negative-value -Wno-maybe-uninitialized -Wno-sign-compare -Wno-unused-parameter -mstack-protector-guard=sysreg -mstack-protector-guard-reg=sp_el0 -mstack-protector-guard-offset=1272  -DMODULE  -DKBUILD_BASENAME='"pstore_probe"' -DKBUILD_MODNAME='"pstore_probe"' -D__KBUILD_MODNAME=pstore_probe -c -o pstore_probe.o pstore_probe.c  

source_pstore_probe.o := pstore_probe.c

deps_pstore_probe.o := \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler-version.h \
    $(wildcard include/config/CC_VERSION_TEXT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kconfig.h \
    $(wildcard include/config/CPU_BIG_ENDIAN) \
    $(wildcard include/config/BOOGER) \
    $(wildcard include/config/FOO) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler_types.h \
    $(wildcard include/config/DEBUG_INFO_BTF) \
    $(wildcard include/config/PAHOLE_HAS_BTF_TAG) \
    $(wildcard include/config/FUNCTION_ALIGNMENT) \
    $(wildcard include/config/CC_HAS_SANE_FUNCTION_ALIGNMENT) \
    $(wildcard include/config/X86_64) \
    $(wildcard include/config/ARM64) \
    $(wildcard include/config/LD_DEAD_CODE_DATA_ELIMINATION) \
    $(wildcard include/config/LTO_CLANG) \
    $(wildcard include/config/HAVE_ARCH_COMPILER_H) \
    $(wildcard include/config/KCSAN) \
    $(wildcard include/config/CC_HAS_ASSUME) \
    $(wildcard include/config/CC_HAS_COUNTED_BY) \
    $(wildcard include/config/FORTIFY_SOURCE) \
    $(wildcard include/config/UBSAN_BOUNDS) \
    $(wildcard include/config/CC_HAS_COUNTED_BY_PTR) \
    $(wildcard include/config/CC_HAS_MULTIDIMENSIONAL_NONSTRING) \
    $(wildcard include/config/CFI) \
    $(wildcard include/config/ARCH_USES_CFI_GENERIC_LLVM_PASS) \
    $(wildcard include/config/CC_HAS_BROKEN_COUNTED_BY_REF) \
    $(wildcard include/config/CC_HAS_ASM_INLINE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler-context-analysis.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler_attributes.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler-gcc.h \
    $(wildcard include/config/ARCH_USE_BUILTIN_BSWAP) \
    $(wildcard include/config/SHADOW_CALL_STACK) \
    $(wildcard include/config/KCOV) \
    $(wildcard include/config/CC_HAS_TYPEOF_UNQUAL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/compiler.h \
    $(wildcard include/config/ARM64_PTR_AUTH_KERNEL) \
    $(wildcard include/config/ARM64_PTR_AUTH) \
    $(wildcard include/config/BUILTIN_RETURN_ADDRESS_STRIPS_PAC) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/percpu_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/percpu_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/module.h \
    $(wildcard include/config/MODULES) \
    $(wildcard include/config/SYSFS) \
    $(wildcard include/config/MODULES_TREE_LOOKUP) \
    $(wildcard include/config/LIVEPATCH) \
    $(wildcard include/config/STACKTRACE_BUILD_ID) \
    $(wildcard include/config/ARCH_USES_CFI_TRAPS) \
    $(wildcard include/config/MODULE_SIG) \
    $(wildcard include/config/GENERIC_BUG) \
    $(wildcard include/config/KALLSYMS) \
    $(wildcard include/config/SMP) \
    $(wildcard include/config/TRACEPOINTS) \
    $(wildcard include/config/TREE_SRCU) \
    $(wildcard include/config/BPF_EVENTS) \
    $(wildcard include/config/DEBUG_INFO_BTF_MODULES) \
    $(wildcard include/config/DEBUG_INFO_BTF_INLINE) \
    $(wildcard include/config/JUMP_LABEL) \
    $(wildcard include/config/TRACING) \
    $(wildcard include/config/EVENT_TRACING) \
    $(wildcard include/config/DYNAMIC_FTRACE) \
    $(wildcard include/config/KPROBES) \
    $(wildcard include/config/HAVE_STATIC_CALL_INLINE) \
    $(wildcard include/config/KUNIT) \
    $(wildcard include/config/PRINTK_INDEX) \
    $(wildcard include/config/MODULE_UNLOAD) \
    $(wildcard include/config/CONSTRUCTORS) \
    $(wildcard include/config/FUNCTION_ERROR_INJECTION) \
    $(wildcard include/config/DYNAMIC_DEBUG_CORE) \
    $(wildcard include/config/MITIGATION_RETPOLINE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/list.h \
    $(wildcard include/config/LIST_HARDENED) \
    $(wildcard include/config/DEBUG_LIST) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/container_of.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/build_bug.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/compiler.h \
    $(wildcard include/config/TRACE_BRANCH_PROFILING) \
    $(wildcard include/config/PROFILE_ALL_BRANCHES) \
    $(wildcard include/config/OBJTOOL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/rwonce.h \
    $(wildcard include/config/LTO) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/rwonce.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kasan-checks.h \
    $(wildcard include/config/KASAN_GENERIC) \
    $(wildcard include/config/KASAN_SW_TAGS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/types.h \
    $(wildcard include/config/HAVE_UID16) \
    $(wildcard include/config/UID16) \
    $(wildcard include/config/ARCH_DMA_ADDR_T_64BIT) \
    $(wildcard include/config/PHYS_ADDR_T_64BIT) \
    $(wildcard include/config/64BIT) \
    $(wildcard include/config/ARCH_32BIT_USTAT_F_TINODE) \
    $(wildcard include/config/KVFREE_RCU_BATCHED) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/int-ll64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/int-ll64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/bitsperlong.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitsperlong.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/bitsperlong.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/posix_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/stddef.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/stddef.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/posix_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/posix_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kcsan-checks.h \
    $(wildcard include/config/KCSAN_WEAK_MEMORY) \
    $(wildcard include/config/KCSAN_IGNORE_ATOMICS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/poison.h \
    $(wildcard include/config/ILLEGAL_POINTER_VALUE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/const.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/const.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/const.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/barrier.h \
    $(wildcard include/config/ARM64_PSEUDO_NMI) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/alternative-macros.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/bits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/cpucaps.h \
    $(wildcard include/config/ARM64_EPAN) \
    $(wildcard include/config/ARM64_SVE) \
    $(wildcard include/config/ARM64_SME) \
    $(wildcard include/config/ARM64_CNP) \
    $(wildcard include/config/ARM64_MTE) \
    $(wildcard include/config/ARM64_BTI) \
    $(wildcard include/config/ARM64_TLB_RANGE) \
    $(wildcard include/config/ARM64_POE) \
    $(wildcard include/config/ARM64_GCS) \
    $(wildcard include/config/ARM64_HAFT) \
    $(wildcard include/config/UNMAP_KERNEL_AT_EL0) \
    $(wildcard include/config/ARM64_ERRATUM_843419) \
    $(wildcard include/config/ARM64_ERRATUM_1742098) \
    $(wildcard include/config/ARM64_ERRATUM_2645198) \
    $(wildcard include/config/ARM64_ERRATUM_2658417) \
    $(wildcard include/config/CAVIUM_ERRATUM_23154) \
    $(wildcard include/config/ARM64_WORKAROUND_DISABLE_CNP) \
    $(wildcard include/config/ARM64_WORKAROUND_REPEAT_TLBI_SYNC) \
    $(wildcard include/config/ARM64_ERRATUM_3194386) \
    $(wildcard include/config/ARM64_ERRATUM_4193714) \
    $(wildcard include/config/NXP_IMX8QM_ERRATUM_ERR050104) \
    $(wildcard include/config/HW_PERF_EVENTS) \
    $(wildcard include/config/ARM64_LSUI) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/cpucap-defs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/insn-def.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/brk-imm.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/stringify.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/barrier.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/stat.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/stat.h \
    $(wildcard include/config/COMPAT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/stat.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/stat.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/time.h \
    $(wildcard include/config/POSIX_TIMERS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/cache.h \
    $(wildcard include/config/ARCH_HAS_CACHE_LINE_SIZE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/kernel.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/sysinfo.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/cache.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/cache.h \
    $(wildcard include/config/KASAN_HW_TAGS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bitops.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/bits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/overflow.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/limits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/limits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/limits.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/typecheck.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/generic-non-atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/bitops.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/builtin-__ffs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/builtin-ffs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/builtin-__fls.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/builtin-fls.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/ffz.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/fls64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/sched.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/hweight.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/arch_hweight.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/const_hweight.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/cmpxchg.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/lse.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/atomic_ll_sc.h \
    $(wildcard include/config/CC_HAS_K_CONSTRAINT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/xwreg.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/export.h \
    $(wildcard include/config/MODVERSIONS) \
    $(wildcard include/config/GENDWARFKSYMS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/linkage.h \
    $(wildcard include/config/ARCH_USE_SYM_ANNOTATIONS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/linkage.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/alternative.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/init.h \
    $(wildcard include/config/MEMORY_HOTPLUG) \
    $(wildcard include/config/HAVE_ARCH_PREL32_RELOCATIONS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/atomic_lse.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/atomic/atomic-arch-fallback.h \
    $(wildcard include/config/GENERIC_ATOMIC64) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/atomic/atomic-long.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/atomic/atomic-instrumented.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/instrumented.h \
    $(wildcard include/config/DEBUG_ATOMIC) \
    $(wildcard include/config/DEBUG_ATOMIC_LARGEST_ALIGN) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bug.h \
    $(wildcard include/config/PRINTK) \
    $(wildcard include/config/BUG_ON_DATA_CORRUPTION) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/bug.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/asm-bug.h \
    $(wildcard include/config/DEBUG_BUGVERBOSE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bug.h \
    $(wildcard include/config/DEBUG_BUGVERBOSE_DETAILED) \
    $(wildcard include/config/BUG) \
    $(wildcard include/config/GENERIC_BUG_RELATIVE_POINTERS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/instrumentation.h \
    $(wildcard include/config/NOINSTR_VALIDATION) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/once_lite.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/panic.h \
    $(wildcard include/config/PANIC_TIMEOUT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/stdarg.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/printk.h \
    $(wildcard include/config/MESSAGE_LOGLEVEL_DEFAULT) \
    $(wildcard include/config/CONSOLE_LOGLEVEL_DEFAULT) \
    $(wildcard include/config/CONSOLE_LOGLEVEL_QUIET) \
    $(wildcard include/config/EARLY_PRINTK) \
    $(wildcard include/config/DYNAMIC_DEBUG) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kern_levels.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/ratelimit_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/param.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/param.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/param.h \
    $(wildcard include/config/HZ) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/param.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/spinlock_types_raw.h \
    $(wildcard include/config/DEBUG_SPINLOCK) \
    $(wildcard include/config/DEBUG_LOCK_ALLOC) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/spinlock_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/qspinlock_types.h \
    $(wildcard include/config/NR_CPUS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/qrwlock_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/byteorder.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/byteorder/little_endian.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/byteorder/little_endian.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/swab.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/swab.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/swab.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/swab.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/byteorder/generic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/lockdep_types.h \
    $(wildcard include/config/PROVE_RAW_LOCK_NESTING) \
    $(wildcard include/config/LOCKDEP) \
    $(wildcard include/config/LOCK_STAT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/dynamic_debug.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/jump_label.h \
    $(wildcard include/config/HAVE_ARCH_JUMP_LABEL_RELATIVE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/cleanup.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/err.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/errno.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/errno.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/errno-base.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/args.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/jump_label.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/insn.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kmsan-checks.h \
    $(wildcard include/config/KMSAN) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/instrumented-atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/lock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/instrumented-lock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/non-atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/non-instrumented-non-atomic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/le.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/bitops/ext2-atomic-setbit.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kasan-enabled.h \
    $(wildcard include/config/ARCH_DEFER_KASAN) \
    $(wildcard include/config/KASAN) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/static_key.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/cputype.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/sysreg.h \
    $(wildcard include/config/BROKEN_GAS_INST) \
    $(wildcard include/config/ARM64_PA_BITS_52) \
    $(wildcard include/config/ARM64_4K_PAGES) \
    $(wildcard include/config/ARM64_16K_PAGES) \
    $(wildcard include/config/ARM64_64K_PAGES) \
    $(wildcard include/config/AMPERE_ERRATUM_AC04_CPU_23) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kasan-tags.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/gpr-num.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/sysreg-defs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bitfield.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bitfield-fix-width.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/mte-def.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/math64.h \
    $(wildcard include/config/ARCH_SUPPORTS_INT128) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/math.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/div64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/div64.h \
    $(wildcard include/config/CC_OPTIMIZE_FOR_PERFORMANCE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/math64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/time64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/time64.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/time.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/time_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/time32.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timex.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/timex.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/timex.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/arch_timer.h \
    $(wildcard include/config/ARM_ARCH_TIMER_OOL_WORKAROUND) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/hwcap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/hwcap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/cpufeature.h \
    $(wildcard include/config/ARM64_SW_TTBR0_PAN) \
    $(wildcard include/config/ARM64_DEBUG_PRIORITY_MASKING) \
    $(wildcard include/config/ARM64_BTI_KERNEL) \
    $(wildcard include/config/ARM64_PA_BITS) \
    $(wildcard include/config/ARM64_HW_AFDBM) \
    $(wildcard include/config/ARM64_AMU_EXTN) \
    $(wildcard include/config/ARM64_LPA2) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kernel.h \
    $(wildcard include/config/PREEMPT_VOLUNTARY_BUILD) \
    $(wildcard include/config/PREEMPT_) \
    $(wildcard include/config/DEBUG_ATOMIC_SLEEP) \
    $(wildcard include/config/MMU) \
    $(wildcard include/config/PROVE_LOCKING) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/align.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/align.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/array_size.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kstrtox.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/log2.h \
    $(wildcard include/config/ARCH_HAS_ILOG2_U32) \
    $(wildcard include/config/ARCH_HAS_ILOG2_U64) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/minmax.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sprintf.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/static_call_types.h \
    $(wildcard include/config/HAVE_STATIC_CALL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/trace_printk.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/instruction_pointer.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/util_macros.h \
    $(wildcard include/config/FOO_SUSPEND) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/wordpart.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/cpumask.h \
    $(wildcard include/config/FORCE_NR_CPUS) \
    $(wildcard include/config/HOTPLUG_CPU) \
    $(wildcard include/config/PREFERRED_CPU) \
    $(wildcard include/config/DEBUG_PER_CPU_MAPS) \
    $(wildcard include/config/CPUMASK_OFFSTACK) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bitmap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/errno.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/errno.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/find.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/string.h \
    $(wildcard include/config/BINARY_PRINTF) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/string.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/string.h \
    $(wildcard include/config/ARCH_HAS_UACCESS_FLUSHCACHE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bitmap-str.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/cpumask_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/threads.h \
    $(wildcard include/config/BASE_SMALL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/gfp_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/numa.h \
    $(wildcard include/config/NUMA_KEEP_MEMINFO) \
    $(wildcard include/config/NUMA) \
    $(wildcard include/config/HAVE_ARCH_NODE_DEV_GROUP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/nodemask.h \
    $(wildcard include/config/HIGHMEM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/nodemask_types.h \
    $(wildcard include/config/NODES_SHIFT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/random.h \
    $(wildcard include/config/VMGENID) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/random.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/ioctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/ioctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/ioctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/ioctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/irqnr.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/irqnr.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/sparsemem.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/pgtable-prot.h \
    $(wildcard include/config/HAVE_ARCH_USERFAULTFD_WP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/memory.h \
    $(wildcard include/config/ARM64_VA_BITS) \
    $(wildcard include/config/KASAN_SHADOW_OFFSET) \
    $(wildcard include/config/RANDOMIZE_BASE) \
    $(wildcard include/config/DEBUG_VIRTUAL) \
    $(wildcard include/config/EFI) \
    $(wildcard include/config/ARM_GIC_V3_ITS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sizes.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/page-def.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/page.h \
    $(wildcard include/config/PAGE_SHIFT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mmdebug.h \
    $(wildcard include/config/DEBUG_VM) \
    $(wildcard include/config/DEBUG_VM_IRQSOFF) \
    $(wildcard include/config/DEBUG_VM_PGFLAGS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/boot.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/sections.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/sections.h \
    $(wildcard include/config/HAVE_FUNCTION_DESCRIPTORS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/memory_model.h \
    $(wildcard include/config/FLATMEM) \
    $(wildcard include/config/SPARSEMEM_VMEMMAP) \
    $(wildcard include/config/SPARSEMEM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/pfn.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/pgtable-hwdef.h \
    $(wildcard include/config/PGTABLE_LEVELS) \
    $(wildcard include/config/ARM64_CONT_PTE_SHIFT) \
    $(wildcard include/config/ARM64_CONT_PMD_SHIFT) \
    $(wildcard include/config/ARM64_VA_BITS_52) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/arm-rsi-cmds.h \
    $(wildcard include/config/ARM_RMM_RSI) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/arm-smccc-rsi.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/arm-smccc.h \
    $(wildcard include/config/HAVE_ARM_SMCCC_DISCOVERY) \
    $(wildcard include/config/HAVE_ARM_SMCCC) \
    $(wildcard include/config/ARM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/uuid.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/pgtable-types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/kernel-hwcap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/percpu.h \
    $(wildcard include/config/KMALLOC_PARTITION_CACHES) \
    $(wildcard include/config/PAGE_SIZE_4KB) \
    $(wildcard include/config/NEED_PER_CPU_PAGE_FIRST_CHUNK) \
    $(wildcard include/config/HAVE_SETUP_PER_CPU_AREA) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/alloc_tag.h \
    $(wildcard include/config/MEM_ALLOC_PROFILING_DEBUG) \
    $(wildcard include/config/MEM_ALLOC_PROFILING) \
    $(wildcard include/config/ARCH_MODULE_NEEDS_WEAK_PER_CPU) \
    $(wildcard include/config/MEM_ALLOC_PROFILING_ENABLED_BY_DEFAULT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/codetag.h \
    $(wildcard include/config/CODE_TAGGING) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/preempt.h \
    $(wildcard include/config/HAS_SEPARATE_PREEMPT_RESCHED_BITS) \
    $(wildcard include/config/PREEMPT_RT) \
    $(wildcard include/config/PREEMPT_COUNT) \
    $(wildcard include/config/DEBUG_PREEMPT) \
    $(wildcard include/config/TRACE_PREEMPT_TOGGLE) \
    $(wildcard include/config/PREEMPTION) \
    $(wildcard include/config/PREEMPT_NOTIFIERS) \
    $(wildcard include/config/PREEMPT_DYNAMIC) \
    $(wildcard include/config/PREEMPT) \
    $(wildcard include/config/PREEMPT_LAZY) \
    $(wildcard include/config/PREEMPT_NONE) \
    $(wildcard include/config/PREEMPT_VOLUNTARY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/preempt.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/thread_info.h \
    $(wildcard include/config/THREAD_INFO_IN_TASK) \
    $(wildcard include/config/GENERIC_ENTRY) \
    $(wildcard include/config/ARCH_HAS_PREEMPT_LAZY) \
    $(wildcard include/config/HAVE_ARCH_WITHIN_STACK_FRAMES) \
    $(wildcard include/config/SH) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/restart_block.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/current.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/thread_info.h \
    $(wildcard include/config/ARM64_MPAM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/stack_pointer.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/percpu.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/percpu.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/percpu-defs.h \
    $(wildcard include/config/AMD_MEM_ENCRYPT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/smp.h \
    $(wildcard include/config/UP_LATE_INIT) \
    $(wildcard include/config/CSD_LOCK_WAIT_DEBUG) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/smp_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/llist.h \
    $(wildcard include/config/ARCH_HAVE_NMI_SAFE_CMPXCHG) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/smp.h \
    $(wildcard include/config/ARM64_ACPI_PARKING_PROTOCOL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/irqflags.h \
    $(wildcard include/config/TRACE_IRQFLAGS) \
    $(wildcard include/config/IRQSOFF_TRACER) \
    $(wildcard include/config/PREEMPT_TRACER) \
    $(wildcard include/config/DEBUG_IRQFLAGS) \
    $(wildcard include/config/TRACE_IRQFLAGS_SUPPORT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/irqflags_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/irqflags.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/ptrace.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/ptrace.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/sve_context.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/irqchip/arm-gic-v3-prio.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/stacktrace/frame.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched.h \
    $(wildcard include/config/VIRT_CPU_ACCOUNTING_NATIVE) \
    $(wildcard include/config/SCHED_INFO) \
    $(wildcard include/config/SCHEDSTATS) \
    $(wildcard include/config/SCHED_CORE) \
    $(wildcard include/config/FAIR_GROUP_SCHED) \
    $(wildcard include/config/RT_GROUP_SCHED) \
    $(wildcard include/config/RT_MUTEXES) \
    $(wildcard include/config/UCLAMP_TASK) \
    $(wildcard include/config/UCLAMP_BUCKETS_COUNT) \
    $(wildcard include/config/KMAP_LOCAL) \
    $(wildcard include/config/SCHED_CLASS_EXT) \
    $(wildcard include/config/CGROUP_SCHED) \
    $(wildcard include/config/CFS_BANDWIDTH) \
    $(wildcard include/config/BLK_DEV_IO_TRACE) \
    $(wildcard include/config/PREEMPT_RCU) \
    $(wildcard include/config/TASKS_RCU) \
    $(wildcard include/config/TASKS_TRACE_RCU) \
    $(wildcard include/config/TRIVIAL_PREEMPT_RCU) \
    $(wildcard include/config/MEMCG_V1) \
    $(wildcard include/config/LRU_GEN) \
    $(wildcard include/config/COMPAT_BRK) \
    $(wildcard include/config/CGROUPS) \
    $(wildcard include/config/BLK_CGROUP) \
    $(wildcard include/config/PSI) \
    $(wildcard include/config/PAGE_OWNER) \
    $(wildcard include/config/EVENTFD) \
    $(wildcard include/config/ARCH_HAS_CPU_PASID) \
    $(wildcard include/config/X86_BUS_LOCK_DETECT) \
    $(wildcard include/config/TASK_DELAY_ACCT) \
    $(wildcard include/config/STACKPROTECTOR) \
    $(wildcard include/config/ARCH_HAS_SCALED_CPUTIME) \
    $(wildcard include/config/VIRT_CPU_ACCOUNTING_GEN) \
    $(wildcard include/config/NO_HZ_FULL) \
    $(wildcard include/config/POSIX_CPUTIMERS) \
    $(wildcard include/config/POSIX_CPU_TIMERS_TASK_WORK) \
    $(wildcard include/config/KEYS) \
    $(wildcard include/config/SYSVIPC) \
    $(wildcard include/config/DETECT_HUNG_TASK) \
    $(wildcard include/config/IO_URING) \
    $(wildcard include/config/AUDIT) \
    $(wildcard include/config/AUDITSYSCALL) \
    $(wildcard include/config/DETECT_HUNG_TASK_BLOCKER) \
    $(wildcard include/config/UBSAN) \
    $(wildcard include/config/UBSAN_TRAP) \
    $(wildcard include/config/COMPACTION) \
    $(wildcard include/config/TASK_XACCT) \
    $(wildcard include/config/CPUSETS) \
    $(wildcard include/config/X86_CPU_RESCTRL) \
    $(wildcard include/config/PERF_EVENTS) \
    $(wildcard include/config/NUMA_BALANCING) \
    $(wildcard include/config/SCHED_CACHE) \
    $(wildcard include/config/ARCH_HAS_LAZY_MMU_MODE) \
    $(wildcard include/config/FAULT_INJECTION) \
    $(wildcard include/config/LATENCYTOP) \
    $(wildcard include/config/FUNCTION_GRAPH_TRACER) \
    $(wildcard include/config/MEMCG) \
    $(wildcard include/config/UPROBES) \
    $(wildcard include/config/BCACHE) \
    $(wildcard include/config/VMAP_STACK) \
    $(wildcard include/config/SECURITY) \
    $(wildcard include/config/BPF_SYSCALL) \
    $(wildcard include/config/KSTACK_ERASE) \
    $(wildcard include/config/KSTACK_ERASE_METRICS) \
    $(wildcard include/config/X86_MCE) \
    $(wildcard include/config/KRETPROBES) \
    $(wildcard include/config/RETHOOK) \
    $(wildcard include/config/ARCH_HAS_PARANOID_L1D_FLUSH) \
    $(wildcard include/config/RV) \
    $(wildcard include/config/RV_PER_TASK_MONITORS) \
    $(wildcard include/config/USER_EVENTS) \
    $(wildcard include/config/UNWIND_USER) \
    $(wildcard include/config/SCHED_PROXY_EXEC) \
    $(wildcard include/config/SCHED_MM_CID) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/sched.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/processor.h \
    $(wildcard include/config/KUSER_HELPERS) \
    $(wildcard include/config/ARM64_FORCE_52BIT) \
    $(wildcard include/config/HAVE_HW_BREAKPOINT) \
    $(wildcard include/config/ARM64_TAGGED_ADDR_ABI) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/processor.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/vdso/processor.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/hw_breakpoint.h \
    $(wildcard include/config/CPU_PM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/virt.h \
    $(wildcard include/config/KVM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/kasan.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/mte-kasan.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/pointer_auth.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/prctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/spectre.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/fpsimd.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/sigcontext.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/futex_types.h \
    $(wildcard include/config/FUTEX) \
    $(wildcard include/config/FUTEX_PRIVATE_HASH) \
    $(wildcard include/config/FUTEX_ROBUST_UNLOCK) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mutex_types.h \
    $(wildcard include/config/MUTEX_SPIN_ON_OWNER) \
    $(wildcard include/config/DEBUG_MUTEXES) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/osq_lock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/spinlock_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rwlock_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/pid_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sem_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/shm.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/page.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/personality.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/personality.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/getorder.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/shmparam.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/shmparam.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kmsan_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/plist_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/hrtimer_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timerqueue_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rbtree_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timer_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/seccomp_types.h \
    $(wildcard include/config/SECCOMP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/refcount_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/resource.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/resource.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/resource.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/resource.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/resource.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/latencytop.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/prio.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/signal_types.h \
    $(wildcard include/config/OLD_SIGACTION) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/signal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/signal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/signal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/signal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/signal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/signal-defs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/uapi/asm/siginfo.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/siginfo.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/spinlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/interrupt_rc.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/debug_locks.h \
    $(wildcard include/config/DEBUG_LOCKING_API_SELFTESTS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/processor.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bottom_half.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/lockdep.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/mmiowb.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/mmiowb.h \
    $(wildcard include/config/MMIOWB) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/spinlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/qspinlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/qspinlock.h \
    $(wildcard include/config/QUEUED_SPINLOCKS_TRACE_CONTENDED_RELEASE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/tracepoint-defs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/qrwlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/qrwlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rwlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/spinlock_api_smp.h \
    $(wildcard include/config/INLINE_SPIN_LOCK) \
    $(wildcard include/config/INLINE_SPIN_LOCK_BH) \
    $(wildcard include/config/INLINE_SPIN_LOCK_IRQ) \
    $(wildcard include/config/INLINE_SPIN_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_SPIN_TRYLOCK) \
    $(wildcard include/config/INLINE_SPIN_TRYLOCK_BH) \
    $(wildcard include/config/UNINLINE_SPIN_UNLOCK) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_BH) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_IRQRESTORE) \
    $(wildcard include/config/GENERIC_LOCKBREAK) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rwlock_api_smp.h \
    $(wildcard include/config/INLINE_READ_LOCK) \
    $(wildcard include/config/INLINE_WRITE_LOCK) \
    $(wildcard include/config/INLINE_READ_LOCK_BH) \
    $(wildcard include/config/INLINE_WRITE_LOCK_BH) \
    $(wildcard include/config/INLINE_READ_LOCK_IRQ) \
    $(wildcard include/config/INLINE_WRITE_LOCK_IRQ) \
    $(wildcard include/config/INLINE_READ_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_WRITE_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_READ_TRYLOCK) \
    $(wildcard include/config/INLINE_WRITE_TRYLOCK) \
    $(wildcard include/config/INLINE_READ_UNLOCK) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK) \
    $(wildcard include/config/INLINE_READ_UNLOCK_BH) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_BH) \
    $(wildcard include/config/INLINE_READ_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_READ_UNLOCK_IRQRESTORE) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_IRQRESTORE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/syscall_user_dispatch_types.h \
    $(wildcard include/config/SYSCALL_USER_DISPATCH) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mm_types_task.h \
    $(wildcard include/config/ARCH_WANT_BATCHED_UNMAP_TLB_FLUSH) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/tlbbatch.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/netdevice_xmit.h \
    $(wildcard include/config/NET_ACT_MIRRED) \
    $(wildcard include/config/NET_EGRESS) \
    $(wildcard include/config/NETFILTER) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/task_io_accounting.h \
    $(wildcard include/config/TASK_IO_ACCOUNTING) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/posix-timers_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rseq_types.h \
    $(wildcard include/config/RSEQ) \
    $(wildcard include/config/RSEQ_SLICE_EXTENSION) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/irq_work_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/workqueue_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/seqlock_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kcsan.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rv.h \
    $(wildcard include/config/RV_LTL_MONITOR) \
    $(wildcard include/config/RV_HA_MONITOR) \
    $(wildcard include/config/RV_REACTORS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/uidgid_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/unwind_deferred_types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/kmap_size.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/kmap_size.h \
    $(wildcard include/config/DEBUG_KMAP_LOCAL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/include/generated/rq-offsets.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/ext.h \
    $(wildcard include/config/EXT_SUB_SCHED) \
    $(wildcard include/config/EXT_GROUP_SCHED) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/clocksource/arm_arch_timer.h \
    $(wildcard include/config/ARM_ARCH_TIMER) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timecounter.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/timex.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/time32.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/time.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/compat.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/compat.h \
    $(wildcard include/config/COMPAT_FOR_U64_ALIGNMENT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/task_stack.h \
    $(wildcard include/config/STACK_GROWSUP) \
    $(wildcard include/config/DEBUG_STACK_USAGE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/magic.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/refcount.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kasan.h \
    $(wildcard include/config/KASAN_STACK) \
    $(wildcard include/config/KASAN_VMALLOC) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/stat.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/uidgid.h \
    $(wildcard include/config/MULTIUSER) \
    $(wildcard include/config/USER_NS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/highuid.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/buildid.h \
    $(wildcard include/config/VMCORE_INFO) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kmod.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/elf.h \
    $(wildcard include/config/ARCH_HAVE_EXTRA_ELF_NOTES) \
    $(wildcard include/config/ARCH_USE_GNU_PROPERTY) \
    $(wildcard include/config/ARCH_HAVE_ELF_PROT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/elf.h \
    $(wildcard include/config/COMPAT_VDSO) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/user.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/user.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/elf.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/elf-em.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fs.h \
    $(wildcard include/config/FANOTIFY_ACCESS_PERMISSIONS) \
    $(wildcard include/config/FS_POSIX_ACL) \
    $(wildcard include/config/CGROUP_WRITEBACK) \
    $(wildcard include/config/IMA) \
    $(wildcard include/config/FILE_LOCKING) \
    $(wildcard include/config/FSNOTIFY) \
    $(wildcard include/config/EPOLL) \
    $(wildcard include/config/FS_DAX) \
    $(wildcard include/config/SWAP) \
    $(wildcard include/config/BLOCK) \
    $(wildcard include/config/UNICODE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fs/super.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fs/super_types.h \
    $(wildcard include/config/QUOTA) \
    $(wildcard include/config/FS_ENCRYPTION) \
    $(wildcard include/config/FS_VERITY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fs_dirent.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/errseq.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/list_lru.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/shrinker.h \
    $(wildcard include/config/SHRINKER_DEBUG) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/completion.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/swait.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/wait.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/xarray.h \
    $(wildcard include/config/XARRAY_MULTI) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/gfp.h \
    $(wildcard include/config/ZONE_DMA) \
    $(wildcard include/config/ZONE_DMA32) \
    $(wildcard include/config/ZONE_DEVICE) \
    $(wildcard include/config/CONTIG_ALLOC) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mmzone.h \
    $(wildcard include/config/ARCH_FORCE_MAX_ORDER) \
    $(wildcard include/config/PAGE_BLOCK_MAX_ORDER) \
    $(wildcard include/config/HAVE_GIGANTIC_FOLIOS) \
    $(wildcard include/config/HUGETLB_PAGE) \
    $(wildcard include/config/CMA) \
    $(wildcard include/config/MEMORY_ISOLATION) \
    $(wildcard include/config/ZSMALLOC) \
    $(wildcard include/config/UNACCEPTED_MEMORY) \
    $(wildcard include/config/IOMMU_SUPPORT) \
    $(wildcard include/config/TRANSPARENT_HUGEPAGE) \
    $(wildcard include/config/LRU_GEN_STATS) \
    $(wildcard include/config/LRU_GEN_WALKS_MMU) \
    $(wildcard include/config/VMEMMAP_OPTIMIZATION) \
    $(wildcard include/config/MEMORY_FAILURE) \
    $(wildcard include/config/PAGE_EXTENSION) \
    $(wildcard include/config/DEFERRED_STRUCT_PAGE_INIT) \
    $(wildcard include/config/HAVE_MEMORYLESS_NODES) \
    $(wildcard include/config/SPARSEMEM_EXTREME) \
    $(wildcard include/config/HAVE_ARCH_PFN_VALID) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/list_nulls.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/seqlock.h \
    $(wildcard include/config/CC_IS_GCC) \
    $(wildcard include/config/GCC_VERSION) \
    $(wildcard include/config/UBSAN_ALIGNMENT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mutex.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/pageblock-flags.h \
    $(wildcard include/config/HUGETLB_PAGE_SIZE_VARIABLE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/page-flags-layout.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/include/generated/bounds.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mm_types.h \
    $(wildcard include/config/HAVE_ALIGNED_STRUCT_PAGE) \
    $(wildcard include/config/SLAB_OBJ_EXT) \
    $(wildcard include/config/HUGETLB_PMD_PAGE_TABLE_SHARING) \
    $(wildcard include/config/SLAB_FREELIST_HARDENED) \
    $(wildcard include/config/USERFAULTFD) \
    $(wildcard include/config/ANON_VMA_NAME) \
    $(wildcard include/config/HAVE_ARCH_COMPAT_MMAP_BASES) \
    $(wildcard include/config/MEMBARRIER) \
    $(wildcard include/config/ARCH_HAS_ELF_CORE_EFLAGS) \
    $(wildcard include/config/AIO) \
    $(wildcard include/config/MMU_NOTIFIER) \
    $(wildcard include/config/SPLIT_PMD_PTLOCKS) \
    $(wildcard include/config/IOMMU_MM_DATA) \
    $(wildcard include/config/KSM) \
    $(wildcard include/config/MM_ID) \
    $(wildcard include/config/CORE_DUMP_DEFAULT_ELF_HEADERS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/auxvec.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/auxvec.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/auxvec.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kref.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rbtree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcupdate.h \
    $(wildcard include/config/TINY_RCU) \
    $(wildcard include/config/RCU_STRICT_GRACE_PERIOD) \
    $(wildcard include/config/RCU_LAZY) \
    $(wildcard include/config/RCU_STALL_COMMON) \
    $(wildcard include/config/VIRT_XFER_TO_GUEST_WORK) \
    $(wildcard include/config/RCU_NOCB_CPU) \
    $(wildcard include/config/TASKS_RCU_GENERIC) \
    $(wildcard include/config/TASKS_RUDE_RCU) \
    $(wildcard include/config/TREE_RCU) \
    $(wildcard include/config/DEBUG_OBJECTS_RCU_HEAD) \
    $(wildcard include/config/PROVE_RCU) \
    $(wildcard include/config/ARCH_WEAK_RELEASE_ACQUIRE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/context_tracking_irq.h \
    $(wildcard include/config/CONTEXT_TRACKING_IDLE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcutree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/maple_tree.h \
    $(wildcard include/config/DEBUG_MAPLE_TREE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rwsem.h \
    $(wildcard include/config/RWSEM_SPIN_ON_OWNER) \
    $(wildcard include/config/DEBUG_RWSEMS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/uprobes.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timer.h \
    $(wildcard include/config/DEBUG_OBJECTS_TIMERS) \
    $(wildcard include/config/NO_HZ_COMMON) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/ktime.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/jiffies.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/jiffies.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/include/generated/timeconst.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/vdso/ktime.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timekeeping.h \
    $(wildcard include/config/POSIX_AUX_CLOCKS) \
    $(wildcard include/config/GENERIC_CMOS_UPDATE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/clocksource_ids.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/debugobjects.h \
    $(wildcard include/config/DEBUG_OBJECTS) \
    $(wildcard include/config/DEBUG_OBJECTS_FREE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/uprobes.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/debug-monitors.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/esr.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/probes.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/workqueue.h \
    $(wildcard include/config/DEBUG_OBJECTS_WORK) \
    $(wildcard include/config/FREEZER) \
    $(wildcard include/config/WQ_WATCHDOG) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/percpu_counter.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/mmu.h \
    $(wildcard include/config/ARM64_E0PD) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/page-flags.h \
    $(wildcard include/config/PAGE_IDLE_FLAG) \
    $(wildcard include/config/ARCH_USES_PG_ARCH_2) \
    $(wildcard include/config/ARCH_USES_PG_ARCH_3) \
    $(wildcard include/config/MIGRATION) \
    $(wildcard include/config/DEBUG_KMAP_LOCAL_FORCE_MAP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/local_lock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/local_lock_internal.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/zswap.h \
    $(wildcard include/config/ZSWAP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/memory_hotplug.h \
    $(wildcard include/config/ARCH_HAS_ADD_PAGES) \
    $(wildcard include/config/MEMORY_HOTREMOVE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/notifier.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/srcu.h \
    $(wildcard include/config/TINY_SRCU) \
    $(wildcard include/config/NEED_SRCU_NMI_SAFE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rculist.h \
    $(wildcard include/config/PROVE_RCU_LIST) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcu_segcblist.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/srcutree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcu_node_tree.h \
    $(wildcard include/config/RCU_FANOUT) \
    $(wildcard include/config/RCU_FANOUT_LEAF) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/mmzone.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/mmzone.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/topology.h \
    $(wildcard include/config/USE_PERCPU_NUMA_NODE_ID) \
    $(wildcard include/config/SCHED_SMT) \
    $(wildcard include/config/GENERIC_ARCH_TOPOLOGY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/arch_topology.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/topology.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/numa.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/numa.h \
    $(wildcard include/config/NUMA_EMU) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/topology.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/mm.h \
    $(wildcard include/config/MMU_LAZY_TLB_REFCOUNT) \
    $(wildcard include/config/ARCH_HAS_MEMBARRIER_CALLBACKS) \
    $(wildcard include/config/ARCH_HAS_SYNC_CORE_BEFORE_USERMODE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sync_core.h \
    $(wildcard include/config/ARCH_HAS_PREPARE_SYNC_CORE_CMD) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/coredump.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/list_bl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/bit_spinlock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/percpu-rwsem.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcuwait.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/signal.h \
    $(wildcard include/config/SCHED_AUTOGROUP) \
    $(wildcard include/config/BSD_PROCESS_ACCT) \
    $(wildcard include/config/TASKSTATS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/signal.h \
    $(wildcard include/config/DYNAMIC_SIGFRAME) \
    $(wildcard include/config/PROC_FS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/jobctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/task.h \
    $(wildcard include/config/HAVE_EXIT_THREAD) \
    $(wildcard include/config/ARCH_WANTS_DYNAMIC_TASK_STRUCT) \
    $(wildcard include/config/HAVE_ARCH_THREAD_STRUCT_WHITELIST) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/uaccess.h \
    $(wildcard include/config/ARCH_HAS_SUBPAGE_FAULTS) \
    $(wildcard include/config/ARCH_MEMORY_ORDER_TSO) \
    $(wildcard include/config/HARDENED_USERCOPY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fault-inject-usercopy.h \
    $(wildcard include/config/FAULT_INJECTION_USERCOPY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/nospec.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/ucopysize.h \
    $(wildcard include/config/HARDENED_USERCOPY_DEFAULT_ON) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/uaccess.h \
    $(wildcard include/config/CC_HAS_ASM_GOTO_OUTPUT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/kernel-pgtable.h \
    $(wildcard include/config/RELOCATABLE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/asm-extable.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/mte.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/extable.h \
    $(wildcard include/config/BPF_JIT) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/access_ok.h \
    $(wildcard include/config/ALTERNATE_USER_ADDRESS_SPACE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/cred.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/capability.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/capability.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/key.h \
    $(wildcard include/config/KEY_NOTIFICATIONS) \
    $(wildcard include/config/NET) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sysctl.h \
    $(wildcard include/config/SYSCTL) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/sysctl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/assoc_array.h \
    $(wildcard include/config/ASSOCIATIVE_ARRAY) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/user.h \
    $(wildcard include/config/VFIO_PCI_ZDEV_KVM) \
    $(wildcard include/config/IOMMUFD) \
    $(wildcard include/config/SECRETMEM) \
    $(wildcard include/config/WATCH_QUEUE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/ratelimit.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/pid.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rhashtable-types.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/posix-timers.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/alarmtimer.h \
    $(wildcard include/config/RTC_CLASS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/hrtimer.h \
    $(wildcard include/config/HIGH_RES_TIMERS) \
    $(wildcard include/config/TIME_LOW_RES) \
    $(wildcard include/config/TIMERFD) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/hrtimer_rearm.h \
    $(wildcard include/config/HRTIMER_REARM_DEFERRED) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/timerqueue.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcuref.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rcu_sync.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/quota.h \
    $(wildcard include/config/QUOTA_NETLINK_INTERFACE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/dqblk_xfs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/dqblk_v1.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/dqblk_v2.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/dqblk_qtree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/projid.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/quota.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/unicode.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/dcache.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rculist_bl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/lockref.h \
    $(wildcard include/config/ARCH_USE_CMPXCHG_LOCKREF) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/stringhash.h \
    $(wildcard include/config/DCACHE_WORD_ACCESS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/hash.h \
    $(wildcard include/config/HAVE_ARCH_HASH) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/vfsdebug.h \
    $(wildcard include/config/DEBUG_VFS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/wait_bit.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kdev_t.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/kdev_t.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/path.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/radix-tree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/semaphore.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fcntl.h \
    $(wildcard include/config/ARCH_32BIT_OFF_T) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/fcntl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/uapi/asm/fcntl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/asm-generic/fcntl.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/openat2.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/migrate_mode.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/delayed_call.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/ioprio.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sched/rt.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/iocontext.h \
    $(wildcard include/config/BLK_ICQ) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/ioprio.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mount.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mnt_idmapping.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/slab.h \
    $(wildcard include/config/FAILSLAB) \
    $(wildcard include/config/KFENCE) \
    $(wildcard include/config/SLUB_TINY) \
    $(wildcard include/config/SLUB_DEBUG) \
    $(wildcard include/config/KMALLOC_PARTITION_RANDOM) \
    $(wildcard include/config/KMALLOC_PARTITION_TYPED) \
    $(wildcard include/config/SLAB_BUCKETS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/percpu-refcount.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rw_hint.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/file_ref.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/uapi/linux/fs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kobject.h \
    $(wildcard include/config/UEVENT_HELPER) \
    $(wildcard include/config/DEBUG_KOBJECT_RELEASE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/sysfs.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kernfs.h \
    $(wildcard include/config/KERNFS) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/idr.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/kobject_ns.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/moduleparam.h \
    $(wildcard include/config/ALPHA) \
    $(wildcard include/config/PPC64) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/rbtree_latch.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/module.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/module.h \
    $(wildcard include/config/HAVE_MOD_ARCH_SPECIFIC) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/io.h \
    $(wildcard include/config/HAS_IOPORT_MAP) \
    $(wildcard include/config/PCI) \
    $(wildcard include/config/STRICT_DEVMEM) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/io.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/pgtable.h \
    $(wildcard include/config/HIGHPTE) \
    $(wildcard include/config/ARCH_HAS_NONLEAF_PMD_YOUNG) \
    $(wildcard include/config/ARCH_HAS_HW_PTE_YOUNG) \
    $(wildcard include/config/GUP_GET_PXX_LOW_HIGH) \
    $(wildcard include/config/ARCH_WANT_PMD_MKWRITE) \
    $(wildcard include/config/HAVE_ARCH_TRANSPARENT_HUGEPAGE_PUD) \
    $(wildcard include/config/MEM_SOFT_DIRTY) \
    $(wildcard include/config/HAVE_ARCH_SOFT_DIRTY) \
    $(wildcard include/config/ARCH_HAS_PMD_SOFTLEAVES) \
    $(wildcard include/config/ARCH_HAS_PTE_PROTNONE) \
    $(wildcard include/config/HAVE_ARCH_HUGE_VMAP) \
    $(wildcard include/config/X86_ESPFIX64) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/pgtable.h \
    $(wildcard include/config/ARCH_SUPPORTS_PMD_PFNMAP) \
    $(wildcard include/config/PAGE_TABLE_CHECK) \
    $(wildcard include/config/ARM64_CONTPTE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/proc-fns.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/tlbflush.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mmu_notifier.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/mmap_lock.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/interval_tree.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/fixmap.h \
    $(wildcard include/config/ACPI_APEI_GHES) \
    $(wildcard include/config/ARM_SDE_INTERFACE) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/fixmap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/arch/arm64/include/asm/por.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/page_table_check.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/pgtable_uffd.h \
    $(wildcard include/config/PTE_MARKER_UFFD_WP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/obj/arch/arm64/include/generated/asm/early_ioremap.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/early_ioremap.h \
    $(wildcard include/config/GENERIC_EARLY_IOREMAP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/io.h \
    $(wildcard include/config/GENERIC_IOMAP) \
    $(wildcard include/config/TRACE_MMIO_ACCESS) \
    $(wildcard include/config/HAS_IOPORT) \
    $(wildcard include/config/GENERIC_IOREMAP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/asm-generic/pci_iomap.h \
    $(wildcard include/config/NO_GENERIC_PCI_IOPORT_MAP) \
    $(wildcard include/config/GENERIC_PCI_IOMAP) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/logic_pio.h \
    $(wildcard include/config/INDIRECT_PIO) \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fwnode.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/namei.h \
  /home/xuqianhui/y700-elden/device/out/kernel-r99/wt/include/linux/fs_struct.h \

pstore_probe.o: $(deps_pstore_probe.o)

$(deps_pstore_probe.o):
