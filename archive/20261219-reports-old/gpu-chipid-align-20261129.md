# GPU chip id 对齐：a830 `0x44050000` → `0x44050001`（2026-11-29，主机 lane O）

> **★2026-11-29 晚修正：本文件末尾「§上机 A/B 4/4 失败 ⇒ 不采用」的结论作废。**
> 真因是设备上 `7.3.6-…-ga6726a2def8f` 模块目录被整目录拷贝成 `…-g563bea0f74a5` 的件
> （vermagic 错配，95 条 `version magic` 拒绝），与 chip id 无关。修好模块后**同一镜像 2/2 正常**，
> **本件采用**。复核报告：`archive/20261219-reports-old/gpu-chipid-recheck-20261129.md`；PITFALLS #779。

## 结论
7.3.6 树里 a830 的 chip id 写的是 `0x44050000`，与硬件真值 `0x44050001` 不符
（四路证据见父代理取证：configure-ubuntu.sh:114 实测日志、Mesa freedreno_devices.py、
上游 v7.4-rc4 a8xx_catalog.c:1535、本树 a6xx_catalog.c）。本轮在
`build/replay-20261129/pristine-7.3.6` 上开新分支 `chipid-44050001` 做最小对齐，
重编 7.3.6 基线，出零写盘候选 `out/boot-elden-736-chipid.img`。
**不改** OPP/speedbin（bin 2 仍为未决猜测）；**不做** a8xx_catalog.c 拆分（7.4 stable 再整段切换）。

## 改动（文件:行，前值 → 后值）
| 文件 | 行 | 前值 | 后值 |
|---|---|---|---|
| `build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno/a6xx_catalog.c` | 2709 | `.chip_ids = ADRENO_CHIP_IDS(0x44050000),` | `.chip_ids = ADRENO_CHIP_IDS(0x44050001),` |
| `build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno/adreno_gpu.h` | 614 | `return gpu->info->chip_ids[0] == 0x44050000;`（`adreno_is_a830()`） | `… == 0x44050001;` |
| `build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750.dtsi` | 3773 | `compatible = "qcom,adreno-44050000", "qcom,adreno";` | `compatible = "qcom,adreno-44050001", "qcom,adreno";` |

全树 `grep -rn 44050000`（C/H/DTS/DTSI）改后仅剩 2 处，均在
`arch/arm/boot/dts/renesas/r9a06g032.dtsi`（Renesas switch 外设总线地址，与本任务无关）。
`sm8750-lenovo-elden.dts` 无 adreno compatible 覆盖/重复定义；payload patch 目录
（`patches/replay-*/`）里的旧字面量属历史 patch 存档，本轮边界禁改 `scripts/`/patch 仓库，未动。

## 构建
- 分支：`chipid-44050001`（基点 `563bea0f74a5`，提交 `a6726a2def8f`，树 clean）。
- `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig` → "No change to .config"；
  断言 `CONFIG_ARCH_QCOM=y`、`CONFIG_DRM_MSM=y`、`CONFIG_DRM_MSM_DSI=y` 全部保持。
- `make -j12 Image.gz qcom/sm8750-lenovo-elden.dtb` 成功。
- 模块数：`find . -name '*.ko' | wc -l` = **1505**，与上一版（`ko-736.txt` 1505 行）一致
  （DRM_MSM=y 内建，chip id 改动不产生/删除任何模块）。

## 产物（大小 / sha256，O_DIRECT 直读见 manifest）
| 产物 | 字节 | sha256 |
|---|---|---|
| `arch/arm64/boot/Image.gz` | 21087481 | `f07a04a13cb11431ead12e293f835dfa07ccfe7e29bb68113f6ba98df534420d` |
| `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb` | 153136 | `8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968` |
| `out/boot-elden-736-chipid.img` | 22319104（≤ boot_b 96 MiB） | `b8bd34abb4581a807ba948ad1afa4238fc19172ddd3b0c5a8a6905e6d7040cd1` |

manifest = `out/boot-elden-736-chipid.manifest`（kernel_release `7.3.6-debug-vk189-suspend-ga6726a2def8f`，
kernel_git_state=clean，verification=NOT_TESTED_ON_DEVICE）。未占 vk 号。

## DTB 验证（实跑输出）
```
$ dtc -I dtb -O dts arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb | grep adreno | head
3022:			compatible = "qcom,adreno-44050001", "qcom,adreno";
3043:				compatible = "operating-points-v2-adreno", "operating-points-v2";
3158:			compatible = "qcom,adreno-gmu-830.1", "qcom,adreno-gmu";
5749:			compatible = "qcom,sm8750-smmu-500", "qcom,adreno-smmu", ...
```

## 零写盘上机步骤草案（本轮未上机，零设备动作）
1. 平板进 bootloader（`scripts/to-fastboot.sh` 或按键）。
2. `timeout -k 10 120 fastboot -s HA2EXB0E boot out/boot-elden-736-chipid.img`
   （`fastboot boot` 只入 RAM，不写任何分区）。
3. 串口/USB 网络进系统后看判据：
   - `dmesg | grep -iE "adreno|gmu|a8xx"`：期望看到 chip id 识别为 a830/0x44050001、
     `gen80000_sqe.fw` 等 4 段固件逐个加载成功、GMU 初始化无 `timed out`/`-ETIMEDOUT`；
     不应再出现 `unknown chip id` / probe failed。
   - `ls /sys/class/drm/card*/device/`：存在且 `uevent` 里 DRIVER=msm；`/sys/kernel/debug/dri/` 有 GPU 节点。
   - GPU 可用性：`cat /sys/class/misc/dri*/...` 或简单跑 `glxinfo`/`kmscube`（有 rootfs 时）；
     最低判据 = msm probe 完成、card0 注册。
   - `dmesg -l err,warn | grep -iE "adreno|gpu|gmu"` 应为空（或仅有与本改动无关的既有 WARN）。
   - `journalctl -p err --failed` / `systemctl --failed` = 空。
4. 回退：`reboot` 即回 boot_b（vk189 原内核），无任何持久化改动。

## 三条可复跑命令（已实跑）
```
# 1. 字面量计数（renesas 两处为无关 SoC 总线地址）
$ grep -rn 44050000 --include='*.c' --include='*.h' --include='*.dts' --include='*.dtsi' \
    build/replay-20261129/pristine-7.3.6/ | grep -v renesas | wc -l
0

# 2. DTB compatible
$ dtc -I dtb -O dts build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb \
    | grep adreno
3022:			compatible = "qcom,adreno-44050001", "qcom,adreno";
3043:				compatible = "operating-points-v2-adreno", "operating-points-v2";
3158:			compatible = "qcom,adreno-gmu-830.1", "qcom,adreno-gmu";
5749:			compatible = "qcom,sm8750-smmu-500", "qcom,adreno-smmu", "qcom,smmu-500", "arm,mmu-500";

# 3. 产物 sha256
$ sha256sum build/replay-20261129/pristine-7.3.6/arch/arm64/boot/Image.gz \
    build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb \
    out/boot-elden-736-chipid.img
f07a04a13cb11431ead12e293f835dfa07ccfe7e29bb68113f6ba98df534420d  .../Image.gz
8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968  .../sm8750-lenovo-elden.dtb
b8bd34abb4581a807ba948ad1afa4238fc19172ddd3b0c5a8a6905e6d7040cd1  out/boot-elden-736-chipid.img
```

## 遗留
- speedbin/OPP 未动：`operating-points-v2-adreno` 表仍按无 speedbin 假设；若上机后 OPP 全被
  speedbin 融合丢弃，需在下一轮处理（父代理倾向 bin 2）。
- 7.4 stable 后再整段切 a8xx_catalog.c / 删 a6xx 8xx 段。
- 本轮未上机，`verification=NOT_TESTED_ON_DEVICE`。

---

## §上机 A/B（2026-11-29 18:0x，父代理实跑，**结论已被推翻，见文首修正**：失败是模块 vermagic 错配，不是 chip id）

| 镜像 | 引导次数 | `/sys/class/drm/` 有 card0 | `dmesg | grep -c gen80000` | GPU devfreq |
|---|---|---|---|---|
| **`out/boot-elden-736-chipid.img`**（chip id 44050001） | **4**（含 1 次首测 + 3 次复测） | **0/4** | **0/4** | 无 |
| `out/boot-elden-736-replay.img`（chip id 44050000，对照） | **2** | **2/2**（card0 + card0-DP-1 + card0-DSI-1） | **3** | `3d00000.gpu` 在 |

症状（chipid 件，四次一致）：`msm` 组件主驱动始终不 bind ⇒ 无 card0、无 `/dev/dri`；`adreno` 驱动已 bind 到 `3d00000.gpu` 但没有 GMU/固件加载（`gen80000_*` 0 命中、`runtime_status=unsupported`）；显示侧先报
`disp_cc_mdss_pclk{0,1}_clk_src / byte{0,1}_clk_src: orphan reparent failed: -110`、
`msm_dsi ae94000.dsi: Failed to create device link (0x180) with supplier ae96000.dsi`、
`platform 3d37000.gmu: sync_state() pending`（gcc/gxclkctl/gpucc 三处都 pending）。

**判定**：仅改 chip id（catalog + `adreno_is_a830()` + DT compatible）在这台机器上**导致 GPU/显示 bring-up 失败**，且可重复（4/4 vs 2/2）。因此：
- **不采用本件**；本地继续用 `0x44050000` 自洽对（它工作正常）。
- `0x44050001` 的四路证据仍然成立，但与「本地能跑通」冲突 ⇒ 可能是 **hw stepping 差异**（Mesa 同时列 `…0000` 与 `…0001`）或 **我们的 a830 catalog/DT 只在与 5000 配对时才自洽**（例如 GMU chipid/reglist 与 DTS 的 `qcom,gpu-pwrlevels`/时钟树假设绑定）。

**下一步排查方向（未做）**：① 只改 catalog（不改 DT）与只改 DT（不改 catalog）两组单变量，定位是「驱动侧匹配」还是「DTS 侧消费者」；② 抓 chipid 件的完整 `dmesg`（本机无卡时用 `journalctl -b -1` 或串口）看 adreno probe 到底返回什么；③ 用 `CONFIG_DRM_MSM=m` 的调试版加 `drm.debug=0x1e` 看 master 等待哪个 component。
