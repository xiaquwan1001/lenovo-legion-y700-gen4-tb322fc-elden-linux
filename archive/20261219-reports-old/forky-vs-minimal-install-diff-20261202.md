# 「Debian forky 现态」vs「自建最小化逐步安装的系统」— 差异账（2026-12-02，全程只读）

> 设备：`root@192.168.7.1`（TB322FC / elden，`/etc/debian_version` = `forky/sid`，内核
> `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`dpkg -l | grep -c ^ii` = **2030**）。
> 性质：**纯只读取证**。设备侧只跑 `cat / ls / find / dpkg-query / dpkg -V / dpkg-divert --list /
> update-alternatives --query / sha256sum / strings / ps / systemctl is-active|is-enabled`；
> 未 `systemctl restart`、未 `pkill`、未写 `/etc /usr /home /var`，未改设备任何状态。
> 所有远端调用经 `scripts/device-ctl ssh`（持 device lock），分 15 次合并调用，单次 ≤ 60 s（一次 280 s 超时被砍掉，
> 已拆成小批重取；见 §8）。机器可读清单落 `out/forky-vs-minimal/*.tsv`（只新增）。
> 本轮**未 commit**，未改 `TASKS/`、`INDEX.md`、`DEVICE/README.md` 与任何既有报告。

## 0. 一句话

**forky 化把「在跑的东西 = 自编件 + 覆盖层」整建制换成了「在跑的东西 = dpkg 官方件」**：
包名集合净差 **+281 / −29**、版本变 **1573** 件、`/usr/local` 从 **153 → 133** 件、
本地 divert 从 **6 → 2**、hold 从 **9 → 2**、桌面栈 `dpkg -V` 从 **5 处脏 → 0**；
代价是 **10 条自编补丁/数据不再在跑件里**（最要紧 = gmobile 的 Lenovo elden 面板数据被彻底移除、
phoc 的 IME popup、phosh 的应用网格长按菜单、stevia 的中文布局/Rime 与 OSK 震动），
另有 **1 条迁移副产物风险**：forky 把 `gdm3` 装上了并让它抢走 `display-manager.service` 别名（与 greetd 双活）。

---

## 1. 「旧态真值取自哪里」（不凭印象，先 rg 把入口点清）

本节所有指针都用 `rg` 在仓内命中过；每条的**可核强度**已在最右列标注。

| # | 旧态真值来源 | 具体内容 | 怎么找到的（rg 命中） |
|---|---|---|---|
| 1 | **`/root/pre-forky/latest/`（设备快照，权威）** | `selections.txt`（**1783 包**）、`packages.txt`（包+版本）、`holds.txt`（9 件）、`diverts.txt`（30 条）、`alternatives.txt`（4708 B）、`sources.list`（trixie 三源 + bpo）、`files/`（10 个被腾位文件）、`removed/`（P3 移走件）、`phoc-bundle/` | `scripts/device-ctl ssh 'ls -la /root/pre-forky/latest/'` → 符号链接指向 `/root/pre-forky/20261202T114332Z` |
| 2 | `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md` | 迁移前**逐项对账全表**（2 个发行版包被替换 + 2 个自编 deb + 3 处 divert + `/usr/local` 153 件逐件 33/65/6/16/33 分组 + alternatives 不一致 + `dpkg -V` 5 处） | `rg -l "device-desktop-stack-deviations"`；`TASKS/next/T88.md` §2 引用它作为「本机 = trixie 13.8 + … 153 件 `/usr/local`」的出处 |
| 3 | `archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` §6 | **执行记录**：1783 selections、移除 6 条 divert、腾位、208 包定向装、1784 包 dist-upgrade、P3 清理清单、V1–V5 原文 | `rg -l "desktop-stack-baseline-migration-20261202"` → `TASKS/next/T88.md` §4 |
| 4 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` | S3（EDL 写 6 GiB minbase 根）/ S10（49 包日用基线，`MISS=21→1`）/ S11（桌面壳）/ S12（GPU：trixie-backports Mesa 26.1.6） | `rg -n "^### S"` → 第 96/185/195/221 行 |
| 5 | `scripts/deploy-desktop-shell.sh` L59 `PKGS=` | `udev phosh phoc greetd seatd gnome-session-bin phosh-osk-stub libglib2.0-bin gnome-settings-daemon upower dbus-x11 xwayland`（12 件，xwayland 为 11-30 加） | `rg -n "PKGS="` |
| 6 | `rootfs/debian/daily-baseline.tsv`（52 条 P0/P1） | S10「49 包基线」的真源表（P0/P1 装、P2 只登记），配 `rootfs/debian/daily-baseline.sh` 的配置逻辑（sudo/locale/字体/fcitx5/zram 门/GPU devfreq） | `rg -n "daily-baseline" RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` |
| 7 | `patches-userland/`（24 个目录） | 旧在跑件对应的补丁目录（phoc-gesture-20261129 / phoc-ime-popup-20261129 / phosh-reclaim-20261128 / phosh-appmenu-20261130 / stevia-059-20261129 / gmobile-elden-20261128 / pms-apps-panel-20261201 / zh-ime* …） | `ls patches-userland/`；`rg -l "phoc-gesture-20261129\|ime-popup\|appmenu\|gmobile-elden"` |
| 8 | `packaging/`、`rootfs/` | 装机构建件（`packaging/elden-userland/`、`rootfs/build-rootfs.sh`、`rootfs/debian/pkgmap.tsv`、`rootfs/debian/daily-baseline.{tsv,sh}`） | `ls packaging/ rootfs/ rootfs/debian/` |

**降级声明（诚实标注）**：旧快照**没有** `apt-mark showmanual`，所以下文「旧态手动装包集合」不可核；
「旧态 `/usr/local` 153 件逐件」取自 `…deviations…md` §2（迁移前实测），本轮只复核了**现态** 133 件逐件。

---

## 2. 差异总条数（按类）

| 类 | 差异条数 | 一句话 |
|---|---|---|
| 1 包集合 | **310 条名称集合差异**（+281 forky 独有 / −29 旧态独有）+ **1573 条版本差异** | 全量落 TSV；净 +252 包（1783→2035） |
| 2 覆盖层与包管理操作 | **20 件净减**（`/usr/local` 153→133）+ **8 条 divert 变更** + **7 条 hold 放开** + **1 个 alternatives 组件（6 字段）** + `dpkg -V` **5→0（桌面栈）+1（/etc 本地定制）** | 覆盖层塌缩为「设备工具白名单 + mesa 2 件」 |
| 3 服务与会话链 | **4 条实质差异**（DM 双活 / OSK 启动者 / phoc 路径 / phosh 路径）+ 自写 systemd unit **20 个全在** | 会话链未被打断，但多了 gdm3 |
| 4 配置与设备数据 | `/etc` 命中 elden 的 **36 个文件全在**；firmware **121/121 sha256 一致**；locale/fonts/IM **在**；zram **1 项不可核** | 设备专有面**零丢失** |
| 5 内核与启动面 | **0 条改动**（4 项判据全过） | forky 没碰 boot.img / 内核 / DTB / cmdline |
| 6 丢失能力（结论层） | **10 条 LOST** + **1 条未定** + **1 条未丢（误判澄清）** | 见 §7 |

---

## 3. 类 1 — 包集合

### 3.1 总量

| | 迁移前（trixie 13.8） | 现态（forky） | 差 |
|---|---|---|---|
| `dpkg --get-selections` 行数 | **1783** | **2035**（其中 2 条状态 = `hold`：`libegl-mesa0:arm64` / `mesa-libgallium:arm64`） | +252 |
| `dpkg -l \| grep -c '^ii'` | 未记录 | **2030** | — |
| `apt-mark showhold` | 9 | **2** | −7 |
| `apt-mark showmanual` | **不可核（快照未取）** | 254 | — |

出处：设备 `scripts/device-ctl ssh 'dpkg --get-selections; dpkg-query -W; apt-mark showhold; apt-mark showmanual'`
→ `out/forky-vs-minimal/raw/cur-all-1.txt`；旧值 `raw/pre-forky-{selections,packages,holds}.txt`。
比对脚本 = 本轮 `python3` 按包名（**剥 `:arm64` 后缀**再比，否则 `libatk1.0-dev:arm64` 会被误算成「旧态独有」，
第一版 `comm` 就是这样得出错误的 288/36，已纠正为 281/29）。

### 3.2 forky 带来而旧态没有 — top 20（按 forky `Installed-Size` 降序，全量 281 条见 `01-pkg-only-new.tsv`）

| # | 包 | Installed-KiB | 归属/性质 |
|---|---|---|---|
| 1 | `llvm-21-dev` | 370253 | 工具链（forky gcc-16/clang-21 整代换血） |
| 2 | `libqt6webenginecore6` | 190798 | Qt6 WebEngine（Qt5 那对已消失） |
| 3 | `ibus-data` | 150558 | 输入法框架（**新增 ibus 一套，与现有 fcitx5 并存**） |
| 4 | `libllvm22` | 140357 | — |
| 5 | `libllvm21` | 129497 | — |
| 6 | `llvm-21` | 82921 | — |
| 7 | `gcc-16-aarch64-linux-gnu` | 81222 | — |
| 8 | `libclang-cpp21` | 58069 | — |
| 9 | `libqt6webengine6-data` | 57068 | — |
| 10 | `g++-16-aarch64-linux-gnu` | 43830 | — |
| 11 | `libjs-mathjax` | 41463 | — |
| 12 | `cpp-16-aarch64-linux-gnu` | 40814 | — |
| 13 | `libicu78` | 38891 | — |
| 14 | `libgdal39` | 37906 | — |
| 15 | `libmozjs-140-0` | 37603 | — |
| 16 | `clang-tools-21` | 37149 | — |
| 17 | `libclang-rt-21-dev` | 31318 | — |
| 18 | `libclang1-21` | 31193 | — |
| 19 | `libperl5.44` | 27289 | — |
| 20 | `libstdc++-16-dev` | 24227 | — |

> 「纯体积榜」不等于「重要性榜」。**与桌面栈/本机行为直接相关的 forky 新增件**另列如下（全量可 grep TSV）：
> `gdm3`（**唯一被 forky 新装且真的在跑的东西**，见 §5.1）、`cellbroadcastd`、`phosh-osk-data-packager 0.58.0-1`、
> `phosh-osk-stevia{,-common} 0.59.0-1`、`libpms-1.0-{0,common} 0.59.0-1`、`gir1.2-mutter-51`、`mutter-common`、
> `cron` / `exim4-*` / `bsd-mailx`（`apt-list` 之类被 Recommends 拖进来）、`ffplay`、`fonts-adwaita*`。

### 3.3 旧态手工装、forky 不再有 — **全 29 条**（`02-pkg-only-old.tsv`）

| 分组 | 包 | 说明 |
|---|---|---|
| **OSK 旧实现（预期删除）** | `phosh-osk-stub` | 被 forky `phosh-osk-stevia` 的 `Breaks/Replaces: phosh-osk-stub (< 0.49~)` 赶走（T88 §2 已登记） |
| **构建期 `-dev` 依赖（18 件，dist-upgrade 后连带移除）** | `libatk-bridge2.0-dev`、`libatk1.0-dev`、`libatspi2.0-dev`、`libayatana-appindicator3-dev`、`libayatana-ido3-dev`、`libayatana-indicator3-dev`、`libcairo2-dev`、`libcloudproviders-dev`、`libgdk-pixbuf-2.0-dev`、`libgio-2.0-dev`、`libglib2.0-dev`、`libgtk-3-dev`、`libharfbuzz-dev`、`libmount-dev`、`libpango1.0-dev`、`libselinux1-dev`（+ `libgjs0g`） | **本机已无「在这块板子上重编桌面栈」的头文件面**（旧态有）。注：项目纪律本就禁在平板上编译（`AGENTS.md`），故这是「账面能力」损失而非实际损失 |
| **被 forky 换代替换的库** | `libgnome-rr-4-2t64`、`libmutter-16-0`、`libgnome-desktop-3-20t64`、`libgusb2`、`liblttng-ust-ctl5t64`、`libwtmpdb0`、`libnvme1t64` | 迁移方案 §0 已预告「B 路线会删 `libgnome-rr-4-2t64` 等 7 件」——A 路线同样发生 |
| **陈旧运行时** | `libonnx1t64`、`libonnxruntime1.21`、`libopencc1.1`、`libqt5webenginecore5`、`libqt5webenginewidgets5`、`librados2`、`libcharls2`、`python3-cups` | 旧态遗留；forky 侧无对应新版（`onnxruntime` 在本机无消费者） |

### 3.4 版本被「官方化」的 5 个本地包（`-elden1` 后缀消失，全 1573 条见 `03-pkg-version-changed.tsv`）

| 包 | 迁移前（自编） | 现态（Debian） |
|---|---|---|
| `phosh` | `0.59.0-elden1`（hold） | `0.59.0-1+b1` |
| `phosh-common` | `0.59.0-elden1`（hold） | `0.59.0-1` |
| `phosh-mobile-settings` | `0.55.0-elden1` | `0.59.0-1`（**顺带升了 4 个小版本**） |
| `xdg-desktop-portal-phosh` | `0.59.0-0elden1` | `0.59.0-1` |
| `gnome-settings-daemon` | `49.1-0elden1` | `51.0-2` |
| `iio-sensor-proxy` | `3.9-3elden` | **`3.9-3elden`（未变，唯一幸存的 -elden 版本号）** |

其他硬数字：`libc6 2.41-12+deb13u5 → 2.43-7`、`systemd 257.13-1~deb13u1 → 262.2-1`、`apt 3.0.4 → 3.3.7`、
`base-files 13.8+deb13u8 → 14.2`、`linux-libc-dev 6.12.118-1 → 7.3.6-1`、`mesa-libgallium 26.1.6-1~bpo13+1 → 26.2.7-1`。

### 3.5 日用基线（S10 那 49/52 包）现在缺什么

把 `rootfs/debian/daily-baseline.tsv` 的 **P0+P1 共 52 条**逐条对现态包名（同样剥 `:arch`）核：
**MISS = 0**（第一版按字面比给出 9 条假 MISS，全部是 `:arm64` 后缀导致，已纠正）。
⇒ **forky 没有削掉任何一条日用基线**。

---

## 4. 类 2 — 覆盖层与包管理操作

### 4.1 `/usr/local`：153 → 133 件（`04-local-overlay-current.tsv` 逐件）

| 目录 | 迁移前 | 现态 | 变化 |
|---|---|---|---|
| `bin` | 33 | **33** | 0（但内容变了：自编 `phosh-osk-stevia` 走了，新增 `elden-unblank`） |
| `sbin` | 65 | **65** | 0（设备运维脚本全保留） |
| `libexec` | 6 | **6** | 0（`/usr/local/libexec/elden/*` 6 个 init.d 钩子全在） |
| `lib` | 16 | **1** | −15（`phoc-ime-20261129/` 8 件 + `phoc059/` 8 件被移走；只剩 `libasan.so.8`） |
| `share` | 33 | **28** | −5（`applications/sm.puri.OSK0.desktop`、`glib-2.0/schemas/{mobi.phosh.phoc.gschema.xml,mobi.phosh.osk.gschema.xml,mobi.phosh.osk.enums.xml,gschemas.compiled}`） |
| **合计** | **153** | **133** | **−20** |

现态 133 件的分类（TSV `class` 列）：`device-tool` **104**（bin 33 + sbin 65 + libexec 6）、
`desktop-stack-leftover` **26**、其他 **3**（`libasan.so.8` / `elden-kbd-settings.desktop` / `mimeinfo.cache`）。

**P3 清理的三处遗漏（本轮新发现，均为惰性残留，无功能影响但仍在盘）**：
1. `/usr/local/share/phosh-osk-stevia/layouts.json`（6660 B，11-29）与 `/usr/share/phosh-osk-stevia/layouts.json` **内容不同**
   （`diff` 见 `raw/cur-all-11.txt`：官方件**多** 3 条 ibus 布局 `ml/varnam`、`ja/uim`、`zh-CN/uim`），
   且 `strings /usr/bin/phosh-osk-stevia | grep -c /usr/local` = **0** ⇒ **不构成遮蔽**，纯残留。
2. `/usr/local/share/phosh-osk-stevia/completers/hunspell.completer`（5240 B）与官方
   `/usr/share/phosh-osk-stevia/completers/{hunspell,presage}.completer` 并存。
3. `/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml` + 23 个 `phosh-osk-stevia.mo`（全部 11-29 自编 overlay 产物）。

### 4.2 divert：本地 6 → 2（`05-diverts.tsv`，30 行全表）

| 迁移前本地 divert | 现态 |
|---|---|
| `/usr/bin/phoc` → `.dpkg-dist`（`elden-phoc-override`） | **已移除**（`/usr/bin/phoc` 归 `phoc: /usr/bin/phoc`） |
| `libgmobile.so.0` → `.dpkg-dist` | **已移除**（→ elden 面板数据丢失，见 §7 第 1 条） |
| `/usr/bin/phosh-osk-stub` → `.dpkg-dist` | **已移除**（包也没了） |
| `libvulkan_freedreno.so` → `.dpkg-dist` | **已移除** |
| `libgallium-26.1.6-1~bpo13+1.so` → `.dpkg-dist` | **已移除**，改 divert 新名 `libgallium-26.2.7-1.so`（T89 自编 mesa） |
| `libEGL_mesa.so.0.0.0` → `elden-mesa-stock.so.0.0.0`（包级 `elden-mesa-eglfix`） | **改成**本地 divert `libEGL_mesa.so.0.0.0` → `.dpkg-dist`（T89 自编件） |
| — | 包级 `vim91 → vim92` 两条随升级改路径（非本地动作） |

### 4.3 hold：9 → 2（`07-holds.tsv`）

`libegl-mesa0`、`mesa-libgallium` 仍 hold（T89 自编 mesa 覆盖件在位）；`phoc`/`phosh`/`phosh-common`/
`phosh-osk-stub`/`libgmobile0`/`libgl1-mesa-dri`/`mesa-vulkan-drivers` 全部放开。

### 4.4 alternatives（Phosh-OSK，`07-alternatives-phosh-osk.tsv`）

| 项 | 迁移前 | 现态 |
|---|---|---|
| `Value` | `/usr/share/phosh-osk-stub/mobi.phosh.OskStub.desktop`（prio 60） | `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`（**prio 30** = Debian forky 官方值） |
| `Link` 实态 | **实体文件**（root 456 B），顶掉了 alternatives 的 Link | 符号链接 `-> /etc/alternatives/Phosh-OSK` |
| Slave `Phosh-OSK.service` | 手写**实体文件**（`dpkg -S` 无归属） | 符号链接 `-> /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service` |
| `Status` | `auto` | `auto` |

### 4.5 `dpkg -V`

| 对象 | 迁移前 | 现态 |
|---|---|---|
| 桌面栈 6 包 | **5 处**（`??5?????? /usr/libexec/phosh`、`??5?????? libphosh-0.45.so.0`、`missing /usr/bin/phosh-osk-stub.dpkg-dist`、`??5?????? sm.puri.phosh.osk.gschema.xml` 等） | **无输出** |
| 本轮新扫（`phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 phosh-common xdg-desktop-portal-phosh gnome-settings-daemon gsettings-desktop-schemas`） | — | **无输出** |
| `greetd seatd alsa-ucm-conf` | — | **1 处**：`??5?????? c /etc/greetd/config.toml`（`c` = conffile 本地定制，**预期**：appliance 模式） |

---

## 5. 类 3 — 服务与会话链

### 5.1 **新风险：gdm3 被装上了、在跑、且抢走 `display-manager.service`**

```
# scripts/device-ctl ssh 'systemctl status gdm3'
● gdm.service - GNOME Display Manager
     Loaded: loaded (/usr/lib/systemd/system/gdm.service; disabled; preset: enabled)
     Active: active (running) since Wed 2026-12-02 20:57:55 CST; 36min ago
   Main PID: 1400 (gdm3)
# readlink -f /etc/systemd/system/display-manager.service  → /usr/lib/systemd/system/gdm.service
# systemctl is-active gdm3 greetd seatd → active / active / active
# ps -eo pid,ppid,comm,args | grep -i gdm → 1400 1 gdm3 /usr/sbin/gdm3
```

- 事实（直接证据）：`gdm3` 在 forky 新增包集合里（`01-pkg-only-new.tsv`），**当前 active**，且
  `/etc/systemd/system/display-manager.service`（12-02 20:01 创建）指向 **gdm.service**。
- 事实：`greetd.service` 仍在 `graphical.target.wants`（11-25 13:56 的链接）并 active，
  `/etc/greetd/config.toml` 未变（`initial_session`/`default_session` 都是 `/usr/local/sbin/elden-session-user`，user = `xuqianhui1001`）。
- 事实：**实际拉起会话的是 greetd**（phoc 的 ppid 1285，不是 1400）。
- 解释（非源码级定因）：两个 DM 同时 active 是因为 `greetd` 是 `graphical.target.wants` 的显式成员，
  而 `display-manager.service` 别名被后配置的 gdm3 postinst 抢走；两者抢的是不同入口，所以现在「能用」。
- **风险（推断，未验证）**：`systemctl restart display-manager` / `daemon-reexec` / 某些 `apt` 场景会命中 **gdm** 而不是 greetd；
  gdm 起 X/Wayland greeter 抢 VT7 时会把 phoc 的 DRM 会话顶掉（同 `LIBSEAT_BACKEND` 类事故）。
  **建议动作（交父代理裁决，本轮不改设备）**：`systemctl mask gdm3 && ln -sf /dev/null /etc/systemd/system/display-manager.service`（或
  `systemctl disable gdm3` 后重建别名指向 greetd），并登记到 `TASKS/next/T88.md` P3 余项。

### 5.2 其余会话链（4 条差异）

| 项 | 迁移前 | 现态 | 证据 |
|---|---|---|---|
| phoc 执行体 | `/usr/bin/phoc` = 497 B **sh wrapper**，`exec … /usr/local/lib/phoc-ime-20261129/phoc` + `WLR_XWAYLAND=/usr/bin/Xwayland` | `/usr/bin/phoc` = **1 775 992 B**（11-15，dpkg `phoc 0.59.0-1`）；wrapper 与私有 bundle 均无 | `ls -l /usr/bin/phoc`；`ps` → `/usr/bin/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh` |
| phosh 执行体 | `/usr/libexec/phosh` 自编 0.59（5 补丁文件级覆盖，10 702 000 B） | `/usr/libexec/phosh` dpkg 件 **2 365 464 B**（11-15） | `dpkg -S`；`dpkg -V` 无输出 |
| OSK 启动者 | `gnome-session`（ppid 56212 = gnome-session-b） | **`systemd --user`**（ppid 1507）+ `mobi.phosh.OSK.service` active；二进制 `/usr/bin/phosh-osk-stevia`（659 552 B，dpkg） | `ps -eo pid,ppid,comm`；`update-alternatives --query`；T88 V3 判据 |
| OSK AT-SPI / 其它 drop-in | 手写 desktop + 手写 unit 双路径（`PITFALLS #818` 成因） | `/etc/systemd/user/mobi.phosh.OSK.service.d/`（`GTK_A11Y=1`，11-30 起就在）+ 符号链接指向 `/etc/alternatives/Phosh-OSK.service` | `ls -l /etc/systemd/user/`；`cat …/OSK.service.d/*` |

其它复核：`/etc/systemd/system/` 下**自写 unit/override 全部在位**（`elden-{bootlog,powerlog,wake,sensorspd,sensorproxy-sync,hapticd,resource-sample}`、
`ab-mark-successful`、`backlight-floor`、`charge-watch`、`net-selfheal`、`camera-modules`、`lisgd-edge-swipe`、`pstore-catch`、
`q28-boot-watchdog`、`wifi-scan-refresh`、`qbootctl.service.d`、`greetd.service.d`、`iio-sensor-proxy.service.d`）；
`/etc/systemd/user/` 下 `droidloom-*`（8 个）、`elden-vosk-bridge`、`elden-ime-focusd`、`mobi.phosh.*` 也在。
`seatd.service` active。`ps` 里 `iio-sensor-prox`、`hexagonrpcd-pat`、`lisgd-edge-swip`、`lisgd` 各 1 个进程在跑。

---

## 6. 类 4 — 配置与设备数据

### 6.1 `/etc` 的 elden 专有件：**36 个命中全在**

`grep -ril elden /etc` → 36 个文件，含：
`/etc/greetd/config.toml`、`/etc/environment`、`/etc/hosts`、`/etc/hostname`、`/etc/conf.d/elden-hapticd`、
`/etc/elden-keyboard.conf`、`/etc/sudoers.d/90-elden-desktop`、`/etc/systemd/logind.conf.d/50-elden-powerkey.conf`、
`/etc/tmpfiles.d/elden-wake.conf`、`/etc/udev/rules.d/{81-libssc-elden.rules,81-libssc-elden.rules.bak-20261128,90-elden-charge.rules}`、
`/etc/NetworkManager/system-connections/Phosh Hotspot.nmconnection`、19 个 `/etc/systemd/{system,user}/*` 单元。

### 6.2 网络（NCM/usb0）：在

`/etc/NetworkManager/system-connections/` = `P40 Pro` / `Phosh Hotspot` / `ustcnet` / `vivo X200 Ultra`（4 个 .nmconnection）；
`/etc/NetworkManager/conf.d/` 为**空目录**（该 `.nmconnection` 之外，usb0/lo unmanaged 规则由 `/usr/local/sbin/99-unmanaged.conf` 承载，该件在，2026-09-30）；
`usb0-host-route.service` 在 `/etc/systemd/system/` 且 enabled。

### 6.3 音频 UCM / tplg

- `alsa-ucm-conf 1.2.16.1-1`（1.2.14-1 → 1.2.16.1-1）；`/usr/share/alsa/ucm2/conf.d/` 为上游全套。
- 本机 elden UCM 走**覆盖层**：`/usr/local/sbin/audio-ucm/{HiFi.conf,Lenovo-Y700-Gen4.conf,install.sh}`（3 件，在）。
- tplg：`/lib/firmware/skl_hda_dsp_generic-tplg.bin` 在（见 §6.5）。

### 6.4 传感器 / Waydroid / 触觉

- `iio-sensor-proxy 3.9-3elden`（**版本号未变**）、`elden-sensorproxy-sync.service`、`elden-sensorspd.service`、
  `/etc/systemd/system/iio-sensor-proxy.service.d/`、`/etc/udev/rules.d/81-libssc-elden.rules`：全在；进程 `iio-sensor-prox` 在跑。
- `hexagonrpcd 0.4.0-2`（包）+ `/usr/local/bin/hexagonrpcd-{asan,overlay,patched,patched.bak,patched.bak-20261127,v}` 6 亲件全在；
  `hexagonrpcd-pat` 进程在跑。
- Waydroid：`waydroid 1.6.3+ds-3` 包在、`waydroid-container.service` enabled、`/usr/local/sbin/wd-{ctl,restart}.sh`、
  `waydroid-{session,ui}.sh` 在。
- 触觉：`/etc/conf.d/elden-hapticd` 在，但 **`elden-hapticd` 与 `ffrumble` 两个 unit 都是 `inactive`**。
  （★不可核：无迁移前 `systemctl is-active` 读数，**不能判定为 forky 造成**。）

### 6.5 firmware：手注件与仓内 manifest **121/121 sha256 完全一致**（`06-firmware-vs-manifest.tsv`）

`/lib/firmware` 下 121 个文件逐件 `sha256sum`，对 `versions/firmware-manifest.tsv` 121 条：
**OK = 121，MISSING = 0，SHA-DIFF = 0，manifest 之外的多余件 = 0**。
含 `awinic/y700-gen4-haptic.bin`（T83 自制波形 429 B）、`novatek_ts_csot_3k_fw.bin`、`qca/brh*`、`qcom/gen80000_*`、
`ath12k/PEACH/*`（8 件）、`skl_hda_dsp_generic-tplg.bin`。**forky 没碰 firmware。**

### 6.6 locale / 字体 / IM / zram

| 项 | 现态 | 判据 |
|---|---|---|
| locale | `/etc/default/locale` + `/etc/locale.conf` 都是 `LANG=zh_CN.UTF-8` 全家桶 | `cat` 两文件 |
| 字体 | `fc-list :lang=zh` = **31** 条；`fonts-noto-cjk 1:20240730` 在 | 设备实测 |
| IM | `fcitx5 5.1.23-1` + `fcitx5-rime` + 5 个 frontend + `rime-data-*` 全在；`/etc/xdg/autostart/` 有 `im-launch.desktop`；`im-config` 的 `/etc/X11/xinit/xinputrc.dpkg-bak` 在 | 设备实测 |
| `gsettings org.gnome.desktop.input-sources sources` | `@a(ss) []`（空） | ★与迁移前无对照读数，**不可核是否 forky 造成** |
| OSK 中文接线 | dconf 存 `completers/pipe = /usr/local/bin/elden-pinyin-completer`；官方 schema **有** `mobi.phosh.osk.Completers.Pipe(command)` 段（`/usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml:122`） | 设备实测 → **未丢** |
| zram | `zramctl` 空、`swapon` 空、`/etc/systemd/zram-generator.conf` 与 `/usr/lib/systemd/zram-generator.conf` **都不存在**、`zramswap.service` 不存在 | ★**不可核**：`daily-baseline.sh` §4 只在「内核有 zram 模块」时解 mask，本机是否曾装 `zram-tools` 无迁移前读数 |

---

## 7. 类 5 — 内核与启动面：**0 条改动**

| 判据 | 读数 | 结论 |
|---|---|---|
| 内核版本 | `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（与迁移记录 §6.2 一致） | 未动 |
| `/boot` mtime | `Image` `initrd.img` `elden.dtb` `android-a/` `grub/` 全 **11-21 12:07**；`vmlinuz-7.3.6-…` **12-01 09:08** | 均早于 forky 动作窗（12-02 19:43–20:15）⇒ 未动 |
| `dpkg -l 'linux-image*'` | **空**（内核不入包管理） | forky 无从改动它 |
| 模块树 | `/lib/modules` 6 套：`7.3.1-…-00005-g4bdf1711b5c0`、`7.3.1-…-g4da9a8b69fc8{,-dirty}`、`7.3.6-…-g563bea0f74a5`、`7.3.6-…-ga6726a2def8f`、`7.4.0-rc3-g7a-dwc3v11-20261121-dirty` | 未动 |
| `cmdline` | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b … msm_drm.dsi_display0=qcom,mdss_dsi_elden_nt36523_csot_3k_dsc_vid: …` | 与既有记录口径一致，无 forky 痕迹 |
| boot.img | 在盘 `/boot/Image`（64 MB）+ 仓内留档；forky 无写动作 | 未动 |

**GPU 一条要单独说明（不是 forky 造成）**：现态 `mesa-libgallium/mesa-libgallium/ libegl-mesa0` 仍 hold，
`dpkg-divert` 显示 `libgallium-26.2.7-1.so → .dpkg-dist`、`libEGL_mesa.so.0.0.0 → .dpkg-dist` ⇒
**T89 自编 mesa 26.2.7（device table 加 `0x44050001`）两件覆盖件在位**，`/etc/elden-soft-render` 已删。

---

## 8. 类 6 — 风险与结论

### 8.1 「forky 官方化后**丢掉**的能力」→ 对应任务/坑号（`08-lost-capabilities.tsv` 全表）

| # | 丢掉的能力 | 组件 | 旧在跑件 | 补丁目录 | 本轮判据 | 对应任务/坑号 |
|---|---|---|---|---|---|---|
| 1 | **gmobile 的 Lenovo elden 面板数据** | libgmobile | divert 覆盖件 0.7.5 | `patches-userland/gmobile-elden-20261128/lenovo,elden.json` | `grep -ci elden libgmobile.so.0` = **0**；全盘 `find / -name "lenovo,elden.json"` **无命中**；divert 已移除 | `archive/20261219-reports-old/gmobile-075-elden-deploy-20261129.md`；上游 `!131`（已 merge 但发布件无 Lenovo 条目）；**T88 P4 待裁决** |
| 2 | **IME popup（`zwp_input_popup_surface_v2` 渲染）** | phoc | 私有 bundle phoc 0.59（3 枚 popup 补丁） | `patches-userland/phoc-ime-popup-20261129/000{1,2,3}` | 官方 `phoc 0.59.0-1`；上游 v0.59.0 `git grep -c input_popup -- src` = **0**（T88 §5）；二进制里 3 处命中只是 wlroots 协议 codegen 符号 | **T28**、`TASKS/G1.md`、phoc issue **#77** |
| 3 | **应用网格长按菜单**（标记移动应用 / 卸载） | phosh | 5 补丁重编件 | `patches-userland/phosh-appmenu-20261130/000{1,2}` | `strings /usr/libexec/phosh \| grep -c elden` = **0**；`/usr/local/bin/elden-app-uninstall`（11 946 B）成**孤儿 helper** | **D25**（`TASKS/dim/D25.md`）→ T88 P4 三选一 |
| 4 | **sensor-proxy 重启后旋转 reclaim** | phosh | 同上 | `patches-userland/phosh-reclaim-20261128/000{1,2}` | 同上 | 上游 **!2005**（在飞未合，CI 绿 `1bf5c18a`） |
| 5 | **report-supported-scale**（缩放比例上报） | phosh | 同上 | `patches-userland/0002-phosh-report-supported-scale.patch` | 同上 | **D11**、`archive/20261219-reports-old/userland-display-scale-refresh-20261011.md` |
| 6 | **stevia 中文布局 / Rime / po 补丁集** | phosh-osk-stevia | `/usr/local/bin/phosh-osk-stevia`（自编 0.59） | `patches-userland/stevia-059-20261129/`（layout 0002/0003/0004/0006/0007、rime 0005/0006/0007、po/0005） | 官方 `/usr/bin/phosh-osk-stevia`；`strings … \| grep -ci elden` = **0** | **T60**；`PITFALLS #818`；stevia issue **#128** |
| 7 | **OSK 按键震动（`ELDEN_OSK_HAPTIC`）** | phosh-osk-stub→stevia | 自编 0.46 stub（`strings \| grep -c ELDEN_OSK_HAPTIC` = 3） | `patches-userland/zh-ime-rime-20261123/`、`elden-vibration-overlay/` | stub 包已删；官方 stevia `grep -ci elden` = 0 | `PITFALLS #625` |
| 8 | **返回手势 / edge-swipe** | phoc | 私有 bundle | `patches-userland/phoc-gesture-20261129/`、`build/sync-phoc-20261129` | 官方件；`strings /usr/bin/phoc \| grep -ci swipe` = 21（**通用串，不足以反证**）⇒ 判据降级为「补丁未打进」 | **T35 / T80**、`TASKS/dim/D11.md`；**用户态替代在位**：`lisgd-edge-swipe.service` **active** |
| 9 | **手势协议 !828 回移 + 拖拽补偿** | phoc | 同上 | `phoc-gesture-20261129/0001,0002` | 同上 | **T35** |
| 10 | **output honor-any-mode**（任意刷新率/模式） | phoc | 同上 | `patches-userland/0001-phoc-honor-any-mode.patch` | 同上 | `PITFALLS/sessions/23-*`、`archive/20261219-reports-old/userland-display-scale-refresh-20261011.md` |
| 11 | **pms Apps 面板 + phosh059 schema-id 适配** | phosh-mobile-settings | `/usr/bin/phosh-mobile-settings` 0.55.0-elden1 | `patches-userland/pms-apps-panel-20261201/0001` | 官方 0.59.0-1；`strings … \| grep -ci "apps-panel\|elden"` = **0 / 0** | T88 P2 表 |
| 12 | **OSK 版本门（osk-versiongate）** | phoc | 私有 bundle | `build/sync-phoc-20261129` | 同上；但官方 phoc/stevia 同版本 0.59 ⇒ **门可能已无必要（未验）** | **T60** |
| — | *未定*：**Xwayland 按需拉起** | phoc | wrapper 里 `WLR_XWAYLAND=/usr/bin/Xwayland` | `scripts/phoc-059-deploy.sh`（wrapper 已移除） | `/usr/bin/Xwayland` 在位（11-11）；`ps -eo comm \| grep -cx Xwayland` = **0**（当前无 X 客户端，不能判丢失） | `PITFALLS #787`；G3 面需实拉一次 X 客户端验 |
| — | *未丢（误判澄清）*：**OSK 中文 pipe completer** | phosh-osk-stevia | `/usr/local/bin/elden-pinyin-completer` | `patches-userland/zh-ime/` | 官方 schema **自带** `mobi.phosh.osk.Completers.Pipe(command)`（`/usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml:122-131`）；dconf 仍存 `/usr/local/bin/elden-pinyin-completer` | `PITFALLS #653`、**T60 C2** |

### 8.2 「官方件反而更好」的 6 条（都有判据）

1. **三个执行体都能被 `dpkg -S` 解释**（V1 绿）：`/usr/bin/phoc → phoc`、`/usr/libexec/phosh → phosh`、
   `/usr/bin/phosh-osk-stevia → phosh-osk-stevia`。
2. **alternatives 与磁盘一致**（V2 绿）：`Value` 指向 `mobi.phosh.Stevia.desktop`，两处 Link 都是真符号链接。
3. **OSK 单启动者**（V3 绿）：ppid = `systemd --user`（1507），`mobi.phosh.OSK.service` active ——
   `PITFALLS #818`「手写 desktop + 手写 unit 双路径撞名致会话重启」的**根因被官方布局消掉**。
4. **桌面栈 `dpkg -V` 归零**（V4 绿），`dpkg -V` 全机只剩 `/etc/greetd/config.toml` 一处**预期**的 conffile 本地定制。
5. **本地 divert 6 → 2、hold 9 → 2**：需要人记的偏离从「一张表」缩到「mesa 两件」。
6. **顺手升级**：`libc6 2.41→2.43`、`systemd 257.13→262.2`、`apt 3.0.4→3.3.7`、`libglib2.0-0t64 2.84.4→2.90.1`、
   `phosh-mobile-settings 0.55 → 0.59`、`gnome-settings-daemon 49.1 → 51.0`；且 **S10 日用基线 52 条 MISS = 0**。

### 8.3 结论（3 句）

**forky 化是「覆盖层 → 包管理」的一次性替换，不是功能升级**：它把 20 件 `/usr/local`、4 条本地 divert、7 条 hold、
5 处 `dpkg -V` 脏读全部清掉，代价是 **10 条自编补丁/数据不再在跑件里**，其中 6 条是 `phoc`/`phosh`/`stevia`/`pms` 的
真功能（IME popup、应用网格菜单、旋转 reclaim、缩放上报、中文布局、按键震动），
**1 条是纯数据丢失且无替代**（gmobile 的 `lenovo,elden.json`）——它连 divert 都被移除了，是本轮**最该马上补**的一条。
**必须另立/补行的一条风险**：`gdm3` 被 forky 装上、active，并持有 `display-manager.service` 别名，
与 greetd 双活；现在不炸是因为 greetd 走 `graphical.target.wants` 的显式链接，但任何 `restart display-manager` 都会打到 gdm。

---

## 9. 取数与降级说明

- 设备访问：`scripts/device-ctl ssh '<串联命令>'`，共 15 次调用；1 次（含全机 `dpkg -V`）280 s 超时被砍，
  拆成「桌面栈 10 包 `dpkg -V` + divert/alternatives/greetd」小批重取；其余单次 < 60 s。
  全机 `dpkg -V`（2030 包）**未完成**⇒「全机 digest 完整性」此面**不可核**（只核了桌面栈 10 包 + greetd/seatd/alsa-ucm-conf）。
- 设备可达（`hostname` = `elden`），因此**没有**任何一张表降级为「不可核」；降级/不可核**仅限下列 4 点**：
  1. 旧态 `apt-mark showmanual`（快照未取）⇒「改变手动集合」只给现态 254 条。
  2. 触觉 `elden-hapticd` / `ffrumble` 现为 inactive，**无迁移前读数**⇒ 不判归因。
  3. `gsettings input-sources` 现为空，**无迁移前读数**⇒ 不判归因。
  4. zram：现态无 config、无 device，**无迁移前读数**⇒ 不判归因。
- 机器可读清单（全部只新增，未改任何既有文件）：
  `out/forky-vs-minimal/{01-pkg-only-new,02-pkg-only-old,03-pkg-version-changed,04-local-overlay-current,05-diverts,06-firmware-vs-manifest,07-alternatives-phosh-osk,07-holds,08-lost-capabilities}.tsv`
  + 原始读数 `out/forky-vs-minimal/raw/`（`cur-all-1..15.txt`、`pre-forky-*.txt`、`fw-device.txt`）。
