# G2（Android 容器，主路线 droidloom）未结项盘点 · 2026-12-12

> 性质：**只读探索**（主机 + 设备 `ssh root@192.168.7.1` 只读命令）。本轮**除本文件外零写入**：未装包、未 `droidloomctl start/stop`、未改内核/镜像/配置、未登录任何账号、未外发。
> 证据分级：**[实测]** = 本轮或报告里有原始输出；**[静态]** = 源码/台账原文；**[推断]** = 由上述外推（写明依据）；**[未验]** = 本轮拿不到（写明缺什么）。
> 入口件：`TASKS/G2.md`（C 系列台账，已封账只读）· `TASKS/ANDROID-COMPAT.md` §0/§1/§6 · `TASKS/dim/D4.md` · `TASKS/dim/D24.md` · `TASKS/HUMAN.md` H10 · `TASKS/next/{T110,T113,T73}.md`。

---

## 0. 一句话结论（先看这条，它推翻很多旧口径）

**G2 当前在设备上不是「droidloom 版本/上游缺陷」问题，而是「内核没 binder」问题**：
现役内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（= vk205，12-11 冷启写入 `boot_b`）**完全没有 binder**，droidloom supervisor 原文拒绝启动 cell ⇒ 12-12 全天 cell 起不来、`droidloom-recovery.service` 落 `start-limit-hit`（§2 读数）。

根因链（三步，全部 [实测]/[静态]）：
1. 上游 **Linux 7.4 起 C binder 被删、只剩 Rust binder**（`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:24`，LWN 2026-10-30 原文）；
2. 本机 7.4 树 `drivers/android/Kconfig` **只剩 `ANDROID_BINDER_IPC_RUST` + `ANDROID_BINDER_DEVICES`**（`~/elden-cache/wt/lts-74/drivers/android/Kconfig:4,18`；对照 7.3.8 树 `~/elden-cache/wt/lts-738/drivers/android/Kconfig:4,17,30,42` 仍在）；
3. vk205 就是从这棵 `lts-74` 树出件的（`versions/vk-registry.tsv:315`），其 `.config` **零 `CONFIG_ANDROID*` 行**（`~/elden-cache/wt/lts-74/.config` grep = 0）⇒ 无 C binder、Rust binder 也没开（`CONFIG_RUST` 未设）⇒ 内核无 binderfs、无 binder 设备。

**这条在 2026-12-02 的调研里已经被预判过并写成可执行 spike**（`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:32` 原文：「若该配置上机，droidloom cell 起不来」；spike = 同文件 `:240` §D-S1），但**从未排期、也从未进 `TASKS/` 任何文件**（`grep -rn 'BINDER_IPC_RUST' TASKS/` = 0 命中 [实测]）⇒ 现在以「设备上功能全灭」的形式兑现了。

⇒ **最高优先动作不是评 64 代次，而是 N1（7.4 上把 binder 变回可用）**。在 N1 落地前，一切依赖 Android cell 的判据（PI/DRM 读数、C9 用例、C5 相机、通知、4 维打分）都只能写「未验」。

---

## 1. 未结项清单

> 证据等级：**已证** = 有原始输出且判据可复算；**仅日志** = 有读数但只有单次/无复跑判据；**未验** = 本轮或任何轮次都没拿到读数。
> 阻塞类型：`agent`（主机侧可自主推进）/ `设备`（需在机执行，多为只读）/ `人放行`（写盘、清数据、重启、装包、外发口径）/ `上游`（等发布或回复）/ `G1`（上游内核/驱动线，非 G2 可解）。

| # | 项 | 证据等级 | 验收判据 | 阻塞类型 | 指针（文件:行） |
|---|---|---|---|---|---|
| **N1** | **7.4 内核缺 binder ⇒ cell 起不来**（现役 boot 上 G2 = 0 可用） | **已证** [实测 12-12]：supervisor 原文 `invalid development boot input: the kernel has no binderfs and no binder device`；`/proc/config.gz` 的 `CONFIG_ANDROID*` = **0 行**；`/proc/filesystems` 无 binder；`find /lib/modules -name 'binder*'` = 0；`droidloomctl status` → `Android cell exited with exit status: 1` | ① `grep -c ANDROID_BINDER_IPC_RUST /proc/config.gz`（解压后）≥1 且 `CONFIG_ANDROID_BINDER_IPC` 不存在；② `mount -t binder binder /tmp/bfs` 成功 + `binder-control` 在；③ `BINDER_CTL_ADD` 建出 `binder/hwbinder/vndbinder` 三节点；④ `droidloomctl start --cell` → `Android is ready`；⑤ 阴性对照：**回到无 binder 的件必须复现同一条 supervisor 拒绝** | `agent`（fragment + 重编 + QEMU）→ 上机 `人放行`（RAM boot 会重启机器，`TASKS/HUMAN.md` H8 口径） | `archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:24,26,32,240` · `~/elden-cache/wt/lts-74/drivers/android/Kconfig:4` · `~/elden-cache/wt/lts-74/.config`（0 命中）· `versions/vk-registry.tsv:315` |
| **N2** | **droidloom 64 代次评审未做**（触发已成立 2026-12-10T01:23:58Z） | **未验**（上游件齐：`droidloom-{image,runtime}-0.1.0-64-aarch64.pkg.tar.zst` + `droidloom-source-0.1.0-64.tar.gz` 均在 `packages` release 里 [实测 `gh api` 12-12]；我方零评审读数） | ① T110 #8（`text_input` 的 `held`）/#9（`key_target`）在 **64 树**重跑，判词只认 `git grep` 命中；② `droidloom-package-helper` 的 004（`/usr/sbin/runuser`）判据在 64 包内件上重跑；③ 61→64 九项判据表（沿用 `scripts/droidloom-61-upgrade.sh` 的 8+1 条）；④ 回滚判据 = 回到 61 后 `Android is ready` + `--failed` 空 | `agent`（①②主机侧）→ `设备`+`人放行`（③④）；**且被 N1 硬挡**（无 binder 装了也起不来） | `TASKS/UPSTREAM.md:82` · `reports/project-track-r80-20261211.md:33` · `scripts/droidloom-61-upgrade.sh:1-45`（脚本头即判据表） · `TASKS/next/T110.md`（台账 22 行） |
| **N3** | **失败启动后不自愈**：`droidloom-recovery.service` 落 `start-limit-hit`，`droidloom.service` 仍报 active/「ready to start Android」（假绿） | **已证** [实测 12-12]：`Active: failed (Result: start-limit-hit) since 09:16:14`；journal 每 3 s 一轮 `watching Android cell owner …; recovery is event-driven` → `owner exited; scheduling recovery`，4 轮后放弃；`droidloom.service` Status 仍 `Connected to Wayland; ready to start Android` | ① binder 恢复后手动 `reset-failed` 后 5 min 内自愈到 `Android is ready`；② 或上游修复合入（#111）；③ 反判据：`start-limit-hit` 时 `droidloomctl status` 不得再打印陈旧 ready | `设备`（reset-failed 是写）+ `上游`（我方 `#111` 零评论） | 本文件 §2 · `reports/droidloom-upstream-follow-r69-20261209.md:46`（`#111` 行） · `TASKS/dim/D4.md:7` |
| **N4** | **`H10`「aarch64 base > 0.1.0-49 是 57+ 复测唯一阻塞」的口径已与事实冲突** | **已证**：aarch64 base 至今仍只有 `0.1.0-49`（[实测 `gh api` 12-12]，`packages` release 255 资产里 `base.*aarch64` 仅 1 条）；而 **release 61 就在 base-49 上跑到 `Android is ready`**（12-06 转正 + 12-09 GApps 期读数）⇒ base 代次不是启动阻塞 | 台账行改「base 不再作前置；57+ 失败类已由 61 转正绕开；真正前置 = N1」；判据 = 该行不再出现「唯一阻塞」四字 | `人放行`（`TASKS/HUMAN.md` 只读段，我不改） | `TASKS/HUMAN.md:67` · `archive/2026-12-21-old-reports/droidloom-61-promotion-batch1-20261206.md:7,29` · `reports/droidloom-gapps-r69b-20261209.md` §4.1 |
| **N5** | **C2 身份/DRM 的「有读数」不可一键复跑**（PI 读数依赖三重重建） | **仅日志**（12-09 单次：`deviceRecognitionVerdict: []`、`MEETS_*`=0；但 egress 通路已 revert、GApps 已回滚、SPIC 变体只在 `out/`） | `cell-egress-proxy.sh apply → check → revert` 三态全绿 + SPIC 回包数组（哪怕 `[]`）+ 记录日期/release/sdk/GMS 版本；Widevine 判据 = `ls /vendor/lib64/mediadrm/` + `pm list features \| grep -i widevine`（期望仅 ClearKey） | `agent`（把 runbook/自检固化成一条命令）+ `人放行`（清 `data_dir`、装 SPIC）+ `设备` | `TASKS/next/T113.md`（四条判据已完成段） · `reports/t113-egress-r70-20261209.md` · `reports/limbus-g2-integrity-r69-20261209.md` §4b · `scripts/cell-egress-proxy.sh`（sha `afa15897…b782`） |
| **N6** | **C2 剩余四格从未取值**：`ro.build.tags` / `ro.build.type` / keymaster-keymint 实现 / `ro.build.version.sdk` | **未验**（12-09 lane e 明确留「待设备」，12-12 我因 N1 无法取值） | 四键各一条 `adb shell getprop`/`ls /vendor/bin/hw` 原文落盘 | `设备`（只读，N1 之后 5 分钟） | `reports/limbus-g2-integrity-r69-20261209.md` §4b 末段 |
| **N7** | **C9/A15 打分表 5 维 × 10 用例长期空表**，且唯一锚点（limbus）已被裁「放弃」 | **未验**（`TASKS/ANDROID-COMPAT.md` §5 表「实测」列 9/10 空；C9 行只记了 limbus 单例） | 每条用例给「实测读数 + 命令 + 日期」或「未验 + 阻塞项编号（N1…）」；禁止留空 | `agent`（主机侧汇总已有可复跑 gate 出数）+ `设备`（U2/U6/U9 需上机） | `TASKS/ANDROID-COMPAT.md:92-94`（§5 用例表表头/U1 行）· `TASKS/G2.md:18`（C9 行） · `reports/limbus-verdict-r69-20261209.md:21`（R-d 放弃） |
| **N8** | **C5/U7（Waydroid 相机进容器预览）现态 = 完全冷**（不是「差一步」） | **已证** [实测 12-12]：`waydroid status` → `Waydroid is not initialized`；`/var/lib/waydroid/lxc/waydroid/config_nodes` 不存在（那条 `/dev/video100` bind 是**随容器初始化才生成**的）；`lsmod \| grep -c v4l2loopback` = **0**；`/dev/video100` 不存在 | 转正判据（见 §4 F5/F8）成立后：`waydroid init` → `cam-loopback.sh start` → 容器 `dumpsys media.camera` 有 1 设备 → 预览 ≤2 s + 前后摄切换 | `人放行`（是否转正）+ `设备`（60–90 min 恢复 + 判据） | `TASKS/G2.md:14`（C5 行）· `archive/20261219-reports-old/android-compat-route-decision-20261128.md:253-257`（F5–F8） · 本文件 §2 |
| **N9** | **GApps add-on 残留 + 哈希绑定会随 base 升级硬失败** | **已证** [实测 12-12]：`/usr/lib/droidloom/addons/gapps/`（root:root，`images/`+manifest）仍在；`cell.json` 里 `gapps_dir` 计数 = **0**（已回滚态）；`/var/cache/droidloom/` 空；**`/var/lib/droidloom/users/1001/data.before-restore-20261209-070324` = 1.9 G 残留** | 二选一留痕：① 删残留（`人放行`，写盘）；② 保留但写死「重激活前必须删 `gapps_dir`，base 镜像一升级 `gapps-verified.json` 必不匹配 ⇒ 启动失败且不回退」 | `人放行` | `reports/droidloom-gapps-r69b-20261209.md` §4.2(4)、§6「保留 GApps 的条件与风险」 |
| **N10** | **通知紧循环（`invalid Android frame`）「已自愈」缺消融** | **仅日志**（11-11 单 boot 计数 0 + doctor 13 PASS；无 A/B、无 N 次开机对照；降级只能重编加 `DROIDLOOM_NOTIFICATIONS=0`） | 至少 3 个 boot 的 `journalctl -b \| grep -c 'invalid Android frame'` 与 `Android connected` 计数成表；或做出降级件并留回滚 | `设备` + `人放行`（重编 runtime） | `TASKS/G2.md:21`（C12 行末段）· `archive/20261219-reports-old/droidloom-notifications-abi-20261111.md` |
| **N11** | **整体可用性被 G1 的硬挂/DPU 拖住**：12-11–12-12 有 5/8 个 boot 突然中断（每次 14–52 s 后回来） | **已证** [实测，见报告]：`-7/-6/-5/-4/-3` 五个 boot 均无关机行截断；首个可疑行 `[dpu error]vblank timeout: 400000` | 归属 G1：给「连续 3 个 boot 存活 > 2 h」的窗口，否则 G2 任何长时判据（motion/通知/DPU 显式同步 #609–#613）都无法成立 | `G1` + `设备` | `reports/dpu-hang-evidence-20261212.md`（§1 表）· `reports/abrupt-reset-20261211-2244.md` §1 |
| **N12** | **7.3.8（有 C binder）与 7.4-rc6（有 DPU 修复）不可两全** —— 现役 `boot_b` = vk205（7.4），G2 要的是 vk202（7.3.8） | **已证** [实测 12-12]：`ls /lib/modules/` 里 7.3.8 模块树在（`7.3.8-debug-vk189-suspend-gab2e0847dca6`），`out/boot-elden-vk202.img` 在（85 868 544 B）；7.3.8 配置有 C binder 三行（`~/elden-cache/wt/lts-738/.config:10762-10764`） | 短期：RAM boot 到 vk202（零写盘）+ `mount -t binder` 判据 + cell ready；长期：N1 落地后回 7.4 | `人放行`（RAM boot = 重启，H8 口径） | `versions/vk-kernel-identity.tsv:161-164` · `versions/vk-registry.tsv:315` · `reports/s2-74-device-20261211.md` |
| **N13** | **上游 7.4 binder 的兼容性结论对第三方（我们）也成立**：android-mainline（ACK）仍保留 C binder | **静态**（`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:28`，2026-12-02 取 ACK 原文） | 若 N1 的 Rust binder 走不通，退路 = 把 ACK 的 C binder 侧（`drivers/android/{binder.c,Kconfig}`）回植到 7.4 树 —— 判据 = `CONFIG_ANDROID_BINDER_IPC` 能被 `olddefconfig` 保留（在 7.4 上「旧符号被静默丢弃」本身就是反判据） | `agent`（工作量最大，最后选） | 同上 `:28` · `archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:240`（S1 判据 1 原文就用「旧符号被丢弃」当判据） |

---

## 2. 本轮设备只读读数（原始，供上表引用）

命令一律经 `ssh root@192.168.7.1`，全只读（未 `start/stop`、未 `install`、未 `rm`）。

| 项 | 读数 | 出处/命令 |
|---|---|---|
| 内核 / UTS | `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（= vk205） | `uname -r` |
| 包代次 | `/usr/share/droidloom/package.json` → `"release": 61` | `grep -o '"release": [0-9]*'` |
| cell | `droidloomctl status` → `Waiting for Droidloom to respond…` + **`Android cell exited with exit status: 1`** | 直接输出 |
| 用户单元 | `droidloom.service` active(3h2m) / Status `Connected to Wayland; ready to start Android`；`droidloom-recovery.service` **failed `start-limit-hit`** since 09:16:14 | `systemctl --user -M xuqianhui1001@ status …` |
| 失败原文 | `droidloom-supervisor: invalid development boot input: the kernel has no binderfs and no binder device; Droidloom needs the binder_linux module, loaded with devices=binder,hwbinder,vndbinder`（4 轮，每 3 s） | `journalctl -b _SYSTEMD_USER_UNIT=droidloom-recovery.service` |
| 更早同一句 | `modprobe: FATAL: Module binder_linux not found in directory /lib/modules/7.4.0-rc6-…` | 同上 |
| init 警告 | `[init] WARNING: binderfs unavailable (Waydroid will fail)` ×2 | journal 全量 grep |
| binder 面 | `/proc/config.gz` 解压后 `grep -c BINDER` = **0**、`grep -c CONFIG_ANDROID` = **0**；`/proc/filesystems` 无 binder；`find /lib/modules -name 'binder*'` = 0；`/dev/binderfs` 目录在但**未挂载** | `gunzip -c /proc/config.gz \| grep -c …` |
| 图形前置 | `wayland-info` 全局 **58** 个，含 `wp_linux_drm_syncobj_manager_v1` ×1；`phoc 0.59.0-1` | `sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001 wayland-info` |
| Waydroid | `Waydroid is not initialized, run "waydroid init"`；无 `config_nodes`；`v4l2loopback` 未加载；`/dev/video100` 不存在 | `waydroid status` 等 |
| GApps 残留 | `addons/gapps/{images,manifest.json,LICENSE,NOTICE}` 在位（12-09 14:39）；`cell.json` `gapps_dir` 计数 0；`/var/cache/droidloom/` 空；`data.before-restore-20261209-070324` = **1.9 G** | `ls -l` / `grep -c` / `du -sh` |
| 上游件（主机） | `v0.1.0-64`（12-10T01:23:58Z）release 本体 **0 assets**；资产在 `releases/tags/packages`（255 件）：aarch64 **base 仅 49**，但 image/runtime/source **64 齐** | `gh api 'repos/denialwm/droidloom/releases?per_page=8'`、`…/releases/tags/packages` |

> **判读**：图形前置（F7 那条监控项）**仍然满足**；死的只有内核 binder 这一层。这也是为什么「droidloom 起不来」不能归到 droidloom 版本、合成器、GPU 或 base 代次上 —— 四者本轮读数都正常。

---

## 3. 哪些「已完成」其实只有日志级证据（按报告口径，不拔高）

| 已完成结论 | 现有证据 | 缺什么（为什么不算可复现） | 指针 |
|---|---|---|---|
| C12「通知通道已自愈」 | 11-11 单 boot `grep -c 'invalid Android frame'` = 0 + doctor 13 PASS/1 WARN | 无 A/B、无跨 boot 重复、无降级件验证；同一行自己写着降级要重编 | `TASKS/G2.md:21` |
| C12「L4：一个 App 真开独立窗口、用户目视确认」 | 11-11 目视 + `applications` 列 2 个 | **人手级单次**；无自动化判据（`launch` + 截图 + 非空帧）；12-05 T44 验收同样是目视 | `TASKS/G2.md:21` · `TASKS/next/T44.md` |
| C6 容器音频「闹钟已出声 + 开机持久」 | 单次开机出声（人行 + `pactl`） | 延迟从未量化（U8 自注「延迟未量化」）；「开机持久」= 单 boot 观察 | `TASKS/G2.md:15` · `TASKS/ANDROID-COMPAT.md` §5 U8 行 |
| C3 PI「`deviceRecognitionVerdict = []`」 | 12-09 09:53Z 单次回包 + 截图 + UI XML | 复跑要重建三重现场（egress 工具、GApps add-on、SPIC 变体）；任一缺失即回到 `-17`/`-2` | `TASKS/next/T113.md` · `reports/t113-egress-r70-20261209.md` |
| C5「容器 1 个相机设备 + 重启后仍 1 个」 | 2026-10-19/10-23 两轮读数 | **现态全无**（Waydroid 未初始化、无 `config_nodes`、无 `v4l2loopback`）⇒ 属「历史已证、现态未验」 | `TASKS/G2.md:14` · 本文件 §2 |
| C1「无 workaround 出网 `curl=200`」 / C4「6 传感器 running」 / C10「马达透传」 | 2026-10/11 多轮读数（C1 还做过 3 次跨机复现） | 载体全是 Waydroid；现态未初始化 ⇒ 归「历史已证」，不是「现在能复现」 | `TASKS/G2.md` C1/C4/C10 行 |
| 「droidloom 61 转正 14/14」 | `verdict.txt` 14 条 PASS + `window.sh` 夹具（这条**是可复跑的**） | 唯一缺口：其中 4 组判据没有覆盖「失败后自愈」（N3），且跨 12-11 换核后不再成立（N1） | `archive/2026-12-21-old-reports/droidloom-61-promotion-batch1-20261206.md:7,29` |

**反向记账（这几条是可复跑，不算日志级，别误伤）**：
- T73 旋转：`scripts/droidloom-rotation-check.sh --check/--selftest`（PASS=12/FAIL=0，对 12-04 真读数仍判 RED）——**有阴性方向**。
- cell 出网持久：`scripts/droidloom-cell-net.sh` + `device-regression` 7P/0F/3S。
- 前后摄**宿主侧**出图：`scripts/camera-frame-gate.sh --check`（两轮独立复跑，字节数=全帧、nonzero 0.9994）。

---

## 4. 未来 1–2 轮 agent 可自主推进的 3 个动作

> 三条都**不需要设备**（或只需最后一步才要设备），都有命令入口与判据；禁止「调研一下」式的空动作。

### A1（最高优先）把 N1 变成一条可判的 spike —— 7.4 上的 Rust binder

入口 = `archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md:240`（§D-S1，判据原文已在案），落地命令：

```sh
cd /home/xuqianhui/y700-elden
# 1) 符号面取证（零设备、零编译）
grep -n '^config' ~/elden-cache/wt/lts-74/drivers/android/Kconfig     # 期望只有 RUST 两枚
grep -c 'CONFIG_ANDROID' ~/elden-cache/wt/lts-738/.config              # 期望 3（对照）
# 2) 写 fragment（新文件，进仓）
cat > patches/fragment-binder-rust.config <<'EOF'
CONFIG_RUST=y
CONFIG_ANDROID_BINDER_IPC_RUST=y
CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"
EOF
# 3) 合并进 7.4 树（脚本会备份 .config、跑 olddefconfig、逐符号回读）
K=~/elden-cache/wt/lts-74 FRAG=patches/fragment-binder-rust.config \
  SNAP=patches/config-binder-rust-20261212 bash scripts/apply-kernel-fragment.sh
# 4) 判定「能不能起 Rust binder」的前置（很可能先红：需要 bindgen/libclang）
make -C ~/elden-cache/wt/lts-74 ARCH=arm64 LLVM=1 rustavailable
# 5) 编件（走 kbuild，自动抢槽位）+ QEMU 对照（~35 s/轮，先过 QEMU 再谈上机）
scripts/build-kernel.sh
scripts/qemu-full-chain-smoke.sh
```

**本轮就该产出**：`patches/fragment-binder-rust.config` + 一份 spike 报告（符号面读数 / `rustavailable` 结论 / 若红则「缺 bindgen 或 LLVM，退路 = N13 回植 C binder」/ 若绿则 QEMU 判据）。
**不要做**：在没跑 QEMU 前上机；这一步重启机器属 `人放行`。
**已知风险（[推断]）**：内核 Rust 通常需要 `LLVM=1` 全链（我们日常线是 `aarch64-linux-gnu-gcc`）⇒ 大概率要先解决交叉 LLVM 工具链或 `bindgen` 的 `--target` 配置，这是本动作的真实成本，别按「半天」估就直接排上机。

### A2 droidloom 64 代次评审 + 64 升级夹具（纯主机，判词可复算）

```sh
cd /home/xuqianhui/y700-elden
git -C ~/src/droidloom fetch --tags origin            # 只读远端，不动工作区
git -C ~/src/droidloom diff --stat v0.1.0-63 v0.1.0-64
git -C ~/src/droidloom grep -n 'held' v0.1.0-64 -- runtime/droidloom-supervisor/src/text_input.rs
git -C ~/src/droidloom grep -n 'key_target' v0.1.0-64
# 升级夹具：以 61 脚本为模板派生 64（含 helper 004 判据与 --selftest）
cp scripts/droidloom-61-upgrade.sh scripts/droidloom-64-upgrade.sh
# 改 RELEASE=64 / PKG_DIR 后，离线跑：
bash -n scripts/droidloom-64-upgrade.sh && bash scripts/droidloom-64-upgrade.sh --selftest
```

**判据**：T110 #8/#9 在 64 树仍 `keep`/已 `retire`（只认 `git grep` 命中）；`--selftest` FAIL=0；产出「升/不升」二值判断 + 待上机 runbook（**标注被 N1 阻塞**）。
**产出**：`reports/droidloom-64-assess-*.md` + `scripts/droidloom-64-upgrade.sh`，并在 T110 台账追加 64 行。

### A3 C9/A15 打分表「先出数、再补测」——把 10 条用例的可判性锁死

```sh
cd /home/xuqianhui/y700-elden
bash scripts/droidloom-rotation-check.sh --selftest      # U3/U9 邻域：判据脚本可用性
bash scripts/droidloom-cell-net.sh --help >/dev/null; bash scripts/droidloom-cell-net.sh check || true
bash scripts/camera-frame-gate.sh --selftest             # U7 宿主侧判据门
bash scripts/droidloom-supervisor-repro.sh --self-test   # 13 ok 基线
```

**产出**：`reports/c9-scorecard-20261212.md` —— 10 条用例 ×（判据命令 / 已有读数 / 现态 / 阻塞项 N#）。规则：**没有原始输出就写「未验 + N#」**，不许填「4 分」这类无读数分数；同时把「limbus 锚点已放弃」写进表头（C9 原锚点作废，避免下轮又把 limbus 当分母）。
**顺带**：给 `TASKS/ANDROID-COMPAT.md` §1 五维表的 R3 列提「建议值 + 证据指针」清单（我不改该文件，只提案）。

---

## 5. 明确不要动的（含推翻条件）

| 不做的事 | 依据 | 推翻条件（出现即重开） |
|---|---|---|
| **limbus / AppSealing 过关**（四条路线 R-a…R-d 全部「不做/放弃」） | `reports/limbus-verdict-r69-20261209.md:21`（R-d 推荐放弃）；免重编路 = 0；属性面/mounts/内核串/SELinux/syscall 全阴性 | ① AppSealing 密文载荷被解开且判定面有新的**可读通道**证据；② 目标 App 换成不查 root 的版本；③ 本机能给 guest 提供 TEE 证明锚（这会同时重开 N6/PI 一档） |
| **Waydroid 转正 / 热备**（保持冷备） | `TASKS/ANDROID-COMPAT.md:5`（2026-11-28 用户裁决）、`archive/20261219-reports-old/android-compat-route-decision-20261128.md` §5.1 | **F5** 需求转向「手机替代」（拍照发布/直播/GMS 全家桶/银行 App）；**F6** arm64 镜像出现 ClearKey 之外的 mediadrm 插件；**F8** 恢复实测 <30 min 且 C1/C5/C6/C10 一次全绿（三条任一即改结论） |
| **为了 G2 去重编 AOSP 镜像**（含 vendorimage、`onShowInputRequested` Android 侧根治） | `TASKS/dim/D24.md`（2026-11-28 裁决：AOSP 重编出列、需求下移） | 出现「某每天要用的 App 只有 Android 侧改动才能跑，且宿主侧已无手段」的实测证据（F1 判据：同因缺陷阻塞日常 App 且上游 30 天未修） |
| **PIF/伪装、登录 Google 账号、装 KeyAttestation 之外的规避件** | `TASKS/next/T113.md`「不做」段；`reports/droidloom-gapps-r69b-20261209.md` §8「未做（显式）」 | 用户明确要求「以取到 BASIC/DEVICE 为目标」并接受窗口期产物；或上游提供 attestation 通道（与 TEE 冲突，当前无） |
| **redroid 备胎验证** | `TASKS/ANDROID-COMPAT.md:5`「随 R1 一起降级」 | 必须跑容器形态 **且** droidloom 侧被证明修不动（N1/N3 在合理成本内无解） |
| **在无 binder 的 7.4 内核上再试启动 cell** | 本轮 §2 读数：同一条 supervisor 拒绝每 3 s 复现一次，纯浪费 | N1 落地（或有 Rust binder 的内核件）后自然解禁 |
| **a 槽回退 / Phase B 回收 Android 分区** | `TASKS/ANDROID-COMPAT.md` §4（默认暂不回收，等 G1 全绿） | G1 全绿 + 用户明确要求容量；回退手段只剩 EDL 事实已被接受 |
| **把「base aarch64 停在 49」当阻塞** | 本轮 N4：61 在 base-49 上 ready | aarch64 image/runtime **不再随 base 兼容**（某一版明确报 `depend = droidloom-base=0.1.0-6x`）时 |

---

## 6. 下一步分组（按「需要什么」）

**A. 不需要用户、不需要设备（下一轮可直接干完）**
1. A1 的 1)–2) 步（符号面 + 写 `patches/fragment-binder-rust.config`）；
2. A2（64 静态评审 + 升级夹具 `--selftest`）；
3. A3（C9 打分表出数）；
4. N13 的退路评估（ACK C binder 回植到 7.4 的冲突面量化）。

**B. 需要设备、但只读（binder 恢复后 5 分钟内可全做完）**
1. N6 四格（`ro.build.tags/type/sdk`、keymaster 面）；
2. `mount -t binder` + `dumpsys media.drm` + `/vendor/lib64/mediadrm` 复读（N1 判据 ②③）；
3. N10 的 3-boot 计数（跨 boot，不改任何东西）。

**C. 需要人放行**
1. **RAM boot 到 vk202（7.3.8）做 N12 的短期验证**（零写盘，但会重启机器 → H8 口径）；
2. N1 的 fragment 上机（QEMU 绿之后）；
3. N5 的复跑（清 `data_dir` + 装 SPIC/GApps，会清掉 cell 现有应用数据）；
4. N9 的 1.9 G 残留清理；
5. N4 的 `TASKS/HUMAN.md:67`（H10）口径订正；
6. 是否把 Waydroid 转正（F5/F6/F8）。

**D. 等上游 / 等 G1**
1. droidloom `#111`（失败启动后不自愈，我方提出、0 评论）；
2. aarch64 base 代次（已不再阻塞，仅跟读）；
3. G1 的 DPU 硬挂（N11）—— 它决定 G2 任何长时判据能否成立。

---

## 7. 复现命令（本轮实际跑过的，全只读）

```sh
cd /home/xuqianhui/y700-elden
# 上游件面（主机，只读 API）
gh release view v0.1.0-64 -R denialwm/droidloom --json tagName,publishedAt
gh api 'repos/denialwm/droidloom/releases/tags/packages' --paginate --jq '.assets[].name' | grep -E 'base.*aarch64|0\.1\.0-64'
# 设备面（只读）
ssh root@192.168.7.1 'uname -r; grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json; droidloomctl status 2>&1 | head -3'
ssh root@192.168.7.1 'systemctl --user -M xuqianhui1001@ status droidloom-recovery.service --no-pager | head -8'
ssh root@192.168.7.1 'gunzip -c /proc/config.gz | grep -c CONFIG_ANDROID; grep -i binder /proc/filesystems || echo none'
ssh root@192.168.7.1 'journalctl -b --no-pager -o short-iso | grep -E "supervisor|binderfs" | head'
# 本机树面（binder 符号消失的直接证据）
grep -n '^config' ~/elden-cache/wt/lts-74/drivers/android/Kconfig; grep -c CONFIG_ANDROID ~/elden-cache/wt/lts-74/.config
```

**未做（显式）**：未 `droidloomctl start/stop/restart`、未 `systemctl reset-failed`、未装任何 APK/GApps、未 `waydroid init`、未改内核/`boot_b`/`cell.json`、未登录账号、未外发任何上游内容、未跑全仓 `grep -r`。
