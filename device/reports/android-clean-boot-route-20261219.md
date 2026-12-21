# 安卓「干净尝试启动」路线（2026-12-19，只读规划）

> 性质：**只读规划报告**。设备侧只做只读 SSH 探测（`ssh root@192.168.7.1 '…'`，全程 `cat/dd|sha256/sha256sum/command -v/qbootctl -a/systemctl is-active`），
> **零写盘 / 零刷机 / 零服务启停 / 零 apt**；主机侧零改动；**不改 SSOT、不 commit**；唯一新写本文件。
> 口径：`[实测]` = 本报告 21:4x–21:5x CST 亲手只读读数（命令在 §10）；`[文证]` = 仓内报告/脚本有行号证据；`[未证实]` = 证据不足，不得当结论。
> 承接：`TASKS/README.md` §6 `TASKS/ANDROID-COMPAT.md`（2026-11-28 裁决：G2 主路线 = **droidloom**，Waydroid 冷备）、`TASKS/GAPS.md`、`reports/android-linux-destroyed-20261218.md`、`reports/android-line-history-retrospective-20261219.md`、`reports/android-aslot-rawdump-rootcause-20261218.md`、`reports/device-capability-restore-20261219.md`、`reports/incident-20261219-mobian-rootfs-mistake.md`。

---

## 0. 回执（数字先行）

| 项 | 读数（2026-12-19 21:4x–21:5x CST，只读） |
|---|---|
| Linux 在机 | **在**：`ssh root@192.168.7.1` 通；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212）；`/etc/debian_version` = **forky/sid**；`/` = `/dev/sda17`（PARTLABEL `linux17`，193G，已用 3.9G/3%）；`dpkg` ii **1008**；`systemctl --failed` **0**；`graphical.target` **active** |
| 槽/启动链 | `qbootctl -a` = **`_b`**；`boot_b` byte6=`0x77`(active,succ=1,tries=6)；`boot_a` byte6=`0x22`(active=0,succ=0,**unb=0**,tries=4)；`boot_b` sha `d7265948…e46b41`(= vk212 回滚件)；`boot_a` sha `b428a31d…98f20`(= **原厂 Android a 槽 boot**)；`vbmeta_a` = `419e01ac…16f31`(**自签 flags1**)；`super` head512k `12c35980…`(原厂 super) |
| droidloom | **未装**（`/usr/bin/droidloom*` = 0 件、`/etc/droidloom` 不存在、`droidloomctl/droidloomd` 不在 PATH、`droidloomd` = inactive）；宿主就绪面：`/dev/binderfs` 已挂（binder/hwbinder/vndbinder）、`/dev/dri/renderD128` 在、`adb`/`nftables`/`pkexec` = ii、**`uidmap` = 未装**、`/etc/subuid` 只有 `xuqianhui1001:100000:65536` **1 行** |
| 物料 | `out/droidloom-67/dl/` 有 `runtime-67`(sha `92ffbc8b…`) + `image-67`(sha `f46a4769…`)；**`droidloom-base-0.1.0-49` 缺**（`~/下载/` 该件不在，仅 sha 记录 `40712a6e…`） |
| 原生 Android a 槽 | **仍不完整**：12-18 已钉死 zygote 崩溃根因 = 原厂 super 的 `com.android.ondevicepersonalization.capex` 损坏；本轮实测 **super 上 20 KiB debug adb 补丁 5/5 块仍在**（+32 s 出 adb 通道），且 **E-I 的 5 段 capex 补丁现盘 = `e-i/rb`（已换 GSI 完好 capex 的状态）**（与 12-18 §7 复位叙述矛盾，见 §2.3） |
| 推荐路线 | **两级**：**A = 现行 Linux 内起 droidloom Android cell（首选，零 boot 链改动、USB 生命线全程在）**；**B = 原生 a 槽单发（备选，需用户裁决 + 物理看屏窗口，窗口内 SSH/NCM 必断）** |
| 最小第一发 | **A1–A3（全零写入）**：只读基线表 + 物料 sha 核 + 设备侧 `denial-droidloom-install.sh --check/--dry-run`；缺 `base-49` 属**主机侧**下载补齐 |
| 报告路径 | `reports/android-clean-boot-route-20261219.md` |

---

## 1. 现态核实（本轮只读实测，命令见 §10）

### 1.1 设备 Linux 侧（生命线）

| 项 | 值 | 备注 |
|---|---|---|
| SSH | 通（USB-NCM，`usb0 192.168.7.1/24`） | 21:14 uptime 14 min ⇒ 21:00 前后冷起过（21:23 `elden-sensorspd` 事故重启后再次起）`[文证]` `reports/device-capability-restore-20261219.md` §3 |
| 内核 / 根 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` / Debian **forky/sid** | 与 12-16 历史最优内核一致，根为**新根**（sid 1008 包） |
| `/` | `/dev/sda17` ext4，LABEL `linux`，PARTLABEL `linux17`，189G 可用 176G | `linux17` 仍在 = 12-18 被吞并后已重建 |
| failed / 桌面 | `systemctl --failed` = **0**；`graphical.target` active；`/dev/dri/{card0,renderD128}` 在 | 21:14 报告同值 |
| 网关/出网 | `wlan0 = 202.141.188.79/24`（captive portal `ustc-guest`）；apt 需**宿主代理 `192.168.7.9:7890`**（`/etc/apt/apt.conf.d/99host-proxy`）`[文证]` | 走路线 A 装包前必须先核代理 |
| 已知会打断安装的雷 | `elden-sensorspd` **已 disable/masked**（21:23 起会整机重启）`[文证]` | 本路线**不碰传感器服务**（§3 禁区） |

### 1.2 启动链 / Android 侧（只读读数）

| 对象 | 现值 | 参照 |
|---|---|---|
| `qbootctl -a` | `_b` | = 安全态 |
| `boot_b` | sha `d7265948…e46b41`、byte6 `0x77`(active=1,succ=1,tries=6) | = vk212 回滚件（Linux 生命线本体） |
| `boot_a` | sha `b428a31d…98f20`、byte6 `0x22`(active=0,succ=0,**unb=0**,tries=4) | = **原厂 Android a 槽 boot**（未被改过） |
| `init_boot_a` / `vendor_boot_a` / `dtbo_a` | `e8206b81…` / `326d5c32…` / `45f51790…` | 原厂（a 链除 vbmeta_a 外全原厂）|
| `vbmeta_a` | `419e01ac…16f31` | **自签 flags=1**（verity off）＝ 11-18 成功态那份；`[文证]` 它绕开 `vbmeta_system_a` hashtree 尺寸不匹配（11.25 GiB vs 5296 MiB system_a） |
| `vbmeta_system_a` | `910e013b…f7dc` | 原厂 |
| `super` | head512k `12c35980…`（= 原厂拼装件 sha `0c1b7963…`），总 23,622,320,128 B | 原厂 super |
| **super 内 debug 补丁** | **5/5 块仍在**（LBA 490538/490539/3351335/3351337/3422683 = `debug-patch/blocks/b_*.bin` 逐字节一致）`[实测]` | ⇒ 一旦起 a 槽 Android，`+32 s` 应有 `adb devices = HA2EXB0E device`（12-18 E-H 实测）|
| **super 内 capex（E-I）** | 5 段（r0 303496×2 / r1 336269×1 / r2 344850×1576 / r3 3219848×1 / r4 3243699×8）sha = **`e-i/rb/`**（`374801a5…`/`274f6e52…`/`6e85c892…`/`3f2c5f87…`），**≠ `e-i/pre/`**（`452ee561…`/`80d405c1…`/`926c70e1…`/`864b5297…`）`[实测]` | 见 §2.3（矛盾项） |
| `metadata` | `0aa4d38c…0aeb2e` | ≠ 12-18 `29b7be67…`（原厂重建件）、≠ `a4a7b81a…`（r121 写坏件）⇒ 之后又被格式化过 |
| `misc` head4k | `ad7facb2…`（全 0） | BCB 清白 |
| `rawdump` | `2d2fbe8e…bf5919` | **= 12-18 取证件同 sha**（内含 r128 的 Android GKI 6.6.118 panic dump）⇒ 从 Linux 侧**只读**可取的后验证据通道仍有效 |
| `userdata` | head8k `9f1dcbc3…3d47`（256.7 GiB） | 12-18 后由 Android recovery 双清/格式化的态 |
| `logfs` seg0 | 读到的字符串是 FAT12 引导扇区样式（`MSDOS5.0`/`BOOTMGR`），无 ABL 记录可读 | 本轮不据它判任何事（PITFALLS #703/#937：seg1+ 是出厂遗留）|

### 1.3 安卓兼容线现状（G2，`[文证]`）

- **主路线 = droidloom（R3 原生，Wayland 直出、shared-kernel）**；Waydroid（R1）**冷备**（资产留仓、不常驻、不追版本），redroid 随 R1 降级 `TASKS/ANDROID-COMPAT.md:5-16`。
- droidloom 上一份可跑记录 = **2026-12-18 装在 Denial（trixie）根**：9/9 判据 PASS（`release=67`、`droidloomctl status` → `Android is ready`、`adb devices = 10.177.0.2:5555 device`、`com.android.settings` 出窗）`archive/20261219-denial-line/denial-droidloom-20261218.md` §0。**该根已被 12-19 r140 的旧镜像覆盖事故连带清掉**（现在根 = forky/sid 新根）⇒ **droidloom 需在新根重装**。
- **原生 a 槽 Android（`TASKS/ANDROID-COMPAT.md` §3「a 槽可弃」后降为校准/可选）**：累计 **3 次 Linux 根被毁**（11-17 全量回原厂 / 11-18 `fastboot -w` / 12-18 `t2-stock-lun45.sh` + `-w`，`patch0.xml` 把 `userdata` 扩到盘尾吞掉 `linux17` 193 GiB）`reports/android-linux-destroyed-20261218.md:9-14,44-57`。
- a 槽失败链（已定因，`reports/android-aslot-rawdump-rootcause-20261218.md`）：
  1. `metadata` 根 inode 损坏（r121 a 槽启动写坏）→ `F2FS-fs (sda13): Failed to read root inode`；
  2. `vbmeta_system_a` hashtree 按 11.25 GiB 算 → `device-mapper: table: 254:7: verity: Hash device is too small (-E2BIG)`（用 `vbmeta_a` flags=1 绕开）；
  3. **zygote 崩溃**：原厂 super 的 `com.android.ondevicepersonalization.capex` 损坏 → apexd 不挂 → BOOTCLASSPATH 50 项 vs 预编译镜像按 51 项 → `NoClassDefFoundError` / `System zygote died with fatal exception` → 卡 ZUXOS 动画（无 `system_server`）。
- **12-18 五条 E 门（GPT-COVERAGE / BACKUP-SUFFICIENCY / RC-PROPAGATION / POST-STATE / HIGHRISK-REGISTRY）仍未接线**（草案在 `reports/android-line-gate-drafts-20261219.md`，`mode=plan-only`）⇒ **本路线自行内建最低限度等价检查**（§3.2）。

---

## 2. 本轮只读新发现（3 条，直接改变路线可行性）

### 2.1 droidloom 不在当前根（路线 A 需要「重装」，不是「启动」）

`/usr/bin/droidloom*` = 0 件、`/etc/droidloom` = ENOENT、`systemctl is-active droidloomd` = inactive、`/var/lib/droidloom` 未查（无意义，未装）。
**但是**宿主前置除 `uidmap` 外都在（binderfs 挂载、renderD128、adb、nftables、pkexec）；`denial-droidloom-install.sh` 注明「**supervisor 以 root 直接写 `/proc/<pid>/uid_map`，不依赖 `newuidmap`（uidmap 包可缺）**」`scripts/denial-droidloom-install.sh:29-33` ⇒ **uidmap 缺不是硬阻塞**。
真正的硬缺口 = **`droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` 不在主机**（`scripts/denial-droidloom-stage.sh:15` 的 `BASE_PKG=$HOME/下载/…` 已不存在，仅 sha 记录 `40712a6e…` 在 `reports/artifacts/droidloom-base-0.1.0-49.sha256`）。

**forky 专属已知坑（未定位，需当作停手点）**：`TASKS/ANDROID-COMPAT.md` 指针段记「droidloom 在 forky 上起不来：`droidloomctl: validate direct host Android storage: unsafe Android storage parent: /`，随后 `start-limit-hit`」；未排查项 = `/var/lib/droidloom/users/1001/data`（root:root 700）与 `/etc/droidloom/cell.json` 的 `data_dir` 校验路径、以及 `/` 属主由 1000 改 root（PITFALLS #819）。**当前根正是 forky/sid** ⇒ 该报错**可能复现**。

### 2.2 super 上的 20 KiB debug adb 补丁还在（原生 a 槽「观测通道」已就位，无需新写盘）

`[实测]` 5 个 LBA 逐字节等于 `out/android-aslot-invest-20261218/debug-patch/blocks/b_*.bin`：
`490538`（system_a build.prop）、`490539`、`3351335`/`3351337`（vendor_a build.prop）、`3422683`（vendor_a `init.qcom.usb.rc` 的 `on boot` 强制 `sys.usb.config adb`）。
⇒ 12-18 E-H 的实测「写完 → reset → **+32 s** `adb devices = HA2EXB0E device`」在**当前盘面下应可重现**，且**不需要再写任何块**即可拿到 logcat。

### 2.3 矛盾项（只报读数，不定因）：super 的 capex = E-I 成文件，不是 12-18 §7 说的「已复位回 pre」

- 读数：设备 `sda` 4K LBA `303496×2 / 336269×1 / 344850×1576 / 3219848×1 / 3243699×8` 的 sha = `e-i/rb/`（写后读回 = 换上 GSI 完好 capex 的态），**与 `e-i/pre/` 全 5 段不一致**。
- 反证：`reports/artifacts/android-aslot-invest-20261218/reset-ei.log` 尾记「OK restored r0..r4（读回 = pre）」，且 17:14 `t2-stock-lun45.sh` 全量线刷应写回原厂 super（原厂 capex = 损坏件）。
- 我**无法**用只读手段解释它（12-18 17:52 → 12-19 19:09 之间设备被恢复成「canonical GPT + forky/sid 根」的那一段**在仓内没有报告**，本轮也未找到记录）⇒ 归为 `未证实`。
- 判别含义（重要但不预设）：**若**盘面 capex 确为 GSI 完好件，则 12-18 的 zygote 阻塞点可能已不在；**但 E-I 那次启动只观测到 +14 s（无结果，`out/.../e-i/post/` 无 result.txt）**，所以「a 槽现在能不能进桌面」= **未知**，只能靠一发带观测的尝试去测。
- 下一轮**只读**核法（不动盘）：把 5 段读回 + 与 `e-i/pre`、`e-i/rb`、原厂 super 分片三方对比（前两者本轮已做），或把 `system_a` 的 capex inode 走 `scripts/android-super.py extract` 解出来做 `zipfile.testzip()`（本轮试过直接读连续 1577 块 → `BadZipFile`，因新件 1585 块跨 extent，**不构成结论**）。

---

## 3. 隔离边界（先立规矩，再谈步骤）

### 3.1 红线（任何路线都**不碰**）

| 不碰 | 理由（证据） |
|---|---|
| LUN0 GPT（`linux17`/`pstoreblk`/`userdata` 几何） | 3 次毁根全出自此 `reports/android-linux-destroyed-20261218.md:44-57`；`patch0.xml` 把 `userdata` 扩到 `NUM_DISK_SECTORS-6` |
| `rawprogram*.xml` + `patch*.xml` / `t2-stock-lun45.sh` / `fastboot -w` | 同上；`t2-stock-lun45.sh:164` 的 `exit 4` 曾被 `tee` 管道吞成 rc=0 |
| `boot_b`（`d7265948…`） | = Linux 生命线内核件；写坏 = 无 SSH/NCM/TTY 的盲态 |
| LUN4 GPT 的 **type GUID** | `fastboot --set-active` 搬 GUID，连续两次 → `ValidateSlotGuids` 砖（11-20 / 11-21 两次实锤，`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md`） |
| `userdata` / `metadata` / `super` 的进一步写 | 已有历史写面；路线 B **不再新增**任何 super/metadata/userdata 写 |
| `elden-sensorspd` / `elden-sensorproxy-sync` | 21:23 启用即整机重启（`reports/device-capability-restore-20261219.md` §3）⇒ 安装窗口里**不得启** |
| `fastboot getvar all` 接 `head` 截断、`cmd` 接 `tee` 而无 `pipefail` | PITFALLS #584（截断 fastboot 响应致 ABL USB 栈挂死）+ 12-18 rc 被吞 |
| 对 `out/`/`backup/` 归档 `.img` 跑 `fsck.f2fs -l` 等原地改写工具 | PITFALLS #513；12-18 归档 metadata 被改坏 |

### 3.2 每次设备写的统一前置（E 门的最小内建版）

1. `scripts/device-lock.sh -w <预算> <cmd>` 持锁 + 外部 `timeout -k`；调用形状禁 `| tee`（要落日志用 `set -o pipefail` 或 `PIPESTATUS`）。
2. **写前备份**：目标分区本体（或改动块的 pre 读回）+ 对应 GPT 双表 + `misc` head4k；备份不足/空间不足 = **停手上报**。
3. **覆盖预测**：写目标 LBA 区间 vs 「不得触碰 allowlist 外分区」（`scripts/elden-gpt-guard.py` / `gpt-preflight.py compare` / `android-linux-coexist-check.py`），不通过 = 停。
4. **写后判据**：逐字节读回 + 从设备侧只手读一次 `sha`；判据不成立 = **不得进入下一步**（禁 next-step 与 handoff 推进）。
5. **单发原则**：同一窗口一发；失败只读取证，不追写第二发。

### 3.3 「不干扰」的物理边界（必须说清，别许诺做不到的事）

- **路线 A（droidloom）**：Android 跑在**同一个 Linux 内核/同一个系统**里 → USB-NCM SSH、`wlan0`、桌面 phosh 全程在；干扰面 = 多了几个包/unit + 一个窗口/CPU/GPU 占用。**这是唯一能自称"全程不干扰"的形态。**
- **路线 B（原生 a 槽）**：一旦 ABL 去启 a 槽，**Linux 不在跑** ⇒ `usb0` NCM、SSH、桌面**必然断**（12-18：a 槽尝试期 USB 零枚举、仅背光/动画）。回到 Linux 的路径 = ① ABL 消费 `boot_a` retry 后自动回落 `_b`（r110 实测 ~60–69 s；r128 为 9 连崩后回落）；② 或 Android 起来了、走 `adb reboot`。**所以路线 B 不可能「不干扰」，只能「有界 + 可回 + 无新增写面」。**

---

## 4. 路线 A（首选）：在现行 Linux 里起 droidloom Android cell

**目标**：G2 主路线原样落地（`TASKS/ANDROID-COMPAT.md` §0），零 boot 链改动、零 GPT 改动、零分区写。
**风险面**：仅宿主文件系统新增 + systemd unit；回滚 = `--rollback`（脚本自带）。

### 4.1 前置条件（A0，全只读 + 主机侧）

| # | 条件 | 判据（期望） | 不满足 |
|---|---|---|---|
| A0-1 | 设备在机 | `ssh -o ConnectTimeout=6 root@192.168.7.1 'uname -r'` → `7.4.0-rc6-…g0c176e8fd5eb` | 停手，先恢复设备 |
| A0-2 | 出网（apt） | `ssh … 'curl -sI -x http://192.168.7.9:7890 http://deb.debian.org/debian/ \| head -1'` → `HTTP/1.1 200`（或 `HTTP/2 200`） | 停手（captive portal 直连必失败，`202.38.95.110` 连接超时是已知现象） |
| A0-3 | 包前置 | `dpkg -l adb nftables pkexec \| grep -c '^ii'` → **3**；`uidmap` 可缺（脚本不依赖） | 缺 3 件之一 → 先在 A0-2 通后 apt |
| A0-4 | 宿主契约 | `/etc` 模式是 `0755`（helper 要求祖先 `uid==0` 且 `mode&0022==0`）；`/etc/subuid`、`/etc/subgid` 需追加 `xuqianhui1001:300000:100000` | 脚本 `--apply` 会做（先备份原件，`--rollback` 恢复） |
| A0-5 | 物料齐 + sha | 主机 `sha256sum out/droidloom-67/dl/*.zst` → `92ffbc8b…9559`、`f46a4769…8a8b`；`base-49` → `40712a6e…9473` | **本轮实测 `base-49` 缺** → 停在该步，需用户裁 §7.2（重新下载/找本地副本） |
| A0-6 | 已知 forky 阻塞预判 | 记下 `PITFALLS #819`（`/` 属主）与「unsafe Android storage parent: /」串；`--apply` 后若见该串 → **停手上报，不连试 3 次** | 见 §2.1 |
| A0-7 | 传感器服务保持停 | `systemctl is-enabled elden-sensorspd` → `disabled`；**本路线不启它** | 若被启 → 先 `disable --now`（已知整机重启风险） |

### 4.2 分步（每步带判据 / 失败特征 / 停手）

| 步 | 命令（形状） | 预期输出（判据） | 失败特征串 / 停手 |
|---|---|---|---|
| **A1** 基线指纹表 | 只读跑 §6 的 12 条检查并落盘 `reports/artifacts/android-clean-boot-route-20261219/baseline.txt` | 12 条全打印且与 §6「基线值」逐条相等 | 任何一条读不出 → 停手（先查设备） |
| **A2** 物料 sha 核（主机） | `sha256sum out/droidloom-67/dl/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst out/droidloom-67/dl/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst <BASE_PKG> out/droidloom-67/runtime-bins/droidloom*` | 3 包 + 3 宿主件 sha 与 `denial-droidloom-install.sh` 头部常量逐字一致 | 任何一件不符 → 停（不替换、不"大概能用"） |
| **A3** 设备侧只读判据 | `scripts/device-lock.sh -w 600 bash scripts/denial-droidloom-stage.sh check`（等价 `sh denial-droidloom-install.sh --check`） | 打印 `--check` 项与 rc（未装时预期 rc=1/缺件列表，**这是基线不是失败**） | 连不上/超时 → 停 |
| **A4** 零写入演练 | `… stage`（只下发 + 核 sha + `--dry-run`） | `--dry-run` rc=0 且步骤表打印 | 任何 `!! FAIL` → 停 |
| **A5** 安装（**设备写**，需裁决） | `scripts/device-lock.sh -w 1800 bash scripts/denial-droidloom-stage.sh apply`（`SKIP_APT=1` 若 A0-3 已齐） | `droidloomctl status` 含 **`Android is ready`**；`adb devices` → `10.177.0.2:5555 device`；`systemctl --failed` = **0**；`/usr/bin/droidloom*` = **9 件**（0 个 0 字节） | `unsafe Android storage parent` / `start-limit-hit` / `validate direct host Android storage` → **停手上报**（forky 已知坑）；`droidloomd` 不起 3 次 → 停 |
| **A6** 出窗判据 | `ssh … 'droidloomctl launch com.android.settings'` + 主机抓屏 | 出窗口（12-18 有截图先例 318,417 B） | 无窗 → 只读取 `journalctl --user -M xuqianhui1001@ -n 200`，停 |
| **A7** 收尾 | §6 验收 + `reports/trials/index.tsv` 记一条 record | §6 全部 PASS；`--failed` 0；桌面仍 active；SSH 仍通 | 任一红 → 走 §4.3 |

### 4.3 回滚（A）

1. `scripts/device-lock.sh -w 600 bash scripts/denial-droidloom-stage.sh rollback`
2. 判据（回到基线）：`ls /usr/bin/droidloom* | wc -l` = **0**；`ls -ld /etc/droidloom /usr/lib/droidloom /var/lib/droidloom` → 全部 `No such file`；`wc -l < /etc/subuid` = **1**；`stat -c '%a' /etc` 恢复原值（备份目录有记录）；`systemctl --failed` = **0**；`systemctl --user -M xuqianhui1001@ is-active droidloom` = inactive
3. 若需要更彻底：主机侧 `backup/device-root-pre-converge-20261219/pre-deploy-state.tar.zst`（1,250,694 B sha `7643aa41…`，1631 条）是 19:20 的改前锚点 —— 但 21:14 后又装过包，**该 tar 不是当前基线**，只在包级损坏时用（`[文证]` `reports/device-state-check-restore-20261219.md` §3）。

---

## 5. 路线 B（备选）：原生 a 槽单发尝试（需用户裁决 + 物理看屏窗口）

**目标**：在**零新增写面**前提下，用一发尝试把「a 槽能否进桌面」判定出来（顺带回答 §2.3 的 capex 疑点）。
**可用的现成件（本轮只读核过）**：`boot_a`=原厂 Android boot（未改）、`vbmeta_a`=自签 flags1、super=原厂 + **debug adb 补丁（在）** +（读数上）**E-I 完好 capex**、`misc` 全 0、`rawdump` 后验通道有效。

### 5.1 前置（B0）

1. **用户裁决**：明确接受「窗口内 SSH/NCM 断、需要看屏、可能需要物理按键/长按电源」（§7.3）。
2. **pre 备份齐**（写前必做）：`backup/android-aslot-invest-20261218/pre/lun4-primary.bin` / `lun4-backup.bin`（sha `e896ade2…` / `75aeb89e…`）、`out/android-aslot-invest-20261218/e-i/pre/`（5 段）、`misc-head4k`；**校验当前 LUN4 与 pre 一致**：本轮实测 LUN4「hdr+entries」sha = `3ba79137…972d4f`（若非此值 → 说明 LUN4 已变，先只读对账再谈）。
3. **不写任何分区**（super/metadata/userdata 一律不动）；唯一写面 = **槽激活位**（见 B3）。
4. **覆盖预测**：写目标 = LUN4 GPT 条目区（条目 attribute 字节），不涉 LUN0；跑 `scripts/elden-gpt-guard.py` 等只读对账并贴读数。

### 5.2 步骤 / 判据 / 停手

| 步 | 动作 | 预期判据 | 停手条件（见即停） |
|---|---|---|---|
| **B1** 基线 | 只读：`qbootctl -a`(= `_b`)、`boot_a` byte6=`0x22`、`boot_b`=`0x77`、LUN0/LUN4 hdr+entries sha（§6）、`misc` `ad7facb2…`、`rawdump` `2d2fbe8e…` | 全等于 §6 基线 | 任一不等 → 停，先对账 |
| **B2** 进 fastboot（可选，若走 fastboot 路径） | `scripts/to-bootloader.sh`（默认 `--arm auto`，PITFALLS #712 后 psci 臂生效）→ `fastboot devices` 见 `HA2EXB0E` | `HA2EXB0E fastboot` | `fastboot devices` 空 ≤150 s → 停（请用户物理进 fastboot）；**永不** `getvar all \| head` |
| **B3** 激活 a 槽（**唯一写面**） | **首选 `ssh … 'qbootctl -s a'`**（12-15 r110 E1 用过、未砖）；**禁用 `fastboot --set-active=a`**（GUID 搬家 → 半完成态砖，2 次实锤） | `qbootctl -a` = `_a`；`boot_a` byte6 的 active 位（&0x04）置 1；**LUN4 type GUID 未变**（对比 pre 的 entries 里 boot_a/boot_b/abl_a/abl_b type 字段） | `qbootctl -a` 仍 `_b` → **停手**（不改用 `--set-active`，见 §3.1）；若出现 `ValidateSlotGuids` 串或 GUID 与 active 位不一致 → 停，立即按 §5.3 走 EDL 写回 LUN4 pre 双表 |
| **B4** 观测窗口（≤600 s，主机循环） | 每 4–12 s：`adb devices`、`lsusb \| grep -cE '18d1\|05c6\|17ef'` | **+32 s 期望** `HA2EXB0E device`（debug 补丁在位）；出现则 `adb -s HA2EXB0E shell getprop sys.boot_completed`（**判成功 = `1`**）、`adb -s HA2EXB0E shell getprop init.svc.zygote`、`adb -s HA2EXB0E logcat -d -b all > logcat.txt`、`ps -A \| grep -c system_server` | 600 s 无 adb 也无枚举 → 判**黑盒失败**，不追加写盘；`lsusb` 见 `18d1:d00d`（fastboot）→ 停手上报；出现 `NoClassDefFoundError` / `System zygote died` / `Hash device is too small` / `Failed to read root inode` → 记录后停 |
| **B5** 回落核验 | 等 SSH 回（≤300 s） | `uname -r` = vk212；`qbootctl -a` = `_b`；`/proc/cmdline` 含 `androidboot.slot_suffix=_b`；`systemctl --failed` = 0 | 300 s 未回 → 请用户**长按电源 10 s 断电 → 电源键开机**（`[文证]` `reports/device-state-check-restore-20261219.md` §5 的物理步骤原文） |
| **B6** 证据（只读） | `sha256sum /dev/disk/by-partlabel/rawdump`；`dd if=/dev/disk/by-partlabel/logfs bs=4096 count=1 \| strings`；`qbootctl -a` | `rawdump` sha 若 **≠** `2d2fbe8e…` ⇒ 有本次新 minidump：拷回主机按 `reports/android-aslot-rawdump-rootcause-20261218.md` §0 的方法解 `md_KPMSG.BIN` | 读不出 → 如实记，不推测 |
| **B7** 复位到基线 | `slot-attr.py set b --retry 7` / `mark-successful b`；或 `linux-gpt-apply.sh --lun 4 --apply`（写回 pre 双表 `e896ade2…`/`75aeb89e…`），读回比；`misc` head4k 保持 `ad7facb2…` | `qbootctl -a` = `_b`；`boot_a` byte6 回 `0x22`（`unb=0`、tries=4）；`boot_b` `0x77`；LUN4 hdr+entries sha 回 `3ba79137…` | 读回不符 → **不得**宣布收尾，停在 EDL/fastboot 并上报 |
| **B8** 验收 | §6 全表 | 12 条全等基线 | 任一不等 → 继续 B7 |

### 5.3 回滚（B）

- **正常回滚** = B7（写回 pre LUN4 GPT 双表 + `misc` head4k 保持全 0）。命令形状沿用 `out/android-aslot-invest-20261218/07b-reset-gpt.sh`（它已实测成功过：`reset-ei-gpt.log` 25 s 回 Linux `_b`、`failed=0`）；注意 `linux-gpt-apply.sh` 要求 `--gpt` 是 **24576 B（6×4096）切片**，传整个 139264 B 件会 rc=2（`reset-ei.log` 已踩过）。
- **砖态回滚**（`ValidateSlotGuids` / 掉 fastboot）：EDL + `linux-gpt-apply.sh --lun 4 --gpt pre/lun4-primary.bin`；EDL 入口只用 `fastboot oem edl`（历史可行）。若 `qdl reset` 返回 `Command aborted` 致设备从 USB 消失（12-19 事故 #949 同形）⇒ **停手，请用户物理进 fastboot**。
- **不做**：整包原厂线刷（`t2-stock-lun45.sh`）、`fastboot -w`、`--set-active` 连做两次 —— 这三样是历史上三次毁根/两次砖的直接动作。

---

## 6. 干净度验收（数字/命令清单，路线 A/B 共用）

**基线 = 2026-12-19 21:4x 实测（只读）**；尝试后逐条比对，**任一不等即未恢复干净**。

| # | 检查项 | 命令（设备侧，只读） | 基线值 |
|---|---|---|---|
| 1 | 内核 | `uname -r` | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` |
| 2 | 槽 | `qbootctl -a` | `Active slot: _b` |
| 3 | LUN0 GPT hdr+entries | `dd if=/dev/sda bs=4096 skip=1 count=5 2>/dev/null \| sha256sum` | `5dabc07f754361be8cb5baf611feb441afdf3716bfb60becefc39ac2a1a48a8d` |
| 4 | LUN4 GPT hdr+entries | `dd if=/dev/sde bs=4096 skip=1 count=5 2>/dev/null \| sha256sum` | `3ba79137402d1fdbcb90e8b4d3172bc18ef69493317f9cbdc85271007b972d4f` |
| 5 | 槽属性 | `python3 -c` 直读 `/dev/sde` GPT（脚本在 §10） | `boot_a byte6=0x22`(active0/succ0/unb0/tries4)、`boot_b byte6=0x77`(active1/succ1/tries6)、`abl_a=0x0b`、`abl_b=0x7f` |
| 6 | `boot_b`（生命线） | `sha256sum /dev/disk/by-partlabel/boot_b` | `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41` |
| 7 | `boot_a` | `sha256sum /dev/disk/by-partlabel/boot_a` | `b428a31dadc5db3f91620c1f4114f5ee7702e34e0789ed9bf84a878a49898f20` |
| 8 | `vbmeta_a` / `vbmeta_system_a` | `sha256sum …/vbmeta_a …/vbmeta_system_a` | `419e01ac8af7345e69a0f7f43d0e08a71079e912c9add92a5748cf1876716f31` / `910e013bbab9ac8aed5cc3d824b411488518ccec697c21b90ae715994faef7dc` |
| 9 | `init_boot_a` / `vendor_boot_a` | `sha256sum …` | `e8206b81d5523d52c96f8f2eb11dfade3e80edcc4b76b796a7f74d6f45c25033` / `326d5c328103ac6d1284773a11f09c8524582e9c264512734d5ba9079e4b9534` |
| 10 | `super` head512k | `dd if=/dev/disk/by-partlabel/super bs=512k count=1 \| sha256sum` | `12c35980e1e809dbb621c6be9dabb51cad777e18fc944bcc4ffec228a611c23d` |
| 11 | `metadata` / `misc` head4k / `rawdump` | `sha256sum …/metadata`；`dd … misc bs=4096 count=1 \| sha256sum`；`sha256sum …/rawdump` | `0aa4d38cd549b1e85036d5c93b144a31f1fb65dd2f77e9d7e572dfa4290aeb2e` / `ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7` / `2d2fbe8ebd09f3d0266e409a26ddbfa3e4128847268d6c4f1caf5ffc6dbf5919`（**B 路线若 rawdump 变了属预期**，须记新 sha） |
| 12 | `userdata` head8k | `dd if=/dev/disk/by-partlabel/userdata bs=4096 count=2 \| sha256sum` | `9f1dcbc35c350d6027f98be0f5c8b43b42ca52b7604459c0c42be3aa88913d47` |
| 13 | 系统健康 | `systemctl --failed --no-legend \| wc -l`；`systemctl is-active graphical.target`；`df -h / \| tail -1` | `0`；`active`；`/dev/sda17 189G 3.9G 176G 3%` |
| 14 | 包账（**路线 B 应不变 = 1008；路线 A 后会增**） | `dpkg -l \| grep -c '^ii '` | **1008** |
| 15 | droidloom 件（**B 应 = 0；A 成功后 = 9**） | `ls /usr/bin/droidloom* 2>/dev/null \| wc -l`；`ls -d /etc/droidloom 2>&1` | `0`；`No such file` |
| 16 | 回归面（`[文证]` 21:14 实测，非本轮复跑） | `scripts/device-regression.sh --quick`；`bash scripts/deploy-desktop-shell.sh --check` | `7P/1F/2S`（`topbar-color` FAIL 既有）；`MISS=3`（传感器三项，主动禁用） |

> 说明：`boot_id`（本轮 = `a80f063f-0e84-431f-9e03-404a935fc236`）**每次重启必变，不作还原判据**，只作"发生过重启"的标记。`uptime` 同理。
> **端到端「干净」定义**：1–13、15 全等基线（路线 B）；路线 A 则 14/15 按 A 后值 + 1–13 全等。

---

## 7. 需用户裁决 / 需物理操作

### 7.1 裁决项（我不代决）

| # | 事 | 选项 | 我的建议 |
|---|---|---|---|
| **D1** | 走哪条路线 | ① 只做路线 A（droidloom，零 boot 链风险）② A 之后再加路线 B 单发 ③ 都不做，保持 Linux 安全态 | **①**（G2 主路线本就是 droidloom；路线 B 的收益只剩「G2 校准/G1 参考」，而它有窗口期断线成本）|
| **D2** | `droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` 缺失如何补 | ① 允许联网重下（sha 必须 = `40712a6e…9473`）② 从别处已有副本拷 ③ 暂不装（路线 A 停在 A0-5） | ①，**且校验 sha 不等即弃** |
| **D3** | 是否批准路线 A 的**设备写**（`denial-droidloom-install.sh --apply`：新增 `/usr/lib/droidloom`、`/etc/droidloom`、`/var/lib/droidloom`、`/usr/bin/droidloom*`、systemd unit，并改 `/etc` 模式 0755 + `/etc/subuid` 与 `/etc/subgid` 两行） | 批 / 不批 | 批（有 `--rollback`；都由脚本备份原件）|
| **D4** | 若 A5 命中 forky 已知报错（`unsafe Android storage parent: /`） | ① 停手上报，下一轮取证 ② 允许就地改宿主契约（`/var/lib/droidloom` 属主/`data_dir` 路径） | **①**（未定位前不动宿主契约）|
| **D5** | 是否批准路线 B 的**唯一写面**（`qbootctl -s a` 改 `boot_a` active 位）与窗口期断线 | 批 / 不批 | 只在 D1 选 ② 时批；且**单发** |
| **D6** | 若 a 槽真起来了（`sys.boot_completed=1`），要不要保留 Android 为 active 槽 | 回 `_b` / 留 `_a` | **回 `_b`**（Linux 是生命线；`[文证]` 12-18 每次实验后都回 `_b`）|

### 7.2 物理操作（agent 做不了）

1. **看屏**（路线 B 全窗口）：a 槽起机后只有屏幕能告诉你是「动画/向导/黑屏/logo」——12-18 多次只能靠用户目视（`reports/android-aslot-rawdump-rootcause-20261218.md` §4/§5）。
2. **长按电源 10 s 断电 → 电源键开机**（若 B5 300 s 未回 SSH）：步骤原文 = `reports/device-state-check-restore-20261219.md` §5。
3. **音量上+电源进 fastboot**（若需 EDL 兜底）：同上 §5 第 3 步。
4. 路线 A **不需要**任何物理动作（全程 SSH）。

---

## 8. 风险与停手条件（汇总，一眼可查）

| 风险 | 概率/依据 | 停手条件（见即停，不重试） |
|---|---|---|
| 覆写 `linux17`（第 4 次） | 只在我们碰 LUN0 GPT / `patch0` / `-w` 时发生 | **本路线根本不做这三件事**；若任何脚本提出写 LUN0 → 直接拒绝 |
| LUN4 GUID 半完成态砖 | `--set-active` 的已知缺陷（2 次实锤） | **禁用 `--set-active`**；若 `qbootctl -a` 与 active 位不符 / 见 `ValidateSlotGuids` → 停 + EDL 写回 pre |
| 窗口期失联（B） | a 槽尝试期 USB 零枚举（12-18 实测） | 600 s 观察期到点即判失败，不追写；300 s 不回 Linux → 请用户物理按键 |
| forky 上 droidloom 起不来 | 12-02 已观测，未定位 | 见 `unsafe Android storage parent` / `start-limit-hit` → 停手上报（D4） |
| 装包窗口被整机重启打断 | 21:23 `elden-sensorspd` 事故 | 安装窗口**不得启用**传感器相关 unit；`--failed` 出现 `elden-sensorspd` → 停 |
| 设备出网失败（apt） | captive portal 直连必挂 `[文证]` | A0-2 不过就不进 A5；不改 `/etc/apt` 之外的东西 |
| 失败 rc 被管道吞 | 12-18 直接事故 | 调脚本一律 `set -o pipefail` 或读 `PIPESTATUS`；**日志落盘不用裸 `tee` 管道** |
| fastboot USB 栈被截断打死 | PITFALLS #584 + 12-18 实锤 | 永不给 `fastboot getvar all` 接 `head` 截断；`fastboot devices` 只查主机端 |
| 归档件被原地改写 | PITFALLS #513 | 归档 `.img` 只 `cp` 后再动；`fsck.f2fs -l` 不碰 `out/`/`backup/` 原件 |
| 证据窗口丢（R6 模式） | 12-18 / 11-21 各一次 | 观测窗口内**当场**把 `logcat`/`rawdump`/`logfs` 落盘，不留到"下一轮" |

---

## 9. 未证实 / 缺口（不得当结论）

1. **super 的 capex 现盘 = `e-i/rb`（完好 GSI 件）** 与 12-18 §7「已复位回 pre」+ 17:14 原厂线刷的记载矛盾；**成因未定**（12-18 17:52 → 12-19 19:09 的设备恢复过程在仓内无报告）。
2. **「GSI capex 在位」是否等于「a 槽能进桌面」**：E-I 那次启动只观测 +14 s（无结果）⇒ 未证实；`sys.boot_completed=1` 从未在 a 槽取得过。
3. `metadata` 现值 `0aa4d38c…` 的成因（谁格式化的）未定；它不是 12-18 用的 `29b7be67…`（原厂重建件）。
4. droidloom 在 **forky/sid** 上能否起（12-02 曾失败）；以及 `droidloom-base-49` 是否需要换新版本。
5. **12-18 五条 E 门仍未接线**（`reports/android-line-gate-drafts-20261219.md`，plan-only）⇒ 本路线的 §3.2 只是**流程约定**，没有机械拦截力；任何写盘仍需人工按 §3.2 逐条贴读数。
6. `qbootctl -s a` 的**精确写面**（只改 attribute 字节，还是也动别处）未在本轮源码级核实；判据取「LUN4 hdr+entries sha 变化量 + type GUID 未变 + `qbootctl -a` = `_a`」三条。
7. 设备出网长期依赖宿主代理 `192.168.7.9:7890`（`ustc-guest` captive portal）⇒ 路线 A 的 apt 前提在换网/关代理时会消失。

---

## 10. 本轮只读证据（可复跑）

```bash
# 1) 在机 / 内核 / 根 / failed / 网络
timeout 12 ssh -o ConnectTimeout=6 root@192.168.7.1 'uname -r; cat /etc/debian_version; df -h / | tail -1; systemctl --failed --no-legend | wc -l; systemctl is-active graphical.target; ip -br a | head -8'
# 2) 槽 / GPT 指纹 / 槽属性（只读直解 GPT，不落文件）
timeout 12 ssh root@192.168.7.1 'qbootctl -a; dd if=/dev/sda bs=4096 skip=1 count=5 2>/dev/null | sha256sum; dd if=/dev/sde bs=4096 skip=1 count=5 2>/dev/null | sha256sum'
timeout 12 ssh root@192.168.7.1 'python3 - ' <<'EOF'
import struct
f=open('/dev/sde','rb'); f.seek(4096); h=f.read(92)
assert h[:8]==b'EFI PART'
ent_lba=struct.unpack('<Q',h[72:80])[0]; n,esz=struct.unpack('<II',h[80:88])
f.seek(ent_lba*4096); data=f.read(n*esz)
for i in range(n):
    e=data[i*esz:(i+1)*esz]
    if e[:16]==b'\x00'*16: continue
    nm=e[56:128].decode('utf-16-le').rstrip('\x00')
    if nm in ('boot_a','boot_b','abl_a','abl_b'):
        a=struct.unpack('<Q',e[48:56])[0]; b6=(a>>48)&0xff
        print(f"{nm} byte6=0x{b6:02x} active={bool(b6&0x04)} succ={bool(b6&0x40)} unb={bool(b6&0x80)} tries={(b6>>3)&7}")
EOF
# 3) 分区 sha 基线（12 条中的 6–12）
timeout 60 ssh root@192.168.7.1 'for p in boot_a boot_b vbmeta_a vbmeta_system_a init_boot_a vendor_boot_a metadata rawdump; do printf "%s " $p; sha256sum /dev/disk/by-partlabel/$p | cut -d" " -f1; done; dd if=/dev/disk/by-partlabel/super bs=512k count=1 2>/dev/null | sha256sum; dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum; dd if=/dev/disk/by-partlabel/userdata bs=4096 count=2 2>/dev/null | sha256sum'
# 4) super 上 debug 补丁（5 块）仍在——与 host 件比对
timeout 30 ssh root@192.168.7.1 'for l in 490538 490539 3351335 3351337 3422683; do printf "%s " $l; dd if=/dev/sda bs=4096 skip=$l count=1 2>/dev/null | sha256sum | cut -c1-16; done'
sha256sum out/android-aslot-invest-20261218/debug-patch/blocks/*.bin | awk '{print substr($1,1,16), $2}'
# 5) super 上 E-I 5 段现盘 vs e-i/pre vs e-i/rb
timeout 60 ssh root@192.168.7.1 'dd if=/dev/sda bs=4096 skip=344850 count=1576 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=303496 count=2 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=3219848 count=1 2>/dev/null | sha256sum; dd if=/dev/sda bs=4096 skip=3243699 count=8 2>/dev/null | sha256sum'
sha256sum out/android-aslot-invest-20261218/e-i/pre/*.bin out/android-aslot-invest-20261218/e-i/rb/*.bin
# 6) droidloom / 宿主就绪面
timeout 12 ssh root@192.168.7.1 'ls /usr/bin/droidloom* 2>&1 | wc -l; ls -d /etc/droidloom 2>&1; ls /dev/binderfs; ls /dev/dri; dpkg -l adb nftables pkexec uidmap 2>/dev/null | tail -4; cat /etc/subuid; dpkg -l | grep -c "^ii "'
```

**本轮落在仓内的唯一新文件** = 本报告。未改 `INDEX.md` / `TASKS/` / `DEVICE/` / `PITFALLS/` / 任何脚本；未 commit；设备侧零写。
