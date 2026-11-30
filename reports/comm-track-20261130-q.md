# D10 通信跟踪 · q 轮（窗口 `2026-11-30T12:50Z → 14:05Z`，≈75 min）

> **纪律**：本轮**只读**。未 POST/PUT、未发信、未回帖、未评论、未改上游状态、未动仓库其他文件。
> 上一轮基线 = `reports/comm-track-20261130-p.md`（其末次读数 `12:50Z`）；更早 = `reports/comm-track-20261130-o.md`。
> **时钟**：`date -u` = `2026-11-30T14:04:45Z`（本地 CST 22:04）；末次读数 `14:05Z`。
> **凭据**（只取不打印）：`secret-tool` GNOME = 55 B / fd.o = 55 B / salsa = 54 B，**keyring 本轮未锁**（与 p 轮同值）。

---

## 结论（数字）

- **真增量 4 条**：**人类入库消息 1 条**（`guidog` 在 `stevia#127` 的重话，`13:51:58Z`，**需我方回**）＋ **我方侧状态变更 3 条**（`stevia!344` 关闭 `13:24:09Z`、`stevia#127` 回帖 `13:24:18Z`、`phosh!2005` rebase 推 `13:25:19Z`）＋ 我方外发 1 封（wayland-devel 13:32:07Z，**p 轮 §7-① 的执行**，不计入「入库增量」）。
- **零增量项 8 个面**：fd.o `#343`（**`agx` 未 ack**，仍是 6 条 note）、patchwork 10 个在飞系列（**0 条新评论**）、phoc`!829` / p-m-s`#143` / gmobile`!131`、salsa `#61`、`mobian1/droid-juicer !46`、GitHub `droidloom #79/#69`、lore dwc3 v17 线程。
- **环境读数 3 条（不是"增量消息"，但台账要更）**：mainline **`7.4-rc5`（v7.4-rc5 tag 存在，p 轮记 rc4）**；linux-next 最新 tag 仍 **`next-20261127`**（`Makefile` = `7.4.0-rc4`）；**patchwork.kernel.org 通道恢复**（p 轮 Anubis 全挡，本轮 JSON 200）⇒ 首次拿到 10 系列的 `state`，并发现 **pstore `M11` 两枚 patch 的 `state` 已变 `handled-elsewhere`**（内容级**未进树**）。

---

## 逐项表格（项 / 读数 / 是否真增量 / 需谁动作）

### 1. 邮件 INBOX（USTC + Outlook）

**命令**：`python3 ~/.local/bin/read-mail-ustc.py --days 1 --limit 40` ＋ IMAP `SELECT/SEARCH ALL`（`BODY.PEEK`，只读）＋ `sh scripts/read-mail-outlook.sh --days 1 --mailbox all`。

| 读数 | 值（`14:04Z`） | p 轮基线 | 差 |
|---|---|---|---|
| USTC `INBOX` 总数 / 天花板 UID | **10528 / 10528** | 10527 / 10527 | **+1** |
| USTC `"Junk E-mail"` 总数 / 天花板 | **253 / 253** | 253 | 0 |
| USTC `"Sent Items"` 总数 / 天花板 | **414 / 414** | （p 未记 max；404–409 已在） | +5（410–414） |
| Outlook `inbox` 首条 | **`4949` 21:51**（本地）＝ `13:51Z` `Guido Günther (@guidog)` `Re: Stevia … (#127)` | 4942 19:01 npm | **+1 真人类** |
| 退信（`MAILER-DAEMON`/`Undelivered`） | 0 | 0 | 0 |

- 窗口内新增 1 封 `INBOX 10528`：**我方自己**的 wayland-devel 帖（`Mon, 30 Nov 2026 21:32:07 +0800` = `13:32:07Z`，`Re: Back / navigation intent…`）——**是回显/自副本，不是新人信**。
- `10524`–`10527`（libcamera 第三方互评，p 轮已判「与我方 0 关系」）本轮**无后续**。
- **真增量 = 1**（= Outlook `4949` = GitLab `stevia#127` 那条，见 §4）。**需谁动作：我方**。

### 2. patchwork 在飞系列（REST，默认 curl UA `pi-comm-track/1.0`）

**命令**：`curl -s --noproxy '*' -A 'pi-comm-track/1.0 (read-only)' https://patchwork.kernel.org/api/1.2/series/?submitter=xiaqinghuan@mail.ustc.edu.cn&per_page=100`（163 个系列，逐页翻完）→ 逐个 `series/<id>/` ＋ `patches/<id>/` ＋ `patches/<id>/comments/`。

| 对象 | series id | patch `state` / `check` | 评论数 | 与 p 轮比 | 真增量 |
|---|---|---|---|---|---|
| **A2 battmgr v3** | 1225623 (arm-msm) / 1225626 (linux-pm) | `new` / `pending`（15033864、15033869） | **0** | — | **零** |
| **P3 dpu gamma v2** | 1213425 (dri-devel) / 1213428 | `new` / `pending`（14991578，`archived=True`） | 1（**我方 11-29 的 ping**，`00:39:11Z`） | 同 | **零** |
| **M1-U6 q6v5_pas dtbfw v1** | 1194634 (remoteproc) / 1194636 | `new` / `pending`（14918444） | **0** | — | **零**（静默 34.0 天） |
| **M4-c camss CSID v2** | 1197609 (`linux-media`) / 1197611 | `new` / `pending`（14928873、14928872） | 1（14928872 上 **Loic Poulain `2026-11-02`**，旧） | 同 | **零**（静默 30.4 天） |
| **dwc3 v17** | 1226128 (usb) / 1226130 / 1226141 | `new` / `pending` ×3 | **0** | — | **零** |
| **elden DTS v10** | 1222902 (arm-msm) / 1222910 (dt) | `new` / `pending` ×2 | **0** | — | **零** |
| **aw86927 v4** | 1220354 (input) / 1220359 | `new` / `pending` ×6 | **0** | — | **零**（静默 6.4 天） |
| **pstore M11** | 1212262 (arm-msm) | **`handled-elsewhere`** / `pending`（14986696、14986697） | **0** | **基线未知**（p 轮被 Anubis 挡，无读数） | **状态变更，来源不明**（见 §5-③） |
| **M10 adsp nonsecure v3** | 1207873 (arm-msm) | `new` / `pending`（14971025） | 2（**都是我方**：`11-24T15:15:33Z` 正文、`11-25T02:23:28Z` 退信补发） | 同 | **零** |
| **coresight v2 A（ctcu/tpda）** | 1224498 (arm-kernel) | `new` / `pending` ×2（14929973/4） | **0** | — | **零** |

**内容级判据**（不看 `commit_ref`；torvalds = `git.kernel.org/.../torvalds/linux.git/plain/<path>`，linux-next = `.../next/linux-next.git/plain/<path>`）：

| 系列 | 目标文件 | torvalds（master；`?h=v7.4-rc5` 复核 elden） | linux-next (`next-20261127`) | 判定 |
|---|---|---|---|---|
| A2 battmgr | `qcom_battmgr.c` | 51204 B，`8750` 命中 **0** | 56351 B，`8750` **0** | 未进树 |
| P3 dpu gamma | `dpu1/dpu_crtc.c` | 54528 B，`blob->length` **0** | 54528 B，**0** | 未进树 |
| M1-U6 pas | `qcom_q6v5_pas.c` | 52404 B，`dtb_firmware` 31 / `release_firmware` 1 | 52857 B，同 | 未进树（成员仍在） |
| M4-c camss | `camss-csid.c` | 32305 B，`put_parent` **0** | 32305 B，**0** | 未进树 |
| dwc3 v17 | `dwc3/core.c` / `snps,dwc3.yaml` | 75195 B，`mux-control` **0**；yaml 2517 B，`mux-controls` **0** | 同 / yaml 2533 B，**0** | 未进树 |
| elden DTS v10 | `sm8750-lenovo-elden.dts` | **HTTP 404**（master 与 `?h=v7.4-rc5` 均 404） | **404** | 未进树 |
| aw86927 v4 | `input/misc/aw86927.c` | 24592 B，`AW86937` **0** | 24621 B，**0** | 未进树 |
| pstore M11 | `fs/pstore/ram.c` | 26504 B，`initrd`/`overlap` **0/0** | 26504 B，**0/0** | 未进树（与 `handled-elsewhere` 冲突，见 §5-③） |
| M10 adsp | `sm8750.dtsi` | 173261 B，`fastrpc` 23 且**节点内无 `non-secure` 属性**（逐行读了 2570–2626） | 173489 B，同 | 未进树 |
| coresight v2 A | `coresight-ctcu-core.c` / `coresight-tpda.c` | 8198/15628 B，`MODULE_DEVICE_TABLE` **0/0** | 8518/15672 B，**0/0** | 未进树 |

### 3. fd.o `wayland-protocols#343`（`--noproxy '*'`，fd.o PAT）

**命令**：`curl -s --noproxy '*' -H "PRIVATE-TOKEN: $FDO" .../issues/343`（+ `/notes?sort=asc&per_page=50`）。

- 读数：**HTTP 200 / 4882 B**；`state=opened`；`updated_at=2026-11-30T12:29:23.669Z`；`user_notes_count=6`；notes 端点 **200**，仍 6 条（`3817974 orowith2os` / `3818137` / `3818229` / `3818251 agx` / `3818255 agx` / `3818950 我方`）。
- **真增量：零**。`agx` 自 `07:53:51Z` 起**无新帖、无 ack**；我方 `12:29:23Z` 的收敛帖（"I'll write the XML after your ack"）**仍无人接**，现龄 **95 min**。
- **需谁动作：`agx`（等 ack）**。我方不宜催（p 轮口径）。

### 4. GNOME `World/Phosh/*`（经 `-x http://127.0.0.1:7890`；5 个项目 GET 全 **200**：phosh 4891 B / phoc 4451 / stevia 4153 / gmobile 4081 / p-m-s 4328；**406 未出现**）

| 对象 | 读数 | p 轮基线 | 真增量 |
|---|---|---|---|
| **phosh `!2005`** | `opened`；`updated_at=13:25:19.296Z`；**notes=4（无新 note）**；`dms=unchecked`；`sha=1cee9e7e`；**commits 从 21 → 1**（= rebase 到最新 main 后只剩本体 1 枚，commit 时间 `21:25:06 +0800` = `13:25:06Z`）；pipeline **#1155875 `manual`**（未跑），上一次 `#1152598 success`（`5300355a`） | `11:56:56Z` / 4 / `discussions_not_resolved` / sha `5300355a` | **有（我方 push，非维护者）** |
| **stevia `!344`** | **`state=closed`**，`updated_at=13:24:09.980Z`，notes 6（+1 = 我方 `2951812 @13:24:06Z` "Closing this in favour of stevia#127…" ＋ system `2951814` "mentioned in issue #127"） | `opened` / `need_rebase` / 5 | **有（我方关闭）** |
| **stevia `#127`**（旧 issue） | `updated_at=13:51:58.672Z`，notes **+2**：① 我方 `2951813 @13:24:18Z`（问"修该落在 stevia 还是别处"）；② **`guidog 2951869 @13:51:58Z`** ★ | `13:24:18` 前无 | **★有（人类）** |
| **p-m-s `#143`** | `opened`，`12:18:39.597Z`，notes **0** | 同 | **零**（现龄 1.8 h） |
| **phoc `!829`** | `opened`，`11-28T09:42:08Z`，notes 2，`dms=draft_status` | 同 | **零** |
| **gmobile `!131`** | `opened`，`01:29:59Z`，notes 2，`dms=mergeable`，sha `4865aa8d` | 同 | **零** |
| phoc `#125` / stevia `#127` 之外 | `#125` notes 13、未变 | — | 零 |

**`guidog` 在 `#127` 的原话（`note 2951869`，逐字，只截断）**：

> "> Is this fix at home in stevia, or is the right place elsewhere?
> Idk since I'm still unclear why you end up in this situation but lead us down the completely wrong path (see what it claimed initially at …#reproduce-v0590-… which clearly does not reproduce the problem) by claiming it happens always so please be more careful and check yourself in the future.
> I'd suggest the following: trace the Wayland messages exchanged between app and compositor and compositor and OSK and build a **minimal** test client that reproduces it. It should be as simple as `entry.py` in the end.
> See how `entry.py` has the input-method enabled and everything works just fine: …(pos-input-method-DEBUG: `IM active: 1`)"

**判读（interpretation，非源文）**：这是第二次方法论级批评（p 轮 `!2013` 那次是"human-in-the-loop / 少噪音"，这次是"claim 不实 + 自己去 trace"）。**他没有给"该放哪"的答案**，也没关 `#127`；`#127` 的现状 = 我方的 repro 描述被其指名证伪。

**组聚合**（`updated_after=2026-11-30T12:50:00Z`）：MR 4 条 = `stevia!346`（guidog `13:52:10Z` "input-surface: Fix typo"，第三方）、`phosh!2014`（linusw `13:17:01Z`）、`stevia!344`（closed 我方）、`phosh!2005`（我方 push）；issue 1 条 = `stevia#127`。**除上述外全为第三方，与我方待办无关。**

### 5. Mobian（`gitlab.com/mobian1/*` ＋ salsa `qcom-linux` 88694）

| 面 | 读数 | 真增量 |
|---|---|---|
| salsa `Mobian-team/devices/kernels/qcom-linux` `#61` | `GET projects/88694/issues/61` **200 / 4297 B**：`opened`、`updated_at=2026-11-30T03:11:32.250Z`、`user_notes_count=1`（只有我方 `839158`） | **零**（现龄 11 h，无人回） |
| salsa 上游分支 | `branches?search=sm8750` ⇒ **0 条**（上游仍无 `mobian-sm8750-*`；`#61` 问的就是这个） | 零 |
| salsa 上游 pipelines（最新 5） | `1226521 failed mobian-sc7280-6.18 13:22:34Z`、`1226487 failed mobian-sdm845-6.18 12:24:02Z`、`1226455 success mobian-sm6350-6.12 11:21:45Z`、`1226399 success sdm670-6.12`、`1226366 success sc7280-6.12` | 与 sm8750 无关（**全是别人的 SoC 定时构建**） |
| **我方 fork** `xuqianhui/qcom-linux`（**120653**） | 分支 `mobian-sm8750-7.2` 头 `48bccc69`（`11-30T11:09:11+08` = `03:09Z`）；pipeline **1226187 `failed`**（`03:13:37Z`），唯一 job `generate-foreign-ci` = **`success`** ⇒ 失败在**下游 child（Debian CI）**，非本 job | **零（无新事件，属 03:1xZ 旧账）** |
| `gitlab.com/mobian1/droid-juicer`（41929225） | `merge_requests?state=opened` ⇒ 6 条；我方 **`!46`** `2026-11-23T11:10:29Z`、`notes 0` | **零**（7.1 天） |
| `mobian1` 组项目 `last_activity_at` | droid-juicer `2026-11-21T09:31:15Z`（其余更旧） | 零 |

### 6. lore（**默认 curl UA**，`/all/<cover-mid>/t.mbox.gz`）

**命令**：`curl -s --noproxy '*' https://lore.kernel.org/all/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz`。

- **HTTP 200 / 28060 B / `application/gzip`**（`file` 认出 gzip）→ 解出 **5 封**：我方 4 封（`v17 0/3`＋`1/3`＋`2/3`＋`3/3`，`09:26:00–09:26:03 +0800`）＋ **`sashiko-bot@kernel.org` `01:35:30Z`**（`Re: [PATCH v17 0/3]`）。
- **真增量：零** —— `01:35:30Z` 之后**该线程无新封**（静默 12.5 h），与 p 轮邮箱侧推断一致（**p 轮的「lore 不可用」本轮已解除**：默认 UA 通，Anubis 属浏览器 UA 陷阱）。
- 附带复核：我方 wayland-devel 回信 `<179604552716.3138881.13356503855686901493@mail.ustc.edu.cn>`（`13:32:07Z`，`To: agx@sigxcpu.org`，`Cc: wayland-devel@…`，**`In-Reply-To` 为空**）——wayland-devel **不在 lore**，归档面另算（见 §5-①）。

### 7. mainline / linux-next 版本号（现查）

```
curl -s --noproxy '*' https://raw.githubusercontent.com/torvalds/linux/master/Makefile | head -6
# → VERSION=7 PATCHLEVEL=4 SUBLEVEL=0 EXTRAVERSION=-rc5  NAME="Baby Opossum Posse"
curl -s --noproxy '*' 'https://git.kernel.org/.../torvalds/linux.git/plain/Makefile?h=v7.4-rc5'  → -rc5（对照 ?h=v7.4-rc4 → -rc4）
curl -s --noproxy '*' 'https://git.kernel.org/.../next/linux-next.git/plain/Makefile'           → 7.4.0-rc4
refs/tags(linux-next) → 最新 next-20261127（无 20261128/29/30）
```
- **mainline = `7.4.0-rc5`**（p/o 轮记 rc4 ⇒ **rc5 已出**，`v7.4-rc5` tag 存在且其 `Makefile` 逐字为 rc5）。**linux-next 最新仍 `next-20261127`**（`7.4.0-rc4` 基线，11-30 的 next 未发）。

### 8. GitHub（`gh`，**需 HTTP(S)_PROXY=127.0.0.1:7890，直连 TLS handshake timeout**）

| 对象 | 读数 | 真增量 |
|---|---|---|
| `denialwm/droidloom#79` | `open`、`updated_at=2026-11-30T01:12:14Z`、`comments=1`（我方）、标题 `Rotation (host transform change) stretches …` | **零** |
| `denialwm/droidloom#69` | `open`、`updated_at=2026-11-28T01:55:36Z`、`comments=0` | **零**（2.5 天） |
| `gh api user` | `xiaquwan1001`（登录态有效） | — |

### 9. 三个 PAT 活性（只读 GET 轻量端点，token 未打印）

| 面 | 端点 | 结果 |
|---|---|---|
| fd.o | `issues/343` | **200**（4882 B） |
| GNOME | `projects/{16747,16763,19269,22559,21486}` | **200 ×5**（406 未复现） |
| salsa | `projects/88694/issues/61`、`projects/120653/pipelines` | **200 / 200** |

⇒ **三个 PAT 全有效（3/3 200）**。

---

## 诚实缺口

1. **wayland-devel 归档不可证实（新缺口）**：官方 pipermail `https://lists.freedesktop.org/archives/wayland-devel/` 索引**只到 `2025-May`**，`2025-June`、`2026-November` 均 **HTTP 404**（页面 76 KB，无 2026 条目）⇒ 我方 `13:32:07Z` 那封**无法用官方归档核对**。旁证两条：① `mail-archive.com` 镜像该线程只列 `msg44510`（我方原帖）＋`msg44511`（Guido `07:01Z`），**未见我方 13:32Z 回信**（可能索引延迟）；② USTC `INBOX 10528` 有同封副本（`21:32:07 +0800`），但**分不清是列表回显还是 Coremail 自副本**。⇒ 「已投递」只到「SMTP 已收 + 收件人/抄送正确」这一步，**归档证据缺**。
2. **`In-Reply-To` 为空**：该回信（Sent Items 414 头）**没有 `In-Reply-To`**，只有 `Subject: Re:` ⇒ 邮件线程在 agx 侧会断成新线程（不影响送达，影响他归档阅读）。这是**我方发信工具的已知行为**（p/o 轮同类），本轮只记录。
3. **pstore `M11` 的 `handled-elsewhere` 无法取证**：patchwork **不暴露 state 变更事件/时刻**；两枚 patch **0 评论**、`delegate=None`、`tags={}`；而 `fs/pstore/ram.c` 在 torvalds 与 next **均 0 命中 `initrd`/`overlap`** ⇒ 「标为已在他处处理」与「内容级未进树」**并存**，本轮**无法判定**是维护者手工置位、还是 patchwork 的重复检测。**基线也缺**（p 轮被 Anubis 全挡，无上一读数）。
4. **GNOME 406 未探直连**：本轮一律走 `7890`（按 j 轮口径），**没有**再测 `--noproxy '*'` 直连是否仍 406 ⇒ 不知道 406 是否已消失（不影响结论）。
5. **salsa fork CI 失败原因未展开**：`1226187` 只有一个 job `generate-foreign-ci`（`success`），整体 `failed`；下游 child pipeline 的失败 job **未查**（本轮只判「无新事件」）。
6. **GitHub 必须走代理**：直连 `api.github.com` **TLS handshake timeout**（两种 `gh` 调用都失败），加 `HTTPS_PROXY=http://127.0.0.1:7890` 才通 ⇒ 「gh 不可达」在本环境**默认成立**，以后一律带代理。
7. **git.kernel.org cgit 的 `plain/<path>` 无 `?h=` 时给的是缓存值**：首读 `Makefile` 得 `-rc4`，而 `?h=v7.4-rc5`/`?h=v7.4-rc4` 才各自正确；`raw.githubusercontent.com` 首读 `-rc5`、复读（带 cache-buster）**空响应**（疑似限流）⇒ 版本号结论以 **`refs/tags` + `?h=<tag>` 双证据**为准。
8. **本轮 3 条我方侧写入的来源不可区分**：`13:24:06Z` 关 `!344`、`13:24:18Z` 回 `#127`、`13:25:19Z` 推 `phosh!2005`——本 lane 只读，**只能是用户 Web UI 或父代理**，服务器侧无法区分操作者。
9. **未复核**：`TASKS/NEXT.md` / `TASKS/dim/D10.md` 本轮未读、未改（按题面「只记录不改」）。

---

## 建议动作（≤5 行；★ = 需用户人工把关）

1. **★回 `stevia#127` 给 `guidog`（最高优先）**：先**明确承认** `#127` 里"always happens"的 repro 描述**不成立**并改正（他指名链接了那段），再按他的要求给出 **Wayland 消息 trace（app↔compositor↔OSK）+ 最小复现客户端**，**不要**再讨论"该放 stevia 还是 p-m-s"；保持 5–8 行、无 AI 长段落。**需要用户过一眼语气与"承认错误"的措辞**（第二次方法论批评，再错会掉信誉）。
2. **`phosh!2005` 的 rebase 后要跑 pipeline**：现 `dms=unchecked` 且 pipeline `#1155875` 是 **manual**（未跑）⇒ 需人手动触发/或确认自动重跑，否则维护者看到的是"unchecked"。
3. **pstore `M11` 的 `handled-elsewhere` 要查清再动**（★用户裁决）：内容级未进树、0 评论 ⇒ 建议下一轮用 lore（现已通）读该线程末封 + 查 Kees Cook 树/b4 状态，**不要**凭这个状态就重投。
4. **`A2`/`P3`/`M1-U6`/`M4-c` 到 `2026-12-09` 统一判**：本轮全部 0 评论、未进树，与 p 轮口径一致 ⇒ 现在**不动**。
5. **`TASKS/NEXT.md` 建议行（不改文件）**：把 D10 本轮的「patchwork 通道恢复（默认 UA）+ pstore `handled-elsewhere` 待查 + wayland-devel 归档面缺失」三条挂到 D10 小节；`stevia#127` 记为**我方欠一封实质回复**。

---

### 附：本轮命令 → 端点对照（可复现）

```
date -u                                                          # 2026-11-30T14:04:45Z
python3 ~/.local/bin/read-mail-ustc.py --days 1 --limit 40       # INBOX 22 封 / Junk 19 / Sent 12（SINCE 29-Nov）
IMAP SELECT+SEARCH ALL                                           # INBOX 10528 / Junk 253 / Sent 414
IMAP FETCH "Sent Items" 414 (BODY.PEEK[HEADER])                  # wayland-devel 回信 MID/To/Cc/无 In-Reply-To
sh scripts/read-mail-outlook.sh --days 1 --mailbox all           # inbox 4949 / junk 161 / sent 91
curl -s --noproxy '*' -A 'pi-comm-track/1.0 (read-only)' \
  'https://patchwork.kernel.org/api/1.2/series/?submitter=xiaqinghuan@mail.ustc.edu.cn&per_page=100&page=1..2'   # 163 系列
curl … /api/1.2/series/{1225623,1225626,1213425,1194634,1197609,1226128,1222902,1220354,1212262,1207873,1224498}/
curl … /api/1.2/patches/{15033864,…,14986696}/  (+/comments/)
curl -s --noproxy '*' -H "PRIVATE-TOKEN: $FDO"   gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343(+ /notes?sort=asc&per_page=50)
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $GNOME"  gitlab.gnome.org/api/v4/projects/{16747,16763,19269,22559,21486}
curl … /projects/{16747/merge_requests/2005,19269/merge_requests/344,21486/issues/143,16763/merge_requests/829,22559/merge_requests/131}(+ /notes)
curl … /projects/19269/issues/127/notes?sort=asc  /  /projects/19269/issues/127/notes/2951869
curl … /projects/16747/merge_requests/2005/{commits,pipelines}
curl … /groups/World%2FPhosh/{merge_requests,issues}?updated_after=2026-11-30T12:50:00Z&state=all
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $SALSA" salsa.debian.org/api/v4/projects/88694/{issues/61,repository/branches?search=sm8750,pipelines}
curl … /projects/120653/{repository/branches?search=sm8750,pipelines,pipelines/1226187/jobs}
curl -s --noproxy '*' gitlab.com/api/v4/projects/41929225/merge_requests?state=opened
curl -s --noproxy '*' https://lore.kernel.org/all/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz   # 200 / 28060 B gzip / 5 封
HTTPS_PROXY=http://127.0.0.1:7890 gh api repos/denialwm/droidloom/issues/{79,69}
curl -s --noproxy '*' 'https://git.kernel.org/pub/scm/linux/kernel/git/{torvalds,next}/linux{,-next}.git/plain/<path>[?h=v7.4-rc5]'
# 失败面留证：
curl -s --noproxy '*' https://lists.freedesktop.org/archives/wayland-devel/2026-November/{,index.html}   # 404 / 268 B ×2
gh api repos/…（无代理）                                          # net/http: TLS handshake timeout
```

收尾: 报告 = `reports/comm-track-20261130-q.md`；真增量 **4 条**（人类入库 1 + 我方状态变更 3，另我方外发 1 封不计入），零增量面 8 个。
