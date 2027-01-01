# ZUXOS（a 槽 stock 15.10.259）SELinux 文件面基线：`/selinux_version` 与 `/sys/fs/selinux/load`

- 日期：2026-12-30；范围：**host-side 只读取证**（未 ssh/adb/fastboot/device-lock，未上机；未对归档 `.img` 跑任何写工具；`fsck`/`debugfs -w`/`lpunpack -x` 均未使用；解压仅在 `/tmp` 内存/临时文件完成并已清理）。
- 上游口径来源（已读，未重复其工作）：
  - `integrity/reports/limbus-droidloom-uprobe-20261230.md`（§0.8/§4/§5：E8-F 需要「ZUXOS 侧 `/selinux_version` 是否存在」基线）
  - `integrity/reports/limbus-droidloom-ftrace-20261230.md`（§2/§3/§4：cell 侧 `openat("/selinux_version")` ENOENT×2、`newfstatat("/sys/fs/selinux/load")` ENOENT）

## 0. 数字结论（先结论，后细节）

| 问题 | 结论 | 证据等级 |
|---|---|---|
| ZUXOS a 槽 `/sys/fs/selinux` 是否挂载 | **是**（`selinuxfs /sys/fs/selinux selinuxfs rw,relatime 0 0`，1/1 行；`getenforce=Enforcing`） | **实证（设备侧只读采集 2026-12-25）** |
| ZUXOS `/sys/fs/selinux/load` 是否存在 | **推断存在**（selinuxfs 挂载即导出 `load` 节点；无 ZUXOS 侧 `stat` 直接记录） | **推断**（依赖内核 selinuxfs 语义）+ 挂载实证；运行态 **未上机/未证实** |
| ZUXOS a 槽 `/selinux_version` 是否存在 | **镜像层：不存在**（a 槽 stock `system.img` 根目录 38 项无此名；`init_boot`/`vendor_boot` ramdisk 亦无）；仅 SELinux 标签存在（`plat_file_contexts`） | **实证（镜像只读解析）**；设备运行态 **未上机/未证实** |
| ZUXOS 侧历史只读探针是否记录过 `/selinux_version` | **0 条**（`integrity/evidence/` 全部 ZUXOS/Android 证据中 `selinux_version` 仅出现在 cell 侧 ftrace 证据） | **实证（穷举检索）** |

**对 E8-F 的直接含义（父会话注意）**：
- 12-30 cell 侧 `openat("/selinux_version")` 返回 **ENOENT**。若 ZUXOS 基线同样无此文件（本文件镜像层实证为「无」），则在 cell 里**新增** `/selinux_version` 会把 cell 推向**偏离 ZUXOS 基线**（单变量方向可能反向：cell 从 ENOENT 变 EEXIST，而 ZUXOS 是 ENOENT）。
- 相反 `/sys/fs/selinux/load`：ZUXOS 有 selinuxfs 挂载（**实证**）、cell 无（`getenforce=Disabled`、`/sys/fs/selinux` 不存在，实证于 `integrity/evidence/droidloom-surface-20261227/extra-checks.txt:61-62`）⇒ 这一半是把 cell 对齐到 ZUXOS 基线。
- 即 E8-F 的两半在「ZUXOS 基线」口径下**方向相反**（`load` 对齐、`selinux_version` 可能反向）；建议先做 `/sys/fs/selinux` 挂载形态（对齐基线），`/selinux_version` 需先有 ZUXOS 运行态实测（`adb shell ls -l /` 或 `stat`）再定。

## 1. 证据 1：ZUXOS 设备只读采集（2026-12-25，a 槽 ZUXOS 进桌面态）

文件与命中行（全部 154 行 `mounts.txt` 中仅 1 行 selinuxfs）：

- `integrity/evidence/zuxos-risk-20261225/collect/mounts.txt`
  - L1：`/dev/block/dm-2 / ext4 ro,seclabel,relatime,discard 0 0`（⇒ **system-as-root**：`/` 就是 system_a 的 dm 线性设备，镜像根目录 = 设备 `/`）
  - L5：`sysfs /sys sysfs rw,seclabel,relatime 0 0`
  - L6：`selinuxfs /sys/fs/selinux selinuxfs rw,relatime 0 0` ← **关键实证**
  - L11/L12 附近：`/system_ext`、`/product` 单独挂载（符合 system-as-root 布局）
- `integrity/evidence/zuxos-risk-20261225/collect/selinux.txt`：单行 `Enforcing`
- `integrity/evidence/zuxos-risk-20261225/collect/checks.tsv` L12：`selinux\tEnforcing\tOK\t`
- `integrity/evidence/zuxos-risk-20261225/collect/props.txt`
  - L1093 `[ro.boottime.init.selinux]: [74095469]`
  - L1710 `[selinux.restorecon_recursive]: [/data/misc_ce/0]`
- `integrity/evidence/play-integrity-20261225/collect-after-store/mounts.txt` L6：同一 `selinuxfs /sys/fs/selinux selinuxfs rw,relatime 0 0`（第二次独立采集，同结论）
- 设备指纹（确认是同一 a 槽 stock 基线）：`device/backup/HA2EXB0E-16+512/current-259/getprop-all.txt` L580 `[ro.build.fingerprint]: [...ZUXOS_1.5.10.259_260611_PRC:user/release-keys]`

穷举检索（`selinux_version` / `selinuxfs` / `avc`）：

```sh
cd /home/xuqianhui/y700-elden
grep -rn "selinux_version" integrity/ | grep -v logcat-dump
# 命中仅 3 类：cell-ftrace-20261230/{summary.txt,app-events.tsv} 与两份 12-30 report；ZUXOS 证据 0 条
grep -rln "selinuxfs" integrity/
# integrity/evidence/uprobe-recon-20261230/bin/libselinux.so（字符串常量，见 §3）
# integrity/evidence/{zuxos-risk-20261225,play-integrity-20261225}/.../mounts.txt
# integrity/evidence/droidloom-surface-20261227/diff-vs-zuxos.tsv
grep -rn "selinux" integrity/evidence/zuxos-risk-20261225/ | grep -v "\.png"
# 仅 4 行：mounts.txt:6、checks.tsv:12、props.txt:1093、props.txt:1710（无 selinux_version）
```

- ZUXOS 侧 12-25 kprobe 路径集（`integrity/evidence/zuxos-risk-20261225/probe-20261225a/paths.tsv` 323 行、`probe-20261225b/paths.tsv` 7,170 行）中 **`selinux` 相关 0 条**（故 ZUXOS 历史采集**不能**证明其对 `/selinux_version` 或 `/sys/fs/selinux/load` 的 stat/open 返回值；与 ftrace 报告 §3 的「ZUXOS 窗口仅 2.2 ms、非全读集」口径一致）。
- `avc:` 命中仅来自 `play-integrity-20261225/limbus-baseline-after-store/logcat-full.txt`（ZUXOS 侧 App 的 SELinux **denial** 审计日志，如 `name="module" dev="sysfs"`、`name="/" dev="tmpfs"`、`name="cache" dev="dm-2"`），说明 ZUXOS 侧确实有策略执行（permissive=0）——与 `Enforcing` 一致；与 `/selinux_version` 存在性无直接关系。

## 2. 证据 2：host 上 a 槽 stock 镜像只读解析（镜像层实证）

host 上**没有**已解包的 a 槽 system 树（`find` 于 `device/out`、`Android`、`droidloom/external` 无 `selinux_version` 文件、无 `system/bin/init` 解包树）；但有**原厂 15.10.259 全量线刷包**（指纹与设备一致），分片 super：

- `device/backup/official-rom-15.10.259/super_1..8.img`（`_3/_4/_6/_7` 为 `.zst`，见 `COMPRESS-MANIFEST.tsv`）
- `device/backup/official-rom-15.10.259/{init_boot.img,vendor_boot.img,recovery.img,boot.img}`

### 2.1 LP 布局（只读，`--verify`）

```sh
python3 Android/scripts/android-lpdump.py --verify
```

关键读数（`--verify` 不写盘，脚本自身 `checksum_ok=True`）：

```
system_a  12273176576  attrs 0x5  23191544@1703936, 340168@29555392, 143128@30018656, ... (15 extents)
groups: qti_dynamic_partitions_a max_size=23618125824
```

- extent 单位是 **512B 扇区**（`android-lpdump.py` 注释：`target_data=6144 ⇒ 字节 3 145 728 = super_3.img 起始`）⇒ `system_a` 首 extent 起于 super 内字节 `1703936*512 = 872 415 232`，即盘上 4096B 扇区 `90504 + 212992 = 303496`，落在 `super_3.img`（扇区 `91272..345465`）内。
- 由此 system_a 的前 171,905,024 B（≈164 MiB）在 `super_3.img.zst` 内（压缩件仅 614,892,333 B）。

### 2.2 只读流式解出 system_a 头部并在内存里解析 ext4

```sh
# 只用 python zstandard 流式读取：跳过 super_3 内 212224*4096 = 869 269 504 B，
# 取 171 905 024 B 到 /tmp 临时文件（未写任何归档件；用后 rm）
python3 - <<'EOF'
import zstandard as zstd
p='device/backup/official-rom-15.10.259/super_3.img.zst'
start=212224*4096; length=171905024
dctx=zstd.ZstdDecompressor(); out=open('/tmp/sysa_head.bin','wb')
with open(p,'rb') as f, dctx.stream_reader(f) as r:
    ts=start
    while ts>0:
        b=r.read(min(1<<20,ts)); ts-=len(b)
    got=0
    while got<length:
        b=r.read(min(1<<20,length-got))
        if not b: break
        out.write(b); got+=len(b)
out.close(); print('wrote',got)
EOF
# => wrote 171905024   (1.0 s)
python3 -c "f=open('/tmp/sysa_head.bin','rb');f.seek(1024);import struct;print(hex(struct.unpack_from('<H',f.read(64),56)[0]))"
# => 0xef53  (ext4 superblock magic 命中，证明 extent→物理扇区映射正确)
```

随后纯 Python 解析 ext4 元数据（无 debugfs / 无 loop mount；ext4 参数：`bs=4096 inode_size=256 inodes_per_group=48 desc_size=32 incompat=0x42`）读 inode 2（根目录）的 extent → 物理块 7：

**a 槽 `system.img` 根目录条目（38 项，原样）**：

```
.  ..  adb_keys  apex  bin  bootstrap-apex  bugreports  cache  config  d  data
data_mirror  debug_ramdisk  dev  etc  init  init.environ.rc  lenovocust
linkerconfig  lost+found  metadata  mnt  odm  odm_dlkm  oem  postinstall  proc
product  sdcard  second_stage_resources  storage  sys  system  system_dlkm
system_ext  tmp  vendor  vendor_dlkm
```

- **`selinux_version` 不在其中（0/38）** ⇒ a 槽 stock `/` 无该文件（设备 `/` = `/dev/block/dm-2` ro ext4，见 §1 L1 ⇒ 运行期只读，root 上不会运行期生成）。
- 该 164 MiB 头部（含 group0 元数据与根目录块）内 `grep -abo "selinux_version"` → **0 命中**。

### 2.3 ramdisk 侧（第一级 `/` 覆盖源）也不含该文件

| 镜像 | 解析结果 | `selinux_version` |
|---|---|---|
| `device/backup/official-rom-15.10.259/init_boot.img`（hdr v4，ramdisk 2,457,793 B，lz4-legacy `02 21 4c 18` @4096，解压 21 个 cpio 条） | `init`、`system/bin/snapuserd*`、`system/etc/ramdisk/build.prop`、`dev`、`sys`、`proc`、`mnt`、`metadata` 等 | **0** |
| `device/backup/stock-259/init_boot_a.img`（设备现态件，含 `kernelsu.ko`/`init.real` ⇒ KSU 补丁版，仅作对照） | 33 条 cpio，无 selinux 名 | **0** |
| `device/backup/official-rom-15.10.259/vendor_boot.img`（`VNDRBOOT` v4，page 4096，vendor ramdisk 8,633,118 B，lz4-legacy，解压 30,882,816 B → 334 条） | 仅 `first_stage_ramdisk/fstab.qcom` + `lib/**` | **0**（334 条里含 `selinux` 字样 **0** 条） |
| `device/backup/official-rom-15.10.259/recovery.img`（ramdisk 16,034,315 B，解压 489 条） | 含 `system/lib64/libselinux.so` | **0**（无该文件；但见 §2.4） |

### 2.4 唯一提到 `/selinux_version` 的地方：AOSP `plat_file_contexts` 标签（不是文件）

在 recovery ramdisk 解压流中检出（`grep -abo "selinux_version" /tmp/stock_recovery.cpio` → offset 8495）：

```
/default\.prop      u:object_r:rootfs:s0
/fstab\..*          u:object_r:rootfs:s0
/init\..*           u:object_r:rootfs:s0
/res(/.*)?          u:object_r:rootfs:s0
/selinux_version    u:object_r:rootfs:s0
/ueventd\..*        u:object_r:rootfs:s0
/verity_key         u:object_r:rootfs:s0
/init               u:object_r:init_exec:s0
```

⇒ AOSP 平台策略**给 `/selinux_version` 留了标签**（rootfs），但本 ROM 的 a 槽镜像里**并无该文件**。这是「标签存在 ≠ 文件存在」的实证；也解释了为何策略里能看到名字（这也是本仓里除 cell 侧 ftrace 外唯一含 `selinux_version` 的归档二进制）。

### 2.5 补充：`/sys/fs/selinux/load` 的字符串来源（cell 侧库，宿主静态）

```sh
strings -a integrity/evidence/uprobe-recon-20261230/bin/libselinux.so | grep -n "sys/fs/selinux\|%s/load"
# 219:%s/load
# 416:/sys/fs/selinux
strings -a integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so | grep -i "selinux"
# 0 命中（AppSealing 侧字符串被混淆/加密，`/selinux_version` 探测串未明文可见）
```

⇒ cell 侧 `/sys/fs/selinux/load` 探测与 libselinux 的 `%s/load`（挂载点拼 `/load`）形态吻合；`/selinux_version` 非 cell libselinux 字符串（0 命中），来自 AppSealing 自身路径表。

## 3. 证据与推断的分界（口径）

| 陈述 | 类型 |
|---|---|
| ZUXOS a 槽 2026-12-25 挂载有 `selinuxfs /sys/fs/selinux rw` | **实证**（`collect/mounts.txt:6`，两次独立采集同值） |
| ZUXOS a 槽 2026-12-25 `getenforce=Enforcing`，策略实际执行（avc denial 有 logcat 记录） | **实证** |
| ZUXOS `stat("/sys/fs/selinux/load")` 成功 | **推断**（selinuxfs 一挂载即导出 `load`/`enforce`/`policy` 等节点；**无** ZUXOS 侧直接 stat 记录，**未上机/未证实**） |
| a 槽 stock 15.10.259 `system.img` 根目录无 `/selinux_version`；`init_boot`/`vendor_boot` ramdisk 无该文件；仅 `plat_file_contexts` 有标签 | **实证**（镜像流式只读解析，见 §2） |
| 设备现态 a 槽 `/` 上 `/selinux_version` 返回 ENOENT | **推断**（依赖「设备 a 槽 = 原厂 15.10.259 镜像 + 仅 build.prop/capex 改动」这一前提；见下「残余不确定」）；**未上机/未证实** |
| cell 侧 `/selinux_version` 与 `/sys/fs/selinux/load` 均 ENOENT | **实证**（`cell-ftrace-20261230/app-events.tsv:527-528,813`） |

**残余不确定（必须写明）**：
1. 设备 a 槽曾被 12-24/12-25 的手工写入（`Android/android-aslot-redeploy-20261225.md`：`system_a` 15 段 extent 修补 `com.android.ondevicepersonalization.capex`、`system_a` 2 块 `build.prop` debug 回退、`vendor_a` 3 块暂留）；super 里还存在 `system_a-cow`（虚拟 A/B 快照）。**未逐块比对**设备现态 `system_a` 与 stock 镜像 ⇒ 「设备运行态 `/selinux_version` 缺席」属**推断**，非实证。
2. 归档镜像所检位点只覆盖 `system_a` 前 164 MiB（含全部元数据与根目录块）与两个 ramdisk；未对 11.4 GiB `system_a` 全量做字符串扫（`/system/bin/init` 数据块不在头部窗口内，未能读其字符串；不过「`/` 下是否存在 `selinux_version`」的判定只需根目录块，已获）。
3. ZUXOS 12-25 的 kprobe 路径集（`probe-20261225a/b/paths.tsv`）**不含** selinux 路径 ⇒ 无 ZUXOS 侧返回值证据；且 12-30 报告 §3 已记 ZUXOS 原始 trace 不在仓，无法回查。

## 4. 复现清单（全部只读；`/tmp` 临时件已删）

```sh
cd /home/xuqianhui/y700-elden
# (a) 设备侧既有证据
sed -n '1,12p;154p' integrity/evidence/zuxos-risk-20261225/collect/mounts.txt
cat integrity/evidence/zuxos-risk-20261225/collect/selinux.txt
sed -n '12p' integrity/evidence/zuxos-risk-20261225/collect/checks.tsv
grep -n selinux integrity/evidence/zuxos-risk-20261225/collect/props.txt
grep -rn "selinux_version" integrity/ | grep -v logcat-dump
# (b) 镜像只读
python3 Android/scripts/android-lpdump.py --verify        # system_a extents（不写盘）
# 流式解压 super_3.img.zst → /tmp/sysa_head.bin（代码见 §2.2）→ 纯 Python ext4 解析根 inode
# 再用 zstandard 解压 init_boot.img / vendor_boot.img / recovery.img ramdisk 的 lz4-legacy 帧并 `cpio -t`
# (c) 字符串来源
strings -a integrity/evidence/uprobe-recon-20261230/bin/libselinux.so | grep -n "sys/fs/selinux\|%s/load"
strings -a integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so | grep -i selinux   # 0
```

## 5. 状态总账（只用这些状态词）

- ZUXOS a 槽 `selinuxfs /sys/fs/selinux` 挂载：**实证**（2026-12-25 两次采集）。
- ZUXOS `/sys/fs/selinux/load` 存在性：**推断**（selinuxfs 语义），ZUXOS 侧实测 **未上机 / 未证实**。
- ZUXOS a 槽镜像 `/selinux_version`：**实证不存在**（stock 15.10.259 system root 38 项 + 两个 ramdisk 0 命中）；仅 `plat_file_contexts` 标签在。
- ZUXOS 设备运行态 `/selinux_version` 返回值：**未上机 / 未证实**（镜像基线指向 ENOENT）。
- E8-F 候选：**未上机 / 未部署**；且须注意两半方向相反（`load` 对齐 ZUXOS 基线，`selinux_version` 若在 cell 新增则偏离 ZUXOS 基线）。
