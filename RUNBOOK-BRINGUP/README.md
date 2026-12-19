> 会话进度见本目录 `sessions/`；本文件为该角度策展 SSOT。
# 上机手册（RUNBOOK-BRINGUP）— 任一单元从原厂状态到 mainline 持久直启

> **⚠ 设备状态被改过（刷回安卓 / 卡 BL / 半刷坏）要重建 Linux 时，先读** **`LINUX-STATE-REPRO.md`**（8 项状态清单 + S0–S9 + 卡 BL 误判防护 + 反向回 Android），再回本文件查细节。
> 本文件 = **首次上机全流程**（Phase −1…6，假设未动过的新机）；两者不重复：本文件讲「怎么装」，那篇讲「怎么把装好的状态复现回来」。
> **要精简分区表 / 只要最小 Debian（无桌面）时**，另读 **`GPT-MINIMAL-DESIGN.md`**（LUN0 18→10 项、单 `linux` 472 GiB、刷机件清单、P0–P5 实验计划）。
> **要从 EDL/fastboot 一路到「可用桌面」并逐环溯源时，读 `ZERO-TO-DESKTOP.md`**（2026-11-19 实测版：S1–S12 每步命令/判据/失败形态/回退 + 一页速查；驱动脚本 `scripts/deploy-desktop-shell.sh`）。
> 该链路的**静态回归门** = `scripts/doctor/22-desktop-chain.py`（check-doctor §22：链件语法 / 坑号锚点 / 手册步连续 / 删包必拒自检），交付与负向验证见 `../archive/20261219-reports-old/desktop-chain-gate-20261119.md`。

> 本角度文件夹的策展 SSOT（`README.md`）；`sessions/` 存以会话为单位的进度。标准见 `INDEX.md` §2。
> **适用 = 任一 TB322FC / elden / SM8750(P) 单元**（台账 `../DEVICE/README.md` §2.2）。它们**物理等价**，
> 唯一差异 = 容量 → GPT 数值；所有容量相关值**运行时读实际 GPT**。
> （文件历史：原 `BRINGUP-NEW-TABLET-2026-10-02.md`——**件已删，仓内不存在**（2026-11-20 批二标注）；“新机接力/旧机留 Android”的角色划分已作废。）
>
> 目标：把一个单元做到 **b 槽直启 mainline + 持久根**（G1 地基）。
> **默认策略（v3）**：Phase 0–3 **不动 a 槽**（零风险拿数据）；a 槽与 Android 专属分区**可事后回收**给 Linux
> （Phase B，见 §9）——用户已定 “**a 槽 Android 可以不要**”，回退靠 `backup/stock-259/` + EDL 全量包而不是槽位常驻。

---

## 0.0 开工前必填的单元参数（全文唯一随设备变化的部分）

| 变量 | 含义 | 怎么取 | 已知值 |
|---|---|---|---|
| `SN` | 序列号 | `fastboot getvar serialno` | U1=`HA2ABH62`；U2=`HA2EXB0E` |
| `CAP` | 容量档 | `adb shell getprop ro.boot.hwboardid` | U1=`12+256`；U2=`16+512`（实测 `SM8750P_16+512_13`） |
| BL 锁 | 解锁状态 | `adb shell getprop ro.boot.flash.locked` | U1=0、**U2=0**（两台均已 unlocked）→ **§0.5 对 U1/U2 均跳过** |
| `BLK` | LUN0 设备 | 主线内 `ls /dev/sd*` | 通常 `/dev/sda` |
| `SECTOR` | 扇区 | `blockdev --getss $BLK` | 4096 |
| `BACKUP_LBA` | 备份表起始 LBA | `scripts/gpt-dump.sh` 打印 | U1=`61390847`；**其他单元必须现 dump** |
| `LINUX_GIB` | Linux 分区大小 | **不预设固定值**：按 `../DEVICE/README.md` §3 体量估算表定，**一次给足** | 值域见 `../DEVICE/README.md` §3.2 |
| `BAK` | 备份目录 | 命名规范见 `../DEVICE/README.md` §2.5 | `backup/${SN}-${CAP}/` |

```bash
export SN=<序列号> CAP=16+512 BLK=/dev/sda LINUX_GIB=<按 ../DEVICE/README.md §3.2 一次给足，勿预设>
export BAK="backup/${SN}-${CAP}"; mkdir -p "$BAK"
```
> 下文 `backup/new-tablet/` 一律读作 `$BAK`（保留原文仅为历史兼容）。

---

## 0. 主机侧资产（设备无关，对任一单元都成立）

> ⛔ **本表 2026-11-19 重核：三行「历史件」已不在盘，勿按路径使用**（`ls` 实测）：`out/boot-elden-vk40*.img`、
> `bootslot-b/boot_b_vk40*.img`、`out/modules-7.2.0-*.tar.gz`、`env-pass/backup-20261002/linux17-rootfs-20261002.tar.gz` **均不存在**；
> 且它们是 2026-10 的 **Alpine(musl/OpenRC) + label `linux17`** 世代，与现役根（Debian 13，cmdline `elden_root=LABEL=linux`）不同源。
> **现行路径 = `LINUX-STATE-REPRO.md`（S3 写 minbase、S6 模块、S9 `resize2fs`）+ `ZERO-TO-DESKTOP.md`。**

| 资产 | 路径 | 说明 |
|---|---|---|
| **RAM 版内核**（首次 bring-up / 手术用） | `out/boot-elden-vk40-ram.img` | ⛔ 作废（Alpine 期件，已不在盘）；现役可取 `out/boot-elden-vk192.img` |
| **持久版内核**（手术后用） | `out/boot-elden-vk40.img` | ⛔ 作废（同上，且 cmdline 为 `LABEL=linux17`）；现役 `bootslot-b/boot_b-minbase-labellinux-20261119.img` |
| **b 槽直启包** | `bootslot-b/{boot_b_vk40-ram.img, boot_b_vk40.img, dtbo_b.img, vbmeta_b_flags3.img}` | ⛔ `boot_b_vk40*` 作废；`dtbo_b.img`/`vbmeta_b_flags3.img` 仍在盘可用 |
| **全模块包** | `out/modules-7.2.0-debug-gba28ec16f01f-dirty.tar.gz` | ⛔ 作废（不在盘，且 7.2.0 vermagic ≠ 现役 UTS）；改用 `scripts/deploy-modules.sh` |
| **相机模块包** | `out/camera-modules-*.tar.gz` | 20 个（外科部署用；2026-11-05 实测目录不在盘，可用时以 `ls` 为准） |
| **持久 rootfs 归档** | `env-pass/backup-20261002/linux17-rootfs-20261002.tar.gz` | ⛔ 作废（Alpine 期件，已不在盘；恢复链 = minbase + `resize2fs`，见 `LINUX-STATE-REPRO.md`） |
| **Waydroid Mesa** | `~/mesa-out/mesa-vendor-26.1.8_waydroid_arm64_only.tar.gz` | 已校验 |
| **EDL 救砖** | `~/edl/qdl/build/qdl` + `~/下载/tb322fc/xbl_s_devprg_ns.melf` | 仅备用 |

### 0.1 主机侧一次性配置 — USB lifeline 自动拿地址（**每台主机做一次**）

设备的 usb0 固定 `192.168.7.1/24`，并在上面跑 `udhcpd`（`192.168.7.2–20`，**故意不发默认网关**，
否则宿主上网流量会走进平板）。主机侧建一条 DHCP 配置即可持久自动，否则要先手工 `ip addr add`：

```bash
# 接口名由 usb-gadget 固定的 host_addr 02:1e:5e:ed:e1:02 决定（跨重启稳定）
nmcli connection add type ethernet ifname enx021e5eede102 con-name elden-usb-gadget \
      ipv4.method auto ipv6.method link-local autoconnect yes
```

验证：设备起来后 10 s 内 `ip -4 addr show enx021e5eede102` 拿到 `192.168.7.9/24`，
`ssh root@192.168.7.1` 直接可进。若拿不到地址，先在设备侧确认 `pgrep -af udhcpd`
（Debian 根的 busybox 有 applet 无符号链接，靠 `/init` 的 `usb0_dhcp()` 回退调用，见 `PITFALLS #430`）。

> ⛔ **不得沿用任何其他单元的 GPT 二进制**（`backup/gpt/gpt_*_device.bin` 是 234 GiB 档的）——
> 容量不同而写旧表 = bootloop/不可启动（已有先例记录）。**每单元现 dump、现生成。**

---

## 0.5 Phase −1 — BL 解锁（**仅未解锁单元**，先于 Phase 0）

### ★ 权威顺序（2026-10-03 定稿；先读这段，下面的 A/A3/B/D 均为备选/历史）

**解锁不是目标，是 fastboot 迭代便利**：写分区/写 GPT/自签 boot 走 EDL（`qdl`）**不需要解锁**；
只有 `fastboot boot`（零写盘 RAM 验收）/ 切槽 / 高频迭代 boot_b 才需要解锁（**备份不靠解锁**：本 ABL 无 `fastboot fetch`，见 §2.1）。
→ 所以：**任务只是采集/dump 的单元，保持 locked，不要为了「解锁」去折腾。**

**四代（TB322FC）解锁 = 一个版本门问题，没有第二条路。** 逐条按此走，别从签名文件开始猜：
（同一路已在**两台单元各自实测成功**：U1 `HA2ABH62` 2026-08-16、U2 `HA2EXB0E` 2026-10-03）

> **当前状态（勿再走 §0.5）**：U1、U2 均已解锁（`flash.locked=0`，实机核验 2026-10-03）。本节仅对**新到货的 locked 单元**适用。

```
0) 判版本门   adb shell getprop ro.build.display.id
     ≤ 1.1.11.073 / .076   → 解锁命令存在 → 跳到 3
     1.1.11.120            → ⛔ TRAP（显示成功但回滚）→ 先降级
     1.5.x（229/259/C16）   → 通道被堵 → 先降级           ← U2 本次即此路
1) 拍 locked 基线   scripts/bl-preunlock-evidence.sh <SN>   ← 擦机前唯一机会（Widevine L1 等）
2) 全量降级 1.1.11.073（用户操作 LTBox Simple Flasher，或 qdl 全 LUN）
     ★ 必须含 GPT（只写内容 = 版本布局错配→卡 logo）；只用 lolinet/官方包（4PDA 改包改 SN/bootload_sn，变砖）
     ★ Gen4 无 rollback-index 保护 ⇒ 降级安全；包在 ~/文档/TB322FU_ZUXOS_1.1.11.073/image/
3) 保持 fastboot、**中间不重启**：fastboot flash unlock sn_<64hex>.img（073 上可省）→ fastboot oem unlock
     → 屏出菜单 = 判定通过 → 音量下×2 + 电源确认（★ 擦 /data，不可逆）
4) fastboot flashing unlock_critical（又出一次菜单；`flashing unlock` 此 ABL 不认）
5) 校验 + 回填：getvar unlocked=yes / oem device-info 两个 true；flash.locked=0、verifiedbootstate=orange；
               重测 Widevine 回填 GAPS Q1/Q5
停手条件（任一即停，**不重复刷**）：Download is not allowed on locked devices / Unlock command not allowed /
   `oem unlock-go` 报 OKAY 但 getvar unlocked 仍 no（= 中了 .120 类 trap）
```

⇒ **已判死、不必再试**：四代 **1.5.x** 上的**任何** sn.img（官网申请 / 三代免签模板 / 第三方签名服务）——四代 ABL 换了内嵌 key 且不发公钥。
⇒ **动手前先查本地既有结论**（见 `PITFALLS` #87；复盘 `archive/topics/复盘-2026-10-03-BL解锁.md`）。

<details><summary>以下为历史备选路（A / A3 / B / D）与官方申请细节，保留作参考；已不走</summary>

> 判据：`adb shell getprop ro.boot.flash.locked` = `1`（或 `ro.boot.vbmeta.device_state=locked`、`verifiedbootstate=green`）→ 未解锁。
> **为什么要动它**：G1 要 `fastboot boot|flash boot_b|dtbo_b`；走官方途径时锁定态一律拒绝。
> **但「必须先解锁」并不成立** —— 取证见 `archive/topics/UNLOCK-BLOB-FORENSICS-2026-10-03.md`：
> ① 原厂 259 的 **AVB 主链就是谷歌公开的 AOSP testkey**（`avbtool info_image` → pubkey sha1 `2597c218…`）
>    ⇒ 自签 `boot`/`vbmeta` 本就被 ABL 认可；② `qdl` 走 EDL 写分区**不看 lock 位** ⇒ **G1 可以不等解锁**（路 C）。
> 解锁标志链用的是 **Lenovo 自签证书**（serial `804940DE79164B1A`，**不是**谷歌 key），但三代实物证明
> **SN 明文在偏移 `0x2048`、不在签名覆盖范围内 → 改 8 字节即可自造解锁文件**，无需申请（路 A）。

| 路 | 做法 | 依据 / 风险 | 优先级 |
|---|---|---|---|
| **A 自造解锁 blob** | 模板改字段：**A1** `0x2048` 写 `ro.serialno`（三代工具箱原法）· **A2** 改 `Bootloader_SN Part1+Part2`（= 本机 `ro.boot.bootload_sn` 两段 32 hex；本技能早前记录法，见 `PITFALLS` #83） | 零成本、失败不改设备状态；**四代 1.5.x 已实测无效**（ABL 换 key + 高固件不开放解锁命令） | ⛔ **已判死**（仅对 ≤1.1.11.073 或三代机有意义） |
| **A3 第三方签名 blob** | `backup/HA2EXB0E-16+512/sn-neko-zuxos.img`（356 B，`lenovobl.neko.ink` 选 **ZUX OS** + 本机 64 位 `Bootloader_SN`）→ `flash unlock` → `oem unlock` | 结构自洽、SN 绑定正确，但 **2026-10-03 实测 `oem unlock` 在 259 上被拒**（离线 18 组合验签全败 ⇒ 四代 ABL 换 key）。取证 §5 | ⛔ **已判死**（不再买/不再求） |
| **B 官网 `sn.img`** | 见 ② | 要账号/大陆邮箱/审核；1 号·年 3 台；**与 A3 同一道门 ⇒ 1.5.x 上同样无用** | ⚪ 仅旧固件（≤.073/.076）才值得申请 |
| **C 不解锁，走 EDL** | `~/edl/qdl/build/qdl` + `xbl_s_devprg_ns.melf`（`fastboot oem edl` 进 9008） | 写分区/写 GPT 不受 lock 位限制；AVB 用 testkey 自签即被接受。**管线已就绪（2026-10-03 验证全绿）**：`scripts/build-locked-chain.sh`（从本单元 stock dump 自动读参数 → testkey 重打全链：vbmeta_b 顶层 2597c218 + chain boot:3 + recovery:1/vbmeta_system:2 原样 + 14 条原厂 props；`--follow_chain_partitions` 验证全绿）。⚠ **现有 `bootslot-b/` 的 fc1e3b33 自造密钥链不适用 locked**（green 态过不了 root-of-trust），必须用本管线重新生成 | ✅ **保留资产**（locked 单元/回锁场景；U2 已不需要） |
| D 社区「免解重签包」 | `restore-259/重签包/`（**第三方改过的 `abl`**，与原厂差 229109 B） | 引第三方闭源引导器，与「只用自己引导链」冲突；只给 root 不给 fastboot 写权限 | ⛔ 应急 |

> ★ **2026-10-03 实测结论（U2/HA2EXB0E）：实际走通的是「降级路」——第 5 条**。
> 1.5 高版本（259/Android16）下第三方 blob 的 `oem unlock-go` 失败（四代 ABL 换 key）；
> **线刷降级到出厂 `TB322FU_ZUXOS_1.1.11.073`（Android15）后，直接 `fastboot oem unlock` 一次成功**（无需 sn.img）。
> `getvar unlocked: yes`、`oem device-info: Device unlocked=true / critical unlocked=true`（orange）。
> 代价：解锁+降级擦 `/data`、Widevine L1→L3。详见 `PITFALLS` #86。
> **路 C 管线仍保留**（`scripts/build-locked-chain.sh`，对未解锁单元或将来回锁场景有用；U2 已不需要）。

**A 路生成命令**（SN 现读、不写死；模板来自本地 `y700四代工具/解BL/Y700 三代解锁工具箱by某贼.zip`）——⚠ 四代 1.5.x 已实测无效，仅对 ≤1.1.11.073 或三代机型参考：

```bash
SN=$(adb -s <SERIAL> shell getprop ro.serialno | tr -d '\r'); B=backup/${SN}-16+512; mkdir -p "$B"
unzip -p "y700四代工具/解BL/Y700 三代解锁工具箱by某贼.zip" bin/res/sn.img > "$B/sn-selfgen.img"
python3 - "$B/sn-selfgen.img" "$SN" <<'EOF'
import sys
p, sn = sys.argv[1], sys.argv[2].encode()
d = bytearray(open(p,'rb').read()); d += b'\0' * (0x2048 + len(sn) - len(d))
d[0x2048:0x2048+len(sn)] = sn
open(p,'wb').write(d); print('SN@0x2048 =', sn.decode(), 'size', len(d))
EOF
```

以下 ①→⑤ 为官方（B 路）与通用校验步骤；**A 路只把 `sn.img` 换成 `sn-selfgen.img`**。

### ① 不可逆项先拍证（纯读，零风险；解锁会永久改变下面几项）

```bash
scripts/bl-preunlock-evidence.sh <SN>     # 落盘 backup/<SN>-<CAP>/pre-unlock/，并打印申请表要填的两项
```
采集内容：全量 `getprop`、`/dev/block/by-name`、传感器清单、`settings`、**Widevine 级别**
（`sys.lenovo.widevine_security_level`，本机现 **L1**；解锁后预期永久降 L3，这是 `GAPS` Q1/Q5 的「标准答案」）。

### ② 官网申请 sn.img（需你的联想账号 + 大陆邮箱，助手不能代办）

| 项 | 值 / 说明 |
|---|---|
| 入口 | **https://www.zui.com/iunlock**（联想平板解锁唯一官方入口；实测可直连） |
| 表单 | 序列号 SN（8 位，= `adb shell getprop ro.serialno`，也见 fastboot 屏显 `SERIAL NUMBER`）+ **ZUX OS 必填** `Bootloader_SN`（= `getprop ro.boot.bootload_sn`，64 位 hex） |
| 限额 | 1 账号 / 年 3 台；每日额度有限（社区口径：0 点后申请成功率高）；**Gmail 可能收不到附件** |
| 产物 | 审核通过邮件附件 `sn.img` → 存 `backup/<SN>-<CAP>/sn.img`（**一机一码、可重复使用，永久保留**） |

### ③ 解锁（你按键，命令逐条给；**勿批量**——PITFALLS #1）

```bash
mv <邮件下载目录>/sn.img backup/<SN>-<CAP>/ && cd backup/<SN>-<CAP>/   # 路径不含中文
cd /home/xuqianhui1001/y700-elden && adb -s <SN> reboot bootloader      # 或关机后 音量下 + 电源
fastboot getvar all | grep -iE "serialno|unlocked|secure|product"       # 核 DEVICE STATE - locked
fastboot flash unlock sn.img                                            # ⚠️ OKAY 只代表「传输被接受」，不代表验签通过
fastboot oem unlock-go                                                  # ★真正的判定在这里；屏显菜单：音量键选 UNLOCK，电源键确认
```
→ 设备自动重启 + 全盘擦除 + 加密重启，**约 3–5 分钟，全程勿拔线**。
（`fastboot flash unlock` 的目标在分区表里没有对应条目，由 ABL 特殊处理 —— 属正常，见 `backup/<SN>-*/pre-unlock/by-name.txt`。）

### ④ 校验 + 副作用回填

```bash
fastboot getvar unlocked                 # yes（或屏显 DEVICE STATE - unlocked）
adb shell getprop ro.boot.flash.locked        # 0
adb shell getprop ro.boot.verifiedbootstate   # orange
adb shell getprop sys.lenovo.widevine_security_level   # 记录新值，回填 GAPS Q1
```
副作用（登记用）：保修失效 / FOTA 不可用 / 开机解锁警告 / Widevine L1→L3 / TEE 类（指纹支付、银行 App）受影响。
**a 槽系统与 `abl` 分区内容不变**（只写 unlock 标志 + 擦 `/data`）→ 不影响 Phase 0–3；root 需重做（`env-pass/`）。

### ⑤ A/B 两路都被挡下时（新版屏蔽解锁指令，1.5 系已知风险）

失败特征串（来自本项目 EDL 技能）：**`Download is not allowed on locked devices`** = ABL 版本较新/不认此 blob → 先降级再试。
`fastboot flash unlock` 报 unsupported / 无响应 → **不为解锁停摆**：直接转 **C 路（EDL）**推 G1
（写分区、写 GPT、写自签 boot 都不需要解锁标志）。若确实要 fastboot 写权限，再回退旧版 ZUXOS
（`restore-259/` + `qdl` + `xbl_s_devprg_ns.melf`）后重试 A/B。资产均已在项目内，不额外下载。

---

</details>

## 1. Phase 0 — 信息采集（Android + fastboot）

```bash
adb devices
adb shell getprop | grep -iE 'hwboardid|ro.product.name|ro.build.fingerprint|ro.boot.hardware'
adb reboot bootloader
# 逐条执行（本机 fastboot 讨厌批量）
fastboot getvar current-slot
fastboot getvar unlocked
fastboot getvar product
fastboot getvar partition-size:boot_b      # 期望 0x6000000 (96 MiB)
fastboot getvar partition-size:dtbo_b      # 期望 0x2000000 (32 MiB)
```
记录 build fingerprint / hwboardid / serialno，**当场写入 `../DEVICE/README.md` 台账**（填 §0.0 的 `SN`/`CAP`）。
本 runbook **不要求**特定容量档；确认是 `TB322FC_SM8750P_*` 即可继续。

---

## 2. Phase 1 — 备份（b 槽原厂分区 + GPT）

### 2.1 备份将被覆盖的 b 槽分区（**必做**）

> ⚠️ **本机 ABL 不支持 `fastboot fetch`** ⇒ 任何「先 fetch 备份」的旧配方都是错的（会留 0 字节文件而让人以为已备份）。
> 证据正文（报错全文、fastboot 版本、三次复现与用户原话）= **`PITFALLS #290`**
> → `PITFALLS/sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md`。

三条可行路径，按代价排序：

```bash
mkdir -p "$BAK"
# A) 官方线刷包解出（最省事；TB322FU_ZUXOS_* 包内 boot.img/vbmeta.img 即 a/b 槽同源镜像）
#    → 解包后按槽语义复制为 boot_b.img / dtbo_b.img / vbmeta_b.img
# B) 设备已在 mainline Linux（或 rooted Android）：设备侧 dd 后取回
ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/boot_b   of=/tmp/boot_b.img bs=1M;                       dd if=/dev/disk/by-partlabel/dtbo_b   of=/tmp/dtbo_b.img;                       dd if=/dev/disk/by-partlabel/vbmeta_b of=/tmp/vbmeta_b.img; sync'
scp root@192.168.7.1:/tmp/{boot_b,dtbo_b,vbmeta_b}.img "$BAK"/     # 设备无 ssh 时用 tar 经串口/usb0 取
# C) EDL(9008) 读回（唯一能备份「未起 Linux 且已刷过」的槽的手段）
#    qdl/edl 的 read 子命令，或 Firehose 分区表里按 LUN/扇区直读
```
（a 槽不动，无需备份。b 槽原厂三件套是本 runbook 的**唯一回退手段**，必须先取；**取完用 sha256 记档**。）

### 2.2 GPT dump（需先 RAM 启动 mainline，见 Phase 2）

在 Phase 2 设备进入 mainline 后执行：

```bash
scp scripts/gpt-dump.sh root@192.168.7.1:/tmp/
ssh root@192.168.7.1 'PREFIX=/tmp/gpt-new sh /tmp/gpt-dump.sh'
scp root@192.168.7.1:/tmp/gpt-new-primary.bin "$BAK"/gpt_main0.bin
scp root@192.168.7.1:/tmp/gpt-new-backup.bin  "$BAK"/gpt_backup0.bin
```
校验：`python3 scripts/gpt-surgery-tb322fc.py list --main "$BAK"/gpt_main0.bin --backup "$BAK"/gpt_backup0.bin`
→ 应看到 16 个分区、free slots 16–31，并打印**本单元的** `backup_lba` 与 `userdata` 大小
（256G 档 `userdata` ≈ 211 GiB；512G 档 ≈ 470 GiB —— **以实际输出为准，不预设**。

---

## 3. Phase 2 — b 槽直启（首次上机，零写盘）

> ⛔ **作废（2026-11-19）：本节件已不在盘、且属 Alpine/label `linux17` 世代。** 下方 `bootslot-b/boot_b_vk40-ram.img`、
> `bootslot-b/boot_b_vk40.img` 与 `out/modules-7.2.0-*.tar.gz` 全部 `ls` 不到 ⇒ 照跑必失败。
> **替代件（现役现盘）= `bootslot-b/boot_b-minbase-labellinux-20261119.img`（vk192 核/DTB/initrd，cmdline `elden_root=LABEL=linux`）**；
> 手册改读 `LINUX-STATE-REPRO.md`（S1–S9 现链）与 `ZERO-TO-DESKTOP.md`。以下原文仅存档。
>
> ⚠️ **两种「RAM 启动」不得混（详见 `PITFALLS` #92/#93）**：本 Phase 的「RAM 版」= 纯 RAM 变体（无桌面/会话服务，`findmnt /`=`rootfs`），只做硬件/引导首验；**功能/服务级验收（桌面、PipeWire、蓝牙音频、Waydroid）必须用持久根**（Phase 4/5）。

只覆盖 **b 槽**（原厂已备份）：

```bash
cd ~/y700-elden
fastboot --set-active=a
fastboot flash dtbo_b   bootslot-b/dtbo_b.img
fastboot flash boot_b   bootslot-b/boot_b_vk40-ram.img
fastboot flash vbmeta_b bootslot-b/vbmeta_b_flags3.img
fastboot --set-active=b
fastboot reboot
```
**期望**：设备自己进 mainline（~9s），`ping 192.168.7.1` 通、`ssh root@192.168.7.1` 进、
`findmnt /` = `rootfs`（RAM）。此时 `dmesg | head` 应显示 Adreno/NT36536 等。

> ⚠️ **`fastboot boot` 跳过 flash 时会卡 logo**：stock `dtbo_a/b` 含 76 个 Android overlay，`fastboot boot` 时 ABL 会把它合并进内核 DT → 模型/面板不匹配 → 卡联想 logo 后回 fastboot。
> 所以**要么按上面刷 blank `dtbo_b`，要么先用 `fastboot flash dtbo_b out/dtbo-dummy.img`**（2026-10-03 U2 实测）。
> ⚠️ 每次 b 槽启动失败 ABL 会把 `boot_b` 的 `tries_remaining` 扣 1（`scripts/slot-attr.py show`）；扣到 0 则 b 被标 UNBOOTABLE。b 槽能稳定启动后跑一次 **`python3 scripts/slot-attr.py mark-successful b`**（把 `succ=1`/`retry=7` 写回 GPT），否则反复调试会把 b 槽试到不可启动。

**失败**（回 fastboot，不是砖）→ 回退：
```bash
fastboot --set-active=a
fastboot flash boot_b   "$BAK"/boot_b.img
fastboot flash dtbo_b   "$BAK"/dtbo_b.img
fastboot flash vbmeta_b "$BAK"/vbmeta_b.img
fastboot reboot
```

**验证清单（此步就要过 = G1 验收矩阵的硬件部分）**：显示/触屏、SSH、WiFi（若要）、CPU/温度、`ls $BLK*`、**`dmesg` 里原厂固件加载（ADSP / WCN / GPU zap / 触屏 FW）无失败**。
OOB 串口：`bash scripts/serial-run.sh 'uname -r; id'`。

> ★ **持久根（Phase 4/5）熄屏稳定性**：**未解 / 间歇性**。根因已锁定为单模块 **`cambistmclkcc-sm8750`**（相机 BIST MCLK 时钟控制器）× DT 电源域耦合（H1/D1/D2/H2 四种改法均未根治）；**无相机模块态安全**。
> **★ 2026-10-19 口径更正**：「相机模块在位 ⇒ 熄屏必掉电」**不是绝对的** —— vk127（7.3 线）完整相机栈在位 + 真实熄屏 **41 发存活**，致死只在 vk64（7.2 血统）复现过（n=2:1死1活），suspend 已被能力级排除（`CONFIG_SUSPEND=n`）⇒ 待 N5b 扩样定性；下面的规避步骤仍作为**默认安全策略**保留，但做相机常驻类实验时不必因「必然掉电」而放弃（证据 `archive/20261219-reports-old/q24-suspend-hypothesis-excluded-20261019.md`）。**★2026-11-14 作废其中的 `idle-delay=0` 一条**：Q24「相机 + 熄屏 ⇒ 掉电」在 7.2→7.3 切主线时已定性解决（`TASKS/README.md` §5 Q24 = 根因指名「7.2 缺 skip retention by default」，运营线 8/8 无坏发），继续禁空闲熄屏属**文档错位遗留**（本条旧文本被当成现行策略，实际已无依据），并直接造成「空闲不熄屏」被误当 bug 排查（同狱 `TASKS/sessions/2026-11-14-T20-电源键不熄屏.md`）。现行口径：**`idle-delay` 恢复用户值（默认 300 s）**；仍保留不自动加载相机模块（`elden_nocamera=1`），相机常驻实验仍按 Q24 的取证纪律单独开窗口。样本数/实验矩阵以 `../TASKS/README.md` §5 Q24 与 §1 G1-22/G1-33 为准（本文件不维护状态）。
> 规避（旧内核/未确认时用）：
> ```bash
> # 持久根上（拿到 phoc 的 session bus 后）
> DBUS_SESSION_BUS_ADDRESS=$(tr '\0' '\n' </proc/$(ps -eo pid,args|awk '/[p]hoc -v/{print $1;exit}')/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p') \
>   gsettings set org.gnome.desktop.session idle-delay 0
> ```
> 并把它（或 phosh caffeine 常开）写进 `scripts/start-desktop.sh`，随 rootfs 归档固化。
> ⚠️ **不要在只能靠 SSH 进入的持久系统上做“把 idle-delay 改成 10”这类实验**——会直接把自己锁在外面。

---

## 4. Phase 3 — GPT 手术（从 mainline 写 UTC LUN0）

先 **dump GPT**（§2.2），然后在主机生成新 GPT：

```bash
cd ~/y700-elden
# 容量值域见 ../DEVICE/README.md §3.2（一次给足）；输入必须是本单元自己的 dump
python3 scripts/gpt-surgery-tb322fc.py build \
  --main "$BAK"/gpt_main0.bin \
  --backup "$BAK"/gpt_backup0.bin \
  --out-prefix "$BAK"/gpt_new --linux-gib "$LINUX_GIB" --linux-name linux17
```
把产物送进设备并写入（**主表 seek=0；备表 seek=backup_lba，值由 `list` 打印**）：

```bash
NEW_BLBA=$(python3 scripts/gpt-surgery-tb322fc.py list --main "$BAK"/gpt_new_main0.bin | sed -n 's/.*backup=\([0-9]*\).*/\1/p' | head -1)
scp "$BAK"/gpt_new_main0.bin   root@192.168.7.1:/tmp/
scp "$BAK"/gpt_new_backup0.bin root@192.168.7.1:/tmp/
ssh root@192.168.7.1 "dd if=/tmp/gpt_new_main0.bin   of=$BLK bs=4096 seek=0          conv=notrunc; \
                      dd if=/tmp/gpt_new_backup0.bin of=$BLK bs=4096 seek=$NEW_BLBA conv=notrunc; \
                      partprobe $BLK; ls -l /dev/disk/by-partlabel/"
```
**回读校验**：再 dump 一次并 `list`，确认 `linux17` 末扇区 = `last_usable`、CRC 自检通过。

> ⚠️ **Android 侧后果**：`userdata` 变小后里面的 f2fs 仍自认大容量 → a 槽首次启动会 bootloop。
> 两条出路（按“a 槽可弃”新前提）：
> - **A（默认）不保留 Android**：不管 a 槽，直接当纯 Linux 机用；回退 = `backup/stock-259/` + EDL 全量刷。
> - **B 暂时保留 a 槽**（Q5 真机对照取证期间需要；主体已于 2026-10-11 采完）：`fastboot erase userdata && fastboot erase metadata` 重建 `/data`。
>   先例：U1 手术后重建 `/data` 146.4 GiB + FBE 正常（`archive/topics/复盘-2026-09-30-日.md`）。
> **无论 A/B：真机对照取证主体已于 2026-10-11 采自 U2 a 槽（产物/剩余项见 `../TASKS/README.md §5` Q5）；覆盖 a 槽前只需核对该处剩余人工项。**

---

## 5. Phase 4 — 建根分区（fs label 必须 `linux`）并部署系统

> ⛔ **2026-11-19 改写口径**：`linux17` 只是 **GPT 分区名**；现役 boot cmdline = `elden_root=LABEL=linux`、fstab 也用 `LABEL=linux`
> ⇒ **fs label 必须是 `linux`**，写成 `linux17` 装完起不来（同源事故见 `DEVICE/README.md` §1.1）。
> ⛔ 本节旧版「解 `linux17-rootfs-20261002.tar.gz` + `out/modules-7.2.0-*.tar.gz`」的**两个归档都不在盘**（Alpine/musl 世代），
> 已删；现行步骤 = `LINUX-STATE-REPRO.md` S3（EDL 写 minbase ext4）→ S6（模块 = `scripts/deploy-modules.sh`）→ S9（`resize2fs` 扩到目标容量）。

在 RAM 版 mainline 里：

```bash
ssh root@192.168.7.1
# 1) 格式化新分区（PARTLABEL 只是 GPT 名；**fs label 必须 = linux**）
mkfs.ext4 -L linux /dev/disk/by-partlabel/linux17
mkdir -p /mnt/new && mount /dev/disk/by-partlabel/linux17 /mnt/new
```

> ⛔ **历史（Alpine 期，已不可执行）**：旧版此处先 `scp env-pass/backup-20261002/linux17-rootfs-20261002.tar.gz`
> 再 `tar xzf … -C /mnt/new`，以及 `scp out/modules-7.2.0-debug-gba28ec16f01f-dirty.tar.gz` + `depmod -b /mnt/new 7.2.0-…`。
> 两个件均不在盘，且 7.2.0 vermagic ≠ 现役 UTS ⇒ **改用 `bash scripts/deploy-modules.sh`（自动取当前 KV）**。

---

## 6. Phase 5 — 切持久镜像（b 槽直启，固化成"开机即 Linux"）

```bash
cd ~/y700-elden
fastboot --set-active=a
fastboot flash boot_b bootslot-b/boot_b-minbase-labellinux-20261119.img   # 现役持久件（vk192 核，cmdline LABEL=linux）
fastboot --set-active=b
fastboot reboot
```
> ⛔ `bootslot-b/boot_b_vk40.img`（旧版此处引用的名字）已不在盘，勿再引用。
**期望**：自己进 Linux，`findmnt /` = `/dev/sda17`（或新分区号），Phosh 桌面自启。
之后改内核不再需要 fastboot：`scripts/flash-b.sh out/boot-elden-vkNN.img --reboot`。

---

## 7. Phase 6 — 接力主线任务的验证清单

| 项 | 命令 | 期望 |
|---|---|---|
| 内核 | `uname -r` / `cat /proc/version` | 以镜像内嵌 `LOCALVERSION=-vkNN` + `vkNN.manifest` 为准（vk42 起 uname 与版本名分离） |
| 模块 | `lsmod \| wc -l` | 模块可加载（1484 个在手） |
| 显示 | `ls /dev/dri`；Phosh 起来 | card0/renderD128 |
| Waydroid 图形 | 部署 `~/mesa-out` 包 + `waydroid session start` | SurfaceFlinger running（Mesa 26.1.8） |
| Waydroid 网络 | `waydroid status` 的 IP | 不再是 UNKNOWN（vk40 已含 netd IPv6/XFRM） |
| 相机 | `v4l2-ctl --list-devices` + `media-ctl -p` | media0 + video0-16 + subdev |
| 音频 | `amixer -c0 cset numid=8 on; speaker-test` | **✅ 出声已验收**（G1-4，vk43+）；裸 ALSA 默认路由 `scripts/audio-alsa-init.sh` |
| 温控 | `scripts/thermal-watch.sh`（主机推） | trip 70/82/90/105 |
| 基准 | `bash scripts/bench-run.sh`（G1-8） | 出 CPU/GPU 分数 |

---

## 8. 迭代快环（kexec / 模块热载 / Linux→fastboot）

> 2026-10-04 起。目标：把「改一行驱动 → 重启 → fastboot」从 20–40 min 压到 30 s–2 min。
> 统一入口 **`scripts/iterate.sh`**。~~（根目录 `build.sh`/`pack.sh`/`cycle.sh` 为兼容保留）~~ —— **作废（2026-11-20 批二标注）**：这三个旧 cd 包装脚本已删除，不再存在（`INDEX.md` §4）。

| 环 | 命令 | 何时用 | 代价 |
|---|---|---|---|
| **0 模块热载** | `scripts/iterate.sh mod <driver-dir>` | 改的是 `=m` 驱动的 `.c`/寄存器序列 | **~30 s，不重启** |
| **1 DTB** | `scripts/iterate.sh dtb --boot` | 改 DTS（pinctrl/regulator/面板时序） | `make dtbs` 秒级 + `--boot` ~1 min（**kexec 不传 DT**，见下） |
| **2 内核** | `scripts/iterate.sh kernel` | 改 `=y` 代码 / 新补丁 | 全量编译（ccache 暖后复用）+ kexec ~2–5 min |
| **3 RAM 兜底** | `scripts/iterate.sh ram` | 零写盘取证 / 回退验证 | fastboot boot（**需主机 USB**） |

**前置（一次性）**：应用模块化片段，否则环 0 不可用。模块化是**两层**，两层都要应用
（只应用 v1 = 半模块化：TF/MMC/QRTR 等仍是 `=y`）——
```bash
FRAG="patches/fragment-modular.config patches/fragment-modular-v2.config" \
  SNAP=patches/config-vk163-modular-v2-20261026 \
  bash scripts/apply-kernel-fragment.sh
bash scripts/check-modular-config.sh        # 门禁：锚点不回退 / olddefconfig 幂等
bash scripts/iterate.sh kernel --boot       # 全量重编一次；此后驱动改动走环 0
```
- 树默认 = `patches/current-tree`（2026-11-05 起 = `build/daily`；旧值 `build/vk151` 已随资产清理归档，见 `RESOURCES/README.md` §3 B1），`KDIR=` 可覆盖；脚本会打印实际用的树。
- 片段逐条符号取值会被核对（`DRIFT` 行 = 被 bool 子项/依赖拉回，属既定行为，见 `PITFALLS #162`）。

**kexec 热重载**（`--kexec`，kernel 默认；**⚠️ 本机已定论不可用**）：
- ⚠️ **根因/结论口径见 `../TASKS/README.md` §4**（2026-10-08 定位 = `device_shutdown()` 内 `cpufreq_suspend()` × 设备 `.shutdown()` 遍历多触发叠加掉电；唯一可靠规避 = 整段跳过 device_shutdown，但目标内核仍引导失败）。
  **日常改用 `--boot`（fastboot 零写盘）/ `--flash`。**
- ⚠️ **DTB 不能走 kexec**：`kexec_file_load(2)` 无 DTB 形参，新内核 FDT 由**运行内核的 live DT** 重建
  （`drivers/of/kexec.c: of_kexec_alloc_and_setup_fdt`）⇒ `--dtb` 是空操作，`iterate.sh dtb` 环经 kexec 不成立。
- 前置已就绪：内核 `CONFIG_KEXEC_FILE=y`（`KEXEC_SIG` 关）、设备 `kexec-tools 2.0.32`。
- 关键约束：**只能喂未压缩 `Image`**（`Image.gz` 不行）；`scripts/kexec-boot.sh` 已处理。
- 先验安全：`scripts/kexec-boot.sh --load-only`（只加载不切换）；失败时当前内核照常运行。
- **kdump 崩溃转储（D23 A 案，2026-12-01 主机侧备料完成、待上机）**：上面的 kexec 热重载本机不可用，但**同机制的 `kexec -p` crash 内核**是另一回事（不靠 `device_shutdown()`，由 panic 路径进入），它才是无人值守可存盘的取证通道。一条链 = `scripts/d23-kdump-run.sh`（默认 `--dry-run` 只打印命令序列；`--go --phase deploy` 投放+装包+`kdump-config load`，`--go --phase trigger` 触发 panic 并回读 `/var/crash`），零写盘件 = `out/boot-elden-vk199-crashkernel.img`（vk199 的 cmdline-only 派生，只加 `crashkernel=512M`）。**本版本 kdump-tools 没有 `KDUMP_SAVEDIR`/`KDUMP_KERNELVER`/`KDUMP_IMMEDIATE_REBOOT` 三个字段**（真字段 = `KDUMP_COREDIR`/`KDUMP_FAIL_CMD`），产物默认也不叫 `vmcore` 而是 `dump.<ts>.dumpfile` —— 字段名与产物名的逐字出处、PASS/否证判据、以及「测不到就直接关闭 D23」的四条写死条件，见 `archive/20261219-reports-old/d23-kdump-prep-20261201.md`。
- 首测务必用**与运行内核同源（同 config、同 `LOCALVERSION`）且已知可启**的内核，并保留 `fastboot boot` 作为带外回退。
- 取证与根因分析：`archive/topics/KEXEC-2026-10-05.md`。

**Linux → fastboot**（必要时）：
- **主路径 = `ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'`**（★2026-11-24 实机：systemd 257 移除了 reboot 位置参数，旧写法 `Too many arguments.` 且不动设备）（`PITFALLS` #712，2026-11-23 同启动内对照实测：**不需要** vendor-reset 钩子，无钩子的 vk192 上 ~21 s 进 fastboot）。唯一实现 = `scripts/lib-soft-bootloader.sh`（`scripts/to-fastboot.sh`、`slot-switch.sh`、`q26-recheck.sh`、`arm-window-hunt.sh`、`n5b-vk64-death-rate.sh` 都 source 它）。
- ⛔ **作废（2026-11-24，`PITFALLS` #712）**：2026-11-19 那条「现役 vk192 无 vendor RESTART2 钩子 ⇒ 软路径不存在、白等 90 s」是**错的**（旧判据只看 kallsyms 静态事实 + 工具 fail-closed 从未真发命令）。仍成立的两小点：`cycle.sh --soft`（sysrq-b 暖复位）不落 fastboot、`cycle.sh --fastboot`（misc BCB）ABL 不认（`PITFALLS` #65/#66）；`eldroid-bootctl` 已随 Alpine 根退场（现役根无 python3）。
- **软路径真失败 ⇒ 手工**：长按电源 10 s 断电 → 音量下 + 电源进 fastboot。
- `scripts/to-fastboot.sh --flash <img>` 仍可用（先在 Linux 内 `dd` 写 boot_b 再重启，无需主机 fastboot 参与写盘）；`--boot` 不推荐。

**每条 boot 镜像都有 manifest**：`out/boot-elden-<ver>.manifest`（内核/DTB/config/ramdisk 哈希 + cmdline +
`mkbootimg` argv + 两个 git HEAD），解决「vk49 打包命令丢失」。构建即生成，应随提交进 git。

---

## 9. 回退（任一步）

| 目的 | 命令 |
|---|---|
| 回 stock Android | `fastboot --set-active=a; fastboot reboot`（a 槽全程未动）= 回 G2-S0 |
| 恢复 b 槽原厂 | `fastboot flash boot_b/dtbo_b/vbmeta_b "$BAK"/*` |
| 恢复原 GPT | `dd` 写回 `"$BAK"/gpt_{main0,backup0}.bin`（主 seek=0、备 seek=**本单元** `backup_lba`） |
| 救砖 | EDL：`~/edl/qdl/build/qdl ~/下载/tb322fc/xbl_s_devprg_ns.melf ...`（见 `restore-259/README.md`） |

---

## 10. Phase B（可选）— 回收 Android 专属分区给 Linux

> 目的：一次解决容量（而不是二次缩 `userdata`）。**仅在 G1 全绿 + 已做 Q5 取证 + EDL 备份在手时执行。**

```
可回收候选（同型号同布局，具体以本单元 GPT 为准）：
  super_a / super_b      ← 大块（原厂 system/vendor/product 所在）
  boot_a / dtbo_a / recovery_a / vbmeta_a
  metadata / misc / oemdrv 类本地数据分区
不可动：xbl* / abl* / tz* / hyp* / modem / ddr / 安全存列（Q6/SOTP）—— 动=砖
流程：先 `list` 导出全表 → 生成新表 → 主表 seek=0 + 备表 seek=backup_lba → **读回 md5 与分区表校验**
回退：写回本次 dump 的 `"$BAK"/gpt_{main0,backup0}.bin`；最坏 EDL（`~/edl/qdl/build/qdl` + `~/下载/tb322fc/`）
```

---

## 11. 待你拍板（仅两项，均为容量/目标参数）

1. **`LINUX_GIB` 具体值**：上机后用 `du` 实测各组成回填 `../DEVICE/README.md` §3.1（GAPS Q7），再定；默认按上界一次给足。
2. **本次目标**：只到 Phase 2（RAM 零写盘验收）还是走到 Phase 5（持久 Linux + Waydroid）？
