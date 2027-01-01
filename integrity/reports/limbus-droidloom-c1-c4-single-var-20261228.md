# Linux 槽 droidloom cell：C1–C4 现态复核 + C3 cell-config 单变量尝试（2026-12-28）

- 任务：taskboard `t-20261228-56f6c3`
- 来源：`integrity/reports/limbus-risk-control-zuxos-20261225.md` §4/§5；`integrity/reports/limbus-droidloom-surface-probe-20261227.md` §0/§3
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who`: 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，boot_id `d7658960-…`，host `uptime -s` 2026-12-27 14:19:28）
- cell：`droidloomctl status` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；adb `10.177.0.2:5555` uid=2000(shell)；droidloom release 67；`/etc/droidloom/cell.json` 8239 B sha256 `b5b32135…dddc147`
- 边界：**未写分区/GPT/boot/固件；未 ptrace/Frida/LD_PRELOAD；未写/删 `.sealing_reports`；未装/删 Android 包；设备写入仅 `/etc/droidloom/cell.json`（改前备份、改后逐字节回滚）+ `/product/etc/build.prop` 只读覆盖源（放 `/root/limbus-c3-20261228/`，已删）+ 平板 `/tmp` 脚本（已删）；全部设备访问经 `device-ctl ssh/put/get`（内部 `lib-device-lock.sh` 持锁）；零外发、未 commit/push**。
- 证据根：`integrity/evidence/droidloom-c14-20261228/`（`survey-20261228.txt`、`cell.json.before`、`cell-{product,system,vendor,system_ext}-build.prop`、`cell-raw-product-build.prop`、`c3-product-build.prop`、`readback-apply.txt`、`readback-rollback.txt`、`limbus-c3-{apply,rollback}.sh`、`restore/screen-teardown-droidloom-c14.txt`）

## 0. 结论（数字先行）

1. **cell 现态只读复核**：包总数 135，**Limbus 未装**（`pm list packages | grep -i limbus` → `limbus_pkg=ABSENT`；host `/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany` 不存在）；cell `/data/local/tmp` 仅有 2026-12-20 遗留的两个 sha 文件（本轮未新增）；cell `/data` 可用 151G（`/dev/sda17` 189G/28G used），host `/` 可用 152G、tmpfs `/tmp` 6.9G 可用、内存 9380 MiB 可用；host 数据目录 697M。
2. **APK 来源（host，只读）**：`device/out/limbus-from-vivo-20261225/apk/` 三件 = `base.apk` 34,559,864 B sha256 `27ebaf49…39df`、`split_config.arm64_v8a.apk` 70,592,496 B sha256 `a37db600…4c18`、`split_UnityDataAssetPack.apk` 1,450,719,451 B sha256 `36bb68e0…114c`；`copy-res.log` 显示 vivo 上 `/data/media/0/Android/data/com.ProjectMoon.LimbusCompany` 为 **19G**，**未复制**到 host/cell（只有 3 个 APK，合计 ~1.55G）。
3. **C1–C4 现读数**：
   - **C1 SELinux**：cell `getenforce=Disabled`、`/sys/fs/selinux` 不存在；host 内核 `CONFIG_SECURITY=y`、`CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,ipe,bpf"`、`CONFIG_SECURITY_SELINUX` 不在配置中；`/sys/kernel/security/lsm=capability`。
   - **C2 seccomp**：cell shell `Seccomp=2` / `Seccomp_filters=1`（`TracerPid=0`）；host shell `Seccomp=0`；cell `/init`（host pid 4057）`Seccomp=2`/`1` —— filter 由 cell 的 Android init 继承。
   - **C3 品牌 props**：11 项全为 `droidloom_elden` 组（`ro.product.name=droidloom_elden`、`ro.build.flavor=droidloom_elden-user`、`ro.build.fingerprint=Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`、`ro.product.device=elden`、`ro.build.product=elden` 等）；**raw 镜像 build.prop 是 cuttlefish 名**（raw `/product/etc/build.prop` `ro.build.flavor=aosp_cf_arm64_only_phone-userdebug`、`ro.product.product.name=aosp_cf_arm64_only_phone`），现读数由 supervisor 启动期按 host 身份（device-tree model=`Lenovo Legion Y700 Gen4`、compatible=`lenovo,elden`、hostname=`elden`）生成覆盖。
   - **C4 mounts**：cell `/proc/self/mounts` 332 行；可见宿主块设备来源 `/dev/sda17`（`/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`、`/system/bin/init`、`/storage/emulated/0/Android/obb`）与 `/dev/loop0`（`/apex`、`/bootstrap-apex`、`/vendor_dlkm`）等；命名空间由 `unshare --mount --pid --mount-proc --ipc --uts --fork --kill-child=KILL --propagation=private … droidloom-supervisor development-enter --spec /etc/droidloom/cell.json` 创建。
4. **唯一做了的单变量尝试（C3 cell 配置层，可逆）= 结果阴性（机制层）**：
   - 改前备份 `cell.json`（sha256 `b5b32135…dddc147`），加 1 条 `android_file_overrides`：`/root/limbus-c3-20261228/product-build.prop -> /product/etc/build.prop`，源文件=现可见 `/product/etc/build.prop` 仅把品牌串 `droidloom_elden` 换成 `TB322FC`（6 行：product 指纹/display.id/flavor/description/`ro.product.name`/`ro.product.product.name`；sha256 `4686e23e…6e8`）。
   - 重启 cell 成功（新 cell init pid `1963981`，`adb sys.boot_completed=1`，`droidloomctl status` ready）；`/proc/self/mounts` 332→**333**（覆盖 bind 已挂上），但 11 个属性读数**全部未变**（仍 `droidloom_elden` / `droidloom_elden-user` / `Lenovo/droidloom_elden/...`）——supervisor 生成的 `/product/etc/build.prop` 覆盖栈在其上（`android-properties/14.prop → adb/build.prop → android-product.prop`，后者最顶），用户 `android_file_overrides` 被后挂的 `android-product.prop` 遮蔽。
   - 回滚：`cell.json` 从备份恢复后 sha256 与改前一致；重启成功（新 cell init pid `1966526`）；属性逐项读回基线（`droidloom_elden` 组、`ro.product.device=elden`、`ro.build.product=elden`）；`/root/limbus-c3-20261228` 与 `/tmp/limbus-c3-*.sh` 已删除并复查不存在；**未装 Limbus → 无 AppSealing 行为读数（未上机）**。
5. **C1/C2/C4 客观不可行（本轮范围内，纯 cell 配置不可达）**：
   - **C1**：需 host 内核含 SELinux + LSM 启用并重建内核/镜像（`CONFIG_SECURITY_SELINUX` 缺失、`CONFIG_LSM` 不含 selinux）⇒ 超出「不重建内核」约束；且历史旧轮 `device/archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md` 已把 SELinux 假说否证（旧 droidloom 宿主内核同样 `is_selinux_enabled` 恒 0 仍 20059 杀）。
   - **C2**：seccomp filter 由 cell 的 Android `/init`（`droidloom-android-init`）继承，无 cell.json 开关 ⇒ 需重建/打补丁 `droidloom-android-init` 二进制并重走 `android_init`；本轮不重建。
   - **C4**：mounts 行数/来源块设备是 supervisor `unshare --mount` + `development.rs` 挂载编排产物，`/proc/self/mounts` 文本本身非配置项；改需 rebuilding/patch supervisor（历史 `droidloom/local-patches/patches/droidloom-r1-mounts-20261130/` 曾以二进制补丁洗 mounts 文本，`device/archive/20261219-reports-old/t57-r1-mounts-20261130.md` 阴性：`grep -c droidloom` 92→31 仍 `Root_Detection=1/20059`）。
6. **历史交叉证据**（只读引用，非本轮重复实测）：`device/archive/topics/INDEX-§0-20261205-轮次下沉.md` 记录旧轮对 `ro.product.name` / `ro.build.fingerprint` brand / `ro.build.flavor` / `ro.product.device` 的单键补丁（release 54 时代）全阴性（仍 `Root_Detection=1/20059`）；`device/archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md` 与 `t57-r1-mounts-20261130.md` 已否证 mounts 文本与 SELinux。⇒ 与本轮 C3 机制阴性一致：**在 cell 配置层没有可改的 C1–C4 杠杆**。

## 1. 可执行实验设计与门槛（给后续批准后的重建/二进制补丁轮）

统一纪律（每项均应遵守）：
- 单变量：一次只动一项；源件/配置先备份（sha256 登记）→ 写后读回 → 回滚并读回原值；cell 重启就绪判据 = **新 cell init pid + adb `sys.boot_completed=1` + `droidloomctl status` ready**（不得只认 status 早绿）。
- 判据三口径（沿用 12-25 §4.3）：`.hkr` `Root_Detection=0` ∧ logcat `Kill Process=0` ∧ 进程存活 >60 s；`.sealing_reports` 只读（永不写删）；阴性对照 = 回滚后复跑仍 20059。
- 前置：cell 内先有 Limbus 1.122.0（本任务 A 结束时**未装**；见任务 `t-20261228-446d55`），且需先取基线（`Root_Detection=1`/`20059`/存活 ~s 级）。

| 项 | 预置实验（需批准的重建/补丁面） | 单变量改动 | 门槛 | 回滚 |
|---|---|---|---|---|
| **C1 SELinux** | 内核重配 `CONFIG_SECURITY_SELINUX=y`、`CONFIG_LSM` 加 `selinux`，重建 boot + 镜像（宿主内核重建，需用户批准，超出本轮） | 仅启用 SELinux 策略面（cell `getenforce=Enforcing`），其余不动 | 启动后 `getenforce=Enforcing` + `/sys/fs/selinux` 在；Limbus 三判据任一仍 20059 ⇒ 判非判据 | 回滚旧 boot/镜像并 `boot_id` 核对 |
| **C2 seccomp** | 重建/补丁 `droidloom-android-init`（去掉对 cell 进程的 seccomp filter），经 `cell.json android_init` 指向新件（需源码/二进制补丁审批） | 仅使 cell shell `/proc/self/status Seccomp` 由 2 变 0（`Seccomp_filters` 0） | host/cell 双侧读回 Seccomp 变化；三判据若仍 20059 ⇒ 判非判据 | `android_init` 指回原件，重启读回 Seccomp=2 |
| **C3 品牌 props** | 修改/补丁 supervisor 的 product 身份生成（release 67 二进制无源码树；或 host hostname，但前缀 `droidloom_` 仍硬编码）或重打镜像；**注意本轮已证 `android_file_overrides` 对 `/product/etc/build.prop` 无效（被 `android-product.prop` 遮蔽）** | 单次只改一个 prop（从 `ro.product.name` 或 `ro.build.fingerprint` 的 brand 段起，参照旧轮单键矩阵）；每次改后读回该 prop 变化 | 读回单 prop 翻转 + 其余不变；三判据 | 逐字节回滚 + 重启读回 11 项 props 基线 |
| **C4 mounts** | 重建/补丁 supervisor `development.rs` 挂载编排（洗 `/proc/self/mounts` 来源串/隐藏 `/dev/sda17`；需源码重建审批） | 仅动 mounts 一项（如去掉可见 `/dev/sda17` 行），其余不变 | 读回 `mounts` 行数/关键行变化；三判据若仍 20059 ⇒ 判非判据（历史 R1 mounts 文本阴性支持） | 恢复原 supervisor 二进制 + cell.json，重启读回 332 行 |

## 2. 未解 / 未证实 / 未上机

- **未解**：droidloom cell `Root_Detection=1/20059` 根因（ZUXOS 带 su/KSU 仍存活 vs droidloom 无 su 仍杀）。
- **未证实**：C1–C4 中任一是否实际参与 AppSealing 判定（本轮 C3 机制层阴性，行为层因未装 Limbus **未上机**；C1/C2/C4 未做单变量）。
- **未上机**：Limbus 1.122.0 在 droidloom cell 的启动/三判据采集（任务 `t-20261228-446d55` 承接）；`19G` 资产目录未复制（仅 3 个 APK 在 host 备料）。
- **未部署**：任何 cell/内核/镜像修改均未保留（已回滚）。
