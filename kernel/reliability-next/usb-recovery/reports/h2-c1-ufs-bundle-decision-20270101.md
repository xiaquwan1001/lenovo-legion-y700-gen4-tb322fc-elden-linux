# H2-C1 A4.2：UFS 变体的两份启动镜像与模块包（2027-01-01）

**离线 7/7 件、1516/1516 条清单、9/9 组测试，同 Image 和 ramdisk 的 QEMU 启动 4/4；新增真机对照 0/2，未部署。** 两份 v2 镜像均为 87,453,696 B，只在 `[301,333)` 多出一个空格和 `plymouth.ignore-serial-consoles`。只认可这个字节差异，不放行设备操作。两份镜像均未通过日用静态检查，且见证变体会跳过部分存储关机流程。按[夜间边界](../../../../device/reports/unattended-device-decision-20261231.md)不得无人值守上机。[原核 F0 两轮需人工恢复](../../../usb/reports/dwc3-v19-h2-c1-a1-causal-plan-20261230.md)，H2-C1 根因未证实。

## 哪些输入相同

- [冻结清单](artifacts/h2-c1-a42-20270101/bundle.sha256) SHA-256 `fb2d80637de9f655dd8098d8d95bc4aa3e31957b34ff1d36cdb793147407a331`。先用[检查器](../../../usb/scripts/h2_ufs_bundle.py)内的独立摘要验证包内清单，再读各件，不能由新包或用户参数指定预期值。本地包、原始 Image 和临时 C1 不入库。
- C0 `42f0bc4ab3ff40a19af8a48258258d2e4286c65ab6c2c4aaf47f3818cb378424`；C1 `2b47867338b428d51c099ac25048e8ba3d49c0b32abdad16b3fb827bb871bb3b`。先独立计算 C0 自偏移 301 替换 32 个 NUL 的摘要，再用[参数工具](../../../../device/scripts/boot-img-cmdline.py)生成临时件，核对整个 `[64,576)` 与窗外全部字节，含 id、extra_cmdline、页填充、末尾；未用文件名或候选自报摘要。旧工具在这件上结果相同，但其他 v2 可悄悄改版本和截尾，见 [#957](../../../../device/pitfalls/sessions/957-boot-v2-cmdline.md)。这不是 ABL 追加平台参数后的有效 cmdline。
- 从同一份已核验字节调用 [v2 解析器](../../../../device/scripts/mkbootimg.py)；kernel / ramdisk / DTB 分别 22,693,871 / 64,595,425 / 153,725 B，与 readback 全等。gzip 解出的 94,163,456 B 与独立 Image 逐字节一致，SHA-256 `2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525`。内嵌 IKCONFIG 与构建目录配置同为 `02f6e3f2010e6ac8d993e3e22a41e60cfb4d5875f075497f9d5bc0c68a158808`。除[旧单口门](../../../usb/scripts/hs-mux-h2-lab-gate.sh)的四个 lab/lockdep 项外，逐一查 ATH12K、POWER_SEQUENCING_QCOM_WCN、PCI_PWRCTRL_PWRSEQ、FUNCTION_TRACER 均 `=y`。不证明服务已隔离、链路可用或 `debug_locks=1`。
- 模块包 1527 个文件、462 个目录；不解包、不加载。逐项核对 1513 个 `.ko`、`modules.order`、`modules.builtin`、`modules.builtin.modinfo`。另有 **11 个 depmod 文件**只受整包摘要约束，不虚报为逐项清单覆盖；检查文件集合和 `modules.dep` 文本，1513 行对应 1513 个模块，1346 条依赖都指向包内模块，不证明二进制索引可用。`h2_blk_late.ko` 单列，不混进 1513。1514 件都是 AArch64 ELF64 可重定位文件，内嵌 `vermagic=7.4.0-rc7-h2-c1-ufs1+ SMP preempt mod_unload aarch64`；另在本机 stage 对同一清单 `sha256sum -c` 后用 `modinfo -F vermagic` 交叉复核。没有据此推断已在机加载或 ABI 一定兼容。

## 启动与反例

一次[全链](../../../../device/scripts/qemu-full-chain-smoke.sh)用上述原始 Image 和实际 ramdisk，前后摘要一致，15 s 返回 4/4。串口摘录（双控制台重复行合并；临时 ESP 和完整日志未保留，原日志 SHA-256 `53736ef82166da74f7c62bfd89988536c3aafb4500103a9b40098eb707b7c8e6`）：

```text
[    0.000000][    T0] Linux version 7.4.0-rc7-h2-c1-ufs1+ ...
[    0.000000][    T0] efi: EFI v2.7 by Ubuntu distribution of EDK II
[    1.833728][    T1] Console: switching to colour frame buffer device 100x37
[    4.186607][    T1] Run /init as init process
```

**不是两次启动。** QEMU virt 用 GRUB 自己的串口参数和虚拟板，不经过 ABL、不加载 elden DTB、不带上述参数差异、不加载块见证，也不验证关机、复位和持久性。不能计为 C0/C1 真机对照。

[日用检查](../../../build/scripts/check-elden-daily-image.py)分别跑原 H2-C1、UFS C0 和 UFS C1，三次均 rc=1，按行比较相同的 9 项：触屏和 AW88461 非内建，蓝牙、振动和电池电流反相属性缺匹配串，GC08A8、GT9764、S5KJNS 未启用，GPU zap-shader 缺 firmware-name。是日用基线差异，不是本次参数增量导致的，也不等于真机 9 个功能实测失败。

[合成回归](../../../usb/scripts/h2_ufs_bundle_test.py)覆盖清单与包一起换、逐件变化、readback 与载荷不符、窗口内外变异、错误见证、配置缺项、归档重名/别名/链接、模块名册与依赖不闭合、架构与 vermagic 不同。首轮测试有旧解析器未关闭文件的 ResourceWarning，改为先验摘要、再解析同一字节快照，`-Werror` 复跑 9/9。实际拒绝 4/4：C0 冒充 C1、旧核 ignore、旧核 nosplash、旧目录代替 UFS 包。原 A4.1 本地文本检查仍为 VETO，未把本轮候选摘要写进设备编排或旧白名单。

## 复跑（仓根，只在主机上执行）

```sh
set -eu
s=kernel/usb/scripts
python3 -B -Werror "$s/h2_ufs_bundle_test.py"
python3 -B device/scripts/boot-img-cmdline.py --selftest
# 以下需本地构建原件；没有原件不能用其他版本替代。
h=device/out/h2-ufs-late
b=$h/bundle
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
python3 -B device/scripts/boot-img-cmdline.py "$b/boot-h2-ufs1.img" \
  --append plymouth.ignore-serial-consoles -o "$t/c1.img"
python3 -B "$s/h2_ufs_bundle.py" "$t/c1.img"
bash device/scripts/qemu-full-chain-smoke.sh "$h/k/arch/arm64/boot/Image" "$b/readback/ramdisk"
# 预期 rc=1 / 9 static gap(s)；保留负例，不作日用候选。
python3 -B kernel/build/scripts/check-elden-daily-image.py "$t/c1.img"
```

## 保留否决

本轮核对的构建树 `drivers/base/core.c:4920` 在 `h2_defer_ufs_shutdown` 置位后，对 `ufs_device_wlun` 驱动或整个 `virtio` 总线跳过 runtime PM 屏障和关机回调；`kernel/reboot.c:314` 见证写后未补调，直接进入 `machine_restart`。两份源文件 SHA-256 分别为 `15f307e12d8e7399e35dd969194d19609c76ebb5a181131bd1679c8373f7ff3d`、`f51504f96afc1defae6832e3f8e28b5bcd5f34a0ca69c7b8a32118779f4d2339`。相同字节不能消除共同的存储风险。下一步先在主机验证不跳过 shutdown 的取证方案及独立恢复演练；另缺同轮健康 held→release、采样与跟踪、有效 cmdline 和生产读回。不得以此次 QEMU 结果启动 A4.C、A4.F 或 timeout1。
