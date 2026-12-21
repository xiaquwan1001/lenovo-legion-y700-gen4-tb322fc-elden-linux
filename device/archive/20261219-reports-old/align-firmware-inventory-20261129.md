# 平板固件与引导链「对齐最新上游」事实清单（只读盘点，2026-11-29）

> 本轮为只读 lane：设备侧只用 ssh 只读命令（192.168.7.1 = `elden-root`），未装/删/写任何设备文件；宿主侧只写本文件。
> 结论一句话：**设备 `/lib/firmware` 43 M 里没有一个字节被包管理（`dpkg -S` 全部未命中）**——全部是手工/脚本注入的 vendor 提取件；上游 linux-firmware 最新 tag `20261124`（ADSP 2026-11-24 有更新），Debian forky `firmware-qcom-soc 20261019-1` 装不到本机想要的 sm8750 专属件之外的大头；多数关键件（tmel_peach、Lenovo tplg、ath12k/PEACH、awinic、vpu35_p4）上游根本没有，必须继续 vendor 提取。

---

## ① 一页表：固件域对齐现状

| 固件域 | 设备现有来源（现查判定） | 上游 linux-firmware 是否有新版本 | 对齐动作与风险 |
|---|---|---|---|
| **ADSP**（`qcom/sm8750/adsp.*` 41 段，`adsp.mbn.zst` 2026-09-28 mtime） | **手工注入**（`dpkg -S` 未命中；目录 mtime 09-28，与当时 vendor 提取批次一致） | **有**：上游 `qcom/sm8750` 最新 commit `1311312b`「qcom: update ADSP firmware for sm8750 platform」（2026-11-24） | 「换包能拿到」⇒ 可直接从 linux-firmware `20261124` 覆盖 `adsp.mbn.zst/.mdt/.b*`。风险：ADSP 承载 AudioReach/UCSI/传感器核，**换前留原件备份，换后必须 `remoteproc stop/start` + 音频/触觉回归**；注意 `PITFALLS #773`（remoteproc stop 曾触发整机复位，需按 #773 处置流程） |
| **CDSP**（`cdsp.mbn.zst` + `cdsp_dtb.*` + `cdspr.jsn`） | 手工注入（未命中包） | 有（同 `qcom/sm8750` 目录，jsn 也在上游） | 同上；fastrpc-cdsp 已在（vk197），覆盖后回归 `/dev/fastrpc-cdsp` 打开 |
| **WCN7861 WiFi**（`ath12k/PEACH/hw2.0/*`，7.1 M） | 手工注入 | **部分**：上游 ath12k 只有 `WCN7850/hw2.0`（amss/board-2/m3 + `ncm865`），**没有 `PEACH` 目录** ⇒ 本机的 `aux_ucode.bin/qdss_trace_config.bin/tmel.bin` 等 PEACH 件上游无 | **必须 vendor 提取**（现状已是）。可对齐项 = `board-2.bin/amss.bin/m3.bin` 与上游 WCn7850 hw2.0 比对增量；但 board 文件换错直接救不回 wlan，**非新特性不主动换** |
| **WCN7861 BT / QCA**（`qca/` 6 件：brhbtfw20/btnv/brhperifw20/tmel_peach_20.elf） | 手工注入（Q34 定案件，2026-10-28 补） | **无**：上游 `qca/` 顶层树为空（蓝牙 QCA 固件在上游叫 `qca/` 另一套 nvm/rampatch 命名，**没有 tmel_peach**） | **必须 vendor 提取**；上游化路径 = 向 linux-firmware 提 tmel_peach 的 PR（按 §7 逐次批准），短期不动 |
| **GPU Adreno 830**（`gen80000_{aqe.fw,gmu.bin,sqe.fw}.zst` + `zap.mbn`） | 手工注入（aqe 为 zst 压缩，**上游只有未压缩 `gen80000_aqe.fw`（200）**，`.zst` 变体 404） | 有更新（gen8 系列 2026 内多次更新，上游 gen80000 三件在） | 「换包能拿到」（下载后本地 zstd 压缩或直接用未压件）。风险低：GPU fw 与 Mesa 版本弱耦合，换后跑 `glmark2-es2` 对照 |
| **camera**（后 S5KJNS / 前 GC08A8 传感器 + CSIPHY） | **/AP 侧基本无独立固件文件**（传感器固件随 vendor、 Iris/venus 见下）；`novatek_ts_csot_3k_fw.bin`（触屏）= 手工注入，上游无 | 触屏件上游无 ⇒ **必须 vendor 提取**；相机调校仍依赖 ADSP/camss 上游驱动，非固件包问题 | 不动 |
| **video iris/vpu**（`qcom/vpu/vpu35_p4.mbn`，2 392 776 B，2026-11-27 装） | 手工提取（Android vendor_a） | 上游 `qcom/vpu/` 有 `vpu35_p4_s7.mbn`（带 `_s7` 后缀）——**与在机 `vpu35_p4.mbn` 命名不一致，能否等同待比对 sha**；上游无裸 `vpu35_p4.mbn`（404） | **暂不动**：Q36 的 backport 链（patchwork 1222157）是按在机固件验证的；若换上游件需重跑 framemd5 对照 |
| **tplg 音频拓扑**（`Lenovo-Y700-Gen4-tplg.bin` + SM8750-MTP/QRD-tplg） | Lenovo tplg = 手工（**上游无**，上游只有 MTP/QRD 两个模板 tplg） | MTP/QRD 有；板级 tplg 无 | **必须 vendor/自建**；不动 |
| **触觉/功放**（`awinic/y700-gen4-{haptic,speakers}.bin`） | 手工注入 | 上游无 awinic 树 | **必须 vendor 提取**；不动 |
| **杂项**（`regulatory.db*`、`skl_hda_dsp_generic-tplg.bin`、`novatek_ts` 等） | regulatory = Debian `wireless-regdb` 系（`-debian`/`-upstream` 双份），其余手工 | regulatory 有包更新线 | 「换包能拿到」（apt 即可），低风险 |

**来源判定方法**：`dpkg -S` 对 `/lib/firmware/qcom/**`、`/lib/firmware/qca/**`、`/lib/firmware/ath12k/**`、`/lib/firmware/awinic/**`、`/lib/firmware/novatek_ts_csot_3k_fw.bin` **全部未命中**（设备装了 `droid-juicer 0.4.0-2+b1`，但其 config.toml 只挂 postprocess 钩子，`dpkg -L droid-juicer` 不含固件文件；`/var/lib/droid-juicer/firmware` 不存在）。设备未装 `firmware-qcom-soc`/`linux-firmware` 包（`dpkg -l` 只有 fwupd 系）。**即：本机固件 = 100% 手工/vendor 提取，没有包管兜底。**

---

## ② 逐条命令 + 原始输出

### 2.1 设备固件现态

```
$ ssh elden-root 'ls /lib/firmware/qcom | head -40; ls /lib/firmware/qcom/sm8750 2>/dev/null | head -40; dpkg -S /lib/firmware/qcom 2>/dev/null | head -3; dpkg -l | grep -iE "firmware|linux-image|linux-headers" | head -20'
```
```
gen80000_aqe.fw.zst
gen80000_gmu.bin.zst
gen80000_sqe.fw.zst
sm8750
vpu
---
adsp.b00
adsp.b01
...（adsp.b00–b40 共 41 段，head 截断）
---
（dpkg -S 无输出 = 未命中）
---
ii  droid-juicer  0.4.0-2+b1  arm64  Firmware extractor for Android devices running Linux
ii  fwupd         2.0.20-1~deb13u1  arm64  Firmware update daemon
ii  fwupd-arm64-signed  1:1.7+1  arm64
ii  libfwupd3:arm64     2.0.20-1~deb13u1  arm64
```

```
$ ssh elden-root 'du -sh /lib/firmware /lib/firmware/qcom /lib/firmware/qcom/sm8750; ls /lib/firmware/qca/; dpkg -l | grep -E "elden-firmware|firmware-qcom|linux-firmware"'
43M    /lib/firmware
（qcom/sm8750 = 33M）
brhbtfw20.tlv brhbtnv20.bin brhperifw20.tlv brhperinv20.bin tmel_peach_20.elf
（无 elden-firmware / firmware-qcom-soc / linux-firmware 包；grep 无命中）
```

```
$ ssh elden-root 'ls /lib/firmware/qcom/sm8750 | grep -vE "^adsp"'
cdsp.b00…cdsp.b15, cdsp_dtb.b00/.b01/.b02/.mbn.zst/.mdt, cdsp.mbn.zst/.mdt, cdspr.jsn,
gen80000_aqe.fw, gen80000_gmu.bin, gen80000_sqe.fw, gen80000_zap.mbn,
Lenovo-Y700-Gen4-tplg.bin, SM8750-MTP-tplg.bin.zst, SM8750-QRD-tplg.bin.zst
$ ssh elden-root 'ls /lib/firmware/qcom/vpu'
vpu35_p4.mbn
$ ssh elden-root 'ls /lib/firmware/ath12k/PEACH/hw2.0'
amss.bin aux_ucode.bin board-2.bin board.bin m3.bin qdss_trace_config.bin regdb.bin tmel.bin
$ ssh elden-root 'ls /lib/firmware/awinic'
y700-gen4-haptic.bin  y700-gen4-speakers.bin
$ ssh elden-root 'dpkg -S /lib/firmware/qcom/sm8750/adsp.mdt /lib/firmware/qca/tmel_peach_20.elf /lib/firmware/qcom/gen80000_aqe.fw.zst /lib/firmware/qcom/vpu/vpu35_p4.mbn /lib/firmware/ath12k /lib/firmware/awinic /lib/firmware/novatek_ts_csot_3k_fw.bin'
dpkg-query: 没有找到与 … 相匹配的路径   （7 项全部未命中）
$ ssh elden-root 'stat -c "%n %s %y" /lib/firmware/qcom/sm8750/adsp.mdt /lib/firmware/qca/tmel_peach_20.elf /lib/firmware/qcom/vpu/vpu35_p4.mbn'
/lib/firmware/qcom/sm8750/adsp.mdt 8364 2026-09-28 22:55:24 +0800
/lib/firmware/qca/tmel_peach_20.elf 56752 2026-10-28 09:55:08 +0800
/lib/firmware/qcom/vpu/vpu35_p4.mbn 2392776 2026-11-27 14:24:10 +0800
$ ssh elden-root 'sha256sum /lib/firmware/qcom/sm8750/adsp.mbn.zst /lib/firmware/qca/tmel_peach_20.elf'
4ea8a431118baec492020446ffe83e74920050250659371e33a4369848fd8f27  adsp.mbn.zst
a175c8d9d0e6b38b5ae23ff0175da795b14b8268919463d2b6e1cb2bfeebc9f8  tmel_peach_20.elf
```

### 2.2 上游最新

```
$ curl -sSL 'https://gitlab.com/api/v4/projects/kernel-firmware%2Flinux-firmware/repository/tags?per_page=5'
20261124 (2026-11-24) / 20261019 / 20260916 / 20260910 / 20260810
$ curl -sSL '…repository/commits?per_page=1&path=qcom/sm8750'
1311312b 2026-11-24T15:59:22Z  qcom: update ADSP firmware for sm8750 platform
$ curl -sSL '…repository/tree?path=qcom/sm8750&per_page=100'
12 项，含 SM8750-MTP-tplg.bin / SM8750-QRD-tplg.bin / adspr.jsn…cdspr.jsn（无 Lenovo 板级 tplg）
$ curl -sS -o /dev/null -w '%{http_code}' …/-/raw/main/qcom/sm8750/adsp.mbn    → 200
…/qcom/sm8750/cdsp.mbn → 200;  …/qcom/gen80000_aqe.fw → 200;  …/qcom/gen80000_aqe.fw.zst → 404
…/qca/tmel_peach_20.elf → 404;  …/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin → 404
…/qcom/vpu/vpu35_p4.mbn → 404（上游只有 vpu35_p4_s7.mbn）
…/qca 顶层 tree = []（空）
$ curl -sSL '…tree?path=ath12k/WCN7850/hw2.0'
5 项：ncm865 / Notice.txt / amss.bin / board-2.bin / m3.bin （无 PEACH 目录）
```

Debian 侧：
```
trixie: firmware-qcom-soc 20250410-2
forky : firmware-qcom-soc 20261019-1   （packages.debian.org/forky 实查）
```

### 2.3 引导链现态

```
$ ssh elden-root 'uname -r; ls /lib/modules; qbootctl -s 2>/dev/null | head -5'
7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty
7.3.1-debug-vk189-suspend-00005-g4bdf1711b5c0
7.3.1-debug-vk189-suspend-g4da9a8b69fc8
7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty
7.4.0-rc3-g7a-dwc3v11-20261121-dirty
（qbootctl 输出为空/未回显，DEVICE/README §1.1 记 2026-11-29 实测 _b Active/Successful/Bootable 全 1）
$ ssh elden-root 'cat /proc/cmdline'
… elden_root=LABEL=linux androidboot.slot_suffix=_b androidboot.verifiedbootstate=orange …
$ ssh elden-root 'ls -la /boot/Image /boot/elden.dtb; sha256sum /boot/Image | cut -c1-16'
-rw-r--r-- 1 root root 64072192 11月21日 12:07 /boot/Image
-rw-r--r-- 1 root root 153129 11月21日 12:07 /boot/elden.dtb
0a55e52caa1da81f
```

`archive/20261219-reports-old/vbmeta-b-resign-20261121.md` 结论行：现役 `vbmeta_b` = Flags 3（VERIFICATION_DISABLED）、rollback 0/0、顶层 key `1e54e86e…`、chain `boot:3` 同 key、整链 `verify_image --follow_chain_partitions` rc=0，离线判据 7 项全过；翻字节必拒。另 DEVICE/README：`boot` 是 chained AVB，自签必须 AOSP testkey（sha1 `2597c218`）+ rollback `1738713600` + 3 条 prop，缺任一被 ABL 拒。

`reports/disk-cleanup-20261119-validation-impact.md` 结论：`build/`（37 G 内核树）与 `geekidos-linux/`（2.1 G）已删，内核源树不可直核（`versions/kernel-src-archive.tsv` 75 行显式登记 + 新鲜度降级档 C=2）；`out/`（24 个 boot 镜像 + manifest）与三份 git bundle **未删**，源树可离线重建。⇒ 固件/引导链对齐工作**不受**该清理影响，但任何「按源树核对」步骤要先恢复 bundle。

---

## ③「固件对齐」可执行动作（换包 vs vendor 提取）

1. **ADSP/CDSP 升到上游 `20261124`（换包能拿到）**
   - 前置：宿主 clone linux-firmware 浅克隆到 `20261124` tag；`build-slot take`；设备留 `backup/` 级原件拷贝（adsp/cdsp 全目录 tar）。
   - 判据：替换后 `remoteproc` 重载成功、`/dev/fastrpc-{adsp,cdsp}` 在、扬声器出声 + 触觉 + `monitor-sensor` 三件回归；`qbootctl` 仍 _b 全 1。
   - 回滚：tar 恢复原目录 + remoteproc 重载（或整机重启）。
2. **GPU gen80000 固件同步上游（换包能拿到）**
   - 前置：下载上游 `qcom/gen80000_{aqe.fw,gmu.bin,sqe.fw}`（注意在机为 `.zst` 名，内核实际按去后缀名加载，本地压不压均可）；与在机 sha256 比对，**相同则不动**。
   - 判据：`glmark2-es2` 分数不低于 2594 基线、无 GPU ringbuffer 报错。
   - 回滚：还原三件 + 重载 msm 模块。
3. **建 `elden-firmware` 包把现态手工件收编（必须 vendor 提取件的账面化，非换件）**
   - 前置：把 `/lib/firmware/{qcom/sm8750,qca,ath12k/PEACH,awinic}` 现态清单 + sha256 固化进包（Q34 已有 `local-extras.tsv` 方向）。
   - 判据：`dpkg -S` 能命中全部固件文件；`deploy-desktop-shell.sh --check` MISS=0。
   - 回滚：不装包，保持手工态（现状即回滚点）。
4. **tmel_peach / Lenovo-tplg / PEACH ath12k 上游化投递（必须 vendor 提取，长期动作）**
   - 前置：按 TASKS §7 立项备料，先查 upstream 是否有人已投（tmel_peach 无上游踪迹）；逐次批准后发。
   - 判据：lore/patchwork 出现含 `tmel_peach_20.elf` 的系列、有 reviewer 回应。
   - 回滚：不投递，本地件继续用（零设备风险）。
5. **vpu35_p4 与上游 `vpu35_p4_s7.mbn` 比对（先比对再决定，不动设备）**
   - 前置：仅宿主下载上游件做 sha/大小比对。
   - 判据：若完全一致 ⇒ 记账「上游有等价件」；若不同 ⇒ 保持 vendor 件（Q36 backport 是按它验证的），上游换件列为待验证项。
   - 回滚：无设备改动，天然零风险。

---

## ④ 引导链侧「内核/固件升级」连带项清单

- **boot_b 镜像 = Image + DTB + initrd 整体重打**：在机 `/boot/Image`（64 M，`0a55e52c…`）与 `/boot/elden.dtb` 是 vk197 时代件（2026-11-21 打包）；内核换版 ⇒ `versions/vk-registry.tsv` 记账 + `flash-b.sh` 重打签名件，**不是 apt 升级**。
- **AVB 自签口径不变式**：AOSP testkey（sha1 `2597c218`）+ rollback `1738713600` + 3 条 prop，缺一被 ABL 拒；现 `vbmeta_b` = Flags 3 + 顶层/chain key `1e54e86e…`。任何 boot 链升级沿用此口径，不新签 key。
- **`/lib/modules/<UTS>` 整套随 UTS 换**：现盘有 5 套模块树（vk189 两个变体 + dirty + `7.4.0-rc3-dwc3v11` 实验套）；新内核 UTS ⇒ 1510+ `.ko` 全量重部署，旧 UTS 树需清理判据（`uname -r` 对应树必须在，否则模块加载全挂）。
- **initrd/`zz-qcom-bootimg` postinst 钩子**：`/etc/kernel/postinst.d/zz-qcom-bootimg` + droid-juicer postprocess（`update-initramfs -u -k %k`）= 内核包安装即自动重打 boot 镜像的链路；手工路径绕过它时必须等效执行。
- **boot_a / init_boot_a / vendor_boot_a / vbmeta_a = Android 侧原厂/自签件**，Linux 槽升级不触碰 a 槽；确认升级脚本只写 `_b`。
- **固件域升级与内核版本解耦但有耦合面**：ADSP 固件版本 ↔ hexagonrpcd/fastrpc 行为（`PITFALLS #773`：remoteproc stop 曾整机复位）；ath12k firmware ↔ ath12k 驱动版本（内核换版时 PEACH 件是 vendor 独供，上游 ath12k 期望文件名集合可能变化，需对照 `ath12k` 驱动的 `MODULE_FIRMWARE` 声明）。
- **回滚总闸**：qbootctl 槽位机制（`_b` Active/Successful 全 1，`qbootctl.service` 每发自动 mark-successful）+ `out/` 保留的 24 个 boot 镜像 = boot 链可整体回刷；固件目录级回滚靠动作 1/2 的 tar 备份。

---

## 结论

1. 设备固件 100% 手工/vendor 注入（`dpkg -S` 零命中、无 firmware-qcom-soc 包），包管兜底为零——第一优先是把现态收编进 `elden-firmware` 包。
2. 真正「换包能拿到」的增量只有 ADSP/CDSP（上游 `20261124` commit `1311312b`）与 GPU gen80000 两块；其余关键件（tmel_peach、Lenovo tplg、ath12k/PEACH、awinic、vpu 裸名件）上游不存在，必须 vendor 提取。
3. 引导链升级的连带面 = boot_b 重打（testkey 口径不变）+ `/lib/modules` 整套换 + postinst 钩子链，回滚闸 = 槽位 + `out/` 镜像库存。

产物路径：`/home/xuqianhui/y700-elden/archive/20261219-reports-old/align-firmware-inventory-20261129.md`
Verify 命令：
```
ssh elden-root 'du -sh /lib/firmware; dpkg -S /lib/firmware/qcom 2>&1 | head -1'   # 应复现 43M + 未命中
curl -sSL 'https://gitlab.com/api/v4/projects/kernel-firmware%2Flinux-firmware/repository/commits?per_page=1&path=qcom/sm8750' | grep 1311312b
```
