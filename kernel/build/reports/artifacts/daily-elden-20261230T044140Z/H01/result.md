# H01 4/4

RUN `elden-20261230T044140Z`；2026-12-30 04:45–05:05 UTC。项目 HEAD `6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5`（有既有改动）；核 BASE `38d060ca77529cafec597c5858bb937b4a774b27`，含 v3，父 8e6c3adc3a61。对象测试 UTS `7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty`（沿用 CONFIG 后缀，非候选 vk）；本卡无 boot SHA、boot_id，未打包、未上机、未部署。

1. **冲突 5/5，路径 32/32。** 读 H00 source/owners/additional，对 0001/2/12/13、CONFIG、REPLAY、PLAN 按 source.tsv 逐一 sha256sum -c（rc=0）；按共约 tree-lease take 到 T=kernel/cache/trees/active/daily-$RUN-H01，HEAD 校验 rc=0。按路径挑旧 hunk 再定点改，未整桶覆盖。Python csv 比 H00 归属与 decisions 的 (series,path) 集合，及 29 项移植与 git diff --name-only 集合，rc=0。冲突分别为 dpu_kms.c 具名对象与回滚、dsi_host.c 保留 tx_iova、dsi_phy_7nm.c 不重复 SYSTEM_MUXES、msm_gem.c 同一 DMA device 同步、msm_kms.c 保留 fault 生命周期；逐项见 decisions.tsv。git diff --check、3 枚 git diff --binary 导出后逐枚 git apply -R --check 均 rc=0；干净树正向重放由父会话复验。dt-doc-validate 两项 schema rc=0，未代替 DTB 校验。
2. **GPU 2/2。** rg -n '4405000|adreno_is_a830' T 下 drivers/gpu/drm/msm/adreno/{a8xx_catalog.c,adreno_gpu.h} rc=0，1406、629 行均 0x44050001，5000 为零；补丁无 Adreno 改动。H08 的 13 项需求见 dt-needs.tsv：保留上游 GPU/GMU 和同号，补 zap、背光、双路与子 DPU IOMMU；依赖 H05 在 SID 前映射 splash、提供 PHY 绑定和背光，单独 H01 配板级 DT 不可用。
3. **主从/完成 2/2 静态路径。** dsi_manager.c:dsi_mgr_setup_components 设 PLL0 主、PHY1 外部；两口 byte/pixel 取 PHY0，dsi_host.c:dsi_link_clk_set_rate_6g_v2_9 先 byte 再 reparent；dsi_phy_7nm.c:pll_7nm_register 取 pll_bit，三 trio 30bpp 推导 1/2×16/35=16×3/(30×7)，clk-rcg2.c:1120 已有分数。DPU 和 DSI 每口两片 476×20、8bpp，ceil(952×8/30)=254 周期（推算非读数）。dsi_manager.c:617 串行写到 dsi_host.c:2597，先 arm 0，触发 1 再 0；1795 IRQ、2547 主 200ms 核序号/状态、2578 从 500×10µs 轮询，错误 reset 后隔离至下次上电，仍退 PM 票。display.tsv 的 Python re.search 对三份既有 vk214 日志逐行计数 rc=0，每轮 5000/PLL0/像素错误 4/4/1，详见 matches.tsv（原路径、mtime、SHA），非新线真机结果。
4. **基线/改后 21/21，新增编译错误及告警 0。** 按共约 cp CONFIG 到 T/.config，仓根执行下式，每次目标参数和 UTC/rc 在 build.log，完整 raw 在 W=device/out/daily-$RUN/H01，路径与 SHA 在各段首。04:49:32 首次 olddefconfig rc=1：旧入口 take --quiet 无授予数；核死 PID 后仅 drop 本卡 1 条，free=26，父会话修入口后原命令 rc=0（未跳槽）。基线 rc=0，逐个移至 W/before 后补丁树同目标重编 rc=0，逐目标核 CC、非空和 LC_ALL=C aarch64-linux-gnu-readelf -h 的 AArch64 均通过（file 显示 ARM aarch64，初次大小写断言未通过，改以 ELF 头核），见 objects.tsv。config.fragment 25 项逐行 grep -qxF 均在 .config，另 ARM64_BTI_KERNEL=y，配置 SHA-256 829f51e4c260284f7eb5a29b066d137c436156d2ac74b95a910144f9dc751773。

```bash
export RUN=elden-20261230T044140Z TASK=H01 PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH" ELDEN_SLOT_STRICT=1 JOBS=5
O="$PWD/device/out/daily-$RUN"; T="$PWD/kernel/cache/trees/active/daily-$RUN-$TASK"
E="kernel/build/reports/artifacts/daily-$RUN/$TASK"; command -v build-slot || exit 1
mapfile -t obj < <(tail -n+2 "$E/objects.tsv" | cut -f1)
KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh olddefconfig
KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh "${obj[@]}"
```

变更文件为下表、本报告、series.tsv 指向的三枚 display 补丁；T 29 路径保留供父会话，不释放。W/lease.log 04:46:23–31 UTC SHA-256 20302b3ddf3043b17f16ca1f49be742dc7b4bd0e00b23f88172e7d3fd604d82a。项目与 T 的 git diff --cached --quiet 均 rc=0。未操作设备，不涉及恢复读回；无模拟或 SKIP 代测。未做完整链接、DTB、模块及运行；未证实孤儿时钟迁移、GDSC、SMMU、故障退票与跨 DPMS 再启效果。H08/B01 核配对与完整构建；D01/D02 多次冷启、20/20 亮灭、三档背光和实物观察、真 Adreno EGL/Vulkan，不能以无错误或截图代替。

| 证据 | SHA-256 |
|---|---|
| [decisions.tsv](decisions.tsv) | `7b32082d096a1b13c5cb30108c5b46440926fd06e1aa3a0241496a595d0c7e61` |
| [dt-needs.tsv](dt-needs.tsv) | `3479ffd6d01ca13aba838885e9a4b32004dafeaa99f6903ffc77b1c312794f0b` |
| [config.fragment](config.fragment) | `4cc70ba89a861a3afe95b82ce118070c29a8080ccf5b595ce2ed404693f5fb39` |
| [series.tsv](series.tsv) | `94c41db80af103c4240559b873c8d18fd433724d4e8cde332fd85a83ddb62c28` |
| [display.tsv](display.tsv) | `553cb0f879663897ec8bc386a01056e60dd7cef9b69485a46f9e7dcfe75334ef` |
| [matches.tsv](matches.tsv) | `abcb84d140c58ba46aa7200a5092aea9370263c735e56b826f4d1982ce4b481c` |
| [objects.tsv](objects.tsv) | `47dee4b0df51daaa5271990af50b9384ce3dd26cf65e8b07969d7a01db773be6` |
| [build.log](build.log) | `28469438541eb958bf5b7ef91a38980d3118b5883c97ab74b7fa5b55025c1e7d` |
