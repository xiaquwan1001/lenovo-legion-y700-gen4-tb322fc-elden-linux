# #851 droidloom 61 升级的三个部署缺口：bin/lib64 代次、libgui 搜索路径、vold `reboot_on_failure`

- **日期**：2026-12-06（第三十二轮设备取证轮；承接 T104 §下一步 3）
- **现场（三档，一台机，`release` 读数取自 `/usr/share/droidloom/package.json`）**：

  | 档 | 组成 | 结果 | 死亡方式 |
  |---|---|---|---|
  | x10 | 55 树 + 61 的 8 个 `lib64` 件 | FAIL | **composer3 HAL 不在进程表**（同表 8 个其它 HAL + `zygote64` + `system_server` 都在） |
  | x3 | 61 全树，vendor 55 | FAIL | **`surfaceflinger` 不在进程表**，dmesg 每 5 s `'surfaceflinger' exited 4 times before boot completed` |
  | x3（续） | 同上 | 设备**整机重启** | `init: Service vold has 'reboot_on_failure' option and failed, shutting down system.`（14:00:14 / 14:00:48 各一次，`uptime` 归零） |

## 缺口 1（b1）：`runtime/bin` 与 `runtime/lib64` 代次不一致 = 加载期 undefined symbol

`android.hardware.graphics.composer3-service.droidloom` 是独立二进制，用 `DT_NEEDED` **动态链** `libdroidloom_{surface_bridge,composer,composer_aidl,syncobj,task_control,denial_ipc}.dylib.so`。
所以「bin 55 + lib64 61」不是运行期错位，而是**加载期 5 个符号找不到** ⇒ HAL 进程 exec 失败 ⇒ SurfaceFlinger 等 composer3 ⇒ 卡 boot phase（user journal 里**没有**错误行，看起来像「静默停」）。

55 bin 在 61 lib64 里缺的 5 个（逐字）：

```
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service12vsync_period
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service14require_config
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service18configured_display
_RNvNtCs6oLwdqr3mrB_23droidloom_composer_aidl7service24configure_refresh_period
_RNvXs3_..._15DenialSinkErrorNtNtCskpDkvhUlXjy_4core3fmt7Display3fmt
```

- **上机前零风险判定**：`bash scripts/droidloom-symbol-matrix.sh --tree <旧树> --tree <新树>`（`--selftest` 正/反例齐全）。
- 四格矩阵：`55bin×55lib64=0`、`61bin×61lib64=0`（两侧自洽）；`55bin×61lib64=5`、`61bin×55lib64=13`。
- 可复用口径：**「整组换」的边界包含 `runtime/bin`**，不是只换几个 dylib。

## 缺口 2（b2a）：61 的 `libgui.so` 不在 Android linker 搜索路径 ⇒ surfaceflinger 强引用解析失败

61 的 `surfaceflinger` 对 `android::gui::droidloom::writeLaneGrant(...)` 是 **`U`（强 undefined）**；55 的 `surfaceflinger` **完全没有这个引用**。
61 的 `runtime/lib64/libgui.so` 确实 `T` 定义它，但**两个版本的 surfaceflinger 都没有 RUNPATH/RPATH**，而 `runtime/lib64` 不在 Android linker 的默认搜索路径 ⇒ 解析到的是 base 分区 `/system/lib64/libgui.so`（该符号定义数 = **0**）：

```
F linker : CANNOT LINK EXECUTABLE "/system/bin/surfaceflinger": cannot locate symbol
"_ZN7android3gui9droidloom14writeLaneGrantERKNS0_20BufferReleaseChannel16ProducerEndpointEijmj"
```

- 取法：`/proc/<cell-init>/root/...` 直接读 cell rootfs（`nsenter -t <init> -m` 后没有 `/bin/sh`/toybox，本轮踩过）。
- x9（55 树 + 61 libgui = PASS）与这里不冲突：55 的 surfaceflinger 不引用该符号。

## 缺口 3（b2b）：~~61 的 vold 失败 ⇒ init `reboot_on_failure` ⇒ 整机重启~~ **作废（2026-12-06）**

> **本缺口结论已推翻**：这三行在 55 健康态的每次 cell 启动都会出现，后果是 **cell 级 init re-exec**，不是主机重启。
> 见 **#853**（`sessions/853-…md`）与 `reports/droidloom-b2a-recipe-override-r33-20261206.md` §3。下面原文保留作沿革。

```
vold: Failed to open default fstab: No such file or directory
vold: Error getting bootctrl v1.0 module.
init: Service vold has 'reboot_on_failure' option and failed, shutting down system.
```

61 image 包比 55 多的唯一顶层件是 `./usr/lib/droidloom/storage/vold`；它与 fstab/bootctrl 失败的关系**未定**。

## 部署面读数（55 态现查，给修法用）

- droidloom 的 6 个 dylib 实际在 cell 的 **`/vendor/lib64/`**（来自 `vendor.raw.img`）；`/vendor/lib64/libgui.so` **不存在**；`/system/lib64/libgui.so` 存在但 `writeLaneGrant` = 0。
- 两版 `surfaceflinger` / `composer3-service` **都没有 RUNPATH/RPATH**；cell 的 `/linkerconfig/*/ld.config.txt` 与 `linker.config.pb` 里也 grep 不到 `runtime/lib64`。
- 已有 bind-mount 先例：`runtime/droidloom-supervisor/src/development.rs:48` 会把 `vendor/lib64/libdroidloom_selinux_compat.so` 覆盖到 `/vendor/lib64/`。⇒ 修法首选「启动 cell 时把 61 的 libgui bind-mount 到 `/system/lib64/libgui.so`」，不要默认往只读的 `/system` 写。

## 处置与纪律

- 本轮已 `--rollback` 回 55 并复验：`release=55` / `runtime/lib64=20` / `Android is ready` / `systemctl --failed=0`。
- **在缺口 2/3 有修法前不要在设备上盲跑 61 档**：它的风险级别是「整机重启循环」，不是「cell 卡住」；历史 061-full 的「静默停」读数很可能就落在这个循环里。
- `/tmp` 是 tmpfs，**重启后物料与脚本全丢**，但 `/root/droidloom-backup-61-*` 备份仍在 ⇒ 回滚只需重新 `scp` 一份 `scripts/droidloom-61-upgrade.sh`。

## 指针

- 报告：`reports/droidloom-b1-composer3-hal-symbol-break-20261206.md`（§1 符号矩阵 / §2 设备实证 / §3 b2a+b2b 原文）
- 工具：`scripts/droidloom-symbol-matrix.sh`
- 取证产物：`out/droidloom-r28-20261206/{ev-x10,ev-x3,x3-sf,symbol-matrix-55-61.txt,evidence-x10.sh,evidence-x3.sh,evidence-x3-sf.sh,rollback-after-reboot.log}`
- 前一条相关坑：#776（`612-droidloom-host-bins-need-matching-runtime.md`，宿主件 ↔ runtime 包代次）与 #850（跨 dylib 按值枚举中段插变体）。
