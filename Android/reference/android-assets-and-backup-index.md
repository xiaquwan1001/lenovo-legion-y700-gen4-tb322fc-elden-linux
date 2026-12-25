# Android 资产与备份索引（只读清单，2026-12-25 实查）

> 范围：原生 Android 相关备份/资产（a 槽启动链、super/vbmeta/slot/GPT、stock 固件、设备身份与槽属性取证）。
> 口径：**只读**——只 `ls` / `cat` 小清单，未读大镜像、未改任何备份、未复制任何 `.img`。
> 本文件所列 sha 全部**转抄**自现成的 manifest/报告（未复算大文件），每条注明来源文件或报告。
> 本文件不收录大二进制；`device/backup/` 与 `device/out/` 按 `.gitignore` 不入库（见 §4）。

## 0. 清单口径（易错，先看）

1. **路径前缀不统一**（历史仓根变化）：
   - `device/backup/HA2EXB0E-16+512/pre-unlock/SHA256SUMS`、`device/backup/stock-259/SHA256SUMS` 里的路径写作 `backup/...`（旧仓根）；
   - `device/backup/android-root-wechat-20261221/pre/SHA256SUMS.txt` 写作 `device/backup/...`（现仓根）；
   - `c0-baseline/SHA256SUMS` 写作 `./...`；`redeploy-20261224/SHA256SUMS.txt` 是裸文件名。
   → 校验时先按清单所在目录 `cd` 或重写路径，别直接 `sha256sum -c` 整套。
2. 同名/近名件**不一定同一 sha**：如 `stock-259/boot_a.img` = `d4772c11…`，而 `official-rom-15.10.259/boot.img`（= r110 时在机 `boot_a`）= `b428a31d…`；引用必须带目录+日期。
3. 分区大小/几何随手术变化：当前 LUN0 是 **18 项双轨表**（`super` 22 GiB、`userdata` 256.75 GiB、`linux17` 193 GiB）；`HA2EXB0E-16+512/gpt-list-pre-surgery.txt` 是旧的 32 项表（`userdata` 449.7 GiB），**不可当现态**。
4. `device/backup/HA2EXB0E-16+512/pre-unlock/` 与 `c0-baseline/` 等已入库白名单（txt/SHA）；其余 `device/backup/HA2EXB0E-16+512/*` 均 ignored。

## 1. `device/backup/HA2EXB0E-16+512/` 实查（24 个一级子目录）

### 1.1 顶层文件（Android 相关）

| 文件 | 大小 | 说明 / 清单 |
|---|---:|---|
| `SHA256SUMS.unlock` | 84 B | 仅 1 条：`d26e4e27482fb41fbf55f160b82f470e06ee76674b646f7925df8e23d188f8aa  sn-neko-zuxos.img` |
| `getvar-locked.txt` / `getvar-pre-android-20261011.txt` / `getvar-unlocked-1.1.txt` | ~11.5 KiB | fastboot getvar 基线（锁定/解锁前后） |
| `gpt-list-pre-surgery.txt` | 1.9 KiB | 旧 LUN0 32 项表头 + 项列表（`super 90504..5857671`、`userdata 5972392..123871226`）；历史快照，非现态 |
| `gpt_main0.bin` / `gpt_backup0.bin` | 24 KiB / 20 KiB | 早期 LUN0 GPT 主/备（10-03） |
| `gpt_new_{main0,backup0}.bin`、`gpt_post-surgery_{main0,backup0}.bin`、`gpt_before-esp-20261108-0934_{primary,backup}.bin`、`gpt_after-userdata-relabel-20261111.bin` | 5.5–24 KiB | 历次 GPT 手术快照（含 userdata 缩到 256.75 GiB + linux17 入表后的表） |
| `boot_b-before-vk72-20261009.img`、`boot_b-before-vk94-20261011.img`、`boot_b-before-vk185-20261107.img`、`boot_b-m1-baseline-f3-20261017.img` | 100 663 296 B 各 | **Linux** `boot_b` 备份（非 Android；列出以免误认） |
| `esp-boot.img-before-vk190-20261113.img` | 85 594 112 B | ESP boot 历史件（UEFI/Linux 侧） |
| `fetch-boot_b-20261017.img` / `fetch-dtbo_b-20261017.img` / `fetch-vbmeta_b-20261017.img` | **0 B** | `fastboot fetch` 不支持的实证（本机 ABL 不支持，禁止用 fetch 备份） |
| `sn.img`、`sn-neko-zuxos.img` | 356 B 各 | 序列号小件（`sn-neko-zuxos.img` 有上面那条 sha） |
| `vk40-ram-acceptance-dmesg.txt` | 258 KiB | 早期 Linux vk40 ram 验收 |

### 1.2 子目录（按用途）

| 目录 | 实查内容（关键件） | Android 相关性 |
|---|---|---|
| `redeploy-20261224/` | `SHA256SUMS.txt`（4 条，见 §1.3）；`lun0-{primary,backup}.bin`、`lun4-{primary,backup}.bin`；`pre/` 12 个 img；`post-eh/metadata-9d4feed6.img` | **2026-12-25 重部署的 Phase 0 基线**：GPT 双表 + 12 个 a/b 槽关键分区 pre 备份 |
| `edl-apply-readback-20261225-101321/` | `gpt4-{primary,backup}.bin`、`pre-write-{primary,backup}.bin`、`pre-write-snapshot.json`、`qdl-pre.log`、`qdl.log` | 2026-12-25 写 LUN4 GPT 前后读回（qdl log 记 2 写 2 读；sha 见 §1.3） |
| `edl-apply-readback-20261219-183241/` | `gpt0-{primary,backup}.bin`、`pre-write-{primary,backup}.bin`、`pre-write-snapshot.json`、`qdl*.log` | LUN0 GPT 写前/读回 |
| `edl-apply-readback-20261218-{194747,203326,204510,212756,213041}/` | 同结构（`gpt4-*` + pre-write snapshot + qdl log） | 12-18 系列 LUN4 GPT 读写往返（a 槽实验） |
| `edl-apply-readback-20261118-200922/`、`...-20261120-223802/`、`...-20261121-164957/` | 同结构 | 11 月 GPT 手术读写往返 |
| `edl-20261118/`、`edl-20261120-2208/`、`edl-20261120-2235/` | 6 个 LUN 的 `gpt{0..5}-{primary,backup}.bin` + `SHA256SUMS.txt` | 全 LUN GPT 快照（每个 13 文件） |
| `gpt-20261025/`、`gpt-20261214/` | 2 文件各（`main0/backup0` 或 `gpt_main0/gpt_backup0`） | LUN0 GPT 快照（`gpt-20261214` 处于 12-14 `pstoreblk` 手术期；sha 见 `android-gpt-audit-r111-20261215/gpt-dump-sha256.txt`） |
| `pre-unlock/` | 9 个 txt（`by-name.txt`、`getprop-locked.txt`、`key-props.txt`、`packages.txt`、`dumpsys-services.txt`、`sensorservice-locked.txt`、`settings-global.txt`、`settings-secure.txt`、`proc-partitions.txt` 0 B）+ `SHA256SUMS`（9 条） | **解锁前 Android 身份/属性基线**（Widevine L1 等） |
| `c0-baseline/` | 22 个 txt + `SHA256SUMS`（22 条）：`by-name.txt`、`getprop-all.txt`、`getprop-dalvik.txt`、`packages.txt`、`slot-props.txt`、`widevine-props.txt`、`drm-info.txt`、`dumpsys-*.txt`、`sensor-list.txt`、`virt-*.txt`、`gms-version.txt` 等 | 解锁后 / C0 真机 Android 取证基线 |
| `current-259/` | `by-name.txt`、`cmdline.txt`(0 B)、`df.txt`、`getprop-all.txt` | 259 态 Android 身份快照（10-03） |
| `dev-dump-20261117/` | 39 个固件/A-B 分区 dump + `SHA256SUMS.txt`：`abl_a/b`、`aop_a/b`、`cpucp_*`、`devcfg_*`、`featenabler_*`、`ddr.bin`、`hyp_a` 等 | 11-17 写回原厂 GPT 后的固件分区基线（含 SHA manifest） |
| `stock/` | `boot_b.img`、`dtbo_b.img`、`recovery_b.img`、`vbmeta_b.img`、`vbmeta_system_b.img` | 2026-10-03 降级前 b 槽 stock 备份（5 件，无 SHA 清单） |
| `unique/` | 21 个设备独有分区 dump（`part-{connsec,devinfo,dpm,frp,fsc,fsg,keystore,lenovolock,mdcompress,misc,modemst1,modemst2,persist,proinfo,qmcs,secdata,spunvm,ssd,tzsc,uefivarstore,xbl_sc_test_mode}.bin`）+ `MANIFEST.txt`（含每件 md5）+ `SHA256SUMS` | EDL 全量包不刷的独有分区唯一副本（含 `misc`、`frp`、`keystore` 等） |
| `m8ab-restart-20261030/` | `boot_b-*.img`、`gpt-sda/sde-*.bin`、`device-info.txt`、0 B 的 `gpt-$d-$part.bin`（脚本变量未展开的残留） | 以 Linux 侧为主 |
| `device-rescue-20261017/` | q28 救援采样（`q28-sampling-20261017/`、clk/pm summary） | 以 Linux/取证为主 |

- `redeploy-20261224/pre/` 实查 12 件（大小）：`boot_a.img` 100 663 296、`dtbo_a.img` 33 554 432、`init_boot_a.img` 8 388 608、`metadata.img` 67 108 864、`misc.img` 1 048 576、`rawdump.img` 268 435 456、`recovery_a.img` / `recovery_b.img` 104 857 600 各、`vbmeta_a.img` / `vbmeta_system_a.img` 65 536 各、`vendor_boot_a.img` / `vendor_boot_b.img` 100 663 296 各。
  ⚠ 该目录的 `SHA256SUMS.txt` **只列 4 个 GPT 件**，`pre/*.img` 不在这份 manifest 里；报告另记 `metadata.img` 已还原回 `0aa4d38c…`、`post-eh/metadata-9d4feed6.img`（`Android/android-aslot-redeploy-20261225.md` §5）。
- `pre-unlock/`、`c0-baseline/` 各带自带 manifest；`HA2EXB0E-16+512/` 顶层另有 `.triage-journal-*.tsv`（在 `device/backup/` 顶层，不在此单元目录内）。

### 1.3 关键 sha（转抄）

**(a) `redeploy-20261224/SHA256SUMS.txt`（4 条，2026-12-25 10:02–10:04）**

```
e9ffbb27c3c147a3969aea4d6f54900a311b65e5de58b92058abe29ceded8078  lun0-backup.bin
55c57bd7eec372ed27c76703b061a0816e4e243d8b897563de38be0000b0621d  lun0-primary.bin
db527fa8c818fb99be52d8f5150026dae07207781e08f561318f861997cff8e8  lun4-backup.bin
03bbc836aac1df22f5667471ca695692c6dc553d53c5247744c59f19cad629a5  lun4-primary.bin
```

`edl-apply-readback-20261225-101321/qdl.log` 尾部读回值与之吻合（`03bbc836…`、`db527fa8…`）。

**(b) `android-root-wechat-20261221/pre/SHA256SUMS.txt`（8 条，含 a 槽 root 前基线）**

```
418f6e468bb5a45ffff5dfa65eb2cfc36879394e6306ac9b4bfe12c197b26481  device/backup/android-root-wechat-20261221/pre/device-info.txt
e8206b81d5523d52c96f8f2eb11dfade3e80edcc4b76b796a7f74d6f45c25033  device/backup/android-root-wechat-20261221/pre/init_boot_a.bin
d1caffe1127e290f1d07caaf4a9092d28e7412e4243193637611f3836cd0fa8c  device/backup/android-root-wechat-20261221/pre/lun0-gpt-backup.bin
2e132da40fa755e8a8bb2d6565472da44f85903fa4ff368365b3532f3fe7fdbb  device/backup/android-root-wechat-20261221/pre/lun0-gpt-primary.bin
ff09692e599e09f778edc10c8792b3b396d30ce3a00ad3a1eb94cc5fb9c7ae37  device/backup/android-root-wechat-20261221/pre/lun4-gpt-backup.bin
f4624f6329986909e5b4caf1a04537be5687269b5c271775bf51d67200c516d8  device/backup/android-root-wechat-20261221/pre/lun4-gpt-primary.bin
ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7  device/backup/android-root-wechat-20261221/pre/misc-head4k.bin
419e01ac8af7345e69a0f7f43d0e08a71079e912c9add92a5748cf1876716f31  device/backup/android-root-wechat-20261221/pre/vbmeta_a.bin
```

**(c) `android-a-slot-r110-20261215/pre/sha256.txt`（12 条，`label sha` 两列）**

```
boot_a           b428a31dadc5db3f91620c1f4114f5ee7702e34e0789ed9bf84a878a49898f20
boot_b           ef62f790546d59b21c587922abfa06d5efeb15410b635c81e634a587c59d03e6
vbmeta_a         55929c1580d437ad9d5f43e897c37f0d6aa1f1469ffb8ede5928f4b43387f387
init_boot_a      e8206b81d5523d52c96f8f2eb11dfade3e80edcc4b76b796a7f74d6f45c25033
vendor_boot_a    326d5c328103ac6d1284773a11f09c8524582e9c264512734d5ba9079e4b9534
dtbo_a           45f517902d2271abe9c8bf6cab2cfa43a3126d89684fc7f956b823f03e0929a7
recovery_a       3807dd63ac74f1a090f554ef2958d12f0c4e093a8c5f05809d93b81ef59553eb
metadata         df4843e329ac03d28494c7e3150595f7dcfc2aa7a9bff5c19e7c2c8e8789d1e3
misc             ca6dc3b64ed590f8af9b78fa3177243f6ad22a1f8ada93de77a0e4c9a61e2fd0
super-head512k   67ff7604e59f5b70343846572f492d1d0b405a914fda9e4d86a1982affc47479
misc-head4k      ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7
logfs-seg0-64k   3684164b91dfdafb9133f31779b4ccea5334aa93c04350835e0886163750073f
```

**(d) 其他已读 manifest**

- `android-aslot-invest-20261218/pre/SHA256SUMS.txt`：`lun4-primary 0e112a0c…`、`lun4-backup 75aeb89e…`、`misc-head4k ad7facb2…`、`vbmeta_a 55929c15…`、`metadata-pre.img a4a7b81a…`。
- `android-aslot-root-r121-20261217/pre/SHA256SUMS.txt`：`lun4-gpt-primary 0e112a0c…`、`lun4-gpt-backup 75aeb89e…`、`misc-head4k ad7facb2…`、`logfs-seg0-64k aae66ef8…`；同目录 `sha256.txt` 记 `boot_b d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`（`boot_a/vbmeta_a/init_boot_a/vendor_boot_a/dtbo_a/recovery_a` 同 r110）。
- `android-aslot-ea-r128-20261217/pre/SHA256SUMS.txt`：`lun4-gpt-primary 0e112a0c…`、`lun4-gpt-backup 75aeb89e…`、`lun4-pre_main e896ade2…`、`lun0-gpt-primary 76fcca50…`、`misc-head4k ad7facb2…`、`logfs-seg0-64k 66a72aa7…`。
- `android-restore-20261218/gpt/SHA256SUMS.txt`：6 个 LUN 的主/备表 12 条（`gpt4-primary e896ade2…`、`gpt4-backup 75aeb89e…`，其余 10 条见文件）。
- `device/backup/stock-259/SHA256SUMS`（13 条，`backup/stock-259/...`）：`boot_a d4772c11…`、`boot_b 062fcad8…`、`recovery_a = recovery_b = dfaf3dde…`、`vbmeta_a 61b20210…`、`vbmeta_b 9b8bd348…`、`vbmeta_system_a 910e013b…`、`vbmeta_system_b 5d71d9f1…`、`dtbo_b dee38066…`、`init_boot_a 6c97450e…`、`init_boot_b 186fd9cd…`。
- `pre-unlock/SHA256SUMS`（9 条，`backup/HA2.../pre-unlock/...`）：`by-name 5a41a3ce…`、`getprop-locked 41cc3f5b…`、`key-props fed23f6d…`、`packages dcb80450…`、`settings-global 4b3e74e6…`、`settings-secure 108b607b…` 等。
- `c0-baseline/SHA256SUMS`（22 条，`./...`）：`by-name 05a4c0ed…`、`getprop-all 23c2dcf6…`、`slot-props abc3610c…`、`widevine-props b29dbd2c…` 等。
- 报告内引用的设备现态 sha（**转抄报告，未复算**；带日期）：
  - `boot_b`（vk212 回滚件）`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`（`route-plan-20261220-zuxos.md` §0.3、`android-root-wechat` manifest）；
  - `boot_a` = 原厂 Android `b428a31d…98f20`（r110 pre）；
  - `vbmeta_a` = 自签 flags1 `419e01ac…16f31`（`route-plan-20261220-zuxos.md` §0.3、wechat manifest）；
  - `super` 头 512K：12-20 报 `12c35980…`（原厂 super + 补丁），12-15 r110 报 `67ff7604…`（v1 slim）——**日期不同，不可互替**；
  - `metadata`：12-25 报告已还原为 `0aa4d38c…`；`post-eh` 为 `9d4feed6…`；12-18 损坏态 `a4a7b81a…`；
  - `misc` 头 4K 全 0 = `ad7facb2…`（多份报告一致）。
- GPT 全表 sha 清单另有仓内报告产物：`device/reports/artifacts/android-gpt-audit-r111-20261215/gpt-dump-sha256.txt`（含 `official-rom gpt_main0 6cf48fe0…`、`gpt_main4 ee0d8550…`、`gpt_post-surgery_main0 80ab46e5…`、`edl-20261118/gpt0-primary a463f39e…`、`gpt-20261214/gpt_main0 b0aef465…` 等）。

## 2. `device/backup/` 下其它 Android 相关资产（单元目录之外，实查）

| 路径 | 实查 | 说明 |
|---|---|---|
| `device/backup/official-rom-15.10.259/` | 89 个文件；`super_1..8.img`（`_3/_4/_6/_7` 为 `.zst`）、`boot.img` 100 663 296、`init_boot.img` 8 388 608、`vendor_boot.img` 100 663 296、`recovery.img` 104 857 600、`vbmeta.img` / `vbmeta_system.img` 65 536、`dtbo.img`、`gpt_main{0..5}.bin` / `gpt_backup{0..5}.bin`、`rawprogram*.xml`、`patch*.xml`、固件 `.mbn/.elf`、`COMPRESS-MANIFEST.tsv` | **原厂 15.10.259 全量线刷包**（a 槽 stock 基线）。`COMPRESS-MANIFEST.tsv` 6 条：`super_4.img` orig sha `756f288d…`（12.27 GB → zst 8.71 GB）、`super_3` `9fa82c7f…`、`super_6` `780e33b4…`、`super_7` `9f3f4057…`、`lenovocust_1` `dc7e39f2…`、`NON-HLOS.bin` 未压缩硬链 |
| `device/backup/stock-259/` | 13 个 img + `SHA256SUMS` | 另一套 stock 分区备份（10 月；sha 见 §1.3）；与 official-rom 15.10.259 非同一套 |
| `device/backup/fw/tb322fc-edl/` | 原厂固件/线刷件（`rawprogram{1..5}.xml`、`rawprogram_save_persist_unsparse0.xml`、`patch*.xml`、`gpt_main/backup*.bin`、`xbl_s_devprg_ns.melf` 1 697 740 B 等；`boot.img` 等与 official-rom 有硬链 nlink=2） | EDL 全量线刷与 loader 来源 |
| `device/backup/android-a-slot-r110-20261215/`（1.6 M） | `pre/` `post-e1/` `post-e1-fallback/` `post-e3/` `final/` | r110 a 槽两发（E1/E3）证据（bcb/logfs/slot-attr/adb 文本） |
| `device/backup/android-aslot-ea-r128-20261217/`（444 K） | `pre/`（gpt/misc/logfs/qbootctl/slot-attr）+ `restore-readback/` | r128 E-A 前基线与恢复读回 |
| `device/backup/android-aslot-invest-20261218/`（8.5 G） | `pre/` `stock/` `restore-readback/` `e-i-reset-readback/`（含 `super_v1_prefill.img`、`readback-*16m.bin`、r0–r4 LBA 块） | 12-18 a 槽调查（大件，勿复制进仓） |
| `device/backup/android-aslot-root-r121-20261217/`（1.6 M） | `pre/` `post-a-recovery/` `post-a-linux/` `final/` | r121 a 槽进 recovery 的取证与最终态 |
| `device/backup/android-restore-20261218/`（276 K） | `gpt/gpt{0..5}-{primary,backup}.bin` + `SHA256SUMS.txt` | 12-18 破坏前 6 LUN GPT 双表备份 |
| `device/backup/android-root-20261119/`（8.1 M） | `pre/`（含 KSU/AVB 预备件） | 11-19 root 准备 |
| `device/backup/android-root-wechat-20261221/`（8.7 M） | `pre/` 8 件（见 §1.3b） | 12-21 root/微信实验前基线 |
| `device/backup/slot-probe/` | `misc_from-linux-b.bin`、`gpt-{prim,back}_S1_linux-b.bin`、`uefivarstore_*.bin`、`devinfo_from-linux-b.bin`、`retry/` | 早期槽探针 |
| `device/backup/rawdump.img`（256 MiB）、`dtbo_a.img`（32 MiB）、`dtbo_a-pre-uefi-20261110.img`、`vbmeta_a-orig-20261110.img`、`vbmeta_b-20261110.img` | 零散件 | `rawdump.img` = 12-18 a 槽 minidump 取证副本；`dtbo_a-pre-uefi-*` = 原厂 dtbo（UEFI a 槽准备前备份） |

## 3. 运行产物与证据目录（`device/out/`，不入 git；实查存在）

- `device/out/phase0-redeploy-20261224/` 存在：`00-baseline.txt` … `23-ei-fixed-clear-misc-observe.log`、`SHA256SUMS.txt`、
  子目录 `debug-revert-sysa/`、`ei-new-rb/`、`ei-pre-rb/`、`ei-true-pre/`、`logfs-after-a-attempt.img`（`Android/android-aslot-redeploy-20261225.md` §5 有索引）。
- 其它：`device/out/android-a-slot-r110-20261215/`、`android-aslot-ea-r128-20261217/`、`android-aslot-invest-20261218/`、
  `android-aslot-root-r121-20261217/`、`android-restore-20261218/`、`android-root-20261119/`、`android-gpt-audit-r111-20261215/`、
  `android-super-20261118/`、`android-min-avb-20261118/`、`android-v3-bringup-20261120/` 等（`ls device/out` 实查）。
- 报告：`device/reports/android-*.md`（12 篇，见 `device/reports/`）；机器可读产物在 `device/reports/artifacts/android-*/`。

## 4. 只读与不入库纪律

- `.gitignore`：`/device/backup/*`（仅白名单 `device/backup/elden-dump.txt`、`HA2EXB0E-16+512/*.txt`、`SHA256SUMS.unlock`、`pre-unlock/*.txt`+`SHA256SUMS`、`fw/README.md`）；`/device/out/*` 仅保留 `*.manifest`。
- 未复制任何 `.img`/二进制进 `Android/reference/`；本索引仅登记路径与既有 manifest/hash。
- 归档 `.img` **不要**原地跑 `fsck.f2fs -l` 等改写工具（会改文件）；`fastboot fetch` 本机 ABL 不支持（`fetch-*.img` 均为 0 B）；备份/写盘前先 dump 并记回滚路径。
