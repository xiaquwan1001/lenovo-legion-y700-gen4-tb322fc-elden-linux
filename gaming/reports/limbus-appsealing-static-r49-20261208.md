# Limbus × AppSealing 2.35.1 `libcovault-appsec.so` 静态取证（第四十九轮 lane A，2026-12-08）

> **性质：纯主机侧只读逆向。未触碰设备、未改任何补丁、未重开采集窗。**
> 本轮对平板零动作（没有 `device-ctl`、没有 ssh、没有 launch、没有重启 cell、没有动 `patches/` 与 `TASKS/`；
> `MDX5T…` 未接触）。产出只写本文件与 `out/limbus-static-r49-20261208/`。
> 证据分级：**[实测]**（本轮对本机文件跑出的原始输出）/ **[反汇编]**（本轮 `.so` 指令级读数）/
> **[外证]**（第三方公开资料，带 URL）/ **[推断]**（由以上外推，未取证）。**静态命中 ≠ 判据**（与历轮同口径）：
> 下文凡「命中字符串/指令」一律只当线索，不当定因。

**输入件 sha256（本轮自己复算，与 `out/limbus-howto-20261205/40-apk-sha.txt` 同源同口径）**

| 件 | 值 |
|---|---|
| `split.arm64_v8a.apk` | `ce2c8ca3dc2bd15583ab41bea0a0a6add986f65e0979a49ebf4ce1b149f4e8aa`（与 `40-apk-sha.txt` 一致） |
| `base.apk` | `32cbf497a276f182116f52d2c79ad5c7713ac1cfca374b8552b0c304cb9d22da`（同上） |
| **`lib/arm64-v8a/libcovault-appsec.so`**（1774064 B） | **`eded729f357aa270198b4d7a4abce228559a64d95a3278f0bc53d6f69f8d8b9c`** |
| `20-strings-ascii.txt`（7270 行） | `7ec22cc676d0691c704f78c9665024b34b60243eb9d7595928d2bf96070497f2` |
| `21-strings-16le.txt`（8 行，无有效宽字符字面量） | `d0d3a899512b2be653c9d656b906272aa214e7ba48c628b228097db05c01a142` |

---

## ① 结论（先给）

1. **2.35.1 的 `Root_Detection` 不是一个「扫 su 路径」的判定体能在这份 `.so` 的明文里找到的东西。**
   本 `.so`（`.text` 平均熵 6.222、309 页里仅 3 页 >7.5 ⇒ **磁盘上未加密**）的明文只提供四类东西：
   ①**报告管道**（`Root_Detection`/`Emulator_Detection` 等键只被「复制」进输出 map，值来自内部 fields map，见 §2.1）；
   ②**判定文案表**（75 槽位，槽 15 = "Launching the App on rooting device is not allowed…"，= 韩文槽 0 的同义）；
   ③**错误码分流**（`20059` 是**静态立即数** `mov w2, #0x4e5b @0x977fc`，进入一张 20xxx/50xxx/31300 的 errcode→类别 switch `@0x1cbb8`）；
   ④**少量明文自检**（uid/euid、`access()` 表驱动、`readdir/lstat/readlink` 目录遍历、`/proc/self/maps` 按名找库、`app_process` 身份校验、emulator/USB 文案）。
   **经典 su 清单、`/proc/self/mounts`、`/proc/self/mountstats`、`/proc/self/environ` 在这份 `.so` 里 0 字面** [实测]。
2. **那些「读得到、字符串里却没有」的通道，物理位置只剩两处**：`assets/AppSealing/*`（21 件，除小头外熵 ≈7.9–8.0 = 加密载荷）与 `classes.dex`（明文，
   里面确有 `/system/xbin/su` 与 `/system/app/Superuser.apk` 两个字面）[实测]。⇒ **静态面能到的最深处 = 「判定结果被复制/被写进 `.hkr`」这一层，再往里（谁置的位）不可达**。
   这与外部逆向的 `load_str(index)` 索引化解密 + 内存 dump 结论一致 [外证]。
3. **在「我们能否改」上天平已经倾斜**：本轮新证否了 triage 的「environ 是唯一便宜面」的**静态前提**（本 `.so` 无 `/proc/self/environ`、
   无 `LD_PRELOAD`、无 `DROIDLOOM_CELL` 字面，`environ` 仅作为 dynsym 导入符号存在 `@0x4bf0`），并证实 `20059` 是**本地静态常量**而非服务器回应
   ⇒ 剩下的可动面只有「报告管道/文案/退出」这类**与判定无关**的东西。**一句话：limbus 在 droidloom 上已无「免重编」的路；能免重编改的只有判定之后的副作用。**

---

## ② 可达性四分类表

判词只有四种：**已阴性**（本仓已有实验把该通道排除）/ **免重编可改**（改 supervisor/override/env 即可，不重建 image）/
**须重建 image**（要改 cell 镜像或 AOSP 侧构件）/ **架构性不可达**（原理上改不了，或静态面到不了）。

| # | 检测项 | `.so` 证据（偏移 / 文件） | 本仓已否证的报告指针 | 可达性判词 |
|---|---|---|---|---|
| 1 | 报告键 `Root_Detection` 的**写出点** | 只找到「复制」型写入：`0xccd78 / 0xccd8c`（func `0xccc68–0xcd1c8`）、`0xcfedc / 0xd03b0`、`0xd08cc / 0xd0da0`；值来自 `&fields[+0x8f6]` 的 getter `0xd0674` | —（本轮新增） | **架构性不可达**（静态只见消费端） |
| 2 | 判定文案槽位：rooting | 消息表基址 `0x1b1090`，槽 15 = `0x1b1090+0x78`，写入 `add x1,x1,#0x7f8 @0x1d2b8` → `bl @0x1d2c0`；文案 `0x14d7f8` len 75（槽 0 = 韩文 `0x14d240`） | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.2 | **架构性不可达**（只决定「显示哪句」，不决定判否） |
| 3 | `ErrCode 20059` 的**指令级来源** | `0x977fc: mov w2, #0x4e5b`（在 func `0x92fc0–0x9f8e4` 内，作为 errcode 实参传给间接回调；同处 `0x977ec` 先发 `0x0c369`=50025） | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §H4 曾判「20059 非 `.so` 静态常量」——**本轮推翻该条** | **架构性不可达**（常量在，但分支条件被混淆） |
| 4 | errcode → 类别分流 | `switch @0x1cbb8`：`0x4e5a`(20058)→`0x1cf6c`、`0x4e5d`(20061) 以下→`0x1cf44`；**20059 落入 `0x1cf44` 档**（`0x1cca4/0x1ccac` 区间判定） | —（本轮新增） | **架构性不可达** |
| 5 | `.hkr` 写 `ErrCode` / `hackingDetectedTimeFromLaunch` | func `0xce094`：`so.rt @0xce180`、`so.hkr @0xce1a0`、`ErrCode @0xce26c`、`hackingDetectedTimeFromLaunch @0xce394` | `archive/20261219-reports-old/limbus-hkr-fields-20261129.md` §20 | **架构性不可达**（写的是别人的结论） |
| 6 | su / Superuser 路径清单（`/system/xbin/su`、`/system/app/Superuser.apk`…） | **`.so` 内 0 命中**（`grep -c` 全 0）；字面在 **`base.apk:classes.dex`**（两串相邻，`strings` 第 1256 行附近） | `archive/20261219-reports-old/limbus-syscall-20261129.md:57`、`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md:33-38`（全 ENOENT） | **已阴性**（阴性对照已做） |
| 7 | `/proc/self/mounts` | `.so` 0 字面；运行期 6 次读（kprobe） | `archive/20261219-reports-old/t57-r1-mounts-20261130.md` §2.6（92→31 行仍杀） | **已阴性** |
| 8 | `/proc/self/mountstats` | `.so` 0 字面；运行期 4 次读 | `archive/20261219-reports-old/limbus-syscall-20261129.md:55`（未中性化） | **架构性不可达**（内核按 superblock 生成） |
| 9 | `/proc/self/environ` + `LD_PRELOAD` + `DROIDLOOM_CELL` | **`.so` 0 命中**：`/proc/self/environ` 无、`LD_PRELOAD` 无、`DROIDLOOM_CELL` 无；`environ` 仅在 dynstr `@0x4bf0`（导入符号名） | `archive/20261219-reports-old/limbus-appsealing-root-bypass-20261202.md` F1#3（当时把此面列为「唯一便宜且未被否证」） | **须重建 image**（要动 cell init/zygote 派生面；且静态前提已被本轮削弱） |
| 10 | `/proc/self/maps`：**按名找注入库/自身基址** | func `0xb7b34`：`/proc/self/maps @0xb7c0c`、`sscanf "%zx-%zx %s %lx …"` `@0xb7cac`、`strstr libcovault-appsec.so @0xb7cec`、`base.apk @0xb7d00`、`libil2cpp.so @0xb7d58`；另有 `0x8f920`（`com.ProjectMoon.LimbusCompany`/`ASBA:%p`） | `archive/2026-12-21-old-reports/limbus-maps-content-20261205.md`（上轮判「不可判定」） | **已阴性**（判据=「按名」而非「按内容」，见 ⑨ 专项②） |
| 11 | `/proc/self/maps`：**读内容/比对签名** | **不存在**：`0xa88f0` 只 `open/read/sscanf` 首部（`%zx-%zx %s %*x %*s %*d %s`），无 read 后哈希/比对的调用序列（无 `crc32/inflate/memcmp` 紧随） | 同上 | **已阴性**（本轮新增否证） |
| 12 | maps → `app_process` 身份校验 | func `0x42484`：`app_process @0x43140`、`/system/bin/ @0x43184`、`"%s: Not verified app process" @0x447e4` | —（本轮新增） | **已阴性**（cell 内 zygote/app 都是真 `app_process64`，`archive/2026-12-21-old-reports/limbus-syscall-r24-20261205.md` §2 进程族可对照） |
| 13 | `getuid()/geteuid()` 是否为 0 | `0xd1174 / 0xd117c`（func `0xd1100` 入口，最早两处） | `archive/2026-12-21-old-reports/limbus-syscall-r24-20261205.md` §2（app uid 10105 / ip_service 90000） | **已阴性**（非 root uid） |
| 14 | 调试器：`TracerPid` / `ptrace` | `ptrace@plt` 3 处：func `0x1ab50`（`ptrace+waitpid`）、`0x1abf0`；调用者自瞄 own fork 子进程 | `archive/2026-12-21-old-reports/limbus-syscall-r24-20261205.md` §4 | **已阴性**（H2：`TracerPid=0`） |
| 15 | 表驱动 `access()` 路径检查 | func `0xd1100`：`access @0xd152c`；路径来自运行期表（16 B stride 循环 `0xd1490`，`ldr w1,[x23+x2]`），**非字面** | `archive/20261219-reports-old/limbus-syscall-20261129.md:57` | **架构性不可达**（路径在密文/运期表，静态取不出） |
| 16 | 目录遍历 + `readlink` 抹链 | `0xd1100`：`lstat @0xd3360`、`readlink @0xd3388`、`readdir @0xd34a8`、`closedir @0xd3a2c`；`0x45078`：`readdir @0x46588`、`lstat @0x46778`、`readlink @0x467a0`、`access @0x46de8` | `archive/2026-12-21-old-reports/limbus-syscall-r24-20261205.md`（`/proc/self/fd` 全表枚举 3270 `readlinkat`） | **架构性不可达** |
| 17 | Emulator / Houdini | func `0xd640c`：`Emulator_Detection @0xd6b04`、`Emulator_ProductName @0xd6b10`、`HoudiniSystem @0xd6aa8`、`/data/ @0xd543c` | `archive/20261219-reports-old/limbus-hkr-fields-20261129.md`（`.hkr` `Emulator_*` 全空） | **已阴性** |
| 18 | USB 调试 / 开发者选项 | 文案 `0x14db90`（USB debugging）/`0x14dc30`（Developer Options）；判定文案槽在 §2 同表 | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §H1（`adb_enabled 0` 无效） | **已阴性** |
| 19 | `/system/etc/hosts` 被改（Payment Bypass 位） | `.so` 0 字面（`open/fopen` 25 次是运行期观测，路径来自密文面） | **2026-12-08 第五十轮已补内容比对**：`reports/limbus-hosts-r50-20261208.md`（镜像侧 `sha256 425c3e71…1ff4`、2 行 / 56 B，与 AOSP 原版**逐字节 diff=0**；override 表无 hosts） | **已阴性**（原版，未被改；r50 实测推翻本行旧判「未否证」） |
| 20 | `ro.*` 属性面 | **`.so` 无 `__system_property_get` 导入**（`13-nm-D-undefined.txt` 全表核过）；仅 `ro.build.version.sdk=` `0x14d060` 与 `/system/build.prop` `0x14d078`（xunwind 取 SDK 用） | `archive/20261219-reports-old/limbus-prop-experiment-20261129.md`、`archive/2026-12-21-old-reports/limbus-singlekey-bootimage-r30-20261206.md`（三键全阴性） | **已阴性** |
| 21 | 自身完整性 / sealed dex 自校验 | `25ea0`（`%s/sealed%d.obk` `0x154458` 族）、`7667c`（`%s/appsealing.dex`、`seal eh.bdc`）、`0x3ca78`（`%s/%s.ehk`）、`0x600c0` | `archive/20261219-reports-old/limbus-appsealing-20261129.md` §5（止损条件：不改 APK） | **架构性不可达**（改它就是越界 patch/hook） |
| 22 | 加密检测载荷本体 | `assets/AppSealing/` 21 件：`di` 87936 B H=8.00、`si` 194933 B H=7.05、`0.t/1.t/2.t/5.t` H=7.99、`hr` 7776 B H=7.98（均含 ~12 B 明文头后即随机） | —（本轮新增） | **架构性不可达**（静态不可读） |
| 23 | 反注入：`scan_maps_for_name` + `FAST_SEARCH_MAPS` | `FAST_SEARCH_MAPS__ @0x154950` / `..._SYMBOL__ @0x154968`（func `0x40d48`）；`8f920` 的 `scan` 语义与 [外证] 的 `scan_maps_for_name("libcovault-appsec.so")` 对齐 | —（本轮新增） | **须重建 image**（droidloom 的 interposer 只影响 maps 行，改它=换 image 形态） |
| 24 | 判定后的执行体（alert + kill + SIGALRM） | `signal(14)/alarm` 组合、`popen/system` 3 处、文案 `Insufficient memory, Kill Process …` `0x15491b` | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.3 | **免重编可改**（但属「判定之后」，改了也不改结论 ⇒ 无收益） |

**四类计数（24 行）**：**已阴性 10 行**（#6/7/10/11/12/13/14/17/18/20）、**免重编可改 1 行**（#24，且与判定无关）、
**须重建 image 2 行**（#9/23；#19 已由 r50 `reports/limbus-hosts-r50-20261208.md` 判「已阴性」）、**架构性不可达 10 行**（#1/2/3/4/5/8/15/16/21/22）。

---

## ①.5 三个必须单独交代的读数

### (a) `20059` 是**本地静态常量**（推翻旧报告的 H4 条）

```
$ grep -inP '\b0x4e5b\b' out/limbus-static-r49-20261208/30-disasm.txt
132721:   977fc:	mov	w2, #0x4e5b                	// #20059
```
[反汇编] `0x977fc` 在 func `0x92fc0–0x9f8e4`（约 51 KB，含混淆的间接调用/xor 指针）内；上一句 `0x977f8: mov x0, x24`（snprintf 出来的缓冲），
再上一段 `0x977ec: mov w0, #0xc369 (50025)` + `blr`。**读法（[推断]，中置信）**：这是「先把 50025 类错误交给回调，再把 20059 交给回调」的
错误上报序列，触发条件是紧随其后的缓冲形状检查（`ldrb [x0,#4..7]` == `0x20/'2'/'0x1f'/'0xd6'` 那组签名）。**未证**：该分支的上游是「root 判定」还是「license/响应解析」。
⇒ 不能写成「已定因」，只能写「20059 的发出点在 `0x977fc`，且它是编译期常量」。

### (b) `Root_Detection` 键只有「消费者」

`.so` 内 `%s` 引用 `0x157848` 共 8 处，**全在 `0xcc81c / 0xccc68 / 0xcfc84 / 0xd0674` 四个 func 内，全部是 getter 形态**：
`adrp 193000; ldr [x0,#3000]; ldr [x0]; add x0,x0,#0x8f6`（fields map 基址）→ `d0674(fields, "Root_Detection")` → `cc77c(out_map, "Root_Detection", value, 0)`。
`0x8f6` 对**所有**键（createdTime/GUID/COREVERSION/Root_Detection/Emulator_Detection/…）都相同 ⇒ 它确实是「公共 fields map」基址偏移。
⇒ **静态面看不到谁往 fields 里写 `Root_Detection=1`**。这与 `assets/AppSealing/*` 加密载荷（#22）拼起来才自洽。

### (c) 专项核两处历史悬案

- **悬案①（environ / LD_PRELOAD / DROIDLOOM_CELL）——结论：本 `.so` 与明文 dex 均无字面，静态面不支持该前提。**
  `grep -c` 读数：`/proc/self/environ`=0、`LD_PRELOAD`=0、`DROIDLOOM_CELL`=0（`.so` 与 4 个 dex 全 0）；`.so` 里唯一 `environ` 是 dynstr `@0x4bf0`。
  [外证] Appsealing-Reversal 的「Rooting」节只写了两行（`fopen /proc/self/mountstats`、`fopen /proc/self/environ // maybe check environment variables`），
  且作者自陈「I was quite lazy here」，并说明路径类字符串是 `load_str(index)` 索引化解密出来的
  （`load_str(0x20uLL, v19); // /proc/`，<https://github.com/ARandomPerson7/Appsealing-Reversal>）。
  ⇒ **「静态无字面」不能判「读不到 environ」**；但也不能再拿「AppSealing 一定读 environ」当立项前提。
  可达性上仍归 **须重建 image**：要动它只能改 cell 的 init/zygote env 派生面（supervisor 注入 `DROIDLOOM_CELL`/`LD_PRELOAD`），
  而 `archive/20261219-reports-old/limbus-appsealing-root-bypass-20261202.md` F2 已指出这两个 env 同时是 binder/apex compat 开关，不能一刀删。
- **悬案②（`/proc/self/maps` 用法）——结论：2.35.1 明文里是「按库名/基址找」，不是「读内容/签名」。**
  - 按名：`0xb7b34` 里 4 个 `strstr`（`libcovault-appsec.so` / `base.apk` / `libmonobdwgc-2.0.so` / `libil2cpp.so`）`@0xb7cec/0xb7d00/0xb7d14/0xb7d24`，命中后 `0xb7f2c open(...,O_WRONLY)` + `0xb7f40 write(fd,·,32)`（写 32 B 记录，非读内容）。
  - 按名（进程身份）：`0x42484` 找 `app_process` + `/system/bin/` 算基址，失败打 `"%s: Not verified app process"`。
  - 只解析不比对：`0xa88f0`（`/proc/self/maps @0xa8938`）`open→read→sscanf`，之后即 `close`；无哈希/`memcmp`。
  - 反证项：全 `.so` 无 `/proc/self/maps` + `crc32/inflate/memcmp` 的组合（`0xa88f0` 的 PLT 面只有 `open/lseek/read/sscanf/close/usleep`）。
  ⇒ 与 `archive/2026-12-21-old-reports/limbus-maps-content-20261205.md` 的「内容面不可判定」相比，本轮把**明文面**收了：**明文不读 maps 内容**；
  若运行期真读内容，那也在 #22 的密文载荷里（[推断]）。

---

## ③ 每条判词的判据命令（可复跑，全部只读）

```bash
cd /home/xuqianhui/y700-elden/out/limbus-static-r49-20261208
# 0 取件与指纹
sha256sum libcovault-appsec.so ../limbus-howto-20261205/ex/lib/arm64-v8a/libcovault-appsec.so   # → 00-sha256.txt
aarch64-linux-gnu-readelf -dS libcovault-appsec.so                                              # → 10/11-*.txt（NEEDED: liblog/libdl/libz/libandroid/libstdc++/libm/libc）
aarch64-linux-gnu-nm -D --defined-only libcovault-appsec.so | grep -E 'Check_Covault|JNI_OnLoad|get_ptr|H5LogReport'
# 1 字符串面（ascii + 16le，自己复跑并记 sha）
strings -a -t x libcovault-appsec.so > 20-strings-ascii.txt        # 7270 行
strings -a -t x -e l libcovault-appsec.so > 21-strings-16le.txt     # 8 行
# 2 反汇编 + 函数边界（.eh_frame FDE）+ 每函数串/PLT 归并
aarch64-linux-gnu-objdump -d --no-show-raw-insn libcovault-appsec.so > 30-disasm.txt
aarch64-linux-gnu-readelf --debug-dump=frames libcovault-appsec.so > 34-eh-frames.txt   # 3201 个 FDE
python3 35-analyze.py    # → 40-func-strings.tsv(2418) / 41-func-plt.tsv(3767) / 42-func-index.tsv(3201)
# 3 关键偏移复核
python3 32-xref.py 14d7f8 14d848 14da18 157848 14ce68 14dcd0 155ac8 > 33-xref-detection-msgs.txt
awk '/^   1cbb8:/,/^   1cd34:/' 30-disasm.txt > 44-errcode-switch.txt          # errcode→类别 switch
grep -inP '\b0x4e5b\b' 30-disasm.txt                                          # → 0x977fc（20059 立即数）
grep -c -a '20059' libcovault-appsec.so dex/*.dex                              # 全 0（明文无 "20059" 文本）
# 4 密文载荷熵
unzip -o -j ../limbus-howto-20261205/base.apk 'assets/AppSealing/*' -d appsealing-assets
python3 - <<'PY'   # 逐件熵（H≈8 ⇒ 加密）
import math,collections,os
for f in sorted(os.listdir('appsealing-assets')):
    d=open('appsealing-assets/'+f,'rb').read(); c=collections.Counter(d); n=len(d)
    print(f,n,round(-sum(v/n*math.log2(v/n) for v in c.values()),2),d[:8].hex())
PY
# 5 明文 .text 是否加密（否）
python3 -c "
import math,collections
d=open('libcovault-appsec.so','rb').read()
print(sum(-sum(v/4096*math.log2(v/4096) for v in collections.Counter(d[o:o+4096]).values()) for o in range(0x17130,0x17130+0x135c90,4096))/309)"
```

**未做（本轮显式不做）**：Ghidra/r2 反编译、密文载荷内存 dump、dex 方法级反编译（无 baksmali/jadx/androguard 在位，且不装大件；
`classes.dex` 的字面量只在 `strings` 层定位，**未映射到具体类/方法**——登记为缺口）。

---

## ④ 零设备 / 零外发 / 零补丁 声明

- **未触碰设备**：本轮全程主机侧，没有 ssh/`device-ctl`/`droidloomctl`/`fastboot`/`adb`，没有重启 cell、没有开采集窗、没有写 `/tmp` 到设备。
- **未改任何补丁**：`patches/`、`patches-userland/`、`TASKS/` 下文件零改动（本轮只写 `reports/` 与 `out/limbus-static-r49-20261208/`）。
- **零外发**：只做了一次只读 `curl` 取公开 README（`raw.githubusercontent.com`，走默认代理 env，**未用 `--noproxy '*'`**，`timeout -k` 包裹）。
- 所有外部命令均 `timeout -k` 包裹；未安装任何新软件包。

---

## ⑤ 下一动作（≤2 条，含成本与推翻条件）

1. **（成本 ~0.5 h，纯主机）把 #19 `/system/etc/hosts` 的内容面收掉**：从 `base.apk` 同级镜像源（或 cell 镜像的 `/system/etc/hosts` 只读拷贝，
   若手边有离线镜像）取原版 hosts 与 cell 现值 `cmp`，并核对 `.so` 侧「Payment bypass 位」文案槽（`0x14d908`）是否曾被置位（读 `.hkr` 历史件即可，无需上机）。
   **推翻条件**：若 hosts 与镜像逐字节相同 ⇒ 该位排除，`Root_Detection` 的候选面进一步收缩到「密文载荷 + environ 类」。
2. **（成本 ~2–3 h，纯主机）对 `assets/AppSealing/di` / `si` 做「解密入口定位」而非全量解密**：在 `libcovault-appsec.so` 里定位读取
   `assets/AppSealing/*` 的 open/read 链（已知 `25ea0`/`7667c`/`28b78` 族与 `AAssetManager_open` 面），确认解密函数与轮数/密钥来源是否可从明文恢复。
   **推翻条件**：若密钥来自 `.so` 内明文常量（AES1_KEY 占位串 `0x1b0018` 那条）⇒ 有可能离线解出 `di/si`，则「架构性不可达」降级为「须重建 image」；
   若密钥来自服务端/设备绑定 ⇒ 维持「架构性不可达」，本条到此为止、不再派 lane。

---

## 附：本轮产出件（`out/limbus-static-r49-20261208/`）

| 件 | 内容 |
|---|---|
| `00-sha256.txt` | `.so` 双副本 sha256（本轮 + 历轮 ex/ 副本一致） |
| `10-readelf-hd.txt` / `11-readelf-S.txt` / `12/13-nm-D-*.txt` | ELF 头/动态段/节表/导出（277）/未定义导入（218） |
| `20-strings-ascii.txt`（7270）/`21-strings-16le.txt`（8）/`22-strings-sha.txt` | 字符串面 + 自算 sha |
| `30-disasm.txt`（318774 行）/`34-eh-frames.txt`（3201 FDE） | 反汇编 + 函数边界 |
| `32-xref.py` / `33-xref-detection-msgs.txt` | adrp/add·adrp/ldr 有效地址 xref 扫描器与检测串 xref 结果 |
| `35-analyze.py` / `40-func-strings.tsv`（2418）/`41-func-plt.tsv`（3767）/`42-func-index.tsv`（3201） | 函数↔字符串、函数↔PLT 归并 |
| `43-plaintext-paths.tsv`（44 条） | 明文路径/文件名清单（判定「哪些通道明文里有」的直接依据） |
| `44-errcode-switch.txt` / `45-msg-table.txt`（75 槽） | errcode 分流 switch / 判定文案表 |
| `appsealing-assets/`（21 件 `assets/AppSealing/*`）/`dex/`（4 件 dex） | 加密载荷与 dex 原文（供下轮复用） |

## 附：外部资料对账（逐条，带 URL）

| 外证说法 | 本机 2.35.1 实测/反汇编 | 差异判读 |
|---|---|---|
| `fopen /proc/self/mountstats`（Rooting 节） | `.so` 无该字面；kprobe 4 次读（历轮） | 一致（路径经 `load_str` 索引解密，静态无字面） |
| `fopen /proc/self/environ // maybe check env for su` | `.so`/dex 全 0 字面；无 `LD_PRELOAD`/`DROIDLOOM_CELL` | 无法证实；作者自陈「maybe」 |
| Payment bypass = 仅查 `/system/etc/hosts` 改动 | `.so` 无字面；kprobe `open/fopen` 25 次 | 一致（内容面仍未比对，见 ⑤-1） |
| Debugger = 仅 `/proc/pid/status` 的 `TracerPid` | `.so` 有 `ptrace@plt` 3 处但自瞄 own child；`.hkr` 无 debugger 位 | 略强于外证（本机未观测到 TracerPid 通道命中） |
| Frida = `/proc/self/task/<tid>/status` 查任务名 | `.so` 有 `/proc/%d/task/%d/comm` `0x14d198` 与 `/proc/%d/task` `0x14d1b0`（`0x1aa14`，`opendir/readdir`） | 一致 |
| 入口做 `scan_maps_for_name("libcovault-appsec.so")`，路径串走 `load_str(index)` | `0x8f920`/`0xb7b34` 的 `strstr(libcovault-appsec.so)` + `FAST_SEARCH_MAPS__` 标记 | 一致（结构同型） |
| 「native 库部分加密、需内存 dump」 | 本件 `.text` **未**加密（H=6.222，仅 3 页 >7.5）；加密的是 `assets/AppSealing/*` | **不一致**：本版本静态可读，加密体是载荷不是 `.text` |
