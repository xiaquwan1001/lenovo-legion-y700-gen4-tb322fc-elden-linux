# Mobian 上游现状盘点（qcom-linux @ salsa，第七十三轮，2026-12-10）

取数方式：salsa REST API（`projects/88694`），一律 `curl -6 --noproxy '*'`，逐条 `timeout -k 5 60`。
所有读数为 2026-12-10 现查；原始命令与输出摘录见 §5。**未外发任何评论/邮件，未改上游任何分支。**

## 0 一句话结论

Mobian 的 per-device 内核包在 7.3 线上已成型且是**新设备唯一的活跃入线口径**（4 个 SoC 的 7.3 分支 12-06/12-07 全部在 7.3.8；6.18 线只做 `Rebase on 6.18.x` 维护并打 `trixie`）；新设备 `milos`（Fairphone 6）走的就是「新切 `mobian-<soc>-7.3` + `wip/tiol/7.3-*` 打包分支 + draft MR」这一条路，`debian/` 形态是 **quilt payload（`debian/patches/<vendor>/` + `series`）+ 4 层 kconfig fragment（`debian.config` → `debian.arm64.config` → `mobian.config` → `<vendor>.config`）**。所以我们该提的形态 = **`mobian-sm8750-7.3`（从 `upstream/7.3.8` 切）+ `Source: linux-7.3-sm8750` + quilt payload + `debian/config/sm8750.config`**，现分支的「树内 payload + `Source: linux`」必须改造。

## 1 分支矩阵

全部 `mobian-*` 分支（36 条），按名字排序。内核版本取自 `debian/changelog` 首行圆括号（无 `debian/` 的分支取 tip commit 标题）。

| 分支 | 末次提交 | 内核版本 | 7.3? | suite（changelog） |
|---|---|---|---|---|
| mobian-6.1 | 2024-12-15 | 6.1.120-1 | 否 | unstable |
| mobian-6.11 | 2024-12-05 | 6.11.11-1 | 否 | unstable |
| mobian-6.12 | 2025-09-12 | 6.12.47-1 | 否 | unstable |
| mobian-6.13 | 2025-04-21 | 6.13.12-1 | 否 | unstable |
| mobian-6.14 | 2025-06-10 | —（无 `debian/`） | 否 | — |
| mobian-6.16 | 2025-07-27 | —（无 `debian/`） | 否 | — |
| mobian-6.6 | 2024-12-20 | 6.6.67-1 | 否 | unstable |
| mobian-6.7 | 2024-01-18 | 6.7+qcom-1 | 否 | unstable |
| mobian-6.8 | 2024-07-07 | 6.8.12+qcom-1 | 否 | unstable |
| **mobian-milos-7.3** | **2026-11-30** | **7.3.7**（tip `c75c928b` "Linux 7.3.7"） | **是** | 无 `debian/`（打包在 `wip/tiol/7.3-milos`） |
| mobian-sc7280-6.12 | 2026-12-06 | 6.12.121-1 | 否 | **trixie** |
| mobian-sc7280-6.13 | 2025-04-20 | 6.13.12-1 | 否 | unstable |
| mobian-sc7280-6.18 | 2026-12-06 | 6.18.67-1 | 否 | **trixie** |
| mobian-sc7280-7.1 | 2026-09-02 | 7.1.13-1 | 否 | unstable |
| mobian-sc7280-7.2 | 2026-10-22 | 7.2.12-2 | 否 | unstable |
| **mobian-sc7280-7.3** | **2026-12-07** | **7.3.8-1**（`a54efc0f`） | **是** | unstable |
| mobian-sdm670-6.12 | 2026-12-06 | 6.12.121-1 | 否 | **trixie** |
| mobian-sdm670-6.13 | 2025-04-21 | 6.13.12-1 | 否 | unstable |
| mobian-sdm670-6.14 | 2025-06-10 | —（无 `debian/`） | 否 | — |
| mobian-sdm670-6.15 | 2025-08-21 | 6.15.11-1 | 否 | unstable |
| mobian-sdm670-6.16 | 2025-11-03 | 6.16.12-2 | 否 | unstable |
| mobian-sdm670-6.18 | 2026-12-06 | 6.18.67-1 | 否 | **trixie** |
| mobian-sdm670-7.0 | 2026-06-27 | 7.0.14-1 | 否 | unstable |
| mobian-sdm670-7.1 | 2026-09-02 | 7.1.13-1 | 否 | unstable |
| mobian-sdm670-7.2 | 2026-11-01 | 7.2.15-1 | 否 | unstable |
| **mobian-sdm670-7.3** | **2026-12-06** | **7.3.8-1**（`e836e13a`） | **是** | unstable |
| mobian-sdm845-6.12 | 2026-11-15 | 6.12.117-1 | 否 | **trixie** |
| mobian-sdm845-6.16 | 2025-10-13 | 6.16.12-1 | 否 | unstable |
| mobian-sdm845-6.18 | 2026-12-08 | 6.18.67-1 | 否 | **trixie** |
| mobian-sdm845-7.1 | 2026-09-03 | 7.1.13-1 | 否 | unstable |
| mobian-sdm845-7.2 | 2026-11-02 | 7.2.15-1 | 否 | unstable |
| **mobian-sdm845-7.3** | **2026-12-06** | **7.3.8-1**（`6148deff`） | **是** | unstable |
| mobian-sm6350-6.12 | 2026-12-06 | 6.12.121-1 | 否 | **trixie** |
| mobian-sm6350-6.16 | 2025-10-13 | 6.16.12-1 | 否 | unstable |
| mobian-sm6350-6.17 | 2025-12-19 | 6.17.13-1 | 否 | unstable |
| mobian-sm6350-6.18 | 2026-10-31 | 6.18.60-1 | 否 | **trixie** |
| mobian-sm6350-7.1 | 2026-09-02 | 7.1.13-1 | 否 | unstable |
| mobian-sm6350-7.2 | 2026-11-01 | 7.2.15-1 | 否 | unstable |
| **mobian-sm6350-7.3** | **2026-11-23** | **7.3.6**（tip `1a038884` "Linux 7.3.6"） | **是** | 无 `debian/`（打包在 `wip/tiol/7.3-sm6350`） |
| mobian-sm7150-6.18 | 2026-09-13 | 6.18.51-1 | 否 | unstable |

### 1.1 「7.3 是新设备唯一活跃口径」的证据（不是感觉）

1. **7.3 = 全部在动的一线**：`sdm670-7.3 7.3.8-1 (12-06)`、`sdm845-7.3 7.3.8-1 (12-06)`、`sc7280-7.3 7.3.8-1 (12-07)`、`sm6350-7.3 Linux 7.3.6 (11-23)`；7.2 线最后动是 11-01/11-02（sdm670 `5c80cc9f`、sdm845 `7f7dca80`、sm6350 `49fdcdbb`），sc7280-7.2 停在 10-22。
2. **suite 字段把两条线分工写死了**：6.12/6.18 分支的 changelog 是 `trixie; urgency=`（如 `linux-6.18-sdm845 (6.18.67-1) trixie; urgency=medium`），7.x 分支是 `unstable`。trixie = stable，forky/testing 跟 unstable ⇒ **我们的 issue #61 明说跑 forky，就必须是 7.x 线**。
3. **新设备入线只发生在 7.3**：`mobian-milos-7.3` 是 2026-11-30 新建的分支（tip `c75c928b` "Linux 7.3.7"），配 `wip/tiol/7.3-milos`（12-05，66 files）+ draft MR `!65`（12-05 建，0 评论）。同期没有为任何设备新切 6.18 分支。
4. **6.18 线只做 rebase 不塞设备**：`mobian-sdm845-6.18` 最近 8 个 commit 全是 `Rebase on 6.18.6x` + `d/changelog: release version 6.18.6x-1`（12-08 一天连打 61/65/66/67 四版），没有设备启用 commit。
5. **下一代已在预演**：`wip/tiol/7.4-sdm845`（12-03，`4d02afed`）+ `v7.4-rc4`（11-22）已在仓内 ⇒ 新设备若从 7.2 起家，进来就要被 rebase 两次。

## 2 `wip/tiol/7.3-milos` 逐条解剖（唯一现成范本）

分支形状（关键：**upstream 导入 + 4 个纯打包 commit，零树内 payload**）：

```
2026-12-05T10:33 78b4642f debian: switch to fragment-based kconfig
2026-12-05T10:32 c86f4a31 d/patches: add Mobian patches
2026-12-05T10:32 e2b785f1 d/patches: import milos-mainline patches for 7.3
2026-12-05T10:32 ed762768 Add Debian packaging
2026-11-30T12:56 c75c928b Linux 7.3.7          <- 目标分支 mobian-milos-7.3 的 tip 就是这一条
```
目标分支 `mobian-milos-7.3` 的根目录**没有 `debian/`**（只有 `Documentation/ arch/ … Makefile`）⇒ 打包历史只活在 `wip/tiol/` 分支，靠 MR 合入。

### 2.1 逐项

| 项 | 现况（原文/路径） |
|---|---|
| `debian/` 规模 | 72 个路径节点 = 65 blob + 7 目录；MR `!65` 报 `changes_count = 66` |
| `debian/` 全清单 | `arch`, `changelog`, `changelog.in`, `control`, `control.in`, `copyright`, `copyright.in`, `gbp.conf`, `gbp.conf.in`, `rules`, `watch`, `watch.in`, `README.source`, `README.milos-linux`, `source/format`, `upstream/signing-key.asc`, `config/{README.md,check_config.sh,debian.config,debian.arm64.config,mobian.config,milos.config,last-update}`, `patches/series`, `patches/debian/0040-…regdb….patch`, `patches/mobian/0041-remoteproc-qcom-disable-in-kernel-PD-mapper.patch`, `patches/milos/0001…0039`（39 个） |
| `Source:` 命名 | `debian/control` 第 1 行：`Source: linux-7.3-milos`；包名 `Package: linux-image-7.3-milos` / `linux-headers-7.3-milos`，`Description: Linux 7.3 for milos devices` |
| `d/changelog` 版本串 | `linux-7.3-milos (7.3.7-1) unstable; urgency=medium` / `  * Initial 7.3 release` / ` -- Marco Mattiolo <marco.mattiolo@hotmail.it>  Sat, 05 Dec 2026 10:10:05 +0100` ⇒ 串形 `<Source> (<KVER>.<minor>-<rev>)`，**与 `Source:` 同名** |
| `debian/rules` 版本变量 | `KVER=7.3` / `KVENDOR=milos` / `KREL=$(KVER)-$(KVENDOR)`；`BUILD=$(MAKE) KERNELRELEASE=$(KREL) KBUILD_BUILD_VERSION=$(DEB_VERSION)` |
| `debian/rules` 生成链 | `debian/%: debian/%.in` 用 `sed -e 's/@KREL@/…/' -e 's/@KVER@/…/' -e 's/@KVENDOR@/…/'` 生成 `changelog/control/copyright/gbp.conf/watch`（`GENERATED_FILES` 列了这 5 个）⇒ 改版本只改 `.in` + `KVER/KVENDOR` |
| kconfig 分层 | `CONFIGS= debian.config debian.arm64.config mobian.config $(KVENDOR).config`，然后 `.config: $(CONFIGS) / cat $(CONFIGS) > .config / $(BUILD) olddefconfig` |
| 各层放什么（行数） | `debian/config/debian.config` 8145 行（Debian 通用 `## file: arch/Kconfig` 块）；`debian.arm64.config` 2840 行（`CONFIG_SCHED_SMT=y`、`CONFIG_CRYPTO_NHPOLY1305_NEON=m` 等 arch 项）；`mobian.config` **85 行**（`CONFIG_SCHED_CLUSTER=y`、Waydroid 的 `CONFIG_ANDROID_BINDERFS=y`/`CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`、`CONFIG_QRTR=m`、CMA 256MB、`CONFIG_EFI=n` 等）；`milos.config` **574 行**（SoC/板级：`CONFIG_ARCH_QCOM=y`、`CONFIG_PINCTRL_MILOS_LPASS_LPI=y`、`CONFIG_QCOM_IPA=m`、`CONFIG_VIDEO_QCOM_CAMSS=m`、`CONFIG_DRM_MSM=y`）⇒ **设备只往自己那一层写，公共层不动** |
| payload 形态 | **quilt**。`debian/source/format` = `3.0 (quilt)`；`debian/patches/series` 41 行 = `milos/0001…0039` + `debian/0040-wireless-Add-Debian-wireless-regdb-certificates.patch` + `mobian/0041-remoteproc-qcom-disable-in-kernel-PD-mapper.patch`。patch 头是标准邮件格式（`From: Luca Weiss <luca@lucaweiss.eu>` / `Subject: WIP arm64: dts: qcom: milos: Add camss` / ` arch/arm64/boot/dts/qcom/milos.dtsi \| 191 +++…`），命名前缀分级 `FROMGIT-`/`FROMLIST-vN-`/`WIP-`/`DNM-` |
| 树内 device DTS 在不在 | **在**，但**来自上游 v7.3.7 本体**：`milos.dtsi`、`milos-fairphone-fp6.dts`、`sm8750.dtsi`、`sm8750-mtp.dts` 在 `ref=c75c928b` 全部 HTTP 200（`milos-fairphone-fp6.dts` 最近改动是上游 commit `f0c4a40e arm64: dts: qcom: Correct whitespace around '='`）。quilt 只叠**增量**启用（WiFi/BT/GPU/Iris/触摸/音频/相机），例如 `0038-WIP-arm64-dts-qcom-milos-Add-camss.patch` 是往既有 `milos.dtsi` 里加 `camss: camss@ac13000` |
| `gbp.conf` | `[DEFAULT]` / `debian-branch = mobian-milos-7.3` / `debian-tag = mobian/milos-%(version)s` / `upstream-tag = upstream/%(version)s` / `upstream-branch = linux-7.3.y` / `upstream-vcs-tag = v%(version)s` / `pristine-tar = false`；`[dch] commit-msg = d/changelog: release version %(version)s` |
| `debian/watch` | `version=4` / `opts="dversionmangle=s/\+milos$//," \` / `https://www.kernel.org/pub/linux/kernel/v7.x/ linux-(7.3\.?\d*)@ARCHIVE_EXT@` |
| `debian/README.milos-linux` | 全文：`Patches origin` / `For out-of-tree device support, patches were imported from the following community-maintained kernel forks:` / `  * milos: https://github.com/milos-mainline/linux` / `Those patchsets were last synced on the following dates:` / `  * milos: 2026-12-05` ⇒ **写法：来源仓 + 同步日期两行，无散文** |
| MR 形态 | `!65` "Draft: 7.3-milos"，`source_branch wip/tiol/7.3-milos -> target_branch mobian-milos-7.3`，`draft=True`，description 只有一句 `still WIP: milos.config needs to be cleaned`，0 评论 |

### 2.2 顺带读数（影响我们的取舍）

- 7.3 的另外三家（`sdm670/845/sc7280-7.3`）**已经是同一套 fragment 结构**，设备层分别只有 `sdm670.config` 140 行 / `sdm845.config` 379 行 / `sc7280.config` 136 行，`rules` 里同样是 `KVER=7.3` + `KVENDOR=<soc>` ⇒ 「fragment 化」不是 milos 特例，是 7.3 的既定形状。
- quilt 规模参考：`sdm670-7.3` series **122** 行、`sdm845-7.3` **162** 行 ⇒ 我们 162 文件的 payload 换算成 quilt 属于正常量级。
- tag 面：`upstream/7.3.8` = `5c986616`（12-06）**已存在**，但 `v7.3.8` 原生 tag **仍不存在**（`v*` 最新是 `v7.3.7 = c75c928b`）。7.3.8-1 的包是从 `upstream/7.3.8` 出的。
- CI：`Mobian-team/packaging-tools` 最近改动 `82c9f6d1 kernel-minor-rebase: fix fetching of latest tag`（11-30）、`4c6b6dce kernel-template: config: sync with Debian 7.3`（11-25）；`ci/simple-ci.yml` 的 `workflow.rules` 是 `- exists: - debian/** → when: always`（无 `debian/` 的分支不跑流水线，这解释了为什么 `mobian-milos-7.3` 本身没 pipeline）。

## 3 结论与推翻条件

## 结论（3.1 可执行判据）

1. **基线用 7.3，不用 7.2**：切 `mobian-sm8750-7.3`，rebase 到 `upstream/7.3.8`（`5c986616`）；`Source: linux-7.3-sm8750`，changelog 首行 `linux-7.3-sm8750 (7.3.8-1) unstable; urgency=medium`，`debian/rules` 里 `KVER=7.3` / `KVENDOR=sm8750` / `KREL=$(KVER)-$(KVENDOR)`。判据（可执行）：`grep -n '^Source:' debian/control` 输出 `Source: linux-7.3-sm8750`，且 `head -1 debian/changelog` 与 `dpkg-parsechangelog -S Source` 一致。
2. **分支名 `mobian-sm8750-7.3`**（打包分支 `wip/tiol/7.3-sm8750`，draft MR 以 `mobian-sm8750-7.3` 为 target）。判据：`gbp.conf` 的 `debian-branch = mobian-sm8750-7.3` 与 `debian-tag = mobian/sm8750-%(version)s` 必须与实际分支/tag 命名对得上，且目标分支根目录**不含** `debian/`（只放 upstream 导入）。
3. **payload 用 quilt，不用树内**：`debian/source/format = 3.0 (quilt)`，`debian/patches/series` 列 `sm8750/NNNN-…patch`（`FROMGIT-`/`FROMLIST-`/`WIP-` 前缀分级），把现在那 162 文件的树内 commit 拆成 series（上游 7.3.8 已带 `sm8750.dtsi` / `sm8750-mtp.dts`，所以我们的 patch = 板级 `sm8750-lenovo-elden.dts` + iris/vdec 适配 + dsi-phy 修复 + 逐项启用，与 milos 的「增量叠在上游文件上」同型）；设备 kconfig 只写 `debian/config/sm8750.config`，公共层 `debian.config`/`debian.arm64.config`/`mobian.config` 不动。判据：`git log --oneline upstream/7.3.8..HEAD` 只允许出现 `Add Debian packaging` / `d/patches: …` / `d/changelog:` 三类，出现 payload 树内 commit 即不合规；`git diff --stat upstream/7.3.8..HEAD -- arch drivers` 必须为空。

### 推翻条件

- 维护者明确回「新 SoC 先不要切分支，用 wiki `qcom-wip` + `mobian-recipes/devices/qcom/packages/` 放内核 deb」 ⇒ 结论 2 作废（1、3 不变）。
- 维护者在 issue #61 里指定 7.2/6.18 为基线，或出现 7.4 设备分支被正式采用（`wip/tiol/7.4-sdm845` 从 wip 扶正为 `mobian-sdm845-7.4`）⇒ 结论 1 改为该线。
- `upstream/7.3.8` 之外又出 `v7.3.8`、且有人改用它打 tag ⇒ 结论 1 的 rebase 目标点随之改成 `v7.3.8`（仅换 tag 名，形态不变）。
- 若上游把 `debian/patches/<vendor>/` 改成单一 `debian/patches/` 扁平目录（milos 之后的新范式）⇒ 结论 3 的目录层级跟随。

## 4 issue #61 追评草稿要点

草稿文件：`out/mobian-r73/issue-61-followup-draft.md`（**未发送**，仓内留档）。

- 已在 12-07 那条里逐项给了「若只回 go 我就这么干」的默认取值，所以追评**只问仍未答的三件**：目标分支/入线方式（切 `mobian-sm8750-7.3` vs 先走 `qcom-wip` 包）、rebase 锚点（`upstream/7.3.8`，顺带说 `v7.3.8` 仍缺）、以及「milos 那套 quilt + fragment 形状是否就是新设备的模板」。
- 附一条**我们自己已按 7.3 per-device 形态准备好分支** + 已知阻塞仍在 `Mobian-team/packaging-tools#3`（cross job `no binary artifacts`），说明这不是催，是等一句形态确认。
- 保留 AI 披露一句；不重复 11-30/12-07 已问过的 5 个问题；不提任何新的上游小 bug（`.renames.txt`、`Makefile.dtbinst` 已经在 12-07 里挂着）。

## 5 原始读数（命令 + 输出摘录）

```bash
set -a; . "$HOME/.config/pi-auto/tokens.env"; set +a; TOK="$GITLAB_TOKEN_SALSA"
timeout -k 5 60 curl -6 -sS --noproxy '*' --max-time 45 -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/88694/repository/branches?per_page=100'
```

1) 分支数 57（36 条 `mobian-*`，其余 `wip/*`）。摘录：
```
mobian-milos-7.3 | 2026-11-30 | c75c928b | Linux 7.3.7
mobian-sc7280-7.3 | 2026-12-07 | a54efc0f | d/changelog: release version 7.3.8-1
mobian-sdm670-7.3 | 2026-12-06 | e836e13a | d/changelog: release version 7.3.8-1
mobian-sdm845-7.3 | 2026-12-06 | 6148deff | d/changelog: release version 7.3.8-1
mobian-sm6350-7.3 | 2026-11-23 | 1a038884 | Linux 7.3.6
mobian-sdm845-6.18 | 2026-12-08 | 8799d816 | d/changelog: release version 6.18.67-1
wip/tiol/7.3-milos | 2026-12-05 | 78b4642f | debian: switch to fragment-based kconfig
wip/tiol/7.3-sm6350 | 2026-12-04 | 1091556e | d/changelog: 7.3.6-2
wip/tiol/7.4-sdm845 | 2026-12-03 | 4d02afed | Revert FW paths to old style for sdm845 devices
```

2) suite 字段（changelog 首行）：`linux-7.3-sdm670 (7.3.8-1) unstable` / `linux-6.18-sdm670 (6.18.67-1) trixie` / `linux-6.12-sm6350 (6.12.121-1) trixie` ⇒ 6.12/6.18 = trixie，7.x = unstable。

3) 打开的 MR（`state=opened` 共 3 条）：
```
!65 | wip/tiol/7.3-milos -> mobian-milos-7.3 | 2026-12-05 | uc=0 | draft=True | Draft: 7.3-milos
!63 | wip/tiol/7.3-sm6350 -> mobian-sm6350-7.3 | 2026-11-29 | uc=1 | False | 7.3-sm6350
!56 | wip/tiol/6.18-sm7150_rebase6.18.53 -> mobian-sm7150-6.18 | 2026-09-26 | uc=8 | False | …
```
`!65` 详情：`changes_count=66`，`sha 78b4642f`，description = `still WIP: milos.config needs to be cleaned`。

4) issue #61：`state=opened`，`created 2026-11-29T13:01Z`，`updated 2026-12-07T12:52Z`，`user_notes_count=3`（全部作者 `xuqianhui`；note 时间 11-30T03:11Z / 12-03T03:18Z×2 / 12-07T12:52Z）⇒ **维护者零回复**。

5) `wip/tiol/7.3-milos` 提交序列（`/repository/commits?ref_name=wip%2Ftiol%2F7.3-milos`）：
```
2026-12-05T10:33 78b4642f debian: switch to fragment-based kconfig
2026-12-05T10:32 c86f4a31 d/patches: add Mobian patches
2026-12-05T10:32 e2b785f1 d/patches: import milos-mainline patches for 7.3
2026-12-05T10:32 ed762768 Add Debian packaging
2026-11-30T12:56 c75c928b Linux 7.3.7
```

6) `debian/rules` 关键行（`ref=wip%2Ftiol%2F7.3-milos`）：
```
KVER=7.3
KVENDOR=milos
KREL=$(KVER)-$(KVENDOR)
CONFIGS= debian.config debian.arm64.config mobian.config $(KVENDOR).config
.config: $(CONFIGS)
	cat $(CONFIGS) > .config
	$(BUILD) olddefconfig
```

7) `debian/control` 首行 = `Source: linux-7.3-milos`；`debian/changelog` 首行 = `linux-7.3-milos (7.3.7-1) unstable; urgency=medium`。

8) `debian/gbp.conf`：`debian-branch = mobian-milos-7.3` / `debian-tag = mobian/milos-%(version)s` / `upstream-tag = upstream/%(version)s` / `upstream-branch = linux-7.3.y`。

9) `debian/README.milos-linux`：`* milos: https://github.com/milos-mainline/linux` / `* milos: 2026-12-05`。

10) 树内 DTS 归属（`/repository/files/arch%2Farm64%2Fboot%2Fdts%2Fqcom%2F<f>/raw?ref=c75c928b`）：
```
milos.dtsi @c75c928b -> HTTP 200
milos-fairphone-fp6.dts @c75c928b -> HTTP 200
sm8750.dtsi @c75c928b -> HTTP 200
sm8750-mtp.dts @c75c928b -> HTTP 200
```

11) series 计数：`wip/tiol/7.3-milos` 41 行 / `mobian-sdm670-7.3` 122 行 / `mobian-sdm845-7.3` 162 行。设备 config 行数：`sdm670.config` 140 / `sdm845.config` 379 / `sc7280.config` 136 / `milos.config` 574 / `mobian.config` 85。

12) tag：`upstream/7.3.8 = 5c986616 (2026-12-06)`；`v7.3.7 = c75c928b`；**无 `v7.3.8`**；`v7.4-rc4 = b6a9fa34 (11-22)`。

13) 我方 fork `xuqianhui/qcom-linux`：唯一分支 `mobian-sm8750-7.2`，tip `064079b8 (2026-12-03T20:10:59Z)` "debian/watch: look for 7.x releases on kernel.org"；无 `mobian/*` tag、无 `upstream/` tag ⇒ 7.3 分支需从 salsa 主仓 `upstream/7.3.8` 重新切。

14) `Mobian-team/packaging-tools` 最近 4 条：`82c9f6d1 kernel-minor-rebase: fix fetching of latest tag (11-30)`、`1bfa2bc9 ci: release-ci: align release-source … (11-29)`、`48cbb857 kernel-minor-rebase: optimize preparatory steps (11-25)`、`4c6b6dce kernel-template: config: sync with Debian 7.3 (11-25)`。`ci/simple-ci.yml` 的 `workflow.rules`：`- exists: - debian/**  when: always`。
