# droidloom 本地 4 patch —— 构建与部署手册（2026-11-27 实测）

> 补丁源：`patches/local/droidloom-local-20261127/00{1..4}-*.patch`（对上 `droidloom-source-0.1.0-51.tar.gz`）。
> 本文只记**怎么把它们变成设备上的二进制并验收**；为什么打、退役判据见各 patch 文件头与 `TASKS/NEXT.md` T2。

## 1. 落地顺序与唯一需要 fuzz 的一贴

```sh
tar xf droidloom-source-0.1.0-51.tar.gz -C ~/elden-cache/build   # → ~/elden-cache/build/droidloom/droidloom
mv ~/elden-cache/build/droidloom ~/elden-cache/build/droidloom-51-src
cd ~/elden-cache/build/droidloom-51-src
patch -p1 --fuzz=0 < .../001-wifi-provisioning-self-healing.patch   # Android Java（要重编镜像，非本机可落地）
patch -p1 --fuzz=0 < .../002-remove-forward-signals.patch
patch -p1 --fuzz=2 < .../003-host-resolvers-in-lease.patch          # ★ 必须在 002 之后、需 fuzz=2
patch -p1 --fuzz=0 < .../004-runuser-sbin-path.patch
```

- **003 单独对未打 002 的树 `--fuzz=0` 会 2/2 hunk 失败**（`development.rs` 380/585 段落被 002 改过）——不是补丁坏了，是顺序+fuzz。落地后复核：`grep -rn 'forward-signals' runtime/` = **仅 1 处注释**；`1.1.1.1/8.8.8.8` 只剩注释/测试字面量。

## 2. 交叉编译（Debian/Ubuntu 主机 → aarch64，**不需要** Arch sysroot 就能编纯 Rust 件）

```sh
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
       PKG_CONFIG_ALLOW_CROSS=1 \
       CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc \
       CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
cargo build --release --locked --target aarch64-unknown-linux-gnu \
      -p droidloom-supervisor -p droidloomd -p droidloom-package-support -j4
```

- **能编出来的**（纯 Rust，实测 29 s 冷启）：`droidloom-supervisor`、`droidloomd`、`droidloomctl`、`droidloom-doctor`、`droidloom-applications`、`droidloom-package-helper`、`droidloom-update`、`droidloom-gapps`、`droidloom-gpu-gen`。
- **编不出来**（要 Arch ARM sysroot 的 C 库）：`droidloom-wayland`（`-lxkbcommon -lwayland-server`）、以及依赖它的 `droidloom-audio`/`droidloom-devices`/`droidloom-gpu-server`。**这 4 个本轮没动**，仍用 release 51 原件（本组补丁不涉及它们）。
  **★2026-11-28 用户裁决（T44）**：**不走 Arch ARM sysroot、不选 Arch 编译方式**；改为「后续直接在 Ubuntu/Debian arm64 环境编译」立项（依赖清单 + 最小可编配方先行）。在此之前这 4 个件继续用 release 51 原件，不要为它们拉 Arch 容器。
- glibc 门槛实测：`objdump -T` 最高 `GLIBC_2.39` ≤ 设备 `glibc 2.41`（Debian 13）⇒ 可直接用。

## 3. 部署（哪个二进制承接哪一贴）

| 补丁 | 承接二进制 | 设备路径 |
|---|---|---|
| 002 去 `--forward-signals` | **`droidloomd`**（`development.rs` 被 `droidloomd` 主二进制编译进去；只换 `droidloom-supervisor` **不生效**，实测会 `unshare: 未识别的选项`） | `/usr/bin/droidloomd` |
| 003 宿主 resolver 进 lease | `droidloomd`（`development_network.rs` / `dhcp_responder.rs`） | `/usr/bin/droidloomd` |
| 004 `runuser` 路径（Debian 只有 `/usr/sbin/runuser`） | `droidloom-package-helper` | `/usr/lib/droidloom/droidloom-package-helper` |
| 001 `WifiProvisioning` 自愈 | Android 镜像里的 systemui jar | **未落地**（要 AOSP 侧重编镜像） |

```sh
# 备份（回滚件）
sudo mkdir -p /root/droidloom-backup-20261127-t27
sudo cp -a /usr/bin/droidloomd /usr/bin/droidloom-supervisor \
           /usr/lib/droidloom/droidloom-package-helper /root/droidloom-backup-20261127-t27/
# 部署
sudo install -m755 droidloomd /usr/bin/droidloomd
sudo install -m755 droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper
sudo mv /usr/local/bin/unshare /root/droidloom-backup-20261127-t27/unshare-shim.moved   # 判据②
sudo -u <uid> XDG_RUNTIME_DIR=/run/user/<uid> systemctl --user restart droidloom.service
```

## 4. 验收（2026-11-27 22:2x–22:3x 实测，全绿）

| 判据 | 结果 |
|---|---|
| cell 仍 `Android is ready` | ✅ `droidloomctl status` = `cell u1001 is running …; Android is ready` |
| 删掉 `/usr/local/bin/unshare` 后仍能起 | ✅ shim 已移走；进程 = `unshare --mount --pid --mount-proc --ipc --uts --fork --kill-child=TERM --propagation=private /usr/bin/droidloom-supervisor development-enter …`（无 `--forward-signals`，走 util-linux 2.41.5 原版） |
| lease DNS = 宿主 resolver | ✅ cell `DnsAddresses: [223.5.5.5, 202.38.64.18, 1.1.1.1, 8.8.8.8]`（前两条 = 宿主 `resolvectl` 的 DNS）；**`nft list ruleset \| grep -c dl_dns_redirect` = 0**，cell 内 `ping www.ustc.edu.cn` 直接解析到 `202.38.64.246` |
| 侧证 | `droidloomctl applications` 列出 4 项（含 Trime）、`droidloom-doctor` 仍 1 WARN（`security.host_lsm`，与基线同项）、`systemctl --failed` = 0、`adb -s 10.177.0.2:5555` 在线 |

**回滚**：把 `/root/droidloom-backup-20261127-t27/` 三个原件 `install` 回去 + 把 `unshare-shim.moved` 移回 `/usr/local/bin/unshare` + `systemctl --user restart droidloom.service`。

## 5. 没做的事

- **001 未落地**：`WifiProvisioning.java` 属 Android systemui，要跑 droidloom 的包构建器（podman + AOSP 缓存 + Arch ARM sysroot，上游文档 `docs/BUILDING.md`）才出 `image` 包，**>1 GiB 下载红线**，本轮不碰。⇒ 跨重启的「Wi-Fi 被永久禁用」仍会发生（T2 的 001 与 issue #48 主因都等它）。
- 004 覆盖的 `before/remove`（镜像 setup）路径未单独跑；只做了「装上 + 文件路径存在性」核对。
- 镜像/runtime 的 pacman 元数据没改（我们只替换了 3 个二进制文件，`/usr/share/droidloom/package.json` 仍记 release 51 原件 sha）。

## 6. 对 `source-52` 重打（2026-11-28 实测，升级后**必做**）

> 背景与踩坑全链 = `PITFALLS #768`、`archive/20261219-reports-old/droidloom-upgrade-52-763-20261128.md` §2–§3。
> 一句话：`/usr/bin/droidloomd` 与 `/usr/lib/droidloom/droidloom-package-helper` 是 002/003/004 的**承接件**，
> 任何 `tar` 覆盖（升级**或**回滚到旧 release）都会换成上游原件 ⇒ cell 起不来。

```sh
tar xf droidloom-source-0.1.0-52.tar.gz -C ~/elden-cache/build      # → droidloom-52-src/
cd ~/elden-cache/build/droidloom-52-src
P=~/y700-elden/patches/local/droidloom-local-20261127
patch -p1 --fuzz=0 < $P/002-remove-forward-signals.patch      # 52 上 fuzz=0 通过
patch -p1 --fuzz=2 < $P/003-host-resolvers-in-lease.patch      # 仍需 fuzz=2，且必须在 002 之后
patch -p1 --fuzz=0 < $P/004-runuser-sbin-path.patch            # 52 上 fuzz=0 通过
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc PKG_CONFIG_ALLOW_CROSS=1 \
       CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
cargo build --release --locked --target aarch64-unknown-linux-gnu \
      -p droidloom-supervisor -p droidloom-package-support -j6    # 26.8 s；droidloomd 是 supervisor 包的 bin
```

产物（2026-11-28 22:23 实测，已上机）：

| 文件（`target/aarch64-unknown-linux-gnu/release/`） | sha256 | 判据 |
|---|---|---|
| `droidloomd` | `de0f1dca2462295bca19fffce2cf6f718672ec6baf4fb7701574e0e122976501` | `grep -c forward-signals` = **0**；`GLIBC_2.39` ≤ 设备 2.41 |
| `droidloom-package-helper` | `bc83de75eb21f766850ce6a2c230719ae37c18c59479b22b6434802da23bb005` | `runuser` 指向 `/usr/sbin` |

部署/备份（本轮实际命令）：

```sh
sudo -n mkdir -p /root/droidloom-backup-20261128-52img
sudo -n cp -a /usr/bin/droidloomd /usr/lib/droidloom/droidloom-package-helper /root/droidloom-backup-20261128-52img/
sudo -n install -m755 droidloomd /usr/bin/droidloomd
sudo -n install -m755 droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper
sudo -n systemctl restart droidloomd.service && systemctl --user -M xuqianhui1001@.host start droidloom.service
```

验收：`droidloomctl status` = `Android is ready`、`sha256sum /usr/bin/droidloomd` = 上面那件、**无 `/usr/local/bin/unshare` shim 也能起**（判据②不回归）。

⚠️ 升级只需 image 时**不要**顺手解 runtime 包：`runtime-51` 与 `runtime-52` 的 `usr/bin/*` 逐字节相同，
覆盖等于把补丁件换回原件，白折腾一轮（`PITFALLS #768`）。
