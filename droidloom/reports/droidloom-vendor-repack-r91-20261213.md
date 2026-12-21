# droidloom `vendor.raw.img` 离线重打包演练（r91，2026-12-13，**零设备写**）

> 任务口径：推进 `TASKS/next/T131.md` 的 **Step 0 = vendor 镜像可行性（P1-b）**，**本轮只做主机侧离线演练**。
> **零 ssh / adb / fastboot / device-ctl，不刷写、不改设备分区、不登录任何账号、不 git commit。**
> 证据分级：**[实测-本机]** = 本轮在主机上跑出来的原始输出（产物落 `out/droidloom-r91*/`）；
> **[实测-源码]** = 本轮只读现查 `~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3`（逐条给 文件:行）；
> **[实测-仓内]** = 仓内已落盘报告的读数（引到节）；**[推断]** = 有依据的机制推断；**[未验]** = 明确未取。
> 判词底座不重做：`reports/droidloom-cam-sensor-feasibility-r87-20261212.md`（下称 r87）§2.2/§5 #6、
> `reports/droidloom-sensors-project-r89-20261212.md`（下称 r89）§0/§3 Step 0、`TASKS/next/T131.md`(c)。

## 0 结论（一页）

| 项 | 读数 |
|---|---|
| **演练结论** | ✅ **PASS**（`out/droidloom-r91/11-summary.json` 的 `verdict=PASS`，脚本 rc=**0**；**61 与 64 两代各跑一遍都 PASS**） |
| **差异条数** | **added=1 / removed=0 / changed=0**（`out/droidloom-r91/08-diff.tsv` 只有 1 行 `ADDED /bin/hw/droidloom-probe`） |
| **P1-b 可行性（Step 0 的问题）** | **可行**：`debugfs -w` 可在宿主本地改写 `vendor.raw.img`，加件后 `e2fsck -fn` **rc=0 clean**，其余 **211 个文件的内容 sha 与 mode/uid/gid/size 全等**，镜像 size 不变（1 073 741 824 B）、非 sparse、ext4 magic 完好 |
| **物料（源镜像）** | `/home/xuqianhui/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/images/images/vendor.raw.img`（61 代包内件 = 设备现役代次）<br>`size=1073741824` B，`sha256=33894388d071f6f136a96a79c56f98d0bbbefd3f6cda85a910a5955002158b88`，**ext4（magic 0xEF53）非 sparse**，label `vendor`、last-mounted `/vendor`、UUID `2b96c597-1e2f-5ee1-9851-c4a9fa9de36e` [实测-本机] |
| **脚本** | `patches-userland/droidloom-vendor-probe-20261213/probe.sh`（+ `payload/droidloom-probe`、`README.md`） |
| **工具链** | `debugfs`/`e2fsck`/`dumpe2fs`/`file`/`fdisk`（e2fsprogs 1.47.2）现成，**不需要 root、不需要 loop mount、不需要 simg2img**（镜像本身不是 sparse） |
| **上游闸（本轮新返现，对 P1 有用）** | supervisor 启动前对 vendor 镜像只查两道：**非 sparse**、**偏移 1024+56=1080 处 ext4 magic**（`development.rs:173-185`、常量 `:32-34`）；演练镜像**两道都过** [实测-源码]+[实测-本机] |
| **口径修正（推翻了旧记账）** | vendor 镜像是 **`loop,ro,nodev,nosuid` 只读挂载**（`development.rs:803` 传 `read_only=true` → `mount_image` `:1041-1058`），**不是**「本地生成的可写层」（`archive/20261219-reports-old/droidloom-54-device-window-20261129.md:55` 的措辞过时）[实测-源码] |
| **新发现维护风险** | 上游 `packaging/install-runtime:104-108` 用 `diff -qr payload/images /var/lib/droidloom/images/current` 判「镜像可复用」；本地重打后**不再相等** ⇒ 下次上游升级会把 `current` 重指到包内全新镜像目录 ⇒ **本地重打被静默回退**（安全但需重做）。见 §4.2 |
| **做了什么 / 没做什么** | 做了：镜像定位、fs 判定、复制、注入、fsck、全树逐件对账、交叉校验、回滚命令、**61 与 64 两个代次各跑一遍**（都 PASS）。<br>**收尾清理**：演练后已删 2×1.1 G 镜像副本与 64 代解包树（`out/droidloom-r91/vendor-r91-{base,probe}.img`、`out/droidloom-r91-64/src/`），保留 `11-summary.json`/`0*.tsv`/脚本；复跑用 `probe.sh` 重建，sha 见本表。<br>没做：**任何设备动作**；cell 冷启验证；VINTF xml / init rc / SELinux 的 cell 侧行为（§6 未验面） |

## 1 物料与工具链

### 1.1 镜像定位（本轮实测）

搜法（全部只读，`timeout -k` 包裹）：`find backup out -name 'vendor*.img'`、`find /home … -name 'vendor.raw.img'`。

| 代次 | 路径 | size | sha256 | 备注 |
|---|---|---|---|---|
| **61（主料，设备现役）** | `~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/images/images/vendor.raw.img` | 1 073 741 824 | `33894388…158b88` | 从 `droidloom-image-0.1.0-61-aarch64.pkg.tar.zst` 解出（本机 mtime 12-04 20:08）；设备 12-12 已回滚到 61（`reports/droidloom-64-land-r89-20261212.md` §0） |
| **64（换代预演）** | `out/droidloom-r91-64/src/usr/lib/droidloom/images/images/vendor.raw.img`（本轮从 `out/droidloom-64/dl/droidloom-image-0.1.0-64-aarch64.pkg.tar.zst` 解出） | 1 073 741 824 | `eb0551fe…14bea2a3` | 包内也只带 `vendor.raw.img` 一件（52 字节 sha 见 `11-summary.json`）[实测-本机] |
| 58 | `~/dl58/image/usr/lib/droidloom/images/images/vendor.raw.img` | 1 073 741 824 | （未取） | 更老代次，未参与演练 |
| 54 | `~/elden-cache/build/droidloom-54-pkgs/image/…/vendor.raw.img` | 1 073 741 824 | （未取） | 更老代次，未参与演练 |

**为什么用包内件而不是设备现役件**：本轮**零设备**（任务硬约束），拿不到设备上那份的 sha。取包内件的前提是
「设备现役镜像未被本地改过」——`reports/droidloom-64-land-r89-20261212.md` 记 12-12 的回滚是「从 61 runtime 包单取 4 件
装回」，未涉及 image 包 ⇒ **[推断]** 设备 image 仍等于 61 包内件；**逐字节相同属 [未验]**（§3 判据 0 就是补这一刀）。

### 1.2 文件系统判定 [实测-本机]（`out/droidloom-r91/00-source.txt`、`01-fs-before.txt`）

```
file: Linux rev 1.0 ext2 filesystem data, UUID=2b96c597-1e2f-5ee1-9851-c4a9fa9de36e, volume name "vendor" (extents) …
dumpe2fs -h: magic 0xEF53 / block size 4096 / block count 262144 / inode count 65536
             features: ext_attr dir_index filetype extent sparse_super large_file huge_file uninit_bg dir_nlink extra_isize
             state clean · Last mounted on: /vendor · Reserved block 0
du -B1 = 1073745920 ≥ size 1073741824  ⇒ **非稀疏**（块全分配）
fdisk -l = 无分区表（裸 ext4，不是 GPT/MBR 套壳）
e2fsck -fn（源镜像）= 5 遍全过、无修复行、rc=0
```

要点：**没有 `has_journal`、没有 `64bit`、没有 `metadata_csum`、没有 `flex_bg`** ⇒ 无日志需要重放，
`debugfs` 的原地写不涉及日志回滚；`file` 叫它 ext2 是因为缺 journal 位，实际是 ext4 特性集（extent 在）。

镜像内用量：**240 个 inode 已用 / 65 536**，**21 220 块已用 / 262 144**（≈ 8.1%，即 **~920 MiB 空闲**）
⇒ 要塞 T131 的三件（HAL 二进制几百 KB + 一份 xml + 一份 rc）在空间上毫无压力 [实测-本机]。

### 1.3 工具链（现成，无缺件）

| 工具 | 版本/路径 | 用途 |
|---|---|---|
| `debugfs` | `/usr/sbin/debugfs` e2fsprogs 1.47.2 | 只读列/读、`-w` 原地写（**不需要 root、不需要 loop**） |
| `e2fsck` | 同上 | `-fn` 只读一致性检查 |
| `dumpe2fs` | 同上 | 超级块读数（UUID/块数/空闲块/inode） |
| `file` / `fdisk` / `du` / `df` / `sha256sum` / `od` | 系统自带 | fs 判定 / 空间预算 / 对账 |
| `scripts/android-img-lswalk.py` | 仓内件 | 全树元数据 TSV（type/mode/uid/gid/size/path），纯 `debugfs` 递归 |
| `simg2img`/`img2simg` | `/usr/bin`（有） | **本轮未用**——镜像非 sparse，无转换需求 |

## 2 演练链与读数（`probe.sh`，产物 `out/droidloom-r91/`）

一次完整跑：**11.7 s**（61 代，含 2×1 GiB 复制）/ **14.3 s**（64 代，`KEEP_IMAGES=0`）；峰值磁盘 **2.1 GiB**。

| 步 | 动作（命令形状） | 读数 [实测-本机] |
|---|---|---|
| S0 | 前置：工具/镜像/`df` 预算（`需要 = 2×size + 300 MiB`） | `src=1073741824`，`avail=1.52e11`，`need=2462056448` ⇒ 过 |
| S1 | `file` + `dumpe2fs -h` + `fdisk -l` + `/`、`/bin`、`/bin/hw`、`/etc/init`、`/etc/vintf/manifest` 节选 | 0xEF53 / 非 sparse / `/bin/hw` 11 件（**无 sensors 件**，与 r87 §1.2 一致）/ `/etc/init` 12 个 rc / manifest 14 份 xml **无 sensors** |
| S2 | `cp --reflink=auto` 源→`vendor-r91-base.img`→`vendor-r91-probe.img` | 两份 sha 均 = 源 sha ⇒ `copy_integrity=OK` |
| S3 | `debugfs -w -R 'write payload /bin/hw/droidloom-probe'` + `sif mode 0100755 / uid 0 / gid 2000 / mtime …` | `Allocated inode: 241`；改后 `/bin/hw` **12 件**，新件 `100755 0:2000 52B`；`cat` 出来的内容与 payload 逐字一致 |
| S3b | supervisor 两闸自检：前 4 字节 ≠ `ed 26 ff 3a`；偏移 1080 = `53 ef` | base/probe 均 `sparse_magic=00000000 OK` / `ext4_magic@1080=53ef OK` |
| S4 | `e2fsck -fn`（只读检查改后镜像） | **rc=0**，5 遍全过、无修复行；`241/65536 文件（1.2% 不连续），21221/262144 块` |
| S5 | `dumpe2fs -h` 改后 | UUID **不变** `2b96c597-…`、block count **不变** 262144、state `clean`；**free blocks 240924→240923（−1 块=4 KiB）**、**free inodes 65296→65295（−1）** |
| S6 | `scripts/android-img-lswalk.py` 全树元数据 | base 230 行（211 F + 19 D + 0 L）；probe **231 行**（+1 F） |
| S7 | 逐件内容 sha（`debugfs -R 'cat <path>' \| sha256sum`，211/212 次） | 两棵树各一份 manifest（`07-content-*.tsv`） |
| S8 | 差异分类（added/removed/changed；changed 判 type/mode/uid/gid/size/sha 任一变） | **added=1 / removed=0 / changed=0**；唯一新增行：`ADDED /bin/hw/droidloom-probe type=F mode=100755 uid=0 gid=2000 size=52 sha=743bca59…3ff0e` |
| S9 | `rdump` 提取整棵树，逐件与镜像内 sha 交叉校验（防「提取保真度」造成的假绿） | `base files=211 mismatch=0`、`probe files=212 mismatch=0` |
| S10 | 生成回滚命令（本地 + 将来上机；**本轮不执行**） | `10-rollback.txt` |
| S11 | 判定：fsck=0 且 added=1 且 removed=0 且 changed=0 且 base_sha==src_sha 且两闸 OK | `verdict=PASS`，脚本 rc=0（**两次独立运行 + 64 代各一次，均 PASS**） |

镜像级 sha（**预期就不同**，说明见下）：61 代 `base=33894388…158b88` → `probe=e652c203…77d932`；
64 代 `base=eb0551fe…14bea2a3` → `probe=94560ba8…d9361`（**以当次 `11-summary.json` 读数为准**）。

⚠️ **可复现性的诚实说明**：`probe.img` 的**整镜像 sha 逐次运行会变**——`debugfs -w` 把超级块 `Last write time`
刷成当前时刻（`01-fs-before.txt` = `Fri Dec 4 20:18:59 2026` → `05-fs-after.txt` = 当次写入时间；
`Filesystem created`/`Last checked` 不变）⇒ 整镜像**不是位级可复现**的。**可复现的是文件树**：`payload` sha
（`743bca59…`）、`/bin/hw/droidloom-probe` 的 mode/uid/gid/size/sha、其余 211 件的 sha，每次运行一致（S7/S8 逐次核对）。
契约要的不变量本就是「文件树」不是「镜像字节」；要位级可复现需额外钉死超级块时间字段，对 cell 无意义，本轮**未做**。

**为什么"镜像 sha 变了"不算破坏**：插一个文件必然改**超级块计数（free blocks/inodes）、组描述符位图、以及
`/bin/hw` 的目录块**，镜像级 sha 一定变；契约是**逐件内容不变**（S7/S8 证明）。回滚也不靠"删掉再 sha 回到原值"，
而是**回写备份镜像**（`base.img` 由 `cp` 得到，与源逐字节相同，S2 已对账）。

次要观察（不影响结论）：`sif mtime 20261213000000` 在 `debugfs ls` 里显示成 `13-Dec-2026 08:00` —— debugfs 按本地时区
解析时间串，显示偏移 8 h；若需严格确定可改用 `mtime @<epoch>`。本轮**仅**为可复现性设它，与功能无关。

## 3 上机判据（将来怎么验；**本轮一条都没执行**）

> 全部命令写成可直接贴的形状。设备侧动作**需要用户放行 + 设备写**，本轮零设备。含 `device-lock` 的规矩照
> `TASKS/next/T131.md` / r89 §2：设备侧一律串行持锁。

**判据 0（先记账，零成本，必须先做）—— 设备现役镜像到底是哪一份**
```sh
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "readlink -f /var/lib/droidloom/images/current; \
  ls -l /var/lib/droidloom/images/current/images/vendor.raw.img; \
  sha256sum \$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img; \
  stat -c%s \$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img"
'
```
- 为什么必须：cell 实际挂的是 `cell.json` 的 `vendor_image = /var/lib/droidloom/images/current/images/vendor.raw.img`
  （`out/droidloom-64/cell-spec-arm64.json:11-12`，同上游 `packaging/cell-spec-arm64.json`），而 `current` 是
  **符号链接**（`packaging/install-runtime:157` 用 `mv -Tf .current-new current` 建）⇒ 真身是
  `/var/lib/droidloom/images/<artifact_id>/images/vendor.raw.img` [实测-源码]。
- **绿** = `sha256` 与本报告 §1.1 的 61 代 `33894388…158b88` **相同** ⇒ 本轮演练可原样上机。
- **红** = 不同 ⇒ 先取回设备那份、对**它**重跑一次 `probe.sh`（`SRC=` 指向取回件），再上机。

**判据 1（装 + 冷启；设备写）**
```sh
scripts/device-lock.sh bash -c '
timeout -k 3 300 scp out/droidloom-r91/vendor-r91-probe.img root@192.168.7.1:/root/vendor-r91-probe.img'
scripts/device-lock.sh bash -c '
timeout -k 3 120 ssh root@192.168.7.1 "set -e; \
  V=\$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img; \
  cp -p \$V \$V.bak.\$(date +%Y%m%d-%H%M%S); \
  cp /root/vendor-r91-probe.img \$V; sha256sum \$V"'
timeout -k 3 300 droidloomctl restart
```
- 备份 sha 必须与判据 0 的读数一字不差（这是回滚的唯一凭据）。

**判据 2（探针可见；便宜）**
```sh
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "timeout -k 3 60 adb -s 10.177.0.2:5555 shell ls -l /vendor/bin/hw/droidloom-probe"'
```
- **绿** = 一行 `-rwxr-xr-x … 52 … droidloom-probe`（52 字节 + 0755 root:shell 与演练一致）。
  再过一步内容对账：`… shell "sha256sum /vendor/bin/hw/droidloom-probe"` ⇒ 期望 `743bca5937db17f9da705aa45b3382b7aa92fd9a660d702d7d311333aa83ff0e`。

**判据 3（其余树全等；这是「没打坏」的主判据）**
```sh
# 宿主侧生成基线（本轮已产出）：out/droidloom-r91/07-content-base.tsv
# 设备侧：把镜像内所有文件逐件 sha 出来比对（cell 里没有 debugfs，走挂载视图）
scripts/device-lock.sh bash -c '
timeout -k 3 300 ssh root@192.168.7.1 "timeout -k 3 300 adb -s 10.177.0.2:5555 shell \
  \x27cd /vendor && find . -type f -exec sha256sum {} + | sed s@\./@@@ | LC_ALL=C sort\x27" \
  > out/droidloom-r91-r92/device-content.tsv'
```
- **绿** = 与 `07-content-probe.tsv`（去掉 `/bin/hw/droidloom-probe` 一行、路径去掉前导 `/`）**逐行相等**。
- 补充（不必需，但便宜）：改前也采一次同样清单（基线），改后与基线 diff 只应有 1 行新增。

**判据 4（单元健康，与改前同）**
```sh
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "systemctl --failed; systemctl --no-pager is-active droidloomd ssdm wayland-session@u1001"'
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "timeout -k 3 60 adb -s 10.177.0.2:5555 shell dumpsys media.camera | grep -i \"Number of camera\""
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "timeout -k 3 60 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3"'
```
- **绿** = `systemctl --failed` 为空；`dumpsys media.camera` 的相机数与改前**相同**（相机是"被打坏"的最敏感指示器，
  r87 §2.1 的 1 台基线）；`dumpsys sensorservice` **仍是** `No Sensors on the device` / `-19`
  （本轮探针**不含**任何 rc/xml ⇒ 它**不该**改变 sensor 面；若它变了，说明重复装了别的件）。

**判据 5（回滚）**：`cp -p $V.bak.<STAMP> $V` → `droidloomctl restart` ⇒ 判据 2 的探针**消失**、判据 3 回到基线、
`sha256sum $V` 回到判据 0 的原值。命令已在 `out/droidloom-r91/10-rollback.txt`。

## 4 上游闸与维护面（[实测-源码]，对 P1 三选一都有用）

### 4.1 镜像要过的闸只有两道——而且我们已过

| 闸 | 位置 | 内容 | 演练镜像 |
|---|---|---|---|
| ① | `runtime/droidloom-supervisor/src/development.rs:173-178` | 若前 4 字节 = Android-sparse magic（`0x3AFF26ED`，`:34`）⇒ **拒绝 boot**，报「convert it with simg2img」 | 前 4 字节 `00000000` ⇒ 过 |
| ② | 同文件 `:179-185` + 常量 `:32-33`（`EXT4_MAGIC_OFFSET = 1024+56`、`EXT4_MAGIC = 0xEF53`） | 偏移 **1080** 处必须是 ext4 magic | `53 ef` ⇒ 过 |
| 挂载 | 同文件 `:803`（`mount_image("ext4", vendor_image, root/vendor, true)`）+ `:1041-1058` | `loop,ro,nodev,nosuid` ⇒ **只读** | 只读挂载 ⇒ 运行时不会污染镜像（也说明旧报告「可写层」措辞要改） |
| 包完整性 | `grep -rn -i mtree runtime/ packaging/` = **0 命中**；`scripts/` 亦无 MTREE 校验 | 装包**不校验** `vendor.raw.img` 内容 | 无阻断 |

⇒ **镜像面没有"签名/摘要"级阻断**：改一个本地镜像不会被 supervisor 或安装器拒（唯一的格式闸我们都过）。

### 4.2 真风险不是"能不能改"，是"改了会被谁覆盖"（新发现）

上游安装器 `packaging/install-runtime:104-108`：
```bash
image_link="$artifact_id"
if [[ -d /var/lib/droidloom/images/current ]] && \
    diff -qr "$payload/var/lib/droidloom/images" /var/lib/droidloom/images/current >/dev/null; then
    images_final="$(readlink -f /var/lib/droidloom/images/current)"; image_link="$(basename "$images_final")"
fi
```
语义：**只有** payload 的 images 目录与 `current` **完全一致**时才复用现役镜像；否则装到新目录
`/var/lib/droidloom/images/$artifact_id` 并把 `current` 指过去（`:157`）[实测-源码]。
⇒ 本地重打让 `diff -qr` **必不相等** ⇒ **下一次上游升级会把 `current` 换成包内镜像，本地重打静默失效**。
行为是安全的（不会混合），但意味着 P1-b 的维护语义 =「**每个 release 后重打一次**」，
成本 = 本脚本 **12 s** + 上机 §3 五条判据（首次 1 次，之后每代 1 次）[推断]。

## 5 T131 三件的落位预判（[实测-本机] 静态；cell 侧行为 [未验]）

`/vendor` 挂载点下的目标路径与前缀目录**全部已存在**（`06-tree-base.tsv` 的 19 个目录里含
`/bin/hw`、`/etc/init`、`/etc/vintf/manifest`）⇒ 三件都是"往已存在目录里加文件"，
**不需要新建目录**，`debugfs -w write` 就够了（与探针同一条路径，只是 3 次 write + 3 组 `sif`）：

| 目标（cell 视图） | 镜像内路径 | 父目录 | 现状 |
|---|---|---|---|
| `/vendor/bin/hw/android.hardware.sensors-service.droidloom` | `/bin/hw/…` | 存在（现 11 件，**无 sensors**） | 待加（二进制，AOSP 里 `vendor:true`+`relative_install_path:"hw"`） |
| `/vendor/etc/init/droidloom-sensors.rc` | `/etc/init/…` | 存在（现 12 个 rc，命名 `<svc>.rc`） | 待加 |
| `/vendor/etc/vintf/manifest/droidloom-sensors.xml` | `/etc/vintf/manifest/…` | 存在（现 14 份 xml，`droidloom-camera.xml` 同形） | 待加 |

- 空间：镜像内 `~920 MiB` 空闲、inode 富余 65 296 ⇒ 三件（估计 < 1 MiB）无压力。
- ⚠️ 与探针的**本质差别**：探针是**惰性**文件（没有 rc 引用它，没人 exec 它）；而真三件会被
  **init 解析 rc**、被 **VINTF 扫描 xml**、被 **SELinux 判上下文**。这三件事都在 **cell 内**发生，
  宿主上无法证伪 ⇒ 列 §6 未验面，上机时按"一次一件"加（先 xml+rc 空列版，再加二进制）比一次加三件好定位。

## 6 未验面与阻塞

| # | 项 | 状态 | 怎么打 |
|---|---|---|---|
| 1 | **设备现役 `vendor.raw.img` 与 61 包内件是否逐字节相同** | **[未验]**（零设备） | §3 判据 0（`readlink -f` + `sha256sum`），零成本 |
| 2 | cell 用改后镜像**能否冷启**、探针是否真在 `/vendor/bin/hw` 可见 | **[未验]** | §3 判据 1/2 |
| 3 | 改后镜像下**其余件是否真没受影响**（宿主侧已证内容不变 ⇒ [推断] 无影响） | 宿主侧 **[实测]**；cell 侧 **[未验]** | §3 判据 3/4（含相机数对照） |
| 4 | VINTF xml 被 cell 的 vintf 扫描接受、init rc 被解析、SELinux 上下文 | **[未验]**，且**宿主不可验** | 上机按"先 xml/rc 空列版"分件加；单件失败即回滚 |
| 5 | AIDL `ISensors` 版本号（SDK 37 树里的 `hardware/interfaces/sensors/aidl/` 最高版本） | **[未验]**（r87 §5 #5 原样承接） | 实现轮在 AOSP 树现查，不预设 |
| 6 | 重打镜像是否影响 **AVB/dm-verity** | **[推断] 无影响**：`vendor.raw.img` 是宿主侧 loop 挂的 raw ext4，不经 bootloader/AVB（AVB 链在设备 `vendor_a` 分区，另码事）；且 supervisor 只查 sparse+magic | 若要硬证，上机时看 `droidloomd` 日志无 verity 报错（判据 4 顺带） |
| 7 | 61 与 64 两棵树之间的差异（换代影响面） | **未做**（不属 Step 0） | 升级轮再做；本轮只证明两代**都能重打** |
| 8 | `probe.sh` 在其它代次/其它 ext4 变体（带 journal / `metadata_csum`）上的行为 | **[未验]**：本仓 4 个 vendor 镜像全为无 journal 的 ext4 | 若将来上游换带 journal 的镜像，S4 的 `e2fsck -fn` 仍是判据（可能需 `-E journal_only` 之类处理） |

**阻塞项（本轮）**：**无**。工具链齐全（不缺 `simg2img` 也不需要它），磁盘够（峰值 2.1 GiB / 可用 1.5e11 B），
脚本可复跑，源镜像只读未被改。唯一的"阻断级"未知在设备侧（§6 #1/#2），不是主机侧能力问题。

## 7 复跑与产物

```sh
# 61 代（默认）：产物 out/droidloom-r91/
timeout -k 10 1200 patches-userland/droidloom-vendor-probe-20261213/probe.sh

# 64 代（不保留 2 GiB 副本）：
mkdir -p out/droidloom-r91-64/src
timeout -k 5 300 tar --zstd -xf out/droidloom-64/dl/droidloom-image-0.1.0-64-aarch64.pkg.tar.zst \
  -C out/droidloom-r91-64/src usr/lib/droidloom/images/images/vendor.raw.img
SRC=$PWD/out/droidloom-r91-64/src/usr/lib/droidloom/images/images/vendor.raw.img \
OUT=$PWD/out/droidloom-r91-64 KEEP_IMAGES=0 \
  timeout -k 10 1200 patches-userland/droidloom-vendor-probe-20261213/probe.sh
```

产物（`out/droidloom-r91/`，2.1 G；`out/droidloom-r91-64/`，1.1 G）：`00-source.txt`·`01-fs-before.txt`·`02-copy.txt`·
`03-inject.txt`·`03b-supervisor-gates.txt`·`04-fsck.txt`·`05-fs-after.txt`·`06-tree-{base,probe}.tsv`·
`07-content-{base,probe}.tsv`·`08-diff.tsv`·`09-extract-crosscheck.txt`·`10-rollback.txt`·`11-summary.json`·
`vendor-r91-{base,probe}.img`（后者仅 61 代保留）。

## 8 对 P1 决策的影响（一句话）

Step 0 的证伪条件**没有触发**：镜像面可本地重打、可对账、可回滚，**主机侧无阻断**；
剩下的不确定性全部在**设备侧一次冷启**（§3 判据 0–5，半天档），以及**每代 release 后要重打一次**这条维护语义（§4.2）。
是否据此开 P1-b 的 fork 维护面仍属用户裁定，本报告只把"可行性未验"这条从 r89 §0 的阻断里划掉。

## 指针

`TASKS/next/T131.md`(c)（前置决策点 P1）· `reports/droidloom-sensors-project-r89-20261212.md` §0/§3 Step 0 ·
`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §1.2/§2.2/§5 #6 ·
`archive/2026-12-21-old-reports/droidloom-61-base-diff-20261205.md`（仓内既有"只读解包比对"链，本轮把它升级成"可写重打+对账"）·
`reports/droidloom-64-land-r89-20261212.md` §0（设备现处 61）·
`patches-userland/droidloom-vendor-probe-20261213/{probe.sh,README.md,payload/droidloom-probe}` ·
`~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3`：`runtime/droidloom-supervisor/src/development.rs:32-34/173-185/803/1041-1058`、
`packaging/install-runtime:104-108/157`、`packaging/cell-spec-arm64.json:11-12`
