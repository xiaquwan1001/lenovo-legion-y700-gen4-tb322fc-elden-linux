# AppSealing 1.122 `libcovault-appsec.so` host-only 静态：**ErrCode 20063** 发射点 / 入边 / 条件 — 2026-12-30

- 输入：`integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so`（sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4`，1,774,064 B；本轮已核）
- 触发：E8-F v3 设备窗（`integrity/reports/limbus-droidloom-e8f-device-20261230.md`，`evidence/droidloom-e8f-device-20261230/device-results/e8f-fg/`）——`stat("/sys/fs/selinux/load")` ENOENT 消除后 **20059 消失 → 新报 20063**（msg 尾无 `-1 / 0`，`hackingDetectedTimeFromLaunch=165`，仍 `Root_Detection=1 / Kill 1 / dead_ms=3552 / signal 14`）；回滚后恢复 20059。
- 背景：`integrity/drafts/libcovault-appsec-1.122-rootdet-static-20261230.md`（20059 判定链；本轮在该文件新增 **§6** 节，内容与本文互补）。
- 边界：**host-only**（未 ssh/adb/fastboot/device-lock；未 launch；未上机）；**未 commit/push**；未改二进制/既有证据。反汇编在 `/tmp/cov2/`（临时）。

## 0. 结论（数字先行）

1. **20063 唯一发射点 `0x98d04: mov w2, #0x4e5f`**（全二进制 `0x4e5f` 只 2 处：`0x1cc98` 是 ErrCode→类别 switch 的比较，命中返回类别 0；**`0x98d04` 是唯一报告发射**）。数据段无 20063 表（u32 0 命中；u16 9 处都在 `.rodata` 字符串里的偶然字节）。**已实证**。
2. 所在函数 = **与 20059 同一个巨型函数 `0x92fc0–0x9f8e4`**；块 **`0x988c4–0x98e18`**（报告段 `0x98ca8–0x98d40`；后接 `0x98d44–0x98df0` 的 `alarm` hook 字节校验 + `setitimer`）。**已实证**。
3. **报告形 = `report(x0="", x1=msg(50025), w2=20063, w3=0, w4=0)`**：`x0=0x15bc90`（`.rodata` **空串**）⇒ **这就是 cell `.hkr` 的 msg 尾部没有 `-1 / 0` 的原因**（20059 的 `x0` 是 `"%d / %ld"` 缓冲）。**已实证**。
4. **触发条件（判据式）**：到达 `0x988c4`（`0x97740` SELinux 干净出口 → `0x97910` → `0x98050` → `0x98078: cbz w23, 0x988c4`，latch `[0x1b1be8+44]&0x10 == 0`）**∧** `*(u32*)0x194024>29` **∧** `*(u32*)0x194020>29` **∧** `ENV_CPU_ABI` 值不含 `"x86_64"` **∧** `state[0x8f6+2050] != '1'` **∧** 不在 ALL_DEVICE 表 **∧** `f(0x10,0x3,0)` 返回 ≠ −1 **∧** 20 B `nlmsghdr{len=0x14,type=0x12,flags=0x301}` 的发送调用**返回 20** **∧** 配置字节 `[*(ctx)+8+628] != 0`。
5. **不是 SELinux 块的另一支，也不读 SELinux stat**：`0x98bbc` 把 `sp+0x2b0` 起 20 B 清零复用（原 `stat` 结果区），块内不再 stat selinux。⇒ **mode 0444 vs 0600/0644、inode 8/9、dir 时间戳都不是 20063 的输入**。**已实证**。
6. **20063 是「SELinux 块干净出口之后的下一环」**：入边唯一 `0x98078`；`0x97910` 的 8 条入边含 `0x97740`（SELinux 干净出口）。⇒ E8-F v3 抹掉 20059 后**必然**落到 20063。**已实证**。
7. **20059 与 20063 互斥**（共用 latch bit `0x10`：20059 处理器 `0x9f7d4`、20063 处理器 `0x98c84`）：20059 一发即置位 ⇒ `0x98078` 不进 `0x988c4`。⇒ 解释「基线只见 20059」「E8-F 后只剩 20063」。**已实证 + 与两窗现象一致**。
8. **检测主体是 netlink 形状的探针（高置信推断）**：`0x9f0a4` 调 `f(16,3,0)`（=`socket(AF_NETLINK,SOCK_RAW,0)` 形状）→ 非 −1 才继续；`0x98bc8..0x98be4` 组 `nlmsghdr{0x14, 0x12, 0x301}`（`0x301` 在 `.text` 唯一）→ 调 `f(fd,&hdr,0x14,0)`（=`send` 形状）；`0x98c4c: cmp x23,#0x14; b.ne 0x98e18` ⇒ **只有返回 20 才报 20063**。callee 身份 GOT 双异或在 `.bss` 运行期填充，host 静态不可解析（形式上标**推断**）。
9. **发报还需同一 `+628` 配置字节**：`0x98ca0 ldrb w0,[x0,#628]; cbz w0,0x98e18`（与 20059 的 `0x9f7f0` 同形同槽）⇒ cell 该字节非 0。**已实证 + cell 已发 20063**。
10. **静态疑点（未证实）**：门 `*(u32*)0x194024/0x194020 > 29`（GOT `0x193158→0x194024`、`0x193da0→0x194020`，`b.le` 有符号）—— 两者 `.data` 初值 `0xffffffff`（= −1 ≤ 29 会跳整块），`.text` 里**只有读没有写**（13/5 处 `ldr`）；但 cell 实测发出 20063 ⇒ 运行期必 > 29（写入者未证实；同类字段 `0x194034` 在 `0x475cc: bl 38e98 → str w0,[x1,#52]` 有配置装载写入）。
11. **cell vs ZUXOS 下一差异面候选（排序，全部未证实）**：**H1** netlink 探针（ZUXOS Enforcing/untrusted_app 被 SELinux 拒 → `w22=-1` skip；cell 宿主内核 7.4.0-rc6 **未开 `CONFIG_SECURITY_SELINUX`** → 成功 → 20063）；**H2** `0x194024/0x194020` 运行期值；**H3** `ENV_CPU_ABI` 豁免；**H4** `state[2050]=='1'`；**H5** ALL_DEVICE 表 / `+628`（E11-628 同面）。两侧 app `Seccomp: 2 / 1` 同值 ⇒ 不像 seccomp 差异。
12. **状态总账**：20063 发射点/入边/门/与 20059 互斥 **已定位（静态）**；netlink 语义 **未证实（推断）**；`0x194024/0x194020` 写入者 **未证实**；cell↔ZUXOS 差异面 **未证实**；本轮 **未上机 / 未部署**。

## 1. 发射点反汇编（去符号）

```
098c98: bl   d9328                      ; ctx
098c9c: ldr  x0, [x0, #8]
098ca0: ldrb w0, [x0, #628]              ; +628 配置字节（与 20059 同）
098ca4: cbz  w0, 98e18                   ; ==0 → 不发
098ca8..098cc8: x22 = GOT-异或报告函数（槽 0x193c78 / 0x1936f8）
098ccc..098cec: x1  = GOT-异或 msg 取回函数（槽 0x193348 / 0x193590）
098cf0: mov  w0, #0xc369                 ; 50025
098cf4: blr  x1                          ; msg
098cf8: mov  x1, x0
098cfc: adrp x0, 15b000 ; add x0, x0, #0xc90   ; 0x15bc90 = .rodata 空串 ""
098d04: mov  w2, #0x4e5f                 ; <== ErrCode 20063（唯一定义）
098d08: mov  w3, #0x0
098d0c: mov  w4, w3
098d10: blr  x22                         ; report(x0="", x1=msg, 20063, 0, 0)
098d14..098d40: alarm(14)                ; 槽 0x193ec8 / 0x1934d8
098d44..098df0: alarm-GOT 字节校验（槽 0x193880=alarm GLOB_DAT）→ setitimer → 98e18
```

对照 20059（`0x97744–0x97808`）：`x0` = `"%d / %ld"` 缓冲、`w2=0x4e5b`、`0x978e8: b 0x97910`。

## 2. 20063 块的门与检测主体

```
; 门1/2：两个全局 > 29（有符号 le 跳过）
0988c4: adrp x0,193000 ; ldr x0,[x0,#344]  → *0x194024
0988d0: cmp w0,#0x1d ; b.le 98e18
0988d8: adrp x0,193000 ; ldr x0,[x0,#3488] → *0x194020
0988e4: cmp w0,#0x1d ; b.le 98e18
; 门3：ENV_CPU_ABI 含 "x86_64" → skip
0988ec..0989a4: 80948 组 "ENV_CP"+"U_ABI"；cfc84(state+0x8f6, key) → x22
098968..0989a0: 80948 组 "x86_64"；098998..0989e4 strstr 命中 → 98e18
; 门4：state[0x8f6+2050] == '1' → skip
0989e8: ldrb w0,[x0,#2050] ; cmp #0x31 ; b.eq 98e18
; 门5：ALL_DEVICE 表（20 B/项，[ctx+176]）
098a04..098a4c: 组 "ALL_DE"+"VICE"
098a50: bl d9328 ; ldr x26,[x0,#176] ; count==0 → 9f0a4
098a98..098bb4: name=d92dc(entry[+4]) 与 x20（0x94a90 snprintf "Modified PackageName (%s)"）
                及 "ALL_DEVICE" 双比；entry[+8]==*0x194024 且 entry[+12]==*0x194034 → 98e18
; 检测主体
09f0a4..09f0d8: 间接 f(w0=0x10, w1=0x3, w2=0) → w22          [推断 socket(AF_NETLINK,SOCK_RAW,0)]
09f0dc: cmn w0,#0x1 ; b.eq 98e18                             ; -1 → skip
09f0e4..098bbc: 清零 sp+0x2b0..0x2c4 (20 B)
098bc8..098be4: len=0x14(20) type=0x12(18) flags=0x301(=769) [推断 nlmsghdr RTM_GETLINK dump]
098be8..098c18: 间接 f(w0=w22, x1=&hdr, x2=0x14, w3=0) → x23 [推断 send(fd,hdr,20,0)]
098c20..098c48: 间接 f(w0=w22)                               [推断 close(fd)]
098c4c: cmp x23,#0x14 ; b.ne 98e18                           ; 只有返回 20 才继续
098c54..098c94: cf220(state+0x8f6,1)；mutex 0x1b2e98；flip bit 0x10 of [*(0x193320)+44]
098c98: +628 门 → 20063 报告（§1）
```

GOT→目标（`.rela.dyn`）：`344→0x194024`、`3488→0x194020`、`2080→0x194034`、`800→0x1b1be8`（latch 对象，`+44` bit `0x10`）、`3048→0x1b2e98`（mutex）、`3000→0x1b22c8`（state，`+0x8f6` 基址）、`3192/1784→0x1b0c30/0x1b0c38`（报告）、`840/1424→0x1b0c40/0x1b0c48`（msg 取回）、`3784/1240→0x1b0c60/0x1b0c68`（alarm/kill）、`3608=fopen`、`2176=alarm`（GLOB_DAT）。间接调用三对槽在 `.bss`（`0x1b1060/0x1b1068`、`0x1b1070/0x1b1078`、`0x1b0e30/0x1b0e38`），运行期才填 ⇒ **host 静态不可解析**（`2320/648` 这对槽全 `.text` 仅 1/2 处出现，本块独有）。

## 3. 入边与控制流（回溯）

- `0x988c4` 入边唯一：`0x98078: cbz w23, 0x988c4`（另 `0x98864/0x9887c` 是异常清理落空）。`w23 = [*(0x193320)+44] & 0x10`。
- `0x98050` 入边：`0x97938: cbz w23, 0x98050`、`0x97e2c`（latch 置位分支内部）。
- `0x97910` 入边 8 条：`0x97740`（**SELinux 干净出口**）、`0x978e8`（20059 报告后）、`0x971cc/0x972ac/0x972f0/0x97348`（SELinux 前的 ENV_CPU_ABI 豁免门）、`0x97370`、`0x9f7f4`。
- 线性序：`[20060 块] →（ENV_CPU_ABI 门）→ [SELinux 块 0x9734c–0x97740] → 0x97910 → 0x98050 → 0x98078 → [20063 块 0x988c4] → 0x98e18 →（/proc/self/mounts 0x98f08 + /data/adb/modules 0x99094 + 0x99110 二次表扫）…`
- 函数内 ErrCode 序：`20056`@`94af8`、`20064`@`960bc`、`20061`@`967b0`/`96bb0`、`20060`@`96fe8`/`9719c`、`20059`@`977fc`、**`20063`@`98d04`（本函数最后一个 ErrCode）**。

## 4. cell vs ZUXOS（本窗读数）→ 下一单变量候选

| 面 | cell（E8-F v3，e8f-fg） | ZUXOS 运行态（`drafts/e8f-selinux-surface-20261230/zuxos-runtime-stat.md`） | 是 20063 输入？ |
|---|---|---|---|
| `load` | 0444、inode 8 | 0600、inode 3 | **否** |
| `enforce` | 0444、inode 9 | 0644、inode 4 | **否** |
| 时间戳 | atime=mtime=epoch 0（nsec 0） | epoch 0 + nsec 267999999 | **否**（只喂 20059） |
| dir | 0755 inode 7、2 项、atime=mtime 2026-12-30 15:14:03 | mtime=epoch+0.267999999、atime 2026-06-11 | **否** |
| SELinux 宿主内核/强制态 | 宿主内核 7.4.0-rc6 **未开 `CONFIG_SECURITY_SELINUX`**（12-28 §3 #10） | **Enforcing**（`enforce`=1） | **是（间接，H1）** |
| app seccomp | `Seccomp 2 / filters 1`（`e8f-fg/app/207157-*/status`） | `Seccomp 2 / 1` | 两侧同值 → 不像 |
| `ENV_CPU_ABI`（门3） | 未读 | 未读 | 是 |
| `*0x194024/*0x194020`（门1/2） | 必 >29 | 未读 | 是 |
| ALL_DEVICE / `x20` / `0x194034`（门5） | 未命中（发了 20063） | 未读 | 是 |
| `+628`（门8） | 非 0 | 同 app 同 config 应同值 | 是 |

**候选排序**：
1. **H1 netlink 探针（最可能）**：ZUXOS（Enforcing，untrusted_app）`socket(AF_NETLINK,SOCK_RAW,0)` / 发送被拒 → `0x9f0dc` skip；cell（宿主内核无 SELinux）成功 → 20063。零写先判：ZUXOS `dmesg | grep -i 'avc.*netlink'`；cell 侧 app status 已有（Seccomp 同值）。单变量面：cell zygote/app seccomp 拦 `socket`（重）；或走门3/门4/门5 豁免（轻）。
2. **H2 `0x194024/0x194020` 运行期值**（静态无写入点、初值 −1）——需动态读 `base+0x194020`（cell logcat `ASBA:0xff3d0ac00000` 可作基址线索）。
3. **H3 `ENV_CPU_ABI` 含 "x86_64" 豁免**（低概率，arm64-v8a 两侧应同）。
4. **H4 `state[2050]=='1'`**（`0xd6cd4` 等写入；语义未证实）。
5. **H5 ALL_DEVICE 表 / `+628`**（与 E11-628 同面；`0x194034` 写入点 `0x475cc`）。

## 5. 未证实 / 边界

1. 三处间接调用（`0x9f0a4`、`0x98be8`、`0x98c20`）的 callee 身份（GOT 双异或 + `.bss` 运行期填充）——「socket/send/close」按参数形状 + `0x301` 唯一性的**推断**（中-高置信）。
2. `0x194024/0x194020` 的运行期写入者与语义（静态只有读；初值 −1 会跳整块）。
3. `ENV_CPU_ABI` 的 key→value 来源（`cfc84` 是 state 内查表，不是 `getenv`）；`x20`（`Modified PackageName (%s)`）在这个表比对里的语义。
4. `state[0x8f6+2050]`（门4）写入语义（`0xd6cd4/0xd6ecc/0xd70bc/0xd73a4/0xd76e4/0xd7a20` 有 `strb _, [., #2050]`；`0xce7b8` 初始化置 '0'）。
5. cell↔ZUXOS 的 20063 差异面（H1..H5 全为**未证实**）；本轮**未上机/未部署**，无新设备证据。
6. 20063 之后的块（`0x99110` 二次表扫 + `0x99268` 报告、mounts/modules 链）的具体 ErrCode 归属属 E9/E10 面，本轮未展开。

## 6. 复跑命令（host-only）

```sh
cd /home/xuqianhui/y700-elden
B=integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so
sha256sum $B     # ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
aarch64-linux-gnu-objdump -d --no-show-raw-insn $B > /tmp/cov2/dis.txt
sed 's/<[^>]*>//g' /tmp/cov2/dis.txt > /tmp/cov2/dis_clean.txt
grep -n "0x4e5f" /tmp/cov2/dis_clean.txt        # 2 处：0x1cc98(switch) / 0x98d04(唯一发射)
grep -nE "[ ,]988c4\b" /tmp/cov2/dis_clean.txt  # 唯一入边 0x98078
grep -nE "[ ,]98050\b" /tmp/cov2/dis_clean.txt  # 97938 / 97e2c
grep -nE "[ ,]97910\b" /tmp/cov2/dis_clean.txt  # 8 条入边
readelf -rW $B | grep -E "193158|193da0|193820|193320|193be8|193bb8"
```

## 7. 运行期实测指针（2026-12-30，E8-F + uprobe 设备窗）

- `integrity/reports/limbus-droidloom-e8f-uprobe-20261230.md`（证据 `integrity/evidence/droidloom-e8f-uprobe-20261230/`）：E8-F v3 部署后 14 点 uprobe（`0x98078/0x988c4/0x988ec/0x989e8/0x98a04/0x9f0a4/0x9f0dc/0x9f0e4/0x98c4c/0x98c50/0x98c54/0x98ca8/0x98d04/0x98e18`）**全部命中各 1 次**（trace 14/14 条，Thread-3，序完全按静态块序），`.hkr ErrCode=20063` / `Kill Process [20063]` / `kill_20059=0`；⇒ §2 全部门（含 `*0x194024/0x194020>29`、`ENV_CPU_ABI`、`state[2050]`、ALL_DEVICE、`+628≠0`）在 cell **实测通过**，且 §5.1 的间接调用（`0x9f0a4`/`0x98be8`）**返回成功**（socket≠−1、send 返回 20）；已回滚原 pair。
- `integrity/reports/limbus-droidloom-20063-zuxos-uprobe-20261230.md`（证据 `integrity/evidence/zuxos-b63-uprobe-20261230/`）：ZUXOS（a 槽）侧 2026-12-30 三次零写设备窗尝试 14 点 uprobe —— **未采集（阻塞）**：ZUXOS 当前 boot 无可用 root（`su` 缺失、`adb root` 被拒、`/proc/modules` 无 `kernelsu`），`uprobe_events` 对 shell 只读 ⇒ **14 事件全 NA**；可得侧证：`libcovault-appsec.so` sha=`ddc0a18a…` 相符、Enforcing、launch 成功且存活 8.4 s 无 Kill Process（`kill_20063_lines=0`）、logcat `avc: denied` 仅 3 条 Limbus `Thread-4` `cache` lnk_file（**无 netlink/socket avc**）、dmesg 不可读（`klogctl: Permission denied`）⇒ **H1 未证实（既未证实也未否证）**；设备已回 Linux `_b`、屏熄、无残留。
