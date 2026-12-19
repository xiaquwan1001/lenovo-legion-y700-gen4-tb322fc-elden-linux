# T88 / T89 结项声明的独立复核审计（2026-12-02 21:3x CST，设备只读）

> 被审计对象：① **T88**「设备桌面栈已切到 Debian forky 基线，验收 V1–V5 全绿」；② **T89**「GPU 已解决，`GL renderer = Adreno (TM) 830v1`」。
> 审计方式 = **不信自报、独立重跑**：全部判据在设备上重跑一遍并贴原始输出；只读（未 `systemctl`、未 `pkill`、未写盘、未改任何 SSOT）。
> 设备访问一律 `scripts/device-ctl ssh '<cmd>'`（内部持 device lock，`LOCK_WAIT=900`），多查询合并为 9 次 ssh，全部 `timeout -k`。
> 旧态真值取自 `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md`（迁移前逐项对账）。
> 范式参照 `archive/20261219-reports-old/g3-claim-audit-20261129.md`。
> **本文件是唯一新增文件**；未 commit、未发信、未动设备。

## 0. 结论表（一句话裁决）

| 声明 | 裁决 | 依据 |
|---|---|---|
| T88 V1 三执行体可被 `dpkg -S` 解释 | ✅ **一致** | 三条分别归 `phoc` / `phosh` / `phosh-osk-stevia` |
| T88 V2 `Phosh-OSK` alternatives `Value` 指 dpkg 件 | ✅ **一致** | `Value = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`，`Priority: 30`，slave → `mobi.phosh.Stevia.service` |
| T88 V3 OSK 单启动者、父进程 = `systemd --user` | ✅ **一致（判据命令本身失效，需改写）** | 唯一进程 pid 2889 ppid 1507 = `systemd --user`，cgroup 落在 unit 内；但声明的判定式 `ps -eo comm \| grep -cx phosh-osk-stev` **恒返回 0**（`comm` 15 字符截断） |
| T88 V4 `dpkg -V` 桌面栈无输出 | ✅ **一致（另给更强证据）** | 无输出；独立 `md5sum -c` 对 8 个包全通过。**但**实测 `dpkg -V` 对本地 divert 件**失明**（见 §1 V4-注） |
| T88 V5 会话重启后 0 撞名 | 🟡 **一致（弱检验）** | 本 boot `Name already` / `sm.puri.OSK0.*already` 计数均 0；但审计按只读纪律**未重开会话**，声明的「重启后」这一步未复现 |
| T89 EGL driver / GL renderer | ✅ **一致** | `EGL driver name: msm`、`GL vendor: freedreno`、`GL renderer: Adreno (TM) 830v1` |
| T89 `unsupported GPU id` 计数 0 | ✅ **一致** | 本 boot 0 条；`DRI2: failed to create` 0 条；`libgallium-26.2.7-1.so ... not found` 0 条 |
| T89 两 divert 件 sha256 / hold | ✅ **一致** | 两 sha 与声明**逐字相同**，字节数相同；`apt-mark showhold` = 2 件；`dpkg-divert --list` 恰 2 条 `local diversion` |
| T89 §5「当前本机偏差收敛到 2 条 divert + 2 件 hold」 | ❌ **不一致（口径过窄）** | mesa/桌面栈面确为 2+2，但 `/usr/lib/systemd/user` 仍有 **8 个非 dpkg 件**、`/etc/systemd/user` 3 个、`/usr/local` 133 件 |
| T89 §4 引文 `Using OpenGL ES 3.2 Mesa 26.2.7` | ❌ **不一致（引文级）** | 实机是 `Mesa 26.2.7-1`（带 Debian 修订号，正是 T89 自己的关键点） |

**计数：一致 10 条 / 不一致 2 条 / 不可判 3 条**（逐条见 §1.3）。
**总判**：T88 与 T89 的**结论本身成立**（迁移确实完成、GPU 确实硬渲染），但有两类系统性问题：
① **判据面有三处失效**（V3 的进程判定式、V4 的 `dpkg -V` 对 divert 件失明、V5 未做真重启）——今天恰好结论正确，不能当作明天的门；
② **「偏差收敛」与「功能等价」两处口径被写小**：20 项自编补丁全部不在机（`strings` 全 0 命中）、gmobile elden 面板数据丢失、`/usr/local` 与 systemd user 层仍有非包件，报告未登记为功能回退。

---

## 1. 第一部分：设备侧逐条重跑（判据 → 实测 → 结论）

### 1.1 T88 V1–V5

#### V1 — 三个实际执行体都能被 dpkg 解释

判据（方案 §1）：`dpkg -S $(command -v phoc) $(readlink -f /usr/libexec/phosh) $(command -v phosh-osk-stevia)`

```console
# 实测（2026-12-02T21:32+08:00）
phoc=/usr/bin/phoc  phosh=/usr/libexec/phosh  osk=/usr/bin/phosh-osk-stevia
phoc: /usr/bin/phoc
phosh: /usr/libexec/phosh
phosh-osk-stevia: /usr/bin/phosh-osk-stevia
```

**结论：一致（直接证据，high）。** 三条全部归到 dpkg 包，且 `/usr/local` 三处旧覆盖件均已不存在：

```console
$ ls -l /usr/local/bin/phosh-osk-stevia /usr/local/share/applications/sm.puri.OSK0.desktop /usr/local/lib/phoc-ime-20261129
ls: cannot access '/usr/local/bin/phosh-osk-stevia': No such file or directory
ls: cannot access '/usr/local/share/applications/sm.puri.OSK0.desktop': No such file or directory
ls: cannot access '/usr/local/lib/phoc-ime-20261129': No such file or directory
```

版本面（`dpkg-query -W`）：`phoc 0.59.0-1` / `phosh 0.59.0-1+b1` / `phosh-osk-stevia 0.59.0-1` / `phosh-common 0.59.0-1` /
`phosh-tour 0.59.0-1` / `phosh-mobile-settings 0.59.0-1` / `libgmobile0 0.7.5-1` / `mesa-libgallium 26.2.7-1` / `libegl-mesa0 26.2.7-1`；
`/etc/debian_version = forky/sid`；内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（未动）——与声明逐条相符。

#### V2 — alternatives `Value` 指向 dpkg 件

```console
$ update-alternatives --query Phosh-OSK
Name: Phosh-OSK
Link: /usr/share/applications/sm.puri.OSK0.desktop
Slaves:
 Phosh-OSK.service /usr/lib/systemd/user/mobi.phosh.OSK.service
Status: auto
Best: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop
Value: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop

Alternative: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop
Priority: 30
Slaves:
 Phosh-OSK.service /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service

$ update-alternatives --get-selections | grep -i osk
Phosh-OSK                      auto     /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop

$ ls -l /usr/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service
lrwxrwxrwx 1 root root 27 Nov 15 00:05 /usr/share/applications/sm.puri.OSK0.desktop -> /etc/alternatives/Phosh-OSK
lrwxrwxrwx 1 root root 35 Nov 15 00:05 /usr/lib/systemd/user/mobi.phosh.OSK.service -> /etc/alternatives/Phosh-OSK.service
$ readlink -f /usr/lib/systemd/user/mobi.phosh.OSK.service
/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service
```

**结论：一致（直接证据，high）。** 与迁移前「Link 被实体文件顶掉、`Value` 指 `phosh-osk-stub`（prio 60）」（`…deviations…md` §3.2/§3.3）逐项相反，官方布局（prio 30 + slave）已落地。

#### V3 — OSK 只有一个启动者

```console
$ ps -eo pid,ppid,user:12,comm | grep -iE 'phoc|phosh|stevi' | grep -v grep
   1792    1285 xuqianhui10+ phoc
   2196    1507 xuqianhui10+ phosh
   2889    1507 xuqianhui10+ phosh-osk-stevi

$ ps -o pid,ppid,comm,args -p 1507
   1507       1 systemd         /usr/lib/systemd/systemd --user

$ cat /proc/2889/cgroup
0::/user.slice/user-1001.slice/user@1001.service/session.slice/mobi.phosh.OSK.service

$ systemctl --user status mobi.phosh.OSK.service   (as xuqianhui1001)
     Loaded: loaded (/usr/lib/systemd/user/mobi.phosh.OSK.service; alias)
     Active: active (running) since Wed 2026-12-02 20:57:58 CST; 34min ago
   Main PID: 2889 (phosh-osk-stevi)
     CGroup: /user.slice/user-1001.slice/user@1001.service/session.slice/mobi.phosh.OSK.service
             `-2889 /usr/bin/phosh-osk-stevia --allow-replacement
$ systemctl --user is-active mobi.phosh.OSK.service mobi.phosh.OSK.target mobi.phosh.Shell.service
active
active
active
```

旁证（为什么 gnome-session 不会成为第二个启动者）——alternatives 指向的 desktop 自身带 `X-GNOME-HiddenUnderSystemd`：

```console
$ grep -iE 'X-GNOME-Hidden|Exec=' /usr/share/applications/sm.puri.OSK0.desktop
Exec=/usr/bin/phosh-osk-stevia --allow-replacement
X-GNOME-HiddenUnderSystemd=true
```

**结论：实质一致（直接证据，high）——但声明的判定式失效。**
`ps -eo comm | grep -cx phosh-osk-stev` 实测 **= 0**（进程明明在）：

```console
$ ps -eo comm= | grep -i osk | cat -A
phosh-osk-stevi$
$ ps -eo comm | grep -cx phosh-osk-stev   → 0
$ pgrep -x phosh-osk-stev                 → rc=1（"pattern longer than 15 characters will result in zero matches"）
$ pgrep -x phosh-osk-stevia               → rc=1
$ pgrep -f 'phosh-osk-stevia --allow'     → 2889
```

`comm` 被截到 **15 字符**（`phosh-osk-stevi`），任何 14 字符的 `-x` 模式都恒假阴性 ⇒ T88 §4「判进程用 `grep -cx phosh-osk-stev`」与 `PITFALLS #818` 同款口径**在本机恒 0，判据空转**。正确写法：`grep -cx phosh-osk-stevi` 或 `pgrep -f 'phosh-osk-stevia --allow'`。

#### V4 — `dpkg -V` 对桌面栈无输出

```console
$ dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 phosh-common; echo rc=$?
rc=0
```

更强的独立证据（不经 dpkg 的校验语义，直接算 md5）：对 8 个包的 `md5sums` 逐件 `md5sum -c --quiet`：

```console
== phosh                     (…/phosh.md5sums)                     无输出=全过
== phoc                      无输出
== phosh-osk-stevia          无输出
== phosh-osk-stevia-common   无输出
== phosh-common              无输出
== phosh-mobile-settings     无输出
== phosh-tour                无输出
== libgmobile0               无输出
```

**结论：一致（直接证据 + 更强控制，high）。**

> **V4-注（重要，判据面缺陷）**：`dpkg -V` 对**本地 divert 件失明**，不能用它证明「没有文件被替换」。
> 实测三连：① 包记录 `caa6f17ae99000148af6779e96d46ca1  usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so`，实件 md5 = `20b5159af10ca91d8f511ec20f300060`（**不同**）；
> ② `dpkg -V mesa-libgallium` **无输出、rc=0**；③ `.dpkg-dist` 的 md5 = `caa6f17a…`（= 包记录值）⇒ dpkg 校验的是 divert **目标**，不是生效件。
> 对照：全盘 `dpkg -V` 唯一一条输出是 `??5?????? c /etc/greetd/config.toml`（conffile 改动）⇒ `dpkg -V` 本身工作正常，是 divert 让它沉默。
> **正确判据**：`md5sum -c --quiet /var/lib/dpkg/info/<pkg>[:arm64].md5sums`（实测对 `mesa-libgallium` 立刻报 `libgallium-26.2.7-1.so: FAILED`）。
> ⇒ `.pi/memory/MEMORY.md:88`「发现判据 = `dpkg --verify <pkg>` 见 `??5??????`」在「divert + 替换」这个**正是它要防的场景**里失效（见 §2 漂移 ①-12）。

#### V5 — 会话重启后无撞名

```console
$ journalctl -b --no-pager | grep -ci 'Name already'                       → 0
$ journalctl -b --no-pager | grep -ci 'sm.puri.OSK0.*already\|already.*sm.puri.OSK0' → 0
$ journalctl --user -b --no-pager | grep -ci 'Name already'                → 0
```

本 boot phoc 只起 1 次（`journalctl -b -t phoc | grep -c 'EGL driver name'` = 1），greetd 20:57:55 起、无 `start-limit`、`systemctl --failed` 空、`is-system-running = running`。

**结论：一致（弱检验，medium）。** 计数确为 0，但**审计按只读纪律没有重开会话**，声明的「会话重启后」这一步未被复现；本轮只覆盖「20:57:56 一次会话启动 + 之后一次锁/解锁周期」。

顺带查到一个**不是撞名但值得记账**的一次性时序现象（直接证据，影响未评估）：

```console
Dec 02 20:57:57 elden phosh[2196]: Unable to toggle OSK: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown:
  The name sm.puri.OSK0 was not provided by any .service files
Dec 02 20:57:57 elden systemd[1507]: Starting mobi.phosh.OSK.service …
Dec 02 20:57:58 elden systemd[1507]: Started mobi.phosh.OSK.service …
```

即：phosh 在 OSK unit 起来前先 toggle 了一次并报 ServiceUnknown，1 s 后 systemd 把它拉起。**这不违反「单启动者」**（没有任何 `Failed to acquire DBus name`、没有 5 次重启），但说明「phosh ↔ systemd 激活」之间有一次可观察的抢跑；是否要加 `mobi.phosh.OSK.target` 的 `Wants`/`After` 属 T88/P4 面，本审计不建议、不实施。

### 1.2 T89 五项重跑

| # | 判据 | 本轮实测（原始行） | 结论 |
|---|---|---|---|
| 1 | `journalctl -b -t phoc` 的 EGL driver / GL renderer | `[render/egl.c:376] EGL driver name: msm` · `[render/gles2/renderer.c:539] Using OpenGL ES 3.2 Mesa 26.2.7-1` · `[render/gles2/renderer.c:540] GL vendor: freedreno` · `[render/gles2/renderer.c:541] GL renderer: Adreno (TM) 830v1` | ✅ 一致（引文差 `-1`，见 §1.3-b） |
| 2 | `unsupported GPU id` 计数 | `unsupported GPU id → 0`；`is unsupported → 0`；`DRI2: failed to create → 0`；`libgallium-26.2.7-1.so → 0` | ✅ 一致 |
| 3 | 两 divert 件 sha256 | `d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096  libgallium-26.2.7-1.so`（24,773,816 B）· `3cc76405e37e416098e11e2b57c1c2283a4b6e62d9d15fd48c4740b0559571fb  libEGL_mesa.so.0.0.0`（464,552 B） | ✅ 与声明**逐字相同**（含字节数） |
| 4 | `apt-mark showhold` | `libegl-mesa0` / `mesa-libgallium`（2 件） | ✅ 一致 |
| 5 | divert 条数 | `dpkg-divert --list` 中仅 2 条 `local diversion`：`libEGL_mesa.so.0.0.0` / `libgallium-26.2.7-1.so`（其余 21 条全是发行版自带 usr-merge/luit/vim/dictionaries） | ✅ 一致 |
| 6 | 软合成已退出 | `/etc/elden-soft-render` 不存在；`ls /dev/dri` = `card0` + `renderD128`；`/usr/lib/aarch64-linux-gnu/gbm/dri_gbm.so` 解析到 `libgallium-26.2.7-1.so` | ✅ 一致 |
| 7 | `systemctl is-system-running` / `--failed` | `running` / `0 loaded units listed` | ✅ 一致 |

### 1.3 不一致 / 不可判明细（逐条）

**a. （不一致）T89 §5「当前本机偏差收敛到 2 条 divert + 2 件 hold」——口径过窄。**
mesa/桌面栈面确为 2 divert + 2 hold，但同机仍有非 dpkg 件（只读枚举，实测）：

```console
# /usr/lib/systemd/user 下非 dpkg 件（dpkg -S "no path found"）
droidloom-applications.service · droidloom-audio · droidloom-devices · droidloom-gpu
droidloom-recovery · droidloom.service · elden-vosk-bridge.service
mobi.phosh.OSK.service（= alternatives 链接，属预期）
# /etc/systemd/user 下非 dpkg 件
fcitx5.service · mobi.phosh.OSK.service.d/10-a11y.conf · elden-ime-focusd.service
# /usr/local 文件数
bin 33 · sbin 65 · lib 1 · libexec 6 · share 28   （合计 133，与 T88「设备工具全部保留」一致）
```

⇒ 声明应写成「**mesa 面**偏差 = 2 divert + 2 hold；桌面栈文件级覆盖 = 0（md5 全净）；**非包件仍在** `/usr/local`(133) 与 systemd user 层(11)」。（直接证据，high）

**b. （不一致）T89 §4 引文 `Using OpenGL ES 3.2 Mesa 26.2.7`** vs 实测 `Using OpenGL ES 3.2 Mesa 26.2.7-1`。
影响：T89 §3 第 3 点自己强调「`VERSION` 必须带 `-1`」，而贴的验收行恰好少了 `-1`，读者会以为验的是无修订号件。（直接证据，high；属引文级，判据本身不受影响）

**c. （不可判）「会话重启后无撞名」的真重启场景**——只读纪律下不可复现；建议下一轮由父代理在放行后做一次 `systemctl restart greetd` 并复跑同三条计数。（原因：写操作）

**d. （不可判）自编补丁全部下机后的**功能**影响**——事实层面已确认「补丁都不在机」，但「用户能不能感知」需要真手指/目视：

```console
$ strings /usr/bin/phoc | grep -ciE 'edge.swipe|edge_swipe'          → 0   （edge-swipe 返回手势补丁不在）
$ strings /usr/libexec/phosh | grep -ci 'elden-app-uninstall'         → 0   （appmenu 0002 不在）
$ strings /usr/bin/phosh-osk-stevia | grep -c 'completer-composes-by-itself' → 0（stevia 自组词补丁不在）
$ strings /usr/lib/aarch64-linux-gnu/libgmobile.so.0 | grep -ci elden → 0   （elden 面板数据丢失）
```
（`strings` 有假阳性/假阴性风险——`phosh` 里 `force-adaptive` 仍有 2 处命中、`phoc` 里 `input-popup` 3 处，都是上游/协议生成符号而非我们的补丁；本审计的结论只建立在 **md5 与包记录一致 ⇒ 文件确为 stock** 这条硬证据上，`strings` 仅作补充。）

**e. （不可判，但可反证一条仓内断言）中文输入链是否还能用。**
- 配置：`dconf dump /mobi/phosh/osk/` → `[completers] default='pipe'`、`[completers/pipe] command='/usr/local/bin/elden-pinyin-completer'`；该 helper 仍在（`/usr/local/bin/elden-pinyin-completer`，13,760 B，12-02 17:15）。
- **上游自带 pipe completer**：stock `phosh-osk-stevia 0.59.0-1` 二进制含 `PosCompleterPipe` / `../src/completers/pos-completer-pipe.c` / `Failed to spawn pipe` 等符号，且 `phosh-osk-stevia-common` 提供 `mobi.phosh.osk.gschema.xml:123` 的 `/mobi/phosh/osk/completers/pipe/` 与 `Completers.Pipe.command` 键。
- ⇒ `…deviations…md` §6「`pipe` 只在 0.59 树被我方补丁认」这句**被反证**（见 §3 矛盾项）。是否真能出中文候选仍需真手指（不可判）。

**f. （不可判）gmobile elden 面板数据的用户可见影响**——`libgmobile0 0.7.5-1` 官方件 `grep -ci elden` = 0（声明 §1 已预告「必须保留 divert 或等下一个 gmobile 发布」），实际该 divert 已随 P2 移除 ⇒ 圆角/挖孔几何回落默认。影响面（是否肉眼可辨）未测。

---

## 2. 第二部分：仓内文档口径漂移清单

扫描面与命令：

```sh
rg -n 'trixie|0\.46|0\.59\.0-elden1|/usr/local/lib/phoc|divert|phosh-osk-stub|pixman|软合成' \
   INDEX.md TASKS DEVICE RESOURCES RUNBOOK-BRINGUP .pi/memory PITFALLS
```
判据：**文档陈述 vs 本轮设备实测/仓内事实**。三类：① 必须改（会误导后续判断）② 可延后 ③ 历史记录不改（时间序条目）。
计数：**① 14 条 · ② 6 条 · ③ 3 条**（共 23 条）。

### 2.1 ① 必须改（14）

| # | 路径:行 | 现文 | 与事实的偏差 | 建议改法（不代改） |
|---|---|---|---|---|
| 1 | `INDEX.md:23`（§0 ③） | 「**新 T89**：GPU 走软合成 … 当前 `WLR_RENDERER=pixman` 可用，修法二选一见 T89」 | T89 21:00 已收口；实测 GL 硬渲染在跑、`/etc/elden-soft-render` 不存在 | 改成「T89 已收口：自编 mesa 26.2.7 + a830 chip id ⇒ GL = Adreno 830v1；软合成已退出」 |
| 2 | `DEVICE/README.md:37`（★现态行） | 「自编 Mesa `libgallium-26.1.6-1~bpo13+1.so` + `dpkg-divert` 2 处 + `apt-mark hold` 3 包」 | 现为 `libgallium-26.2.7-1.so`（自编，divert 2 处）+ hold **2** 件；且该行自称「压过下面全部」，杀伤力最大 | 更新 mesa 版本号与 hold 件数，并补 `forky/sid` |
| 3 | `DEVICE/README.md:70` | 「GPU 渲染 = Mesa 26.1.6（trixie-backports）`Adreno (TM) 830`」 | 现 `26.2.7-1` + `Adreno (TM) 830v1` | 同上口径，顺带把 `830` → `830v1`（vendor 名已含 `v1`） |
| 4 | `DEVICE/README.md:32` | 「设备侧命令口径（**现役 Debian 13 trixie 根**）」 | 现役 = `forky/sid`（Debian 14 testing） | 只改用头句版本口径；该行指向的 stale-command 审计结论仍有效 |
| 5 | `TASKS/NEXT.md:119`（T88 行） | 「**待用户裁 3 条**（长期基线 / 备份介质 / mesa hold）」+「余 = GPU（转 T89）」 | 三条均已裁并执行（接受 forky / 不做备份 / mesa 放开）；GPU 已结项 | 删「待裁 3 条」，余项改「P4 补丁分流 / P5 上游」 |
| 6 | `TASKS/next/README.md:41` | 「T88 🟡 … 余 = GPU（T89）/ P4 / P5」 | T89 已 ✅ | 余项去 GPU |
| 7 | `TASKS/next/T88.md:3-4`（表头状态） | 「余 = GPU（另立 `T89`）与 P4 补丁分流 / P5 上游」 | T89 已收口 | 同上（一行改动） |
| 8 | `TASKS/dim/D13.md`（+ `TASKS/NEXT.md:54`） | 边缘侧滑返回「手感已正常（用户确认）…余 = 动画 + 事件不透传」 | 在跑 phoc 是**官方 0.59 件**（md5 = 包记录；`strings edge.swipe` = 0）⇒ 该功能**当前不在机** | 行内加「★2026-12-02 P3 后该补丁不在机（T88 P4 待重落），功能暂缺」 |
| 9 | `TASKS/dim/D25.md:15,25`（+ `INDEX.md:23` 11-30 条目） | 应用网格长按菜单/卸载「已收口」，产物 sha `phosh 82c63535…` | 现 `/usr/libexec/phosh` 为 stock `0.59.0-1+b1`（md5 全净），`elden-app-uninstall` 0 命中 ⇒ 功能不在机 | 加「当前件 = 官方包，D25 功能待 P4 重落」 |
| 10 | `TASKS/dim/D3.md:7` | 「拼音可用（pipe completer…）；**phosh-osk-stub 单栈**」 | 现 OSK = 官方 `phosh-osk-stevia 0.59.0-1`（unit 名沿用 `mobi.phosh.OSK`）；pipe 是**上游自带**能力，不是我方补丁 | 改「stevia 单栈（alternatives）；pipe completer 上游自带，我方补的是自组词/布局」 |
| 11 | `PITFALLS/README.md:489`（#818） | 判据「OSK ppid 是 `gnome-session-b` 且 unit inactive」+「`grep -cx phosh-osk-stev`」 | 现官方布局下 ppid = `systemd --user`、unit active；且 15 字符 `comm` 使 14 字符 `-x` **恒 0** | 判据改为「ppid = `systemd --user` 且 `comm` 只有一个 `phosh-osk-stevi`」；进程匹配用 `grep -cx phosh-osk-stevi` |
| 12 | `.pi/memory/MEMORY.md:88` | 「发现判据 = `dpkg --verify <pkg>` 见 `??5??????`」 | 实测对 **divert + 替换** 件**失明**（`dpkg -V mesa-libgallium` 静默，而实件 md5 ≠ 包记录） | 改成「主判据 = `md5sum -c /var/lib/dpkg/info/<pkg>[:arm64].md5sums`；`dpkg -V` 只作旁证」 |
| 13 | `TASKS/next/T88.md:40`（§4 不变量） | 「判进程用 `grep -cx phosh-osk-stev`」 | 同上：15 字符截断 ⇒ 恒 0（实测 14 字符模式 rc=1、`pgrep -f` 才命中 2889） | 统一改成 `grep -cx phosh-osk-stevi` |
| 14 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:205,214,218` | 「`phosh-osk-stub` 必装：`RequiredComponents` 含 `sm.puri.OSK0`，缺它 = 黑底转圈」「三进程 … `phosh-osk-stub`」「`Unable to find required component` ⇒ 装 `phosh-osk-stub`」 | forky 上应装 **`phosh-osk-stevia`**（stub 被 `Breaks/Replaces` 赶走）；进程名是 `phosh-osk-stevi` | 三处把包名换成 `phosh-osk-stevia`，并注「`sm.puri.OSK0` 由 alternatives 的 slave 提供」 |

### 2.2 ② 可延后（6）

| # | 路径:行 | 现文 | 偏差 | 建议 |
|---|---|---|---|---|
| 15 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:35,229-240`（S12） | 「Mesa 26.1.6（trixie-backports）= Adreno 830」+ `apt-get -t trixie-backports …` 配方 | 现基线 = forky `mesa 26.2.7-1` **+ 1 行 a830 chip-id 补丁**（T89）；bpo 26.1.6 在本机需自编且同样拒 chip id | S12 加「forky 分支」小节，指向 T89 |
| 16 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:43` | 「现态 **1253 包**」 | 实测 `dpkg -l ^ii` = **2030**、`dpkg --get-selections` = **2035** | 改成现查值或删数字 |
| 17 | `RESOURCES/README.md:461-464,495` | `scripts/build-phoc046-trixie.sh`、`sysroot-trixie.*`、`sysroot-add-droidloom-deps.sh` 等「trixie arm64」口径 | 设备根已 forky（glibc 2.43）；phoc 0.46 已无在跑消费者 | 加一句「sysroot 仍 trixie（低 glibc 兼容），设备根已 forky」 |
| 18 | `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:38` | F 项判据含 `dpkg-divert --list \| grep phoc` | 现无 phoc divert（P2 已移除） | 判据改成 `grep -c 'local diversion'` = 2 且指向 mesa 两件 |
| 19 | `INDEX.md:23`（§0 ①） | 「验收 V1–V5 全绿 … `dpkg -V` 空」 | 结论没错，但该判据对 divert 件失明（§1 V4-注） | 括号补「（V4 以 `md5sum -c` 复核）」 |
| 20 | `.pi/memory/MEMORY.md:91` | 电源键不熄屏修法 = `patches/phoc-output-power-20261114/` + `scripts/{phoc,phosh}-install.sh` | 该补丁当前**不在机**（stock phoc/phosh）⇒ 若症状复发会误判「修法已上」 | 加「★2026-12-02 起该件不在机（T88 P3），复现先查 `strings` 特征串」 |

### 2.3 ③ 历史记录不改（3）

| # | 路径:行 | 说明 |
|---|---|---|
| 21 | `TASKS/next/T88.md:32`（§3 决策 3） | 「mesa hold 放开 —— … 暂用 pixman 软合成」是 19:4x 的决策记录；按时间序保留，最多加「（21:00 由 T89 解决）」 |
| 22 | `INDEX.md:23` 内 11-30/11-29 各时间戳条目（D25/D13 收口、Mesa `8c22510e…`、`e561c4f5…` 等） | 时间序叙事，**不改**（对应的「现态」漂移已在 ①-8/①-9 处理） |
| 23 | `PITFALLS/README.md:490-491`（#819/#820）、`archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` §6 执行记录 | 与本轮实测一致（#819 两硬门、#820 soname），无需改 |

### 2.4 覆盖缺口（非漂移，登记备查）

- `TASKS/README.md` §0（进度总览）**没有任何 T88/T89 行**——它只记 G1/G2/G3 计数，任务状态在各章节文件与 `TASKS/next/README.md`。不是错，但「forky 基线」这种改全栈的事件在总入口无痕。
- `archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` **没有一节登记「P3 之后 20 项自编补丁全部下机」的后果清单**：`…deviations…md` §6 已把「纯发行版会丢什么」列全，迁移后应回指该表并标「当前正处在该状态」。

---

## 3. 矛盾与缺证（不自行调和，只登记）

1. **`…deviations…md` §6 vs 实测**：前者称「`pipe` 只在 0.59 树被我方补丁认」；实测 stock `phosh-osk-stevia 0.59.0-1` 内含 `pos-completer-pipe.c` 符号，且 `phosh-osk-stevia-common` 的 gschema 有 `/mobi/phosh/osk/completers/pipe/` 与 `Completers.Pipe.command`，dconf 也已指向 `/usr/local/bin/elden-pinyin-completer` ⇒ **上游自带 pipe**。两说不可同时成立，倾向实测（但 §6 作者当时是否指「pipe + 自组词」组合语义，需原作者确认）。
2. **`dpkg -V` 的语义**：`…deviations…md` §4.1 曾用 `dpkg -V phosh-osk-stub` → `missing …dpkg-dist` 作为判据（有效），但同一工具对「divert 生效件」静默（本次实测）⇒ 该工具在本仓既被当「缺失探测」又被当「篡改探测」，两种用法可靠性不同，文档未区分。
3. **T88 声称「OSK 父进程 = systemd --user（不再是 gnome-session）」**与 `phosh.session` 的 `RequiredComponents` 仍含 `sm.puri.OSK0`（未改）并存——两者不冲突（靠 desktop 的 `X-GNOME-HiddenUnderSystemd=true` 抑制），但文档从未写出这个**抑制机制**，读者按 `RequiredComponents` 会误判「仍是双路径」。
4. **缺证**：`greetd` 侧 20:57:57 那次 `Unable to toggle OSK: ServiceUnknown` 是否每次开机必现——本 boot 只有一次会话启动，样本 1，未做重复开机（写操作）。

---

## 4. 复现命令（全部只读，可直接粘）

```sh
cd <repo>; LOCK_WAIT=900 S_TIMEOUT=180 scripts/device-ctl ssh '<cmd>'

# V1
dpkg -S "$(command -v phoc)" "$(readlink -f /usr/libexec/phosh)" "$(command -v phosh-osk-stevia)"
# V2
update-alternatives --query Phosh-OSK; ls -l /usr/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service
# V3（注意 15 字符截断，别用 14 字符模式）
ps -eo pid,ppid,user:12,comm | grep -iE 'phoc|phosh|stevi'; ps -o pid,ppid,comm,args -p $(pgrep -f 'phosh-osk-stevia --allow')
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user status mobi.phosh.OSK.service
# V4（两条都要跑：dpkg -V 会漏 divert 件）
dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 phosh-common
for p in phosh phoc phosh-osk-stevia phosh-osk-stevia-common phosh-common phosh-mobile-settings phosh-tour libgmobile0; do
  md5sum -c --quiet /var/lib/dpkg/info/$p.md5sums 2>/dev/null || md5sum -c --quiet /var/lib/dpkg/info/$p:arm64.md5sums; done
# V5
journalctl -b | grep -ci 'Name already'; journalctl --user -b | grep -ci 'Name already'
# T89
journalctl -b -t phoc | grep -E 'EGL driver|GL renderer|GL vendor|Using OpenGL'
journalctl -b | grep -c 'unsupported GPU id'
sha256sum /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0
apt-mark showhold; dpkg-divert --list | grep 'local diversion'
ls -l /etc/elden-soft-render; ls /dev/dri
# 非包件枚举（支撑「偏差收敛」口径）
for f in /usr/lib/systemd/user/*.service; do case "$(dpkg -S "$f" 2>&1)" in *"no path found"*) echo "$f";; esac; done
find /usr/local -type f | wc -l
```

---

## 5. 残余风险

- **V5 未做真会话重启**（只读约束）⇒ 「重启后 0 撞名」属**间接支持**，不是复现。补做代价 = 一次 `systemctl restart greetd`（会踢掉当前会话），须父代理放行并接受桌面中断。
- **`strings` 判补丁的固有噪声**：本报告凡涉及「补丁是否在机」的硬结论一律以 **md5 = 包记录** 为依据；`strings` 只作方向性旁证（已举出 `force-adaptive`/`input-popup` 两处假阳性）。
- **功能回退的用户可见面未测**（中文候选、侧滑返回、应用网格菜单、震动、gmobile 圆角）——四项都属「补丁下机」的下游，需真手指；这四项**不在** T88 的 V1–V5 判据面内，是本轮审计暴露的最大**判据盲区**。
- 本审计只跑了 `trixie→forky` 后的**单次开机**（20:57 起，21:32 审计）；跨重启稳定性（尤其 OSK 激活时序、GMU/GPU 首绘）未覆盖。
