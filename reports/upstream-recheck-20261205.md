# 上游到期复核（第二十一轮 lane c，2026-12-05，只读）

> 复核窗口 = 第二十轮收尾（约 2026-12-05 08:55Z）→ 本轮采集（08:5xZ）；复核时刻 `2026-12-05T08:5xZ`（12-09 动作到期日之前 4 天）。四项 = A2 battmgr / P3 dpu gamma / `q6v5_pas` dtbfw / camss。每项给 patch id + MID + 日期 + patchwork state + 树内 marker + **动作建议**。**本轮零外发**。
> 树内 marker 命令（可复跑）：
> `curl -sSL https://git.kernel.org/pub/scm/linux/kernel/git/{torvalds/linux.git|next/linux-next.git\?h=master}/plain/<path> | grep -c <pat>`
> 本轮 L3 快照 = `localversion-next` 实取 `-next-20261204`（与上轮同点，无新 next）。

## §0 一表结论

| # | 项 | patch id / state | MID / date | patchwork 末评论 | 树内 marker（L1 torvalds / L3 next） | 12-09 动作 |
|---|---|---|---|---|---|---|
| 1 | A2 battmgr v3 | kernel.org **15033864** `handled-elsewhere`（不采信，PITFALLS #724） | `<20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>` 2026-11-29T09:19:17 | comments = **0** | `qcom_battmgr.c` grep `QCOM_BATTMGR_SM8750\|sm8750-pmic-glink` = **0 / 0**（未合入） | **照发第二封 ping（不提前、不取消）** |
| 2 | P3 dpu gamma v2 | kernel.org **14991581** `handled-elsewhere`（不采信） | `<20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn>` 2026-11-17T05:20:46 | comments = 1，末条 = **我方 11-29T00:39Z ping**（零人类回） | `dpu_crtc.c` 两树 size 均 **54528 B**、grep `undersized\|lut_size <` = **0 / 0**（未合入） | **照发第二封 ping（不提前、不取消）** |
| 3 | M1-U6 pas dtbfw | kernel.org **14918444** `state=new`（linux-remoteproc） | `<20261027132944.242550-1-xiaqinghuan@mail.ustc.edu.cn>` 2026-10-27T13:29:44 | comments = 1，末条 = **我方 12-04T06:30:24Z 自 ping** | `qcom_q6v5_pas.c`（next）grep `release_firmware(dtb_firmware)` = **0**（未合入） | **照发正式维护者 ping（不提前）**；自 ping 才 1 天，无需更急 |
| 4 | camss v2 | linuxtv series **32920**：patch **168136** + **168139** 均 `state=new` | `<20261031041154.308030-{2,3}-xiaqinghuan@mail.ustc.edu.cn>` 2026-10-31T04:11:53/54 | 168136 comments 无、168139 末条 = **我方 12-03T14:37:49Z**（回 Loic；Loic 最后人类 = 11-02T09:22Z） | `camss-csid.c`（next）grep `disable_clocks:` = **0**（未合入） | **照发对 Loic 的 ping（不提前、不取消）**；我方回复才 2 天，球在 Loic |

## §1 逐项读数（命令 + 原文摘录）

### 1. A2 battmgr v3
```
$ curl -sSL "https://patchwork.kernel.org/api/1.2/patches/15033864/?project=linux-arm-msm"
"state":"handled-elsewhere" "date":"2026-11-29T09:19:17" "project":"linux-arm-msm"
$ curl -sSL ".../patches/15033864/comments/?project=linux-arm-msm" → 0 条
$ curl -sSL https://lore.kernel.org/all/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz
200 135325 B；末封 From: Xu Qianhui（11-29 v3，此后零新信）
$ curl -sSL $B/torvalds/linux.git/plain/drivers/power/supply/qcom_battmgr.c | grep -c 'QCOM_BATTMGR_SM8750\|sm8750-pmic-glink' → 0
$ curl -sSL "$B/next/linux-next.git/plain/drivers/power/supply/qcom_battmgr.c?h=master" | grep -c 'QCOM_BATTMGR_SM8750' → 0
```
**判定**：维护者侧自 10-23 已 ~42 天静默、v3 在飞 6.2 天、零人类回帖、未进任何树 ⇒ 12-09 第二封 ping **按期，无需提前**（提前不改变信息量），**不可取消**（未合入 + handled-elsewhere 不采信）。

### 2. P3 dpu gamma LUT v2
```
$ curl -sSL "https://patchwork.kernel.org/api/1.2/patches/14991581/?project=linux-arm-msm"
"state":"handled-elsewhere" "date":"2026-11-17T05:20:46" "msgid":"<20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn>"
（patchwork ?q= 检索该系列历史件 14883358=v1 superseded、14991581=v2 handled-elsewhere——两 state 均不采信）
$ .../patches/14991581/comments/ → [('2026-11-29T00:39:11','Qianhui Xu')]  （唯一评论=我方 ping）
$ curl -sSL $B/torvalds/.../dpu1/dpu_crtc.c -w '%{size_download}' → 54528；$B/next/... → 54528
$ grep -c 'undersized\|lut_size <' 两文件 → 0 / 0
```
**判定**：v2 在飞 18.2 天、零人类回帖、树未动 ⇒ 12-09 第二封 ping **按期，无需提前，不可取消**。

### 3. M1-U6 `q6v5_pas` dtbfw
```
$ curl -sSL "https://patchwork.kernel.org/api/1.2/patches/?project=linux-remoteproc&msgid=20261027132944.242550-1-xiaqinghuan%40mail.ustc.edu.cn"
"id":14918444 … "state":"new" "date":"2026-10-27T13:29:44"
$ .../patches/14918444/comments/ → 1 条，date 2026-12-04T06:30:24（我方自 ping）
$ curl -sSL "$B/next/linux-next.git/plain/drivers/remoteproc/qcom_q6v5_pas.c?h=master" | grep -c 'release_firmware(dtb_firmware)' → 0
```
**判定**：state 仍 `new`、末动作 = 我方 12-04 自 ping（1 天前）、树无 marker ⇒ 12-09 起**正式维护者 ping 按期**（audit #22 要求不无跟踪），**无需提前**（刚自 ping 过，48 h 内再催属噪声）。

### 4. camss v2（linuxtv）
```
$ curl -sSL "https://patchwork.linuxtv.org/api/1.2/series/32920/" → received_all True, patches [168136,168139]
$ curl -sSL "https://patchwork.linuxtv.org/api/1.2/patches/168136/" → "state":"new"
$ curl -sSL "https://patchwork.linuxtv.org/api/1.2/patches/168139/" → "state":"new"
$ .../patches/168139/comments/ 末条 date 2026-12-03T14:37:49（我方逐条回 Loic）
$ curl -sSL "$B/next/linux-next.git/plain/drivers/media/platform/qcom/camss/camss-csid.c?h=master" | grep -c 'disable_clocks:' → 0
```
**判定**：两枚仍 `new`、未进树；我方 12-03 回复后 Loic 未动（2.1 天）⇒ 12-09 若仍无回信再 ping，**按期、无需提前、不可取消**。

## §2 总判定
**四项 12-09 动作全部维持原计划：不提前、不取消**。共同依据 = 本轮 0 新人类信号（lore 三线程末封全为我方、patchwork 零新评论）+ 树内 marker 全 0（四项均未合入 L1/L3，L3 快照 `-next-20261204`）。唯一会触发「提前」的条件（维护者树已取件 / 人类新意见）本轮均未出现。

## §3 只读声明
本轮未回复、未发送、未推 patchwork state、未改台账；全部读数为 GET 型 API/curl。
