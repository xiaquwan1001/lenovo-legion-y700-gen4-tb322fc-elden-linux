# 上游化当前一页（2026-12-05，第二十二轮 lane d）

> 取代 `archive/20261219-reports-old/upstream-status-20261125.md`（留作沿革）。本页为**只读现查**：未回复、未外发、未 push、未推 patchwork state、未改 `TASKS/**`。
> 判据一律**内容级（树内 marker）**；patchwork `state` 不作证据（`PITFALLS #724`）。
> 「真进 mainline / torvalds」口径 = 该系列文件在 `torvalds/linux.git` 树内可 grep 到我方内容 marker；进维护者树单列。
> 数字全部现查，命令与原始输出落 `out/upstream-r22-20261205/`（01–04 四件）。
> **★2026-12-05T10:4xZ L0 复核更正（父代理独立复跑，见 §9）**：本页初稿§0/§1 的「进 linux-next 0」与 M3/M3-DTS/M10 三行代次**已过期**，按下述更正读 —— 进 next = **1 系列/3 枚（wl2868c）**；qcom `for-next` 已取我方 **3 件**（M3-DTS 1/2 `65f5541e`、2/2 `ca0eb21c`(v7 内容)、M10 `6b032524`）。

## 0. 一句话

**已进树 1 系列**（wl2868c → `broonie/regulator.git for-7.5`，两文件 HTTP 200 复核；**未进 torvalds/next**——7.5 窗口未开）；
**真进 torvalds 0**（六条 marker 全 0）；**进 linux-next = 1 系列 / 3 枚**（wl2868c，`git.kernel.org/.../next/linux-next.git/plain/drivers/regulator/wl2868c-regulator.c?h=master` grep = 31，父代理复跑）；**qcom `for-next` 已取 3 件**（M3-DTS 1/2 + 2/2、M10，见 §9）；**patches 计数 = 135 目录 / 198 枚 .patch**；
**在飞 8 系列**，静默最长 18 天（P3）、最短 0.5 天（G-E3/aw88461，末封多为我方）；12-09 四项到期动作照计划维持。

## 1. 数字现查（命令原文 + 读数）

```
$ ls -d patches/upstream/*/ | wc -l        → 135   （gate 独立重算比对基准；任务预估 135 ✓）
$ find patches/upstream -name '*.patch' | wc -l → 198 （任务预估 198 ✓；lane d 零新增目录，无差异原因）
```
- 树内 marker（`curl -sSL https://git.kernel.org/.../plain/<path> | grep -c <pat>`；next 加 `?h=master`）：battmgr/dpu_crtc/camss-csid/aw88461 在 torvalds 全 0，battmgr/dpu_crtc/camss-csid/q6v5_pas/aw86927/aw88461 在 next 全 0 ⇒ **真进 mainline 件数 = 0**。
  ⚠ 但「进 next = 0」**不成立**：这六条 marker 只覆盖在飞件，**没查已合入的 wl2868c**。父代理复跑：`curl -sSL .../next/linux-next.git/plain/drivers/regulator/wl2868c-regulator.c?h=master | grep -c wl2868c` = **31** ⇒ wl2868c 三枚在 linux-next master。口径更正：**进 next = 1 系列 / 3 枚**。
- wl2868c 在 `broonie/regulator.git for-7.5`：binding yaml + `wl2868c-regulator.c` 均 HTTP 200 ⇒ **仍只在维护者树，未进 torvalds/next**。
- 在飞静默（lore `t.mbox.gz` 末封 Date + patchwork comments）：见 §2 各行；本轮 lore 8 线程全部 200 取到。

## 2. M 系列逐行

| 行 | 状态 | 最新代次 | 上次动作 | 现在等谁 | 我方欠什么 | 复启条件 | 指针 |
|---|---|---|---|---|---|---|---|
| **M1** | 在飞 | U6 v1（`14918444`，2026-10-27）；撞车件 Gopikrishna 同 hunk 已裁撤回我方 v1（12-04 撤回信已发） | 12-04T06:30Z 我方自 ping；next `qcom_q6v5_pas.c` grep `release_firmware(dtb_firmware)` = 0 | Bjorn/Mathieu/Gopikrishna | 无（已撤回原系列；跟踪别撞车） | 对方件进树，或维护者要求我方重做 | `reports/upstream-recheck-20261205.md` §3 |
| **M2** | 静默 | A2 battmgr v3（`15033864`，2026-11-29） | lore 末封 11-29T17:19+0800（静默 6 天）；comments 0；torvalds/next marker 0 | 维护者（10-23 起 ~43 天） | 第二封 ping（12-09 按期发，**被政策挡**） | 回信或 marker 翻 1 | `reports/upstream-recheck-20261205.md` §1.1 |
| **M3** | 在飞 | dwc3 双 connector **v17**（3+cover，2026-11-30T01:26Z 实投，4×250；v16 已 superseded） | lore 末封 11-30T01:26Z（静默 5 天）；v16→v17 只换基线 v7.4-rc5、三枚 patch-id 与 v16 同 | Greg KH / Thinh / sashiko | 只等回信；被要求板 DTS 先行时口径 = **板 DTS 已在 qcom for-next**（见 M3-DTS 行） | 回信 | `archive/20261219-reports-old/upstream-status-20261125.md` §2 |
| **M3-DTS** | **部分合入** | 1/2 **Applied `65f5541e`**；2/2 **Applied `ca0eb21c`（v7 内容）**；v10 2/2 patchwork `15024580` 仍 new ⇒ 待发 `v10-delta`（cover+1 枚，门禁绿、未投） | 2026-12-05T05:36Z Bjorn 回信 Applied（INBOX UID 10844/10845） | Bjorn（已取件） | v10 2/2 相对 applied 件是**增量**（4 行 supply + VSYS 注释）⇒ 二选一：发 delta 系列，或判 v10 额外内容另有承载（**不得盲目重投 v10**，台账 D12） | 用户放行 delta + 发信政策解除 | `reports/dts-delta-prep-20261205.md`、`patches/upstream/elden-dts-v10-delta-20261205/` |
| **M3-6** | ❌ 关闭（2026-11-29 用户裁） | — | 决策材料齐（上游无 binding/无 SoC bt 节点、pwrseq 属驱动改动） | — | 无 | 重开 3 条件（上游出现 bt/wifi 节点等） | `TASKS/UPSTREAM.md` M3-6 行 |
| **M3-4 / M4-1** | 已归档 | panel/vcm/传感器 bindings 已进 | — | — | — | — | `TASKS/UPSTREAM.md` M4 行 |
| **M4** | 混合 | aw86927(G-E2) v4 静默；camss v2 在审；csiphy 降级 delta 素材 | camss：12-03 我方回 Loic 后 0 动（linuxtv 168139 comments=2）；next `camss-csid.c` marker 0 | Loic Poulain / Bryan；aw86927 等 Dmitry Torokhov | 12-09 对 Loic ping（被政策挡）；csiphy delta 等 v7 进树 | 人类回信 / 上游 v7 进树 | `reports/upstream-recheck-20261205.md` §1.4 |
| **M5** | 🟡 立项完 | — | dm-default-key 是树内死代码，剥离零风险；上游 `dm-inlinecrypt` 为替代 | 用户裁决 | 无（封存即可） | 用户要做 out-of-tree patchset 时 | `TASKS/sessions/2026-11-06-TASKS行654-M5.md` |
| **M6** | 在飞 | DSI-PHY v3（3 R-b，2026-11-27 Dmitry 给） | 不发 v4（零代码改动 + trailer 在维护者手里）；torvalds `dsi_7nm_phy_enable()` 仍无该写 | Dmitry / msm-next 取件 | 无（Cc: stable 已判适用且已表态） | `PLL_SYSTEM_MUXES` 计数 2→3 即进树 | `TASKS/UPSTREAM.md` M6 行 2026-11-29 定稿 |
| **M7** | ✅ 结项（结论：不需我方补丁） | — | 根因 = 上游 rpmhpd retention 默认跳过，7.3 已含 | — | 无 | — | `TASKS/sessions/2026-11-06-TASKS行656-M7.md` |
| **M8** | 在飞 | mdss v6（2026-12-02T09:09Z 实投，4 封 250） | v6 出件未先发→同日补发完成；lore cover `20261202090933.3989092` 末封 12-02T09:22Z（静默 3 天） | Dmitry（现址）/ Konrad / Bjorn | 无；1/3 补 Rob Acked-by 重投**被政策挡** | 回信或 msm-next 取件 | `out/mail-20261202/SENT.md` §11 |
| **M9** | ❌ 已撤回（Marc 否定） | — | 撤回信 2026-10-26 已发 | — | 无 | 改 loader 方案需用户立项 | `TASKS/UPSTREAM.md` M9-收口 |
| **M10** | ✅ **已合入（结项）** | v3 ⇒ **Applied `6b032524`**（Bjorn，linux-arm-msm for-next；父代理复跑 qcom for-next `sm8750.dtsi` grep `non-secure-domain` = 2 = CDSP+ADSP） | 2026-12-05T05:36Z 回信 Applied | —（无需再 ping） | 无 | — | `TASKS/UPSTREAM.md` §7 头 12-05 D11 轮 |
| **M11** | 静默 | pstore initrd v1（2026-11-16）+ 11-25 ping | 三树 `fs/pstore/ram.c` md5 同、marker 0；`handled-elsewhere` = 错树分诊（events API 取证） | Kees Cook（linux-pstore 列表不存在，非落点问题） | 无（v1 满 4 周 ≈12-14 再评估，不重投） | 回信或 12-14 评估点 | `archive/20261219-reports-old/m11-pstore-state-probe-20261201.md` |
| **M12** | ⛔ 结项（被上游覆盖） | — | 上游件 + Venkat v2 本机实测通过；Tested-by 已回 | — | 无 | — | `archive/20261219-reports-old/m12-upstream-test-20261125.md` |

## 3. G-E 系列逐行

| 行 | 状态 | 最新代次 | 上次动作 | 现在等谁 | 我方欠什么 | 复启条件 | 指针 |
|---|---|---|---|---|---|---|---|
| **G-E1** aw88461 功放 | 在飞 | v3（2026-12-01T14:03，`15040458/59` new） | lore 末封 11-30T15:52Z 侧（v3 后 0 评论）；torvalds/next `aw88461.c` marker 0 | sashiko / Mark Brown / 音频维护者 | 无；**后续版本被政策挡** | 评论或进 broonie 树 | `archive/20261219-reports-old/aw88461-sashiko-review-20261201.md` |
| **G-E2** aw86937 触觉 | 静默 | v4（7 封，2026-11-24） | next `aw86927.c` grep AW86937 = 0；v4 后 0 人类回帖 | Dmitry Torokhov | ping（12-01 后可议，被政策挡） | 回信；或 Lee Jones 同驱动竞争件定型再裁 | `archive/20261219-reports-old/upstream-routing-audit-20261203.md` |
| **G-E3** NT36536 触屏（=N1） | 在飞 | v5（7 封，2026-12-02T09:10Z 投） | lore 末封 12-02T23:18+0800（sashiko 评到我方 v4→v5 已消化）；**热插拔真机自证 probe 起不来 = 已知硬事实** | Dmitry Torokhov / Hans de Goede / sashiko | v5 后机器人新评级未扫（被政策挡前先本地扫）；T86 真机缺口 | 回信 / 新 sashiko 条目本地核真伪 | `archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md`、`TASKS/next/T86.md` |

## 4. 12-09 四项现态（复检 2026-12-05T0x:xx，零新人类信号）

| 项 | patch id / 末评论 | 树内 marker | 判定 |
|---|---|---|---|
| A2 battmgr | 15033864，comments 0 | torvalds/next 均 0 | 未合入，静默 6 天 ⇒ 照发第二封 ping（**被政策挡，申请单可备、不发**） |
| P3 dpu gamma | 14991581，末条 = 我方 11-29 ping | 两树 54528 B，marker 0 | 静默 18 天 ⇒ 同上 |
| M1-U6 q6v5_pas dtbfw | 14918444，末条 = 我方 12-04 自 ping | next marker 0 | 12-09 正式维护者 ping 按期（**被政策挡**） |
| camss | linuxtv 168136/168139 new，末条 = 我方 12-03 回 Loic | next marker 0 | 球在 Loic ⇒ 12-09 无回信再 ping（**被政策挡**） |

## 5. 发信频率政策面（2026-12-02 起 Linux 上游暂不发）

- 逐项标定：M2 ping **被挡**；P3 ping **被挡**；M1-U6 正式 ping **被挡**；camss ping **被挡**；M8 重投 **被挡**；G-E1/G-E2/G-E3 后续版本 **被挡**；M3-DTS **v10-delta**（内核列表）**被挡**；M10/M11 ping **被挡**；M6 不需发（本就零动作）**不受限**；M9/M12/M3-6 已结项**不受限**。
- 12-09 到期动作处置：**四项申请单（`send-approval.sh --request`）均可备好、审批不发**；到期不改判据、不取消。
- 解除条件 = 本地测试方案落地 + 至少 1 个系列跑通「编译 + 上机 + 判据」全链，用户逐系列点头。

## 6. 缺口 N1–N6 现状与「下一件」排序

N1 = G-E3（已投到 v5，见 §3）；N2 = nt36536 panel 已投 v3（2026-12-02，5 封 250，lore 在档）；N6 = `scripts/gate-upstream-dtbs.sh` 门已交付且反样本 rc=1；N3（iris 板 DTS）/ N4（tplg→linux-firmware，需用户裁许可证）/ N5（gmu 地址取证）待办。

**下一件最该做（≤5 条，按收益/依赖排序）**：
1. **G-E3/T86 真机 probe 缺口收口**——v5 已发但本机原样起不来是给维护者的硬事实，先把「系列 vs 本地漂移」第三处（分区载荷 size+1）修掉并自证，政策解除后第一批就能带着证据回信。
2. **N5 gmu 地址单变量取证**——零外发、纯本机上机对照，直接消掉台账不确定项，且是政策解除后 N3 板 DTS 的前置。
3. **N3 iris 板级 DTS 备料**——随下一版板 DTS（elden v11）成系列，政策解除即投，不单独 ping。
4. **N2 panel v3 后的 sashiko 扫描**（本地 bot-review-check，只读）——v3 是纯排序改动，若机器人再出 Low 可先备 v4 不发。
5. **N4 tplg 许可证裁决材料**——只备「资产清单 + WHENCE 草案」呈用户，不投。

## 7. gate 输出（末节，lane d）

```
== lane d ==
  ok:   D1 报告契约（M 系列/G-E/N/12-09/政策/命令/只读）
  ok:   D2 目录数 135 在报告中出现
  ok:   D2 补丁数 198 在报告中出现
  ok:   D3 命令输出件 4（≥3）
  ok:   D4 M 系列覆盖 12/12
  ok:   D5 写了 mainline 入树口径
  ok:   X 阴性对照（d）：桩报告判红
== gate rc=0 ==
== gate rc=0 ==
```

## 8. 只读声明

本轮未回复、未发送、未 push、未推 patchwork state、未改 `TASKS/**` / `INDEX.md` / `AGENTS.md`；全部读数为 GET 型 curl/API + 本地 grep/count；未碰设备与 `out/limbus-*` / `out/droidloom-*` / `out/atl-*`。

## 9. L0 复核更正（父代理，2026-12-05T10:4xZ，独立复跑）

初稿（lane d）只读了 `archive/20261219-reports-old/upstream-status-20261125.md` 与 `upstream-recheck-20261205.md`，**漏了 `TASKS/UPSTREAM.md` §7 头 2026-12-05 D11 投递轮**（M3-DTS/M10 已 Applied）与已合入件（wl2868c 在 next）。逐条更正与本人的复核命令：

| # | 初稿说法 | 事实 | 复核命令（父代理现跑） |
|---|---|---|---|
| 1 | 「进 linux-next 0」 | **错误**：wl2868c 三枚在 linux-next master | `curl -sSL .../next/linux-next.git/plain/drivers/regulator/wl2868c-regulator.c?h=master \| grep -c wl2868c` → **31** |
| 2 | M3 = dwc3 **v16** | 应为 **v17**（2026-11-30T01:26Z 投，4×250，patch-id 与 v16 同） | `patches/upstream/dwc3-v17-20261130/SENT.md` 有 `Result: 250` |
| 3 | M3-DTS = 「v8 备料齐，待放行」 | **已部分合入**：1/2 `65f5541e`、2/2 `ca0eb21c`（**v7 内容**）；v10 2/2 仍 new ⇒ 待发 delta | `curl -sSL .../qcom/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml?h=for-next \| grep -ci elden` → **1**；`.../sm8750-lenovo-elden.dts?h=for-next` → HTTP **200 / 2749 B** 且 `grep -c vin12-supply` = **0**（= v7 内容，与台账 D12 一致） |
| 4 | M10 = 「静默，只欠 ping」 | **已合入**：Applied `6b032524` | `curl -sSL .../qcom/linux.git/plain/arch/arm64/boot/dts/qcom/sm8750.dtsi?h=for-next \| grep -c non-secure-domain` → **2**（CDSP+ADSP；`next` 快照仍 1 = 未拉取，属正常延迟） |
| 5 | 政策面写「M3-DTS v8 被挡」 | 应为 **v10-delta** 被挡 | `patches/upstream/elden-dts-v10-delta-20261205/`（门禁绿、未投） |

**三条口径教训（写进下一轮开工常识）**：
1. 「进 next」的 marker 必须**包含已合入件**，只 grep 在飞件会得出「0」这种反向结论。
2. 上游状态一律先读 `TASKS/UPSTREAM.md` §7 **头部最新增量块**（当日 D11 轮），再读上一版 status 页；旧页只是基线。
3. `qcom/linux.git for-next` 是「维护者树取件」的一等证据面，与 torvalds/next 分列，不能只有这两层。
