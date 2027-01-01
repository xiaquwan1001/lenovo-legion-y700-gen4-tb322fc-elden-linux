# ZUXOS app seccomp filter 来源与 socket(AF_NETLINK) 规则（官方 ROM 15.10.259 只读分析）— 2026-12-30

- 任务：taskboard `t-20261230-73c5e1`（`[integrity][host] C3：ZUXOS app seccomp filter 来源与 socket(AF_NETLINK) 规则（官方 ROM/libc 只读分析）`）。
- 边界：**纯 host-only**（零 adb/ssh/fastboot/device-lock/切槽；零外发；不写删 `.sealing_reports`；不改既有证据/备份；不 commit/push/stage）。
- 输入镜像：`device/backup/official-rom-15.10.259/super_1..8.img(.zst)`（官方 ROM 15.10.259，与设备 fingerprint `ZUXOS_1.5.10.259_260611_PRC` 同版）；临时解包全部在 `/tmp/zxsec-20261230/`，**任务收尾已删除**（见 §5）。
- 证据根：`integrity/evidence/zuxos-app-seccomp-host-20261230/`（`analyze-libandroid-runtime-seccomp.py`、`analyze-output.txt`、`arm64-app-filter-disasm-and-path.txt`、`symbols-and-callsites.txt`、`artifact-hashes.txt`）。

---

## 0. 结论（先数字，后细节）

1. **验收回答：ZUXOS app seccomp 不会拦 `socket(AF_NETLINK=16, SOCK_RAW=3, 0)` = 不会（官方 ROM 静态已实证）**。
   - ZUXOS ROM `system_a` 的 `/system/lib64/libandroid_runtime.so`（3,105,472 B，sha256 `0bc74694edb1e6beeaf83a5fcef702056a169894185ba472c83534b7685389cf`，BuildID `b25137d69d7e80c7fe11613692828f23`，Android 36）内嵌 `arm64_app_filter`（552 B = 69 条 `sock_filter`，sha256 `f6445c637a8fb561132f3fb5439f6801733f271081e8e7189dabae14e4f3f910`）。
   - 按 `bionic/libc/seccomp/seccomp_policy.cpp` 的构造规则展开为 222 条完整 BPF：`arch==AUDIT_ARCH_AARCH64(0xc00000b7)` → `LD seccomp_data.nr` → `arm64_app_filter`。对 `nr=198`（arm64 `__NR_socket`，已核对 `/usr/aarch64-linux-gnu/include/asm-generic/unistd.h`）求值：`pc=0,1,4,5,6,7,8,42,43,44,45,47,73` → **`SECCOMP_RET_ALLOW (0x7fff0000)`**。
   - **无参数过滤**：完整 222 条 BPF 中 `argument-load` 指令 = **0**（只有 `LD arch`/`LD nr` + 比较/返回）；`socket` 的 `arg0=16/arg1=3/arg2=0` 不会被检查。`arm64_app_filter` 的 AARCH64 放行集共 **220** 个 syscall 号（`[0,2047]` 内），含 `198 socket`、`206 sendto`、`211 sendmsg`；ARM compat 放行集 261 个（含 arm `socket=281`）。
   - 若某 syscall 不在白名单，filter 返回 **`SECCOMP_RET_TRAP (0x00030000)`**（不是 `EPERM/ENOSYS/EACCES`）；`socket` 不在拒绝分支。
2. **filter 来源/安装路径（已实证，静态）**：
   - 来源不是 `/system/etc/seccomp_policy/` 文件，而是 **`/system/lib64/libandroid_runtime.so` 静态编译进去的 bionic seccomp policy**（内嵌字符串 `bionic/libc/seccomp/seccomp_policy.cpp`；符号 `arm64_app_filter`/`arm_app_filter`/`arm64_app_zygote_filter`/`arm64_system_filter` 等，GOT 重定位见证据 `symbols-and-callsites.txt`）。
   - Zygote `SetUpSeccompFilter` 已内联在 `libandroid_runtime.so` `0x2728ec..0x272948`：`uid>>4 >= 0x271`（uid ≥ 10000=AID_APP_START）且 `is_child_zygote=0` → `w0=0`（`FilterType::APP`）→ `bl 2bd4a0`（PLT→`_Z19_set_seccomp_filter10FilterType`；`_set_seccomp_filter` 在 `0x28a328` 选 primary=`arm64_app_filter`(69) + secondary=`arm_app_filter`(145)，并 `prctl(PR_SET_SECCOMP=22, SECCOMP_MODE_FILTER=2, &prog)` 安装）。Limbus uid=10263（10263>>4=641≥625）→ APP filter。
   - `/system/etc/seccomp_policy/` 在镜像里只有 7 个文件（`code_coverage.arm/arm64`、`crash_dump.arm/arm64`、`gppservice`、`mediacodec`、`mediaextractor`），**无 app/priv_app/untrusted_app policy**；这 7 个文件与设备只读窗已拉取件 sha256 **7/7 MATCH**。`vendor:/etc/seccomp_policy`（26 个 OEM 守护 policy）、`system_ext:/etc/seccomp_policy`（4）也无 app policy；product/odm 无该目录。
3. **libc.so 不是 filter 来源（已实证）**：
   - ZUXOS `/system/lib64/libc.so` 是指向 `/apex/com.android.runtime/lib64/bionic/libc.so` 的符号链接；从 `com.android.runtime.apex` payload 取出的 libc（1,226,152 B，sha256 `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`，BuildID `85a1677149dd58c9bc79f641cb77adea`，Android 36）**无** `set_app_seccomp_filter`/`arm64_app_filter` 符号。
   - host 既有 `integrity/evidence/uprobe-recon-20261230/bin/libc.so`（1,362,528 B，sha256 `ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6`）按既有报告 §1 来自 cell 容器 `/proc/<cell_init>/root/apex/com.android.runtime/lib64/bionic/libc.so`，ELF Android 37（note 0x25），BuildID `8b777b63cf5939692d106d72a1396cf4`；同样没有 filter 符号（只有 `HandleSigsysSeccompOverride` 与 SIGSYS profiling 字符串）。⇒ **两侧 libc 都不是 app seccomp filter 本体**。
4. **观测边界**：[ZUXOS 进程记录](../reports/limbus-zuxos-readonly-window-20261230.md) 为 `Seccomp:2 / Seccomp_filters:1`。计数不提供程序内容；C3 的静态判断依据是系统库而非计数。
5. **状态口径**：
   - **已实证（静态 ROM）**：filter 位于 `libandroid_runtime.so`；`arm64_app_filter` 字节/sha、`nr=198 → ALLOW`、无参数过滤；`/system/etc/seccomp_policy` 无 app policy 且镜像 7 文件与设备件 sha 一致；host 既有 libc 的来源/sha。
   - **后续实机核对**：[设备窗](../reports/device-readonly-apk-lib-20261230.md) 的 ZUXOS libandroid_runtime.so 与 libc 两项 SHA-256 均命中 ROM；cell 对照见 §4。实际加载的 BPF 内容仍**未证实**。
   - 本 ROM 任务仅在宿主执行，后续设备证据由另一任务提供。

---

## 1. 证据摘录（文件路径 + sha + 关键字节）

### 1.1 `arm64_app_filter`（`/system/lib64/libandroid_runtime.so` vaddr `0x99eb0`，552 B，69 条）
- sha256（仅数组字节）：`f6445c637a8fb561132f3fb5439f6801733f271081e8e7189dabae14e4f3f910`；`arm64_app_filter_size` 值为 `69`。
- opcode 统计：`0x35`（JGE K）66 条、`0x15`（JEQ K）2 条、`0x06`（RET K）1 条；无 `LD arg`、无 `BPF_LD|BPF_W|BPF_ABS k!=nr/arch`。
- 完整 69 条反汇编见 `integrity/evidence/zuxos-app-seccomp-host-20261230/arm64-app-filter-disasm-and-path.txt`（开头 local 0 = `JGE 0x0 jt=0 jf=68`，local 1/2 = `JEQ 0x62/0x1d`，…，local 68 = `RET ALLOW (0x7fff0000)`）。
- 完整 BPF 构造（按 AOSP android16-release `bionic/libc/seccomp/seccomp_policy.cpp` 的 `_set_seccomp_filter`）：
  - idx 0 `LD arch`；idx 1 `JEQ AARCH64 jt=2`；idx 2 `JEQ ARM jt=72`（patch 后指向 idx 75）；idx 3 `RET TRAP`；
  - idx 4 `LD nr`；idx 5..73 = `arm64_app_filter`（idx 73 = `RET ALLOW`）；idx 74 `RET TRAP`（primary Disallow）；
  - idx 75 `LD nr`；idx 76..220 = `arm_app_filter`（145 条）；idx 221 `RET TRAP`（secondary Disallow）。
- 对 `arch=0xc00000b7, nr=198, args=(16,3,0)` 的求值轨迹：`[0,1,4,5,6,7,8,42,43,44,45,47,73]` → `RET ALLOW (0x7fff0000)`（完整 trace 反汇编见同文件末节）。
- 其他 filter 的数组 sha（同 ROM，用于对照）：`arm64_app_zygote_filter` `34ff42d9…`（536 B/67）、`arm64_system_filter` `5fb060ad…`（392 B/49）、`arm_app_filter` `4b4cbec1…`（1160 B/145）。

### 1.2 调用链证据（`libandroid_runtime.so`，sha `0bc74694…`）
- 字符串：`0x8af07 = bionic/libc/seccomp/seccomp_policy.cpp`；`0x91f33 = seccomp disabled by setenforce 0`；`0x7f63c = Could not set seccomp filter of size`。
- Zygote 安装点（内联 `SetUpSeccompFilter`）：`0x272904: cmp w24,#0x271`（`w24=uid>>4`）；`0x272908: b.cc 0x272938` → `w0=2`（SYSTEM）；否则 `0x27290c: ldr w8,[sp,#176]`（`is_child_zygote`）；`0x272910: tbz w8,#0,0x272940` → `w0=0`（APP） / `w0=1`（APP_ZYGOTE）；`0x272944: bl 2bd4a0`（`_Z19_set_seccomp_filter10FilterType`）。
- `_set_seccomp_filter` `0x28a328`：case 0 从 GOT `0x2dc8c8/0x2dc8d0` 取 `arm64_app_filter`(69)/`arm_app_filter`(145)（重定位符号见 `symbols-and-callsites.txt`）；case 1 `arm64_app_zygote_filter`(67)/`arm_app_zygote_filter`(143)；case 2 `arm64_system_filter`(49)/`arm_system_filter`(143)。
- 真正 `prctl` 在 `0x28a220`（`w0=0x16=22 PR_SET_SECCOMP`，`w1=2 SECCOMP_MODE_FILTER`，`x2=&sock_fprog`；`stp xzr,x9,[sp,#8]` + `strh w8,[sp,#8]`）。

### 1.3 `/system/lib64/libc.so` 与 host 既有 libc
| 文件 | 大小 | Android note | BuildID | sha256 | 含 app seccomp filter? |
|---|---:|---|---|---|---|
| ZUXOS `/apex/com.android.runtime/lib64/bionic/libc.so`（= `/system/lib64/libc.so` 目标） | 1,226,152 | 36 (0x24) | `85a1677149dd58c9bc79f641cb77adea` | `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970` | 否（无 `set_app_seccomp_filter`/`arm64_app_filter` 符号） |
| host evidence `uprobe-recon-20261230/bin/libc.so`（cell 容器 APEX libc） | 1,362,528 | 37 (0x25) | `8b777b63cf5939692d106d72a1396cf4` | `ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6` | 否（仅 SIGSYS profiling 符号/串） |

### 1.4 `/system/etc/seccomp_policy`（镜像 vs 设备只读窗 2026-12-30）
- 镜像内 7 个文件（debugfs `ls -l /system/etc/seccomp_policy`）与设备 `integrity/evidence/zuxos-readonly-20261230/pull/artifacts/` 逐文件 sha256 7/7 MATCH（明细 `artifact-hashes.txt`）；无 `app.policy`/`priv_app.policy`/`untrusted_app.policy`。
- 这些 policy 是给 crash_dump/mediacodec/mediaextractor/gppservice/code_coverage 的，不包含 app filter。

---

## 2. 与 C3/20063 的关系（仅静态边界）

- AppSealing 20063 块探针形状 `f(16,3,0)`（推断 `socket(AF_NETLINK=16,SOCK_RAW=3,0)`）在 ZUXOS app 上：**seccomp 返回 ALLOW（已实证，ROM 静态）**；因此「ZUXOS app seccomp 拦 socket → 探针 skip」这一 C3 路径被否证（至少对 ROM 15.10.259 的 `arm64_app_filter` 不成立）。
- 此结论不裁决运行期 SELinux、配置或调用结果。cell 默认规则的同一调用也返回 ALLOW，详见 §4。

---

## 3. 复跑命令（host-only，全部只读 ROM；临时目录可删除）

```sh
cd /home/xuqianhui/y700-elden
W=/tmp/zxsec-20261230 && mkdir -p "$W"
# 1) 按 rawprogram XML 把 super_1..8 流式拼到稀疏文件（zst 直接 zstd -dc，不落中间解压件）
python3 - <<'PY'
import os, subprocess, xml.etree.ElementTree as ET
rom='device/backup/official-rom-15.10.259'
segs=[]
for p in ET.parse(os.path.join(rom,'rawprogram_save_persist_unsparse0.xml')).getroot().iter('program'):
    if p.get('label')=='super' and p.get('filename'):
        segs.append((int(p.get('start_sector')), int(p.get('num_partition_sectors')), int(p.get('SECTOR_SIZE_IN_BYTES','4096')), p.get('filename')))
segs.sort(); base=segs[0][0]; ssz=segs[0][2]
out='/tmp/zxsec-20261230/super.img'
open(out,'wb').truncate((max(s+n for s,n,_,_ in segs)-base)*ssz)
for s,n,_,fn in segs:
    src=os.path.join(rom,fn)
    if not os.path.exists(src) and os.path.exists(src+'.zst'): src+='.zst'
    stream=subprocess.Popen(['zstd','-dc','-q',src],stdout=subprocess.PIPE).stdout if src.endswith('.zst') else open(src,'rb')
    with open(out,'r+b') as f:
        f.seek((s-base)*ssz); need=n*ssz
        while need:
            c=stream.read(min(8<<20,need))
            if not c: break
            f.write(c); need-=len(c)
    if src.endswith('.zst'): stream.close()
    else: stream.close()
PY
# 2) 提取 system_a 与其他分区（只读提取，不改备份）
for p in system_a product_a vendor_a odm_a system_ext_a system_dlkm_a vendor_dlkm_a; do
  python3 Android/scripts/android-super.py extract "$W/super.img" "$W" --partition "$p"
done
# 3) 从 system_a 抽出关键件（debugfs 只读）
mkdir -p "$W/files"
for p in /system/lib64/libandroid_runtime.so /system/bin/app_process64 /system/apex/com.android.runtime.apex; do
  debugfs -R "dump $p $W/files/$(echo $p|tr / _)" "$W/system_a.img" >/dev/null 2>&1
done
debugfs -R 'stat /system/lib64/libc.so' "$W/system_a.img" | head -20   # symlink -> /apex/com.android.runtime/lib64/bionic/libc.so
# 4) 提取 runtime apex 内的 libc.so
unzip -oq "$W/files/_system_apex_com.android.runtime.apex" apex_payload.img -d "$W/files/runtime_apex"
mkdir -p "$W/files/zuxos_runtime"
debugfs -R "dump /lib64/bionic/libc.so $W/files/zuxos_runtime/libc.so" "$W/files/runtime_apex/apex_payload.img" >/dev/null 2>&1
sha256sum "$W/files/_system_lib64_libandroid_runtime.so" "$W/files/zuxos_runtime/libc.so"
# 5) 符号/重定位/反汇编摘录
llvm-readelf -sW "$W/files/_system_lib64_libandroid_runtime.so" | grep -E 'app_filter|app_zygote_filter|system_filter|set_app_seccomp|_set_seccomp_filter'
llvm-readelf -rW "$W/files/_system_lib64_libandroid_runtime.so" | grep -E '2dc8c8|2dc8d0|2dc8d8|2dc8e0|2dc8e8|2dc8f0|2e1f40'
aarch64-linux-gnu-objdump -d --start-address=0x2728ec --stop-address=0x272948 "$W/files/_system_lib64_libandroid_runtime.so"
# 6) 解码/模拟（脚本在证据目录；输出见 analyze-output.txt）
python3 integrity/evidence/zuxos-app-seccomp-host-20261230/analyze-libandroid-runtime-seccomp.py \
  "$W/files/_system_lib64_libandroid_runtime.so"
rm -rf /tmp/zxsec-20261230
```

---

## 4. 后续文件核对（bee2c1 / 5defc2）

- ZUXOS 两库实测与 ROM 一致。cell libandroid_runtime.so 为 3,049,352 B（`d1813f94…`），libc 为 1,362,528 B（`ca50882f…`）。
- [离线对照](limbus-appsealing-config-source-20261230.md)：cell arm64 app 67 条（`53a39888…`），ZUXOS 69 条（`f6445c63…`）。规则整体不同，但都不加载参数、都允许 `nr=198`。不能把数组不同直接当作该调用的判决差异。
- 实装 BPF、系统调用执行及返回值未证实。未重复尝试设备权限受限的采集。

---

## 5. 收尾硬断言

- 零设备动作：未执行 adb/ssh/fastboot/qdl/device-lock/slot-switch/launch；未连接任何设备。
- 零外发、零 git 操作：未 commit/push/stage。
- 不改既有证据/备份：仅新增 `integrity/drafts/limbus-zuxos-app-seccomp-filter-20261230.md` 与 `integrity/evidence/zuxos-app-seccomp-host-20261230/`；`device/backup/official-rom-15.10.259/` 未改（只用 zstd -dc/debugfs 只读）。
- 临时解包清理：`/tmp/zxsec-20261230/`（super.img 15G + system_a 12G + 其他分区）已 `rm -rf`，无残留；见收尾检查。
- 证据文件：
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/analyze-libandroid-runtime-seccomp.py`（可复跑解码/模拟器）
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/analyze-output.txt`
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/arm64-app-filter-disasm-and-path.txt`
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/symbols-and-callsites.txt`
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/arm64-app-filter.hex`（552 B 原始字节十六进制）
  - `integrity/evidence/zuxos-app-seccomp-host-20261230/artifact-hashes.txt`
