# T57 下一步判别性实验设计：mounts 文本 vs `getenforce=Disabled`（2026-11-30，纯主机侧）

> **边界**：本工单只做设计，**未 issue 任何设备命令**（禁止：安装/写盘/重启/登录/启动 app），未 commit、未发信、未改仓内代码或配置。
> 唯一写入 = 本文件。全部结论标「实测 / 静态 / 推断」。
> 引用源码树：`build/droidloom-54-src`（= 设备在跑的 release 54 + 6 条本地补丁；补丁 hunk 只在 `development.rs:~380/~490/~559`，**不触及挂载代码**，见 `archive/20261219-reports-old/droidloom-54-rebuild-20261129.md` §14）与 `build/sync-droidloom-20261129`（上游 `bb527c6f` "Package release 54"）。

---

## §0 结论先行（三条）

1. **mounts 文本的「脏」不是 droidloom 的某一段 bind 造成的，而是四个独立来源叠出来的**（实测+静态）：`ip netns exec` 的 sysfs 重挂（61 条，带品牌串）、supervisor 的逐文件 override（62 条）、`/data` 与共享目录的宿主目录直挂（20+10 条）、`/run` 上的 socket/配置单文件 bind（26 条）。**其中 61 条的品牌串根本不在 droidloom 源码里**，而在 iproute2 `lib/namespace.c:92`——这是本轮新取证。
2. **「把 mounts 弄干净」存在一条语义可控的可行切片**（实测代码可指到行）：还原 sysfs 的 s_id + 删 `/system/xbin` override + 摘 10 条 `compat/removed-app` 空目录覆盖 ⇒ `grep -c droidloom /proc/self/mounts` 从 **171 → 99**、总行数 326 → 315，**无破坏面**（唯一副作用 = 10 个被 droidloom 主动隐藏的 stock app 会重新出现）。**其中 O1（只改 sysfs `s_id`）语义零变化，是唯一合格的阴性对照载体。**
3. **② 「只把 getenforce 变 Enforcing」在本栈上没有真解**（静态，已在 `archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` 判死）：宿主内核无 `CONFIG_SECURITY_SELINUX`、`selinux_compat.c:63/65` 恒返回 0。②只能做「外观版」（shim 撒谎 + 伪造 `/sys/fs/selinux/`），且**其前提（AppSealing 是否读过 selinuxfs）当前完全未取证**——现有 kprobe 过滤器把 `/sys/**` 与多数 `/proc/**` 排除在外。所以 **R0（去过滤重采 trace）必须先做，成本≈一次 launch、零改动**。

---

## §1 mounts 文本到底是怎么生成的（file:line + 紧固命令）

### 1.1 内核渲染规则：`/proc/<pid>/mounts` 没有实体文件

`/proc/self/mounts` 是符号链接 → `/proc/<pid>/mounts`，内核按**该进程 mnt ns 的挂载表**现场渲染（`fs/proc_namespace.c:show_vfsmnt()`；静态/内核语义，非本仓源码）。每行由「源 sb 设备号 + **root（挂载根在源 sb 内的路径）** + 挂载点 + flags + fstype + **源 sb 名 `sb->s_id`**」拼成。

**⇒ 只有两种改法**：(a) 让挂载表里少几条/换条；(b) 让 app 读到的不是内核这份（改 ns 或覆盖该 procfs inode）。任何「改文本」的愿望都必须落在这两者之一。

### 1.2 四层来源（谁建的）

| 层 | 谁 | 证据等级 | 关键 file:line |
|---|---|---|---|
| L0 | 内核渲染 | 静态 | `fs/proc_namespace.c`（内核，非本仓） |
| L1 | **iproute2 `ip netns exec`**：`setns(CLONE_NEWNET)` → `unshare(CLONE_NEWNS)` → `mslave /` → **`umount2("/sys")` + `mount(name,"/sys","sysfs")`** | **实测**（见 1.2.1 签名）+ 静态（上游源码） | iproute2 `lib/namespace.c:61-93`，关键行 **`:92` `mount(name, "/sys", "sysfs", mountflags, NULL)`**（main，2026-11-30 抓取；该函数自 v3.11 起未变，patchwork `1418493334` 系列） |
| L2 | droidloom `unshare --mount --pid --mount-proc ...` 包装 | 实测（代码） | `runtime/droidloom-supervisor/src/development.rs:496` `.args(["netns","exec", network.namespace(), "unshare"])`；netns 名 = `format!("droidloom-u{uid}")` @ `development_network.rs:52` |
| L3 | droidloom-supervisor `enter_development_cell()` 一次性建 ~100 条 | 实测（代码）+ 实测（mountinfo 对得上） | `development.rs:861-1027`（下表逐条） |
| L4 | Android init / apexd 挂 APEX loop | 实测（mountinfo 里 `/dev/block/loop3x`） | AOSP；本仓只在注释里依赖它（`project_loop_sysfs`，`development.rs:1671-1681`） |
| L4' | **每个 app 的 mnt ns = zygote fork 后 `unshare(CLONE_NEWNS)` 新建**（内容 = cell ns 的克隆） | 实测（`archive/20261219-reports-old/limbus-mounts-experiment-20261129.md` §2B-1 strace 原文） | — |

**负证据（重要，防误判）**：**没有 lxc、没有 mount.entry、没有 fstab**。
```sh
cd build/droidloom-54-src && rg -n -i 'lxc|mount\.entry|\.fstab' -g '!target' --type rust runtime/ tools/ android/   # 实测：0 命中
rg -c 'libc::mount\(' runtime/droidloom-supervisor/src/*.rs   # 实测：development.rs:1、cpu_placement.rs:1（唯一 mount(2) 调用点，其余走 mount_syscall）
```

#### 1.2.1 「`sysfs droidloom-u1001`」的签名证明（本轮新取证）

cell mountinfo 里 61 条 sysfs 桥的源 sb = `0:59`、`sb->s_id` = **`droidloom-u1001`**（实测：`reports/artifacts/limbus-m-20261129/cell-mountinfo.txt:95-155`）。而 droidloom 源码里**不存在任何** `"droidloom-u{...}"` 的 mount 源串（实测：全树 `rg 'droidloom-u'` 只命中 `development_network.rs:52` 的 netns 名）。`0:59` ≠ 宿主 sysfs 的 sb ⇒ **是另一次 sysfs 挂载**，且 s_id 逐字等于 **netns 名** ⇒ 唯一自洽解释 = iproute2 的 `netns_switch()` 用 netns 名当源串重挂 `/sys`。
**⇒ 这 61 条的品牌串是「netns 名泄漏」，不是挂载结构问题**；改名就能拔掉，且**不改任何语义**（见 §2-O1）。

> 诚实标注：设备上的 iproute2 版本未读（禁 ssh），故上游行号为 `main`；「设备上跑的确实是这段代码」是**推断**，依据 = s_id 与 netns 名逐字相等 + `0:59` 独立 sb 这两个签名。

### 1.3 171 条的品牌串分布与生成点（实测分类 + 静态 file:line）

artifact：`reports/artifacts/limbus-m-20261129/cell-mountinfo.txt`，**326 行，含 "droidloom" 171 行**（`awk`/`grep -c` 实测本轮复算）。

| 类 | 条数 | 源设备 / `sb->s_id` | root 字段（宿主路径明文） | 生成点（file:line） | 备注 |
|---|---|---|---|---|---|
| **A** runtime 文件覆盖 | **62** | `ext4 /dev/sda17`（宿主根分区） | `/usr/lib/droidloom/runtime/...` | `development.rs:904-943`（循环 `android_file_overrides`）；`:900`（`android_init`→`/system/bin/init`）；`:888`（selinux compat） | 含 `overrides/vendor/build.prop`、`/system/xbin`←`compat/no-su`、10×`compat/removed-app` |
| **B** sysfs 桥 | **61** | **`sysfs droidloom-u1001`**（sb 0:59） | `/devices/...` | `development.rs:1505`（cell `/sys` = tmpfs）+ `:1574` cpu / `:1618` power_supply / `:1671` block，均 `bind_mount`→`:1221` | 40×`pmic-glink` power_supply 单文件 + 19×cpu + 1 block + 1 |
| **C** `/data` 与共享目录 | **20** | `ext4 /dev/sda17` | `/var/lib/droidloom/users/1001/data/...` | `development.rs:959`、`:964`（`mount_host_storage`→`:1143`）；`:960` `gapps::prepare_data`；`share_storage_into_cell` `:1335`（idmapped） | 另有 **10 行** `root=/home/xuqianhui1001/下载…`（不含 "droidloom" 串，但是显性宿主指纹，实测 `grep -c '/home/'`=10） |
| **D** 配置/socket 单文件 bind | **26** | `tmpfs tmpfs`（宿主 `/run`，sb 0:30） | `/droidloom/cells/u1001/...`、`/droidloom/*.sock` | `:970`→`bind_boot_parameters`:2163 / `bind_mount`:2177（`/proc/cmdline`）；`:977-980` `app_properties::prepare`（build.prop×5、init.rc、cgroups.json、task_profiles.json）；`:982`→`bind_adb_configuration`:2263（`/adb_keys`）；`create_private_dev`:966/:1916 → socket bind `:2055/:2077/:2119`（12 条）；bpf sysctl `:1496`→`:1635` | 挂载点本身是强指纹（tmpfs 正好落在 `/system/build.prop` 上） |
| **E** droidloom APEX | **2** | `ext4 /dev/block/loop31` | `/` | AOSP apexd（L4） | 名字含 `audio.droidloom`，源设备看起来「很真机」 |

> 计数勘误：T57 行文写 C=21，本 artifact 复算是 **20**（`grep -c '^.*var/lib'`=20）。差 1 与历史 171→172 的 +1 同源、不影响任何结论（`archive/20261219-reports-old/limbus-hkr-fields-20261129.md` §2.1 已注）。

### 1.4 紧固命令（本机实跑，复核 §1.2/§1.3 的每条断言）

```sh
# ① 品牌串**互斥**分区（实测：A=62 B=61 C=20 D=26 E=2 sum=171；注意单串计数不可相加，
#    /usr/lib/droidloom 与 /droidloom/ 互相包含，单串 grep 会给出 62/61/20/108/2）
cd reports/artifacts/limbus-m-20261129
awk '/usr\/lib\/droidloom/{a++;next} /droidloom-u1001/{b++;next} /var\/lib\/droidloom/{c++;next} /audio\.droidloom/{e++;next} {d++} END{print "A="a,"B="b,"C="c,"D="d,"E="e,"sum="a+b+c+d+e}' <(grep droidloom cell-mountinfo.txt)
for p in /usr/lib/droidloom droidloom-u1001 /var/lib/droidloom audio.droidloom; do printf '%s -> ' "$p"; grep -c -- "$p" cell-mountinfo.txt; done
# ② sysfs sb 签名（实测：0:59 + s_id=droidloom-u1001，61 条）
grep 'sysfs droidloom-u1001' cell-mountinfo.txt | awk '{split($0,a," - "); print a[2]}' | sort | uniq -c
# ③ 生成点（静态）
cd ../../../build/droidloom-54-src
awk 'NR>=861 && NR<=1030 && /mount_read_only_image|mount_synthetic_system_root|bind_mount|mount_host_storage|mount_proc_and_sys|bind_boot_parameters|app_properties::prepare|pivot_into_cell_root/' runtime/droidloom-supervisor/src/development.rs
# ④ 无 lxc/fstab（静态，0 命中）
rg -n -i 'lxc|mount\.entry|\.fstab' -g '!target' --type rust runtime/ tools/ android/
# ⑤ iproute2 侧（上游，非本仓）
timeout -k 5 60 curl -sS https://raw.githubusercontent.com/iproute2/iproute2/main/lib/namespace.c | sed -n '61,93p'
```

---

## §2 「让 app 看到干净 mounts」的可行改法清单（不改代码，只设计）

判定口径：**削减量**两列分开写——① `grep -c droidloom /proc/self/mounts`（品牌串）/ ② 总挂载行数。**阴性对照资质** = 该改法是否「语义零变化、只动文本」；只有这类改法能用来校验「实验体系本身是否对任意扰动敏感」。

| # | 改动点（file:line） | 削减 ①品牌串 / ②总行 | 对现有功能（sysfs 桥 / `/data` / 图形链）的风险 | 阴性对照？ | 需重编？ |
|---|---|---|---|---|---|
| **O1** | 还原 sysfs s_id：在 `enter_development_cell()` 开头（`development.rs:861-864` 之间）加 2 行 `umount2("/sys",MNT_DETACH)` + `mount("sysfs","/sys","sysfs",MS_RDONLY,…)`（不依赖改 iproute2 调用点，避免碰 `--kill-child/--forward-signals` 语义，见 `:496-505`） | **-61 / 0** | **无**（同内容 sysfs，只是换 sb 名；cell `/sys` 本来就是 tmpfs） | **✅ 最佳**（语义零变化，纯文本） | 是（droidloomd，`cargo build -p droidloom-supervisor` 13 s） |
| **O2** | 删 `cell.json` 里 `/system/xbin`←`compat/no-su` 这条 override（模板 `packaging/cell-spec-arm64.json:50`；设备 `/etc/droidloom/cell.json`） | **-1 / -1** | ≈0（只少一个 PATH 目录，见 `:1017` PATH；无 stock app 依赖它） | ✅（最小扰动） | 否（配置 + cell 重启） |
| **O3** | 删 10 条 `compat/removed-app` 空目录覆盖（`cell-spec-arm64.json:39-48`） | **-10 / -10** | 中低：Browser2/Calendar/Camera2/Contacts/DeskClock/Dialer/Gallery2/messaging/QuickSearchBox/PrivateSpace **会重新出现**（可启动、可能自启），无崩溃面 | ⚠️ 弱（app 回来 = 非零语义；只在「空目录覆盖系统 app」本身就是嫌疑面时才当变量） | 否 |
| **O4** | 12 条 socket bind → symlink（`development.rs:2055/2077/2119` 改 `symlink`，目标 `/dev/socket/droidloom/*` 在 cell root tmpfs 可写） | **-12 / -12** | 低（`connect()` 走路径解析，权限仍由内核 socket inode 判）；但会暴露 `readlink` 宿主路径 | ❌（改管线） | 是 |
| **O5** | sysfs 60 条单文件投影 → 3 条子树 bind（`development.rs:1574/1618` 合并，`:1671` 已是大目录） | **-58 / -58** | 中：暴露 hotplug/freq/uevent 文件（ro 保护仍在，写会失败），Android cpufreq/health HAL 行为可能变；`development.rs:1528-1531` 的注释明确说这是有意排除的 | ❌（功能面变） | 是 |
| **O6** | A 类 62 → 0：把 runtime 覆盖**烧进** system/product/system_ext 镜像（`tools/droidloom-update/src/assemble.rs:640` 现在只**校验** override 并写 cell.json，需新增 payload→image 合并；再 `candidate-stage` 重打） | **-62 / -62** | 高：镜像重编 + 升级路径重排，失去 per-file override 灵活性 | ❌ | 是（镜像） |
| **O7** | C 类 20 → 0：`/data` 改 loop 镜像（`data_dir` 指向 ext4 image） | **-20 / 0** | 高：数据迁移、宿主直读/备份/媒体扫描全链路（`storage_backup/storage_migration`） | ❌ | 配置 + 迁移 |
| **O8** | 10 条共享目录（`root=/home/xuqianhui1001/下载…`）改挂进 loop 镜像内或不挂 | **0 / -10**（品牌串本来不含） | 中：Download/Pictures 直通丢 | ❌ | 配置 |
| **O9** | app 视角覆盖（原 2B-A）：droidloomd spawn-watch → 复用 `development.rs:1366` `setns(CLONE_NEWNS)` → 把过滤版文件 bind 到该 ns 的 `/proc/<pid>/mounts`、`mountinfo`、`mountstats` | **-171（app 视角）/ 0（cell）** | 低（只影响目标 app），但属**新功能** + +100 ms 竞态 | ❌（这是「阳性判决器」本身） | 是（新功能） |
| **O10** | `hidepid=` / `subset=` | **0 / 0** | — | — | — |

**O10 为什么是 0（实测语义，别浪费时间）**：`hidepid=` 隐藏的是**别的用户/别的进程**目录，`subset=` 限制的是 `/proc/<pid>` 可见子集；**进程自己的 `/proc/self/mounts` 永远可见**。二者都不改挂载表。

**降序推荐序**：O1 → O2 → O3（一轮做完 = 品牌串 171→99、行数 326→315、无破坏面，O1 可单列作阴性对照）→ O4/O5（结构线，需重编，成对做）→ O6（长期正解，独立立项）→ O9（只在 O1-O5 都阴性后才值得）。

---

## §3 判别实验矩阵（全部未执行：本轮禁动设备）

判定规则（先定，再跑）：**阳性** = `Kill Process` 计数 0 ∧ 进程存活 ≥60 s ∧ 新 `.hkr` 的 `Root_Detection` 为空；**阴性** = 出现 kill ∧ `Root_Detection=1`；**部分阳性**（存活但弹 `AppSealingAlertDialog` 或停在 starter 页）= 另立假设，不算通过。
每行前置门（沿用 `limbus-prop-experiment` 的教训）：`adb shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany` 必须**可解析**——改 cell 启动面（cell.json/重编 supervisor）都有把 launcher activity 打没的历史。

| 行 | 变量（只动这一个面） | 预期阳性 | 预期阴性（⇒ 该面不是判据） | 代价 | 判据方式 |
|---|---|---|---|---|---|
| **R0**（前置取证，建议先做） | **不改任何东西**：kprobe 去过滤重采（现有过滤器排除了 `/sys/**` 与多数 `/proc/**`，见 `archive/20261219-reports-old/limbus-syscall-20261129.md:§2` 的 `F=` 串） | 拿到判定线程**完整**路径清单，看清它是否 `open/stat` 过 `/sys/fs/selinux/enforce`、`/proc/self/mountinfo`（vs `mounts`）、`/proc/self/status`、`/proc/version`、`/proc/filesystems`、`/proc/cpuinfo` | 清单里**没有** selinuxfs ⇒ ② 行直接不必做（省一轮） | **1 次 launch，cell 不重启，零改动** | 自动（事件路径集合；命令见下 A） |
| **R1** | **只把 mounts 弄干净**（SELinux 不动）：O1+O2+O3（保守子集）→ 若阴性，再跑 O1..O5（激进，行数 326→~245） | `.hkr Root_Detection` 空、无 kill、存活 >60 s | mounts 文本（含品牌串 + 数量/源设备异常）**不是**判据 | **需 cell 重启**（O1 需重编 droidloomd ≈13 s 编译 + 装 + 重启 cell；O2/O3 只需改 cell.json + 重启） | 主判据自动（B），画面人工兜底 |
| **R2** | **只把 getenforce 变 Enforcing**（mounts 不动）：两件套 — ① `android/selinux-compat/selinux_compat.c:63/65` 改返回 1（`is_selinux_enabled`/`security_getenforce`）；② cell `/sys` 下造 `/sys/fs/selinux/{enforce=1,mount}`（`development.rs:1494-1525` 之间建完、`:1525` `remount ro` 之前） | 翻空 ⇒ 判据走 libselinux/`getenforce` 外观 | `Disabled` 不是判据（与「内核无 SELinux、compat 层恒 0 是设计态」自洽） | 重编 shim + 重启 cell | 自动（B）+ 必须先验 ① 的下发面：`adb shell cat /proc/<app_pid>/environ \| tr '\0' '\n' \| grep LD_PRELOAD`（shim 经 `:1023` 只设给 init，**zygote 是否把它带给 app 进程属推断、未取证**） |
| **R3** | R1 + R2 同时 | 翻空（若 R1/R2 单做都阴性而合并阳性 ⇒ 两项**加权求和**） | 两个面都不是判据 ⇒ 剩余候选 = A 类文件内容、`/system/etc/hosts`、`/proc/self/maps` 行解析、`popen/system` 子进程（`libcovault-appsec.so` import 了 `popen/system/fork/execv*`，见 `archive/20261219-reports-old/limbus-logo-exit-20261129.md:123`） | 两套改动叠加 + 一次 cell 重启 | 自动（B） |
| **R4**（阴性对照，**必做**） | **任意无害扰动**：只做 O1（纯 s_id 改名，语义零变化）——或更保守：在 cell 里多挂一个无意义 tmpfs（`/mnt/xyz`），droidloom 面完全不动 | — | **必须仍被 kill 且 `.hkr Root_Detection=1`**。若 R4 就"翻空"⇒ 度量对任意扰动敏感（launcher 时序/网络/温度），**整个矩阵不可信，先回滚重做基线** | cell 重启 1 次 | 自动（B） |
| **R5**（高成本备选） | O9：app 视角挂载表注入（过滤版 `mounts`/`mountinfo`/`mountstats`） | app 读到的表里 171→0 且翻空 ⇒ **闭环定罪**「文本即判据」 | 文本不是判据（而结构/文件内容才是） | **新功能**（spawn-watch + setns + bind，含 +100 ms 竞态）+ 重编 | 自动（B）+ 需同时证注入生效：`adb shell` 在 app ns 内 `cat /proc/<pid>/mounts \| grep -c droidloom` = 0 |

### A. R0 的自动判据（读路径集合，不需人看）

```sh
# 宿主侧 kprobe 去过滤（要点：不加 fname filter，只按 pid 判；buffer 拉大）
ssh elden-root 'T=/sys/kernel/tracing
  echo > $T/kprobe_events
  echo "p:lim_open do_sys_openat2 fname=+0(\$arg2):ustring" >> $T/kprobe_events
  echo "p:lim_stat vfs_statx fname=+0(\$arg2):ustring"     >> $T/kprobe_events
  echo "p:lim_acc  do_faccessat fname=+0(\$arg2):ustring"  >> $T/kprobe_events
  for e in lim_open lim_stat lim_acc; do echo 1 > $T/events/kprobes/$e/enable; done
  echo 131072 > $T/buffer_size_kb; echo > $T/trace; echo 1 > $T/tracing_on'
ssh elden-root 'droidloomctl launch com.ProjectMoon.LimbusCompany; sleep 8'
ssh elden-root 'T=/sys/kernel/tracing; echo 0 > $T/tracing_on; cat $T/trace' > /tmp/t57-open-raw.txt
# 判据：selinuxfs / 关键 /proc 面是否被判定线程碰过（0 或非 0 直接决定 R2 做不做）
grep -cE 'fname="/(sys/fs/selinux|proc/(version|cpuinfo|filesystems|self/status|self/cgroup))' /tmp/t57-open-raw.txt
grep -E 'fname="/proc/self/mount(info|s|stats)"' /tmp/t57-open-raw.txt | head
```

### B. R1/R2/R3/R4 的主判据（全自动，一条脚本出四元组）

```sh
ssh elden-root 'set -e
  # 0) 前置门（必须可解析，否则本行作废）
  adb shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany
  # 1) 启动
  droidloomctl launch com.ProjectMoon.LimbusCompany || true
  sleep 6
  # 2) 阳性必要项：kill 计数必须 0
  echo "kill=$(droidloomctl logs com.ProjectMoon.LimbusCompany | grep -c "E AppSealing: Kill Process")"
  # 3) 阳性必要项：存活（60 s 后再查一次）
  echo "pid=$(adb shell pidof com.ProjectMoon.LimbusCompany)"
  # 4) 阳性必要项：.hkr 结论位
  H=$(ls -t /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany/*.hkr | head -1)
  echo "hkr=$H"; tr "|*|" "\n" < "$H" | grep -E "Root_Detection|ErrCode|hackingDetectedTimeFromLaunch"
  # 5) 变量落实自检（本行变量是否真的生效）
  echo "mounts_droidloom=$(adb shell "cat /proc/self/mounts | grep -c droidloom")"
  echo "mounts_total=$(adb shell "cat /proc/self/mounts | wc -l")"
  echo "enforce=$(adb shell "cat /sys/fs/selinux/enforce 2>&1")"'
```

**人工判断项（只这三项）**：`grim` 出游戏画面与否；是否弹 `AppSealingAlertDialog`（`droidloomctl logs | grep -c AppSealingAlertDialog`）；是否停在 starter 页（`run1-frame*.png` 对照）。

---

## §4 诚实边界

1. **全部 R0–R5 都只能在设备上跑**（改 cell.json / 重编 supervisor / 重挂 / 启动 app）⇒ 本轮 **0 执行**，矩阵是设计不是结果。R0 也需一次 launch + host tracefs 写。
2. **SELinux「真 enforcing」在本栈不可达**（静态、已复核）：宿主 `CONFIG_LSM` 无 selinux、`/sys/fs/selinux` 不存在、`selinux_compat.c:63/65` 恒 0。R2 只是「外观版」；**即使 R2 阴性，也不能断言「真 enforcing 也无差异」**——这是 ② 行的永久性证伪力缺口。
3. **R2 的下发面是推断**：`LD_PRELOAD` 只在 `development.rs:1023` 设给 init；zygote → app 是否继承 AOSP 有清洗，未取证（R2 第一步必须验 `/proc/<app_pid>/environ`）。若 AppSealing 走 `popen("getenforce")`（它 import 了 `popen/system`），shim 与伪造 enforce 文件都可能被绕过 ⇒ 需要第三层（包一个 `getenforce` 假二进制，但那会**新增一条 mount**，实验自污染）。
4. **品牌串假说的先验很低**（推断，但有据）：SDK 2.35.1.0 早于 droidloom 项目；`libcovault-appsec.so` 明文无 `droidloom`/`getenforce`/`mountstats`（静态，`archive/20261219-reports-old/limbus-logo-exit-20261129.md:147`，判据串运行时解密）。所以 **O1（拔品牌串）更像"清白化"而不是"命中判据"**；真正的判据更可能是**通用结构异常**（`/system/*` 上多出 72 个挂载点、源设备是 `/dev/sda17`、root 字段是宿主路径、`/data` 落在非 block 设备）。而结构线的实现代价跳档到「重编/重打镜像」（O5/O6）——**这是本轮真正的决策点，需要父代理/用户拍**。
5. **本机做不到的**：内核/SELinux policy（不碰 G1 内核口径）；AOSP 镜像重编在本机为 aarch64 自重编、耗时以小时计；真实 AppSealing 判据表（加密，只能行为反推）。
6. **artifact 计数与 T57 行文有 1 条差**（C 20 vs 21，171 vs 172），已在 §1.3 注明，不影响任何判定。

---

## §5 一句话建议

**先做 R0**（零改动、一次 launch、把 ② 行的前提从"未取证"变成"有清单"），**同一轮里落地 R1 的保守子集（O1+O2+O3）**——因为 O1 是唯一「语义零变化、可当阴性对照」的切片，O2/O3 各有 1/10 条线路的即时削减，阳性/阴性都能立刻把搜索面砍一半。

### 边界遵守
本轮只读本机仓与既有 artifact；未 ssh、未改 `build/`、未改 `TASKS/`、未改 `packaging/`、未 commit；唯一写入 = 本文件。
