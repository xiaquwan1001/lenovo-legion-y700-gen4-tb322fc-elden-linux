# AppSealing 1.122 `libcovault-appsec.so` host-only 静态：20063 之前两个「非探针门」的置位来源 — 2026-12-30

> 目标：回溯源 `state[0x8f6+2050] == '1'`（门4，SELinux 块 `0x97370` + 20063 块 `0x98a00` 共用）与 latch `[*(0x193320)+44] & 0x10`（`0x98078: cbz w23, 0x988c4`）的全部写入/翻转点，判定条件与语义，并给出「ZUXOS 不报 20063」的差异面排序与下一步。
> 输入：`integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so`（sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4`，1,774,064 B；本轮已核）。
> 边界：**host-only**（未 ssh/adb/fastboot/device-lock；未 launch；未上机；只读既有 evidence）；**未改其它文件、未 commit**；无设备动作。反汇编在 `/tmp/cov3/`（临时）。
> 状态词只用 已实证 / 未证实 / 未解 / 未上机 / 未部署。

---

## 0. 结论（数字先行）

### 0.1 门4 `state[0x8f6+2050]`

1. **该字节的语义 = 配置键 `Emulator_Detection`**（`state+0x802` = 2050）。config 键→state 槽位派发器 `0xcfc84–0xd0674`（及其镜像 `0xd0674–0xd1064`）里，键串 `"Emulator_Detection"`（`.rodata` `0x157858`）命中后返回 `state+0x802`（`0xcff50: add x0,x0,#0x802`；镜像 `0xd0940`），同函数相邻键：`"Root_Detection"`(`0x157848`)→`state+0x800`、`"Emulator_ProductName"`(`0x157870`)→`state+0xb07`、`"HoudiniSystem"`(`0x1578b8`)→`state+0x805`。**已实证（静态）**。
2. **初值 '0'**：`0xce7a0`（init 清场函数）在 `0xce7b8: mov w1,#0x30 ('0')` → `0xce7bc/0xce7c0/0xce7c4/0xce7c8/0xce7cc` 依次写 `state+2048='0'、2049=0、2050='0'、2051=0、2053='0'`。**已实证**。（注：`0xce7a0` 无直接 `bl`/`adrp` 引用，调用者是经 GOT-异或的间接调用，**未定位**。）
3. **全 `.text` 里把该字节写成 `'1'`(0x31) 的只有 6 处**，全部在**同一个函数 `0xd640c–0xd920c`（11,776 B）= 模拟器检测器**，且**只有一个调用点** `0x93cc4`（在巨型判定函数 `0x92fc0–0x9f8e4` 内，入参 `x0=state+0x8f6`、`x1=AppSealing 策略配置对象`）。地址：`0xd6cd4 / 0xd6ecc / 0xd70bc / 0xd73a4 / 0xd76e4 / 0xd7a20`（每个都是 `mov w0,#0x31; strb w0,[x24,#2050]`）。**已实证**。
4. **6 处分别对应配置对象里的 6 张「模拟器特征表」**（每张 = `{count, array}` 对，元素 20 B / 16 B），一处命中即置 `'1'` 并把匹配到的名字写进 `state+0xb07`（`Emulator_ProductName`）、第二名字写进 `state+0xb87`，再 `ce800(state,"Emulator_Detection",state+0x802)` / `ce800(state,"Emulator_ProductName",state+0xb07)` 登记：
   | 站点 | 表（cfg 偏移） | 匹配判据（静态读） |
   |---|---|---|
   | `0xd6cd4` | count `+12` / array `+56`（步长 20 B） | 5 个 id 经 `d934c` 转串后多字段全等（`0xd6b18` 循环；命中后 `w20=[entry+12]`） |
   | `0xd6ecc` | count `+0` / array `+32` | 查表结果 `! = -1`（`0xd6ec0 cmn w0,#1 / b.eq` 落空） |
   | `0xd70bc` | count `+4` / array `+40` | 查表结果 `== -1`（**反向**判据，`0xd70b0 b.ne` 未取） |
   | `0xd73a4` | count `+16` / array `+64` | 串比较相等（`0xd7380` 循环） |
   | `0xd76e4` | count `+20` / array `+72` | 串比较相等（`0xd76d0`） |
   | `0xd7a20` | count `+24` / array `+80` | 串比较相等（`0xd7a0c`） |
   同函数内另有 `"EMULATOR_VERSION"`(`0x157888`，`0xd8ef8`；配一张 ~100 条 `4.x.x.x` 版本串表 `0x157c88` 起)、`"HoudiniSystem"`(`0x1578b8`，`0xd6aa4`)、`state[2052]/[2053]`（`0x804/0x805`，`0xd6ac4/d6d44/…/d7a8c` 写 `'1'`）等模拟器/翻译器签名。**已实证（静态，逐站点）**。
5. **⇒ 什么环境事实把它置 '1'：设备被 AppSealing 策略里的模拟器特征表命中**（模拟器产品名/型号/版本/Houdini(x86 翻译)等），**与 SELinux / Android 版本 / 宿主内核差异无关**。真机（Lenovo TB322FC/ZUXOS）与 cell 都不应命中。**已实证（静态）**。
6. **强推断：只要 `state[2050]=='1'`，同一路径上 `0x93cd8–0x93e18` 立刻 `alarm(14)`（杀进程）并翻 latch bit `0x20`**（`0x93cc4 bl d640c → w19=返回值 → 0x93cd4 str w0,[latch+48] → 0x93cdc cbz w19,0x93e1c → 若 w19≠0：读 cfg[+629]（`0x93ce4 ldrb cfg+629`，**仅 `cfg+629≠0` 才继续**）→ 0x93d18 blr（槽 0x193000+3784/1240 = 与 20059/20063 后同一对 alarm/kill 槽，w0=0xe(14)）→ 0x93e08 `eor w1,w1,#0x20` flips latch bit 0x20）**。**已实证（静态控制流）；"w19≠0 ⇔ 模拟器命中"由 6 处 `str w?,[sp,#1132]` 返回值链证明；但 `alarm(14)` 走 `0x93ce4` 需前提 `cfg+629≠0`（ZUXOS `cfg+629` 未测）**。
7. **门4 其余读点（全部 `cmp #0x31 / b.eq|b.ne`）**：`0x9735c`（SELinux 块 skip）、`0x989f8`（20063 块 skip）、`0x95000`（`=='1'` 时把 `x20` 换成 `state+0xb07` 名字，供后续 ALL_DEVICE 表比对/报文字用）、`0xd1564 / 0xd30fc / 0xd3a04`（函数 `0xd1100` root 路径/属性检查：非 0 → 跳 `0xd3744` → **翻 latch bit 0x10** 并返回 0）、以及 `0x3e8ec / 0x3e9fc / 0x3fc38 / 0x3ffbc`（函数 `0x3e28c`，同为守卫）。**已实证（静态）**。
8. **cell 侧对照**：uprobe `b63_state`（`0x98a04`）命中 ⇒ `state[2050] != '1'`（运行期已证）；与「cell 未出现模拟器杀」一致。

### 0.2 门 latch `[*(0x193320)+44]` bit `0x10`

9. **对象 = `0x1b1be8`（`.bss`，`.rela.dyn` 已核：`0x193320 → 0x1b1be8`）**；`+44` 是 u32 位标志字。**清零点：无**（无 `str wzr,[x,#44]`）；`.bss` 初值 0，且无重新初始化路径 ⇒ **一次 launch 内只被 `eor` 翻转**。**已实证**。
10. **bit `0x10` 翻转点共 21 处**，全部是同一惯用形 `bl 16e20(lock); ldr w1,[x0,#44]; eor w1,w1,#0x10; str w1,[x0,#44]; bl 16d90(unlock)`（`x0 = *(0x193320)`）；**每一处都在「某检查判阳 → `cf220(state+0x8f6, 1)`（写 state+0x800 '1'）之后、报告/`+628` 门之前」的块里**。逐点归属：
   | # | 翻转点 | 所在函数 | 所属检查（静态） |
   |---|---|---|---|
   | 1–5 | `0x88080 / 0x886b0 / 0x88c64 / 0x89014 / 0x892b8` | `0x86f98–0x897fc` | MAGISK / suhide / supersu token 检查（`0x880c0` 组 `"MAGISK "` 等；每个块前有 `bl cf220`） |
   | 6 | `0x94384` | `0x92fc0` | 表扫（`[x27+168]/[x27+176]` 向量 + 名字 strcmp），命中后报告（ErrCode 在 `w24`，非立即数） |
   | 7 | `0x95fbc` | `0x92fc0` | 20064 段（`0x960a4` msg / `0x960bc` ErrCode 20064） |
   | 8 | `0x96ae8` | `0x92fc0` | 20061 段（`0x967b0` / `0x96bb0`） |
   | 9 | `0x96f48` | `0x92fc0` | 20060 段（`0x96fe8`） |
   | 10 | `0x97e04` | `0x92fc0` | Shamiko 检查（`0x97db4` 组 `"Shamiko"`；`0x97e24 cbnz +628 → 0x97ec0`，否则落 `0x98050`） |
   | 11 | `0x98628` | `0x92fc0` | 「bit10 已置」支路的 map/名字扫描（`0x9807c–0x988c0`；`0x9f084` 也在此支路 `bl cf220`） |
   | 12 | `0x98c84` | `0x92fc0` | **20063 处理器**（probe 成功后 `0x98c68 cf220` → flip → `0x98c98 cfg[628]` 门） |
   | 13 | `0x9933c` | `0x92fc0` | 20063 之后二次表扫（`0x99268` 报告段；`0x99350 mov w22,#1`） |
   | 14–18 | `0x9d438 / 0x9d9c8 / 0x9df08 / 0x9e2b4 / 0x9e554` | `0x92fc0` | `/proc/net/unix`/MAGISK、app_process、PackageManager hook 等 5 个检查（各块前都有 `bl cf220`） |
   | 19 | `0x9f7d4` | `0x92fc0` | **20059 处理器**（`0x9f7b8 cf220` → flip → `0x9f7e8 cfg[628]` 门；`628==0` 落 `0x97910` 但 bit 已翻） |
   | 20 | `0x9f82c` | `0x92fc0` | Shamiko 命中处理器 `0x9f7fc`（`0x9f810 cf220`） |
   | 21 | `0xd375c` | `0xd1100–0xd3a84` | root 路径/属性检查（「MAGISK 4 属性」那段；唯一**不**调 `cf220` 的翻转点，由 `0xd3744` 进入；同时 `0xd1550/0xd2fa8/0xd3458` 写 `state+2048='1'`） |
   **已实证（静态，逐点）**。
11. **bit `0x10` 的测试点共 7 处**（`ldr w,[x,#44]; and w,#0x10; … cbz`，语义「本次 launch 已判过一次 → 跳过后续检查」）：
   `0x87af0`(cbz→`0x894a4`) / `0x93e64`(cbz→`0x94510`) / `0x97928`(cbz→`0x98050`) / **`0x98068`(cbz→`0x988c4`)** / `0x98e30`(cbz→`0x99540`) / `0x9cea8`(cbz→`0x9e734`) / `0xd115c`(cbz→`0xd3774`)。**已实证**。
12. **bit `0x20`（另一标志，非 0x10）**：翻转点 2 处 `0x93e08`（**模拟器命中支路**）、`0xd62f0`（函数 `0xd5b80–0xd640c`）；测试点 1 处 `0x94c60: tbnz w23,#5`。**已实证**。
13. 该对象其它字段（顺带列出，穷举 `GOT 0x193320` 的 42 处引用）：`+4`（读 `0xcdc20`，`==2` 判）、`+44`、`+48`（`0x93cd4` 写 = `d640c` 返回值；读 `0x94c78`）、`+52`（`0x8a83c/0x8a860/0x8a78/0x8a8c` 写 0/1）、`+60`（读 `0x9e750/0x9e85c`）、`+68`（`0xa3ab8` 写 `0x1b7c`）、`0x907b8` 把对象指针存进别处 `+152`、`0x1bce8` 惰性构造。**已实证**。
14. **⇒ ZUXOS 上 bit 0x10 被前置检查置位的闭环缺口（静态修订）**：静态上机制 = 21 个翻转点之一先命中；**每个翻转点都伴随 `cf220(state,1)`（置 Root_Detection），但 20063 的 flip `0x98c84` 在 `cfg+628` 门 `0x98ca0/0x98ca4` 之前、20059 的 flip `0x9f7d4` 在 `0x9f7e8` 之前，且 `0x98068` 取 latch&0x10**。**C1b（原「latch=1 阻断 20063」推断）已否证（静态）**：`0x98078 cbz w23,0x988c4` 的 bit=1 支路 `0x9807c` 只扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`），**只有 `cfg+628≠0` 才报动态 ErrCode 并调 `alarm(14)`**；其所有分支/清理路径都回到 `0x988c4`，不阻断 20063。故若 `cfg+628==0` 成立，任何更早检查判阳都会静默置 latch bit 0x10（`cf220`+flip 已执行，report/alarm 被 `cfg+628==0` 吞掉，无 kill/无新 `.hkr`），随后仍走到 20063（report/alarm 继续被吞）。所以原推断「ZUXOS 实测 `kill_process_lines=0`、无 `.hkr` 新件、app 存活 ⇒ 无前置判阳 ⇒ latch bit 0x10=0」**不成立**：它预设了 `cfg+628≠0`，而 ZUXOS `cfg+628` 未测；且「无 kill」不能区分 `cfg+628==0` vs 未判阳。**结论：ZUXOS latch bit 0x10 未证实（仅当 ZUXOS `cfg+628≠0` 才条件排除；非直接读数）**。cell 侧 `b63_branch`→`b63_enter` 命中已实证 cell 该 bit = 0。ZUXOS 无 kill/存活证据见 `integrity/evidence/zuxos-risk-20261225/limbus-baseline/result.txt`: `seconds=25 kill_process_count=0 alive=yes`；`zuxos-b63-uprobe-20261230/attempt2/raw/logcat-summary.txt`: `kill_process_lines=0 appsealing_lines=11`。

### 0.3 ZUXOS 不报 20063 的差异面排序（全部 未证实，除注明外）

| 排序 | 假设 | 静态/证据支撑 | 反证/弱点 |
|---|---|---|---|
| **H0（新）** | **ZUXOS 那次 launch（12-30 attempt2）主进程 `5828` 根本没跑 AppSealing 初始化**：全窗 8.4 s `logcat` 里 `AppSealing` 头四行（`[JAVA] AppSealingLoader` / `BUILD VERSION` / `ASBA` / `Initiate AppSealing Security`）只出现在 **app_zygote pid 6169**（`AppZygoteInit: Beginning application preload` @05:15:11.279，`nativeloader Load …libcovault-appsec.so … ok` @05:15:11.298，服务进程 6198 于 1 s 后被杀），**主进程 5828 一行 AppSealing 都没有**（对照：cell 主进程 1455 在起进程后 25 ms 就打了 `[JAVA] AppSealingLoader` + `ASBA:0xffc81ea00000`） | 见 `zuxos-b63-uprobe-20261230/raw/zuxos-launch-observation.txt`、`attempt2/raw/logcat-extract.txt`、`attempt2/raw/logcat-summary.txt`（`netlink_lines=0 avc_lines=8`） | **已否证（见 §4）**：h0 窗 main pid 6626 正常初始化 20 s 存活；12-25 基线主进程 `16346` 也正常初始化 ⇒ 12-30 attempt2 是窗口/时序假象 |
| **C1a** | `cfg+628==0`：latch=0、走到 20063、netlink 成功，`0x98ca0/0x98ca4` 吞 report/alarm | `0x98c84` flip 在 `cfg+628` 门之前；20063 块仍 `cf220`+flip 但 `0x98ca4 cbz` 跳过 report/alarm | ZUXOS `cfg+628` 未测；`.sealing_reports` 不可读。**未证实（当前首候选）** |
| **C1b** | （原候选）更早检查静默判阳 → latch bit 0x10=1 → 阻断 20063 | 静态已否证：`0x9807c` 支路只扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`）；所有分支/清理路径回 `0x988c4`，不阻断 20063 | **已否证（静态）**；仅在其内 `cfg+628≠0` 路径可能先报另一动态 ErrCode+`alarm(14)`。C1 收敛为仅 C1a |
| **H1** | netlink 探针在 ZUXOS 被 SELinux（Enforcing, `untrusted_app`）拒 → `0x9f0dc cmn w0,#-1; b.eq 0x98e18` 跳过；cell 宿主内核未开 SELinux → 成功 → 20063 | 静态门控明确（`socket(16,3,0)` 非 −1 才继续；send 必须返回 20）；ZUXOS `getenforce=Enforcing`（`zuxos-identity.txt`）、cell `getenforce=Disabled` | **CIL 源码面强阴性**（有效策略 21 件：`allow netdomain self netlink_route_socket ... nlmsg_read`；内核 nlmsgtab `RTM_GETLINK→nlmsg_read`；无 netlink dontaudit；h0 窗 avc 域实证 `untrusted_app`；无 netlink 类 avc）；**loaded binary policy 已实证 PASS**（后续只读窗补拉 `/odm/etc/selinux/precompiled_sepolicy` 1,372,733 B sha `5027ac06…`，setools 4.6 核对 allow create/write/nlmsg_read、无 dontaudit，见 `limbus-zuxos-readonly-window-20261230.md`）；运行期 `/sys/fs/selinux/policy` 直读仍 root 门（运行期同一性未证实）。52 件/73 B 说法已勘误（`zuxos-cil-h0-20261230/ERRATA-20261230.md`） |
| **H2** | `*0x194024 / *0x194020 <= 29` → 整块跳 | 静态 `.data` 初值 −1、可解码 `.text` 无写点；语义强推断 = Android SDK/API level（`0x19814` 若 `*0x194024>=0` 直接用，否则解析 `/system/build.prop` `ro.build.version.sdk=`；多处版本门；20063 门1/2 用 `<=29`），写入源未定位（未解/未证实） | cell 运行期实测 >29（`b63_g12pass=1`）；精确值未测（`b63_g24/g20` trace 的 0 是 fetchargs 口径坑）；**条件**：两侧运行 cfg 同值未证（APK 3 件与 `.so` sha 已实证同，「同 app」APK 面已证；运行配置仍未知）。**未证实（低）** |
| **H3** | `ENV_CPU_ABI` 含 `x86_64` 豁免 | 门3 静态清楚 | 两侧同为 arm64-v8a（`zuxos-lib.txt: primaryCpuAbi=arm64-v8a`）；cell `b63_cpuabi=1`。**未证实（低）** |
| **H5** | ALL_DEVICE 表命中 | 门5 静态清楚；cell-uprobe-gates 表 dump 139 条/30 唯一名 | **主证据=名字缺失**：无 `TB322FC` / `LENOVO LEGION Y700 GEN4` / `ALL_DEVICE` 条目；表字段判等 已实证：`v12=entry+12` 与 `*0x194034`（CPU ABI 类别，`0x475cc←0x38e98`）判等 `0x98b90`、`v12∈{0,1,2,3,-1}` 不排除（cell 命中值 1 条目多）；`v8=entry+8` 与 `*0x194024` 判等 `0x98b7c`、集合 `{25..35}` 最大 35 < cell SDK 37 / ZUXOS SDK 36 仅辅证（`*0x194024` 语义=SDK 推断/未证实、写入源未定位、精确值未测）；**条件**：两侧运行表配置同值未证（APK 与 `.so` sha 已实证同）；cell `b63_state=1`、`b63_gate628=1`、`b63_v34=1`。**条件排除（前提：两侧运行表配置同值，未证实）** |
| **L** | latch bit `0x10` 被前置检查置位（bit=1 支路不阻断 20063，C1b 已否证静态） | 见 §0.2 第 14 条；21 个翻转点伴随 `cf220`+报告 | 翻转点在 `cfg+628` 门之前、`cfg+628==0` 会吞掉报告/alarm；bit=1 支路所有路径回 `0x988c4`；ZUXOS 零杀、零新件不能推 latch=0，也不能区分 `cfg+628==0` vs 未判阳（保留谨慎，不声称 latch=1 阻断 20063）。**条件排除（前提 ZUXOS `cfg+628≠0`，未证实）** |
| **H4** | `state[2050]=='1'`（模拟器）→ 跳 SELinux 块 + 20063 块 | 见 §0.1（语义已定 = `Emulator_Detection`） | 若为 '1'，`0x93cdc–0x93d18` 会 `alarm(14)` 杀 + 翻 bit `0x20`，但 `0x93ce4` 仅在 `cfg+629≠0` 才走 `alarm(14)`（`0x93cdc` 判的是 `d640c` 返回值 w19，不是直读 2050）；ZUXOS `cfg+629` 未测；TB322FC 非模拟器但 cfg+629 缺失使「无杀」旁证不闭合。**条件排除（前提 ZUXOS `cfg+629≠0`，未证实）** |

> 一句话：**H4/latch/H5 只是条件排除**（前提 ZUXOS `cfg+628/629≠0` 或两侧运行配置/表同值，均未证实；原「无 kill/无新 `.hkr` ⇒ latch=0」闭环缺口见 §0.2 第 14 条）；**H1 = CIL 源码面强阴性 + loaded binary policy 已实证 PASS**（运行期直读仍 root 门）；**H0 已被 h0 窗否证**（见 §4）；**C1b 已否证（静态）**，C1 收敛为仅 **C1a**（未证实）。

### 0.4 下一步（零写/低风险优先，全部 **未部署/未上机**）

1. **ZUXOS 复测 H0（零写，先做）**：拉长窗到 ≥60 s，`logcat -s AppSealing nativeloader AppZygoteInit ActivityManager`，同时记主进程 pid；判据：主进程是否出现 `[JAVA] AppSealingLoader` + `ASBA:`。若出现 → H0 否证，转 H1；若不出现（连续两次）→ 需查 AppSealing 的 `zygotePreloadName`/`ip_service` 是否在 ZUXOS 抢跑了主进程初始化。
2. **ZUXOS 判 H1（零写）**：`cat /sys/fs/selinux/policy`（或 `ls -l` 先看是否可读）落地后，用 `sesearch --allow -s untrusted_app -t netlink_route_socket -c netlink_route_socket`（host 侧对 policy 文件跑 `sesearch`/`checkpolicy`）判定 `{ create read write }` 是否被 `neverallow`/缺失；同时 `logcat -b all | grep -i 'avc.*netlink\|netlink_route_socket'`。也可 `cat /proc/<pid>/net/netlink`（若 shell 可读）观察 5828 是否有 netlink socket 建立。
3. **cell 侧单变量模拟 latch/H4 语义（需批准，改 cell 上的 lib 副本）**：
   - 只改 1 字节把初值 `0xce7b8: mov w1,#0x30`→`#0x31`（使 `state[2048/2050/2053]='1'`）→ 预期 **20059 与 20063 都不报**，但 12-25 式 `alarm(14)`（`0x93cc4→d640c→w19≠0`）会**先杀**（因为核心门由 `d640c` 返回值而非 2050 决定）⇒ 该实验其实验证"模拟器路径会先杀"，反证 H4 在 ZUXOS 不成立。
   - 更直接的 latch 单变量：把 21 个翻转点任一（如 `0x9f7d4`）改成 no-op（`str w1,[x0,#44]` → `nop`），或把 `0x98068 and w23,w23,#0x10` 的掩码改 0x00 → 预期 20063 命中与否不依赖 latch，用来验证 20063 的独立性。
4. **E11-628 / `0x194024/0x194020` 写入点**（host 静态继续）：本轮未追（它们与 `Emulator_Detection` 槽位派发器同族，疑由同一策略装载路径写入）。

---

## 1. 关键反汇编证据

### 1.1 init：`state+2048/2049/2050/2051/2053` 清 '0'（函数 `0xce7a0–0xce800`）

```
ce7a0: sub sp, sp, #0x20
ce7b0: add x20, x0, #0x1, lsl #12        ; x20 = state + 0x1000
ce7b4: strb wzr, [x20, #2605]            ; state+3629 = 0
ce7b8: mov  w1, #0x30                    ; '0'
ce7bc: strb w1, [x0, #2048]              ; Root_Detection        = '0'
ce7c0: strb wzr,[x0, #2049]
ce7c4: strb w1, [x0, #2050]              ; Emulator_Detection    = '0'   <== 门4 初值
ce7c8: strb wzr,[x0, #2051]
ce7cc: strb w1, [x0, #2053]              ; HoudiniSystem         = '0'
```

### 1.2 键→state 槽派发器（`0xcfc84–0xd0674`；镜像 `0xd0674–0xd1064` 同构）

```
cfc84: …(入口: x0=state+0x8f6, x1=key)…
d0398: adrp x6,157000 ; add x6,x6,#0x858        ; "Emulator_Detection"
d03ac: adrp x4,157000 ; add x4,x4,#0x848        ; "Root_Detection"
d03d0: adrp x6,157000 ; add x6,x6,#0x888        ; "EMULATOR_VERSION"
cff24: add x0, x0, #0x800   → state+2048   (Root_Detection)
cff50: add x0, x0, #0x802   → state+2050   (Emulator_Detection)   <== 门4
cff7c: add x0, x0, #0xb07   → state+0xb07  (Emulator_ProductName)
cfff4: add x0, x0, #0x805   → state+2053   (HoudiniSystem)
```
（镜像：`d0914 → #0x800`、`d0940 → #0x802`、`d096c → #0xb07`、`d09e4 → #0x805`，对应键串同上 `0x157848/0x157858/0x157870/0x1578b8`。**已实证**。）

### 1.3 6 个写 '1' 站点（函数 `0xd640c–0xd920c`，调用者 `0x93cc4`）

```
; 调用点（在 0x92fc0 内）
93cb4: adrp x0,193000 ; ldr x0,[x0,#3000] ; ldr x0,[x0] ; add x0,x0,#0x8f6   ; state
93cc4: bl  d640c                              ; x1 = *(sp+0x210) = AppSealing 策略 cfg 对象
93cc8: mov w19,w0
93ccc: adrp x1,193000 ; ldr x1,[x1,#800]      ; latch 0x1b1be8
93cd4: str w0,[x1,#48]                        ; latch+48 = d640c 返回值
93cd8: bl  d9328
93cdc: cbz w19, 93e1c                         ; 0 => 未命中
93ce0: ldr x0,[x0,#8]  ; 93ce4: ldrb w0,[x0,#629] ; 93ce8: cbz w0,93e1c
93cec..93d18: GOT(0x193000+3784 / +1240) 间接调用 w0=0xe(14), x1=0   ; = alarm/kill 同槽（与 98d14 / d7bf8 同）
93df0..93e18: lock; ldr w1,[latch+44]; eor w1,w1,#0x20; str w1,[latch+44]; unlock
```

```
; 站点 1（+12 表）：匹配判据 = 5 个 id 字符串全等
d6ad4: ldr x1,[x25,#56]       ; array
d6ad8: ldr w0,[x25,#12]       ; count
d6b18: loop: 5× (bl da8e0/bl d934c → id 转串)，字段偏移 0/16/4/8/12
d6ccc: ldr w20,[x27,#12]
d6cd0: mov w0,#0x31
d6cd4: strb w0,[x24,#2050]    ; <== '1'
d6cd8: add x19,x24,#0xb07 ; 168d0(strcpy) ← 命中名
d6ce8: add x0,x24,#0xb87  ; 168d0 ← 第二次名
d6cfc: add x2,x24,#0x802  ; ce800(state,"Emulator_Detection"(0x157858), state+0x802)
d6d10: ce800(state,"Emulator_ProductName"(0x157870), x19)
d6d14: str w20,[sp,#1132]    ; 返回值 = entry[+12]

; 站点 2（+0 表，array +32）：查表结果 != -1
d6ebc: cmn w0,#0x1 ; b.eq d6f1c          ; == -1 → 跳过
d6ec8: mov w0,#0x31 ; d6ecc: strb w0,[x24,#2050]

; 站点 3（+4 表，array +40）：查表结果 == -1
d70ac: cmn w0,#0x1 ; b.ne d710c          ; != -1 → 跳过
d70b8: mov w0,#0x31 ; d70bc: strb w0,[x24,#2050]

; 站点 4（+16 表，array +64）：串相等
d739c: ldr w20,[x28,#12] ; d73a0: mov w0,#0x31 ; d73a4: strb w0,[x24,#2050]

; 站点 5（+20 表，array +72）：串相等
d76dc: ldr w20,[x28,#24] ; d76e0: mov w0,#0x31 ; d76e4: strb w0,[x24,#2050]

; 站点 6（+24 表，array +80）：串相等
d7a18: ldr w20,[x28,#24] ; d7a1c: mov w0,#0x31 ; d7a20: strb w0,[x24,#2050]

; 命中后统一收尾（6 处同形）
d6d3c/d6e.../d7a7c: ldr w0,[sp,#1132] ; cbz w0,<下一表>
   → add x0,x24,#0x804 ; mov w1,#0x31 ; stlrb w1,[x0]   ; state+2052='1'
   → b d7cd8                                             ; 收尾
```

### 1.4 latch bit 0x10 翻转/测试（节选，全 21 处见 §0.2 表）

```
; 翻转惯用形（例：20059 处理器 0x9f7a4 段）
9f7a4: adrp x0,193000 ; ldr x0,[x0,#3000] ; ldr x0,[x0] ; add x0,x0,#0x8f6 ; mov w1,#1
9f7b8: bl  cf220                         ; state+0x800 = '1'  (Root_Detection)
9f7bc: adrp x24,193000 ; ldr x24,[x24,#3048]   ; mutex 0x1b2e98
9f7c8: bl  16e20                          ; lock
9f7cc: adrp x0,193000 ; ldr x0,[x0,#800]       ; latch 0x1b1be8
9f7d4: ldr w1,[x0,#44] ; eor w1,w1,#0x10 ; str w1,[x0,#44]
9f7e4: bl  16d90                          ; unlock
9f7e8: bl  d9328 ; ldr x0,[x0,#8] ; ldrb w0,[x0,#628] ; cbz w0, 0x97910   ; cfg+628 门
9f7f8: b   0x97744                        ; 报 20059（x0="%d / %ld"）

; 20063 处理器
98c54..98c94: 同形（cf220@98c68 → flip@98c84 → 98c98 cfg[628] → 98cec.. 报 20063@98d04）

; 测试（门）
97910 段：97920 ldr x0,[latch] ; 97928 ldr w23,[x0,#44] ; and w23,w23,#0x10 ; 97938 cbz w23, 0x98050
98050 段：98060 ldr x0,[latch] ; 98068 ldr w23,[x0,#44] ; and w23,w23,#0x10 ; 98078 cbz w23, 0x988c4   <== 门
98e18 段：98e28 ldr x0,[latch] ; 98e30 ldr w23,[x0,#44] ; and w23,w23,#0x10 ; 98e40 cbz w23, 0x99540
```

### 1.5 复跑（host-only）

```sh
cd /home/xuqianhui/y700-elden
B=integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so
sha256sum $B                      # ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
aarch64-linux-gnu-objdump -d --no-show-raw-insn $B > /tmp/cov3/dis.txt
sed 's/<[^>]*>//g' /tmp/cov3/dis.txt > /tmp/cov3/c.txt
grep -nE "#(2050|2048)\]" /tmp/cov3/c.txt          # 7 写点（ce7c4 + 6 处 d6cd4..d7a20）+ 读点
grep -nE "#800\]" /tmp/cov3/c.txt | head           # GOT 0x193320 (latch) 的 42 处引用
grep -nE "#44\]" /tmp/cov3/c.txt                   # latch+44 的 21 处 eor flip + 7 处测试 + 2 处 0x20
grep -nE "bl\s+(cfc84|d0674)\b" /tmp/cov3/c.txt    # 键→槽派发器调用者
grep -nE "0x157858|0x157870|0x1578b8" /tmp/cov3/c.txt   # Emulator_Detection / Emulator_ProductName / HoudiniSystem
readelf -rW $B | grep -E "193320|193158|193da0"    # 193320 → 1b1be8 (latch)
```

---

## 2. 证据指针（只读既有）

| 用途 | 路径 |
|---|---|
| cell 20063 逐门 uprobe（14/14 全过，含 `b63_state=1`、`b63_branch→b63_enter`） | `integrity/reports/limbus-droidloom-e8f-uprobe-20261230.md`、`integrity/evidence/droidloom-e8f-uprobe-20261230/device-results/capture/trace-raw.txt` |
| cell 主进程 AppSealing 初始化 + 20063 杀（1455） | `integrity/evidence/droidloom-e8f-uprobe-20261230/device-results/capture/logcat/logcat-dump.txt:34-44` |
| ZUXOS 12-30 attempt2（主进程 5828 零 AppSealing 行；app_zygote 6169 加载 lib） | `integrity/evidence/zuxos-b63-uprobe-20261230/raw/zuxos-launch-observation.txt`、`attempt2/raw/{logcat-extract.txt,logcat-summary.txt,logcat-dump.txt}`、`raw/zuxos-diag.txt`（lib sha 对齐 `ddc0a18a…`） |
| ZUXOS 12-25 基线（主进程 16346 **有** AppSealing 初始化，25 s 存活零杀） | `integrity/evidence/zuxos-risk-20261225/limbus-baseline/{logcat-appsealing.txt,result.txt,ps.txt}` |
| ZUXOS ID/强制态/指纹 | `integrity/evidence/zuxos-b63-uprobe-20261230/attempt2/raw/zuxos-identity.txt`（`getenforce=Enforcing`, `selinux_enforce=1`, `su` 不存在, `adb root` 拒） |

## 3. 未证实 / 风险清单

1. `0xce7a0`（init）的调用者未定位（无直接 `bl`/指针引用，疑 GOT-异或间接调用）。
2. 6 张模拟器特征表的**具体表内容/语义来源**（是 APK 内置 assets 还是服务端下发策略）未定位——只知道字段偏移与匹配判据；`0xd640c` 内 `cfg+629` 字节、`w19` 返回值（`entry[+12]`/`[+24]`）的语义未证实。
3. 「`state[2050]=='1'` ⇒ `alarm(14)` 杀」是静态控制流推断（`0x93cdc` 判的是 `d640c` 的返回值，不是直接读 2050）；两者在 6 条路径上同时发生，未做运行期实验。
4. **H0（ZUXOS 12-30 主进程未初始化 AppSealing）**：证据来自单次 8.4 s 窗；12-25 基线显示 ZUXOS 主进程**通常**会初始化 ⇒ 可能是窗口/时序假象；**已否证**（见 §4 h0 窗 main pid 6626 正常初始化且存活 20 s）。
5. H1（netlink 被 SELinux 拒）：CIL 源码面强阴性（有效策略 21 件，见 §4 与 `zuxos-cil-h0-20261230/ERRATA-20261230.md`）；loaded binary policy `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B）后续已补拉核对：**已实证 PASS**（setools 4.6 含 `allow untrusted_app untrusted_app:netlink_route_socket { create write nlmsg_read … }`、无 dontaudit，见 `limbus-zuxos-readonly-window-20261230.md`）；运行期 `/sys/fs/selinux/policy` 直读仍 root 门，运行期同一性未证实。
6. ZUXOS 侧 latch bit 0x10 / `state[2050]` / `cfg+628/629` / `*0x194024` 均**无直接读数**（无 root、tracefs 只读、uprobe 不可用）；H4/latch/H5 的排除均为条件性（前提 `cfg+628/629≠0` 或两侧运行配置/表同值，均未证实）；「同 app」APK 面已证（cell↔ZUXOS APK 3 件 sha 全部 same，见 `cell-readonly-compare-20261230.md`），运行配置（`cfg+628/629`、`cfg+176` 表）双侧同一性仍**未证实**。
7. 21 个翻转点里 `0x94384`（`0x92fc0` 内表扫）与 `0xd375c`（`0xd1100` root 路径）的具体判据未逐条解出（只定了所属函数/检查）。
8. 本轮（静态子代理） **未上机 / 未部署 / 未 commit**；无新设备证据。

## 4. 后续实测更新（2026-12-30 晚，以此为准；详见 `integrity/reports/limbus-droidloom-20063-zuxos-diff-20261230.md`）

- **H0 已否证**：`zuxos-cil-h0` 窗口 ZUXOS main pid 6626 正常打印 `AppSealingLoader/ASBA/Initiate` 并载入同 sha `libcovault`，20 s 存活零 Kill；同窗 app_zygote pid 6712 亦加载并 `Initiate AppSealing`（preload 路径 state/latch 继承风险，cell 无此形状，**未证实**；state/latch 进程私有 `.bss`/`.data` 已实证不跨进程共享）。
- **H1 结论 = CIL 源码面强阴性 + loaded binary policy 已实证 PASS**：`integrity/evidence/zuxos-cil-h0-20261230/raw/policy/` 52 个文件 = 26 内容 + 26 空 `.err`，其中 5 个内容文件实为 `adb exec-out cat` 对不存在路径输出的错误文本（非指针占位内容），有效策略 21 件（勘误见 `zuxos-cil-h0-20261230/ERRATA-20261230.md`）；已复核 `allow netdomain self netlink_route_socket ... nlmsg_read`、内核 nlmsgtab `RTM_GETLINK=0x12 → nlmsg_read`、无 netlink dontaudit、app 域由 h0 窗 avc 实证 `untrusted_app`；后续只读窗补拉 `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B sha `5027ac06…`）setools 4.6 核对：`allow untrusted_app untrusted_app:netlink_route_socket { append connect create getattr getopt lock nlmsg_read read setattr setopt shutdown write }`、无 dontaudit ⇒ **loaded 文件面 PASS 已实证**（`limbus-zuxos-readonly-window-20261230.md`）；运行期 `/sys/fs/selinux/policy` 直读仍受 root 门（运行期同一性未证实）。
- **H5（ALL_DEVICE 表）条件排除**：**主证据 = 名字缺失**——`cell-uprobe-gates` E8-F 臂逐项 dump 表 139 条 / 30 个唯一名，无 `TB322FC` / `LENOVO LEGION Y700 GEN4` / `ALL_DEVICE` 条目（cell `x20` 实测 model=`LENOVO LEGION Y700 GEN4`）；**字段判等 已实证**：`entry+12`(v12) 与 `*0x194034`（CPU ABI 类别：写入点 `0x475cc←0x38e98`，∈{1,2,3}=1 非 x86/arm64、2 x86、3 x86_64；cell `b63_v34=1` 走 `0x94fe4` 非 x86 路径）判等 `0x98b90`，v12 集合 `{0,1,2,3,-1}` **不排除**（cell 命中值 1 的条目很多）；`entry+8`(v8) 与 `*0x194024` 判等 `0x98b7c`，v8 集合 `{25..35}` 最大 35 < cell SDK 37 / ZUXOS SDK 36 仅辅证（`*0x194024/*0x194020` 初值 −1、可解码 `.text` 无写点、语义强推断=SDK/API level：`0x19814` 若 `*0x194024>=0` 直接用否则解析 `/system/build.prop ro.build.version.sdk=`，多处版本门，20063 门1/2 用 `<=29`；写入源**未定位/未解/未证实**，cell 精确值未测，`b63_g24/g20` fetchargs 坑）。**静态限制**：可解码 `.text` 有 **15,177 个不可解码 4 字节字**（5,946 片段；`JNI_OnLoad` 0x90f18 内 203/1399）+ 多处 `mprotect@plt` ⇒「无写点」只成立于可解码 `.text`；`d9328→ctx=0x1e79c8`、`cfg=[ctx+8]`、`ctx` 由 init_array `0xdb9ec→0xd9288` 清零、`cfg+640/641/642` 只有读（已实证）；cfg 来源、`cfg+628/629` 写点、`*0x194020/24` 写入源均未证实/未解。**条件**：两侧运行表配置同值未证（APK 3 件与 `.so` sha 已实证同），故为**条件排除（前提两侧运行表配置同值，未证实）**。
- **H4 / latch 改条件排除（前提 ZUXOS `cfg+628/629≠0`，未证实）**：20063 latch bit 0x10 翻转 `0x98c84` 在 `cfg+628` 门 `0x98ca0/0x98ca4` 之前；20059 翻转 `0x9f7d4` 在 `0x9f7e8` 之前；`0x98068` 取 latch&0x10。**C1b（原「latch=1 阻断 20063」推断）已否证（静态）**：`0x98078 cbz w23,0x988c4` 的 bit=1 支路 `0x9807c` 只扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`），**只有 `cfg+628≠0` 才报动态 ErrCode 并调 `alarm(14)`**；其所有分支/清理路径都回到 `0x988c4`，**不阻断 20063**。若 `cfg+628==0`，更早检查判阳会静默置 latch bit 0x10（无报告/alarm）并仍走到 20063 ⇒ 「无 kill/无新 `.hkr` ⇒ latch=0」不成立，也不能区分 `cfg+628==0` vs 未判阳（见 §0.2 第 14 条）。H4 的 alarm 路径 `0x93ce4` 仅在 `cfg+629≠0` 才 `alarm(14)`，ZUXOS `cfg+629` 未测。
- **H3** 两侧 ABI 同 `arm64-v8a`；**H2** cell `b63_g12pass=1`（`*0x194024` 精确值未测，语义=SDK 推断/未证实；两侧运行 cfg 同值未证）；**C3** [离线对照](limbus-appsealing-config-source-20261230.md)：cell / ZUXOS 默认 arm64 app 规则 67 / 69 条，均允许 `nr=198`，实装 BPF 与实际调用未证实。
- **当前唯一 C1 候选 = C1a（latch=0、走到 20063、netlink 成功、`cfg+628==0` 吞 report/alarm）**（**未证实**）；C1b **已否证（静态）**；C2 更早配置门未证实。前提：**「同 app」APK 面已证（运行配置仍未知）**——cell↔ZUXOS APK 3 件 sha 全部 same（`cell-readonly-compare-20261230.md`），`libcovault-appsec.so` 同 sha；运行期 AppSealing 配置态（`cfg+628/629`、`cfg+176` 表）双侧同一性**未证实**。base.apk 有 21 个 AppSealing 资产，base + arm64 split 中未见运行表的 30 个型号名；未定位生效配置来源。**ZUXOS 不报 20063 的机制仍 未解**。
- **静态收口引用**：`integrity/drafts/libcovault-appsec-20063-static-followup-20261230.md` + `integrity/scripts/libcovault-static-followup.py`；后续只读窗 `limbus-zuxos-readonly-window-20261230.md`、`cell-readonly-compare-20261230.md`。
- 下一单变量方案：**E12-netlink-gate**（在 E8-F v3 臂上只换 interposer，拦截目标 app `socket(AF_NETLINK,SOCK_RAW,0)`/`send(20B nlmsghdr type=0x12 flags=0x301)`；三判据 `.hkr Root_Detection=0 ∧ kill_process_lines=0 ∧ alive_at_60s=1`；回滚 interposer + 同臂阴性对照 + 原 pair 20059 对照；**未上机/未部署**），详见新报告 §4。
