# GPU 旧账只读审计：local-bins 台账 4 条漂移 + a830 chip-id 5000→5001 清理评估（2026-12-27）

> 依据：`kernel/sensors/reports/route-plan-20261220-hw.md` §0-B / §B.3（4 条旧 divert 台账漂移；`0014/0017` chip id 5000
> 为 26.2.x 时代临时迁就，Mesa ≥26.3 后属可选清理）。本轮 **只读**：设备侧只做只读查询（未写分区/包/内核/mesa），
> 只改仓内台账 `device/versions/local-bins.tsv`（删 4 条已不存在的 divert 行）+ 新建本报告；未外发。

## 0. 结论（数字先行）

- **台账 4 条全部漂移**：设备现态 `dpkg-divert --list` = **0 条 local diversion**、`apt-mark showhold` 只剩
  `iio-sensor-proxy / libssc-bin / libssc2`（无 phoc / stevia / pms / mesa 的 hold），4 个包均为 Debian 官方版本
  （`phoc 0.59.0-1`、`phosh-osk-stevia 0.59.0-1`、`phosh-mobile-settings 0.59.0-1`、`mesa-* 26.3.2-2`）。
  ⇒ `device/versions/local-bins.tsv` 的 4 行（phoc/stevia/pms/libvulkan_freedreno）**已删**（只保留表头/口径注释）。
- **5001 切回：Mesa 侧已无阻碍（已实测）**：设备在役 `libgallium-26.3.2-2.so` 与 `libvulkan_freedreno.so`
  二进制里 **同时**含 `0xffff44050001` 与 `0xffff44050000`（各 1 处）⇒ 内核切回 5001 后 Mesa 仍能认卡。
- **是否立项**：**不需单独立项/单独排设备窗口**；建议并入下一次常规内核重编窗口（如 0019 DTS 重建/上机批）
  顺手撤 `0014`（catalog 5000 + `adreno_is_a830` 5000）两行，验收 = 重编 + 闪 `boot_b` + 冷启读回。
- 当前内核/设备未改：`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），active 槽 `_b`。

## 1. 设备只读读数（2026-12-27，`device/scripts/device-ctl ssh`）

| 项 | 读数 |
|---|---|
| `dpkg-divert --list \| grep -iE 'mesa\|freedreno\|phoc\|phosh\|stevia\|mobile-settings'` | **无输出（NONE）** |
| `dpkg-divert --list \| grep -c 'local diversion'` | **0** |
| `apt-mark showhold` | `iio-sensor-proxy`、`libssc-bin`、`libssc2`（与既有 3 个预期 hold 一致；无 phoc/stevia/pms） |
| `dpkg-query -W` | `libegl-mesa0 26.3.2-2`、`mesa-libgallium 26.3.2-2`、`mesa-vulkan-drivers 26.3.2-2`、`phoc 0.59.0-1`、`phosh 0.59.0-1+b1`、`phosh-mobile-settings 0.59.0-1`、`phosh-osk-stevia 0.59.0-1` |
| `/usr/libexec/phosh` sha256 | `8f6dc44b…bbb6a69e`（= stock，未被 divert/替换） |
| `/usr/bin/phoc` sha256 | `0f2b6bd8…6ec882`（stock 0.59.0-1） |
| 内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；GPU 探针日志 `bound 3d00000.gpu (ops a3xx_ops)`、`gen80000_{sqe,gmu,aqe}.fw` 加载正常 |

## 2. 台账清理（`device/versions/local-bins.tsv`）

删掉 4 条已不存在 divert 的登记行：

| 原行 path | divert | 结论 |
|---|---|---|
| `/usr/bin/phoc` | `elden-phoc-059-override` | 设备无 divert，官方包在役 ⇒ 删 |
| `/usr/bin/phosh-osk-stevia` | `elden-stevia-059-override` | 同上 ⇒ 删 |
| `/usr/bin/phosh-mobile-settings` | `local` | 同上 ⇒ 删 |
| `/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so` | `elden-mesa-turnip-lazyfix` | 同上（Mesa 26.3.2 官方已含 lazyfix）⇒ 删 |

保留表头与口径说明；B6（`43-desktop-baseline.py`）的判定是「设备上的本地 divert 必须在台账登记」，
台账为空不会误红，且不再误导（以前会让人以为设备仍跑 4 个自编件）。清理后 `grep -vc '^#'` = 1 行（仅表头）。

## 3. a830 chip-id 5000→5001 清理评估

### 3.1 现状（仓内补丁 + 设备只读，未重编）

- 内核 7.4 树仍带 7.4 适配补丁（`kernel/display/patches/replay-20261210-74/0013-elden-0014-7.4-a830-chip-id-0x44050000-…patch`）：
  - `a8xx_catalog.c`：`.chip_ids = ADRENO_CHIP_IDS(0x44050000)`（原 5001 被降级，注释写明 "Mesa < 26.3.1 only knows 830v0"）；
  - `adreno_gpu.h`：`adreno_is_a830()` 判 `chip_ids[0] == 0x44050000`。
- 即：**硬件真实 chip id = 0x44050001**，内核 catalog 被改成 5000 是为了 26.2.x 时代 Mesa。

### 3.2 Mesa 侧实测（设备只读二进制扫描）

`python3` 在设备侧对 Mesa 库做 8 字节 LE 常量计数：

| 文件 | `0xffff44050001` | `0xffff44050000` |
|---|---:|---:|
| `libgallium-26.3.2-2.so` | 1 | 1 |
| `libvulkan_freedreno.so` | 1 | 1 |

⇒ 在役 Mesa 26.3.2-2 同时认识 5000 与 5001；内核切回 5001 不会出现 `unsupported GPU id`。

### 3.3 结论与建议

- **不做**独立排期：切回要改 2 行 + 重编内核 + 刷 `boot_b` + 冷启验证，属可选上游对齐清理（当前 5000 与 Mesa 26.3.2
  完全可用，无功能损失）。
- **建议**：并入下一次例行内核重编窗口（例如 0019 DTS/绑定重建任务 `t-20261226-3a67b0` 的重编+上机复验批）顺手撤补丁；
  验收读回：`journalctl -b -k | grep -i adreno` 无 unknown GPU、`EGL`/`Vulkan` renderer 正常（`Adreno (TM) 830`）、
  `journalctl -b | grep -c 'unsupported GPU id'` = 0、`systemctl --failed` = 0、回滚件 vk212 `boot_b` 在位。
- **不单独开 task**（并入 `t-20261226-3a67b0` 的窗口说明即可；若届时不想动则维持 5000，无回归）。

## 4. 边界

- 本轮未重编内核、未刷 `boot_b`、未动设备任何包/文件；设备侧操作全为只读查询。
- 未改 `kernel/display/patches/replay-20261210-74/*`；未改 doctor 脚本（在 `device/out/` 忽略面，不入库）。
- 5001 切回后的实际启动/渲染验证 **未上机、未证实**。
