# limbus KERNEL_VER 内核 A/B（T57 第三十二轮）：`A`/`B` 两臂**都 kill** ⇒ 通道证真、判据证伪

> 2026-12-06 19:01–19:29 CST。设备 TB322FC `HA2EXB0E`（`scripts/device-ctl who` 开工先确认在线；adb 一律 `-s 10.177.0.2:5555`，`MDX5T…` 未触碰）。
> 起点/终点都 = **生产 boot_b**（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）。上机手法 = **零写盘 `fastboot boot`**（4 次发件；无 `flash`/无 `--flash`、未动槽元数据）。
> 入口 = `scripts/limbus-localversion-ab-arm.sh`（单臂判据）+ `scripts/limbus-localversion-ab-window.sh`（上机窗口；本轮被 §6 边界 6 的孤儿门假阳挡掉后改手工同命令序列）。
> 件 = `out/limbus-localversion-ab-20261206/`（90 件；`arm-*` = 两臂原始读数，`*-build-*.log`/`04-config-AB-diff.txt` = 构建面，`20-fullhkr-A-and-B.txt` = 两发完整 `.hkr`）。

## 0. 结论行（按本轮**先写定**的判读规则三选一）

**第 2 条：A / B 两臂都 kill ⇒ `KERNEL_VER` 是 in-window 通道（证真），但不是判据（对 `Root_Detection` 不决定性）。**

- 判据面（同一条，T57 历轮不变）：launch 后 3 s 内是否出现 `E AppSealing: Kill Process [20059]` + 进程退出。
- **A 臂（只改 `CONFIG_LOCALVERSION`）**：`uname -r` = `7.3.6-generic-ga6726a2def8f`，`.hkr` 的 `KERNEL_VER` **逐字节 = 新串**（证明 app 真读到了新值），
  仍然 `Root_Detection=1` / `ErrCode=20059` / `Kill Process` 1 条（我们这代 pid 1830，init 后 **+86 ms** 判死）/ `hackingDetectedTimeFromLaunch=86`。
- **B 臂（同树、配置一字不改重编）**：`uname -r` = 在机串，`Root_Detection=1` / `20059` / `Kill Process` 1 条（pid 1826，+71 ms）/ `hackTime=81`。
- ⇒ 改 `uname -r` 的 LOCALVERSION 段**没有**让判定翻转；`KERNEL_VER` 只是「被读、被写进自家报告」，**不是**判据（或至少不是充分判据，见 §6 边界 1）。

预注册判读规则（本轮开工前即定，未事后改）：

```
A 不 kill 且 B kill ⇒ KERNEL_VER 是判据（或至少是必要项）
A/B 都 kill        ⇒ KERNEL_VER 是 in-window 但不决定性（通道证真、判据证伪）
A/B 都不 kill      ⇒ 先怀疑实验环境（cell/launch 未就绪），按 PITFALLS #854（ctl 单绿 = SKIP），不许当绿
```

## 1. A/B 对照表（逐字读数）

| 项 | **A 臂（改）** | **B 臂（阴性对照）** |
|---|---|---|
| `.config` 差异 | `CONFIG_LOCALVERSION="-generic"`（**唯一一行**；`diff` 见 §3.1） | 无 |
| 件 | `boot-A-localversion-generic.img`<br>sha `e7fce7e3…c8c9b713` | `boot-B-localversion-unchanged.img`<br>sha `f88d40cd…88b51fe` |
| 内核段 | 21 086 575 B（同树重编） | 21 087 481 B（同树重编） |
| **`uname -r`（实测）** | **`7.3.6-generic-ga6726a2def8f`** | **`7.3.6-debug-vk189-suspend-ga6726a2def8f`**（= 在机） |
| `/lib/modules/<UTS>` `.ko` | **1505**（本轮部署，见 §2） | 1505（在机原有，零部署） |
| boot_id（该臂启动） | `c22ed5be-52cb-4ce6-bf76-ff47ebc5dfca` | `721b113c-8e82-4fc2-aa19-5c0122dcea20` |
| **`.hkr KERNEL_VER`** | **`7.3.6-generic-ga6726a2def8f`** | `7.3.6-debug-vk189-suspend-ga6726a2def8f` |
| **`Root_Detection`** | **1** | **1** |
| **`ErrCode`** | **20059** | **20059** |
| `hackingDetectedTimeFromLaunch` | 86 ms | 81 ms |
| **`Kill Process [20059]` 条数（3 s 窗）** | **1** | **1** |
| 我们这代 pid 判死时刻（logcat） | pid 1830，AppSealing init 后 **+86 ms** | pid 1826，init 后 **+71 ms** |
| 进程退出（`pidof` 首空） | +2.9 s（19:22:58.435） | +2.7 s（19:26:43.382） |
| 有效 attempt | 第 2 次（第 1 次空发，见 §4） | 第 2 次（第 1 次空发，同因） |

`.hkr` 体积侧证（同一模板、只差那一串）：A 件 **752 B**、B 件 **764 B**，差 12 B = `7.3.6-generic-ga6726a2def8f`(28) vs `7.3.6-debug-vk189-suspend-ga6726a2def8f`(40)。

脚注：`.hkr` 的 `hackingDetectedTimeFromLaunch` 与 logcat 的「init→Kill」Δ 可差 ≤10 ms/一代（A 臂两者都是 86 ms；B 臂 logcat Δ=71 ms 而完整 `.hkr`=81 ms，因 AM 在 +0.5 s 又拉起过新一代）。判据只取「`Kill Process [20059]` 是否出现在我们这代 pid 上」，不取 Δ 的精确值。

## 2. 实验台面（A、B 只差一行 `.config`）

| 项 | 值 |
|---|---|
| 树 | `git worktree add --detach /tmp/t57-ab-20261206 a6726a2de`（= 生产内核的源码提交；生产树 HEAD 是 `eafc1e5b4`(tmp/wcn7861) 且被 D07 档在用，故用独立 worktree，不动共享 HEAD） |
| `.config` | 拷自生产树 `build/replay-20261129/pristine-7.3.6/.config`（326 784 B），A 臂只改第 44 行 |
| 编译入口 | **只** `KDIR=/tmp/t57-ab-20261206 bash scripts/build-kernel.sh …`（`kbuild()` 自带 `build-slot take/drop`；A 臂 `Image.gz dtbs modules`，B 臂 `Image.gz dtbs`） |
| UTS 自证 | `include/generated/utsrelease.h`：B = `7.3.6-debug-vk189-suspend-ga6726a2def8f`、A = `7.3.6-generic-ga6726a2def8f` |
| 符号守卫 | 两次都 `symbol guard OK: gcc_sm8750 / DSI bonded / rpmh` |
| boot.img | `bootimg-replace-kernel.py bootslot-b/boot_b.img <该臂 Image.gz>` ⇒ **ramdisk / dtb / cmdline 与生产件逐字节相同**，`--verify` 两发都 `only-kernel-differs` |
| A 臂模块 | `deploy-modules.sh --stage`（1505 `.ko`，20 MB tar）→ `--bundle --uts 7.3.6-generic-…` 部署（`DEPLOY_ANY_UTS=1`，因设备此时仍跑生产 UTS）；读回 `local=1505 device=1505 sample_sha_ok=1` |

## 3. 判据命令与逐字输出

### 3.1 `.config` 差异（A vs B，全树唯一差异）

```diff
--- 01-tree-config-baseline.txt
+++ 03-tree-config-A-changed.txt
@@ -41,7 +41,7 @@
 CONFIG_INIT_ENV_ARG_LIMIT=32
 # CONFIG_COMPILE_TEST is not set
 # CONFIG_WERROR is not set
-CONFIG_LOCALVERSION="-debug-vk189-suspend"
+CONFIG_LOCALVERSION="-generic"
 CONFIG_LOCALVERSION_AUTO=y
 CONFIG_BUILD_SALT=""
```

值的选择理由：`-generic` 是内核侧最中性的发行版惯例串（没有品牌、没有调试标记），且满足 r36 §4 提的「不含 `debug`/`vk189`/`suspend`」；
`CONFIG_LOCALVERSION_AUTO=y` 保持不变 ⇒ 两臂都带同一个 `-ga6726a2def8f`，**`g<sha>` 段原样保留**（见 §6 边界 2）。

### 3.2 A 臂（`uname -r` = `7.3.6-generic-ga6726a2def8f`）

```text
# arm-A-generic-01-identity.txt
# uname -r        = 7.3.6-generic-ga6726a2def8f
# boot_id         = c22ed5be-52cb-4ce6-bf76-ff47ebc5dfca
# ko in module dir= 1505
# slot_suffix     = androidboot.slot_suffix=_b
# supervisor sha  = a14e9b3446f6862c7493ed2923a0ae2dae9ab16d75e7461c0850b17cbbe81c9f
# cell.json sha   = 5f79410938f4b0487ef4d24cf0dad655bc5fe9073faeec01b69e606c620c0438
# cell status     = cell u1001 is running from /etc/droidloom/cell.json; Android is ready

# arm-A-generic-05-judge-attempt2.txt（pid 对号：1830）
12-06 11:22:55.059  1830  1830 D AppSealing: [JAVA] AppSealingLoader ...........................................
12-06 11:22:55.068  1830  1830 I AppSealing: Initiate AppSealing Security : ARM64 (Core Version = C220605-002)
12-06 11:22:55.154  1830  1853 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]
# Kill Process lines total = 1

# arm-A-generic-06-survival-attempt2.txt
--- rep 1 19:22:56.169 pidof=[1830 1845]
...
--- rep 7 19:22:58.435 pidof=[]
--- t+15s pidof: []   --- t+35s pidof: []   --- t+65s pidof: []
```

A 臂**完整** `.hkr`（`20-fullhkr-A-and-B.txt`，mtime 19:23:58，即判定后 ~60 s 由同一代落盘）：

```text
createdTime$%^2026-12-06 11:23:58AM GMT
Root_Detection$%^1
Emulator_Detection$%^
KERNEL_VER$%^7.3.6-generic-ga6726a2def8f      ← app 读到的就是 A 臂的新串
ErrCode$%^20059
msg$%^[20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0
hackingDetectedTimeFromLaunch$%^86
```

### 3.3 B 臂（配置不改，同树重编）

```text
# arm-B-control-01-identity.txt
# uname -r        = 7.3.6-debug-vk189-suspend-ga6726a2def8f
# boot_id         = 721b113c-8e82-4fc2-aa19-5c0122dcea20
# ko in module dir= 1505

# arm-B-control-05-judge-attempt2.txt（pid 对号：1826）
12-06 11:26:40.080  1826  1826 I AppSealing: Initiate AppSealing Security : ARM64 (Core Version = C220605-002)
12-06 11:26:40.151  1826  1849 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]
# Kill Process lines total = 1

# 完整 .hkr（mtime 19:27:14）
Root_Detection$%^1
KERNEL_VER$%^7.3.6-debug-vk189-suspend-ga6726a2def8f
ErrCode$%^20059
hackingDetectedTimeFromLaunch$%^81
```

## 4. 一条方法学发现：`droidloomctl launch` 会「空发」⇒ 两臂各作废一次 attempt

两臂的 attempt 1 都出现「`droidloomctl launch` 打印 `launched … task=N`，但**没有**新进程、没有 AppSealing 行、没有新报告」。
本轮判据采脚本因此把「有效 attempt」定义成 **pid 抓到 + 出现 mtime > launch 时刻的新报告**（`scripts/limbus-localversion-ab-arm.sh` 文件头），两臂同一规则、每次 attempt 全量留痕：

| 臂 | attempt 1 | attempt 2 |
|---|---|---|
| A | 19:17:39 launch，pid 从未出现、无新报告 ⇒ **无效**（`arm-A-generic-04-launch-attempt1.txt` + `05-logcat-appsealing-attempt1.txt`：整个 buffer 只有 cell 启动时的 GMS job 那一代 11:16:59） | 19:22:55 起 **有效** |
| B | 19:11:38 launch，同上 **无效**（`11-window-B-runlog2.txt`） | 19:26:40 起 **有效** |

配套：判据一律**按 pid 对号**取 logcat 行，不用 cell 时钟（实测 cell 与宿主有 0–40 s 漂移：`arm-A-generic-01-identity.txt` 里 host 19:22:46 / cell 11:22:05）。
另：`.hkr` 的**完整版**是判定后 ~60 s 才落盘（A 件 19:23:58、B 件 19:27:14），判定窗口内只有 164 B 的 `.so.hkr`（仅 GUID/ErrCode/msg）⇒ **不能**只看「launch 后立刻出现的最新 `.hkr`」。

## 5. 流程证据（零写盘 / 回程 / 收尾）

| 项 | 证据 |
|---|---|
| `fastboot boot` 4 发 | B run1（19:09）、A run1（19:16）、A run2（19:22）、B run2（19:26）；全部 `Sending 'boot.img' OKAY / Booting OKAY` |
| 零写盘 | 回程后 `sha256sum /dev/disk/by-partlabel/boot_b` = **`7bb214c437061dfeb8ae5b3b96eaae8e8ee795053e3f7a3378ce5fc5382bb3bd`**，与 `DEVICE/README.md` §1.1 现态（vk200）**逐字节相同**（本轮未写任何分区） |
| 槽 | `qbootctl -m` → `SLOT _b: Marked boot successful`（全程 `_b`） |
| **回程（终态）** | `uname -r` = **`7.3.6-debug-vk189-suspend-ga6726a2def8f`**、`boot_id` = **`0e9da951-8b0b-49b1-abe1-4cdfd100bafe`**、`slot_suffix=_b`、uptime 34 s |
| 中间回程 | B run1→`245bfef9…`、A run1→`140ff37e…`、A run2→`fc7b3313…`（`13/14/16-return-*.txt`）；每次 sysrq-b 都回到生产核 |
| 设备态 | 4 次启动全程 `droidloom-supervisor` sha `a14e9b34…`、`cell.json` sha `5f794109…` 不变（未换 supervisor、未改 cell.json） |
| 收尾 | `scripts/check-doctor.sh --fast` **FAIL=0**；报告落盘前 WARN=4、落盘后 **WARN=3 = 基线**（见 §5.1）；`resolve-activity` 可解析、cell `Android is ready` |
| 注 | 设备侧唯一「写」= A 臂的 1505 个 `.ko` 部署到 `/lib/modules/7.3.6-generic-ga6726a2def8f`（**rootfs 文件**，不是分区写入）+ 从生产模块目录复制 `modules.order/builtin/builtin.modinfo` 三个元数据文件过去后 `depmod -a`（`09-moddeploy-A.txt`，`depmod_rc=0`，`1505` 个 `.ko`）；cell 内仅 `am force-stop` 清态 |

### 5.1 WARN 归类（开工基线 WARN=3 → 中途 WARN=4 → 报告落盘后 WARN=3）

增量 = `gate 23 out/ 造件账本门`：「触发 13 → 14」，因本轮新加两件 85 MB boot.img 时**报告还没写**。本报告落盘后该件被引用（文件名 + sha 都在 §1），属**本轮可修**——
复跑（`out/limbus-localversion-ab-20261206/91-doctor-final2.txt`）= **FAIL=0 / WARN=3**（回基线；gate 23 仍触发 14 个、WARN 1 + 豁免 1，与基线同型）。

## 6. 边界与残余（不得当判据用）

1. **本发只否证了 `KERNEL_VER` 的后缀段**：A 臂改的只是 `CONFIG_LOCALVERSION`（`-debug-vk189-suspend` → `-generic`），**版本数值段 `7.3.6` 未动**（要动它得改 `Makefile` 的 `VERSION/PATCHLEVEL`，属另一发）。所以严格说法 = 「同一数值段下，LOCALVERSION 后缀不是判据」；「探测器是否比较数值段」**仍未测**。
2. `CONFIG_LOCALVERSION_AUTO=y` 未动 ⇒ 两臂都带 `-ga6726a2def8f`。A 臂的串因此仍含 `g<sha>`（任务书列的「零售机不像」token 之一）——这是「只改一行 `.config`」硬约束的直接代价，已如实登记。
3. B 臂内核 ≠ 生产件逐字节：生产 vk200 = `a6726a2de` + fork-local `arm-smmu preserve-mask` 补丁（该补丁只在已删的 `/tmp/t82pm-build` 里，未入树）；本轮两臂都是**pristine** `a6726a2de` ⇒ A/B 之间仍是单变量，但与生产件的差 = 22 行 `SMR mask … out of range` 类 dmesg 噪声（vk199 时期的已知态）。该差异**同时**作用于两臂。
4. 每臂 1 次有效 launch（attempt 2）；无分布主张。cell 与宿主时钟有 0–40 s 漂移 ⇒ 判据一律按 pid 对号。
5. `.hkr` 完整版延迟 ~60 s 落盘 ⇒ 判定窗内只有 `.so.hkr`（164 B）；只看「最新 `.hkr`」会误判成「没有新报告」（本轮 A run1、B run1 都踩到）。
6. `scripts/to-fastboot.sh --boot` 的 #658 孤儿门会**自匹配**：`fborphans()` 是 `pgrep -fc '[f]astboot'`，而调用链自身的命令行里就含 `fastboot`（`to-fastboot.sh` 自带）⇒ 本轮 19:09 那次被误判「本机有 4 个 fastboot 进程」并中止（`10-window-B-runlog.txt`），随后手工执行同命令序列（`10b-window-B-manualboot.txt`）。**待登记 PITFALL 候选**（本次只记录，不改脚本）。

## 7. 下一步（一句）

`KERNEL_VER` 后缀段已判**非判据**（§0 第 2 条）；不建议再投 `LOCALVERSION`/镜像串变体，也不建议做 C 臂（A/B 已能分层）。
若父代理仍要收口 uname 面，唯一未测变量 = **版本数值段**（改 `Makefile` `VERSION`，第二发，成本同本轮、风险 = 7.3.x 与在机模块树 vermagic 全不同）；否则 limbus 线按 r36 结论收口，转 T57 台账里「libbinder/判定线程重编镜像（超 2026-11-28 裁决）」这一格重新裁决。

## 8. 复跑

```sh
# 上机（每臂：零写盘）
ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'   # 等 fastboot
timeout -k 2 300 fastboot -s HA2EXB0E boot out/limbus-localversion-ab-20261206/boot-A-localversion-generic.img
scripts/device-ctl wait-ssh 300
scripts/device-lock.sh -w 900 bash scripts/limbus-localversion-ab-arm.sh A-generic
ssh elden-root 'sync; echo b > /proc/sysrq-trigger'                     # 回生产 boot_b
# 复看读数
bash scripts/check-doctor.sh --fast | tail -1      # 期望 FAIL=0

# 构建面复现（树 a6726a2de + 生产 .config，A 臂只改 CONFIG_LOCALVERSION）
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/t57-ab-20261206 a6726a2de
cp build/replay-20261129/pristine-7.3.6/.config /tmp/t57-ab-20261206/.config
KDIR=/tmp/t57-ab-20261206 bash scripts/build-kernel.sh Image.gz dtbs        # B 臂
sed -i 's/^CONFIG_LOCALVERSION=.*/CONFIG_LOCALVERSION="-generic"/' /tmp/t57-ab-20261206/.config
KDIR=/tmp/t57-ab-20261206 bash scripts/build-kernel.sh Image.gz dtbs modules # A 臂
python3 scripts/bootimg-replace-kernel.py bootslot-b/boot_b.img /tmp/t57-ab-20261206/arch/arm64/boot/Image.gz -o /tmp/boot-A.img
```

## 9. 指针

- 本轮件：`out/limbus-localversion-ab-20261206/`（`arm-A-generic*`、`arm-B-control*`、`04-config-AB-diff.txt`、`02/05-build-*.log`、`08/09-mod*`、`10…19-window-*`、`20-fullhkr-A-and-B.txt`、`90-doctor-final.txt`）
- 判据脚本：`scripts/limbus-localversion-ab-arm.sh`（单臂，含有效性规则）、`scripts/limbus-localversion-ab-window.sh`（上机窗口；`--boot` 路径被 §6.6 的孤儿门挡）
- 上游背景：`reports/limbus-r36-20261206.md`（§0/§4 = 本轮的立项依据）、`TASKS/next/T57.md`（台账）
- 构建件身份：`boot-A-localversion-generic.img` sha `e7fce7e3…c8c9b713`、`boot-B-localversion-unchanged.img` sha `f88d40cd…88b51fe`
