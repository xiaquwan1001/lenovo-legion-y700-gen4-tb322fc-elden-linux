> **RETIRED 2026-12-06（T110 #16）**：理由 = 上游已含 `63d0443`（在 61 内，判据 = `git grep -c set_android_display_extent v0.1.0-61 -- graphics/droidloom-composer-aidl/src/denial.rs` = 6）；上游替代 = `63d0443`。文件保留作证据。

# droidloom 54 本机补丁：旋转后合成空间不跟随（2026-11-30）

对应 `archive/20261219-reports-old/droidloom-rotation-20261130.md` R1 与上游
<https://github.com/denialwm/droidloom/issues/79>。

## 改了什么

只改 `graphics/droidloom-composer-aidl/src/denial.rs`（1 文件，+23/−6）：

1. `pin_android_display_extent()`（原 :1187）：`extent.get_or_insert((w,h))`
   → `*extent = Some((w, h))`（0 尺寸校验保持原样）。合成用的 display
   extent 从「第一个 configure 钉死」改为「跟随最近一次 configure」。
2. 字段注释（原 :1135-1139）：改为说明 extent 跟随最新 configure，因为
   `service.rs` 的 `getDisplayAttribute` 用 `latest_configure()`、且每次
   configure 变化都 `refresh()` 重发 hotplug，SF 侧从不停留在首帧空间。
3. 单测（原 :1206）：`android_display_extent_remains_the_hotplug_size`
   （断言钉死旧尺寸，编码了错误假设）反转为
   `android_display_extent_follows_the_latest_configure`；新增阴性用例
   `android_display_extent_survives_size_jitter_and_serial_regression`
   （横↔竖往返 + scale 抖动序列全部 Ok、extent=最后一次）。

## 为什么

`service.rs:962-982`（getDisplayAttribute 取 latest_configure）与
`:697-720`（refresh() 每次 configure 变化重发 hotplug）决定了 SF 的显示
坐标系跟随最新 configure；而 `denial.rs` 的 extent 钉在第一个 configure
⇒ 旋转（3040x1904 ⇄ 1904x3040）后 `gles.rs` 用旧除数归一化 layer
display frame ⇒ 非等比拉伸/裁切，直到 cell 重启。另：第一个 configure
在输出 scale=1.0 时发出（本机 `634x634 → 1902x1902`），即使不旋转，
pin 的 extent 也天生小一个 scale 倍。

## 明确不改（超出本补丁范围）

- `gles.rs` 归一化算法（不动）
- 协议字段（不加 explicit display space，那是另一条 lane）
- `droidloom-wayland/src/main.rs` 的 `transform_changed`（R2/R3 另案）

## 构建/验证状态（如实）

- **未编出 aarch64 件、未上机验证**。composer-aidl 是 Soong-only crate
  （`Android.bp:597`，无 Cargo.toml，依赖 AIDL 生成的 android.hardware.*
  crate + libbinder_rs + libEGL），本机无 AOSP/Soong 树（D24 已裁决
  AOSP 重编出列），无法本机重编 `libdroidloom_composer_aidl.dylib.so`。
- 单测：把补丁后 `denial.rs` 里 `pin_android_display_extent` + tests
  模块逐字抽取到 /tmp scratch crate（仅 std，DenialSinkError 用同形
  stub）跑 `cargo test`：**3 passed, 0 failed**；抽取片段与源文件
  sha256 一致（`3eb2aec3…`）。这**不是** `cargo test -p
  droidloom-composer-aidl` 的等价物（后者在本机不可构建）。
- `cargo build`（workspace 侧）对本 crate 不适用，见上。

## 退役条件

满足任一条即撤本补丁：
1. 上游合入对 #79 的修复且 release > 54 打进设备（届时以
   `patches/local/` 移除本目录 + 用包管理恢复原 54 件）；
2. 本地补丁以 MR 形式（`mr-draft-0001-*.patch`）投递并被上游合入
   （投递后本机补丁即退役，等新 release 下发）。

## 回滚

```sh
cd build/droidloom-54-src
git checkout -- graphics/droidloom-composer-aidl/src/denial.rs
rm -rf patches/local/droidloom-local-20261130/
```

## 文件清单

- `0001-composer-follow-latest-configure.patch` — 对 54 源树的 git diff（a29b71b5…）
- `mr-draft-0001-composer-follow-latest-configure.patch` — format-patch 体例
  （`composer: …` commit message + `Fixes: #79` + `Signed-off-by` +
  `Assisted-by: AI`），**未发送**，父代理复核后投递
- `README.md` — 本文件
