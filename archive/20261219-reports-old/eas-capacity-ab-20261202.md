# sm8750 EAS 上机 A/B：`capacity-dmips-mhz` 真的打开 EAS 了吗（2026-12-02）

> 设备 **U1**（TB322FC / elden，SN `HA2EXB0E`）· 在机内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`
> （树 `build/replay-20261129/pristine-7.3.6`，HEAD `a6726a2de`）· 全程只 `fastboot boot` **零写盘**
> （不刷任何分区、不动 slot、不用 kexec）· 补丁 `patches/upstream/sm8750-eas-capacity-20261202/0001-*.patch`
> 判据出处 `archive/20261219-reports-old/sm8750-eas-capacity-prep-20261202.md` §1.2–§1.3
> 日志 = `runs/autotest-20261202T035759Z-easab-ctl/`（+ 另外 5 个目录，见 §6）

## 0. 一句话结论

**属性确实把 EAS 打开了**：加 `capacity-dmips-mhz` 后 `sched_energy_aware` 从**读空（0 字节）**变成 **`1`（2 字节）**，
`cpu_capacity` 从八核 **1024** 变成 **cpu0-5 = 884 / cpu6-7 = 1024**，与备料报告的推算**逐位吻合**（884 = ⌊1024×3532800/4089600⌋）。
两组 boot.img **内核载荷 sha 完全相同**（`d3fb67f4…`）⇒ 这是**只换 DTB 的 A/B**，结论不因内核二进制差异而降级。

## 1. 件：两组 boot.img 与差异证明

两组镜像同源同 ramdisk，**唯一差异 = DTB 里的 8 条 `capacity-dmips-mhz`**：

| | 对照 `boot-elden-easab-ctl-full.img` | 加属性 `boot-elden-easab-cap-full.img` |
|---|---|---|
| 镜像 sha256（O_DIRECT 直读） | `06fa9edb8f85e34381e5a2fcbc1f1610489d89620dfe826467c80268b8e54252` | `1042e646e930580a1d8be8d5921d6a6a8d9b9f82924a58c4f4cabef9f8d9bebd` |
| 大小 | 85 848 064 B | 85 848 064 B |
| 内核载荷 sha256 | `d3fb67f42701a6ce2c8a79ee3c3bd66a9592ef11aa3b542a746e89a87ca09b73` | **同左（相同）** |
| ramdisk sha256 | `17cbcab1dc1ed16515bcf72fd458ed3fb7b3d7ffff78687c1a427a3e85648d77`（`out/initramfs-full-elden.cpio.gz`，含 `/lib/firmware`） | **同左（相同）** |
| DTB sha256 | `8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968` | `53245df36b5930a522e60315543654736f79a3178b6b00c982677a7b28ea910c` |
| cmdline | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b` | 同左 |

- cmdline 末段含 `elden_root=LABEL=linux`（`autotest-cycle.sh` 预检通过；`androidboot.slot_suffix=_b` 由 `build-boot.sh` 固定在末尾，是现有口径，未改）。
- **DTB 差异的唯一性（`dtc -I dtb -O dts` 反编译后 `diff` = 16 行 = 8 个 `+` 及其 hunk 头）**：8 个 CPU 节点各多
  `capacity-dmips-mhz = <0x400>`（1024），**没有任何其它节点/属性被顺带改动**。DTB 153 136 → 153 283 B（+147 B）。
- **只重编 DTB**：树副本里 `git apply` 补丁后只跑 `make ARCH=arm64 -j8 qcom/sm8750-lenovo-elden.dtb`（2.8 s，只出 `DTC` 一行），
  内核 `Image.gz` 直接用该树同配置产物（UTS = `…ga6726a2def8f`，与在机内核同源同串）。取完两个 DTB 后把副本的 `sm8750.dtsi` `git checkout` 还原，
  让 `scripts/assert-kernel-sane.sh` 的「UTS 对齐」闸门按干净树判（否则副本被记成 `-dirty`，闸门会拦）——两件镜像的 `[assert] ✅ 内核闸门通过` 均在此条件下拿到。
- slim-ramdisk 版另有 `boot-elden-easab-ctl.img`（`baaf4bc5…`）/`boot-elden-easab-cap.img`（`d54963ee…`），用于 §3 的复现实验。

## 2. A/B 读数（正式组：`initramfs-full` 全量 ramdisk，DSP 在线）

同一套探针 `probes/eas-capacity-ab.sh`（POSIX sh，只读），同一 settle 口径（`--settle 200 --settle-min 150`，实测两次都 `systemd=running` @150 s）：

| 读数 | 对照（无属性） | 加属性 | 判据 |
|---|---|---|---|
| `uname -r` | `7.3.6-debug-vk189-suspend-ga6726a2def8f` | 同 | 同源 |
| live DT `cpu@0/capacity-dmips-mhz`（原始字节 hex） | **缺（空）** | **`00000400`** = 1024 | DTB 真的生效 |
| `/proc/sys/kernel/sched_energy_aware` | **0 字节（读空 = 内核「不可用」分支）** | **2 字节，值 `1`** | 主判据 |
| `cpu_capacity` cpu0-5 | 1024 1024 1024 1024 1024 1024 | **884 884 884 884 884 884** | 主判据 |
| `cpu_capacity` cpu6-7 | 1024 1024 | **1024 1024** | 主判据 |
| `sched_energy_aware` 复读（探针末尾） | 0 字节 | 2 字节 | 不随负载漂 |
| `cpu_capacity` 复读（cpu0/5/6/7） | 1024/1024/1024/1024 | 884/884/1024/1024 | 不随负载漂 |
| `time_in_state` policy0（60 s 差分，16 档） | 总 6 002 tick；最高 `556800`×5 498；均值 **643 379 kHz** | 总 5 998 tick；最高 `556800`×5 558；均值 **661 823 kHz** | 见 §5 |
| `time_in_state` policy6（60 s 差分） | 总 6 000 tick；最高 `1017600`×5 966；均值 **1 035 008 kHz** | 总 6 004 tick；最高 `1017600`×5 984；均值 **1 020 017 kHz** | 见 §5 |
| `current_now` 3×60 s（µA，原始带符号） | `+861000` `+777000` `+783000`；均值 **+807 000**，σ **38 262** | `+786000` `+726000` `+743000`；均值 **+751 667**，σ **25 250** | 充电 CC/CV 主导，见 §5 |
| `voltage_now` / 电池 `status` / `capacity` | 4 422 000 µV / `Charging` / 95 % | 4 420 000 µV / `Charging` / 100 % | 见 §5 |
| `cpuss-0-0` 温度（`thermal_zone13`） | 起 42.3 ℃ → 末 36.9 ℃ | 起 41.9 ℃ → 末 38.0 ℃ | 见 §5 |
| 背光 `brightness`（前 → 后，`max=4095`） | 1024 → **1024（一致）** | 1024 → **1024（一致）** | 屏幕全程亮，未熄 |
| governor policy0/policy6 | `schedutil` / `schedutil` | 同 | 未被人为改动 |
| `dmesg` 严格 trace 计数（`Call trace:\|BUG:\|Oops:\|kernel panic`） | 未采（探针未收该字段） | 0（收尾在机复查 `strict_traces=0`；探针里一个 5 的读数是 `ramoops`/`loglevel` 的假阳性） | 无 oops |
| `systemctl --failed` | 未采（探针未收该字段） | 0（收尾复查 `is-system-running=running`，failed=0） | — |

补充三条「EAS 真开」的正向佐证（收尾时在 cap-full 那次 boot 上只读复查）：

- `sched_energy_aware` 在 **uptime 486 s** 时仍为 `1`、capacity 仍 `884×6/1024×2`（不是只在探针那一刻成立）。
- `/sys/kernel/debug/energy_model/` 下有 **`cpu0` 与 `cpu6` 两个 perf domain**，逐频 cost 齐全
  （cpu0@3532800 → cost 3806；cpu6@4089600 → cost 5739）——EAS 需要的 EM 侧就绪。
- 归一化算式核对：`1024 × 3532800 / 4089600 = 884.44 → 884`，与实测**逐位一致**；备料 §1.3 的推算无需修正。

> 说明：对照组 `DMESG_FALLBACK_1024=0` 是**预期**而非异常 —— 7.3.6 `drivers/base/arch_topology.c:307-313` 只在
> 「部分核给了属性」时打 `partial information: fallback to 1024`；八核全缺属性走的是静默分支。所以这条计数不是判据，
> 不要用它判 EAS 开关。加属性组的 0 只说明「没有落到 partial-fallback」，与 884/1024 的实测一致。

## 3. 复现组：slim ramdisk（`initramfs-slim`）同样结论

先按任务默认走 `initramfs-slim`（1 MB）各跑一轮，两组独立复现了同一判据（对照 `EA=0`/八核 1024；加属性 `EA=2`/`884×6+1024×2`，
live DT `00000400`），说明结论不依赖 ramdisk 选择。但 slim ramdisk 下 **`current_now` 全程 `-EAGAIN`**（`ucsi=0`、`adsp/cdsp state=offline`、
`dmesg: Direct firmware load for qcom/sm8750/adsp.mdt failed with error -2`）——
这是 **PITFALLS #390** 的原样指纹（`initramfs-slim` 不含 `/lib/firmware` ⇒ `q6v5_pas` 在 switch_root 前拿不到固件 ⇒ DSP 永久离线 ⇒ battmgr 全属性 EAGAIN），
两组**同等缺失**，不是 A/B 差异。因此电流判据改用 full ramdisk 重跑（= §2 正式组）。

| slim 组（各 1 轮） | 对照 | 加属性 |
|---|---|---|
| `sched_energy_aware` | 0 字节 | 2 字节（`1`） |
| `cpu_capacity` | 八核 1024 | 884×6 / 1024×2 |
| `current_now` | NA（EAGAIN） | NA（EAGAIN） |
| `time_in_state` policy0 均值 | 623 814 / 679 704 kHz（r3 / r2） | 642 678 kHz |

## 4. 设备最终状态

- **留在 Linux（`--stay-linux`）**：最后一次投放的是 `boot-elden-easab-cap-full.img`（RAM 内核，**零写盘**）,
  当前 `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`systemctl is-system-running` = `running`，`--failed` 空，
  `sched_energy_aware=1`、`capacity 884×6/1024×2`、根 `/dev/sda17`、`ENOSPC`/panic 均无。SSH 通道正常（`root@192.168.7.1`）。
- **没有任何分区被写**：整轮只有 `fastboot boot`（+ `reboot bootloader` 回到 BL 再投放）。掉电/重启即回 `boot_b`（vk189，`/boot/vmlinuz-7.3.1-…`），安全。
- 构建槽位已释放（见 §6），临时树副本 `build/eas-ab-20261202/tree`（→ `/home/xuqianhui/elden-cache/build/…`，不在仓库内）保留供复核。

## 5. 诚实边界

1. **每个组只有 1 轮**（正式组 1+1，slim 复现组 1+1）。`sched_energy_aware` 与 `cpu_capacity` 是 **boot-time 决定、不随负载漂移**的量
   （§2 末尾 486 s 复读一致），所以单轮足够判开关；但 `time_in_state` / 电流 / 温度三类是**快变量**，单轮不足以给统计结论。
2. **电流行不能当 EAS 的能耗结论**：两次都是 `status=Charging`，`current_now` 是**充电电流**（正值 = 灌进电池），由充电器 CC/CV 阶段主导；
   两组的 SOC 不同（95 % vs 100 %，对照组落在 CC 段、加属性组已进 CV 段）+ 两次采样相隔 8 min 就从 95 % 到 100 % 本身就说明充电功率在变。
   探针末尾单点复读 `CUR0` 也从 1 117 000 跳到 739 000 µA —— **±30 % 的漂移与组别无关**。要判 EAS 的能耗效果，必须换成
   **固定负载 + 断电（放电）工况**（或 `power_now` 积分），不是本次 A/B 的射程。
3. **`time_in_state` 差异也不是 EAS 效果**：系统处于 idle（对照组 policy0 91.6 % 时间在 556.8 MHz、policy6 99.4 % 在 1 017.6 MHz），
   EAS 改的是「同样的活放到哪个核」，不改总工作量；两组均值差 ±3 % 落在单轮噪声内。要看出 EAS 的落核差异，需要可控负载（如 `stress-ng` 定频定载）并读 `sched_stat`/`util_est`。
4. **温度**：`cpuss-0-0` 起始 41.9–42.3 ℃（上一轮刚跑完的余温），末值 36.9–38.0 ℃，两组差 1.1 ℃，同样在单轮噪声内。
5. **背光与屏幕状态**被强制对齐（前后都 1024），但**未校验 DSI 画面内容**（未截图）；`--settle-min 150` 只保证 `systemd=running`。
6. 本轮 DTB 取自 **7.3.6 树**（在机内核同源），上游提交仍以 `v7.4-rc5` 为基线（补丁在 7.3.6 上 `git apply` 有 1 行偏移，8/8 hunk 成功）；
   「值是否等于真实 DMIPS/MHz 之比」**未验证**（没跑 Dhrystone）。本次只证明「加了属性 ⇒ EAS 开、capacity 按 fmax 比例分」，**不证明数值最优**。
7. 仓库里同时有别的 agent 在写 `patches/upstream/sm8750-battmgr-silent-success-20261202/` 等件（本轮未触碰、未引用）。

## 6. 复现与日志

```sh
# 1) 树副本 + 只重编 DTB
cp -a build/replay-20261129/pristine-7.3.6 build/eas-ab-20261202/tree
cd build/eas-ab-20261202/tree && git apply <补丁> && make ARCH=arm64 -j8 qcom/sm8750-lenovo-elden.dtb
# 2) 两件镜像（内核载荷两件相同，只差 DTB）
KDIR=…/tree KERNEL_IMG=…/Image-control.gz DTB_FILE=…/dtb-{control,capacity}.dtb \
  RAMDISK_KIND=full VERSION=easab-{ctl,cap}-full bash scripts/build-boot.sh
# 3) 上机（零写盘，BL ⇄ fastboot boot 闭环）
scripts/autotest-cycle.sh --image out/boot-elden-easab-<组>-full.img \
  --test probes/eas-capacity-ab.sh --rounds 1 --test-timeout 900 --boot-timeout 240 \
  --settle 200 --settle-min 150 --label easab-<组>-full [--stay-linux]
```

| 用途 | 日志目录 | 镜像 sha |
|---|---|---|
| 对照（slim，电流 NA） | `runs/autotest-20261202T035759Z-easab-ctl`（settle 90 s，systemd=starting）、`…T040510Z-easab-ctl-r2`、`…T042311Z-easab-ctl-r3` | `baaf4bc5…` |
| 加属性（slim） | `runs/autotest-20261202T041319Z-easab-cap` | `d54963ee…` |
| **对照（正式，full）** | `runs/autotest-20261202T043431Z-easab-ctl-full` | `06fa9edb…` |
| **加属性（正式，full）** | `runs/autotest-20261202T044230Z-easab-cap-full`（`--stay-linux`） | `1042e646…` |

manifest：`out/boot-elden-easab-{ctl,cap}[-full].manifest`。构建槽位 `115524-2020371-y700-elden_eas-capacity-ab`（`-j8`）在 12:54 收尾时已不在 `build-slot list`
（take @11:55，1800 s TTL 到期自动释放；`build-slot drop` 回「找不到槽位」= 已释放）。

## 7. 对上游件的意义 / 下一步

- `patches/upstream/sm8750-eas-capacity-20261202/0001-*.patch` 的**行为判据成立**（EAS 从不可用变可用），
  可把本报告 §2 表当作 commit message / cover 里「已实测」的证据；但**数值依据仍是同族惯例**，Dhrystone 未做。
- 若要提交，仍需 `TASKS/README.md` §7 的投递批准流程（本轮不发信、不 commit）。
- 想验证「EAS 真的更省电」的下一步：固定负载（`stress-ng --cpu 8 --cpu-load 50` 或固定 `perf` 跑分）+ **拔充电器放电**工况，
  两组各 ≥3 轮，比 `current_now` 均值/`energy_model` 预测；这才是 §5 第 2 条指出的缺口。
