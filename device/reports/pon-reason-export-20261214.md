# PON 复位原因导出（T134 第①件）— 出件报告 2026-12-14

> 对象：在役内核线 `v7.4-base` → HEAD `06781135f`（tag `v7.4-base` + 18 枚本地件），设备 `root@192.168.7.1`（elden / Legion Y700 Gen4 / TB322FC）。
> 本 lane 边界：**只出件，不刷机、不 fastboot、不 reboot、不 ssh 改设备**；`~/elden-cache/wt/lts-74` 主树工作区零改动
> （`git worktree add --detach out/kernel-r97/wt-pon 06781135f` + `out/kernel-r97/wt-base 06781135f`）。
> 上游背景：`TASKS/next/T134.md`、`reports/reboot-investigation-20261214.md` §2/§3/§4、`archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` §2/§3、
> 现场 `out/reboot-inv-20261214/raw/abl-log-current-boot.txt`（`PM: Reset by PSHOLD` + `Reset Type: Hard Reset`）。

## §0 一页读数

| 项 | 读数 |
|---|---|
| 改动面 | **1 文件 +299 行，纯新增**：`drivers/input/misc/pm8941-pwrkey.c`。无 ABI 改动、无新 Kconfig 符号、无 DT/bindings 改动 |
| 提交 | worktree `out/kernel-r97/wt-pon`，commit `2608d44d7b81`（detach 自 `06781135f`；`format-patch -1` 出件） |
| 补丁 | `patches/local/pon-reason-export-20261214/0001-Input-pm8941-pwrkey-export-the-PON-reset-reason-elde.patch`（14 809 B） |
| 打印串（一行） | `elden: pon reason1=%#x reason2=%#x reason3=%#x warm_reset=%#x fault1=%#x fault2=%#x pmic=%s\n` |
| 打印串（二行，原寄存器） | `elden: pon regs base=%#x subtype=%#x layout=%s s3_reset=%#x rt_sts=%#x err=%d\n` |
| debugfs | `/sys/kernel/debug/qcom_pon/reason`（0444，`key=value` 多行；**只吐 probe 缓存**，无一次回读硬件） |
| 镜像 | `out/kernel-r97/boot-elden-pon.img` = **86 257 664 B**，sha256 **`3864137d3c585d8c4657e34681e4b28ad0185dff6a6521528527d3c907be6adf`**（O_DIRECT） |
| 打包参数 | 与在役 `out/boot-elden-vk206.img` **同一组 mkbootimg 参数**，只换 `--kernel/--dtb/-o`（见 `out/kernel-r97/boot-elden-pon.manifest`）；`out/boot-elden.img` **不存在、未被覆盖** |
| 门 | `bash out/kernel-r97/gate.sh --with-dtbs` → **PASS=13 FAIL=0 SKIP=0 ENV=0，rc=0**；`--selftest` → **3/3 PASS，rc=0** |
| 关键阴性对照 | 去掉那次读取后守卫 **红**（`strings hits: 0`）；注入未声明符号后编译 **rc=2** |
| 配置漂移 | `olddefconfig` 后与在役 `.config` **相差 0 行**（前提是 RUSTC = `stable`= 1.99.1，见 §4.1） |
| 上机 | **未做**（本 lane 禁止刷机/重启；`verification=NOT_TESTED_ON_DEVICE`） |

## §1 改了哪几行（`文件:行`，行号 = 补丁应用后）

`git -C out/kernel-r97/wt-pon diff 06781135f HEAD -U0 | grep '^@@'`：

```
@@ -6,0 +7 @@        #include <linux/debugfs.h>
@@ -14,0 +16 @@      #include <linux/mutex.h>
@@ -19,0 +22 @@      #include <linux/seq_file.h>
@@ -56,0 +60,61 @@    PON reason 寄存器常量块（偏移 + 位）与 read-to-clear 说明
@@ -86,0 +151,17 @@ struct pm8941_pwrkey {     → struct pm8941_pon_reason
@@ -245,0 +327,205 @@ DEFINE_SIMPLE_DEV_PM_OPS 块之后：全局快照 + 名字表 + verdict 组装
                     + pm8941_pon_reason_cache()（唯一一次硬件读取 + dev_info）
                     + debugfs（DEFINE_SHOW_ATTRIBUTE + create/remove）
@@ -321,0 +608,7 @@  pm8941_pwrkey_probe()     → 读 subtype 之后立即 cache + debugfs
@@ -420,0 +714,6 @@  pm8941_pwrkey_remove()    → pm8941_pon_reason_debugfs_remove()
```

逐点对照（`grep -n` 原值）：

| 行 | 内容 | 为什么要它 |
|---|---|---|
| `:60-120` | `PON_GEN1_*` / `PON_GEN23_*` / `PON_OFF_REASON_*` / `PON_RSN_*` / `PON_ON_*` 常量 | 偏移与位定义**主线没有**（见 §4.2），注释里写明出处与「别凭记忆改」 |
| `:151-167` | `struct pm8941_pon_reason`（`cached/valid/gen23` + 7 个寄存器值 + `verdict[64]`） | 一次性快照的结构 |
| `:332-333` | `static struct pm8941_pon_reason pon_reason;` + `DEFINE_MUTEX(pon_reason_lock);` | `pwrkey` 与 `resin` 两个子设备**都会 probe**，共享同一份快照（第二次 probe 走缓存，不再读硬件） |
| `:335-354` | 名字表（`pon/poff/fault/s3`） | 位 → 词，供 `pmic=` 输出 |
| `:356-408` | `pm8941_pon_verdict_add/_bits/build_verdict` | 组 `<seq>:<bit>+<bit>` 串 |
| `:416-472` | `pm8941_pon_reason_cache()`：8 次 `regmap_read`（GEN1 3 次 / GEN23 7 次 + `PON_RT_STS`）、组 verdict、`dev_info` 两行 | **唯一**读硬件的地方 |
| `:463` | 任务要求的一行（原文见 §0） | 机器可解析 |
| `:479-497` | `pm8941_pon_reason_show()`：只 `seq_printf` 缓存字段，末尾 `read_to_clear=cached-in-probe` | 回读硬件 = 自毁判据 |
| `:499-530` | `pm8941_pon_reason_debugfs{,_remove}()` + `#ifdef CONFIG_DEBUG_FS` 空桩 | 单实例建目录（第二个实例不重复建文件），unload 时清 dir |
| `:608-613` | probe 中 `pm8941_pon_reason_cache()` + `pm8941_pon_reason_debugfs()`（放在读 `PON_SUBTYPE` 之后、其它配置之前） | 早读，且**在** `input_register_device` 之前失败也不影响按键功能 |
| `:714-719` | `pm8941_pwrkey_remove()` 里 `debugfs_remove` | 仅清 debugfs；缓存值保留（硬件已被消费，重读没有意义） |

**没有改**：`pm8941_reboot_notify()`（写 `PS_HOLD_RST_CTL` 的那段逻辑）、`struct pm8941_data`、`of_device_id` 表、任何 ABI/头文件、任何 Kconfig。

## §2 门读数（原始输出）

入口：`out/kernel-r97/gate.sh`（三态：0 全绿 / 1 有红 / 2 环境不可用），构建统一走 `kbuild()`（`scripts/env-build.sh`，自动 `build-slot take/drop`；
本机 `build-slot` 在 `~/.local/bin`，脚本里已加进 PATH）。

```
$ bash out/kernel-r97/gate.sh --selftest
[selftest] string-present         guard rc=0 expect=0 PASS
[selftest] string-missing         guard rc=1 expect=1 PASS
[selftest] file-missing           guard rc=1 expect=1 PASS
== selftest 3/3 PASS ==
selftest rc=0
```

```
$ bash out/kernel-r97/gate.sh --with-dtbs ; echo GATE_RC=$?
== r97 T134 PON reason export -- gates ==
   patch : /home/xuqianhui/y700-elden/patches/local/pon-reason-export-20261214/0001-Input-pm8941-pwrkey-export-the-PON-reset-reason-elde.patch
   wt    : /home/xuqianhui/y700-elden/out/kernel-r97/wt-pon
   obj   : /home/xuqianhui/y700-elden/out/kernel-r97/obj
   dtbs  : 1
   start : 2026-12-14 10:01:46 CST
[gate] G1   PASS  git apply --check on pristine 06781135f rc=0
[gate] G1b  PASS  negative control: re-apply on patched tree refused rc!=0
[gate] G2   PASS  build rc=0 errors=0 warnings=0
[gate] G2b  PASS  olddefconfig delta vs in-service .config = 0 lines
[gate] G3   PASS  symbol guard: vmlinux contains 'elden: pon reason1=' (1 hit)
[gate] G3b  PASS  System.map has 3 pm8941_pon_reason* symbols
[gate] G4    rebuilding with the read commented out ...
[gate] G4   PASS  guard went RED with the read disabled (guard rc=1, build rc=0) as required
[gate] G4    restoring & rebuilding clean tree ...
[gate] G4b  PASS  restored tree rebuilt green (rc=0, guard green)
[gate] G4c  PASS  worktree clean after control (no leftover edit)
[gate] G5    rebuilding with an undeclared symbol ...
[gate] G5   PASS  build rc=2 (non-zero) as required; first error: .../pm8941-pwrkey.c:613:9: error: implicit declaration of function ‘elden_un
[gate] G5    restoring & rebuilding clean tree ...
[gate] G5b  PASS  restored tree rebuilt green (rc=0, guard green)
[gate] G5c  PASS  worktree clean after control (no leftover edit)
[gate] G6    baseline diagnostics=1 patched diagnostics=1 new=0
[gate] G6    base| arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes: '^pinctrl-[0-9]+$'
[gate] G6    pon | arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes: '^pinctrl-[0-9]+$'
[gate] G6   PASS  dtbs_check: 0 new schema diagnostics vs pristine (both trees show 1)
== summary: PASS=13 FAIL=0 SKIP=0 ENV=0 ==
   end   : 2026-12-14 10:04:20 CST
GATE_RC=0
```

### G1 补丁可应用（1/1）

```
$ git -C out/kernel-r97/wt-base apply --check --verbose patches/local/pon-reason-export-20261214/0001-*.patch
正在检查补丁 drivers/input/misc/pm8941-pwrkey.c...
G1 rc=0
```
阴性对照 G1b：在同一 pristine 树上**先 apply**、再 `--check` ⇒ 被拒（rc≠0）——证明 `--check` 不是恒真。
（gate 结束时 `git -C out/kernel-r97/wt-base status --porcelain` = 空，pristine 已还原。）

**补丁完整性（不是只看 --check）**：把补丁 apply 到 pristine 树后，与 worktree 里提交的文件**逐字节相同**：

```
$ git -C out/kernel-r97/wt-base apply <abs>/0001-*.patch && sha256sum …/wt-base/…/pm8941-pwrkey.c …/wt-pon/…/pm8941-pwrkey.c
fd04ff6226735d749132efe0e7b8f4d0e9c260e8373c52cb93e58a25b1d89910  out/kernel-r97/wt-base/drivers/input/misc/pm8941-pwrkey.c
fd04ff6226735d749132efe0e7b8f4d0e9c260e8373c52cb93e58a25b1d89910  out/kernel-r97/wt-pon/drivers/input/misc/pm8941-pwrkey.c
# 之后 checkout 还原，wt-base dirty files = 0
```

### G2 编译（`kbuild O=out/kernel-r97/obj Image.gz dtbs`，config = 在役 `.config` 原样）

```
=== [pon] env ===
rustc=…/toolchains/stable-x86_64-unknown-linux-gnu/bin/rustc -> rustc 1.99.1 (58cf8f9c3 2026-10-13)
bindgen=/usr/bin/bindgen -> bindgen 0.72.1
kernel=2608d44d7 state=0 dirty-files
src-config=33fb23469ca3cef6
=== [pon] olddefconfig ===
olddefconfig rc=0
config delta: 0 lines (in-service .config == post-olddefconfig)
5052
=== [pon] build: Image.gz dtbs ===
build rc=0
  errors=0 warnings=0
-rw-rw-r-- 1 xuqianhui xuqianhui 21499661 … /out/kernel-r97/obj/arch/arm64/boot/Image.gz
-rw-rw-r-- 1 xuqianhui xuqianhui   153424 … /out/kernel-r97/obj/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
=== [pon] kernelrelease / UTS ===
7.4.0-rc6-debug-vk189-suspend-rustbinder-g2608d44d7b81
UTS: 7.4.0-rc6-debug-vk189-suspend-rustbinder-g2608d44d7b81
```
- 交叉编译器/链接器：`CROSS_COMPILE=ccache aarch64-linux-gnu-`（`env-build.sh`）；本 lane **未**需要 `LD=ld.lld`（那是 7.3 线的 `#406` 解法，7.4 线默认 ld 即可）。
- **divergence 记录（唯一一条）：`olddefconfig` 会把 `CONFIG_RUST`/`CONFIG_ANDROID_BINDER_IPC_RUST`（= rustbinder）整套删掉**，
  除非 `RUSTC` 指向 **rustc 1.99.1 且带 `rust-src`**。本机 `/usr/bin/rustc` = 1.93.1（无 rust-src）⇒ 42 行漂移；
  `~/.rustup/toolchains/1.99.1-*` 版本对但**缺 rust-src**；`~/.rustup/toolchains/stable-*` 恰好 = 1.99.1 `(58cf8f9c3)`
  且带 rust-src ⇒ 用它之后漂移 **0 行**（`make rustavailable` = `Rust is available!`）。细节见 §4.1。

### G3 符号守卫（防「编过但没链进去」）

```
strings -a out/kernel-r97/obj/vmlinux | grep -c 'elden: pon reason1='   → 1
nm out/kernel-r97/obj/vmlinux | grep -c 'pm8941_pon_reason'            → 3
```
打包产物里也复核过（把 boot.img 里的 gzip 解出来）：
```
img bytes: 86257664  gzip@ 0x1000  inflated: 65364480
UTS: 7.4.0-rc6-debug-vk189-suspend-rustbinder-g2608d44d7b81
needle 'elden: pon reason1=' count: 1
needle 'elden: pon regs'     count: 1
qcom_pon (debugfs dir)       count: 1
```

### G4 阴性对照 a：把 probe 里那次读取注释掉 ⇒ 守卫必红

```
[gate] G4    rebuilding with the read commented out ...
[gate] G4   PASS  guard went RED with the read disabled (guard rc=1, build rc=0) as required
# 该次构建自己的守卫输出（out/kernel-r97/g4-build.log）：
=== [pon] symbol guard: new print string in vmlinux ===
strings hits: 0
# 撤回后（out/kernel-r97/g4-restore.log）：
build rc=0
strings hits: 1
```
机制：`pm8941_pon_reason_cache()` 变成无引用 static 函数 ⇒ 整个函数（含两条 `dev_info` 的格式串）被丢掉 ⇒ 串消失。
**这条对照同时证明 G3 不是自证**：同一个守卫、同一棵树、唯一变量是那行调用。

### G5 阴性对照 b：注入未声明符号 ⇒ 编译 rc≠0

```
[gate] G5   PASS  build rc=2 (non-zero) as required; first error: …
/home/xuqianhui/y700-elden/out/kernel-r97/wt-pon/drivers/input/misc/pm8941-pwrkey.c:613:9:
  error: implicit declaration of function ‘elden_undeclared_pon_probe_hook’ [-Wimplicit-function-declaration]
```
撤回后 `build rc=0` / `strings hits: 1`（`g5-restore.log`），worktree `status --porcelain` = 空（G4c/G5c 各自 PASS）。

### G6 dtbs_check（该板 0 新 WARN）

两棵树各用一个全新 objdir（`defconfig` + `CHECK_DTBS=1 qcom/sm8750-lenovo-elden.dtb`，与 r96 同命令形状）：

```
baseline diagnostics=1   patched diagnostics=1   new=0
base| …sm8750-lenovo-elden.dtb: tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match …
pon | …（同一行，逐字相同）
```
仓库层面本来就成立：`git diff 06781135f HEAD --stat` 只有 1 个 `.c` 文件，DT/bindings 改动 = 0。
该唯一诊断是**既有**问题（r96 的 `out/kernel-r96/obj-base/dtbs-check.log` 里同样存在），不是本件引入。

### 门自身的两个真 bug（顺手修了，留档）

1. **守卫假红**：第一版 `guard_string()` 写成 `strings -a vmlinux | grep -qF …`。`grep -q` 命中即退出 ⇒ `strings` 收到 SIGPIPE ⇒
   `set -o pipefail` 把**命中**变成失败 ⇒ G3/G4b/G5b 全假红（第一次跑：`PASS=10 FAIL=3`）。修法 = 先落临时文件再 `grep`；
   `--selftest` 的「串存在」用例特意在串前塞 ~300 KB 垃圾行，**能复现这个坑**（否则永远测不出来）。
2. **`cp -a` 恢复丢掉 mtime**：撤回负向改动时 `cp -a` 保留了原文件的旧 mtime ⇒ kbuild 判定 `.o` 比源新、不重编 ⇒
   「恢复后守卫仍红」。改成 `cp` + `touch`。

## §3 上机后怎么判（逐类样本期望值）

> 本 lane **不做**任何刷机/重启。上机只启动一次本镜像（`fastboot boot out/kernel-r97/boot-elden-pon.img` 或 kexec，由后续 lane 决定），
> 然后**在该次启动里**读两处（等价，二选一即可，两处都读最好）：
> ```bash
> dmesg | grep 'elden: pon'
> cat /sys/kernel/debug/qcom_pon/reason
> ```
> 判据只依赖 PON reason 这一条腿，不依赖用户态是否还活着（这正是 E1/E2/E3 的缺口）。

| 样本（怎么造） | 期望的 `pmic=` | 关键位（`reason1/2/3`、`warm_reset`、`fault*`） | 判别力 / 备注 |
|---|---|---|---|
| **干净重启**：`systemctl reboot` | `poff:soft` | `reason3`(PON_OFF_REASON) bit0；`reason2`(POFF_REASON1) bit0（SOFT） | 阳性对照；与硬复位互斥 |
| **内核 panic**：`echo c > /proc/sysrq-trigger`（`panic=15` 后自重启） | `poff:soft` 或 `fault:<…>` | 同上；`warm_reset` 一般 0 | ⚠ 单看 PON 位**判不开** panic 与干净重启（两者都由软件收尾）⇒ 必须配 T134 第②件（ramoops `console-size` 扩容）看 `Kernel panic` |
| **长按电源键**（人工，`TASKS/HUMAN.md` H55） | `poff:kpd-long`（可能带 `+…`） | `reason2` bit7（KPDPWR_N = Long Power Key hold） | **唯一**直接判「按键」的一支；ABL 同族记录 = `PON by PWR key DEB` |
| **PMIC 看门狗** | `poff:pmic-wd` 或 `fault:pbs-wd` | `reason2` bit2 / FAULT_REASON1 bit12（`PBS_WATCHDOG_TO`） | 坐实/排除「PMIC 狗咬」 |
| **AP 挂死 → 固件拉 PS_HOLD**（E1/E2/E3 的最可能形态） | `poff:ps-hold` | `reason2` bit1（PS_HOLD=1）；且**没有** SMPL/UVLO 类位 | 与「按键」互斥；但**分不开** AOP/TZ/内核谁拉低（`archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` §2 的结论，与本件不冲突） |
| **掉电 / 掉轨** | `fault:uvlo`（或 `poff:…+uvlo`） | FAULT_REASON1 bit6（UVLO）/bit5（OVLO）；`reason1` 可能带 `smpl` | 与 `PS_HOLD` 互斥；与 ABL 的 `VBAT: 4040mV` 交叉校验 |
| **全 0 / `unknown` / `unreadable`** | `poff:unknown`（全 0）或 `unreadable`（`err!=0`） | 所有字段 0 | **不等于「没有复位原因」**：见 §4.3（read-to-clear 可能已被引导链消费） |

样本数判据（沿用 T134）：四类样本读数**至少 3 类互不相同**；本件的离线对应物 = G4（去掉导出项守卫必红），已绿。

**读数示例**（`poff:ps-hold` 情形，字段含义见 §0）：
```
elden: pon reason1=0x82 reason2=0x2 reason3=0x1 warm_reset=0x0 fault1=0x0 fault2=0x0 pmic=poff:ps-hold
elden: pon regs base=0x1300 subtype=0x9 layout=gen23 s3_reset=0x0 rt_sts=0x0 err=0
```

## §4 未证实项（不知道就说不知道）

### 4.1 RUSTC 陷阱（本轮新发现，**影响所有后续 7.4 线构建**）
在役 `.config` 是 `CONFIG_RUST=y` + `CONFIG_ANDROID_BINDER_IPC_RUST=y`（`...-rustbinder-...`）。**用错 rustc 会让 `olddefconfig` 静默删掉整套 Rust/rustbinder**
（42 行漂移，`CONFIG_RUST`、`ANDROID_BINDER_IPC_RUST`、`ANDROID_BINDER_DEVICES` 全没），而且**编译照样 rc=0**——这与 `PITFALLS #162`（olddefconfig 删
`ARCH_QCOM`）是同一类坑，只是被删的是 Rust 面。可用工具链：`~/.rustup/toolchains/stable-x86_64-unknown-linux-gnu`（= rustc **1.99.1 (58cf8f9c3)**，
与 `CONFIG_RUSTC_VERSION_TEXT` 逐字一致，且带 `rust-src`）。`1.99.1-*` 具名工具链版本对但缺 `rust-src`（`rustavailable` 会报
`Source code for the 'core' standard library could not be found`）。本 lane **没有**改任何脚本去固化它（写面白名单里没有 `scripts/**`）⇒ 建议下一轮把
「RUSTC/rust-src 探测」写进 `scripts/env-build.sh`。

### 4.2 寄存器偏移/位定义不是本机实测
来源 = 下游 Qualcomm `qpnp-power-on.c` 的 `PON_OFFSET()` 宏（GEN1 `0x08/0x0a/0x0c`，GEN2/GEN3 `0xc0/0xc2/0xc5`，另加 `0xc7/0xc8/0xc9/0xca`）
+ Qualcomm "PON reset status" 位表，二者与 `archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` §2 一致。**主线树里零副本**
（`git grep -E 'PON_PON_REASON|WARM_RESET_REASON' -- drivers include arch/arm64/boot/dts` = 0 命中；`drivers/power/reset/qcom-pon.c` 只写
`PON_SOFT_RB_SPARE`）。`reason1/2/3` 的名称映射 = `PON_REASON1 / POFF_REASON1 / PON_OFF_REASON`（下游名：开机源 / 关机原因位 / 序列选择子）；
下游**没有** `REASON2/REASON3` 这两个寄存器名（`0xC1` 不存在常量），硬编就是凭记忆写位定义 ⇒ 不写。

### 4.3 引导链可能已经把 reason 读走（最大的未知）
ABL log 里有 `boot_smem_store_pon_status`（= XBL 自己读了 PON 状态并写 SMEM）。若 reason 寄存器确为 read-to-clear，Linux probe 读到的可能是 **0**。
⇒ 第一次上机若见 `pmic=…:unknown`/全 0，**只能判「这条路被上游消费了」**，不能判「没有复位原因」。下一步要么读 SMEM 的 PON status item
（主线无该 item 的常量，需另查），要么用 `qpnp-power-on` 式的 PBS 侧寄存器。
`warm_reset` 寄存器**不是** read-to-clear（下游靠 DT `qcom,clear-warm-reset` 显式清零），它的值更可能活到 Linux。

### 4.4 本镜像 UTS ≠ 在役 UTS ⇒ 设备上的模块树不匹配
`kernel_uts=7.4.0-rc6-debug-vk189-suspend-rustbinder-g2608d44d7b81` vs 在役 `…-g06781135fc2d`（差的只是 `setlocalversion` 的 `-g<commit>`）。
`.config` 逐字相同、补丁只在驱动内部加 static 结构 ⇒ **ABI/vermagic 实质不变**，但 `vermagic` 里含 UTS 串 ⇒ 设备 `/lib/modules/<在役 release>`
的模块**不会**被加载。要连模块一起验，二选一（都需后续 lane 决定，本 lane 未做）：
(a) 按新 UTS 重编模块并写入设备（= 设备写，需授权）；(b) 把 UTS 钉回在役串（把 `CONFIG_LOCALVERSION` 改成 `-debug-vk189-suspend-rustbinder-g06781135fc2d`
并关 `CONFIG_LOCALVERSION_AUTO`，**代价 = config 漂移 2 行**，且等于给新内核套旧身份，`PITFALLS #176` 同类风险）。
本件选的是"不伪造 UTS"，因为任务书明确要求「config = 在役 .config 原样、olddefconfig 后比对差异（0 行）」。
**PON 那行在 early boot 就打出来，与模块是否加载无关** ⇒ 只读判据不受影响。

### 4.5 构建不完全可复现（不影响判据，但影响 sha 记账）
两次「同 commit、同 config」构建的 `Image.gz` sha 不同（`a963c158…` → `43a15251…`）：`include/generated/compile.h` 把 `KBUILD_BUILD_TIMESTAMP`
（默认 = 当前时间）编进了 UTS banner。本报告与 manifest 里的 sha 都取自**最后一次**构建（门跑完之后、打包之前，中途无重编），
镜像里的串已按 §2 G3 的同一方法在 boot.img 里复核过。要字节可复现需固定 `KBUILD_BUILD_TIMESTAMP`（未做）。

### 4.6 语义未取证项（寄存器读得到也证明不了的事）
- `PON_OFF_REASON` 的序列选择位（bit0/5/6）在**本板 (PON_GEN3_HLOS)** 上是否与下游表一字不差，只有一次上机读真值才能确认。
- `rt_sts`（`PON_RT_STS`）只反映**读的这一刻**按键是否按下，不是"本次是否按下过"；"本次按下"只能靠 `reason2` bit7。
- 本件**不碰** PMIC 硬看门狗、不写任何 PON 寄存器（`pm8941_reboot_notify()` 原有写路径未改）。

## 收口注（父会话，2026-12-14 10:2x CST）

- **独立复跑门**（不看 worker 自报）：`bash out/kernel-r97/gate.sh` ⇒ **PASS=12 FAIL=0 SKIP=1**（G6 未要 dtbs；日志 `out/kernel-r97/gate-parent-recheck.log`）；G6 的锚点 = `g6-base.diag` 与 `g6-pon.diag` 两行逐字相同（`coresight-tnoc arm,primecell-periphid` 那条存量）⇒ 0 新诊断。
- **产物校验**：`sha256sum out/kernel-r97/boot-elden-pon.img` = `3864137d…be6adf`（与回执一致）；`strings out/kernel-r97/obj/vmlinux | grep -c 'elden: pon reason1='` = **1**（boot.img 本体是压缩件，查串要查 vmlinux，别在 .img 上 grep）。
- **已入设备**（用户已批 ①）：先备份在役 boot_b → `out/kernel-r97/rollback/boot_b-pre-pon-20261214.img`（96 MiB、sha `f7eb919e…`）；再流写 `dd of=/dev/disk/by-partlabel/boot_b` 并**读回前缀 sha 逐字相等**（`3864137d…`）。当前运行内核未变（旧件仍在 RAM），**待一次重启生效**。
- 槽位现态（写后、重启前）：`boot_b active=1 succ=1 retry=7 unbootable=0`，`qbootctl -c` = `_b`；回退 = 重写 rollback 件 + 重启；失败保底 = 长按进 fastboot（物理动作）。

## §5 给后续 lane 的建议（排序）

1. **先做 T134 第②件（ramoops 扩容）**，再上机：否则 panic 样本与干净重启样本在 PON 位上可能同值（§3 第 2 行），单靠本件判不开。
2. 上机前决定 §4.4 的 (a)/(b)；若只想读那行，直接 `fastboot boot`（**不写盘**，一次性）即够。
3. 把 §4.1 的 rustc 探测固化进 `scripts/env-build.sh`（本 lane 无写权限）：`RUSTC` 期望 `1.99.1 (58cf8f9c3)` + `rust-src`，
   否则应**拒绝构建**而不是让 `olddefconfig` 静默删 Rust 面。
4. 若首次读数全 0：按 §4.3 转 SMEM 路（需要 `PON status` item 常量），不要重读寄存器。

## §6 上机读数（父会话，2026-12-14 11:2x–11:3x CST，vk207）

上机流程（全部实测，非计划）：备份 boot_b（`rollback/boot_b-pre-pon-20261214.img`，96 MiB，sha `f7eb919e…`）→ 流写 `boot_b` + 读回前缀 sha 相等 → `systemctl reboot` → **新核起来**（35 s 回来）→ 发现 `/lib/modules/<UTS>` 未部署（doctor 3 条 FAIL）⇒  `kbuild modules` + `deploy-modules.sh --bundle`（1518 枚 .ko，verify local=device=1518）→ 再重启一次 → 全绿。

| 项 | 读数（现取） | 判 |
|---|---|---|
| UTS | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g2608d44d7b81` | ✅ 新核 |
| PON 打印（dmesg） | `elden: pon reason1=0x0 reason2=0x0 reason3=0x0 warm_reset=0x0 fault1=0x0 fault2=0x0 pmic=poff:unknown` + `base=0x1300 subtype=0x9 layout=gen23 s3_reset=0x0 rt_sts=0x10 err=0` | ✅ 一次打印、在 0.21 s（probe） |
| debugfs | `cat /sys/kernel/debug/qcom_pon/reason` ⇒ 与 dmesg 同值，末尾 `cached=1` / `read_to_clear=cached-in-probe` | ✅ 只吐缓存 |
| 样本性质 | 本次 = **计划内干净重启**（`systemctl reboot`，powerlog 有 shutdown 序列） | 与 worker §3 判据表「用户态干净重启 ⇒ 无复位位」**一致**（4 类表的第一枚已知答案样本） |
| 残余未知 | 全 0 同时可能是「XBL 已把 read-to-clear 的 reason 读走」（§4.3） | 待一次**真实硬复位**对照；SMEM 路仍是候选退路 |
| 设备健康 | `systemctl --failed=0`、droidloom `Android is ready`、`Number of camera devices: 1`、sensorservice 有 accel 采样、`check-doctor` **FAIL=0/WARN=0** | ✅ 无回归 |
| 模块面 | `/lib/modules/<UTS>` **1518** 枚 .ko，vermagic 匹配；`modprobe fastrpc` ⇒ `/dev/fastrpc-adsp` 在位 | ✅ |
| 槽位 | `boot_b active=1 succ=1 retry=7 unbootable=0`；`ab-mark-successful.service` 每次启动自跑（`status=0/SUCCESS`） | ✅ |
| 回滚件 | `out/kernel-r97/rollback/boot_b-pre-pon-20261214.img`（96 MiB、sha `f7eb919e…`） | 待用 |

**副作用修正（已同步 `PITFALLS #926` 与调查报告 §0）**：本次对照证明 ABL 的 `PM: Reset by PSHOLD` + `Reset Type: Hard Reset` + `cold boot` **在计划内 `systemctl reboot` 也一模一样出现** ⇒ 这三行**不是**「意外复位」的证据；「E3 不是用户态重启」这句已撤销。
