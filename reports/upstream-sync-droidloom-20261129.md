# droidloom 上游同步盘点 + limbus image 改动清单（2026-11-29，lane I）

> 盘点面：上游现查（0.1.0-52 → main/54）、本地 4 条补丁承接实测、AppSealing（limbus）prop 改造清单。
> 只读 + 浅克隆 `build/sync-droidloom-20261129`（→ `elden-cache/build/`，main = `bb527c6f`）；不改设备、不重编。
> 子产物：`build/sync-droidloom-20261129/PATCH-CHECK.md`（补丁 dry-run 全记录）、`build/sync-droidloom-20261129/LIMBUS-SRC-NOTES.md`（源码盘点全记录）。两条均已由 lane-lead 独立复跑关键判据。

## 0. 结论（一句话）

上游已到 **release 54**（main `bb527c6f`，2026-11-29T01:29Z），52→54 共 26 commit，**AOSP 基线（source-lock.json，build 15885347 / android-17.0.0_r1）零变化**；本地 4 条补丁在 54 上**全部可承接、零丢弃**（0001/0004 直接 apply，0002/0002b 依赖 0001 后 apply，二选一），`#74/#75` 未合（仍 open）；limbus 的 `aosp_cf_*` prop 改造**不需要重编 image**——droidloomd 在每次 cell 启动时 bind-mount 覆盖 `product/etc/build.prop`（`development.rs::bind_product_properties` 链）+ 伪造 `/proc/cmdline`（`bind_boot_parameters`），在这两处 Rust 改动即可改掉全部命中键，且源码**无任何按 `aosp_cf` 分支的运行时逻辑**。

## 1. 上游现查

### 1.1 版本面

- **GitHub Releases 只有 1 个**：`packages`（"Droidloom pacman packages"，2026-09-11 起，`gh release list` 实测）——发布走 pacman 仓库 + 该 Release 挂资产，版本号在 `packaging/arch/version.json`（main 现值 `{"version":"0.1.0","release":54}`）。
- **tag 只有 `packages`**（`gh api .../tags` 实测）；版本锚点 = "Package release N" commit。
- **main 最新**：`bb527c6f` "Package release 54"，2026-11-29T01:29:58Z（repo pushed_at 2026-11-29T01:30Z）。
- **0.1.0-52 锚点**：源树基 `b30e8d87`（"The keyboard opens after an app restarts its text field"，2026-11-27T11:25Z，即 T38/#65 修复本体），打包点 `e6f18c47` "Package release 52"（11:44Z）。

### 1.2 52 之后的 commit（`b30e8d87..main`，26 条）按与我方相关性归类

| 类 | commit | 说明 |
|---|---|---|
| **GPU（相关：设备 gpu-server=52 重编件）** | `6ab1b9c` GPU server: enumerate each instance's own physical devices | vkEnumeratePhysicalDevices 按 instance 枚举；升 54 会一起带上 |
| **输入法 / text-input（重点核）** | **52 之后 `text_input.rs` 零改动**（blob `5b807858` 两点相同，`git log b30e8d87..main -- .../text_input.rs` = 空）；`#65`（showSoftInput 恒 false）2026-11-28 关闭 | 我方 4 条补丁不受影响 |
| **image 版本** | `05209b1` Package release 53、`bb527c6` Package release 54；`7866eeb` Releases publish droidloom-gapps、`98b8ed3` install.sh --gapps、`3277de4` gapps 读 Build Tools 37 apksigner、`8cbd552` ARM64 sysroot=pacman root | G2 若上 GMS：上游已直接发 gapps 包 |
| **AOSP 基线** | `git diff --stat b30e8d87 main -- android/manifest/source-lock*.json Cargo.lock` = **空**；仅 `packaging/arch/version.json` 变 | `droidloom-base`（system/system_ext/product）不变 → 升级大概率复用已发布 base，下载量 ~850 MiB 以下 |
| 媒体/通知 | `d3b9ccf` Android media sessions → MPRIS（#72）、`d0dae4b` media notifications 留 Android、`771d8ba` 通知图标降采样、`1d1c845`+`8be9a75` MediaProbe 加了又撤 | 桌面媒体控制面 |
| 输入（非文本） | `518100f`+`dae0d82` 游戏手柄 passthrough（#60） | 同为输入面，与 0004 的 key 路由不冲突（改 window-policy/ffi，不触 wayland key 路由） |
| 相机 | `9403fd1` 照片到达应用、`1552d3b` 录像、`ee1a9a8` 失败原因上报 | 相机线前进 |
| 图形/合成 | `1252937` Mesa buffer ages、`be7d9f9` direct layer damage 直报 | 对 144 Hz 直渲染面相关 |
| SystemUI/杂项 | `132e8c2` SystemUI 见到所有包、`b020a12` SystemUI 按授予 start mode 开应用、`65fe20d` Play services 位置、`8055f7d`+`a36ecfc` ClearKey 流播放 | G2 相关面 |

### 1.3 issue/PR 状态（实测 `gh api`）

- `#74`（key 丢/路由跟 wl_keyboard focus）与 `#75`（key 注入裸 evdev 码）：**仍 open**，timeline 零 cross-reference/commit 引用 → **未合**。
- `#65`：2026-11-28T17:02Z 关闭（修复 = `b30e8d87`，已在我方 52 基里）。
- `#763`：**denialwm/droidloom 无此号**（该仓 issue 最大 ~75；denialwm/teto、phonewave、linux-perpetua、denial 也 404）。背景口径「上游已修 #763」**在本仓无法证实**——52 里对应的修复实体是 `b30e8d87`（#65 同主题），#763 应属其它 tracker（疑 phosh/phoc 系），待父代理校对原始出处。

## 2. 差异与补丁承接（实测，详见 PATCH-CHECK.md）

方法：浅克隆（depth 60，含 `b30e8d87` 与 main）+ `git apply --check`；3way 因缺基线 blob 退化为 plain，不构成独立证据（已注明）。

| 补丁 | 对 main（54） | 对 52 基（b30e8d87） | 三值结论 |
|---|---|---|---|
| `0001-t38-text-input-keep-enabled` | **通过** | **通过** | ① 命中可直接 apply（上游无等价：main `text_input.rs:243` 仍 `Some(editor.task) == focused_task`，无 `held` 字段） |
| `0002-enable-text-input-without-keyboard-focus` | **失败**（hunk `@@ -242,10`），依赖 0001 后通过 | 同 | ② 非内容冲突，是**依赖 0001**（0001 在 update() 前部插入 3 行使上下文偏移） |
| `0002b-enable-without-keyboard-focus-for-52` | **失败**（`@@ -245,7`），依赖 0001 后通过 | 同 | ② 同上；与 0002 **同一语义的两个版本，二选一** |
| `0004-key-route-via-text-input-surface` | **通过** | **通过** | ① 命中可直接 apply（上游无 `key_target`） |

- **链验证**（lane-lead 独立复跑）：`0001+0002b+0004` 在 main 上 `git apply` 全链成功（2 files, +78/−5）；在 b30e8d87 上 0001/0004 standalone 通过、0002b 依赖 0001。
- **52 之后上游没有提交覆盖/等价这 4 条补丁语义**（`b30e8d87..main` 触 `droidloom-wayland/` 仅 3 commit：MPRIS、手柄、layer damage——均不触 text_input.rs / main.rs key 路由）。
- **#74/#75 未合**（见 §1.3）——即 0002b/0004 仍是本机私补。

### 升到 54 所需动作

1. **补丁**：零丢弃、零 rebase。按在役链 `0001 → 0002b → 0004` 直接 apply 到 54 源树即可（实测全链干净）。
2. **重编**：`droidloom-wayland`（52→54 该 crate 有上游改动）与 `droidloomd`（supervisor，54 无 supervisor 改动则可原样沿用）走 `scripts/build-droidloom-userland-crates.sh`；audio/devices/gpu-server 重编件建议随 54 源树重出（54 有 `6ab1b9c` GPU server 改动）。
3. **image 侧**：AOSP 基线不变 → `droidloom-base` 预计复用已发布版；装 `droidloom-runtime`+`droidloom-image` 新包后 **`droidloomctl update` 一次**（`tools/droidloom-update/README.md:3-5`："builds and installs a complete runtime, restarts Droidloom, and checks Android readiness"），**不需要 cell 重建**（install.rs 保留 cell.json/data_dir，base 分区 reflink 到新 slot；`patches/local/README`（T43 文档）本身不含 image 侧兼容性条款，其部署面 = `/usr/bin/droidloom-wayland` 单文件替换，升级后需按同文档重打 4 补丁重编部署）。
4. **注意**：升 54 会带入 MPRIS/手柄/相机/GPU-server 等新行为，建议升级轮只验「IME 回归 + droidloomctl status」，不与 limbus prop 实验混轮。

## 3. limbus（AppSealing 2.35.1.0）image 改动清单 —— 重点

### 3a. `source-lock.json` 的消费方式 + prop 机制

- `android/manifest/source-lock.json:14,21-22` 锁定 `aosp_cf_arm64_only_phone-userdebug` / ci.android.com build 15885347 的 img zip（含分区 sha256）。**消费方是构建工具链**：`tools/droidloom-image/src/main.rs:63` `load_source_lock → prepare_base`（下载/校验/解包）→ `tools/droidloom-update/src/assemble.rs`（ARM64 路径 base 的 system/system_ext/product **原样直拷**，不改 prop）→ `droidloom-package` 打包。**运行时无人消费该文件**。
- droidloom **有** prop overlay 机制，且全部在 **runtime（droidloomd/supervisor）**，不在 image 打包：
  - **`product/etc/build.prop` bind-mount 覆盖**：`runtime/droidloom-supervisor/src/development.rs:2319-2340` `bind_product_properties()`——读 product build.prop → 依次过 `tracing::container_properties` → `identity::product_properties`（model=宿主 DT model、brand/manufacturer=DT 首词厂商、`ro.droidloom.device_name`；**只改 model/maker/name，不动 name/device/fingerprint/flavor**，`identity.rs:57-88`）→ `app_properties::product_properties`（type→user、tags→release-keys、debuggable→0、secure→1、fingerprint **只重写 `:` 后变体段**、flavor/description/display.id 的 userdebug→user；`app_properties.rs:41-108`）→ GPU backend 键。合成结果写 `runtime_dir/android-product.prop` 后 bind-mount。注释明说 "Product properties are read last by Android's boot property loader"——故 Java Build / getprop / 直读 build.prop 三者一致。
  - **`/proc/cmdline` 伪造**：`development.rs:2159-2177` `bind_boot_parameters()`——常量串 `androidboot.hardware=droidloom androidboot.serialno=… selinux=permissive debuggable=0 veritymode=enforcing verifiedbootstate=green`，并 bind-mount 空 `/proc/bootconfig`（防宿主覆盖，注释提 KeyMint root of trust）。
  - 分区级规范化：`app_properties.rs::prepare` 对 FILES 列表 17 个 prop 文件做 release_properties 投影（同样只动变体段与 user/tags 键）。
  - 无 `resetprop`/`property_set` 生成逻辑（全树零命中）。

### 3b. 要改的键、现值层、取值建议

| 键 | 现值 | 定义层 | 改法 |
|---|---|---|---|
| `ro.product.name`（及 `ro.product.{system,vendor,product,odm,...}.name`） | `aosp_cf_arm64_only_phone` | pinned Cuttlefish base 分区（system/product build.prop），runtime 不改写 | runtime：在 `bind_product_properties` 链加一层（如 `identity` 同款删行+追加），建议值 `elden`（或真机等价 `TB322FC`） |
| `ro.build.flavor` | `aosp_cf_arm64_only_phone-user`（runtime 已把尾段转 user） | base + runtime 变体改写 | runtime 同上，整行替换为 `<name>-user` |
| `ro.build.fingerprint` | `Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys` | base 主体 + runtime 只重写变体段（identity 段 `aosp_cf_arm64_only_phone/droidloom` 保留） | runtime 整行替换，建议 `Lenovo/elden/TB322FC:17/CP2A.260605.016/15885347:user/release-keys`（保持 date/incremental 与 base 一致，避免与 `ro.build.version.incremental` 矛盾） |
| `ro.product.device` | `droidloom`（设备 getprop 实测段值；`adb.rs:523` 有 `ro.product.device=droidloom` 注入，但 getprop 面的完整来源未完全定位——诚实边界） | adb 注入/base | runtime 同层替换为 `TB322FC`；与 fingerprint device 段取齐 |
| `ro.boot.flash.locked` | **空** | cmdline 未提供 `androidboot.flash.locked`（development.rs:2159 常量串） | **`bind_boot_parameters()` 常量串加 `androidboot.flash.locked=1`**——唯一合理注入点，纯 Rust 改动 |
| `ro.boot.vbmeta.device_state` | **空** | 同上（全树 `vbmeta` 零命中） | 同上加 `androidboot.vbmeta.device_state=locked`（可一并 `androidboot.vbmeta.verity_state=1`/`veritymode=enforcing` 已有） |

> 为什么改 product build.prop 能盖 system 的值：product 分区 prop **最后加载**，Android init 对后到的 ro.* 赋值覆盖先值——droidloom 现有 identity 改写（brand=Lenovo 已在设备生效）就是靠这一机制，是已验证的工作面。

### 3c. 改完会不会被 droidloom 按 `aosp_cf` 分支？

**不会。全树 `aosp_cf` 命中逐条判定**（52 与 main 两点 grep 一致）：

| 命中 | 判定 |
|---|---|
| `android/manifest/source-lock*.json:14,21-22` | 构建锁记录（下载/校验），运行时不消费 |
| `tools/droidloom-package/src/main.rs:439-440` | 构建快照复制 `aosp_cf_*.zip` 下载件的**文件名匹配**，非运行时 |
| `runtime/droidloom-supervisor/src/identity.rs:159,163` | **单测样例**；且断言证实 identity 改写后 `ro.product.product.name=aosp_cf` **原样保留**——上游本就预期该值留存，无分支 |
| 文档/contracts 测试 | 无控制流 |

`cuttlefish/goldfish/ranchu`：运行时代码零命中（仅 `droidloom-image/lib.rs:515` 的 excluded_inputs 清单 `cuttlefish_example_custom`，构建期）。**结论：改这些 prop 不触发任何 droidloom 行为分支；风险只在 AppSealing 是否还查别的（见 3d 风险）。**

### 3d. 重编 image 步骤概略（路线 A，仅作对照；推荐走 3b 的 runtime 路线 = 零 image 重编）

若坚持改 image 字节（对「直读分区」类检测更稳）：
1. 本机**不需要完整 AOSP checkout**：改 base 分区 prop 只需 erofs 工具链（`dump.erofs`/`mkfs.erofs`，源码 `image_policy.rs:216,311`、`native_bridge.rs:456` 有现成调用范式）；改 vendor prop 才走 `droidloom-update android-build`（thin product，`android/device/droidloom_arm64/droidloom_arm64.mk`，sparse 依赖 = `manifest/m2-sparse-source-lock.json`）。
2. 全量四步（`tools/droidloom-update/README.md:52-62`）：`android-build --product droidloom_arm64` → `host-build --sysroot <arm64 rootfs>` → `candidate-stage --base <pinned>/images` → `droidloom-package candidate`；一条命令版 = `cargo run --locked -j 1 -p droidloom-package -- build`（rootless 容器内 makepkg，无 sudo）。
3. **本机成本估算**：仓库不含 AOSP checkout；sparse vendor 构建需物化 pinned AOSP 源（m2 锁清单）+ sysroot，参考上游 runner 缓存 `cache/arch/` 含 "AOSP sources and incremental compiler output"——磁盘按 **≥60 GB** 预算，首次全量（含 Android 组件编译）按小时级（上游 Actions 单 job 无实测数，本机未跑过，写估算）。
4. **image 层方案的坑（比 runtime 路线贵的点）**：candidate-stage 校验 pinned base 分区 hash（`packaging/arch/README.md`："candidate-stage verifies pinned base-image hashes"）——**重打 base 分区会改 hash，需走换 base/改锁流程**；`droidloom-image::verify_build_properties`（lib.rs:474-492）只核 6 个 build 键（id/incremental/release/patch/abi/sdk），改 product 身份键不破它。
5. **风险与回滚**：装新包走 pacman（旧包留在缓存）+ `droidloomctl update`（cell 数据保留）；回滚 = `pacman -U` 旧版 droidloom-base/image/runtime 包再 update。最大风险 = base hash 流程走错导致 candidate-stage 拒装（可恢复，不影响现役 cell）。

### 3e. 「只改 prop 不重编」可行性判断

**可行，且不需要 root**——但不是改设备上的 build.prop 文件（只读、每次启动被 bind-mount 盖回），而是**改 droidloomd（supervisor）本体**：

- 覆盖机制是 droidloomd 以宿主用户在 cell 启动时 bind-mount 的（`android-product.prop` → `product/etc/build.prop`、伪造 cmdline → `/proc/cmdline`），改的是**投影源码**，不是设备文件系统。
- 动作面：`runtime/droidloom-supervisor/src/development.rs` 两处（`bind_boot_parameters` 常量串加 2 个 `androidboot.*` 键；`bind_product_properties` 链加一层 name/flavor/fingerprint/device 改写）→ `scripts/build-droidloom-userland-crates.sh droidloomd`（既有交叉编流程，18 s 级）→ 按 T43 文档同款 `install` + `systemctl --user restart droidloom.service` → **重启 cell**（投影发生在 cell 启动）。
- user build 的 `ro.*` 运行期只读不构成障碍：init 加载 prop **前**文件内容已被换掉，property area 首次成型就是新值。
- 兜底证据：这套机制就是现网 `ro.build.type=user`/`release-keys`/`Lenovo` 的来源（userdebug base 被投影成 user），已在役验证。
- **残余风险**：① AppSealing native 层还查 `/proc/self/maps`/ptrace/binder 代理特征，prop 全改真机值**不保证**过（§2.1 三条检测面）；② KeyMint 非secure（上游 #64）——硬件 attestation 类检查仍会挂；③ `ro.product.device` getprop 面的完整来源未定位，可能需补一处注入点；④ 改 fingerprint identity 段后与 base 分区直读值不一致——若 SDK 直读分区文件（绕过 getprop）需走 3d 路线。
- **建议顺序**：本路线（一次 droidloomd 改动 + 重启 cell）→ 对照实验判 `aosp_cf` 是否命中 → 命中面清了再决定要不要 3d 的 image 层固化，并按 TASKS/README §7 口径给上游提 prop 伪装扩展的 issue/PR。

## 4. 验证记录（lane-lead 独立复跑）

- 补丁：`git apply --check` 4×2 点 + 全链 `0001+0002b+0004` apply（main 与 b30e8d87）——结果与 PATCH-CHECK.md 一致（0001/0004 OK；0002/0002b 依赖 0001；全链 +78/−5）。
- `git diff --stat b30e8d87 main -- android/manifest/source-lock*.json Cargo.lock` = 空；`git show main:packaging/arch/version.json` = release 54。
- 源码判据：`identity.rs:9-100`（只改 model/maker/name）、`app_properties.rs:41-108`（变体段改写）、`development.rs:2159-2177`（cmdline 常量串）、`development.rs:2319-2340`（bind_product_properties 链）均 lane-lead 亲读；`aosp_cf` 全树 grep 两点一致。
- #74/#75：`gh api issues/74|75` = open；timeline 零引用。

## 5. 未闭环 / 诚实边界

1. **#763 出处未定**：denialwm 全组织查无此号；疑属其它 tracker（phosh/phoc 系），需父代理给原始链接校对。
2. `ro.product.device=droidloom` 在 getprop 面的完整定义点未定位（`adb.rs:523` 只证 adb 注入面）。
3. AppSealing 命中面仍是**假设**（`Emulator_ProductName` 字符串级旁证），本清单只给改动通路；判真伪需 3e 的对照实验（未执行，按边界禁改设备）。
4. image 全量构建的时间/磁盘为估算（上游无公开计时数据，本机未跑过）。
5. 升 54 的实际升级/部署动作未执行（边界禁改设备/禁重编），本报告只给动作清单。
