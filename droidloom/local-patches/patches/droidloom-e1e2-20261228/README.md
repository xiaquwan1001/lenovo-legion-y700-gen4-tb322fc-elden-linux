# droidloom-e1e2-20261228 — Limbus 20059 主机侧备料：E1 `/sys/module` 暴露 + E2 宿主环境泄漏清理

**状态**：**未上机 / 未部署 / 需批准**（host-only 备料；零设备动作、零外发、零 git push）。
**性质**：单变量实验备料（**非 keep 补丁**）；若实验阴性，不进入下一代重打列表。

**源树**：droidloom **v0.1.0-74**（release 源包 `droidloom-source-0.1.0-74.tar.gz` sha256 `012e348f…e50e701`；
树 = `/tmp/droidloom-74-build` = release 74 + local `droidloom-67/{0002,0003}`，后者只改 `graphics/droidloom-wayland`）。
两件补丁都只改 `runtime/droidloom-supervisor/src/development.rs`；对 pristine v0.1.0-74 与 74+0002/0003
两种树 `git apply --check` 均 **rc=0**（也可两件同时 apply）。

| 补丁 | 实验 | 改法（最小单变量） | 源码定位（74 纯净行号） |
|---|---|---|---|
| `0001-e1-expose-sys-module.patch` | **E1** `/sys/module` 只读可见性 | 在 `mount_proc_and_sys` 合成 `/sys` tmpfs 组装末尾追加 `expose_module_sysfs(&sys)?`：创建 `/sys/module` 目录并把宿主 `/sys/module` 以 `bind,ro,nosuid,nodev,noexec` 绑定进去；不动 `/sys` 其它投影；最后原有 `remount(&sys,"ro,nosuid,nodev,noexec")` 不变 | `development.rs:1407`（`mount_proc_and_sys` 定义）、`1432-1434`（`/sys` tmpfs）、`1448-1452`（block/power/cpu/render 投影调用）、`1454`（`/sys` 重挂 ro）、新增函数位于 `1779+`；宿主 `/sys/module/loop/parameters/max_part` 原先就在 `1874-1877` 被读取（⇒ cell 能启动则宿主 `/sys/module` 必在） |
| `0002-e2-clean-cell-environment.patch` | **E2** app environ 干净化（宿主泄漏变量） | 抽出 `configure_cell_init_environment(&mut Command, GraphicsBackend)`；`exec /init second_stage` 前 `env_clear()` 后仅保留显式契约 8 项（`DROIDLOOM_CELL=1`、`PATH`、`ANDROID_ROOT/DATA/STORAGE`、`ASEC_MOUNTPOINT`、`LOOP_MOUNTPOINT`、`LD_PRELOAD=ANDROID_SELINUX_COMPAT_PRELOAD`）与图形后端分支；删掉原 3 个 `env_remove`（被 `env_clear` 覆盖）；新增宿主单测 `cell_init_environment_does_not_inherit_host_environment` | 原注入链：`development.rs:924-957`（`Command::new("/init")`、`env_remove`、`.env(DROIDLOOM_CELL_MARKER_ENV,"1")` @948、`PATH` @949、`LD_PRELOAD` @955、`CommandExt::exec` @944）；`ANDROID_SELINUX_COMPAT_PRELOAD` 常量 @51-52；selinux compat bind over hwasan 路径 @816-826 |

**E2 为何只清宿主泄漏、不动 `DROIDLOOM_CELL`/`LD_PRELOAD`（详见报告 §3）**：
- `DROIDLOOM_CELL` 同时由 image 74 的 `init.rc` override（`usr/lib/droidloom/runtime/compat/init-classpath-first-pixels.rc:26`
  `export DROIDLOOM_CELL 1`，经 `cell.json` 覆盖到 `/system/etc/init/hw/init.rc`）发给所有 Android 服务；
  supervisor `env_remove` 摘不掉 app 的该变量；而直接从 init.rc 删掉它会打断 11 个消费点
  （init-compat 2 处 + binder-compat 4 文件 + netd/netbpfload/libmeminfo/keymint；含 app 进程内 `libbinder`），
  高概率 cell 不 ready。要“app-only 摘除”须改 zygote/framework/image（超 supervisor 边界，另行批准）。
- `LD_PRELOAD` 是 `libdroidloom_selinux_compat.so` 的全局 interposer 入口（`selinux_*`/`getpidcon`/`is_selinux_enabled` 等）；
  摘掉会让 init/services/app 回落到宿主无 SELinux 的真实 libselinux 路径，高概率 cell 不 ready。
  app-only 摘除同样需要 zygote/framework/image 改动。
- 因此本批落地的最小安全单变量 = **只清 19 个宿主 systemd/locale 泄漏变量**（40 项 → 预期 21 项）；其余 21 项原样保留。

**构建（宿主，交叉 aarch64；同 74 预演工具链）**：
```sh
# 树：/tmp/droidloom-74-build（release 74 + 0002/0003）；worktree 不写入仓库
export RUSTUP_TOOLCHAIN=1.93.0
export ELDEN_AARCH64_SYSROOT="$REPO/device/out/sysroot-trixie-arm64"
export PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_SYSROOT_DIR="$ELDEN_AARCH64_SYSROOT"
export PKG_CONFIG_LIBDIR="$ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$ELDEN_AARCH64_SYSROOT/usr/share/pkgconfig"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$REPO/kernel/cache/build/tools/aarch64-cc-sysroot.sh"
export CC_aarch64_unknown_linux_gnu="$CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER"
export RUSTFLAGS="-L $ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu"
export CARGO_TARGET_DIR=/tmp/droidloom-74-target-193
cd /tmp/droidloom-74-build
git apply "$PATCHES/0001-e1-expose-sys-module.patch"   # E1 臂（单变量）
cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor
git apply -R "$PATCHES/0001-e1-expose-sys-module.patch"
git apply "$PATCHES/0002-e2-clean-cell-environment.patch"  # E2 臂（单变量）
cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor
```

**产物**（不覆盖既有 74 产物）：`device/out/droidloom-74-e1e2/{e1,e2,baseline}/{droidloom-supervisor,droidloomd}`
+ `SHA256SUMS` + `ARCH.txt`。全部 `ELF64 aarch64 PIE`、`NEEDED=libgcc_s.so.1 libc.so.6`、max **GLIBC_2.39 ≤ 设备 2.41**。
每臂部署同源配对 **`/usr/bin/droidloom-supervisor` + `/usr/bin/droidloomd`**（同 crate 两件同批换，按 `PITFALLS #630`）；
`droidloom-wayland` 不动（仍为 `device/out/droidloom-74` sha `0227461c…`）。E1/E2 代码只在 `droidloom-supervisor development-enter`
子进程执行；`droidloomd` 行为不变，其 sha 变化只来自 crate metadata/符号哈希。

**静态自检**：`sh droidloom/scripts/droidloom-e1e2-static-check.sh` → **32 项 PASS**（`RESULT PASS`）。
**报告**：`integrity/reports/limbus-droidloom-e1-e2-host-prep-20261228.md`；证据 `integrity/evidence/droidloom-e1e2-20261228/`。
