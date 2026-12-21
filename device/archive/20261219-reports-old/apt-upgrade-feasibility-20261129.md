# 板子 apt upgrade 可行性（设备侧只读评估，2026-11-29）

> lane = 设备侧只读评估；硬约束全程零写入（不 install/upgrade/remove、不 dpkg -i、不改 sources、不动 hold/divert、不重启）。
> 设备 = `ssh root@192.168.7.1`（TB322FC，Debian 13 trixie arm64，自编内核 7.3.6-debug-vk189-suspend）。
> 设备锁 `scripts/device-lock.sh` 已持有；原始输出逐条落盘 `reports/artifacts/apt-upgrade-feasibility-20261129/`（step1–step7 共 14 份 log，每个数字可指回）。

## 0. 数字结论（三行）

1. **裁决：可行（带 2 个条件，见 §4 前置）** —— 三份全量 dry-run（`-s upgrade` / `-s dist-upgrade` / `-s full-upgrade`）在设备现态全部 **exit 0，99 升 / 0 新 / 0 删 / 0 暂缓**，互相完全一致（step4a/step4bc log）；安全源 dry-run **exit 0，93 升 / 0 新 / 0 删**（step4d-security-full log）。`archive/20261219-reports-old/phosh-upgrade-decision-20261129.md` 记录的「`apt-get install -s` = exit 100 / 12 条 Breaks / aptitude 首解 66 删」**在现态不再复现**——因为 wave #4 批次已上机：`gnome-settings-daemon` 已是本地 `49.1-0elden1`、phosh 已是本地 `0.59.0-elden1`（step1 快照 + step5-policy log），旧冲突源已消。
2. 99 包清单里**没有** phosh/phoc/phosh-osk-stub/libgmobile/Mesa 五件套、没有 gnome-session/gnome-settings-daemon、没有 linux-image（只有 `linux-libc-dev` 头文件包）；命中 droidloom 依赖的只有 `libc6`（2.41-12+deb13u4→u5，同 ABI 点版本）与 `libexpat1`（2.8.3→2.9.0，同 soname）（step4a Inst 清单 + step5-droidloom-owners2 log）。
3. 两个条件：①设备 sources **没有 trixie-security 行**（step2-network log），任何安全更新档执行前必须先加一行——这是本评估发现的唯一必须写入动作；②根分区 = **ext4 /dev/sda17**（step1），无 btrfs snapshot/LVM，**没有原子回滚手段**，回滚只能靠 dpkg 重装旧 deb 或整机镜像。

## 1. 现状快照（只读，step1-snapshot.log）

| 项 | 现值 | 命令 |
|---|---|---|
| 已装包 | 1662 | `dpkg -l \| grep -c '^ii'` |
| hold | `libgmobile0` `phoc` `phosh-osk-stub`（dpkg 状态 `hi`） | `apt-mark showhold` |
| dpkg --audit | 空，rc=0 | `dpkg --audit` |
| 桌面栈版本 | phosh **0.59.0-elden1**（本地件，未 hold）/ phosh-common 0.59.0-elden1 / phoc **0.46.0-1**（hold+divert）/ phosh-osk-stub **0.46.0-1**（hold+divert；实际在跑的是 `/usr/local/bin/phosh-osk-stevia --allow-replacement`）/ libgmobile0 **0.3.1-1**（hold+divert） | `dpkg -l \| grep …` |
| Mesa | `libegl-mesa0`/`libgl1-mesa-dri`/`libglx-mesa0`/`mesa-libgallium`/`mesa-vulkan-drivers` 全 **26.1.6-1~bpo13+1**；`libegl1-mesa-dev` 仍是 25.0.7-2+deb13u1（dev 包没跟） | 同上 |
| GNOME | `gnome-session-bin` 48.0-1+deb13u1 / `gnome-settings-daemon` **49.1-0elden1**（本地件） | 同上 |
| 本地 divert | 3 处与我们相关：`/usr/bin/phoc→phoc.dpkg-dist`（by `elden-phoc-override`）、`/usr/bin/phosh-osk-stub→…dpkg-dist`、`/usr/lib/aarch64-linux-gnu/libgmobile.so.0→…dpkg-dist`；其余 20 处全是发行版自带 usr-merge/dictionaries 转移 | `dpkg-divert --list` |
| 根分区 | **ext4** /dev/sda17，190 G 已用 29 G（16%），/var 同分区 | `findmnt -no FSTYPE,SOURCE /`；`df -h / /var` |
| apt 缓存 | archives 里 **1419** 个旧 .deb（潜在回滚物料） | `find /var/cache/apt/archives -name '*.deb' \| wc -l` |
| 源 | `trixie main` + `trixie-backports main`（USTC）+ mozilla（deb822）；**无 trixie-security**；preferences.d 只有 mozilla pin 1000 | `cat /etc/apt/sources.list*` |
| lists | 34 项，含 trixie/trixie-backports/mozilla，无 security | `ls /var/lib/apt/lists \| wc -l` |
| 桌面健康基线 | phoc 进程 =1（#652 判据①）、greetd active、droidloom user 服务 active；屏幕处于熄屏（`bl_power=4`/`dpms=Off`/`enabled=disabled`，step5-dpms.log）⇒ 本轮 grim 抓帧失败属熄屏预期，非合成器故障（#735/#368 口径）；**grim >60 KB 阴性对照留待执行窗口亮屏重取** | `pgrep -c phoc`；`systemctl is-active greetd` |

**原子回滚判断：无**。ext4、无 btrfs、无 LVM、无 snapper ⇒ 回滚手段只有 ① /var/cache/apt/archives 里的旧 deb 重装 ② 整机 rootfs dd/镜像重刷（RUNBOOK 口径）。

## 2. 四份 dry-run 实数（新鲜 lists 于 /tmp/apt-eval 内 update 后现算，78.2 MB，零污染系统）

`-o Dir::State::Lists=/tmp/apt-eval/lists -o Dir::Cache=/tmp/apt-eval/cache -o APT::Get::List-Cleanup=0 -o Debug::NoLocking=1`（全套命令见各 log 首行；mozilla 源连不上只影响它自己的 InRelease，对 Debian 包集合无影响）。

| 档 | 命令 | exit | 升 N / 新 M / 删 K / 暂缓 P | 删除清单 |
|---|---|---|---|---|
| a | `apt-get -s upgrade` | **0** | 99 / 0 / 0 / 0 | **空** |
| b | `apt-get -s dist-upgrade` | **0** | 99 / 0 / 0 / 0 | **空** |
| c | `apt-get -s full-upgrade` | **0** | 99 / 0 / 0 / 0 | **空** |
| d | 安全源独立 lists（临时 sources 指向 `/tmp/apt-eval/etc/security.list`，`-o Dir::Etc::sourcelist=… -o Dir::Etc::sourceparts=-`）+ `apt-get -s -t trixie-security upgrade` | **0** | 93 / 0 / 0 / 0 | **空** |

- 无一条 `Breaks:`/`Remv` 行；b 与 c 输出逐行一致；a=b=c ⇒ **现态下 dist-upgrade 相比 upgrade 没有任何额外动作**（bpo 已装件 candidate=installed、hold 生效、无新依赖链）。
- d 与 99 清单的差集 = trixie 点版本更新（13.8 point release：libc6 u5、tzdata 2026f、base-files u8、waydroid bpo ds-3、libglibutil/libgbinder bpo、wireless-regdb 等）；d 独有的是 `libwebkit2gtk-4.1-0`/`libjavascriptcoregtk-4.1-0` **2.52.6→2.54.3**（security 通道携带新上游版本，A 档唯一值得单独看的大跳）、openssl/krb5/zstd/nss/passwd 等。
- 99 清单全文 = step4a-upgrade-dryrun.log 的 `Inst` 行（93 清单 = step4d-security-full.log）。

## 3. 六类交叉风险逐条（版本与来源均可指回 step4a/step5-policy log）

**① 桌面栈：全部不会被冲；phosh 不被冲的原因 = 版本静默优势，不是 hold。**
`apt-cache policy`：phosh 已装 `0.59.0-elden1`（priority 100，仅 `/var/lib/dpkg/status`——本地 deb，任何仓库里都没有这个版本），archive 候选 `0.46.0-3+deb13u1` **更低** ⇒ candidate=installed，apt 根本没有升级路径可触发；且 archive 的 phosh 0.46 会 `Breaks: phosh-common (<< 0.59)`（已装 phosh-common 也是 0.59.0-elden1 本地件）。phoc/phosh-osk-stub/libgmobile0 三件 installed==archive candidate（0.46.0-1 / 0.46.0-1 / 0.3.1-1）+ `hi` hold + 本地 divert 三重保险 ⇒ 四份 dry-run 无一触碰。**结论：phosh 至今没被冲是因为「本地版本号 > archive」，这层保护与 hold 无关、但同样有效；hold 对 phosh 是可选的廉价保险（建议补，`apt-mark hold phosh phosh-common`，本评估未执行）。**

**② Mesa：不会被升，T70 不受影响。**
`apt-cache policy mesa-libgallium`：installed = candidate = `26.1.6-1~bpo13+1`（bpo priority 100；trixie main 只有 25.0.7，方向是降不可能触发）。26.3 仍未进 trixie-backports（T70 路线 2 继续等）；T70 路线 1（回移 chip-id 一行 + divert/hold）在 apt 侧零交叉。四份 dry-run 里 Mesa 五件全不在 Inst 清单。

**③ glibc / GNOME 核心：只有点版本，无版本链拉力。**
`libc6 2.41-12+deb13u4→u5`（同 2.41，安全/点版本更新，soname 不变）；`gnome-settings-daemon` 已是本地 `49.1-0elden1`（candidate=本地，archive 48.1 更低）；`gnome-session-bin 48.0-1+deb13u1` = archive 最新，不动。phosh 0.59 对 gsd/session ≥49 的要求是 **Recommends**（决策报告 §2 已核），不构成 apt 拉力；且现态 phosh 0.59 + session 48 已在实际运行。

**④ 内核：apt 无路径触及。**
`dpkg -l | grep -c linux-image` = **0**；99 清单中唯一内核相关 = `linux-libc-dev 6.12.107→6.12.117`（纯头文件包）；`linux-image-arm64` 未安装（candidate 6.12.117-1 只在显式安装时才会进来，upgrade 永不引入新装——四份 dry-run 新装 M=0 为证）。`/lib/modules/` 下 6 棵自编树（含 `7.3.6-debug-vk189-suspend-g…`）不在 dpkg 数据库（`dpkg -S` 无匹配），boot_b 自签件不归 apt 管。

**⑤ droidloom：宿主件全在 apt 之外，依赖面被升级命中的只有 2 件且都是同 soname 稳定更新。**
8 件宿主二进制（`/usr/bin/droidloom*`）`dpkg -S` 全部无匹配（手工部署）。`ldd /usr/bin/droidloom-wayland` 直接依赖 = libc6、libdrm2 2.4.124-2、libexpat1、libgbm1（26.1.6 bpo，不动）、libgcc-s1、libxkbcommon0、libm；`ldd /usr/bin/droidloomd` 只有 libc/libgcc。99 清单命中 = **libc6（u4→u5）、libexpat1（2.8.3→2.9.0，同 `libexpat.so.1`）**。升级后跑得起来的判据：`sudo -u xuqianhui1001 … systemctl --user start droidloom.service` → 20–60 s `Android is ready` + cell ready + adb 在线 + 宿主 grim 出图（注意 PITFALLS #759：若中途重启过 greetd，须手动 start droidloom）。当前 user 服务本身 active（熄屏态）。

**⑥ divert/hold 在升级时的行为：机制上自愈，本评估后仍建议补 phosh hold。**
本地 divert（无 `--package`）语义 = 包升级时 dpkg 把**发行版新文件写进 `.dpkg-dist` 目标**，规范路径上的我方自编件不动（这正是 `elden-phoc-override` 能活过升级的机制）；hold（`hi`）则让 apt 连解包都不做。三件相关包当前 installed==candidate，hold+divert 是双重冗余；`libc6` 自带的 usr-merge divert（ld-linux 等 6 条）由 Debian 自己维护，随 libc6 升级自动重建。

## 4. 三档方案 + 回滚（只写「需要哪几条命令」，本轮一条都未执行）

**A 只打安全更新（推荐首档）**
- 前置（唯一必须写入）：`sources.list` 追加一行 `deb https://mirrors.ustc.edu.cn/debian-security trixie-security main contrib non-free`，然后 `apt update`。
- 执行：`apt-get upgrade -t trixie-security`（dry-run 实测 = 93/0/0/0）。预期体感风险点：webkit2gtk 2.52→2.54 大跳（A 档独有）、`passwd`/`login.defs` 系（shadow 4.17.4-2+deb13u1）。
- 回滚：`apt-get -y install --allow-downgrades libwebkit2gtk-4.1-0=2.52.6-1~deb13u1 …`（逐包，旧 deb 从 `/var/cache/apt/archives` 取，**执行前确认不跑 autoclean**；1419 个存量缓存已是第一层兜底）；终端级兜底 = 整机 rootfs dd 备份后重刷。
- 阴性对照（执行 sources 变更后、升级前）：桌面必须仍起 = 亮屏 `grim` >60 KB + `pgrep -c phoc`=1 + cell ready。

**B 选择性白名单（粒度最细）**
- 执行：`apt-get install --only-upgrade libc6 libc-bin libssl3t64 openssl libnss3 curl libcurl4t64 libgssapi-krb5-2 libkrb5-3 zlib1g zstd rsync sudo vim xdg-dbus-proxy`（安全敏感子集，全部在 99 清单内；**不**带 waydroid/libgbinder/libglibutil 的 bpo 项，除非另行评估——它们动宿主 binder 栈）。
- 风险：与 A 同量级但面更小；每包可独立回滚 = `apt-get install <pkg>=<旧版本>`（缓存内旧 deb 在）。
- 回滚同 A。

**C 全量 dist-upgrade（现态下 == A+点版本，且仍 0 删）**
- 前置（没有快照手段，这是硬前置）：①整机 rootfs dd 备份（或接受「只能镜像重刷兜底」）；②导出现态：`apt-mark showhold > /root/hold-$(date +%F).txt`、`dpkg-divert --list > /root/divert-$(date +%F).txt`、`dpkg -l > /root/dpkg-$(date +%F).list`（**建议，未执行**）；③确认 archives 缓存保留。
- 执行：`apt-get dist-upgrade`（dry-run 实测 = 99/0/0/0，与 upgrade 无差）。
- 回滚：无快照 ⇒ 只能 ① archives 旧 deb 逐包 down（`--allow-downgrades`，99 包量级可脚本化）② 失败即整机镜像重刷（RUNBOOK 路径）。

**任一档执行后统一验收（判据）**：`dpkg -l | grep -c '^ii'` 只增不减且 `dpkg -l | grep -c linux-image`=0；`apt-mark showhold` 三件不变；`dpkg-divert --list | grep -cE 'phoc|gmobile|osk'`=3；`systemctl --failed` 空；亮屏 grim >60 KB；cell ready + adb 在线。

**硬阴性判据（不可用即停）**：任何 dry-run 出现 `Remv phoc` / `Remv phosh` / `Remv phosh-osk-stub` / `Remv libgmobile0` / `Inst linux-image-*` ⇒ 该档不可用，停手回总管（本轮实测：四份全部为空）。

## 5. 判据与阴性对照（可复跑）

| 对照 | 命令 | 本轮实测 |
|---|---|---|
| dry-run 零删除 | `apt-get -s upgrade \| grep -c '^Remv '` | 0 |
| dry-run 零新装 | `… \| grep -c '^Inst '` 配合 M=0 | a/b/c=0、d=0 |
| hold 未被绕过 | `apt-mark showhold` 前后对比 | 一致 |
| divert 存活 | `dpkg-divert --list \| grep -cE 'phoc\|gmobile\|osk'` | 3→3 |
| 桌面存活（熄屏态口径） | `pgrep -c phoc` + `systemctl is-active greetd` + sysfs `dpms/bl_power` | 1 / active / Off（熄屏） |
| 内核零引入 | `dpkg -l \| grep -c linux-image` | 0→0 |
| /tmp 零残留 | `test -d /tmp/apt-eval` | gone |

## 6. 零改动自证（step7-zerochange.log，与开工快照逐项对比）

| 项 | 开工 | 收工 | 一致 |
|---|---|---|---|
| `dpkg -l \| grep -c '^ii'` | 1662 | 1662 | ✅ |
| `apt-mark showhold` | libgmobile0 phoc phosh-osk-stub | 同 | ✅ |
| `dpkg-divert --list`（相关 3 处/总 23 行） | 3 | 3 | ✅ |
| `md5sum /etc/apt/sources.list*` | fb73… / 2505… / 33bf… | 同三值 | ✅ |
| `ls /var/lib/apt/lists \| wc -l` | 34 | 34 | ✅ |
| archives 缓存数 | 1419 | 1419 | ✅ |
| `systemctl --failed` | 空 | 空 | ✅ |
| `dpkg --audit` | rc=0 | rc=0 | ✅ |
| `/tmp/apt-eval` | — | 已删 | ✅ |

## 7. 移交父代理

- 本报告待挂索引（孤儿门 `scripts/reports-orphan-check.py --check` 会 FAIL）：建议挂 `TASKS/GAPS.md` §5（新增 Q 行，结论一行 + 指回本报告）或 `TASKS/NEXT.md` 升级相关条目；**由父代理裁决落点**，本 lane 未改任何索引文档。
- 设备留态：熄屏空闲（原状）、phoc=1、greetd active、droidloom user 服务 active、`systemctl --failed` 空、设备锁已归还。
- 原始日志：`reports/artifacts/apt-upgrade-feasibility-20261129/`（step1-snapshot / step2-network / step2b-lists-names / step3-update-main / step4a-upgrade-dryrun / step4bc-dryruns / step4d-security(+full) / step5-policy / step5-kernel-droidloom-locate / step5-droidloom-{service,ldd,owners,owners2} / step5-baseline / step5-dpms / step5-grim-baseline / step7-zerochange）。

## 7. 父代理独立复核（2026-11-29 19:2x–19:3x，全部只读）

口径：不改设备任何状态，`Dir::State::Lists`/`Dir::Cache` 重定向到 `/tmp` 后现取 lists，跑完删临时目录。

| 复核项 | 父代理读数 | 与 lane 结论 |
|---|---|---|
| `apt -s upgrade`（现态 sources） | `Inst` **99** / `Remv` **0** / rc=0 | 一致 |
| sources 补 `trixie-updates` + `trixie-security` 两行（临时 SourceList）后 `-s upgrade` | `Inst` **113** / `Remv` **0** | lane 的 93 = **只加 security 一档**；差额 20 件 = `trixie-updates` 独占的点版本更新。**结论不变（0 删除）** |
| security 通道的两个大跳 | `libwebkit2gtk-4.1-0` `2.52.6-1~deb13u1 → 2.54.3-1~deb13u1`（`Debian-Security:13`）、`openssl 3.5.7→3.5.9` | 逐条复现 |
| 自编件不被冲 | `phoc` installed=candidate=**0.46.0-1**（dpkg 状态 `hi`）；`phosh` **0.59.0-elden1**（priority 100）> archive 0.46.0-3+deb13u1；`mesa-libgallium` installed=candidate=**26.1.6-1~bpo13+1** | 一致 |
| divert / 缓存 / 根分区 | 3 处（phoc→`.dpkg-dist`、phosh-osk-stub→`.dpkg-dist`、libgmobile.so.0→`.dpkg-dist`）/ archives **1419** / `/` = **ext4** | 一致 |
| 设备在机态 | phoc/phosh 0.59.0 进程各 1、cell `Android is ready`（release 54）、adb `10.177.0.2` 在线 | 与 T66/T64 判据一致 |

**父代理追加的两条结论（并入 §4 前置）**：
1. 现状 sources **同时缺 `trixie-updates` 与 `trixie-security`**（`/etc/apt/sources.list` 只有 `trixie main contrib non-free` + backports + mozilla）⇒ 只补 security 仍会漏 `13.8` 点版本更新；建议两行一起补（USTC 镜像的 `debian-security trixie-security` 实测可达、签名正常，`update` rc=0）。
2. 因此「A 档」的准确数字 = **113 升 / 0 删 / 0 暂缓**（不是 93）；93 只是 security 单通道口径。
