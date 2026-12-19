# limbus prop 伪装实验（2026-11-29 12:3x–12:5xCST）：6 个键全部生效，但引入 PM 解析副作用

> 目标：按 `archive/20261219-reports-old/limbus-appsealing-20261129.md` 的 A 路（不改 image，改 droidloomd 运行时 prop）让 AppSealing 的模拟器检测不命中。
> 结论：**prop 伪装完整生效**（`ro.product.name/device/flavor/fingerprint` + `ro.boot.flash.locked/vbmeta.device_state` 六键全部按预期），
> 但**副作用 = limbus 的 launcher activity 在 PackageManager 层变得不可解析**（`resolve-activity` → No activity found）。
> 已用「回滚 supervisor → 同一 cell → 解析恢复」的对照实验证明**因果在本改动**，不是缓存。设备已回滚到可用态。

## 1. 改动（源码，2 个文件，可复核）

源码树 `build/droidloom-52-src`（= 在役 0.1.0-52 基线，非 lane J 的 54 树）：

**a) `runtime/droidloom-supervisor/src/identity.rs`**（备份 `identity.rs.orig-20261129`）
- 新增 `const PRODUCT_CODE: &str = "TB322FC";` 与 `PRODUCT_IDENTITY_PROPERTIES`（`ro.product.name` / `ro.product.product.name` / `ro.product.device` / `ro.product.product.device` / `ro.build.product`）
- `product_properties()` 扩展：过滤上述键 + `ro.build.flavor`，追加 `=TB322FC` 与 `ro.build.flavor=TB322FC-user`；
  **捕获原 `ro.build.fingerprint` 并替换前三段** ⇒ `Lenovo/TB322FC/TB322FC:17/CP2A.260605.016/15885347:user/release-keys`（尾段 version/id/incremental/type/tags 原样保留）
- 依据：lane I 盘点（`archive/20261219-reports-old/upstream-sync-droidloom-20261129.md` §limbus）—— 该文件是 cell 启动时 bind-mount 到 `product/etc/build.prop` 的唯一入口

**b) `runtime/droidloom-supervisor/src/development.rs`**（备份 `development.rs.orig-20261129`, line ~2171）
- `bind_boot_parameters()` 的伪造 cmdline 追加 `androidboot.flash.locked=1` / `androidboot.vbmeta.device_state=locked`

**注意二进制归属（本轮踩过）**：cell 的实际执行体是 **`/usr/bin/droidloom-supervisor`**（`droidloomd` 只是 control socket daemon，`DEFAULT_SUPERVISOR = "/usr/bin/droidloom-supervisor"`）。
第一次误把 `target/.../droidloom-supervisor`（3.15 MB，而这个 bin 才是执行体）当成 droidloomd 装错，导致 `droidloomd` 打印 help 后 `status=2`；已回滚并纠正。

## 2. 生效证据（`droidloomctl status` = `Android is ready` 时实测）

| 键 | 改前 | 改后 |
|---|---|---|
| `ro.product.name` | `aosp_cf_arm64_only_phone` | **`TB322FC`** |
| `ro.product.device` | `droidloom` | **`TB322FC`** |
| `ro.build.flavor` | `aosp_cf_arm64_only_phone-user` | **`TB322FC-user`** |
| `ro.build.fingerprint` | `Lenovo/aosp_cf_arm64_only_phone/droidloom:17/…` | **`Lenovo/TB322FC/TB322FC:17/…:user/release-keys`** |
| `ro.boot.flash.locked` | （空） | **`1`** |
| `ro.boot.vbmeta.device_state` | （空） | **`locked`** |
| `ro.product.model` / `ro.product.brand` | `Lenovo Legion Y700 Gen4` / `Lenovo` | 不变（原 identity 层） |

产物：`target/aarch64-unknown-linux-gnu/release/droidloom-supervisor`，3 156 112 B，GLIBC_2.39，NEEDED 缺失 0，sha256 `9113f7ff…7037`。

## 3. 副作用：limbus 的 launcher activity 解析失败（对照实验定因果）

| 状态 | `cmd package resolve-activity -a MAIN -c LAUNCHER com.ProjectMoon.LimbusCompany` | `am start` |
|---|---|---|
| **用新 supervisor**（prop = TB322FC） | `No activity found` | `Error type 3 / does not exist` |
| **回滚 senior supervisor**（prop = aosp_cf，同一 cell、同一包、未重装） | **`com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`**（正常） | — |

旁证：`dumpsys package` 的 Activity Resolver Table 里该 activity 与 `MAIN/LAUNCHER` filter **一直在**（`5b920d0 … filter 8b288c9`），包 `enabled`、`installed=true`、无 `disabledComponents`；
`pm install-existing` 与 `pm enable`（后者抛 Binder 异常）都无效。⇒ **不是包损坏，是 PM 在 prop 变了之后对这条 resolve 路径的判定变了**。

可能机制（**未证实，留给下轮单变量**）：`ro.product.name/device` 改了而 **split APK 的 `requiredSplitTypes` / `android:requiredSplitTypes`、"isSplitRequired" 或 `<uses-feature>` 校验**仍按旧 device 记录；也可能是 `ro.build.fingerprint` 前两段与 `/data/system/packages.xml` 记录的身份不符导致 resolve 阶段直接剪掉。

## 4. 处置与回滚（已执行）

```
sudo cp -a /root/droidloom-backup-20261129-prop/droidloom-supervisor /usr/bin/droidloom-supervisor   # 41bcfc48…
systemctl --user restart droidloom.service
```
- 现 `/usr/bin/droidloom-supervisor` = `41bcfc48…`（原件）、`/usr/bin/droidloomd` = `de0f1dca…`（原件）、cell `Android is ready`、`ro.product.name` 回 `aosp_cf_arm64_only_phone`、limbus `resolve-activity` 正常。
- 备份目录：`/root/droidloom-backup-20261129-prop/{droidloomd,droidloom-supervisor}`；源码备份：`identity.rs.orig-20261129`、`development.rs.orig-20261129`（52 树）。
- 新编件仍在 `build/droidloom-52-src/target/aarch64-unknown-linux-gnu/release/{droidloom-supervisor,droidloomd}`（待下轮用）。

## 5. 下一步（单变量矩阵，下轮直接做）

1. **只改 `ro.product.name`**（不动 device/flavor/fingerprint/cmdline）→ 看 ① limbus 能否 resolve ② launch 后 AppSealing 是否仍 kill。
2. 若 ① 挂 ⇒ 换「只改 fingerprint 前两段（brand/product），device 保持 droidloom」。
3. 若全挂 ⇒ 改走 **image 侧**（改 base 的 product/build.prop，而不是运行时 overlay）—— 这正是 lane I 说的「不需要重编」的反面：PM 缓存与指纹一致性可能要求 image 级一致。
4. 每一步都用 `resolve-activity`（无需人）作前置门，过了再 `droidloomctl launch` 看 AppSealing。

## 6. 未闭环 / 诚实边界

1. **AppSealing 是否被 prop 伪装放行 —— 未测到**：本轮连 app 都没起来（PM 层就挡了），所以「模拟器检测通过」既未证实也未否证。
2. 副作用机制未定因（见 §3 三个候选）；未做 `logcat` 里 `PackageManager` 的失败原因抓取（下轮第一件事：`adb logcat -s PackageManager` 在 resolve 失败时看有没有 `requiredSplitTypes`/`signature` 之类提示）。
3. 只测了 limbus 一个 split APK；普通单 APK（rednote/Trime）未回归 —— 但回滚后全 cell 正常。
4. 设备侧曾短暂把 `droidloomd` 换成 `droidloom-supervisor`（错件），已回滚；期间 cell 起不来约 2 分钟，无数据损失。
