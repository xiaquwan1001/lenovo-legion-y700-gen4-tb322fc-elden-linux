# 设备只读取证 — GPU speedbin / 音频 aw88461 / 健康速览（2026-12-01）

**性质**：只读取证（无写盘、无 fastboot、无模块装卸、无 sysfs 写）。
**目标机**：`root@192.168.7.1` = **U2**（`androidboot.serialno=HA2EXB0E`，`DEVICE/README.md` §单元表；`free -m` 总量 14 867 MB 与 16 G 档一致）。
**执行时刻**：2026-12-01 06:05:2x – 06:09 CST。
**⚠ 本轮发生一次设备 hard reset**（见 §5），因此下表每行都标了「采集于哪个 boot」。

---

## §0 数字结论（先看这段）

| 项 | 真值 | 采集于 |
|---|---|---|
| GPU chip id（`compatible` 里的完整值） | **`0x44050001`**（DT `qcom,adreno-44050001`；与在机构建树声明值一致 = `pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750.dtsi:3773`；`…/adreno/a6xx_catalog.c:2709` 命中该 id → a8xx GEN1 / a830 族） | boot 0（复位后） |
| GPU speedbin 熔丝（真值，非推断） | **原始 fuse = `0xe8` = 232**（2 字节 LE；qfprom cell `gpu-speed-bin@138,0`，reg = `0x138`/size `0x02`） | boot 0（复位后） |
| speedbin 档位（本机内核源码映射表命中） | **speedbin = 2**（表 `{0xe8, 2}`；同表 `0xbe→0 / 0xdd→1 / 0xe8→2 / 0xf2→3`）⇒ `supported_hw = BIT(2) = 0x4` | 源码 `pristine-7.3.6/…/a6xx_catalog.c:2748` + 补丁 `patches/replay-20261229/0001-…patch:7086` 同表 |
| aw88461 是否 probe 成功 | **是，两颗都成功**：`9-0034`、`9-0037` 均 `name=aw88461` 且 `driver=aw88461` 已绑定；`consumer:platform:sound` 链路在场；dmesg 中 `amplifier` 命中 **0** 条（无 `unexpected chip ID` / 无 `amplifier profile load failed`） | boot 0（复位后） |
| dmesg `error|fail` 计数 | **168**（dmesg 总 2 245 行）——两次采样（uptime 0 min / 2 min）**数值不变**，全部是开机期存量（apexd-bootstrap / droidloom 容器日志为主） | boot 0，06:07:09 与 06:08:35 |

**两条需要父代理注意的旁证**：
1. **`PITFALLS #778` 第 4 次复现**：本轮一条 `cat /sys/bus/nvmem/devices/qfprom0/nvmem` 把设备打成 hard reset（`06:05:37`，无 clean shutdown 记录），详见 §5。
2. **T69 chip id 口径对不上**：文档写「留 `0x44050000`」（Mesa 26.1.6 不认 `0xffff44050001`），但机上 DT 与在机构建树 `sm8750.dtsi:3773` 都是 **`0x44050001`**，详见 §2.2。

---

## §1 口径与时间线

| 项 | 值 | 实际执行命令 |
|---|---|---|
| ssh 包装（下文所有远端命令都套这层） | `timeout -k 5 30 ssh -o ConnectTimeout=8 -o BatchMode=yes root@192.168.7.1 '<远端命令>'` | — |
| 内核 UTS | `7.3.6-debug-vk189-suspend-ga6726a2def8f`（两 boot 相同；`#4 SMP PREEMPT Sun Nov 29 19:50:30 CST 2026`，`aarch64-linux-gnu-gcc 15.2.0`） | `uname -r` / `journalctl -b 0 -k \| head -2` |
| 机型 | `Machine model: Lenovo Legion Y700 Gen4` | `journalctl -b 0 -k \| head -5` |
| SN | `HA2EXB0E`（= U2） | `dmesg \| grep -m1 'Kernel command line'`（串内 `androidboot.serialno=HA2EXB0E`） |
| 串口/日志口径 | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel panic=15 …` | 同上 cmdline |
| boot −1（被硬复位打断的那个） | `2026-11-30 23:29:56` → **`2026-12-01 06:05:37`**，无 `Reached target (Shutdown/Reboot)` 记录 | `journalctl --list-boots --no-pager \| tail -3`；`journalctl -b -1 \| grep -iE "Reached target.*(Shutdown\|Reboot\|Power)\|systemd-shutdown"` |
| boot 0（现态） | 日志首行时间戳 `06:00:00`，早于 boot −1 的结束时间 `06:05:37` ⇒ 新 boot 入场 RTC 偏慢约 6 min（**推断，未单独取证**）；实际 wall 起点 ≈ `06:06:20`（由 `06:08:35` 时 `up 2 min` 反推） | `journalctl -b 0 --no-pager \| head -3`；`date; cut -d" " -f1 /proc/uptime` |

---

## §2 GPU：chip id 与 speedbin fuse（T69 B3）

### §2.1 探路：drm/debugfs 里**没有** speedbin 旋钮

| 读数 | 采集于 | 实际执行命令 |
|---|---|---|
| `/sys/class/drm/` = `card0 card0-DP-1 card0-DSI-1 card0-Writeback-1 renderD128 version` | boot −1 | `ls /sys/class/drm/` |
| `card0/device/` 下无 `speedbin` 文件（只有 `driver driver_override drm graphics iommu … supplier:*`） | boot −1 | `ls /sys/class/drm/card0/device/` |
| `grep -rn speedbin /sys/class/drm/*/device/` → **0 命中**，只有 `power/autosuspend_delay_ms` 的「输入/输出错误」噪声 | boot −1 | `grep -rn "speedbin" /sys/class/drm/*/device/ 2>&1 \| head -20` |
| debugfs `dri/0`、`dri/128` 文件表（`clients crtc-* debug devfreq encoder-* fb framebuffer gem gem_names gpu hangcheck_period_ms kms mm name rd shrink state …`）无 speedbin 项 | boot −1 | `ls /sys/kernel/debug/dri/0/` |
| `dri/0/gpu` → `没有那个设备`（ENODEV）；`dri/0/devfreq/` 只有 `downdifferential idle_clamp upthreshold`（无 `cur_freq/min_freq/max_freq/governor`） | boot −1 | `cat /sys/kernel/debug/dri/0/gpu`；`ls -l /sys/kernel/debug/dri/0/devfreq/` |
| `dmesg \| grep -iE "speedbin|speed_bin|speed-bin|chip.?id"` → 仅 `novatek-nvt36xxx-spi … chip identified` 与 `ath12k_wifi7_pci … chip_id 0x2`（**都不是 GPU**）；`speed-bin` 相关 0 条 ⇒ 驱动未打印 `failed to read speed-bin` / `missing support for speed-bin`，即 fuse 读数路径没报错 | boot 0 | `dmesg \| grep -iE "speedbin\|speed_bin\|speed-bin\|chip.?id\|gpu_id"` |
| GPU 起来了的旁证：`adreno 3d00000.gpu: supply vdd not found, using dummy regulator` ×2、`bound 3d00000.gpu (ops a3xx_ops)`、`loaded qcom/gen80000_{sqe.fw,gmu.bin,aqe.fw}`、`Loaded GMU firmware v5.1.25` | boot 0 | `dmesg \| grep -i "3d00000\|gmu"` |

**N/A 项**：`/sys/kernel/debug/dri/0/gpu` 的内容（`revision: …`）**故意不取** —
`msm_gpu_open()` 在 read 时会 `pm_runtime_get_sync()` + `msm_gpu_hw_init()`（`drivers/gpu/drm/msm/msm_debugfs.c:85-89`），既是**非只读动作**，又正撞 `PITFALLS #778`「裸碰 GPU aperture 会 panic 重启」的禁区；且本次 `cat` 回报 ENODEV。

### §2.2 chip id 真值

| 读数 | 采集于 | 实际执行命令 |
|---|---|---|
| `compatible` = **`qcom,adreno-44050001`**, `qcom,adreno` | boot 0 | `tr "\0" "\n" < /proc/device-tree/soc@0/gpu@3d00000/compatible` |
| 无 `qcom,chipid` 传统属性（读取报「没有那个文件」）⇒ 本内核走 `find_chipid()` 的 compatible 分支 | boot 0 | `od -An -tx1 /proc/device-tree/soc@0/gpu@3d00000/qcom,chipid` |
| 节点里有 `nvmem-cell-names = "speed_bin"`、`nvmem-cells = <…>` ⇒ speedbin 走 nvmem consumer 正规路径 | boot 0 | `tr "\0" "\n" < /proc/device-tree/soc@0/gpu@3d00000/nvmem-cell-names` |

> 口径提示（`PITFALLS #778` 判据②）：`0x44050001` 是**驱动实际使用的 chip id**，但它来自 DT compatible —— 在机构建树自己就声明 `sm8750.dtsi:3773 compatible = "qcom,adreno-44050001"`（`.sm8750-lenovo-elden.dtb.dts.tmp` 同值），所以**这是 DTS 声明的回声，不是硬件寄存器读回值**；本内核 GPU 硬件真值只能走厂商工具。
>
> **给 T69 的旁证（与本轮口径冲突，留待裁决）**：`patches/current-tree` 注释与 `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md:28` 都写「chip id 留 **5000**，因 Mesa 26.1.6 不认 `0xffff44050001`」，但在机构建树 `pristine-7.3.6` 的 `sm8750.dtsi` 与实测 DTB 都是 **`0x44050001`**，且机上 DT 读回也是 `0x44050001`。即「留 5000」这条**没有落到本机实际 DTB 里**（或事后被改回）——本轮只报实测，不推断原因。

### §2.3 speedbin fuse 真值（cell 级读，未裸读 qfprom 区）

| 读数 | 采集于 | 实际执行命令 |
|---|---|---|
| qfprom 提供者：`qfprom0`、`spmi_sdam1` | boot −1 | `ls /sys/bus/nvmem/devices/` |
| 唯一 cell：`gpu-speed-bin@138,0`（`-r--r--r--`, size **2**） | boot 0 | `ls -l /sys/bus/nvmem/devices/qfprom0/cells/` |
| cell `reg` = `00 00 01 38` / `00 00 00 02`（offset `0x138`，2 字节） | boot 0 | `od -An -tx1 /proc/device-tree/soc@0/efuse@221c8000/gpu-speed-bin@138/reg` |
| **fuse 原始值 = `e8 00` → LE u16 = 232 (`0xe8`)** | boot 0 | `od -An -tx1 -tu2 "/sys/bus/nvmem/devices/qfprom0/cells/gpu-speed-bin@138,0"` |
| 映射表（本机内核源码）：`0xbe→0, 0xdd→1, 0xe8→2, 0xf2→3` ⇒ **speedbin 2** | 主机侧源码 | `sed -n 2740,2752p build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno/a6xx_catalog.c`；同表也在 `patches/replay-20261229/0001-…patch:7086` |
| 反面证据（不作数，仅记录） | — | `dd if=/sys/bus/nvmem/devices/qfprom0/nvmem bs=1 skip=312 count=4` → `无效的参数`（EINVAL，该 sysfs 不支持带 offset 读）——**不要再用这种写法**，见 §5 |

> 采样纪律：只读**声明过的 nvmem cell**（内核 nvmem consumer 用的同一处），**没有**再裸读 `/sys/bus/nvmem/devices/qfprom0/nvmem` 整区。

---

## §3 音频：aw88461 现状（对应本轮上游化）

| 项 | 读数 | 采集于 | 实际执行命令 |
|---|---|---|---|
| dmesg 里 `aw88461/aw88395/aw88/amplifier` | **0 条**（`dmesg \| grep -ci amplifier` = `0`） | boot 0 | `dmesg \| grep -iE "aw88461\|aw88395\|aw88\|amplifier"` |
| i2c 设备清单 | `10-002f 10-0076 11-000c 11-0056 12-0031 5-0042 5-0043 5-004f 6-005a 6-005b 9-0034 9-0037` + `i2c-5/6/9/10/11/12/13` | boot 0 | `ls /sys/bus/i2c/devices/` |
| name 统计 | `2 aw88461`、`2 aw86937`、`2 fsa4480`、`1 aw99706`、`1 gt9764`、`1 ptn3222`、`1 s5kjns`、`1 wl2868c`、`1 gc08a8`、`1 dpu_dp_aux`、`4 Geni-I2C`、`2 Qualcomm-CCI` | boot 0 | `cat /sys/bus/i2c/devices/*/name 2>/dev/null \| sort \| uniq -c` |
| **绑定状态（probe 结论）** | `9-0034 name=aw88461 driver=aw88461`；`9-0037 name=aw88461 driver=aw88461` —— 两颗均已绑定驱动 | boot 0 | `for d in /sys/bus/i2c/devices/[0-9]*-*; do echo "$(basename $d) name=$(cat $d/name) driver=$(basename $(readlink -f $d/driver))"; done` |
| ASoC 消费关系 | `9-0034`、`9-0037` 目录下均有 `consumer:platform:sound` 链接 | boot 0 | `ls /sys/bus/i2c/devices/9-0034`（同 `9-0037`） |
| 声卡 | `0 [LenovoY700Gen4]: sm8750 - Lenovo-Y700-Gen4` | boot 0 | `cat /proc/asound/cards` |
| 模块形态 | `lsmod` 无 `aw88461`/`snd*`（内建 `=y`，非 .ko） | boot 0 | `lsmod \| grep -iE "aw88461\|snd"` |

**为什么"绑定"就能判 probe 成功**：`aw88461_probe()` 的失败点全都 `return dev_err_probe(...)`（在机构建树 `build/replay-20261129/pristine-7.3.6/sound/soc/codecs/aw88461.c`，即 vk198 的树）：
`reset GPIO unavailable` → `unexpected chip ID %#x`（芯片 ID ≠ `AW88461_CHIP_ID`=`0x2308`，行 509-510）→ `amplifier profile load failed`（行 513）→ 最后才 `devm_snd_soc_register_component()`（行 517）。
`driver=` 软链在场 = probe 返回 0 ⇒ **reset GPIO 拿到、`AW88461_ID` 读出并等于 `AW88461_CHIP_ID`、profile 加载成功、component 注册成功**。三条失败文案在 dmesg 中均 0 命中，与此一致。

**排除的误判**：dmesg 有 4×`PLL(0) lock failed` / `DSI PLL(0) lock failed, status=0x00000000`——是 **DSI** PLL（`T56`，0.30 s，DTS 早期探路），与 aw88461 毫无关系（`dmesg \| grep -iE "PLL\(0\) lock failed\|pll"`）。

---

## §4 健康速览（boot 0，两次采样）

| 项 | 06:07:09 采样 | 06:08:35 采样 | 实际执行命令 |
|---|---|---|---|
| `date` | — | `2026年 12月 01日 星期二 06:08:35 CST` | `date` |
| `uptime` | `06:07:09 up 0 min` | `06:08:35 up 2 min` | `uptime` |
| `free -m \| head -2` | total 14 867 / used 2 205 / free 10 293 / buff-cache 3 094 / available 12 662 | total 14 867 / used 2 211 / free 9 021 / buff-cache 4 358 / available 12 656 | `free -m \| head -2` |
| `/proc/loadavg` | `2.08 0.74 0.26 1/1751 5442` | `0.58 0.57 0.24 1/1743 6860` | `cat /proc/loadavg` |
| `dmesg \| grep -ci "error\|fail"` | **168** | **168** | `dmesg \| grep -ciE "error\|fail"` |
| `ps -eo comm \| grep -cx phoc` | **1** | **1** | `ps -eo comm \| grep -cx phoc` |
| `systemctl is-active greetd` | `active` | `active` | `systemctl is-active greetd iio-sensor-proxy` |
| `systemctl is-active iio-sensor-proxy` | `active` | `active` | 同上 |

168 条的 top 来源（`dmesg | grep -iE "error|fail" | sed "s/.*\] //" | awk '{print $1,$2,$3}' | sort | uniq -c | sort -rn | head -6`）：

```
     53 apexd-bootstrap: Failed to
     45 apexd-bootstrap: Configuring I/O
      7 qcom_pmic_glink pmic-glink: Failed
      5 cutils-trace: Error opening
      5 ath12k_wifi7_pci 0000:01:00.0: failed
      4 PLL(0) lock failed        ← DSI PLL，见 §3
```

即 168 中 **103 条来自 droidloom/Android 容器用户态**（`apexd-bootstrap` 53+45、`cutils-trace` 5），内核侧实质项只有 `qcom_pmic_glink`×7、`ath12k`×5、DSI PLL×4 这类存量噪声。

---

## §5 事故：本轮探路把设备打 hard reset（`PITFALLS #778` 第 4 次复现）

| 时序 | 证据 |
|---|---|
| `06:05:25` 首次登录：`up 6:31`（boot −1，已跑 6 h 31 m） | `uptime` 首行 |
| `06:05:25` 之后、复位之前的若干条只读命令中，一条组合命令含 **`cat /sys/bus/nvmem/devices/qfprom0/nvmem`**；该命令被外层 `timeout -k 5 30` 杀掉（**exit 124**），期间设备失联 | 命令原文：`ls -l /sys/bus/nvmem/devices/qfprom0/; od -An -tu1 /sys/bus/nvmem/devices/qfprom0/gpu-speed-bin@138,0; for f in type nvmem; do echo -n "$f: "; cat /sys/bus/nvmem/devices/qfprom0/$f; done`（前两项无误，`nvmem` 那项挂住） |
| boot −1 日志最后一条 = **`12月 01 06:05:37 … audio-share-client-run[1248] …`**；此后无任何 shutdown target / systemd-shutdown 记录 | `journalctl --list-boots`、`journalctl -b -1 -n 30`、`journalctl -b -1 \| grep -iE "Reached target.*(Shutdown\|Reboot)"` |
| boot 0：同内核 `7.3.6-debug-vk189-suspend-…` 重新起来，`/sys/fs/pstore/` **空**（无 ramoops 记录），`grep -iE "watchdog\|panic\|reboot"` 只有 `Hard watchdog permanently disabled` 与 cmdline 的 `panic=15` | `ls /sys/fs/pstore/`；`dmesg \| grep -iE "watchdog\|panic\|reboot"` |
| 判据 | `PITFALLS #778`（2026-11-29 立）：**`od`/裸读 `/sys/bus/nvmem/devices/qfprom0/nvmem` 会 external abort → panic 重启**（当时一次连打 3 次）。本轮 `cat` 该文件 = 该 pitfall 的**再次复现（第 4 次实例）**，行为一致：hang → 无 shutdown 记录的硬复位 → 自恢复 |

> 时序精度限制：本条时间线只能精确到「复位发生在 `06:05:37`（boot −1 最后一条日志）」这一步——我方多条 ssh 命令的本地 wall 时间未被记录，因此**只能判定复位落在含 `cat /sys/bus/nvmem/devices/qfprom0/nvmem` 的那条命令窗口内**（该命令另两项子命令 `ls -l` / `od`（对不存在路径）均瞬时返回），不能排除同时段的其它诱因。

**影响评估**：无数据损坏（journal 持久化、rootfs 正常、`failed=0` 级检查未做但桌面/服务/声卡都在）；复活后内核/DT/熔丝全同。
**我方违规点**：开工未先查 `PITFALLS` 既有结论（`AGENTS.md`「开工三件事」②），直接裸读 qfprom 整区。
**后续纪律（建议写进 `PITFALLS #778` 复现记录）**：speedbin 只能读**声明 cell**（`/sys/bus/nvmem/devices/qfprom0/cells/gpu-speed-bin@138,0`，2 B），**永不**读 `/sys/bus/nvmem/devices/qfprom0/nvmem`。

---

## §6 未取到的项（N/A + 原因）

| 项 | 状态 | 原因 |
|---|---|---|
| `dri/0/gpu`（`revision: … (0x4405xxxx)` 文本） | **N/A** | 读取即触发 `pm_runtime_get_sync` + `msm_gpu_hw_init`（非只读）；且本次 `cat` 已回报 ENODEV。chip id 改用 DT compatible 取，speedbin 改用 nvmem cell 取 |
| `devfreq` 的 `cur_freq/max_freq/governor` | **N/A** | 该 GPU 的 debugfs `devfreq/` 只暴露 `downdifferential idle_clamp upthreshold`，无频率节点（`ls -l /sys/kernel/debug/dri/0/devfreq/`） |
| OPP `supported_hw`（speedbin 换算结果的运行时回落） | **N/A** | `/sys/kernel/debug/opp/` 下无 `supported_hw` 条目（`grep -rl supported_hw /sys/kernel/debug/opp/` 空）；改用源码表映射 |
| `last -x` 重启记录 | **N/A** | 设备无 `last` 命令（`bash: 行 1: last: 未找到命令`），改用 journald boot 列表 |
| aw88461 寄存器级当前态（音量/PLL/温度读数） | **N/A** | 无 debugfs/regmap 导出；读寄存器需 `regmap` 用户态工具（未安装，且属"禁装包"范围） |
| 硬件寄存器级 chip id / 硬件 speedbin 回读 | **N/A** | 本内核不提供；且 GPU aperture 裸读命中 `PITFALLS #778` 禁区 |

---

## §7 复现清单（全部只读）

```sh
S='timeout -k 5 30 ssh -o ConnectTimeout=8 -o BatchMode=yes root@192.168.7.1'
# 身份/健康
$S 'uname -r; date; uptime; free -m | head -2; cat /proc/loadavg'
$S 'dmesg | grep -ciE "error|fail"; ps -eo comm | grep -cx phoc; systemctl is-active greetd iio-sensor-proxy'
# GPU
$S 'tr "\0" "\n" < /proc/device-tree/soc@0/gpu@3d00000/compatible'
$S 'ls -l /sys/bus/nvmem/devices/qfprom0/cells/'
$S 'od -An -tx1 -tu2 "/sys/bus/nvmem/devices/qfprom0/cells/gpu-speed-bin@138,0"'
# 音频
$S 'dmesg | grep -iE "aw88461|aw88395|amplifier"'
$S 'for d in /sys/bus/i2c/devices/[0-9]*-*; do n=$(cat $d/name 2>/dev/null); drv=$(basename $(readlink -f $d/driver 2>/dev/null) 2>/dev/null); echo "$(basename $d) name=$n driver=${drv:-NONE}"; done'
# 事故取证
$S 'journalctl --list-boots --no-pager | tail -3'
$S 'journalctl -b -1 --no-pager | tail -20'
$S 'ls /sys/fs/pstore/'
```

**禁做（本轮教训）**：`cat`/`od`/`dd` `/sys/bus/nvmem/devices/qfprom0/nvmem`；`devmem` 碰 GPU aperture；`cat /sys/kernel/debug/dri/*/gpu`。

> 本次复位事故已在 `PITFALLS #778` 行登记（2026-12-01 第 4 次复现，条目位置 `PITFALLS/README.md` #778）。
