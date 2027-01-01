# libcovault-appsec 20063 静态收口（host-only）— 0x194020/24/34、H5 entry+8/12、cfg+628/629 来源、latch=1 支路、app_zygote preload

- 任务：`t-20261230-2cdfa2`（attempt 3，worker `a3-d9699f48eda2be0780cea660`）
- 输入：`integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so`
  - sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4`，1,774,064 B（已复核）
  - 只读证据脚本：`integrity/scripts/libcovault-static-followup.py`（运行：`python3 integrity/scripts/libcovault-static-followup.py`）
- 边界：纯 host-only 静态；未 adb/ssh/fastboot/device-lock、未访问设备；未改二进制/证据/既有报告；未 commit/push/stage；零外发。
- 参考：`integrity/drafts/libcovault-appsec-20063-gates-20261230.md`、`integrity/reports/limbus-droidloom-20063-zuxos-diff-20261230.md`、`integrity/evidence/cell-uprobe-gates-20261230/device-results/capture/trace-raw.txt`（只读）。
- 状态词：`已实证` / `未证实` / `未解` / `未上机` / `未部署`。

复跑命令（下文地址均可用此重现）：

```bash
S=integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so
aarch64-linux-gnu-objdump -d --no-show-raw-insn "$S" > /tmp/cov.so.dis
readelf -rW "$S" | grep -E '193158|193da0|193820|194024|194020|194034'
readelf -SW "$S" | grep -E '\.text|\.rodata|\.data|\.bss'
objdump -s -j .data --start-address=0x194000 --stop-address=0x194050 "$S"
python3 integrity/scripts/libcovault-static-followup.py
```

> 重要事实（影响全部静态结论）：本 `.so` 的 `.text` 里有 **15,177 个 4 字节字**在 GNU objdump 2.46 / llvm-objdump / capstone 5.0.7 下均无法解码（`.inst`/undefined/`<unknown>`），散布于 5,946 个片段（≥64 B 的长片段 10 处）；并有大量 `mprotect@plt` 调用（如 `0x2efd0 / 0x34504 / 0x3554c / 0x35904 / 0x3fa18 / 0x3ff84 / 0x7c840 / 0x7cc98 / ...`）。`JNI_OnLoad`（`0x90f18`，size 5540）范围内 1399 个字中 203 个不可解码。⇒ 静态未解码区间里可能存在写入点/线程启动；凡未在可解码 `.text` 中定位到的写点，结论一律记 **未证实**，不猜测。`已实证`（静态计数）。

---

## 0. 五问结论速览（数字先行）

| # | 问题 | 结论 | 状态词 |
|---|---|---|---|
| 1 | `*0x194034` 语义/来源 | `0x194034` = **CPU ABI 类别**：`0x475cc` 写入 `0x38e98()` 返回值（默认 1；命中 x86/x86_64 为 2/3）。`*0x194020 / *0x194024`：`.data` 初值 −1；可解码 `.text` 内**无任何写入点**；读取阈值与 `/system/build.prop` 的 `ro.build.version.sdk=` 解析路径表明其为 **Android SDK/API level 类缓存值**（强推断），但写入源**未定位** | `0x194034` 已实证；`0x194020/24` 语义=推断（未证实），写入点=未解 |
| 2 | H5 表 `entry+8`（v8）语义 | 循环 `0x98a98..0x98bb8` 将 `entry+8`（w7）与 `*0x194024` **判等**（`0x98b7c`），`entry+12`（w6）与 `*0x194034` **判等**（`0x98b90`）；两者都等且名字命中才跳 `0x98e18`。v12∈{0,1,2,3,−1} 对应 ABI 类别；v8∈{25..35} 与 Android API level 范围一致，但 `*0x194024` 写入源未证实，故 v8="API/SDK level" 为 **推断（未证实）**；"判等语义" 已实证 | 判等语义 已实证；v8=SDK/API level 未证实 |
| 3 | cfg 对象来源与 `cfg+628/629` 写入点 | `bl d9328` 返回常量 `ctx=0x1e79c8`；`cfg=[ctx+8]`。`ctx` 由 init_array 构造器 `0xdb9ec→0xd9288` 清零（含 `[ctx+8]=0`）。可解码 `.text` 内**找不到** `[ctx+8]` 的赋值点，也**找不到** `cfg+628/629/640/641/642` 的任何写指令（只有读）；多处读取已逐点列出。cfg 对象加载来源（assets/文件/服务端）、`cfg+628/629` 是否运行期可改：**均未证实/未解** | ctx/d9328/读取点 已实证；cfg 来源与 +628/629 写点 未证实/未解 |
| 4 | latch bit `0x10`=1 支路 `0x9807c` | 控制流：`0x98078 cbz w23,0x988c4`；bit=0 直接到 `0x988c4`；bit=1 进入 `0x9807c` 扫描 `[ctx+136]`/`[ctx+128]` 两套策略表，命中后 `cf220(state,1)`、翻 bit `0x10`（`0x98628`），再读 `cfg+628`（`0x98648`）；`cfg+628≠0` 才报 ErrCode（动态取自表项，非固定 20063）并调 `alarm(14)` 槽。**所有清理/分支路径均回到 `0x988c4`** ⇒ bit=1 **不阻断** 20063 整块（此前 gates 草稿"bit=1 跳过 20063"的推断已否证（静态）；仅 alarm 14 s 终止时可阻断） | 控制流与回边 已实证；C1b"跳过 20063"机制 已否证（静态）；实际运行期 `cfg+628` 未证实 |
| 5 | app_zygote preload 面 | `.so` 导出 `JNI_OnLoad@0x90f18`；init_array 23 项；`pthread_create` 仅有 UND 导入、可解码 `.text` 无直接 `bl pthread_create@plt`（但大量间接调用走 GOT-XOR 槽，且 `JNI_OnLoad` 主体不可解码）。**静态无法定论**是否启动检测线程或写 state/latch。已实证：`state/latch` 均为进程私有 `.bss`/`.data` 全局，app_zygote 进程写入不共享给 app 主进程；可观测副作用限于该进程自身的报告/网络/日志/自杀 | state/latch 进程私有 已实证；preload 是否运行检测/写 state **未证实** |

---

## 1. 三个全局 `0x194024 / 0x194020 / 0x194034`

### 1.1 重定位与初值（已实证）

`readelf -rW "$S"`：

```
0000000000193158  0000000000000403 R_AARCH64_RELATIVE   194024
0000000000193820  0000000000000403 R_AARCH64_RELATIVE   194034
0000000000193da0  0000000000000403 R_AARCH64_RELATIVE   194020
```

`.data`（vaddr==file offset 0x194000）初值（`objdump -s` / 脚本 [2]）：

```
0x194020: ff ff ff ff  -> -1
0x194024: ff ff ff ff  -> -1
0x194034: ff ff ff ff  -> -1
```

`.data` 里指向该区的其它指针 reloc 还有：`0x193220 -> 0x194018`（只读/清零用，`0x1ecb8/0x80928/0xa849c` 均只 `ldr`）；`0x194010` 处 RELATIVE reloc 写入 `0xe1498`（`__gxx_personality_v0`，与本题无关）。**已实证**。

### 1.2 `0x194034`：ABI 类别，写入点 `0x475cc`（已实证）

`0x475c8/0x475cc`（在 `0x320f4 SetH5CallBackAddr` 符号之后的大函数体内）：

```
475c4: bl 38e98
475c8: adrp x1, 194000
475cc: str w0, [x1, #52]      ; *0x194034 = 0x38e98() 返回值
```

`0x38e98` 逻辑（`objdump` 摘录要点）：

- 构造 key（`0x80948` 变参拼串 → `0xcfc84(state+0x8f6, key)` 取 state 槽值）：先 `a r m 6 4` 写缓冲，再取 `ENV_CPU_ABI`（`0x1549e8`），随后解析 `ENV_CPU_ABI2`（`0x1549f8`）；并用 `popen` 执行由字符拼接的 `getprop ro.dalvik.vm.isa.arm64` / `...isa.arm`（`0x14ce60="r"` 为 popen 模式）。
- 返回码 `w21`：默认 `1`（`0x38f4c`）；若串首字节为 `'x'`(0x78) 且 `strlen<=4` → `w21=2`（`0x38f84`，对应 `x86`）；若首字节 `'x'`、长度 >4 且第 5 字节为 `'6'`(0x38f… `0x390b8 ldrb [x19,#4]; cmp #0x36`) → `w21=3`（`0x39220`，对应 `x86_64`）；函数尾 `0x3922c mov w0,w21; 0x3925c ret`。

⇒ **`*0x194034 ∈ {1,2,3}` = CPU ABI 分类（1=非 x86/arm64，2=x86，3=x86_64）**。

读取/使用点（已实证）：

- `0x94f98..0x94fac`：`*0x194034; sub w0,#2; cmp w0,#1; b.hi 94fe4` → 仅值为 `{2,3}`（x86/x86_64）时进入 `0x94fb0` 等待循环；cell 实测 `*0x194034=1`（`b63_v34` 探针在 `0x94fa0` 即 `ldr w0,[x0]` 之前，`+0(%x0):s32` 有效，trace `v34=1`），故跳过等待进 `0x94fe4`。
- `0x96da8 / 0x96ecc / 0x974f8 / 0x982d4 / 0x98688 / 0x98b88`：作为 ABI 条件与策略表项字段比较/门控；`0x98b84..0x98b94` 用 `cmp w6,w0; b.eq 98e18` 判断 H5 表 `entry+12` 是否等于 `*0x194034`。
- `0x3fcd8 / 0x6fbf0` 等同样读它做 `cmp #2/#3` 分类判断。

### 1.3 `0x194020 / 0x194024`：语义强推断为 SDK/API level，写入点未解（写入点未证实）

可解码 `.text` 全量扫描（脚本 [5] + 自写符号跟踪：`adrp 0x194000` 的所有引用、经 GOT 槽 `0x193158/0x193da0/0x193820` 的指针写、`bl d9328` 等）：

- **无任何 store/strb/stp/stlr 指向 `0x194020` 或 `0x194024`**；也无任何 `str` 经 GOT 槽 `0x193da0/0x193158` 解引用的写入（这些槽的所有引用都是 `ldr w?,[x?]` 读）。
- 初值均为 `0xffffffff`（−1）。

读取点与阈值（全部为 `ldr w,[global]` + `cmp`；已实证）：

| 读取点 | 比较常量 | 位置用途 |
|---|---|---|
| `0x19814..0x19968` | `*0x194024` 若 ≥0 直接当 SDK；否则解析 `/system/build.prop` 的 `ro.build.version.sdk=`（`0x14d060` 前缀，`0x19704` 前缀比较，`atoi`，下限夹到 16），`stlr` 写 `0x194008` | `0x194024` 被当作**预置 SDK 值** |
| `0x26f30` | `#0x1c` (28) | 版本门控 |
| `0x27420` | `#0x13` (19) | 版本门控 |
| `0x3ce1c` / `0x3ce04` | 先取 `*0x194024` 作默认 `w21`，再经 JNI 调 `android/os/Build$VERSION.SDK_INT`（`0x154878/0x154898`）覆盖返回值 | JNI 侧 SDK 读取 |
| `0x4a75c` | `#0x14` (20) | 版本门控 |
| `0x4d184 / 0x4d194` | `#0x21` (33)（分别对 `0x194020` 与 `0x194024`） | 版本门控 |
| `0x55960 / 0x56870` | `#0x10` (16) | 版本门控 |
| `0x6184c / 0x61878` | `#0x13` (19)（`0x194024`）/ `#0x1c` (28)（`0x194020`） | 版本门控 |
| `0x9501c` | `#0x1b` (27) | 版本门控 |
| `0x964cc / 0x96d70 / 0x971b0 / 0x97940` | `#0x19` (25) | 版本门控 |
| `0x988c8..0x988d4` | `#0x1d` (29)（`*0x194024`） | **20063 门1** |
| `0x988dc..0x988e8` | `#0x1d` (29)（`*0x194020`） | **20063 门2** |
| `0x99964` | `#0x22` (34) | 版本门控 |
| `0x9b280 / 0x9bbe4 / 0x9c534 / 0xcb568` | `#0x1d/#0x1e` (29/30)（0x194020） | 版本门控 |

`0x197f4` 片段（SDK 回退，已实证）：

```
19814: adrp x0, 194000
19818: ldr w0, [x0, #8]        ; *0x194008
1981c: tbz w0, #31, 1996c      ; 已初始化直接返回
19820: adrp x0, 193000
19824: ldr x0, [x0, #344]      ; GOT -> 0x194024
19828: ldr w19, [x0]           ; w19 = *0x194024
1982c: tbz w19, #31, 19954     ; 非负则直接采用 w19 作 SDK
... (否则读 /system/build.prop 行前缀 "ro.build.version.sdk="，atoi)
19954: cmp w19, #0xf ; mov w0,#0x10 ; csel w19,w19,w0,gt
19960: adrp x0, 194000 ; add x0,x0,#8 ; stlr w19,[x0]   ; *0x194008 = max(sdk,16)
```

结论：

- **语义（推断，未证实）**：`*0x194024` 与 `*0x194020` 是 **Android API level / SDK int 类缓存**（一个来源可能是 `Build.VERSION.SDK_INT` 或 `ro.build.version.sdk`）；两者与多处 16/19/20/25/27/28/29/33/34 阈值门控一致。
- **写入点（未解/未证实）**：可解码 `.text` 内不存在写入；初值 −1 若保持则 `0x988d0/0x988e4` 的 `b.le` 必跳（无法到达 `0x988ec`），但 cell uprobe `b63_g12pass@0x988ec` 命中 ⇒ 运行期 `*0x194024>29 ∧ *0x194020>29`（已实证的**间接**事实）。写入必发生在：(a) 上述 15,177 个不可解码片段/运行期解密或 VM 代码中，或 (b) 未被静态解析的间接/外部路径。当前静态无法定位，**不猜测**。

### 1.4 `b63_g24/b63_g20` 口径坑与正确探针（已实证）

- `0x988c4..0x988ec`：

```
988c4: adrp x0, 193000
988c8: ldr  x0, [x0, #344]    ; x0 = &0x194024
988cc: ldr  w0, [x0]          ; ldr 前 x0 是全局指针；ldr 后 x0=零扩展的 32 位值
988d0: cmp  w0, #0x1d ; b.le 98e18
988d8: adrp x0, 193000
988dc: ldr  x0, [x0, #3488]   ; x0 = &0x194020
988e0: ldr  w0, [x0]
988e4: cmp  w0, #0x1d ; b.le 98e18
988ec: (两门均过；b63_g12pass)
```

- cell 现有探针 `b63_g24` 挂在 `0x988d0`（`cmp` 指令处），`b63_g20` 挂在 `0x988e4`，此时 `x0` 已被 `ldr w0,[x0]` 覆盖为**零扩展的 32 位值**（−1 → 0x00000000ffffffff），所以 `+0(%x0):s32` 读到的 0 是未映射/口径产物，**不是全局值**。
- **正确取法（三选一）**：
  1. 在 `0x988cc`（`ldr` 执行前）插 uprobe，`+0(%x0):s32` 即为 `*0x194024`；`*0x194020` 则在 `0x988e0` 前，`+0(%x0):s32`；
  2. 用 `base+0x194024` / `base+0x194020` 直接读（base 可从 `ASBA:0xff…` 日志基址推导，cell 现成）；
  3. 在 `0x988cc` 处用 `%x0` 读指针再解引用（uprobe fetchargs 支持 `+0(%x0):s32` 仅在 ldr 前有效）。
- `b63_g12pass@0x988ec` 命中已实证两值均 >29（否则 `b.le` 会跳走）；精确数值仍 **未证实**（需按上述探针补测）。

---

## 2. H5 表 `entry+8`（v8）语义与表来源

### 2.1 表定位（已实证）

- 循环前 `0x98a50: bl d9328; 0x98a54: ldr x26,[x0,#176]` ⇒ `x26 = [ctx+176]`（策略对象）。
- `0x98a58..0x98a70`：`ldr x0,[x26,#104]; ldr x1,[x26,#96]; sub; asr; 魔数 0xcccccccccccccccc → 计算条数`，为 0 则跳 `0x9f0a4`。表 = `std::vector` 在 `x26+96..104`，**步长 20 B**（`0x98a9c add x22,x22,x22,lsl #2; lsl #2`）。cell dump 139 条 / 30 唯一名（既有证据）。
- 名字解析：`0x98aac ldr w1,[entry+4]; 0x98ab0 bl d92dc`，其中 `x0=ctx`（container），`d92dc` 用 `ctx+0x118d` 的指针表与 `ctx+48` 的 count 做索引 → 返回字符串指针（`0x98ab4..0x98ac0` 同时把 `entry+8` 读入 `w7`）。**已实证**。

### 2.2 循环判据（已实证）

`0x98a98..0x98bb8`：

```
98ab4: ldr x4,[x26,#96]        ; begin
98ab8: add x22,x4,x22          ; entry = begin + idx*20
98abc: ldr w7,[x22,#8]         ; v8 (entry+8)
98ac0: ldr w6,[x22,#12]        ; v12 (entry+12)
... 字符串比较：先 x20(设备名/型号) 与 entry 名字 (0x98ac4..0x98b18)；
    不等则再与 x28(second name) 比较 (0x98b1c..0x98b70)；任一相等跳到 98b74
98b74: ldr x0,[x25,#344]       ; GOT -> 0x194024
98b78: ldr w0,[x0]
98b7c: cmp w7, w0              ; v8 == *0x194024 ?
98b80: b.ne 98b98              ; 不等 -> 下一条
98b84: adrp x2,193000
98b88: ldr x2,[x2,#2080]       ; GOT -> 0x194034
98b8c: ldr w0,[x2]
98b90: cmp w6, w0              ; v12 == *0x194034 ?
98b94: b.eq 98e18              ; 双等 -> 跳过 20063 整块
```

### 2.3 `entry+12`（v12）与 `entry+8`（v8）语义

- **`entry+12`（v12）：ABI 类别（已实证读法/值域对应）**。与 `*0x194034`（1=非 x86/arm64，2=x86，3=x86_64）判等；v12 观测集合 `{0,1,2,3,-1}` 与"0/1=其他/arm, 2=x86, 3=x86_64, -1=通配"一致（−1 通配未动态验证，**未证实**；ABI 类别映射本身已实证）。
- **`entry+8`（v8）：推断 = Android SDK/API level（未证实）**：
  - 读法已实证：与 `*0x194024` **严格判等**（`0x98b7c`），不是区间比较。
  - 支持推断：v8 集合 `{25,26,28,29,30,31,32,33,34,35}` 全落在 Android 7.1–15 的 API level 区间；`*0x194024` 的代码阈值集合（16/19/20/25/27/28/29/33/34）与 API level 门控模式一致；`0x198f4..0x19968` 把 `*0x194024` 当 SDK 预置值、用 `ro.build.version.sdk=` 作回退解析。cell `targetSdk=36`/值 `>29`，若 `*0x194024` 为设备 SDK（36/37），则最大 v8=35 < 36，所有表项都不可能与 `*0x194024` 相等 ⇒ 与 cell 未命中一致。
  - 不能定论之处：`*0x194024` 的静态写入点缺失（§1.3），无法证明它精确等于 `ro.build.version.sdk`/`Build.VERSION.SDK_INT`，也无法证明 v8 不是"某配置版本号恰取 25..35"。故 v8="SDK/API level" 的结论状态为 **未证实（强推断）**。静态能证的是：**双字段均按等值匹配**（已实证）。

---

## 3. cfg 对象来源与 `cfg+628/629`（及 +640/641/642）

### 3.1 `d9328` 与被读对象（已实证）

```
d9328: adrp x0, 1e7000
d932c: add  x0, x0, #0x9c8     ; x0 = 0x1e79c8 (固定 .bss 全局)
d9330: ret
```

- 每处报告/告警门惯用形：`bl d9328; ldr x0,[x0,#8]; ldrb w0,[x0,#628 或 #629]`（另有 `+640/641/642` 同类标志）。即：
  - `ctx = 0x1e79c8`；
  - `cfg = *(void**)(ctx + 8)`；
  - `ctx+176` 为 ALL_DEVICE 表所在策略对象（§2）；`ctx+136`、`ctx+128` 为 latch=1 支路的两张表对象（§4）；`ctx+48/+0x118d` 为字符串表。
- 对象初始化：`init_array` 含 `0xdb9ec`（最后一个 ctor）：
  ```
  db9f4: adrp x19, 1e7000 ; add x19,x19,#0x9c8   ; x19 = ctx
  dba00: bl d9288
  ...
  d92b4: str xzr, [x0]        ; ctx+0 = 0
  d92c8: str xzr, [x0, #8]    ; ctx+8 = 0  (cfg 指针初值 NULL)
  ```
  `d9288` 另清 `ctx+522`、`ctx+1060`、`ctx+0xf2d..`、`ctx+0x118d`、`ctx+405` 等。**`ctx` 本身与 `[ctx+8]` 的清零/初值 已实证**。

### 3.2 cfg 对象从哪来（未证实/未解）

- 可解码 `.text` 内**找不到对 `0x1e79d0`（`ctx+8`）的写入**：`adrp 1e7000` 后加 `#0x9c8` 只出现于 `0xd9328`（取址）与 `0xdb9ec`（构造）；`bl d9328` 的 156 个调用点后续 16 条指令内无可达 `str ... [x0,#8]`；对 `bl d9328` 返回值做 400 条前向跟踪也未发现写入 `ctx+8` 的 store（脚本复现）。
- 静态可见的间接线索：`0x45918: bl d9328; mov x1,x26; bl daa8c` 把 `ctx` 作为 `x0` 传入 `0xdaa8c`；而 `0xdaa8c` 在 `0xdaafc blr x4`（GOT-XOR 解出的函数指针）之后直接进入 `mov x0,#2; mov x0,#0; ...` + `.inst` 不可解码块（objdump/llvm 均 `<unknown>`）。这类"GOT-XOR 间接调用 + 乱序常量 + 不可解码体"在本 `.so` 多处出现（如 `JNI_OnLoad` 在 `0x90fa0` 调用 `(rodata \"__e37182b8\", 0x90fa4, size, 0)` 后同样落到不可解码体）。
- ⇒ **cfg 对象是 assets/文件/服务端下发/运行期构造中的哪一种，静态未证实**；也无法确认 `cfg+628/629` 是编译期/资产固定还是运行期可配置。下一步（host 可查的候选点）：在 `ctx+8` 写入点未定位前，先在 cell 用 uprobe 读 `*(ctx+8)` 与 `cfg+0x170` 表指针（已有 `b63_tbl` 类似手法），并对 `ctx` 做 4 字节 watch/打印 cfg 对象首部；若需 ZUXOS 侧，则需设备只读窗口（当前**未上机/未部署**）。

### 3.3 `cfg+628 / 629 / 640 / 641 / 642` 读取点与写入点（读已实证，写未证实）

可解码 `.text` 中这 5 个偏移的**全部读取点**（`ldrb w?, [x?, #off]`）：

| 偏移 | 读取点（地址） | 门控用途（静态） |
|---|---|---|
| `+628` | `0x2c054, 0x2c494, 0x5a404, 0x758c0, 0x878a4, 0x87b24, 0x94e0c, 0x95fdc, 0x96b08, 0x96f64, 0x97e20, 0x98648, 0x98ca0, 0x993c4, 0x9cedc, 0x9edfc, 0x9f7f0, 0x9f848, 0xd12b0` | 统一为"是否报告/告警"门：`cbz → 跳过上报/告警`（如 20063 处理器 `0x98c98→0x98ca0 cbz 98e18`；latch 支路 `0x98640→0x98648 cbz 98840`） |
| `+629` | `0x93ce4` | 模拟器检测返回值 `w19≠0` 后：`cfg+629==0` → 跳 `0x93e1c`（不调 `alarm(14)`）；非 0 → GOT-XOR 槽 `3784/1240` 以 `w0=0xe` 调用（alarm/kill），随后翻 latch bit `0x20` |
| `+640` | `0x971c8` | 0x971b0/20063 前置段的报告门（`cbz → 0x97910`） |
| `+641` | `0x96d88` | 0x96d70 段报告门（`cbz → 0x971ac`） |
| `+642` | `0x964e4` | 0x964cc 段报告门（`cbz → 0x96d6c`） |

写入点扫描（已实证的阴性结果）：全 `.text` 搜索 `str/strb/strh/stp` 且偏移为 `628/629/640/641/642` 的指令：**0 条**；搜索 `add x?,x?,#0x270` 后写 `+4/+5/+0x10/+0x11/+0x12`：无相关 cfg 基址命中的 store；`0x194034` 之外的全局写点均未触及这些偏移。⇒ 在可解码 `.text` 中 **`cfg+628/629/640/641/642` 只有读、没有写**；写点只可能在：(a) 不可解码/被保护片段（15,177 处 `.inst` + `mprotect` 痕迹），或 (b) 整个 cfg 对象由 `memcpy`/反序列化一次性写入（未在可解码 `.text` 中发现对 `ctx+8` 对象的构造/拷贝点），或 (c) 外部 JNI/其它库。**均未证实**。

对 C1 两个假设的评估（静态）：

- **C1a「ZUXOS `cfg+628==0`」**：机制上 `0x98c98..0x98ca4` 确实会吞掉 20063 的报告/告警（而 latch bit 与 `state` 仍被翻写）——门控关系已实证；但 ZUXOS `cfg+628` 的实际值**未证实**，且无法静态证明不同设备/配置下 `cfg+628` 恒 0。
- **「双侧 cfg 相同」**：目前只有 `.so` sha 相同（cell preflight `cov_sha256=ddc0…` == host；已实证），cfg 对象不在 `.so` 的 `.data`/`.rodata` 静态可见区（`ctx+8` 运行期才填），故「两侧 cfg 相同」**未证实**。
- 结论：C1a 与"双侧 cfg 相同"两者都**未证实**；静态不能判定哪个更合理（都需要设备侧读 `cfg+628` 或定位 cfg 加载器）。

---

## 4. latch bit `0x10`=1 支路 `0x9807c`

### 4.1 控制流（已实证）

前置：`latch` 对象 = `*(0x193320) = 0x1b1be8`，`+44` 为 u32 标志字（见 gates 草稿）。

```
98060: adrp x0,193000 ; ldr x0,[x0,#800]   ; latch obj
98068: ldr  w23, [x0, #44]
9806c: and  w23, w23, #0x10
98070: mov  x0, x22 ; bl pthread_mutex_unlock
98078: cbz  w23, 988c4       ; bit10==0 -> 直接进 20063 块
9807c: ...                    ; bit10==1 -> 附加扫描支路
```

`0x9807c` 支路做什么（静态块序）：

1. `0x9809c: bl d9328; ldr x26,[x0,#136]` → 取 `ctx+136` 策略对象；`w0=[x26]` 为条数，≤0 跳 `0x9816c`；否则 `0x980c0..0x98168` 按步长 12 B（`x25 += 0x2c`? 实际 `sxtw x25; add x25,x25,lsl#1; lsl #2` = 12 B）遍历，`d92dc` 解析名字，与设备名 `x20` 比较，`[x27,#4024]`（GOT 槽）值比较，且要求 `w5==1`；命中跳 `0x9f054`（清理路径）。
2. `0x9816c: bl d9328; ldr x28,[x0,#128]` → 取 `ctx+128` 第二套表；`0x981e8..` 再遍历（`x6 += 0x2c` = 44 B 步长），同样名字匹配与 `*0x194034` 比较（`0x982d0..0x982d4`）。
3. 命中处理：`0x9f070 → 0x9f084: bl cf220(state+0x8f6, 1)`（置 `state[0x800]='1'`，Root_Detection），随后 `b 0x98614`；`0x98614..0x98630` 加锁、`eor w1,w1,#0x10; str w1,[x0,#44]`（**翻转 latch bit 0x10**，即 gates 草稿里的第 11 个 flip 点 `0x98628`）、解锁。
4. 紧接 `0x98640..0x9864c`：`bl d9328; ldr x0,[x0,#8]; ldrb w0,[x0,#628]; cbz w0, 0x98840`：
   - `cfg+628==0`：直接走清理路径 `0x98840`（释放 stack 临时 vector），再到 `0x988c4`；**无 report、无 alarm**。
   - `cfg+628≠0`：`0x98650..0x986fc` 通过 GOT-XOR 槽取报告函数指针，`0x98674 bl da8e0`、`0x98678 ldr w1,[x26,#36]; bl d934c` 取策略表项对应 **动态 ErrCode/消息**（不是固定 20063 立即数），`0x986ac blr x22` 上报告；随后 `0x9871c..0x98748` 经槽 `3784/1240` 以 `w0=0xe` 调 **alarm(14)**（与 `0x93d10` 同槽）。
5. 之后按 GOT `0x2176` 结构做 seccomp/SELinux 判断分支（`0x9874c..0x987fc`），或 `setitimer(0)`（`0x9881c`）后进入 `0x98840` 清理；清理尾 `0x9885c..0x98884` 明确 `cbz/b 0x988c4`。

外部跳转汇合（已核对）：`0x9f054/0x9f060 → 0x98870/0x98874 → 0x988c4`；`0x9f064/0x9f068 → 0x982f0/0x98300`（回扫描循环）→ 最终 `0x98840 → 0x988c4`；`0x9f070 → 0x98614`；`0x9f08c → 0x987a4/0x987cc → 0x98840 → 0x988c4`。

### 4.2 结论（已实证，静态）

- **bit `0x10`=1 支路不会阻断 20063**：它做完附加扫描/可能的 `cf220`+flip+报告+`alarm(14)` 后，所有收尾路径都回到 **`0x988c4`**，继续执行 20063 块。只有在 `cfg+628≠0` 且 `alarm(14)` 真的在到达/完成 20063 之前杀进程时，才会间接阻断。
- 因此 gates 草稿中 **C1b「latch=1 → `0x98078` 跳过 20063 整块」被静态否证**（`0x98078 cbz` 的 0 支路本身就是去 `0x988c4`，非 0 支路最终同样回 `0x988c4`）。latch=1 的危害是：可能提前置 `state[0x800]='1'`、翻 bit 0x10、并在 `cfg+628≠0` 时上报动态 ErrCode + `alarm(14)`。
- 未证实部分：`0x9807c` 支路匹配的精确语义（两张表 `[ctx+136]/[ctx+128]` 元素字段含义）未完全逆完；`cfg+628` 运行期值未证；实际耗时/alarm 能否在 20063 前生效未上机。

### 4.3 C1b 可观测判据（建议 uprobe 点）

若要判定运行期是否走过 latch=1 支路（以及是否被 alarm 影响），在 cell/ZUXOS 上可打：

| 地址 | 名称/取值 | 判据 |
|---|---|---|
| `0x98068` | `w23 = latch[0x1b1be8+44] & 0x10`（`+44` 取后掩码前建议在 `0x9806c` 后用 `%w23`） | 直接读数：0=未置位；0x10=已置位 |
| `0x9807c` | 命中即 bit=1 支路入口 | 若命中而 `0x988c4` 仍命中 ⇒ 未阻断 20063 |
| `0x98628` | bit 0x10 翻转点 | 证明支路内命中 + flip |
| `0x98648` | `cfg+628` 读取点 | 取 `+0(%x0):u8`（此处 `x0` 已 `ldr x0,[ctx+8]`，先读 `ctx+8` 更稳） |
| `0x98748` | `alarm(14)` 槽调用前（`w0=0xe`） | 命中说明真的走了告警路径 |
| `0x988c4` | 20063 块入口 | 必测，证明是否被前置 kill/异常跳过 |
| `0x98ca0` | 20063 报告的 `cfg+628` 读取点 | 区分 628==0 吞报告 vs 628≠0 上报 |

（注：uprobe 属设备侧动作，本轮 host-only **未上机/未部署**。）

---

## 5. app_zygote preload 面

### 5.1 静态可见事实（已实证）

- 导出函数：`JNI_OnLoad` @ `0x90f18`，size 5540（`readelf -sW`）；另有 `SetH5CallBackAddr`（0x320f4，size 16）、`H5LogReport` 等。`Check_Covault` 等出现在符号注释。
- `.init_array` 共 23 项（`readelf -rW` + `.init_array`）：`0x1c2e8, 0x1e334, 0x1f3d4, 0x5e134, 0x8ff94, 0xa0d84, 0xafca0, 0xb91dc, 0xba018, 0xba1d0, 0xbd504, 0xbdc1c, 0xc26e4, 0xc66a8, 0xca614, 0xce774, 0xd920c, 0xdb9ec, 0x17184, 0x1719c, 0x171f0, 0x172e4, 0x173d8`（后 5 项为本地 C++/guard 初始化；`0xdb9ec` 为 `ctx` 清零；`0x1e334` 仅填 dso/fini 表；其余多为静态对象/guard/atexit 注册）。
- `pthread_create` 在动态符号表中为 `UND`，但可解码 `.text` 中**没有直接的 `bl pthread_create@plt`**（grep 0 命中）；不过本 `.so` 大量外部调用经 **GOT-XOR 槽**间接解析后 `blr`（初始化块见 `0x90150..0x90270` 等），因此"无直接调用"**不能**推出"不创建线程"。
- `JNI_OnLoad` 头部：`0x90f18..0x90fa0` 建立栈帧/取 `rodata \"__e37182b8\"` 等参数，`0x90fa0 blr x4`（GOT-XOR 解码函数，参数 `x0=rodata 0x1560d0 "__e37182b8"`、`x1=0x90fa4`、`w2=0x922f0-0x90fa4=0x134c`、`w3=0`）；`0x90fa4` 起为 `mov x0,#imm` 死写序列 + `.inst` 不可解码体（`JNI_OnLoad` 范围 1399 字中 203 不可解码）。
- `state`（`0x1b22c8`+0x8f6 经 GOT 0x193bb8 指向的 `.bss` 对象）与 `latch`（`0x1b1be8`，`.bss`）都是**进程私有**数据：同一 `.so` 被 zygote 与 app 两个进程各自映射，各有独立副本。⇒ app_zygote 进程内的检测/写 state/latch **不会改变 app 主进程的 state/latch**（已实证：地址在 `.bss`、无共享内存映射）。

### 5.2 结论（未证实）与下一 ZUXOS 只读窗口可测项

- **静态不能定论**（`未证实`）：`JNI_OnLoad`/constructor 是否在 app_zygote 启动检测线程、执行探测、写该进程的 state/latch、或触发报告/告警。原因是主体不可解码 + 间接调用槽运行期才解析（`0x90150..` 的 GOT-XOR 表 + `.inst` 片段）。
- 可确定的部分：若 zygote preload 里跑了检测，(a) **不会**污染 app 主进程的 state/latch（进程私有，已实证）；(b) 可观测副作用只会出现在 **app_zygote 进程自身**（该 pid 的 logcat 行、netlink socket、报告文件写入时间/uid、以及可能的 alarm/自杀；ZUXOS logcat 已见 `app_zygote pid 6712` 加载 `libcovault-appsec.so` 并打 `AppSealingLoader`/`Initiate AppSealing`，见任务背景）。
- ZUXOS 下一只读窗口建议只测项（全部只读；**未上机/未部署**）：
  1. 进程归属与时序：`logcat` 同窗记录 `AppZygoteInit`、`nativeloader`、`AppSealingLoader`、`ASBA:`、`BUILD VERSION`、`Initiate AppSealing Security` 的 **pid/进程名**；核对主 app pid 与 app_zygote pid（6712）各自出现的行数与时刻；
  2. 进程形状：`/proc/<pid>/cmdline`、`/proc/<pid>/status`（`Seccomp:`、`TracerPid`、`Threads:`）、`/proc/<pid>/maps` 中 `libcovault-appsec.so` 偏移与文件 sha；`/proc/<pid>/task/*` 线程数（判断是否有检测线程）；
  3. 该进程是否有 netlink 探针迹象：`/proc/<pid>/fd` 是否出现 `socket:[...]` 对应 `netlink`（可 `readlink /proc/<pid>/fd/*` + `/proc/net/netlink` 对照 inode，均为只读）；
  4. `.sealing_reports` 目录中新文件（`.hkr/.ro/.str`）的 mtime/uid/内容 pid 线索：确认报告是否由 app_zygote 写出（若 zygote 写了报告但主进程没有，即是 preload 面运行的直接证据）；
  5. logcat 中 `avc: denied`（SELinux）在 app_zygote pid 上的出现情况（netlink/文件），与主进程对比；
  6. 若窗口具备 tracefs/root 且策略允许，再考虑在 app_zygote 进程上对 `JNI_OnLoad` 入口/`0x98ca0`/`0x93ce4` 打只读 uprobe（当前**未部署**）。

---

## 6. 本轮新增的"已否定/需修正"点

1. **C1b 机制修正（已实证，静态否证原说法）**：`0x98078 cbz w23,0x988c4` 在 bit=1 时进入 `0x9807c`，但该支路**所有收尾路径都回到 `0x988c4`**，因此 latch bit 0x10=1 **不会跳过 20063**；只会附带 `cf220(state,1)` + 翻 bit + （若 `cfg+628≠0`）动态 ErrCode 报告 + `alarm(14)`。gates 草稿 §0.3 C1b 首行"bit=1 跳过 20063 整块"应勘误为"不跳过；仅 alarm(14) 可间接终止"。
2. **`b63_g24/g20` 读数法**：`0x988d0/0x988e4` 处 `x0` 已被 `ldr w0,[x0]` 破坏；正确取值为 `0x988cc/0x988e0` 之前读 `+0(%x0):s32` 或读 `base+0x194024/20`（已实证）。
3. **`*0x194034` 语义落定**：CPU ABI 类别（1=非 x86/arm64，2=x86，3=x86_64），来源 `0x38e98`（读 `ENV_CPU_ABI/ABI2` + `getprop ro.dalvik.vm.isa.arm64/arm`），写入 `0x475cc`（已实证）。
4. **静态边界新事实**：`.text` 有 15,177 个不可解码字（含散点 `.inst`），`JNI_OnLoad` 1399 字中 203 不可解码，并有多处 `mprotect@plt`；任何"静态无写点"仅对可解码 `.text` 成立（未证实是否在不可解码区存在写点）。

---

## 7. 交付物与复跑

- 草稿：`integrity/drafts/libcovault-appsec-20063-static-followup-20261230.md`（本文件）
- 只读脚本：`integrity/scripts/libcovault-static-followup.py`
- 复跑：`python3 integrity/scripts/libcovault-static-followup.py`（校验 sha256、读 reloc/.data、打印 §1–§5 各切片与 `cfg+628..642` 扫描、统计 `.text` 不可解码字数）
- 未改动：既有二进制/证据/报告；未 commit/push/stage；零设备动作；零外发。
- 状态总账：`0x194034` 语义/写点 **已实证**；`0x194020/24` 写入点 **未解**（语义强推断=SDK，**未证实**）；H5 `entry+8` 等值判据 **已实证**、v8=SDK **未证实**；cfg 来源与 `cfg+628/629` 写点 **未证实**；`0x9807c` 控制流/回 20063 **已实证**、C1b 跳过机制 **已否证（静态）**；app_zygote preload 检测/线程/写 state **未证实**（state/latch 进程私有 **已实证**）。
