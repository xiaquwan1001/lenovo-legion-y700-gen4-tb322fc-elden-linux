# droidloom 66 → v0.1.0-67 升级上机 · 第一百二十八轮（2026-12-17）

> 设备 = 本机平板 TB322FC/elden（`root@192.168.7.1`），cell = `adb -s 10.177.0.2:5555`（P40 他人机零写）。
> 整笔设备动作持 `scripts/device-lock.sh`；依据 = 用户口径「跟上上游最新即可」+ 设备写授权默认开（`.pi/AGENT-OPS.md` §1）。
> 原始读数：`out/droidloom-67/{before,after}-baseline.txt`、`02-stage.txt`、`03-dryrun.txt`、`04-apply.txt`、`build.log`。

## 0 结论

| 项 | 读数 |
|---|---|
| 升级结果 | ✅ **PASS**：`APPLY_RC=0`、八判据 **8/8 PASS**、**未触发回滚** |
| 设备现态 | `release=67`、`systemctl --failed` = 0、`droidloomctl status` → **Android is ready**、`adb 10.177.0.2:5555` = device |
| 宿主件生效 | 设备 `/usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}` 与 `out/droidloom-67/runtime-bins/SHA256SUMS` 逐字节相等（`0838a0f3…` / `95bc2bc5…` / `04da4fb7…`）⇒ local `0002`(held)+`0003`(key_target) 在 67 生效 |
| 复位 | 升级窗口内 `boot_id` 不变（`e5ad3b01-b223-4e9d-b2d5-69076c15eff5`，phase log 全窗同值） |
| 备份 | `/root/droidloom-backup-67-20261217-203627`（15 项；`droidloom*` 共 10 件 ⇒ `PITFALLS #913` 全量备份在位） |
| 回滚 | 未触发（rc=1 才自动回滚）；回滚入口 = `sh /tmp/droidloom-67/droidloom-67-upgrade.sh --rollback` |

## 1 备件（宿主侧，零设备写）

| 项 | 读数 |
|---|---|
| 上游 release/tag | `v0.1.0-67` = `7fc42b50a3d3395e761d0786dc3d0cc9d4268b0b`（2026-12-17T09:51:14Z） |
| aarch64 包 | `droidloom-image-0.1.0-67-aarch64.pkg.tar.zst` 69 424 686 B sha256 `f46a4769…8a8b`；`droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst` 12 058 391 B sha256 `92ffbc8b…9559`（与 GitHub asset digest 一致） |
| 源码件 | `out/droidloom-67/dl/droidloom-source-0.1.0-67.tar.gz`（4 399 611 B，`git archive v0.1.0-67`） |
| 重打件 | `patches/local/droidloom-67/{0002,0003}.patch`（树 `build/droidloom-67-src` = v0.1.0-67 + 两件；`text_input.rs +63/−2`、`main.rs +12/−2`） |
| 编译 | `out/droidloom-67/build.sh` → `cargo build --release --locked` rc=0（19.09 s，`CARGO_TARGET_DIR=build/droidloom-target-cache`）；3 件 aarch64、max **GLIBC_2.39** ≤ 设备 2.41 |
| 符号面 | `TextInput::update` 0xb98（66 为 0xb1c）、`press_key` 0x300 / `repeat_key` 0x1f8 / `release_key` 0x1f4（0003 内联，无独立 `key_target` 符号） |
| 升级脚本 | `scripts/droidloom-67-upgrade.sh`（自 66 逐字派生，只改代次标识；`sh -n` rc=0、`--selftest` **13/13 PASS**、`--check` rc=0、`--bogus` rc=2） |
| `PITFALLS #913` 三处 | 全量备份 / 装后非空不变量 / 回滚全量恢复 —— 与 66 脚本同源，复核在位 |

## 2 上机（持 `device-lock`）

| 时刻 (UTC) | 事件 |
|---|---|
| 12:36:07 | `collect.sh before`（release 66，三件 sha = 66 期） |
| 12:36:26 | 物料下发 + 解包 sha 核验 + 设备侧 dry-run `DRYRUN_RC=0`（helper 67 官方件 runuser 形态命中） |
| 12:36:27 | `apply:stop_all` → `apply:backup`（`/root/droidloom-backup-67-20261217-203627`） |
| 12:36:30 | `apply:install`（67 官方 `/usr/bin` 全量 → 3 件 host-bins → helper 双路径）→ `apply:merge_overrides`（`cell.json` 已与 recipe 一致，diff=0） |
| 12:36:31 | `apply:start_all`：第 0 s ctl 单绿（#854 陈旧态嫌疑）→ **第 5 s journal 主信号绿** |
| 12:36:46 | `apply:check_all`：八判据 **8/8 PASS**；`APPLY_RC=0` |
| 12:36:49 | `collect.sh after` |

## 3 五项基线（升级前后）

| # | 项 | 66 | 67 | 判读 |
|---|---|---|---|---|
| 1 | framework 服务数 | 275 | **276** | +1（67 UnifiedPush / 后台开关新服务面） |
| 2 | `am start -W` Settings | `Status: ok` / `TotalTime: 124` | `Status: ok` / `TotalTime: 143` | 单次样本不作性能结论 |
| 3 | DRM 三处 | features 0 / plugins 不存在 / 仅 clearkey、`media.drm` Can't find | 逐项相同 | 不变 |
| 4 | 相机设备数 | 1 | 1 | 桩 unit active+enabled 跨代仍成立 |
| 5 | 传感器 | 3 h/w sensors | 3 | 同 |
| 附 | `/usr/bin/droidloom*` | 10 件非空 | 10 件非空、0 个 0 字节 | ✅ |
| 附 | failed units / adb | 0 / device | 0 / device | ✅ |

## 4 未做 / 边界

- **未做真人敲键验收**（0002 长按/连续退格、0003 键路由）：只有产物级判据（设备件 sha 与编译件逐字节相等 + 符号面 + `git apply`）。
- **未跑 `cargo test`**、未跑 `scripts/device-regression.sh` 全量。
- **T110 台账判词不变**（retire 15 / keep 7 / unknown 0；见 `TASKS/next/T110.md` r127 段与 r128 段）。
- **aarch64 base 仍 49**（#112 by design）；本轮只升 runtime/image 面。
- **a 槽 E-A（EDL 只读 misc/logfs）仍需批准**，本轮未碰设备槽位/未 EDL/未 fastboot。

## 5 最小复现

```sh
# 宿主备件
git -C out/droidloom-r127-20261217/upstream.git archive v0.1.0-67 | tar -x -C build/droidloom-67-src
cd build/droidloom-67-src && git apply /home/xuqianhui/y700-elden/patches/local/droidloom-67/0002-*.patch /home/xuqianhui/y700-elden/patches/local/droidloom-67/0003-*.patch
bash /home/xuqianhui/y700-elden/out/droidloom-67/build.sh
# 上机（整笔持锁）
scripts/device-lock.sh -w 300 bash out/droidloom-67/collect.sh before
scripts/device-lock.sh -w 900 bash out/droidloom-67/stage-and-apply.sh
scripts/device-lock.sh -w 300 bash out/droidloom-67/collect.sh after
```
