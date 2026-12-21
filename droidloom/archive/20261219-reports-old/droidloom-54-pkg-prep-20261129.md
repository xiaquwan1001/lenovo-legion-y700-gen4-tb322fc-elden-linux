# droidloom 54 整包上机备料（2026-11-29，主机侧 lane）

**一句话：两个上游包已解包到 `build/droidloom-54-pkgs/`，包内 9+1 个宿主件与我们 8 个带补丁编件**全部不同**（上游 CI 编 vs 本地补丁编，属预期内差异但范围比预期大）；54 runtime 包 `package.json release:54` 齐全，54 image 包带全新 1 G `vendor.raw.img`（可写层，覆盖 = app 安装物清零）。升级/回滚脚本 `scripts/droidloom-54-upgrade.sh` 已就绪（`sh -n` 过），等父代理上机执行。**

## 0. 包清单（解包实况）

源包（`~/elden-cache/out/droidloom-54-pkgs/`，sha 全串见该目录 `sha256sum`）：

| 包 | 解包到 | 文件数 | 解包总字节 | 顶层 |
|---|---|---|---|---|
| `droidloom-runtime-0.1.0-54-aarch64.pkg.tar.zst`（sha `de387aaf…66c651`） | `build/droidloom-54-pkgs/runtime/` | 402 | 34,566,584（≈33 MB） | `usr/bin`（9 件，29.7 MB）+ `usr/lib/droidloom/droidloom-package-helper` + `usr/lib/systemd/{system,user}` + `usr/share/droidloom/package.json` + libalpm hooks/polkit/doc/licenses |
| `droidloom-image-0.1.0-54-aarch64.pkg.tar.zst`（sha `a012ed42…79043f`） | `build/droidloom-54-pkgs/image/` | 251 | 1,198,596,120（≈1.12 GiB） | `usr/lib/droidloom/images/images/vendor.raw.img`（**1,073,741,824 B**）+ `usr/lib/droidloom/runtime/`（117.6 MB：framework/services.jar 34.3 MB、bin/surfaceflinger、lib64、oat、etc/init、compat、storage/vold 等）+ licenses。**无 `usr/bin`** |

runtime 包 `usr/share/droidloom/package.json` = `{"architecture":"aarch64","release":54,"version":"0.1.0"}`；并带 libalpm hooks（upgrade 前自动停 droidloom——我们脚本手动做同样动作，不走 pacman）。

### input protocol 版本证据

- **宿主侧（我方源码）**：`build/droidloom-54-src/graphics/droidloom-input-protocol/src/lib.rs` = `PROTOCOL_MAJOR: u16 = 9`（52 侧同文件 = 8，即 ABI 8 vs 9 的真因，见 `archive/20261219-reports-old/droidloom-54-device-window-20261129.md`）。
- **包内宿主件**：`strings runtime/usr/bin/droidloom-wayland` 可见 `native input wire ABI `、`DROIDLOOM_DIRECT_INPUT_ABI=1` 等格式串，但数值是运行期打包，**二进制不可直读出版本号**。
- **Android 对端（image 包 `runtime/framework/services.jar` + oat）**：解 jar 抽 dex 后 grep `wire`/`PROTOCOL` 均无 droidloom 输入协议常量命中（odex/vdex 亦无明文）——**二进制不可直读**。对端代次的可用证据 = 该 runtime 与 release-54 宿主件同包发布（上游 release 资产成对）+ 包元数据 `release:54`；装机后由判据 1/3（`droidloomctl status` ready、journal 无 `ABI`）实证。

## 1. 件对比：包内宿主件 vs 我方补丁编件（sha256 前 12 位）

对照物：`build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/`（未改动）。包内位置 = runtime 包 `usr/bin/`（package-helper 在 `usr/lib/droidloom/`）。image 包无 `usr/bin`，不参与对比。

| 件 | 包内 | 我方补丁件 | 结论 |
|---|---|---|---|
| droidloom-wayland | `9f5e12db54b7` | `ab19b24b21cf`（= report 里的 54 实测件） | **不同** |
| droidloom-audio | `a9f10f4e9641` | `8b28521c13b5` | **不同** |
| droidloom-devices | `e820cc091c01` | `a61a8a2d9d7c` | **不同** |
| droidloom-gpu-server | `4e001cd560ca` | `0f352368f3fa` | **不同** |
| droidloomd | `7b3a132cebab` | `c2e50dbcc0e0` | **不同** |
| droidloom-supervisor | `ccfd68dc90e0` | `6de3bc275781` | **不同** |
| droidloomctl | `fe82db14cb63` | `45d7c957fad9` | **不同** |
| droidloom-package-helper | `f2d6e5ca1ab2` | `43d78a56798d` | **不同** |

**8/8 全不同**，无一相同。任务预期「wayland/droidloomd/package-helper 不同 = 我方补丁」只对了一半：包内件是上游 CI 整批编的（与其 release 资产同源），我方 8 件是本地补丁重编（补丁集不同 + 编译环境不同），所以整批不同是正常的。**含义：上机必须用我方 8 件（保留补丁行为），package-helper 用包内件（我方无补丁需求）**——脚本已按此口径。

## 2. 升级 / 回滚步骤（脚本自动化）

`scripts/droidloom-54-upgrade.sh`（POSIX sh，root，设备上执行；父代理先把物料 scp 到设备 `/tmp/droidloom-54/`：`runtime/`、`image/` 两个解包目录 + `host-bins/` = 我方 8 件）。

- `--dry-run`（默认）：只打印步骤与物料检查，不动系统。
- `--apply`：① 停 cell（`systemctl --user stop droidloom.service`）② 停 `droidloomd.service` ③ 备份现役 `runtime/images/package-helper/package.json + 8 宿主件` → `/root/droidloom-backup-54-<时间戳>/`（含 SHA256SUMS；上轮 52 备份 `/root/droidloom-backup-20261129-54/` 仍在，是二次回退点）④ cp -a 装 54 runtime + images + package.json ⑤ install 我方 8 件 + 包内 package-helper ⑥ 起 droidloomd + cell，等 25 s ⑦ 七判据。
- `--rollback`：取**最新** `droidloom-backup-54-*`，整批还原（runtime/images/package.json/9 件）+ 重启 + 自检。
- **判据（任一失败自动 rollback）**：① `droidloomctl status` 含 ready ② `adb devices` 有 `10.177.0.2` ③ journal（sys+user，近 40 行）无 `ABI|error` ④ `systemctl --failed` 空 ⑤ `/usr/share/droidloom/package.json` `release:54` ⑥ `ps -eo comm` 有 `droidloom-wayland` ⑦ `grim` 截屏 >60 KB（以 xuqianhui 跑，`XDG_RUNTIME_DIR=/run/user/1001`）。

## 3. 数据面影响评估（用户已裁决：安卓侧无用户数据，可不备份数据）

- **`images/vendor.raw.img`（1 GiB，包内新件）是可写层**：droidloom 把它当 Android 的 vendor 可写 overlay 挂载；替换 = 覆盖整个文件，**里面所有运行期改动（用户装的 app、app 数据、system 配置改写、修过的权限）全部消失**。用户已确认无用户数据 ⇒ 可直接换。
- **`images/` 其余（system.img / product.img / system_ext.img 等只读系统镜像）**：包内本 image 包只带 `vendor.raw.img` 一个（解包实况）；脚本用 `cp -a image/usr/lib/droidloom/.` 只覆盖包里有的文件，不删现有其他镜像，52 的 system/product/system_ext 保留。
- **`storage/`**：现役设备侧 storage（≈1.1 M）不在包内，`cp -a` 不触碰；cell 内 userdata 分区也不受影响。
- 回滚恢复的是整个 `images/` 目录（含 vendor.raw.img），app 侧数据在「升级后新装的东西」回滚后同样消失——符合「无用户数据」前提。

## 4. 风险

1. 判据 7 的 grim 依赖 xuqianhui 的图形会话；若 Wayland socket 路径不同会误报 FAIL → 触发回滚（安全方向，最多白折腾一轮；父代理上机时可先手工验一次 grim 再 `--apply`）。
2. package-helper 用包内件，与 libalpm hooks 配套；我们手动 install，hooks 不执行，`before-upgrade`/`after-install` 的副作用（如 polkit/桌面集成）需上机后 `droidloomctl status` 兜底确认。
3. ABI 判据在装机前只能靠「同 release 成对」推断，无法从 54 image 的 dex 直读对端版本；若上机仍出 `ABI 8 != 9`，说明上游 54 image 与宿主件不同代——立即 rollback 并回报。

## 5. 结论

- 包清单/件对比/脚本/评估齐备：`/home/xuqianhui/y700-elden/build/droidloom-54-pkgs/{runtime,image}/`、`/home/xuqianhui/y700-elden/scripts/droidloom-54-upgrade.sh`、本报告。
- 验证：`sh -n /home/xuqianhui/y700-elden/scripts/droidloom-54-upgrade.sh`；`sh /home/xuqianhui/y700-elden/scripts/droidloom-54-upgrade.sh --dry-run`（主机侧 dry-run 正常打印）；sha 对比命令见 §1（逐件 `sha256sum`）。
- 下一步（父代理）：scp 物料到设备 `/tmp/droidloom-54/` → 设备上先手工 grim 试判据 7 → `--apply`，失败走自动/手动 `--rollback`。
