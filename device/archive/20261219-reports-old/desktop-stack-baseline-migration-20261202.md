# 桌面栈基线对齐：分阶段迁移方案（2026-12-02，未动设备）

> 背景：上游 phosh 维护者 guidog 两次把我们的桌面栈问题归到「基线」上
> （stevia `#128` → *"See how this is handled in Mobian and BengalOS"*；
> phosh `#1329` → *"base your work either on plain Debian's meta packages, Mobian (mutable) or BengalOS (immutable)"*）。
> 用户 2026-12-02 裁决：**先把设备基线对齐到官方包，再谈上游**。
> 本方案只给动作与判据，**不含任何已执行的设备写操作**。配套事实：
> `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md`（本机偏离全表）、
> `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md`（三边打包口径：**Mobian 自有仓 60 包无 phosh/phoc/stevia，
> `mobian-phosh` 只是 `Depends: phosh-full`；BengalOS = Debian forky + `deb.phosh.mobi/nightly`（`forky-nightly`）+ mkosi 不可变镜像**）、
> `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md`（上游原话与处置）。

## 0. 一句话结论

**本机偏离的根因不是「打了补丁」，而是「跑的是比 trixie 新一代的桌面栈、却是自编件」。**
Debian **testing/unstable 已经整包提供同一套 0.59**
（`phosh 0.59.0-1`、`phoc 0.59.0-1`、`phosh-osk-stevia 0.59.0-1`、`phosh-tour 0.59.0-1`、
`phosh-mobile-settings 0.59.0-1`、`libgmobile0 0.7.5-1`、元包 `phosh-core/phosh-full 57.1`），
所以**正确解法不是降级到 trixie 的 0.46，而是把用户态整体切到 Debian `testing`（forky）**，
让「在跑的东西」全部可被 `dpkg -S` 解释。代价与收益的硬数字：

| 路径 | 动作 | 包数 / 下载 | 关键连带 | 结论 |
|---|---|---|---|---|
| **A 全量切 forky**（推荐） | `apt dist-upgrade -t forky` | **1784 包 / 1103 MiB 下载 / 13 删除** | libc6 2.41→2.43、python3.13→3.14、glib 2.84→2.90 | 一次性、可整盘回滚；0.59 全栈官方化 |
| B 定向混装（只装桌面栈） | `apt install -t forky phosh phoc …` | **208 包 / 未测下载** | **仍要升 libc6→2.43、python3.14、glib 2.90**，且删 `phosh-osk-stub`、`libgnome-rr-4-2t64` 等 7 件 | **否决**：这不是「定向」，是半升级，比 A 更危险也更省不了事 |
| C 留 trixie 只修 OSK（P1） | 只做 alternatives 对齐 | 0 包 | 仍与自编 0.59 混跑 ⇒ guidog 关心的问题不消失 | 仅作 A 的前置小步，不作为终点 |
| D 退回 trixie 官方 0.46 | 卸自编件 + 降级 | 大 | 丢 20+ 项功能（`…deviations…md` §6 全表） | 不采纳（功能回退不可接受） |

数字出处（本机只读实测，沙箱在设备 `/tmp` 内，不动系统状态）：

```sh
# Debian 侧版本（官方 madison 服务，主机侧）
curl -s "https://api.ftp-master.debian.org/madison?package=phosh&table=all"      # testing/unstable 0.59.0-1
# 同理 phoc / phosh-osk-stevia / phosh-tour / phosh-mobile-settings / libgmobile0 / phosh-core
# 设备侧沙箱试算（Dir:: 全部指向 /tmp/forky-sim，只读 /var/lib/dpkg/status）
sh /tmp/forky-sim5.sh     # → Inst 1784 / Remv 13 / rc=0（A）
sh /tmp/forky-size.sh     # → A 下载 1103 MiB；B Inst 208 且含 libc6 2.43
```

## 1. 目标与验收判据（先定口径，防自欺）

迁移完成 = 下面 5 条**全部**成立（每条都能用一条命令判）：

| # | 判据 | 命令 | 现状 |
|---|---|---|---|
| V1 | 三个实际执行体都能被 dpkg 解释 | `dpkg -S $(command -v phoc) $(readlink -f /usr/libexec/phosh) $(command -v phosh-osk-stevia)` | ❌ 全部不能 |
| V2 | alternatives 的 `Value` 指向 dpkg 件 | `update-alternatives --query Phosh-OSK` | ❌ Link 被实体文件顶掉 |
| V3 | OSK 只有一个启动者 | `ps -eo comm \| grep -cx phosh-osk-stev` 与 `systemctl --user is-active mobi.phosh.OSK.service` 一致（1 或 0+unit，不允许两者同时成立） | ❌ 双路径并存（`PITFALLS #818`） |
| V4 | `dpkg -V` 对桌面栈无输出 | `dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0` | ❌ 5 处 modified/missing |
| V5 | 会话重启后无撞名 | `journalctl --user -b --since -5min \| grep -c 'sm.puri.OSK0.*already\|Name already'`= 0 | — |

**另外保留的偏离（允许，需登记白名单）**：内核（自编 boot.img）、`/usr/local` 的 elden 设备工具、
gmobile 的 elden 面板数据（上游 `!131` 已 merge 2026-11-30T14:52Z，但 forky `libgmobile0 0.7.5-1` 的二进制内嵌 40 个面板里
**没有任何 Lenovo 条目**，实测 `grep -ci elden` = 0 ⇒ 必须保留 divert 或等下一个 gmobile 发布）。

## 2. 阶段划分（每阶段独立可回滚；P2 之前设备保持可用）

### P0 — 冻结与备份（无风险，~30–60 min）

**动什么**
1. 记当前态：`uname -r`、`apt-mark showhold`、`dpkg-divert --list`、`/usr/local` 清单、`sha256sum` 关键件
   （命令见 `…deviations…md` §7，可直接复制）。
2. 备份三份：
   - **A. rootfs 全量**（唯一能整盘回滚的东西）：
     - 首选 = 外置 USB SSD：`rsync -aHAX --numeric-ids --one-file-system / /mnt/usb/rootfs-trixie-$(date -u +%Y%m%d)/`
       （排除 `/proc /sys /dev /run /tmp /var/cache/apt`；估 ≈34 GB）；
     - 若无外置盘：`tar --xattrs --acls -I 'zstd -1 -T0' -cf /var/backups/rootfs-trixie-$(date -u +%Y%m%d).tar.zst /`
       同排除项（**不用 xz**：设备上 xz 高负载且慢，本仓禁在平板上做大编译同理）。
   - **B. dpkg 选择集**：`dpkg --get-selections > /var/backups/selections-trixie-$(date -u +%Y%m%d).txt`；
     `apt-mark showmanual > /var/backups/manual-trixie.txt`；`cp /etc/apt/sources.list* /var/backups/`。
   - **C. 桌面栈二进制**：`/usr/local/bin/phosh-osk-stevia`、`/usr/local/lib/phoc-ime-20261129/`、
     `/usr/libexec/phosh`、`libphosh-0.45.so.0`、`libgmobile.so.0`（含 `.dpkg-dist`）各一份到 `/root/baseline-backup-<ts>/`。
3. 确认启动面不依赖 rootfs 内内核：`cat /proc/cmdline`、boot.img 在仓内已留档（`DEVICE/README.md`）。

**丢什么补丁**：无。
**验证**：`du -sh` 备份目录；`zstd -t`/`rsync --dry-run` 复核；`dpkg --get-selections | wc -l` = 1788+。
**回滚**：不涉及。

### P1 — OSK 单启动者（最小步、与选哪条路线无关；~10 min + 一次重登）

这是 guidog 点名那个 issue 的正解，**必须先做**：发行版里 `Phosh-OSK` alternatives 只有一个 provider 生效，
我们却同时留下 `/usr/local/share/applications/sm.puri.OSK0.desktop` 与
`/usr/lib/systemd/user/mobi.phosh.OSK.service` 两条路径（`PITFALLS #818` 的成因）。

**动什么**（脚本已备 `tools/stevia-osk-alternatives-align.sh`，默认 dry-run；已按三边实测结果改过）：
```sh
apt-get purge phosh-osk-stub          # 对齐 Debian：forky 的 stevia 用 Breaks/Replaces 赶走 stub(prio 60)
tools/stevia-osk-alternatives-align.sh --apply
#   = 备份 → 把我们的 desktop/unit 装成 /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.{desktop,service}
#     → **腾位**（/usr/share/applications/sm.puri.OSK0.desktop 与 /usr/lib/systemd/user/mobi.phosh.OSK.service
#        若为实体文件则备份后删掉：它们是 alternatives 的 Link / slave 目标路径）
#     → alternatives install prio **30**（与 Debian forky 同值）+ slave → 删 /usr/local 压盖件
```
**丢什么补丁**：none（只改安装布局，二进制不动）。
**验证**：`update-alternatives --query Phosh-OSK` 的 `Value` = `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`；
`readlink -f` 两个 Link 都指向它，且 `/usr/lib/systemd/user/mobi.phosh.OSK.service` 必须是**符号链接**
（本机现状是手写实体文件、`dpkg -S` 无归属）；
`ps -eo pid,ppid,comm | grep -i stevi` 只有一个进程且 ppid = `gnome-session-b`；重登一次后 V3/V5 成立。
**回滚**：`tools/stevia-osk-alternatives-align.sh --rollback`（把 alternatives 移除、`--auto`、
从 `/root/osk-align-latest/` 放回两份 `/usr/local` 件）。
**风险**：`PITFALLS #818` —— 动 OSK 前**不要** `systemctl --user start mobi.phosh.OSK.service`；
`comm` 截断 15 字符 ⇒ 判进程用 `grep -cx phosh-osk-stev` 或 `ps -eo args`，`pkill -x phosh-osk-stevia` 永不命中。

### P2 — 用户态切 Debian testing（forky）（唯一大动作；~1–2 h）

**前置**：P0 完成（备份可校验）、P1 完成（OSK 已单路径）、设备电量 >50% 且接着电源。

**动什么**
1. 加源（`/etc/apt/sources.list.d/forky.list`，**保留 trixie 源**）：
   ```
   deb https://mirrors.ustc.edu.cn/debian forky main contrib non-free
   ```
2. 先 `apt update`，然后**按包逐个放行 hold**（`/etc/apt/preferences.d/`）：
   - **继续 hold**：`linux-image-*`/`linux-headers-*`（不存在则无所谓）、以及内核相关 DKMS 若被牵动；
   - **放开**：`phoc`、`phosh`、`phosh-common`、`phosh-osk-stub`（**将被删除**）、`libgmobile0`、
     `mesa-*`/`libegl-mesa0`/`libgl1-mesa-dri`/`mesa-libgallium`/`mesa-vulkan-drivers`
     （沙箱试算里 4 件 mesa hold 会挡住 dist-upgrade；forky 的 mesa 与本机 GPU 驱动配套性需在 P2 后用
     `scripts/qemu-full-chain-smoke.sh` + 上机 `glxinfo -B`/`vblank_mode` 复测）。
3. 执行：`apt-get -t forky dist-upgrade --allow-change-held-packages --allow-downgrades`
   （**允许降级**必须给：我们的 `-elden1` 版本号高于 Debian 的 `-1`，否则 apt 认为「已是最新」而不换）。
4. 装元包：`apt-get -t forky install phosh-core`（元包会带入整套 0.59，含 `gnome-control-center` 等 Recommends；
   若只需最小面可 `--no-install-recommends`，但要记清丢哪些）。

**丢什么补丁**（在跑件里，纯 Debian 包不含；**P4 逐条裁决「重打 / 上游 / 放弃」**）

| 组件 | 丢的本地补丁（目录） | Debian 包里有吗 |
|---|---|---|
| phosh | `phosh-reclaim-20261128/000{1,2}`（sensor-proxy 重启后旋转 reclaim）、`0002-phosh-report-supported-scale.patch`、`phosh-appmenu-20261130/000{1,2}`（标记移动应用 / 无 gnome-software 卸载） | 无（`phosh-reclaim 0002` 对应上游 `!2005`，**在飞未合**） |
| phoc | `phoc-edge-swipe-20261128`（返回手势）、`phoc-gesture-20261129/000{1,2}`（`!828` 回移 + 拖拽补偿）、`upstream/phoc-output-honor-any-mode.patch`、`phoc-osk-versiongate-20261111`、`phoc-ime-popup-20261129/000{1,2,3}`（`zwp_input_popup_surface_v2`） | 无（`input-popup` 上游 `#77` 自 2019 open） |
| OSK（stevia） | `stevia-059-20261129/`（layout 0002/0003/0004/0006/0007、rime 0005/0006/0007、po/0005、0000 编环境） | 无 |
| pms | `pms-apps-panel-20261201/0001`（Apps 面板）+ phosh059 schema-id 适配 | 无 |
| gmobile | `lenovo,elden.json` 面板数据 | 无（`libgmobile.so.0` 内嵌 40 个面板无 Lenovo，实测 `grep -ci elden` = 0） |

> **一条需澄清的“看上去像已合”证据**：forky `phoc_0.59.0-1` 的二进制里能搜到 `get_input_popup_surface`，
> 但那只是 wlroots 的 `input-method-unstable-v2` 协议**代码生成符号**（本仓 `build/sync-phoc-20261129` 的 `v0.59.0` tag 上
> `git grep -c input_popup v0.59.0 -- src` = 0），**不等于 phoc 实现了 input-popup 渲染**。
> 所以 `phoc-ime-popup-20261129` 三枚 P2 后仍需重打/上游，MR 不被“已经实现”作废。

**验证**：`dpkg -l phosh phoc phosh-osk-stevia | tail -3` 版本 = `0.59.0-1(+b1)`；`dpkg -V` 上述 6 件**无输出**；
`systemctl --user` 三 unit 状态；重登后 V1–V5 全绿；`/usr/local/lib/phoc-ime-20261129` 不再被 `ps` 使用。
**回滚**（两级）：
- 级 1（快）：`dpkg --set-selections < /var/backups/selections-trixie-*.txt && apt-get dselect-upgrade`
  + 恢复 `sources.list*` + 卸载 forky 源（**不保证**完全回去，仅应急）；
- 级 2（确定）：从 P0 的 rootfs 备份整盘恢复（`rsync -aHAX --delete` 回到 `/`，或解 tar）。
  ⇒ **P0 的备份是这条路线的唯一保险，未校验备份不许进 P2。**

**风险**：forky 是滚动 devel suite（包会继续变）；`libc6 2.43` + `python3.14` 升上去后**不能**再单包回 trixie。

### P3 — 清掉旧覆盖层（P2 之后；每条都要先 `dpkg -S` 确认无主）

**动什么**
1. 移除 `/usr/bin/phoc` wrapper（divert 恢复）：`dpkg-divert --rename --remove /usr/bin/phoc` 后 `apt install --reinstall phoc`；
2. `libgmobile` divert：若 P4 判定「保留 elden 面板」，则**继续 divert**并在白名单登记；否则 `--remove` + reinstall；
3. `phosh-osk-stub`：P2 已由 apt 删除；确认 `/usr/bin/phosh-osk-stub*` 与 `.bak-*` 一并清掉；
4. 删 `/usr/local` 里已被官方包含的桌面栈件（stevia 二进制/schema/locale/desktop），**保留**设备工具白名单：
   `/usr/local/bin/{elden-pinyin-completer,elden-kbd-settings,…}`、`/usr/local/sbin/elden-*`（65 件）、
   `/usr/local/libexec/elden/`、`hexagonrpcd-*`、`uinput-*`；
5. 记录最终白名单文件：`packaging/elden-userland/WHITELIST.md`（新建，一条一个理由）。

**丢什么补丁**：同 P2 表（此处只是把覆盖层文件删干净）。
**验证**：`grep -c elden /usr/lib/aarch64-linux-gnu/libgmobile.so.0`（>0 或走 divert 说明）；
`dpkg -S` 覆盖 `/usr/bin/phoc`、`/usr/share/applications/sm.puri.OSK0.desktop`、
`/usr/lib/systemd/user/mobi.phosh.OSK.service` 三个路径全部命中包；
`find /usr/local -maxdepth 3 -type f | wc -l` 落到白名单数。
**回滚**：白名单文件的反向（每删的文件都在 P0 的 C 备份里）。

### P4 — 补丁分流裁决（纯文档 + 可选小重打；每件单独判）

对 P2 表里每一件，三选一，**逐件留一行台账**（写进 `TASKS/next/T88.md`）：
1. **上游**：已经是上游在飞系列（`phoc ime-popup` → `#77` MR、`phosh-reclaim 0002` → `!2005`）⇒ 等；
2. **本机重打**：真机独有且短小（`phoc-osk-versiongate`、stevia layout 5 件、gmobile 面板）⇒
   以 `.deb`（`dpkg-buildpackage`）或 `dpkg-divert` 形式落 **`packaging/elden-userland`**，不再散装 `/usr/local`；
3. **放弃**：上游明确不做（如 `phosh-appmenu 0002` 的 `elden-app-uninstall` 兜底）⇒ 记「放弃 + 理由」。

**验证**：每件都有「在上游哪一版 / 重打到哪个包 / 放弃理由」三者之一。
**回滚**：不适用（文档阶段）。

### P5 — 复现与上游动作（迁移完成后才做）

1. 在**新基线**上复现 phoc `input-popup` 缺口（`archive/20261219-reports-old/phoc-text-input-relay-source-audit-20261202.md` 的判据链），
   记录版本号（`phosh 0.59.0-1`/`phoc 0.59.0-1`）⇒ 这时才 push `input-popup` 分支、开 MR（`Closes: #77`）。
2. phosh `#1329`：**tour 本来就装着**（`phosh-tour 0.46.0-1`，unit enabled，`run-once` 由 2026-12-02 16:00:03 那次开机后 4 s 生成），
   我方在 `#1329` 说「镜像里没装 tour」是**错的**（更正草稿 = `archive/20261219-reports-old/gitlab-guidog-replies-20261202.md` 附录 B，待批）。
   余下只需验证 **0.46 的 tour 内容是否覆盖 0.59 的手势**，按结果回一句即可。
3. phosh `#1165`（旋转按钮）：只有 P4 把最小实现重打上机后才回帖，且必须按 guidog 四条要求（独立 layer surface /
   不用 tilt 阈值 / 无 gsettings / 有测试）重写 —— 现在不回。
4. phosh `!2005`：CI 已绿（`1bf5c18a`），迁移后用新基线重跑一次 pipeline 即可。

**验收口径**：每条的「回帖/MR」都先呈用户全文（项目硬线）。

## 3. 顺序、时间与依赖

```
P0 备份(30–60m) ──► P1 OSK 单启动者(10m+重登) ──► P2 forky dist-upgrade(1–2h) ──► P3 清覆盖层(30m)
                                                        │
                                                        └──► P4 补丁分流(文档，可并行) ──► P5 上游动作
```
- P1 与 P2 之间**不插入**其它设备写动作（P1 后必须重登验证一次，再进 P2）。
- P2 是唯一不可「单包回退」的阶段 ⇒ 只能靠 P0 备份。
- 全程每步用 `timeout -k 5 N ssh …`；设备侧脚本整文件 `scp` 到 `/tmp` 再 `sh`。

## 4. 待确认（需要用户裁的只有三条）

1. **接受 Debian `testing`（forky）作为长期基线吗？** 备选 = 留在 trixie + 只做 P1（功能与上游面都维持现状）。
2. **P2 的备份介质**：外置 USB SSD（首选）还是 zstd tar 到 `/var/backups`（≈34 GB，设备上 ~1 h）。
3. **mesa 4 件 hold 放开**：forky 的 mesa 会替换本机现用件，需在上机后复测 GPU/触摸渲染
   （`glxinfo -B`、`scripts/qemu-full-chain-smoke.sh`、UI 三态截图）；不接受就在 P2 里 `apt-mark hold` 并将 mesa 留在 trixie
   （代价 = 混装 mesa，需逐包确认 ABI 不冲突）。

## 5. 与上游的关系（一句话）

迁移完成前**不发任何上游内容**（含已备好的 phoc MR 与 `sm8250-widgets` 撤件信以外的回帖）；
迁移完成后 #1329/#128 按「已按建议对齐」自然收口，#1165 需按新要求重写，phoc `#77` MR 用新基线版本号复现后再提。

---

## 6. 执行记录（2026-12-02 19:40–20:15 CST，用户放行 A/B/C 后实做）

**用户裁决**：A 接受 Debian testing（forky）；B 不需要备份（平板无用户数据）；C mesa hold 放开。
另：**Linux 上游暂不发信**（有至少两位维护者对我们一天多次改稿表达不适，改为先建本地测试方案）⇒ 本方案的 P5 全部顺延，
`sm8250-widgets` 撤件信与 `#1329` 更正信**都不发**。

### 6.1 实际做了什么（按时间序，命令可复跑）

| 步 | 动作 | 结果 |
|---|---|---|
| 1 | `/tmp/pre-forky.sh`：记录 `dpkg --get-selections`/holds/diverts/alternatives + 备份 10 个将被腾位的文件 + 整个 phoc 私有 bundle（49 MB → `/root/pre-forky/<ts>/`） | 1783 个包的 selections 已存 |
| 2 | 移除 6 条本地 divert（`/usr/bin/phoc`、`libgmobile.so.0`、`phosh-osk-stub`、`libvulkan_freedreno.so`、`libgallium-26.1.6-…so`、`libEGL_mesa.so.0.0.0`） | `.dpkg-dist` 已归位；`/usr/bin/phoc` 回到 0.46 原件 |
| 3 | 腾位 OSK：删 `/usr/share/applications/sm.puri.OSK0.desktop`（实体文件顶掉了 alternatives Link）、`/usr/lib/systemd/user/mobi.phosh.OSK.service`（手写 unit）、`/usr/local/share/applications/sm.puri.OSK0.desktop`（遮蔽件） | `update-alternatives --query Phosh-OSK` 变「无候选项」（正常：包还没装） |
| 4 | 加 `forky` 源（保留 trixie），`apt-mark unhold` 9 件 | 候选版本切到 0.59.0-1 / libc6 2.43 |
| 5 | `apt-get -t forky install phosh=0.59.0-1+b1 phosh-common phoc phosh-osk-stevia phosh-tour phosh-mobile-settings xdg-desktop-portal-phosh libgmobile0=0.7.5-1 phosh-osk-stub-` | 208 包；**两处 dpkg 冲突**（见 6.3）→ 修复后 rc=0 |
| 6 | `apt-get dist-upgrade --allow-downgrades` | 1784 包 → 0 待升级；**greetd 配置失败**（见 6.3）→ 修 `/` 属主后 rc=0 |
| 7 | P3 清理：移走 `/usr/local/bin/phosh-osk-stevia`、`/usr/local/lib/phoc-ime-20261129`、`phoc059`、3 个 `/usr/local` 下的 gschema（`mobi.phosh.osk.*` / `mobi.phosh.phoc`），重编 schema | 设备工具（33 bin / 65 sbin / 6 libexec / completer）全部保留 |
| 8 | `systemctl reboot` | 首次开机：greetd start-limit-hit（EGL 起不来，见 6.4）→ `touch /etc/elden-soft-render` 后桌面起来 |
| 9 | `grim` 截图 | 锁屏正常（时钟/日期中文/顶栏/「向上滑动以解锁」），`/tmp/forky-desktop.png` |

### 6.2 验收 V1–V5（全绿）

```console
# V1 dpkg -S
/usr/bin/phoc                 phoc: /usr/bin/phoc
/usr/libexec/phosh            phosh: /usr/libexec/phosh
/usr/bin/phosh-osk-stevia     phosh-osk-stevia: /usr/bin/phosh-osk-stevia
# V2
Value: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop
/usr/lib/systemd/user/mobi.phosh.OSK.service -> /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service
# V3 单启动者：OSK 的父进程 = systemd --user（不是 gnome-session），unit active
 6976  6230 phosh-osk-stevi        # 6230 = /usr/lib/systemd/systemd --user
mobi.phosh.OSK.service   loaded active running
# V4 dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0  → 无输出
# V5 journalctl -b | grep -ci "Name already|already.*sm.puri.OSK0" → 0
```

版本：`phosh 0.59.0-1+b1` / `phoc 0.59.0-1` / `phosh-osk-stevia 0.59.0-1` / `phosh-common 0.59.0-1` /
`phosh-tour 0.59.0-1` / `phosh-mobile-settings 0.59.0-1` / `libgmobile0 0.7.5-1` / `mesa 26.2.7-1`；`/etc/debian_version` = `forky/sid`；内核未动（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）。

**这一步就是 guidog 两次点名的东西**：OSK 现在只有一条启动路径，且它是 **Debian 打包的 alternatives slave**，
不是我们手写的 desktop + 手写 unit。

### 6.3 两个升级期意外（都已修，写进 `PITFALLS #819`）

1. **`.mo` 文件归属冲突**：`libpms-1.0-common` 想覆盖 `/usr/share/locale/be/LC_MESSAGES/phosh-mobile-settings.mo`，
   该文件当时归我们的 `phosh-mobile-settings 0.55.0-elden1` 所有 ⇒ dpkg `--unpack` 失败、64 个包半配置。
   修法 = 让 apt 继续（`apt-get -f install`）把新包解开后再重试，`pfs-common` 同理（`xdg-desktop-portal-phosh 0.59.0-0elden1` 拥有 `pfs.mo`）。
   **根因** = 我们历史上用「文件级覆盖 + 同包多份 .mo」的方式打包，Debian 把 .mo 拆进了 `-common` 包。
2. **`/` 属主是 uid 1000** ⇒ `greetd` postinst 报 `Detected unsafe path transition / (owned by 1000) → /var (owned by root)`
   并 exit 73，`greetd` 停在 half-configured。修法 = `chown root:root /`（775 权限不变）。
   这条早就以「droidloom 根目录 owner 1000 导致 setup 失败」的形式出现过一次，这次是它第二次咬人。

### 6.4 GPU：曾走软件合成，**已于 2026-12-02 21:00 解决**（详见 `TASKS/next/T89.md`）

- 现象：`phoc` 起不来（`[EGL] DRI2: failed to create screen`；`TU: device (chip_id = E844050001, gpu_id = 0) is unsupported`）
  ⇒ greetd 5 次重启后 `start-limit-hit`，屏上黑底转圈。`touch /etc/elden-soft-render` 后 pixman 合成，桌面正常但慢。
- 根因（实测）：**内核侧把这块 GPU 报成 chip id `0x44050001`，Mesa 只认 `0x44050000`**。
  我们自己的树 `build/elden-tree/drivers/gpu/drm/msm/adreno/a8xx_catalog.c:1535` 有 `ADRENO_CHIP_IDS(0x44050001)`，
  `adreno_gpu.h:617` 还有专门判 `== 0x44050001` 的 helper；`build/daily`（未打该补丁）是 `0x44050000`。
- 已验证无效的两条捷径：forky 的 mesa 26.2.7 与 trixie-bpo 的 26.1.6 **都**拒这个 id（bpo 那组 8 个包试过、已回滚到 forky 版）。
  即「换 mesa 版本」不解决，必须给 Mesa 的 a8xx device table 加 `0x44050001`（本地 2 行补丁）**或**反过来让内核报 `…0000`。
- **解决（T89）**：自编 forky `mesa 26.2.7`（device table 加 1 行 + `VERSION=26.2.7-1`），只替换 `libgallium-26.2.7-1.so` 与 `libEGL_mesa.so.0.0.0` 两件
   ⇒ `GL renderer: Adreno (TM) 830v1`，`/etc/elden-soft-render` 已删。当前本机偏差收敛到 **2 条 divert + 2 件 hold**（mesa 两件）。
- 旧结论（历史）：GPU 恢复 = 独立任务 **T89**（重编 mesa 或调内核 chip id）。
  这一条与「基线对齐」正交：**它在迁移前也需要自编 mesa**（`/opt/mesa-a830` + `elden-mesa-eglfix` divert），不是 forky 造成的。

### 6.5 回滚信息（现成）

- 备份：`/root/pre-forky/<UTC 时间戳>/`（latest 符号链接指向它）——
  `selections.txt` / `holds.txt` / `diverts.txt` / `alternatives.txt` / `packages.txt` / `files/…`（10 件）/ `removed/…`（P3 移走的）/ `phoc-bundle/`。
- 版本回退不用备份：`apt-get install -y <pkg>=<v> --allow-downgrades`（trixie 源仍在 `/etc/apt/sources.list`）。
- 会话级回滚：删 `/etc/elden-soft-render` 恢复 GPU 路径（在 T89 修好之前会黑屏，慎用）。
