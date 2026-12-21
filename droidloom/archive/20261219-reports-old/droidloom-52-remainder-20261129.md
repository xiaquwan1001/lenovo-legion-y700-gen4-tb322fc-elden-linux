# droidloom 0.1.0-52 余下三件重编（audio / devices / gpu-server，lane D 主机侧，2026-11-29）

> 任务：T44 余量 —— 从 `build/droidloom-52-src` 重编除 wayland 外的三件，并核
> `patches/local/droidloom-local-20261128/` 是否涉及它们。wayland 已于
> `archive/20261219-reports-old/droidloom-52-wayland-t38-rebuild-20261129.md`（+ T55 的 `0004`）收口，本文末给四件合并表。
> 硬边界遵守情况：全程**只读 ssh**、未替换设备任何件、未改 scripts/patches/TASKS/INDEX；
> 写入仅限 `build/`（产物）+ 本文件。

## 1. 补丁涉及面核查（`patch -p1 --dry-run --fuzz=0`，在 pristine `build/droidloom-52-src` 上）

| 补丁 | 目标文件 | 对 pristine 52 干跑 | 是否涉及三件 |
|---|---|---|---|
| `0001-t38-text-input-keep-enabled.patch` | `graphics/droidloom-wayland/src/text_input.rs` | ✅ 干净（行号偏移） | **否** |
| `0002b-enable-without-keyboard-focus-for-52.patch` | 同上 | ❌ Hunk#1 FAILED at 245（**预期**：0002b 定义在「52+0001」树上，需先贴 0001） | **否** |
| `0002-enable-text-input-without-keyboard-focus.patch` | 同上 | ❌ FAILED at 242（52 改过周边代码，已被 0002b 取代） | **否** |
| `0004-key-route-via-text-input-surface.patch` | `graphics/droidloom-wayland/src/main.rs` | ✅ 干净 | **否** |

**结论：4 条补丁全部只碰 `graphics/droidloom-wayland/`，对 `droidloom-audio` / `droidloom-devices` / `droidloom-gpu-server` 零涉及** ⇒ 三件从 pristine 52 源树直编即可，无需贴补丁（与 wayland 报告「我方无补丁」的判断一致，本轮实证）。

## 2. 三件编译证据（rc=0）

```
$ build-slot take y700-elden:droidloom-52-remainder --jobs 6   # TAKE id=104907-3479867…（预算 26，剩 2）
$ SRC=/…/build/droidloom-52-src bash scripts/build-droidloom-userland-crates.sh \
    droidloom-audio droidloom-devices droidloom-gpu-server
   Compiling droidloom-audio v0.1.0   (…/build/droidloom-52-src/runtime/droidloom-audio)
   Compiling droidloom-devices v0.1.0 (…/build/droidloom-52-src/runtime/droidloom-devices)
    Finished `release` profile [optimized] target(s) in 16.83s        # ← rc=0
=== 产物与兼容性判据（设备 glibc 2.41）
  droidloom-audio          1304712 B  max GLIBC_2.38
  droidloom-devices        5766856 B  max GLIBC_2.39
  droidloom-gpu-server     1602296 B  max GLIBC_2.34
$ build-slot drop 104907-3479867-y700-elden_droidloom-52-remainder && build-slot list
  # DROP 确认；list 中已无该槽位（余 8 可用），核实真的 drop
```

注：`build` 是 `elden-cache/build` 的符号链接，脚本输出路径 `elden-cache/…` 与 `build/…` 同一实体。

## 3. 产物清单（路径 / 大小 / sha256 / GLIBC）

产物目录 `build/droidloom-52-src/target/aarch64-unknown-linux-gnu/release/`：

| 件 | 大小 | sha256 | max GLIBC（`objdump -T`） |
|---|---|---|---|
| `droidloom-audio` | 1 304 712 B | `ccceb770e22591ab15f2b71f40a2e994e9d4c7206c6cac1709937072bbe821bd` | 2.38 ≤ 2.41 ✅ |
| `droidloom-devices` | 5 766 856 B | `669cdf25ab6203723c7fc7ddff6d19593a8a021c024638f4cc58fe85a95c907e` | 2.39 ≤ 2.41 ✅ |
| `droidloom-gpu-server` | 1 602 296 B | `c17a5141948618c6ae7bc4050b662faf10fde8d57626e30ac93d633720a16c1e` | 2.34 ≤ 2.41 ✅ |

宿主侧 NEEDED 核验（交叉 aarch64 件在 x86 宿主 `ldd` 不可用，改用 `readelf -d` NEEDED 逐项对照
`out/sysroot-trixie-arm64/usr/lib/aarch64-linux-gnu/`）：**三件全部 NEEDED 均在 sysroot 中，缺失 0**。

## 4. 设备侧只读对比（ssh elden，未写任何字节）

```
$ ssh elden 'sha256sum /usr/bin/droidloom-{audio,devices,gpu-server,wayland} droidloomd'
  audio      a9f10f4e96419494d7636c72f5bc056f12e542d9e555ade9e2eaa7846f0c6c29   ← = 52 包内原件（wayland 报告 §1）
  devices    e820cc091c01c7342d2fc8310d2f037ab64228d764b6dd98ed05116530d6554e   ← = 52 包内原件
  gpu-server 93ae4f17a308f0a51e552942f76108056313fec5217ba3169e0c1a35ddd5af24   ← = 52 包内原件
  wayland    eee93d5b02e975b7f2200b9932e5dee91bf33ae71f32fc2ae0bb36c574620662   ← T55 的 0004 补丁件（在役）
  droidloomd de0f1dca2462295bca19fffce2cf6f718672ec6baf4fb7701574e0e122976501   ← T50 的 002/003 承接件（在役）
```

设备在役三件仍 = **52 原件**（升级后未动过），与我方新编件 sha 不同（不同构建环境/目录的重编
非确定性，预期内；源树同为 0.1.0-52，无语义差异依据）。设备侧真机 `ldd`：
`droidloom-audio` / `-devices` / `-gpu-server` **`not found` = 0 / 0 / 0**（关键行：
audio → `libpipewire-0.3.so.0`、devices/gpu-server → `libwayland-server.so.0`，均正常解析）。
设备在役大小：audio 1 247 952 B / devices 5 195 880 B / gpu-server 1 468 120 B
（均 < 我方新编件，rustc 版本/flag 差异的体积波动，非判据）。

## 5. 四件合并表（52 源树重编现状，2026-11-29）

| 件 | 我方 52 重编产物 sha | max GLIBC | 补丁涉及 | 设备在役 sha（现态） | 设备在役身份 |
|---|---|---|---|---|---|
| `droidloom-wayland` | `19105ad1…`（52+0001+0002b，wayland 报告）+ `eee93d5b…`（再+0004，T55） | 2.39 | 0001/0002b/0004 | `eee93d5b…` | **我方补丁件在役**（备份 `/root/droidloom-backup-20261129/`） |
| `droidloom-audio` | `ccceb770…` | 2.38 | 无 | `a9f10f4e…` | 52 原件 |
| `droidloom-devices` | `669cdf25…` | 2.39 | 无 | `e820cc09…` | 52 原件 |
| `droidloom-gpu-server` | `c17a5141…` | 2.34 | 无 | `93ae4f17…` | 52 原件 |

T44 的「4 件 Ubuntu/交叉直接编」判据至此**全部满足**（4 件都能从 52 源树编出、GLIBC ≤ 2.41、
设备 ldd 兼容）；本轮三件是否上机替换 = 换与不换均为 52 语义，见 §6 决策留白。

## 6. 替换 / 回滚清单（**仅清单，本轮未执行**）

### 替换（三件，需维护窗口）

```sh
# 0) 预检：设备在役 sha 应为 a9f10f4e… / e820cc09… / 93ae4f17…（52 原件，见 §4）
ssh elden 'sha256sum /usr/bin/droidloom-{audio,devices,gpu-server}'
# 1) 备份（命名沿用既有 /root/droidloom-backup-YYYYMMDD/ 惯例）
ssh elden-root 'mkdir -p /root/droidloom-backup-20261129-remainder \
  && cp -a /usr/bin/droidloom-audio /usr/bin/droidloom-devices /usr/bin/droidloom-gpu-server \
       /root/droidloom-backup-20261129-remainder/'
# 2) 推送 + 安装（主机侧产物路径见 §3）
scp build/droidloom-52-src/target/aarch64-unknown-linux-gnu/release/droidloom-{audio,devices,gpu-server} elden:/tmp/
ssh elden-root 'install -m755 /tmp/droidloom-audio  /usr/bin/droidloom-audio \
             && install -m755 /tmp/droidloom-devices /usr/bin/droidloom-devices \
             && install -m755 /tmp/droidloom-gpu-server /usr/bin/droidloom-gpu-server \
             && sha256sum /usr/bin/droidloom-{audio,devices,gpu-server}'   # 应= §3 的三个 sha
# 3) 重启受影响单元（设备实测在役单元：droidloom-audio.service、droidloom-devices.service、
#    droidloom.service；gpu-server 无独立 unit，随 droidloom.service / droidloom-gpu.socket 走）
ssh elden 'systemctl --user restart droidloom-audio.service droidloom-devices.service droidloom.service'
# 4) 验收
ssh elden 'droidloomctl status'          # → Android is ready
ssh elden 'adb devices'                  # → 10.177.0.2:5555 device
ssh elden 'systemctl --user is-active droidloom-audio.service droidloom-devices.service droidloom.service'
ssh elden 'journalctl --user -u droidloom.service -u droidloom-audio.service -u droidloom-devices.service \
           --since "3 min ago" | grep -E "error|panic"'   # 期望空
```

### 回滚（任一件出问题时）

```sh
ssh elden-root 'install -m755 /root/droidloom-backup-20261129-remainder/droidloom-audio   /usr/bin/droidloom-audio'
ssh elden-root 'install -m755 /root/droidloom-backup-20261129-remainder/droidloom-devices /usr/bin/droidloom-devices'
ssh elden-root 'install -m755 /root/droidloom-backup-20261129-remainder/droidloom-gpu-server /usr/bin/droidloom-gpu-server'
ssh elden 'systemctl --user restart droidloom-audio.service droidloom-devices.service droidloom.service'
```

### 替换与否的判断（给父会话）

- 三件我方**无补丁**，设备在役已是 52 原件 ⇒ 替换**不带来任何行为差异**，仅消除「源树↔在役二进制
  不同构建出处」的溯源噪音（`PITFALLS #768` 关注的是升级覆盖抹掉补丁件，三件不在其列）。
- 建议：可换可不换；若换，走 §6 清单 + 完整验收；若不换，T44 判据已由 §5 满足，无需强求。

## 7. 边界与未闭环

- **未执行**任何设备写入（替换/备份命令只列未跑）；`0002`/`0002b` 干跑失败是**预期**（树前提不同，见 §1），非缺陷。
- 重编非确定性：三件 sha 与设备 52 原件不同但源同 0.1.0-52；如需逐字节对账，需同环境同目录重编，本轮不做。
- gpu-server 的运行形态（无独立 systemd unit，由 droidloom.service 侧拉起）按设备 `systemctl --user
  list-units "droidloom*"` 现态推断，重启清单已把 `droidloom.service` 覆盖进去。

## 7. 执行记录：三件已替换上机（2026-11-29 11:2x CST，用户裁决「可以替换」）

> 前置：父代理复核确认 lane 产物 sha/GLIBC 与设备在役件逐一对应（§3/§4），替换后即回滚可用。

| 步骤 | 命令要点 | 结果 |
|---|---|---|
| 备份 | `sudo cp -a /usr/bin/droidloom-{audio,devices,gpu-server} /root/droidloom-backup-20261129-2/` | 三件 sha = 原件 `a9f10f4e…`/`e820cc09…`/`93ae4f17…`（`sudo sh -c sha256sum` 复核） |
| 传输 | `scp` → `/tmp/dl-new-20261129/` | 三件 sha 与本地产物逐字一致（`ccceb770…`/`669cdf25…`/`c17a5141…`） |
| 安装 | `sudo install -m 755 -o root -g root` → `/usr/bin/` | `sha256sum /usr/bin/…` 三项 = 新件 |
| 重启 | `systemctl --user restart droidloom-audio.service droidloom-devices.service`（间隔 2 s）→ `droidloom.service` | 三个 unit `active`、`NRestarts=0`、`--failed` 空 |
| 验收 | `droidloomctl status` / `adb devices` / journal 5 min | `Android is ready`；`10.177.0.2:5555 device`；`-p warning` 0 条 |
| 进程核对 | `ps -o etime` | audio/devices/wayland 三进程 `00:55`（新起） |

**已知常态（非回归）**：`droidloom-devices` 每 2 s 打 `no cameras from braun` / 启动打一次 `no vibrator from hapticd` / `no fingerprint reader from fprintd`
（`ServiceUnknown`）；替换**前**（09:10:08、10:31:27）日志逐字相同 ⇒ 属环境无这些 D-Bus 服务的既有基线，与本次替换无关。

**回滚（如需）**：`sudo install -m 755 -o root -g root /root/droidloom-backup-20261129-2/droidloom-{audio,devices,gpu-server} /usr/bin/`
后按同序重启三个 unit；备份 sha 见上表。
