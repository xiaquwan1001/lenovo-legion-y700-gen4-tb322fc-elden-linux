# 驱动上游化备料总账审计（lane E，2026-11-29，只读 + 只起草）

> **性质**：主机侧**只读现查 + 只起草**。零投递、零 patchwork 推送、零 `git commit`/`push`、**未改** `TASKS/`、`patches/`、
> `INDEX.md`（台账建议以 §6「逐行 diff 建议」交父代理合并）。**本 lane 唯一写入 = 本文件**。
> 门禁跑在 `/tmp/gatew`（`git worktree` 出的 7.4-rc3 树）+ `/tmp/dtbc`（`O=` 输出目录），收口已 `worktree remove`（重建命令见 §8）。
> **窗口**：`2026-11-29T03:30Z`（`date -u` 实测）→ `03:5xZ`。报告名用 20261129 = 主机 CST。
> **输入**：`TASKS/UPSTREAM.md` §7（M1–M12 行内即权威）、`patches/upstream/*/{README,SENT,GATES}`（100 个目录 + README.md）、
> `archive/20261219-reports-old/upstream-status-20261125.md`、`archive/20261219-reports-old/upstream-m-series-recon-20261129.md`、
> `archive/20261219-reports-old/upstream-m-series-advance-20261129.md`、`AGENTS.md`「能力缺口默认上游化／上游发信」。
> **判据层级**沿用 recon §1：**L1** = `torvalds/master`、**L2** = 维护者树、**L3** = `linux-next master`（三者当前互不相同）。
> `patchwork state` 一律不作证据（`PITFALLS #724`）。查不到写「无法核实 + 原因」；外网命令一律 `timeout -k`；探测脚本 3 次重试（杜绝把 TLS 抖动写成 404）。

---

## §0 结论（一句话 + 六个数字）

**一句话**：`patches/upstream/` 100 个目录归成 §2 的 28 行 —— **已进维护者树 + next 1 项**（wl2868c，torvalds 仍 404）、
**已投在飞等回信 14 项**、**被上游覆盖或形状被否 4 项**（charger-icl、kaanapali-tnoc、q28-dispcc-v1、camss 主体 v2 线）、
**用户裁决关闭 1 项**（M3-6）、**备料未投/冻结 6 项**、**已撤回 1 项**（M9）、纯占位/素材 4 项、用户态 MR 7 项（不属内核）；
本轮 3 个「可发未进树」系列门禁重跑**全绿**；
新发现 **2 个内容级真缺口**（`awinic,aw88461` 功放上游 404；`awinic,aw86937` 触觉上游 0 命中且我方 v4 已备料），
并**否证 3 个候选缺口**（iris / GPU-A830 / SM8750 音频 machine driver 上游都不缺）。

| 指标 | 实测值（判据见对应节） |
|---|---|
| 基线版本（L1/L3 双树 `Makefile`） | `7.4.0-rc4`（81790 B / 82436 B） |
| `patches/upstream/` 目录 | **100**（`ls -d patches/upstream/*/ \| wc -l` = 100，另有 1 个 `README.md`）→ §2 归为 **28 行** |
| 真进 `torvalds/master` 的我方提交 | **0**（`sm8750-lenovo-elden.dts` 404/404；`qcom.yaml` 三树 `elden`=0/0/0） |
| 进维护者树 + next | **1 组 / 3 枚**（`84e67d2ee13f` T404 N200 B200；`602f57223457` N200） |
| 本轮门禁重跑 | **3 系列 / 11 枚**：apply **11/11 rc=0**，checkpatch **0 ERROR**，dt_binding_check **rc=0 ×2**，dtbs **0 诊断 ×2** |
| 新缺口 / 否证候选 | **2 / 3** |

---

## §1 基线（先钉死「进树」判什么）

```bash
timeout -k 5 60 curl -sSL '…/torvalds/linux.git/plain/Makefile' | grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) ='
# VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc4      (81790 B)
timeout -k 5 60 curl -sSL '…/next/linux-next.git/plain/Makefile?h=master' | …同上
# VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc4      (82436 B)
```

⇒ **mainline 与 linux-next 都仍 `7.4.0-rc4`**（`7.5` 合并窗口未开）⇒ 凡「已进 `for-7.5`/`for-next`」的件**必然**在 torvalds 404，
这是**层级差异**，不是退步。判据一律用 `commit/?id=` 存在性（200 vs 404）+ `plain/<path>` 内容级 grep；
`log/?qt=grep` 对 linux-next 不可信（recon §5-1 已证）。

**工具事实（本轮新增 2 条）**：

1. **12 位缩写 sha 命中时是 301 不是 200**；`curl -sSL` 会跟到最终页 ⇒「301→200 = 存在、301→404 = 不存在」。
   本轮 `df53055c540f` 首跳 301、跟随 200（真提交 `Input: aw86927 - add support for Awinic AW86938`）。
2. **`git apply --check` 必须按系列顺序累计**：对第 2 枚单独 `--check` 会报 `error: 补丁未应用`
   （本轮在 `haptics-v3` 的 0002/0005 实测到）= **假失败**，不是 rebase 债；系列级判据一律用「按序累计 apply」。

---

## §2 全系列可发/阻塞总账（一行一账）

> 列：系列 / 目录（代次升序，**最新**加粗）/ 最新代次 / **是否进 mainline 或 next（内容级现查）** / 阻塞点 / 下一步动作与时间点。
> 字节数 = `curl -w '%{size_download}'`，命中 = `grep -c`，全部本轮实测（注明「引」= 引自今天的 advance/recon）。

| # | 系列 | 目录（代次升序，**最新**加粗） | 最新代次 | 是否进 mainline / next（内容级） | 阻塞点 | 下一步（时间点） |
|---|---|---|---|---|---|---|
| 1 | **M2-A2** battmgr `power_now` | m2-2026-10-13 → m2-a2-linuxnext-20261027（已投 10-27）→ **m2-2026-10-13 的 A2 件** | 1 枚 | **否**：`qcom_battmgr.c` L1 **51204** / L3 **56351** / L2 `sre for-next` **56367 B**；`QCOM_BATTMGR_SM8750\|sm8750-pmic-glink` = **0/0/0** | 等回信（ping 已 11-29T00:39Z 发，lore 200/133800 B）；**维护者最后发言 10-23T13:57:29Z ⇒ 36.6 天** | 至 **2026-12-09** 仍静默 ⇒ rebase 重做 v3（投 mainline 五 hunk `git apply --check` **rc=0 已验证**） |
| 2 | **M2-P3** DPU gamma LUT 长度校验 | dpu-gamma-lut-v2-20261113 → **…-sent-20261117** | 1 枚（v2 投 11-17） | **否**：`dpu_crtc.c` L1/L3 **54528 B 逐字节同**；`lut_size\|gamma_lut_size` = **0/0**；`_dpu_crtc_get_gc_lut()`（818）仍只判空 | 等回信（ping 11-29T00:39Z，lore 200/5628 B）；静默 **12.0 天** | 与 #1 合并处置；v3 草稿已在 `out/mail-20261129/p3-gamma-v3-resend-draft.txt` |
| 3 | **M3-DTS** elden 板 DTS | board-dts-single(v7) → v8 → v9 → **elden-dts-v10-20261126** → elden-dts-v11-20261126（**0 patch**） | v10 = 3 枚（11-26T05:20:57Z 投，3/3 250） | **否**：三树 `qcom.yaml` **39790 / 41024 / 41024 B**，`elden` = **0/0/0**；`sm8750-lenovo-elden.dts` **404/404** | 等 Krzysztof/Conor/Rob（1/2 已带 `Acked-by` 11-25）；v11 无 DTS 改动 | 至 **2026-12-10**（14 天）未取件 ⇒ 发**一封 ping**，**不发 v11** |
| 4 | **M3** dwc3 双 connector | m3-dwc3(v6) → v7(v8) → v9…v15 → **dwc3-v16-20261125** | v16 = 4 枚（11-26T14:23Z 投） | **否**：`snps,dwc3.yaml` L1 **2517** / L3 **2533** / L2 `usb-next` **2533 B**，`endpoint` = **0/0/0** | 等 Greg/Thinh；Greg「真机测试后再发」未闭环 | 不重投；观察判据 = `usb-next` 该计数 0→正 |
| 5 | **M6** dsi/phy `PLL_SYSTEM_MUXES` | m1-2026-10-14(v1) → m6-dsi-pll-v2(sent 11-17) → **m6-dsi-phy-v3-20261126** | v3 = 1 枚（11-26T05:20:49Z 投） | **否**：`dsi_phy_7nm.c` L1 **47664** / L3 **47664** / L2 `msm-next` **47680 B**，计数 **2/2/2**；`dsi_7nm_phy_enable()`（960）内 0 次 | **已有 Dmitry `R-b` + `Cc: stable`（11-27T20:26:47Z）** ⇒ 只能等取件 | 不发 v4；观察判据 = 计数 2→3 |
| 6 | 旧代 `dsi-phy-muxes-v2` | **dsi-phy-muxes-v2-20261116** | 2 枚 | 被 #5 取代（同题重切） | — | 留档 |
| 7 | **M6-B5-P4** bonded DSI 命令 DMA RFC | m6-b5-p4-20261026 → **m6-b5-p4-rfc-20261027（0 patch，仅 RFC-SCOPE.md）** | 0 枚 | 上游无对应件（`CMD_DMA_CTRL.BROADCAST_EN` 描述有、驱动从不置位 —— RFC-SCOPE F2/F3） | **未投**；需先收敛 45 hunk、去 Q28 钩子（F5）、两魔数无法由 `dsi.xml` 解释（F4） | 起草 RFC 正文（0 代码）；触发 = 有人接手 B5 线 |
| 8 | **M6-B5-v2** DSI video/bonded | **m6-b5-v2-20261102** | 5 枚 | 未投 | **用户 11-02 裁决保守冻结** | 等「项目全盘审计轮」 |
| 9 | **M8** mdss 块复位 | q28-dispcc(⛔v1) → q28-dispcc-v2 → m8-mdss-v3/v4 → **m8-mdss-v5-20261114** | v5 = 4 枚（3 R-b，11-25 换址补发） | **否**：`msm_mdss.c` L1 **15679** / `msm-next` **15705 B**，`reset_control_get_optional_exclusive\|array_get` = **1/1**；`mdss-common.yaml` **2314 B** 仍单条 `MDSS_CORE`；`sm8750.dtsi` `mdss@` = **0** | 等 Dmitry/Konrad/Bjorn；**唯一实质欠账 = `0xa000` 单变量上机未证** | 保持等；★门禁证据见 §3-B（dtbs 0 诊断） |
| 10 | 旧代 `dispcc-reset-v2` | **dispcc-reset-v2-20261113** | 3 枚 | 未投（README 结论 = 建议撤回 RFC） | 待用户裁决 A7 | 裁决后归档 |
| 11 | **M4-a** aw86937 触觉 | aw86927(v1) → haptics-v2 ×2 → haptics-v3 → aw86927-v3-prep(⛔) → **aw86927-v4-prep-20261124** | v4 = 7 枚（11-24T04:50Z 投，7 封 250） | **否**：`aw86927.c` L1 **24592** / L3 **24621** / L2 `dtor input next` **24592 B**，`AW86937` = **0/0/0**；`awinic,aw86927.yaml` **1055 B**，`aw86937` = **0** | 等 Dmitry Torokhov（5.0 天零回帖） | 至 **2026-12-01**（7 天）可议一封 ping；门禁已重跑全绿（§3-A） |
| 12 | **M4-b** camss CSIPHY 2.4.0 | camss-csiphy-24 ×2 → **camss-csiphy-24-v2-20261117** | 3 枚 | **降级 delta**：`phy-qcom-mipi-csi2-3ph-dphy.c` L1 **16486** / L3 **17232 B**，`sm8750\|kaanapali` = **0/1**（next 的 1 处 = `:377 mipi_csi2_dphy_3nm_kaanapali` ⇒ 上游 v7 只进了 cfg 表，**没进** `qcom,sm8750-csi2-phy` 映射） | 上游 Wenmeng `[v7 06/23]` 未进树 ⇒ delta 前置不成立 | 继续冻结；观察判据 = L3 该文件出现 `sm8750` |
| 13 | **M4-c** camss CSID unwind / VFE stream | m4-camss-fixes(sent 10-29) → series-2026102{7,8,8-v2,9-v3} → **m4-camss-v2-20261031** | 2 枚（series 1197609 v2，10-31T04:11Z 投） | **否**：`camss-csid.c` L1/L3 **32305 B**，`disable_clocks:\|put_parent:` = **0/0** | 在审 **29.0 天**、零人类回帖；`camss-fixes` 那批静默 **30.6 天** | 至 **2026-12-09** 静默 ⇒ 发一封 ping（挂 v2 cover）；门禁已重跑（§3-C） |
| 14 | camss 杂项单件 | **camss-icc-20261031**（2 枚）、**camss-drop-contiguous-20261113**（1 枚） | 2 / 1 枚 | 进不了树（依赖主体）：`qcom,sm8750-camss.yaml` L1 **404**；`camss.c` L1 **139860 B** `sm8750` = **0**（SoC 表止于 `sm8650_resources`） | 两目录**无 README** | 补 README + 并入 camss 主体线，**不单独投** |
| 15 | camss 我方主体（已废） | m4-camss-series ×4 + **qcom-camss-sm8750-v6-20260721**（0 patch，外部基线 mbox） | v2 = 10 枚（未发） | ⛔ 被上游 Qualcomm v6/v7 取代（0005/0006 被 reviewer 否） | — | 只留作 v6 合入后 rebase 素材 |
| 16 | **coresight** MODULE_DEVICE_TABLE | **coresight-moduletable-20261127** | 6 枚（v2 投 11-27T13:30Z，带 James Clark `R-b` + `Fixes:`） | **否**：`coresight-ctcu-core.c` L1 **8198** / L3 **8518** / L2 `coresight next` **8534 B**，宏计数 **0/0/0**；`coresight-tpda.c` L1 **15628** / L3 **15672 B** = **0/0** | 等取件（1.6 天） | 不动作；观察判据 = 0→1 |
| 17 | **SM8750 TNOC periphid** | **sm8750-tnoc-periphid-20261127** | 3 枚（v1 投 11-27T13:31Z） | **否**：`sm8750.dtsi` `tn@109ab000`（5174）块内 `primecell-periphid` = **0**（L1/L3 同）⇒ 我方与 Jie Gan 件都未进 | 已自认 superseded（Jie Gan series 1214623 同节点同值）；sashiko `[Low]` 指缺 `Fixes:` | 不投 v2 |
| 18 | kaanapali TNOC periphid | **kaanapali-tnoc-periphid-20261127** | 2 枚 | ⛔ SUPERSEDED（上游同型件 patchwork 14995781） | — | 留档 |
| 19 | **M10** ADSP fastrpc non-secure | **sm8750-adsp-nonsecure-20261107** | 1 枚（v3 换址 11-25T02:23Z） | **否**：`sm8750.dtsi` L1 **173261** / L3 **173489 B**，`non-secure-domain` = **1/1**（唯一命中 **6411**，父块 `label="lpass"` = CDSP；ADSP `fastrpc` 在 2570 无该属性） | 等 Konrad/Ekansh/Srini（4.1 天） | 不动作；观察判据 = 1→2 |
| 20 | **M11** pstore/ram initrd 重叠 | **pstore-ram-initrd-overlap-20261116** | 3 枚（v1 + 11-25 ping） | **否**：`fs/pstore/ram.c` L1 **26504** / L3 **26504** / L2 `kees master` **25864 B**，`initrd` = **0/0/0**（kees 树落后 640 B，仅旁证） | 等 Kees（13.0 天） | **2026-12-02** 仍静默再议第二封 ping |
| 21 | **M12** charger ICL | **charger-icl-20261125** | 3 枚（`SEND.sh` exit 99） | ⛔ **被上游覆盖**：`be5e7367bceb` L1 **404** / L3 **200** / L2 `sre for-next` **200** | — | 结项，只留 backport 参考 |
| 22 | **M1-U6** q6v5_pas DTB 固件泄漏 | **m1-pas-dtbfw-20261027** | 1 枚（10-27T13:29Z 投） | **否**：`qcom_q6v5_pas.c` L1 **52404** / L3 **52857 B**，`dtb_firmware` = **30/30**（成员仍在 ⇒ 我方「收局部变量 + 立即 release」未合入） | ⚠ **无任何报告/台账行跟踪**（`comms-track-2026112*` 无 `dtb_firmware`/`q6v5_pas`）⇒ 静默 **32.6 天** | **本轮新发现**：与 M2 同批 ping，或判废；不得继续无跟踪 |
| 23 | **wl2868c** camera PMIC | v1…v11 → **wl2868c-v12-20261117** | v12 = 3 枚（未发；合入件出自 v11 线） | ✅ **进维护者树 + next（未进 mainline）**：`84e67d2ee13f` L1 **404** / L3 **200** / L2 `broonie regulator for-7.5` **200**；`602f57223457` L3 **200**；`willsemi,wl2868c.yaml` L1 **404** / L3 **200（2444 B）** | 等 `7.5` 合并窗口 | **v12 建议判废**（唯一改动 = 补 Rob `R-b`，合入件已含）⇒ 只留记录 |
| 24 | **v4l2-compliance iris** | **v4l2-compliance-iris-20261127** | 5 文件 / 实发 3 贴（v3 单贴 11-28T02:36Z） | **1/3 已与主线重复**（`1facae9bc3c1`；主线 `iris_vidc.c:486` 已是 `platform:%s:%s`）；2/3 缺陷仍在（`iris_vdec.c` 52–55 `V4L2_COLORSPACE_DEFAULT`） | 等 Bryan（1/3 需 `Fixes:`+`Cc: stable`；同份核定判 1/3 drop、3/3 被 crop seed 取代） | 只等回信；台账写「1/3 请 drop」为结论 |
| 25 | **M3-6** WCN7861 PMU | **m3-6-2026-10-13** | 2 枚（从未投） | **否**：`qcom,qca6390-pmu.yaml` L1 **200 / 6124 B** `wcn7861` = **0**（binding 已迁到 `regulator/`）；`pwrseq-qcom-wcn.c` L1 **200 / 16375 B** = **0** | ✅ 用户 11-29 裁决关闭；⚠ 口径更正见 §4-G | 关闭；重开条件 3 条（advance §5.3） |
| 26 | **M9** gic-its LPI 认领 | **m-gic-its-claim-20261024** | 1 枚 | 未进（Marc Zyngier 明确否方案） | 已撤回 | 关闭 |
| 27 | 占位/证据目录（4） | `merge-batch1-20261112`(0,mbox) / `mdss-v5-q28-evidence-20261116`(0) / `gunyah-v17`(0，`v17raw.txt` 是被反爬拦的 HTML) / `qcom-camss-sm8750-v6-20260721`(0) | 0 | — | — | 素材，不进状态总账 |
| 28 | 用户态 MR（7） | `phoc-im-keyboard-grab-2026-10-18` + `phosh-u1…u6-20261129` | 全 **0 patch** | 不属内核上游化 | U1 = gmobile **!131 opened**（2 notes）；U3/U4/U6 **BLOCKED**；U5 **HOLD**；U2 已降级 | 按各自 README，不并入本总账 |

**跨目录对账（供合并）**：

- **代次链（只留最新）**：dwc3 v9→v16、wl2868c v1→v12、elden-dts v8→v11、aw86927 v1→v4、camss 主体 4 代、dsi/phy 3 代、mdss/dispcc 6 代、camss-csiphy 3 代、m3 板支持 6 代。
- **被上游覆盖/否**：`charger-icl`（be5e7367bceb）、`kaanapali-tnoc`（14995781）、`q28-dispcc-v1`（Taniya Das 否形状）、camss 主体 v2 线（Qualcomm v6 正统）、m2-P1（3389406e6a03 逐字重复）、v4l2 1/3（1facae9bc3c1）。
- **0 patch 占位 9 个**、**无 README 目录 14 个**（`camss-icc-20261031`、`camss-drop-contiguous-20261113`、`dwc3-v11-20261121`、`m2-a2-linuxnext-20261027`、`m3-1-v5-dt-resend-20261102`、`m3v5-20261030`、`m3v5-fix-20261030`、`m4-camss-fixes-20261029`、`m4-camss-v2-20261031`、`v4l2-compliance-iris-20261127`、`wl2868c-{20261028-v2,driver-20261028,v2-20261029,v2b-20261030,v4-20261031,v5-20261102}`）⇒ 属台账质量债。

---

## §3 门禁重跑（3 个「我方认为可发但还没进树」系列）

**关键前提**：本地最新树 = `build/elden-tree` @ **`aebb72744764` Linux 7.4-rc3**，mainline 已 `7.4-rc4`，本机**没有 rc4 树**
（`git -C build/elden-tree tag --list 'v7.4*'` → rc1/rc2/rc3）。为让结论对 rc4 有效，先做**目标文件逐字节对照**
（本地 rc3 vs 远端 rc4 `plain/`，`sha256sum` 前 16 位）：

| 文件 | rc3 本地 | rc4 远端 | 判 |
|---|---|---|---|
| `drivers/input/misc/aw86927.c` | `a6ac51582003a884` | `a6ac51582003a884` | IDENTICAL |
| `Documentation/…/input/awinic,aw86927.yaml` | `1ce2005e5387650d` | `1ce2005e5387650d` | IDENTICAL |
| `drivers/gpu/drm/msm/msm_mdss.c` | `e6186a1bf87e87b5` | `e6186a1bf87e87b5` | IDENTICAL |
| `Documentation/…/display/msm/mdss-common.yaml` | `d4053d1b5c01e7ad` | `d4053d1b5c01e7ad` | IDENTICAL |
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` | `128164f3bc3f2129` | `128164f3bc3f2129` | IDENTICAL |
| `drivers/media/…/camss/camss-csid.c` | `d5503cef039c7021` | `d5503cef039c7021` | IDENTICAL |
| `drivers/media/…/camss/camss-video.c` | `13c9e3deb738aa5f` | `13c9e3deb738aa5f` | IDENTICAL |

⇒ **7/7 目标文件 rc3 与 rc4 逐字节相同** ⇒ 下面 `git apply` 的 rc=0 可迁移到 `7.4-rc4`。

**门禁树与公共命令**：

```bash
cd /home/xuqianhui/y700-elden
git -C build/elden-tree worktree add --detach /tmp/gatew aebb72744764      # 7.4-rc3 pristine
for p in <系列补丁按序>; do git -C /tmp/gatew apply "$PWD/$p"; done          # 累计 apply（非 --check）
TM=$(mktemp -d); cp patches/upstream/<SER>/*.patch $TM/                      # checkpatch 必须在空目录跑
( cd $TM && perl $PWD/build/elden-tree/scripts/checkpatch.pl --strict --no-tree *.patch )
make -C /tmp/gatew O=/tmp/dtbc dt_binding_check DT_SCHEMA_FILES=<改动的 yaml>  # 39 s
```

### §3-A `aw86927-v4-prep-20261124`（M4-a，在飞 5.0 天，未进树）

| 门 | 命令 | 实测结果 |
|---|---|---|
| G1 系列落树 | 6 枚按序 `git -C /tmp/gatew apply` | **6/6 rc=0**（无 offset/fuzz）；`diff --stat` = `awinic,aw86927.yaml +1` / `aw86927.c +195 −26`，合计 **2 文件 +170 −26** |
| G2 checkpatch | `--strict --no-tree` ×7（含 cover） | 逐件 `total:` = `0E/0W`(cover,0 行) · `0E/**1W**`(0001) · `0E/**1W**`(0002) · `0E/0W`(0003) · `0E/0W`(0004) · `0E/0W`(0005) · `0E/0W`(0006，210 行) ⇒ **0 ERROR 全集**；`grep -c '^WARNING:'` = **2** |
| G2' 那 2 个 W 的定性 | `grep -A1 '^WARNING:'` | 两处均为 `WARNING: Unknown commit id 'df53055c540f'`（`Fixes:` 靶）。**该提交真实存在**：`commit/?id=df53055c540f` 首跳 301、跟随 **200**，标题逐字 `Input: aw86927 - add support for Awinic AW86938`；本机 `build/elden-tree` 是 `[blob:none]` 浅克隆、`git cat-file -t df53055c540f` 无此对象 ⇒ **环境假阳性**（与 `GATES-v4.md` G2' 口径一致） |
| G3 dt_binding_check | `DT_SCHEMA_FILES=…/input/awinic,aw86927.yaml` | **rc=0**，日志含 `DTEX …awinic,aw86927.example.dts` + `DTC [C] …awinic,aw86927.example.dtb`，**0 诊断** |

### §3-B `m8-mdss-v5-20261114`（M8，在飞 15 天 + 3 R-b，未进树）

| 门 | 命令 | 实测结果 |
|---|---|---|
| G1 系列落树 | 3 枚按序 apply | **3/3 rc=0**；`diff --stat` = `mdss-common.yaml +4−1` / `qcom,sm8750-mdss.yaml +3−1` / `sm8750.dtsi +3−1` / `msm_mdss.c +5−3`，合计 **4 文件 +9 −6** |
| G2 checkpatch | `--strict --no-tree` ×4 | cover `0E/**1W**/0C`（W = `Prefer a maximum 75 chars per line`，#15）；0001/0002/0003 各 `0E/0W/0C` ⇒ **0 ERROR** |
| G3 dt_binding_check | `DT_SCHEMA_FILES=…/display/msm/mdss-common.yaml` | **rc=0**（`SCHEMA`/`CHKDT`/`LINT`/`STYLE` 全无诊断），39 s |
| G4 dtbs + schema（★本轮新增，v5 的 `GATES.md` 只有静态件） | `make -C /tmp/gatew O=/tmp/dtbc ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig` → `qcom/sm8750-mtp.dtb qcom/sm8750-qrd.dtb` → `dt-validate -s /tmp/gatew/Documentation/devicetree/bindings <dtb>` | 两 DTB 均 **构建成功**（130567 B / 126951 B）；`dt-validate` **rc=0、诊断 0 ×2**。DTB 反编译可见 `display-subsystem@ae00000 { compatible="qcom,sm8750-mdss"; resets = <0xac 0x00 0xac 0x01>; … }`（**2 条** reset，与 0003「describe the second MDSS block reset」一致；`minItems: 1` + 3 `items` 形状在真 SoC DTB 上 schema-clean） |

### §3-C `m4-camss-v2-20261031`（M4-c，在审 29.0 天，未进树）

| 门 | 命令 | 实测结果 |
|---|---|---|
| G1 系列落树 | 2 枚按序 apply | **2/2 rc=0**；`diff --stat` = `camss-csid.c +45 −?` / `camss-video.c +109 −?`，合计 **2 文件 +85 −69** |
| G2 checkpatch | `--strict --no-tree` ×3 | cover `0E/0W/0C`；0001 `0E/0W/0C`（70 行）；0002 `0E/0W/0C`（134 行）⇒ 全集 **0E/0W/0C** |
| G3 dt_binding_check | — | **SKIP（诚实）**：本系列 0 个 yaml/dts 改动（只动 `camss-csid.c`/`camss-video.c`），无 binding 可校验 |

### §3-D 附加：`haptics-v3-20261118`（已被 v4 取代，仅作「代次是否真被取代」的对照）

6 枚按序 apply **6/6 rc=0**（`+150 −26`）；checkpatch 同 A 的分布（0001/0002 各 1W = 同一 `df53055c540f` 假阳性）；
`dt_binding_check` rc=0。⇒ **v3 内容本身仍是绿的**，它不上投的唯一原因是**代次被 v4 取代**（`SENT.md`：v4 六枚含 v3 的全部处置 + 重写 6/6）。

---

（以下 §4–§8）

---

## §4 新缺口发现（内容级证据 + 三问门 + 否证表）

> 方法：对 mainline `7.4-rc4` 逐文件 `plain/` 取件 + `grep -c`；本板现状用**本地日常线树** `build/daily`（= 在机内核血统）
> 与 `patches/` 两面对照。**只报「上游缺 + 本板确实在用」的**，并把任务里点名的 4 个候选逐个判真伪（含否证）。

### §4-A 【新缺口 1】`awinic,aw88461` 智能功放（ASoC codec）—— 上游**完全没有**

| 面 | 现查（命令 / HTTP / 字节 / 命中） | 判 |
|---|---|---|
| 上游驱动 | `plain/sound/soc/codecs/aw88461.c` → **404（3001 B 错误页）**；`tree/sound/soc/codecs` 的 aw* 名单 = `aw87390.c` `aw88081.c` `aw88166.c` `aw88261.c` `aw88395/` `aw88399.c` `aw88399-lib.c`（**无 aw88461**） | 驱动缺 |
| 上游 binding | `plain/Documentation/devicetree/bindings/sound/awinic,aw88395.yaml` → **200 / 2240 B**，`grep -c aw88461` = **0**（enum 只有 `aw88261/aw88395/aw88399`，行 18–25） | binding 缺 |
| 本板驱动 | `build/daily/sound/soc/codecs/aw88461.c` = **15328 B / 547 行**；`of_match` = `{ .compatible = "awinic,aw88461" }`（**530–531**）；`Kconfig` = `config SND_SOC_AW88461` → `tristate "Awinic AW88461 I2S amplifier"`（**667–676**） | 在用 |
| 本板 binding | `build/daily/…/bindings/sound/awinic,aw88395.yaml` = **2463 B**（比上游 **+223 B**）：enum 多一行 `- awinic,aw88461`（**26**）+ `if: compatible const awinic,aw88461 → required: reset-gpios, firmware-name, awinic,sync-flag: false`（**64–73**） | 本地已扩 |
| 本板消费者 | `build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2114` `compatible = "awinic,aw88461";` | 有消费者 |

**三问门**：
- **Q1 上游有对应子系统吗？** 有 —— ASoC codec 框架（`sound/soc/codecs/`），**必须**用它，不能自创节点/接口。
- **Q2 上游有同类芯片驱动吗？** 有 —— 同族 `aw88261.c` / `aw88399.c`（Awinic 智能功放，同 binding 家族 `awinic,aw88395.yaml`）⇒ **扩展/复用，不新写框架**。
- **Q3 硬件事实还是软件策略？** 混合：I2S 功放 + `reset-gpios` + `firmware-name`（调音 image）是**硬件事实**（进 DT）；
  但 547 行里有大量 vendor 初始化序列 ⇒ **发送前必须过 policy §9 的 Q3 违例扫描**（`module_param*` / 模块级全局 / 魔数表）。

**最小提交形状（建议 2 枚）**：① `dt-bindings: sound: awinic,aw88395: document AW88461`（= 本地那 **+223 B**，
enum + if/then）；② `ASoC: codec: add Awinic AW88461 amplifier`（547 行，去 vendor 化 + Q3 扫描 + `W=1` 编译 + 上机出声）。
**维护者（`plain/MAINTAINERS` 实查，956100 B）**：**没有 aw88395/aw88261 家族的 MAINTAINERS 条目**（`grep -c 'sound/soc/codecs/aw'` = **0**）⇒
入口 = `SOUND`（M: Jaroslav Kysela / Takashi Iwai，L: `linux-sound@vger.kernel.org`，**26264–26269**）+ ASoC 侧 Mark Brown
（`get_maintainer.pl` 按路径补，**本轮未跑，诚实标注**）。
**风险（最高优先级要写清）**：这是 vendor 血统代码，**不是**我方原创；牵涉固件 tuning image（`firmware-name`）⇒
上游很可能要求先说明「为什么不能复用 `aw88399` 的 regmap/系列抽象」。

### §4-B 【缺口 2】`awinic,aw86937` 触觉（任务候选 ①）—— 上游仍 **0 命中**，我方 v4 已备料且门禁绿

| 面 | 现查 | 判 |
|---|---|---|
| 上游驱动 | `aw86927.c` L1 **24592 B** / L3 **24621 B** / L2 `dtor/input.git?h=next` **24592 B**，`grep -c AW86937` = **0/0/0** | 缺（连维护者树都没有） |
| 上游 binding | `awinic,aw86927.yaml` L1 **200 / 1055 B**，`aw86937` = **0** | 缺 |
| 本板消费者 | `build/daily/…/sm8750-lenovo-elden.dts` **2083** 与 **2097** 两处 `compatible = "awinic,aw86937"` | 在用（双马达） |
| 我方备料 | `patches/upstream/aw86927-v4-prep-20261124/` 6 枚（+170 −26）；门禁见 §3-A **全绿** | 已备料 |

**三问门**：Q1 有（input/misc 子系统）· Q2 有（同文件 `aw86927`/`aw86938` 已在上游，**扩展 enum + 分支**，不新写驱动）·
Q3 纯硬件事实（boost 参考电压 / 模式掩码 / 播放-挂起时序）= DT 值 + 代码，**无策略件**。
**最小提交形状 = 现有 v4 六枚**（`Fixes:` 靶 `df53055c540f` 已核 200）。**维护者**：`INPUT (KEYBOARD, MOUSE, JOYSTICK, TOUCHSCREEN) DRIVERS`
M: **Dmitry Torokhov**（`plain/MAINTAINERS:13198–13202`）。
**风险**：低（v2 已经过 sashiko 一轮 + 我方 6 封全 250）；唯一未知 = 维护者节奏。

### §4-C 否证表（任务点名的候选，逐个判真伪）

| # | 候选 | 内容级证据 | 判 |
|---|---|---|---|
| ② | **tplg/audio**「sm8750 sound card 是否仍无 upstream 件」 | **否证**：`sound/soc/qcom/sc8280xp.c` L1 **200 / 22366 B**，`grep -c sm8750` = **3** —— `726: static const struct qcom_snd_soc_common sm8750_priv_data = {`、`727: .driver_name = "sm8750",`、`752: { .compatible = "qcom,sm8750-sndcard", .data = &sm8750_priv_data },` ⇒ **machine driver 上游已有**。`sm8250.c`（7865 B，`dt_match` 225–236，止于 `qcom,sm8250-sndcard`）里 0 命中，但那是另一条容器线，**不能据此判「上游缺音频」** | **不是新缺口** |
| ②′ | tplg/audio 的**真实**剩余 delta | `sm8750.dtsi` L1 **173261 B**：`sound {` 根节点 = **0**、`bluetooth` = **0**；但 `wsa-macro\|lpass-wsa\|soundwire` = **10**（codec/SWR/ADSP 基建齐全）；本板卡 = `build/daily/…/sm8750-lenovo-elden.dts:1124–1125` `sound { compatible = "qcom,sm8750-sndcard", "qcom,sm8450-sndcard"; }` ⇒ **缺的是板级 `sound{}` dai-link 节点 + tplg/UCM 资产**（`PITFALLS #698`：`snd-sc8280xp` 已 bound，丢的是 tplg/UCM） | **真 delta，但属「板级 DTS + 用户态资产」，非驱动缺口** |
| ③a | camss SM8750 专用表项 | `camss.c` L1/L3 **139860 B**，`grep -c sm8750` = **0/0**（SoC 表止于 `sm8650_resources`）；`qcom,sm8750-camss.yaml` = **404**；`camss-csiphy.c` 25416 B / `camss-csid.c` 32305 B / `camss-vfe.c` 55809 B 全 **0** | **缺口为真**，但**上游 Qualcomm v6/v7 已在做**（`patches/upstream/qcom-camss-sm8750-v6-20260721/` 存的正是其 v6 七枚）⇒ **不重复立项** |
| ③b | iris SM8750 | `iris_probe.c` L1 **10832 B** `sm8750` = **2**（`450: .compatible = "qcom,sm8750-iris"`）；`iris_platform_vpu3x.c` **9376 B** = **6**（`198: const struct iris_platform_data sm8750_data = {`，引用 `iris_platform_sm8750.h` 558 B 专用 clk/reset 表） | **不缺**（专用平台表已在主线） |
| ④ | 充电 / PMIC glink | `commit/?id=be5e7367bceb` L1 **404** / L3 **200** / L2 `sre for-next` **200**（M12 结项依据）⇒ ICL 可写这一条已被上游覆盖；`qcom_battmgr.c` 的 charger client 仍无（M12 原缺口），但**本板上机已验「上游件 + Venkat v2 就能写 ICL」**（`archive/20261219-reports-old/m12-upstream-test-20261125.md`） | **已被覆盖，不作新缺口** |
| ⑤ | GPU / opp 表 | **否证**：`a8xx_catalog.c` L1 **200 / 72578 B**，`a830` = **15**、chip id `0x44050001` 在列，`ADRENO_8XX_GEN1` 表项含内联 `speedbins({0,0},{252,0},{242,1},{232,2},{221,3},{190,4})`；`sm8750.dtsi:2186–2187` `gpu@3d00000 { compatible = "qcom,adreno-44050001" }` + `2216 gpu_opp_table`（160→…MHz 全表）+ `2367 gmu@3d6c000 { compatible = "qcom,adreno-gmu-830.1" }` ⇒ **GPU + opp 上游齐备**（msm-next 69036 B 另多 kaanapali 表项，L1 尚无，与本板无关） | **不缺** |
| — | WCN7861（M3-6，已裁决关闭） | binding `qcom,qca6390-pmu.yaml` **6124 B** `wcn7861`=0；`pwrseq-qcom-wcn.c` **16375 B** =0；`sm8750.dtsi` `bluetooth`=0 | **缺口为真但已裁决关闭**；⚠ 见 §4-G |

### §4-G 对「M3-6 无消费者」的口径更正（重要，父代理合并时用）

advance 报告 §5.1 写「elden v10 的 2/2 **不含任何 wlan/bt/pwrseq 节点** ⇒ **无消费者**」。这句话对**上游提交件**成立，
但**对本地日常线树不成立**：`build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:1367`
有 `compatible = "qcom,wcn7861-pmu";`（本地 DTS 已经在用这个上游不存在的 compatible）。

⇒ 建议把关闭理由改述为：**「上游既无 binding 也无 SoC 级节点，而本地的唯一消费者是我们自己的 vendor 血统 DTS 节点；
pwrseq 侧属驱动改动不能进 `arm64: dts: qcom:` 系列」**。关闭裁决本身不受影响（重开条件 3 条仍适用），
但**「无消费者」这四个字会被下一轮的人当成反证**，必须改。

---

## §5 下一批可投件的排序建议（≤5，含门禁工作量与风险）

> 排序依据 = 「价值 / 门禁成本 / 风险」；全部**需用户或父代理放行**——本 lane 零投递。

| 序 | 件 | 触发时间点 | 预计门禁工作量 | 风险 |
|---|---|---|---|---|
| **1** | **`M2-A2 v3`（battmgr，rebase 重做 1 枚）** | **2026-12-09**（维护者满 46 天不发言 / ping 满 10 天） | **≈30 min**：投 mainline 五 hunk `git apply --check` **rc=0 已验**；改 2 处 next 上下文（`QCOM_BATTMGR_TAOYAO`、taoyao 表项）；checkpatch + `qcom_battmgr.o` 编译 | 中：① 措辞（ping 写「one-liner」而实件 **+27 −2**）；② 「preferred shape」是第二次问；③ `suspend-drain-rate.sh:85` 在 A2 落地后要同步改 |
| **2** | **`aw88461`（新缺口，binding + driver 2 枚）** | 无外部依赖，**可立即起草** | **≈4–8 h**：去 vendor 化（547 行）+ Q3 违例扫描 + checkpatch + `dt_binding_check` + `W=1` arm64 编译 + 上机出声一次 | **最高**：vendor 血统代码、固件 tuning image、上游可能要求复用 `aw88399` 抽象；但**是唯一「上游完全没有、本板在用」的新增能力** |
| **3** | **`M2-P3 v3`（DPU gamma LUT，1 枚重发）** | 同 #1（合并处置） | **≈15 min**：两树 `dpu_crtc.c` 逐字节同（54528 B）⇒ apply 已 rc=0；checkpatch | 低-中：sashiko 两条未修项（`Fixes:` 靶、错误路径 kzalloc）必须在 cover 声明 |
| **4** | **`camss v2` ping（不重投 v3）** | **2026-12-09**（在审满 40 天） | **≈20 min**（纯文本 + lore 线程引用）；若维护者要 v3 再 **≈30 min**（apply 已 rc=0） | 中：与上游 Qualcomm camss v6/v7 线正面重叠 ⇒ **宁可 ping 不重投** |
| **5** | **`elden-dts v11`（仅当 ping 触发时）** | **2026-12-10**（v10 满 14 天且 1/2 未进 `qcom for-next`） | **≈1.5 h**：复制 v10 三件改名 + 插 scope 节 + 2/2 changelog 两行 + 改 `SEND.sh` 三段断言 + 四道门（`apply ×2` / checkpatch / `dtbs_check` / DTB md5 应仍 `50f7cede1d01a45f9c1eb647b4577cc4`） | 中：v11 **零 DTS 改动**，唯一作用是答 sashiko 两条 `[Medium]` ⇒ 有被反问「为什么再发」的风险 |

**本轮建议「不要投」清单（都有内容级理由）**：`wl2868c-v12`（合入件已含 Rob `R-b`，唯一改动即此 tag ⇒ 判废）、
`camss-icc` / `camss-drop-contiguous`（依赖尚不存在的 `sm8750_resources`）、`m3-6`（已裁决关闭）、
`kaanapali-tnoc`（superseded）、`dsi-phy-muxes-v2`（被 v3 取代）、`sm8750-tnoc`（已自认 superseded）。

---

## §6 台账逐行 diff 建议（`TASKS/UPSTREAM.md` §7 / `archive/20261219-reports-old/upstream-status-20261125.md`；**只给建议，未改文件**）

> 形态 = 「锚点 → 追加/替换」。父代理逐条 `edit` 即可；行号按 2026-11-29 11:5x CST 的 `TASKS/UPSTREAM.md`（M1=24…M12=36，M3-DTS=28，M3-6=29，M4=30，M6=33，M8=34）。

**E-D1（漏项，最高优先）—— 新增一条在飞件：`m1-pas-dtbfw` 静默 32.6 天，台账完全无跟踪**

```
+ 追加到 M2 行尾部（与 A2/P3 同批处置）：
+ **★2026-11-29 审计补记（lane E）**：同批还有一件在飞但**从未被任何台账行/D10 在飞清单跟踪**——
+ `M1-U6 remoteproc: qcom_q6v5_pas: release DTB firmware`（`patches/upstream/m1-pas-dtbfw-20261027/`，
+ 2026-10-27T13:29:44Z 投，MID `20261027132944.242550-1-xiaqinghuan@mail.ustc.edu.cn`），**静默 32.6 天**；
+ 内容级未合入 = L1 `qcom_q6v5_pas.c` **52404 B** / L3 **52857 B**，`dtb_firmware` 命中 **30/30**
+ （`struct qcom_pas::dtb_firmware` 成员仍在，行 118）。⇒ 与 A2/P3 一并：12-09 仍静默则 ping 或判废。
```

**E-D2 —— M4-a 行补门禁复跑（今天的实测，替代「历史 GATES 值」）**

```
- 锚点：… 现查 `mainline dsi_7nm_phy_enable()` 仍无该写 ⇒ 未合入。   （M6 行）
+ 追加到 M4 行尾部：
+ **★2026-11-29 门禁复跑（lane E，7.4-rc3 树 + 7 文件 rc3↔rc4 逐字节对照）**：`aw86927-v4-prep` 6 枚按序
+ `git apply` **6/6 rc=0**（2 文件 +170 −26）；`checkpatch --strict` **0 ERROR**，2 个 W 均为
+ `Unknown commit id 'df53055c540f'`（该提交真实存在，`commit/?id` 200；本机 `[blob:none]` 浅克隆所致 = 假阳性）；
+ `dt_binding_check DT_SCHEMA_FILES=…/awinic,aw86927.yaml` **rc=0**。
```

**E-D3 —— M8 行补「真 SoC DTB 上 schema-clean」这条新证据**

```
+ 追加到 M8 行尾部：
+ **★2026-11-29 门禁复跑（lane E）**：v5 三枚按序 apply **3/3 rc=0**（4 文件 +9 −6）；checkpatch 0001–0003 **0E/0W/0C**
+ （仅 cover 1W = 75 列折行）；`dt_binding_check mdss-common.yaml` **rc=0**；★新增 **`dtbs` 层**：
+ `sm8750-mtp.dtb`(130567 B)/`sm8750-qrd.dtb`(126951 B) 构建成功，`dt-validate -s <改后 bindings>` **rc=0 / 0 诊断 ×2**，
+ DTB 内 `display-subsystem@ae00000` 的 `resets` 为 **2 条** ⇒ `minItems: 1` + 3 `items` 形状在真 SoC DTB 上成立。
```

**E-D4 —— M4-c 行补门禁复跑**

```
+ 追加到 M4 行尾部（camss 那条之后）：
+ **★2026-11-29 门禁复跑（lane E）**：`m4-camss-v2-20261031` 2 枚按序 apply **2/2 rc=0**（+85 −69）；
+ `checkpatch --strict` **0E/0W/0C**（cover/0001 70 行/0002 134 行）；**dt_binding_check = N/A（本系列 0 个 yaml/dts 改动）**。
```

**E-D5 —— 缺口台账新增两条（建议放 `TASKS/GAPS.md` 或 §7 尾部专节）**

```
+ G-E1（新，上游完全缺）：`awinic,aw88461` 智能功放 —— L1 `sound/soc/codecs/aw88461.c` **404**、
+ binding `awinic,aw88395.yaml`（2240 B）`aw88461` **0**；本板 `build/daily/…/aw88461.c` **15328 B/547 行**、
+ 本地 binding **+223 B**、消费者 `sm8750-lenovo-elden.dts:2114`。最小形状 = binding + driver 2 枚；
+ 维护者 = SOUND 通用入口 + linux-sound（MAINTAINERS **无** aw88395 家族条目）。
+ G-E2（旧，已备料）：`awinic,aw86937` —— 三树 `AW86937` **0/0/0**；本板双马达 2 处消费者；
+ 备料 = `aw86927-v4-prep-20261124`（门禁今天复跑绿）；维护者 Dmitry Torokhov。
```

**E-D6 —— M3-6 行口径更正（防下一轮误判「无消费者」是有证据的）**

```
- 锚点：… 且 elden v10 的 2/2 **不含任何 wlan/bt/pwrseq 节点** ⇒ **无消费者**。
+ 改为：… 且 elden v10 的 2/2 **不含任何 wlan/bt/pwrseq 节点** ⇒ **（对上游件）无消费者**；
+ ⚠ **本地日常线 DTS 有消费者**：`build/daily/…/sm8750-lenovo-elden.dts:1367` `compatible = "qcom,wcn7861-pmu"`
+ ⇒ 关闭理由应写「上游无 binding/无 SoC 节点 + pwrseq 属驱动改动不能进 dts 系列」，不要单写「无消费者」。
```

**E-D7 —— wl2868c 行加一句判废**

```
+ 追加：**★2026-11-29 判定：`wl2868c-v12-20261117` 建议判废** —— 合入件（`84e67d2ee13f`/`602f57223457`，
+ L2 `broonie for-7.5` + L3 next 均 **200**，L1 **404**）已含 Rob Herring `Reviewed-by`，
+ 而 v12 相对 v11 的唯一改动就是「1/2 补回该 R-b」⇒ 无新增内容可投。
```

**E-D8 —— 全仓口径更正（避免下轮把平等「否证」当缺口）**

```
+ 任何「SM8750 无 upstream 音频件 / 无 GPU 支持」的说法都应改为：
+ 音频 machine driver **已有**（`sound/soc/qcom/sc8280xp.c` 22366 B，`qcom,sm8750-sndcard` @752 + `sm8750_priv_data` @726）；
+ GPU **已有**（`a8xx_catalog.c` 72578 B，chip id `0x44050001`，speedbins 5 档；`sm8750.dtsi` 有 gpu/gmu/opp 全表）。
+ 真实缺口只剩「板级 `sound{}` dai-link + tplg/UCM 资产」与「`aw88461` 功放」。
```

---

## §7 未闭环 / 诚实边界（如实记账）

1. **零投递**：未发任何邮件、未推 patchwork、未改 `TASKS/`、`patches/`、`INDEX.md`；本 lane 只写本文件。
   （`git status` 里另有 `patches-userland/phoc-gesture-20261129/`、`archive/20261219-reports-old/phosh-gesture-visual-hostprep-20261129.md`、
   `scripts/phosh-gesture-metrics.sh` 三个未跟踪件 —— **不是我写的**，是并行 lane 的。）
2. **未读邮箱**（无 keyring 前提）。「有没有新回信」全部引用 `archive/20261219-reports-old/comms-track-20261129.md`（窗口 `06:0x–06:3x CST`），
   该文 **全篇无** `dwc3/aw86927/elden/mdss/battmgr/gamma/pstore/camss/iris/wl2868c/coresight/tnoc/fastrpc/dsi` 任一系列关键字
   ⇒ 判「本轮窗口内我方内核系列零新回信」。**其后新信不在覆盖内。**
3. **本地无 rc4 树**：门禁跑在 `7.4-rc3 (aebb72744764)`；用 **7 个目标文件 rc3↔rc4 逐字节相同**（§3 表）把结论迁移到 rc4。
   **没有**跑完整 `make dtbs`（只 `sm8750-mtp`/`sm8750-qrd` 两个），**没有**编译任何驱动（`W=1` 编译门本轮 **SKIP**，
   理由 = `build/elden-tree` 无 arm64 配置且三系列 GATES 里历史编译门值仍在，未复跑）。
4. **`Fixes:` sha 只核了 1 枚**（`df53055c540f` → 200）；其它 `Fixes:`（`cb55f39bf7b1`、`f78d206f3d73`、`5b7916625c01`）未本轮复核。
5. **未查 patchwork**（`state` 不作证据）；`series 1197609` 的日期/名字引 advance §6（本轮未重取 API）。
6. **子代理三枚（都为 `custom.ustc-pool/ustc-glm` scout，只读）**：
   ① 目录台账 scout（它自报 104 目录，我实测 **100**；它那份表按 23 组归类，与本报告 §2 的 28 行口径不同；§2 的目录/代次列来自它，我抽样复核了 patch 计数与 SENT/GATES 存在性）；
   ② 音频 scout —— 它的结论「上游无 SM8750 音频 machine driver」**被我否证**（它只查了 `sm8250.c`，漏了 `sc8280xp.c` 的
   `qcom,sm8750-sndcard` @752）⇒ 报告采用我的实测，**不采信该条**；
   ③ camss/iris/gpu scout —— 与我独立实测**逐条对齐**（camss.c 139860 B/0、iris 专用表在、a8xx_catalog 72578 B/a830 15 命中）。
   这条经历本身就是判据：**子代理的"否证类"结论必须由主控复跑**。
7. **lore 搜索 403**（音频 scout 实测 `/all/?q=…` 与 `&x=t` 都 403）⇒ 「邮件列表上是否还有人做 aw88461 / aw86937」**未核实**；
   能确定的只是**代码树里没有**（L1/L2/L3 三面）。
8. **未核实**：`gunyah-v17/v17raw.txt` 是被反爬拦的 HTML（子代理发现），未取证；phosh/phoc 用户态 MR 状态只引各自 README
   （未用 `glab`/gitlab API 现查）；`aw88461` 的 firmware tuning image 来源（`firmware-name` 指向哪个文件）未查。
9. **`M3-6` 关闭裁决不受本轮影响**（只更正理由措辞，见 §4-G）；`M1/M5/M7/M9` 四行按 recon 建议关为「结论件」，本轮未再核。

---

## §8 一键复核（父代理可整数复跑，约 2–3 min）

```sh
cd /home/xuqianhui/y700-elden
# 1) 基线：四行必须逐字出现 7.4.0-rc4
for r in torvalds/linux.git next/linux-next.git; do
  timeout -k 5 60 curl -sSL "https://git.kernel.org/pub/scm/linux/kernel/git/$r/plain/Makefile?h=master" \
  | grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) =' | tr '\n' ' '; echo " ← $r"; done
# 2) 进树判定（期望值在注释里）
K=https://git.kernel.org/pub/scm/linux/kernel/git
timeout -k 5 60 curl -sSL -o /tmp/a -w 'dts %{http_code}\n'  "$K/torvalds/linux.git/plain/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts"   # 404
timeout -k 5 60 curl -sSL -o /tmp/b -w 'qcom.yaml T %{http_code} %{size_download}\n' "$K/torvalds/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml"; grep -c elden /tmp/b   # 200 39790 / 0
timeout -k 5 60 curl -sSL -o /tmp/c -w 'aw86927 %{http_code} %{size_download}\n' "$K/torvalds/linux.git/plain/drivers/input/misc/aw86927.c"; grep -c AW86937 /tmp/c  # 200 24592 / 0
timeout -k 5 60 curl -sSL -o /dev/null -w 'aw88461 %{http_code}\n' "$K/torvalds/linux.git/plain/sound/soc/codecs/aw88461.c"                   # 404
timeout -k 5 60 curl -sSL -o /tmp/d -w 'sc8280xp %{http_code} %{size_download}\n' "$K/torvalds/linux.git/plain/sound/soc/qcom/sc8280xp.c"; grep -c sm8750 /tmp/d  # 200 22366 / 3
timeout -k 5 60 curl -sSL -o /dev/null -w 'pas %{http_code}\n' "$K/torvalds/linux.git/plain/drivers/remoteproc/qcom_q6v5_pas.c"
timeout -k 5 60 curl -sSL -o /dev/null -w 'wl-bind T %{http_code}\n' "$K/torvalds/linux.git/commit/?id=84e67d2ee13f"                       # 404（mainline）
timeout -k 5 60 curl -sSL -o /dev/null -w 'wl-bind B %{http_code}\n' "$K/broonie/regulator.git/commit/?id=84e67d2ee13f&h=for-7.5"         # 200
timeout -k 5 60 curl -sSL -o /dev/null -w 'be5e T %{http_code}\n' "$K/torvalds/linux.git/commit/?id=be5e7367bceb"                          # 404（L3/L2 均 200）
# 3) 门禁复跑（重建临时树；跑完 worktree remove）
git -C build/elden-tree worktree add --detach /tmp/gatew aebb72744764
for p in $(ls patches/upstream/aw86927-v4-prep-20261124/v4-000[1-6]*.patch); do git -C /tmp/gatew apply "$PWD/$p" || echo "FAIL $p"; done
TM=$(mktemp -d); cp patches/upstream/aw86927-v4-prep-20261124/*.patch $TM/
( cd $TM && perl /home/xuqianhui/y700-elden/build/elden-tree/scripts/checkpatch.pl --strict --no-tree *.patch | grep -E '^total:' )   # 2 个 W = Unknown commit id
timeout -k 10 600 make -C /tmp/gatew O=/tmp/dtbc dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/input/awinic,aw86927.yaml; echo "dt_binding_check rc=$?"  # 0
git -C /tmp/gatew checkout -- . && git -C /tmp/gatew clean -fdq
git -C build/elden-tree worktree remove /tmp/gatew --force
```

**收口状态**：`/tmp/gatew` 已 `worktree remove`（`git -C build/elden-tree worktree list` 无残留）；`/tmp/dtbc` 为 `O=` 输出目录（在 `/tmp`，不影响任何仓库）。
本 lane 对仓库的唯一写入 = 本文件。
