# LIMBUS-ROOTCAP-KIT：带 root 安卓环境捕获 limbus 反作弊探测点位（r109 lane C，2026-12-15）

> 性质：**主机侧备料**（捕获套件 + 可执行前置 + R1–R4 runbook）。承接 r108 lane C 方案 `reports/limbus-rootcap-plan-20261215.md` / `out/limbus-rootcap/**`。
> 本轮设备动作：**仅** `timeout -k 10 30 adb devices -l`（只读查询，只见 P40 他人机；本机 TB322FC 未在 adb 在线 → 当时按旧口径记「卡 H56」，该口径已作废；现为通用 `BLOCKED`）；**未** ssh / 未向任何设备发命令 / 未刷写 / 未重启 / 未 launch / 未改镜像 / 未取证。
> 写面 = `scripts/limbus-rootcap/**`（新）、`patches-userland/limbus-rootcap-20261215/**`（新）、`out/limbus-rootcap-r109-20261215/**`（新）、`reports/limbus-rootcap-kit-20261215.md`、`reports/artifacts/limbus-r109-20261215/**`、`reports/artifacts/r109/LIMBUS-ROOTCAP-KIT/receipt.md`；未改 `out/limbus-rootcap/**` 既有 r108 件；不写 `TASKS/**`、`versions/**`、`INDEX.md`；不 git commit。
> 证据分级：**[实测-本轮]**（本轮主机命令/夹具输出，路径见各节）/ **[既有实证]**（r108 方案或 T57 既有判词，不重推）/ **[设计]**（本轮套件约定，待本机 a 槽 root 目标上线实测）。
> **2026-12-15 用户裁定（H56 根除，已改）**：原文按物理机 SN 区分 U1/U2 与旧阻塞钩子的口径作废并已根除——设备等价，不按 SN/物理区分；不存在单独 U1 可接；带 root 安卓环境只能来自本机 a 槽 + `out/android-root-20261119` KSU 套件（从未上机；切槽/刷写需 device-lock 与回滚）。以下 runbook 命令统一用 `$SERIAL`（`host-r1-readonly.sh` 自动认领或 `--serial`；只拒 FORBIDDEN 他人机）。

---

## 0. 结论（先看 5 行）

1. **本机 a 槽 root 目标尚不可用（无 U1 物理机可接，H56 已作废）**：本轮现查 `adb devices -l` 只列出 P40 Pro `MDX5T20730009849`（他人机，**未对其执行任何命令**）；vivo `10AF5J0FHQ0039G` 未出现。本机当前在 Linux b 槽、a 槽 stock 259 未 root；带 root 安卓环境只能来自本机 a 槽 + `out/android-root-20261119` KSU 套件（从未上机，切槽/刷写需 device-lock 与回滚）。**无额外接线人项**；R1/R2/R3/R4 全部未在设备上执行。[实测-本轮]
2. **捕获套件已落盘并通过 `--self-test`**：`scripts/limbus-rootcap/` 共 6 个脚本（2 个设备侧 POSIX sh + 1 个 R1 只读闸 + 3 个主机侧解析器）+ 1 个自测汇总器；`run-selftests.sh` 全绿 **6/6 脚本、83/83 检查项 PASS**（2026-12-15 通用守卫改后重跑：host-r1 18/18 ⇒ **89/89 PASS**），其中**阴性对照 red-as-expected**（另含 BLOCKED/reject 项；坏值必红、空/纯垃圾夹具不得 PASS）。[实测-本轮]
3. **设备侧脚本包**：`patches-userland/limbus-rootcap-20261215/`（2 个设备脚本 + `probes-stock-template.spec` + `fixtures/` + `README.md` + `SHA256SUMS` 20 行，`sha256sum -c` 全 OK；包内两个脚本自测 19/19、17/17）。[实测-本轮]
4. **安全约束内置**：ftrace 环形缓冲硬上限 4096 KiB/CPU（默认 2048，`PITFALLS #843`；超限 `--plan` 即 RED）；窗口硬校验 `0.2 ≤ start < end ≤ 2.8`；内存读走 `/proc/<pid>/mem` 非 ptrace 并要求 `TracerPid=0`（非零 RED）；`.sealing_reports` 只读枚举（自测证明源目录 sha256 运行前后不变）；R1 脚本**不按物理机/SN 区分**（设备等价）：serial 自动认领唯一 TB322FC 本机单元或 `--serial`；FORBIDDEN 保留（vivo/P40 永不传给 adb）；无本机在线 → `BLOCKED` rc=3。[实测-本轮 + 设计]
5. **R1–R4 runbook** 与回退命令见 §4；**未取证边界**见 §5。本机 a 槽 root 目标建立后的执行顺序 = R1 → R2（基线与阴性对照）→ R4（先看 `.sealing_reports` 全枚举）→ R3（ftrace 读取集）。[设计]

---

## 1. 本机单元在线现查（设备等价，不按 SN 区分；[实测-本轮]）

命令原文与原始输出（日志：`out/limbus-rootcap-r109-20261215/logs/r1-readonly-live.log`、`reports/artifacts/limbus-r109-20261215/r1-readonly-live.log`）：

```text
$ timeout -k 10 30 adb devices -l
List of devices attached
MDX5T20730009849       device usb:1-8 product:ELS-AN00 model:ELS_AN00 device:HWELS transport_id:4
```

- 判读：**只有 `MDX5T20730009849`（P40 Pro，他人机）**；本机 TB322FC 单元**缺席** → 旧口径记「未接 USB，卡 H56」（**已作废**）；现 guard 输出通用 `BLOCKED` rc=3。[实测-本轮]
- 注：任务文字里的 `timeout -k 10 adb devices -l` 缺 DURATION（GNU timeout 需 `timeout -k <kill> <duration> CMD`，直接写会报 `invalid time interval 'adb'`，rc=125）；本报告统一按合法形式 `timeout -k 10 30 adb devices -l` 执行。
- 同时跑了 `host-r1-readonly.sh --log ...`：当时旧版输出旧 U1 缺席 / 旧阻塞码（卡 H56，已作废）rc=3；**2026-12-15 用户裁定后已改为通用守卫**（无 SN 白名单），无本机在线时输出 `BLOCKED: no project device (TB322FC) online ...` / `R1_RESULT=BLOCKED rc=3`。[实测-本轮；已改]
- **未对 vivo / P40 做任何 `adb -s ...` 命令**；未触碰设备状态。

---

## 2. 捕获套件（`scripts/limbus-rootcap/**`）

### 2.1 清单

| 脚本 | 侧 | 关键能力（可检点） |
|---|---|---|
| `device-ftrace-rootcap.sh` | 设备 POSIX sh | `--plan/--place/--anchor/--cleanup`；kprobe/uprobe/syscall-enable 说明书校验；缓冲硬上限 4096 KiB/CPU（默认 2048，`PITFALLS #843`）；窗口 0.2–2.8 s 校验；`--cleanup` 打印 `TRACE_CLEANED`；`--plan` 离线不写设备 |
| `device-mem-dump.sh` | 设备 POSIX sh | `/proc/<pid>/mem` page 对齐 `dd`（非 ptrace）；`/proc/<pid>/{status,environ,maps,mounts,mountstats,cmdline}` 快照；`status_check`（`TracerPid==0`，非零 RED）；`maps_plan`（选区 + 256 MiB 上限 + 坏行/空/超限 RED）；`.sealing_reports` 只读全枚举 + 拷出（自测校验源目录 sha256 不变） |
| `host-r1-readonly.sh` | 主机 | R1 只读基线；**不按物理机/SN 区分**（serial 自动认领唯一 TB322FC 本机单元或 `--serial`）；vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849` 必 RED（FORBIDDEN 安全线）；无本机在线 → `BLOCKED` rc=3；在线只发只读命令清单（getprop/uname/getenforce/id/su -c 只读 ls·cat/pm list/pm path） |
| `host-parse-trace.py` | 主机 | trace → `in_window`(0…+0.2 s) / `dump_window`(+0.2…+2.8 s) / `out_of_window`(>2.8 s) / `pre_window` / `non_app`；空/无 app 行/坏行/坏参数 RED；TSV 输出 |
| `host-diff-props.py` | 主机 | 属性读取集 diff（T57 droidloom 13 键基线 vs 捕获集）；空集/坏键/缺文件 RED；TSV 输出 |
| `host-scan-memory-strings.py` | 主机 | 内存 dump strings 关键词扫描（prop 11 / root 12 / detection 12，共 35 关键词）；空文件/无字符串 RED；`CLEAN`/`HITS`/`RED` 判词 |
| `run-selftests.sh` | 主机 | 全量 `--self-test`，日志 + `selftest-summary.tsv` |
| `fixtures/` | — | 15 件合成夹具（trace×3、probe spec×1、props×3、maps×3、status×2、memory strings×2、sealing reports×2） |
| `README.md` | — | 用法、部署、安全边界 |

### 2.2 `--self-test` 结果（[实测-本轮]）

原始日志（`out/limbus-rootcap-r109-20261215/logs/*.selftest.log`，副本在 `reports/artifacts/limbus-r109-20261215/logs/`）：

| 脚本 | 结果 | 检查项 | 阳性对照（夹具 → 预期判词） | 阴性对照（坏值必红） |
|---|---|---|---|---|
| `device-ftrace-rootcap.sh` | PASS | 19/19 | buf 2048/4096 OK；win 0.2..2.8 OK；good spec 校验/plan 离线成功且不创建目标目录 | buf 8192/0/abc RED；win 0.1../0.2..3.5/反转/非数字 RED；空 spec、坏 uprobe offset `0xZZZZ`、重名、未知前缀、缺 symbol、相对 lib 路径 RED；`BUF_KB=8192 --plan` RED |
| `device-mem-dump.sh` | PASS | 17/17 | win 0.2..2.8 OK；`TracerPid: 0` OK；maps-good 选 4 区/22 MiB 精确（含 `SELECT 485331304448` = `0x7100000000` libcovault）；sealing 枚举拷出 2 件且源 sha256 不变 | win 0.1../0.2..3.5/反转 RED；`TracerPid: 1`、空 status、无 TracerPid RED；空 maps / 畸形 maps / 超 256 MiB / 收紧上限 RED；缺目录 RED；函数体含 rm/写源目录即 FAIL |
| `host-r1-readonly.sh` | PASS | 18/18（改后） | 本机单元/合成 serial 允许（无按物理机白名单）；本机在线夹具接受；只读命令清单无写/launch/flash 词且不含禁用 serial；`cmd_live` 只用 `$SERIAL`；无白名单/H56 钩子 | vivo/P40/空 RED；仅 P40/非 TB322FC/空 adb 列表 → rc=3；未授权 → rc=4；两单元在线歧义 → rc=2；显式禁用 serial → rc=2 |
| `host-parse-trace.py` | PASS | 16/16 | good 夹具：parsed=6 malformed=0 app=5 non_app=1（phoc 对照）；in=3 / dump=1 / out=1；t0=1000.05；`key="..."` 提取；`in_end=0.1` 边界移位正确 | 空夹具 RED；无 app 行 RED；`in_end=0` / `3.5` RED；纯坏行 RED；好行+1 坏行 RED（坏行不得当 PASS） |
| `host-diff-props.py` | PASS | 12/12 | 基线 13 键 vs 捕获 6 键：common=4 / only_baseline=9 / only_captured=2；`only_captured=ro.boot.serialno,ro.build.host`；`common` 键集正确 | 空基线/空捕获/双空 RED；畸形夹具 RED；键含空格/空键 RED；缺文件 RED |
| `host-scan-memory-strings.py` | PASS | 7/7 | good 夹具 `HITS` 命中全部 9 个预期关键词，覆盖 prop/root/detection 三类 | 空文件 RED；纯二进制垃圾 RED；低于 min_len RED；clean 夹具 `CLEAN` 0 命中 |

汇总：`OVERALL PASS`（`out/limbus-rootcap-r109-20261215/logs/selftest-summary.tsv`）。

### 2.3 夹具演示（证明解析器对已知读取集/内存串给出预期判词，[实测-本轮]）

- `host-parse-trace.py fixtures/trace-good.txt --out reports/artifacts/limbus-r109-20261215/parse-trace-fixture.tsv`
  → `parsed_rows=6 malformed_rows=0 app_rows=5 non_app_rows=1 in_window=3 dump_window=1 out_of_window=1 verdict=OK`（log：`logs/parse-trace-fixture-demo.log`）。
- `host-diff-props.py fixtures/props-baseline-droidloom.txt fixtures/props-captured-good.txt --out .../diff-props-fixture.tsv`
  → `baseline_keys=13 captured_keys=6 common=4 only_baseline=9 only_captured=2 only_captured_keys=ro.boot.serialno,ro.build.host verdict=OK`（log：`logs/diff-props-fixture-demo.log`）。
- `host-scan-memory-strings.py fixtures/memory-strings-good.txt --out .../scan-strings-fixture.tsv`
  → `strings=12 hits=9 keywords=9 verdict=HITS`；关键词 = `/proc/self/environ,/proc/self/maps,/system/build.prop,appsealing,droidloom,kernelsu,mountstats,ro.build.fingerprint,tracerpid`（log：`logs/scan-strings-fixture-demo.log`）。
- `device-ftrace-rootcap.sh --plan patches-userland/limbus-rootcap-20261215/probes-stock-template.spec`
  → rc=0，计划中 `buffer_size_kb=2048`、3 个 kprobe + 3 个 syscall enable；uprobe 行仍为注释（**uprobe offset 必须在目标机 `readelf` 重算后再解注释**）（log：`logs/probes-stock-template-plan.log`）。

---

## 3. 设备侧脚本包（`patches-userland/limbus-rootcap-20261215/**`）

- 内容：`device-ftrace-rootcap.sh`、`device-mem-dump.sh`、`probes-stock-template.spec`、`fixtures/`（15 件）、`README.md`、`SHA256SUMS`（20 文件，`sha256sum -c` 全 OK）。
- 包内自测：`sh device-ftrace-rootcap.sh --self-test` = 19/19 PASS；`sh device-mem-dump.sh --self-test` = 17/17 PASS。
- 部署方式（本机 a 槽切到 root 安卓目标后；无 USB 接线人项）：整文件推到 `/tmp`（POSIX sh 规范），`su -c` 执行；清理 = `device-ftrace-rootcap.sh --cleanup`（打印 `TRACE_CLEANED`）+ 删 `/tmp` 临时件。
- 模板 `probes-stock-template.spec` 的 kprobe 名称沿用 T57 r24/r28 方法学（`do_sys_openat2`/`vfs_statx`/`do_faccessat` + syscall enter enable），**未验证** stock 6.6.118 GKI 上符号名/寄存器是否一致（R3 前置门第 1 步用只读 `available_filter_functions` 核对；plan §2 M1/M2）。

---

## 4. R1–R4 可执行 runbook（本机 a 槽 root 目标上线后逐条执行；设备动作全程 `scripts/device-lock.sh -w 600`）

> 统一约定：`SERIAL` 由 `scripts/device-ctl who` / `adb devices -l` 自动认领唯一 TB322FC 本机单元（或显式 `--serial`；设备等价，不按 SN 区分）；`adb` 只允许 `adb -s "$SERIAL" ...` 且外部命令套 `timeout -k <kill> <sec>`；
> 每步日志落 `out/limbus-rootcap-r109-20261215/run-<step>/` 并拷 `reports/artifacts/limbus-r109-20261215/`。
> **vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849` 永不作为 `-s` 参数**。
> 时间线（[既有实证] r108 §3.2）：判定在 launch 后 47–132 ms 完成；读取线程 +~0.10 s 起读；进程 +3.1–3.9 s 被 `signal(14)+alarm` 杀；完整 `.hkr` 落盘延迟 ~60 s。

### R1 — root 安卓目标（本机 a 槽）上线只读取证（无单变量；只读基线）

- **前置门**：
  1. 本机 a 槽已切到 root 安卓目标并上电（物理切槽/刷写 out/android-root-20261119 KSU 套件，需父/用户批准与回滚；无 USB 接线人项）；`scripts/device-lock.sh -w 600` 持锁；
  2. `timeout -k 10 30 adb devices -l` 必须出现 TB322FC 本机单元且 `device` 状态（若 `unauthorized` → 人在设备上点「允许 USB 调试」，脚本返回 rc=4）；`host-r1-readonly.sh` 自动认领 serial，无需硬白名单；
  3. `adb -s "$SERIAL" shell getprop ro.product.model` = `TB322FC`。
- **命令**（`host-r1-readonly.sh` 已封装，逐条 `timeout -k 5 60 adb -s "$SERIAL" shell ...`）：
  ```sh
  scripts/device-lock.sh -w 600
  timeout -k 5 120 sh scripts/limbus-rootcap/host-r1-readonly.sh \
    --log out/limbus-rootcap-r109-20261215/run-r1/r1-readonly.log
  ```
  内含：`getprop`（model/device/display.id/fingerprint/incremental/verifiedbootstate/veritymode）、`uname -a`、`getenforce`、`id`、`su -c id`、`su -c cat /proc/version`、`su -c ls -1 /data/adb/modules`、`su -c cat /data/adb/modules/module.prop`、`su -c ls /sys/kernel/susfs`、`su -c cat /sys/kernel/susfs/version`、`su -c cat /sys/kernel/susfs/status`、`pm list packages`、`pm list packages com.ProjectMoon.LimbusCompany`、`pm path com.ProjectMoon.LimbusCompany`。
- **判据**：日志完整落盘；`su -c id` 返回 `uid=0`；确认 stock 259 构建串 + KSU/SUSFS 状态与 `ls /data/adb/modules`（现查 Shamiko 是否在，r108 §6 矛盾 1）；记录 limbus 是否已装；**零写盘、零 launch**。设备若拒绝 `su` 或 `/sys/kernel/susfs` 不存在 → 如实记录，停止并回报（不试错）。
- **回滚**：无（只读）。
- **需人动作**：物理切槽/刷写与放行（见 R8）；必要时在设备屏幕点「允许 USB 调试」；无 USB 接线人项。

### R2 — root 安卓目标（本机 a 槽）limbus 基线（阴性对照 B1；最小写 = 装 APK/清数据）

- **前置门**：R1 通过（`su` 可用、`resolve-activity` 可解析）；device-lock；根隐藏维持现态**不加任何注入**；APK 已在本机 a 槽 root 目标（若未装，见下方「需确认」）。
- **命令**（单变量 = 无，基线）：
  ```sh
  # ① 前置
  timeout -k 5 60 adb -s "$SERIAL" shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany
  # ② 若未装且 APK 来源已确认：timeout -k 5 120 adb -s "$SERIAL" install -r <limbus-1.118.0.apk>
  # ③ 清日志 + launch + 观察 >60 s
  timeout -k 5 60 adb -s "$SERIAL" shell logcat -c
  timeout -k 5 60 adb -s "$SERIAL" shell monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1
  # 每 0.25 s 取 pidof 直到首次为空（记录死亡时刻）；t+10 s / t+70 s 再读
  timeout -k 5 60 adb -s "$SERIAL" shell pidof com.ProjectMoon.LimbusCompany
  timeout -k 5 60 adb -s "$SERIAL" shell logcat -d -s AppSealing | tr -d '\r' | grep -c 'Kill Process'
  # ④ 完整 .hkr（延迟 ~60 s 后）
  timeout -k 5 60 adb -s "$SERIAL" shell 'su -c ls -laR /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports'
  ```
- **判据**（三判据之一组，r108 §3.1）：
  - PASS-baseline = 无 `E AppSealing: Kill Process`、存活 >60 s、最新完整 `.hkr` 的 `Root_Detection=0`；
  - FAIL-baseline = 被 kill 或 `Root_Detection=1`（**如实记录，不是实验失败**；先按 r108 §3.1 调 root 隐藏，再进入 R3/R4；NeoZygisk #110 外证提示 KernelSU 下可能被检出）。
- **回滚**：若装了 APK → `adb -s "$SERIAL" uninstall com.ProjectMoon.LimbusCompany`；若做过 `pm clear` 仅清应用数据；不改系统。
- **需人动作**：无（装/清 APK 可由 agent 做）。**需父会话/用户确认的开放项**：若目标未装 limbus，仓内无 APK 文件（`find` 无 `*limbus*.apk`），APK 来源（从 droidloom cell 侧拷贝 / 用户提供）需先裁定；**不静默决定**。

### R3 — root 安卓目标（本机 a 槽）ftrace kprobe+uprobe 抓判定读取集（只读；tracefs 临时探针，用完清）

- **前置门**：
  1. R2 已跑（基线判词已落盘）；device-lock；
  2. 设备侧自测：`sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --self-test` PASS；
  3. **符号/偏移核对（只读）**：
     ```sh
     adb -s "$SERIAL" shell 'su -c cat /sys/kernel/tracing/available_filter_functions' | grep -wE 'do_sys_openat2|vfs_statx|do_faccessat'
     # bionic 符号偏移按本机 libc 重算（不要套 droidloom 的 0x9e230/0x9e290）
     adb -s "$SERIAL" shell 'su -c cat /apex/com.android.runtime/lib64/bionic/libc.so' > /tmp/target-libc.so
     readelf -sW /tmp/target-libc.so | grep -E '__system_property_(find|get|read_callback)'
     ```
     把算出的偏移写进 `probes-stock.spec`（模板见包内 `probes-stock-template.spec`）；
  4. 缓冲上限校验：`sh device-ftrace-rootcap.sh --plan /tmp/limbus-rootcap/probes-stock.spec`（`buf_kb=2048 ≤ 4096`；超限 RED）。
- **命令**（单变量 = 无；采集）：
  ```sh
  adb -s "$SERIAL" push patches-userland/limbus-rootcap-20261215/ /tmp/limbus-rootcap
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --place /tmp/limbus-rootcap/probes-stock.spec"'
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --anchor /tmp/limbus-rootcap/t0.txt"'
  adb -s "$SERIAL" shell monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1
  sleep 4
  adb -s "$SERIAL" shell 'su -c "echo 0 > /sys/kernel/tracing/tracing_on; cat /sys/kernel/tracing/trace"' > out/.../r3-trace.txt
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --cleanup"'
  ```
  主机解析：`python3 scripts/limbus-rootcap/host-parse-trace.py out/.../r3-trace.txt --out r3-buckets.tsv`；
  属性集 diff：`python3 scripts/limbus-rootcap/host-diff-props.py scripts/limbus-rootcap/fixtures/props-baseline-droidloom.txt r3-props.txt --out r3-props-diff.tsv`（从 trace 的 `rcap_pfind/rcap_pget key="..."` 抽键）。
- **判据**：`host-parse-trace.py` `verdict=OK` 且 `in_window > 0`（判定窗有 app 家族事件）；`non_app` 对照通道事件数合理（证明探针活着且非全命中）；与 T57 droidloom 读取集 diff 表落盘；`TRACE_CLEANED` 且 `kprobe_events_bytes=0`、`uprobe_events_bytes=0`、`tracing_on=0`。
- **回滚**：`--cleanup`（清 `kprobe_events`/`uprobe_events`/`trace`、`tracing_on=0`、缓冲还原 16387）；删 `/tmp/limbus-rootcap`；无持久改动。
- **需人动作**：无（除 R8 切槽/刷写前置）。

### R4 — root 安卓目标（本机 a 槽）`.sealing_reports` 全枚举 + 内存 dump（非 ptrace）+ `/proc` 快照（只读 copy out）

- **前置门**：R1/R3 前置同（设备锁、脚本在 `/tmp`、设备侧自测 PASS）；**不 ptrace、不改 `.sealing_reports`**；采样窗 = launch 后 **+0.2…+2.8 s**。
- **命令**（单变量 = 无）：
  ```sh
  # ① 只读全枚举 + 拷出（先做；不写源目录）
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-mem-dump.sh --enumerate-sealing /data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports /tmp/limbus-rootcap/r4-out"'
  adb -s "$SERIAL" pull /tmp/limbus-rootcap/r4-out out/.../r4-out
  # ② launch，在 +0.2…+2.8 s 窗内采样（先 snapshot 再 /proc/pid/mem dump）
  adb -s "$SERIAL" shell monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1
  PID=$(timeout -k 5 30 adb -s "$SERIAL" shell pidof com.ProjectMoon.LimbusCompany | tr -d '\r')
  # 立即（约 +0.2 s）：
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-mem-dump.sh --snapshot '$PID' /tmp/limbus-rootcap/r4-out"'
  adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-mem-dump.sh --dump-mem '$PID' /tmp/limbus-rootcap/r4-out"'
  # ③ 拷出 + 主机扫描
  adb -s "$SERIAL" pull /tmp/limbus-rootcap/r4-out out/.../r4-out
  python3 scripts/limbus-rootcap/host-scan-memory-strings.py out/.../r4-out/regions/region_*.bin --out r4-strings-hits.tsv
  ```
  （`--window-check 0.2 2.8` 可在采样前自检窗口参数。）
- **判据**：
  - `.sealing_reports` 全枚举：文件数/类型/内容落盘，回答「2.35.1.0 是否存在明文详细报告（外证 E1 的裸 `<pkg>` 文件）」，并读出 `.hkr` 的 `Root_Detection`/`ErrCode`/`hackingDetectedTimeFromLaunch`；
  - `snapshot/status` 的 `TracerPid` 必须 = 0（非零 → RED，样本作废）；
  - `maps_plan` `maps` 选区含 `libcovault-appsec.so` / `base.apk` / `[anon:`（sealed dex）且总字节 ≤ 256 MiB；
  - `host-scan-memory-strings.py` 输出 `HITS`/`CLEAN` 及关键词表：是否出现解密属性键、su/magisk/kernelsu 黑名单、`droidloom`、`sealed` 明文；与 r49 静态明文（`/proc/self/maps`、`/system/build.prop`、`ptrace`）diff。
- **回滚**：无（只读 copy out）；删 `/tmp/limbus-rootcap/r4-out` 与主机临时件即可。
- **需人动作**：无。

### 回退命令速查

| 场景 | 命令 |
|---|---|
| 清理 ftrace 探针 | `adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --cleanup"'`（输出 `TRACE_CLEANED`） |
| 清设备 `/tmp` 临时件 | `adb -s "$SERIAL" shell 'su -c "rm -rf /tmp/limbus-rootcap"'`（只删我们推的 `/tmp` 目录） |
| 卸载 R2 若安装的 APK | `adb -s "$SERIAL" uninstall com.ProjectMoon.LimbusCompany`（仅当 R2 由我方新装） |
| 恢复缓冲默认 | `--cleanup` 已写回 `RESTORE_BUF_KB=16387`（r24–r28 既有口径） |
| 释放设备锁 | 持锁命令退出即释放；异常按 `scripts/device-lock.sh` 现状查询 |

---

## 5. 边界（明确未做项）

- **未刷写 / 未切槽 / 未重启 / 未启 EDL·fastboot / 未改镜像或设备文件 / 未 launch limbus / 未取证**。
- 本机 a 槽 root 目标未上线 → R1、R2、R3、R4 **均未在设备上执行**；套件全部结论来自主机侧合成夹具自测与离线 `--plan`。
- 未 ssh 平板、未碰 droidloom cell、未对 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849` 发送任何 `adb -s` 命令。
- 未改 `out/limbus-rootcap/**` 既有 r108 件；未写 `TASKS/**`、`versions/**`、`INDEX.md`；不 git commit。
- 未取证项（待本机 a 槽 root 目标上线）：目标当前系统态/已装包/limbus 是否装过；目标上 limbus 是否能过（pass-baseline）；2.35.1.0 是否有明文详细报告；stock bionic 偏移与 tracefs 可用性；所有 R3/R4 真实捕获结果。
- 开放项（需父会话/用户裁定，不在本 lane 自行决定）：R2 若目标未装 limbus，APK 来源（仓内无 `*limbus*.apk`）。

---

## 6. 复现（主机只读，零设备动作）

```sh
cd /home/xuqianhui/y700-elden
# 1) 全量自测 + 原始日志
sh scripts/limbus-rootcap/run-selftests.sh
cat out/limbus-rootcap-r109-20261215/logs/selftest-summary.tsv
# 2) 本机单元现查（只列设备，不发设备命令）
timeout -k 10 30 adb devices -l
# 3) 夹具演示
python3 scripts/limbus-rootcap/host-parse-trace.py scripts/limbus-rootcap/fixtures/trace-good.txt
python3 scripts/limbus-rootcap/host-diff-props.py scripts/limbus-rootcap/fixtures/props-baseline-droidloom.txt scripts/limbus-rootcap/fixtures/props-captured-good.txt
python3 scripts/limbus-rootcap/host-scan-memory-strings.py scripts/limbus-rootcap/fixtures/memory-strings-good.txt
sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan patches-userland/limbus-rootcap-20261215/probes-stock-template.spec
# 4) 设备侧包校验
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )
```
