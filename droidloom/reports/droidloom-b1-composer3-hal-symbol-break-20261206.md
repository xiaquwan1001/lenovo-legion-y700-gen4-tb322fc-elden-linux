# droidloom 61 自洽集合取证（第三十二轮）：三个部署缺口（b1 / b2a / b2b）

- 轮次：2026-12-06 第三十二轮（设备取证轮；来源 = 第三十一轮交接的 T104 §下一步 3）
- 承接：`reports/droidloom-composer-instruction-diff-r31-20261206.md` §4.5–5.5（该报告把 x7/x10/061-full 列为「另一未解问题」）
- 判据脚本（本轮入仓）：`scripts/droidloom-symbol-matrix.sh`（`--tree A --tree B` / `--selftest`）
- 产物：`out/droidloom-r28-20261206/symbol-matrix-55-61.txt`、`out/droidloom-r28-20261206/ev-x10/`、`out/droidloom-r28-20261206/ev-x3/`
- 设备终态：`release=55` / `Android is ready` / `runtime/lib64=20 件` / `systemctl --failed=0`

## 0. 结论行

1. **x7 / x10 的 FAIL 不是「61 lib64 内部不自洽」，而是跨「`runtime/bin`(55) ↔ `runtime/lib64`(61)」的按名符号断点。**
   `android.hardware.graphics.composer3-service.droidloom` 是独立二进制，用 `DT_NEEDED` 动态链 `libdroidloom_{surface_bridge,composer,composer_aidl,syncobj,task_control,denial_ipc}.dylib.so`；
   55 的这一个 bin 有 **5 个** undefined droidloom 符号在 61 的 lib64 里不存在（§1）。
2. **设备实证**：x10 复跑期间 6 次快照，composer3 HAL 与 `surfaceflinger` **均不在进程表**，而同表里 8 个其它 HAL + `zygote64` + `system_server` 都在；回滚到 55 后两者都在（§2）。⇒ 不是「日志没写」，是**进程没起来**；也不是判据没判别力（阴/阳性双向都读得出）。
3. **符号矩阵四格**（§1.2）：`55bin×55lib64=0 缺`、`61bin×61lib64=0 缺` 两侧自洽；`55bin×61lib64=5 缺`、`61bin×55lib64=13 缺`。
   ⇒ T104「升级必须整组换」的**边界要加 bin**：不只 composer+composer_aidl+denial_*，`runtime/bin` 与 `runtime/lib64` 必须同一代。
4. **因此 §下一步 3 的 (b) 拆成三个部署缺口，口径别再混**：
   - **b1 = 混代（bin 55 + lib64 61 ⇒ x7 / x10）**：本轮**已解**（静态 5 符号 + 设备无进程，双证）。
   - **b2a = 61 libgui 没进 Android linker 搜索路径 ⇒ surfaceflinger 强引用 `writeLaneGrant` 解析失败、每 5 s 崩一次（x3 / 061-full）**：本轮**已定因**（`logcat -b crash` 原文 + 55/61 两版 surfaceflinger 的符号类型对照）。
   - **b2b = 61 的 vold 失败触发 init `reboot_on_failure` ⇒ 整机重启（x3 / 061-full）**：本轮**实测到事件**（uptime 归零 + 上一 boot 的 vold/init 原文），fstab/bootctrl 细节**未定**。
   - 三者共同的结论：**「整组换到 61」不是再换几个 dylib，而是把 61 的 Android 侧依赖装进 cell 真正会读的位置。**

## 1. 定因：跨 bin/lib64 的按名符号断点（b1）

### 1.1 复跑

```sh
bash scripts/droidloom-symbol-matrix.sh --tree /tmp/droidloom-55/image --tree ~/.cache/pi-tmp/dl61/pkg/image
bash scripts/droidloom-symbol-matrix.sh --selftest        # SELFTEST PASS（正例点名 sym_new / 反例不误报 sym_keep）
```

### 1.2 矩阵（`out/droidloom-r28-20261206/symbol-matrix-55-61.txt`）

| bin（来源树） | undef(droidloom) | 缺 @55 lib64 | 缺 @61 lib64 |
|---|---|---|---|
| composer3-service（55） | 107 | **0** | **5** |
| composer3-service（61） | 115 | **13** | **0** |
| surfaceflinger（61） | 1 | 1 | 0 |

55 的 bin 在 61 lib64 里缺的 5 个（逐字）：

```
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service12vsync_period
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service14require_config
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service18configured_display
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service24configure_refresh_period
_RNvXs3_..._15DenialSinkErrorNtNtCskpDkvhUlXjy_4core3fmt7Display3fmt
```

这 4 个 `service::*` 在 55 源码里是 `fn`（`build/droidloom-54-src/graphics/droidloom-composer-aidl/src/service.rs:1340/1350/1358/1363`），61 把它们换成了 `DisplayModes::{of,rate,config,active_period}` + `VsyncScheduler::update_period` + `period_i32` + `rate_period`（61 源码同名文件），于是 55 的 bin 引用不到 ⇒ **加载期 undefined symbol**。

### 1.3 判据宽度注记（别误读矩阵）

`surfaceflinger` 那一行的「缺」是 **C++ 符号** `android::gui::droidloom::writeLaneGrant(...)`，由 `libgui.so` 提供：
55 树 `runtime/lib64` 里**没有** `libgui.so`（55 surfaceflinger 用 cell 的 vendor/system 件），61 树新增了它。
⇒ 该行只对「61 的 lib64 是否自足」有意义，对 55 是假阳性；`scripts/droidloom-symbol-matrix.sh` 只核 `runtime/lib64`，不含 cell 的 vendor/system 分区。

## 2. 设备实证：x10 态 composer3 HAL 与 surfaceflinger 都没起

`out/droidloom-r28-20261206/ev-x10/`（脚本 `out/droidloom-r28-20261206/evidence-x10.sh`，apply 期间每 45 s 一次快照，共 6 次 + apply 后 + 回滚后）：

| 读数 | x10 态（`snap-t180.txt`） | 55 态（`90-post-apply.txt`，回滚后） |
|---|---|---|
| `composer3-service.droidloom` 进程 | **无** | 有（pid 979177） |
| `surfaceflinger` 进程 | **无** | 有（pid 979187） |
| 其它 HAL（allocator/drm/health/camera/vibrator/gnss/power/keymint） | 8 个全在 | 全在 |
| `zygote64` / `system_server` | 在（950167 / 950213） | 在 |
| lib64 `composer_aidl` sha16 | `c3e09f6662312729`（= 61） | `88bdbf322f01d5a8`（= 55） |

⇒ 现场与 §1 的静态结论一致：**composer3 HAL 的二进制起不来** ⇒ SurfaceFlinger 等不到 composer3 ⇒ cell 停在 `Android boot phase`；user journal 里没有错误行是因为 Android 侧 HAL 启动失败不进 user journal（`markers.txt` 空的原因）。

## 3. b2（bin 61 + lib64 61 自洽）——x3 在机取证

（本节由第三十二轮同一轮补：x3 = `KEEP_VENDOR=1`，61 全树 + vendor 55；符号矩阵 §1.2 已证 bin/lib64 两侧自洽。）

### 3.1 b2a：61 的 surfaceflinger 强引用 `writeLaneGrant`，linker 找不到

现场（`out/droidloom-r28-20261206/x3-sf/snap-t040.txt`，x3 态抓 `logcat -b crash`）：

```
F linker : CANNOT LINK EXECUTABLE "/system/bin/surfaceflinger": cannot locate symbol
"_ZN7android3gui9droidloom14writeLaneGrantERKNS0_20BufferReleaseChannel16ProducerEndpointEijmj"
referenced by "/system/bin/surfaceflinger"...        (每 5 s 一条，t040 窗口内 7 条)
```

配套读数：

| 面 | 55 | 61 | 出处 |
|---|---|---|---|
| `runtime/bin/surfaceflinger` 对该符号 | **无引用**（`nm -D` 空） | **`U`（强 undefined）** | `nm -D` 两棵树 |
| surfaceflinger 的 RPATH/RUNPATH | 无 | 无 | `readelf -d` |
| `runtime/lib64/libgui.so` 定义该符号 | 55 无此文件 | **有（`T`）** | `nm -D` |
| cell 的 `/system/lib64/libgui.so` 定义该符号 | **0** | 0（同一 base 分区） | `nm -D /proc/<cell-init>/root/system/lib64/libgui.so` |

⇒ **不是代码 bug，是部署缺口**：61 的 `libgui.so` 只躺在 `runtime/lib64`（不在 Android linker 默认搜索路径，且 surfaceflinger 无 RUNPATH），
所以 61 surfaceflinger 解析到的是 base 分区那份「没有 `writeLaneGrant`」的 libgui ⇒ 加载期失败 ⇒ 每 5 s 重启一次（`dmesg`: `'surfaceflinger' exited 4 times before boot completed`），
把 `zygote64` / `system_server` 一起拖住（x3 态进程表里两者都不在）。
（x9 = 55 树 + 61 libgui = **PASS** 与这里不冲突：55 的 surfaceflinger 根本不引用该符号。）

### 3.2 b2b：61 的 vold 触发 `reboot_on_failure` —— 整机重启（本轮实测）

同一轮取证跑到 t080 时 ssh 被 reset；回到设备发现 `uptime` 归零（2026-12-06 14:00:10 起）。原因在上一 boot 的 journal：

```
vold: Failed to open default fstab: No such file or directory
vold: Error reading configuration... continuing anyways: No such file or directory
vold: Error getting bootctrl v1.0 module.
init: Top-level directory needs encryption action, eg mkdir /data/secure_storage_test_system <mode> <uid> <gid> encryption=Require
init: Service vold has 'reboot_on_failure' option and failed, shutting down system.   （14:00:14 与 14:00:48 各一次）
```

⇒ **61 档的风险级别是「整机重启循环」，不是「cell 卡在 boot phase」**。历史 061-full 的「静默停」读数可能就落在这个循环里（读的人只看到 boot phase 窗口）。
61 image 包比 55 多带的唯一顶层件就是 `./usr/lib/droidloom/storage/vold`，vold 的 fstab/bootctrl 失败与它/它的部署位置的关系**未定**（设备已回 55，未再进 61 态）。

**处置**：本轮已 `--rollback` 回 55 并复验（`release=55` / `lib64=20` / `Android is ready` / `systemctl --failed=0`）。
**纪律**：在 b2a/b2b 有结论前，**不要再在设备上盲跑 61 档**（会整机重启，见 `PITFALLS` 待补条目）。

### 3.3 b2 的结论：不是一个问题，是三个部署缺口

| 断点 | 表现 | 面 | 死亡方式 |
|---|---|---|---|
| b1 | x7/x10 | bin(55) ↔ lib64(61) 代次不一致 | composer3 HAL 加载期 undefined symbol（5 个）⇒ 进程不起 |
| b2a | x3 / 061-full | 61 libgui 不在 Android linker 搜索路径 | surfaceflinger 加载期 undefined symbol ⇒ 每 5 s 重启 |
| b2b | x3 / 061-full | 61 vold 的 fstab/bootctrl | init `reboot_on_failure` ⇒ **整机重启** |

⇒ 「整组换到 61」需要的不是再换几个 dylib，而是**把 61 的 Android 侧依赖（libgui、vold 及其 fstab/bootctrl 配套）装进 cell 真正会读的位置**。

### 3.4 部署面读数（给下一轮的修法指针；全部只读，55 态现查）

| 面 | 读数 | 取法 |
|---|---|---|
| droidloom 的 6 个 dylib 实际位置 | **`/vendor/lib64/`**（cell 内；来自 `vendor.raw.img`） | `ls /proc/<cell-init>/root/vendor/lib64` |
| `/vendor/lib64/libgui.so` | **不存在** | 同上 |
| `/system/lib64/libgui.so` | 在，但 `writeLaneGrant` 定义数 = **0** | `nm -D` |
| 两版 `surfaceflinger` 与 `composer3-service` 的 RPATH/RUNPATH | **都没有**（只有 `FLAGS_1 NOW PIE`） | `readelf -d` |
| cell 的 linker 配置是否认识 `runtime/lib64` | **不认识**：`/linkerconfig/*/ld.config.txt` 与 `linker.config.pb` 里 grep 不到 | 同上 |
| 已有的 bind-mount 先例 | 有：`runtime/droidloom-supervisor/src/development.rs:48` 把 `vendor/lib64/libdroidloom_selinux_compat.so` 覆盖到 `/vendor/lib64/...` | 61 源码 |

⇒ 修法候选（都未验）：① 启动 cell 时把 61 的 `libgui.so` bind-mount 到 `/system/lib64/libgui.so`（有先例、不需改只读分区）；
② 改 61 的 `vendor.raw.img` 同时带 `/vendor/lib64/libgui.so`（但 surfaceflinger 是 system namespace，vendor 路径不一定可见）；
③ 给 surfaceflinger 的 linker namespace 加 `runtime/lib64`（要改 `ld.config`，属于改 Android 分区）。
禁止用「直接写到 `/system/lib64`」作默认路线（只读分区）。

## 4. 对 T104 的修订

- §下一步 1 的「整组换」范围补一句：**`runtime/bin` 也必须同代**（本轮给出 5 个符号的精确清单与机检脚本）。混装档（x11/x12）与 bin/lib64 混代档（x7/x10）是**两个不同的断点**：前者是运行期按值枚举判别值位移，后者是加载期 undefined symbol。
- §下一步 3 的 (b) 按 §0.4 拆分；b1 可关，b2 继续。

## 5. 未闭合项

- **b2b 的 vold 成因**：`Failed to open default fstab` + `Error getting bootctrl v1.0 module` 与 61 image 包新带的 `./usr/lib/droidloom/storage/vold` 是否相关，未定（需在受控环境——QEMU 或先准备好 fstab/bootctrl——再进 61 态，**不要在设备上盲跑**）。
- **b2a 的修法未验**：把 61 的 `libgui.so` 装到 `/system/lib64`（或加 ld.config namespace / 给 surfaceflinger 打 RUNPATH）三条路线都未试；任一都需先有 61 的 system 分区写入手段（当前 image 包只带 `vendor.raw.img`）。
- 61 的 `storage/vold`、`libgui.so` 与 55 cell 的 vendor/system 组合是否还有别的消费面，未核（x9 = 55 树 + 61 libgui = PASS 说明该单件向后兼容）。
- `droidloomctl logs` 可作为「Android 侧 logcat」取证入口（55 健康态实测可用）；进入 cell mount ns 的可靠读法 = `/proc/<cell-init>/root/...`（`nsenter -m` 后无 `/bin/sh`/toybox，本轮踩过）。
