# AppSealing 1.122.0 `libcovault-appsec.so` host-side 静态逆向：SELinux 文件探测点与 20059 判定链 — 2026-12-30

> **补记（2026-12-30 晚，窗 3 运行期确认，见 `integrity/reports/limbus-droidloom-e8f-host-20261230.md`）**：零写 uprobe 11 个内部地址 + 1 次基线 launch 直接观测到 Thread-3 依序命中 `0x9734c → 0x9f784 → 0x9f7a4 → 0x97744 → 0x977fc → 0x97910`（6 条/300 µs，其余分支 0 命中），logcat `Kill Process [20059]`×1、`.so.hkr` 正文 `-1 / 0`；静态 §0.3/§0.4 的 cell 命中分支已由运行期实证。E8-F v3 补丁已按 §1.3 干净出口条件改为 `load+enforce` epoch-0（`droidloom/local-patches/patches/droidloom-e8f-20261230/`，未上机）。

- 任务：对 Limbus 1.122.0 的 AppSealing 库做 host-only 静态逆向，服务「cell 20059 / Root_Detection=1 未解」这条线。
- 输入（已读，未重复其工作）：
  - `integrity/reports/limbus-droidloom-20059-rootcause-static-20261228.md`（下称「12-28 静态」）
  - `integrity/reports/limbus-droidloom-ftrace-20261230.md`（下称「12-30 ftrace」）
  - `integrity/reports/limbus-droidloom-uprobe-20261230.md`（下称「12-30 uprobe」）
  - `integrity/drafts/e8f-selinux-surface-20261230/zuxos-selinux-files.md`（ZUXOS 镜像层 `/selinux_version` 不存在；`/sys/fs/selinux` 已挂载）
  - `integrity/drafts/e9-e10-prep-20261230/README.md`
- 二进制：`integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so`
  - **sha256 = `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4`**，1,774,064 B（与 12-28 静态、12-30 uprobe 记录同值；**已核对**）
  - `.text` vaddr `0x17130` 大小 `0x135c90`；`.rodata` `0x14cdc0` 大小 `0xf6b0`；3,201 个 FDE 函数；最大函数 `0x92fc0–0x9f8e4`（51,492 B）
- 边界：**host-only**（未 ssh/adb/fastboot/droidloomctl，未 launch，未上机）；**未 commit/push**；未改任何既有报告/证据/二进制；只新增本文件。反汇编与重构产物在 `/tmp/cov/`（临时）。
- 状态词只用 未解/未证实/未上机/未部署/已实证。

---

## 0. 结论（数字先行）

1. **20059 在整个 `.so` 只有 1 个发射点**：`0x977fc: mov w2, #0x4e5b`（编码 `62 cb 89 52`，全二进制里 `0x4e5b` 的 mov 立即数仅此 1 处）。它位于巨型函数 **`0x92fc0–0x9f8e4`**（51,492 B，含大量 root 检查）的 `0x97744–0x97808` 报告块：`snprintf(buf, 511, fmt, w23, w22)` → `报告(buf, msg(50025), 20059, 0, 0)`（`0x977a4–0x97808`）。**已实证**。
2. **通往 0x97744 的前驱只有 1 条**：`0x9f7f8: b 0x97744`，其前一条 `0x9f7f4: cbz w0, 0x97910`，`w0 = *(u8*)( *(/*ctx*/`0x1e79c8`+8) + 628 )`（`0x9f7e8–0x9f7f0`，ctx 由 `0xd9328` 返回常量 `0x1e79c8`）。⇒ **20059 当且仅当「进入共享处理器 `0x9f7a4`」且配置字节 `+628 ≠ 0` 时发出**。**已实证（静态）**。
3. **进入 `0x9f7a4` 的入边恰好 5 条，且全部来自同一段 SELinux 文件检查块**（`0x9734c–0x97740`）：
   - `0x9f78c`（`w23=-1`）：`0x97694 cbnz w0 → 0x9f784` —— **`stat("/sys/fs/selinux/load")` 调用失败**
   - `0x9f798`（`w23=1`）：`0x976a8 b.ne → 0x9f790` —— stat 成功但 `st_atime_nsec != st_mtime_nsec`
   - `0x976cc`（`w23=2`）：`0x976c4 b.hi` 未取 —— stat 成功且 `st_atime ∈ [3, 86400]`
   - `0x9f7a0`（`w23=-2`）：`0x97728 cbnz w0 → 0x9f79c` —— **`stat("/sys/fs/selinux/enforce")` 调用失败**
   - `0x9773c`（`w23=3`）：`0x97738 b.gt` 取 —— enforce stat 成功且 `st_atime > 2`
   - **唯一「干净」出口**：`0x97740: b 0x97910`（= enforce stat 成功且 `st_atime ≤ 2`）。⇒ **20059 的静态可达路径就是「SELinux 文件检查块 → 检测处理器」**。**已实证（静态控制流）**。
4. **cell 实际命中的正是上面第 1 条入边**（三重证据一致）：
   - 12-30 ftrace：`/sys/fs/selinux/load` `newfstatat` **-2 ENOENT @2309.550537**（Thread-3，且**全窗无 `/sys/fs/selinux/enforce` 的 stat**——即 `0x97694` 失败后再没走到 enforce 分支，与静态路径完全吻合）。
   - cell `.so.hkr` 正文（`integrity/evidence/cell-ftrace-20261230/device-results/sealing/new-contents.txt`）：`ErrCode$%^20059` + msg 尾部 **`/#@!/-1 / 0`**。
   - 静态：20059 块的 `snprintf` 格式 = `"%d / %ld"`（`0x97744–0x97780`，数组 `ld` + 尾部 `%d / %`），实参 `w23`、`w22`；`w23=-1`、`w22=0` **只在 `0x9f784` 被同时赋值**（`mov w22,#0; mov w23,#-1`）⇒ 运行期正文的 `-1 / 0` 与 `stat(load)` 失败的枚举值逐值对上。**已实证（静态+运行期正文互证）**。
5. **`/selinux_version` 的代码点未定位（未证实）**：`.so` 里 `selinux` 这一字节串 **0 命中**（明文字符串、可重构立即数字符串、`.rodata` 全扫均为 0）。12-30 ftrace 的 `openat("/selinux_version")` ENOENT×2（`2309.399285/.399287`）**没有找到对应的静态构造点**（见 §2 的边界与补证方案）。→ 不能把它当作 20059 链的一环；而 ZUXOS 镜像层同样无此文件（`e8f-selinux-surface` 已实证）⇒ **它本身也不是 cell/ZUXOS 的差异面**（若代码只判存在性）。
6. **`/sys/fs/selinux/load` 与 `/sys/fs/selinux/enforce` 是「检测项」而不是无害信息采集**：两条路径由**立即数字符栈数组**在 `0x97528–0x975bc` 与 `0x975c0–0x97640` 构造（`bl 0x80948` 字符串组装 helper，见 §1.2），随后被当作 `stat(path, &buf128)` 的 `x0` 传入（`0x9768c: ldr x0,[sp,#400]`；`0x97644: add x1, sp, #0x2b0` 128 B 清零 → 结果 buf）。**它们的返回值直接决定是否进入 20059 发射链**。**已实证**。
7. **对照限制（未证实）**：ZUXOS 侧 selinuxfs 已挂载（12-25 mounts 实证），但 **ZUXOS 对 `load`/`enforce` 的 `struct stat` 时间戳未知**。若 ZUXOS 的 `st_atime` 是 0（内核 selinuxfs 零时间戳）→ 走 `0x97740` 干净出口（与存活自洽）；若是 epoch 秒（>2）→ 也会进 `0x9f7a4`（那就与 ZUXOS 存活矛盾，说明我误读某处或另有前置门）。**这一点是当前（未证实）的关键分叉**，零写只读即可闭合（见 §4 P0-1）。
8. **同函数内新登记的检查面（本轮静态新列）**：`0x92fc0` 里还有 maps 检查（`Root check from maps (%d)` @`0x94670`）、`:jit-cache`/memfd 检查（`0x96838`，其同形 20061 发射点 `0x967b0`/`0x96bb0`）、Shamiko（`0x97db4`）、`/proc/self/mounts`（`0x98f08`）、`/data/adb/modules`（`0x99094`）、MAGISK/`/proc/net/unix`（`0x9cf88`/`0x9cfe8`）、`/system/bin/app_process`（`0x9f01c`）、PackageManager hook（`0x9e808`）、boot props（`0x95618`/`0x95704`/`0x9580c`/`0x95904`）。其中 **cell 12-30 窗内被执行到的只有 SELinux/mounts/maps/属性/root 路径**（§3），其余在窗内 0 命中（未证实是「未执行」还是「被前置门跳过」）。
9. **状态总账**：20059 根因 **已定位到单一判定点**（`0x9f784`←`stat("/sys/fs/selinux/load")` 失败）——但「ZUXOS 为何不触发」**未证实**（需 ZUXOS 时间戳读数或 628/ALL_DEVICE 门语义）；`/selinux_version` 代码点 **未证实**；本轮 **未上机 / 未部署**；E8-F/E9/E10/E3 与新增面 **未上机**。

---

## 1. 关键代码点与反汇编（含字符串构造）

### 1.1 20059 发射点（唯一）

```
00097744: mov  w0, #0x6c           ; 'l' → [sp]
0009774c: mov  w3, #0x64           ; 'd' → [sp, #8]
...
00097758: mov  x0, #0x40           ; 组装缓冲区大小
00097764: add  x1, x2, #0x8668     ; x1 = sp+0x80+0x8668（dest/format）
00097768: mov  w2, #0x25           ; '%'
0009776c: mov  w4, #0x20           ; ' '
00097770: mov  w5, #0x2f           ; '/'
00097774: mov  w6, w4
00097778: mov  w7, w2
0009777c: bl   0x80948             ; 字符串组装 helper（见 1.2）→ x0 = format
00097780: mov  x2, x0              ; format
00097784..0x977a0: snprintf(x24=sp+0x80+0x8868, 0x1ff, x2, w23, w22)
000977c8..0x977f0: 取消息串(w0=0xc369=50025) → x1
000977fc: mov  w2, #0x4e5b         ; <== ErrCode 20059（唯一定义）
00097800: mov  w3, #0x0
00097804: mov  w4, w3
00097808: blr  x22                 ; 报告(buf, msg, 20059, 0, 0)
00097830: mov  w0, #0xe            ; 14 = SIGALRM 类
00097838: blr  x2
```
- format 重构：数组 `{0x6c 'l', 0x64 'd'}` + 6 个 vararg 字符 `{0x25 '%', 0x64 'd', 0x20 ' ', 0x2f '/', 0x20 ' ', 0x25 '%'}` → `"%d / %"+"ld"` = **`"%d / %ld"`**（与运行期 `.so.hkr` 的 `-1 / 0` 一致；对照 20061 块的同类格式 `"Error - %d / %d"` @`0x96748`）。
- 报告后紧跟 `w0=0xe`（14）的间接调用与进程收尾 ⇒ 与 cell 观测到的 `Kill Process [20059]` + 主进程 `signal 14 Alarm clock` 一致（12-30 ftrace §0.2）。

### 1.2 字符串组装 helper `0x80948`（静态定位路径串的关键）

- `0x80948`: variadic；`x0`=目标容量，`x1`=dest，`w2..w7`=6 个字符；把 6 个字符依次写入 `dest[0..]` 并返回 `dest`（`0x80a50–0x80bcc` 是 va_list 遍历 + `strb w3,[x19,x2]`）。
- 调用方一般先用 `mov wN,#imm` + `str wN,[sp,#off]` 摆一个「字符数组」（长度不限），再调 `0x80948` 写前缀 6 字符；两条路径合成完整字符串（本报告里一律写作「`数组` + `尾部6字符`」）。
- 验证（与 12-30 ftrace 打开的路径逐字一致）：
  - `0x97534–0x975bc`：数组 `s/selinux/load` + 尾部 `/sys/f` → **`/sys/fs/selinux/load`**
  - `0x975c0–0x97640`：数组 `s/selinux/enforce` + 尾部 `/sys/f` → **`/sys/fs/selinux/enforce`**
  - `0x91700–0x91770`：`setself...` 数组 + `/proc` → `/proc/self/mounts`（函数 `0x90f18–0x924bc`）
  - `0x98f08`：`/proc/self/mounts`（函数 `0x92fc0`）
  - `0x94670`：`Root check from maps (%d)`（函数 `0x92fc0`）
- **`.so` 里不存在明文 `selinux`**（`strings -a`、整文件字节扫、`.rodata` 扫均 0），所以在此之前无法从 `strings` 发现这两个路径。

### 1.3 SELinux 检查块（`0x9734c–0x97740`，函数 `0x92fc0`）

```
; ① 前置门（skip）
09734c: adrp x0,193000 ; ldr x0,[x0,#3000] ; ldr x0,[x0] ; add x0,x0,#0x8f6
09735c: ldrb w0,[x0,#2050]           ; 状态字节（0x8f6+2050=+0x16f6）
097360: cmp  w0,#0x31 '1' ; cset w0,eq
097370: cbnz w0, 0x97910              ; =='1' → 跳过整个 SELinux 块

; ② 表匹配门（"ALL_DEVICE"）
097374..0x973c0: 组装 "ALL_DEVICE"（数组 VICE + 尾部 ALL_DE）
0973c0: bl 0xd9328 → x0 ; ldr x26,[x0,#176]        ; 某 vector 头
0973c8..0x973e0: 元素步长 20 B（mul 0xcccc...cccc），count==0 → 0x97528
097408..0x97524: for each: 名字 = d92dc(w1=entry[+4])；strcmp 与 "ALL_DEVICE"/另一串；
                 再 cmp entry[+8]  vs *(u32*)0x194024  ; cmp entry[+12] vs *(u32*)0x194034
                 ; 两 int 都相等 → 0x97910（跳过）；否则下一元素/落空 → 0x97528

; ③ stat("/sys/fs/selinux/load")
097528..0x975bc: 构造路径 → dest=sp+0x86e8；0975a0: str x1,[sp,#400]
097644..0x97664: 0x2b0..0x32f 清零（128 B ≈ sizeof(struct stat)）
09768c: ldr  x0,[sp,#400]             ; path
097690: blr  x2                       ; 经 GOT 异或的间接调用（stat 形态：x0=path,x1=&stat）
097694: cbnz w0, 0x9f784              ; 失败 ⇒ w22=0, w23=-1 → 0x9f7a4  ★cell 命中★
097698..0x976a8: ldr x1,[buf+80] ; ldr x0,[buf+96] ; cmp ; b.ne 0x9f790  ; atime_nsec vs mtime_nsec
0976b0: ldr  x22,[buf+72]             ; st_atime
0976b4: sub  x1,x22,#3 ; mov x0,#0x517d ; movk x0,#1,lsl#16  ; 0x1517d = 86397
0976c0: cmp  x1,x0 ; b.hi 0x976d0
0976c8: mov  w23,#2 ; b 0x9f7a4       ; st_atime ∈ [3,86400] → 检测

; ④ stat("/sys/fs/selinux/enforce")
0976d0..0x976f0: 0x330..0x3af 清零（128 B）
097718..0x97724: x0 = 路径2；blr x2
097728: cbnz w0, 0x9f79c              ; 失败 ⇒ w23=-2 → 0x9f7a4
097730: ldr  x22,[buf+72] ; mov w23,#3
097738: cmp  x22,#0x2 ; b.gt 0x9f7a4  ; st_atime>2 → 检测
097740: b    0x97910                  ; st_atime<=2 → 唯一「干净」出口
```
- 共享处理器 `0x9f7a4`（入边 5 条，见 §0.3）：
```
09f784: mov w22,#0 ; mov w23,#-1 ; b 0x9f7a4    ★cell 走这条（msg 尾部 -1 / 0）
09f790: mov w22,#0 ; mov w23,#1  ; b 0x9f7a4
09f79c: mov w22,#0 ; mov w23,#-2 ; b 0x9f7a4
09f7a4: cf220(state+0x8f6, 1)                  ; 写 state+0x8f6+2048 = '1'
09f7bc..0x9f7e4: 互斥(16e20/16d90) + 翻转 [*(GOT[0x193320])+44] 的 0x10 位（0x9f7d4..0x9f7dc）
09f7e8: bl 0xd9328 → x0 ; ldr x0,[x0,#8] ; ldrb w0,[x0,#628]
09f7f4: cbz w0, 0x97910                        ; 配置字节 628==0 → 继续（不报）
09f7f8: b   0x97744                            ; 否则 → 报 20059
```
- 未证实点：`[ctx+8]+628` 是「每检查使能位 / 全局检测位」的哪一种，本轮**未证实**（`strb ... #628` 在 `.text` 0 命中，写入点可能在运行期以别的基址/长度写入或由 `assets/AppSealing/*` 配置装载）。cell 实际发出 20059 ⇒ 该字节在 cell 非 0。

### 1.4 同文件、同函数内相邻检查（便于后续归因）

| 检查/消息串 | 构造/引用地址 | 所属函数 | 备注 |
|---|---|---|---|
| `/sys/fs/selinux/load`、`/sys/fs/selinux/enforce` | `0x975bc`、`0x97640` | `0x92fc0–0x9f8e4` | 本报告主体；stat 判据见 1.3 |
| `Root check from maps (%d)` | `0x94670` | `0x92fc0` | maps 内容检查（`/proc/self/maps` 另有构造点 `0xb570c`，函数 `0xb5680–0xb5c50`） |
| `:jit-cache`、`Error - %d / %d`、20061 发射 | `0x96838`、`0x96748`、`0x967b0`/`0x96bb0` | `0x92fc0` | `/memfd:jit-cache`（ART/memfd hook）检查；cell `.ro` 正文 `ErrCode 20061 / msg "Error - -3 / 0"` 与 `0x96748` 格式同形（**未证实**是否同一发射点） |
| `Found Shamiko Module(5)(%s)` | `0x97db4` | `0x92fc0` | Shamiko 检测 |
| `/proc/self/mounts` | `0x98f08` | `0x92fc0` | mounts 文本检查 |
| `/data/adb/modules` | `0x99094` | `0x92fc0` | Magisk 模块目录 |
| `Root detected (d5367c16)` | `0x99308` | `0x92fc0` | 未展开 |
| `ro.dalvik.vm.native.bridge`/`ro.boot.flash.locked`/`ro.boot.vbmeta.device_state`/`ro.boot.verifiedbootstate` | `0x95618`/`0x95704`/`0x9580c`/`0x95904` | `0x92fc0` | boot 属性检查（cell 12-30 uprobe 窗 **0 命中**） |
| `/dev/__properties__/u:object_r:` | `0x95a20` | `0x92fc0` | 属性区 backing（bionic 属性读路径） |
| `MAGISK detected !` + `/proc/net/unix` | `0x9cf88`、`0x9cfe8` | `0x92fc0` | `/proc/net/unix` 检查（cell 窗 **0 命中**） |
| `PackageManger hook detected!` | `0x9e808` | `0x92fc0` | JNI 反射（`PackageManager` 系列串） |
| `/system/bin/app_process` | `0x9f01c` | `0x92fc0` | app_process 检查（cell 窗 **0 命中**） |
| `RUNTIME_PACKAGENAME` / `Modified PackageName (%s)` | `0x948e0` / `0x94a90` | `0x92fc0` | 包名检查 |
| `FH_SYMBOL_BLACK_LIST`（含 `is_selinux_enabled`、`security_getenforce`、`supolicy_sdk`、`dvmInitClass`） | `0x42af4`、`0x42da0`、`0x42e10`、`0x42ca4` | `0x42484–0x4495c` | **符号黑名单 token，不是调用**（与 12-30 uprobe 两窗 SELinux API=0 一致） |
| `Vulnerable environ check1 (%d)` | `0x8d5b0` | `0x8ce80–0x8d80c` | environ 检查 |
| `Root dex, so hash check (%d)` | `0x8e3ac` | `0x8d80c–0x8eb84` | dex/so 哈希 |
| `MAGISK detected !`、`suhide_77f36e33`、`supersu_cf0e5419` | `0x87bd4`、`0x87610`、`0x87694` | `0x86f98–0x897fc` | magisk/suhide/supersu token 检查 |
| `/system/bin/%s`、`/xbin/daemonsu`、4 个 root 属性（`supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`）、`Root detected(UID is different with EUID)` | `0xd31f0`、`0xd327c`、`0xd352c`…、`0xd127c` | `0xd1100–0xd3a84` | **root 路径/属性检查**（12-30 uprobe 窗 1 里 Thread-3 读到的 4 个 root 属性即来自此段） |
| `Root check from maps` 相关 `/proc/self/maps` 构造；PATH→`%s/su` | `0xb570c`；`0x91770` + `0x91f98`/`0x9203c` | `0xb5680–0xb5c50`；`0x90f18–0x924bc` | 12-28 静态已记 PATH→su 分支；本轮确认未被调用（12-30 uprobe `getenv("PATH")` 0 次） |

---

## 2. `/selinux_version` 与 `/sys/fs/selinux/load` 的判定与状态

### 2.1 `/sys/fs/selinux/load`（已定位，检测项）

- **ENOENT** → `0x9f784`（`w23=-1`）→ `0x9f7a4` → （配置字节 `+628 ≠ 0`）→ `0x97744` → **20059 / Root_Detection**。
- **存在**：还要看时间戳——
  - `st_atime_nsec != st_mtime_nsec` → `0x9f790`（`w23=1`）→ 检测
  - `st_atime ∈ [3, 86400]` → `w23=2` → 检测
  - 其它（含 `st_atime=0` 与 epoch 秒）→ 继续检查 `/sys/fs/selinux/enforce`
- `/sys/fs/selinux/enforce`：**ENOENT** → `w23=-2` → 检测；**存在且 `st_atime ≤ 2`** → `0x97740` → `0x97910` 干净；存在且 `st_atime > 2` → 检测。
- ⇒ 结论：**这是检测项（且是 20059 的唯一静态可达发射链）**，不是无害采集。
- cell 实测吻合度 100%：ftrace 只有 `load` 的 `newfstatat` ENOENT（无 enforce 的 stat）+ `.so.hkr` 正文 `-1 / 0`（对应 `w23=-1,w22=0`）；`.so.hkr` 消息主体 `[20059] Launching the App on rooting device is not allowed...` 即 `0x14d7f8` 文案的本地化串（由 `w0=0xc369@0x977ec` 消息取回函数给出）。
- **未证实**：ZUXOS 的 selinuxfs `stat` 时间戳；若 ZUXOS 为 0 → 干净出口（与存活自洽）；若为 epoch → 也需要别的门（`+628`、`ALL_DEVICE` 表、或 `state+2050` 前置字节）。

### 2.2 `/selinux_version`（代码点未定位）

- 全二进制 `/selinux_version`、`selinux`、`/sys/fs` **0 字节命中**；`0x80948` 立即数字符重构（`/tmp/cov/emu4.py`，见 §5）也**没有**任何含 `selinux` 的候选串（除 §1.3 的两条 `/sys/fs/selinux/*` 与 `is_selinux_enabled` 黑名单 token）。
- 12-30 ftrace 的 2 次 `openat("/selinux_version")` ENOENT（`2309.399285`/`.399287`，Thread-3）在「早期文件簇」里：紧邻 `/dev/`×2（`2309.398884/.398912`）、`/proc/self/mounts`（`.398916`）、`/proc/self/mountstats`（`.399277`）、`/proc/self/environ`（`.399281`）、`mountstats`×2（`.399283`）、`mounts`（`.399288`）。这一簇里的 `mountstats`/`environ` 同样**没有**在 `0x80948` 立即数字符重构里出现（见 §5 的覆盖边界）⇒ 说明还有**另一套字符串构造/解密机制**本轮未解开（不是 `0x80948` 路径）。
- 目前能说的只是：
  1. `openat("/selinux_version")` 的两次调用**没有**进入任何我们已定位的 20059 分支（它发生得比 SELinux stat 早 150 ms，且 12-30 ftrace 无返回值以外的下游证据）；**未证实**它计入 Root_Detection/20059。
  2. ZUXOS 镜像层**无** `/selinux_version`（`integrity/drafts/e8f-selinux-surface-20261230/zuxos-selinux-files.md` 已实证）⇒ **它 ENOENT 不是 cell 的差异面**（若只判存在性）。⇒ 该项**优先级下调**。
- 补证建议（零写，需上机）：在判定线程用 uprobe `openat`/`open` 或 kprobe+`stacktrace`（`/sys/kernel/tracing/events/kprobes/<e>/trigger` 里加 `stacktrace`）抓 `openat("/selinux_version")` 的内核栈，拿到返回地址 → 在 `.text` 里落到具体函数（再静态查那段的字符串构造）；本轮未做（host-only）。

---

## 3. 12-30 ftrace Thread-3 读集 ↔ 检查函数映射 + 谁回了「可疑」

Thread-3（tid 70063）12-30 全量 276 事件（`app-events.tsv`）已按返回值归到下面 6 组；「可疑」= 走到能引向报告块的分支。

| 组（ftrace 实测） | 返回 | 静态映射 | cell 是否「可疑」 |
|---|---|---|---|
| `/sys/fs/selinux/load` `newfstatat` ×1（`2309.550537`） | **-2 ENOENT** | `0x92fc0` 的 `0x9734c–0x97740` 块（§1.3） | **是**——`0x97694 cbnz → 0x9f784(w23=-1) → 0x9f7a4 → 0x97744 → 0x977fc(20059)`；且 `.so.hkr` 正文 `-1 / 0` 逐值对上。**已实证** |
| `/sys/fs/selinux/enforce` stat | 窗内 **0 次** | 同块 `0x976d0` | 未到达（load 失败即转检测） |
| root/hook 路径 faccessat/newfstatat（150+29，含 8 条 EACCES） | 140+29 全 ENOENT；8 EACCES（`/data/adb/*` 5、`/cache/*` 3） | `0xd1100–0xd3a84`（root 路径/属性）+ 其它 root 表（构造点未全解出，见 §5 边界） | **未见阳性**：无 `faccessat` 返回 0（仅 `.sealing_reports` 2 条），EACCES 在 ZUXOS 同期也有（`/cache` avc denied）⇒ 未证实被判具 |
| `/proc/modules` openat ×9（`2309.497595–.497797`） | +80 全成功 | 模块名检查（路径串未在 `0x80948` 重构中出现，**未证实**函数） | **未证实**：9 个目标模块名运行期才拼出 |
| `/proc/self/mounts` openat ×3（`.398916`、`.399288`、**`.550906` 判定末尾**） | +84/+84/+80 成功 | `0x92fc0`（`0x98f08`）与 `0x90f18–0x924bc`（`0x91770`） | **未证实**（内容判据未解出；E9 未上机） |
| `/proc/self/maps` openat ×2（`.541346`、`.548620`）+ `/proc/2227/maps` ×1 | +82/+80 成功 | `0x92fc0`（`Root check from maps (%d)` @`0x94670`），`/proc/self/maps` 构造 `0xb570c` | **未证实**（E10 未上机；maps 里 `hwasan` 3 段 / DroidloomOverlay 未消） |
| `/proc/self/mountstats` ×2、`/proc/self/environ` ×1 | **-13 EACCES** | 未定位（属 §2.2 的「另一套字符串机制」） | **未证实**（EACCES 是否能被当作可疑，静态未见） |
| 属性 6 键×10（`/dev/__properties__` backing 59 次 open） | 成功 | `0x92fc0`（包名/身份）+ `0x948e0` | **未证实**（E3 未上机；4 个 root 属性来自 `0xd352c` 段，均为空） |
| `/selinux_version` openat ×2（`.399285/.399287`） | -2 ENOENT | **未定位** | 未证实（见 §2.2；ZUXOS 镜像层也无） |
| 其它（`/system/bin/` EACCES、`//sys/module` ENOENT、`//system/priv-app`、`.sealing_reports`、linker/tz/nativebridge） | — | 混合 | 无「可疑」证据 |

---

## 4. 剩余候选面与优先级（全部 **未上机 / 未部署 / 需批准**）

> 前置：本轮静态把「20059 唯一发射链」钉在 `stat("/sys/fs/selinux/load")` 失败 + `+628` 门，但**「ZUXOS 为何不触发」还有 1 个关键未知**（ZUXOS 的 selinuxfs `struct stat` 时间戳是 0 还是 epoch）。所以第一优先是**零写只读**把它钉死，再谈改 cell。

| 优先 | 编号 | 内容 | 类型 | 判据 | 未证实/风险 |
|---|---|---|---|---|---|
| **P0-1** | **E8-F-verify**（零写） | 在 ZUXOS（a 槽）只读 `stat` 三个文件：`/sys/fs/selinux/load`、`/sys/fs/selinux/enforce`、`/selinux_version`（记 `st_atime`/`atime_nsec`/`mtime_nsec`）；顺便 `cat /sys/fs/selinux/enforce` | 只读上机（需批准） | 若 `st_atime=0` 且 nsec 相等 → §1.3 的「干净出口」成立（ZUXOS 存活自洽，cell 的 load ENOENT = 20059 直接原因）；若为 epoch → 说明还有第二道门（628 / ALL_DEVICE / state 2050）需要继续静态 | 低风险；仅只读 |
| **P1-1** | **E8-F 落地**（对齐基线，`/sys/fs/selinux` 一侧） | 让 cell 里 `/sys/fs/selinux/load` 与 `/sys/fs/selinux/enforce` 可被 `stat`，且**时间戳为 0**（0x97734 的 `cmp st_atime,#2` 要求 ≤2、0x976a8 要求 atime_nsec==mtime_nsec）。只做 `/sys/fs/selinux` 合成挂载/只读占位（supervisor 侧；cell 根为每启 tmpfs） | 需改 supervisor + cell 重启（需批准） | 单变量：三判据（`.hkr Root_Detection=0` ∧ `Kill Process=0` ∧ 存活 >60 s）+ 阴性对照（回滚仍 20059） | **中-高**：若只造文件而时间戳非 0/或 atime_nsec≠mtime_nsec，会仍走 9f7a4→20059（假阴性）；伪造 stat 时间戳在用户态不可行 ⇒ 只能用 tmpfs（新文件 atime/mtime 是当前时间，非 0！）除非 bind 内核自带零时间戳对象或做 mount namespace 内 libc `stat` 拦截（后者又是 LD_PRELOAD 面）。**这是 E8-F 的真实设计难点（未证实能否做到）** |
| **P1-2** | **E11-628 / ALL_DEVICE 门** | 静态继续解 `+628` 配置字节的来源（`0x9f7f0`）与 `ALL_DEVICE` 表的语义（`0x97374–0x97524`）；若 628 是「每检查使能位」且可运行时被配置控制，则是可单变量面 | host-only 静态/后续上机 | 解出写入点/默认值即可 | 未证实；不改设备 |
| **P1-3** | **E9 mounts** | 沿 12-30 与 `e9-e10-prep` 设计；本轮补充：判定末尾 `openat("/proc/self/mounts")` 成功（`2309.550906`），即 **mounts 检查在 20059 判定之后/同时**，不作为首触发的强候选 | 未上机 | 同 12-30 §5 | 未证实 |
| **P2-1** | **E10 maps** | 沿 `e9-e10-prep`；本轮补：`Root check from maps (%d)` @`0x94670` 在同一大函数；maps 里 `libclang_rt.hwasan*`/`DroidloomFrameworkDisplayOverlay.apk` 未消 | 未上机 | 同 12-30 §5 | 未证实 |
| **P2-2** | **E3 属性 6 键一致性** | 12-30 uprobe 已证 6 键×10 全在判定线程读；静态见 `0x948e0`/`0x94a90`（`RUNTIME_PACKAGENAME`/`Modified PackageName`） | 未上机 | 同 12-28 §4 | 未证实 |
| **P3** | **E12-20061 / `:jit-cache`** | `.ro` 正文 `ErrCode 20061 / "Error - -3 / 0"` 与 `0x96748` 的 `Error - %d / %d` 同形；20061 发射点 `0x967b0`/`0x96bb0` 紧邻 `:jit-cache`（`0x967c4`）构造。先静态确认 20061 是否 ≡ `.ro` 的 20061；若同，则 cell 还触发了 memfd/jit-cache 子检查（`w22=-3` 枚举含义未证实） | host 静态 / 后续只读 | — | 未证实 |
| **P3** | **E13-未触发检查清单** | `0x95618/0x95704/0x9580c/0x95904`（boot 属性）、`0x9cfe8`（`/proc/net/unix`）、`0x99094`（`/data/adb/modules`）、`0x9f01c`（app_process）、`0x97db4`（Shamiko）、`0x9e808`（PM hook）、`0x8ce80`（environ）、`0x8d80c`（dex/so hash）、`0x86f98`（magisk token）、`0x42484`（符号黑名单含 `is_selinux_enabled`）：12-30 窗内**一命中都没有**（uprobe/syscall 都是 0）。要先证明它们在 cell 里会被执行（例如 uprobe 对应函数入口），否则不投 | host 静态 / 后续只读 | — | 未证实 |
| **不投** | — | E8-API（无消费者，12-30 uprobe）；E2-B1/B3（`getenv` 无消费者）；E4（`getenv("PATH")` 未调用）；C2 seccomp；`/sys/module`（E1 已阴性）；`/selinux_version` 单变量（ZUXOS 镜像层同样缺） | — | — | — |

---

## 5. 复跑与口径边界

### 5.1 本轮用到的可复跑命令（host-only）

```sh
cd /home/xuqianhui/y700-elden
B=integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so
sha256sum $B     # ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
readelf -hW $B | head -20 ; readelf -SW $B        # .text 0x17130+0x135c90, .rodata 0x14cdc0+0xf6b0
# FDE 边界（函数归属）：readelf -wf $B | grep pc= → /tmp/cov/fdes.txt
aarch64-linux-gnu-objdump -d --no-show-raw-insn $B > /tmp/cov/dis.txt
# 立即数字符串重构：/tmp/cov/emu4.py（跟踪 mov wN,#imm / str wN,[sp,#off] / str wN,[xN,#off]
#   + add xN,sp,#imm 指针 + bl 0x80948 的 w2..w7 尾部 6 字符）→ /tmp/cov/bstrings4.txt
grep -n "0x4e5b" /tmp/cov/dis.txt                  # 唯一 0x977fc
grep -n "bl.*d9328" /tmp/cov/dis.txt | wc -l        # 156（ctx 访问点）
# 运行期对照（只读既有证据）：
grep -n selinux integrity/evidence/cell-ftrace-20261230/app-events.tsv
cat integrity/evidence/cell-ftrace-20261230/device-results/sealing/new-contents.txt
```

### 5.2 覆盖边界 / 未证实（必须写清）

1. **字符串重构只覆盖 `0x80948` 这一种构造法**（立即数 `mov wN,#imm` + `str wN,[sp,#off]` + 6 字符尾）。`.so` 里**还有另一种构造/解密机制**没解开：`/proc/modules`、`/proc/self/mountstats`、`/proc/self/environ`、`/selinux_version`、大多数 root 路径名、emulator 路径名都不在 `bstrings4.txt` 里（`/proc/self/mounts` 恰好在）。⇒ **路径→函数映射不完整**，§3 表里已逐项标「未证实」。
2. **间接调用（GOT 双异或）未能静态解析**：如 `0x97690`/`0x97724` 的 stat 调用、`0x977a4` 的报告调用、`0x977ec` 的消息取回，都是 `(*(*(*(GOT[a])))) ^ *(GOT[b])` 形式（GOT 指向 `.bss`，运行期初始化）。所以「它是 stat」是我按（i）x0=路径、（ii）x1=128 B 清零缓冲、（iii）后续按 `struct stat` 偏移 72/80/96 取值、并拿 12-30 ftrace 的 `newfstatat(path)`+`.so.hkr` 正文 `-1 / 0` 互证得来的**（强）推断**，不是直接从符号名读出。**判定：高置信、形式上标推断**。
3. **`+628` 配置字节**从未在 `.text` 看到 `strb ... #628` 写入；它的取值/语义未证实（§1.3 末）。
4. **`struct stat` 时间戳未知**：`ZUXOS` 的 selinuxfs `st_atime` 是 0 还是 epoch 秒决定 §1.3 是否有第二条暗门（§0.7、§4 P0-1）。
5. **`/selinux_version` 代码点未定位**（§2.2）；补证路径已给（uprobe/kprobe stacktrace），本轮 host-only 未做。
6. 本轮**未执行任何设备动作**；不重建高保真 QEMU 对照（非烧写/引导链）。
7. 20061 与 `.ro` 的对应、`w22=-3` 的枚举语义**未证实**。

---

## 6. 追加节（2026-12-30 晚，E8-F v3 设备窗之后）：ErrCode 20063 发射点、入边与条件

> 触发：E8-F v3 设备窗（`integrity/reports/limbus-droidloom-e8f-device-20261230.md`）把 `stat("/sys/fs/selinux/load")` 的 ENOENT 消掉后，**20059 消失、新报 20063**（msg 无 `-1 / 0` 参数，`hackingDetectedTimeFromLaunch=165`，仍 `Root_Detection=1 / Kill 1 / dead_ms=3552`）；回滚后恢复 20059。
> 本轮 host-only（只读 `integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so`，sha256 `ddc0a18a…f2a4`）；未 ssh/adb/fastboot/device-lock，未 commit，未改任何既有证据/二进制。数字先行短版另见 `integrity/drafts/libcovault-appsec-20063-20261230.md`。本轮新反汇编在 `/tmp/cov2/dis.txt`（`aarch64-linux-gnu-objdump -d --no-show-raw-insn`）。

### 6.0 结论（数字先行）

1. **20063 在 `.so` 里只有 1 个发射点**：`0x98d04: mov w2, #0x4e5f`（`0x4e5f`（20063）立即数全二进制 2 处：`0x1cc98` 是「ErrCode→类别」switch 里的比较（命中返回类别 0），**`0x98d04` 是唯一报告发射**）；数据段无 20063 表（u32 0 命中；u16 9 处全在 `.rodata` 字符串里的偶然字节）。**已实证**。
2. 所在函数 = **与 20059 同一个巨型函数 `0x92fc0–0x9f8e4`**；块范围 **`0x988c4–0x98e18`**（报告段 `0x98ca8–0x98d40`；后接 `0x98d44–0x98df0` 的 `alarm` hook 字节校验 + `setitimer` 重装，`0x98df0: b 0x98e18`）。
3. **报告调用形如 `report(x0="", x1=msg(50025), w2=20063, w3=0, w4=0)`**：`0x98cfc..0x98d00` 的 `x0 = 0x15bc90`（`.rodata` **空串**）、`0x98cf0 w0=0xc369(50025)` 取回 msg 50025（本地化串 `[20063] Launching the App on rooting device…`）、`w3=w4=0`。⇒ **空 detail 串解释 cell `.hkr` 的 msg 尾部没有 `-1 / 0`**（20059 的 `x0` 是 `"%d / %ld"` 格式化缓冲）。**已实证（静态 + 运行期正文互证）**。
4. **20063 块是 SELinux 块（`0x9734c–0x97740`）干净出口之后的「下一个独立检查块」**（不是 st_mode/权限/目录/同块另一支）：
   - 入边唯一：`0x98078: cbz w23, 0x988c4`（`w23 = [*(0x193320)+44] & 0x10` = 「已检测」latch；**latch 清零才进入**）。另两条 `0x98864/0x9887c` 是异常清理落空路径。
   - `0x98050`（读 latch 的节点）入边：`0x97938: cbz w23, 0x98050`（`0x97910` 头 latch 未置位直接跳 `0x98050`）、`0x97e2c`（latch 置位分支内部）。
   - `0x97910` 入边 8 条：`0x97740`（**SELinux 块唯一干净出口**）、`0x978e8`（20059 报告之后）、`0x971cc/0x972ac/0x972f0/0x97348`（SELinux 之前的 `ENV_CPU_ABI`/`x86_64` 模拟器门 skip）、`0x97370`（SELinux 块的 2050 门）、`0x9f7f4`（20059 检测处理器里 `+628==0` 落空）。
   - ⇒ 控制流顺序：**[20060 块] →（ENV_CPU_ABI 模拟器门）→ [SELinux 块] →(干净出口 0x97740)→ 0x97910 → 0x98050 → 0x98078 → [20063 块 0x988c4] → 0x98e18 →（`/proc/self/mounts`+`/data/adb/modules` 块 0x98e44–0x99540）**。**已实证（静态控制流）**。
5. **20063 块不消费 SELinux stat 的任何字段**：`0x98bbc` 先把 `sp+0x2b0` 起的 20 B 清零复用（原为 `stat` 结果区），块内不再 `stat` 任何 selinux 路径 ⇒ **mode 0444 vs 0600/0644、inode 8/9、dir 时间戳都不是 20063 的输入**。**已实证（静态）**。
6. **20063 与 20059 互斥（一次 launch 只报一个）**：两者共用同一 latch（`flip bit 0x10 of [*(0x193320)+44]`，20059 处理器 `0x9f7d4`、20063 处理器 `0x98c84`）。20059 一发即置位 ⇒ `0x98078` 永远不进 `0x988c4`。**这解释「基线 cell 只见 20059」「E8-F v3 抹掉 20059 后必然落到 20063」**。**已实证（静态）+ 与两窗现象一致**。
7. **20063 的「检测主体」是一个 netlink 形状的探针（高置信推断，callee 身份不可静态解析）**：`0x9f0a4` 间接调用 `f(w0=0x10, w1=0x3, w2=0)`（= `socket(AF_NETLINK=16, SOCK_RAW=3, 0)` 形状）→ `w22`；`w22==-1` → skip；否则 `0x98bbc..0x98c18` 构造 **20 B `nlmsghdr`**（`len=0x14(20)、type=0x12(RTM_GETLINK=18)、flags=0x301(NLM_F_REQUEST|NLM_F_ROOT|NLM_F_MATCH)`，`0x301` 在 `.text` 里**唯一**出现）再调用 `f(w0=w22, x1=&hdr, x2=0x14, w3=0)`（= `send` 形状）→ `x23`；`0x98c4c: cmp x23, #0x14; b.ne 0x98e18` ⇒ **只有这个调用返回 20 才继续去报 20063**。**静态直接可读的部分已实证；「是 socket/send」是按参数形状 + 0x301 唯一性的推断（形式上标推断）**。
8. **发报还需同一个 `+628` 配置字节**：`0x98c98: bl d9328 → ldr x0,[x0,#8] → ldrb w0,[x0,#628] → cbz w0, 0x98e18`（与 20059 的 `0x9f7e8–0x9f7f4` 完全同形同槽）。⇒ cell 该字节非 0（与 20059 窗一致）。
9. **静态疑点（未证实）**：门读 `*(u32*)0x194024 > 0x1d` 与 `*(u32*)0x194020 > 0x1d`（`0x988c4/0x988d8`；GOT 槽 `0x193158→0x194024`、`0x193da0→0x194020`，`b.le` 有符号比较）。两处 `.data` 初值都是 `0xffffffff`（= 有符号 −1 ≤ 29 → 会跳整块），而 `0x194024` 在 `.text` 里**只被读**（13 处 `ldr`）、`0x194020` 只被读（5 处 `ldr`），**静态找不到任何写入点**。但 cell 实测发出 20063 ⇒ **运行期这两处必 > 29**（写入者未证实；同类字段 `0x194034` 在 `0x475cc` 有 `bl 38e98 → str w0,[x1,#52]` 的配置装载写入）。这是本轮新登记的一条未证实点。
10. **状态总账**：20063 发射点/入边/门/与 20059 的互斥关系 **已定位（静态）**；netlink 探针语义 **未证实（推断）**；`0x194024/0x194020` 运行期写入者 **未证实**；cell vs ZUXOS 的 20063 差异面 **未证实**（候选排序见 §6.5）；本轮 **未上机 / 未部署**。

### 6.1 发射点反汇编（`0x98c98–0x98d44`，去符号）

```
098c98: bl   d9328                    ; ctx
098c9c: ldr  x0, [x0, #8]
098ca0: ldrb w0, [x0, #628]           ; 与 20059 同一 +628 配置字节
098ca4: cbz  w0, 98e18                ; ==0 → 不发
098ca8..098cc8: x22 = GOT-异或报告函数（槽 0x193c78 / 0x1936f8；与 20059 同一对）
098ccc..098cec: x1  = GOT-异或 msg 取回函数（槽 0x193348 / 0x193590）
098cf0: mov  w0, #0xc369              ; 50025
098cf4: blr  x1                       ; msg = msg_lookup(50025)
098cf8: mov  x1, x0
098cfc: adrp x0, 15b000 ; add x0, x0, #0xc90   ; 0x15bc90 = .rodata 空串 ""
098d04: mov  w2, #0x4e5f              ; <== ErrCode 20063（唯一定义）
098d08: mov  w3, #0x0
098d0c: mov  w4, w3
098d10: blr  x22                      ; report(x0="", x1=msg, 20063, 0, 0)
098d14..098d40: alarm(14)             ; 槽 0x193ec8 / 0x1934d8（与 20059 的 0x9780c–0x97838 同形）
098d44..098df0: alarm-GOT 字节校验（槽 0x193880 = alarm GLOB_DAT）→ setitimer 重装 → 98e18
```

对照 20059（`0x97744–0x97808`）：同结构，但 `x0` 是 `"%d / %ld"` 缓冲（`w23=-1,w22=0` → `-1 / 0`）、`w2=0x4e5b`、且 `0x978e8: b 0x97910` 汇入同一 `0x97910` 节点。

### 6.2 20063 块的门与检测主体（`0x988c4–0x98c50`）

```
; 门1/2：两个全局 > 29（有符号 le 跳过）
0988c4: adrp x0,193000 ; ldr x0,[x0,#344]  ; → 0x194024
0988cc: ldr w0,[x0] ; cmp w0,#0x1d ; b.le 98e18
0988d8: adrp x0,193000 ; ldr x0,[x0,#3488] ; → 0x194020
0988e0: ldr w0,[x0] ; cmp w0,#0x1d ; b.le 98e18
; 门3：ENV_CPU_ABI 含 "x86_64" → skip（模拟器豁免）
0988ec..0989a4: 80948 组 "ENV_CP"+"U_ABI" = "ENV_CPU_ABI"；cfc84(state+0x8f6, key) → x22
098968..0989a0: 80948 组 "x86_64"
098998..0989e4: strstr(x22, "x86_64") 命中 → cbnz x22 → 98e18
; 门4：state 字节 0x8f6+2050 == '1' → skip
0989e8: ... add x0,x0,#0x8f6 ; ldrb w0,[x0,#2050] ; cmp #0x31 ; b.eq 98e18
; 门5：ALL_DEVICE 表（20 B/项，[ctx+176]）
098a04..098a4c: 组 "ALL_DE"+"VICE" = "ALL_DEVICE"
098a50: bl d9328 ; ldr x26,[x0,#176]
098a58..098a70: count = (end-beg)/20 ；count==0 → 9f0a4
098a98..098bb4: 逐项 name=d92dc(entry[+4])，与 x20（0x94a90 snprintf 的 "Modified PackageName (%s)" 结果）
                及 "ALL_DEVICE" 双比；entry[+8]==*(0x194024) 且 entry[+12]==*(0x194034) → 命中则 98e18
; 检测主体（count 空/表不命中 → 9f0a4）
09f0a4..09f0d8: 间接 f(w0=0x10, w1=0x3, w2=0) → w22        [推断 = socket(AF_NETLINK,SOCK_RAW,0)]
09f0dc: cmn w0, #0x1 ; b.eq 98e18                          ; -1 → skip
09f0e4..098bbc: 清零 sp+0x2b0..0x2c4 (20 B)
098bc8..098be4: [0]=0x14(20) [4]=0x12(18) [6]=0x301 [16]=0  [推断 = nlmsghdr RTM_GETLINK dump]
098be8..098c18: 间接 f(w0=w22, x1=&hdr, x2=0x14, w3=0) → x23 [推断 = send(fd,hdr,20,0)]
098c20..098c48: 间接 f(w0=w22)                              [推断 = close(fd)]
098c4c: cmp x23, #0x14 ; b.ne 98e18                        ; 只有返回 20 才继续
098c54..098c94: cf220(state+0x8f6,1)；mutex 0x1b2e98；flip bit 0x10 of [*(0x193320)+44]
098c98: （见 §6.1 的 +628 门 → 20063 报告）
```

GOT 槽 → 目标（`.rela.dyn` R_AARCH64_RELATIVE 解析）：`344→0x194024`、`3488→0x194020`、`2080→0x194034`、`800→0x1b1be8`（latch 对象，`+44` bit `0x10`）、`3048→0x1b2e98`（mutex）、`3000→0x1b22c8`（state 对象，`+0x8f6` 基址）、`3192/1784→0x1b0c30/0x1b0c38`（报告）、`840/1424→0x1b0c40/0x1b0c48`（msg 取回）、`3784/1240→0x1b0c60/0x1b0c68`（alarm/kill）、`3608 = fopen`（GLOB_DAT，98f0c 的 /proc/self/mounts 读取）、`2176 = alarm`（GLOB_DAT，hook 字节校验）。**间接调用的 3 处 callee 槽在 `.bss`（`0x1b1060/0x1b1068`、`0x1b1070/0x1b1078`、`0x1b0e30/0x1b0e38`），运行期才填，host 静态不可解析**（`2320/648` 这对槽全 `.text` 仅 1/2 处出现 ⇒ 该调用点是本块独有）。

### 6.3 触发条件（判据式）

**20063 发出 ⇔ 同时成立**：
1. 到达 `0x988c4`：`0x97740`（SELinux 块干净出口）或 SELinux 之前的 `ENV_CPU_ABI` skip 落到 `0x97910`，且 **latch `[0x1b1be8+44] & 0x10 == 0`**（本次 launch 尚未报过别的 2006x）；
2. `*(u32*)0x194024 > 29` 且 `*(u32*)0x194020 > 29`；
3. `cfc84(state+0x8f6, "ENV_CPU_ABI")` 的值**不含** `"x86_64"`；
4. `state[0x8f6+2050] != '1'`；
5. 不在 ALL_DEVICE 表（`name == x20` 或 `"ALL_DEVICE"`，且两 int 对齐 `0x194024`/`0x194034`）；
6. `f(16,3,0)` 返回 ≠ −1（推断 = `socket(AF_NETLINK,SOCK_RAW,0)` 成功）；
7. 20 B `nlmsghdr{20,18,0x301}` 的发送调用**返回 20**（推断 = `send()` 成功）；
8. 配置字节 `[*(ctx)+8 +628] != 0`。

不满足 1/2/4/5/6/7 任一条 → 静默跳过（`0x98e18`），不换 ErrCode、不 kill；不满足 8 → 也是跳过。

### 6.4 函数内 ErrCode 排列（用于「下一环」预判）

在 `0x92fc0–0x9f8e4` 里按地址序：`20056`@`0x94af8`、`20064`@`0x960bc`、`20061`@`0x967b0`/`0x96bb0`、`20060`@`0x96fe8`/`0x9719c`、`20059`@`0x977fc`、**`20063`@`0x98d04`（该函数最后一个 ErrCode）**。20063 之后的检查（`/proc/self/mounts` @`0x98f08`、`/data/adb/modules` @`0x99094`、再后 `0x99964/0x9b280/0x9bbe4/0x9c534`）不再用新 ErrCode，而走 `w2=0xc369(50025)` 的另一种报告形（`0x9942c`）或别的函数。⇒ **20063 若是 cell 最后一个拦路点，跳过它就进入 mounts/modules 链（E9/E10 面）。**

### 6.5 cell vs ZUXOS 读数对照 → 20063 最可能差异面与单变量候选（排序）

| 面 | cell 本窗（E8-F v3，e8f-fg） | ZUXOS 运行态（`drafts/e8f-selinux-surface-20261230/zuxos-runtime-stat.md`） | 是否 20063 的输入 |
|---|---|---|---|
| `load` mode | **0444** inode 8 | **0600** inode 3（size 0） | **否**（20063 块不 stat selinux） |
| `enforce` mode | **0444** inode 9 | **0644** inode 4 | **否** |
| 时间戳 | `atime=mtime=epoch 0 (sec 0, nsec 0)` | `epoch 0 + nsec 267 999 999` | **否**（只喂 20059 的三条判据） |
| `/sys/fs/selinux` dir | 0755 inode 7、2 项、atime=mtime=`2026-12-30 15:14:03` | mtime/ctime=epoch+0.267999999、atime=`2026-06-11 05:15:02` | **否** |
| SELinux 宿主内核/强制态 | cell 宿主内核 7.4.0-rc6 **未开 `CONFIG_SECURITY_SELINUX`**（12-28 报告 §3 #10），`getenforce=Disabled`（本窗读的是我们造的 enforce 空件） | **Enforcing**（`cat enforce` = 1） | **是（间接）**：见下 H1 |
| app 进程 seccomp | `Seccomp: 2 / Seccomp_filters: 1`（e8f-fg `app/207157-*/status`） | app `Seccomp: 2 / Seccomp_filters: 1`（12-25b snapshot） | 两侧同值 → 不像 seccomp 差异 |
| `ENV_CPU_ABI`（cfc84 查表） | 未知（cell 侧未读） | 未知 | **是**（门3） |
| `*0x194024 / *0x194020` | 运行期必 > 29（否则不会报 20063） | 未知 | **是**（门1/2） |
| ALL_DEVICE 表 / `x20` / `0x194034` | 未命中（报 20063 说明未命中） | 未知 | **是**（门5） |
| `+628` 配置字节 | 非 0（已实证：发了 20063） | 未知（同 app 同 config，应同值） | **是**（门8，两侧应同） |

**候选排序（下一单变量假设）**：

- **H1（最可能，静态最支持）「netlink 探针在 cell 成功、在 ZUXOS 被 SELinux 拒」**：20063 的检测条件 = `socket(AF_NETLINK, SOCK_RAW, 0)` 返回非 −1 **且** 20 B `RTM_GETLINK` 发送返回 20。agent 以 untrusted_app 域跑在 **Enforcing** 的 ZUXOS（netlink_route_socket 对 app 域受限）→ 调用失败 → `0x9f0dc cmn w0,#1 → 0x98e18` 跳过；cell 宿主内核**未开 SELinux**（12-28 §3 #10）→ 调用成功 → 报 20063。⇒ **这是 cell/ZUXOS 唯一与「能否 socket/send netlink」强相关的已登记结构差异**。
  - 可零写先判：在 ZUXOS 侧查 `dmesg | grep -i 'avc.*netlink'` 或 `audit`（历史 12-25b 探针是「路径/属性」面，无 syscall/socket 面，故无现成数据）；cell 侧可读 `app/<pid>/status`（已有：Seccomp 同值）。
  - 单变量候选：`E14-netlink` —— 在 cell 让该调用失败（注：不能在用户态伪造 `socket()`；可行面 a）cell zygote/app 侧加 seccomp 规则拦 `socket`（改 framework/zygote，重）；b）比 H1 更轻的是门3/门4/门5 豁免）。
- **H2「门1/门2 的全局在 ZUXOS 是 ≤29（或未初始化）→ 跳过整块」**：静态未找到 `0x194024/0x194020` 的写入点、初值 `0xffffffff`。若 cell 与 ZUXOS 同库同 app，二者应同值（都在 cell 是 >29）；但如果这两个值来自「运行时按环境/配置算出」，则有可能是差异面。**需动态读**（uprobe/内存读 cell app 的 `base+0x194020`；cell logcat 有 `ASBA:0xff3d0ac00000` 可作基址线索）——**未证实**。
- **H3「门3 ENV_CPU_ABI 豁免」**：若某侧 `ENV_CPU_ABI` 值含 `x86_64` → 跳过整块。cell 是 arm64-v8a 的 Android 用户态（应同 ZUXOS），概率低；但要证明需读 `cfc84` 的表来源（`state+0x8f6` 的 key→value 字典从哪来 **未证实**）。
- **H4「门4 state[2050]=='1'」**：`0xd6cd4/0xd6ecc/0xd70bc/0xd73a4/0xd76e4/0xd7a20` 有 `strb _, [., #2050]`，另有 `0xce7b8` 初始化把 2048/2050 置 '0'；2050='1' 的来源/语义 **未证实**。在 cell 是 !='1' 已由 20063 发生反证。
- **H5「门5 ALL_DEVICE 表命中 / 门8 +628」**：与 E11-628、ALL_DEVICE 表语义同一面（`+628` 与 `0x194034` 的写入点=AppSealing 配置装载路径；`0x475cc: bl 38e98 → str w0,[x1,#52]` 是 `0x194034` 的写入点）。两侧同 app 同 config，概率低，但一旦要动就是「改 AppSealing 配置」这条较重的面。

### 6.6 未证实（必须写清）

1. `0x9f0a4` / `0x98be8` / `0x98c20` 三处间接调用的 callee 身份（GOT 双异或 + `.bss` 运行期填充，host 静态不可解析）。「socket/send/close」是**按参数形状 + `0x301` 唯一性**的推断（中-高置信）。
2. `*(u32*)0x194024` / `*(u32*)0x194020` 的运行期写入者（静态无写入点；初值 −1 会跳整块）与语义（只知按 `>29` 用）。
3. `ENV_CPU_ABI` 的 key→value 来源（`cfc84` 是 state 内查表，不是 `getenv`）、`x20`（`Modified PackageName (%s)`）在本表比对里的语义。
4. `state+0x8f6+2050`（门4）的写入语义（`0xd6cd4` 等现场未展开）。
5. cell vs ZUXOS 的 20063 差异面（H1..H5 全为 **未证实**）；本轮 **未上机 / 未部署**，无新设备证据。
6. 本轮未解析 20063 后 `0x99110`（ALL_DEVICE 二次扫描 + `0x99268` 报告）与后续块的具体 ErrCode 归属（属 E9/E10 面）。

### 6.7 复跑命令（host-only）

```sh
cd /home/xuqianhui/y700-elden
B=integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so
sha256sum $B        # ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
aarch64-linux-gnu-objdump -d --no-show-raw-insn $B > /tmp/cov2/dis.txt
sed 's/<[^>]*>//g' /tmp/cov2/dis.txt > /tmp/cov2/dis_clean.txt
grep -n "0x4e5f" /tmp/cov2/dis_clean.txt          # 2 处：0x1cc98(switch) 与 0x98d04(唯一发射)
grep -nE "[ ,]988c4\b" /tmp/cov2/dis_clean.txt      # 唯一入边 0x98078 cbz w23
grep -nE "[ ,]98050\b" /tmp/cov2/dis_clean.txt      # 97938 / 97e2c
grep -nE "[ ,]97910\b" /tmp/cov2/dis_clean.txt      # 8 条入边
readelf -rW $B | grep -E "193158|193da0|193820|193320|193be8|193bb8"   # GOT→目标 解析
```
