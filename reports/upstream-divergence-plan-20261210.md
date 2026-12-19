# 分叉度量与基线对齐方案（内核 7.3.6 → 上游）

> 取数时点：CST 2026-12-10 22:1x（`date` = `2026年12月10日 22:12 CST` / UTC 14:12）。
> 同题两件 `reports/upstream-replacement-inventory-20261211.md`（逐件替代判定）与
> `reports/divergence-convergence-20261211.md`（第一批收敛 + 上机验收）**文件名标 20261211，实际写于 CST 12-10 21:2x / 22:0x**。
> 本文不重复它们的逐件判定，只补两件都缺的东西：**分叉的量（多少文件、多少行、和哪一级上游撞）** 与 **分阶段对齐方案**。
> 树 = `build/replay-20261129/pristine-7.3.6`（分支 `daily-736-clean`，HEAD `b479fc447` = 在机 `7.3.6-…-gb479fc4471fd`，设备现查 12-10 22:1x 一致）。
> 上游现值全部现查：`www.kernel.org/releases.json`、`git.kernel.org/plain/<path>?h=v7.4-rc6`、`cdn.kernel.org/.../v7.x/incr/`。

---

## 0 一页结论（全部为实测数字）

**基线位置**：我们的基点 = **stable 7.3.6**（tarball sha `8183d475…`）；上游 stable = **7.3.8**（2026-12-06）、mainline = **7.4-rc6**（2026-12-06，7.4 收尾期）、longterm = 6.18.67。⇒ **落后 stable 2 个点版本、落后 mainline 一个开发周期**。

**下游增量**（`git diff --numstat v7.3.6-base..HEAD`）：**7 提交 / 161 文件 / +15860 −713**。
其中一枚提交（`3a3f694f2` "elden payload v2"）独占 **148 文件 / +15443 −674（96%）**，是单点大杂烩。

**161 文件按上游 7.4-rc6 的对照**（逐文件取 `?h=v7.4-rc6` 与 `v7.3.6-base` blob 比 sha256）：

| 档 | 文件数 | 含义 |
|---|---|---|
| **D 上游已改** | **78** | 抬到 7.4 时必须合并/重贴 = **真实冲突面** |
| **C 上游未动** | **57** | 纯本地增量，抬基线机械保留即可 |
| **A 上游无此文件** | **26** | 新文件（含 11 个 `configs/*.config` 碎片）；要么等上游化，要么永久本地 |

**抬到 7.3.8 的成本很小**：7.3.7+7.3.8 两个增量补丁合计触及 **1479 个文件**，与我们 161 个文件**只重叠 13 个**；这 13 个里我们这边的改动也不大（最大 +696/−2 = `pwrseq-qcom-wcn.c`，其次 `hci_qca.c` +381/−6、`btqca.c` +54/−7）。

**抬到 7.4 的成本集中在 5 个上游重构区**（D 档里的硬骨头）：iris（上游 `formats[]` 去索引 + UBWC 门控）、`panel-novatek-nt36536.c`、camss、ath12k（上游异步 probe）、dwc3（v17 在飞）；其余 60 余文件是上游小改。**照现状直接 `git rebase` 一定会在这 5 区炸**——必须先"按上游新形状重贴"，这就是 §4 S2。

**能靠"抬基线"白送掉的本地件只有 2 项**：`wl2868c`（regulator `for-7.5`）与 fastrpc `qcom,non-secure-domain`（M10 已 Applied）⇒ **都要 7.5 才有**，7.4 白送不了；7.4 白送的只有 a830 chip id 取 `0x44050001`（上游 7.4 已是）与 q6apm dest domain（已回移）。

**设备侧（现查 `apt-mark showhold` / `dpkg-divert --list`）**：**7 个 hold**（phoc、phosh、phosh-common、phosh-osk-stevia、iio-sensor-proxy、libssc2、libssc-bin）、**2 个 divert**（phoc、stevia），`dpkg -V` 空。Mesa 已回发行版（`divergence-convergence` §4/§8）。

**结论一句话**：分叉的**体量已经不大**（161 文件，其中 57 个上游根本不碰），真正的风险不是"我们改了上游没改的地方"，而是
**① 96% 的改动压在一枚 squash 提交里（不可分级回退/取舍）；② 78 个文件正面撞上游 7.4 的 5 个重构区；③ 基线本身落后 2 个点版本的 stable 安全修复。**
对齐方案按这三条排（§4）：先拆桶（零风险）、再吃 7.3.8（半日）、再攻 7.4（主战役）、7.5 时自动清 2 件。

**已有前车（别重做）**：7.3.8 的 rebase 已在 **Mobian 打包线**上做过一次（`wip/mobian-sm8750-7.3` = `122410ba15e9`，8 处冲突裁决全表 + quilt 拆分初判 45–60 枚），
见 `reports/mobian-7.3-rebase-preflight-r73-20261210.md`；**未编译验证、未 push**。日常线（`daily-736-clean`）仍停 7.3.6。

---

## 1 度量口径与复跑命令

```sh
# 下游增量总量与逐提交
git -C build/replay-20261129/pristine-7.3.6 log --oneline v7.3.6-base..HEAD          # 7 枚
git -C build/replay-20261129/pristine-7.3.6 diff --numstat v7.3.6-base..HEAD | awk '{a+=$1;d+=$2;n++} END{print n,a,d}'   # 161 15860 713

# 逐文件判"上游 7.4 有没有改"（本文 D/C/A 三档的取数法）
for p in $(git -C <tree> diff --name-only v7.3.6-base..HEAD); do
  base=$(git -C <tree> cat-file blob v7.3.6-base:$p | sha256sum)          # 基线（pristine 7.3.6）
  up4=$(curl -sS "https://git.kernel.org/…/plain/$p?h=v7.4-rc6" | sha256sum)  # 上游 7.4-rc6
  # 404 ⇒ A 档；sha 相同 ⇒ C 档；不同 ⇒ D 档
done

# 7.3.6→7.3.8 的改动面（stable 增量补丁，cgit 上**没有** stable tag，必须走 cdn 增量）
curl -sS https://cdn.kernel.org/pub/linux/kernel/v7.x/incr/patch-7.3.6-7.xz
curl -sS https://cdn.kernel.org/pub/linux/kernel/v7.x/incr/patch-7.3.7-8.xz   # 合计 1479 文件

# 设备侧
ssh elden-root 'apt-mark showhold; dpkg-divert --list | grep -c elden; dpkg -V'
```

**两条口径教训（本轮踩到的，写进复跑说明）**：
1. `git.kernel.org` 的 **torvalds 树没有 stable tag**（`?h=v7.3.6` ⇒ 404），所以"基线侧"一律取本地 `v7.3.6-base` 的 blob，
   **不能用工作区文件**——工作区已被下游改过，会把这 161 个文件全判成"上游已改"（本轮第一次就是这么错的，读数 135/161，作废）。
2. 判"上游是否改动"只看 **blob sha 相等**，不看 diff 语义；所以 D 档 = **接触面**，不是"冲突条数"。真实冲突条数只能靠一次真实 rebase 试跑（§4 S2 的门）。

---

## 2 下游增量按功能桶（161 文件 / +15860 −713）

| 桶 | 文件 | +行 | −行 | 上游 7.4 状态 | 处置 |
|---|---|---|---|---|---|
| 板级 DTS/defconfig/arch | 16 | 3890 | 14 | `sm8750-lenovo-elden.dts` 上游**无**；`sm8750.dtsi`、`defconfig`、`Makefile` 上游**已改** | DTS 随 M3-DTS v13 投（排 12-21）；dtsi 增量按上游新形状重贴 |
| camss + 3 传感器 | 19 | 4051 | 62 | camss 上游**已改**（`camss-csid-980.c` 上游无） | camss v2 在飞；抬基线时以上游 `camss.*` 为基再贴 |
| DPU/DSI/panel 显示 | 26 | 1368 | 205 | 上游**大量已改**（dpu catalog、`dsi_host.c`、`dsi_phy_7nm.c`、panel） | 逐文件重贴；`panel-novatek-nt36536.c` 必须以上游为基（现 124 行差） |
| WCN7861 pwrseq/BT | 7 | 1174 | 16 | `pwrseq-qcom-wcn.c` 上游**已改**（只有 wcn7850，无 7861）；`btqca/hci_qca` 上游**已改** | QCA IBS/deepsleep 与 MHI 超时 = **永久本地**（M3-6 已裁关闭）；pwrseq 7861 需另立项 |
| 触屏 nt36536 | 4 | 1009 | 0 | 驱动上游**无**；binding 上游**无** | 等 T86 v6 / 上游化；`panel` 侧以上游为基 |
| ath12k / WCN | 11 | 895 | 14 | 上游**已改**（含异步 probe） | 三条 workaround（MHI 3000 ms / IBS deepsleep / beacon 计时器）留；上游异步 probe 落地后回收 |
| 音频 q6apm/aw88461 | 11 | 647 | 18 | `audioreach/q6apm*` 上游**已改**；`aw88461.c` 上游**无** | q6apm 已回移（`bf32684f6`）；aw88461 等 Marco 结论（回信 12-10） |
| 电源/PMIC/PHY-pcie | 14 | 505 | 3 | `qcom_battmgr.c`、`pwrctrl-pwrseq.c`、`ptn3222.c`、`pcie-qcom.c` 上游**已改** | battmgr SM8750 = 刚需留（A2 v3 在飞）；其余按上游小改吸收 |
| dwc3 / USB 角色 | 15 | 495 | 86 | 上游**已改**（`dwc3` 全家族） | M3 dwc3 v17 在飞（ping 已排 12-16）；**别再叠新本地改动** |
| 触觉 aw86927 | 2 | 385 | 45 | `aw86927.c` 上游**已改** | M4-b v5 在飞（等 Dmitry） |
| GPU adreno (a830) | 2 | 314 | 0 | 上游 7.4 = `0x44050001` | 已归一（`ba87323e8` 回 5000），7.4 时随基线切 5001 + Mesa ≥26.3 |
| 时钟/coresight/iommu/杂驱动/flash-led/psci | 22 | 789 | 215 | 多数上游**已改**；`leds-qcom-flash` NTC、PSCI vendor reset 上游**无** | PSCI vendor reset = reboot2 进 fastboot/EDL 的唯一内核路径 ⇒ 只能上游化；arm-smmu 测宽（`b479fc447`）= fork-local |
| iris 视频解码 | 12 | 338 | 35 | 上游**已改**（另一主题：`formats[]` 去索引 + UBWC 门控） | = 未合系列 1222157 的逐贴 backport + 我们自己的 colorspace 贴 ⇒ 抬基线时**按新形状重贴** |

> 桶的判据 = 路径正则（脚本见 §1）；一行一桶，`+行` 含后续 6 枚提交的叠加，不按提交切分。

**这张表暴露的结构问题**：`0001 payload` 是**一个**提交改了 148 个文件，导致
① 任何一件想"先换上游/先删/先改"都要跟整枚提交纠缠；
② 抬基线时无法按桶分批合入、无法分批验证，只能一把梭；
③ 上机翻车时无法二分定位（`reports/divergence-convergence-20261211.md` §8.1 的漏件事故就是这类：一枚 fork-local 补丁只活在临时 worktree 里，靠 `check-doctor` 才抓回来）。
⇒ **§4 S0 是后面所有阶段的前置条件，不是可选项。**

---

## 3 三级基线距离：每级能换掉什么、撞多少文件

| 目标基线 | 上游日期 | 与我们文件重叠 | 能**自动**消掉的本地件 | 必须先做的重贴 | 备注 |
|---|---|---|---|---|---|
| **7.3.8**（stable 顶） | 2026-12-06 | **13 / 161** | 无（只有安全修复） | 无 | 13 个重叠文件里**我们这边**的改动也都不大（最大 +696/−2 = `pwrseq-qcom-wcn.c`）；半日量级 |
| **7.4.x**（mainline→stable） | 7.4-rc6 2026-12-06，收尾期 | **78 / 161** | a830 切 `0x44050001`（要 Mesa ≥26.3）、q6apm dest domain（已回移可删本地差异） | iris 12 文件、panel nt36536、camss、ath12k、dwc3 五区 | 主战役；7.4 一出，7.3.x 即 EOL ⇒ 停在 7.3.8 没有安全更新可指望 |
| **7.5**（next 合并窗口） | 未发 | 未测 | **wl2868c**（regulator `for-7.5` `84e67d2ee13f`/`602f57223457`）+ **fastrpc `qcom,non-secure-domain`**（M10 `6b032524be16`） | 沿用 7.4 的重贴成果 | 抬到 7.5 时这两件**直接删本地件**，别再带着 |

**为什么不是"先到 7.3.8 再慢慢看"**：7.3.8 与 7.4 只差一个开发周期，而 7.4 一发布 7.3.x 就 EOL。
7.3.8 的定位只能是**热身 + 补安全债**：它把"重放系列能否在新基点上零冲突 am 上去"这件事验证一遍（13 个文件的小样本），
代价半日；真正的目标是 7.4。

---

## 4 对齐方案（分阶段，每阶段带门与回滚）

> 共同纪律：每阶段在**独立 worktree** 里做，不碰在机树；每阶段产出**新的 `patches/replay-<日期>/`**（可复现序列）；
> 上机一律 `fastboot boot` 零写盘先验，写盘后冷启复核；每阶段结束 `check-doctor` FAIL=0 才算过。

### S0 结构整改：把 148 文件的 squash 按桶拆成可独立取舍的序列 —— **✅ 已完成（2026-12-10 22:1x CST）**
- 做法：对累计 diff 按 §2 的桶做路径切分（`git checkout <HEAD> -- <pathspec>` + 分桶提交 + `git format-patch`）生成 **13 枚**补丁，
  每枚单独 `git am` 到 pristine 7.3.6 上验 rc=0；顺序 = 板级/arch → 显示 → GPU → iris → camss → 触屏 → 触觉 → 音频 → 无线 → BT → USB → 电源 → 杂项。
  细粒度拆分目标形状**已有现成判据**：`reports/mobian-7.3-rebase-preflight-r73-20261210.md` §6 的 quilt 初判
  （26 个下游独有文件 ⇒ ~15–20 枚；上游已有文件上的增量 ⇒ ~30–40 枚；必须独立成枚的边界 5 条）。S0 只做**粗切 13 桶**，细切留到真正 quilt 化时。
- 产出：`patches/replay-20261210/`（**13 枚** + `README.md` 逐枚写「文件数/净行/上游 7.4 状态/用法」）。
- **验收读数**：13/13 `git am` rc=0；放完后 tree hash = `932ccecb9dfc70ba1a10300f266ee81312f90e80` = 目标树（`git diff --stat HEAD b479fc447` 空）；
  `make defconfig` rc=0 + `qcom/sm8750-lenovo-elden.dtb` rc=0（153 136 B）；槽位 `slots run s0:dtb-gate` -j6/4096 MB 自动释放。
- 回滚：纯新增目录，删掉即可。

### S1 吃 7.3.8 —— **✅ 已完成（2026-12-10 22:5x CST，`vk202` 已落 boot_b 冷启复核全绿）**
- 结果：新基座 tree = 7.3.6 基点 + 两个 stable 增量补丁（零 reject/fuzz）；13 枚重放全 rc=0（3-way 自动，零冲突）；**双向保留门 13 文件缺行 0**（`scripts/replay-stable-merge-gate.py`，selftest 4/4）。
- 上机：`fastboot boot` 零写盘 + `flash-b --reboot` 冷启各一轮，四判据全绿（phoc/phosh=1、无 unsupported GPU、卡 `sm8750 - Lenovo-Y700-Gen4`、`pw-play` rc=0、`sync_state pending`=0、vermagic 错=0、failed units=0、divert=2）。读数与两处坑见 `reports/lts-738-s1-20261210.md`。
- 前车：`reports/mobian-7.3-rebase-preflight-r73-20261210.md` 已在 Mobian 线把同一份 payload 重放到 `upstream/7.3.8`（`5c986616`），
  8 处冲突逐条裁决（gcc binding / `dpu_encoder_phys_vid` / `dsi_manager` 全 atomic 形态 / `msm_iommu` splash / `ath12k/qmi.h` union /
  `rpmhpd` 不恢复 `skip_retention_level` / `aw88461` Makefile union / panel 取 payload），并给出 quilt 拆分初判。
  **该分支未编译、未 push**（`wip/mobian-sm8750-7.3`，`122410ba15e9`）。日常线要搬的是这套裁决，不是再裁一次。
- 做法：`git rebase` 到 kernel.org `v7.3.8`（不是 Mobian 的 `upstream/7.3.8` 别名 tag，内容一致性须先抽验）后，只处理 §1 测出的 13 个重叠文件；**不改功能语义**。
- 门：`check-doctor` FAIL=0（含 `smr-out-of-range` = 0，见 `divergence-convergence` §8.1）；`fastboot boot` 上机四判据
  （phoc=1 / 音频 rc=0 / `pm_genpd_summary` 无新 `sync_state pending` / `dpkg -V` 空）；冷启复核。
- 收益：补上 2 个点版本的 stable 安全修复；把重放序列在"新基点"上的可复现性验一次。

### S2 攻 7.4（主战役，按"先重贴 5 区、再吸收其余"的顺序）
1. **在 7.4-rc6/7.4 上按上游新形状重贴**（顺序即难度）：
   - iris：以上游 `iris_vdec.c`（含 `formats[]` 去索引 + `iris_hw_caps.ubwc` 门控）为基，把 1222157 的 11 贴按新形状重贴，最后贴 colorspace 4 行；门 = `framemd5` 90/90 与软解一致（方法 `archive/20261219-reports-old/iris-backport-1222157-20261127.md` §2.3）。
   - panel nt36536：以上游 `panel-novatek-nt36536.c` 为基 diff（现差 124 行）。
   - camss：以上游 `camss.*` 为基，接 v2 系列（18 文件）。
   - ath12k：保留三条 workaround，其余跟上游（重点看异步 probe 是否已让 MHI 3000 ms 变冗余）。
   - dwc3：v17 系列按上游 `dwc3/core.c|gadget.c` 现状 rebase。
2. **其余 D 档文件机械吸收**（约 60 文件小改），C 档 57 文件原样保留，A 档 26 文件（含 11 个 config 碎片）原样保留。
3. **a830**：随基线切 `0x44050001`，前提 Mesa ≥26.3.1（现设备 26.2.8-2）⇒ **先确认 Mesa 版本再切，否则桌面起不来**（`divergence-convergence` §4 的事故）。
- 门：同 S1 + `dtbs_check` 对 `sm8750-lenovo-elden.dts` 绿 + `framemd5` + 相机出声/出图抽检 + `apt-mark showhold` 仍 7 条不变（不改用户态）。
- 回滚：新镜像写 `boot_b`（现役 `boot_b` 已带 vk201，回滚件 = `out/boot-elden-vk201.img`）。

### S3 到 7.5 时自动清件（无额外工作）
- 删 `wl2868c` 本地 regulator+binding+dtsi 片段；删 fastrpc `qcom,non-secure-domain` 本地 DT 属性与驱动差异；复核 M6（DSI-PHY）若已取件则连 `0002` 一起删。
- 门：`git grep -l wl2868c` 只剩上游路径；`dtbs_check` 绿。

### S4 永久本地台账 + 高危 hold 上游化（与基线解耦，可并行）
- 建 `versions/kernel-local-permanent.tsv`（**现在没有这个台账**，A 档 26 文件 + K7/K13/K15/K17 没有登记处）：列 = path / 归属桶 / 上游状态 / 复核日 / 失效条件。
- `hexagonrpcd-patched` 进 `versions/local-bins.tsv`（现在**台账盲区**：root 侧、和 ADSP 打交道、无来源无到期复核）。
- 用户态最高危 = **phoc divert**（合成器输入解析面、hold 住不收安全更新）：T114 修法投上游（H25 放行）⇒ 上游 0.60 发布后撤 divert；同批把 iio-sensor-proxy 3 枚补丁上游化。
- 门：`dpkg-divert --list | grep -c elden` 单调下降；`versions/local-bins.tsv` 与设备 `dpkg-divert --list` 双向对账零差（`scripts/doctor/43-desktop-baseline.py` B6）。

---

## 5 明确不做 / 暂缓（附理由）

| 项 | 决定 | 理由 |
|---|---|---|
| 直接把 K1（wl2868c）/K2（fastrpc non-secure）从树里删了等 7.4 | ❌ 不做 | 两件都只在 **≥7.5** 进上游；7.4 里没有，删了就是功能回退 |
| 用 7.4 的 iris 直接覆盖我们的 12 文件 | ❌ 不做 | 我们是**未合系列 1222157 的 backport**，覆盖 = 丢 DRC/seek/EOS 修复；且上游 7.4 改的是另一主题（`formats[]`/UBWC），不能简单取一侧 |
| 现在就切 a830 `0x44050001` | ⏸ 暂缓 | 设备 Mesa 26.2.8-2 不认 830v1（`0xffff44050001` 只有 ≥26.3.1 有）⇒ 切了桌面起不来，与 `divergence-convergence` §4 事故同因 |
| 在 dwc3 / camss / aw88461 区域继续叠本地改 | ⏸ 冻结 | 三块都在上游评审中（v17 / v2 / Marco 回信），本地再改会让 rebase 成本翻倍 |

---

## 6 未测项（诚实 SKIP，不猜）

1. **真实冲突条数**：D 档 78 文件只是"接触面"，实际 rebase 会有多少 reject hunk 未测 —— 测法 = S2 第 1 步的试跑，读数写回本文。
2. **7.4 里"上游已做但我们没跟"的语义差异**：本文只做 blob 相等判定，没有逐文件语义对照（例：上游 ath12k 异步 probe 是否让我们的 3000 ms workaround 冗余）。
3. **7.4 之后（7.5）的文件级重叠**：未测（7.5 未发布）。
4. 用户态 U5（`libssc` 与 Debian 是否同版）、U9（droidloom 5 枚补丁上游是否已有开关）：沿用 `upstream-replacement-inventory-20261211.md` §2 的"待核实"，本轮未复跑。
5. **r73 那条 7.3.8 分支没编译**：它的冲突裁决（尤其 `ath12k/qmi.c` ↔ `qmi.h` 混合态、`dsi_manager` 全 atomic 形态）都是"未编译未上机"状态，S1 复用时第一件事就是编译验证。
