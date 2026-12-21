# 云盘归档 20261203 — 读数抄回仓内（`backup/out-history-20261105` 等 9 件）

> 结论先行：2026-12-03 磁盘瘦身轮把 9 个本地纯存档打成 `.tar.zst`/`.tar` 上传科大云盘
> `pan:backup/archive-20261203/`，并按「check 通过才删源」的口径删了部分本地原件。
> **但仓内一个字都没记**（`grep -rln "archive-20261203|pan.ustc" reports/ versions/ TASKS/ RESOURCES/ INDEX.md`
> 在 2026-12-04 本轮现查 = **0 命中**）⇒ check-doctor §5d 把该批覆盖的 **109 件 `out/*.img` 判成「真丢件」（FAIL）**，
> 而事实是「实物在云盘、可恢复、只是不在本地」。本报告 = 把云端读数抄回仓内，堵住这个根因。
> 台账落 `versions/offsite-archives.tsv`；逐件豁免账落 `versions/vk-kernel-identity-retired.tsv` 的 `offsite:` 行；
> 门的三态改造见 `scripts/vk-identity.py`（§5d 现报 WARN 而非 FAIL），本轮执行账 = `archive/20261219-reports-old/offsite-ledger-20261204.md`。

## 0. 现查方法与边界（可复跑）

云盘 = 科大云盘 `pan.ustc.edu.cn`（Seafile，WebDAV `https://pan.ustc.edu.cn/seafdav/`），rclone 远端名 `pan:`。
**必须绕代理**，否则连不上；本轮全程**只读**（`lsd`/`lsl`/`cat`），未做任何写操作：

```bash
timeout -k 5 180 env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsd pan:
timeout -k 5 180 env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone lsl pan:backup/archive-20261203
timeout -k 5 180 env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone cat pan:backup/archive-20261203/SHA256SUMS
timeout -k 5 180 env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' rclone cat pan:backup/archive-20261203/MANIFEST.md
```

本轮跑过的写操作 = **0**；`copy/sync/delete/purge/move` = **0**；设备 = **零接触**。

## 1. 云端实物清单（2026-12-04 现查 `rclone lsl pan:backup/archive-20261203`）

| 云端文件 | 字节 | 云端 mtime | sha256（= 同目录 `SHA256SUMS`） |
|---|---|---|---|
| `y700-out-history-20261105.tar.zst` | **7,978,960,432** | 2026-12-03 15:25:42 | `52b549742ccf5179267021e78325b6558c31cac4455f6eac30a332fadd9ac9c0` |
| `P40pro-stock-4.2.0.121.tar.zst` | 7,029,753,934 | 2026-12-03 15:27:42 | `e2cbc1213a236033cf5cb900c6f4d971ad29db14f8444c31d29d9fe894178be8` |
| `mprime-residues-20261020.tar` | 9,789,614,080 | 2026-12-03 15:30:31 | `143d6cf6edbc1f3287010c203ad8b5be7f1f293c06da016f36c5cbbb8fee4afb` |
| `lobcorp-remake.frozen-2026-11.tar.zst` | 1,743,873,078 | 2026-12-03 15:13:06 | `a65032cb8d7b3656a6f1b6f86d7606c12b384c2eaf816781313fa5d4313a9413` |
| `dl-droidloom-49.tar.zst` | 980,991,300 | 2026-12-03 15:12:28 | `9f1981829ee43d99bf5778abe963c40830e13ce52d48eb07806133fe4fbef6f4` |
| `mprime` 之外：`apk-20261125.tar.zst` | 747,920,229 | 2026-12-03 15:12:04 | `49fc41625682af3e0d14f3ce374e669bb8e32c386215333f6799623e96265805` |
| `hw-vmcore-20261120.tar.zst` | 393,254,656 | 2026-12-03 15:11:49 | `12af622daefb2c518a15481aa22949e5e9c795c5c9fe3f7106bb38ea3834ed93` |
| `lobcorp-remake-rs.runs-archive-2026-11-26.tar.zst` | 83,042,991 | 2026-12-03 15:11:20 | `9c4b707055faf55b15dcb3135c235a474df95cee0c919607d0a84c7ec325df5a` |
| `MANIFEST.md` | 3,548 | 2026-12-03 15:39:01 | —（sha256 见 §2） |
| `SHA256SUMS` | 782 | 2026-12-03 15:33:19 | —（自身不在自己清单里） |

- 8 个归档件 + 2 个说明件 = **10 个对象**；`rclone size pan:backup` = **18 objects / 28.837 GiB**（含该库其它子目录）。
- `SHA256SUMS`（782 B）只列 **8** 个归档件 ⇒ 任务口径里的「9 个归档文件的大小与 sha256」按实物 = **8 件有 sha**
  （第 9 个 `y700-official-rom-15.10.259.tar.zst` 判定与云端既有 ROM 重复，**未上传**、残件已删，见 §3）；
  本报告把 8 件的字节 + sha 全部抄回，**没有省略**。
- 一致性抽查：`rclone cat …/MANIFEST.md | sha256sum` = `3d168931c5b81bd54987084a56b5435dd2bb8c9cfc10f378f54d8e676ccc45b1`
  与本地暂存 `~/cloud-archive-20261203/MANIFEST.md` **逐字节相同** ⇒ 抄录的是同一份说明件。
- 本地暂存目录 `~/cloud-archive-20261203/`（38 GB）现只剩 `MANIFEST.md`/`SHA256SUMS`/`pack.sh`/`pack.log`/
  `upload.sh`/`upload.log`/`pan-login.sh`（7 件），归档本体已在上传后删除。

## 2. `SHA256SUMS` 原文（`rclone cat pan:backup/archive-20261203/SHA256SUMS`，逐字抄）

```
143d6cf6edbc1f3287010c203ad8b5be7f1f293c06da016f36c5cbbb8fee4afb  mprime-residues-20261020.tar
49fc41625682af3e0d14f3ce374e669bb8e32c386215333f6799623e96265805  apk-20261125.tar.zst
9f1981829ee43d99bf5778abe963c40830e13ce52d48eb07806133fe4fbef6f4  dl-droidloom-49.tar.zst
12af622daefb2c518a15481aa22949e5e9c795c5c9fe3f7106bb38ea3834ed93  hw-vmcore-20261120.tar.zst
a65032cb8d7b3656a6f1b6f86d7606c12b384c2eaf816781313fa5d4313a9413  lobcorp-remake.frozen-2026-11.tar.zst
9c4b707055faf55b15dcb3135c235a474df95cee0c919607d0a84c7ec325df5a  lobcorp-remake-rs.runs-archive-2026-11-26.tar.zst
e2cbc1213a236033cf5cb900c6f4d971ad29db14f8444c31d29d9fe894178be8  P40pro-stock-4.2.0.121.tar.zst
52b549742ccf5179267021e78325b6558c31cac4455f6eac30a332fadd9ac9c0  y700-out-history-20261105.tar.zst
```

## 3. 云端 `MANIFEST.md` 关键内容抄录（全文 3,548 B 在云端，此处为判据相关部分）

打包/校验/删源纪律（原文口径）：

- 打包：`tar -C <源父目录> -cf - <源名> | zstd -3 -T6`（脚本 `pack.sh`，幂等，`--force` 重打）；
  `mprime-residues` 实测压不动（1.00）⇒ 原样 `tar`。
- 上传：`upload.sh` 先 `rclone copy --checksum`（WebDAV 无哈希 ⇒ 实测回落 `--size-only`，见 `upload.log` 首行 NOTICE），
  再 `rclone check --one-way --checksum`。
- **删源条件 = 「check 通过」**（MANIFEST 原话）：`upload.sh` 在 rc=0 时打印待删清单并写
  「校验通过。确认远端可下载任一文件后，再删本地原件（本节留给人工/父代理执行）」。
- 完整性自检（2026-12-03，打包机侧）：8 个 `.tar.zst` 全部 `zstd -t` 通过；`mprime` 的 tar `tar -tf` 通过；
  `SHA256SUMS` 覆盖全部文件，合计 38 GB。

重复项处置（2026-12-03）：`backup/official-rom-15.10.259`（16 GB）**未上传** —— 云端
`pan:y700平板zuxos/TB322FC_15.10.259.zip`（11,459,851,193 B）已是同版本官方 ROM 包，本地 tar 判定重复已删。
⇒ **注意**：该行的「重复」判断只比了「同版本 ROM」，未对 tar 内 15 个分区镜像逐个与 zip 内件对 sha；
本地解包目录当时仍保留。**这是一个未闭合的等价性断言**，别当已证事实引用。

回滚演练记录（2026-12-03 15:5x，原文）：删 `~/archive/lobcorp-remake.frozen-2026-11` 后 lobcorp
`env/verify.sh` 出现 5 个 FAIL ⇒ 从云端回取 1.7 GB 解包，恢复 `PASS=69 FAIL=0 / 122.1 s`。
⇒ 同一批归档里**只做过这一件的「云盘→本地」回滚**；`y700-out-history-20261105.tar.zst` **从未回取过**
（`versions/offsite-archives.tsv` 的 `restored_from` 因此写「尚未取回」，不写成「已演练」）。

## 4. `backup/out-history-20261105` 专项（本仓唯一直接受害件）

| 事实 | 值 | 出处 |
|---|---|---|
| 本地原目录 | `backup/out-history-20261105`（141 img + `ARCHIVE.tsv` + `ROLLBACK.sh`） | `versions/backup-manifest.tsv:27`（原 KEEP-CRITICAL 行） |
| 本地原体积 | 8,134,336,119 B | 同上 |
| 云端归档 | `pan:backup/archive-20261203/y700-out-history-20261105.tar.zst` | `rclone lsl`（§1） |
| 云端体积 | 7,978,960,432 B（≈7.43 GiB，压缩比 0.98 ⇒ 镜像本就高熵，压缩几乎无收益） | 同上 |
| 归档 sha256 | `52b54974…dd9ac9c0` | 云端 `SHA256SUMS`（§2） |
| 本地现状 | **不存在**（`ls -d backup/out-history-20261105` = No such file or directory） | 2026-12-04 现查 |
| 覆盖的本仓悬空身份行 | **109/109** | `archive/20261219-reports-old/offsite-ledger-20261204.md` §1 |

恢复方式（唯一权威一行 = `versions/offsite-archives.tsv` 的 `restore_cmd`；展开即：

```bash
env -u http_proxy -u https_proxy -u all_proxy NO_PROXY='*' sh -c \
  'mkdir -p /tmp/restore-20261105 && cd /tmp/restore-20261105 \
   && timeout -k 10 3600 rclone copy pan:backup/archive-20261203/y700-out-history-20261105.tar.zst . \
   && timeout -k 10 600 rclone cat pan:backup/archive-20261203/SHA256SUMS > SHA256SUMS \
   && sha256sum -c SHA256SUMS --ignore-missing \
   && tar -I zstd -xf y700-out-history-20261105.tar.zst -C /home/xuqianhui/y700-elden/backup/'
```

解包落点 = `backup/out-history-20261105/`（tar 内存的是相对源父目录的名字）；恢复后 `scripts/out-archive.py`
的 `ARCHIVE_GLOB` 扫描与 `versions/vk-kernel-identity.tsv` 身份表自然重新对上（身份表行一直未抽走）。
**恢复前先取 7.5 GB 磁盘余量**（现查 `/` = 234 G 可用）。

## 5. 为什么「本地零记录 = 风险」（本轮事故的机制，不是感想）

1. **账目闸只认盘**。§5d 的判别力 = 「身份表有行 + 盘上无文件 + 未登记退役 ⇒ FAIL 真丢件」。
   它不知道云盘存在，正如它不该知道。删本地而不写台账，等价于**让门在说谎和沉默之间选了沉默**：
   本轮实测该门把 109 件可恢复件报成「真丢件」（`05-vk.sh` 改前 21 条 FAIL 里的 1 条长列表）。
2. **文档会跟着旧账继续说谎**。`backup-manifest.tsv` 写 `KEEP-CRITICAL`、`TASKS/G1.md:5` 写
   「到 `backup/out-history-20261105/<件>` 找」、`RESOURCES/README.md` 三处写「归档目录里」——
   四处**同时**指向一个不存在的目录。下一轮按文档办事的人会 `ls` 到一个空指处，然后重新做一次调研。
3. **唯一副本 + 无恢复路径 = 单点**。本地删除后云盘就是唯一副本，而仓内没有任何一行写着「怎么取回」；
   真正需要某件历史镜像做取证对比时（`PITFALLS #512/#513` 那类静默损坏取证就靠历史件），
   恢复路径要靠现场猜 rclone 语法。
4. **`ARCHIVE.tsv`/`ROLLBACK.sh` 也在归档内**：仓内连「141 件逐个 sha」的原始清单都没有本地副本。
   本轮不是重造它，而是指出**仓内已有等价的逐件 sha 账**（`versions/out-images-sha256-20261105.tsv`
   的 `path` 列 = 110 行指向该目录、sha 为 O_DIRECT 读所得）⇒ 覆盖性核对因此可在**不下载 7.4 GB** 的前提下做完。
5. **写进数据而不是写进记忆**：本次修复把口径落成三件可核的东西 ——
   `versions/offsite-archives.tsv`（在哪儿/怎么校验/怎么取回）、
   `versions/vk-kernel-identity-retired.tsv` 的 `offsite:` 行（逐件 sha + 字节 + 归属归档）、
   `scripts/vk-identity.py` 的三态报法（OK/WARN/FAIL，带 selftest 六条新用例与两条变异负向验证）。

**后续纪律（建议父代理收进 AGENT-OPS）**：上云删本地 = 一个提交里必须同时含
「`rclone check --one-way` 的 rc 与远端 `lsl` 读数」+ `versions/offsite-archives.tsv` 新增行 +
受影响台账（`backup-manifest.tsv` 状态改 `KEEP-OFFSITE`）；缺一不许删。

## 6. 待办（不在本 lane 面内，登记用）

- `y700-out-history-20261105.tar.zst` 尚未做「云盘→本地」回取 + `sha256sum -c` 实测（同批只做过了 lobcorp 那件）；
  做一次才算「备份可用」而非「备份在」。
- `SHA256SUMS` 的哈希是**打包机本地算的**，WebDAV 不支持 `--checksum` ⇒ 云端完整性只由 `rclone check --one-way`
  的**尺寸**比对间接保证（`upload.log` 首行 NOTICE 为证）。云端重算哈希需要一个能读远端内容的窗口。
- `backup-manifest.tsv` 其余 `alt_source` 写「云备份 20261016」的行（gpt/misc/rawdump/sde-gpt-*/slot-probe）
  同样**没有** `remote` 级台账：那一轮的云端实物本轮未查，属同类风险，需单独一轮 `rclone lsl` 核。
- `official-rom-15.10.259` 与云端 zip 的「重复」判定未逐件对 sha（§3），闭合前别删本地解包目录。
