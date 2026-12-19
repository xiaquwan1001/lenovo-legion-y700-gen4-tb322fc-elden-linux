# droidloom 0.1.0-51 → 0.1.0-52（image）+ 本地 patch 重打 + `#763` 复判 —— T50 下一步第一动作

**日期**：2026-11-28 22:15–22:40 · **执行**：父代理（串行，无子代理）· **设备**：U2（`ssh elden`，用户 `xuqianhui1001`）
**性质**：additive 覆盖安装（`tar --zstd -xf -C /`），零刷写、零内核改动；宿主侧另编了两个 Rust 件（本地 patch 承接）。
**结论**：**`#763` 在 0.1.0-52 已修**（号段框**逐键**输入 11 位**全部落字**，Android Settings 搜索框 6 字对照通过）。
中途踩到一条**升级副作用**（本地 patch 承接二进制被上游原件覆盖 ⇒ cell 起不来），已修并有回滚件。

## 0. 一页结论

| # | 问题 | 判定 | 依据 |
|---|---|---|---|
| 1 | 0.1.0-52 装上了吗 | ✅ **image-52 + 宿主 52 源码重编件** | `droidloomctl status` = `Android is ready`；`droidloomctl applications` 列出 5 个 Android 应用；`/etc/droidloom/package-state.json` 已改 `release: 52` |
| 2 | `#763`（「输入框只能进一个字」）修好了吗 | ✅ **修好** | 小红书号段框**逐键**输入 `13800138000`（11 次 `adb shell input text`，间隔 0.4 s）⇒ `uiautomator dump` = `text="138 0013 8000"`，截图 `Log in` 按钮由灰变红；`logcat` 里 `restarting=true` **仍然 11 次**（应用行为没变），但**每次按键都不再被丢** ⇒ 修的正是上游 `b30e8d8`（`EditorTask` 在 restart 时保留 task，`publish()` 不再算 `active=false`） |
| 3 | 对照 | ✅ Settings 搜索框 `abcdef` 6 字全进（`text="abcdef"`，`restarting=true` 0 次）—— 与 T48 记的「纯文本框本来正常」一致 |
| 4 | 升级有没有把别的搞坏 | 🟡 **踩到 1 条并已修**：`/usr/bin/droidloomd` 与 `droidloom-package-helper` 是**本地 patch 002/003/004 的承接件**，直接用上游 runtime 包覆盖 ⇒ `unshare: 未识别的选项 "--forward-signals"`（宿主 `util-linux 2.41.5`，该选项要 2.42）⇒ cell 起不来（`PITFALLS #768`） |
| 5 | 回滚路径 | ✅ 一条命令级 | 设备 `/root/droidloom-backup-20261128-52img/`（覆盖前的 `droidloomd` + `package-helper`）+ 主机 `~/dl-droidloom-51/`、`~/dl-droidloom-52/` 四件包 |

## 1. 512 升级包（现查，`gh api releases/tags/packages`）

| 包 | 大小 | sha256 |
|---|---|---|
| `droidloom-image-0.1.0-52-aarch64.pkg.tar.zst` | 66 873 071 B | `b5c14b92…17a4` |
| `droidloom-runtime-0.1.0-52-aarch64.pkg.tar.zst` | 11 131 885 B | `9a30e14e…e9b7` |
| `droidloom-source-0.1.0-52.tar.gz` | 4 105 876 B | `15caf5f8…64d3`（`gh` digest 一致） |

**关键事实（逐字节比对）**：`runtime-51` 与 `runtime-52` 的 `usr/bin/*` **完全相同**（`droidloomd`、`droidloom-supervisor`、`droidloomctl` …）；
`droidloom-supervisor` 源码 51↔52 **零 diff**；本升级的实质改动**全在 image 包**（`/usr/lib/droidloom/images/**`，含 `droidloom-ime` 的 `EditorTask` 修复）。
⇒ 因此**不需要重下 903 MB 的 base-49**，也**不需要换宿主件**（除非像本轮这样需要把本地 patch 重新编上）。

## 2. 踩坑链（`PITFALLS #768`，完整时序）

1. 按上一轮（49→51）口径直接 `tar --zstd -xf` 覆盖 runtime-52 + image-52 ⇒ 重启 ⇒ `droidloomctl status` = **`Android cell exited with exit status: 1`**。
2. `journalctl -u droidloomd.service`：`unshare: 未识别的选项 "--forward-signals"`（每 ~4 s 重试一次）。
3. 证据链：设备 `util-linux 2.41.5-0+deb13u1`（`unshare --help` 无该选项，直接跑 `unshare --forward-signals true` = rc=1，**11-18 起未变**）；
   而 `droidloom-supervisor`/`droidloomd` 源码里 `--forward-signals` 仍在（51/52 同）。
4. **真因**：上一轮 T2 的**本地 patch 002「去 `--forward-signals`」承接二进制是 `/usr/bin/droidloomd`**（见
   `patches/local/droidloom-local-20261127/BUILD.md` §3），覆盖安装把它换回了上游原件 ⇒ 选项又回来了。
   （另：`/usr/lib/droidloom/droidloom-package-helper` 的 004 补丁同样被冲掉 —— 用 pre/post sha 快照对比可证。）
5. **错误回滚陷阱**：我先把 `runtime-51 + image-51` 覆盖回去 ⇒ **仍然起不来**，因为 51 包同样是**未打补丁的上游原件**。
   ⇒ 「回滚版本」≠「回滚到可用状态」，本地 patch 必须重打（这是本轮最有价值的一条教训）。

## 3. 正确做法（本轮实际执行、可重放）

```sh
# 1) 只解 image（Android 侧改动都在这里）；runtime 与上一轮逐字节相同可不换
systemctl --user -M xuqianhui1001@.host stop droidloom.service
sudo -n tar --zstd -xf droidloom-image-0.1.0-52-aarch64.pkg.tar.zst -C / \
     --exclude=.PKGINFO --exclude=.MTREE --exclude=.BUILDINFO --exclude=.INSTALL

# 2) 宿主件：从 source-52 重打 002/003/004 后交叉编（26.8 s，冷启）
tar xf droidloom-source-0.1.0-52.tar.gz -C ~/elden-cache/build      # → droidloom-52-src/
cd ~/elden-cache/build/droidloom-52-src
P=~/y700-elden/patches/local/droidloom-local-20261127
patch -p1 --fuzz=0 < $P/002-remove-forward-signals.patch        # ✅ 52 上 fuzz=0 直接过
patch -p1 --fuzz=2 < $P/003-host-resolvers-in-lease.patch        # ✅ 仍需 fuzz=2（顺序：002 之后）
patch -p1 --fuzz=0 < $P/004-runuser-sbin-path.patch              # ✅ 52 上 fuzz=0 直接过
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc PKG_CONFIG_ALLOW_CROSS=1 \
       CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
cargo build --release --locked --target aarch64-unknown-linux-gnu \
      -p droidloom-supervisor -p droidloom-package-support -j6   # droidloomd 是 supervisor 包的 bin

# 3) 部署（先备份）
sudo -n mkdir -p /root/droidloom-backup-20261128-52img && sudo -n cp -a \
  /usr/bin/droidloomd /usr/lib/droidloom/droidloom-package-helper /root/droidloom-backup-20261128-52img/
sudo -n install -m755 target/aarch64-unknown-linux-gnu/release/droidloomd /usr/bin/droidloomd
sudo -n install -m755 target/aarch64-unknown-linux-gnu/release/droidloom-package-helper \
  /usr/lib/droidloom/droidloom-package-helper
sudo -n systemctl restart droidloomd.service
systemctl --user -M xuqianhui1001@.host start droidloom.service   # ⇒ Android is ready
```

产物判据（实测）：

| 件 | sha256 | `grep -c forward-signals` | max GLIBC |
|---|---|---|---|
| `droidloomd`（52 源码 + 002/003） | `de0f1dca2462295bca19fffce2cf6f718672ec6baf4fb7701574e0e122976501` | **0** | `GLIBC_2.39` ≤ 设备 2.41 |
| `droidloom-package-helper`（52 源码 + 004） | `bc83de75eb21f766850ce6a2c230719ae37c18c59479b22b6434802da23bb005` | 0 | 同上 |
| `droidloom-supervisor`（同包，未部署/未变语义） | — | 1（注释/未走路径） | — |

> 少了 `/usr/local/bin/unshare` shim 也不再需要（判据②按 T2 仍成立：cell 起来且 `which unshare` 只有系统件）。

## 4. `#763` 复判（T48 / T50 的判据）

**设备状态**：cell = image-52 + 宿主 patched-52；`adb devices` = `10.177.0.2:5555 device`；宿主合成器已 `wlr-randr --output DSI-1 --on`（设备空闲会 DPMS Off，`grim` 全黑），
锁屏用 `sudo -n /tmp/uinput-touch swipe 952 2800 952 600` 解锁（`tools/uinput-touch`，见 `archive/20261219-reports-old/droidloom-upgrade-51-ime-20261127.md` §3.1）。

```sh
droidloomctl launch com.xingin.xhs            # task=78
sudo -n /tmp/uinput-touch tap 950 1626        # 「Log In」
sudo -n /tmp/uinput-touch tap 1556 786        # 清空号段框（✕）
adb logcat -c
for d in 1 3 8 0 0 1 3 8 0 0 0; do adb shell input text $d; sleep 0.4; done
adb shell uiautomator dump /sdcard/ui.xml; adb shell cat /sdcard/ui.xml | grep -o 'text="[^"]*"'
```

| 判据（T48 原始口径） | 52 实测 | 结论 |
|---|---|---|
| 号段框能连输 11 位且每键不被丢 | `text="138 0013 8000"`（11/11 落字），`Log in` 按钮由灰转红 | ✅ |
| 每键 restart 是否仍发生 | `logcat \| grep -c restarting=true` = **11**（仍逐键 restart） | 应用行为未变，**修的是 restart 期间不再丢 submission** |
| 对照：Settings 搜索框 6 字全进 | `text="abcdef"`（`restarting=true` = 0） | ✅ |
| 键盘是否上屏 | 宿主 `grim` 全程**无 OSK 窗口** | ❌ 仍缺（`#65` 占位 IME `onShowInputRequested` 恒 false；与本条无关，属 T3/上游 issue） |

**判读**：`#763` 的 Android 侧缺陷（`task=0 ⇒ active=false ⇒ apply() 丢提交`）在 52 已由上游 `b30e8d8` 修掉；
我们把「要重编 AOSP」从持续成本里划掉的前提**成立**（对应 `TASKS/ANDROID-COMPAT.md §6` 的 F3 推翻条件**未触发**）。
用户可见的剩余缺口只有**宿主键盘不上屏**（T3 / 上游 `#65`），与本条不是同一件事。

## 5. 残差 / 待办

- **T49**（宿主 OSK 数字键盘回不去 9 键）不受本轮影响，仍待做。
- 宿主 `droidloom-wayland`/`droidloom-audio`/`droidloom-devices`/`droidloom-gpu-server` 仍是上游 51 原件（本组补丁不涉及；T44 裁决：不走 Arch sysroot，后续在 Debian/Ubuntu arm64 内编）。
- 每次升级都必须**重打 002/003/004** 并重编 `droidloomd`+`droidloom-package-helper`（`PITFALLS #768`）；
  退役判据不变：`grep -c forward-signals runtime/` / `runuser` 命中数归零即可撤这两贴。
- 设备 `/tmp` 里的 52 包已清（tmpfs，省 RAM）；包在主机 `~/dl-droidloom-5{1,2}/`。

## 6. 复现/校对（最小）

```sh
# 版本与状态
ssh elden 'droidloomctl status; sudo -n cat /etc/droidloom/package-state.json; sha256sum /usr/bin/droidloomd'
#   ⇒ Android is ready / "release": 52 / de0f1dca…6501
# 上游证据（52 的 IME 修复）
grep -n "EditorTask\|restarting" ~/dl-droidloom-52/droidloom/android/framework/droidloom-ime/src/com/android/droidloom/ime/*.java
diff -ru ~/dl-droidloom-51/src/droidloom/android/framework/droidloom-ime \
        ~/dl-droidloom-52/droidloom/android/framework/droidloom-ime   # ⇒ 新增 EditorTask.java + EditorTaskTest.java
```
