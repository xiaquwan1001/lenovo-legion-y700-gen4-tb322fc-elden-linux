# 用户态对齐最新上游 —— 只读盘点（2026-11-29）

> lane：只读盘点，未改任何文件/设备/补丁；唯一产物 = 本文件。
> 现装读数取自设备 192.168.7.1（只读 ssh）；上游 tag 取自 git ls-remote；Debian 版本取自 sources.debian.org API。

## ① 一页表

| 组件 | 设备现装（dpkg） | Debian trixie | Debian forky/sid | 上游最新 release | 差距（现装→上游） | 我方补丁数 | 升级主要阻塞 |
|---|---|---|---|---|---|---|---|
| phosh | `0.46.0-3+deb13u1`（重编 + reclaim，elden3） | 0.46.0-3+deb13u1 | 0.59.0-1 | v0.59.0 | 13 个小版本 | 3（reclaim×2 + report-scale） | `Breaks: gnome-settings-daemon (<<49)`、`Breaks: phosh-osk-stub`、`Breaks: xdg-desktop-portal-phosh (<<0.55)`；sid-only 库链（gnome-desktop 51 / edataserver 3.62 / wayland 1.26 / xkbcommon 1.13） |
| phoc | dpkg 记 `0.46.0-1`（hi/hold；实际二进制为自编 0.58.0，见 rebase 矩阵报告 §1） | 0.46.0-1 | 0.59.0-1 | v0.59.0 | 1 个小版本（按自编 0.58.0） | 3（honor-any-mode、syncobj、versiongate）+ 手势 2 枚 | 静态链 wlroots，无包级 wlroots 约束；主要阻力 = 我方补丁需对 0.59 重落地（A/B/C=12/8/2） |
| gmobile | `0.3.1-1` | 0.3.1-1 | 0.7.5-1 | v0.7.5 | 0.3→0.7 | 1 逻辑件（lenovo,elden.json = 在飞 MR !131） | gmobile0>=0.6.0~beta1 是 phoc 0.59 的 Depends；json key 全在 0.7.5 解析器内，升级本身低阻 |
| phosh-osk-stevia（旧名 phosh-osk-stub） | 设备装 `phosh-osk-stub 0.46.0-1`（+ 9 枚 rime/布局补丁） | trixie 无 stevia 包（只有 stub 1.43.1→ 不对，stub=0.46.0-1；squeekboard 1.43.1-1） | 0.59.0-1（stevia 只在 sid） | v0.59.0（Debian 源版本；**上游 GitLab 仓现名已查到 = `World/Phosh/stevia`**，见文末更正） | 13 个小版本 | 9 枚（rime completer/布局/haptic/声音） | `Breaks: phosh-osk-stub (<<0.49~)` ⇒ 必须整体换包；9 枚补丁对 0.59 有 1 中–大件（rime/0003，597 行）+ 接口重写件 |
| squeekboard | 未装（dpkg 无） | 1.43.1-1 | 1.43.1-2.1 | — | — | 0 | 不在栈内 |
| wlroots | `libwlroots-0.18 0.18.2-3` | — | — | （phoc 0.59 静态链入，非独立约束） | — | 0 | 无（podman 报告 §5.1：不构成约束） |
| iio-sensor-proxy | `3.9-3elden`（本机自编，elden 补丁） | 3.9-3（上游基线） | — | — | 与 Debian 基线同版 + 我方 3 补丁 | 3 | 自建包，不随 apt 升 |
| mutter/gnome-shell-common | 48.7-0+deb13u1/u2 | 48.7 | — | — | — | 0 | 仅作依赖在栈（phosh 不用 mutter 合成） |

## ② 每条事实的命令 / 来源（原始输出摘要）

1. 设备现装（`ssh elden-root 'dpkg -l | grep -E "phosh|phoc|gmobile|stevia|squeekboard|wlroots|iio-sensor-proxy|mutter|gnome-shell"; cat /etc/os-release|head -3; apt-cache policy|head -1'`）：
   - `hi phoc 0.46.0-1`、`hi phosh 0.46.0-3+deb13u1`、`phosh-common 0.46.0-3+deb13u1`、`hi phosh-osk-stub 0.46.0-1`、`libgmobile0/common 0.3.1-1`、`libwlroots-0.18 0.18.2-3`、`iio-sensor-proxy 3.9-3elden`、`libmutter-16-0 / mutter-common 48.7-0+deb13u1`、`gnome-shell-common 48.7-0+deb13u2`、`xdg-desktop-portal-phosh 0.46.0-2`、`wlrctl 0.2.2-2`。
   - `PRETTY_NAME="Debian GNU/Linux 13 (trixie)"`、`VERSION_ID="13"`；apt-cache policy 输出为中文「软件包文件：」（无 pinned 额外源证据）。
   - ⚠️ 差异注记：dpkg 记 phoc 0.46.0-1，但 `archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §1 记「设备在版 = 自编 phoc 0.58.0（2026-11-11 实测，`scripts/build-phoc-arm64.sh:14`）」——两处口径不一致，盘点不裁决，升级前需核实实际运行的 phoc 版本。
2. 上游最新 tag（`git ls-remote --tags https://gitlab.gnome.org/World/Phosh/<repo>.git | awk -F/ '{print $NF}' | grep -v '\^{}' | sort -V | tail`）：
   - phosh → `v0.59.0`（其后 rc/alpha 均为 v0.59 前奏）；phoc → `v0.59.0`；gmobile → `v0.7.5`。
   - phosh-osk-stevia：`gitlab.gnome.org/World/Phosh/phosh-osk-stevia.git` 与 `guidog/phosh-osk-stevia.git` 均 404（「project could not be found」）——仓现名/路径未在 GitLab 上直查到；上游最新版本以 **Debian sid 源包版本 0.59.0-1**（`sources.debian.org/api/src/phosh-osk-stevia/`）为准，与 phosh/phoc 同日 release 节奏一致。
3. Debian 版本（`curl -s https://sources.debian.org/api/src/<pkg>/`）：
   - phosh：trixie `0.46.0-3+deb13u1`；forky/sid `0.59.0-1`。
   - phoc：trixie `0.46.0-1`；forky/sid `0.59.0-1`。
   - gmobile：trixie `0.3.1-1`；forky/sid `0.7.5-1`。
   - phosh-osk-stevia：forky/sid `0.59.0-1`；trixie **无包**（stevia 是 sid-only 新源包）。
   - 上限结论：**只升组件（留在 trixie）上限 = 0.46.0**；**升到 forky/sid 才能拿到 0.59.0 系**。sid 侧还连带要求 gnome-settings-daemon≥49、phosh-common 0.59、gnome-desktop-3-21≥51~alpha 等库链（`archive/20261219-reports-old/phosh059-podman-feasibility-20261129.md` §5）。
4. 我方补丁面（`for d in patches-userland/*/; do ls "$d"|grep -c '\.patch$'; done`；`grep -h '^+++' -r patches-userland --include=*.patch | sort | uniq -c | sort -rn | head -40`）：
   - 有 .patch 的目录：`upstream/` 3、`iio-sensor-proxy-20261128/` 3、`phoc-gesture-20261129/` 2、`phosh-reclaim-20261128/` 2、`camera-gralloc-20261028/` 1、`withdrawn/` 1；其余（gmobile、zh-ime、zh-ime-rime、waydroid-*、mjpgfeed、vibration-overlay）为源码/配置件非 .patch 形态，其中 `zh-ime-rime-20261123/` 内含 stevia 的 9 枚补丁（经 BUILD.md 记账，rebase 矩阵报告 §2）。
   - 热点文件：`src/pos-input-surface.c` ×6（stevia）、`src/iio-sensor-proxy.c` ×3、`src/app-tracker.c` ×3、`src/rotation-manager.c` ×2（phosh）、`src/layer-shell-effects.c` ×2（phoc）、`src/monitor-manager.c` ×2（phosh）等。
5. 哪些补丁已在最新上游（**引用现成报告结论，未重做 rebase**；来源 = `archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §2 逐件 grep 判据）：
   - **目前没有任何一枚存量补丁已被上游吸收**（phosh reclaim / report-scale / power-save MR !2005 / phoc honor-any-mode / syncobj / versiongate / 手势 !828 / gmobile elden.json !131 在 v0.59.0 / v0.7.5 树里均实测「未修/未含」）。
   - 已判可作废 2 枚：S5 haptic/0001、S11 sound/0002（0.59 `trigger_feedback()` 已覆盖该语义）。
   - 对 0.59 落地分类：A 12（零改动可投）/ B 8（≤15 行，仅 rime/0003 为 597 行中–大件）/ C 2（上游语义已废）。

## ③ 三条候选路线：准入前置与已知阻塞（不下决策）

**路线 A：发行版不动（trixie），只升组件**
- 准入前置：为 0.59 系组件自建本地包链（phosh+phoc+stevia+xdg-desktop-portal-phosh≥0.55+gsd≥49，gsd 得看能否在 trixie 库上编，podman 报告判断「gsd Depends 可落在 trixie 库」）；自建 = 自担后续 dpkg-divert/hold 维护（PITFALLS #654 教训）。
- 已知阻塞：phosh 0.59 的 sid-only 依赖链（libgnome-desktop-3-21≥51~alpha、libedataserver-1.2-28、wayland 1.26、xkbcommon 1.13、display-info3、drm 2.4.134）——aptitude 最优解含 **66 删**（`archive/20261219-reports-old/phosh059-podman-feasibility-20261129.md` §3.4），不存在「只换 4 个包」的解；stevia 在 trixie 无包，必须自打包。
- 我们的优势面：22 个逻辑件里 12 件对 0.59 零改动，且「按 0.46 投上游必被 NACK」——升 0.59 与上游化是同一件事的两面。

**路线 B：跟 Mobian 滚动（Debian + Mobian 设备层）**
- 准入前置（`archive/20261219-reports-old/distro-upstream-feasibility-20261121.md` §B2 定案口径）：内核必须是 **LTS**（Mobian 只收 LTS；我们现用 7.3/7.4 非 LTS ⇒ 需重基）；需要 `droid-juicer` 固件提取表 + `mobian-recipes` 的 `devices/qcom/configs/sm8750.toml`（现查该目录**无 sm8750**，我们是第一个 ⇒ 无先例可抄）。
- 已知阻塞：LTS 重基的版本账（报告估 6–10 人日，不含重基）；SM8750 无任何成型的 pmaports/Mobian port 参照；上机风险由内核重基带来（G1 面的回归）。
- 收益：phoc/phosh/stevia 版本随 Debian/Mobian 滚动自动对齐 0.59+，不再手工背组件包。

**路线 C：整机换发行版**
- 准入前置：为 elden/SM8750P 在目标发行版重做设备包（内核、固件、dtb、显示/触屏/sensor 栈全链），等于放弃当前已跑通的 trixie rootfs（1253 包、IME/桌面/waydroid 全部现态）。
- 已知阻塞：无第二个发行版对 SM8750 有现成支持（Mobian/PostmarketOS/UBports 三家现查均无成型 port，`distro-upstream-feasibility-20261121.md` §A/B）；D3 现态（单栈 IME、rime、haptic）全部要重验。
- 与 G1 关系最远：本路线的主要产出是「发行版可移植性证明」而非功能增量。

## ④ 为什么 2026-11-29 已判「不全量更新」

引用 `archive/20261219-reports-old/phosh059-podman-feasibility-20261129.md`（rootless podman sid/forky arm64 实测）：
1. **phosh 0.59 在 trixie 上不可解**：apt 原生解析器直接 unmet 退出 —— `Breaks: gnome-settings-daemon (<< 49) but 48.1-1 is to be installed` + `Breaks: phosh-osk-stub but 0.46.0-1 is to be installed` + sid-only 依赖链。
2. **aptitude 能解但解是劣的**：首个解 = 3 升 / 35 新 / **66 删**（把 gsd 整个删掉满足 Breaks）⇒ 任何解都必须动 GNOME 核心件或删功能件。
3. 清单外的连带件实测补上：`Breaks: xdg-desktop-portal-phosh (<< 0.55.0)`（设备 0.46.0-2）⇒ 路线 A 还要多升一件；wlroots 不构成约束（phoc 0.59 静态链入）。
⇒ 结论 = 「全对齐」不能用 trixie 的 apt 原生做，必须走 §③ 三条路线之一。

---

## 结论

- 设备 phosh/stevia/gmobile 与上游差距 = 13 个小版本，phoc（按自编二进制）仅 1 个小版本；差距集中在 **Debian trixie 的包版本**（0.46.0），不在我们实际编译/投递的树。
- 只升组件在 trixie 上被 phosh 0.59 的 `Breaks` 链（gsd<49 / osk-stub / xdg-portal-phosh<0.55 + sid-only 库）硬卡死；拿到 0.59 系只有 sid/forky（或自建包链）一条包级路。
- 存量 22 个逻辑件对 0.59 落地成本 A12/B8/C2，且按 0.46 投上游会被 NACK ——「升级」与「上游化」共用同一批工作量。
- 三条路线（trixie 自建组件 / Mobian 滚动 / 换发行版）的准入前置与阻塞已列于 §③，未下决策；Mobian 路线的硬前置 = 内核重基到 LTS + sm8750 recipes/juicer 配置（当前两者皆缺）。

产物：`/home/xuqianhui/y700-elden/archive/20261219-reports-old/align-userland-inventory-20261129.md`

> **更正（2026-11-29 父代理，同位补齐）**：本报告 §② 第 2 条「phosh-osk-stevia 仓现名未直查到（404）」**已作废** —— 上游仓现名 = **`World/Phosh/stevia`**（id 19269；`phosh-osk-stevia` 旧路径 404），同轮已在该仓实发 issue **#127** + MR **!344**（`patches-userland/stevia-keypad-backspace-20261129/SENT.md`）。
Verify：`ssh elden-root 'dpkg -l | grep -E "phosh|phoc|gmobile"'` ＋ `git ls-remote --tags https://gitlab.gnome.org/World/Phosh/phosh.git | tail -5` ＋ `curl -s https://sources.debian.org/api/src/phosh/ | head -c 600` ＋ `grep -h '^+++' -r patches-userland --include=*.patch | wc -l`
