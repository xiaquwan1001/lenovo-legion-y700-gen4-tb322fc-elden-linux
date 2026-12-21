# 非上游改动 → 上游替代清单（2026-12-11，只读盘点）

> 目的：把「我们现在跑的东西里，哪些不是上游的」列全，并逐条判**能不能用上游件换掉**。
> 动机 = 用户交办原话：「避免回归和额外漏洞」——非上游件既不进发行版安全更新，也不跟上游重构走。
> 本文只盘点与判定，**不改任何树、配置、设备**；每条给可复跑判据。
> 取数时点：设备 `ssh elden-root` 现查（2026-12-11 00:0xZ）、本机树 `build/replay-20261129/pristine-7.3.6`
> （HEAD `a6726a2de` = 在机 `7.3.6-debug-vk189-suspend-ga6726a2def8f`）、torvalds/master 与 GitLab API 现查。

---

## 0 一页结论

- **能直接换掉/删掉的 = 6 条**（换上游零功能损失）：内核 `wl2868c`、`fastrpc non-secure-domain`（基线 ≥7.5 自动消失）、
  `rpmhpd presync_floor`（死代码，**2026-12-11 已删**）、`7.3.6→7.3.8` 基线；用户态 Mesa 两条 divert
  （**2026-12-11 已撤、Mesa 回发行版 26.2.8**，代价 = 内核 a830 值跟随基线 7.3.6 的 `0x44050000`，见 K4）。
  **2026-12-11 进展与两处定性更正见 `reports/divergence-convergence-20261211.md`。**
- **上游在飞、等合入即可消失的 = 8 条**（内核 6：DSI-PHY M6 / camss+传感器 / nt36536+panel / aw88461 / dwc3 v17 / elden DTS；
  用户态 2：droid-juicer `!46`、droidloom）。
- **上游没有、短期必须留的 = 9 条**：WCN7861 pwrseq、ath12k 三处 workaround、battmgr SM8750、arm-smmu bootfb、
  板级杂项（flash-led/PSCI/ptn3222/clk）、phoc/phosh/stevia 三件 divert、iio-sensor-proxy 3 补丁；另 **1 条永久本地**（`/usr/local/bin/elden-*` 胶水）。
- **基线与上游分叉的 = 3 条 → 2026-12-11 已收 2 条**：q6apm 已回移（`6478d0d15`）、phosh T120 区已结项（上游 `!2017` 同向）；
  只剩 **iris 12 文件**（= 未合的第三方系列 1222157 + 我们自己的 colorspace 贴），抬基座时要按上游新形状重贴。
- **待核实 2 条**：`libssc 0.4.4-2.1` 与 Debian 是否同版、droidloom 5 枚补丁上游是否已有同类开关。
- **最大风险不是"没上游"，是"基线与上游分叉"**：内核基座 7.3.6 落后 stable **7.3.8**（两个点版本的安全修复没进来）；
  iris 那 12 文件背的是未合系列，上游 7.4 又改了同区域形状（`formats[]` 去索引 + UBWC 门控）⇒ 抬基线时要重贴。
- **收口后的最大漏洞面排序**：phoc divert（合成器，hold 住不收安全更新）> 内核 148 文件 payload（只有自管 rebase）
  > iio-sensor-proxy（root D-Bus 守护）> `hexagonrpcd-patched`（手工件、不在 dpkg 台账）> libssc/mesa。

---

## 1 内核：非上游改动（基线 7.3.6 + 5 提交，148 文件 +15443 −674）

判据来源：`git -C build/replay-20261129/pristine-7.3.6 log --oneline 41f5cbb1b..`（5 提交）+ `git show --numstat`。
上游现状一律取 **torvalds/master 的同一文件**（`curl https://git.kernel.org/.../plain/<path>`）现查，不采信印象。

| # | 功能域（文件数/行数） | 上游现状（现查） | 判定 | 换法 / 风险 |
|---|---|---|---|---|
| K1 | `wl2868c` regulator + binding + dtsi（+140/+6） | **已进稳压器树 for-7.5**（`84e67d2ee13f` binding、`602f57223457` driver，linux-next master 已见）；master(7.4) 里仍 404 | ✅ 基线 ≥7.5 换上游 | 抬基线即删本地件；本地 binding 早已被 dt gate 标 drop |
| K2 | fastrpc `qcom,non-secure-domain`（M10，dtsi + 驱动） | **已 Applied** `6b032524be16`（Bjorn `for-next`） | ✅ 基线 ≥7.5 换上游 | 同上；DT 属性与驱动一起删 |
| K3 | DSI-PHY `PLL_SYSTEM_MUXES` 首启补写（M6，9 行） | master 的 `dsi_pll_{enable,disable}_pll_bias()` 已有两处写；我们那处 `dsi_7nm_phy_enable()` 补写**仍不在上游** | ⏳ 在飞 | v3 已得维护者 R-b、等取件（判据：`PLL_SYSTEM_MUXES` 2→3）；合入前必须留 |
| K4 | `a830` chip id `0x44050000→0x44050001`（dtsi+catalog+`adreno_is_a830`） | **上游 7.4 已是 `0x44050001`**（`a8xx_catalog.c:1535` + `sm8750.dtsi:2187`；a830 的 catalog 已从 `a6xx_catalog.c` 拆出，按老路径查会误判 404）；Mesa 只有 ≥26.3.1 认 830v1，26.2.x 不认 | ✅ 已消除（2026-12-11） | 取「树跟随自己的 7.3.6 基线值 = `0x44050000`」（撤销 `a6726a2de`，提交 `ba87323e8`）+ Mesa 回发行版原件 ⇒ 两条 divert、两个 hold、Mesa 补丁全撤。基线 ≥7.4 且 Mesa ≥26.3 时再一起切 5001 |
| K5 | `rpmhpd` `presync_floor`（+8） | master **无**该字段 | ❌ 上游无，但**本地已判死代码**（`archive/20261219-reports-old/u3-rpmhpd-presync-floor-20261027.md`：`gfx`/`gmxc` 0 consumer） | **直接删**（不是换上游）；删后与 pristine 7.3.6 逐字节相同 |
| K6 | `qcom_battmgr` SM8750 + `current_inverted`（+112/−3） | master **无** `QCOM_BATTMGR_SM8750` 枚举 | ❌ 留 | A2 battmgr v3 在飞（M2）；合入前本地件是刚需 |
| K7 | ath12k 三处 workaround（`MHI_TIMEOUT_DEFAULT_MS 90000→3000`、IBS deepsleep、beacon 计时器；+886） | master 仍是 `90000`，另两条也无 | ❌ 留 | 板上 WCN7861 不这样做就 90 s 阻塞启动；上游异步 probe 落地后可回收（无排期） |
| K8 | `q6apm`/`audioreach` 命令路径（+614 域内含 aw88395 binding） | 上游 ≥7.4 有 `audioreach_gpr_dest_domain()` 解析（我们原先写死 ADSP）；我们的 `send_cmd_sync` 返回值检查上游没有 | ⚠ 已回移一半（2026-12-11，`6478d0d15`） | GPR dest domain 已按上游回移（编译 rc=0，待上机听音频）；`send_cmd_sync` 的返回值检查留本地，可作为独立小贴上游化 |
| K9 | iris 视频解码 vdec/instance/hfi（12 文件 +364） | **定性更正**：这 12 文件 = 第三方系列 **patchwork 1222157 v1 逐贴 backport**（11 贴全部 `state=new`，2026-11-25，未合入任何树）+ 4 行 `iris_vb2_signal_eos()` 垫片 + **我们自己的 colorspace 贴**（`0002-v2-…`，11-28 已投、未合）。上游 7.4 的 iris 变更是**另一主题**（`formats[]` 去索引 + UBWC 门控） | ❌ 今天无上游件可换 | 真风险 = 抬基线时要在**新形状**上重贴这 11 贴；做法与判据（framemd5 90/90）写进 `reports/divergence-convergence-20261211.md` §6 |
| K10 | camss（CSID-980/VFE-gen4/CSIPHY）+ 3 颗 sensor（18 文件 +3354） | `camss-csid-980.c` 在 master **404** | ⏳ camss v2 在飞 | 系列见 `patches/upstream/m4-camss-v2-20261031/` |
| K11 | nt36536 触屏（+940 新文件）+ panel（±132） | 触屏新文件 master **404**；`panel-novatek-nt36536.c` **master 已有**（我们与它差 124 行 = 我们超前/分叉并存） | ⏳ v3 系列在飞 | panel 那块下次重放要以上游为基再贴 |
| K12 | aw88461 codec（+547 新文件）+ aw88395 binding（+11） | master `sound/soc/codecs/aw88461.c` **404** | ⏳ 回信已发（12-10，lore `linux-sound` 3 封在档） | 等 Marco 结论 |
| K13 | `pwrseq-qcom-wcn` WCN7861（+697 + `include/linux/pwrseq/qcom_wcn.h` +36） | master **只有 wcn7850**；binding 里也**没有** `qcom,wcn7861-bt` | ❌ 留 | M3-6（WCN7861 板支持分片）2026-11-29 用户裁决关闭 ⇒ 这块**只可能是本地件**，需在文档里标「永久本地」 |
| K14 | dwc3 v17（14 文件 +433） | master 无对应改动 | ⏳ M3 在飞（ping 12-16） | 别在这块再叠新本地改动，等评审结论 |
| K15 | arm-smmu「映射 boot framebuffer」（+126，`arm_smmu_map_boot_framebuffer`） | master `arm-smmu.c` **无此函数** | ❌ 留（H2 已判 HOLD） | 该件被 `TASKS/HUMAN.md` H2 冻结（无 reproducer）；属**高风险本地钩子**，改动前先立 reproducer |
| K16 | elden 板 DTS/DTSI + `arch/arm64/configs/*`（16 文件 +3867） | `sm8750-lenovo-elden.dts` 在 master **404**；qcom for-next 已 Applied v10 的一部分 | ⏳ M3-DTS 在飞 | v13 备料已成件、12-21 投；注意 `sm8750.dtsi` 本地改动含 K4 的 chip id |
| K17 | 板级杂项：`leds-qcom-flash` NTC（+396/−197）、PSCI vendor reset（+43）、`ptn3222`（+68）、`clk`/`gdsc`（+64）、`clk.c`（+64） | master 均无对应增量 | ❌ 留 | 逐件在 `patches/local/`、`patches/` 根有备料；**注意 PSCI vendor reset 是 reboot2 进 fastboot/EDL 的唯一内核路径**，属"不能换只能上游化"类 |
| K18 | **基线本身**：7.3.6 | stable 已到 **7.3.8**（kernel.org 现查），mainline 7.4-rc+ | ✅ 换上游 = rebase | 两个点版本的安全修复未进；与上面的功能判定解耦，可先做 |

**口径提醒**：K1/K2 的「上游已含」只在 **≥7.5** 成立，7.3.x 永远不会有 ⇒ 想清这两件只能抬基线；
而抬基线的前提是 K8/K9/K11 三块「以上游为基重贴」先做完，否则冲突会把人埋掉。

---

## 2 用户态：被 divert / 本地 deb 顶掉的发行版件

设备现查（`apt-mark showhold` + `dpkg-divert --list` + `sha256sum`）：

| # | 件（设备现值 vs 发行版原件） | 上游现状（现查） | 判定 | 说明 / 风险 |
|---|---|---|---|---|
| U1 | `/usr/bin/phoc` = `345d1e64…`（divert `elden-phoc-059-override`，hold）vs 发行版 `0f2b6bd8…` | **最新 release 仍 `v0.59.0`（2026-11-15）**；0.59 之后合并的只有 `!827`/`!826`，我们的 T114 修法**未投**（MR 草案在 `patches/upstream/phoc-osk-activate-intent-20261210/`） | ❌ 留，且**风险最高** | 合成器是输入解析面；hold = 不收发行版安全更新。**动作 = 把 T114 投出去**（H25 放行），等 0.60 发布后撤 divert |
| U2 | `/usr/libexec/phosh` = `aadd2167…`（`phosh 0.59.0-1+b1+elden6`，hold）vs 发行版同版无后缀 | 上游 main 已合并 **`!2017` home: Revert "Reveal activity only when drag finished"（12-03）**，正是 T120 的同一块；`!2013`（apps panel）在飞 | ⚠ 部分可换 | T120 已在本地判「死代码」并回滚 ⇒ 下一版上游（0.60）大概率直接覆盖；在此之前保持 elden6 |
| U3 | `/usr/bin/phosh-osk-stevia` = `733828df…`（divert `elden-stevia-059-override`，hold）vs `23b83b5b…` | 上游未合（stevia 补丁系列在 `patches-userland/stevia-059-*`，MR 未合） | ❌ 留 | 具体补丁 = backspace 走真键、pipe 自完成、词完成、keypad 入口 |
| U4 | `iio-sensor-proxy 3.9-3elden`（hold；3 枚补丁 = Claim 竞态/ALS 死区限速/ALS 平滑） | **上游最新 tag = `3.9`**，三枚补丁均不在其中 | ❌ 留 | root 守护 + 系统 D-Bus；建议把这 3 枚**上游化**（非阻塞），否则永远 hold |
| U5 | `libssc2/libssc-bin 0.4.4-2.1`（hold） | 待核实（Debian forky 是否为同一版本需现查 `apt-cache policy libssc2`） | ❓ 先核 | 传感器链路依赖，撤 hold 前需一次上机复验 |
| U6 | `libgallium-26.2.7-1.so` + `libEGL_mesa.so.0.0.0`（divert `local`） | 上游 Mesa ≥26.3.1 才有 `Adreno 830v1`（`0xffff44050001`）；26.2.x（forky/trixie-backports 现役）**没有** | ✅ 已撤（2026-12-11） | 两条 divert + 两个 hold 已移除，Mesa 回 **26.2.8-2 发行版原件**（`dpkg -V` 空）；配套 = 内核 a830 值跟随 7.3.6 基线（K4）。**过程事故与教训见 `reports/divergence-convergence-20261211.md` §4**：`dpkg -V` 报 `missing …dpkg-dist` 不等于「当前文件是原件」 |
| U7 | `/usr/local/bin/hexagonrpcd-patched`（手工件 32a7d2c4…，另有 `.bak`/`.bak-20261127`/`-asan`/`-overlay`） | 上游 hexagonrpcd 0.4.0-2（发行版包在装） | ❓ 建议**登记或撤** | 它不在 `versions/local-bins.tsv`（该台账只覆盖 divert），属**台账盲区**：root 侧、和 ADSP 打交道，却没有任何"来源/到期复核"记录 |
| U8 | droid-juicer `lenovo,elden.toml`（固件改名表） | 已合流进上游 MR **`!46`**（`configs/lenovo-elden`，12-03 推） | ⏳ 等合入 | 合入后本地 toml 只作备份 |
| U9 | droidloom 5 枚本地补丁（product-name/device/build-flavor/fingerprint-brand/bootimage） | 待核实（D24/T110 在飞，issue #106 等回复） | ⏳ 待核实 | 判定命令：`ls patches-userland/droidloom-single-key-*/` + 上游 release 是否已带同类 generic 开关 |
| U10 | ATL / waydroid / pms-apps-panel / gmobile-elden（项目层，不进系统包管理） | ATL r74、waydroid Debian 包、phosh `!2013` | ⏳ 项目层 | 不在本次「系统件换上游」范围内，各自台账在 `TASKS/dim/D24`、`TASKS/next/T110`、`patches-userland/pms-apps-panel-20261201/` |
| U11 | `/usr/local/bin/elden-*` 一族（hapticd/sensord/ime-focusd/swipe-back/uinput-*/…) | 无上游对应物（板级胶水，`packaging/elden-userland/sources.tsv` 有重建配方） | ❌ 永久本地 | 风险点不是"能否换"，是**谁在监视它们的输入面**（uinput 注入、IME 焦点） |

---

## 3 建议动作顺序（按「消掉回归面/漏洞面」性价比排）

1. ~~K4+U6 一次做掉~~ **已完成（2026-12-11）**：内核 a830 回 `0x44050000`（`ba87323e8`）、Mesa 两条 divert 撤除、
   Mesa 回发行版 26.2.8-2。判据：`compatible` 回 `qcom,adreno-44050000`、phoc=1、journal 无 `unsupported GPU`、`dpkg -V` 空。
2. **K5 删死代码**：`rpmhpd` `presync_floor` 移除（无消费者，见 `reports/u3-…`）。收益=减一个"看起来在修 Q24 其实没修"的误导项。
3. **K18 rebase 7.3.6 → 7.3.8**（只吃 stable 安全修复，不动功能面）。判据照 `patches/replay-20261229/README.md` 的复现命令 + `check-doctor` FAIL=0。
4. **U1 把 phoc T114 投出去**（H25 放行）——这是当前**唯一**能靠上游解掉的高危 divert；同时把 U4 的 3 枚 iio-sensor-proxy 补丁也上游化。
5. **K9/K11 的「以上游为基重贴」**：抬到 7.4/7.5 前必须先做，否则会带着旧 iris 写法进新基线（K8 已完成回移）。
6. **U7 收口**：`hexagonrpcd-patched` 要么登记进 `versions/local-bins.tsv`（含到期复核日），要么撤成发行版件。
7. **抬到 7.5 时自动清 K1/K2**，并顺手复核 K3（M6 若已取件也删）。

---

## 4 判据与复跑命令（本文每个数字的来源）

```sh
# 内核本地增量（5 提交 / 148 文件）
git -C build/replay-20261129/pristine-7.3.6 log --oneline 41f5cbb1b..
git -C build/replay-20261129/pristine-7.3.6 show --stat --numstat 3a3f694f2 | tail -3
# 上游现状（逐文件 404/200 + 符号比对）
curl -sSL 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/<path>' -o /tmp/up/x
diff -u <本地文件> /tmp/up/x | grep -c '^[+-][^+-]'
# 用户态 divert / hold / 件 sha
ssh elden-root 'apt-mark showhold; dpkg-divert --list | grep -i elden; sha256sum /usr/bin/phoc* /usr/bin/phosh-osk-stevia* /usr/libexec/phosh'
# 上游 release 与合并面
curl -sS 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/repository/tags?per_page=3'
curl -sS 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?state=merged&per_page=25'
# stable 版本
curl -sS https://www.kernel.org/ | grep -oE 'linux-7\.3\.[0-9]+\.tar\.xz'
```

**未核实项（本文明确不猜）**：U5 `libssc` 上游版本对齐、U9 droidloom 上游 release 是否已带同类开关、
K17 里 `leds-qcom-flash`/PSCI vendor reset 是否有在飞系列（`patches/upstream/` 未见对应目录）。
