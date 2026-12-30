# droidloom-e8f-20261230 — Limbus 20059 主机侧备料：E8-F SELinux 文件外观（`/sys/fs/selinux/{load,enforce}` epoch-0 只读占位）

**状态**：**未上机 / 未部署 / 需批准**（host-only 备料；零设备动作、未 ssh/adb/fastboot/device-lock、零外发、未 commit/push/stage、未改在役源码树）。
**性质**：单变量实验备料（**非 keep 补丁**）；不改 interposer API 返回值（uprobe 两窗已证 app 家族对 interposer 与真库 libselinux 的 SELinux API 调用均为 0，E8-API 无消费者）。
**版本**：v3（2026-12-30 晚，依据静态逆向 `integrity/drafts/libcovault-appsec-1.122-rootdet-static-20261230.md` 修订）：
- 静态钉死 **20059 唯一发射链** = `stat("/sys/fs/selinux/load")` 失败 → 写 `.so.hkr` 正文 `-1 / 0` → 报 20059；
- 干净出口要求 `load` 与 `enforce` 的 `st_atime_nsec == st_mtime_nsec` 且 `st_atime ≤ 2`（epoch 0）；
- 因此 v3 同时提供 **`load` + `enforce`** 两件并 **把 atime/mtime 设为 UNIX_EPOCH**（v2 只造 `load` 且时间戳=当前时间，会走 `w23=1/2/3` 仍报 20059）；
- `/selinux_version` 仍**不创建**（ZUXOS 镜像层无此文件，ENOENT 是基线，见 `integrity/drafts/e8f-selinux-surface-20261230/zuxos-selinux-files.md`）。

**来源**：
- `integrity/reports/limbus-droidloom-uprobe-20261230.md` §0.8/§4/§5（E8-API 无消费者；E8-F 为 SELinux 面唯一未排除通道）
- `integrity/reports/limbus-droidloom-ftrace-20261230.md` §0.6/§0.7（cell Thread-3：`newfstatat("/sys/fs/selinux/load")` ENOENT @2309.550537；`openat("/selinux_version")` ENOENT×2）
- `integrity/drafts/libcovault-appsec-1.122-rootdet-static-20261230.md`（20059 唯一发射点 `0x977fc`；SELinux 检查块 `0x9734c–0x97740` 的 5 条入边与干净出口；cell `.so.hkr` 正文 `-1 / 0` 与 `0x9f784` 逐值对上）
- `integrity/drafts/e8f-selinux-surface-20261230/zuxos-selinux-files.md`（ZUXOS：`/sys/fs/selinux` selinuxfs 已挂载；镜像层无 `/selinux_version`）
- `integrity/drafts/e9-e10-prep-20261230/README.md`（E9/E10 备料，与本补丁不叠加）

**源树与基线**：
- 仓库内 `droidloom/external/src/droidloom/` 为 **v0.1.0-61**，不能直接作为在役 74 的补丁基线；
- 本补丁基线 = 上游 release 源包解出的 **pristine v0.1.0-74** 树 `/tmp/droidloom-74-pristine`（`runtime/droidloom-supervisor/src/development.rs` sha256 `c54a9537fd69cb9ddd88ae28d9b3d21b3959c6d019170f128fd103a5d497fa50`，与 e1e2 报告记录的 74 pristine sha 一致）。设备在役为 release 74。
- 本次**未构建 aarch64 可部署件**（宿主 `device/out/sysroot-trixie-arm64` 当前不存在），只做了 pristine 74 + 补丁的宿主 `cargo test` 验证。

| 文件 | 内容 |
|---|---|
| `0001-e8f-selinux-file-appearance.patch` | 唯一补丁（sha256 `4e3457d9fc7cabd433cd4e272ab99edc1aa41c02628b18c049497ab6710c6bc8`；只改 `runtime/droidloom-supervisor/src/development.rs`，+72/-1，唯一删行是 `io` import 补 `Write`） |
| `droidloom-e8f-static-check.sh` | 宿主静态自检（补丁形状/apply/在役源码未动；零设备） |
| `README.md` | 本文件（机制、备份/回滚、上机单变量判据、阴性对照、风险） |

## 1. 机制摘要（源码实查，非臆造）

| 机制点 | 74 源码定位 | 结论 |
|---|---|---|
| cell root 是**每启 tmpfs** | `development.rs:1080-1133` `mount_synthetic_system_root`：`:1087` `mount_tmpfs(target, "mode=0755,uid=0,gid=0,nosuid,nodev")` | root tmpfs 顶层可建文件；**本补丁不用它**（`/selinux_version` 保持 ENOENT = ZUXOS 镜像层基线；若日后要试「存在」假设另开 `E8-Fv` 对照臂） |
| 合成 `/sys` 是 tmpfs，末了重挂 ro | `development.rs:1407-1457` `mount_proc_and_sys`：`:1432-1434` `mount_tmpfs(&sys, ...)`；`:1435-1446` 建 `fs/cgroup`、`fs/bpf`、`fs/fuse/connections`；`:1448-1452` loop/power/cpu/render 投影；`:1454` `remount(&sys, "ro,nosuid,nodev,noexec")` | **唯一注入点**：在 `/sys` 重挂 ro 之前建 `fs/selinux/{load,enforce}` 并置 epoch-0 时间戳，随后整棵 `/sys` 只读 |
| `android_file_overrides` **不能**注入 | `lib.rs:331` 校验 target 必须在 `/system`、`/system_ext`、`/product`、`/vendor` 下；`development.rs:831-880` 要求 target 已存在否则 `DevelopmentError::Io` | 与 uprobe 报告 §0.8 注一致；只能改 supervisor 代码 |
| interposer 不触碰 | `android/selinux-compat/selinux_compat.c`（`is_selinux_enabled`/`security_getenforce` 恒 0）与 `packaging/cell-spec-arm64.json` 均不在补丁内 | 满足「不改 interposer API 返回值（已证无消费者）」 |

### 补丁做的最小单变量改动（v3）

1. 在 `mount_proc_and_sys` 的 `fs::create_dir_all(sys.join("fs/fuse/connections"))` 之后、`project_loop_sysfs(&sys)?` 之前插入 `provide_selinux_file_appearance(root)?;`（在 `/sys` remount ro 之前）。
2. 新增 `provide_selinux_file_appearance(root)`：
   - `root/sys/fs/selinux/`：目录（`create_dir_all`，默认 0755）；
   - `root/sys/fs/selinux/load`：空文件，mode **0444**；
   - `root/sys/fs/selinux/enforce`：空文件，mode **0444**；
   - 两件都经 `create_read_only_placeholder`：先 `symlink_metadata` 检查（已存在 ⇒ `InvalidInput` fail-loud），再 `OpenOptions::create_new(true)` 原子创建、写入、`File::set_times(FileTimes::new().set_accessed(UNIX_EPOCH).set_modified(UNIX_EPOCH))`（atime=0、mtime=0、nsec=0），最后 `set_mode(0o444)`。
   - **不创建 `/selinux_version`**（ZUXOS 镜像层无此文件；cell 的 ENOENT 已与基线一致）。
3. 新增宿主单测 `development::tests::selinux_file_appearance_creates_read_only_placeholders_once`（断言 load/enforce 存在、0444、`accessed()==modified()==UNIX_EPOCH`、`selinux_version` 不存在、重复调用 fail-loud）。

### 为什么必须是 epoch-0 时间戳（静态判定链，来自 1.122.0 `.so`）

`libcovault-appsec.so`（sha256 `ddc0a18a…f2a4`）里 20059 的发射点唯一（`0x977fc: mov w2,#0x4e5b`），其前驱唯一（`0x9f7f8: b 0x97744`，门 = 配置字节 `+628 ≠ 0`），进入共享处理器 `0x9f7a4` 的 5 条入边全部来自 SELinux 文件检查块 `0x9734c–0x97740`：

| 分支 | 条件 | `w23` |
|---|---|---:|
| `0x9f784` | `stat("/sys/fs/selinux/load")` 失败（cell 命中：ENOENT） | -1 |
| `0x9f790` | stat 成功但 `st_atime_nsec != st_mtime_nsec` | 1 |
| `0x976c8` | stat 成功且 `st_atime ∈ [3, 86400]` | 2 |
| `0x9f79c` | `stat("/sys/fs/selinux/enforce")` 失败 | -2 |
| `0x9f7a0` | enforce stat 成功且 `st_atime > 2` | 3 |
| `0x97740 → 0x97910` | **唯一干净出口**：load stat 成功、`atime_nsec==mtime_nsec`、`atime ∉ [3,86400]`，且 enforce stat 成功、`st_atime ≤ 2` | — |

- cell `.so.hkr` 正文 msg 尾部 `-1 / 0` 与 `0x9f784` 的 `(w23=-1, w22=0)` 逐值对上 ⇒ cell 实际命中第 1 条：`load` ENOENT。
- **窗 3 运行期已直接确认（2026-12-30 晚，零写 uprobe 11 地址）**：Thread-3 依序命中 `0x9734c → 0x9f784 → 0x9f7a4 → 0x97744 → 0x977fc → 0x97910`（6 条/300 µs，其余分支 0）；见 `integrity/reports/limbus-droidloom-e8f-host-20261230.md`、`integrity/evidence/cell-uprobe3-20261230/`。
- 候选占位若时间戳是创建时的 wall-clock（epoch ≈1.7e9）或 atime/mtime nsec 不等，会落入 `w23=1/2/3` 仍进 `0x9f7a4` → 仍报 20059（假阴性）；故必须把两件的时间戳都钉成 epoch 0，命中 `0x97740` 干净出口。
- **未证实点**：ZUXOS 侧 selinuxfs 的 `struct stat` 时间戳未直接读数（P0-1 只读 `stat` 即可闭合）；`+628` 配置字节的写入点/语义未解（`.text` 无 `strb ... #628`）。若 ZUXOS 存活实际靠「前置门跳过整块」（`0x97370` state 字节 `'1'` 或 `ALL_DEVICE` 表），则本补丁把 cell 推进干净出口仍可能不改变 20059（因为 `+628` 可能由别的信号置位）——这是 fg 若仍红时的下一静态分叉。

**只读语义与设计取舍**：
- `/sys/fs/selinux/{load,enforce}`：`/sys` 整棵 `remount(..., ro,nosuid,nodev,noexec)` + 0444；`stat` 成功且 `atime=mtime=1970-01-01`（nsec=0），`open(O_RDONLY)` 成功、写入 EROFS/EACCES。
- **未采用**「宿主建文件再 bind,ro」替代方案：会给 `/proc/self/mounts` **+1 行**，与候选 E9 混淆；本补丁**不新增任何 mount 行**（mounts 行数预期保持 340 不变）。
- **副作用风险**：新建 `/sys/fs/selinux` 目录可能被未被 interposer 覆盖的 libselinux 路径看到；interposer 仍让 `is_selinux_enabled()`/`security_getenforce()` 返回 0，`getenforce` 预期仍 `Disabled`。未额外提供 `enforce` 内容/`policyvers`/`null` 等节点，保持单变量最小面（`enforce` 内容为空，因为静态只看到 `stat` 未看到读取内容）。

## 2. 已跑校验命令与结果（全部宿主，零设备）

```sh
# 补丁 apply 预检（工作目录 /tmp/droidloom-74-pristine）
cd /tmp/droidloom-74-pristine
P=/home/xuqianhui/y700-elden/droidloom/local-patches/patches
git apply --check $P/droidloom-e8f-20261230/0001-e8f-selinux-file-appearance.patch    # rc=0
git apply --check $P/droidloom-e1e2-20261228/0001-e1-expose-sys-module.patch \
                 $P/droidloom-e1e2-20261228/0002-e2-clean-cell-environment.patch \
                 $P/droidloom-e8f-20261230/0001-e8f-selinux-file-appearance.patch      # rc=0（可同树）

# 宿主单测（pristine 74 + E8-F 树 /tmp/e8f-edit）
cd /tmp/e8f-edit
RUSTUP_TOOLCHAIN=1.93.0 cargo test -p droidloom-supervisor --offline \
    --target-dir /tmp/droidloom-74-e8f-target selinux_file_appearance
# -> test development::tests::selinux_file_appearance_creates_read_only_placeholders_once ... ok
#    1 passed; 0 failed（含 accessed()==modified()==UNIX_EPOCH 断言）

# 本目录静态自检
sh droidloom/local-patches/patches/droidloom-e8f-20261230/droidloom-e8f-static-check.sh
#   -> RESULT PASS
```

补丁后 `development.rs` sha256 = `6d14ce99fbec62ec885ee3aa709437f81685217cf7fc92c017174f8fe889e9e4`。

## 3. 备份 / 回滚 / 上机单变量判据 / 阴性对照（**全部未上机 / 未部署 / 需批准**）

> 统一纪律沿用 e1e2 报告 §5.0：整窗持 `device/scripts/device-lock.sh`；远端经 `device-ctl ssh/put/get`；不改 `/etc/droidloom/cell.json`、不动 GPT/分区/boot/固件；不 ptrace/Frida；`.sealing_reports` 只读哈希对账；收尾屏态 teardown + 清 `/tmp`；不跨容量档。

### 3.1 上机前构建（待批准；当前**未构建**）

同 e1e2 的 aarch64 交叉工具链流程，从 pristine 74 树（或 74+0002/0003 树；本补丁与它们可同树 apply）。宿主当前无 `device/out/sysroot-trixie-arm64`，需先按 `droidloom/scripts/sysroot-add-droidloom-deps.sh` 备好 sysroot：
```sh
export RUSTUP_TOOLCHAIN=1.93.0
cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor
```
产物落**新目录** `device/out/droidloom-74-e8f/`（不覆盖 `device/out/droidloom-74/` 在役件），同源配对 `droidloom-supervisor` + `droidloomd`（PITFALLS #630）；`droidloom-wayland` 不动。

### 3.2 备份（先于任何写）

1. `device-ctl who` 记录现态（应 `_b ✓ Linux 槽` 在线）、`boot_id`、`systemctl --failed`、`droidloomctl status`、`cell.json` sha256；
2. `mkdir -p /root/droidloom-backup-e8f-<UTC>`；`cp -a /usr/bin/droidloom* /root/droidloom-backup-e8f-<UTC>/`；`sha256sum /usr/bin/droidloom* > /root/droidloom-backup-e8f-<UTC>/SHA256SUMS.before`；核对在役 sha 与 `device/out/droidloom-74/runtime-bins/SHA256SUMS` 一致；记录回滚路径；
3. 记录 `/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so` sha256（应为 `c4e9e187…d5a944`；本变量**不应**改变）。

### 3.3 单变量部署（只换同源 pair 两件）

停 `droidloom.service`（桌面属主 user unit）+ `systemctl stop droidloomd.service`；安装 e8f pair；`sha256sum` 读回逐字节等于物料；启 `droidloomd.service` + user `droidloom.service`；等待 `Android is ready` 与 `droidloomctl status` 双绿（PITFALLS #854）；核对真重启（`system_server` etimes 变小 + cell init pid 换新）、`boot_id` 不变、`cell.json` sha 不变。若 cell 不 ready ⇒ 立即按 3.5 回滚，不跑三判据。

**行为读回（cell shell / adb；只读）**：
- `stat -c '%x|%y|%n' /sys/fs/selinux/load /sys/fs/selinux/enforce` → 两件 `1970-01-01 00:00:00.000000000 +0000`（atime=mtime=epoch 0，nsec 0）；`ls -l` = 普通文件 `root root 0444`；
- `stat /sys/fs/selinux` rc=0 目录；`grep " /sys " /proc/self/mounts` 仍显示 `/sys` 为 `ro,nosuid,nodev,noexec`；
- `wc -l /proc/self/mounts` 与 `grep -c droidloom /proc/self/mounts` 与基线（340 行）**相等**（本补丁不新增 mount 行）；
- `ls -l /selinux_version` → 仍 ENOENT（与 ZUXOS 镜像层基线一致）；
- `getenforce` 仍 `Disabled`；interposer so sha256 不变（未改 API 返回值）。

### 3.4 三判据（fg = E8-F 臂；一次 Limbus 1.122.0 基线 launch）

- **fg 三判据**：`.hkr Root_Detection=0`（且 `ErrCode` 非 20059、msg 非 `-1 / 0`）∧ logcat `Kill Process` 行 = 0（尤其 `Kill Process [20059]` = 0）∧ app 存活 >60 s（`alive_at_end=1`）。`.sealing_reports` 只读、前后 sha 集合对账；`boot_id` 对比。
- **判读**：三判据全绿 ⇒ SELinux 文件外观（`/sys/fs/selinux/{load,enforce}` stat 成功 + epoch-0 时间戳）参与 20059 的**候选**；仍红 ⇒ 看 logcat/.so.hkr 是否仍 `-1 / 0`（时间戳/stat 没生效）或变成其它 `w23`（如 `-2`、`1/2/3`，对应 enforce 未生效或时间戳不符）或其它 ErrCode（说明另有前置门/信号，回静态 E11-628）。
- **可选判据细化**：在同一窗口用 ftrace（复用 12-30 `syscalls` 7 对事件）复核 Thread-3 的 `newfstatat("/sys/fs/selinux/load")` 由 -2 变 0（并出现 `/sys/fs/selinux/enforce` 的 stat）；确认判定窗口其余读集不变（单变量）。
- **bg（阴性对照）**：按 3.5 回滚旧 pair 重启后复跑 Limbus，应仍 `Root_Detection=1/20059` + logcat `Kill Process [20059]` = 1 + 存活 <60 s（判据有牙、窗口未污染）。
- **混淆对照（若 fg 阳性，需另批）**：只建 `/sys/fs/selinux` 空目录（无节点）或普通时间戳节点，区分「目录存在」vs「stat 成功」vs「epoch 时间戳」。

### 3.5 回滚（无需 EDL/fastboot）

1. 停 user `droidloom.service` + `droidloomd.service`；
2. 从 `/root/droidloom-backup-e8f-<UTC>/` 全量恢复 `/usr/bin/droidloom*`，逐件 `sha256sum` 对比 `SHA256SUMS.before`，确认非 0 字节；
3. 启 `droidloomd.service` + user `droidloom.service`，复核 `Android is ready` + `droidloomctl status` 双绿 + 真重启 + `boot_id` 不变 + `cell.json` sha 不变；
4. 读回 cell 内 `/sys/fs/selinux/load`、`/sys/fs/selinux/enforce` 再次 ENOENT（回滚彻底）；
5. 复跑基线 Limbus 取 bg 三判据；清 `/tmp`、屏态 teardown、证据回拷 `integrity/evidence/`。

## 4. 风险表（严重度 × 概率；缓解与读回）

| # | 风险 | 严重度 | 概率 | 缓解 / 读回 |
|---|---|---|---|---|
| R1 | 新建 `/sys/fs/selinux` 目录被未被 interposer 覆盖的 libselinux 路径看到，导致 init/services 行为改变或报错 | 中-高 | 中 | interposer 对 `is_selinux_enabled`/`security_getenforce` 仍返回 0；窗口读 journal/logcat 有无 selinux 相关新错误；cell 不 ready ⇒ 回滚 |
| R2 | `/selinux_version` 保持 ENOENT（不创建）：ZUXOS 镜像层无此文件，但若 AppSealing 把「缺失」当 rooted 则是本臂盲区 | 低（归因） | 低 | 静态未定位 `/selinux_version` 代码点；若 fg 阴性且要排此假设，另批单变量 `E8-Fv`（只建 `/selinux_version`），不混入本臂；先在 ZUXOS 只读 stat 一次再定 |
| R3 | 占位 `load`/`enforce` 是空普通文件：静态只证 `stat` 及其时间戳判据；若 AppSealing 还读内容（`enforce` 期望 `0`/`1`）或写，则与真 selinuxfs 不同 | 低-中 | 低 | 12-30 ftrace 只见 `newfstatat("/sys/fs/selinux/load")`（失败分支，无 enforce 访问）；若 fg 仍红/新 w23，按 ftrace 补证据再评估内容 |
| R4 | epoch-0 时间戳设置失败或 tmpfs 不支持（`File::set_times` 报错）⇒ cell 起不来 | 中 | 极低 | 单测已证宿主 tmpfs（/tmp）`accessed()==modified()==UNIX_EPOCH`；placeholder 创建失败 fail-loud；cell 不 ready ⇒ 回滚 |
| R5 | 新建 `load` 已存在会 fail-loud（`InvalidInput`）导致 cell 起不来 | 中 | 极低 | 12-30 ftrace 已证该路径 ENOENT；fail-loud 优于静默覆盖；cell 不 ready ⇒ 回滚 |
| R6 | 20059 另有前置门（`+628` 配置字节 / `ALL_DEVICE` 表 / state 字节）：干净出口不改变 `+628≠0` 时仍报 20059 | 高（归因） | 未证实 | fg 仍红且 w23 走干净出口时，回静态解 `+628` 写入点与 `ALL_DEVICE` 表语义（E11-628）；不要误判「SELinux 面阴性」 |
| R7 | 本轮未构建 aarch64 可部署件、未跑 QEMU 对照（AGENTS.md「上机先过 QEMU」需在上机前补或由批准窗裁定） | 中（流程） | 已知 | 构建前先备好 arm64 sysroot；QEMU 对照可在宿主树只读读回验证文件出现/模式/时间戳 |

## 5. 未完成 / 未上机项

- **未上机 / 未部署 / 需批准**：E8-F 全部设备实验（构建/部署/行为读回/fg 三判据/bg 阴性对照/回滚演练）。
- **未构建** aarch64 `droidloom-supervisor`/`droidloomd` 可部署件（宿主当前无 `device/out/sysroot-trixie-arm64`；本任务只做 host-only 备料）。
- **未证实**：ZUXOS 对 `/sys/fs/selinux/{load,enforce}` 的 `stat` 时间戳（P0-1，只读）；ZUXOS `/selinux_version` 运行态（镜像层无）；AppSealing 对 `/sys/fs/selinux` 节点是否读内容/写；`+628` 配置字节与 `ALL_DEVICE` 门语义；`/sys/fs/selinux` 目录本身对 cell 服务的影响。
- 20059 根因：静态+运行期正文已钉到 **`stat("/sys/fs/selinux/load")` ENOENT 单点**（**未上机证实**）；完整因果仍 **未解**（`+628` 门/ZUXOS 为何干净）；本轮零常驻改动、零 commit/push。

**宿主侧 aarch64 构建记录（2026-12-30）**：产物已落新目录 `device/out/droidloom-74-e8f/runtime-bins/`（`droidloom-supervisor` + `droidloomd` 同源 pair + `SHA256SUMS` + `BUILD-INFO.txt`）；构建/验证/坑与偏差详见同目录 `BUILD.md`。**未上机 / 未部署**。
