# T57 单键实验（第十九轮 lane a）：只改 `ro.product.name` ⇒ **阴性**，属性面这条键被削弱

> 2026-12-05 14:55:36 – 15:11:31 CST。设备锁 = `scripts/lib-device-lock.sh`（fd 9，整笔持有，`/tmp/elden-device-root_192_168_7_1.lock`），窗口 **14:55:36 → 15:11:31**，收尾 `device-lock.sh --status` = `free`。
> 入口 `ssh elden` → `adb -s 10.177.0.2:5555`（全程带 `-s`；`MDX5T…` 未触碰）。零分区/零槽位写入；未 `pm clear`、未重装；未 commit。
> 前置 = `reports/limbus-t57-next-20261205.md` §4（单变量实验设计）、`TASKS/next/T57.md` 末节、`.pi/plans/2026-12-05-第十九轮-.../PLAN.md` §2 lane a。

## §0 结论先行（一行）

**前置门先过（`resolve-activity` 正常解析到 `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`），只改 `ro.product.name` 一个源变量（`bind_product_properties()` 末尾一行）后：`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`、launch 后 **存活 1.1 s** 即被 `E AppSealing: Kill Process [20059]` 杀，`Kill Process` 计数 = 2（与改前基线同值）⇒ 该单键**不影响** AppSealing 的 root 判定；回滚后阴性对照仍杀（`Root_Detection=1` / 20059 / 79 ms）。**

结论方向：**属性面削弱（此键不是判据）**，不是「属性面整体定罪/否证」——单键矩阵剩余项（`ro.build.fingerprint` 前两段 / `ro.build.flavor` / `ro.product.device`）本轮未做。

## §1 前置门（必须先过，实测原文）

```
$ ssh elden "adb -s 10.177.0.2:5555 shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany"
priority=0 preferredOrder=0 match=0x108000 specificIndex=-1 isDefault=false
com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity
# rc=0
```

- 时间 = 2026-12-05 14:56:16 CST（**改动前**），AOSP `ActivityInfo` 行给出具体组件名，不是 `No activity found` ⇒ 门过，允许动键。
- 改键后**再验一次**（门 1，15:05:46）：同样输出 `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` ⇒ 本键不触发上次那种 PM 层不可解析的副作用。
- 原始件：`out/limbus-singlekey-20261205/00-pregate-resolve-activity.txt`、`42-gate1-resolve-activity-after.txt`。

## §2 改动（1 个源变量，diff 全文 7 行）

源码树 = `build/droidloom-54-src`（= 在役件的同一棵树）。编译前先打回 `patches/local/droidloom-r1-mounts-20261130/`（在役二进制 `0f175d5c…` **已含** R1 mounts 补丁，重新打上以保证 delta 只有本补丁），并**验证了可复现性**：打完 R1 直接编译 → `0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`，与在役件 sha 逐字节相同（`30-build-shas.txt`）。

改动位置：`runtime/droidloom-supervisor/src/development.rs` `bind_product_properties()`（改后行 2378–2390）。

```diff
@@ -2378,6 +2378,13 @@
     let properties = crate::identity::product_properties(&properties, &crate::identity::host());
     let properties = crate::app_properties::product_properties(&properties);
     let properties = spec.graphics_backend.product_properties(&properties);
+    // T57 single-key experiment: define ro.product.name so init's derivation from
+    // ro.product.<partition>.name leaves it alone; no other key changes.
+    let mut properties = properties;
+    if !properties.ends_with('\n') {
+        properties.push('\n');
+    }
+    properties.push_str("ro.product.name=elden\n");
     let source = spec.runtime_dir.join("android-product.prop");
```

- 补丁留档：`patches-userland/droidloom-single-key-product-name-20261205/0001-ro-product-name-elden.patch`（+ `README.md` 说明机制/回退）；副本 `out/limbus-singlekey-20261205/single-key-product-name.diff`。
- **机制（为什么是追加一行）**：cell 的 `/product/etc/build.prop` 是 supervisor 生成的 bind 源，里面**只有** `ro.product.product.name`，`ro.product.name` 是 init 从 `ro.product.<partition>.name` **派生**出来的；在生成文件末尾显式定义该键即可让派生跳过，且不必碰其它键。
- 产物：`droidloom-supervisor` 3 164 888 B，sha256 `adb0c7c9c71182ffcc43438fd9b8fcfa28aedc7d7b36416441ef727f1247a68a`，max GLIBC 2.39，`strings | grep -c 'ro.product.name=elden'` = 1。
- **必须同时换 `/usr/bin/droidloom-supervisor`**（cell 入口真身，PITFALLS #798），`droidloomd` 未变（sha 仍 `2f44f1b0…`）。

## §3 getprop 改前 / 改后（同一 cell，重启后读数）

改前（`10-getprop-before.txt`，668 行）：

```
[ro.product.name]: [aosp_cf_arm64_only_phone]
[ro.product.product.name]: [aosp_cf_arm64_only_phone]
[ro.build.fingerprint]: [Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys]
```

改后（`40-getprop-after.txt`，669 行）：

```
[ro.product.name]: [elden]
[ro.product.product.name]: [aosp_cf_arm64_only_phone]
[ro.build.fingerprint]: [Lenovo/elden/droidloom:17/CP2A.260605.016/15885347:user/release-keys]
```

全量 diff **剔除重启噪声**后（`43-getprop-stable-diff.txt`，滤掉 `init.svc*`/`ro.boottime*`/`crashrecovery*`/`persist.sys.boot.reason.history`/`ro.runtime.firstboot`/`sys.system_server.start*`/`statsd.config*`）只剩两行：

```
< [ro.build.fingerprint]: [Lenovo/aosp_cf_arm64_only_phone/droidloom:17/...]
> [ro.build.fingerprint]: [Lenovo/elden/droidloom:17/...]
< [ro.product.name]: [aosp_cf_arm64_only_phone]
> [ro.product.name]: [elden]
```

⇒ **源级变量 = 1 行**（`ro.product.name`）；`ro.build.fingerprint` 的第 2 段是 init 的 `property_derive_build_fingerprint()` 用 `ro.product.name` **自动重算**的派生键，不是第二条改动，也无法单独抑制（同一行改动的必然后果，已在结论里作为残余混淆项登记）。`ro.product.product.name` / `ro.product.device` / `ro.product.model` / `ro.build.flavor` **均未变**。

## §4 判据三件（改键后一次 launch，`50-judge-launch.txt` / `51-hkr-after.txt`）

| 判据 | 要求 | 实测 |
|---|---|---|
| `.hkr` `Root_Detection` | 翻 0 才算阳性 | **仍 = 1**（新件 `2026-12-05AM070604.hkr`，`ErrCode=20059`，`hackingDetectedTimeFromLaunch=82`） |
| 进程存活 | >60 s | **存活 1.1 s**（launch 15:06:03，kill 07:06:04.189 = CST 15:06:04.189；t+5/t+15/t+35/t+70 四次 `pidof` 全空） |
| `E AppSealing: Kill Process` 计数 | 0 才算阳性 | **2 条**（07:06:04.189 pid 1724、07:06:14.681 pid 1938，全程 `[20059]`） |

改前基线（同机同日、未换件，`20-baseline-launch.txt` / `21-hkr-baseline.txt`）：`Root_Detection=1` / `ErrCode=20059` / `hackingDetectedTimeFromLaunch=42`、`Kill Process` 计数 **2**、t+70 `pidof` 空。

⇒ 改前/改后**逐项同值**：`Root_Detection` 1 → 1，kill 计数 2 → 2，存活秒数 1–2 s 量级。**该键不改变判定**。

## §5 阴性对照（回滚后用同一 cell 复跑）

回滚部署完成、`droidloomctl status` = `Android is ready` 后立刻 launch 一次：

```
$ ssh elden "adb -s 10.177.0.2:5555 shell getprop ro.product.name"   → aosp_cf_arm64_only_phone
$ ssh elden "adb -s 10.177.0.2:5555 shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany"
    → com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity
$ droidloomctl launch com.ProjectMoon.LimbusCompany  → task=143
Kill Process 计数 = 2（07:08:27.084 pid 1618、07:08:37.581 pid 1832，均 [20059]）
最新 full .hkr（2026-12-05AM070827.hkr）：Root_Detection$%^1 / ErrCode$%^20059 / hackingDetectedTimeFromLaunch$%^79
t+10 pidof = 1832 1849；t+40 / t+70 = empty
```

**阴性对照成立**：回滚该键后仍被 kill（20059），且 `.hkr` 结论位与改键时逐项相同 ⇒ 判定链与本键无关，同时证明「改后仍 kill」不是环境坏掉造成的假阴性。

配套说明：基线那条 launch 与改后那条 launch 的 `Kill Process` 都是 2 条（两次独立 AppSealing 进程，间隔约 10 s，历史基线报告记为 3 条——窗口/进程数差异，不影响「非 0 且 20059」这一判据方向）。宿主侧另有一个无人值守会话（`pi-auto-limbus-auto`，另一仓 `limbus-auto`）在跑，可能偶发并发 launch；本次判据以**本轮 `droidloomctl launch` 打印的 task 号 + 紧随其后的 kill 行时间戳**对齐，未见与本轮读数冲突的第三个进程。

## §6 回滚（逐字节）与核实

| 项 | 值 |
|---|---|
| 在役（= 回滚目标，改前）`/usr/bin/droidloom-supervisor` | `0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`，3 164 608 B |
| 实验件 | `adb0c7c9c71182ffcc43438fd9b8fcfa28aedc7d7b36416441ef727f1247a68a`，3 164 888 B |
| 回滚后实测 | `0f175d5c…`（与备份 `0f175d5c…` 逐字节相同），`droidloomd` 全程未动 = `2f44f1b0…` |
| 备份目录（设备侧） | `/root/droidloom-singlekey-backup-20261205/{droidloomd,droidloom-supervisor}` |
| 源码树 | `development.rs` 还原为 `246aac33c8ec32bbbde07c0f927ed1cb1f8eaa7842660a50c4e8b37631bce7e3`（= 改动前 sha），`grep -c 'ro.product.name=elden'` = 0，`git status --porcelain` 与开工时同（7 M + 1 ??，全是既有本地补丁集） |
| cell 态 | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`getprop ro.product.name` 回 `aosp_cf_arm64_only_phone`，`ro.build.fingerprint` 回 `Lenovo/aosp_cf…/droidloom:17/…`；`resolve-activity` 正常 |

**一条命令级回滚路径**（在役件已回，若再部署实验件后需回退）：

```sh
ssh elden 'systemctl --user stop droidloom.service' && \
ssh elden-root 'install -m755 /root/droidloom-singlekey-backup-20261205/droidloom-supervisor /usr/bin/droidloom-supervisor' && \
ssh elden 'systemctl --user start droidloom.service'
# 源码：cp -a patches/local/droidloom-r1-mounts-20261130/development.rs.orig \
#         build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs
```

原始件：`32-deploy.txt`、`60-rollback-deploy.txt`、`61-getprop-rollback.txt`、`62-rollback-verify.txt`、`80-final-state.txt`、`31-device-backup.txt`。

## §7 执行时间线（锁内串行）

| 时刻 (CST) | 动作 | 件 |
|---|---|---|
| 14:55:36 | 持设备锁（`hold-device-lock.sh`，flock fd 9） | `lock-window.txt` |
| 14:56:16 | 前置门 `resolve-activity` = 可解析 | `00-…` |
| 14:58:xx | 改前基线：getprop 668 键 + 最新 `.hkr` | `10-…`/`12-…` |
| 15:00:57 | 基线 launch（阴性基线）：kill 2、`Root_Detection=1` | `20-…`/`21-…` |
| 15:02:5x | 打 R1 → 编译 → sha 复现在役件 `0f175d5c…` | `30-…` |
| 15:04:5x | 加单键 → 编译 → `adb0c7c9…`；设备侧备份两件 | `30-…`/`31-…` |
| 15:05:07 | 停 droidloom → `install` 新 supervisor → 起 | `32-…`/`33-…` |
| 15:05:46 | 门 1：getprop = `elden`、`resolve-activity` 仍可解析 | `40-…`/`42-…` |
| 15:06:03 | 判据 launch：kill 2、存活 1.1 s、`.hkr` `Root_Detection=1` | `50-…`/`51-…` |
| 15:07:58 | 回滚部署（`0f175d5c…`）+ 起 cell | `60-…` |
| 15:08:16 | 回滚复核：getprop 回基线、`resolve-activity` 正常 | `62-…` |
| 15:08:26 | 阴性对照 launch：仍 kill（20059 / 79 ms） | `70-…`/`71-…` |
| 15:11:09 | 收尾态：两件 sha = 在役、cell ready | `80-…` |
| 15:11:31 | 释放设备锁（`device-lock.sh --status` = free） | `lock-window.txt` |

## §8 残余与不确定性

1. **派生键混淆**：`ro.build.fingerprint` 第 2 段随 `ro.product.name` 自动变化（init 行为）。若 AppSealing 恰好只读 fingerprint，本轮的「阴性」同时也覆盖了「fingerprint 第 2 段 = elden」这一变体——但**不覆盖** fingerprint 的第 1/3 段（`Lenovo`/`droidloom`）与 `ro.product.device`/`ro.build.flavor`。
2. **单键矩阵未走完**：本轮仅此一键。按 `reports/limbus-t57-next-20261205.md` §4 矩阵，后续候选依次为 `ro.build.fingerprint` 前两段、`ro.build.flavor`、`ro.product.device`；每键都须先过 `resolve-activity` 门。
3. **并发干扰**：宿主有另一无人值守会话（`limbus-auto` 仓）在跑，可能并发 launch limbus；本轮三条 launch 的 kill 行时间戳与本轮 task 号一一对齐，未发现第三条读数混入，但判据窗口不能排除外部 launch 的偶发叠加。
4. **单次采样**：每态只 launch 一次（历史 23/23 稳定复现同一判定，采样成本按 PLAN 控制）；若要统计口径需再跑 3 次。
5. `Kill Process` 计数历史基线记 3 条、本轮两态各 2 条：计数依赖 logcat 窗口与进程数（每次 launch 会出现主进程 + 一次 `ip_service` 侧进程），判据方向（>0 且 `[20059]`）不受影响，但**不要**把「2」当绝对基线。

## §9 证据件清单（`out/limbus-singlekey-20261205/`）

| 件 | 内容 |
|---|---|
| `00-pregate-resolve-activity.txt` / `42-gate1-resolve-activity-after.txt` | 前置门 / 门 1 的 `resolve-activity` 原文 |
| `10-getprop-before.txt` / `40-getprop-after.txt` / `41-getprop-diff.txt` / `43-getprop-stable-diff.txt` / `61-getprop-rollback.txt` | getprop 改前/改后/全量 diff/剔噪 diff/回滚后 |
| `12-hkr-before-051918.txt` / `21-hkr-baseline.txt` / `51-hkr-after.txt` / `71-hkr-negative-control.txt` | `.hkr` 改前、基线、改后、阴性对照原文 |
| `20-baseline-launch.txt` / `50-judge-launch.txt` / `70-negative-control-launch.txt` | 三次 launch 的 pidof/kill 计数/`AppSealing` 日志 |
| `30-build-shas.txt` / `single-key-product-name.diff` / `src/development.rs.after` / `droidloom-supervisor-ro-product-name-elden` | 编译产物 sha、diff、改后源码、实验件二进制 |
| `31-device-backup.txt` / `32-deploy.txt` / `33-cell-ready.txt` / `60-rollback-deploy.txt` / `62-rollback-verify.txt` / `80-final-state.txt` | 备份、部署、cell ready、回滚、收尾态 |
| `01-deployed-binaries.txt` / `02-cell-product-buildprop-grep.txt` / `11-hkr-before-listing.txt` / `52-hkr-after-listing.txt` | 在役件 sha / cell 侧 `product/etc/build.prop` 里 `ro.product.*` 行 / `.hkr` 目录列举 |
| `hold-device-lock.sh` / `lock-window.txt` / `lock-holder.log` / `lock.release` | 设备锁持有脚本、时间窗、日志、释放标记 |
