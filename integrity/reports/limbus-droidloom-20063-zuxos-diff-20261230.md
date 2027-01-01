# Limbus droidloom：20063 门控静态接手 + ZUXOS 差异面实测（SELinux CIL / H0 / ALL_DEVICE 表 / 下一单变量方案）— 2026-12-30

- 任务：继续 Limbus/droidloom AppSealing 20059→20063 反作弊线：接手 20063 门控静态结论（`libcovault-appsec-20063-gates-20261230.md`），验证 ZUXOS（a 槽）为何不报 20063，并推进下一单变量方案（**未上机/未部署**）。
- 设备：TB322FC/elden，Linux `_b`（`device-ctl who` 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；ZUXOS adb `HA2EXB0E`；cell adb 经平板 `adb -s 10.177.0.2:5555`；不碰 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`。
- 边界（全部遵守）：所有设备动作持 `device/scripts/device-lock.sh`；零常驻改动（E8-F v3 pair 已部署→已回滚为原 pair，原 pair sha 读回一致）；不写删 `.sealing_reports`（只读哈希与只读拷贝，新增/移除件均为 App 自建/自删）；不写 GPT/分区/boot/固件；不改 `cell.json`；ZUXOS 三次窗口均零写（只读 CIL/属性 + 一次 launch 观测）；不 commit/push/stage。
- 证据根：
  - `integrity/evidence/zuxos-policy-20261230/`（ZUXOS 只读 policy 尝试：shell `cat /sys/fs/selinux/policy` Permission denied）
  - `integrity/evidence/zuxos-cil-h0-20261230/`（ZUXOS SELinux CIL 原文拉取 + H0 复测 launch，`raw/policy/`）
  - `integrity/evidence/zuxos-diff-surface-20261230/host-cell-props.txt`（host/cell 属性只读）
  - `integrity/evidence/cell-uprobe-gates-20261230/`（E8-F v3 + 19 点 uprobe，含 `ALL_DEVICE` 表逐项 dump；deploy→capture→rollback→cleanup→teardown 全证据）

---

## 0. 结论（数字先行）

> **后续复核（§8）**：2/2 份系统库的 arm64 app 规则均允许 `socket(16,3,0)`。3/3 件 APK 两侧哈希相同；其中 2 件的 275 个成员未命中运行表的 30 个型号名。静态包差异不能解释现象；运行配置和 20063 差异成因仍未解。

1. **20063 前两个非探针门静态结论已接手并落盘**：`integrity/drafts/libcovault-appsec-20063-gates-20261230.md`（新会话落盘副本；与子代理产物同内容）。要点：
   - `state[0x8f6+2050]` = 配置键 **`Emulator_Detection`**；`.text` 只有 6 处写 `'1'`（`0xce7b8` 初始化 `'0'`；`0xd6cd4/0xd6ecc/0xd70bc/0xd73a4/0xd76e4/0xd7a20`，全在模拟器检测器 `0xd640c–0xd920c`）；命中会先触发 `0x93cc4→alarm(14)`（若 `cfg+629≠0`）并翻 latch bit `0x20`。
   - latch `[*(0x193320)+44] & 0x10`：对象 `0x1b1be8`；**无清零路径**；翻转点 21 处，全部伴随 `cf220(state,1)`（置 `Root_Detection='1'`）与报告块。
2. **H0（ZUXOS 上次 launch 主进程未初始化 AppSealing）已否证**（`zuxos-cil-h0` 窗口）：main pid **6626** 打印了 `[JAVA] AppSealingLoader` / `BUILD VERSION 2.35.1.0` / `ASBA:0x7369201000` / `Initiate AppSealing Security : ARM64`，`nativeloader` 载入 `libcovault-appsec.so`（sha 与预期一致）；20 s 窗 `kill_process_lines=0`、`limbus_died_lines=0`、进程仍存活。⇒ 12-30 attempt2 主进程 5828 无 AppSealing 行是**窗口/时序假象**，不是 ZUXOS 稳定性质。
3. **H1（ZUXOS Enforcing SELinux 拦 netlink 探针）：CIL 源码面强阴性，loaded binary policy 后续已实证 PASS（见 §8；本条为当轮记录）**（`zuxos-cil-h0/raw/policy/`，勘误见 `integrity/evidence/zuxos-cil-h0-20261230/ERRATA-20261230.md`）：
   - 拉取目录 `raw/policy/` 共 52 个文件 = 26 个内容文件 + 26 个空 `.err`；其中 5 个内容文件（`system__etc__selinux__precompiled_sepolicy`、`vendor__etc__selinux__precompiled_sepolicy`、`odm__etc__selinux__odm_sepolicy.cil`、`system__etc__selinux__plat_sepolicy_vers.txt`、`vendor__etc__selinux__vendor_sepolicy_vers.txt`）实为 `adb exec-out cat` 对不存在路径输出的 `cat: ... No such file or directory` 错误文本（非指针占位内容）；有效策略文件 **21 个**（`plat_sepolicy.cil` 2,339,518 B、`vendor_sepolicy.cil` 1,179,843 B、`plat_pub_versioned.cil`、`product`/`system_ext` 与 mapping 等）；真正编译策略 `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B，见 `raw/policy-ls.txt`）PULL_LIST 没拉它。
   - 已复核有效 CIL 源码：`untrusted_app` ∈ `netdomain`（`plat_sepolicy.cil:818`）；
   - `allow netdomain self (netlink_route_socket (read write create getattr setattr lock append connect getopt setopt shutdown nlmsg_read))`（`plat_sepolicy.cil:23554`）；
   - 探针 `nlmsg_type=0x12`（18=**RTM_GETLINK**）在 kernel `security/selinux/nlmsgtab.c:31` 映射为 **`nlmsg_read`**（已包含在允许集）；
   - 无 netlink 相关 `dontaudit`；无 `netlink_xperm` policycap（无 `allowxperm` 约束）；app 域由 27 条 avc 实证 `untrusted_app`（见 §2）。
   - ⇒ **H1 结论 = CIL 源码面强阴性（`socket(AF_NETLINK,SOCK_RAW,0)` + `send(RTM_GETLINK)` 在 CIL 许可集内；运行期因 ZUXOS 无 root 不能 uprobe，未直接实测）+ loaded binary policy 已实证 PASS（后续窗口补拉 `/odm/etc/selinux/precompiled_sepolicy` 1,372,733 B、sha `5027ac06…`，setools 4.6 核对 `allow untrusted_app untrusted_app:netlink_route_socket { create write nlmsg_read … }`、无 dontaudit，与 CIL 源码面一致，见 §8；运行期 `/sys/fs/selinux/policy` 直读仍受 root 门，运行期同一性未证实）**。
4. **H5（ALL_DEVICE 表命中）主证据 = 名字缺失（cell 侧强阴性；ZUXOS 侧条件排除）**：`cell-uprobe-gates` 在 E8-F 臂运行期逐项 dump 表内容（`b63_entry` trace **139 条 / 30 个唯一名**）：
   - **主证据**：字符串集合为已知移动设备型号（`SM-P610`、`YT-X703F`、`LENOVO YT-X705F`、`Chromecast` 等），**不含** `TB322FC`、`LENOVO LEGION Y700 GEN4`，也没有名为 `ALL_DEVICE` 的条目；cell 侧参与比对的 `x20` 实测字符串 = **`"LENOVO LEGION Y700 GEN4"`**（AppSealing 内为全大写；Android `ro.product.model=Lenovo Legion Y700 Gen4`）。
   - 表字段判等（静态**已实证**）：`entry[+8]`（`v8`）与 `*0x194024` 判等（`0x98b7c`）；`entry[+12]`（`v12`）与 `*0x194034` 判等（`0x98b90`）。
   - `*0x194034` 语义 = **CPU ABI 类别**（写入点 `0x475cc←0x38e98` 返回值，**已实证**；值 ∈ {1,2,3}：1=非 x86/arm64、2=x86、3=x86_64）；cell `b63_v34=1` ⇒ 走 `0x94fe4` 非 x86 路径。`v12` 集合 **{0,1,2,3,-1}** 对应 ABI 类别；cell 命中值 1 的条目很多 ⇒ `v12` **不排除**，H5 主证据仍是名字缺失。
   - 辅证（非主证）：`entry[+8]`（`v8`）取值集合 **{25,26,28,29,30,31,32,33,34,35}**，最大 35，cell `ro.build.version.sdk=37` / ZUXOS `36`；`*0x194024/*0x194020`：`.data` 初值 −1，可解码 `.text` 无写点；语义强推断 = Android SDK/API level（`0x19814` 若 `*0x194024>=0` 直接用，否则解析 `/system/build.prop` `ro.build.version.sdk=`；多处版本门；20063 门1/2 用 `<=29`），但写入源**未定位（未解/未证实）**；cell 运行期只知 >29（`b63_g12pass=1`），精确值**未测**（`b63_g24/g20` trace 的 0 是 fetchargs 口径坑）⇒ `v8`=SDK 仍是**推断/未证实**，辅证仅作参考。
   - **静态限制（已实证计数）**：该 `.so` 可解码 `.text` 内有 **15,177 个不可解码 4 字节字**（5,946 片段；`JNI_OnLoad` `0x90f18` 内 203/1399）+ 多处 `mprotect@plt`；所以「无写入点」只成立于可解码 `.text`——`cfg` 对象来源、`cfg+628/629` 写点、`*0x194020/*0x194024` 写入源、app_zygote preload 是否跑检测/写 state 均为 **未证实/未解**，不能写成不存在。已实证：`d9328→ctx=0x1e79c8`、`cfg=[ctx+8]`、`ctx` 由 init_array `0xdb9ec→0xd9288` 清零、`cfg+640/641/642` 只有读；app_zygote 的 state/latch 是进程私有 `.bss`/`.data`（已实证，不跨进程共享）。详见 `integrity/drafts/libcovault-appsec-20063-static-followup-20261230.md` 与 `integrity/scripts/libcovault-static-followup.py`。
   - 前提：**「同 app」APK 面已证（运行配置仍未知）**——cell↔ZUXOS APK 3 件 sha 全部 same（见 §8）；`libcovault-appsec.so` 同 sha；但 AppSealing 运行期配置态（`cfg+628/629`、`cfg+176` 表）双侧同一性**未证实**（C1 本身即假设配置不同）。若两侧运行配置/表不同值，H5 未排除；H2 的 cfg 同值同一前提。
5. **H4（state[2050]='1' 模拟器）与 latch bit 0x10 改为「条件排除（前提 ZUXOS cfg+628/629≠0，未证实）」**：
   - latch 闭环缺口（地址经 `libcovault-appsec.so` sha `ddc0a18a…` 反汇编复核）：20063 latch bit 0x10 翻转 `0x98c84` 在 `cfg+628` 门 `0x98ca0/0x98ca4` **之前**；20059 翻转 `0x9f7d4` 在 `0x9f7e8` 之前；`0x98068` 取 latch&0x10。
   - **C1b（原「latch=1 阻断 20063」推断）已否证（静态）**：`0x98078 cbz w23,0x988c4` 的 bit=1 支路 `0x9807c` 只是扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`），**只有 `cfg+628≠0` 才报动态 ErrCode 并调 `alarm(14)`**；其所有分支/清理路径都回到 `0x988c4`，**不阻断 20063**（仅在其内 `cfg+628≠0` 路径可能先报另一动态 ErrCode+`alarm(14)`）。
   - 所以若 C1a（`cfg+628==0`）成立，任何更早检查判阳都会静默置 latch bit 0x10（`cf220`+flip 已执行，report/alarm 被 `cfg+628==0` 吞掉），随后仍走到 20063（report/alarm 继续被吞）。故「ZUXOS 无 kill/无新 `.hkr` ⇒ 无前置判阳 ⇒ latch=0 ⇒ 排除」**不成立**（它假定 `cfg+628≠0`，正是未测的）；「无 kill」不能区分 `cfg+628==0` vs 未判阳。
   - C1 已收敛为**仅 C1a**（latch=0、走到 20063、netlink 成功、`cfg+628==0` 吞 report/alarm）；**未证实**。
   - H4 排除依赖 alarm 路径 `cfg+629≠0`（`0x93ce4 ldrb cfg+629`，仅 `cfg+629≠0` 才走 `alarm(14)`），ZUXOS `cfg+629` 同样**未测**。
   - cell 侧 `b63_state=1`（`state[2050]!='1'`）、`b63_emit=1`、`kill_20063=1`、`dead_ms=3628`（本窗再次复现 20063）；ZUXOS 无 Kill（`.sealing_reports` 不可读，未核）。
6. **cell↔ZUXOS 环境面实测差异（只读属性）**：
   | 量 | cell（Linux `_b` 容器） | ZUXOS（a 槽） |
   |---|---|---|
   | `ro.product.model` | `Lenovo Legion Y700 Gen4`（AppSealing 内 `LENOVO LEGION Y700 GEN4`） | `TB322FC` |
   | `ro.product.manufacturer` | `Lenovo` | `LENOVO` |
   | `ro.build.version.sdk` | **37** | **36** |
   | `ro.build.version.release` | 17 | 16 |
   | `ro.product.cpu.abi` / `abilist` | `arm64-v8a` / `arm64-v8a` | `arm64-v8a` / `arm64-v8a` |
   | `ro.build.fingerprint` | `Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys` | `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` |
   - 未证实/环境差异补充：h0 窗 **app_zygote pid 6712 也加载并 `Initiate AppSealing`**（`BUILD VERSION 2.35.1.0` / `ASBA:0x72d6c02000` / `Initiate AppSealing Security : ARM64`）；若 preload 路径运行检查/写 state/latch，会被子进程继承，cell 无此形状；**未证实**。
7. **`cell-uprobe-gates` 抓取口径坑（已证实）**：`b63_g24 v24=0` / `b63_g20 v20=0` 是 **fetchargs 口径坑，不是实测值**——探针点在 `0x988d0`/`0x988e4`，此时 `ldr w0,[x0]` 已执行并把 `x0` 高 32 位清零（AArch64 写 `w0` 清零 `x0` 高位），`+0(%x0)` 实际读低地址失败 ⇒ 0；**gate 实际通过由 `b63_g12pass=1`（0x988ec 命中）证明**。`b63_v34` 在 `0x94fa0` 测得 `*0x194034 = 1`（此时 `x0` 仍是有效指针）。
   - `*0x194034` 语义 = **CPU ABI 类别**：写入点 `0x475cc←0x38e98` 返回值（**已实证**），值 ∈ {1,2,3}：1=非 x86/arm64、2=x86、3=x86_64；cell `b63_v34=1` ⇒ 走 `0x94fe4` 非 x86 路径（跳过 `0x94fb0` 的 x86/x86_64 等待循环）。
   - `*0x194024/*0x194020`：`.data` 初值 −1；可解码 `.text` 无写点；语义强推断 = Android SDK/API level（`0x19814` 若 `*0x194024>=0` 直接用，否则解析 `/system/build.prop` `ro.build.version.sdk=`；多处版本门；20063 门1/2 用 `<=29`），但写入源**未定位（未解/未证实）**；cell 运行期只知 >29（`b63_g12pass=1`），精确值未测（`b63_g24/g20` 是 fetchargs 口径坑）。
   - 静态限制（已实证计数）：可解码 `.text` 有 **15,177 个不可解码 4 字节字**（5,946 片段；`JNI_OnLoad` `0x90f18` 内 203/1399）+ 多处 `mprotect@plt`；「无写入点」只成立于可解码 `.text`。已实证：`d9328→ctx=0x1e79c8`、`cfg=[ctx+8]`、`ctx` 由 init_array `0xdb9ec→0xd9288` 清零、`cfg+640/641/642` 只有读；`cfg` 对象来源、`cfg+628/629` 写点、`*0x194020/24` 写入源、app_zygote preload 是否跑检测/写 state 均未证实/未解；app_zygote 的 state/latch 是进程私有 `.bss`/`.data`（已实证，不跨进程共享）。引用 B 草稿与脚本（见 §8）。
8. **ZUXOS 不报 20063 的机制仍「未解」**：H0 已否证；H1 = CIL 源码面强阴性 + loaded binary policy 已实证 PASS（`/odm` precompiled 核对，见 §8；运行期直读仍 root 门）；H3（ENV_CPU_ABI）两侧 ABI 同为 arm64-v8a（低）；H2 门 `>29` 两侧 SDK 36/37 都应通过（cell 已实测 `b63_g12pass=1`；同 app APK 面已证但运行配置仍未知）；H4/H5/latch 仅为**条件排除**（前提 ZUXOS `cfg+628/629≠0` 或两侧配置/表同值，均未证实）。剩余主要候选：
   - **C1a：latch=0、走到 20063、netlink 成功、`cfg+628==0` 吞 report/alarm**：20063 块仍会走 `cf220` 但 `0x98ca0/0x98ca4` 跳过 report/alarm，app 不杀（且 `.sealing_reports` 在 ZUXOS 不可读，无法直接核验）。**未证实**。
   - **C1b（原候选：更早检查静默判阳 → latch bit 0x10=1 → 阻断 20063）：已否证（静态）**——bit=1 支路 `0x9807c` 扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`），所有分支/清理路径都回到 `0x988c4`，**不阻断 20063**；仅在其内 `cfg+628≠0` 路径可能先报另一动态 ErrCode+`alarm(14)`。C1 已收敛为仅 C1a。
   - **C2：ZUXOS 侧更早的配置门/状态差异**（如 `cfg+640/641/642` 等）使检查链走向不同；**未证实**。
   - **C3：默认 app seccomp 拒绝 arm64 socket** 与静态证据不符。cell / ZUXOS 的规则不同，但 `nr=198` 均 ALLOW、无参数过滤；实装 BPF 及调用结果未证实（§8）。
   - 前提缺口：**「同 app」APK 面已证（运行配置仍未知）**——cell↔ZUXOS APK 3 件 sha 全部 same（见 §8），`libcovault-appsec.so` 同 sha（`ddc0a18a…`）；但 AppSealing 运行期配置态（`cfg+628/629`、`cfg+176` 表）双侧同一性**未证实**；C1 本身即假设配置不同。
   - ZUXOS 已读 app status 中的 seccomp 模式和计数，未取得运行期过滤器字节、SELinux 实装策略或有效配置；现有 shell 权限不足（§6）。

---

## 1. cell-uprobe-gates 窗口（E8-F 臂 + 19 点 uprobe）

- 时间：2026-12-30 09:51:46–09:52:26 UTC；持锁 pid 218946；deploy E8-F v3 READY（`c0d79c58…926c24` / `d3178ca3…681f6`）→ capture → rollback READY（恢复原 pair `9ea1173c…efbc` / `e11034dd…3c3`）→ cell 读回 `ROLLBACK_CLEAN`。
- 探针（19 个）全部注册成功：原有 14 个 + `b63_g24`（0x988d0, `v24=+0(%x0):s32`）+ `b63_g20`（0x988e4, `v20=+0(%x0):s32`）+ `b63_tbl`（0x98a58, `x26=%x26 begin=+96(%x26):x64 end=+104(%x26):x64`）+ `b63_entry`（0x98ac4, `name=+0(%x0):string v8=%x7:u32 v12=%x6:u32 model=+0(%x20):string`）+ `b63_v34`（0x94fa0, `v34=+0(%x0):s32`）。
- trace：`entries 157/157`；事件计数：`b63_branch=1 b63_enter=1 b63_g12pass=1 b63_g24=1 b63_g20=1 b63_cpuabi=1 b63_state=1 b63_tbl=1 b63_entry=139 b63_nl_socket=1 b63_nl_cmn=1 b63_nl_sockok=1 b63_send_ret=1 b63_sendne=1 b63_send20=1 b63_gate628=1 b63_emit=1 b63_exit=1 b63_v34=1`。
- 行为：`ErrCode=20063`（`.so.hkr` 158 B，sha `4b0f35a5…`），`kill_20063_lines=1`、`kill_20059_lines=0`、`first_seen_ms=133`、`dead_ms=3628`、`alive_at_end=0`；`.ro` 仍 `20061`（`d26cc2ad…`）。⇒ E8-F + 20063 门链复现一致。
- `b63_tbl` 原始：`x26=0xff40099ea8f5 begin=0xb400ff40c367f8c0 end=0xb400ff40c368039c`；`(end-begin)=0xadc`（`0xadc=139×20=2780` B，与 139 条 ×20 B 对齐；`begin/end` 打印为带 PAC/高位标签的指针；按 trace 计数 139 与静态 stride 20 B 校验一致）。
- `ALL_DEVICE` 表统计（从 `trace-raw.txt` 139 行解析）：**主证据 = 名字缺失**——unique names 30，名称含 `LENOVO YT-*` 等，无 `TB322FC`/无 `LENOVO LEGION Y700 GEN4`/无 `ALL_DEVICE`；辅证 `v8` 集合 `[25,26,28,29,30,31,32,33,34,35]`、`v12` 集合 `[0,1,2,3,4294967295(-1)]`，唯一 `v12=-1` 条目 `S60UPI`（v8=26）。
- 本窗 `.sealing_reports` 只读对账：实测 `new_sealing_files=2`（`2026-12-30PM055206.ro` / `.so.hkr`，App 自建）、`removed_sealing_files=1`（`2026-12-30PM125004.so.hkr`，App 侧轮转删除，本任务未删）；其余未动。
- 收尾：`/tmp/droidloom-gates*` 0 残留（`TMP_CLEAN_REMAINING=0`）；screen teardown PASS（`drm_dpms=Off bl_power=4 fb_blank=4`）；锁 free。

## 2. ZUXOS 只读窗口（CIL 政策 + H0 复测）

- `zuxos-policy-20261230`（第一次尝试）：`getenforce=Enforcing`、`/sys/fs/selinux/policy` 0444 但 shell `cat` → `Permission denied`（无 root）；`class/netlink_route_socket/perms` 列出 23 个 perm；无写入、已回 Linux `_b`。
- `zuxos-cil-h0-20261230`（第二次）：`slot-switch a` rc=0 → `_a` + ZUXOS fingerprint；`boot_completed=1`；`adb root` 仍拒、无 su；`adb exec-out cat` 拉取 `raw/policy/` 共 52 个文件 = 26 个内容文件 + 26 个空 `.err`；**勘误**：其中 5 个内容文件（`system__etc__selinux__precompiled_sepolicy` 73 B、`vendor__etc__selinux__precompiled_sepolicy` 73 B、`odm__etc__selinux__odm_sepolicy.cil` 66 B、`system__etc__selinux__plat_sepolicy_vers.txt` 75 B、`vendor__etc__selinux__vendor_sepolicy_vers.txt` 77 B）实际是 `adb exec-out cat` 对不存在路径输出的 `cat: ... No such file or directory` 错误文本（非指针占位内容）；有效策略文件 21 个（含 `plat_sepolicy.cil`、`vendor_sepolicy.cil`、`plat_pub_versioned.cil`、`product`/`system_ext` 与 mapping 等）；`raw/policy-ls.txt` 显示真正编译策略在 `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B），PULL_LIST 没拉它（详见 `integrity/evidence/zuxos-cil-h0-20261230/ERRATA-20261230.md`）。随后一次 Limbus launch 20 s 观测：
  - `AppSealingLoader/BUILD VERSION/ASBA:0x7369201000/Initiate` 在 main pid 6626；`nativeloader` 载入 `libcovault-appsec.so`（同 sha）；另有 **app_zygote pid 6712** 同样打印 `BUILD VERSION 2.35.1.0` / `ASBA:0x72d6c02000` / `Initiate AppSealing Security : ARM64`；`kill_process_lines=0`、`limbus_died=0`。
  - `avc_lines=27` 分类（`raw/logcat-dump.txt`）：按 `tclass` = **read dir 3 / read file 12 / read lnk_file 12**；按目标 = `device` 2（dir）、`build_bootimage_prop` 2（file）、`sysfs module` 1（dir）、`cache`（`cache_file`）12（lnk_file）、`default_prop` 10（file）；按源 = `untrusted_app` 17 / `vendor_embmssl_app` 10；**无 netlink 类 avc**。该 27 条与 draft §0.3 H1 里 12-30 attempt2 的 8 条是**不同窗口**（attempt2 窗 8 条）。
  - 未证实/环境差异补充：h0 窗 app_zygote pid 6712 也加载并 `Initiate AppSealing`；若 preload 路径运行检查/写 state/latch，会被子进程继承，cell 无此形状；**未证实**。
  - `app-netlink.txt` 尝试读 `/proc/<pid>/net/netlink`（仅 best-effort，零写）。
  - 回 Linux `_b`（`slot-switch b` rc=1 仍为已知 `slot-attr.py` 缺 `partlun.py` 误判，`qbootctl -n b` successful；`device-ctl who` 在线 Linux `_b`）；屏态 PASS、`/tmp` 0 残留。

## 3. 更新后的 ZUXOS 差异面排序（全部状态词：已实证/未证实/未解）

| 排序 | 假设 | 本轮证据 | 状态 |
|---|---|---|---|
| 1 | **C1a：latch=0、走到 20063、netlink 成功、`cfg+628==0` 吞 report/alarm** | ZUXOS 无 Kill 且不可读 `.sealing_reports`；静态上 `0x98c84` flip 在 `cfg+628` 门 `0x98ca0/0x98ca4` 之前，20063 块仍走 `cf220`+flip 但 `0x98ca4` 跳过 report/alarm；C1 已收敛为仅 C1a | **未证实（当前唯一 C1 候选）** |
| 2 | **C1b（原候选：latch=1 阻断 20063）** | 静态已否证：`0x9807c` 支路扫描 `[ctx+136]/[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`）；所有分支/清理路径回 `0x988c4`，不阻断 20063；仅在其内 `cfg+628≠0` 路径先报另一动态 ErrCode+`alarm(14)` | **已否证（静态）** |
| 3 | **C2：更早配置门/状态差异**（cfg 640/641/642、策略/状态初始化） | 无 ZUXOS 侧 cfg 读数；`cfg+640/641/642` 可解码 `.text` 仅读（写点未证实/未解） | **未证实** |
| 4 | **C3：默认 app seccomp 拒绝 socket** | 两侧 `Seccomp:2`、`Seccomp_filters:1`。系统库 arm64 规则 67 / 69 条，均允许 `nr=198`，详见 §8 | 静态证据不支持；实际加载与调用结果**未证实** |
| 5 | H1 netlink/SELinux 拒绝 | CIL 源码面（21 个有效文件）允许 `netdomain self netlink_route_socket create/write/nlmsg_read`；RTM_GETLINK→`nlmsg_read`；无 dontaudit；h0 窗 avc 实证 app 域 `untrusted_app`；`/odm/etc/selinux/precompiled_sepolicy` 已补拉（1,372,733 B sha `5027ac06…`），setools 4.6 核对 allow create/write/nlmsg_read、无 dontaudit（§8） | **已实证 PASS（loaded 文件面）；运行期直读仍 root 门（未证实运行期同一性）** |
| 6 | H2 `*0x194024/*0x194020 <=29` | 两侧 SDK 36/37 都应 >29（cell 实测 `b63_g12pass=1`；ZUXOS 未直读）；`*0x194024/*0x194020` 初值 −1、可解码 `.text` 无写点、语义强推断 SDK/API level、写入源未定位（未解）；精确值未测；fetch 值口径坑详见 §0.7；**前提（两侧运行 cfg 同值）未证实**（APK 面已证 same） | **未证实（低）** |
| 7 | H3 `ENV_CPU_ABI` 含 x86_64 | 两侧 `ro.product.cpu.abi=arm64-v8a`、abilist 同 | **排除（属性面）** |
| 8 | H4 `state[2050]=='1'` 模拟器 | 若为 1 会先 alarm(14)（前提 `cfg+629≠0`，`0x93ce4` 才走 alarm(14)）并跳两个块；ZUXOS 存活无杀；cell `b63_state=1` | **条件排除（前提 ZUXOS `cfg+629≠0`，未证实）** |
| 9 | H5 ALL_DEVICE 表命中 | **主证据=名字缺失**：表 139 条/30 唯一名，无 `TB322FC`/`LENOVO LEGION Y700 GEN4`/`ALL_DEVICE`；表字段判等 已实证：`v12=entry+12` 与 `*0x194034`（CPU ABI 类别）判等 `0x98b90`、`v12∈{0,1,2,3,-1}` 不排除（cell 命中值 1 条目多）；`v8=entry+8` 与 `*0x194024` 判等 `0x98b7c`、v8 集合最大 35 < 两侧 SDK 36/37 仅辅证（`*0x194024` 语义=SDK 推断/未证实、写入源未定位、精确值未测） | **条件排除（前提：两侧运行表配置同值；未证实）** |
| 10 | latch bit 0x10 被前置检查置位 | 21 个翻转点伴随 `cf220`+报告，翻转点在 `cfg+628` 门之前、`cfg+628==0` 会吞掉报告/alarm；bit=1 支路所有路径回 `0x988c4`（不阻断 20063，C1b 已否证静态）；ZUXOS 无 kill 不能区分 `cfg+628==0` vs 未判阳；cell 实测 bit=0（`b63_branch→b63_enter`） | **条件排除（前提 ZUXOS `cfg+628≠0`，未证实）** |
| 11 | H0 主进程未初始化 | 已复测 main pid 6626 正常初始化且存活 20 s（另有 app_zygote 6712 同初始化） | **已否证** |

## 4. 下一单变量方案（E12-netlink-gate）— **未上机/未部署**

> 目的：既然 ZUXOS 侧 H1 在 CIL 源码面为强阴性、loaded binary policy 后续已实证 PASS（运行期直读仍 root 门，见 §8），E12 **不是**宣称「复刻 ZUXOS 的成因」，而是 **在 cell E8-F v3 臂（已知稳定进 20063 的门）上，只改 1 个变量**，验证 gate6/7（netlink socket/send）是否就是 20063 的唯一剩余点火门；若点火消失，再看 app 是翻绿还是落下一个 ErrCode。全部 host 构建/设备窗都需再经用户允许；当前未构建、未部署。

- **基线臂**：E8-F v3 pair（`c0d79c58…` / `d3178ca3…`）+ 原 interposer（`c4e9e187…`）→ 已实测 `ErrCode=20063 / kill_20063=1 / dead_ms≈3.6 s`（本报告 §1）。
- **单变量改动**：只换 interposer 一件（`/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so`，宿主侧由 `droidloom/external/src/droidloom/android/selinux-compat/selinux_compat.c` 同源重建）：
  - 在 interposer 中拦截 `socket(AF_NETLINK=16, SOCK_RAW=3, 0)`，对目标 app uid（10105 或 `getuid()==10105` 且进程名含 Limbus）返回 `-1`/`errno=EACCES`；
  - 可选第二保险：拦截 `send(fd, buf, len=20, 0)` 且 `nlmsghdr{nlmsg_len=20,nlmsg_type=0x12,nlmsg_flags=0x301}` 返回 `-1`/`errno=EACCES`（必须同一变量臂内二选一或同时仅此两函数，不碰其他 socket 调用）。
  - 不改 `/usr/bin/droidloom-supervisor`、`droidloomd`、`cell.json`、`.so` 其他件；保留 `libcovault` 每个字节不动。
- **机制验证（uprobe，零写 tracefs）**：复用 `cell-uprobe-gates` 的 `b63_nl_socket / nl_cmn / nl_sockok / send_ret / sendne / send20 / gate628 / emit`；期望 `b63_nl_sockok=0`（socket −1 即 skip）或 `b63_send20=0`（send≠20），且 `b63_emit=0`、`b63_exit=1`。若 `b63_nl_sockok=1 ∧ send20=1` 仍报 20063 ⇒ hook 未覆盖（AppSealing 走 `dlsym`/syscall 直呼）⇒ 记机制阴性，不当作门否证。
- **上机三判据（必须先写死）**：① `.hkr Root_Detection=0`；② logcat `kill_process_lines=0`；③ app `alive_at_60s=1`（死时间 >60 s 仍存活）。判读：三绿 ⇒ gate6/7 是 cell 20063 唯一剩余门（但只是 gate 绕行，不等于 ZUXOS 成因）；任一非绿 ⇒ 记 `.hkr ErrCode` 与 `Kill Process=[code]`、`dead_ms`，保留下一步。
- **回滚与阴性对照**：
  - 回滚：部署前先备份 `libdroidloom_selinux_compat.so`（sha `c4e9e187…`）到 `/root/droidloom-backup-e12-<UTC>/`，`sha256sum -c` 读回；换件只写 interposer 一件（`install -m0755`）；回滚恢复后逐字节 sha 核验 + 真停启（`systemctl --user` droidloom.service + `droidloomd.service`）+ 双绿（journal `Android is ready` + `droidloomctl status`）+ `system_server` pid 变化证明 true_restart。
  - 阴性对照（同窗必做）：回滚 interposer 后、**保留 E8-F v3 pair** 再 launch 一次，必须复现 `Root_Detection=1 / ErrCode=20063 / kill_20063=1 / dead_ms<60 s`（证明变量有效、窗口未污染）；再回滚 E8-F pair 到原 pair，复跑应回 `20059 / kill_20059=1`（基线阴性对照，历史已证，可抽一次）。
  - 收尾硬断言：`device/scripts/device-lock.sh --status`=free、`device-ctl who`=在线（Linux）`_b`、屏态 `drm_dpms=Off bl_power=4 fb_blank=4`、设备 `/tmp` 0 残留（`/tmp/droidloom-e12*`）、原 pair 在役（`/usr/bin/droidloom-supervisor`=`9ea1173c…efbc`、`/usr/bin/droidloomd`=`e11034dd…3c3`、interposer=`c4e9e187…`）。
- **风险**：interposer 是所有 cell 进程预载件；hook 必须严格限定 uid/进程名与调用形状，否则可能影响 app 其他网络/系统服务；改前完整备份、失败立即回滚。若只做 `send` 拦截需注意 bionic hidden 符号/`dlsym` 路径（AppSealing 导入 `socket`/`send`/`syscall` 三者，需以机制 uprobe 判定覆盖）。

## 5. 设备终态（2026-12-30 09:55:52 UTC 核）

`integrity/evidence/cell-uprobe-gates-20261230/restore/final-state.txt`：`device-lock` free；`device-ctl who` 在线（Linux `_b`）；boot_id `81d3291f-0258-457f-abc8-f9e2255c8a03`；`/usr/bin/droidloom-supervisor`=`9ea1173cc823f4c29bf969dd7ad196ea5efffc7c0e16e3288201a205892be9bc`、`/usr/bin/droidloomd`=`e11034ddc0a4bcb361804845d642c15c7f4ce16f77d5be64ed21d1b66dd51c3c`、wayland=`0227461c…410b`、interposer=`c4e9e187…a944`（均=原在役）；`cell_json_sha=b5b32135…d147`；`systemctl_failed=0`、`droidloomd_active=active`；`qbootctl -c=_b`、`qbootctl -n b/a` 均 successful；平板 `/tmp`：`droidloom-gates*`=0、`droidloom-e8f*`=0、`zuxos*`=0、`fixture-*`=2（工具自带夹具，非本任务）；cell adb `10.177.0.2:5555 device`、`sys.boot_completed=1`；屏态 `drm_dpms=Off bl_power=4 fb_blank=4`。

## 6. 未解 / 未证实 / 待人工门

- **未解**：ZUXOS 不报 20063 的确切成因（C1a/C2 未证实；C1b 和 C3 默认过滤器拒绝 socket 的解释与静态证据不符）；`cfg` 对象来源与 `cfg+628/629` 写点、`*0x194020/*0x194024` 写入源（可解码 `.text` 无写点，但 15,177 不可解码字 + `mprotect@plt` 使静态阴性只成立于可解码 `.text`）；app_zygote preload 是否运行检测/写 state。
- **未证实**：ZUXOS `cfg+628/629` 值、ZUXOS app 运行期实际加载的 seccomp filter 内容、ZUXOS 侧 `*0x194024/*0x194020` 精确运行期值、ZUXOS 侧 `*0x194034` 运行期值（cell 实测 1）；`cell` `b63_g24/g20` 真实数值（fetch 口径坑，需用 `%x0:u32` 重取；不影响 `b63_g12pass=1` 结论）；`entry[+8]` 语义（SDK 为推断/未证实）；双侧 AppSealing 运行配置态（`cfg+628/629`、`cfg+176` 表）同一性（APK 3 件与 `.so` sha 已实证同，「同 app」APK 面已证，运行配置仍未知）；ZUXOS app_zygote preload 路径是否继承 state/latch（state/latch 进程私有 已实证）；ZUXOS loaded policy 的运行期同一性（`/odm` 文件面 已实证 PASS，`/sys/fs/selinux/policy` 直读仍 root 门）。
- **未上机 / 未部署**：E12 仅为历史设计，未构建。两边默认规则均放行目标调用，不能把该设计当作 ZUXOS 成因验证。
- **人工门（已实证，勿再试）**：ZUXOS a 槽当前无可用 root（`/system/bin/su` 不存在、`/proc/modules` 无 kernelsu、`adb root` 被 production 构建拒、`/sys/kernel/tracing/uprobe_events` 对 shell 只读；`cat /sys/fs/selinux/policy` 被 SELinux 拒）⇒ 恢复 KSU/root 后方可直接测 C1a/C3 或 ZUXOS 探针（C1b 已静态否证，无需再测）。
- 本轮 **未 commit/push/stage**；新增证据/报告未纳入 git 提交。

## 7. 审阅修订（2026-12-30，host-only）

对 2026-12-30 本报告的审阅修订（主机侧，零设备动作；地址均已用 `libcovault-appsec.so` sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4` 反汇编复核）：

1. **C1 拆分 + H4/latch 改条件排除（当轮记录；其中 C1b 后被第 5 条静态否证）**：补上 C1 与 latch 排除的闭环缺口——20063 latch bit 0x10 翻转 `0x98c84` 在 `cfg+628` 门 `0x98ca0/0x98ca4` 之前，20059 翻转 `0x9f7d4` 在 `0x9f7e8` 之前，`0x98068` 取 latch&0x10、`0x98078 cbz w23,0x988c4`；当轮据「bit=1 不取该 cbz」误推 latch=1 会阻断 20063，后被 §7 第 5 条静态复核否证（bit=1 支路所有路径回 `0x988c4`，不阻断 20063）。原「无 kill/无新 `.hkr` ⇒ latch=0 ⇒ 排除」不成立（若 `cfg+628==0`，更早检查判阳会静默置 latch 且 report/alarm 被吞）。当轮临时拆为 C1a/C1b（C1b 后已否证，C1 收敛为仅 C1a）；H4 依赖 alarm 路径 `cfg+629≠0`（`0x93ce4`），ZUXOS `cfg+629` 未测。§0.5/§0.8/§3 表/§6 同步改为条件排除（前提 ZUXOS `cfg+628/629≠0`，未证实）。
2. **H1/precompiled 勘误（当轮记录；loaded 状态后于第 5 条/§8 更新）**：`raw/policy/` 52 件 = 26 内容 + 26 空 `.err`；其中 5 个内容文件为 `adb exec-out cat` 对不存在路径的错误文本（非指针占位内容），有效策略 21 件；真正 `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B）当轮未拉，后于 §8 已补拉核对：已实证 PASS。H1 结论改为 CIL 源码面强阴性（已复核 allow `netdomain self netlink_route_socket … nlmsg_read`、内核 nlmsgtab RTM_GETLINK→nlmsg_read、app 域 avc 实证 `untrusted_app`）；loaded binary policy 后于 §8 已实证 PASS。新增 `integrity/evidence/zuxos-cil-h0-20261230/ERRATA-20261230.md`，原证据文件不改不删。
3. **「同 app 同 config」未证前提（当轮记录；后续 §8 补齐 APK 对照，运行配置仍未证实）**：仅核 `libcovault-appsec.so` 同 sha；APK sha 与 AppSealing 配置态（`cfg+628/629`、`cfg+176` 表）双侧同一性无证据；C1 本身即假设配置不同。H2/H5 的 cfg/表同值统一标为条件；H5 主证据改为名字缺失（139 条/30 唯一名，无 `TB322FC`/`LENOVO LEGION Y700 GEN4`/`ALL_DEVICE`）；「`entry+8`=SDK 且最大 35 < 36/37」降为辅证（语义为推断、`*0x194024` 精确值未测、`b63_g24/g20` 的 0 是 fetchargs 口径坑）。
4. **小修**：§1 `(end-begin)` 改为实际 `0xadc`（begin=`0xb400ff40c367f8c0`，end=`0xb400ff40c368039c`，`0xadc=139×20=2780`）；§2 补 27 条 avc 分类（dir 3/file 12/lnk_file 12；device/build_bootimage_prop/sysfs module/cache/default_prop；无 netlink；与 attempt2 的 8 条不同窗口）；§0.6/§2 补 h0 窗 app_zygote pid 6712 亦加载并 Initiate AppSealing（preload 路径 state/latch 继承风险，cell 无此形状，未证实）。配套修订 draft `integrity/drafts/libcovault-appsec-20063-gates-20261230.md` §0.2/§0.3/§3/§4。
5. **静态收口修订（host-only，零设备；来源 `integrity/drafts/libcovault-appsec-20063-static-followup-20261230.md` + 只读脚本 `integrity/scripts/libcovault-static-followup.py`）**：
   - **C1b 已否证（静态）**：`0x98078 cbz w23,0x988c4` 的 bit=1 支路 `0x9807c` 只扫描 `[ctx+136]`/`[ctx+128]` 策略表，命中后 `cf220`+翻 bit0x10、读 `cfg+628`（`0x98648`），只有 `cfg+628≠0` 才报动态 ErrCode 并调 `alarm(14)`；其所有分支/清理路径都回到 `0x988c4`，不阻断 20063。C1 收敛为仅 C1a；L/latch 保留「无 kill 不能区分 `cfg+628==0` vs 未判阳」，不再声称 latch=1 阻断 20063。
   - **`*0x194034` = CPU ABI 类别**：写入点 `0x475cc←0x38e98`（已实证），值 ∈ {1,2,3}（1 非 x86/arm64、2 x86、3 x86_64）；cell `b63_v34=1` 即走 `0x94fe4` 非 x86 路径。H5 `entry+12`(v12) 与 `*0x194034` 判等（`0x98b90`）；v12 集合 `{0,1,2,3,-1}` 对应 ABI 类别（cell 命中值 1 条目很多 ⇒ v12 不排除，仍靠名字缺失）。
   - **`*0x194024/*0x194020`**：初值 −1；可解码 `.text` 无写点；语义强推断 = Android SDK/API level（`0x19814` 若 `*0x194024>=0` 直接用，否则解析 `/system/build.prop` `ro.build.version.sdk=`；多处版本门；20063 门1/2 用 `<=29`），但写入源未定位（未解/未证实）；cell 运行期只知 >29（`b63_g12pass=1`），精确值未测（`b63_g24/g20` fetchargs 坑）。`entry+8`(v8) 与 `*0x194024` 判等（`0x98b7c`）；v8 集合 `{25..35}`，v8=SDK 仍推断/未证实；H5 主证据仍是名字缺失（139 条/30 名，无 `TB322FC`/`LENOVO LEGION Y700 GEN4`/`ALL_DEVICE`）。
   - **静态限制（必须随结论引用）**：该 `.so` 可解码 `.text` 有 **15,177 个不可解码 4 字节字**（5,946 片段；`JNI_OnLoad` `0x90f18` 内 203/1399）+ 多处 `mprotect@plt` ⇒「无写入点」只成立于可解码 `.text`；`cfg` 对象来源、`cfg+628/629` 写点、`*0x194020/24` 写入源、app_zygote preload 是否跑检测/写 state 均为 **未证实/未解**，不能写成不存在。已实证：`d9328→ctx=0x1e79c8`、`cfg=[ctx+8]`、`ctx` 由 init_array `0xdb9ec→0xd9288` 清零、`cfg+640/641/642` 只有读；app_zygote 的 state/latch 是进程私有 `.bss`/`.data`（不跨进程共享）。

## 8. 后续证据指针（2026-12-30）

> 本节随后续只读窗与静态收口更新状态总账，不重写上文历史。

- **H1 loaded binary policy = 已实证 PASS**：`integrity/reports/limbus-zuxos-readonly-window-20261230.md`——`/odm/etc/selinux/precompiled_sepolicy` 1,372,733 B，sha256 `5027ac0684b1894378049a8d8e6aed2ed497990d79b2cde691631c770a293880`；setools 4.6.0 核对 `allow untrusted_app untrusted_app:netlink_route_socket { append connect create getattr getopt lock nlmsg_read read setattr setopt shutdown write }`（含 create/write/nlmsg_read，无 nlmsg_write）、无 dontaudit，与 h0 CIL 源码面一致；运行期 `/sys/fs/selinux/policy` 直读仍受 root 门（运行期同一性未证实）。
- **ZUXOS 只读窗其余事实**：app（pid 6512）`Seccomp:2` / `Seccomp_filters:1`；`/system/etc/seccomp_policy` 7 文件无 AF_NETLINK；APK 3 件 sha（base 34,559,864 B `27ebaf49…`、`split_UnityDataAssetPack` 1,450,719,451 B `36bb68e0…`、`split_config.arm64_v8a` 70,592,496 B `a37db600…`）。
- **cell 对照 +「同 app」前提**：[三件 APK 对照](cell-readonly-compare-20261230.md)——cell APK 3 项与 ZUXOS **全部 same**（「同 app 同版本 1.122.0」前提 APK 面已证；运行配置仍未知/未证实）；cell `/system/etc/seccomp_policy` 6 文件 vs ZUXOS 7（两侧均无 AF_NETLINK）；cell libc 1,362,528 B sha256 `ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6`（后续 ZUXOS 实测 1,226,152 B / `62aaee6b…`，两侧 libc 不同）；cell sdk 37/release 17 vs ZUXOS sdk 36/release 16（系统版本差异混杂因子）；cell `getenforce=Disabled` vs ZUXOS `Enforcing`。
- **静态收口**：`integrity/drafts/libcovault-appsec-20063-static-followup-20261230.md` + 只读复跑脚本 `integrity/scripts/libcovault-static-followup.py`（`*0x194034`=CPU ABI 类别、`*0x194020/24`、H5 `entry+8/12` 判等、cfg 来源、latch=1 支路不阻断 20063、15,177 不可解码字限制）。
- **[设备窗与回程](device-readonly-apk-lib-20261230.md)**：ZUXOS `_a` 实测 libandroid_runtime.so（3,105,472 B / `0bc74694…`）与 libc（`62aaee6b…`）均与 ROM 一致；cell 实取 libandroid_runtime.so（3,049,352 B / `d1813f94…`）。两次切槽命令 rc=1，独立读回确认 `_b → _a → _b`、双槽 successful。该窗结束时屏 Off/4/4、夹具残留 0、锁 free，见 [离线验收](../evidence/device-readonly-apk-lib-20261230/logs/13-host-verification.log)，非本次实时设备断言。
- **[C3 与配置来源](../drafts/limbus-appsealing-config-source-20261230.md)**：两侧默认 arm64 app 规则在 `[0,2047]` 分别放行 227 / 220 个号，差异不含 198。base.apk 有 21 个 AppSealing 资产；base + arm64 split 内型号名 0/30、同序 139 行字段对完整匹配 0；UnityData 仅核哈希。不能据此认定配置加密、下载或两侧生效值相同。见 [对照输出](../evidence/limbus-appsealing-config-source-20261230/comparison.txt)。
- **状态总账**：H1 仅 CIL 与磁盘预编译文件支持放行；C3 仅默认 app 静态规则支持放行，均不代表实装和调用结果。C1b 与静态证据不符，C1a、C2、H5 两侧表同一性未证实。现有观测是 ZUXOS 窗内无 Kill，不等于读到了“未报 20063”；差异成因未解。
