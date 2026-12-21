# droidloom 64 → v0.1.0-66 升级上机 · 第九十六轮 lane D（2026-12-13）

> 设备 = 本机平板 TB322FC/elden（`root@192.168.7.1`），cell = `adb -s 10.177.0.2:5555`（其余 adb 设备 `MDX5T20730009849` = 他人机，**全程零写**）。
> 整笔设备动作持 `scripts/device-lock.sh`；lane 边界：不装 GApps、不动 cell 镜像（只升 supervisor/ctl 面）、不发邮件、不 `git commit`。
> 证据分级：[实测] = 有原始输出/文件；[推断] = 写明依据的机制推断；[未验] = 明确未取。
> 原始读数：`out/droidloom-66/{before,after}-baseline.txt`、`02-stage.txt`、`03-dryrun.txt`、`04-apply.txt`、`build.log`、`t110-recheck-66.txt`。

## 0 结论

| 项 | 读数 |
|---|---|
| 升级结果 | ✅ **PASS**：`APPLY_RC=0`、八判据 **8/8 PASS**、**未触发回滚** |
| 设备现态 | `release=66`、`systemctl --failed` = **0**、`droidloomctl status` → **Android is ready**、`adb 10.177.0.2:5555` = device |
| 相机 | **1**（`droidloom-braun-camera-stub.service` active+enabled，跨代仍成立） |
| `/usr/bin/droidloom*` | **10 件全非空，0 个 0 字节**（`PITFALLS #913` 未复发） |
| 宿主件生效 | 设备 `/usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}` 与 `out/droidloom-66/runtime-bins/` **sha256 逐字节相等** ⇒ local `0002`(held) + `0003`(key_target) 在 66 上生效 |
| 复位 | **本轮无复位**：升级前后 `boot_id` 同为 `3a794ed5-e1ff-4b6f-8c3d-e3f1a39a4baf`（uptime 2:13，升级窗口 22:46:23–22:46:43 UTC+8）[实测] |
| 五项基线 | 升级前后**逐项一致**（§4） |
| 回滚 | **未触发**（脚本 rc=1 才回滚）；回滚路径与备份完整性已按 `PITFALLS #913` 复核（§2/§5） |

## 1 备件（宿主侧，零设备写）

### 1.1 上游取件

| 项 | 读数 |
|---|---|
| `git -C ~/src/droidloom fetch --tags` | 新标签 `v0.1.0-64 / -65 / -66` |
| `v0.1.0-66` | **`fbf986d`「Package release 66」，发布 2026-12-12T16:57:07Z** |
| release 资产 | `v0.1.0-66` 的 `assets=0`（全仓各代次 release 都 0 资产，包统一在 `packages` release） |
| aarch64 包（`packages` release） | `droidloom-runtime-0.1.0-66-aarch64.pkg.tar.zst` 11 997 778 B；`droidloom-image-0.1.0-66-aarch64.pkg.tar.zst` 69 421 197 B（`gh release download … --clobber`，rc=0） |
| 源码件 | `git archive v0.1.0-66` → `out/droidloom-66/dl/droidloom-source-0.1.0-66.tar.gz`（4 387 067 B） |
| `droidloom-base`（aarch64） | 仍 **0.1.0-49**（903 293 629 B）⇒ `#112` 现态仍成立；本轮不动镜像，base 面不涉及 |

### 1.2 T110 #8/#9 在 66 上的复核（自动退役判据 → 不成立）

| # | 判据 | 66 读数 | 判 |
|---|---|---|---|
| #8 `held` | `git grep -n held v0.1.0-66 -- graphics/droidloom-wayland/src/text_input.rs` | **rc=1（0 命中）** | **keep** |
| #9 `key_target` | `git grep -n key_target v0.1.0-66` | **rc=1（0 命中）** | **keep**（`#74` 仍 closed「不收」） |

原始输出：`out/droidloom-66/t110-recheck-66.txt`。66 相对 64 的相关面：`graphics/droidloom-wayland/` 共 **9 文件 +541/−92**，
其中 `text_input.rs` **+183**（`Editor.ime_options/action_id`、`Edit.perform_action`、`enter_action()`、submit action 转发）、`main.rs` **+113**。

### 1.3 两条 local keep 件的 66 重打（`patches/local/droidloom-66/`）

| 件 | 移植方式 | 校验 |
|---|---|---|
| `0002` text_input `held` | 语义移植（7/8 hunk 自动落位，**1 个 hunk 手工落位**：66 在 forced-enable 段前插入了 `enter_action()`/`content_type()` 调用） | `git apply --check` **rc=0**；patch `text_input.rs +63/−2` |
| `0003` 键路由 `key_target` | **原样重放**（只 hunk 偏移 8 行） | `git apply --check` **rc=0**；patch `main.rs +12/−2` |

- 打补丁后的树与实编译树 **逐字节相同**（`diff -q` 两文件无输出）。
- 编译：`out/droidloom-66/build.sh`（`cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-wayland -p droidloom-supervisor`，
  `CARGO_TARGET_DIR=build/droidloom-target-cache` 复用 64 树依赖缓存）→ **rc=0**，3 件均 aarch64、max **GLIBC_2.39 ≤ 设备 2.41**。
- 产物符号面：`TextInput::update` = **0xb1c**（64 期 0x894）、`press_key` 0x300 / `repeat_key` 0x1f8 / `release_key` 0x1f4
  （`nm` 无独立 `key_target` 符号 = 0003 被内联进三处回调，与 64 期判读同形）。详见 `out/droidloom-66/runtime-bins/ARCH.txt`。
- sha256（`out/droidloom-66/runtime-bins/SHA256SUMS`）：
  `droidloomd 1c5d62ba…`、`droidloom-wayland 8a128a17…`、`droidloom-supervisor 3eb1e8c7…`。

## 2 上机前必查：`PITFALLS #913` 两处修是否仍在 `scripts/droidloom-66-upgrade.sh`

| 判据 | 位置（`scripts/droidloom-66-upgrade.sh`） | 读数 |
|---|---|---|
| 按写入面**全量**备份 | `backup_all()`：7 件名单之后再收 `$BIN/droidloom*` 全量（同名不重复拷） | ✅ 在位（`:331-339`） |
| 装后**非空不变量** | `install_new()`：装完 `runtime/usr/bin/*` 立刻 `[ -s "$BIN/$b" ] \|\| die` | ✅ 在位（`:441-447`） |
| 回滚**全量恢复** | `rollback()`：遍历 `$BACKUP/droidloom*` 一律 `cp -a` 回 `$BIN`（跳过 `SHA256SUMS`） | ✅ 在位（`:473-479`） |

建法 = `scripts/droidloom-64-upgrade.sh` 逐字派生，只换代次标识（`RELEASE=66`、`PKG_DIR=/tmp/droidloom-66`、备份 `droidloom-backup-66-*`、
`LOCK_FILE=/run/lock/droidloom-66-upgrade.lock`、`PHASE_LOG=/root/droidloom-66-phase.log`、日志前缀 `[droidloom-66]`）。

脚本门（宿主侧，零设备）：`sh -n` **rc=0**；`--selftest` **13/13 PASS rc=0**；`--check` **rc=0**（非设备 ⇒ 自动降级离线自检）；`--bogus` **rc=2**。
设备侧 dry-run `DRYRUN_RC=0`（物料三目录全 OK、helper 66 官方件 runuser 形态命中）。

## 3 上机（串行，持 `device-lock`）

时间线（UTC+8，`/root/droidloom-66-phase.log` + `out/droidloom-66/04-apply.txt`）[实测]：

| 时刻 | 事件 |
|---|---|
| 22:45:51 | 升级前基线采集（`collect.sh before`） |
| 22:46:23 | `apply:stop_all` → `apply:backup`（备份 `/root/droidloom-backup-66-20261213-224623`） |
| 22:46:27 | `apply:install`（66 官方 `/usr/bin` 全量 → 3 件 host-bins 覆盖 → helper 双路径）→ `apply:merge_overrides`（`cell.json` 已与 recipe 一致，`diff=0`） |
| 22:46:27 | `apply:start_all`：`droidloomd` 起 → cell 起 → 第 0 s ctl 单绿（`#854` 陈旧态嫌疑，继续轮询）→ **第 5 s journal 主信号绿** |
| 22:46:43 | `apply:check_all`：**八判据 8/8 PASS** |
| — | `APPLY_RC=0`，**未自动回滚** |

八判据（脚本原文）：① 主信号绿 + `droidloomctl status` ready（**双绿**）② `adb 10.177.0.2 device`（沉降 0 s）③ journal 无 ABI/error
④ 无 failed unit ⑤ `package.json release=66` ⑥ `droidloom-wayland` 进程在 ⑦ `wlr-randr` 显示拓扑（output 宽高非零）⑧ helper 含 `runuser` 修。

备份完整性（`PITFALLS #913` 修的真判据）：`/root/droidloom-backup-66-20261213-224623/` 内 **`/usr/bin/droidloom*` 全 10 件**
（`droidloomctl` / `droidloom-audio` / `droidloom-devices` / `droidloom-gpu-server` / `droidloom-applications` / `droidloom-doctor` /
`droidloom-package-helper` / `droidloomd` / `droidloom-wayland` / `droidloom-supervisor`）+ `runtime/` + `images/` + `package.json` + `cell.json` + `SHA256SUMS`（12 行）[实测]。

## 4 五项基线（升级前后同口径，`out/droidloom-66/{before,after}-baseline.txt`）

| # | 项 | 升级前（64） | 升级后（66） | 判读 |
|---|---|---|---|---|
| 1 | framework 服务数（`service list \| wc -l`） | **276** | **276** | 不变 |
| 2 | `am start -W -n com.android.settings/.Settings` | `Status: ok` / `WaitTime: 12` / `LaunchState: UNKNOWN (0)`（实例已在跑，`am` 不打 `TotalTime` 行） | `Status: ok` / `WaitTime: 10` / 同 | 一致（**`TotalTime` 两次均未出**：intent 投给已存在实例，属 `am` 行为不是退化；单次样本不作性能结论） |
| 3 | DRM 三处 | ① features `drm\|widevine` = **0**（`pm list features`）② `/vendor/lib64/mediadrm`、`/vendor/lib/mediadrm` = **均不存在** ③ `service list \| grep -i drm` = 仅 `android.hardware.drm.IDrmFactory/clearkey`；`dumpsys media.drm` = `Can't find service` | **逐项相同** | 不变（本来无 Widevine；framework DRM 服务仍缺席） |
| 4 | 相机设备数（`dumpsys media.camera`） | **1** | **1** | 桩 `droidloom-braun-camera-stub.service` active+enabled，跨代仍成立 |
| 5 | 传感器（`dumpsys sensorservice`） | **`Total 3 h/w sensors, 3 running 0 disabled clients`** | **同** | 3 台在（T131 stub 面跨代成立） |
| 附 | `droidloomctl status` | `cell u1001 … Android is ready` | 同 | ✅ |
| 附 | `systemctl --failed` | 空（0） | **空（0）** | ✅ |
| 附 | `adb devices` | `10.177.0.2:5555 device` | 同 | ✅ |
| 附 | `/usr/bin/droidloom*` 大小 | 10 件全非空（`droidloom-wayland` 9 750 232 B 等） | 10 件全非空，**0 个 0 字节** | ✅ |
| 附 | 宿主件 sha256 | `droidloomd a29c4601…` / `wayland 740b5cd4…` / `supervisor f7df884b…`（= 64 期 `out/droidloom-64/runtime-bins`） | `droidloomd 1c5d62ba…` / `wayland 8a128a17…` / `supervisor 3eb1e8c7…`（= `out/droidloom-66/runtime-bins`） | ✅ 66 件真生效 |

`journalctl -b | grep -c 'Android is ready'` 升级前后均 **0**：该字符串只出现在 `droidloomctl status` 输出里（脚本判据 1 已按此设计，
主信号另走 adb `sys.boot_completed`）；不是就绪缺失的证据（同一行前后一致）。

### 4.1 check-doctor 的 audio 两条（本轮无权重启，如实记录）

r95 登记为 FAIL 的两条（`PITFALLS #922`）本轮现查 **均为 ok**：
`audio-speaker` → `wpctl Sinks 含 Speaker：内置音频 Speaker playback [vol: 0.36]`；
`audio-mic` → `wpctl Sources 含 Microphone：内置音频 Internal analog microphone (WCD939x AMIC1) [vol: 1.00]` [实测]。
⇒ 本轮**没有做整机重启**（`boot_id` 全程未变），这两条的当前状态在本 boot 上已恢复；与 `#922` 的「必须重启」不冲突（该修法判据仍成立），只是本轮无需动用。

## 5 回滚（**未触发**，路径与判据在此留痕）

- 触发条件（脚本内建）：`check_all` 返回 **rc=1（有 FAIL）** ⇒ `apply` 分支立即 `rollback` 并 `die "升级失败已回滚"`；rc=3（仅 SKIP）只告警不回滚。**本轮 `APPLY_RC=0`，回滚未跑**。
- 手动回滚（同一脚本，含 `PITFALLS #913` 全量恢复）：
  `ssh root@192.168.7.1 'sh /tmp/droidloom-66/droidloom-66-upgrade.sh --rollback'`（单实例锁 `flock -n /run/lock/droidloom-66-upgrade.lock`，
  `phase=rollback:start` 落 `/root/droidloom-66-phase.log`；恢复 `runtime/`+`images/`+`package.json`+`cell.json`+`$BIN/droidloom*` 全量后自检）。
- 回滚后应有读数（判据）：`release=64`、`/usr/bin/droidloom*` 全 10 件非空、三件 sha 回 **`a29c4601…` / `740b5cd4…` / `f7df884b…`**（= 备份 `SHA256SUMS`）、`systemctl --failed`=0、cell ready。
  **本轮以上四行是「回滚后应等于」的定义值，不是实测值**（未回滚）。

## 6 未做 / 未验（显式）

- **0002（Android 输入框退格/held）与 0003（键路由到持有文本焦点的任务）没有真人敲键验收**：只有产物级判据（设备件 sha 与编译件逐字节相等 + 符号面 + `git apply --check`）。需一次人工试：cell 输入框长按/连续退格 + 分屏下敲键。
- 宿主侧 `cargo test -p droidloom-wayland --bin droidloom-wayland` 本**轮未跑**（64 期读数 120 passed；本轮以「`git apply --check` + 编译 rc=0 + 符号面 + 设备件 sha」替代，未把它当绿）。
- `scripts/device-regression.sh` 全量未跑（只做 §4 五项基线 + failed units）。
- `#112`（aarch64 `droidloom-base` 停 49）现态仍成立；base 面本轮不动。
- 65 代未单测（直接 64→66）：65 与 66 同日发布（15:27Z / 16:57Z），本轮以「上游 latest = 66」为准，65 只作 66 的祖先。

## 7 最小复现命令

```sh
# 备件（宿主）
git -C ~/src/droidloom fetch --tags
gh release download packages -R denialwm/droidloom \
  -p 'droidloom-runtime-0.1.0-66-aarch64.pkg.tar.zst' -p 'droidloom-image-0.1.0-66-aarch64.pkg.tar.zst' \
  -D out/droidloom-66/dl --clobber
git -C ~/src/droidloom archive v0.1.0-66 | tar -x -C build/droidloom-66-src
git -C build/droidloom-66-src apply patches/local/droidloom-66/0002-*.patch patches/local/droidloom-66/0003-*.patch
bash out/droidloom-66/build.sh                      # 3 件 aarch64，max GLIBC 2.39

# 上机（整笔持设备锁）
scripts/device-lock.sh -w 240 bash out/droidloom-66/collect.sh before
scripts/device-lock.sh -w 900 bash out/droidloom-66/stage-and-apply.sh     # 物料下发 → dry-run → apply（rc=1 自动回滚）
scripts/device-lock.sh -w 240 bash out/droidloom-66/collect.sh after

# 复核
bash .pi/plans/2026-12-13-r96/gate.sh --lane d
ssh root@192.168.7.1 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json; systemctl --failed --no-legend | wc -l'
sha256sum /usr/bin/droidloom-wayland    # 应 = out/droidloom-66/runtime-bins/droidloom-wayland
```
