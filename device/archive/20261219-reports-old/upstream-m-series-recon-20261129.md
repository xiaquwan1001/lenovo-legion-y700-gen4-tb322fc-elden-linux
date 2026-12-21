# 上游化 M1–M12 台账对账（2026-11-29，只读 lane）

> **性质**：主机侧**只读**对账。零设备、零发信、零 `git commit`/`push`、零 `make`、零改动 `TASKS/`、`INDEX.md`、
> `patches/`。**本文件是本 lane 唯一写入。**
> **窗口**：`2026-11-28T22:04Z`（起，主机 `date -u`）→ `2026-11-28T22:5xZ`（收口）。本报告名用 20261129 = 主机 CST。
> **输入**：`TASKS/UPSTREAM.md` §7（M1–M12 行内即权威）、`archive/20261219-reports-old/upstream-status-20261125.md`（当前一页）、
> `patches/upstream/*/SENT.md`（26 份，逐份读过）、`reports/comms-track-20261128.md` / `-d.md`（最新通信快照）、
> `TASKS/dim/D11.md` + `.pi/plans/2026-11-25-device-power-management.md` + 四份 11-25 功耗报告。
> **判据层级（本轮最重要的口径，见 §1）**：**「进树」有三个不同层级**——`torvalds/master`（真 mainline）、
> 维护者树（`broonie for-7.5` / `sre for-next` / `qcom for-next` / `gregkh usb-next` / `dtor next` /
> `coresight next` / `kees master`）、`linux-next master`。**本报告每一行都分开写这三层**，因为它们当前**互不相同**。
> **纪律**：不猜。查不到的写「无法核实 + 原因」；`patchwork state` 一律不采信（`PITFALLS #724`）。

---

## §0 数字结论

| 指标 | 值 |
|---|---|
| 仓库守卫（首条命令） | `cd /home/xuqianhui/y700-elden && git rev-parse --show-toplevel` → `/home/xuqianhui/y700-elden` ✅ |
| 台账 M 行 | 12（M1–M12）+ 1 收口行（M9-收口） |
| 本轮实际核到的**系列级对象** | **17**（M1 无上游件单列；M2 拆 2、M4 拆 4） |
| 判「一致」 | **11** |
| 判「漂移」 | **5**（M2×2 跟踪缺口、M3-DTS 代次、M4-camss 精度、M6 缺 R-b） |
| 判「无法核实」 | **1**（M1，树已 `MIGRATION-LOST` 且无上游件） |
| 非 M 编号但 §7 头条在册的额外件 | 4（`wl2868c`、`coresight MODULE_DEVICE_TABLE v2`、`sm8750 TNOC periphid`、`M3-6 WCN7861`） |
| **真进 `torvalds/master` 的我方提交** | **0**（`qt=author&q=Qianhui`、`q=Xu Qianhui` 两式均 `ROWCOUNT 0`；master = `7.4.0-rc4`） |
| **进维护者树 + linux-next 的我方提交** | **3 枚 / 1 系列** = `wl2868c`（`84e67d2ee13f` binding、`602f57223457` driver、`0216753490ff` merge，`broonie/regulator.git for-7.5` + `linux-next master`） |
| **上游他人替我们做掉（我方件作废）** | **1**（M12 ↔ `be5e7367bceb`，`sre for-next` + `linux-next`，**未**到 mainline） |
| 台账「1 件已进树」的**层级修正** | 应为「进维护者树 + next，未进 mainline」⇒ 漂移 §3-D3 |
| D11 静态推演 | 静态结论 **6 条**（S1–S6）+ 只能在设备窗做的实测 **7 项**（A–G） |

**一句话**：**M1–M12 里没有任何一件进 mainline（master 仍 `7.4.0-rc4`）**；唯一「已收」是 `wl2868c`，且只到
`regulator.git for-7.5` + `linux-next`。台账的**合入状态**几乎全对（11/17 一致），错的是**四处口径/代次/跟踪**：
M2 的两件已从 D10 在飞清单里掉队 32 天与 11 天、M3-DTS 行内代次停在 v9（实际 v10 已实发）、M4 行未记「2 枚 camss
在审」、M6 行缺维护者 `Reviewed-by`。

---

## §1 基线（先钉死「进树」判的是什么）

```bash
timeout -k 5 60 curl -sSL 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/Makefile'
#  VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc4
timeout -k 5 60 curl -sSL 'https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/Makefile?h=master'
#  VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc4
```

⇒ **mainline = `7.4.0-rc4`**（`EXTRAVERSION = -rc4` 逐字），`linux-next master` 的 `Makefile` 也还停在该 tag。
`7.5` 合并窗口未开 ⇒ 凡「已进 `for-7.5`/`for-next`」的件**必然**在 `torvalds` 里 404，这是**预期**，不是退步。

**三层判定法（本轮全部按此执行）**：

| 层 | 取法 | 判读 |
|---|---|---|
| L1 mainline | `commit/?id=<sha>` → **200/404**；或 `plain/<path>` 内容级 | 404 = 不在 mainline |
| L2 维护者树 | 同上，换 repo + `?h=<branch>` | 200 = 维护者已取件 |
| L3 linux-next | 同上 | 只表示「被 next 集成」，**不等于**会被合入 |

---

## §2 逐项对账表（M1–M12）

> 每行：**M 项 / 台账声称状态 / 本轮现查证据（逐字）/ 判 / 父代理动作建议**。
> 证据里的 `http=`、`ROWCOUNT`、`grep -c`、行号与字符串均为实测输出，未加工。

| M | 台账声称状态 | 本轮现查证据（2026-11-28T22:0x–22:5xZ） | 判 | 父代理动作建议 |
|---|---|---|---|---|
| **M1** 干净上游资产树 | ⚠️ `MIGRATION-LOST`（`build/`、`m1/*` refs 未随迁）；方法学已转技能 | `ls -d m1*` → 空；`build/` 只有 `elden-tree/g7-tree/g7a-tree/…`；报告仍在（`archive/20261219-reports-old/m1-clean-tree-20261011.md`，4786 B）。**无上游件**，故无越过「能编过」的核对面 | **无法核实**（不适用） | 台账行加一句「无上游件 ⇒ observed 状态 n/a，勿每轮重核」 |
| **M2-A2** `qcom_battmgr: do not report power_now on SM8750` | 🟡「A2 在评审」（2026-10-27 投，`20261027132949.242685-1`） | L1 `plain/drivers/power/supply/qcom_battmgr.c` = 200/51204 B：`565: case POWER_SUPPLY_PROP_POWER_NOW:` → `val->intval = battmgr->status.power_now;`；属性表 `803/837/888` 三处仍列 `POWER_SUPPLY_PROP_POWER_NOW`。`grep -n 'QCOM_BATTMGR_SM8750\|qcom,sm8750-pmic-glink'` 在 **torvalds 与 next 两树均 0 命中** ⇒ 变体枚举与新 compatible 都没进 | **漂移** | ① 合入状态本身对（未进）；② 但 **D10 在飞清单 11 条里没有本件**（`comms-track-20261128*.md` 全文无 `battmgr`/`power_now`）⇒ 静默 **≈32.4 天**（`2026-10-27T13:29:49Z` → `11-28T22:00Z`）。需裁决「补 ping / 作废重投（基线已从 7.3-rc7 漂到 7.4-rc4）」 |
| **M2-P3** `dpu: reject undersized gamma LUT blobs` v2 | 🟡 已投（11-17，`20261117052046.32092-1`），「发至对应 ML 获 review」 | L1 `dpu_crtc.c` = 200/54528 B（next 同尺寸逐字节同）：`_dpu_crtc_get_gc_lut()`（行 818 起）`lut = (struct drm_color_lut *)state->gamma_lut->data; if (!lut) return;` —— **无任何长度校验**；`grep -n gamma` 无 `expected/len` 判据 | **漂移** | 同上：不在在飞清单，静默 **≈11.7 天**。建议并入「M2 两件统一处置」一条待办，别按单件 ping |
| **M3** dwc3 双 connector | 🟡 **v16 已投**（`2026-11-26T14:23Z`，cover `20261125142309.3265777-1`），等 Thinh/Greg/sashiko | L1 `Documentation/devicetree/bindings/usb/snps,dwc3.yaml` 2517 B，`grep -c endpoint` = **0**；L3 next 2533 B 同 **0**；L2 `gregkh/usb.git?h=usb-next` 2533 B 同 **0** ⇒ 维护者**未取件**。通信：sashiko `11-25T14:36:14Z` "found no issues"、人类 0 | **一致** | 维持「等」（`comms §6` 已判不做 v17）；★ 只要 `usb-next` 的 `endpoint` 计数从 0 变正就说明被取件，可作下轮一条 5 秒判据 |
| **M3-DTS** elden 板 DTS | 🟡 行内文写 **v9 已投**（`2026-11-26T00:21:57Z`），「下一步 = 盯 Krzysztof/Conor/Rob」 | 实况：**v10 已实发**——`patches/upstream/elden-dts-v10-20261126/SENT.md`：cover `<20261126052057.1544590-1-…>`，`3 封全 Result: 250`（`2026-11-26T05:20:57Z`）；`v11` 目录 `README.md` 首行「**只有 cover/changelog 文本，无 DTS 改动，未投递**」。合入面：L1 `sm8750-lenovo-elden.dts` = **404**；`qcom.yaml` 三处（torvalds 39790 B / next 41024 B / `qcom/linux.git?h=for-next` 41024 B）`grep -c elden` = **0** | **漂移**（代次） | 行内文改「**v10 在飞、v11 备料未投**」；另加 Pengyu Luo `11-28T05:56:59Z` 在 v8 线程回信（「用我的改动、不必挂 `Co-developed-by`」，我方倾向不回） |
| **M4-a** aw86927 AW86937 v4 | 🟡 v4 已投（`2026-11-24T04:50Z`，cover `20261124045040.559317-1`），等 Dmitry Torokhov | `grep -c 'AW86937'`：torvalds `aw86927.c`(24592 B) = **0**；next(24621 B) = **0**；L2 `dtor/input.git?h=next`(24592 B) = **0** ⇒ 连 input 维护者树都无 | **一致** | 保持；`12-01` 满 7 天再议 ping 的门（`comms §3-#11`）在册即可 |
| **M4-b** camss csiphy 2.4.0 v2（**已降级 delta**） | ⛔ 不再作独立系列；等上游 Wenmeng `[v7 06/23]` 进树后投 1 枚 delta | L1 `drivers/phy/qualcomm/phy-qcom-mipi-csi2-3ph-dphy.c` 16486 B：`grep -n 'sm8750\|kaanapali'` = **0**；next 17232 B 同 **0** ⇒ **上游那件 v7 也还没进树**（台账「等 v7 进树」的前提仍成立，且**不是**被我们漏看） | **一致** | 无动作；delta 仍冻结 |
| **M4-c** camss CSID power-on unwind / VFE stream（series 1197609 v2，2 枚） | M4 行文把 camss 记为「大件立项」+「9 枚串已撤」 | L1 `camss-csid.c` = 200/32305 B，`grep -n 'disable_clocks:\|put_parent:'` → **无命中**（我方 v2 的 unwind 标签不存在）；next 同为 32305 B 亦无 ⇒ 2 枚在审件未合入（与声称不冲突） | **漂移**（精度） | M4 行补一句「**2 枚在审**（`media: camss: CSID power-on unwind…` v2 / series 1197609，10-31 投）」——否则「大件立项」读起来像全没投 |
| **M4-d** iris v4l2-compliance 3 贴 → v3 单贴 | 🟡 未单列 M 行（在 §7 头条 + `v4l2-compliance-iris-20261127/SENT.md` 内） | L1：主线 `iris_vidc.c:486` 已是 `snprintf(cap->bus_info, sizeof(cap->bus_info), "platform:%s:%s", …)`，而我方 1/3 只是把 `"plat:%s:%s"` 改成 `"platform:%s:%s"` ⇒ **1/3 与主线逐字重复**（`1facae9bc3c1` = `media: iris: Fix bus_info prefix in VIDIOC_QUERYCAP`，`commit/?id` 200 已核）；`iris_vdec.c` 默认 `V4L2_COLORSPACE_DEFAULT` 仍在（52–55 行）⇒ 2/3 缺陷成立、未修；v3 实发 `2026-11-28T02:36:28Z` `<20261128023628.24408-1-…>` | **一致** | 无动作；台账应把「**1/3 已证重复、请 drop**」写成结论（现在只有 SENT.md 里有） |
| **M5** dm-default-key 剥离 | 🟡 立项完成：上游 `dm-inlinecrypt` 替代，patchset 封存 | L1 `drivers/md/dm-inlinecrypt.c` = **200**/16044 B；`drivers/md/dm-default-key.c` = **404** ⇒ 上游确有 inlinecrypt、确无 default-key | **一致** | 无动作（本行可关为「结论件」） |
| **M6** DSI-PHY `PLL_SYSTEM_MUXES` v3 | 🟡 行内文写「v2 两发（11-17）…等回信」，**无 R-b 记录** | L1 `dsi_phy_7nm.c` = 200/47664 B：`grep -n PLL_SYSTEM_MUXES` → 仅 `417:`（`writel(0, …)`）与 `439:`（bias helper 内 `writel(0xc0, …)`），**`dsi_7nm_phy_enable()` 里没有该写**；同文件 `1094: pll->pll_enable_cnt = 1;` ⇒ 台账所述「预置计数导致首启不写」**在 master 上依然成立**。L2 `drm/msm@msm-next`（`gitlab.freedesktop.org/drm/msm/-/raw/msm-next/…`，47680 B）与 mainline 仅差 `devm_kzalloc_obj → devm_kzalloc`，`PLL_SYSTEM_MUXES` 计数仍 **2** ⇒ **未 pick up**。通信：**Dmitry Baryshkov `11-27T20:26:52Z` 给 `Reviewed-by` + `Cc: <stable@vger.kernel.org>`** | **漂移**（状态落后） | 行内文补「**v3（`20261126052049.1544229-1`）+ Dmitry `Reviewed-by`（11-27T20:26:52Z）+ `Cc: stable`；未 pick up**」。这是 M 系列**第一个维护者 R-b**，下轮若还要动 1/3–3/3 必须把 R-b 带进封面 |
| **M7** Q24 上游协作 | 🟢 结论：不需我方补丁（根因 = 上游 `rpmhpd: Skip retention by default`） | L1 `drivers/pmdomain/qcom/rpmhpd.c` = 200/31070 B：`1134–1141` 段「Most HW won't function properly at Retention… Skip the Retention level」+ `if (buf[i] == RPMH_REGULATOR_LEVEL_RETENTION)` ⇒ 台账引用的上游行为**在树可查** | **一致** | 无动作 |
| **M8** mdss 块复位 v5 | 🟡 v5 3 枚 + 3 R-b；11-25 换址补发；等 Dmitry/Konrad/Bjorn | L1 `msm_mdss.c` = 200/15679 B：`328: reset = reset_control_get_optional_exclusive(dev, NULL);`（**单条**）；`mdss-common.yaml` `86: resets / 87: items / 88: - description: MDSS_CORE reset`（**单条**）；`sm8750.dtsi` `grep -c 'mdss@'` = **0**（3/3 的 DT 节点不存在）。L2 `msm-next` msm_mdss.c 15705 B：仍单 `reset_control_get_optional_exclusive`、yaml 仍单条 | **一致** | 保持等；★ 上机两枚形状 + `0xa000` 单变量仍**未证**（`archive/20261219-reports-old/mdss-int2-evidence-20261113.md` §2.3）——这条是 M8 唯一实质欠账，建议在台账里保留「未证」字样 |
| **M9** kexec gic-its LPI 认领 | 🔴 方案被否（Marc Zyngier），已撤回 | L1 `irq-gic-v3-its.c` = 200/147713 B：`2286: static bool gic_check_reserved_range(phys_addr_t addr, unsigned long size)`，调用点 `3072`/`3180` 仍是「校验收敛成一个 bool」；无我方「查询 + 认领」助手痕迹 | **一致** | 无动作（本行可关） |
| **M10** fastrpc ADSP non-secure v3 | 🟡 v3（`20261125022328.680070-1`）换址补发；技术欠账 0，等 Konrad/Ekansh/Srini | L1 `sm8750.dtsi` `grep -c 'non-secure-domain'` = **1**（`6411`，其父块 `6407 fastrpc` 的 `label = "cdsp"`）；ADSP 的 `fastrpc` 在 `2570`，**无**该属性。L3 next = 1（`6419`，同为 CDSP）。L2 `qcom/linux.git?h=for-next` = 1（同） | **一致** | 无动作；下次核用「`grep -c` 从 1 变 2」作判据（现在是 1） |
| **M11** pstore/ram 跳过 initrd 重叠 zone | 🟡 v1 + 11-25 ping（`179559762994.96050…`）；静默 ≈9 天 | `grep -c initrd`：torvalds `fs/pstore/ram.c`(26504 B) = **0**；next(26504 B) = **0**；L2 `kees/linux.git master`(25864 B) = **0** | **一致** | 保持（`12-02` 仍静默再议第二封 ping）。★ 注意 `kees master` 比 mainline **小 640 B** ⇒ 该树落后，只能作旁证，不能单凭它判「未取件」 |
| **M12** USB 充电限流 | ⛔ 结项：被上游 `be5e7367bceb` 覆盖（`sre/linux-power-supply.git`，30 行，语义逐条同） | `commit/?id=be5e7367bceb`：`sre` 仓 **200**（title `power: supply: qcom_battmgr: Allow setting the USB input current limit`）、`next` **200**、`torvalds` **404**。内容级：next 版 `qcom_battmgr.c` 有 `1156: qcom_battmgr_usb_set_property`、`1170: …request_property(battmgr, BATTMGR_USB_PROPERTY_SET,`、`1200/1201: .set_property/.property_is_writeable`、`1714: case BATTMGR_USB_PROPERTY_SET:`；**torvalds 版只有 GET** | **一致**（层级需注） | 台账写「已被 Sebastian 收录为 be5e7367bceb（sre/…）」是对的；建议统一改成「**进 sre for-next + linux-next，未进 mainline（`7.4-rc4`）**」，与 §0 的 wl2868c 同口径 |

---

## §3 漂移项汇总（本节即父代理要合并的清单）

**D1 — M2 的两件从跟踪链上掉队（最该处理）**
台账 M2 行写「A2 在评审」、「P3 已发」。实况：两件都**不在** D10 的 11 条在飞清单里
（`reports/comms-track-20261128.md` §1 全表与 `-d.md` §3 全文均无 `battmgr` / `power_now` / `gamma` / `dpu`），
静默分别 **≈32.4 天**（A2，`2026-10-27T13:29:49Z`）与 **≈11.7 天**（P3，`2026-11-17T05:20:46Z`）。
⇒ 建议：把 M2 改成一个「统一处置」待办（二选一：补一次合并 ping / 判作废重做），否则它会一直以「在评审」名义空转。
另一个事实：A2 的基线是 `7.3-rc7`，mainline 已 `7.4-rc4` ⇒ 若要重投必须 rebase 并重跑门禁。

**D2 — M3-DTS 行内代次落后一代**
行内文停在 v9；实际 **v10 已于 `2026-11-26T05:20:57Z` 实发 3/3 250**（cover `20261126052057.1544590-1`），
`v11` 只有 cover 备料（`README.md` 首行「未投递」）。合入状态无关（三处 `elden` 均 0 命中）。

**D3 — 「1 件已进树」的层级口径**
`wl2868c` 三枚提交在 `broonie/regulator.git for-7.5` + `linux-next` 均可 200 取到，`torvalds` **三枚全 404**。
`archive/20261219-reports-old/upstream-status-20261125.md` §0 写「1 个系列已进树」——建议统一加注「= 维护者树 + next，mainline 待 7.5 窗口」，
否则与 M12 的「未进 mainline」自相矛盾。

**D4 — M4 行缺「2 枚在审」的事实**
camss 在 M4 行读起来只剩「大件立项」+「9 枚串已撤」，但 series 1197609 的 v2 两枚（CSID unwind / video stream）
是**在审**状态（`camss-csid.c` 无 `disable_clocks:`/`put_parent:` 标签 = 未合入 = 仍在等）。
建议行内补一句，避免下一轮又有人以为 camss 全撤了。

**D5 — M6 行缺维护者 `Reviewed-by`**
`Dmitry Baryshkov 2026-11-27T20:26:52Z` 已给 `Reviewed-by` + `Cc: <stable@vger.kernel.org>`（挂 v3 线程）。
台账 M6 行仍写「等回信」。这是**整个 M 系列第一个维护者 R-b**，也是 `msm-next` 何时出现该提交的观察起点
（现查 `msm-next` 的 `PLL_SYSTEM_MUXES` 计数仍 2 = 未取件）。

**D6（漏项，非漂移）— `M3-6` WCN7861 PMU 从未投出，也未在台账任何行出现**
`patches/upstream/m3-6-2026-10-13/` 有两枚（binding + pwrseq），**无 `SENT.md`**；`qcom,qca6390-pmu.yaml` 在
torvalds 里只有 `qcom,wcn7850-pmu`（`grep -c wcn7861` = 0），`pwrseq-qcom-wcn.c` 亦无 `wcn7861`。
⇒ 要么在 M4 行记「未投（无线大件未启动）」，要么明确判废，别留成「备料」幻觉。

---

## §4 非 M 编号但在 §7 头条在册的 4 件（同批核，供合并引用）

| 件 | 台账声称 | 现查 | 判 |
|---|---|---|---|
| `regulator: willsemi,wl2868c`（v12 → `for-7.5`） | 已进 `regulator.git for-7.5`，`84e67d2ee13f` binding + `602f57223457` driver，merge `0216753490ff` | 三枚 `commit/?id`：broonie **200/200/200**，next **200/200/200**，torvalds **404/404/404**；next 提交页 `author` 行逐字 `Qianhui Xu &lt;xiaqinghuan@mail.ustc.edu.cn&gt;` `2026-11-17 13:22:56 +0800`；next 文件含 `Copyright (C) 2026 Qianhui Xu` + `{ .compatible = "willsemi,wl2868c" }` | 一致（层级见 D3） |
| `coresight: ctcu/tpda MODULE_DEVICE_TABLE` v2 | v2 带 James Clark `Reviewed-by` + `Fixes:`，「等 pick up」 | `grep -c MODULE_DEVICE_TABLE`：`coresight-ctcu-core.c` torvalds **0** / next **0** / `coresight/linux.git?h=next` **0**；`coresight-tpda.c` torvalds **0** / next **0** | 一致（未取件。★ 两枚 `Fixes:` sha `f78d206f3d73`/`5b7916625c01` **本轮未复核**，只在 `SENT.md` 里记为已核） |
| `sm8750 TNOC AMBA periphid` v1 | 已自认 superseded（Jie Gan series 1214623 同节点同值） | `sm8750.dtsi` 的 `tn@109ab000`（`5174`）块内 `primecell-periphid` 计数：torvalds **0** / next **0** / `qcom for-next` **0** ⇒ **上游那件也没进树**（所以「等 Jie Gan」还没到期） | 一致 |
| `M3-6` WCN7861 PMU | （台账未列） | 见 D6，`grep -c wcn7861` = 0（binding 与 pwrseq 两文件） | 漏项 |

---

## §5 工具事实（本轮新增，省下一轮踩坑）

1. **`cgit log/?qt=grep` 对 `linux-next` 不可信**：`q=wl2868c` 在 `torvalds` 与 `next` 都返回 `ROWCOUNT 0`，
   但同一 `next` 仓 `commit/?id=84e67d2ee13f` **200**、`plain/drivers/regulator/wl2868c-regulator.c?h=master` **200**。
   ⇒ 判「是否进 next」**只能**用 `commit/?id=` 存在性 + `plain/<path>` 内容级；log 检索仅对 torvalds/sre/usb/input 有效。
2. **`commit/?id=<sha>` 是最锋利的一把刀**：存在 → 200 + `<title>` 带完整 subject；不存在 → **404**。
   不存在的 sha 也能用（例如把上游件反查），比 patchwork `state` 可靠一个数量级。
3. `plain/<path>` 不带 `h=` 取的是**默认分支**；`next` / `usb` / `input` / `coresight` / `qcom` 必须显式 `?h=<branch>`，
   否则会拿到 master 而误判「未取件」。
4. **`git.kernel.org` 没有 `robclark` 树**（`/pub/scm/linux/kernel/git/robclark/linux.git/refs/` = 404）。
   msm 的**唯一**可达现查路径 = `https://gitlab.freedesktop.org/drm/msm/-/raw/msm-next/<path>`（200；`for-next` 分支 404）。
5. 一次 TLS 抖动（`SSL_ERROR … unexpected eof`）会连丢 6 个请求 ⇒ 脚本必须**逐条重试**，别把一次失败写成「404/未找到」。
6. `kees/linux.git` 只有 `master` 且**落后 mainline**（`fs/pstore/ram.c` 25864 vs 26504 B）⇒ 只能作旁证。
7. 内容级判据的可复用形态（本轮全部用它，且都短）：
   `grep -c 'non-secure-domain' sm8750.dtsi`（1 = 只有 CDSP）、`grep -c endpoint snps,dwc3.yaml`（0）、
   `grep -c 'disable_clocks:' camss-csid.c`（0）、`grep -c MODULE_DEVICE_TABLE coresight-*.c`（0）、
   `grep -c initrd fs/pstore/ram.c`（0）、`grep -c AW86937 aw86927.c`（0）、
   `grep -c 'mdss@' sm8750.dtsi`（0）、`grep -n PLL_SYSTEM_MUXES dsi_phy_7nm.c`（只有 417/439 两行）。

---

## §6 D11 功耗方案静态推演（只分析，不实测）

**输入**：`TASKS/dim/D11.md`（1 行权威 + 4 段增量）、`.pi/plans/2026-11-25-device-power-management.md`（288 行）、
`archive/20261219-reports-old/thermal-baseline-20261125.md`、`archive/20261219-reports-old/gpu-minfreq-ab-20261125.md`、`archive/20261219-reports-old/suspend-s2idle-20261125.md`、
`archive/20261219-reports-old/power-on-demand-20261125.md`（407 行）。

### 6.1 主机侧可判的静态结论（不需要设备）

| # | 结论 | 依据（可复现） |
|---|---|---|
| **S1** | 「发热大」= **负载相关**，不是稳态异常：空载 39.9–40.3 °C vs 重度交互 54–59 °C，且无 trip、无限流、`time_in_state` 95% 停在 556 MHz | `archive/20261219-reports-old/thermal-baseline-20261125.md` §0/§1（判据命令在该文 §3） |
| **S2** | **H2「GPU 顶格」已被 A/B 否证**，且否证与内核语义自洽：`min_freq` 是「覆盖 governor 请求的下限护栏」（`Documentation/ABI/testing/sysfs-class-devfreq`），空闲时 `simple_ondemand` 本来就在最低档 ⇒ 525 vs 160 的实际频率轨迹相同，实测差 0.45% 落在噪声内 | `archive/20261219-reports-old/gpu-minfreq-ab-20261125.md` §0（+288.0 vs +289.3 mA，12×60 s） |
| **S3** | 「GPUSS 顶格」这条假设的**来源是我们自己**：`scripts/deploy-desktop-shell.sh:296-300` 把 `min_freq` 钉 ≥525 MHz、`polling_interval=10 ms`，并在部署门里校验（`283–288` 行）。⇒ 改它是**改我们的 tuner**，不是改内核 | `grep -n 'min_freq\|polling_interval' scripts/deploy-desktop-shell.sh` |
| **S4** | `deep` 不可用是**双重**的：① 平台无 PSCI `SYSTEM_SUSPEND`（7.2 时代进 `mem` 即黑屏；vk130 `deep` 也 1.43 s exit）；② 即便固件宣告 OSI，上游**默认仍 PC 模式**（`psci.c:794`），层级拓扑只在 OSI 下启用（`cpuidle-psci.c:253`）⇒ 「cluster 深睡没生效」的默认解释是拓扑模式，不是 DT 缺 `idle-states` | PLAN §5 U2/U3 + 仓内 `archive/20261219-reports-old/suspend-pcie-l2-blocker-20261020.md` |
| **S5** | 驻留时长**只能**用墙钟/`CLOCK_BOOTTIME`：`suspend_stats/*_hw_sleep` 只由 x86 PMC 写 ⇒ ARM 恒 0。任何「dmesg 差 1.73 s ⇒ 只睡了 1.7 s」的读法都是错的（真驻留 ≈8 min） | `archive/20261219-reports-old/suspend-s2idle-20261125.md` §3/§4-2 + `archive/20261219-reports-old/power-on-demand-20261125.md` |
| **S6** | **与 M2 的交叉风险（本轮新增，主机侧可判）**：`scripts/suspend-drain-rate.sh:85` 仍读 `$BAT/power_now`。一旦 M2-A2 合入（SM8750 变体去掉了 `POWER_PROP_POWER_NOW`），该字段会消失、脚本打印 `power_now=?`。当前该值只用于**打印**（`86` 行 `echo`），不参与判据 ⇒ **风险=低**，但应在 A2 落地时同步改脚本或改读 `current_now` | `grep -rn power_now scripts/ packaging/` → 仅 `suspend-drain-rate.sh:85,86` |

### 6.2 只能在设备窗做、本轮做不了的实测项（按收益排序，判据已现成）

| 序 | 实测项 | 为什么本轮不能做 | 判据（照抄即可） |
|---|---|---|---|
| **A** | **灭屏 5 min 电流基线**（DSI off + 面板断电） | 需设备窗；且面板 resume 要重下固件（`novatek-nvt36xxx-spi … boot-ready`），必须先确认重新点亮路径无回归 | 同负载同 ICL 下比 `qcom-battmgr-bat/current_now` 均值（亮屏 vs 灭屏）；`dump_por` 不需要，注意 `current_now` 只作相对量 |
| **B** | **s2idle 5 min 驻留验收（带 `rfkill block bluetooth` 前置）+ `rtc0` 无人值守唤醒** | 需设备窗；PLAN §4-M1 的部署门 | `echo +300 > /sys/class/rtc/rtc0/wakealarm`（**相对秒，前导 `+`**，11-25 踩过绝对值坑）；驻留 = 墙钟；出口 = `suspend_stats success+1 / fail=0` + 唤醒后 `card0-DSI-1=connected`、`systemctl --failed` 空 |
| **C** | **H3：Firefox 是否落 LLVMpipe** | 必须跑着 Firefox（空载时不可测） | 第一步 `grep -c 'llvmpipe\|swrast' /proc/$(pidof firefox)/maps` > 0 ⇒ 软渲确认；第二步把 `/proc/$(pidof firefox)/environ` 的 NUL 换成换行后 grep 环境变量（`LIBGL` / `MESA` / `MOZ_` 三个前缀） |
| **D** | **H1：`MESA_EXTENSION_OVERRIDE` A/B** | 需重启 phoc 会话（会回归 T19 的撕裂/鬼影），属体验代价，需用户在同一窗口里让出桌面 | 同一页面滚动 2 min，比 `cpuss-0-0` 峰值 + `load`（**先记 load 再记温度**） |
| **E** | **genpd / cpuidle 状态分布**（量化「到底谁在深睡」） | 需设备读 debugfs | `/sys/kernel/debug/pm_genpd/*/{current_state,total_idle_time,active_time}`、`/sys/devices/system/cpu/cpu*/cpuidle/state*/{name,time,usage}`、`sched_energy_aware` |
| **F** | **`clk_ignore_unused` / `pd_ignore_unused` 去留** | 需零写盘 `fastboot boot` 一件镜像（改 cmdline） | 出口门 = 能到桌面 + 能亮屏 + 相机 probe 不回归；收益未知 ⇒ PLAN 已列「下一轮单独立项」 |
| **G** | **thermal zone ↔ cooling device 绑定体检** | 需设备 | `/sys/class/thermal/cooling_device*/{type,cur_state,max_state}` + `thermal_zone*/trip_point_*`；现状 40 °C 无 trip ⇒ 预期全 0 |

### 6.3 静态可判的「不要做」（省一轮设备窗）

`deep` 睡眠、强制 OSI、`powersave` governor（EAS 在、空载已最低档）、USB autosuspend（USB-NCM 是唯一生命线）、
UFS/interconnect 手调（UFS 仅 100/403 MHz 两档、interconnect 无 devfreq 入口）、`thermal-watch.sh AUTO_FALLBACK`
（无 trip，限频 = 负收益）、`power_save=on` 常开（ath12k 突发丢包已被 `net-selfheal.sh` 强制关）。
以上七条在 PLAN §4「明确不做」与 D11 主体里都有依据，本轮只做**交叉一致性核对**，未发现反证。

### 6.4 本轮对 D11 的净增量

1. **S6（M2 交叉风险）** 是本轮新发现：功耗脚本与上游化件之间存在字段级耦合，主机侧即可判、零设备成本。
2. **S2/S3 的因果链补全**：把「GPU 顶格」从「驱动问题」改判为「我们的 tuner + 护栏语义」，两者现在有**代码位置**
   （`deploy-desktop-shell.sh:296-300`）与**ABI 依据**（`min_freq` 覆盖语义）双向支撑，可作 D11 的结项依据。
3. **A（灭屏基线）应排第一**：面板 resume 需重下固件 ⇒ 面板是常驻耗电大户的**静态旁证**已成立，
   但「灭屏能省多少」仍**无任何数字**，这是整条功耗线唯一缺的量。

---

## §7 未做 / 边界（如实记账）

- **未发任何邮件、未回帖、未访问邮箱**（本 lane 无 keyring 前提，且只读纪律）。因此「是否有新回信」全部引用
  `reports/comms-track-20261128.md` / `-d.md`（其窗口末 = `2026-11-28T06:37:52Z`），**本报告之后的新信不在覆盖内**。
- **未查 patchwork**：`state` 不作证据（`PITFALLS #724`），且 11-28 快照已给出逐系列 id；本轮只用 git 内容级。
- **未核 patchwork `/comments`**（API 需逐 id，且已有 11-28 快照覆盖）。
- **未逐行核 `Fixes:` sha 的存在性**（除 `1facae9bc3c1`、`b530b95de22c`、`3389406e6a03` 三枚已核 200）。
- **msm 侧只核了 `msm-next` 一个分支**（`for-next` 分支在 freedesktop 404，`git.kernel.org` 无 robclark 树）。
- **D11 全部为静态推演**，未上机、未取任何现场数值（A–G 七项判据已写好，等设备窗）。
- **未改** `TASKS/*`、`INDEX.md`、`patches/*`、`DEVICE/`、`RESOURCES/`、`PITFALLS/README.md`、`RUNBOOK-*`。

---

## §8 给父代理的动作建议（按可合并性排序）

1. **改 M2 行**（最高优先）：把「A2 在评审 / P3 已发」改成「**两件均静默 32.4 / 11.7 天、已掉出 D10 在飞清单**」，
   并落一条统一处置待办（合并 ping 或判废重做；重做须 rebase 到 `7.4-rc4`）。← D1
2. **改 M3-DTS 行**：代次 v9 → **v10（`20261126052057.1544590-1`，3×250）**，`v11` 标注「备料未投」。← D2
3. **改 M6 行**：补 `Reviewed-by: Dmitry Baryshkov`（`11-27T20:26:52Z`）+ `Cc: stable`，状态改「**等 msm-next 取件**」。← D5
4. **改口径**：`archive/20261219-reports-old/upstream-status-20261125.md` §0「1 个系列已进树」→「**进维护者树 + next，未进 mainline（`7.4-rc4`）**」；
   M12 同口径。← D3
5. **改 M4 行**：补「camss v2 两枚在审（series 1197609）」与「iris 1/3 已证与主线 `1facae9bc3c1` 逐字重复、请 drop」。← D4
6. **关掉 M1 / M5 / M7 / M9 四行**为「结论件 / 无上游件」，避免每轮重复核对。← §2
7. **`M3-6` WCN7861 显式判废或标注「未投」**，别留成备料。← D6
8. **D11 排程**：A（灭屏基线）> B（s2idle 5 min 日常化验收）> E（genpd/cpuidle 分布）；C/D 只在用户肯让出桌面时做；
   F 单独立项（需一件改 cmdline 的镜像）。S6 只需在 A2 落地时顺手改 `suspend-drain-rate.sh`。
