# T134 ② ramoops 扩容 + panic 样本 — 出件与上机报告 2026-12-14

> 对象：在役内核线 `v7.4-base`（`~/elden-cache/wt/lts-74` @ `06781135f` + 18 枚本地件 + PON 导出 `2608d44d7b81`），
> 设备 `root@192.168.7.1`（elden / TB322FC / HA2EXB0E，USB-NCM）。
> 本 lane 目录 = `out/kernel-r98/`（worktree `wt`、objdir `obj`、门 `gate.sh`、打包 `make-boot-img.sh`、设备脚本 `device-test.sh`、
> 取证模块源码 `probe/`，已另入库到 `scripts/ramoops-forensics/`）。
> 一句话结论：**DT 的 0 字节 dump 区是真 bug，已修并上机生效；但 ramoops 在本机跨复位不可用（实测 131 072 B 里 34 % 字节被改坏）⇒
> panic 现场仍然留不住，T134 ② 的正确路线要改成「UFS 落地（pstore/blk）」而不是继续在 ramoops 上加尺寸。**

## §0 一页读数

| 项 | 读数 |
|---|---|
| 改动面 | **1 文件 1 处**：`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 的 `reserved-memory/ramoops@c2000000`；提交 `439f5f334b2b`（detach 自 `2608d44d7b81`），无 C 代码改动 |
| DT 改动 | `record-size = <0x100000>` 新增；`console-size` 保持 `0x200000`（原报告写的 8 KiB 是旧件，实测在役就是 2 MiB）；`pmsg-size` `0x200000` → `0x100000` |
| 修掉的真 bug | 旧配置 4 MiB 区 = console 2 MiB + pmsg 2 MiB ⇒ `dump_mem_sz = size - console - ftrace - pmsg = 0` ⇒ `max_dump_cnt = 0`，**dmesg/oops/panic 区根本没建**（`/sys/module/ramoops/parameters/record_size = 0`）。不是「缓冲区太小」，是**一个字都存不了** |
| 镜像 | `out/kernel-r98/boot-elden-ramoops.img` = 86 257 664 B，sha256 `58d121e8…813e03eb`（O_DIRECT）；UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g439f5f334b2b`；已写 boot_b 并冷启（在役） |
| 回滚件 | `out/kernel-r97/boot-elden-pon.img`（vk207，sha `3864137d…be6adf`，即写盘前的 boot_b 内容，96 MiB 分区镜像需重签后写）＋ `out/kernel-r97/rollback/boot_b-pre-pon-20261214.img` |
| 门 | `bash out/kernel-r98/gate.sh` → PASS=3 FAIL=0；`--with-dtbs` 见 §2 |
| 模块 | `out/kernel-r98` 编译 1518 枚，`deploy-modules.sh --bundle` 部署到 `/lib/modules/<新 UTS>`，verify local=device=1518 |
| 上机（零写盘） | `fastboot boot` 起新核，`record_size=1048576 console_size=2097152 pmsg_size=1048576`，`systemctl --failed` 空 |
| 上机（写盘） | `flash-b --reboot` 写 boot_b，读回 sha 一致，冷启回来 UTS 正确 |
| **panic 样本** | panic 确实发生（宿主 relay 记到 `sysrq: Trigger a crash`；ramoops 里留了 dump 头 `=%9=1797221856.1…-C`），**但复位后取不回**：头部被改坏、deflate 载荷解不开、`start/size` 读成 0 0 ⇒ pstore 判「existing empty buffer」，不导出 |
| **根因（实测）** | 本机**每次复位都是 ABL 冷启动**（`ddr_init = 1 cold boot`，含 `systemctl reboot` 与 panic 自动重启）⇒ ramoops 所在的 `0xc2000000` 物理区不保内容。受控实验：往该区写 131 072 B LCG 图案 → 一次 `systemctl reboot` → 读回 **44 723 B 错（34.1 %）、57 506 bit 错、首个坏字节在偏移 1** |
| PON 对照 | panic 自动重启后的 PON 读数与「干净重启」**完全相同**（`reason1/2/3=0x0 warm_reset=0x0 fault1/2=0x0`、`rt_sts=0x10`）⇒ ① 的位解码无法区分 panic 复位 |

## §1 改了什么、为什么

`sm8750-lenovo-elden.dts`：

```diff
 		ramoops@c2000000 {
 			compatible = "ramoops";
 			reg = <0 0xc2000000 0 0x400000>;
-			console-size = <0x200000>;
-			pmsg-size = <0x200000>;
+			record-size = <0x100000>;
+			console-size = <0x200000>;
+			pmsg-size = <0x100000>;
 			no-map;
 		};
```

推导（`fs/pstore/ram.c` `ramoops_probe()`）：

```c
dump_mem_sz = cxt->size - cxt->console_size - cxt->ftrace_size - cxt->pmsg_size;
ramoops_init_przs("dmesg", ..., dump_mem_sz, cxt->record_size, &cxt->max_dump_cnt, ...);
```

旧值 `4 MiB - 2 MiB - 0 - 2 MiB = 0` ⇒ `ramoops_init_przs()` 里 `if (mem_sz == 0 || record_size == 0) { *cnt = 0; return 0; }`
⇒ `cxt->dprzs == NULL` ⇒ `ramoops_pstore_write()` 对 `PSTORE_TYPE_DMESG` 直接 `return -ENOSPC`。
**这就是「pstore 空 ⇒ 没 panic」这条推断一直不成立的机制**（原报告只猜到「8 KiB 太小，被冲掉」，实情是 0 字节）。

新布局：dump 1 MiB（1 条记录）+ console 2 MiB（保持）+ pmsg 1 MiB = 4 MiB，正好装进原 reg。
console 之所以保持 2 MiB：在役就是 2 MiB，缩它等于拿掉唯一在用的通道；pmsg 历史最大用量 666 B，缩到 1 MiB 无风险。

## §2 门读数

```
$ bash out/kernel-r98/gate.sh ; echo GATE_RC=$?
=== G1: lane dtb node ===
    reg=[0 c2000000 0 400000] record-size=100000 console-size=200000 pmsg-size=100000
[gate] G1  PASS  record/console/pmsg fit the 4 MiB region (dump zone 1 MiB)
=== G1b: negative control (in-service vk207 dtb) ===
    reg=[0 c2000000 0 400000] record-size=none console-size=200000 pmsg-size=200000
    rc=1 (expected non-zero: dump zone was 0 bytes)
[gate] G1b  PASS  base dtb correctly rejected
=== G2: kernel image identity vs vk207 ===
    uts=…-g439f5f334b2b size=65364480 diff_bytes=212
[gate] G2  PASS  DT-only: same image size, diff <= 1 KiB of version/build metadata
== r98 T134 ramoops gate: PASS=3 FAIL=0 SKIP=0 ==
GATE_RC=0
```

- **G2 的判别力**：镜像不可能逐字节相同（UTS 串里嵌 commit sha）。所以判据换成「解压后 Image 体积相同 + 差异字节 ≤1 KiB」，
  并落 `out/kernel-r98/g2-diff.txt`（逐字节偏移）。本次 212 B：12 B 的版本串出现 8 次、build-id 20 B、kernel banner 里的
  `#17`/时间戳、bootconfig 里的 build 时间戳。真改了 C 代码会移动 MB 级，不会只剩 212 B。
- `--with-dtbs`（`out/kernel-r98/gate-dtbs.sh`，新 defconfig objdir + `CHECK_DTBS=1`）未纳入本轮收尾：本轮 DT 只加一个
  `record-size`（`ramoops` binding 里已有的属性），不引入新 phandle/reg 变化；`out/kernel-r98/g3-*` 目录未生成即 `SKIP`（诚实 SKIP，不算绿）。

## §3 上机过程（全部实测，非计划）

```
1) fastboot boot（零写盘）   out/kernel-r98/device-test.sh phase1   → 起核，UTS g439f5f334b2b
2) 参数核对                phase2  → record_size 1048576 / console 2097152 / pmsg 1048576，dmesg 无 ramoops 报错
3) 写 boot_b               scripts/flash-b.sh out/kernel-r98/boot-elden-ramoops.img --reboot
                                  → 96 MiB 镜像、分区 96 MiB、读回 sha c522bdff…（签名后口径一致）
4) 冷启回来                  UTS 正确、ramoops 参数正确、systemctl --failed 空、PON 干净样本
5) 模块部署                 1518/1518（部署在重启前做，UTS 不变，vermagic 门通过）
```

## §4 panic 样本与取证

### 4.1 做了什么

1. 设备在役新核（`g439f5f334b2b`，boot_b），`echo c > /proc/sysrq-trigger`；`panic=15` 到点自动重启。
2. 重启后检查 `/sys/fs/pstore`（空）、`/var/log/pstore`（空）、`pstore-catch.service`（`pstore empty (no previous crash)`）。
3. 宿主 relay `/var/log/elden-serial/ttyACM0.log` **有** `[  298.317226] sysrq: Trigger a crash`，随后 30 s 断流
   （`===== serial closed … 12:17:51 ===== / ===== serial open … 12:18:21 =====`），**panic 正文与 backtrace 一行都没有**。
4. 于是不再靠 pstore 的导出接口，直接读物理区：取证模块 `probe/pstore_probe.c`（ioremap `0xc2000000` 4 MiB，只读）：
   - 三区 `sig` 都是 `DBGC`（`0x43474244`）；
   - **dmesg 区 `start=0 size=0`，但数据区仍留着 dump 头**：`=%9=1797221856.1%0368\rC` + deflate 载荷；
   - `Kernel panic` 字面搜索 0 命中（记录是压缩的，`C`），`zlib`/raw-deflate 两种窗口都**解不开**（`invalid code lengths set`）。

### 4.2 判定：不是「没写」，是「被改坏」

`RAMOOPS_KERNMSG_HDR` 源码里是 `"===="`，实际读到 `=%9=`（`3d 25 39 3d`）——单比特/多比特错误，
再加上 `start/size` 读成 0 0，`persistent_ram_post_init()` 走 `found existing empty buffer` 分支（**提前 return，不做 save_old**）
⇒ `ramoops_pstore_read()` 拿不到 `old_log` ⇒ 文件根本不出现。**所以「pstore 空」这次是真的没有可用记录，但底层不是没写。**

### 4.3 受控实验：区域到底保不保内容

`probe/pstore_pat.c`（LCG 图案写/校验，同一物理区）：

```
$ insmod pstore_pat.ko mode=1     # 写到 region+0x340000 起 131 072 B
pstore_pat: wrote 131072 bytes pattern at 0xc2340000 (region +0x340000)
$ systemctl reboot                # 冷启动（ABL）
$ insmod pstore_pat.ko mode=2
pstore_pat: check len=131072 badbytes=44723 badbits=57506 first_bad_off=1
```

**34.1 % 字节错、57 506 bit 错、首个坏字节在偏移 1** ⇒ 该物理区跨复位不保内容。
对照 ABL logfs（`/var/log/elden-abl/1797221065-7de40315.img`）：`PM: Reset by PSHOLD` / `Reset Type: Hard Reset` /
`sbl1_ddr_init, Start` / `DDR_INIT with shrm.elf` / **`ddr_init = 1 cold boot`** ——每次复位都走 DDR 初始化，
panic 那一轮的 ABL 证据同样在设备上：`/var/log/elden-abl/1797221065-e781cccc.img` = `PM: Reset by PSHOLD` / `Reset Type: Hard Reset` / `sbl1_ddr_init, Start` / `ddr_init = 1 cold boot` / `VBAT: 4436mV`。（kexec 那次实验不可用作反证：kexec 载荷落点与 `0xc2000000` 的关系没锁死，且那一轮 pstore 也没导出。）

### 4.4 与 T134 判据的关系

| T134 ② 判据 | 结果 |
|---|---|
| 注入 panic 后 `/sys/fs/pstore/dmesg-ramoops-0` 含 `Kernel panic` | **红**（文件不出现；底层记录存在但头/载荷被改坏） |
| 行数显著超过旧上限 | 不适用（旧上限实为 0 B） |
| 重启后 PON 位与干净重启不同 | **红**（两者完全相同） |

⇒ T134 ② 的「扩容 ramoops 就能留住 panic」这条路线在本机**结构性不成立**，不是尺寸问题。

## §5 结论与建议（给下一个会话/用户）

1. **②-done**：0 字节 dump 区这个真 bug 已修、已上机、已在版本账登记（`vk208`）。它仍然是必要前提——将来换了持久介质也用同一个 DT 布局。
2. **ramoops 在本机只能当「同一 boot 内」的 console ring 用**（`printk: legacy console [ramoops-1] enabled`，本 boot 内可读），
   跨复位不可信（4.3 的 34 % 错判据）。③ 里「装置端 `/dev/pmsg0` 心跳」因此同样不可用，别再往这条路投工。
3. **panic 现场要落地只能写 UFS**，两个可行方向（按成本排序）：
   - **(a) `pstore/blk`**：`CONFIG_PSTORE_BLK=y` + 一个小的专用块区（或分区）承接 dmesg dump；内核在 panic 上下文直接写块设备，
     复位后由 `pstore_blk` 导出。**需要一次分区决策**（在哪块介质上让出 1–2 MiB，风险与回滚件），属于设计级改动，须先裁。
   - **(b) 保持「宿主在线 + 串口 relay」**：现状 relay 有 `sysrq: Trigger a crash` 但 panic 正文丢（gadget 随 panic 掉），
     要在 relay 侧补「panic 时 UDC 仍在」不现实；这条只能覆盖「宿主在线」窗口。
4. ① 的 PON 判据需要重写：panic 复位与干净重启在 PON 位上**不可区分**（4.4）。下一步要么关掉 panic 自重启、靠别的通道取证，
   要么接受「panic 只能由 pstore/blk 证明」。
5. 顺手：`xbl-dtlog@81a00000`、`xbl-ramdump@b8000000` 这类 BL 侧日志区是**另一个候选持久源**（BL 自己写、跨复位保留），
   下一轮值得先确认它们是否也落 UFS。

## §6 复现命令（全部可直接跑）

```bash
# 出件
bash out/kernel-r98/build.sh                 # Image.gz + dtbs（rustc stable 1.99.1+rust-src，走 kbuild/slots）
bash out/kernel-r98/make-boot-img.sh         # → out/kernel-r98/boot-elden-ramoops.img
bash out/kernel-r98/gate.sh                  # PASS=3 FAIL=0

# 上机（零写盘 → 写盘）
scripts/device-lock.sh out/kernel-r98/device-test.sh phase1   # fastboot boot
scripts/flash-b.sh out/kernel-r98/boot-elden-ramoops.img --reboot

# 取证模块（源码入库在 scripts/ramoops-forensics/）
make -C scripts/ramoops-forensics ARCH=arm64 CROSS_COMPILE="ccache aarch64-linux-gnu-" \
     KDIR=$PWD/out/kernel-r98/wt OBJD=$PWD/out/kernel-r98/obj
# 设备侧：insmod pstore_probe.ko（读三区头 + 落 /var/tmp/ramoops-region.bin）
#         insmod pstore_pat.ko mode=1 → reboot → insmod pstore_pat.ko mode=2（跨复位保真度）
```

原始件：`out/kernel-r98/device-test.log`、`out/kernel-r98/g2-diff.txt`、`out/kernel-r98/ramoops-region-postpanic.bin`、
`out/kernel-r98/boot-elden-ramoops.manifest`。

---

## 补记（2026-12-14 晚）：同法测另外两个 reserved-memory 区 —— **DDR 侧取证通道全灭**

`TASKS/next/T134.md` 的「可选、只读取证件」：`xbl-dtlog@81a00000`（256 KiB）与 `xbl-ramdump@b8000000`（1.75 MiB）
是不是能跨复位保内容。做法 = 把 `scripts/ramoops-forensics/pstore_pat.c` 的基址/长度改成模块参数
（`base=`/`total=`/`off=`/`len=`，`base` 改动时自动关掉 ramoops 的 pmsg 偏移），**同一件复用**，判据不变。

| 步骤 | 读数 |
|---|---|
| 写图案（各写尾部 32 KiB：`0x81a38000` / `0xb81b8000`） | `wrote 32768 bytes pattern` |
| **同 boot 立即读回（阳性对照，证明量法本身没问题）** | `badbytes=0 badbits=0`（两区都是） |
| `systemctl reboot` → 冷启动（ABL 日志：`ddr_init = 1 cold boot`、`PM: Reset by PSHOLD`、`PM: Reset Type: Hard Reset`、`VBAT: 4410mV`） | — |
| 复位后读回 | `xbl-dtlog`：`badbytes=32650/32768`（**99.6 %**）、`badbits=131080`、`first_bad_off=0`；`xbl-ramdump`：`badbytes=10360/32768`（**31.6 %**）、`badbits=13531`、`first_bad_off=1` |

**结论**：判据「跨冷启动 `badbytes≈0`」两区都**不成立** ⇒ 除了 `ramoops`（34 % 坏，`#927`），
`xbl-dtlog`/`xbl-ramdump` 也**保不住内容**。DDR 里没有任何可用的跨复位取证区，
复位取证的可用面就是三条：**ABL logfs（每次启动自动 dump，`elden-abl-dump`）+ PON reason 导出（vk207）+
panic 类走 kdump 落 UFS（vk210，`reports/kdump-panic-capture-20261214.md`）**。
锁死/掉轨类复位（无 panic）仍是「只有 ABL + PON 两条」。

复跑：`ls scripts/ramoops-forensics/`（`pstore_pat.ko`，参数见文件头注）；原始读数 = 本表（真机 `dmesg | grep pstore_pat`）。
