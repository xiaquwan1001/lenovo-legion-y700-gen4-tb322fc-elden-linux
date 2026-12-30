# vk214 pstore/ram v3 真机零写盘测试（2026-12-30，CST）

设备：`HA2EXB0E`（TB322FC/elden），`fastboot boot` 全程不写 `boot_b`。每发前部署 vk214 模块到 `/lib/modules/7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752`（1519/1519，读回抽样 sha 一致），每发后自动 `reboot` 回生产 `vk212`。

| 臂 | 候选镜像 / DTB | 关键读数 | 恢复后 |
|---|---|---|---|
| 生产 DTB（disabled） | `boot-elden-vk214.img`；`prod-elden.dtb` | UTS 新串；initrd `b4264000-b7ffe5e1`；`Unpacking initramfs...`、`Run /init`；无 ramoops 行；`systemctl --failed=0` | UTS=`g0c176e8fd5eb`；boot_b=`d726…`；grub=`06c2…` |
| 重叠 guard（真实重叠） | `boot-vk214-test-overlap.img`；`test-elden-overlap.dtb` | initrd `b4264000-b7ffe5e1`，ramoops `b3000000-b7ffffff`；`ramoops c2000000.ramoops: refusing ramoops 0xb3000000-0xb7ffffff: it overlaps initrd pages 0xb4264000-0xb7ffefff`；`Unpacking initramfs...` → `Run /init` → SSH；无 `ramoops: using`/注册；pstore_blk 可注册 | 同上，boot_b 未变 |
| 非重叠（原几何启用） | `boot-vk214-test-nonoverlap.img`；`test-elden-nonoverlap.dtb` | ramoops `c2000000/4M`；`ramoops: using 0x400000@0xc2000000`、`printk: legacy console [ramoops-1] enabled`、`Registered ramoops`；initrd `Unpacking initramfs...` → `Run /init` → SSH；后续 pstore_blk 报 `backend 'ramoops' already in use`（预期） | 同上，boot_b 未变 |

每发 `run-summary.txt`：

- `overlap-dtb/`: `candidate_boot_id=12073aec-4271-4e67-993e-8d030f038b46`，`candidate_refusal=yes`，`candidate_registered=no`，`candidate_unpack_or_panic=no`，`restored=1`，`post_boot_b_sha=d7265948…`。
- `nonoverlap-dtb/`: `candidate_boot_id=b2d9f3c2-459e-4529-80bd-5fe73c8626bc`，`candidate_refusal=no`，`candidate_registered=yes`，`candidate_unpack_or_panic=no`，`restored=1`，`post_boot_b_sha=d7265948…`。
- `prod-dtb-run2/`: `candidate_boot_id=90f4ceb9-9c0d-4340-8d25-736ed868da70`，`restored=1`，`post_boot_b_sha=d7265948…`。

## 注意（与 guard 无关，但真机回归未全绿）

候选内核树是已有的 pristine 上游 `7.4.0`（`8e6c3adc3a61`），**不是 vk212 的本地硬件补丁栈**（`0c176e8fd5eb` 源树已不在盘）。三发候选启动时 `renderD128` 不存在、`/proc/asound/cards` 显示 `--- no soundcards ---`，dmesg 有 clk/drm vblank warnings；`device-regression --quick` 分别 6P/2F/2S（prod）、6P/1F/3S（overlap）、5P/3F/2S（nonoverlap），失败项集中在 phosh/phosh-osk-stevia 进程与 wlrctl，与 guard 无关但说明该候选内核**不能作为日常硬件回归通过件**；pstore/initrd 证据本身成立（SSH、`Unpacking initramfs...`、`Run /init`、guard 日志齐全）。每发 `regression.json` 与 `candidate-dmesg.txt` 均已留档。

未做：真机 `retain_initrd`/`bootconfig` 尾部/模块晚 probe 臂；未写 `boot_b`、未改 GRUB；候选硬件功能回归未解。
