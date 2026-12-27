# droidloom cell 只读对照探针实跑（Linux 槽会话）+ ZUXOS 基线差异表（2026-12-27）

- 日期：2026-12-27（CST；UTC 10:31）
- 任务：taskboard `t-20261226-223d8b`
- 来源：`integrity/reports/limbus-risk-control-zuxos-20261225.md` §4/§5；探针 `integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh`（未改动，sha256 `84d6dc53…f259`）
- 边界：**只读**。设备在 Linux 槽 b（`device-ctl who`：在线 Linux，active槽 `_b`），**未切槽、未刷写、未写分区、未装/删包、未重启**；
  设备侧写入仅 `/tmp`（宿主）与 cell `/data/local/tmp` 两份探针脚本（运行后已删）；全程经 `device-ctl ssh/put/get`（内部 `lib-device-lock.sh` 持锁）。
- 证据根：`integrity/evidence/droidloom-surface-20261227/`（`surface.tsv`、`extra-checks.txt`、`cell-mounts.txt`、`cell-packages.txt`、`diff-vs-zuxos.tsv`、`meta.txt`）

## 0. 结论（数字先行）

1. **cell 现状**：droidloom cell `u1001` 运行中（`droidloomctl status`：Android is ready），adb `10.177.0.2:5555` uid=2000(shell)；
   `ro.build.fingerprint=Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`（Android 17 / SDK 37），
   与宿主共享内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（`uname` hostname=`elden`）。
2. **probe 33 行读数**（`surface.tsv`）：`root_paths=OK`（0/31 命中）、`emulator_paths=OK`（0/62 命中）、
   `proc_modules=OK`（52 模块，无 ksu/vbox/goldfish/qemu 名）、`proc_kallsyms=OK`（无 kernelsu/susfs 命中）、
   `proc_environ=OK`、`/system/bin/su` 与 `/system/xbin/su` 均 absent、`/system/xbin` 仅 README。
   探针标 `RISK` 的 4 项 = `prop.ro.build.fingerprint`/`prop.ro.build.flavor=droidloom_elden-user`/
   `prop.ro.product.name=droidloom_elden`/`packages_suspicious`（5 个 `org.droidloom.*`/`com.android.droidloom.*` 自有品牌包，
   因探针 grep 含 `droidloom` 字样命中，**不是 root/hook 包**）。
3. **与 ZUXOS 基线（`integrity/evidence/zuxos-risk-20261225/collect/checks.tsv`）差异 24 行**（`diff-vs-zuxos.tsv`，共 37 行对照）：
   - **droidloom 比 ZUXOS 更"干净"**：无 su（ZUXOS 有 `/system/bin/su`）、无 kernelsu 模块（ZUXOS 有）、无 KSU Manager、
     `/proc/kallsyms` 无 ksu、无 GMS/Vending、hosts 仅 2 行 localhost。**而 ZUXOS 带着 su+KSU 仍存活（Kill=0）** ⇒
     "去掉 root 可见性" 不能解释 droidloom 历史 `Root_Detection=1/20059`。
   - **droidloom 反向更"可疑"（新增差异）**：`selinux=Disabled`（无 `/sys/fs/selinux`）；`proc.seccomp=2`（shell 为 filter 模式，
     ZUXOS=0）；`ro.build.flavor/product.name/fingerprint` 含 `droidloom_elden` 品牌串；`/proc/self/mounts` 332 vs 154 行，
     可见 `/dev/loop0` erofs 与 `/dev/sda17` ext4 rw 挂 `/data`，且全无 `seclabel` 后缀。
   - **不可观测**：`root.data_adb`（`ls /data/adb` → Permission denied，目录存在但 shell 不可读）、`root.modules_dir`（同上）、
     `boot.flash.locked` / `boot.vbmeta.device_state`（cell 未导出对应 prop，空值）。
4. **单变量候选**（只列候选，**本轮未做任何单变量修改**；需装 Limbus 才有判据，本轮未装 → 未上机）：
   - **C1 `selinux=Disabled` + 无 `selinuxfs` + mounts 无 `seclabel`**（三者同源，一起动才算一个变量）；
   - **C2 `proc.seccomp=2`**（cell shell 的 Seccomp filter 模式；需确认 AppSealing 自身进程是否同样读到 2）；
   - **C3 droidloom 品牌 props 组**（`ro.build.flavor`/`ro.product.name`/`ro.build.fingerprint`，三 prop 同组）；
   - **C4 mounts 可见宿主块设备**（`/dev/loop0`、`/dev/sda17`）与 178 行多余 mount（`cell-mounts.txt`）。
   三个判据口径（沿用 12-25 报告 §4.3）：`Root_Detection=0` ∧ `Kill Process=0` ∧ 存活 >60 s；每次只改一项并回基线复跑。
5. **未解/未证实/未上机**：`Root_Detection=1/20059` 根因**未证实**；上述 4 个候选**未做单变量**；
   Limbus 在 droidloom cell 的实测**未上机**（cell 无 GMS/Vending，Play Integrity 依赖链不可比）。

## 1. 设备现态与 cell 读数（`meta.txt`）

- `device/scripts/device-ctl who`：在线（Linux）内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active槽 `_b`。
- cell：`adb -s 10.177.0.2:5555 shell id` → `uid=2000(shell) gid=2000(shell) …`；
  `getprop ro.build.version.release=17` / `sdk=37`；`droidloomctl status` 等待 250 s 后返回 `cell u1001 is running … Android is ready`。
- 运行：宿主机 `device-ctl put` → 平板 `/tmp` → `adb push` → cell `/data/local/tmp` → `adb shell sh`（POSIX sh，只读）。
  探针原始输出 33 行 TSV 落 `surface.tsv`；补充同面读数落 `extra-checks.txt`；mounts/packages 全量落 `cell-mounts.txt`/`cell-packages.txt`。

## 2. 与 ZUXOS 基线逐项差异（完整见 `diff-vs-zuxos.tsv`）

| 面 | ZUXOS 基线（12-25） | droidloom cell（本轮） | 关系 |
|---|---|---|---|
| selinux / selinuxfs | Enforcing / selinuxfs 挂载 | **Disabled / 无 `/sys/fs/selinux`** | diff（C1） |
| proc.seccomp | 0 | **2** | diff（C2） |
| ro.build.flavor / product.name / fingerprint | ZUXOS_1.5.10.259 / TB322FC / TB322FC_PRC | **droidloom_elden-user / droidloom_elden / droidloom_elden:17** | diff（C3） |
| mounts | 154 行，`/dev/block/dm-*`，seclabel | **332 行**，`/dev/loop0` erofs + **`/dev/sda17` ext4 rw /data**，无 seclabel | diff（C4） |
| su / kernelsu / KSU Manager | present / kernelsu / com.rifsxd.ksunext | **absent / 无 / 无** | diff（ZUXOS 更"脏"仍存活） |
| ro.boot.verifiedbootstate / veritymode | orange / disabled | green / enforcing | diff |
| build.fingerprint / tags / type / debuggable / adb.secure | … / release-keys / user / 0 / 1 | … / release-keys / user / 0 / 1 | same |
| adb_enabled / developer_options | 1 / 1 | 1 / **null** | developer_options diff |
| GMS / Vending / SPIC | gms 在；先 stub 后真 55.1.15；SPIC 在 | **均 absent**（135 包） | diff（不可比） |
| /data/adb、/data/adb/modules | ksud/ksu 在，modules 空 | **Permission denied** | 不可观测 |
| emulator_paths / proc_modules / proc_kallsyms / proc_environ / root_paths | 未采（ftrace 见扫描） | 全 OK（0 命中） | 新增面 |

## 3. 单变量候选（候选，未执行）

按"ZUXOS 带脏面仍存活"的排除法，**可排除**：su 路径、kernelsu 模块、KSU Manager、ADB/开发选项、boot 状态（orange/unlocked/verity disabled）、
GMS/Play Integrity（ZUXOS 已证 PI verdict=[] 仍存活）。**剩余候选**仅 4 项（均来自 cell 侧独有差异）：

1. **C1 SELinux 关闭**（`getenforce=Disabled`；无 selinuxfs；mounts 无 `seclabel`）— 同一变量组，动则三项一起恢复。
2. **C2 Seccomp filter**（cell shell `Seccomp: 2`；ZUXOS 0）— 需先在 cell 内确认 AppSealing 线程的 Seccomp 读数口径一致。
3. **C3 品牌 props 组**（`ro.build.flavor`/`ro.product.name`/`ro.build.fingerprint` 含 `droidloom_elden`）。
4. **C4 mounts 面**（`/dev/loop0` erofs、`/dev/sda17` 可见，332 行）。

执行前置：需在 cell 内安装 Limbus 1.122.0（本轮无 GMS/Play Store，APK/依赖需另行取件与批准 → **未上机**）；
每次只改一项、保持其余不变，按 `Root_Detection=0 ∧ Kill Process=0 ∧ 存活>60 s` 三判据复跑；`.sealing_reports` 只读不写不删。

## 4. 设备访问、清理与锁

- 所有设备访问走 `device/scripts/device-ctl`（`put/get/ssh`），每次调用内部 `lib-device-lock.sh` 持锁（输出 `[lock] acquired（1 pid=…）`），未抢锁、未长持。
- 写入仅：平板 `/tmp/{droidloom-surface-probe.sh,droidloom-extra.sh,cell-mounts.txt,cell-packages.txt}`、cell `/data/local/tmp/{droidloom-surface-probe.sh,droidloom-extra.sh}`；**均已删除并复查**。
- 清理后读回：cell `getprop ro.build.fingerprint` 不变；`droidloomctl status` = Android is ready；平板 `iio-sensor-proxy`/`ssc-udp-relay` 均 active；未重启/未切槽。
- 未改动既有报告与探针脚本；`integrity/evidence/zuxos-risk-20261225/` 只读引用，未改。
