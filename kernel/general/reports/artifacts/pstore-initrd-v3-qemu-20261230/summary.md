# pstore initrd v3 QEMU 对照（2026-12-30，host UTC+8）

- 候选树：`/tmp/pstore-initrd-v3-work` @ `8e6c3adc3a617e5bc13163945af4cbece30ee0f3` + `0001-local-hardening-v3.patch`
- 基线树：`/tmp/pstore-initrd-v3-base` @ `8e6c3adc3a617e5bc13163945af4cbece30ee0f3`
- 配置来源：`kernel/cache/src/Y700-elden-linux/linux/.config`，sha256 `1c6a231350a69a924366a6e8f263576b4a53f24852d6c32320a828693a02cb41`
- 候选 Image sha256：`81a2e22dcfaec9804f73b183ec694a44af3ece3fc8f4e6146db28177c5fd55b3`
- 基线 Image sha256：`c5e8f1505b3a60b666ff285c3b316f4d753895e68a4f618f8eeb0d256e27eace`
- 构建命令（均在 `kernel/build/scripts/build-kernel.sh` 下，`Image` 目标，symbol guard PASS）：
  - `KDIR=/tmp/pstore-initrd-v3-work JOBS=4 BUILD_SLOT_OWNER=pstore-initrd-v3 kernel/build/scripts/build-kernel.sh Image`
  - `KDIR=/tmp/pstore-initrd-v3-base JOBS=8 BUILD_SLOT_OWNER=pstore-initrd-v3-base kernel/build/scripts/build-kernel.sh Image`

## 逐发结果

| 用例 | Image | DTB | initrd | 判据 |
|---|---|---|---|---|
| overlap-root | 候选 | root `ramoops@0x4ff00000` | `device/out/initramfs-slim.cpio.gz` | `refusal=2 registered=0 Run/init=2 unpack-failed=0 panic/oops=0` PASS |
| base-overlap-root | 基线 | 同上 | 同上 | `refusal=0 registered=0 Run/init=0 unpack-failed=30 panic/oops=90` PASS(expect-fail) |
| overlap-reserved-nomap | 候选 | `/reserved-memory/ramoops@0x4ff00000 no-map` | 同上 | `refusal=1 registered=0 Run/init=2 unpack-failed=0 panic/oops=0` PASS |
| nonoverlap-reserved-nomap | 候选 | `/reserved-memory/ramoops@0x4fc00000 no-map` | 同上 | `refusal=0 registered=1 Run/init=2 unpack-failed=0 panic/oops=0` PASS |
| boundary-page | 候选 | root `ramoops@0x50104b00` | 同上 | 原始区间晚于 initrd byte end `0x50104a83` 但共页；日志拒绝 `0x50104000-0x50304fff` vs initrd pages `...-0x50104fff`，`Run/init=2` PASS |
| bootconfig-tail | 候选 | root `ramoops@0x50105000` | 页对齐 gzip + 40-byte bootconfig | 拒绝 `0x50105000-0x50304fff` vs initrd pages `0x50000000-0x50105fff`，`Run/init=2` PASS |
| base-bootconfig-tail | 基线 | 同上 | 同上 | `registered=2 Run/init=2`（基线接受 bootconfig 尾后的页面） |
| retain-initrd | 候选 | root `ramoops@0x4ff00000`，cmdline `retain_initrd` | `device/out/initramfs-slim.cpio.gz` | `refusal=2 registered=0 Run/init=2 unpack-failed=0 panic/oops=0` PASS |
| full-chain smoke | 候选 | GRUB → EFI-stub → `Image` | `device/out/initramfs-slim.cpio.gz` | 4/4 PASS（J1 Linux version / J2 EFI v2 / J3 Run /init / J4 fbcon） |

脚本：`kernel/general/scripts/pstore-ram-initrd-v3/qemu-ab.sh`。原始 QEMU 日志在各子目录；`full-chain-smoke-summary.txt`、`full-chain-smoke-serial.log` 为 UEFI/GRUB 全链日志。生成的一次性 `*.dtb` 已删除，只保留文本 `.dts` 与日志。

## 边界

- 以上全是 QEMU/TGC 主机对照，**未上机**；未写设备分区、未发送任何邮件。
- `bootconfig-tail` 使用当前配置 `CONFIG_BOOT_CONFIG=n`，内核仍经 `setup_boot_config()` 的 `get_boot_config_from_initrd()` 执行 trim 并设置 `initrd_mem_end`；`CONFIG_BOOT_CONFIG=y` 的完整解析路径未单独构建验证。
- `retain-initrd` 只验证启动早期 ramoops 拒绝；保留 initrd 后在 rootfs 之后首次调用 `initrd_phys_range()` 的模块/探测路径未单独用可加载模块上机验证，只有源码静态依据。
