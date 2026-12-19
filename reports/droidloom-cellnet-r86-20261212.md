# droidloom cell 出网单元失败 · 定因（第八十六轮 lane P2，2026-12-12，设备只读）

> 任务书 = `.pi/plans/2026-12-12-r86/PLAN.md`（lane P 的追加单）；起于 `reports/device-r86-20261212.md` §1 的
> `systemctl --failed` = `droidloom-cell-net.service`（`Result=timeout`、`ExecMainStatus=15`、退出时刻 09:24:25）。
> **零设备写**（无 restart/stop、无 nft、无 unit 修改、无唤醒）；短读批次各持一次 `scripts/device-lock.sh`（起手/收工均 free）。
> 子代理在写报告前模型流 502 断掉；**本报告由 L0 依据其落盘证据补写**（原始件 `out/droidloom-cellnet-r86/01..04`）。

## 0 结论（两条独立缺陷，不是同一件事）

| # | 判词 | 判据 |
|---|---|---|
| ① **主因 = 内核没有 binder（G2 阻断级）** | 当前在役内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（vk205）**没有 binderfs / binder 设备** ⇒ droidloom cell **根本起不来** ⇒ 一切 cell 侧判据（含出网）不成立 | 设备侧：`dmesg` 在 8.08 s / 8.79 s 两行 `[init] WARNING: binderfs unavailable (Waydroid will fail)`；`/dev/binderfs` 空目录、`/sys/fs/binderfs` 不存在、`ls /dev/binder*` 无命中；`droidloomd` 日志 `the kernel has no binderfs and no binder device; Droidloom needs the binder_linux module, loaded with devices=binder,hwbinder,vndbinder` + `modprobe binder_linux: Module … not found`（6 次）；`modinfo binder_linux` = No such file；`/lib/modules/<3 个版本>/` 里 `find -name 'binder*'` 全 0 |
| | **决定性证据（主机侧）** | `~/elden-cache/wt/lts-74/.config`（vk205 的构建树）`grep -cE '^CONFIG_ANDROID'` = **0** |
| | **真因（2026-12-12 14:5x 追查修正，覆盖上一条的「配置丢了」读法）** | **上游 7.4 已经删掉了 C binder 驱动**：该树 `drivers/android/Kconfig` 只有 `ANDROID_BINDER_IPC_RUST`（`depends on MMU/NET/RUST`），`drivers/android/Makefile` 只有 `obj-$(CONFIG_ANDROID_BINDER_IPC_RUST) += binder/`，`drivers/android/binder/` 是 **Rust 实现**；全树 `config ANDROID_BINDER_IPC$` **0 命中**。⇒ vk205 没 binder 不是「S2 构建把配置丢了」，而是 **S2 配置没开 RUST，而 C binder 已不存在**；7.3.x 线（`patches/config-daily-c1`）仍是 C binder 三行 =y |
| ② **次因 = cell-net 自己的超时预算被 `runuser` 放大 26.8×** | unit `TimeoutStartSec=480` 而脚本名义预算 300 s + 每 5 s 一迭代；实测**每次 5 s 预算耗 133–134 s 挂钟**（全部卡在 `runuser` 调 `adb_run`），脚本自己的进度只走到 25 s/300 s 就被 systemd SIGTERM ⇒ 它**永远到不了**自己的 300 s 边界，失败形态恒为 `timeout` | boot −1：`09:15:59 Starting` → `09:24:25 start operation timed out. Terminating.` = 506 s；`runuser[6620] 09:16:43→09:18:56`（133 s）、`[9316] 09:19:01→09:21:15`（134 s）、`[12232] 09:21:20→09:23:34`（134 s）；本 boot 活体同形：`runuser[6189] 14:00:38 → 14:32:52`（**32 min**） |

**排除**：「这是已知的 cell 无网（SSID 永久禁用 + DHCP responder 硬编码 DNS）同类」—— **不成立**。
boot −1 的日志里**没有一行** nft / DNS / connect-network 记录：脚本在 step 1（等 cell adb 端点）就死了，
DNS/SSID 那套判据本轮根本没被触及。

## 1 场景还原（boot −1，14:00 之后的当前 boot 同形）

1. `droidloomd` 起 cell 失败（binder 缺失），`10.177.0.2:5555` 永不就绪；
2. `droidloom-cell-net.service` 的 step 1 反复探 `10.177.0.2:5555`，每次探针走 `runuser -u xuqianhui1001 -- adb …`；
   cell 不在时该调用阻塞 133 s 起（本 boot 32 min），5 s 睡都排在它后面；
3. systemd 到 480 s 强杀（`TimeoutStartFailureMode=terminate`）⇒ `Result=timeout`、`ExecMainStatus=15`；
4. 旁证：`droidloom-applications` 每 2 s 打 `subscription deferred: … Android cell is not running`。

**小结**：`droidloom-cell-net` 的 FAIL 是 **binder 缺失的下游症状**；修 binder 之后它未必仍然失败，但它的
「5 s 预算被放大 26.8×」是独立缺陷（cell 在半死态时会重新暴露）。

## 2 影响面（G2 口径）

- **droidloom 全链在 vk205 上不可用**（cell 起不来）⇒ `reports/droidloom-64-prep-20261212.md` 的「64 上机」在修 binder 前**没有判别力**（会必然复现 61 那次 `waiting for Android's property service`）。
- 与 `TASKS/HUMAN.md` **H48** 的关系：H48 的「取证跑一次 64」应**排在 binder 修复之后**；否则拿到的只是 binder 缺失的下游症状。
- Waydroid 同样受影响（dmesg 那句是 init 打给它的）。

## 3 处置（**用户 2026-12-12 裁定：不回搬 C binder，立项跟进 Rust binder** ⇒ `TASKS/next/T130.md`）

| 步 | 动作 | 状态 / 判据 |
|---|---|---|
| R1 工具链 | `make rustavailable` | ✅ **rc=0 且 `Rust is available!`**（已装 `bindgen 0.72.1`；`rustup component add rust-src`） |
| R2 配置真生效 | `patches/config-s2-rust-binder-20261212.fragment`（`CONFIG_RUST=y` + `CONFIG_ANDROID_BINDER_IPC_RUST=y` + `CONFIG_ANDROID_BINDER_DEVICES`） | ✅（**重做**）首次用 `apply-kernel-fragment.sh` 得到 rc=0 + 「3/3 符号一致」，但那份 `.config` 已是 **x86**（只查片段符号 ⇒ 假绿，`PITFALLS #911`）；**可靠做法**：`scripts/config` 改副本 → `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- make KCONFIG_CONFIG=… olddefconfig` → 回写；判据 = 首行 `Linux/arm64` + `CONFIG_{ARM64,ARCH_QCOM,DRM_MSM,RUST,ANDROID_BINDER_IPC_RUST}=y` 共 4/4（现测 4/4）；**负例**：副本关掉 `CONFIG_RUST` ⇒ `ANDROID_BINDER_IPC_RUST` 随之消失 |
| R3 编评面 | `make LLVM=1 drivers/android/` 已 rc=0（`rust_binder_main.o`/`rust_binderfs.o`/`rust_binder_events.o` + `built-in.a`，`nm` 见 `__binder_init`）；整核 `build-kernel.sh Image.gz dtbs` + `modules` | 🟡 第三轮构建中（`/tmp/t130-r3-full3.log`）；前两轮失败已定位：① `.config` 是 x86（被 `CONFIG_ARCH_QCOM=y` 守卫拦下，未产出死件）；② UTS 超 64 字符（`LOCALVERSION` 叠加，`PITFALLS #896`）⇒ 改只动 `CONFIG_LOCALVERSION` |
| R4 上机面 | 写 `boot_b` 冷启（设备写，需 lock + 回写旧 `boot_b` 的回退） | ⬜ 等 R3｜判据：`dmesg | grep -c 'binderfs unavailable'` = 0、`/dev/binderfs` 有 `binder/hwbinder/vndbinder`、`droidloomd` 无 `no binderfs`、cell ready（trial record `--reset cold`） |
| 另一条独立小改 | cell-net 的 step 1 `adb` 调用套 `timeout`，预算按挂钟（`SECONDS`/`date +%s`） | ⬜ 负例 = 把 adb 换成 `sleep 200` 时脚本仍能在 300 s 内 `[skip]` 退出 |

**已否决的备选**（用户裁定）：② G2 留 7.3.x 线（与 S2 当前 boot_b 冲突，且等于放弃新基线）；③ out-of-tree 回搬上游 C binder（与上游删除方向对抗，长期维护成本高）。

## 4 原始读数（`out/droidloom-cellnet-r86/`）

| 文件 | 内容 |
|---|---|
| `01-unit-cat.txt` | unit 生效段（`Type=oneshot`、`TimeoutStartSec=480`、`DL_WAIT_EGRESS=300`、`ConditionPathExists=/usr/local/sbin/droidloom-cell-net.sh`）+ 两枚落位件 sha 与 `archive/20261219-reports-old/t102-cellnet-persistence-20261204.md` 逐字节相同（无漂移） |
| `02-unit-show.txt` | 本 boot 的 `activating (start)` 活体（Main PID 5482 + `sleep 5` 子进程）+ 时钟口径警告（本机无 RTC，realtime 跳变 ⇒ 报告只用「单次迭代 / 5 s 预算」比值） |
| `03-journal-boot-1-failed.txt` | failed 那一代 boot 全文 + 定量读法（506 s 寿命、133/134 s ×3、26.8×） |
| `04-journal-boot-0-live.txt` | 当前 boot 同形重现（单次 32 min）+ `droidloomd` 的 binder 缺失行 + `droidloom-applications` 旁证 |

## 5 复现命令（只读）

```sh
bash scripts/device-lock.sh bash -c 'timeout -k 5 30 ssh root@192.168.7.1 "systemctl show -p ActiveState,Result,ExecMainStatus droidloom-cell-net.service; journalctl -b -1 -u droidloom-cell-net --no-pager | tail -20"'
bash scripts/device-lock.sh bash -c 'timeout -k 5 30 ssh root@192.168.7.1 "dmesg | grep -i binderfs; ls -la /dev/binderfs; modinfo binder_linux"'
# 决定性（主机侧）
grep -cE '^CONFIG_ANDROID' ~/elden-cache/wt/lts-74/.config     # → 0
grep -E '^CONFIG_ANDROID_BINDER' patches/config-daily-c1        # → 三行 =y
```
