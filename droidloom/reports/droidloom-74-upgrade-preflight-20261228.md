# droidloom 67 → 74 升级预演与风险/回滚方案（决策备料）— 2026-12-28

> 任务单 = `t-20261228-137a88`（`[droidloom][host] 深究：67→74 升级预演与风险/回滚方案`）；服务对象 = 决策单 `t-20261228-11afa9`。
> 来源基线 = `droidloom/reports/droidloom-upstream-follow-20261228.md`（t-21374d）与 `droidloom/local-patches/reports/droidloom-67-land-r128-20261217.md`（设备在役 67）。
> **边界（全部遵守）**：零设备动作（未 ssh/adb/fastboot/qdl）、零外发（未 push / 未 MR / 未 comment / 未邮件）、零 git commit/push、未改他人产物与历史证据、未改 `TASKS/INDEX/PITFALLS/versions/AGENTS.md`。
> 可只读网络（`https_proxy` 既有 env；`GH_TOKEN` 从 `~/.config/pi-auto/tokens.env` 现读，只报 `len=40`，未打印/未落盘）。
> 证据分级：**[实测]** = 本机命令原始输出，落在 `droidloom/reports/artifacts/droidloom-74-preflight-20261228/`；隔离副本 = `/tmp/droidloom-74-{dl,build,pristine,target-*}` 与 `out/droidloom-74-preflight/`（`out/` 已 gitignore）；可部署产物 = `device/out/droidloom-74/runtime-bins/`（`device/out/` 已 gitignore）。

## 0 结论（先数字）

| 项 | 本轮读数 [实测] | 判 |
|---|---|---|
| 上游 `v0.1.0-74` | tag（lightweight）→ commit **`268b2283bc575a732fab3a76ed8c04ce3167b0fd`**；release published **2026-12-25T19:17:08Z**，`target_commitish` = 同 commit | 与 t-21374d 一致 |
| 资产 SHA 复核 | aarch64 4 件（source / runtime / image / gui）本地 `sha256sum` 与 GitHub asset digest **逐项相等**；source 包解出树 == `git archive v0.1.0-74`（`diff -rq` 空）；67 的 runtime/image sha 与 r128 报告相等 | 可复现 |
| 距离 | **61 commits / 184 files / +33 547 −1 431** | 与 t-21374d 一致 |
| keep 面 4 判据 @74 | `held`=0、`key_target`=0、`packaging/` 无 debian、image `depend = droidloom-base=0.1.0-49` | **4/4 成立** |
| 0002/0003 对 74 | `git apply --check` **rc=0 / rc=0**；按序 apply **rc=0 / rc=0**；改动 = `main.rs +10/−3`、`text_input.rs +62/−2`；与 t-21374d 那条 preflight 树逐字节相同 | **无手工冲突** |
| 交叉编译（aarch64） | **rc=0**（20.63 s，rust **1.93.0**（rust-toolchain.toml）+ trixie arm64 sysroot）；3 件 max **GLIBC_2.39** ≤ 设备 2.41（r128 读数，本轮未上机复核） | **可部署产物已出** |
| 可部署产物 | `device/out/droidloom-74/runtime-bins/{droidloomd,droidloom-wayland,droidloom-supervisor}` + `SHA256SUMS` + `ARCH.txt`（sha `e11034dd…` / `0227461c…` / `9ea1173c…`） | 未上机 |
| 补丁进产物（A/B） | 打补丁 74 vs 原始 74：`TextInput::update` **0xb74 → 0xb98**（与 67 打补丁件同读数）、`disconnect` **0xec → 0xf0** | 补丁可指认 |
| 单测（宿主 x86_64） | `droidloom-wayland` bin tests **136 passed / 0 failed / 2 ignored**；`text_input::tests` **10/10**（含 0002 自带的 `t38_withholds_disable_while_entered_and_holds_state`） | 未上机 |
| 74 新增包袱 | ① **`droidloom-gui` 新包**：预编译 `usr/bin/droidloom-gui` 需 **GLIBC_2.43 > 设备 2.41 ⇒ 装不了**（且系统服务面**不引用** gui；`depend=droidloom-gui` 只是打包元数据）② **新必需件** `/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy` ③ **`vendor.raw.img` 1 GiB → 73 MiB**（image 安装体积 1 201 044 028 → 205 047 783 B，−996 MB）④ runtime `/usr/bin` 名单 9 件不变 | 3 点可解、1 点不可装 |
| 相机面**预期会变** | 74 判「braun 已装」看 `/usr/share/dbus-1/system-services/org.braun.service` 是否存在；我方相机桩装的是 `/etc/dbus-1/system.d/org.braun.conf` + systemd unit（**不是该路径**）⇒ 74 走 camera portal，webcams **默认关** ⇒ **相机 1 → 0**（除非写 `~/.config/droidloom/camera-v1.json` `{"webcams": true}`） | **上机窗口必看**；桩 = retire 候选 |
| 建议 | 技术面：**升 74 可行**（补丁/构建/产物/回滚全齐，keep 面 4/4，base 仍 49 不用动基础镜像）；但 74 是**功能增量**不是缺陷修复，且相机/OSK 两条用户面读数会变 ⇒ 是否升由用户/父会话裁（判据见 §8） | 未上机 |

## 1 上游证据与 SHA（[实测]，原件 `artifacts/…/upstream-verify.txt`）

- tag：`gh api repos/denialwm/droidloom/git/refs/tags/v0.1.0-74` → `268b2283… commit`（lightweight，无 annotated tag 对象）；`releases/tags/v0.1.0-74` → `published_at=2026-12-25T19:17:08Z`、`target_commitish=268b2283…`。
- 资产：`releases/tags/packages` 过滤 `0.1.0-74`（`artifacts/…/packages-74-assets.tsv`）；本地下载 4 件到 `/tmp/droidloom-74-dl` 后 `sha256sum` 逐项相等：
  - `droidloom-source-0.1.0-74.tar.gz` 4 725 341 B `012e348f…e50e701`
  - `droidloom-runtime-0.1.0-74-aarch64.pkg.tar.zst` 12 727 963 B `9614d206…6eb00c06`
  - `droidloom-image-0.1.0-74-aarch64.pkg.tar.zst` 69 845 666 B `86ffe60a…ecfa398d`
  - `droidloom-gui-0.1.0-74-aarch64.pkg.tar.zst` 9 418 443 B `3c244074…d1d54275`
- 树同一性：release source 包解出（`out/droidloom-74-preflight/src-release`）vs `git archive v0.1.0-74`（`out/droidloom-74-preflight/src`）→ `diff -rq` **rc=0**。
- 67 对照：`droidloom-runtime-0.1.0-67` `92ffbc8b…`、`droidloom-image-0.1.0-67` `f46a4769…`，与 r128 报告读数相同。

## 2 61 commits 风险归类（[实测]，逐条 `artifacts/…/commits-risk.tsv`；证据路径 = `git -C out/droidloom-follow-20261228/upstream.git show <sha>`）

按「对本机使用面的影响」分组（一条提交可属多组；组内计数为去重提交数）：

| 组 | 提交数 | 风险级 | 代表提交 | 与我们的关系 / 证据 |
|---|---|---|---|---|
| `KEEP-ADJ`（改 `graphics/droidloom-wayland/src/main.rs`，造成 0003 hunk 偏移） | **5** | 中（已缓解） | `f3dd861` `c704e50` `7da5648` `a6fa730` `5cbda53` | 5 个都**不改** keyboard 路由（visibility / GNOME 装饰 / tablet tool / widgets）；`impl KeyboardHandler for App` @74 仍只 main.rs 一处；打补丁后对 74 全树 diff 仅 3 行 + `key_target()`（§3） |
| `ANDROID`（`android/**` + 镜像树 + media/framework/inputflinger/aosp-patches） | 21（含 `ANDROID-AARCH64` 2：`47f391a` 硬解<128²、`45e5ecd` readlink(#64)） | 中（上机看） | `a9a8b4f`（相机 portal）`5cbda53`（stylus）`0cae8cf`（分栏点击）`adbbd1e`（OSK framework）`a2d060c`（#136 同族）`ae0bf95`（codec2 拆分）`9a1da47`（app 列表损坏不删数据） | 镜像树 18 条文件变化（`artifacts/…/packages-67-74-delta.txt` §4）：`services.jar`、`services.odex/vdex`、`libgui.so`、`libinputflinger.so`、`installd`、`selinux_compat.so`、`ime/droidloom-framework.rc`（+hwui_renderer 段）、`systemui/SystemUI.apk` 119 KB→1.43 MB；`bin/surfaceflinger`、`droidloom-android-init` 尺寸未变 |
| `WAYLAND`（宿主 wayland 其他文件） | 9 | 中 | `5cbda53`（`input.rs` stylus +118/−4）`f3dd861`（`widgets.rs` +2323）`6b291ef`（`layers.rs` 帧车道）`9908cb6`（title_bar）`7a831bd`（通知 banner）`c704e50`/`7da5648`（keep_running.rs 新） | **`text_input.rs` 0 提交**（§3 keep 面）；`tablet.rs` +518 是手写笔 tablet tool |
| `INPUT/IME`（输入路径，含 framework 侧） | 3 | 中 | `5cbda53`（stylus）、`0cae8cf`（多 activity 点击分派，inputflinger 0008）、`adbbd1e`（OSK 自动开/多窗/overlay：`android/framework/droidloom-ime/{HostInputMethod,EditorVisibility}.java` + `docs/contracts/text-input-v1.md`） | `adbbd1e` 改的是 **Android 侧 headless IME 契约**，不触 `graphics/droidloom-wayland/src/text_input.rs` ⇒ `#8` keep 判词不变；若升 74 需人工敲键复核手感（未上机/未证实） |
| `HOST-RUNTIME`（`runtime/droidloom-supervisor` 等宿主件） | 13 | 低-中 | `6e8fef7`（credential）、`c704e50`（keep_running）、`961f8ed`（时区）、`a3f7978`/`c70a94a`（hwui renderer、google-id）、`2a22a4d`（reset-data）、`95833d0`（备份跳 cache）、`e0514d0`/`45e5ecd`（binderfs/readlink 开发件）、`9a1da47`/`741c5b8`/`88a5a77` | 就绪判据不变：`Android is ready` 文案仍在（`control.rs:751/1051`）；`cell-spec-arm64.json` **逐字相同**；`CellSpec` 仅新增 `#[serde(default)] packages`（keep_running）⇒ **67 的 cell.json 仍合法** |
| `PKG`（packaging / install.sh / tools/droidloom-package / version.json） | 15（含 7 个 `Package release N`） | 低 | `1e8a211`（pacman-key 签名，仅 `install.sh` 路径）、`6e8fef7`（policy 文件 + install-runtime required）、`39a92f0`（openSUSE）、`d9cfa71`/`118991f`（gui 包） | 我们**不走 pacman/install.sh**；`install-runtime` 只多 1 行 required + 1 行 `install -D`（polkit policy），其余不变；`packaging/arch/version.json` 67→74 |
| `GUI`（`gui/**` 新独立 workspace） | 7 | 低（设备不可用） | `a7a64f1`（+8554）、`691a552`、`86fcef1`、`7d2d75e` | 上游注释「Droidloom's own build never reads this folder」；主 workspace 无引用；`droidloom-gui` 预编译件 **GLIBC_2.43** ⇒ 设备装不了（§4） |
| `X86-ONLY` | 5 | 无（aarch64 不适用） | `189afe4`（Intel xe/dg2）、`db6b114`（ANV）、`9198984`（Vulkan Video）、`88398f4`（RADV）、`16758eb`（RDNA2 YV12） | 本机 SM8750/Adreno（`device/docs/DEVICE/CAPABILITIES.md`），x86_64 专属 |
| `AUDIO` | 2 | 低-中 | `3ae0354`（PipeWire quantum 256→512 #186）、`b9e513b`（延迟不增长） | 我方判据 `droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh` 是 PCM RMS 级（版本无关）⇒ 判据不改，可选上机 smoke |
| 其他 | `DEPLOY` 1（`08c64c6` vendor 缩小）、`UPDATER`/`BUILD` 2（`86592c4` 等，构建侧）、`PKG-TEST` 1（`24adfa0`） | 低-中 | `08c64c6` | vendor.raw.img 1 GiB → 73 MiB（§4） |
| **sensors** | **0** | — | — | 67..74 无 sensor 提交；`#121` 仍 open 零回复（t-21374d §3.1）⇒ 传感器面判据/桩不动 |

**逐条清单**（61 行，8 列：`sha / date / +/- / files / tags / risk_class / note / subject`）= `droidloom/reports/artifacts/droidloom-74-preflight-20261228/commits-risk.tsv`。

## 3 本地补丁 0002/0003 对 74 的兼容读数 + 可部署产物校验

原件 `droidloom/local-patches/patches/droidloom-67/{0002,0003}.patch` **未改**；对 release 树重放（[实测]，`artifacts/…/patch-apply-74.txt`）：

```sh
cd /tmp/droidloom-74-build        # = release source 包解出（非 git 仓！见 §10 坑）
git apply --check 0002-…patch     # rc=0
git apply --check 0003-…patch     # rc=0（hunk 偏移 88/139/139/139 行）
git apply 0002-…patch && git apply 0003-…patch   # rc=0 / rc=0
```
- 改动：`main.rs +10/−3`（新增 `fn key_target() { self.focused.or(self.text_input.entered) }` + 3 处 `self.focused` → `self.key_target()`）；`text_input.rs +62/−2`（`held` 字段 + break ①② + 0002 自带单测）。
- 与 t-21374d 那条 preflight 树（`out/droidloom-follow-20261228/preflight-74/src`）两文件逐字节相同（两轮独立重放一致）。
- **构建**：`cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -p droidloom-wayland` → rc=0，**20.63 s**（`artifacts/…/build-74-aarch64.log`）。工具链 = `rust-toolchain.toml` 钉的 **1.93.0**（本轮为 1.93.0 补装 `aarch64-unknown-linux-gnu` rust-std；未装时首跑 `E0463 can't find crate for core`）；`RUSTUP_TOOLCHAIN=stable`（1.100.1）也能编过（本轮两份都跑过），交付件用 1.93.0。
- **产物**（`device/out/droidloom-74/runtime-bins/`）：
  | 件 | 大小 | max GLIBC | sha256 |
  |---|---|---|---|
  | `droidloomd` | 6 388 856 B | GLIBC_2.39 | `e11034ddc0a4bcb361804845d642c15c7f4ce16f77d5be64ed21d1b66dd51c3c` |
  | `droidloom-wayland` | 10 552 888 B | GLIBC_2.39 | `0227461ce972b9b6b24eae46b29f90ac427fbcb847a9449fd0f77bf110fa410b` |
  | `droidloom-supervisor` | 3 242 400 B | GLIBC_2.39 | `9ea1173cc823f4c29bf969dd7ad196ea5efffc7c0e16e3288201a205892be9bc` |
  同目录 `SHA256SUMS` + `ARCH.txt`（含 A/B 符号读数与单测读数）。未 strip（与官方件同形；体积差来自工具链/sysroot）。
- **A/B 符号面**（同工具链同 env，原始 v0.1.0-74 树）：`TextInput::update` **0xb74 → 0xb98**、`TextInput::disconnect` **0xec → 0xf0**；`key_target`/`press_key` 等内联无独立符号（同 r128）。
- **单测**（宿主 x86_64）：`cargo test --locked -p droidloom-wayland --bin droidloom-wayland` → **136 passed / 0 failed / 2 ignored**；`text_input::tests` 10/10 含 `t38_withholds_disable_while_entered_and_holds_state ... ok`（`artifacts/…/test-74-wayland.log`）。未跑 clippy、未跑 supervisor 的 tests（避免挂载/特权类用例）。

## 4 74 相对 67 的升级包袱（[实测]，原件 `artifacts/…/packages-67-74-delta.txt`）

1. **`droidloom-gui`（新包）不可装**：`usr/bin/droidloom-gui` max **GLIBC_2.43** > 设备 2.41（r128 读数；本轮零设备未复核）。上游 `gui/` 是**独立 workspace**，依赖兄弟仓 `denialwm/gpui@f81e0d23…`、`denialwm/denial-apps@3e7dd7ea…`（`gui/SOURCE_LOCK.json`；本机无这些仓）⇒ 想用 GUI 只能自建（**未做**，非必需）。主 workspace 代码**不引用** `droidloom-gui`；`runtime` 的 `depend = droidloom-gui` 只是 pacman 元数据 ⇒ **升级步骤里不装 gui**。
2. **新必需件**（`packaging/install-runtime` required 列表 + `install -D`）：`/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy`（12 行 XML，action `org.droidloom.confirm-credential`，`auth_self`）。消费方 `runtime/droidloom-supervisor/src/credential_prompt.rs`；缺件 = 该功能被 polkit 拒绝（fail-closed），**不是**启动硬阻塞。
3. **`vendor.raw.img` 1 GiB → 73 MiB**（`08c64c6`，`resize2fs -M`）：74 件 = 76 345 344 B、非 sparse、ext4 magic `53ef`、18 639 块×4 KiB 自洽；image 安装体积 −996 MB。supervisor 侧 `mount_image("ext4", spec.vendor_image, …)` 按路径挂、无固定尺寸硬编码 ⇒ 预期可挂（**未上机**）。设备侧可见收益：占盘 −~1.0 GB、备份体积同减。
4. **runtime `/usr/bin` 名单 67=74 = 9 件**（applications/audio/ctl/droidloomd/devices/doctor/gpu-server/supervisor/wayland）；`droidloom-package-helper`（74 官方，1 623 736 B）`strings` 含 `runuser` + `/usr/sbin` ⇒ 67 脚本 `check_helper_004` 的**形态 B** 命中（判据 8 不改）。不装 gui 时设备 `/usr/bin/droidloom*` 仍 **10 件**（与 r128 同）。
5. runtime 新增 `/usr/share/denial/widget-providers/droidloom/provider.json`（widget 提供者清单，给 Denial 桌面 widget 宿主用；`droidloom-wayland` 自己往 `XDG_DATA_HOME/denial/widget-providers` 写，缺该件不影响运行）、3 组 license；systemd 单元 67=74 无增删。
6. `packaging/cell-spec-arm64.json` **逐字相同**；`CellSpec` 只新增 `#[serde(default)] packages` ⇒ 67 的 `/etc/droidloom/cell.json` 仍是 74 合法输入；`merge_cell_overrides` 预期 diff=0。
7. 仓库签名（68 起 `install.sh` + pacman-key）与我们无关（不走 `install.sh`/pacman）。
8. 相机判定方式变了（§2 `a9a8b4f`）：`/usr/share/dbus-1/system-services/org.braun.service` 是否存在 ⇒ 我方桩（`droidloom/camera/patches/droidloom-camera-stub-20261212/`，装 `/etc/dbus-1/system.d/org.braun.conf` + systemd unit）在 74 上**不再被采信**，`#119` 已收口 ⇒ 桩 = **retire 候选**（台账收口属 T110，本轮不改台账）。

## 5 升级步骤（派生 `droidloom/scripts/droidloom-74-upgrade.sh` 的 delta 清单；本轮**未**落该脚本，属决策后下一单）

**物料（设备侧 `$PKG_DIR=/tmp/droidloom-74/`）**：
1. `runtime/` = `droidloom-runtime-0.1.0-74-aarch64.pkg.tar.zst` 解开（含 `usr/bin/*` 9 件、`usr/share/droidloom/package.json`（release=74）、`usr/lib/droidloom/droidloom-package-helper`、`usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy`）；
2. `image/` = `droidloom-image-0.1.0-74-aarch64.pkg.tar.zst` 解开（`usr/lib/droidloom/runtime` 树 + `usr/lib/droidloom/images/images/vendor.raw.img` 76 345 344 B + `usr/lib/droidloom/storage/vold`）；
3. `host-bins/` = `device/out/droidloom-74/runtime-bins/{droidloomd,droidloom-wayland,droidloom-supervisor}` + `SHA256SUMS`；
4. `cell-spec-arm64.json`（74 源树 `packaging/cell-spec-arm64.json`，与 67 同）+ `droidloom-cell-override.sh`（同 67）；
5. `droidloom-74-upgrade.sh`（派生件）；**不装** gui 包（§4.1）。

**脚本 delta（自 `droidloom/scripts/droidloom-67-upgrade.sh` 逐字派生，只改以下点；行号为 67 件现行号）**：
- 代次标识：`PKG_DIR`（L121）、`RELEASE=74`（L122）、`LOCK_FILE`（L150）、`PHASE_LOG`（L151）、`log()` 前缀（L184）、`latest_backup()` 通配（L244）、`rollback()` die 文案（L480）、`backup_all` 调用（L883）、dry-run/usage 文案（L905/907/917/918/919）、`KEEP_RUNTIME_LIB64_TAKE` 注释（L148）与 `install_new` 内两处提示（L389/426/450/456/471）。
- **新增 1**（`install_new`，在 ⑤a/⑤b 之后）：`install -D -m 0644 "$PKG_DIR/runtime/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy" /usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy`；`backup_all` 里若该路径已存在则 `cp -a` 进备份（67 期不存在 ⇒ 记「无」）；`rollback` 时：备份有则恢复、无则 `rm -f` 删除。
- **新增 2（可选，不阻塞）**：`/usr/share/denial/widget-providers/droidloom/provider.json` 同法装/回滚（仅 Denial 桌面 widget 宿主用；不装只影响该清单可见性）。
- **不改**：三判据退出码语义、单实例锁、阶段标记、`cell.json` 合并、`check_helper_004`、八判据 1–8（判据 5 自动跟 `RELEASE=74`）、`PITFALLS #913` 三处（全量备份 / 装后非空不变量 / 回滚全量恢复）。
- **预检（宿主、零设备）**：`sh -n` rc=0；`--selftest` 13/13；`--check` rc=0；`--bogus` rc=2；物料 `sha256sum` 全核（上文 §1 四个 digest）。

**上机（整笔持 `scripts/device-lock.sh`；与 r128 §2 同形）**：
`collect before`（release 67 / 三件 sha = 67 期 / framework 服务数 276 / 相机 1 / 传感器 3）→ 物料下发 `/tmp/droidloom-74/` + 解包 + sha 核 → `sh droidloom-74-upgrade.sh --dry-run`（rc=0，helper 形态 B 命中）→ `--apply` → `collect after`。

## 6 回滚方案

- **自动**：`--apply` 里 `check_all` 返回 **rc=1（FAIL）自动 `rollback()`**；rc=0/3 算成功（3 = SKIP 人工确认）。SCP/中断/复位：`/root/droidloom-74-phase.log` 最后一行指出死点（phase = apply:stop_all / backup / install / merge_overrides / start_all / check_all）。
- **手工**：`sh /tmp/droidloom-74/droidloom-74-upgrade.sh --rollback`（`latest_backup` 取 `/root/droidloom-backup-74-*`）。
- **备份内容**（`backup_all`）：`$LIB/runtime`、`$LIB/images`、`$LIB/droidloom-package-helper`、`$SHARE/package.json`、`$CELL_JSON`（`/etc/droidloom/cell.json`）、`$BIN/droidloom*` **全量**（`PITFALLS #913`）+ 新增项（polkit policy、可选 provider.json）若已存在；`SHA256SUMS` 落盘。
- **回滚动作**（`rollback`）：`stop_all` → `rm -rf $LIB/runtime $LIB/images` → 从备份 `cp -a` 恢复 runtime/images/package.json/helper/cell.json → 逐件恢复 `$BIN/droidloom*` → 恢复/删除新增项 → `start_all` → `check_all` 自检（FAIL 仅 WARNING，人工按 `SHA256SUMS` 对账）。
- **边界**：全程只写 `$LIB/{runtime,images,droidloom-package-helper}`、`$SHARE/package.json`、`$BIN/droidloom*`、`$CELL_JSON`、`/usr/share/polkit-1/actions/*`(+可选 `/usr/share/denial/**`)；**不写 GPT/分区/boot 槽/base 镜像**（base 仍 49）⇒ 回滚不需要 EDL/fastboot，不跨容量档。
- **回滚后判据**：八判据 + `release=67` + `SHA256SUMS` 对账 + `systemctl --failed`=0。

## 7 设备窗口验收清单（三判据 / smoke；上机用，本轮**未执行**）

**自动门（`--apply` 内置，rc=0/3 才算过；rc=1 自动回滚）** —— 八判据：
1. 就绪主信号 `journal 'Android is ready'` 或 `adb sys.boot_completed=1`（`ctl` 单绿只记 SKIP，`PITFALLS #854`）；
2. `adb devices` 含 `10.177.0.2:5555 device`（沉降 `ADB_SETTLE_S=60`）；
3. user journal 近 40 行无 `ABI N != ` / `panicked`；
4. `systemctl --failed` 为空；
5. `$SHARE/package.json` 的 `"release": 74`；
6. `ps -eo comm` 命中 `^droidloom-wayla`（内核 comm 15 字符截断，别用 `-x droidloom-wayland`）；
7. 显示拓扑（`wlr-randr --json` → `wayland-info`；都不可用 = SKIP）；
8. `$LIB/droidloom-package-helper` 含 `runuser` + `/usr/sbin`（形态 A/B）。

**窗口内必看（74 新增面，逐项记读数）**：
- `ls /usr/bin/droidloom* | wc -l` = **10** 且 **0 个 0 字节**（不装 gui；若装 gui = 11 且 gui 会因 GLIBC 2.43 起不来）。
- `sha256sum /usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}` == `device/out/droidloom-74/runtime-bins/SHA256SUMS`（⇒ 0002/0003 在役）。
- 新件在位：`/usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy` 非空（`-s`）。
- **相机数**：预期 67 的 1 台 → 74 的 **0 台**（`/usr/share/dbus-1/system-services/org.braun.service` 不存在 ⇒ portal 路径 + `camera-v1.json` 默认关）。记录读数；若要相机：写 `~/.config/droidloom/camera-v1.json` `{"webcams": true}` 并确认平板有 xdg-desktop-portal 的 Camera 后端（**未证实**，需看屏/人肉）。桩处置：retire 候选（T110）。
- **传感器**：3 h/w sensors（应同 67；无 sensor 提交）。
- **framework 服务数**：67=276 → 记 74 读数（预期有 widgets/credential 新面；只记数字，不判红，红只认 `--failed`）。
- **vendor 体积**：`$LIB/images/images/vendor.raw.img` = **76 345 344 B**（−996 MB）；Android 能起来（判据 1/2 已覆盖）。
- 文本输入/键路由（0002/0003）：产物级判据（sha + 符号面 §3）已足；**人工敲键**（长按/连续退格、OSK 键落到触摸的编辑器、切任务后 OSK 收放）属**未上机/未证实**，若用户要再做。
- 音频（可选 smoke）：`droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh --pcm <A.raw>` RMS ≥ 300 / 成对 A/B 判据（`3ae0354` 512 frames + `b9e513b` 延迟）。
- 磁盘/备份：`/root/droidloom-backup-74-*` 落盘（含 67 的 1 GiB vendor）+ 回滚路径可读。

**上机前宿主侧门**：`device-ctl who` 现态（走 `device/scripts/` 既有入口；不停系统级无关服务）；`sh -n` / `--selftest` 13/13 / `--check` rc=0 全绿。

## 8 升级 / 不升级判据（供 `t-20261228-11afa9` 裁决）

**升 74 的前提（本轮已实证）**：① keep 面 4/4 成立；② 0002/0003 对 74 `git apply` 全 rc=0 且产物/单测可指认；③ 3 件产物 GLIBC ≤ 2.41 且 sha 落盘；④ base 仍 49 ⇒ 只换 runtime/image/宿主件；⑤ 回滚沿用 67 同形脚本（67 期已实证 rc=1 自动回滚 + `--rollback`）。
**升 74 的收益**：OSK framework 修复（`adbbd1e`）、音频延迟不增长（`b9e513b`）、首启按窗口尺寸（`cf334e6`）、相机 portal（`#119` 收口）、keep-running（`#136` 同族）、credential/时区/HWUI 选择、stylus、`#64` ARM64 readlink、vendor 省 ~1 GB。
**升 74 的代价/条件**：需派生 `droidloom-74-upgrade.sh` + 装 1 个新 policy 文件；相机默认关（要开就写 `camera-v1.json`，平板 portal 是否可用**未证实**）；gui 不可用（GLIBC 2.43，需自建才有）；需一个设备窗口（~10 min，含 cell 重启）；OSK 契约（Android 侧）变了 ⇒ 建议上机后人工敲键复核。
**守 67 的判据**：67 无已知缺陷压力（r128 8/8）；若近期不需要上述功能、或希望相机开箱仍是 1 台（桩在 67 有效、在 74 失效）、或近期没有设备窗口 ⇒ 可守 67，复核点 = `#106`/`#121` 任一出现维护者回复、上游出现 75+ 或 #121 被实现。
**不升/升 74 的复核点（无论选哪条）**：`droidloom/camera/patches/droidloom-camera-stub-20261212`（#119 已收口，retire 候选）、T110 `#21`（打包 debian keep）、`#8/#9` keep 判据（§3 保持）。

## 9 风险表（严重度 × 概率，缓解 = §5/§7 对应项）

| # | 风险 | 严重 | 概率 | 缓解 / 证据 |
|---|---|---|---|---|
| R1 | `droidloom-gui` 预编译件需 GLIBC_2.43（设备 2.41） | 中（功能缺失，非阻塞） | 已实测确定 | **不装 gui**（上游系统服务不引用；`depend` 只是元数据）；要 GUI 只能自建（阻塞：无 `gpui`/`denial-apps` 兄弟仓，`gui/rust-toolchain.toml` 另钉 1.98.0） |
| R2 | vendor.raw.img 1 GiB→73 MiB，挂载/启动未知 | 中 | 低 | 74 件 ext4 自洽（18 639×4 KiB）；supervisor 按路径 `mount_image` 无尺寸硬编码；判据 1/2 兜底 + 窗口记体积读数 |
| R3 | 相机读数 1→0（桩失效 + portal webcams 默认关） | 中（用户可见） | **高（代码判据确定）** | 窗口记录；要相机写 `~/.config/droidloom/camera-v1.json {"webcams":true}`（平板 portal 后端**未证实**）；桩 retire 候选 |
| R4 | 新 polkit policy 缺失 ⇒ credential 确认被拒 | 低 | 低 | 升级步骤装上 + 窗口 `-s` 核；不缺则 fail-closed 不影响启动 |
| R5 | 0003 hunk 偏移 139 行（5 commits 改 main.rs） | 中 | 低 | A/B 符号 + `git apply` rc=0 + 136 单测；**未上机**验证键路由 |
| R6 | `adbbd1e` 改 Android 侧 OSK 契约，与 0002/0003 交互 | 中 | 中 | 两补丁是 host 侧（`text_input.rs`/`main.rs`），adbbd1e 是 framework 侧；**未上机/未证实**，窗口人工敲键复核 |
| R7 | 音频 quantum 256→512 改变延迟/功耗 | 低 | 低 | 判据是 PCM RMS（版本无关）；可选 smoke |
| R8 | 单键复现脚本 `droidloom/single-key/scripts/droidloom-supervisor-repro.sh` 的 `EXPECTED_SHA=0f175d5c…`（54 期在役件） | 低 | 确定 | 该脚本只做历史复现；升 74 后在役件 sha 变更，口径需在台账更新；不改脚本 |
| R9 | base 49 未动（image `depend=droidloom-base=0.1.0-49`） | — | 确定 | 不换 base/system/product/system_ext；无容量档/GPT 风险 |
| R10 | framework 服务数 276→? 变化 | 低 | 中 | 只记数字；红只认 `systemctl --failed` |
| R11 | 备份 67 images（vendor 1 GiB）占 `/root` | 低 | 低 | 67 期已成功备份 15 项（r128）；窗口前查 `df`；74 装完后 vendor 缩到 73 MiB，但备份仍是旧 1 GiB |
| R12 | 工具链：rust-toolchain 1.93.0 缺 aarch64 std | 低 | 确定（本轮已装） | 本轮 `rustup target add aarch64-unknown-linux-gnu --toolchain 1.93.0`（改的是 `~/.rustup`，非仓库）；`RUSTUP_TOOLCHAIN=stable` 亦编过 |
| R13 | `git apply` 在仓内 cwd 会「跳过补丁」且 rc=0（**本轮踩到**） | 低（复现坑） | 确定 | 预检树放仓外 `/tmp` 或 `git init`；核 `git diff --stat` 非空 |
| R14 | 上游 open issue `#195`（Adreno 740）/`#203`（SM8845）为**他机型** | 低 | 低 | 本机 SM8750/Adreno（`device/docs/DEVICE/CAPABILITIES.md`）；仍按窗口八判据观察 |

## 10 未证实 / 未上机边界

- **未上机**：74 的 runtime/image/gui/stylus/camera portal/keep-running/credential/widgets/OSK 行为、vendor 缩容后的挂载、相机读数从 1→0、framework 服务数、`/usr/bin/droidloom*` 件数（10 件）与 sha 对账 —— 全是**预期/代码读数**，不是上机实测；设备 glibc **2.41** 取自 r128 报告，本窗口零设备未复核。
- **未证实**：平板 xdg-desktop-portal 是否有 Camera 后端（决定 74 相机能否用 `camera-v1.json` 开起来）；0002/0003 与 `adbbd1e`（framework OSK 修复）在真机上的手感交互；`TextInput::held`/`key_target` 语义在 74 的用户面效果（本轮只做了 `git apply` + AArch64 构建 + 宿主单测 + 符号 A/B）。
- **未做**：未建 `droidloom/scripts/droidloom-74-upgrade.sh`、未建 `patches/local/droidloom-74/`（属决策后下一单 t-11afa9 的「若升」分支）；未跑 clippy / supervisor tests；未改任何 git 跟踪文件（本轮新增都在 `droidloom/reports/artifacts/droidloom-74-preflight-20261228/`、`droidloom/reports/droidloom-74-upgrade-preflight-20261228.md`、`device/out/droidloom-74/`（忽略）与 `/tmp/`）。
- **临时物**：`/tmp/droidloom-74-dl`（~98 MB 下载件）、`/tmp/droidloom-74-build`、`/tmp/droidloom-74-pristine`、`/tmp/droidloom-74-target-193*`、`/tmp/droidloom-74-target-host`、`/tmp/droidloom-74-build*.log`；`out/droidloom-74-preflight/{src,src-release,evidence}` 与 `out/droidloom-follow-20261228/`（沿用）—— 均在 `/tmp` 或忽略目录，按需可清。
- **凭据**：`GH_TOKEN` 只在进程环境内用过，未 echo、未写文件。

## 11 最小复现

```sh
REPO=$(git -C <本仓路径> rev-parse --show-toplevel)
# 0) 源（仓外树，避免 git apply 静默跳过）
G="$REPO/out/droidloom-follow-20261228/upstream.git"
rm -rf /tmp/droidloom-74-build && mkdir -p /tmp/droidloom-74-build
git -C "$G" archive v0.1.0-74 | tar -x -C /tmp/droidloom-74-build
P="$REPO/droidloom/local-patches/patches/droidloom-67"
cd /tmp/droidloom-74-build
git apply --check "$P"/0002-*.patch && git apply --check "$P"/0003-*.patch   # rc=0/0
git apply "$P"/0002-*.patch && git apply "$P"/0003-*.patch                    # rc=0/0
# 1) 交叉构建（aarch64；1.93.0（+ rustup target add aarch64-unknown-linux-gnu --toolchain 1.93.0）+ trixie sysroot 包装）
export RUSTUP_TOOLCHAIN=1.93.0 ELDEN_AARCH64_SYSROOT="$REPO/device/out/sysroot-trixie-arm64"
export PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_SYSROOT_DIR="$ELDEN_AARCH64_SYSROOT"
export PKG_CONFIG_LIBDIR="$ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$ELDEN_AARCH64_SYSROOT/usr/share/pkgconfig"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$REPO/kernel/cache/build/tools/aarch64-cc-sysroot.sh"
export CC_aarch64_unknown_linux_gnu="$CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER"
export RUSTFLAGS="-L $ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu"
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -p droidloom-wayland
# 2) 单测（宿主；unset 上面那几个交叉 env 后跑）
cargo test --locked -p droidloom-wayland --bin droidloom-wayland
# 3) 产物对账
cd "$REPO/device/out/droidloom-74/runtime-bins" && sha256sum -c SHA256SUMS
```
