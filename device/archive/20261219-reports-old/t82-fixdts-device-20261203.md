# T82 fix-dts 设备窗：三枚 DT 补丁逐枚上机（2026-12-03 12:0x CST）——**0003 判红、0002 有新增 SMMU 告警、0001 现象正常**

> 前置：`archive/20261219-reports-old/t82-fixdts-prep-20261203.md`、`archive/20261219-reports-old/t82-dtsfix-build-20261203.md`（补丁与合规半边 45→40）、`archive/20261219-reports-old/t82-dtsfix-build-20261203.md`（编译/boot.img/checkpatch）。
> 设备：TB322FC / `HA2EXB0E`，起点 = 在机 vk199（`7.3.6-debug-vk189-suspend-ga6726a2def8f`，boot_b active/successful）。
> 全部实验走 `fastboot boot`（**零写盘**）+ `to-bootloader.sh`；结束设备已回 boot_b 正常启动（见 §5）。

## 0. 一句话结论

| 补丁 | 上机判定 | 依据 |
|---|---|---|
| **0003**（D28+D29，mdss iommus 上游形状） | **FAIL，必须回滚** | 新增 **10 条** `arm-smmu 15000000.iommu: Unhandled context fault … cbfrsynra=0x800 cb=14`（0.28 s，stream **0x800**）；**同一基线 = 0 条** |
| **0002**（D15+D16，删 q6apm-dai iommus 覆盖） | **不得落地（证据不足且新增告警）** | 新增 `q6apm-dai …gpr:service@3:dais: SMR mask 0x80 out of range for SMMU (0x2)`（基线无此行）；音频半边只能**诚实 SKIP**（见 §3） |
| **0001**（D03，gcc `power-domains` 只留 CX） | 现象正常（不足以单独放行，见 §4） | 根仍从 `/dev/sda17 ext4 rw` 挂上；`dmesg` 里 `clk: failed to enable|ufs.*(timeout|error)` = **0**；`gcc/clk/ufs/pcie/dispcc/gdsc` 无 fail/error/defer |

**另记一条未定因事故**：跑 0001+0002 图时，设备在一次用户会话命令（重启 `wireplumber`）后**整机复位**，pstore 空、无 panic/BUG 记录；
该次复位与 0002 的因果关系**未确立**（见 §4）。

## 1. 图与口径（重要：ramdisk 必须与生产一致）

| 图 | 内容 | 关键尺寸 | sha256 |
|---|---|---|---|
| `out/boot-elden-t82-dtsfix-20261203.img` | 0001+0002+0003 的 DTB + 日常树 Image.gz | ramdisk = **slim busybox（1.1 MB）** | `455ba002…` |
| `out/boot-elden-t82-dtsfix-20261203-rd.img` | 同上，改用 `out/ramdisk-vk189-extracted.cpio.gz` | ramdisk 64 MB（与在生产件同代） | `921282f8…` |
| `out/boot-elden-t82-dtsfix12-20261203.img` | **只 0001+0002**（worktree `/tmp/t82boot2` 编 DTB） | ramdisk 64 MB | `f6e36e2a…` |
| 基线对照 | `out/boot-elden-vk199.img` | —— | 在机件 |

**第一张图（slim ramdisk）不能用于判 0002**：ADSP 在根文件系统挂载前上电，slim initramfs 里没有固件 ⇒
`Direct firmware load for qcom/sm8750/adsp.mdt failed with error -2`，随后 0.31 s 出现 10 条 stream 0x800 的 SMMU fault。
即「ramdisk 不同」本身就是故障源 ⇒ 后续两张图全部换成 64 MB 的 `ramdisk-vk189-extracted`，**与基线同代**。

**内核身份**：三张图内嵌 Image.gz 与在机 `vk199` 件**逐字节相同**（`kernel_release=7.3.6-debug-vk189-suspend-ga6726a2def8f`），
`assert-kernel-sane` 四段全绿；即本轮差异**只有 DTB**（DT 改动不产生 `-dirty`，见 `t82-dtsfix-build` §2）。

## 2. 判据与读数（逐枚）

### 0003（FAIL）

```
# 0001+0002+0003 图（production ramdisk）
[    0.278446] arm-smmu 15000000.iommu: Unhandled context fault: fsr=0x402, iova=0xfc800f00, fsynr=0x350021, cbfrsynra=0x800, cb=14
... 共 10 条（0.278–0.315 s，stream 0x800，iova 0xfc800100–0xfc83f000）
# 基线 vk199：dmesg | grep -c "Unhandled context fault" = 0
```

⇒ 满足 prep 报告 §5「黑屏/`-517`/fault ⇒ 回滚 0003」中的 fault 分支（**尤其 stream 0x800** 正是它点名的那个）。
显示半边本身**没坏**（card0/DSI-1 在、`msm_dpu` bound 三个 output、GMU `Loaded GMU firmware v5.1.25`、锁屏截图正常），
但 fault 是硬判据 ⇒ **0003 回滚**，恢复下游 `/delete-property/` 形状。

### 0002（不得落地）

```
# 0001+0002 图
[    6.368795] platform 6800000.remoteproc:glink-edge:gpr:service@3:dais: SMR mask 0x80 out of range for SMMU (0x2)
[    6.369958] q6apm-dai 6800000.remoteproc:glink-edge:gpr:service@3:dais: SMR mask 0x80 out of range for SMMU (0x2)
# 基线 vk199：dmesg | grep "q6apm-dai" → 空（同代 fastrpc 的 22 条 out-of-range 告警基线与补丁图都有，不是本补丁引入）
```

⇒ 删掉 q6apm-dai 的 iommus 覆盖后，ADSP 侧 SMR 0x80 在 SMMU（mask 0x2）里**没有对应流**。这正是 prep 报告 §5 说的
「第 3/4 条流可能必需」的**静态证据**；没有 context fault 不等于安全（SMR 没建起来时映射直接被跳过）。

音频半边的判据**未取到**，按纪律写 SKIP：

| 检查 | 读数 |
|---|---|
| 声卡 | `pactl list short cards` = `alsa_card.platform-sound`（基线与补丁图**相同**） |
| Sink | 两张图都只有 `auto_null`（= 已知的「需重启 wireplumber」状态，见 `archive/20261219-reports-old/audio-restore-20261203.md`） |
| `scripts/audio-path-verdict.sh --go` | **SKIP**（`mon=38 mic=` ⇒ 取不到麦克风数字 id） |
| 尝试重启 wireplumber | 在 0001+0002 图上执行 `systemctl --machine=xuqianhui1001@.host --user restart wireplumber` 后**设备复位**（§4） |

### 0001（现象正常）

| 判据 | 读数 |
|---|---|
| 根文件系统 | `findmnt -no SOURCE,FSTYPE /` = `/dev/sda17 ext4`（rw，正常启动完成） |
| `dmesg | grep -Ec "clk: failed to enable|ufs.*(timeout|error)"` | **0** |
| gcc/clk/ufs/pcie/dispcc/gdsc 的 fail/error/defer 行 | **0 条** |
| `card0` / DSI-1 / touch / 桌面 | 全在（锁屏截图 `out/t82-dtsfix-20261203/after-boot.png`） |

⇒ MX（第 2 条 power-domain）在本机**没有可观测的必需性**。但 §4 的复位未定因，故本轮**不建议单独放行**：
再跑一次 0001-only 冷起（≥10 min 稳定 + 音频判据）才收。

## 3. 为什么音频这条没跑成（诚实归因）

- `audio-path-verdict.sh --go` 的前置需要「monitor + 麦克风」两个数字 id；两张图的 PipeWire 都停在 `auto_null`
  （只有声卡、没有硬件 sink），PROFILE 里没有可用的麦克风 id ⇒ **SKIP 不是 PASS**。
- 硬件 sink 要等 `wireplumber` 重启（本轮在补丁图上试，见 §4）；基线这次也没重启，所以**基线/补丁图的音频状态可比**，
  但都不可用于「有声/无声」结论。
- 因此 0002 的 verdict 只能按「新增 SMR 告警 + 音频未验」记为**不得落地**，不是「已证坏」。

## 4. 未定因：0001+0002 图上的一次整机复位

- 时间线（设备本地时+8）：11:5x 以 `fastboot boot` 起 0001+0002 图 → 落锁屏、`card0`/声卡在、`--failed`=0；
  随后发 `systemctl --machine=xuqianhui1001@.host --user restart wireplumber`（brief 里的标准修法），
  该 ssh 调用**无回显并超时**，设备 SSH 掉线；~40 s 后设备以**生产槽 boot_b（vk199 DT）**重新上线。
- 取证：`/sys/fs/pstore/` 空；上一 boot 的 `journalctl -b -1` 尾部是正常启动日志（ath12k/wifi 关联），无 panic/Oops/BUG 行；
  电池读数为 100%/Charging（复位前那次锁屏截图曾显示 **0% 红色**，见 `after-boot.png`）。
- **结论**：无 pstore、无 panic 记录、与一条会话命令时间重合 ⇒ **不判定为补丁缺陷**，也不排除供电/PMIC 瞬时掉电
  （0% 读数与 USB-SDP 限流的组合）。要归因需再跑 0001+0002 ≥10 min 并同时记录 `healthd`/PMIC 日志；本轮不做。
- 设备当前状态：boot_b active+successful、`systemctl --failed`=0、phoc `82c0c595…`、电池 100%/Charging。

## 5. 收尾与设备安全态

| 项 | 值 |
|---|---|
| 运行槽 | `Current slot: _b`（a: bootable；b: active+successful） |
| 内核 | `7.3.6-debug-vk189-suspend-ga6726a2def8f`（在机 vk199） |
| 会话 | phoc=1、`--failed`=0、`/usr/bin/phoc` = `82c0c595…` |
| 面板 | `Transform: normal`（复位后回到用户原状） |
| 写面 | 全程 `fastboot boot`（零写盘）；未刷任何分区、未改槽属性 |
| 产物 | `out/t82-dtsfix-20261203/{after-boot.png,artifacts/*}`、`out/boot-elden-t82-*.img` |

## 6. 下一步（按优先级）

1. **0003 已定论 → 回滚**：从 `patches-userland/dt-fixdts-20261203/` 里删掉 0003（或标 `REJECTED`），
   台账 `versions/dt-conformance-ledger.tsv` 的 D28/D29 改回 `upstream-dep`，并把「stream 0x800 fault」写成禁止重复尝试的理由。
2. **0002 再取证**：先解决音频前置（重启 wireplumber 让硬件 sink 出现，最好在**基线**上先跑通 `audio-path-verdict --go`），
   再在同一图上跑 0002；若 SMR 0x80 告警期间放音出现 `0x1081/0x1061` fault ⇒ 永久回滚，转 `sound/soc/qcom` 系列。
3. **0001 单独冷起**：0001-only 图跑 ≥10 min + 供电日志，确认 §4 复位与本补丁无关后再考虑保留。
4. 转上游前先 `git format-patch` 重出件（现 `.patch` 的空上下文行尾空格会让 checkpatch 恒报 E，见 `t82-dtsfix-build` §7）。
