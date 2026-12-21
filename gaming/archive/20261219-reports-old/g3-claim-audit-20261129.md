# G3 说法核实（Alpine 期残留判定）— 2026-11-29 · lane D（只读）

> 待核说法 = `README.md:62` 与 `TASKS/README.md:17`（§0 G3 行）：
> 「G3 x86 模拟 PoC ✅ / Steam 登录界面 ✅：Box64+Wine PoC 成功；官方 ARM64 Steam 客户端 2026-10-28 起到登录界面，**截图判据 10-29 闭环**；Steam 游戏端到端未上机。」
> 本 lane 全程只读（`read`/`grep`/`ls`/`sha256sum` + `timeout -k 5 ssh -o BatchMode=yes`），**除本文件外未改任何文件**、未 commit、未写设备、未重启。

## 0. 结论表（一句话裁决）

| # | 子结论 | 裁决 | 依据（一句话） |
|---|---|---|---|
| A | **Box64+Wine PoC 当时成功** | ✅ **仍成立（历史事实）** | `archive/topics/WIN-X86-POC-2026-10-02.md:1-19`（Alpine musl 1.2.6 + `7.2.0-debug`，notepad 出窗口 + PNG 在盘） |
| B | **PoC 环境仍可用/可复现** | ❌ **已失效（Alpine 期残留）** | 设备上 `/root/glibc-rootfs`、`box64`、`wine`、amd64 foreign arch **全部不存在**；仓内 `pkgs-x86/` 亦不存在；Debian 根上从未复跑 |
| C | **官方 ARM64 Steam 起到登录界面（2026-10-28）** | ✅ **仍成立（已证，但环境已消失）** | `WaitingForCredentials - OK` ×4、`BrowserReady`、`xdotool` 原始输出窗口 id 与几何交叉印证；SIGSEGV 全库 0 命中 |
| D | **Steam 登录界面「窗口截图」判据** | ❌ **从未闭环** | artifacts 内 **0 张 PNG**；唯一 10-29 grim 成功图属**别的 lane**（容器相机）且**只含 Phosh 状态栏** |
| E | 「**截图判据 10-29 闭环**」这句话 | ❌ **是后文改写/挪用的产物，不是事实** | 10-29 lane 纯主机无 ssh；同日审计 `audit-20261029-crossdoc.md:271` D4 仍把它列为**需设备待办**；措辞 11-10 才进入 `README.md` |
| F | 报告内设备基线数字（94 G/`vk172`/forky-sid） | ⚠️ **已过期** | 今日实测：`190G/29G/154G`、`7.3.6-debug-vk189-suspend-ga6726a2def8f #4`、**Debian 13 trixie** |
| G | Steam 端到端（图形/音频/性能） | ⬜ **未上机**（说法正确） | 与三份文档一致，无反证 |

**一句话总裁**：用户的怀疑成立一半——**「PoC ✅」是 Alpine 期事实且环境已不存在**；**「Steam 登录界面 ✅」是 Debian sid 期事实、日志级已证**；但**「截图判据 10-29 闭环」这条限定语是虚假闭环，应删**。

## 1. 判据矩阵（期望 / 实测 / PASS-FAIL / 证据）

### 1.1 PoC 那半的环境血统

| 项 | 期望 | 实测 | 判定 |
|---|---|---|---|
| PoC 宿主发行版/内核 | Alpine 期 | `archive/topics/WIN-X86-POC-2026-10-02.md:4` 逐字：「宿主 **Alpine musl 1.2.6** + Phosh，mainline `7.2.0-debug`」；PoC 在 `/root/glibc-rootfs`（Ubuntu 24.04 arm64, glibc 2.39）`:14` | **PASS（确为 Alpine 期）** |
| PoC 日期 | 2026-10-02 | 文件名/标题 = 2026-10-02；PNG `archive/topics/WIN-X86-POC-notepad.png` 32 530 B，sha256 `b84265a3…5d6a42` | PASS |
| `/root/glibc-rootfs` 在位 | 若在 → 可复现 | `ls: 无法访问 '/root/glibc-rootfs': 没有那个文件或目录` | **FAIL（不存在）** |
| box64 在位 | 若在 → 可复现 | `/usr/local/bin/box64`、`/usr/bin/box64`、`/usr/lib/box64` 均无；`command -v box64` 空；`dpkg -l \| grep -iE 'box64\|wine\|steam'` **0 行** | **FAIL** |
| wine 在位 | 同上 | `/usr/lib/wine` 无；`command -v wine wine64` 空；`dpkg --print-foreign-architectures` **空**（PoC 需 `amd64`） | **FAIL** |
| 是否在 Debian 根上复跑过 | 若有 → 说法可保留 | 全仓 `grep -rn box64 reports/` 仅 `g3-steam-20261028.md`（记「不存在」）与调研类；**无 Debian 期 PoC 复现报告** | **FAIL** |

⇒ 根因链闭合：`INDEX.md:487` 记宿主 rootfs 方向 **Alpine → Debian/Mobian 于 2026-10-26 用户定**，而 `archive/20261219-reports-old/g3-steam-20261028.md:47-50` 已自证 10-28 开工时三件皆缺 ⇒ **PoC 环境随 rootfs 切换消失，比 Steam 那批还早，且从未重建**。

### 1.2 Steam 登录界面那半（判据自洽 + 日志支撑）

| 项 | 期望 | 实测 | 判定 |
|---|---|---|---|
| §0 主表 vs §0b | 主表已回填 | `g3-steam-20261028.md:13-16` **四行仍写「待填」**，回填只写在追加节 §0b（`:18-27`），主表原文未动 | ⚠️ **形式不自洽**（结论正确但台账两态并存） |
| `WaitingForCredentials` | 有原始行 | `artifacts/…/steamlogs/steamui_login.txt:4/8/12/16`（19:37:46、21:29:22、21:37:14、21:47:55，各带 `Client version: 1792618285`）sha256 `af7db927…74de4` | **PASS** |
| `BrowserReady` | 有原始行 | `steamui_html.txt:12/26/39/52`（四轮各有 `CreateResponse`→`BrowserReady`→`GetDesiredSteamUIWindows: 1 windows`→`PopupHTMLWindow`）sha256 `3f0090ad…129854` | **PASS** |
| 窗口 700×440 | 有原始工具输出 | `shots/xwininfo-run2-t60.txt:13` `0x2200037 "Sign in to Steam" … 700x440+32+32` — **但该文件头 `:1-3` 自述是「终端回抄」，非设备原始落盘**；旁证 `shots/xdotool-t60.txt:1-3` `Window 35651639 … Geometry: 700x440`，**`0x2200037` = 35 651 639 精确同窗** ⇒ 原始输出可独立支撑 | **PASS（经交叉印证；单看 xwininfo 那份属回抄件）** |
| 进程存活 ≥60 s ×3 | 与 §6 表一致 | `samples.txt:31` 末次 `t=301 steam=1 webhelper=7`；`samples2.txt:29` `t=141`；`samples3.txt` **仅到 `t=60`**；但 `rerun{,2,3}.stderr` 首末时间戳给出 **302 / 142 / 132 s** 实测寿命 | **PASS（≥60 s 三轮成立）**；⚠️ §6 表 run1「**311 s**」在 artifacts 中最多只能核到 **302 s**（`Shutdown` 时刻） |
| 0 SIGSEGV | 全 0 | `grep -rniE "sigsegv\|segmentation\|core dumped" reports/artifacts/g3-steam-20261028/` → **0 命中**（独立复跑） | **PASS** |
| §0b「grim **5/5** 失败（`no supported format found`）」 | 归因准确 | `grim.err:1-3` = `runuser: user xuqianhui does not exist`（**用户名拼错，根本没执行到 grim**），`grim.err:4-5` + `grim3.err:1` = `no supported format found`（**全库仅 3 行**），`grim2.err:1-2` = weston 无 screencopy ⇒ 8 次尝试、**3 种不同原因** | ⚠️ **归因夸大**（应写「8 次尝试 0 成功：3 次用户名错、3 次输出未启用、2 次合成器无协议」） |
| 「窗口截图」子判据 | — | 目录内 **无任何 PNG**；`shots/x.xwd` = **0 字节**（`xwd` 未装） | **FAIL（未证实）** — 与报告自身 `:25` 一致 |

### 1.3 「截图判据 10-29 闭环」= 已闭环 还是 被改写？

| 证据 | 内容 | 含义 |
|---|---|---|
| `TASKS/sessions/2026-10-29-G3截图路径.md:4` | 「lane `g3-steam-shots`（**纯主机任务：全程无 ssh / adb / fastboot，未碰设备**）」 | 10-29 **没人上机**，物理上不可能闭环 |
| 同文件 `:10` | 「【处置 2026-11-05】已并入 TASKS §0 G3 行（**截图为 dpms=On 下 `grim` 出图**）」 | 闭环说法的来源 |
| `ca925ce53`（10-29）版 `TASKS/README.md:17` | 「**截图判据 2026-10-29 已可闭环** … 当前 `dpms=On` 下 **`grim` 一次成功出图**（`reports/artifacts/c5-u7-l1d-shot-20261029.png`）」 | 当时口径是「**已可**闭环」（前提已满足），且证据是**借来的图** |
| `archive/20261219-reports-old/c5-u7-gralloc-device-20261028.md:316` | 该 PNG（32 325 B，sha256 `ecc10755…ad60b2`）「`grim` 成功，但**屏幕只有 Phosh 状态栏**，App 窗口未上屏 ⇒ **不能当预览证据**」 | 借用图与 Steam 无关、**自评为无效证据** |
| `archive/20261219-reports-old/audit-20261029-crossdoc.md:271` | D4「**G3 Steam：登录界面真截图闭环**」列在 **§3.1 需要设备** 待办表内 | **同日自家审计判它未闭环**（同仓自相矛盾） |
| `git log -S"截图判据 10-29 闭环" -- README.md` | 命中 **`37799f93d`（2026-11-10）**；`ca925ce53`（10-29）的 `README.md:61` 还是「PoC ✅ / Steam 端到端未上机」 | 「已可闭环 + 借用 PNG」→「**10-29 闭环**」的升级发生在 **11-10**，晚 12 天且**丢了指针** |

⇒ **裁决：从未闭环，属「被后文改写」**。被改写成的两样东西：① 10-29 的「输出点亮条件已满足」（真）；② 11-29 `patches-userland/phoc-ime-popup-20261129/TESTPLAN.md:18` 的 **T8 screencopy 不回归**用例（同一 PITFALLS #464 血统，但测的是 phoc 补丁回归，**不是 Steam 窗口**）。Steam 登录窗口截图**至今 0 张**。

### 1.4 当前可复现性（今日只读实测）

| 项 | 实测（2026-11-29 21:10） | 影响 |
|---|---|---|
| 内核 / 发行版 | `7.3.6-debug-vk189-suspend-ga6726a2def8f #4 SMP PREEMPT aarch64` / `Debian GNU/Linux 13 (trixie)` | 与 10-28 记录（`7.3.0-rc7-…vk172` / forky-sid）**不同代** |
| `/` 容量 | `/dev/sda17 190G 29G 154G 16%` | 报告 `:22/:87` 的「94G/15G/74G 17%」已过期（`resize2fs` 2026-11-19） |
| Steam 客户端 | `/root/steam-home`、`/root/g3-steam`、`/tmp/g3-steam`、`/root/g3-shots`、`/root/.steam`、`/usr/bin/steam` **全部不存在**；`find / -maxdepth 4 -iname '*steam*'` 仅命中 `/etc/apparmor.d/steam`（属 `apparmor` 包，2025-04-10，无关）；`dpkg -l \| grep -i steam` **0** | **今天不可复现** |
| 截图能力 | `grim` 在位、**`xwd` 现已安装**（F2 自然消除）；`/tmp/*.png` 有 11-29 20:05–20:58 的 9 张（97 KB–1.4 MB，uid 1001）⇒ grim 能力正常 | F2 已消 |
| DRM 输出 | `dpms=Off`、`enabled=disabled`（本次采样时刻；backlight=1024） | **F1 前置条件当前又不成立**（与 #464 同签名；非 Steam 问题） |
| apt 源 | `mirrors.ustc.edu.cn/debian trixie …`（sid 源已撤） | 10-28 的离线 feed/包清单需按 trixie 重算 |

**今天重跑「到登录界面」判据需几步、缺什么**（估算，本 lane 未上机执行）：
1. 重新取 Steam manifest **967 MB / 279 条**（`archive/20261219-reports-old/g3-steam-20261028.md:76` 的 `steam_client_steamdeck_stable_linuxarm64`；版本号 1792618285 已过期需现查）+ steamrt3c runtime **52 469 712 B**（tag 亦需现查）；
2. 用 `reports/artifacts/g3-steam-20261028/{fetch.py,bootstrap.sh,steam-up.sh,run-steam.sh}`（**四件仍在仓，可复用**）重建 `/root/g3-steam` 本地 feed（原 65 文件全丢）；
3. 起嵌套 weston（`--xwayland`，本仓 weston 16 **无 `screenshooter.so`、不实现 screencopy** ⇒ 截图必须走宿主 phoc 侧）；
4. **点亮 DRM 输出**（`dpms=On`/`enabled=enabled`，见 #464 定式）后用宿主 `grim`（现在 `xwd` 也装了，多一条降级路）；
5. 复核 `SetLoginState` + `xdotool getwindowgeometry`。
⇒ **约 5 步、首次约 1 GB 外网下载**；缺件 = Steam manifest/runtime/本地 feed（全需重下）+ 输出点亮；**不缺** = 脚本与判据方法。
⚠️ 该环境消失**在任何 disk-cleanup 报告里都无登记**（唯一相关 = `archive/20261219-reports-old/tablet-offload-plan-20261030.md:233` G8「可回收 `/root/steam-home 3.3 G` … 总管裁定归属后清理」）⇒ 删除时间与执行者**不可考**。

## 2. 建议改法（逐文件逐行；**本 lane 不改**，仅供父落地）

| 文件:行 | 现状（摘） | 问题 | 建议新措辞 |
|---|---|---|---|
| `README.md:62` | 「Box64 + Wine PoC 成功；官方 ARM64 Steam 客户端 2026-10-28 起到登录界面（实测证据 …），**截图判据 10-29 闭环**；Steam 游戏端到端…未上机」 | ①PoC 未标 Alpine 期且环境已不存在 ②「截图判据 10-29 闭环」**是虚假闭环** | 「**（Alpine 期，2026-10-02，宿主 Alpine musl 1.2.6 / 内核 `7.2.0-debug`）** Box64+Wine PoC **当时**跑通；**该环境（`/root/glibc-rootfs`+box64+wine）随 Alpine→Debian rootfs 切换已消失，Debian 根未复现**。官方 **ARM64 原生** Steam 客户端 **2026-10-28 在 Debian forky/sid、内核 `7.3.0-rc7-…vk172`** 起到登录界面 = **已证**（`SetLoginState: WaitingForCredentials` ×4、CEF `BrowserReady`、`xdotool` 窗口 `0x2200037 700x440`、3 轮寿命 302/142/132 s、0 SIGSEGV，证据 `archive/20261219-reports-old/g3-steam-20261028.md` §0b/§5–§8）。**窗口截图判据 = 未证实（10-29 从未闭环，被 11-10 措辞误升级为「闭环」；审计 `archive/20261219-reports-old/g3-claim-audit-20261129.md`）**。Steam 端到端（图形/音频/性能）= **未上机**。**客户端已于 2026-11-xx 前从设备清除 ⇒ 当前不可复现**（重建 5 步 ≈1 GB，见审计 §1.4）。 |
| `TASKS/README.md:17`（§0 G3 行） | 「2（Box64+Wine PoC；官方 ARM64 Steam 客户端起到登录界面，2026-10-28 设备实测 3/3，证据 …）… PoC ✅ / **Steam 登录界面 ✅**」 | 无血统限定；「3/3」易误读（实为 **3 轮 Steam 运行**，非 PoC）；两枚 ✅ 均未分级 | 「2（**①Alpine 期 Box64+Wine PoC（2026-10-02，环境已不存在、Debian 未复现）**；②**Debian sid 期**官方 ARM64 Steam 起到登录界面（2026-10-28，**3 轮运行** `WaitingForCredentials` 全过 = **已证**，**窗口截图 = 未证实**，**客户端已从设备删除 = 现不可复现**），证据 `archive/20261219-reports-old/g3-steam-20261028.md` + 审计 `archive/20261219-reports-old/g3-claim-audit-20261129.md`）」；末格：「PoC ✅（历史/环境失效） / Steam 登录界面 ✅ **日志级已证**（截图未证实）」 |
| `TASKS/dim/D8.md:7` | 现状一句「官方 ARM64 Steam **已到**登录界面；Box64+Wine PoC **通**」（现在时） | 现在时 ⇒ 读作「今天在机可跑」，与设备实况相反 | 「Debian sid 期 Steam **曾到**登录界面（日志级已证；截图未证实，**设备侧物料已清空**）；Box64+Wine PoC 为 **Alpine 期**成果，环境已不存在」；开放项前置补一条「**D8-0：环境重建（manifest+runtime ≈1 GB + 本地 feed + 点亮 DRM 输出）**」 |
| `DEVICE/README.md:404` | 「x86 转译 chroot（Ubuntu base + Wine prefix）10–15 GB ｜ `pkgs-x86/`，PoC 已跑通」 | `pkgs-x86/` **仓内不存在**；chroot 设备上不存在 | 「x86 转译 chroot **需重灌** 10–15 GB ｜ 依据：Alpine 期 PoC 已跑通但**环境已清空**（`/root/glibc-rootfs`、`pkgs-x86/` 均不在），重建脚本 = `scripts/win-x86-{rootfs,run}.sh`（在仓）」 |
| `archive/20261219-reports-old/g3-steam-20261028.md:13-16` | 四行「待填」 | 与 §0b 两态并存，读者只看 §0 会判「未做」 | 每行「待填」→「**见 §0b**」（不改结论，仅指路） |
| `archive/20261219-reports-old/g3-steam-20261028.md:25` | 「`grim` **5/5 失败**（`no supported format found`）」 | 归因夸大：8 次尝试 3 种原因，其中 3 次是**用户名拼错没跑到 grim** | 「截图 **8 次尝试 0 成功**：`runuser` 用户名错 3（拼 `xuqianhui`，实为 `xuqianhui1001`）、`no supported format found` **3**（输出 `enabled=disabled`/`dpms=Off`）、嵌套 weston 无 screencopy 2（`grim2.err`）＋ `weston-screenshooter` 挂死、`xwd` 未装致 `x.xwd`=0 B」 |
| `archive/20261219-reports-old/g3-steam-20261028.md:149` | run1「**311 s**」 | artifacts 最多核到 302 s（`Shutdown`）/301 s（末次采样） | 「**≈302 s**（`rerun.stderr` 21:29:17→21:34:19 `Shutdown`；`timeout` 于其后 kill）」 |
| `archive/20261219-reports-old/g3-steam-20261028.md:36-38` | 内核 `7.3.0-rc7-…vk172` / forky-sid / `94G 15G 74G` | 未标「历史基线」 | 加一行注「**历史基线（2026-10-28）**；2026-11-29 现测：`7.3.6-debug-vk189` / Debian 13 trixie / `190G 29G 154G`」 |
| `TASKS/sessions/2026-10-29-G3截图路径.md:10` | 「【处置 2026-11-05】已并入 TASKS §0 G3 行（截图为 dpms=On 下 `grim` 出图）」 | 用他 lane 的**自评无效** PNG 充当 Steam 截图闭环 | 追加一行更正「【更正 2026-11-29】该 PNG 属 c5/u7 容器相机 lane 且**只含 Phosh 状态栏**（`archive/20261219-reports-old/c5-u7-gralloc-device-20261028.md:316` 自评「不能当预览证据」）⇒ **Steam 登录窗口截图仍未闭环**；同日审计 `archive/20261219-reports-old/audit-20261029-crossdoc.md:271` D4 亦列其为需设备待办」 |
| `archive/topics/WIN-X86-POC-2026-10-02.md:4` 后 | 无时效抬头 | archive 仍被 `TASKS §0`/`D8` 当 ✅ 指针引用 | 抬头加一行「> ⚠️ **时效（2026-11-29 核）**：宿主为 **Alpine 期**；`/root/glibc-rootfs`、box64、wine 在设备上**已不存在**，`pkgs-x86/` 不在仓；**Debian 根未复现**。本文件仅作历史证据。」 |
| `reports/README.md:102` | 「\`g3\` \| 2 \| \`g3-steam-screenshot-paths-20261029.md\`」 | 索引计数未含本审计 | 计数 2→3，条目补 `g3-claim-audit-20261129.md`（并建议在 `:1210` 段加一行摘要） |
| 可选（历史快照，**默认不改**） | `archive/20261219-reports-old/best-state-and-gap-20261122.md:150`「PoC 与登录界面已过」、`archive/20261219-reports-old/task-inventory-20261107.md:15`「Steam 登录界面已达成」 | 现在时易误读 | 如需，仅加尾注「（环境已于 11 月前从设备清除，见 `archive/20261219-reports-old/g3-claim-audit-20261129.md`）」 |
| **不改** | `archive/20261219-reports-old/audit-20261029-crossdoc.md:157`、`archive/20261219-reports-old/audit-20261029-pending-consistency.md:52`、`TASKS/sessions/2026-10-28-G3-Steam首批.md`、`PITFALLS/sessions/128-…md`（#464） | 均为历史审计/正确结论 | 保持原样（`PITFALLS #464` 表述与本次实测完全一致，**是本链最可信的一份**） |

## 3. 复现命令（只读，可直接粘）

```sh
cd /home/xuqianhui/y700-elden

# 判据 1：PoC 血统 + 环境在位性
sed -n '1,20p' archive/topics/WIN-X86-POC-2026-10-02.md          # :4 = Alpine musl 1.2.6 / 7.2.0-debug
timeout -k 5 30 ssh -o BatchMode=yes root@192.168.7.1 \
  'uname -r; head -3 /etc/os-release; ls -d /root/glibc-rootfs; ls -l /usr/local/bin/box64 /usr/bin/box64;
   command -v box64 wine wine64 steam; dpkg --print-foreign-architectures;
   dpkg -l | grep -icE "box64|wine|steam"'                       # 期望：三件皆无 / foreign 空 / 0 包

# 判据 2：判据自洽 + 日志支撑（行号见 §1.2）
sed -n '13,27p' archive/20261219-reports-old/g3-steam-20261028.md                     # §0 四行「待填」vs §0b 回填
grep -n "WaitingForCredentials\|Client version" reports/artifacts/g3-steam-20261028/l3b-device-20261028/steamlogs/steamui_login.txt
grep -n "BrowserReady\|Started webhelper\|PopupHTMLWindow" reports/artifacts/g3-steam-20261028/l3b-device-20261028/steamlogs/steamui_html.txt
sed -n '1,16p' reports/artifacts/g3-steam-20261028/l3b-device-20261028/shots/xwininfo-run2-t60.txt   # 注意 :1-3 自述「回抄」
cat reports/artifacts/g3-steam-20261028/l3b-device-20261028/shots/xdotool-t60.txt                    # 35651639 == 0x2200037
python3 -c "print(int('2200037',16)==35651639)"                  # True ⇒ 原始输出独立印证 700x440
grep -rniE "sigsegv|segmentation|core dumped" reports/artifacts/g3-steam-20261028/ ; echo rc=$?      # 期望 rc=1（0 命中）
for f in rerun rerun2 rerun3; do echo $f $(sed -n '2p;$p' reports/artifacts/g3-steam-20261028/l3b-device-20261028/$f.stderr); done  # 302/142/132 s
cat reports/artifacts/g3-steam-20261028/l3b-device-20261028/grim*.err                               # 8 行 3 种原因

# 判据 3：10-29 闭环的真伪
sed -n '4p;10p' TASKS/sessions/2026-10-29-G3截图路径.md            # 纯主机 lane / 「截图为 grim 出图」处置
git show ca925ce53:TASKS/README.md | sed -n '17p' | cut -c1-900   # 当时口径「已可闭环」+ 借图指针
git log --format="%h %ad %s" --date=short -S"截图判据 10-29 闭环" -- README.md   # 唯一命中 37799f93d（11-10）
sed -n '316p' archive/20261219-reports-old/c5-u7-gralloc-device-20261028.md            # 借图自评「不能当预览证据」
sed -n '271p' archive/20261219-reports-old/audit-20261029-crossdoc.md                  # 同日 D4 仍列为「需要设备」待办
sha256sum reports/artifacts/c5-u7-l1d-shot-20261029.png archive/topics/WIN-X86-POC-notepad.png

# 判据 4：今日可复现性
timeout -k 5 25 ssh -o BatchMode=yes root@192.168.7.1 \
  'ls -d /root/steam-home /root/g3-steam /tmp/g3-steam /root/g3-shots /root/.steam /usr/bin/steam 2>&1;
   df -h / | tail -1; cat /sys/class/drm/card0-DSI-1/{dpms,enabled}; command -v grim xwd;
   find / -maxdepth 4 -iname "*steam*" -not -path "/proc/*" -not -path "/sys/*" 2>/dev/null'

# 判据 5：漂移面
grep -rn "Steam\|Box64\|box64\|x86 转译" README.md TASKS/README.md TASKS/dim/D8.md DEVICE/README.md reports/README.md PROGRESS.md | cut -c1-240
```

## 4. 残余风险 / 未证实项

1. **`xwininfo-run2-t60.txt` 是终端回抄件**（`:1-3` 自述，原始设备文件被 run#3 覆盖）。700×440 已由 `xdotool-t60.txt` 原始输出交叉印证（window id 精确相等），但「容器 764×504 / 子窗链 / 13 children」**只有回抄件**这一份证据。
2. **删除无登记**：`/root/steam-home`、`/root/g3-steam`、`/tmp/g3-steam`、`/root/g3-shots` 的删除时间与执行者在任何 disk-cleanup 报告中都查不到（仅 `tablet-offload-plan-20261030.md:233` 提过意向）⇒ 无法排除是某次 rootfs 重装/刷机顺带清掉。
3. **今日 DPMS 仍是 `Off`/`disabled`**：F1 前置条件今天不成立，故「现在跑一次 grim 就能补上 Steam 截图」这一步**未验证**（本 lane 只读，未点亮输出、未起 Steam）。
4. **FEX/box64 层、真登录（F5 门户）、音频**：与 10-28 报告一致，全部**未上机**，本次未改变状态。
5. 本审计未上机重跑 Steam 判据，因此**不能排除**「重建环境后 3/3 仍成立」；只证「今天不可原地复现」。
