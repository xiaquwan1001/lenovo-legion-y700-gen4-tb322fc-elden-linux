# droidloom 61/62 取证 + rebase 可行性（第十四轮 lane f，只读/不上机/不外发）

- **性质**：主机侧 + 上游只读 API（`gh` 只读）。零设备写入（无 ssh 写 / adb / scp / 重启）、零评论/发帖、零 push、未动 `patches/upstream/**`、未改本仓脚本。
- **一句话结论**：上游最新 release = **`v0.1.0-62`**（`da5bf35`，2026-12-04T13:32Z），**aarch64 的 base 镜像至今仍是 `0.1.0-49`**（`image-0.1.0-61-aarch64` 的 `.PKGINFO` 里 `depend = droidloom-base=0.1.0-49`，且 packages 资产里根本没有 aarch64 的 base 50–62）；我们 3 条 `local:` 提交里 **1 条已被上游 61 收掉（resolvers，8fea479）**，另 2 条 clean 落到 61/62（**零冲突**）；推荐上机靶 = **`v0.1.0-61`**（上游 #67 逐字点名的版本，且 61 才有「挂起时也能读日志」的 `droidloomctl logs`）；**出件已真造**（`out/droidloom-61/runtime-bins/`，3 件 aarch64，max GLIBC 2.39）。

## §1 上游现态（2026-12-04 22:0x 现查）

### 1.1 四个「版本」的坐标

| release | git tag / sha | tag 日期 | 对照上一版的提交数 | aarch64 资产（updatedAt） |
|---|---|---|---|---|
| 59 | **无 tag**（= `7015879`，见 1.3） | — | `250fe9d..7015879` = **11** | runtime 11 887 847 B / image 68 522 399 B（2026-12-04T01:30Z） |
| 60 | `v0.1.0-60` `6918dba` | 2026-12-04 | `7015879..6918dba` = **3** | runtime 11 886 840 B / image 68 522 471 B（10:37Z） |
| 61 | `v0.1.0-61` `9fbeeea` | 2026-12-04 | `6918dba..9fbeeea` = **7** | runtime 11 914 742 B / image 68 519 616 B（12:21Z） |
| 62 | `v0.1.0-62` `da5bf35` | 2026-12-04 | `9fbeeea..da5bf35` = **3** | runtime 11 924 101 B / image 68 519 641 B（13:29Z） |

**与本机相关的条目**（逐版，其余为分发/文档面）：

- **59（11 条）**：`0feec5c` Composer: SurfaceFlinger waits for the first display at startup（composer/display 路）· `7015879` Droidloom starts with the session after its first start（#58 清单「start on launch/install」，`#58` 已由此收）· `300c0a4` Android build: Soong 分析内存上限 · `e7702cc` PipeWire <1.6 的声音 / 过旧 NVIDIA 不转发。
- **60（3 条）**：`8daef10` Bazzite 等 image-based Fedora · `1be83c4` 每版一个 GitHub release（**per-version release 从 60 才有**）· `6918dba` Package release 60。**无 runtime/wayland/display 行为改动**。
- **61（7 条）**：`fc1042f` **Logs answer during a boot that hangs**（= 挂起中也能读日志，正是 #67 取证的前提）· `8fea479` Apps start a stopped Droidloom + APK 双击打开 + **lease 里带宿主 resolvers（`fn dns()` 首次出现）** · `7a3ade4` fit-output 窗口开时即最大化（`#79` 的正式修）· `3bc493a` 沉浸式 Android 应用留在自己窗口 · `9c42db5` Mali 走 Mesa OpenGL · `dd92887` 文档：不支持 Android 键盘应用（#69）。
- **62（3 条）**：`2dbc9a2` **droidloom-supervisor: 砍掉空闲 ADB 轮询 + 过滤 DHCP packet socket**（直接触及「adb 里看不到 cell」这条症状的取样路径）· `1a04021` Pin Teto（商店专属修复，应用面）· `da5bf35` Package release 62。

**58/59 没有 git tag，也没有独立 GitHub release**：`gh release list` 只有 `0.1.0-60/61/62` + 滚动 `packages`；`gh api repos/denialwm/droidloom/tags` 只回 `v0.1.0-62/61/60/packages`；也**不存在** `Package release 59` 提交（`git log --grep 'Package release'` = 49…58、60、61、62）。59 的实物只有 packages release 里的 `*-0.1.0-59-*` 资产（runtime/image 时间戳 2026-12-04T01:30Z），对应提交 `7015879`（与本仓 `archive/20261219-reports-old/droidloom-rebase-59-20261204.md` 的当时读数一致）。

### 1.2 **base 镜像代次：aarch64 至今仍 = `0.1.0-49`**（直接证据）

```
$ gh release view packages --json assets -q '.assets[].name' | grep 'base.*aarch64'
droidloom-base-0.1.0-49-aarch64.pkg.tar.zst        # 903 293 629 B，唯一一个 aarch64 base
$ gh release view packages ... | grep '^droidloom-base'
droidloom-base-0.1.0-49-{aarch64,x86_64}.pkg.tar.zst / _0.1.0-49_amd64.deb / *.fedora.x86_64.rpm
droidloom-base-0.1.0-62-{x86_64}.pkg.tar.zst / _0.1.0-62_amd64.deb / *.fedora.x86_64.rpm
```

⇒ **base 62 只给 x86_64 发了，aarch64 没有任何 50–62 代的 base**。再看 image 61 的依赖（下载真包后解 `.PKGINFO`，逐字）：

```
$ sha256sum droidloom-image-0.1.0-61-aarch64.pkg.tar.zst
02938bf84ea5b4e24dbc84ed5dfeb77c5d192362525657dbd6cec7f3866dc41d   # = release digest sha256:02938bf8…（逐字一致）
$ tar --zstd -xOf …  .PKGINFO | grep -E '^(pkgver|arch|depend = droidloom-base)'
pkgver = 0.1.0-61
arch = aarch64
depend = droidloom-base=0.1.0-49
```

**结论**：base 代次**没有升**（aarch64 仍 `0.1.0-49`），且 61/62 的 aarch64 image **就是声明依赖 base-49** ⇒ base-49 **不挡「装 61/62」**（它本来就是 aarch64 的唯一前置），但它**挡住一切落在 base 镜像里的上游修**（base 是 system/product/system_ext；例：#67 提的 health-HAL `interface` 行属 `android/aosp-patches/`，v0.1.0-62 树里根本没有该补丁，见 1.4）。上游 `synthia-si[bot]` 的说法与我们一致（comment 7411684397，逐字）：「**Base 49 alone isn't the cause: release 59 boots on it on one of our x86_64 machines.**」——但注意该反例是 **x86_64**，而 x86_64 有 base 0.1.0-62 可装，故该句不能证明 aarch64 上 base-49 无关（矛盾点见 §5）。

### 1.3 `#67` 原文逐字（要哪 5 份、判据是什么）

- issue `#67`「Boot hangs: system_server waits forever for android.hardware.health.IHealth/default (barbet, base 0.1.0-49)」，**state = open**（`closed_at = null`）。
- **对我们这条线的要求 = comment id `7411684397`，`synthia-si[bot]`，2026-12-04T12:36:49Z**（逐字，节选完整命令块）：

```
Could you try release 61? Its `droidloomctl logs` also answers while Android is still starting.
Start it, leave it hanging for about two minutes, then run this before you roll back:

droidloomctl logs -n 2000 > android.txt 2>&1
droidloomctl crashes > crashes.txt 2>&1
journalctl --user -b -u droidloom.service --no-pager > presenter.txt
sudo journalctl -b -u droidloomd.service --no-pager > droidloomd.txt
sudo dmesg > dmesg.txt

`dmesg` matters most if the first two come back empty: Android's init writes there.
Please attach the files, and check them for anything private first.
```

⇒ **5 份 = `android.txt` / `crashes.txt` / `presenter.txt` / `droidloomd.txt` / `dmesg.txt`**；**判定标准（原文口径）= 「先两件为空时以 `dmesg` 为主证据，因为 Android 的 init 往那里写」**；并附「附件前自查隐私」。前置条件：**先起 61、让它挂 ~2 分钟、再取证**（不是就绪后取证）。

### 1.4 `122d4e7` 修了什么、进了哪一版

```
$ git show --stat 122d4e7
122d4e751d11bf70232b5b6026e6b46fe8ff059f   Thu Dec 3 22:11:33 2026 +0100
A task follows the last size its window asked for   (Fixes #83.)
 android/framework/droidloom-window-policy/java/com/android/server/wm/DroidloomTaskBackend.java | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)
$ git tag --contains 122d4e7
v0.1.0-60
v0.1.0-61
v0.1.0-62
$ git merge-base --is-ancestor 122d4e7 250fe9d && echo in-release-58
in-release-58
```

⇒ 修的是 **window-policy 里「resize 请求被跳过」的判断**（只在「前一条请求要的尺寸相同」时才跳过；`Fixes #83`）。它属 **droidloom-image** 面（`android/framework/droidloom-window-policy`），**不在 base 镜像里**。**首个带 tag 的 release = 60**，但按历史它是 **58 打包提交（`250fe9d`）的祖先** ⇒ image 58/59/60/61/62 都含它（`#83` 已 closed，关闭评论 = bot 7406976718）。

## §2 rebase 可行性（真做，两个分支都在 `~/src/droidloom`）

### 2.1 仍需要的 `local:` 提交清单（现查）

```
$ git log --oneline --grep='^local:' 250fe9d..elden-rebase-58
493b8f5 local: route keys to the task whose surface holds the text input      (#74 面)
90f3877 local: keep the host text input enabled while Android restarts its IME (#65 面, T38/T43b)
bb87c30 local: lease the host's resolvers to the cell                         (#48 面)
```

（`elden-rebase-58` 现 = `250fe9d` + 这 3 条；`#58` 的 runuser 修复 `e22c6ff` 与 `#79` 的旋转修复 `63d0443` **已在 58 期退役**，本轮无新增回潮。）

### 2.2 结果：61 与 62 都 **2 保住 / 1 退役 / 冲突 1 处（已按判据退役解决）**

| 分支 | 基线 | 结果 | `git diff --stat` 对上游 |
|---|---|---|---|
| `elden-rebase-61` | `v0.1.0-61` (`9fbeeea`) | `c08be2d`(IME) + `4fd8fc3`(键路由) | 2 files changed, 78 insertions(+), 5 deletions(-) |
| `elden-rebase-62` | `v0.1.0-62` (`da5bf35`) | `a1f3b2e`(IME) + `46bf394`(键路由) | 同上（逐字同分布） |

逐条判定：

| local 提交 | 61/62 判定 | 判据（证据） |
|---|---|---|
| `bb87c30` resolvers | **退役（上游已收）** | 上游 `8fea479` 首次引入 `fn dns()`（`git log -S'fn dns()' 250fe9d..v0.1.0-62` 只有它；`git tag --contains 8fea479` = `v0.1.0-61 v0.1.0-62`）；同一逻辑现位于 `runtime/droidloom-supervisor/src/dhcp_responder.rs:60`，并在 `:242` 的每次应答里调用（`reply(request, lease, &dns())`）——比我们的实现多一层去重、其余等价。`#58` 关闭评论（id 7411383709，2026-12-04T12:23:48Z）逐字：「**Starts when needed, ready means ready, host DNS, setup errors, opening APKs: 8fea479, release 61.**」 |
| `90f3877` IME held | **保住** | `graphics/droidloom-wayland/src/text_input.rs` 在 `250fe9d..v0.1.0-62` **零上游改动** ⇒ 无撞车；61 分支上 `cargo test --release -p droidloom-wayland` = **117 passed / 0 failed / 2 ignored + 集成 8 passed**（rc=0），含 `t38_withholds_disable_while_entered_and_holds_state` |
| `493b8f5` 键路由 | **保住（但存疑，见下）** | `graphics/droidloom-wayland/src/main.rs` 上游 58→62 有 3 个提交（`3bc493a`、`7a3ade4`、`f343232`）动过，但 3-way **clean 落位**（无冲突、无手工编辑），`key_target` 定义与三个键盘回调调用点结构未变 |

**冲突明细（唯一一处，出在 `bb87c30`，已按「上游已同处修掉 ⇒ 退役」解决）**：
`git cherry-pick bb87c30` 在 61 上冲突 **2 个文件**：`runtime/droidloom-supervisor/src/development_network.rs`（`LEASE` 常量块 vs 我们的 `LEASE_SERVER/LEASE_CLIENT/PUBLIC_RESOLVERS/lease()`）与 `runtime/droidloom-supervisor/src/dhcp_responder.rs`（我们的 `Lease.dns: Resolvers` 字段 vs 上游把 `Lease` 收成仅 3 字段、DNS 改由 `dns()` 每次应答现算）。**解冲突判据 = 「上游在同一语义位置已有等价或更强的实现」⇒ 整条退役（`git cherry-pick --skip`），不做文本合并**——理由：两种实现都在每次 DHCP 应答时读 `/run/systemd/resolve/resolv.conf`→`/etc/resolv.conf`、跳过 loopback、追加 1.1.1.1/8.8.8.8，保留我们的会与 `Lease` 的 const 形态打架且无新增行为。**退役后 61/62 上再 cherry-pick `90f3877`/`493b8f5` = 零冲突**（现场实测）。

**撞车检查（「是否触到上游已修掉的同一处」）**：`bb87c30` = 撞车（上游 `8fea479` 同处同语义）⇒ 退；`90f3877` = `text_input.rs` 上游零改动 ⇒ 不撞；`493b8f5` = 上游改动同文件但不同位置，patch 结构未变 ⇒ 不撞（**但语义有效性被上游反驳**，见 §5）。

**`493b8f5` 的诚实状态**：`#74` 已 **closed**，关闭评论（id 7411720893）逐字：「**We're not taking the patch. It only acts when no window has keyboard focus, and compositors send keys only to the window that has it. In the case you first described, keys going to the previously focused window, it would change nothing.**」并指出「The backspace problem is **#75, fixed in release 57**」（`#75` = 编辑键按符号转发，对应上游 `e5f284a`）。⇒ 该提交**可以 clean 保留**（不阻塞本轮），但**下一轮应以「上游-only（`v0.1.0-61` 原 tag）」做 A/B**：若 OSK BackSpace 在上游-only 上已正常，则退役它（与 `#58`/`#79` 同处置）。

## §3 出件可行性（真造了 61 一版）

- **能用同一路径重建**：58/59 期走得通的路子原样适用——`cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -p droidloom-wayland`，交叉链接器 = `build/tools/aarch64-cc-sysroot.sh`（`aarch64-linux-gnu-gcc --sysroot=out/sysroot-trixie-arm64`）+ `PKG_CONFIG_{LIBDIR,SYSROOT_DIR,ALLOW_CROSS}` 指该 sysroot。**没有任何 AOSP 树/Soong/NDK 需求**：这 3 件是纯 Rust 宿主件（`runtime/droidloom-supervisor` 的 3 个 bin + `graphics/droidloom-wayland`），image/base 才涉及 Soong。
- **本轮真造**（抢槽 + `timeout -k`）：

```console
$ timeout -k 5 900 build-slot run y700-elden:droidloom-lane-f-61 --jobs 12 -- bash -c '<上面那串 env + cargo build …>'
elden-rebase-61
    Finished `release` profile [optimized] target(s) in 12.59s
$ timeout -k 5 900 build-slot run y700-elden:droidloom-lane-f-62 --jobs 12 -- …   # 62 也编了一遍验证
    Finished `release` profile [optimized] target(s) in 5.66s
```

**产物 `out/droidloom-61/runtime-bins/`**（`SHA256SUMS` + `ARCH.txt` 同目录，`sha256sum -c` 全 OK）：

| 件 | 大小 | sha256 | max GLIBC |
|---|---|---|---|
| `droidloom-supervisor` | 3 169 384 B | `a14e9b3446f6862c7493ed2923a0ae2dae9ab16d75e7461c0850b17cbbe81c9f` | GLIBC_2.39 |
| `droidloomd` | 6 165 872 B | `e7b70a7e11d9d06c1b3bb124c2d239d29d561e5ef9ba97c037762db8a347fac9` | GLIBC_2.39 |
| `droidloom-wayland` | 9 665 688 B | `8d23fa2748e5fdcda800c747c09d5254d51a26b765eedc6023b6f90246a22beb` | GLIBC_2.39 |

（口径同 58 期：只 3 件补丁件；`droidloomctl` 也一并编出但**打包内自带**，不进本目录。max GLIBC 2.39 ≤ 设备 Debian 13 的 2.41。）

## §4 上机复测取证 spec（本轮**不上机**；下一轮 L0 粘贴执行）

**物料**（主机侧，只读下载）：`droidloom-runtime-0.1.0-61-aarch64`（11 914 742 B，`sha256:2fbfebcf4783e83b72bdb2812f4bcb43f68884201d57d7233f05056b91856a4f`）+ `droidloom-image-0.1.0-61-aarch64`（68 519 616 B，`sha256:02938bf8…dc41d`）+ 本报告 §3 的 3 件。

### 4.1 设备侧（POSIX sh，**只读**取证；写入设备的动作仅 `droidloomctl` 的控制请求，不改文件）

```sh
#!/bin/sh
# 前提：cell 已按 61 物料装好并已 --apply 拉起，正处于「挂起 ~2 分钟」的窗口内。
# 纪律：所有 ctl 调用套 timeout（未 ready 时 droidloomctl 单次可阻塞 250 s，PITFALLS #824/#825 同类）；
#       进程匹配一律 ps -eo comm + grep -x。
set -u
U=$(id -u xuqianhui1001); OUT=/tmp/dl67; mkdir -p "$OUT"
UE="XDG_RUNTIME_DIR=/run/user/$U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus WAYLAND_DISPLAY=wayland-0"
asuser() { printf '%s ' "$UE"; }   # 用法：su - xuqianhui1001 -c "$(asuser)droidloomctl …"

# ① android.txt —— #67 第 1 条（droidloomctl logs）
timeout -k 5 60 su - xuqianhui1001 -c "$(asuser)timeout -k 5 40 droidloomctl logs -n 2000" >"$OUT/android.txt" 2>&1; echo "1 rc=$?" >>"$OUT/rc.txt"
# ② crashes.txt —— #67 第 2 条
timeout -k 5 60 su - xuqianhui1001 -c "$(asuser)timeout -k 5 40 droidloomctl crashes" >"$OUT/crashes.txt" 2>&1; echo "2 rc=$?" >>"$OUT/rc.txt"
# ③ presenter.txt —— #67 第 3 条（user 单元）
timeout -k 5 60 su - xuqianhui1001 -c "$(asuser)journalctl --user -b -u droidloom.service --no-pager" >"$OUT/presenter.txt" 2>&1; echo "3 rc=$?" >>"$OUT/rc.txt"
# ④ droidloomd.txt —— #67 第 4 条（系统单元；设备上已是 root）
timeout -k 5 60 journalctl -b -u droidloomd.service --no-pager >"$OUT/droidloomd.txt" 2>&1; echo "4 rc=$?" >>"$OUT/rc.txt"
# ⑤ dmesg.txt —— #67 第 5 条，最要紧（Android init 往 kmsg 写）
timeout -k 5 60 dmesg >"$OUT/dmesg.txt" 2>&1; echo "5 rc=$?" >>"$OUT/rc.txt"

ls -l "$OUT"                          # 6 份：5 份日志 + rc.txt
```

主机侧取回（**只读**，经现成入口）：

```sh
for f in android.txt crashes.txt presenter.txt droidloomd.txt dmesg.txt rc.txt; do
  scripts/device-ctl get "/tmp/dl67/$f" "out/droidloom-61/logs67/$f"     # scp + 两侧 sha256 校验
done
```

### 4.2 逐条「合格 / 不合格」判据

| 文件 | 合格 | 不合格 / 处置 |
|---|---|---|
| `android.txt` | `rc=0` 且 **非空**（含 ≥1 行 Android 日志 = 61 的 `fc1042f` 生效） | 0 字节且 `rc.txt` 为 0 ⇒ 记「logs 挂起期不可用」，**不判整个取证失败**（#67 已允许以 dmesg 为主） |
| `crashes.txt` | 文件存在且 `rc=0`；**空 = 无 crash，合法** | `rc≠0` ⇒ 命令失败（非结论），重跑一次 |
| `presenter.txt` | 含 `Android is ready` **或** `boot phase:` 行（证明取样窗口覆盖挂起点） | 全空且 `rc=0` ⇒ user 单元未跑，先查 `systemctl --user status droidloom.service` |
| `droidloomd.txt` | 含 `ADB connected` 或 `boot phase` 行 | 空 ⇒ 系统单元未起，记 FAIL |
| `dmesg.txt` | **含 ≥1 行 `init:`**（Android init 的 kmsg 输出）；且 `dmesg -T` 时间戳覆盖那 2 分钟窗口 | 无 `init:` 行 ⇒ **这份数据对 #67 无用**，必须重取（先 `dmesg \| tail` 确认 kmsg 未被 `dmesg_restrict` 挡） |
| 整体 | 5 份齐全 + `dmesg.txt` 有 `init:` 行 + 窗口覆盖 ⇒ **可发** | 任何一项不达 ⇒ 记清楚哪一项，别把不达当「没有失败」 |

### 4.3 失败时回滚到 55（**只用现成入口，不自造**）

```sh
# 设备侧（POSIX sh，本仓现成脚本：scripts/droidloom-59-upgrade.sh，--rollback 恢复最新 /root/droidloom-backup-58-*）
sh /tmp/droidloom-59-upgrade.sh --check      # 先只读判据，看是否已 FAIL
sh /tmp/droidloom-59-upgrade.sh --rollback   # 停两 unit → 从最新备份恢复 runtime/images/package.json/宿主件 → 起 unit → 自检
```
判据：回滚后 `droidloomctl status` = `Android is ready`、`adb devices` 有 `10.177.0.2:5555  device`、`systemctl --failed` 空、`package.json` 的 `release` = 55（58 期实测该路径可用，见 `archive/20261219-reports-old/droidloom-58-device-20261204.md` §2.1）。**注意**：61 的 `--apply` 需派生一份 61 料脚本（58→59 期就是这么派生的），本 lane **不写脚本**；`--rollback` 与 `--check` 沿用现成 59 脚本即可（它按 `droidloom-backup-58-*` 取最新备份 = 55 态）。

### 4.4 只能上机得 vs 主机侧已可预判

- **只能上机**：Android 到底停在哪个 phase、`dmesg.txt` 里 `init:` 的原文、ADB 串号是否出现、`#79` 旋转是否跟随（需 `7a3ade4`，image 61 才有）、OSK BackSpace（`e5f284a`+`key_target`）。
- **主机侧已可预判**：61 依赖 base-49（`.PKGINFO` 逐字）· `droidloomctl logs/crashes` 在 61 存在（源码 `droidloomctl.rs:118/132`）· 3 件补丁件可交叉编且 max GLIBC 2.39（§3）· image 61 含 `7a3ade4`/`122d4e7`（`git tag --contains`）· `text_input.rs` 无上游撞车。

### 4.5 推荐测试靶 = **`v0.1.0-61`**（62 作为紧随其后的对照）

理由（按权重）：
1. **#67 逐字点名 61**（comment 7411684397「Could you try release 61?」）⇒ 回帖数据的版本号与上游预期对齐，避免「你测的不是我要的版本」。
2. **61 才带 `fc1042f`（挂起时也能读日志）**——这是 #67 要的 5 份日志里前两份能不能拿到的**前提**；58/59 上这条链不存在。
3. **62 相对 61 的 3 条里，`2dbc9a2` 直接改的是「空闲 ADB 轮询 + DHCP packet socket 过滤」**——正好压在「adb 里看不到 cell」这条症状的取样路径上（且 DHCP 过滤与 `#48` 的 DNS 面相邻）。**先测 61 拿干净基线，再用 62 判这条改动是否改变症状**，比一上来测 62 更有信息量（62 若变好，也说不清是修好了还是取样被改了）。
4. 两个分支互不冲突（62 上 rebase 逐字同分布），**61 有结论后 62 的料与件现成**（62 bins 的构建路径与 61 完全相同，本轮已编过验证）。

## §5 矛盾 / 缺证（不静默消化）

1. **任务背景里「#67 已 closed 并指 `122d4e7` 修 resize」与 API 读数不符**：`#67` 现 **state=open**（`closed_at=null`），且 `122d4e7` `Fixes #83`、关闭评论在 `#83`（bot 7406976718，2026-12-04T09:11Z）。⇒ 「closed + 指 resize」应归属 `#83`，**#67 仍开且在要日志**。
2. **`122d4e7` 的「进哪一版」有两种口径**：`git tag --contains` 只回 **60/61/62**（因为 58/59 没有 tag），但它同时是 `250fe9d`（release 58 打包提交）的祖先 ⇒ **image 58 起就含**。报告里两种说法都写死，避免下轮再吵。
3. **上游「base-49 不是原因」的证据是 x86_64**（comment 7411684397），而 x86_64 有 base `0.1.0-62` 可装、aarch64 没有 ⇒ 该反例对 aarch64 的证明力有限。我方读数（57/58/59 均停在同一 phase）与「base-49 无关」并不矛盾，但**也未被解释**。缺证：上游 aarch64 上 57+ 的启动读数（他们没给）。
4. **`493b8f5` 的语义有效性有争议**：上游 `#74` 关闭评论判「changes nothing」，而 `#75` 的修（`e5f284a`，57）可能已覆盖我们最初报的症状 ⇒ 未做设备 A/B 前**不判退役**，标为待 A/B。
5. **base 62 为何只发 x86_64**：packages release 里 `droidloom-base-0.1.0-62-*` 仅 x86_64/amd64；未找到任何 release note 解释 aarch64 缺失（`git log 250fe9d..v0.1.0-62 -- android/` 只有 4 条，均非「base aarch64 构建失败」类）。**缺证，不下结论**。

## §6 产物与边界

- 本报告：`archive/20261219-reports-old/droidloom-61-62-rebase-20261204.md`。
- 分支（**仅本地，零 push**）：`~/src/droidloom` `elden-rebase-61` = `9fbeeea`+`c08be2d`+`4fd8fc3`；`elden-rebase-62` = `da5bf35`+`a1f3b2e`+`46bf394`；工作区 clean，`main` 未动。
- 出件：`out/droidloom-61/runtime-bins/{droidloom-supervisor,droidloomd,droidloom-wayland,SHA256SUMS,ARCH.txt}`。
- 未做：未上机、未写设备、未评论/开 issue/PR、未 push、未改本仓脚本/台账/其他报告、未动 `patches/upstream/**`。
