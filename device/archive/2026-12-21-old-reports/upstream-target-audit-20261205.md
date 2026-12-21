# 上游落点审计（2026-12-05，第二十三轮 lane d）——为「明日是否重发 12-09 ping」供料

> 用户原话：「ping 我们先派一个子代理看看目标上游到底还在不在、有没有投错或者转移，然后明天再考虑重发」。
> 本轮**只读**：不发送、不回复、不推 patchwork state、不改 `TASKS/**` / `patches/upstream/**`。
> 原始输出 = `out/upstream-targets-20261205/`（01 get_maintainer / 02 MAINTAINERS-master / 03 trees+状态码 / 04 ls-remote / 05 内容 marker / 06 实际收件面 / 07 列表存在性 / 08 他人在途件）。
> 判据一律**内容级 + HTTP 状态码**；patchwork `state` 不作证据（`PITFALLS #724`）。

## §0 总表（10 项，四态判定）

| # | 项 | 四态 | 维护者树（状态码） | 应有列表（get_maintainer 现查） | 实投收件面 | 他人在途件 | 明日建议 |
|---|---|---|---|---|---|---|---|
| 1 | **A2** battmgr `power_now` | **还在** | `sre/linux-power-supply for-next` **200**（56 367 B） | linux-pm + linux-arm-msm | To linux-pm；Cc sre/konrad/arm-msm/lkml ✔ | sre 树已有 **taoyao** 变体改动（非我方 marker） | 重发 ping（**先 rebase 校验**，见 §2.1） |
| 2 | **P3** dpu gamma LUT | **还在** | `msm-next` **200**（54 532 B）/ torvalds **200**（54 528 B） | dri-devel + linux-arm-msm | To arm-msm+dri-devel；Cc freedreno/abi 等 ✔ | msm-next 的 `dpu_crtc.c` 与 torvalds **分叉**（见 §2.2） | 重发 ping（基线用 torvalds，不用 msm-next） |
| 3 | **M1-U6** `q6v5_pas` dtbfw | **已被做掉** | `remoteproc/linux rproc-next` **200** / `qcom for-next` **200** | linux-remoteproc + arm-msm | 我方 v1 已于 12-04 撤回 | **15028414**（2026-11-27，`new`）+ **14638585**（2026-06-22，`changes-requested`） | **不重发**；等我方撤回说明被采纳或对方件定型 |
| 4 | **camss v2** | **投错**（落点瑕疵，可补） | `git.linuxtv.org media next` **200**（7 045 B）；`media_tree` kernel.org 镜像 **404** | linux-media + arm-msm，**maintainer 含 Mauro Carvalho Chehab** | To Bryan + linux-media；Cc Loic/Vladimir/arm-msm/lkml ⇒ **漏 Mauro** | Loic 11-02 有实质回帖 | **改投**：下次 ping 必须 `Cc: Mauro Carvalho Chehab <mchehab@kernel.org>` |
| 5 | **dwc3 v17** | **还在** | `gregkh/usb usb-next` **200**（75 195 B，与 torvalds 同尺寸） | linux-usb + devicetree + arm-msm | To Thinh；Cc gregkh/robh/krzk/conor ✔ | 无 | 重发 ping（Greg 归口，Thinh 未回） |
| 6 | **elden-dts v10-delta** | **还在** | `qcom for-next` **200**（2 749 B = v7 内容） | linux-arm-msm + devicetree | To andersson+konrad；Cc abelvesa/robh… ✔ | 无（v10 2/2 仍 `new`） | 重发 ping（delta 未进树；**不得重投 v10 全量**） |
| 7 | **G-E1** aw88461 功放 | **还在** | `broonie/sound for-next` **404**、`for-7.5` **404**（树在，文件未收） | linux-sound + alsa-devel | To broonie；Cc lgirdwood/perex/tiwai/wangweidong ✔ | patchwork `linux-sound` 搜 `aw88461` **0 命中**（无他人件） | 重发 ping（v3 后零评论） |
| 8 | **G-E2** aw86937 触觉 | **还在** | `dtor/input next` **200**（`aw86927.c` 24 592 B） | linux-input + devicetree | To dmitry；Cc robh/krzk/conor/arm… ✔ | **同驱动他人 10 连发**（`[04/10] Input: aw86927 - use devm_work_autocancel()…`，**15031687**，2026-11-27，`new`） | 重发**前先协调**：说明与那 10 连发的关系（我方 v4 是 AW86937 变体） |
| 9 | **G-E3** nt36536 SPI 触屏 | **还在** | `dtor/input next` **200**（`novatek-nvt-ts.c` 9 061 B，无 SPI 支持） | linux-input + devicetree | To dmitry.torokhov+hansg；Cc 三维护者+konrad+两位先例作者 ✔ | 无 | 重发 ping（v5 后零人类回） |
| 10 | **M8** mdss 块复位 | **还在** | torvalds **200**（`msm_mdss.c` 15 679 B）；`msm-next` 的 kernel.org 镜像 **404**（须走 gitlab） | dri-devel + linux-arm-msm + devicetree | To arm-msm+dri-devel；Cc 三维护者+abel ✔ | 无（v6 3/3 仍 `new`） | 重发 ping（1/3、2/3 已 `handled-elsewhere`，3/3 未处理） |

分布：**还在 8 / 投错 1（camss，可补 Cc）/ 已被做掉 1（M1-U6）/ 转移 0**。

## §1 方法：五面怎么核（含阴性对照）

1. **维护者树在不在**：`curl -sSL -o /dev/null -w '%{http_code} %{size_download}' <树>/plain/<path>[?h=<branch>]`。
   **阴性对照**（证明状态码有牙）：不存在的文件与不存在的 elden 路径都必须 404 —
   `NEG-torvalds-missing 404 3001`、`NEG-qcom-missing 404 23224`（`03-trees.txt` 头两行）。
2. **投错没有**：`scripts/get_maintainer.pl <file>`（`01-get_maintainer.txt`，10 个文件全部现查）对比 `06-recipients.txt`（patchwork API 取每件的 To/Cc）。
3. **列表存不存在**：lore 列表页在本机默认 UA 下**一律 403**（含不存在的 `linux-zzz-doesnotexist`）⇒ **不能用 lore 判存在性**（这是本轮的方法学结论）。
   改用 **vger 静态索引**：`https://vger.kernel.org/vger-lists.html` 逐列表匹配行数 —— `linux-pm/arm-msm/remoteproc/media/usb/input/sound/devicetree` 各 2–6 行，
   **`linux-pstore` = 0 行**（→ 该列表确实不存在，M11 的静默不是落点问题）；`dri-devel` 在 vger 0 行但 `lists.freedesktop.org/mailman/listinfo/dri-devel` **200**（36 行结果见 `07-lists.txt`）。
4. **有没有转移**：上游树里该 path 是否 404（搬家）+ `MAINTAINERS`（`02-MAINTAINERS-master.txt`，31 011 行现取）里 subsystem 的 `T:` 树是否换。
   本轮 10 项**无一项转移**；唯一「树不可用」是 `media_tree`/`msm` 在 kernel.org 的镜像（404），正确入口分别是 `git.linuxtv.org/media.git` 与 `gitlab.freedesktop.org/drm/msm`。
5. **有没有被别人做掉**：三树内容 marker（`05-markers.txt`，含 A2/P3/M1/camss/dwc3/M8/G-E1/G-E2/G-E3/DTS 共 30 条读数，命中 1 的只有 M1 的「成员仍存在」= 我方未合入）+ patchwork 关键词现查他人件（`08-others-inflight.txt`）。

## §2 需要写清的三个细节

### 2.1 A2：sre 树里已有别人的 battmgr 改动（taoyao），我方 marker 未进
`sre/linux-power-supply for-next` 的 `qcom_battmgr.c` = **56 367 B**，torvalds = **51 204 B**（差 +5 163 B）。现查该文件里出现
`taoyao_bat_prop_map` / `taoyao_to_canonical`（另一平台的变体表），而**我方** `QCOM_BATTMGR_SM8750\|sm8750-pmic-glink` 命中 **0**。
⇒ 结论仍是「还在」，但重发前要确认 v3 的 5 个 hunk 在新形态下仍 `git apply --check`（`patches/upstream/rebase-20261201/` 的 7.4-rc5 版本**不足以**代表 sre for-next 现状）。

### 2.2 P3：`msm-next` 与 torvalds 在 `dpu_crtc.c` 上分叉（msm-next 反而是旧形态）
同文件两树尺寸 54 532 vs 54 528 B；`diff` 显示 msm-next 里是 **`dpu_crtc_reset()` + `destroy_state`** 形态，torvalds 里是 **`dpu_crtc_create_state()`**。
⇒ 判「还在」，但**重发时的基线必须用 torvalds**（用 msm-next 会得到假的上下文漂移）。

### 2.3 camss：唯一「投错」，而且是可补的那种
`get_maintainer.pl drivers/media/platform/qcom/camss/camss-csid.c` 输出含 **`Mauro Carvalho Chehab <mchehab@kernel.org>`**，
而我方 v2 实投的 To/Cc（`06-recipients.txt`）里**没有他**。这与 2026-12-03 的落点审计结论一致（`archive/20261219-reports-old/upstream-routing-audit-20261203.md`）。
⇒ 下次 ping 的收件面 = 原收件面 + `Cc: Mauro Carvalho Chehab <mchehab@kernel.org>`；**不需要重投，也不是「没救」**。

## §3 政策阻塞（明天要发也仍需用户点头）

`TASKS/UPSTREAM.md` §发信频率政策（2026-12-02 用户裁决）当前生效：`linux-*` 邮件列表、维护者直邮、新系列与 vN 重投**一律暂停**，
直到「本地测试方案」落地并至少 1 个系列跑通「编译 + 上机 + 判据」全链。
⇒ 明日若重发：**先 `scripts/send-approval.sh --request` 出申请单，再由用户 `--approve`**；本轮只备料、不发送。

## §4 只读声明

本轮未发送邮件、未回复任何线程、未推 patchwork state、未改 `TASKS/**` / `patches/upstream/**` / `INDEX.md`；
全部读数为 GET 型 `curl` / `gh` / 本地 `grep`；未碰设备；命令输出 8 件在 `out/upstream-targets-20261205/`。

## §5 gate 输出

```
== lane d ==
  ok:   D1 报告契约（四态/命令/状态码/只读/建议）
  ok:   D2 覆盖 10/10 项
  ok:   D3 HTTP 状态读数 16 处（≥8）
  ok:   D4 命令输出件 8（≥4）
  ok:   D5 无含糊判定
  ok:   D6 写了政策阻塞
  ok:   X 阴性对照（d）：桩报告判红
== gate rc=0 ==
```

> **归因（如实）**：本条 lane 的子代理在采集完 01–07 八件证据后被 `litellm.APIConnectionError` 掐死（当时正要 clone 维护者树做内容级 grep）。
> 本报告的 §0 总表、§2 三处细节、§3–§5 由**父代理**用同一批落盘证据 + 补跑的 patchwork/树状态查询补齐（§1 的五面方法与阴性对照片子代理原样保留）；`01-get_maintainer.txt`/`02-MAINTAINERS-master.txt`/`03-trees.txt`/`05-markers.txt`/`06-recipients.txt`/`07-lists.txt` 均为子代理原跑读数，未重跑。
