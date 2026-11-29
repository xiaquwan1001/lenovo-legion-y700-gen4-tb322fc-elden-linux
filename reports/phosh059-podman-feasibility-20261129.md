# phosh 0.59 全对齐真实可行性 —— rootless podman (sid/forky arm64) 实测

- 日期：2026-11-29；lane：N（podman 验证，不碰设备写操作、不装宿主包）
- 上游基线：phosh/phoc/stevia `v0.59.0`、gmobile `v0.7.5`（Debian sid 打包 `0.59.0-1*`）
- 设备基线（实测 `ssh elden dpkg-query`）：phosh `0.46.0-3+deb13u1`、phoc `0.46.0-1`、phosh-osk-stub `0.46.0-1`、libgmobile0 `0.3.1-1`、gnome-session-bin `48.0-1+deb13u1`、gnome-settings-daemon `48.1-1`、libc6 `2.41-12+deb13u4`（Debian trixie）

## 0. 结论先行（四句）

1. **phosh 0.59 在 trixie 上不可解**：`Breaks: gnome-settings-daemon (<< 49)`（设备 48.1）+ `Breaks: phosh-osk-stub`（设备 0.46.0）+ sid-only 依赖链（`libgnome-desktop-3-21 (>= 51~alpha)`、`libedataserver-1.2-28`、`phosh-common >= 0.59.0-1` 等），apt 原生解析器直接报 unmet 退出（§3.2 原文）。
2. **glibc 不是门槛**：所有实测二进制最高 GLIBC 符号 = `2.39`（phosh 主程序），sid 伴生库链最高 `2.38`，设备 `2.41` 全部满足（§5.2）。
3. **「全对齐」比任务背景引述的更轻也更重**：Debian 实测包元数据里 `gnome-session-bin (>= 49)` / `gsd (>= 49)` 是 **Recommends**（不是 Depends，§3.3 修正），但 `Breaks: gsd << 49` 是硬的 ⇒ **gsd 必须升、gnome-session-bin 只是随行**；真正的重量在 sid-only 库链（gnome-desktop 51 / edataserver 3.62 / wayland 1.26 / xkbcommon 1.13 / display-info3 / drm 2.4.134）。
4. **推荐路线 C（不升版本、补丁对上游 main 投递）为主线**；B（分层升 phoc/stevia/gmobile）是「想在设备上验证 stevia 上游能力」时的中等成本选项；A（全对齐）收益/风险比最差。**「把组件包全部更新到最新」不是上游化的前提**（§6）。

## 1. 环境与方法

| 项 | 值 |
|---|---|
| 宿主 podman | `5.7.0`（rootless） |
| binfmt | `/proc/sys/fs/binfmt_misc/qemu-aarch64` 已注册 |
| 镜像 | `docker.io/library/debian:sid`（`--arch arm64`，**官方源直连成功，未用国内镜像**；sha256 `0cf609d2e951…`） |
| 代理坑 | 容器继承宿主 `http_proxy=127.0.0.1:7890` 在容器内不通；`host.containers.internal:7890` 也不通（代理只听 127.0.0.1）；**unset 后直连 deb.debian.org 200** |
| 容器 | `podman run -d --name phosh059 --platform linux/arm64 … sleep infinity`；`dpkg --print-architecture` = **arm64**、`uname -m` = aarch64、`/etc/debian_version` = forky/sid |
| 清理 | 收工 `podman rm -f phosh059` + `podman rmi debian:sid`（均已完成） |
| 所有命令 | `timeout -k` 包裹 |

## 2. sid 全新安装模拟（步骤 2a）

`apt-get update` + `apt-get install -s phosh phoc phosh-osk-stevia libgmobile0`：

- **Inst = 562 / Conf = 562**（裸 sid 容器无既有包 ⇒ 562 全部是新增，0 升级；此数只证明「依赖闭包可解」，不代表设备增量）。
- 关键版本（sid candidate，`apt-cache show` 实测）：

| 包 | sid (forky) 版本 | 设备/trixie 版本 |
|---|---|---|
| phosh | `0.59.0-1+b1` | 0.46.0-3+deb13u1 |
| phoc | `0.59.0-1` | 0.46.0-1 |
| phosh-osk-stevia | `0.59.0-1` | **trixie 无此包**（设备是 phosh-osk-stub 0.46.0-1） |
| libgmobile0 / -common | `0.7.5-1` | 0.3.1-1 |
| gnome-session-bin | `51.0-2` | 48.0-1+deb13u1 |
| gnome-settings-daemon | `51.0-2` | 48.1-1 |
| libgtk-4-1 / libadwaita-1-0 | `4.24.1+ds-1` / `1.10.0-2` | 4.18.6 / 1.7.6 |
| libwlroots-0.19 | `0.19.3-1` | —（phoc 0.59 的 Depends **不含任何 wlroots 包**，Debian 将 wlroots 静态链入 phoc） |

## 3. 「从 trixie 起的增量」模拟（步骤 2b，核心）

### 3.1 方法

容器内装出**与设备同版本的 trixie phosh 栈**（`apt-get install -t trixie phosh phoc phosh-osk-stub libgmobile0 gnome-session-bin gnome-settings-daemon`，装完后 `dpkg-query` 与设备逐一相同，仅 libc6 为容器基底的 2.43 > 设备 2.41），pinning：`/etc/apt/preferences` trixie=700 / sid=100，然后 `apt-get install -s phosh=0.59.0-1+b1 phoc=0.59.0-1 phosh-osk-stevia=0.59.0-1 libgmobile0=0.7.5-1`（只点这四件 sid 版，其余留 trixie）。

### 3.2 apt 原生解析器结果（原文摘录，exit=100）

```
 libgmobile0 : Depends: libgmobile-common (>= 0.7.5-1) but 0.3.1-1 is to be installed
 phoc : Depends: libdisplay-info3 (>= 0.3.0) but it is not going to be installed
        Depends: libdrm2 (>= 2.4.129) but 2.4.124-2 is to be installed
        Depends: libgnome-desktop-3-21 (>= 51~alpha) but it is not going to be installed
        Depends: libwayland-client0 (>= 1.24) but 1.23.1-3 is to be installed
        Depends: libwayland-server0 (>= 1.24.0) but 1.23.1-3 is to be installed
        Depends: libxkbcommon0 (>= 1.8.0) but 1.7.0-2 is to be installed
 phosh : Depends: phosh-common (>= 0.59.0-1) …
         Depends: libedataserver-1.2-28 (>= 3.25.90) …
         Depends: libgnome-desktop-3-21 (>= 51~alpha) …
         Breaks: gnome-settings-daemon (< 49) but 48.1-1 is to be installed
         Breaks: phosh-osk-stub but 0.46.0-1 is to be installed
 phosh-osk-stevia : … Breaks: phosh-osk-stub (< 0.49~) but 0.46.0-1 is to be installed
E: Unable to satisfy dependencies.
```

aptitude（装 `/sid` 显式版本后可用）能给出解，但首个解为「3 升 / 35 新 / **66 删**」（把 gsd 整个删掉来满足 Breaks），说明：**任何解都必须动 GNOME 核心件或删功能件**，不存在「只换 4 个包」的解。

### 3.3 硬约束清单（逐条 = 会触发的冲突）

| 约束（sid 0.59 实测元数据） | 设备现值 | 性质 |
|---|---|---|
| phosh `Breaks: gnome-settings-daemon (<< 49)` | gsd 48.1 | **硬**：gsd 必升（sid 51.0-2，其 Depends 可落在 trixie 库上：libglib≥2.83 设备 2.84 ✅） |
| phosh `Breaks: phosh-osk-stub`、stevia `Breaks: phosh-osk-stub (<< 0.49~)` | phosh-osk-stub 0.46.0 | **硬**：必须换 stevia（**只在 sid 存在**，trixie 无包） |
| phosh `Depends: phosh-common (>= 0.59.0-1)`、stevia `-common (>= 0.59.0-1)` | 0.46 | sid-only，随件 |
| phosh/phoc/stevia `Depends: libgnome-desktop-3-21 (>= 51~alpha)` | trixie 只有 `libgnome-desktop-3-20t64` 44.3 | **硬**：sid-only 新 soname 包 |
| phosh `Depends: libedataserver-1.2-28 (>= 3.25.90)` | 设备 `libedataserver-1.2-27t64` 3.56 | **硬**：新 soname 包（sid 3.62.1-4） |
| phoc `Depends: libdisplay-info3 / libdrm2 (>= 2.4.129) / wayland (>= 1.24) / xkbcommon (>= 1.8.0)` | 0.2.0 / 2.4.124 / 1.23.1 / 1.7.0 | **硬**：4 个库升 sid 版 |
| phosh `Recommends: gnome-session-bin`（**未版本化**）、`gsd (>= 49)` | 48.0 / 48.1 | **修正任务背景**：这俩是 Recommends 不是 Depends；gnome-session-bin 无版本下限，不构成硬升级 |
| stevia `Depends: libhunspell-1.7-0 (>= 1.7.4)`、`libuim8 (>= 1:1.8.6)` | 1.7.2 / 无 | sid-only 升级 |

**答：全对齐不可能只动 phosh 组件包** —— 必然连带 gsd 升级 + 6 个 sid-only 库包 + stevia 引入；但 **不必然**要求整系统升 sid（gsd 51 与 sid 库链的 Depends 均可落在 trixie 现有库上，glibc 见 §5）。

## 4. 拿件（步骤 3，已 `podman cp` 至 `out/phosh059-sid-debs/`，18 个 deb，共 3.4 MB）

组件件（任务要求四件 + 随件）：

| 文件 | 版本 | 字节 | sha256（前 16 位） | Depends 摘要（关键项） |
|---|---|---|---|---|
| phosh_0.59.0-1+b1_arm64.deb | 0.59.0-1+b1 | 638 084 | `eae32c4871b05331` | phosh-common>=0.59, phoc>=0.45, libc6>=2.39, gnome-desktop-3-21>=51~alpha, libedataserver-1.2-28, glib>=2.83, gnome-shell-common；**Recommends**: gnome-session-bin, gsd>=49, stevia；**Breaks**: gsd<<49, phosh-osk-stub, xdg-desktop-portal-phosh<<0.55 |
| phoc_0.59.0-1_arm64.deb | 0.59.0-1 | 648 704 | `b60d9d8acca2572d` | libc6>=2.38, display-info3>=0.3, drm2>=2.4.129, gnome-desktop-3-21>=51~alpha, gmobile0>=0.6.0~beta1, wayland>=1.24, xkbcommon>=1.8, mutter-common；Breaks: phosh<<0.34 |
| phosh-osk-stevia_0.59.0-1_arm64.deb | 0.59.0-1 | 146 164 | `34c65175b191c138` | stevia-common>=0.59, libc6>=2.34, gnome-desktop-3-21>=51~alpha, gtk3>=3.22.6, hunspell>=1.7.4, uim8, govarnam1, presage；Breaks: phoc<<0.55~, phosh-osk-stub<<0.49~ |
| libgmobile0_0.7.5-1_arm64.deb | 0.7.5-1 | 21 376 | `e7f33a8bab1b7d9f` | libgmobile-common>=0.7.5-1, libc6>=2.38, glib>=2.80 |
| libgmobile-common_0.7.5-1_all.deb | 0.7.5-1 | 9 496 | `63c0ea21e7d3b5c5` | （all，无 Depends） |
| phosh-common_0.59.0-1_all.deb | 0.59.0-1 | 168 496 | `82f122d51682bfc5` | （all） |
| phosh-osk-stevia-common_0.59.0-1_all.deb | 0.59.0-1 | 18 916 | `03a9d942f767a3c7` | （all） |

GNOME 核心件（路线 A 证据）与 sid 库链（路线 A/B 证据）也一并取回（同目录）：gnome-session-bin/common `51.0-2`、gnome-settings-daemon/common `51.0-2`、libgnome-desktop-3-21 `51.0-1`、libwayland-client/server0 `1.26.0-1`、libxkbcommon0 `1.13.1-1`、libdisplay-info3 `0.3.0-1+b1`、libdrm2 `2.4.134-3`、libedataserver-1.2-28 `3.62.1-4`。全部 sha256 用 `sha256sum out/phosh059-sid-debs/*.deb` 复现。

## 5. 可装性判定（步骤 4，静态，不装设备）

### 5.1 依赖冲突结论

见 §3.3 表。补充：**wlroots 不构成约束**（phoc 0.59 Depends 无 wlroots 条目，静态链入）；`phosh Breaks: xdg-desktop-portal-phosh (<< 0.55.0)`，设备 0.46.0-2 ⇒ 路线 A 还要连带升 xdg-desktop-portal-phosh（sid 才有 ≥0.55），这是清单外的一件，实测补上。

### 5.2 GLIBC（二进制实测：`dpkg-deb -x` + `objdump -T` 取 max GLIBC_*）

| 二进制/库 | max GLIBC | 设备 2.41 |
|---|---|---|
| phosh（主程序） | **2.39** | ✅ |
| phoc / phoc-outputs-states | 2.38 | ✅ |
| phosh-searchd / calendar-server、stevia | 2.34 | ✅ |
| gsd-* （17 个二进制） | 2.34–2.38 | ✅ |
| gnome-session* （6 个二进制） | 2.34–2.38 | ✅ |
| sid 库链（gnome-desktop-3-21 51 / wayland 1.26 / xkbcommon 1.13 / display-info3 / drm 2.4.134 / edataserver 3.62） | 2.27–2.38 | ✅ |

**结论：glibc 层全绿，不阻塞任何路线**（容器基线 libc6 2.43 高于设备 2.41，但要求的符号上限 ≤2.39）。

## 6. 三路线对照（步骤 5）

| | A 全对齐 | B 分层（phoc/stevia/gmobile 升，phosh 留 0.46） | C 补丁按上游 main 投递 |
|---|---|---|---|
| **判据（本 lane 实测）** | 需 gsd→51（Breaks 硬）+ stevia 引入 + 6 库链 + xdg-desktop-portal-phosh≥0.55 + phosh-common/stevia-common；aptitude 解含 66 删 | 元数据可行：stevia 0.59 不 Breaks phosh（只 Breaks phoc<<0.55 与 osk-stub），phoc 0.59 只 Breaks phosh<<0.34；但 **同样要 6 库链 + gnome-desktop-3-21**（phoc/stevia 都 Depends 它） | 不动设备任何包；投递基线 = 上游 main（`upstream-patch-rebase-matrix-20261129.md` §6.1：回移基是 0.55.1，不是 0.46） |
| **预计工时** | apt 层 1–2 h；回归（触屏/OSK/手势/震动/托盘/portal）1–2 天 | apt 层 1 h + 6 库链 pin 调整；回归半天–1 天（OSK D-Bus `sm.puri.OSK0` 与 phosh 0.46 的兼容需上机验证，podman 判不了） | 补丁改写成本见 matrix §5.3（B 类 8 件，P2 实测=0）；无设备回归 |
| **风险** | 最高：GNOME 51 核心链与 trixie 48 其余组件混跑；gsd 51 与 mutter/gnome-shell 48 的 schema 冲突未验证 | 中：sid 库链进 trixie 用户态；phosh 0.46×stevia 0.59 运行时接口未验证 | 最低：设备零变动；唯一成本是补丁 rebase |
| **收益** | 完整 0.59 UX；本机 = 上游环境，调试零迁移 | stevia 上游能力（completer 框架等）+ phoc 补丁基线直接对 0.59 | 上游化主目标直接推进（§7 M 系列） |
| **回滚** | `apt` pin 恢复后 `apt-get install phosh=0.46.0-3+deb13u1 phoc=0.46.0-1 …`（先备份 `/var/lib/dpkg/status` + deb 缓存；Breaks 链需一次性同事务回退） | 同左，范围小（只回退 4 件 + 库链可留） | 无需回滚（设备未动） |

**推荐：C 为主线；B 为「要在设备上真跑 stevia 验证 rime/completer 路线」时的选项；A 不推荐**（收益 = UX 升级，与上游化目标无关；成本 = GNOME 核心链升级工程）。

**「是否需要把组件包全部更新到最新」——不需要。** 上游化验收的是「对 main 的 patch 质量」（`TASKS/README.md` §7），本 lane 三个实测支撑：① 上游不看你本机跑什么版本（matrix §6.1）；② glibc 2.41 对 0.59 全链不构成门槛（§5.2），版本落后没有「运行时红线」；③ 全对齐的真实代价 = GNOME 核心链进 sid（§3.3），属于发行版跟进工程，不应绑在补丁投递路径上。

## 7. 残差与诚实边界

1. **容器模拟 ≠ 设备**：trixie 基线只装了 phosh 栈（非整机桌面），aptitude 的「66 删」解在真实整机上的形状会不同；方向性结论（硬 Breaks、sid-only 库链）不受影响。
2. **apt 原生解析器在混合 pin 下报 unmet 退出**，未拿到「精确升 X 包」的闭包清单；用 aptitude 首解 + Depends 逐条对比替代。
3. **B 路线的 phosh 0.46 × stevia 0.59 运行时兼容**（OSK D-Bus 接口、session autostart 名字）只做了元数据级验证，需上机或至少 phosh 源码级核对后才能定。
4. gsd 51 的 `libc6 (>= 2.38)` 与二进制实测一致，但其 `Recommends` 链（pipewire-audio 等）在 trixie 上的满足度未逐一验。
5. 宿主/容器代理：容器内 unset 代理直连成功，未测国内镜像（任务备选未启用）。

## 8. 复现命令总表

```sh
podman pull --arch arm64 docker.io/library/debian:sid
podman run -d --name phosh059 --platform linux/arm64 docker.io/library/debian:sid sleep infinity
podman exec phosh059 dpkg --print-architecture        # arm64
# 容器内：unset *_proxy → apt-get update → apt-get install -s phosh phoc phosh-osk-stevia libgmobile0
# pinning: /etc/apt/preferences trixie=700 sid=100 → 装 trixie phosh 栈 → apt-get install -s phosh=0.59.0-1+b1 phoc=0.59.0-1 phosh-osk-stevia=0.59.0-1 libgmobile0=0.7.5-1
podman cp phosh059:/tmp/debs/. out/phosh059-sid-debs/
for f in out/phosh059-sid-debs/*.deb; do dpkg-deb -x $f /tmp/x && find /tmp/x -type f -exec sh -c 'file $1|grep -q ELF && objdump -T $1|grep -o "GLIBC_[0-9.]*"' _ {} \; | sort -Vu | tail -1; done
podman rm -f phosh059 && podman rmi docker.io/library/debian:sid
```
