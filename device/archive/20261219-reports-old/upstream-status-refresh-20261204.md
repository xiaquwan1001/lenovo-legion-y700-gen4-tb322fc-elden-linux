# §7 M 系列 + pending-approvals 当期事实刷新（2026-12-04，lane G·只读）

> **时点**：2026-12-03T22:30Z ≈ 本地 2026-12-04 06:30 CST。
> **性质**：只读现查，**未发任何信/未 push/未写 API/未碰设备/未改 `patches/` 与 `TASKS/` 状态行**。
> **输入**：`TASKS/UPSTREAM.md` §7 的 M 系列表；`archive/20261219-reports-old/pending-approvals-20261203.md`（12-03T22:35Z）。
> **口径**：patchwork 为「有没有人回」的主证据（本项目 `PITFALLS #814` 已记：patchwork comments ≠ 全部回复，
> 只是可机检的那一层）；lore 本轮 **403（Anubis，走代理亦然）**，故「lore 上有没有新人类回帖」**不可核**，下文逐处标注。

---

## Summary

三件值得马上知道的事：① **`[PATCH] drm/panel: skip enable after a failed prepare`（core 侧 v4 件）已于 2026-12-03T15:09:51Z 实发并已收 sashiko 3 条评审（2×[Medium] + 1×[Low]）**，而本地目录 `patches/upstream/drm-panel-failed-state-20261203/README.md` 仍写「未投递 / `SEND.sh` exit 99」——台账落后于事实。② **nt36536 v5 的 DT 两份 binding 已被 Krzysztof Kozlowski 明确「I drop your patches from DT Patchwork」并从 DT 队列摘掉（devicetree 副本 15045544/15045546 = `superseded`）**，我方 15:18Z 已回信认收并撤回，这条线只差「正式收尾口径」。③ **12-09 / 12-10 的触发条件今天（12-04）一条都没到期**（最近的一条还有 5 天）；在飞 13 个系列中本轮**零新增人类回帖**（截至 22:30Z，patchwork 面），唯一状态变化是 droidloom `#83` 被维护者 `doctorlogix` 以 completed 关闭（12-03T21:17:49Z）。

---

## 1. 在飞系列逐件现查（patchwork 状态 + 人类回复 + blob 漂移）

> 「静默」= 自该系列最后一次投递起算至 2026-12-03T22:30Z。「人类回帖」栏**只统计 patchwork comment 的作者非 bot**；
> 每行的取数路径 = `GET https://patchwork.kernel.org/api/1.2/patches/<id>/`（`state`/`commit_ref`/`date`）
> 与 `GET https://patchwork.kernel.org/api/patches/<id>/comments/`（逐条 `submitter.email` / `date`）。

| 系列 | pw id / project | state | commit_ref | 最后人类回帖（patchwork 面） | 静默 | blob 漂移 |
|---|---|---|---|---|---|---|
| **dwc3 v17 0/3** | 15035417/15035418/15035416 · linux-usb | `new` ×3 | None | **无**（comments 0/0/0） | 3.9 d | **0 漂**（6 文件全 `same`，含 `snps,dwc3-common.yaml` `6c0b8b653824`） |
| **elden DTS v10 1/2·2/2** | 15024581/15024580 · linux-arm-msm | `new` ×2 | None | 无（0/0）；总数上仅 Krzysztof 对 1/2 的 A-b（11-25，v10 已带） | 7.7 d | **unverified:no-record**（该目录只剩 README，无 `.patch`/无 `BASELINE.tsv`）⇒ 另做内容级判定：`qcom.yaml` 里 `elden` 命中 **0** |
| **M6 DSI-PHY v3** | 15024588 · dri-devel | `new` | None | **Dmitry Baryshkov 2026-11-27T20:26:47Z**（`Reviewed-by`） | 7.7 d | 0 漂（`dsi_phy_7nm.c` `ce86dbf618` = `same`） |
| **M8 mdss v6 0/3** | 15045565/15045566/15045567 · dri-devel | `new` ×3 | None | 无人类（3 条均 sashiko-bot） | 1.6 d | **drift ×2**：`msm_mdss.c` `9087c4b290dba`→`259d362475c8`；`sm8750.dtsi` `dd738d13df`→`cf947acc5760` |
| **aw88461 v3 0/2** | 15040458/15040459 · alsa-devel | `new` ×2 | None | 无（0/0） | 2.7 d | 0 漂（binding/Kconfig/Makefile `same`，`aw88461.c` `new-file`） |
| **nt36536 v5 0/7** | 15045551–15045557 · linux-input | `new` ×7 | None | **Krzysztof Kozlowski 2026-12-02T11:15:26Z**「Five versions sent within one day. Slow down, **I drop your patches from DT Patchwork**」；我方 15:18:41Z 已回（认收、撤回 4/7+6/7、承诺不再快速 respin） | 1.6 d | **drift ×2** + 系列内自建文件 `gone/new-file` 伪差（脚本 note 已自陈：跨枚 `index` 行按 BASELINE 取，见 §2） |
| **panel nt36536 v3 1/4–3/4** | 15045561/15045562/15045563 · dri-devel | `new` ×3 | None | **Neil Armstrong 2/4 `Reviewed-by` 2026-12-03T10:18:48Z、3/4 `Reviewed-by` 2026-12-03T10:19:01Z**；1/4 无 comment | 1.6 d | 0 漂（`panel-novatek-nt36536.c` `8bd1256501680` = `same`） |
| ~~panel v3 4/4~~ | 15045564 | `new`（状态未清） | None | Neil 否决 12-03T10:20:34Z；我方 14:37:43Z 撤回 | — | — |
| **drm_panel core v4（新发件）** | **15051099** · dri-devel | `new` | None | **sashiko-bot 2026-12-03T15:33:29Z：3 条（[Medium] `drm_panel_disable()` 在失败态跳过 disable、[Medium] `prepare_failed` 无锁 TOCTOU、[Low] commit 说明/doc 不全）** | 0.3 d | **drift（伪）**：基线是 `drm-misc-next` `26d9378`，脚本用 `torvalds@master` `c00529bf` 比 ⇒ 必然差，非真漂移 |
| **M10 fastrpc v3** | 14971025 · linux-arm-msm | `new` | None | 无（只有我方两封 ping：11-24T15:15Z、11-25T02:23Z） | 22.8 d | 0 漂（`sm8750.dtsi` `cf947acc57` = current） |
| **M2 A2 battmgr v3** | 15033864 · linux-arm-msm | `handled-elsewhere` | None | 无（0 comments；ping 已 11-29 发） | 4.5 d（线程内维护者最后发言仍 10-23） | 0 漂（`qcom_battmgr.c` `58e238e6fb2a1` = `same`） |
| **M2 P3 gamma LUT v2** | 14991578 · dri-devel | `new` | None | 无（只有我方 ping 11-29T00:39Z） | 16.7 d | **drift**：`dpu_crtc.c` `42d0a529b4`→`77a2d1f6700d` |
| **M1-U6 q6v5_pas DTB fw** | 14918444 · linux-remoteproc | `new` | None | 无（0 comments，从未 ping） | 37.4 d | **drift**：`qcom_q6v5_pas.c` `a005546c2`→`e7dfad27e526` |
| **M11 pstore 1/2·2/2** | 14986696/14986697 · linux-arm-msm | `handled-elsewhere` | None | 无（0/0；ping 11-25 已发） | 17.8 d | **drift ×2**：`include/linux/initrd.h`、`init/initramfs.c`（`fs/pstore/ram.c` `same`） |
| **M4-c camss v2 1/2·2/2** | 14928873/14928872 · linux-media | `new` ×2 | None | Loic Poulain **2026-11-02T09:22:10Z**（4 条意见）；我方 2026-12-03T14:37:49Z 已逐条回 | 33.8 d（1/2 零 comment） | 未跑（不在本轮指定清单；`upstream-ready-check-20261203` R1 记「对 mainline 零漂移」） |
| **M3 单枚 widgets（已撤）** | 15044178 · linux-arm-msm | `new` | None | Srini NAK 12-02T08:50:54Z / Mark Brown 流程异议 10:28:13Z / 我方 15:18:39Z / Mark Brown **措辞硬要求 17:52:28Z**（沿用 `audio-graph.yaml` 的 description） | — | **drift**：`qcom,sm8250.yaml` `1536fcd96`→`e2e3fc99e6d9` |
| **M3-6 /TNOC periphid、coresight ctcu+tpda v2、iris 1/3–3/3** | 15029445 / 15029974 / 15030667 … | `new` | None | TNOC 0；coresight 0；iris 1/3 = **Bryan O'Donoghue 2026-11-27T16:04:09Z** | 7.0 / 7.0 / 6.3 d | 未跑 |
| **G-E2 aw86927 v4** | 15015279 · linux-input | `new` ×6 | None | 无（v3 上仅 sashiko 11-24T02:03:11Z） | 9.7 d | 未跑 |

**内容级「是否已合入」复核**（直接读 mainline `torvalds/linux@master` 与 `qcom/linux@for-next`，`curl` 后 `grep`，非二手）：

| 件 | 判据命令 | 结果 |
|---|---|---|
| elden DTS 1/2 是否被取件 | `curl raw.githubusercontent…/bindings/arm/qcom.yaml` + `grep -c elden` | **0**；`git.kernel.org …/next/linux-next.git plain` 同文件 **0**；`qcom/linux.git ?h=for-next` **0**。`qcom.yaml` 无 `elden` ⇒ 一条未取 |
| M6 | `grep -c PLL_SYSTEM_MUXES dsi_phy_7nm.c` | 仍 **2** 处（417/439），第 3 处未出现 ⇒ 未合入 |
| M8 | `grep reset_control_get_optional_exclusive msm_mdss.c`；`grep mdss@ae01000 sm8750.dtsi` | 单条 reset_control_get（328 行）；dtsi 无 `mdss@ae01000` ⇒ 未合入 |
| M10 | `grep -n non-secure-domain sm8750.dtsi` | 仅 **CDSP** 的 `fastrpc {}`（行 6411，父节点 `remoteproc_cdsp@32300000`）；ADSP 侧仍无 ⇒ 未合入 |
| A2 | `grep -n power_now qcom_battmgr.c` | 仍 `val->intval = battmgr->status.power_now`（566 行）⇒ 未合入 |
| P3 | `sed -n 818,845p dpu_crtc.c` | `_dpu_crtc_get_gc_lut()` 仍无 `gamma_lut->length` 校验 ⇒ 未合入（文件 54528 B 与 11-29 记录一致大小、内容已变） |
| M1-U6 | `sed -n 270,300p qcom_q6v5_pas.c` | 成功路径 `return 0;` 前**无** `release_firmware(pas->dtb_firmware)`（仅错误路径 284 行有）⇒ 未合入 |
| M11 | `grep -n "initrd\|overlap" fs/pstore/ram.c` | 0 命中 ⇒ 未合入 |

---

## 2. blob 漂移读数（`scripts/upstream-blob-drift.sh --check`，本轮实跑）

命令（13 个系列、`--max-seconds 700`，全部只读 GET）：

```
scripts/upstream-blob-drift.sh --check \
  --series patches/upstream/{dwc3-v17-20261130,elden-dts-v10-20261126,m8-mdss-v6-20261202,
  m6-dsi-phy-v3-20261126,nt36536-ts-20261201-v5-20261202,aw88461-20261201-v3,
  pstore-ram-initrd-overlap-20261116,m1-pas-dtbfw-20261027,
  dpu-gamma-lut-v2-20261113-sent-20261117,sm8750-adsp-nonsecure-20261107,
  novatek-nt36536-panel-v3-20261202,sm8250-widgets-20261202,
  drm-panel-failed-state-20261203,battmgr-sdp-20261129-v17}
```

**结果：`VERDICT: DRIFT（rc=1）`；系列 13 / 行 36 = same+new 24 | drift/gone 11 | unverified 1。**

11 条漂移逐条定性（**哪些是真漂、哪些是脚本口径产物**）：

| 条 | 真漂？ | 说明 |
|---|---|---|
| `m8-mdss-v6:msm_mdss.c`、`:sm8750.dtsi` | **真漂** | 上游改过；v6 的 2/3、3/3 上下文需 rebase 才能保住「原样重投」 |
| `nt36536-ts v5:MAINTAINERS` | **真漂** | 单枚 MAINTAINERS 条目漂移；不影响 diff 本体 |
| `nt36536-ts v5:novatek-nvt-ts-core.c` `gone` + `-i2c.c/-spi.c/-nvt-ts.h` `new-file` | **脚本口径产物** | 这几枚是系列内自建文件，脚本用「另一枚的 `index` 行」当 pre-image（stderr 里 5 条 `[note]` 已自陈）⇒ **不是漂移证据** |
| `pstore:include/linux/initrd.h`、`init/initramfs.c` | **真漂** | 与 12-03 R1 报告一致（`initrd.h`/`initramfs.c` old blob 已漂）⇒ 12-14 若出 v2 必须 rebase |
| `m1-pas-dtbfw:qcom_q6v5_pas.c` | **真漂** | 37 天未动，[next] 该文件已被他人改 |
| `dpu-gamma-lut-v2:dpu_crtc.c` | **真漂** | 故 12-09 若重发须 rebase |
| `sm8250-widgets:qcom,sm8250.yaml` | **真漂** | 但该件已按 Srini NAK 撤回，漂移只作重做时的基线信息 |
| `drm-panel-failed-state:drm_panel.c`、`drm_panel.h` | **伪漂（口径错配）** | 该系列 `BASELINE.tsv` 钉的是 `drm-misc-next`（`26d9378`/`d9059a9`），脚本默认树 `torvalds@master`（`c00529bf`/`58113ea7`）⇒ 差值 = 两树本来的差异，不是上游漂移。**要判它必须 `--tree local:…@drm-misc-next`** |
| `elden-dts-v10 = unverified:no-record` | **不可核** | 该目录只有 `README.md`（0 枚 patch、无 `BASELINE.tsv`）⇒ 脚本没有 recorded 可对；本轮改用内容级（`qcom.yaml elden=0`）替代判定 |

---

## 3. 「12-09 / 12-10 触发条件」逐条对今天（2026-12-04）

| # | 触发条件（出处） | 触发日 | 今天状态 | 前置事实是否仍成立 |
|---|---|---|---|---|
| 1 | A2 battmgr 第二封 ping（pending B3；§7 M2 行、advance-20261129 §C2） | **2026-12-09** | **未到期（还有 5 天）** | 成立：thread 面 0 新人类回帖；`power_now` 仍未删 |
| 2 | P3 gamma LUT 第二封 ping（pending B4） | **2026-12-09** | 未到期 | 成立：0 新回帖；`dpu_crtc.c` 仍无长度校验（且已漂） |
| 3 | M1-U6 q6v5_pas **首封** ping（`upstream-ready-check-20261203` R1 第 4 组） | **2026-12-09** | 未到期 | 成立：37.4 d 零回帖、0 comments |
| 4 | aw86927 ping（pending **B6 写 12-10**；`upstream-ready-check` 写 **12-09 第一次 ping 候选**） | 12-09 **或** 12-10 | 未到期 | 成立：v4 零回帖（9.7 d） |
| 5 | elden DTS v10 ping、**不发 v11**（pending B7；§7 M3-DTS 行） | **2026-12-10** | 未到期 | **成立**：三处树 `qcom.yaml` `elden` 计数均 **0**（mainline / linux-next / qcom for-next） |
| 6 | M11 pstore 再评一次（pending E 行 + B′2：「12-14 若出 v2 补 linux-fsdevel/VFS」） | **2026-12-14** | 未到期 | 成立：`ram.c` 无 overlap 代码；`initrd.h`/`initramfs.c` 已漂 ⇒ 出 v2 要 rebase |
| 7 | panel 1/4–3/4 催件窗口（pending F3：「只等不催」，Neil 取件窗口 ~12-17） | **~2026-12-17** | 未到期 | 已强化：**2/4、3/4 已有 Neil `Reviewed-by`** |
| 8 | M8（advance-20261129 §，12-09 口径） | 2026-12-09 | 未到期 | 注意：v6 已 12-02 重投，**旧 12-09 口径已过期**，且 2 处真漂 |

**结论：0 条已到期，7 条未到期（1 条口径已过期需并账）。** 另：**12-09 是最近的一个簇（4 件 5 枚，含 M1-U6 首 ping）**，距今 5 天。

---

## 4. 四桶表（每桶一行一句）

### A. 现在就可以发（政策允许 + 内容就绪）

- **0 件。** 发信总闸已于 12-03 解除（pending A2），但 §7 头 ④ 仍要求「备料 + 门禁全绿 ⇒ `send-approval.sh --request` ⇒ 拿到 `--approve`」；在飞件里没有任何一件同时满足「有新内容可投 + 门禁已跑绿 + 已拿指纹」，5 封 ping 全部未到触发日（见 §3）⇒ 本桶**空**，不是被政策卡住而是无候选。

### B. 等触发（日期到点才动）

- **A2 battmgr 第二封 ping / P3 gamma LUT 第二封 ping / M1-U6 首封 ping —— 12-09 起**（`ping-a2-battmgr.txt`、`ping-p3-gamma-lut.txt` 已备；M1-U6 只有 WITHHELD 件，需重写正文）。
- **aw86927 ping —— 12-09 或 12-10（两份文档口径不一致，需先并账）**，发前按 B′4 先查 Lee Jones 11-27 起的 `aw86927` 系列是否已覆盖我方改动。
- **elden DTS v10 ping —— 12-10 起**，前置「`qcom.yaml` 仍 0 个 `elden`」今天成立（三树均 0）；**不发 v11**。
- **M11 pstore —— 12-14 再评**；若出 v2 必先按 §2 的 `initrd.h`/`initramfs.c` 漂移 rebase，并补 `linux-fsdevel` + VFS 收件人。
- **panel 1/4–3/4 —— 只等不催，窗口 ~12-17**（现已带 2 个 R-b，催件反而多余）。

### C. 等对方（我方无欠账，只等取件/回信）

- **dwc3 v17（0 人类回帖、0 漂移，4 天）· elden v10（`qcom.yaml` 三树 0）· M6 DSI-PHY v3（Dmitry R-b 在手 6 天）· M8 mdss v6（1.6 天，sashiko 仅 1 条 [Low]）· aw88461 v3（2.7 天）· M10 fastrpc v3（22.8 天，ping 已发）· M4-c camss v2（我方 12-03 已逐条回 Loic）**。
- **nt36536 v5（Krzysztof 已表态「慢一点，我把你们从 DT 队列摘了」；我方已回信认收并撤回 4/7、6/7，DT 副本 15045544/15045546 = `superseded`）→ 等的是他一句话，不是我方再发一版**。
- **G-E2 aw86927 v4（9.7 天）· TNOC periphid / coresight ctcu+tpda v2 / iris（6–7 天，未 ping）** 一并挂「等对方」。

### D. 需用户裁决（不做动作会卡住下游）

- **drm_panel core v4 的 sashiko 3 条（`[Medium]` disable 早退、`[Medium]` 无锁 TOCTOU、`[Low]` 说明不全）**：选①出 v2 修两条 Medium（改动小、`drm_panel.c` 单文件）还是②只回帖说明「disable 早退是有意的」——**任一都要先批准**（这是 12-03 15:09Z 刚发的件，0.3 天）。
- **M1-U6 与 Gopikrishna Garmidi 11-27 的同一 hunk 撞车**：合流 or 撤回，仍需一句话（pending B5 已 WITHHELD，本轮到 12-09 前没有新证据）。
- **nt36536 v5 的 1/7–3/7、5/7、7/7 是否继续留在 `linux-input` 队列**（Krzysztof 只摘了 DT 面；driver 面 7 枚仍 `new`）——保留等 Dmitry/Hans 还是整系列降速撤出，需口径。
- **12-09 那一簇 4 件 5 枚 ping 的批准形态**：一次性预批（到点自动发）还是逐封 `--request`。
- **M3-DTS v12 是否进发信序列**：`patches/upstream/elden-dts-v12-20261201/` 有 1 枚**真 DTS 改动**（pcie0 删 `vdda-supply`）+ `GATES.md`，§7 表与 pending 清单**都没提 v12**（表里只写到 v11）——要不要在 12-10 的 ping 之外单独排它。

---

## 5. 与 12-03 文档的差异 / 矛盾（都已复核到原始证据）

1. **`patches/upstream/drm-panel-failed-state-20261203/README.md` 写「未投递」、`SEND.sh` 仍 `exit 99`**，而 **12-03T15:09:51Z 已实发**（MID `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>`；patchwork 15051099 `new`；批准指纹 `78f27208…a59d`，`out/mail-20261203/SENT.md` §6、日志 `sent-drm-panel-v4.log`）⇒ **README/SEND.sh 需回写**（本轮按禁令未改）。
2. **pending-approvals E 行把 panel 1/4–3/4 写成「只等不催」，未记 Neil 的两个 `Reviewed-by`**（12-03T10:18:48Z / 10:19:01Z）——`d10-monitor-20261203-f.md` 里记了（「nt36536 v3 三条人类评审（2 Rb + 1 否决）」），两份文档不同步。
3. **aw86927 ping 触发日两份文档不一致**：`pending-approvals` B6 = 12-10，`upstream-ready-check-20261203` = 12-09 第一次 ping 候选。
4. **§7 M3-DTS 行只写到 v11**，实际 `elden-dts-v12-20261201/`（含 1 枚真 DTS 改动）已备料未投。
5. **§7「kaanapali TNOC periphid = 不发系列」与 patchwork 事实不符**：`[1/2]`/`[2/2]` 已于 2026-11-27T11:31Z 实投（15029446/15029445，均 `new`）。口径可能是「不发厂商函」或「不发第二版」，但行文读起来是「没发」。
6. **`M11 pstore` 的 `state` 是 `handled-elsewhere`（两份副本都是）**，而 `upstream-ready-check` 按「等回信」处理——与 §7 头「`state` 字段不可靠」一致，仅作记录。

## 6. 缺失证据 / BLOCKED（不当绿）

| 项 | 原因 | 影响 |
|---|---|---|
| **lore 全域** | `https://lore.kernel.org/…` 走代理返 **403（Anubis）**；`/raw`、`/T/`、`?q=` 同 | 「新人类回帖」只能靠 patchwork comment 面（`PITFALLS #814` 已知漏检风险）；M4-c/M10/M11/A2 的「有没有人回」= **中等置信** |
| **GNOME GitLab MR**（stevia `!348`、phoc `!829`） | 未认证 `GET /api/v4/projects/World%2FPhosh%2Fstevia/merge_requests/348` = **406**；`glab` 在本机**无 gitlab.gnome.org token** | 两件维持 `d10-monitor-20261203-f.md` 的最后值（`!348` 分支头 `1605171d`、0 人类 note），**本轮未复核** |
| **phosh `#1329`** | 未认证 API **200**：`updated_at=2026-12-03T05:01:19Z`、`user_notes_count=8` | 与 12-03 窗内一致 ⇒ **零增量**（这条是可核的） |
| droid-juicer `!46`（gitlab.com） | 未认证 API **200**：`updated_at=2026-12-03T13:57:37.646Z`、notes 1 | 零增量（可核） |
| wayland-protocols `#343`（fd.o） | 未认证 API **200**：`updated_at=2026-12-03T10:06:46Z`、notes 13 | 零增量；pending C1「改描述 + 回应」仍待裁决 |
| **droidloom GitHub**（API 限流 → 改用 `gh api` 认证只读） | 见下 | 可核：**`#83` 已被维护者 `doctorlogix` 以 `completed` 关闭 2026-12-03T21:17:49Z**（新事实，晚于 12-03 窗）；`#58`/`#74`/`#79` updated 09:32–09:36Z（窗内已知）；`#65` closed 11-28 |
| patchwork `events` 面 | 800 条事件只覆盖 12-04T08:57–09:32（`check-created` 噪声） | 无法用它替代逐 patch comment 扫描 |

---

## 7. 本轮所有判定所依据的命令 / API 路径（可复现）

```sh
# 1) 我方全部 patch 快照（分页，只读）
curl -s "https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan%40mail.ustc.edu.cn&per_page=100&page=N"
# 2) 单枚状态
curl -s "https://patchwork.kernel.org/api/1.2/patches/15051099/"          # state/commit_ref/date
# 3) 人类回帖（注意：comments 端点在 /api/patches/<id>/comments/，不是 /api/1.2/…）
curl -s "https://patchwork.kernel.org/api/patches/15045562/comments/"
# 4) 漂移
scripts/upstream-blob-drift.sh --check --series patches/upstream/<dir> [--max-seconds 700]
# 5) 内容级「是否被取件」（elden 1/2）
curl -s https://raw.githubusercontent.com/torvalds/linux/master/Documentation/devicetree/bindings/arm/qcom.yaml | grep -c elden   # 0
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml" | grep -c elden  # 0
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml?h=for-next" | grep -c elden  # 0
# 6) 内容级「是否已合入」（各文件 raw 后用 grep，见 §1 末表）
# 7) 用户态对象
curl -s "https://gitlab.com/api/v4/projects/mobian1%2Fdroid-juicer/merge_requests/46"
curl -s "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/issues/1329"
curl -s "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343"
gh api "repos/denialwm/droidloom/issues/83" --jq '{state,closed_at,closed_by:.closed_by.login,state_reason}'
```

（全程无 `-X POST/PUT`、无 `git push`、无 `send-mail`；未触碰设备；`patches/`、`TASKS/` 状态行零改动。）
