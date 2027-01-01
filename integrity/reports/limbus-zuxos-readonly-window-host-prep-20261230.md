# Limbus/ZUXOS 下一只读窗口主机侧备料：只读拉取脚本 + loaded-policy 验证准备 + 窗口清单 — 2026-12-30

- 任务：taskboard `t-20261230-ba9e9f`（`[integrity][host] ZUXOS 下一只读窗口主机侧备料：seccomp_policy/proc status/precompiled policy/APK sha 拉取脚本`），来源 `integrity/reports/limbus-droidloom-20063-zuxos-diff-20261230.md` 审阅后收尾项。
- 边界（全部遵守）：**零设备动作**（未 ssh / adb 连真机 / fastboot / qdl / 未持 device-lock / 未切槽 / 未 launch）；**零外发**；**不写删设备 `.sealing_reports`**；**不改已有证据原件**（既有 `integrity/evidence/zuxos-cil-h0-20261230/raw/policy/` 只读，不重写那 5 个错误文本文件）；**不 commit / push / stage**；本轮只新增：
  - `integrity/scripts/zuxos-readonly-pull.sh`
  - `integrity/reports/limbus-zuxos-readonly-window-host-prep-20261230.md`
  - `integrity/evidence/zuxos-readonly-window-host-prep-20261230/`（host 工具/源码检查/selftest 输出）
- 状态总账：脚本与 host-only selftest **PASS（48/48，零真机）**；host 缺 `sepolicy-analyze`/`sesearch`/`secilc`/`checkpolicy` ⇒ loaded binary policy 核对 **未上机 / 未证实（工具缺失 + `/odm` precompiled 未拉）**；ZUXOS app Seccomp/APK sha/`/system/etc/seccomp_policy`/`/odm` precompiled policy 的采集 **未上机**；ZUXOS `cfg+628/629`、`.sealing_reports` 读、`b63_g24/g20` 重取 **未证实 / 仍受 root 或跨窗人工门阻塞**。

---

## 0. 结论（数字先行）

1. **只读拉取脚本已落盘**：`integrity/scripts/zuxos-readonly-pull.sh`（sha256 `6bf28c292aa225a6923665d4b63f10df32bc339819de1126aa58542a6161e42c`，可作为本次落盘版本核对）。
   - 参数化：`SERIAL` / `OUT_DIR` 只从 `--serial`/`--out` 或环境传入；脚本内**无硬编码家目录、用户名、设备序列号、项目外固定路径**（`grep -nE '/home/|/Users/'` 0 命中；序列号字面量 0 命中；见 `selftest-output.txt`）。
   - 真机入口硬门：`ADB_BIN=adb` 时若未 `DEVICE_LOCK_HELD=1` 直接拒绝退出 2（调用方必须在 `device-lock.sh` 锁窗内导出该标记）。selftest 用假 `ADB_BIN`，不触碰真机。
   - 覆盖文件/项：`/odm/etc/selinux/precompiled_sepolicy`（必拉，size+sha）、同目录 3 个 `precompiled_sepolicy.*_sepolicy_and_mapping.sha256`、`/system/etc/selinux/plat_sepolicy_and_mapping.sha256`、`/system/etc/selinux/plat_sepolicy.cil`（可选源码比对）、`/system/etc/seccomp_policy/`（存在则列目录并拉全部普通文件）、`/proc/<pid>/status` 的 Seccomp/Seccomp_filters 片段（`--pid` 或 `--package` 找主进程）、`--package` 的 APK `base.apk` + `split*.apk` sha256（不可读记 `denied`，不伪造哈希）。
   - **missing/error/denied 区分**（针对 h0 的 `adb exec-out "cat $p"` 教训）：每项先远端 `sh -c` probe（`ZXPROBE` 行：`missing|notfile|denied|ok <size>`），只有 probe=ok 才拉；拉取输出再校验（首个 `cat:`/`ls:`/`sh:`/`adb:`/`Permission denied` 错误文本、rc=7/13、bytes 与 probe size 不一致、空文件、未知 size）；命中 `cat: ... No such file or directory` 一律 **error**（非 ok、非 missing），**不落 artifacts/**，原始错误文本只进 `logs/`。APK 流式 sha256（host `python3` 单次读取字节数+sha256）并校验字节数等于远端 probe size，不落地大 APK；不可读只记 `denied`。
   - manifest 字段（TSV，`manifest.tsv`）：`path kind rc bytes expected_bytes sha256 status note artifact`；`status∈{ok,missing,error,denied}`；仅 `status=ok` 有 `artifact` 文件（位于 `OUT/artifacts/`），其余项 `artifact=-`。
2. **host-only selftest PASS**：`bash -n` rc=0、`shellcheck` rc=0、selftest `SELFTEST PASS: pass=48 fail=0`（合成远端树，含 ok / missing / error 文本 / denied / seccomp_policy / APK / proc status 案例；验证 error 文本不落 artifact、非 ok 无 artifact、manifest 9 字段/状态枚举完整）。证据：`integrity/evidence/zuxos-readonly-window-host-prep-20261230/selftest-output.txt`。
3. **loaded-policy 验证准备（主机侧）**：
   - host 工具检查：`sepolicy-analyze`、`sesearch`、`seinfo`、`secilc`、`checkpolicy`、`checkmodule` **全部缺失**；`bash`/`shellcheck`/`python3` 在场。`apt-cache policy` 只有候选（**未安装**）：`checkpolicy 3.9-1`、`secilc 3.9-1`、`setools 4.6.0-2build3`（含 `sesearch`/`seinfo`）、`policycoreutils 3.9-2`；`sepolicy-analyze` 不在当前 Ubuntu 源搜索结果中（AOSP 工具）。证据：`host-tools.txt`。
   - **不伪造结论**：`/odm/etc/selinux/precompiled_sepolicy` 当前**未拉取**（h0 仅 `policy-ls.txt` 记 size=1,372,733 B），loaded binary policy 核对 **未证实（未上机）**。下一窗口拉回后按 §2 命令核对，期望「`untrusted_app` ∈ `netdomain`」且「allow `netdomain` self `netlink_route_socket` 含 `create/write/nlmsg_read`」。
   - 现有 21 个有效 CIL 源文件只读复核（排除 5 个 `cat:` 错误文本文件；清单 `valid-cil-inventory.tsv`）：`plat_sepolicy.cil:818` netdomain 成员含 `untrusted_app`（PASS）；`plat_sepolicy.cil:23554` `(allow netdomain self (netlink_route_socket (read write create getattr setattr lock append connect getopt setopt shutdown nlmsg_read)))`（`create/write/nlmsg_read` 均 present，`nlmsg_write` absent）；5 个核心 CIL 无 netlink 相关 dontaudit（唯一 netlink dontaudit 是 `crosvm` 的 `netlink_generic_socket`，与 netdomain 无关）；该结论仍是 **CIL 源码面**，不能替代 loaded binary policy（loaded 面未证实）。证据：`cil-source-checks.txt`。
   - `secilc` 编译试验：**未运行**（host 无 `secilc`/`checkpolicy`，未安装包）；限制已记录（缺 `/odm` precompiled、缺 `plat_sepolicy_and_mapping.sha256` 内容、mapping 版本 `202404`/`202504`/`29.0–34.0` 共存且 `vendor plat_sepolicy_vers.txt` 为 `202404`、host secilc 3.9 版本可能不匹配 Android 15 CIL 等）。证据：`secilc-attempt.txt`。
4. **下一 ZUXOS 只读窗口清单/判据/人工门/收尾硬断言见 §3–§6**：本窗不需 root 可测 = `/odm/etc/selinux/precompiled_sepolicy`（+sha 文件）、`/system/etc/selinux/plat_sepolicy_and_mapping.sha256` / `plat_sepolicy.cil`、`/system/etc/seccomp_policy/`、app `/proc/<pid>/status` 的 `Seccomp`/`Seccomp_filters`、APK base+split sha256；仍受人工门 = `cfg+628/629`、`b63_g24/g20` 重取（cell 侧另窗）、`.sealing_reports` 读、`/sys/fs/selinux/policy` 直接读。

---

## 1. 脚本用法与判据（`integrity/scripts/zuxos-readonly-pull.sh`）

### 1.1 命令

```sh
# 真机窗口内（调用方必须持 device-lock 并导出 DEVICE_LOCK_HELD=1；SERIAL/OUT 由调用方给）
SERIAL=<zuxos-serial> DEVICE_LOCK_HELD=1 \
  integrity/scripts/zuxos-readonly-pull.sh pull \
    --out <new-evidence-dir> --package com.ProjectMoon.LimbusCompany
# 可选：显式 PID（app 已启动时）；或单独补采 status
SERIAL=<zuxos-serial> DEVICE_LOCK_HELD=1 \
  integrity/scripts/zuxos-readonly-pull.sh status --out <new-evidence-dir> --pid <PID>
SERIAL=<zuxos-serial> DEVICE_LOCK_HELD=1 \
  integrity/scripts/zuxos-readonly-pull.sh status --out <new-evidence-dir> --package com.ProjectMoon.LimbusCompany
# 纯主机自测（不连真机，假 ADB_BIN）
integrity/scripts/zuxos-readonly-pull.sh self-test
```

输出目录：`manifest.tsv`（或 `status` 模式的 `manifest-status.tsv`）、`artifacts/`（仅 ok 项）、`logs/`（probe/拒绝/错误原文，非有效内容）、`seccomp_policy.ls.txt`、`apk-sha256.txt`、`proc-status-seccomp.txt`、`run-meta.txt`。

### 1.2 远端 probe / cat 片段（与脚本内部一致；供人工/审阅复核）

```sh
# probe：不存在→missing；非普通文件→notfile；不可读→denied；可读→ok+size
SERIAL=<serial> adb -s "$SERIAL" exec-out sh -c '
  p=$1
  if [ ! -e "$p" ]; then printf "ZXPROBE\tmissing\t0\n"
  elif [ ! -f "$p" ]; then printf "ZXPROBE\tnotfile\t0\n"
  elif [ ! -r "$p" ]; then printf "ZXPROBE\tdenied\t0\n"
  else sz=$(stat -c %s "$p" 2>/dev/null || wc -c < "$p" 2>/dev/null || printf "?")
       printf "ZXPROBE\tok\t%s\n" "$sz"
  fi' sh /odm/etc/selinux/precompiled_sepolicy

# 只有 probe=ok 才 cat（缺失 exit 7；非普通文件 exit 9；不可读 exit 13）
SERIAL=<serial> adb -s "$SERIAL" exec-out sh -c '
  p=$1
  [ -e "$p" ] || exit 7
  [ -f "$p" ] || exit 9
  [ -r "$p" ] || exit 13
  exec cat "$p"' sh /odm/etc/selinux/precompiled_sepolicy > candidate.bin

# 注意：不要用 `adb exec-out "cat $p" > out 2>err` 单步拉取（h0 ERRATA：adb shell/exec-out 远端
# stderr 可混入 stdout 且 rc=0 ⇒ 5 个不存在路径落成 73/66/75/77B 的 `cat: ... No such file` 当有效文件）。
```

`/proc/<pid>/status` 片段（脚本 `proc_status` 项拉完整 status 校验后，再 host 侧抽取）：

```sh
# 设备侧只读片段（调用者给 PID；或 package→主进程后再取）
SERIAL=<serial> adb -s "$SERIAL" exec-out sh -c '
  pid=$1; f="/proc/$pid/status"
  [ -e "$f" ] || exit 7; [ -r "$f" ] || exit 13
  grep -E "^(Name|Pid|Uid|Gid|TracerPid|Seccomp|Seccomp_filters):" "$f"' sh <PID>
# host 侧落盘名：OUT/proc-status-seccomp.txt；manifest 行：
#   /proc/<pid>/status               kind=proc_status            （完整 status artifact）
#   /proc/<pid>/status#Seccomp       kind=proc_status_filtered   （抽取片段，含 Seccomp: 才 ok）
```

### 1.3 manifest 字段与状态口径

| 列 | 含义 |
|---|---|
| `path` | 设备路径（APK 用 `pm path` 给出的路径；无 package 时无 APK 行，`run-meta.txt` 记 `apk_skipped=no_package_provided`） |
| `kind` | `policy` / `policy_sha` / `policy_source` / `seccomp_dir` / `seccomp_policy` / `apk` / `proc_status` / `proc_status_filtered` |
| `rc` | 拉取/探针返回码约定：`0`=ok，`7`=missing，`9`=not regular，`13`=denied，其它=错误/超时 |
| `bytes` / `expected_bytes` | host 实际收到字节数 / 远端 stat 期望字节数（未知为 `?`） |
| `sha256` | ok 项真实 sha256；非 ok 为 `-`（不伪造） |
| `status` | 仅 `ok` / `missing` / `error` / `denied` |
| `note` | 判据摘要（`probe_size=...`、`error_text=...`、`size_mismatch...`、`pm_path...` 等） |
| `artifact` | ok 项相对路径（相对 OUT_DIR）；非 ok 恒为 `-` |

状态判定顺序（`pull_item` / `apk_hash_one`）：
1. 远端 probe 决定 `missing`（不存在）/`denied`（存在但不可读）/`notfile`→`error`/probe 失败→`error`；
2. probe=ok 后下拉取；`rc=7/13`→对应 missing/denied；输出首行或 <4KB 内含 `cat:/ls:/sh:/adb:` 错误文本或 `Permission denied` → `denied`（permission）或 `error`（其余，含 `cat: ... No such file or directory`）；`rc≠0`→error；bytes≠expected→error(`size_mismatch`)；空输出且 expected≠0→error；expected 未知→error；
3. 仅以上全过才 `ok` 并落 `artifacts/` + 真 sha256。

---

## 2. 主机侧 loaded binary policy 验证准备（`/odm/etc/selinux/precompiled_sepolicy`）

### 2.1 现状（host 实测，2026-12-30）

| 工具 | host 状态 | 备注 |
|---|---|---|
| `sepolicy-analyze` | MISSING（rc=127） | AOSP 工具；当前 Ubuntu 源无此包 |
| `sesearch` / `seinfo` | MISSING（rc=127） | 来自 `setools`（候选 4.6.0-2build3，未安装） |
| `secilc` / `checkpolicy` / `checkmodule` | MISSING（rc=127） | 候选 `secilc 3.9-1` / `checkpolicy 3.9-1`（未安装） |
| `shellcheck` / `bash` / `python3` | PRESENT | 仅用于脚本 lint/selftest 与流式 sha256 |

- 结论：**当前不能在 host 对 `/odm/.../precompiled_sepolicy` 做反编译查询**；且该文件本身也**尚未从 ZUXOS 拉回**（h0 仅 `raw/policy-ls.txt`：`/odm/etc/selinux/precompiled_sepolicy` = 1,372,733 B）。因此 loaded policy 结论 **未证实（未上机/工具缺失）**，不写任何肯定/否定推断。
- 待补命令（不在本任务安装软件、不改 host 包）：需要权限/批准后安装工具，例如 `apt-get install -y secilc checkpolicy setools`（`policycoreutils` 视需要）或从 AOSP 构建 `sepolicy-analyze`；`sepolicy-analyze` 缺失不妨碍用 `sesearch`/`seinfo` 做同一核对（若 `seinfo` 可用）。
- 可选 `secilc` 编译试验限制见 `integrity/evidence/zuxos-readonly-window-host-prep-20261230/secilc-attempt.txt`：现有 21 个有效 CIL 文件只读；缺 `/odm` 二进制、缺 `plat_sepolicy_and_mapping.sha256` 内容、mapping `202404`/`202504`/`29.0–34.0` 共存（`vendor plat_sepolicy_vers.txt=202404`）；host secilc 3.9 与设备 Android 15 policy 版本未必一致；**未运行**。

### 2.2 下一窗口拉回后要执行的核对命令与期望判据

设 `POL=<OUT>/artifacts/odm__etc__selinux__precompiled_sepolicy`；`SRC=<OUT>/artifacts/system__etc__selinux__plat_sepolicy.cil`（可选）。

```sh
# 0) 文件面自检（无 sepolicy 工具也可先做）
stat -c %s "$POL"            # 期望 = 1372733 B（h0 policy-ls.txt 读数；若不同须记录实际值，不硬套）
sha256sum "$POL"             # 记录实际 sha256（manifest 同值）；与 /odm/.../*.sha256 的 hash 对照需先拉回那 3 个文件
head -c 512 "$POL" | cat -v  # 确认非 `cat: ...` 错误文本；应为二进制策略（非空）

# 1) untrusted_app 是否属于 netdomain（二选一，取决于工具实现）
sepolicy-analyze "$POL" -a netdomain | grep -w untrusted_app
# 或（AOSP 某些版本子命令形式）：
sepolicy-analyze "$POL" attribute netdomain | grep -w untrusted_app
# 或 setools：
seinfo -a netdomain -x "$POL" | grep -w untrusted_app
# 期望：命中 `untrusted_app`（退出码 0，输出含该类型名）。

# 2) allow netdomain self netlink_route_socket { create write nlmsg_read }
sesearch -A -s netdomain -t netdomain -c netlink_route_socket -p create,write,nlmsg_read "$POL"
# 期望：至少一条 allow 规则，源/目标为 netdomain/self（setools 可能展开为 netdomain netdomain），
# class=netlink_route_socket，权限含 create、write、nlmsg_read。
# 若某权限缺失或整条规则缺失 → loaded policy 与 h0 CIL 源码不一致（H1 loaded 面转为阳性候选，需记录原始输出）。

# 3) 反向检查（不应出现阻断/隐藏相关）
sesearch -D -s netdomain -c netlink_route_socket "$POL" || true   # 期望无 dontaudit 命中
sesearch -A -s untrusted_app -t netdomain -c netlink_route_socket "$POL" || true # 期望可为空（属性规则已覆盖）
# 若 sepolicy-analyze / sesearch 参数因版本不同报 usage，改按该工具 --help 重跑并保留原始输出，不手工改判。

# 4) 可选：与 CIL 源码文本面已核结果对照（CIL 面：plat_sepolicy.cil:818 / :23554）
grep -n '^(typeattributeset netdomain ' "$SRC" | grep -w untrusted_app
grep -n '^(allow netdomain self (netlink_route_socket ' "$SRC"
```

判读口径：`/odm` 文件是**磁盘上的编译策略**（Android init 按预编译路径加载；`/sys/fs/selinux/policy` 仍是 root/ SELinux 0600 受限读取，shell 直接读仍受人工门）。若 `/odm` 核对显示 `untrusted_app ∈ netdomain` 且 allow 含 `create/write/nlmsg_read` ⇒ H1 在 loaded binary policy 面与 CIL 源码一致（结论待下一窗口实测落盘）；否则记录差异原文，H1 维持未证实，不把运行期 uprobe 阴性/阳性外推。

---

## 3. 下一 ZUXOS 只读窗口步骤（主机/设备动作清单）

> 所有设备步骤由**调用方**在 `device/scripts/device-lock.sh` 持锁窗内执行；本备料任务未执行、未上机。`SERIAL` 由设备现态/环境给（不写死），所有 adb 命令限定 `-s "$SERIAL"`，不碰其他 adb 设备（cell/平板/vivo/P40）。

1. **锁与前置（Linux `_b`，只读）**
   - `device/scripts/device-lock.sh --status` 确认为 free；用 `device-lock.sh -w 600 bash <window-driver>` 取锁，`export DEVICE_LOCK_HELD=1`；记录 UTC 起始时间、持锁 pid。
   - 前置只读：`device/scripts/device-ctl who` 在线（Linux `_b`）；Linux ssh 读 `boot_id`/`uname`/`qbootctl -c`/`qbootctl -n b`；屏态读回基线；`adb devices -l` 只记录 label。
2. **切到 ZUXOS a 槽**：`SERIAL=<serial> device/scripts/slot-switch.sh a --reboot`；等待 adb device 在线 + `getprop ro.boot.slot_suffix`=`_a` + ZUXOS fingerprint + `sys.boot_completed`=`1`；若未进 ZUXOS 或启动未完成 ⇒ 中止、回 b 槽、记录失败（不上机试错）。
3. **拉取前身份/环境只读记录**：`getenforce`、`id`（确认 shell）、`getprop` 指纹、`cat /proc/sys/kernel/random/boot_id`、`uname -a`；保存到新证据目录 `raw/`（例如 `integrity/evidence/zuxos-readonly-<YYYYMMDD>/`，不覆盖 h0 目录）。
4. **执行脚本拉取**（建议先启动 app 再做 `--package` 采集，以便同时拿到主进程 PID + `/proc/<pid>/status` Seccomp）：
   - `adb -s "$SERIAL" shell am start -n <resolve-activity 得到的 component>`（或 `monkey`/已有启动方式；仅一次 launch，只读观察；App 自写 `.sealing_reports` 属 App 行为，**本任务不读不写不删**；启动后等待 ≥10 s，必要时抓一次 `ps -A` 记录 pid）。
   - `SERIAL="$SERIAL" DEVICE_LOCK_HELD=1 integrity/scripts/zuxos-readonly-pull.sh pull --out <new-evidence-dir> --package com.ProjectMoon.LimbusCompany`
   - 若 app 未在运行或需要按 PID 指定：`... status --out <new-evidence-dir> --pid <PID>`（或 `--package` 解析）；脚本失败不重试改写，保留 `logs/` 与 manifest。
   - 可选补充（零写）：`/system/etc/selinux/` 与 `/odm/etc/selinux/` 只读 `ls -l` 落盘作为 size/时间对照；`/proc/<pid>/status` 完整片段已由脚本落 `proc-status-seccomp.txt`。
   - 退出 app：`adb -s "$SERIAL" shell am force-stop com.ProjectMoon.LimbusCompany`（现有窗口惯例；不改系统配置）。
5. **本窗判据（主机侧立即核 manifest）**
   - `manifest.tsv` 存在且 9 字段齐全、状态枚举合法；`ok` 行 artifact 均存在；`missing/error/denied` 行 artifact 均 `-`；`artifacts/` 中无 `cat: ...`/`Permission denied` 错误文本（`grep -RIl ... artifacts` 无命中）。
   - 必过项：`/odm/etc/selinux/precompiled_sepolicy` = **ok**，`bytes` = `expected_bytes`（h0 ls 为 1,372,733 B；按实测记录），sha256 非 `-`；`/system/etc/selinux/plat_sepolicy_and_mapping.sha256` = **ok**（h0 ls 65 B）；3 个 `/odm/etc/selinux/precompiled_sepolicy.*.sha256` 记录实际 ok/missing（h0 ls 均 65 B，应 ok）；`/system/etc/selinux/plat_sepolicy.cil` 记录 ok/error（h0 已存在 2,339,518 B，应 ok，sha 与 h0 `raw/policy/` 可比）。
   - seccomp_policy：目录项 `ok`（若设备不存在则 `missing` 记录，不伪造），`files=N` 与 `seccomp_policy.ls.txt` 行数一致；所有列出的普通文件逐项有 manifest 行（ok 或 denied/error）。
   - app status：`/proc/<pid>/status#Seccomp` = **ok** 且 `proc-status-seccomp.txt` 至少含 `Seccomp:`（预期 `Seccomp: <int>` + `Seccomp_filters: <int>`；**实际值待上机记录**，不预填；若 shell 读 status 被拒 ⇒ manifest `denied`，记为受阻证据，不伪造）。
   - APK：`--package` 给定时 `pm path` 的 `base.apk` + `split*.apk` 每项均有行；可读项 `ok` 且 `sha256` 为真（`apk-sha256.txt` 同值），不可读项 `denied`（记录 permission denied，不伪造 sha，`apk-sha256.txt` 有 `# DENIED` 行）。APK sha 用于补「同 app 同 config」前提的 APK 同一性（与 cell 侧同项对照；cell 侧缺项另行补）。
   - `run-meta.txt` 记 mode/时间/serial label/package/pid/`pid_candidates`/`pid_selected`；若用 package 解析到多个 pid，记录全部候选，`pid_selected` 为脚本选项（可按需用 `--pid` 重采）。
6. **回 Linux `_b`**：`SERIAL=<serial> device/scripts/slot-switch.sh b --reboot`；等待 Linux ssh up（必要时最长 180s 轮询）；`device-ctl who` 应为在线（Linux）`_b`；记录 `boot_id`/`uname`/`qbootctl -c`/`qbootctl -n b`（`slot-switch.sh b` rc=1 可能仍是已知 `slot-attr.py` 缺 `partlun.py` 误判，需按 `qbootctl`/who/ssh 实证判读，不把 rc=1 直接当失败或成功）。
7. **收尾与终态**：
   - 屏态 blank：`device/scripts/fixture-screen-teardown.sh --out <new-evidence-dir> --name <window-name> --mode blank`；读回 `drm_dpms=Off`、`bl_power=4`、`fb_blank=4` 且 PASS 记录。
   - `/tmp` 0 残留：Linux 侧 `/tmp/zuxos*`、`/tmp/droidloom-*`（以及本窗脚本/临时件）计数 0（工具自带 `fixture-*` 单列，不算本窗）；Android 侧 `/data/local/tmp/zuxos-*` 计数 0（脚本不 push 设备侧脚本，正常应 0）。
   - 设备锁释放：`device/scripts/device-lock.sh --status` = free；写 final-state 记录（UTC、操作人、锁、who、boot_id、qbootctl、screen、tmp、manifest 计数）。
   - 零写/零删 `.sealing_reports`：本窗不执行任何针对 `.sealing_reports` 的写/删/拷贝；不对 slot a 分区/GPT/boot/固件/runtime 配置做任何写；不 commit/push/stage 设备或仓内文件（窗口产物按本仓习惯留盘不提交）。

---

## 4. 本窗不需 root 可测 vs 仍受人工门阻塞

| 项 | 本窗（无 root）可测性 | 依据/判据 | 状态口径 |
|---|---|---|---|
| `/odm/etc/selinux/precompiled_sepolicy`（1,372,733 B）+ 3 个 `precompiled_sepolicy.*.sha256` | **可测**（device ls 显示 `-rw-r--r-- root root`，shell 可读） | 脚本必拉 + size/sha；host 后续按 §2 查 loaded binary policy | **未上机**（脚本备料 PASS） |
| `/system/etc/selinux/plat_sepolicy_and_mapping.sha256`、`plat_sepolicy.cil` | **可测**（h0 已成功拉过 plat_sepolicy.cil；ls 显示 sha 文件 65 B 可读） | manifest ok + sha 与 h0 `raw/policy/` 对比 | **未上机**（h0 已证可读） |
| `/system/etc/seccomp_policy/` | **可测**（若设备存在目录；shell 读系统文件） | 目录 ls+逐文件拉取；不存在则记 missing 不伪造 | **未上机**（目录存在性待实测） |
| app `/proc/<pid>/status` 的 `Seccomp`/`Seccomp_filters` | **可测**（h0 窗 shell 成功读 app `/proc/6626/net/netlink`；status 预期可读但待实测） | 主进程 PID 由 `--package`/`--pid`；片段含 `Seccomp:` 才 ok；若 denied 记录 denied | **未证实 / 未上机** |
| APK `base.apk` + `split*.apk` sha256 | **可测**（`pm path` + shell 通常可读；若某路径不可读脚本记 `denied`，不伪造） | 流式 sha256 + 字节数校验；`apk-sha256.txt` 记录 ok/`# DENIED`/`# MISSING` | **未上机** |
| `/sys/fs/selinux/policy` 直接读取 | **不可测（root/SELinux 人工门）** | 12-25/12-30 实证 shell `cat` Permission denied；本窗改拉 `/odm` 磁盘编译策略 | **未证实（仍人工门）** |
| ZUXOS `cfg+628/629` 值（AppSealing 配置门） | **不可测（root 人工门）** | 需 ZUXOS root / 进程内存或配置读取；无 su、`adb root` 拒、tracefs uprobe_events 只读（已实证） | **未证实 / 人工门** |
| ZUXOS `.sealing_reports` 读/对账 | **不可测（root 人工门）** | app 私有目录 shell 不可读；本窗严格**不写不删**，只留窗口前后存在性/final-state 说明（如可得） | **未证实 / 人工门** |
| cell 侧 `b63_g24/g20` 重取（fetchargs 口径坑修正：用 `%x0:u32` 重取） | **不在本 ZUXOS 只读窗**（cell-uprobe 线，另窗/另资源；且受权限/窗口边界约束） | 12-30 报告：`b63_g24/g20` 的 0 是 fetchargs 口径坑；重取需 cell 侧 uprobe 窗口，不是 ZUXOS adb 窗 | **未证实 / 未上机（另窗）** |

---

## 5. 收尾硬断言（窗口 driver 必须逐条自证，缺一即失败/停并上报）

1. **持 device-lock**：整窗在 `device/scripts/device-lock.sh` 持锁下执行（`DEVICE_LOCK_HELD=1`，持锁 pid 写入 window state）；收尾 `device-lock.sh --status` = **free**。
2. **slot a 零写**：不写任何分区/GPT/boot 槽/固件；不写 props/mounts/系统目录；脚本只 `exec-out` 读，不 push 设备侧脚本、不在设备 `/tmp` 落文件；不删改 `.sealing_reports`（不读不写不删；App 启动自建报告属 App 行为，窗口不碰）。
3. **改前有备份/可回滚**：本窗无设备写操作 ⇒ 不涉及分区备份；若操作者加入任何写动作必须另立任务/备份，本窗禁止。
4. **回 Linux `_b`**：`device-ctl who` 显示在线（Linux）`_b`；Linux ssh 可读 `boot_id`/`uname`；`qbootctl` 现槽/下一槽记录（考虑 `slot-switch.sh b` 已知 rc=1 误判，按 who/ssh/qbootctl 实证判读）。
5. **屏态 blank**：`fixture-screen-teardown.sh --mode blank` 输出/读回满足 `drm_dpms=Off bl_power=4 fb_blank=4`。
6. **设备 `/tmp` 0 残留**：Linux `/tmp/zuxos*`/`/tmp/droidloom-*` = 0（工具自带 `fixture-*` 单列）；Android `/data/local/tmp/zuxos-*` = 0。
7. **原件不覆盖**：新证据落**新目录**，不覆盖/不修改 `integrity/evidence/zuxos-cil-h0-20261230/raw/policy/` 及其 5 个 ERRATA 文件；不覆盖历史报告/台账。
8. **manifest 自证**：`manifest.tsv` 字段完整、状态枚举合法、非 ok 无 artifact、`artifacts/` 无 `cat:` 错误文本；`ok_count`/`non_ok_count` 写入 final-state。
9. **零外发/零 git 动作**：窗口与收尾不 commit/push/stage、不发送外部消息。

---

## 6. 证据索引

- 脚本：`integrity/scripts/zuxos-readonly-pull.sh`（executable，sha256 `6bf28c292aa225a6923665d4b63f10df32bc339819de1126aa58542a6161e42c`）
- 主机备料证据目录：`integrity/evidence/zuxos-readonly-window-host-prep-20261230/`
  - `host-tools.txt`：host 工具 PRESENT/MISSING + apt 候选（未安装）
  - `cil-source-checks.txt`：21 有效 CIL 清单、`untrusted_app ∈ netdomain`（plat_sepolicy.cil:818）、`allow netdomain self netlink_route_socket`（:23554，perm 逐项 present/absent）、netlink dontaudit 检索
  - `valid-cil-inventory.tsv`：21 个有效内容文件（20 个 `.cil` + `vendor plat_sepolicy_vers.txt`）及其 size/sha256
  - `secilc-attempt.txt`：secilc/checkpolicy 缺失记录 + 候选命令 + 限制（未运行、不伪造结果）
  - `selftest-output.txt`：`bash -n` rc=0、`shellcheck` rc=0、selftest 48/48 PASS、无硬编码家目录/序列号检查
- 既有输入（只读未改）：`integrity/evidence/zuxos-cil-h0-20261230/ERRATA-20261230.md`、`raw/policy-ls.txt`、`raw/policy/`（21 有效文件）；`integrity/reports/limbus-droidloom-20063-zuxos-diff-20261230.md`；`integrity/drafts/e8f-selinux-surface-20261230/*`；`integrity/reports/limbus-droidloom-uprobe-20261230.md`。
