# droidloom 0.1.0-54 主机侧重编与验证（lane J，2026-11-29）

> 任务：上游 52→54（main `bb527c6f`「Package release 54」）源树重建 + 全部 6 条本地补丁承接 + 6 件交叉重编 + 测试 + 交付替换清单。
> **本轮未执行任何设备写入**（无 ssh 写、无替换、无重启）；全部动作在主机侧完成。
> 前置盘点 = `archive/20261219-reports-old/upstream-sync-droidloom-20261129.md`（lane I）；52 基线 = `archive/20261219-reports-old/droidloom-52-wayland-t38-rebuild-20261129.md` + `archive/20261219-reports-old/droidloom-52-remainder-20261129.md`。

## 0. 结论（一句话）

54 源树（`bb527c6f`）+ 全部 6 条本地补丁（wayland 0001+0002b+0004，supervisor 002+003+004）**全部干净承接（+275/−43，零丢弃）**，6 件交叉编 rc=0、全 aarch64、max GLIBC 2.39 ≤ 设备 2.41、NEEDED 缺失 0；wayland 测试 **107+8 全过**（52 基线 101+8，上游新增测试全过）；supervisor 143/144（唯一 1 失败 = 宿主 `unshare --user` 被禁的环境限制，非补丁回归，pristine 树同样会挂）。

## 1. 源树与钉版

- 树：`build/droidloom-54-src`（自 lane I 浅克隆 `build/sync-droidloom-20261129` 复制，`git clean` 后 pristine）。
- HEAD = `bb527c6f4d8d615cca2eab7321d3ab73a2db5bc1`（"Package release 54"，2026-11-29T01:29Z）。
- `packaging/arch/version.json` = `{"version":"0.1.0","release":54}` ✅。

## 2. 补丁承接（逐条证据）

**上游覆盖预检（全部"未覆盖"，补丁全部仍需要）**：
- 0002 语义：`text_input.rs:243` 仍 `Some(editor.task) == focused_task`（无 `is_none_or`）→ 未覆盖；
- 0004 语义：wayland `main.rs` 无 `key_target` → 未覆盖；
- 002 语义：`development.rs:493` 仍 `--forward-signals` → 未覆盖；
- 003 语义：lease 仍硬编码（`development_network.rs` 无 `resolv.conf`）→ 未覆盖；
- 004 语义：`package-support/main.rs:435,485` 仍 `/usr/bin/runuser` → 未覆盖。
- 旧 `0002`（非 0002b）**不打**：与 0002b 同语义二选一，在役链是 0002b（52 报告 §2：0002 对 52 上下文 hunk 已失效）。

| 补丁 | 命令 | 结果 | 承接二进制 |
|---|---|---|---|
| `0001-t38-text-input-keep-enabled`（20261128 套） | `git apply --check` → `git apply` | ✅ rc=0 干净 | `droidloom-wayland` |
| `0002b-enable-without-keyboard-focus-for-52` | 同上（0001 之后） | ✅ rc=0 干净 | `droidloom-wayland` |
| `0004-key-route-via-text-input-surface` | 同上 | ✅ rc=0 干净 | `droidloom-wayland` |
| `002-remove-forward-signals`（20261127 套） | `patch -p1 --fuzz=0`（dry-run 先过） | ✅ rc=0 | `droidloomd` |
| `003-host-resolvers-in-lease` | `patch -p1 --fuzz=2`（必须在 002 后；与 51/52 同样需要 fuzz=2） | ✅ rc=0 | `droidloomd` |
| `004-runuser-sbin-path` | `patch -p1 --fuzz=0`（hunk offset 6 行） | ✅ rc=0 | `droidloom-package-helper` |

- `001-wifi-provisioning-self-healing`（20261127 套）= Android Java 镜像件，主机侧不可落地，**与 52 期口径一致未打**。
- 全树终态 `git diff --stat`：**6 files, +275/−43**（wayland 2 件 +83/−5；supervisor 3 件 +177/−38；package-support 1 件 +15/−2）。
- 语义复核：`forward-signals` 全 runtime 仅剩 development.rs:390 **1 处注释**（BUILD.md §1 判据）；`"/usr/sbin/runuser"` = 1；`text_input.rs:255` = `focused_task.is_none_or(...)`；`resolv.conf` 在 development_network.rs 命中 4 处。
- **AOSP 基线零变化**（lane I §1.2：`git diff --stat b30e8d87 main -- android/manifest/source-lock*.json Cargo.lock` = 空）⇒ 升 54 不需要动 image/base。

## 3. 编译（全部 rc=0）

- 4 件走 `SRC=build/droidloom-54-src bash scripts/build-droidloom-userland-crates.sh droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server`（trixie arm64 sysroot 交叉编，`cargo build --release --locked`），`Finished release in 21.67s`，脚本自检 `OK — 4 件均可上设备`。
- `droidloomd`（包 `droidloom-supervisor` 的 bin）+ `droidloom-package-helper`（包 `droidloom-package-support` 的 bin）同 env 手工 `cargo build --release --locked -p droidloom-supervisor -p droidloom-package-support -j6`，`Finished in 13.53s`。
- 槽位：`build-slot take y700-elden:droidloom-54 -j6`（id `123457-4019531`）+ `mem-slot take --mb 8192`（id `123501-4019723`），收工已 drop 并 `list` 核实。

### 产物清单（`build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/`）

| 件 | 大小 (B) | sha256 | max GLIBC | NEEDED 缺失 |
|---|---|---|---|---|
| `droidloom-wayland` | 8 446 632 | `ab19b24b21cf1b6538edeb29ae6ad92eeb1450586f4cc21cb4374a4418b37b63` | 2.39 ✅ | 0（4 deps） |
| `droidloom-audio` | 1 304 752 | `8b28521c13b5d0f83220f07fa0f9d3b477d4245f2a35dc5d5c139b08cfe685a3` | 2.38 ✅ | 0（4 deps） |
| `droidloom-devices` | 5 771 048 | `a61a8a2d9d7c3a5a361b00d8ff6731d166f1c1eb723a99a60d10148a53f5967e` | 2.39 ✅ | 0（2 deps） |
| `droidloom-gpu-server` | 1 606 400 | `0f352368f3fad47e6eee59e1378d89b4187814695c61c3b12df553736d3af9c6` | 2.34 ✅ | 0（2 deps） |
| `droidloomd` | 6 013 584 | `c2e50dbcc0e0e3259ea5e08f5d01d25c296737d8ed58bfd1ff796ff60f3ec24a` | 2.39 ✅ | 0（2 deps） |
| `droidloom-package-helper` | 2 319 864 | `43d78a56798d88658850fc72d110ab1ea7119a99e2f7aa6e7ed7e4931503aae1` | 2.39 ✅ | 0（2 deps） |

判据命令：`file -b`（全 6 件 `ELF 64-bit … ARM aarch64`）、`objdump -T` max 符号版本、`readelf -d` NEEDED 逐项对照 `out/sysroot-trixie-arm64/usr/lib/aarch64-linux-gnu/`。设备 glibc = 2.41，全部 ≤ 2.39。

## 4. 测试

| 套件 | 命令 | 结果 | 对照 52 基线 |
|---|---|---|---|
| wayland | `cargo test -p droidloom-wayland`（host target，/tmp/dl54test） | **107 passed + 8 passed, 0 failed**（2 ignored） | 101+8 → 上游 54 新增 6 个 wayland 测试全过；含补丁测试 `t38_withholds_disable_while_entered_and_holds_state` |
| supervisor | `cargo test -p droidloom-supervisor --lib` | **142 passed, 1 failed**（`physical_input_hotplug_cannot_create_nodes`） | 141（52 期 002/003 后 143；54 上游加测试至 144） |
| package-support | `cargo test -p droidloom-package-support` | 4 passed, 0 failed | — |

**唯一失败判定（非补丁回归，证据链）**：该测试在 `development.rs:2583-2600` 内部用 `unshare --user --map-root-user --mount` 把自己重跑一遍；本宿主裸 `unshare --user --map-root-user --mount true` 即 **rc=1「写失败：/proc/self/uid_map: 不允许的操作」**（sysctl `unprivileged_userns_clone=1`、`max_user_namespaces=125130` 均正常 ⇒ seccomp/容器限制），`unshare` 在 exec 任何 droidloom 代码**之前**就失败 ⇒ pristine 54 同样会挂；我方 development.rs 补丁 hunk 只在 ~380/~490/~559 行，不触 2583+ 测试区。52 期该测试能过是当时宿主命名空间策略不同（诚实边界：52 期报告未跑 supervisor 全量 lib 测试作对照）。

## 5. 交付：54 件替换清单（**本轮未执行**）

### 5.1 与在役件（52 系列）差异

| 件 | 54 新件 sha | 设备在役 sha（现态） | 在役身份 | 差异性质 |
|---|---|---|---|---|
| wayland | `ab19b24b…` | `eee93d5b…` | 我方 52+0001+0002b+0004 补丁件 | **真差异**：上游 3 commit（MPRIS `d3b9ccf`、layer damage `be7d9f9` 等）+ 我方同链补丁 |
| audio | `8b28521c…` | `ccceb770…` | 我方 52 重编件（11-29 已上机，备份 `/root/droidloom-backup-20261129-2/`） | 上游 54 audio 侧改动（media sessions/MPRIS 配套） |
| devices | `a61a8a2d…` | `669cdf25…` | 同上 | 上游 54 改动 |
| gpu-server | `0f352368…` | `c17a5141…` | 同上 | **上游 `6ab1b9c`**：vkEnumeratePhysicalDevices 按 instance 枚举（54 唯一 GPU 行为变化） |
| droidloomd | `c2e50dbc…` | `de0f1dca…` | T50 的 002/003 承接件 | 我方同链补丁（002+003），上游 supervisor 52→54 无改动依据（lane I 26 commit 清单无 supervisor 项） |
| package-helper | `43d78a56…` | `bc83de75…` | T50 的 004 承接件 | 我方同链补丁（004） |

⚠️ 与 52 期同款坑（`PITFALLS #768`）：逐文件替换**不更新** pacman 元数据（`/usr/share/droidloom/package.json` 仍记包内原件 sha）；后续任何 runtime 包 tar 覆盖会再次抹掉全部 6 条补丁，升级前先备份本轮清单。

### 5.2 替换顺序（供父代理执行，每步后校验）

```sh
# 0) 预检：在役 sha 应 = §5.1 的"在役"列；droidloomctl status = Android is ready
ssh elden 'sha256sum /usr/bin/droidloom-{wayland,audio,devices,gpu-server,droidloomd} /usr/lib/droidloom/droidloom-package-helper'
#    （droidloomd 在 /usr/bin 下；路径以预检实测为准）

# 1) 备份（建议路径：/root/droidloom-backup-20261129-54/）
ssh elden-root 'mkdir -p /root/droidloom-backup-20261129-54 \
  && cp -a /usr/bin/droidloom-wayland /usr/bin/droidloom-audio /usr/bin/droidloom-devices \
           /usr/bin/droidloom-gpu-server /usr/bin/droidloomd \
           /usr/lib/droidloom/droidloom-package-helper /root/droidloom-backup-20261129-54/ \
  && sha256sum /root/droidloom-backup-20261129-54/*'

# 2) 停 cell（避免换件中途被拉起）
ssh elden 'systemctl --user stop droidloom.service'    # 或 droidloomctl stop

# 3) 换 root 侧两件 → 重启 droidloomd（先于 user 件，supervisor 先就位）
scp build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/{droidloomd,droidloom-package-helper} elden:/tmp/
ssh elden-root 'install -m755 /tmp/droidloomd /usr/bin/droidloomd \
             && install -m755 /tmp/droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper \
             && systemctl restart droidloomd.service'

# 4) 换 user 侧四件 → 重启 user 单元
scp build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/droidloom-{wayland,audio,devices,gpu-server} elden:/tmp/
ssh elden-root 'install -m755 /tmp/droidloom-wayland    /usr/bin/droidloom-wayland \
             && install -m755 /tmp/droidloom-audio     /usr/bin/droidloom-audio \
             && install -m755 /tmp/droidloom-devices   /usr/bin/droidloom-devices \
             && install -m755 /tmp/droidloom-gpu-server /usr/bin/droidloom-gpu-server \
             && sha256sum /usr/bin/droidloom-{wayland,audio,devices,gpu-server} /usr/bin/droidloomd \
                          /usr/lib/droidloom/droidloom-package-helper'   # 应 = §3 的六个 sha

# 5) 重启（需重启的 unit）
#    root：droidloomd.service（步骤 3 已做）
#    user（xuqianhui1001）：droidloom-audio.service、droidloom-devices.service、droidloom.service
#    （gpu-server 无独立 unit，随 droidloom.service 拉起；52 期实测口径）
ssh elden 'systemctl --user restart droidloom-audio.service droidloom-devices.service'
sleep 2
ssh elden 'systemctl --user restart droidloom.service'
```

### 5.3 回滚（任一件异常时）

```sh
ssh elden-root 'install -m755 /root/droidloom-backup-20261129-54/droidloom-wayland        /usr/bin/droidloom-wayland \
             && install -m755 /root/droidloom-backup-20261129-54/droidloom-audio         /usr/bin/droidloom-audio \
             && install -m755 /root/droidloom-backup-20261129-54/droidloom-devices       /usr/bin/droidloom-devices \
             && install -m755 /root/droidloom-backup-20261129-54/droidloom-gpu-server    /usr/bin/droidloom-gpu-server \
             && install -m755 /root/droidloom-backup-20261129-54/droidloomd              /usr/bin/droidloomd \
             && install -m755 /root/droidloom-backup-20261129-54/droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper'
ssh elden-root 'systemctl restart droidloomd.service'
ssh elden 'systemctl --user restart droidloom-audio.service droidloom-devices.service droidloom.service'
# 校验：sha256sum 回到 §5.1"在役"列；droidloomctl status = Android is ready
```

### 5.4 上机验收判据清单（供父代理执行）

**A. 存活面（52 期回归判据，全部必过）**
1. `droidloomctl status` → `cell u1001 … Android is ready`；
2. `adb devices` → `10.177.0.2:5555 device`；
3. `systemctl is-active droidloomd.service` + `systemctl --user is-active droidloom.service droidloom-audio.service droidloom-devices.service` → 全 `active`；`--failed` = 0；
4. `journalctl --user -u droidloom.service -u droidloom-audio.service -u droidloom-devices.service --since '5 min ago' | grep -E 'error|panic'` → 空（`-p warning` 0 条）；
5. 六件 sha256sum = §3 清单（证明替换生效且没被残留进程/包机制换回）。

**B. 补丁面（本轮 6 条补丁的设备级判据）**
6. （0001/0002b/0004 IME 链，主判据）**宿主侧** `ydotool mousemove -a X Y && ydotool click 0x00` 点小红书手机号框（`PITFALLS #761`：`adb input tap` 落 cell 内必假阴性）→ 宿主 OSK 弹出；连输 ≥10 位键盘**不自隐**；收起后再点输入框**能重弹**；RIME 中文正常；
7. （002）`ps -eo args | grep [u]nshare` → cell 启动参数**无 `--forward-signals`**（且无 `/usr/local/bin/unshare` shim 也能起）；
8. （003）cell lease `DnsAddresses` 前两位 = 宿主 `resolvectl` 的 DNS；`nft list ruleset | grep -c dl_dns_redirect` = 0；cell 内 `ping www.ustc.edu.cn` 解析到校园网 IP；
9. （004）文件级：`/usr/lib/droidloom/droidloom-package-helper` 为新件 sha 即已覆盖（before/remove 钩子路径属低频，52 期亦只做文件级核对）。

**C. 54 新行为面（升级带入，轻量冒烟）**
10. `droidloom-gpu-server`（`6ab1b9c` 多 instance 物理设备枚举）：`droidloomctl status` 正常 + 任一 GL 应用能起、画面无异常（GPU 直渲染 144 Hz 面不回归）；
11. MPRIS（`d3b9ccf`）：cell 内媒体播放时宿主 `playerctl -l` 可见对应 player（可选，失败不阻塞——新功能面）；
12. 已知常态非回归：`droidloom-devices` 每 2 s `no cameras from braun` / `no vibrator from hapticd` / `no fingerprint reader from fprintd`（52 期已实证为环境基线，替换前后逐字相同）。

## 6. 边界与未闭环

1. **未碰设备**：无 ssh 写、无替换、无重启；§5 全部是清单。
2. supervisor `physical_input_hotplug_cannot_create_nodes` 1 失败 = 宿主 userns/seccomp 限制（§4 证据链），pristine 54 同样挂；未在 pristine 树实跑对照（unshare 在 exec 前失败已构成完备论证，省一次全量重编）。
3. 设备在役 wayland `eee93d5b…` 的大小未记录在 52 报告中（仅 sha），§5.1 差异表按 sha 对账，不按体积。
4. 重编非确定性：54 件 sha 与任何"同源重编"不保证逐字节一致（rustc/路径差异），对账以本轮 §3 清单为准。
5. 上游 issue 通道：#74/#75 仍 open（lane I 实测）⇒ 0002b/0004 仍是本机私补；002/003/004 同理（retire 判据见各补丁文件头，54 上游均未满足）。
6. `patches/`、`TASKS/`、`INDEX.md` 未改（硬边界）；本轮唯一写入 = `build/droidloom-54-src/**` + 本文件。
