# GPU chip id 复核：4/4「回归」是模块 vermagic 错配，不是 chip id（2026-11-29 晚，父代理）

## 结论（一句话）
`archive/20261219-reports-old/gpu-chipid-align-20261129.md` 的 A/B 结论 **作废**：`out/boot-elden-736-chipid.img`
（chip id `0x44050001`）4 次引导失败的真因是 **设备上 `/lib/modules/7.3.6-…-ga6726a2def8f`
目录是 `…-g563bea0f74a5` 那份模块的整目录拷贝**（vermagic 不匹配，一次启动 **95 条**
`version magic … should be …`），GMU/时钟/互连 提供者模块全被内核拒载 ⇒ `3d37000.gmu` 起不来 ⇒
msm 组件主驱动永远等不齐 ⇒ 无 card0。
**修好后同一件 boot.img（sha 未变）2/2 正常**；且 `0x44050001` 正是上游 v7.4-rc3 的取值
（`a8xx_catalog.c:1535` + `sm8750.dtsi` gpu 节点）。⇒ **chip id 对齐件采用**，本地 `0x44050000` 应弃用。

## 1 失败件的真因（三重独立证据）

① **同一内核、同一镜像、只换模块树 → 结果翻转**。失败 boots 与成功 boots 的 `uname -r` 都是
`7.3.6-debug-vk189-suspend-ga6726a2def8f`，唯一变化是 §3 的模块树替换。

② **设备 journal 里 95 条 vermagic 拒绝**（失败 boot 的现场，此前只 grep 了 GPU 关键字，漏了它）：

```
$ ssh elden-root "journalctl -b -1 -o cat | grep -c 'version magic'"
95
$ ssh elden-root "journalctl -b -1 -o cat | grep 'version magic' | head -3"
system_heap: version magic '7.3.6-debug-vk189-suspend-g563bea0f74a5 SMP preempt mod_unload aarch64'
             should be '7.3.6-debug-vk189-suspend-ga6726a2def8f SMP preempt mod_unload aarch64'
camcc_sm8750: … 同上 …
icc_bwmon: … 同上（×2） …
```

被拒的模块里有 `icc_bwmon`、`camcc_sm8750`、`gxclkctl`/`gpucc` 依赖链上的提供者——
`dev_pm_opp`/`clk`/`icc` 任一路径拿不到 provider 就 `-EPROBE_DEFER`，与失败件症状
（`gcc/gxclkctl/gpucc: sync_state() pending due to 3d37000.gmu`、`adreno` 只到 probe 不到 bind）
完全吻合。**注意**：`disp_cc_mdss_pclk*` orphan reparent -110、`msm_dsi … failed to create device
link (0x180)` 这两条**成功件里也有**，不是判据（见 §2 成功件 dmesg）。

③ **主机侧的拷贝痕迹**：`build/replay-20261129/out-7.3.6/modules/lib/modules/` 下两个 UTS 目录
mtime 分别是 `15:39`（g563，真构建）与 **`17:38`**（ga6726，整目录拷贝）；树里 1505 个 `.ko` 的
vermagic 当时全是 `…-g563bea0f74a5`（`make Image.gz` 只重编了内建部分，`modules` 没重编 ⇒
mod.c 里的 UTS 串没更新）。**判据**：`modinfo -F vermagic <一个 .ko>` 必须等于 `uname -r`。

## 2 修法与复测（全部本轮实跑，日志在 `reports/artifacts/gpu-chipid-recheck-20261129/`）

修法（不动 boot.img，只修模块树）：

```
# 1) 强制重生成 vermagic（.o 不变，只重链 .mod.o/.ko）
cd build/replay-20261129/pristine-7.3.6 && touch include/generated/utsrelease.h \
  && make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- modules        # < 45 s, EXIT=0
# 2) 装到独立暂存目录（1505 .ko，89 MB）
make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
  INSTALL_MOD_PATH=<…>/out-7.3.6/modules-fixed modules_install           # EXIT=0
# 3) 整目录推到设备（旧的移到 /tmp 备份）
tar -C …/modules-fixed/lib -cf - modules/7.3.6-…-ga6726a2def8f | ssh elden-root 'cd /lib/modules && tar -xf -'
```

| 镜像 | 构件 | 引导 | `card0` | `gen80000` | GMU fw | GPU devfreq | DSI-1 | vermagic 拒绝 | `--failed` |
|---|---|---|---|---|---|---|---|---|---|
| `out/boot-elden-736-chipid.img`（`b8bd34ab…`，**未重打**） | DT+catalog `0x44050001` | **2/2** | 1（+DP/DSI/WB，共 6 项 drm 节点） | **3** | `Loaded GMU firmware v5.1.25` | `3d00000.gpu` @160 MHz，14 档到 1.1 GHz | connected / enabled 1904x3040 | 0 | 0 |
| `out/boot-elden-736-replay.img`（`71ff60c8…`） | DT+catalog `0x44050000`（对照） | **2/2**（含 17:42 那次 boot -3） | 1 | 3 | v5.1.25 | 在 | connected | 0 | 0 |
| `out/boot-elden-736-dtsonly.img`（`73bddb2a…`，**阴性对照**：DT 回 5000、catalog 留 5001） | 单边改 | 1/1 | 1 | **0** | — | **无** | connected | 0 | 0 |

阴性对照的 dmesg 原文（证明判据真的会红、且**单边改必然死**）：

```
/soc@0/gpu@3d00000: Unknown GPU revision: 44050000
```

⇒ `find_chipid()` 只从 **DT compatible** 取号（`adreno_device.c:142`），再拿它到 catalog 里查表
（`adreno_info()`）；**DT 串与 catalog 条目必须成对**。因此交接里计划的
「只改 catalog / 只改 DT」两组单变量在结构上必然双双失败（都会落到 `Unknown GPU revision`），
**不可能据此定位「杀手」——本来就没有杀手**。

## 3 与上游对表（决定采用 5001 的依据）

| 位置 | 上游 v7.4-rc3（`~/elden-cache/build/elden-tree` @`aebb72744764`） | 我们 7.3.6 重放树（修前 / 修后） |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` gpu 节点 | `compatible = "qcom,adreno-44050001"` | 44050000 / **44050001** |
| `drivers/gpu/drm/msm/adreno/a8xx_catalog.c:1535`（7.4 拆出后） | `.chip_ids = ADRENO_CHIP_IDS(0x44050001)` | 7.3.6 无此文件；对应条目在 `a6xx_catalog.c:2709`：44050000 / **44050001** |
| `adreno_gpu.h` `adreno_is_a830()` | `== 0x44050001` | 44050000 / **44050001** |

我们 7.3.6 树里的 `44050000` 是**自洽但错误的 DT 回声**（改一处就得两处成对改，所以「能用」）。
上游从 hw 真值（`0x44050001`，四路证据见 `archive/20261219-reports-old/gpu-truth-external-20261129.md`）出发，两侧都是 5001。
**采用 5001 = 往上游形状靠拢**，也是将来 7.4 整段切 `a8xx_catalog.c` 的前置。

## 4 判定与采用（★当轮晚间修订：内核侧通过，但用户态 Mesa 不支持 5001）

> **修订（2026-11-29 20:0x）**：本文 §4 原写「采用 5001」。持久刷进 boot_b（vk198 首版）后实测
> **桌面起不来**：Mesa 26.1.6 把 a830 的 `0xffff44050001`（= Adreno 830v1 的 drm/msm 形态）当未知 GPU
> ⇒ `MESA: error: fd_pipe_new2:49: unsupported GPU id 0x0 / chip id 0xe844050001`、phoc 无 EGL 后端、
> greetd 6 s 一循环。**内核侧 5001 无问题（本文 §2 的 2/2 成立）**，卡在用户态。
> ⇒ 日常基线回 `0x44050000`（vk198 正式件），5001 待 Mesa 补丁（`a830-chip-id.patch`）上机后再切。
> 细节与复跑：`archive/20261219-reports-old/vk198-736-persist-20261129.md` §1。

## 4 判定与采用
- **保留待用（Mesa 到位后切换）**：`build/replay-20261129/pristine-7.3.6` 分支 `chipid-44050001`（`a6726a2def8f`）三行改动；`out/boot-elden-736-chipid.img` 与 `…-replay.img` 功能等价，**正式基线取
  chipid 版**（只差这三行）。
- **不采用**：`out/boot-elden-736-dtsonly.img`（阴性对照件，仅留档证明判据有判别力）。
- **判据口径修正**：以后判 GPU 在不在，用 `dmesg | grep -c gen80000` + `dmesg | grep 'Loaded GMU firmware'`
  + `/sys/class/devfreq/3d00000.gpu`；**不要**用 `ls /sys/bus/platform/drivers/msm/`（那是空的，驱动名是
  `msm_dpu`，`card0` 的 `DRIVER=msm_dpu`）。`disp_cc_mdss_pclk* orphan reparent` /
  `msm_dsi … device link (0x180)` 在**成功件里也出现**，不能当判据。
- **每次换 UTS 必做的两件事**（新 PITFALLS #779）：`make modules` 重生成 vermagic + `modinfo -F vermagic` 对账。

## 5 未做 / 下一步
- `fastboot boot` 的 RAM 引导**不自动起图形会话**（成功件与对照件 `pgrep phoc` 都是 0、`graphical.target`
  inactive），所以本轮桌面只验到 DRM 层（DSI connected/enabled 1904x3040 + card0 + renderD128），
  没有 grim 截图。要验桌面需真刷 boot_b 或手动起 greetd 会话。
- speedbin/OPP 本轮无新证据：chipid 件下 `available_frequencies` 14 档全在（160 MHz…1.1 GHz），
  `dmesg | grep -i speedbin` 空 ⇒ 没有「OPP 被 speedbin 融合丢光」的现象，bin 判定仍留待 fuse 真值。
- 正式刷 boot_b（7.3.6 正式化）另见 `TASKS/NEXT.md` T68。

## 6 复跑命令（三件）
```
# 1) 判据（任一件引导后）
ssh elden-root 'uname -r; ls /sys/class/drm/ | grep -c "^card0$"; dmesg | grep -c gen80000; \
  dmesg | grep -c "Loaded GMU firmware"; ls /sys/class/devfreq/ | grep 3d00000; \
  journalctl -b -o cat | grep -c "version magic"'
# 2) 零写盘引导
timeout -k 10 120 fastboot -s HA2EXB0E boot out/boot-elden-736-chipid.img
# 3) 回退（从不写分区）
ssh elden-root 'sync; reboot'
```
