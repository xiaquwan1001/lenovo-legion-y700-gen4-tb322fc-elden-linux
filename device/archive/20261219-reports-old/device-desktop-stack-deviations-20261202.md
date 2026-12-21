# 本机平板桌面栈 vs 发行版包管理 — 逐项对账（2026-12-02，全程只读）

> 设备：`root@192.168.7.1`（TB322FC / elden，Debian **13.8** trixie，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，
> 会话用户 `xuqianhui1001` uid 1001，`XDG_RUNTIME_DIR=/run/user/1001`，`XDG_CURRENT_DESKTOP=Phosh:GNOME`）。
> 性质：**纯只读取证**。本轮未 `systemctl start/stop/restart`、未 `pkill`、未写 `/etc` `/usr` `/home`；所有远端命令套 `timeout -k`。
> 结论只陈述事实，**不含迁移建议**（迁移方案由父代理另写）。

## 0. 一句话

**设备桌面栈 = 「2 个发行版包（phoc 0.46 / phosh-osk-stub 0.46，都被替换成自编件）+ 2 个自编 .deb（phosh 0.59.0-elden1、pms 0.55.0-elden1，前者又被文件级重编件覆盖）+ 3 处 divert（phoc / libgmobile / phosh-osk-stub）+ 1 套 `/usr/local` overlay（stevia 0.59 + phoc 0.59 私有 bundle + 33 件 `/usr/local/bin` + 65 件 `sbin` + 6 件 `libexec`）」。**

在跑版本一眼表（每条后面 §1 给命令）：

| 组件 | dpkg 包版本 | 在跑版本 | 在跑文件 | 来源 |
|---|---|---|---|---|
| phoc（合成器） | `phoc 0.46.0-1`（hold） | **0.59.0** | `/usr/local/lib/phoc-ime-20261129/phoc`（经 `/usr/bin/phoc` wrapper） | 自编交叉编件（5+3 枚补丁） |
| phosh（shell） | `phosh 0.59.0-elden1`（hold） | **0.59.0** | `/usr/libexec/phosh` | 自编 deb + **文件级覆盖**（5 枚补丁重编件） |
| OSK | `phosh-osk-stub 0.46.0-1`（hold，二进制已被顶掉） | **Stevia 0.59.0** | `/usr/local/bin/phosh-osk-stevia` | 自编交叉编件（stevia 0.59 补丁集） |
| phosh-mobile-settings | `0.55.0-elden1`（无 hold） | 0.55.0 | `/usr/bin/phosh-mobile-settings` | 自编 deb（**未被覆盖**，dpkg -V 干净） |
| phosh-tour | `0.46.0-1` | 0.46.0 | `/usr/bin/phosh-tour` | 发行版包，未改 |
| libgmobile | `libgmobile0 0.3.1-1`（hold） | **0.7.5** | `/usr/lib/aarch64-linux-gnu/libgmobile.so.0` | 自编件 + divert |
| wlroots | `libwlroots-0.18 0.18.2-3` | **不使用**（phoc 0.59 静态嵌 wlroots 0.20.2；只有包内 phoc 0.46 需要它：`ldd /usr/bin/phoc.dpkg-dist \| grep wlroots` → `libwlroots-0.18.so => /lib/aarch64-linux-gnu/libwlroots-0.18.so`） | — | 包在盘但无在跑进程 NEEDED |
| squeekboard | 未装（候选 `1.43.1-1`） | 不使用 | — | — |

---

## 1. 组件 × 包版本 × 在跑版本 × 来源 × 是否 `/usr/local` 压盖

### 1.1 包侧版本（`apt-cache policy` / `dpkg-query -W`）

```console
# ssh root@192.168.7.1 'dpkg-query -W -f="${Package} ${Version} ${Status}\n" <pkgs>'
gnome-settings-daemon 49.1-0elden1 install ok installed
gsettings-desktop-schemas 51.0-2 install ok installed
libgmobile0 0.3.1-1 hold ok installed
phoc 0.46.0-1 hold ok installed
phosh 0.59.0-elden1 hold ok installed
phosh-common 0.59.0-elden1 hold ok installed
phosh-mobile-settings 0.55.0-elden1 install ok installed
phosh-osk-stub 0.46.0-1 hold ok installed
phosh-tour 0.46.0-1 install ok installed
xdg-desktop-portal-phosh 0.59.0-0elden1 install ok installed
```

```console
# apt-cache policy phosh phoc phosh-osk-stub phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 squeekboard libwlroots-0.18
phosh:            已安装 0.59.0-elden1 / 候选 0.59.0-elden1（archive 另有 0.46.0-3+deb13u1）
phoc:             已安装 0.46.0-1 / 候选 0.46.0-1（trixie 一手）
phosh-osk-stub:   已安装 0.46.0-1 / 候选 0.46.0-1（trixie 一手）
phosh-mobile-settings: 已安装 0.55.0-elden1 / 候选 0.55.0-elden1（archive 另有 0.46.0-1）
phosh-tour:       已安装 0.46.0-1 / 候选 0.46.0-1
libgmobile0:      已安装 0.3.1-1 / 候选 0.3.1-1
squeekboard:      已安装（无）/ 候选 1.43.1-1
libwlroots-0.18:  已安装 0.18.2-3 / 候选 0.18.2-3
phosh-osk-stevia: （archive 无此包名 —— 输出为空）
```

`apt-mark showhold`：`libegl-mesa0 libgl1-mesa-dri libgmobile0 mesa-libgallium mesa-vulkan-drivers phoc phosh phosh-common phosh-osk-stub`（9 件）。

### 1.2 在跑版本与来源（每条都可指回命令）

| 组件 | 在跑版本（命令 + 原始输出） | 在跑文件 / sha256 | 来源（仓内路径） |
|---|---|---|---|
| phoc | `env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 /usr/local/lib/phoc-ime-20261129/phoc --version` → `Phoc 0.59.0 - Phone compositor`（**直接跑裸二进制会 `symbol lookup error: undefined symbol: wl_resource_post_error_vargs`，必须带私有 bundle**） | `/usr/local/lib/phoc-ime-20261129/phoc` 8,906,384 B `7acff84d046b…`（`SHA256SUMS` 7/7 在位） | `build/sync-phoc-20261129` HEAD `5cc9041` = v0.59.0(`caebbe4`) + `50968fa`（4 枚：edge-swipe / gesture U3U4=!828 / honor-any-mode / osk-versiongate）+ 3 枚 popup 补丁（`a097410`/`1cd6c73`/`5cc9041`） |
| phoc 包原件 | `/usr/bin/phoc.dpkg-dist --version` → `Phoc 0.46.0 - Phone compositor` | `/usr/bin/phoc.dpkg-dist` 527,408 B `e3ffcfcd…`（2025-03-31） | dpkg `phoc 0.46.0-1`（divert 目标） |
| phoc 启动壳 | `cat /usr/bin/phoc` → 497 B sh wrapper：`exec env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 WLR_XWAYLAND=/usr/bin/Xwayland …/phoc "$@"` | `/usr/bin/phoc` 497 B `93e9692e…` | `scripts/phoc-059-deploy.sh`（divert 腾位后落 wrapper） |
| phosh | `/usr/libexec/phosh --version` → `Phosh 0.59.0 - A Wayland shell for mobile devices` | `/usr/libexec/phosh` 10,702,000 B `82c63535a810…`；`/usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0` 10,887,656 B `c1f194b13618…` | 自编 deb `out/phosh059-stage/phosh_0.59.0_arm64.deb`（`0.59.0-elden1`）**再被 5 补丁重编件文件级覆盖**：`patches-userland/phosh-reclaim-20261128/000{1,2}` + `patches-userland/0002-phosh-report-supported-scale.patch` + `patches-userland/phosh-appmenu-20261130/000{1,2}`（`archive/20261219-reports-old/phosh-appmenu-20261130.md` §8.1 给出同一 sha） |
| OSK | `/usr/local/bin/phosh-osk-stevia --version` → `phosh-osk-stevia-Message: …: Stevia 0.59.0` | `/usr/local/bin/phosh-osk-stevia` 2,274,024 B `26d864f7fcee…`（2026-12-02 16:27） | `patches-userland/stevia-059-20261129/`（layout 0002/0003/0004/0006/0007 + rime 0005/0006/0007 + po/0005 + 编环境 0000），payload = `meson install --destdir` 的 `/usr/local` overlay |
| OSK 包原件（备胎） | `/usr/bin/phosh-osk-stub --version` → `phosh-osk-stub-Message: …: OSK stub 0.46.0` | `/usr/bin/phosh-osk-stub` 2,062,648 B `52dcd4c3ce16…`（`strings \| grep -c ELDEN_OSK_HAPTIC` = **3** ⇒ 自编 0.46 带 elden 震动补丁件，**不是** dpkg 原件）；旁边 `phosh-osk-stub.bak-20261129` 2,059,520 B（11-28） | `patches-userland/zh-ime-rime-20261123/` 路线（0.46 时代件）+ 旧 `patches-userland/zh-ime/` |
| pms | `/usr/bin/phosh-mobile-settings --version` → `Phosh Mobile Settings 0.55.0` | `/usr/bin/phosh-mobile-settings` 789,800 B `1bf2f0a3bd35…`（与 `out/pms-0.55.0-elden1/phosh-mobile-settings_0.55.0-elden1_arm64.deb` 内件**逐字相同**） | `packaging`（deb）+ `patches-userland/pms-apps-panel-20261201/0001` + `out/pms-0.55.0-elden1/phosh-mobile-settings-0.55.0-phosh059-schema-ids.patch` |
| phosh-tour | `/usr/bin/phosh-tour --version` → `phosh-tour 0.46.0 - A graphical tour introducing your device` | `/usr/bin/phosh-tour` 198,872 B（2025-03-31） | dpkg `phosh-tour 0.46.0-1`，`dpkg -V` 干净 |
| libgmobile | `sha256sum /usr/lib/aarch64-linux-gnu/libgmobile.so.0` → `1e425ddd88c1…` 85,392 B | 同上（`ldd /usr/libexec/phosh` 解析到 `/lib/aarch64-linux-gnu/libgmobile.so.0` = 同件） | `build/sync-gmobile-20261129`（0.7.5）+ `patches-userland/gmobile-elden-20261128/lenovo,elden.json`（`archive/20261219-reports-old/gmobile-075-elden-deploy-20261129.md`） |
| wlroots | `ldd /usr/local/lib/phoc-ime-20261129/phoc \| grep wlroots` → （无输出） | — | 包 `libwlroots-0.18` 仅在其他消费者存在时有用；本栈未用 |

### 1.3 「谁压住了发行版路径」汇总（4 类）

| # | 机制 | 被压的路径 | 现在生效的件 | 包原件在哪 |
|---|---|---|---|---|
| 1 | 本地 divert + wrapper | `/usr/bin/phoc` | 497 B wrapper（`93e9692e…`） | `/usr/bin/phoc.dpkg-dist`（`phoc 0.46.0-1`） |
| 2 | 本地 divert（无 wrapper） | `/usr/lib/aarch64-linux-gnu/libgmobile.so.0` | 自编 0.7.5（`1e425ddd…`） | `…/libgmobile.so.0.dpkg-dist`（`libgmobile0 0.3.1-1`，`293fea73…`） |
| 3 | 本地 divert，**目标缺失** | `/usr/bin/phosh-osk-stub` | 自编 0.46+震动件（`52dcd4c3…`，含 `ELDEN_OSK_HAPTIC`） | `dpkg -V phosh-osk-stub` → `missing /usr/bin/phosh-osk-stub.dpkg-dist`（**包原件已不在盘**；旁证备份 `phosh-osk-stub.bak-20261129`） |
| 4 | 无 divert 的文件级替换（包仍在、`dpkg -V` 报 modified） | `/usr/libexec/phosh`、`/usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0` | 5 补丁重编件 | 无自动备份路径；`dpkg -V phosh` → `??5?????? /usr/libexec/phosh`、`??5?????? …/libphosh-0.45.so.0`；重装 deb 才能回退。回滚件按报告在设备 `/root/phosh-backup-20261130/` |
| 5 | `/usr/local` overlay（XDG/`ld.so.conf` 优先） | 见 §2 | stevia 0.59 + phoc 私有 bundle + elden 工具 | 未压任何 dpkg 路径，**除了** `/usr/local/lib/libasan.so.8`（与 `libasan8` 同名）与 `/usr/local/share/applications/sm.puri.OSK0.desktop`（与 alternatives 管理的 `/usr/share` 件同名） |
| 6 | alternatives DB 与磁盘不一致 | `/usr/share/applications/sm.puri.OSK0.desktop` | **普通文件**（root，456 B，11-29 15:36），`Exec=/usr/local/bin/phosh-osk-stevia --allow-replacement` | alternatives `Link:` 就登记在此路径、`Value=/usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop` —— **但 Link 现在不是符号链接**（见 §3） |

`dpkg -V` 全栈读数（原始）：

```console
??5??????   /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0
??5??????   /usr/libexec/phosh
                                            ← dpkg -V phoc / phosh-mobile-settings / xdg-desktop-portal-phosh / phosh-common / phosh-tour / gsettings-desktop-schemas / gnome-settings-daemon 全空
missing     /usr/bin/phosh-osk-stub.dpkg-dist
??5??????   /usr/share/glib-2.0/schemas/sm.puri.phosh.osk.gschema.xml   ← phosh-osk-stub 包内 schema 被改
```

---

## 2. `/usr/local` 覆盖面全表

`find /usr/local -maxdepth 3 -type f | wc -l` = **122**；全深度实际 **153 件**（`bin` 33 / `sbin` 65 / `lib` 16 / `libexec` 6 / `share` 33；`include` `src` `etc` `games` 均空）。
覆盖面 = **桌面栈 3 组（phoc bundle / stevia overlay / elden 键盘工具）+ 设备运维脚本 65 件 + 若干 `.bak-*` 历史件**。

### 2.1 `/usr/local/bin`（33 件）

| 路径 | 字节 | mtime | 归属组件 | 与 dpkg 同名冲突 |
|---|---|---|---|---|
| `/usr/local/bin/phosh-osk-stevia` | 2,274,024 | 2026-12-02 16:27 | stevia 0.59 自编主件 | 无（archive 内无此包名，`/usr/bin/phosh-osk-stevia` 不存在） |
| `/usr/local/bin/elden-pinyin-completer` | 13,760 | 2026-12-02 17:15 | elden 用户态工具（OSK 中文 pipe completer，`gsettings mobi.phosh.osk.Completers.Pipe command` 指向它，实测 `'pipe'` / `'/usr/local/bin/elden-pinyin-completer'`） | — |
| `/usr/local/bin/elden-kbd-settings` | 33,543 | 2026-11-30 09:51 | elden 键盘设置 GUI（`packaging/elden-userland/extra/`） | — |
| `/usr/local/bin/elden-keyboard-settings` | 12,333 | 2026-11-30 20:47 | 同上（旧名并存，另见 `packaging/keyboard-settings/`） | — |
| `/usr/local/bin/elden-osk-flow-target` | 17,966 | 2026-12-01 12:04 | OSK 行为实验目标（`scripts/osk-flows.sh` 配套） | — |
| `/usr/local/bin/elden-app-uninstall` | 11,946 | 2026-11-30 06:10 | phosh 应用网格「卸载」helper（appmenu 补丁 0002 调用；`strings /usr/libexec/phosh` 命中 `elden-app-uninstall` **2** 处） | — |
| `/usr/local/bin/elden-voice-input` / `elden-vosk-bridge` | 11,389 / 39,756 | 2026-11-30 11:00 / 11:59 | 语音输入（vosk）+ 会话内 bridge 进程（ps: `python3 /usr/local/bin/elden-vosk-bridge`，ppid 1374） | — |
| `/usr/local/bin/elden-ime-focusd` | 73,456 | 2026-11-19 15:13 | 旧 IM 焦点守护（`patches-userland/zh-ime/elden-ime-focusd.c`，当前未在 ps 中） | — |
| `/usr/local/bin/elden-wake` | 4,170 | 2026-11-26 19:01 | 唤醒注入工具 | — |
| `/usr/local/bin/elden-swipe-back`<br>`/usr/local/bin/elden-swipe-back-left`<br>`/usr/local/bin/elden-swipe-back-right` | 1,885 / 327 / 328 | 2026-11-25 13:24–13:28 | 返回手势脚本（posix sh） | — |
| `/usr/local/bin/lisgd-edge-swipe` | 26,394 | 2026-11-30 08:24 | 边缘手势守护（ps: 由 system unit 起） | — |
| `/usr/local/bin/lisgd-edge-swipe.bak-20261128` | 3,657 | 2026-11-25 13:28 | 备份 | — |
| `/usr/local/bin/osk-keysound` | 1,595 | 2026-11-25 14:50 | 按键音 | — |
| `/usr/local/bin/ffrumble` | 597,920 | 2026-11-20 23:23 | 振动守护（`packaging/elden-userland/sources/ffrumble/`） | — |
| `/usr/local/bin/uinput-touch` | 777,120 | 2026-11-30 20:33 | 触摸注入（`tools/uinput-touch.c`） | — |
| `/usr/local/bin/uinput-touch.bak-20261128` | 709,920 | 2026-11-25 12:51 | 备份 | — |
| `/usr/local/bin/uinput-back` | 597,920 | 2026-11-25 12:51 | 按键注入（`tools/uinput-back.c`） | — |
| `/usr/local/bin/uinput-mpv` | 1,151 | 2026-12-01 17:18 | 脚本 | — |
| `/usr/local/bin/hexagonrpcd-asan`<br>`/usr/local/bin/hexagonrpcd-overlay`<br>`/usr/local/bin/hexagonrpcd-patched`<br>`/usr/local/bin/hexagonrpcd-patched.bak`<br>`/usr/local/bin/hexagonrpcd-patched.bak-20261127`<br>`/usr/local/bin/hexagonrpcd-v` | 314,032 / 69,096 / 239,704 / 69,000 / 69,096 / 68,912 | 2026-11-27 06:43–11:07 | 传感器 RPC 守护变体（六亲件） | `/usr/bin/hexagonrpcd` 属包 `hexagonrpcd`，名字不同不遮蔽 |
| `/usr/local/bin/moonlight-vplus` | 323 | 2026-11-27 13:57 | moonlight 包装 | — |
| `/usr/local/bin/apk-install-gui` | 7,678 | 2026-11-29 07:34 | APK 安装 GUI | — |
| `/usr/local/bin/as-client.bak-202611242229` | 160,224 | 2026-11-20 23:05 | audio-share-client 旧备份 | `/usr/bin/as-client` 属 `audio-share-client`；本件是 `.bak`，不遮蔽 |
| `/usr/local/bin/scale.sh` | 859 | 2026-11-27 14:03 | 显示屏比例工具（`scripts/scale.sh`） | — |
| `/usr/local/bin/slot-attr.py` | 21,829 | 2026-11-27 14:03 | boot-slot 属性工具（`scripts/slot-attr.py`） | — |
| `/usr/local/bin/__pycache__/elden-keyboard-settings.cpython-313.pyc` | 19,024 | 2026-11-30 19:27 | Python 字节码残留 | — |

> 件数核对：本表逐件展开后 = **33 件**（`measured`：`find /usr/local/bin -type f | wc -l` = 33），与全量清单逐项对齐；`sbin` 里的 `elden-keyboard-apply`（2,746 B，2026-11-30 20:47，键盘配置落地脚本）见 §2.4。

### 2.2 `/usr/local/lib`（16 件）与 `/usr/local/libexec`（6 件）

| 路径 | 字节 | mtime | 归属 | 冲突 |
|---|---|---|---|---|
| `/usr/local/lib/phoc-ime-20261129/phoc` | 8,906,384 | 2026-11-29 20:17 | **在跑 phoc 0.59 主件** | — |
| `/usr/local/lib/phoc-ime-20261129/libdrm.so.2`<br>`/usr/local/lib/phoc-ime-20261129/libwayland-client.so.0`<br>`/usr/local/lib/phoc-ime-20261129/libwayland-cursor.so.0`<br>`/usr/local/lib/phoc-ime-20261129/libwayland-egl.so.1`<br>`/usr/local/lib/phoc-ime-20261129/libwayland-server.so.0`<br>`/usr/local/lib/phoc-ime-20261129/libxkbcommon.so.0` | 134,120 / 134,760 / 80,816 / 67,584 / 134,984 / 396,272 | 2026-11-29 20:17 | phoc 私有运行库（`ldd` 实测全部命中本目录） | 名同 `/usr/lib/aarch64-linux-gnu/*`，但**不在** `ld.so.conf` 路径内（私有 `LD_LIBRARY_PATH`），不污染全局 |
| `…/SHA256SUMS` | 586 | 2026-11-29 20:17 | 7/7 校验清单 | — |
| `/usr/local/lib/phoc059/phoc` | 1,775,896 | 2026-11-29 15:34 | **上一版 phoc bundle（已不在役）**；`ps` 无进程用、`/proc/*/exe` 无指向、`grep -rl phoc059 /etc /usr/local /usr/lib/systemd` 空 | — |
| `/usr/local/lib/phoc059/libdrm.so.2`<br>`/usr/local/lib/phoc059/libwayland-client.so.0`<br>`/usr/local/lib/phoc059/libwayland-cursor.so.0`<br>`/usr/local/lib/phoc059/libwayland-egl.so.1`<br>`/usr/local/lib/phoc059/libwayland-server.so.0`<br>`/usr/local/lib/phoc059/libxkbcommon.so.0` | 134,120 / 134,760 / 80,816 / 67,584 / 134,984 / 330,464 | 2026-11-29 15:34 | 同上（陈旧 bundle） | — |
| `/usr/local/lib/libasan.so.8` | 2,961,736 | 2026-11-27 07:04 | ASan 运行库（`hexagonrpcd-asan` 用） | ⚠ **`/etc/ld.so.conf.d/libc.conf:2 = /usr/local/lib` ⇒ ldconfig 缓存里有两条 `libasan.so.8`**：`ldconfig -p` 先列 `/lib/aarch64-linux-gnu/libasan.so.8`（`libasan8`，10,641,656 B）再列 `/usr/local/lib/libasan.so.8`；按缓存顺序首个生效 ⇒ 实际应为 dpkg 件（未做加载实测） |
| `/usr/local/libexec/elden/{greetd.pre,greetd.stop,elden-hapticd.pre,iio-sensor-proxy.pre,net-selfheal.pre,wifi-scan-refresh.pre}` | 1,831 / 1,254 / 1,111 / 1,269 / 1,206 / 658 | 2026-11-25 13:16 | 各 init.d 服务的 pre/stop 钩子（`/etc/init.d/*` 调用） | — |

### 2.3 `/usr/local/share`（33 件）

| 路径 | 字节 | mtime | 归属 | 冲突 |
|---|---|---|---|---|
| `/usr/local/share/applications/sm.puri.OSK0.desktop` | 2,105 | 2026-11-29 14:29 | stevia overlay 的 OSK 组件 desktop（比 `/usr` 版本多一行 `X-GNOME-HiddenUnderSystemd=true`） | ⚠ 同名 `/usr/share/applications/sm.puri.OSK0.desktop`（非 dpkg 所有，alternatives Link，见 §3）；`XDG_DATA_DIRS` 未设 ⇒ glib 默认 `/usr/local/share:/usr/share`，**`/usr/local` 先命中** |
| `/usr/local/share/applications/elden-kbd-settings.desktop` | 447 | 2026-11-30 09:51 | 键盘设置 GUI 入口（`Exec=elden-kbd-settings`） | — |
| `/usr/local/share/applications/mimeinfo.cache` | 13 | 2026-12-02 17:56 | 空 MIME 缓存（内容只有 `[MIME Cache]`） | — |
| `/usr/local/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml` | 1,654 | 2026-11-29 15:34 | phoc 0.59 的 schema（phoc bundle 带；不装则 greetd 下秒退 —— t66 §1 步 6） | — |
| `/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml`<br>`/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.enums.xml` | 5,173 / 973 | 2026-11-29 12:21 / 14:29 | stevia 0.59 schema | —；注意 `/usr/share/glib-2.0/schemas/sm.puri.phosh.osk.gschema.xml` 仍在盘（`phosh-osk-stub` 包内件，被改过，`dpkg -V` 报 `??5??????`） |
| `/usr/local/share/glib-2.0/schemas/gschemas.compiled` | 2,765 | 2026-12-02 16:27 | 编译产物（`strings` 命中 `mobi.phosh.phoc` ×2、`mobi.phosh.osk` ×11） | — |
| `/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml` | 13,136 | 2026-11-29 14:29 | stevia overlay | — |
| `/usr/local/share/phosh-osk-stevia/layouts.json` / `completers/hunspell.completer` | 6,660 / 5,240 | 2026-11-29 14:29 | stevia 布局与补全器 | 无 `/usr/share/phosh-osk-stevia`（该目录不存在） |
| `/usr/local/share/locale/<23 语言>/LC_MESSAGES/phosh-osk-stevia.mo` | 904–2,016 | 2026-11-29 14:29 | stevia overlay 翻译（`ar bg cs de eu fa fi he hu ja ka kk nn pl pt_BR ro ru sl sr sv tr uk zh_CN`） | — |
| （空目录）`/usr/local/share/{ca-certificates,elden,fonts,man,sgml,xml}` | 0 件 | — | 空壳 | — |

### 2.4 `/usr/local/sbin`（62 件 + `audio-ucm/` 3 件 = 65 件；全部非 dpkg、全部无同名冲突）

按功能分组（`find /usr/local/sbin -type f -printf '%s %TY-%Tm-%Td %p'` 全量已取，逐件归组如下）：

| 组 | 件 |
|---|---|
| **会话启动链** | `elden-session-user`（3704 B，greetd `initial_session`/`default_session` 双入口，`cat /etc/greetd/config.toml` 实证）、`elden-session-root`（552）、`start-desktop.sh`（5381）、`greetd-initial-session.sh`（3399）、`setup-session-greetd.sh`（2983） |
| **电源/充电** | `charge-ctl.sh` `charge-icl-fix.sh` `charge-watch.sh` `fix-logind-poweroff.sh` `elden-backlight-floor.sh` `dpms-watch.sh` `sleep-bisect.sh` `sleep-cumulative.sh` `suspend-resource-sample.sh` `blankspy.sh` |
| **网络/无线/蓝牙** | `net-up.sh` `net-up-nm.sh` `net-up-manual.sh` `net-selfheal.sh` `ath12k-load.sh` `ath12k-retry.sh` `bt-up.sh` `99-unmanaged.conf`（NetworkManager keyfile，usb0/lo unmanaged） `patch-init-ath12k.sh` `patch-init-bt.sh` `patch-init-charge.sh` `patch-init-dbus.sh` `patch-init-net.sh` `patch-init-time.sh` `usb0-host-route.sh` `usb-gadget` `time-sync.sh` |
| **相机/传感器** | `cam-mode.sh` `camera-modules-load.sh` `elden-sensorproxy-sync.sh` `elden-sensorspd-start` `payload-modules-load.sh` |
| **启动/崩溃取证** | `elden-bootlog.sh` `elden-powerlog-mark.sh` `elden-powerlog.initd` `pstore-catch.sh` `q28-boot-watchdog.sh` `q28-watchdog.sh` `qbootctl-mark.sh` `ab-mark-successful` `kmsgspy.sh` `elden-to-bootloader` `reboot2`（810，现行）+ `reboot2.retired-20261127`（709,368，旧 ELF 备份） |
| **GPU/Waydroid** | `gpu-devfreq-tune.sh` `waydroid-session.sh` `waydroid-ui.sh` `wd-ctl.sh` `wd-restart.sh` `openrc-enable.sh` |
| **音频** | `audio-alsa-init.sh` `audio-ucm/{HiFi.conf,Lenovo-Y700-Gen4.conf,install.sh}` |
| **其他** | `wifi-scan-refresh.sh` `scale.sh` `slot-attr.py` `elden-keyboard-apply` |

> 说明：`/usr/local/sbin` 全部是设备运维/取证脚本，与桌面栈**无版本耦合**（除会话启动链 4 件与 `elden-keyboard-apply`）。

---

## 3. 启动路径与 alternatives 实态

### 3.1 实际启动链（`ps` + `cgroup` + 配置文件实证）

```console
# ps -eo pid,ppid,user,comm,args | grep -E "phoc|phosh|stevia"
26499  26490 root     phoc  /usr/local/lib/phoc-ime-20261129/phoc -v          ← 早先/另一会话残留（同 bundle）
26505  26499 root     phoc  /usr/local/lib/phoc-ime-20261129/phoc -v          ← 26499 的子进程
56187  56175 xuqianh+ phoc  /usr/local/lib/phoc-ime-20261129/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh
56212  56187 xuqianh+ gnome-session-b  /usr/libexec/gnome-session-binary --session=phosh
56273  56212 xuqianh+ phosh  /usr/libexec/phosh
60935  56212 xuqianh+ phosh-osk-stevi  /usr/local/bin/phosh-osk-stevia --allow-replacement
```

OSK 进程父子链（题面要求的三条读数）：

```console
# ps -o pid,ppid,comm -p 60935
   PID    PPID COMMAND
  60935   56212 phosh-osk-stevi
# ps -o pid,ppid,comm -p 56212
   PID    PPID COMMAND
  56212   56187 gnome-session-b
# ps -o pid,ppid,comm -p 56187
   PID    PPID COMMAND
  56187   56175 phoc
```

⇒ **OSK 的父进程 = `gnome-session-binary`（pid 56212），不是 systemd**。旁证：

```console
# cat /proc/60935/cgroup
0::/user.slice/user-1001.slice/session-333.scope      ← phoc/phosh 同 cgroup，无 systemd user unit 名
# systemctl --user is-active mobi.phosh.OSK.service mobi.phosh.OSK.target mobi.phosh.Shell.service
inactive / inactive / inactive                        ← 三个 unit 全未激活
```

链首（greetd）：

```console
# cat /etc/greetd/config.toml
[initial_session] command = "/usr/local/sbin/elden-session-user"  user = "xuqianhui1001"
[default_session] command = "/usr/local/sbin/elden-session-user"  user = "xuqianhui1001"
# head /usr/local/sbin/elden-session-user  ⇒ … exec /usr/bin/phosh-session（含 MESA_EXTENSION_OVERRIDE / GSK_RENDERER=gl / GTK_IM_MODULE unset 等 env）
# /usr/bin/phoc（wrapper）⇒ exec env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 WLR_XWAYLAND=/usr/bin/Xwayland …/phoc "$@"
```

完整链：**greetd → `/usr/local/sbin/elden-session-user` → `/usr/bin/phosh-session`（`phosh-common`，`dpkg -V` 干净）→ `/usr/bin/phoc`（wrapper）→ phoc 0.59（priv bundle）→ `gnome-session --session=phosh` → RequiredComponents → `sm.puri.OSK0` desktop → `/usr/local/bin/phosh-osk-stevia`**。
`/usr/libexec/phosh` 由 gnome-session 作为 `mobi.phosh.Shell` 组件拉起（pid 56273 的 ppid = 56212）。

### 3.2 `update-alternatives --query Phosh-OSK` 全文

```console
# update-alternatives --query Phosh-OSK
Name: Phosh-OSK
Link: /usr/share/applications/sm.puri.OSK0.desktop
Status: auto
Best: /usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop
Value: /usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop

Alternative: /usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop
Priority: 60
```

`update-alternatives --get-selections | grep -i osk` → `Phosh-OSK  auto  /usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop`。

### 3.3 readlink / ls -l 实态（**alternatives 已失配**）

```console
# readlink -f /usr/share/applications/sm.puri.OSK0.desktop
/usr/share/applications/sm.puri.OSK0.desktop            ← 不是符号链接（readlink -f 原样返回）
# ls -l /usr/local/share/applications/sm.puri.OSK0.desktop /usr/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service
-rw-r--r-- 1 1000 1000  468 11月29日 14:29 /usr/lib/systemd/user/mobi.phosh.OSK.service
-rw-r--r-- 1 1000 1000 2105 11月29日 14:29 /usr/local/share/applications/sm.puri.OSK0.desktop
-rw-r--r-- 1 root root  456 11月29日 15:36 /usr/share/applications/sm.puri.OSK0.desktop   ← 普通文件，alternatives 的 Link 被实体文件顶掉
# readlink -f /usr/lib/systemd/user/mobi.phosh.OSK.service
/usr/lib/systemd/user/mobi.phosh.OSK.service            ← 普通文件，uid 1000 所有（非 dpkg，dpkg -S 无匹配）
```

三个关键事实：
1. **alternatives DB 与磁盘不一致**：DB 声明的 `Link`（`/usr/share/applications/sm.puri.OSK0.desktop`）现在是**普通文件**（root:root 456 B，11-29 15:36），内容 = `Exec=/usr/local/bin/phosh-osk-stevia --allow-replacement`（无翻译项）；`Value` 仍指 `phosh-osk-stub` 的 desktop。⇒ 若哪天跑 `update-alternatives --auto Phosh-OSK`，该路径会被改回 symlink→`mobi.phosh.OskStub.desktop`（`Exec=/usr/bin/phosh-osk-stub`）。
2. **`/usr/lib/systemd/user/mobi.phosh.OSK.service` 是非 dpkg 件**（uid 1000 安装，`ExecStart=/usr/local/bin/phosh-osk-stevia --allow-replacement`，`Type=dbus BusName=sm.puri.OSK0`），落在**包的目录**而非 `/usr/local`；`dpkg -S` 无归属，也没有包会覆盖它（`phosh-common` 只提供 `mobi.phosh.Shell.service`）。
3. 两个 `sm.puri.OSK0.desktop`（`/usr` 456 B 与 `/usr/local` 2105 B）`Exec` 完全相同，唯一差别 = `/usr/local` 版多 `X-GNOME-HiddenUnderSystemd=true`（stevia 上游 0.59 的 desktop 模板）。

### 3.4 会话 RequiredComponents 与 systemd user 层

```console
# grep -n 'RequiredComponents\|sm.puri.OSK0' /usr/share/gnome-session/sessions/phosh.session
56:RequiredComponents=org.gnome.SettingsDaemon.A11ySettings;…;mobi.phosh.Shell;sm.puri.OSK0;
```

⇒ OSK 由 **gnome-session 的 `sm.puri.OSK0` 组件**拉，而不是 systemd unit（与 §3.1 的 ppid 一致）。

```console
# ls -l /etc/systemd/user/mobi.phosh.OSK.service.d/
总计 4
-rw-r--r-- 1 root root 983 12月 1日 12:21 10-a11y.conf          ← 唯一 drop-in（仓库源：packaging/elden-userland/files/etc/systemd/user/mobi.phosh.OSK.service.d/10-a11y.conf）
# ls -l /usr/lib/systemd/user/*.d/
/usr/lib/systemd/user/gnome-session@phosh.target.d/:
-rw-r--r-- 1 root root 793 11月29日 14:30 session.conf
/usr/lib/systemd/user/vte-spawn-.scope.d/:
-rw-r--r-- 1 root root 82 2025年 4月13日 defaults.conf
# ls -l /usr/lib/systemd/user/ | grep -i "phosh\|osk\|phoc"
-rw-r--r-- 1 root root 2169 11月30日 12:07 elden-vosk-bridge.service      （非 dpkg；仓库源 packaging/elden-userland/extra/）
drwxr-xr-x 2 root root 4096 11月29日 15:33 gnome-session@phosh.target.d
-rw-r--r-- 1 1000 1000  468 11月29日 14:29 mobi.phosh.OSK.service          （非 dpkg）
-rw-r--r-- 1 root root  284 11月29日 12:21 mobi.phosh.OSK.target
-rw-r--r-- 1 root root  220 2025年 3月31日 mobi.phosh.PhoshTour-first-login.service
-rw-r--r-- 1 root root  651 11月29日 14:30 mobi.phosh.Shell.service        （dpkg: phosh-common）
-rw-r--r-- 1 root root  238 11月29日 12:21 mobi.phosh.Shell.target
-rw-r--r-- 1 root root  245 11月29日 14:31 phosh-thumbnailer.service
-rw-r--r-- 1 root root  276 11月29日 14:31 xdg-desktop-portal-phosh.service
```

`/etc/systemd/user/mobi.phosh.OSK.service.d/10-a11y.conf` 的内容落在 systemd 层但 **unit 本身未激活**（§3.1 实测 inactive）⇒ 该 drop-in 本会话**不起作用**。

---

## 4. `dpkg-divert --list` 逐条：现在是哪份文件在生效

```console
# dpkg-divert --list        （共 25 条；下表按「是否影响桌面栈」分两类）
```

### 4.1 影响桌面栈/图形栈的 6 条

| divert | 转移后路径 | 现在生效的件 | 判据 |
|---|---|---|---|
| `本地转移 /usr/bin/phosh-osk-stub → /usr/bin/phosh-osk-stub.dpkg-dist` | `.dpkg-dist` **不存在** | `/usr/bin/phosh-osk-stub` 2,062,648 B `52dcd4c3…`，`strings` 命中 `ELDEN_OSK_HAPTIC` ×3 ⇒ 自编 0.46 震动件 | `dpkg -V phosh-osk-stub` → `missing /usr/bin/phosh-osk-stub.dpkg-dist` |
| `本地转移 /usr/lib/aarch64-linux-gnu/libgmobile.so.0 → …so.0.dpkg-dist` | 67,600 B `293fea73…`（`libgmobile0 0.3.1-1`） | 85,392 B `1e425ddd…` = 自编 0.7.5 | `sha256sum` 两件不同；`archive/20261219-reports-old/gmobile-075-elden-deploy-20261129.md` 同 sha |
| `通过 elden-phoc-override /usr/bin/phoc → /usr/bin/phoc.dpkg-dist` | 527,408 B `e3ffcfcd…`（`Phoc 0.46.0`） | 497 B wrapper `93e9692e…` → phoc 0.59 priv bundle | `/usr/bin/phoc.dpkg-dist --version` vs `cat /usr/bin/phoc` |
| `通过 elden-mesa-eglfix /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 → …/elden-mesa-stock.so.0.0.0` | 398,584 B `4852798e…` | 464,448 B `d662155f…`（替换件，`libegl-mesa0` 记的路径） | `ls -l` 两件大小不同 |
| `本地转移 /usr/lib/aarch64-linux-gnu/libgallium-26.1.6-1~bpo13+1.so → ….dpkg-dist` | 50,496,712 B `51eadf81…` | 24,374,416 B `8c22510e…` | 同上 |
| `本地转移 /usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so → ….dpkg-dist` | 15,156,528 B `ee284e44…` | 16,508,920 B `a723c69b…` | 同上 |

> 后三条属 mesa/GPU 面（`libegl-mesa0` / `mesa-libgallium` / `mesa-vulkan-drivers` 全在 `apt-mark showhold` 里），**与 phosh/phoc 的版本关系无关**，列在此仅为 divert 全覆盖。

### 4.2 其余 19 条（Debian 自带或无关）

`dictionaries-common`（words）、`luit`（`luit` ↔ `luit.x11-utils`）、`libreadline8t64`、`libext2fs2t64`、`libtirpc3t64`、`libc6`（`ld-linux-aarch64.so.1`）、`vim-runtime`、`base-files`（`/lib64` `/lib32` `/libx32` `/libo32` 的 usr-merge）、`luit` man page —— 均为发行版自带的 usr-merge/兼容 divert，**已生效件 = 原路径文件**。

---

## 5. 本机在跑的自编件 ← 由哪个补丁目录产出（含 `SENT`/`README` 状态）

| 在跑件 | 产出补丁目录 | 目录内说明文件（只列名） | 上游化状态（文件内声明） |
|---|---|---|---|
| `/usr/local/lib/phoc-ime-20261129/phoc` | `patches/phoc-edge-swipe-20261128/0001`、`patches-userland/phoc-gesture-20261129/000{1,2}`、`patches-userland/upstream/phoc-output-honor-any-mode.patch`、`patches/phoc-osk-versiongate-20261111/0001`、`patches-userland/phoc-ime-popup-20261129/000{1,2,3}` | `phoc-gesture-20261129/BUILD.md`；`phoc-ime-popup-20261129/{README.md,mr-draft.md,TESTPLAN.md}`；`upstream/{README.md,review-log.md,mr-style-audit-20261130.md}`；`patches/phoc-*` 各带目录 README | `phoc-ime-popup` 明确「**未上机、未投递**」（README 头）且 `msgbot` 草稿未发；`phoc-gesture-0002` = 上游 `!828` 逐字回移（milestone 0.60）；`honor-any-mode` 属 `upstream/` 备料；**无 `SENT.md`** |
| `/usr/libexec/phosh` + `libphosh-0.45.so.0` | `patches-userland/phosh-reclaim-20261128/000{1,2}`、`patches-userland/0002-phosh-report-supported-scale.patch`、`patches-userland/phosh-appmenu-20261130/000{1,2}` | `phosh-reclaim-20261128/{BUILD.md,build-evidence.txt,upstream-main/}`；`phosh-appmenu-20261130/{README.md,mr-draft.md,mr-submit.md,pms-placement.md}`；`upstream/{README.md,review-log.md,polish-pack-20261130/}` | `phosh-appmenu` 的 `mr-submit.md` 存在（0001 拟上游、0002 明确「不适合上游」）；`phosh-reclaim` 0002 = phosh `!2005` 线；**无 `SENT.md`** |
| `/usr/local/bin/phosh-osk-stevia` | `patches-userland/stevia-059-20261129/`（`layout/0002,0003,0004,0006,0007` + `rime/0005,0006,0007` + `po/0005` + `0000-build-env-libsoup-floor`） | `stevia-059-20261129/{README.md,deploy.sh,payload/}`；历史参照 `zh-ime-rime-20261123/{BUILD.md,verify/}` | README §2 明确「**未重落地（有意）**」旧 `rime/0003/0004`；`zh-ime-rime-20261123/` 无 SENT；`stevia-keypad-backspace-20261129/SENT.md` 是**另一件**（0.46 时代 keypad 退格，已投递记录） |
| `/usr/bin/phosh-osk-stub`（自编 0.46 + 震动） | `patches-userland/zh-ime-rime-20261123/`（0.46 树）+ `patches-userland/zh-ime/`（`elden-ime-focusd` 等） | `zh-ime/README.md`、`zh-ime/build-elden-ime.sh`、`zh-ime-rime-20261123/BUILD.md` | 无 SENT；0.46 面已被 0.59 取代，作回退备胎 |
| `/usr/bin/phosh-mobile-settings`（deb） | `patches-userland/pms-apps-panel-20261201/0001` + `out/pms-0.55.0-elden1/phosh-mobile-settings-0.55.0-phosh059-schema-ids.patch` | `pms-apps-panel-20261201/{README.md,BUILD.md,mr-description.md}` | `mr-description.md` 存在（拟上游）；无 SENT |
| `/usr/lib/aarch64-linux-gnu/libgmobile.so.0` | `patches-userland/gmobile-elden-20261128/`（`lenovo,elden.json` + `lenovo,elden.upstream.json`，非 `.patch` 形态） | 无 README（只有两个 json） | 上游 `gmobile!131` 已提交（留档件 `upstream/README.md` 与 T29 记录）；本目录**无 SENT.md** |
| `/usr/local/share/glib-2.0/schemas/mobi.phosh.phoc.gschema.xml` | phoc 0.59 源树产物（随 bundle） | 同 phoc 行 | — |
| `/usr/local/bin/{elden-pinyin-completer,elden-kbd-settings,…}` | `packaging/elden-userland/{files,extra}/usr/local/bin/` | `packaging/elden-userland/extra/README.md` | 本机工具，不向上游 |

未在跑但目录存在的补丁（备料/待上机）：`patches-userland/phosh-2005-review-20261201/`（上游 `!2005` review 应答，基于 MR head `1cee9e7`，**不在在跑件内** —— 在跑 phosh 建于 11-30 06:10，早于此目录）、`patches-userland/phosh-reclaim-20261128/0003-*.patch`（12-02 新件，**不在在跑件内**）、`patches-userland/phoc-ime-popup-20261129` 的 12-02 rebase 版（在跑件内是 11-29 版）、`patches-userland/wayland-protocols-nav-intent-20261201/`、`patches-userland/upstream/polish-pack-20261130/`、`patches-userland/withdrawn/`。

> **前提核对**：本机 `/usr/local` 里**没有** `phosh`、`phoc`、`p-m-s`、`phosh-tour`、`gmobile` 的二进制 overlay 件（题面猜测的 `/usr/local/bin/{phosh,phoc,…}` 不存在：`/usr/bin/phosh` 本身也不存在，phosh 二进制在 `/usr/libexec/phosh`）。桌面栈的 `/usr/local` 面只有 **stevia 0.59 + phoc 0.59 私有 bundle（`/usr/local/lib/`）+ 3 个 share 子项**。

---

## 6. 「若改成纯发行版包会丢失什么」（按组件列，只陈述事实）

前提：纯发行版 = `phosh 0.46.0-3+deb13u1` + `phoc 0.46.0-1` + `phosh-osk-stub 0.46.0-1` + `phosh-mobile-settings 0.46.0-1` + `phosh-tour 0.46.0-1` + `libgmobile0 0.3.1-1`（`squeekboard 1.43.1-1` 可选；`phosh-osk-stevia` archive 无包），并清掉本文 §1.3、§2 的所有覆盖/overlay。

| 组件 | 会丢的补丁 | 对应自编目录/产物 | 有没有 Debian 包可代替（事实） |
|---|---|---|---|
| **phosh（0.59 → 0.46）** | ① `reclaim 0001/0002`（sensor-proxy 重启后旋转 reclaim）；② `report-supported-scale`（`GetCurrentState` scale 吸附）；③ `appmenu 0001`（应用网格「标记为适合移动应用」写 `force-adaptive`）；④ `appmenu 0002`（无 gnome-software 时走 `elden-app-uninstall` 卸载） | `patches-userland/phosh-reclaim-20261128/`、`patches-userland/0002-phosh-report-supported-scale.patch`、`patches-userland/phosh-appmenu-20261130/`、`out/phosh-appmenu-20261130/{phosh,libphosh-0.45.so.0}` | trixie 包 `phosh 0.46.0-3+deb13u1` 只有 0.46 基线：上述 4 项**都不在**（0.59 才有的 app-grid 菜单 API、0.46 的 rotation reclaim 也未修）；`phosh` schema 名也不同（0.59 = `mobi.phosh.*`，0.46 = `sm.puri.*`） |
| **phoc（0.59 → 0.46）** | ① edge-swipe 返回手势（`gesture-edge-swipe.c`）；② `!828` 拖拽偏移补偿（U3/U4）；③ 拖拽 offset 插桩；④ honor-any-mode（非 preferred 刷新率可切）；⑤ OSK versiongate（`input-method-relay` activate-on-enable）；⑥ input-popup surface 支持（IM 候选/剪贴板弹窗）+ 渲染 + frame-done 分发 | `patches/phoc-edge-swipe-20261128/`、`patches-userland/phoc-gesture-20261129/`、`patches-userland/upstream/phoc-output-honor-any-mode.patch`、`patches/phoc-osk-versiongate-20261111/`、`patches-userland/phoc-ime-popup-20261129/`、`/usr/local/lib/phoc-ime-20261129/`（含 sid 版 libwayland 1.26 / libdrm 2.4.134 / xkbcommon 1.13.1） | trixie `phoc 0.46.0-1` **不含**上述 6 项中的任何一项（0.59 才有 wlroots 0.20.2 静态嵌入与 `input-popup` 协议面）；`libwlroots-0.18` 是 0.46 用的旧 wlroots，**不能**喂给 0.59 件（0.59 静态嵌 0.20.2） |
| **OSK（stevia 0.59 → phosh-osk-stub 0.46）** | ① terminal 方向键布局；② keypad 菜单返回；③ keypad 菜单键（`btn_layout_menu` / `layout-menu-requested`）；④ 退格走 IM（`POS_BACKSPACE_VIA_IM`）；⑤ 退格走真按键（部分回退 ④）；⑥ completer 常驻；⑦ pipe 后端识别 `pipe`；⑧ pipe 空输出越界修复；⑨ zh_CN 翻译；⑩ elden 震动（0.46 件里的 `ELDEN_OSK_HAPTIC`） | `patches-userland/stevia-059-20261129/`（layout/rime/po 9 件 + 0000 编环境）、`/usr/local/bin/phosh-osk-stevia` + `/usr/local/share/phosh-osk-stevia/` + `/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.*` + `/usr/local/share/locale/*/phosh-osk-stevia.mo` | trixie **只有 `phosh-osk-stub 0.46.0-1`**（`phosh-osk-stevia` 无包）；`squeekboard 1.43.1-1` 是另一个 OSK 实现（不同的 completer/布局模型）。在跑的中文输入链 = `mobi.phosh.osk.Completers default='pipe'` + `Pipe command='/usr/local/bin/elden-pinyin-completer'`，**依赖 stevia 0.59 的 `pipe` completer 与 `completer-composes-by-itself` 名字表**（`pipe` 只在 0.59 树被我方补丁认） |
| **libgmobile（0.7.5 → 0.3.1）** | elden 显示面板条目 `lenovo,elden.json`（`Lenovo Legion Y700 Gen4` / radius 80 / 1904×3040 / cutouts 0） | `patches-userland/gmobile-elden-20261128/`、`/usr/lib/aarch64-linux-gnu/libgmobile.so.0` | trixie `libgmobile0 0.3.1-1` 无 elden 面板 ⇒ 圆角/切角几何回落默认；且 phosh 0.59 按 0.7.5 编译（`libgmobile.so.0` 同 soname，符号 29→33） |
| **phosh-mobile-settings（0.55.0-elden1 → 0.46.0-1）** | ① Apps panel（逐应用子页）；② phosh 0.59 schema id 改名适配（`mobi.phosh.*`）；③ 震动强度 UI（`max-haptic-strength`） | `patches-userland/pms-apps-panel-20261201/`、`out/pms-0.55.0-elden1/` | trixie `phosh-mobile-settings 0.46.0-1` **不含**上述三项；0.46 版按 `sm.puri.*` schema 读，与在跑 phosh 0.59 的 `mobi.phosh.*` 不匹配 |
| **桌面栈周边（纯发行版会一并失去）** | ① `mobi.phosh.phoc` gschema（phoc 0.59 起动硬依赖，缺则 greetd 下秒退）；② `/usr/local/share/applications/sm.puri.OSK0.desktop` 覆盖（含 `X-GNOME-HiddenUnderSystemd`）；③ `/usr/lib/systemd/user/mobi.phosh.OSK.service`（非 dpkg，systemd 路径用 stevia ExecStart）；④ `/etc/systemd/user/mobi.phosh.OSK.service.d/10-a11y.conf`；⑤ `gsd 49.1-0elden1` + `gsettings-desktop-schemas 51.0-2` + `gnome-shell-common 51.0-4`（0.59 deb 的 Depends 面）；⑥ `xdg-desktop-portal-phosh 0.59.0-0elden1` | `out/phosh059-stage/`、`packaging/elden-userland/files/etc/…` | trixie 一手为 `gnome-settings-daemon 48.1-1`、`gsettings-desktop-schemas 48.0-1`、`gnome-shell-common 48.7-0+deb13u2`（`apt-cache policy` 实测）、`xdg-desktop-portal-phosh 0.46.x`；在跑 = `gsd 49.1-0elden1` / `schemas 51.0-2` / `shell-common 51.0-4` / `xdp-phosh 0.59.0-0elden1`（0.59 件的 Depends 面见 `archive/20261219-reports-old/phosh059-deps-completion-20261129.md`） |
| **非桌面栈但同属「自编 overlay」面** | `/usr/local/bin` 33 项（含 `.bak-*` 与 `__pycache__`，真工具 24 件）+ `/usr/local/sbin` 65 件 + `/usr/local/libexec/elden` 6 件 + `libasan.so.8` + `ffrumble`/`uinput-*`/`hexagonrpcd-*` | `packaging/elden-userland/{files,extra}/`、`tools/`、`scripts/` | 无对应 Debian 包（设备专用） |

---

## 7. 复核命令（全部只读，可直接复制）

```sh
E=root@192.168.7.1
timeout -k 5 30 ssh $E 'uname -r; cat /etc/debian_version; id xuqianhui1001'
# —— /usr/local 覆盖面
timeout -k 5 30 ssh $E 'find /usr/local -maxdepth 3 -type f -printf "%10s  %TY-%Tm-%Td %TH:%TM  %p\n" | sort -k4'
timeout -k 5 30 ssh $E 'for d in /usr/local/{bin,sbin,lib,libexec,share}; do printf "%s %s\n" $d $(find $d -type f | wc -l); done'
# —— 冲突反查（题面要求 ≥5 项，本轮做了 19 项）
timeout -k 5 30 ssh $E 'for f in /usr/bin/phosh /usr/bin/phoc /usr/bin/phosh-osk-stub /usr/bin/hexagonrpcd /usr/bin/as-client /usr/lib/aarch64-linux-gnu/libasan.so.8 /usr/lib/aarch64-linux-gnu/libgmobile.so.0 /usr/share/applications/sm.puri.OSK0.desktop /usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop /usr/libexec/phosh /usr/lib/systemd/user/mobi.phosh.Shell.service /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml /usr/share/metainfo/mobi.phosh.Stevia.metainfo.xml /usr/bin/phosh-tour /usr/bin/phosh-mobile-settings /usr/share/phosh /usr/share/glib-2.0/schemas/org.gnome.desktop.interface.gschema.xml /usr/bin/phosh-osk-stevia /usr/share/phosh-osk-stevia/layouts.json; do printf "%-70s -> %s\n" "$f" "$(dpkg -S $f 2>&1|head -1)"; done'
# —— divert
timeout -k 5 30 ssh $E 'dpkg-divert --list'
# —— 版本与在跑件
timeout -k 5 30 ssh $E 'dpkg -V phosh; dpkg -V phoc; dpkg -V phosh-osk-stub; dpkg -V phosh-mobile-settings; apt-mark showhold'
timeout -k 5 30 ssh $E 'env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 /usr/local/lib/phoc-ime-20261129/phoc --version; /usr/libexec/phosh --version; /usr/local/bin/phosh-osk-stevia --version; /usr/bin/phosh-osk-stub --version; /usr/bin/phoc.dpkg-dist --version'
timeout -k 5 30 ssh $E 'sha256sum /usr/libexec/phosh /usr/local/bin/phosh-osk-stevia /usr/local/lib/phoc-ime-20261129/phoc /usr/bin/phoc /usr/bin/phoc.dpkg-dist /usr/bin/phosh-osk-stub /usr/lib/aarch64-linux-gnu/libgmobile.so.0 /usr/lib/aarch64-linux-gnu/libgmobile.so.0.dpkg-dist'
# —— 启动路径
timeout -k 5 30 ssh $E 'ps -eo pid,ppid,user,comm,args | grep -E "phoc|phosh|stevia" | grep -v grep; ps -o pid,ppid,comm -p <osk_pid>; cat /proc/<osk_pid>/cgroup'
timeout -k 5 30 ssh $E 'update-alternatives --query Phosh-OSK; readlink -f /usr/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service; ls -l /usr/(local/)?share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service'
timeout -k 5 30 ssh $E 'grep -n "RequiredComponents\|sm.puri.OSK0" /usr/share/gnome-session/sessions/phosh.session; ls -l /etc/systemd/user/mobi.phosh.OSK.service.d/ /usr/lib/systemd/user/*.d/'
timeout -k 5 30 ssh $E 'cat /etc/greetd/config.toml; cat /usr/bin/phoc'
# —— ldconfig 双条 libasan
timeout -k 5 30 ssh $E 'grep -rn local /etc/ld.so.conf /etc/ld.so.conf.d/; ldconfig -p | grep libasan'
```

**证据边界（诚实）**：① `ldconfig -p` 两条 `libasan.so.8` 的**实际加载选择未做运行实测**（只有缓存顺序）；② `dpkg -S` 反查覆盖 19 个节点，但 `/usr/local` 的 153 件未逐件 `dpkg -S`（其中 65 件 `sbin` 脚本按 `dpkg -S /usr/local/...` 模式属"该路径无包"，抽查 5 件均无匹配）；③ 「在跑件属于哪个补丁目录」由「仓内构建树 commit + 产物 sha256 + 设备 sha256 三方对齐」确定，未反汇编验证每个 hunk；④ 12-01/12-02 新出补丁（`phosh-2005-review`、`reclaim 0003`、popup rebase 版）**不在在跑件内**，判断依据 = 在跑件 mtime（11-29 20:17 / 11-30 06:10）早于这些目录的 mtime。
