# Mobian 7.3 投递形态改造（quilt + fragment 脚手架）— r73 2026-12-10

来源分支：`~/elden-cache/build/replay-20261129/pristine-7.2.15` 的 `wip/mobian-sm8750-7.3`
（HEAD `122410ba15e9`，base = tag `salsa-v7.3.8` = `5c986616`）。
范本：salsa `qcom-linux` 的 `wip/tiol/7.3-milos`（`debian/` 逐文件取回后按 sm8750 改键）。
产物目录：`patches/distro/mobian-sm8750-7.3-20261210/`（11 枚 quilt patch + debian/ 脚手架）。

## 0 结论

- **树级等价：达成（非 debian 路径 0 差异）**。series 按序 `git apply` 到干净的
  `salsa-v7.3.8` 导出树后 `git write-tree` = `77decb3f194c3f47cab9ea86eaaa3a25be3080fc`；
  `wip/mobian-sm8750-7.3^{tree}` = `b18ebb72749ada01c9280c05740c44f39e32e3b4`。
  两者 diff 限定 `:(exclude)debian` 后为 **0 文件** —— 唯一差异就是 wip 分支树内的
  21 个 `debian/` 打包文件（正是本轮要搬出树内的部分）。
- 把本轮新脚手架 `debian/` 叠进同一棵应用后净树再 write-tree =
  `879ebde1817a0443a984cf301fbc058f8972ea39`，与 wip 树对比**非 debian 路径仍 0 差异**；
  残差全部在 `debian/` 内且均为**有意变更**（版本 7.2.15→7.3.8、Source 改名、
  `config/arm64/config.elden`（12025 行整树配置）换成 660 行 fragment、quilt series、
  去掉 milos 范本带的 regdb patch 属范本差异、README 改名）。
- **patch 枚数：11**（162 文件，+15858/−655，与总 diff 的非 debian 部分逐数吻合）。
- `config/sm8750.config` = 660 行（y/m 522 + 显式 not-set 138），略超任务书 100–600
  量级上限但同一量级；由 elden 实配置（`config.elden` 经 7.3.8 olddefconfig 解析）中
  扣除三层公共 fragment（debian/debian.arm64/mobian）已覆盖符号后按子系统筛出。

## 1 debian/ 脚手架改动清单（相对 milos 范本）

| 项 | 范本值 | 本轮值 |
|---|---|---|
| `rules` `KVER/KVENDOR/KREL` | 7.3 / milos / `$(KVER)-$(KVENDOR)` | **7.3 / sm8750 / 不变** |
| `control(.in)` `Source:` | `linux-7.3-milos` | **`linux-7.3-sm8750`** |
| `control(.in)` `Package:` | `linux-image-7.3-milos` / `linux-headers-…` | **`linux-image-7.3-sm8750`** / `linux-headers-7.3-sm8750` |
| `control` Homepage/Vcs | `…/kernels/qcom-linux` | 不变（沿用 qcom-linux 仓，未随 @KVENDOR@ 展开） |
| `changelog(.in)` 首行 | `linux-7.3-milos (7.3.7-1) unstable; urgency=medium` | **`linux-7.3-sm8750 (7.3.8-1) unstable; urgency=medium`**（.in 保持 @KVER@/@KVENDOR@ 占位） |
| `gbp.conf(.in)` | `debian-branch = mobian-milos-7.3`、`debian-tag = mobian/milos-%(version)s` | **`debian-branch = mobian-sm8750-7.3`、`debian-tag = mobian/sm8750-%(version)s`**（.in 模板 = `mobian-@KVENDOR@-@KVER@` / `mobian/@KVENDOR@-%(version)s`）；`upstream-tag = upstream/%(version)s`、`upstream-branch = linux-7.3.y` 不变 |
| `watch(.in)` | `dversionmangle=s/\+milos$//` | **`s/\+sm8750$//`**；URL 已是 `kernel/v7.x/ linux-(7.3\.?\d*)` |
| `README.milos-linux` | 来源仓 + 同步日期两行体 | **`README.sm8750-linux`**：`* sm8750: https://github.com/xuqianhui/elden-linux …` + `* sm8750: 2026-12-10` |
| `config/{debian,debian.arm64,mobian}.config` | — | **逐字节取范本**（未改任何公共层） |
| `config/sm8750.config` | （milos.config 574 行） | 新写 **660 行**（§0 口径；`# CONFIG_X is not set` 风格与 milos 一致） |
| `config/check_config.sh` / `last-update` | 示例 `sc7280` / `2026-01-29` | 示例改 `sm8750` / `2026-12-10` |
| `source/format` | `3.0 (quilt)` | 不变 |
| 其余（arch、copyright(.in)、README.source、upstream/signing-key.asc、rules 生成链） | — | 逐字节沿用范本（copyright 内仓 URL 已是 qcom-linux） |

## 2 series 分组表（11 枚，按序可应用、不丢改动）

| patch | 文件数 | +/- |
|---|---|---|
| `sm8750/0001-dt-bindings.patch` | 24 | +1128/−9 |
| `sm8750/0002-arm64-dts.patch` | 3 | +3727/−4 |
| `sm8750/0003-arm64-configs.patch` | 13 | +163/−10 |
| `sm8750/0004-drm-msm.patch` | 25 | +1667/−148 |
| `sm8750/0005-media.patch` | 30 | +3692/−97 |
| `sm8750/0006-wireless-bt.patch` | 13 | +1356/−26 |
| `sm8750/0007-sound.patch` | 8 | +614/−13 |
| `sm8750/0008-usb.patch` | 14 | +433/−84 |
| `sm8750/0009-input.patch` | 7 | +1703/−246 |
| `sm8750/0010-platform.patch` | 21 | +1359/−17 |
| `sm8750/0011-misc.patch` | 4 | +16/−1 |
| **合计** | **162** | **+15858/−655** |

每枚补了标准邮件头（`From:`/`Date:`/`Subject:`/`---` + diffstat），正文一句来源说明；
grouping 按路径/子系统（dt-bindings / dts / configs / drm / media / wireless+bt / sound /
usb / input / platform(clk,phy,pci,pmdomain,power,regulator,iommu,firmware,include) /
misc(coresight,ntsync,root README)）。wip 树内的 `debian/**` 21 文件不进 series（由
脚手架承担）。`series` 11 行，条目形如 `sm8750/0001-dt-bindings.patch`。

注：0003 里含 `arch/arm64/configs/*`（旧树内 defconfig 体系）——Mobian 形态下这些
最终应随 fragment 化消失，但本轮判据是「不丢改动」，故保留进 patch；后续提 MR 前可裁。

## 3 树级等价读数

```bash
git -C ~/elden-cache/build/replay-20261129/pristine-7.2.15 \
  worktree add /tmp/mobian-quilt-check salsa-v7.3.8
while read -r pl; do git -C /tmp/mobian-quilt-check apply --whitespace=nowarn \
  <patchdir>/"$pl"; done < debian/patches/series        # 11/11 全部成功
cd /tmp/mobian-quilt-check && git add -A && git write-tree
# → 77decb3f194c3f47cab9ea86eaaa3a25be3080fc
git -C ~/elden-cache/build/replay-20261129/pristine-7.2.15 \
  rev-parse wip/mobian-sm8750-7.3^{tree}
# → b18ebb72749ada01c9280c05740c44f39e32e3b4
git diff --stat 77decb… b18ebb… -- . ':(exclude)debian'   # → 0 文件（空输出）
```

叠上脚手架 debian/（`git add -A -f`，上游 `.gitignore:91` 忽略 `/debian/`，需 `-f`）
后 write-tree = `879ebde1817a0443a984cf301fbc058f8972ea39`；
`git diff --name-only b18ebb… 879ebde… | grep -cv '^debian/'` = **0**。
worktree 已用毕 `worktree remove`。

## 4 下一手（push 分支 + 开 draft MR）

1. 在 fork `xuqianhui/qcom-linux` 从 salsa 主仓 `upstream/7.3.8`（= `5c986616`，即本仓
   `salsa-v7.3.8`）切目标分支 `mobian-sm8750-7.3`（**只放 upstream 导入，根目录无 debian/**）。
2. 打包分支 `wip/tiol/7.3-sm8750`：目标分支 + 4 个纯打包 commit（Add Debian packaging /
   d/patches: import sm8750 patches / d/patches: add Mobian patches / d/changelog 7.3.8-1），
   内容 = 本目录 `debian/`（series 先按 milos 同款拆分风格校验 `quilt push -a` 一遍再推）。
3. 开 draft MR `wip/tiol/7.3-sm8750 → mobian-sm8750-7.3`，description 对齐 `!65` 风格
   （一句话 + 已知遗留，如 sm8750.config 未过 olddefconfig 终检、arch/arm64/configs 待裁）。
   投递前按 §7 逐次批准 + `scripts/send-approval.sh --request`。
4. 本轮未 push / 未 commit 到 salsa / 未发 MR / 未写设备 / 未动 lane b 产物。
