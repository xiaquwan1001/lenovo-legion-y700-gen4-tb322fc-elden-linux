# 上游巡查（只读）— 三枚 binding + 0004 dwc3 + phosh #1165 评论

> **性质**：只读巡查。未发信、未评论、未 commit；未改 `TASKS/`、`INDEX.md`。唯一写入 = 本文件。
> **巡查时刻**：本机 `date -u` = **2026-12-01T12:58Z 起，末次查询 13:08Z**（主机时钟；任务/文件名按 12-03 记，两者差 ~2 天，**下表所有时间是服务器时间戳，以它为准**）。
> **通道**：`lore.kernel.org` 走 `scripts/lore-fetch-raw.py`（过 Anubis PoW，`~/.local/bin/lore-query.py`）；`curl` 直连 lore API 一律 **403**（Anubis），故 lore 侧结论全部取自 PoW 后的原文/`.mbox.gz`；patchwork `api/1.2` **200**；GitLab 走 `secret-tool lookup host gitlab.gnome.org` token + `--noproxy '*'`。

---

## 0. 一句话结论

四个内核对象全部**已归档 / 已被 patchwork 索引**（无丢失、无退信表象），但有 **2 条 maintainer 否定回信（0001 Konrad、0002 Luca）**、**1 条重复投递（0004 = Venkat v2 的重复）**、**1 条无人理（0003，正常）**；GitLab 侧 phosh #1165 只有我方 1 条新 note、无维护者回；phoc !829/#125、fd.o #343 **自 11-28 / 12-01 我方动作后零新动向**。

---

## 1. patchwork（`/api/1.2/patches/`，HTTP 200，查询时刻 12:58–13:08Z）

检索方式与坑：
- `?submitter=…&order=-date` → **HTTP 400** `"This ordering must be limited with one of these parameters: project, series"`。
- 改用 `?submitter=…&since=2026-11-28T00:00:00` → **200**，45 条，可完整覆盖本轮四枚（下表 id 全部来自该响应）。
- `?q=<词>` 单独不带 project → **HTTP 400**（同上限制）；带 project 时 `project=linux-leds|linux-sound  q=spmi-flash-led` → 200 但 **n=0**。

| 对象 | patchwork instance | state | date (UTC) | `check` | comment | 判据 URL |
|---|---|---|---|---|---|---|
| 0001 pcie vdda-supply | `linux-pci` **15041512** | `new` | 2026-12-01T12:03:57 | `pending` | **0** | https://patchwork.kernel.org/project/linux-pci/patch/20261201120357.2465896-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0001 同上 | `linux-arm-msm` 15041515 | `new` | 同上 | `pending` | 0 | https://patchwork.kernel.org/project/linux-arm-msm/patch/20261201120357.2465896-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0001 同上 | `devicetree` 15041517 | `new` | 同上 | `pending` | 0 | https://patchwork.kernel.org/project/devicetree/patch/20261201120357.2465896-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0002 spmi-flash-led | `linux-arm-msm` **15041516** | `new` | 2026-12-01T12:04:03 | `pending` | **1（Luca Weiss，12-01T12:52:24Z）** | https://patchwork.kernel.org/project/linux-arm-msm/patch/20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0002 同上 | `devicetree` 15041518 | `new` | 同上 | `pending` | 0（同一条回信未同步到这里） | https://patchwork.kernel.org/project/devicetree/patch/20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0003 sm8250 widgets | `alsa-devel` **15041513** | `new` | 2026-12-01T12:04:04 | `pending` | 0 | https://patchwork.kernel.org/project/alsa-devel/patch/20261201120404.2467804-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0003 同上 | `linux-arm-msm` 15041514 | `new` | 同上 | `pending` | 0 | 同上 pattern |
| 0003 同上 | `devicetree` 15041519 | `new` | 同上 | `pending` | 0 | 同上 pattern |
| 0004 dwc3 usb-psy-name | `linux-usb` **15041584** | `new` | 2026-12-01T12:30:18 | `pending`（sashiko 正文已判 no issues，patchwork check 字段未跟上） | **1（sashiko-bot，12-01T12:38:04Z）** | https://patchwork.kernel.org/project/linux-usb/patch/20261201123018.2965784-1-xiaqinghuan@mail.ustc.edu.cn/ |
| 0004 同上 | `devicetree` 15041600 | `new` | 同上 | `pending` | 0 | https://patchwork.kernel.org/project/devicetree/patch/20261201123018.2965784-1-xiaqinghuan@mail.ustc.edu.cn/ |

**两条项目归属事实（与任务里的猜测不同，记录以免再问）**：
- 声音子系统在 patchwork 的项目名是 **`alsa-devel`**（不是 `linux-sound`）；`project=linux-sound` 查询 **200 但 n=0**（该项目未索引 0003）。
- **`linux-leds` 项目里查不到 0002**（`project=linux-leds&submitter=…` → 200，n=0；`q=spmi-flash-led` 亦 0）。0002 只出现在 `linux-arm-msm` + `devicetree` 两个实例。→ 说明 leds 列表这一路**没有把它归进 leds 项目**（patchwork 未关联，不是投递失败）。

---

## 2. lore（逐条 raw + 整串 `t.mbox.gz`，HTTP 200）

`curl` 裸取 `/raw` → **HTTP 403（Anubis）**；改走 `scripts/lore-fetch-raw.py`（PoW 后）→ 4/4 **取回原文**（6505 / 7544 / 6613 / 6817 B，Subject 与本地投出件一致）。

| 件 | MID | `/raw` | 整串消息数 | 回信 |
|---|---|---|---|---|
| 0001 | `<20261201120357.2465896-1-xiaqinghuan@mail.ustc.edu.cn>` | 200（PoW，6505 B） | **2** | **Konrad Dybcio** `<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>`，`Date: Tue, 1 Dec 2026 14:02:27 +0100`（= **13:02:27Z**），`In-Reply-To` 逐字等于我方 MID |
| 0002 | `<20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn>` | 200（PoW，7544 B） | **2** | **Luca Weiss** `<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`，`Tue, 01 Dec 2026 13:52:24 +0100`（= **12:52:24Z**） |
| 0003 | `<20261201120404.2467804-1-xiaqinghuan@mail.ustc.edu.cn>` | 200（PoW，6613 B） | **1** | 无 |
| 0004 | `<20261201123018.2965784-1-xiaqinghuan@mail.ustc.edu.cn>` | 200（PoW，6817 B） | **2** | sashiko-bot `<sashiko-outbox-243279@kernel.org>`，12-01T12:38:04Z，「Sashiko has reviewed this patch and found no issues.」→ **非人类、无异议** |

整串复核 URL（curl 200，可复跑）：`https://lore.kernel.org/all/<MID>/t.mbox.gz` → 8199 / 7131 / 3375 / 5068 B。

**两条回信原文（逐字，来自 lore raw）**
- Konrad（0001）：`Sorry, this is slop. If you want this to be ultra-correct, you can restrict the requested regulator lists per platform in the driver, but that brings no practical benefit`
- Luca（0002）：`All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree.`

**⚠ patchwork 漏索引**：Konrad 的回信在 `linux-pci`/`devicetree`/`linux-arm-msm` 三个 0001 实例上 **comments 均为 0**（API 200、数组空），只在 lore 可见；Luca 的回信也只进 `linux-arm-msm` 实例（`devicetree` 实例 0 条）。⇒ **以后判「有没有人回」不能只看 patchwork**，必须抓 `t.mbox.gz`。

---

## 3. 关键技术判定（本轮最重的两件，均为我独立复核）

### 3.1 0002（flash-led）claim = **错，Luca 是对的** — 直接证据

- 主线侧（`wt/nt36536-20261201`，`Makefile` = **7.4.0-rc5**）：`grep -n 'battery\|power_supply\|FLASH_BATTERY' drivers/leds/flash/leds-qcom-flash.c` → **零命中**（989 行）；`Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml` 里 `power-supplies`/`battery` 同样 **零命中**。
- 全 lore 精确串检索（PoW 通道，`/all/?q="qcom,battery-current-limit-microamp"`、`"qcom,battery-voltage-min-microvolt"`、`"qcom_flash_get_battery"`）→ **各只有 2 条结果：我方补丁 + Luca 回信**。主线若真有这段驱动代码，其引入补丁必然命中的**没有**。⇒ 这三个属性在主线**从未存在**。
- 我们引用的「`leds-qcom-flash.c:248` / `:256`」确实存在——但只存在于**本地 payload 树**：`/home/xuqianhui/elden-cache/build/daily/drivers/leds/flash/leds-qcom-flash.c`（1187 行，含 `qcom_flash_get_battery()`，属性读取正好在 248/256 行）。该树的来源是本地补丁 `patches/replay-20261229/0001-elden-payload-v2-downstream-vk64-tree-state-cambist-.patch`（同串在 `patches/replay-2026-10-17/`、`archive/20261219-reports-old/local-binding-audit-20261201.md` 亦命中）——即 **QTI downstream vk64 payload 状态**，非 upstream。
- **根因判定（interpretation，非引文）**：0002 的 claim 是在本地 payload 树上核的，等于「拿下游驱动当主线」——正是 Luca 说的第二种可能（`you run this on a completely different source tree`）。

### 3.2 0004（dwc3 usb-psy-name）= **重复投递，已被别人先投**

- 竞争投递：**Venkat Yadlapati** `[PATCH v2] dt-bindings: usb: snps,dwc3-common: Document usb-psy-name`，MID `<20261123-vantage-dwc3-v2-1-2e741a834411@yahoo.com>`，`Date: Mon, 23 Nov 2026 00:50:18 +0530`（= **2026-11-22T19:20Z**，比我们早 **9 天**），改的同一个文件 `snps,dwc3-common.yaml`、同一个属性。
- 状态（patchwork API 200，查询 13:05Z）：`devicetree` **15010746 state=`needs-ack`，check=`success`，`commit_ref=null`**；`linux-usb` **15010736 state=`new``。只有 sashiko 一条意见：`[Medium] dt-bindings: usb: snps,dwc3-common: usb-psy-name exposes Linux psy name`。
- 主线 v7.4-rc5 里 `snps,dwc3-common.yaml` **无 `usb-psy-name`**（我方补丁能在 pristine 上 `git apply --check` 通过，反证未合入）⇒ 尚未进主线，但 v2 已是 `needs-ack`（interpretation：被某人收进树等 ack）。
- 我方 claim 本身**成立**：`drivers/usb/dwc3/core.c:2237` `device_property_read_string(dwc->dev, "usb-psy-name", …)`（`dwc3_get_usb_power_supply()`）。问题是**撞车**，不是错。

### 3.3 0001（pcie vdda-supply）claim 成立，但被 maintainer 判「无实益」

- claim 成立：`drivers/pci/controller/dwc/pcie-qcom.c` — sm8550 走 `cfg_1_9_0 → ops_1_9_0 → qcom_pcie_get_resources_2_7_0()`，该函数第 1046 行 `res->supplies[0].supply = "vdda"` + `devm_regulator_bulk_get()`；`qcom,pcie-sm8550.yaml` 里 `grep supply` **零命中**且 `unevaluatedProperties: false`（145 行）⇒ DT 写 `vdda-supply` 确会报错。旧的 `qcom,pcie-apq8064.yaml`/`pcie-msm8996.yaml` 确实都写了 `vdda-supply`。
- 但 patch 正文那句「**requests the vdda regulator for every platform it probes**」不准确（`qcom_pcie_get_resources_2_9_0()` 不取任何 regulator）——这是 Konrad 能一句话打回的口子之一。结论以 maintainer 判决为准：**这才是 slop 的地方在「值不值」，不在事实**。

### 3.4 0003（sm8250 widgets）claim 成立，无人反对

- `sound/soc/qcom/common.c:198-199`：`if (of_property_present(dev->of_node, "widgets")) ret = snd_soc_of_parse_audio_simple_widgets(card, "widgets");`
- `qcom,apq8016-sbc-sndcard.yaml:51-53` 已有同措辞声明（`non-unique-string-array`），我方逐字对齐；`qcom,sm8250.yaml` 的 compatible 里确有 `qcom,sm8750-sndcard`（33 行）。⇒ 事实链完整。

---

## 4. GNOME / fd.o（全部带 HTTP 码）

| 对象 | 判据 | 结果 |
|---|---|---|
| phosh **#1165**（project 16747） | `GET /api/v4/projects/16747/issues/1165` **200**；`/notes?per_page=100&sort=asc` **200** | `state=opened`，`updated_at=2026-12-01T12:40:52.130Z`，`user_notes_count=2`，**notes 实际 3 条**：2715801（guidog，system，2026-03-23）、2716884（tpikonen，user，2026-03-24）、**2953074（xuqianhui1001，2026-12-01T12:40:52.105Z = 我方）**。⇒ **无维护者回**，我方 note 是最后一条。任务里「现应 4 条」的预期**不成立**（真实 = 3 条 note / 2 条 user note） |
| phoc **#125**（16763） | `GET /projects/16763/issues/125` **200**、`/notes` **200** | `opened`，`updated_at=**2026-11-28T09:42:12Z**`（= 我方上次动作），`user_notes_count=13`，notes 实测 20 条（含 system）；最后 4 条全为我方 11-28 的 system/user 条目。⇒ **自 11-28 起零新动向** |
| phoc **!829** | `GET /projects/16763/merge_requests/829` **200**、`/notes` **200** | `state=opened`，`draft_status`（仍是 Draft），`updated_at=**2026-11-28T09:42:08Z**`，`merged_at=null`，2 条 user note：guidog 11-28T08:43（"there is no concept of 'back' in Linux … establish that on a Wayland protocol level/toolkits first"）+ 我方 11-28T09:42（转 Draft、承认 LLM 起草）。⇒ **guidog 无后续** |
| fd.o **#343**（wayland/wayland-protocols） | issue `GET /api/v4/projects/wayland%2Fwayland-protocols/issues/343` **200**（匿名可读）；`/notes` **401** `{"message":"401 Unauthorized"}`（匿名仍读不到） | `state=opened`，`updated_at=**2026-12-01T01:44:09.435Z**`（= 我方 12-01 note 时刻），`user_notes_count=**10**`。⇒ **自我方 note 之后 updated_at 未再变 ⇒ 没有新 note**（判据 = 元数据可读、计数 10 与我方前次记录一致）。**notes 正文仍读不到（401），谁说了什么未复核** |
| 令牌自检 | `GET /api/v4/user` **200** | `xuqianhui1001` (id 176517)，token 有效（`secret-tool lookup host gitlab.gnome.org`，长度 55） |

---

## 5. 本轮必须回 / 只能等

### 5.1 必须回（3 条，按优先级）

| # | 对象 | 要不要回 | 一句话回什么 |
|---|---|---|---|
| 1 | **0002 flash-led ← Luca Weiss**（REJECT，事实层面） | **必须回，且必须先内部定案再回**（事实已定：claim 错，见 §3.1） | 「You're right and I'm sorry: those reads exist only in a downstream payload tree I was auditing, not in mainline; the premise was wrong, please drop this patch.」——**只认账 + 撤回，不解释过程**（解释越长越像辩解）。同时点名「I'll re-audit every claim against a pristine mainline tree」作为整改承诺一句。 |
| 2 | **0001 pcie vdda ← Konrad Dybcio**（REJECT，价值层面） | **要回（短）** | 「Fair — no practical benefit; I'm dropping it.」可选补一句「(and the 'every platform' wording was wrong — 2_9_0 takes no regulators)」；**不建议为它辩护**。 |
| 3 | **0004 dwc3（无人类回信，但撞车 Venkat v2）** | **要回（自己开腔让位）** | 「Heads-up: this duplicates Venkat Yadlapati's `[PATCH v2] … Document usb-psy-name` (2026-11-22, already `needs-ack` in patchwork); please ignore mine and take his.」——理由：两个重复 binding 同时挂着会消耗 maintainer 时间，且我们现在就知道，装不知道会被记一笔。 |

（patchwork 侧 0002 的 Luca comment 是唯一一条 reviewer 可见记录 → 回信必须 `In-Reply-To` 那条 MID，让 patchwork 归到同一线程。）

### 5.2 只能等（4 条）

| 对象 | 为什么只能等 | 重开/复查条件 |
|---|---|---|
| **0003 sm8250 widgets** | 无人回（`t.mbox` 单条），事实链已自证（§3.4）；binding 补漏的常态是沉默数周 | 复查点：**2026-12-15 之后**仍 `new` 且 0 comment → 发一封礼貌 ping（或等 merge window 后自然被 robh/krzk 捡） |
| **phosh #1165** | 我方 note 是最后一条（12-01T12:40:52Z），维护者未回；guidog/tpikonen 均未表态 | 复查点：**7–10 天**（≈12-08~12-11）无回 → 可考虑去 phosh Matrix/或把原型整理成 MR 草稿；**不要**在无回时再追一条 |
| **phoc #125 / !829** | 自 11-28T09:42 起零变动；`!829` 仍 Draft，guidog 的意见是「先去协议层」 | 重开条件（沿用 `archive/20261219-reports-old/t84-t85-upstream-verdict-20261201.md` §二-b）：agx 明确 ack XML 形状，或 `!829` 被要求改成 xdg-nav 事件版 — **均未满足** |
| **fd.o #343** | `user_notes_count=10` 且 `updated_at` 停在我方 12-01T01:44Z → 无新 note；`/notes` 匿名 **401**，正文不可读 | 想读正文只有一条路 = 有头浏览器（`touch ~/pi-firefox/headed`）过 Anubis；否则等 agx 主动在别处表态 |

### 5.3 流程整改（非「回信」，但本轮结论直接指向它）

- **claim 核对必须在 pristine 主线树上做**：本轮 4 枚里 2 枚（0002 全错、0001 措辞不准）都是「在 payload 树/含糊措辞上核」。建议硬门禁：`grep` 证据行必须带「树 + 版本 + 行号」，树必须是 pristine tag（如 `v7.4-rc5`），**禁止**用 `build/daily`、`wt/*` 这类含 payload 的树当证据源。
- **撞车检查必须在投出前做**：`patchwork ?project=<x>&q=<property-name>` + lore `?q="<property>"` 两个串都要查（0004 只要查 `q="usb-psy-name"` 就能看到 Venkat 的 v1/v2）。
- **判「有没有人回」要抓 `t.mbox.gz`**（patchwork 对 0001 三条回信全漏索引，见 §2 警告）。

---

## 6. Verify（可复跑）

1. 每个结论带 URL + HTTP 码 + 时间：见 §1/§2/§4 表内（patchwork/API 200、lore raw 经 PoW 200、lore 裸 curl 403、fd.o notes 401）。
2. 「未复核」项如实标注：**fd.o #343 notes 正文（401）**；**Venkat v2 是否已在 linux-next/torvalds**（`commit_ref=null` + 主线 yaml 无该属性 ⇒ 判断为未合入，但未逐树核 next）。
3. `git status --porcelain`（见 §7）：本文件是我唯一写的路径；但工作树在巡查期间被**别的会话并发改动**（两次快照内容不同），故「只有本报告」这一条只能在「我写的文件」意义上成立，无法对整树断言。

## 7. git 状态（实测两次，**期间被并发会话改动**）

- **快照 A（12:58Z，巡查开始）**：` M .pi/plans/2026-12-01-查漏补缺派发.md`、` M scripts/gate-board-dts-pure-upstream.sh`、` M versions/dt-pure-upstream-baseline.tsv`，另有 6 个未跟踪件（`patches/upstream/.../0005-*.patch`、`archive/20261219-reports-old/t82-binding-whitelist-20261201.md`、`archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md`、`archive/20261219-reports-old/t83-device-readonly-forensics-20261201.md`、`archive/20261219-reports-old/t84-phosh-1165-comment-20261201.md`、`versions/dt-local-binding-whitelist.tsv`）。
- **快照 B（13:12Z，写入本文件后）**：

```
 M PITFALLS/README.md
 M out/mail-20261202/SENT.md
?? "PITFALLS/sessions/813-binding与驱动claim只许对pristine上游树取证-本地payload循环自证.md"
?? archive/20261219-reports-old/mail-triage-20261201.md
?? archive/20261219-reports-old/upstream-watch-20261201.md          ← **我写的（本轮唯一写入）**
```

A→B 的差异（A 里的 3 个 M 与 6 个 untracked 消失、出现新的 M/untracked）**不是本代理所为**——本代理全程只读，唯一 `write` 目标是本文件。⇒ 同仓另有会话在跑（父代理或其并行子代理），对整树 clean 状态**不予断言**。
