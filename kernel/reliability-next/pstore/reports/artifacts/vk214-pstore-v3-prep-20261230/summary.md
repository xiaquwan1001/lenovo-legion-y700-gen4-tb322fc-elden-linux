# vk214 pstore/ram v3 准备资产与 QEMU 验证（2026-12-30，UTC+8）

## 身份

- 源树：`kernel/cache/trees/active/pstore-v3-20261230` = `8e6c3adc3a617e5bc13163945af4cbece30ee0f3` + `0001-local-hardening-v3.patch`，本地提交 `38d060ca77529cafec597c5858bb937b4a774b27`，工作区 clean
- 配置：`kernel/build/patches/config-pstore-blk-20261214`（`.config` sha `829f51e4c260284f7eb5a29b066d137c436156d2ac74b95a910144f9dc751773`）
- UTS：`7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752`
- 内核：`Image.gz` `fb41c568ac9892b7b7bbb93269c3f25803d4efb54df8e88a5707fc6ef885838f`；解压 `Image` `d90222aee1e9474df633e04f3bd65a08f69d0f6e1b09b28253c509013795ccc4`
- 模块：1519 个 `.ko`，bundle `device/out/vk214-bundle/modules-7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752.tar.gz`（sha `fd0964f6...`）
- 正式 boot 镜像：`device/out/boot-elden-vk214.img` 86 671 360 B，sha `76168b18d39b34eae3a8bfcbf255c971ecbe0059c0665b43fba410d1a6e4cf70`；装生产 DTB（`/boot/elden.dtb`，sha `0a4452acfc4e7546f6c1d82d52054a6a68ecee5f742c342af698a46ba2fff53d`）
- DTB 测试件：
  - `device/out/vk214-pstore-v3/test-elden-overlap.dtb` sha `fe6296ab...`：ramoops 从 `c2000000/4M disabled` 改为 `b3000000/80M` + record 1M + console 32M + pmsg 16M，删除 status
  - `device/out/vk214-pstore-v3/test-elden-nonoverlap.dtb` sha `d975acb6...`：仅删除 `ramoops@c2000000` 的 `status=disabled`，保留 `c2000000/4M` 原几何
- 测试 boot 镜像（均 86 671 360 B）：
  - `boot-vk214-test-overlap.img` sha `185e37ad...`
  - `boot-vk214-test-nonoverlap.img` sha `84916e66...`
- 完整 O_DIRECT 清单：[odirect-assets.tsv](odirect-assets.tsv)

## QEMU（生产配置候选）

| 用例 | 结果 |
|---|---|
| UEFI/GRUB full-chain | `qemu-full-chain-smoke.sh --keep` 4/4 PASS，串口 `full-chain-serial.log` |
| 重叠 guard | `refusal=2 registered=0 Run/init=2 unpack-failed=0 panic/oops=0` PASS，`qemu-overlap/serial.log` |
| 基线 expect-fail | 基线同 7.4.0 生产配置构建：`unpack-failed=16 panic/oops=42` PASS，`qemu-base-overlap/serial.log` |
| bootconfig 尾部 guard | 页对齐 gzip + 40-byte bootconfig：`refusal=2 registered=0 Run/init=2 unpack-failed=0` PASS，`qemu-bootconfig-tail/serial.log` |
| 非重叠 | `refusal=0 registered=1 Run/init=2 unpack-failed=0 panic/oops=0` PASS，`qemu-nonoverlap/serial.log` |

## 打包门

`assert-kernel-sane.sh` 原先只认 B5 DSI 符号，对 pristine 上游树误判死内核；本批改为与 `build-kernel.sh` 同口径（B5 或上游 DSI 锚点），修后 `KDIR=树 bash kernel/build/scripts/assert-kernel-sane.sh Image.gz` PASS（ABI 27 项一致 / config 锚点 / System.map / UTS 对齐）。

真机零写盘结果见 [vk214 报告](../../vk214-pstore-v3-20261230.md)与[三臂取证](../../../../../general/reports/artifacts/vk214-ondevice-20261230/summary.md)。
