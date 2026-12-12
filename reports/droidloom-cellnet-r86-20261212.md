# droidloom cell 出网单元失败 · 定因（第八十六轮 lane P2，2026-12-12，设备只读）

> 任务书 = `.pi/plans/2026-12-12-r86/PLAN.md`（lane P 的追加单）；起于 `reports/device-r86-20261212.md` §1 的
> `systemctl --failed` = `droidloom-cell-net.service`（`Result=timeout`、`ExecMainStatus=15`、退出时刻 09:24:25）。
> **零设备写**（无 restart/stop、无 nft、无 unit 修改、无唤醒）；短读批次各持一次 `scripts/device-lock.sh`（起手/收工均 free）。
> 子代理在写报告前模型流 502 断掉；**本报告由 L0 依据其落盘证据补写**（原始件 `out/droidloom-cellnet-r86/01..04`）。

## 0 结论（两条独立缺陷，不是同一件事）

| # | 判词 | 判据 |
|---|---|---|
| ① **主因 = 内核没有 binder（G2 阻断级）** | 当前在役内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（vk205）**没有 binderfs / binder 设备** ⇒ droidloom cell **根本起不来** ⇒ 一切 cell 侧判据（含出网）不成立 | 设备侧：`dmesg` 在 8.08 s / 8.79 s 两行 `[init] WARNING: binderfs unavailable (Waydroid will fail)`；`/dev/binderfs` 空目录、`/sys/fs/binderfs` 不存在、`ls /dev/binder*` 无命中；`droidloomd` 日志 `the kernel has no binderfs and no binder device; Droidloom needs the binder_linux module, loaded with devices=binder,hwbinder,vndbinder` + `modprobe binder_linux: Module … not found`（6 次）；`modinfo binder_linux` = No such file；`/lib/modules/<3 个版本>/` 里 `find -name 'binder*'` 全 0 |
| | **决定性证据（主机侧）** | `~/elden-cache/wt/lts-74/.config`（vk205 的构建树）`grep -cE '^CONFIG_ANDROID'` = **0**；而 `patches/config-daily-c1` 有 `CONFIG_ANDROID_BINDER_IPC=y` / `CONFIG_ANDROID_BINDERFS=y` / `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"` ⇒ **S2（7.4-rc6）这次构建把 binder 配置丢了** |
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

## 3 下一步（均为主机侧，不需要放行）

| 步 | 动作 | 判据 |
|---|---|---|
| 1 | S2（lts-74）配置补 binder 片段：`CONFIG_ANDROID_BINDER_IPC=y` / `CONFIG_ANDROID_BINDERFS=y` / `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`（与 `patches/config-daily-c1` 逐字一致，写成 `patches/config-*-binder.fragment`）| `grep -cE '^CONFIG_ANDROID_BINDER' .config` = 3；`make olddefconfig` 后不丢 |
| 2 | 重编 vk206（走 `scripts/build-kernel.sh`，自动 build-slot）| `zcat /proc/config.gz`（或构建树 `.config`）三行 =y；`nm vmlinux | grep binderfs_init` 有符号 |
| 3 | 写 boot_b 冷启复核（设备写，需 lock + 回滚）| `dmesg | grep -c 'binderfs unavailable'` = 0；`/dev/binderfs` 有 `binder/hwbinder/vndbinder`；`droidloomd` 日志无 `no binderfs`；cell 到 ready |
| 4 | cell-net 加固（独立小改）| step 1 的 `adb` 调用套 `timeout -k 5 20`，且脚本预算按**挂钟**算（`SECONDS` 或 `date +%s`）；负例 = 把 adb 换成 `sleep 200` 时脚本仍能在 300 s 内 `[skip]` 退出 |

## 4 原始读数（`out/droidloom-cellnet-r86/`）

| 文件 | 内容 |
|---|---|
| `01-unit-cat.txt` | unit 生效段（`Type=oneshot`、`TimeoutStartSec=480`、`DL_WAIT_EGRESS=300`、`ConditionPathExists=/usr/local/sbin/droidloom-cell-net.sh`）+ 两枚落位件 sha 与 `reports/t102-cellnet-persistence-20261204.md` 逐字节相同（无漂移） |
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
