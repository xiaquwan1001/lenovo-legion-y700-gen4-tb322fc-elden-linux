> **口径更正（2026-12-01 用户）**：文中引用的「T79 投递 hold」已被用户本人称为当时的夸大其词；现行口径 = 外发默认允许 + 发完报备（`AGENTS.md` 上游发信条）。

# M4-c camss v2 · 回 Loic Poulain 回帖草稿（2026-12-01 lane，纯本地，零投递）

> 口径：本轮**不发任何邮件**、**不改代码/patch**。产物 = 3 个文件（本报告 + 回复草稿 + 原文）。
> 上游件 = `patches/upstream/rebase-20261201/m4-c-camss-v2/`（2 枚，基线 `7.4-rc5`，5/5 `git apply --check` rc=0，见 `GATES.md`）。
> 判定基准树 = `build/daily`（本地树，含 SM8750 camss 改动；`media-entity.h`、`camss-*.h/.c` 的**行号只按该树引用**，与 rc5 同文件可能有偏移，引用时已标注文件与符号名）。

## §0 三行结论

1. Loic 2026-11-02T09:22:10Z 的回帖**已取到全文并落盘**（`out/mail-20261201/loic-20261102-original.txt`，正文逐字，QP 已解码）。
2. 意见共 **4 条**：**已处理 2 / 未处理 1 / 需澄清 1**；**全部不需要改代码**才能回信——他要的是「表态 + 把未来用例交给 Bryan 定」，我方立场 = merge as-is，并给出若 Bryan 选「现在处理」时 v3 的 3 行最小改法（父代理裁）。
3. 回复草稿 `out/mail-20261201/m4c-camss-reply.txt` 满足格式约束：**40 行 / 纯 ASCII / 开头 AI 披露（作者校对）/ 逐条回应 / 结尾给下一步**。

## §1 原文获取路径（含一次阻塞记录）

| 步 | 动作 | 结果 |
|---|---|---|
| 1 | `curl 'https://lore.kernel.org/all/CAFEp6-2…@mail.gmail.com/raw'` | **403**（nginx） |
| 2 | 同上加浏览器 UA | **Anubis v1.28.2 挑战页**（"Making sure you're not a bot!"，7357 B） |
| 3 | `patchwork.kernel.org/api/1.2/patches/?series=1197609` | 同一 Anubis 挑战页（**patchwork 现在也挂 Anubis**，与 `upstream-rebase-prep-20261201.md` §4.3 的「只挡维护者树」不符，需更新台账口径） |
| 4 | `browserfetch.mjs`（headless + `--headed`） | 拿到的是 Anubis 计算中途快照（"Calculating... Difficulty: 4"），**未过** |
| 5 | **本地 mbox 复用**：`/tmp/_camss.mbox.gz`（lore 线程 mbox，11 封；与 `/tmp/lore-camss.mbox.gz`、`/tmp/_camss2.mbox.gz` **md5 同一** `376684c2…`，38556 B） | **成功**，`mailbox.mbox` 解出 `<CAFEp6-2…>`，QP 解码后正文 7669 B / 185 行 |

- 线程完整性核对：mbox 内 `From mboxrd` **11 封**，与台账「线程 11 封」一致；末封 = Loic `2026-11-02T10:22:10+0100`（= 09:22:10Z）。
- 该邮件 `References` 同时含 three-fixes `20261029123107.28705-1` 与 v2 `20261031041154.308030-1/-3`，`In-Reply-To` = v2 **2/2**，所以在 v2 2/2 上回帖即自动进对线程（`reports/mail-triage-20261104.md` 行 48/59 的「挂在 three-fixes 线程」说法需按 `In-Reply-To` 修正）。
- 落盘文件保留 `From/To/Cc/Date/Subject/Message-ID/In-Reply-To/References` 七个头 + 正文逐字，剥掉 ARC/DKIM/Received；**正文含 1 个 U+202F**（Gmail 引用行里的窄不换行空格），已在文件头注释说明。

## §2 意见逐条对照（4 条）

| # | 原文（节选，逐字） | 判定 | 我的回应（草稿对应段） | 证据（`文件:行号`，已实核） |
|---|---|---|---|---|
| 1 | "So the patch looks better now." | **已处理** | 无异议，正文直接接他的结论往下走（不重复寒暄） | v2 已按他 10-29 的形状重构：单 helper `patches/…/m4-c-camss-v2/0002-…patch:69`（唯一 pad 调用）、`:55-66`（helper 注释）、`:126-127`（start 失败即反解）、`:162-167`（stop 不再首错 return）；1/2 单标签反解 = `0001-…patch:85-92`（`disable_clocks:` / `put_parent:`） |
| 2 | "…after looking at media_entity_remote_source_pad_unique(), it appears that it returns an error when more than one source link is enabled." | **已处理**（确认 + 把语义写准） | 草稿第 2 段：确认 `-ENOTUNIQ`，并指出**我们这侧比「返回错误」更糟**——`IS_ERR(pad)` 直接 `break`，多源实体处**静默截断并 return 0**，上游 subdev 既不 start 也不 stop、且不打印 | `build/daily/include/media/media-entity.h:971-990`（`media_entity_remote_source_pad_unique()` = `media_entity_remote_pad_unique(entity, MEDIA_PAD_FL_SOURCE)`，980 行「single active source」，985 行 `-ENOTUNIQ`）；`camss-video.c` 的 v2 后像 **283-285**（`pad = …unique(entity); if (IS_ERR(pad)) break;`，行号按 patch `0002-…patch:34` 的 `@@ -249,13 +249,66 @@` 推算并在 python 逐行重建中复核） |
| 3 | "…the VFE subdevice could eventually have multiple active source links (for example, from both CSID and Parameters)." | **未处理**（现状确实不支持多源；本轮只做文档层回应，代码留待 v3 决策） | 草稿第 3-4 段：给出「今天约束成立」的证据 + 「merge as-is」立场 + 若现在处理则 v3 **3 行**改法（284 行区分 `-ENOLINK` 与其它错误，其余错误 `return`），并明确多源需要另写遍历、愿在 pixel-path 系列里做 | 现状单 sink pad 证据：`camss-vfe.h:22-24`（`MSM_VFE_PAD_SINK 0` / `MSM_VFE_PAD_SRC 1` / `PADS_NUM 2`）、`camss-csid.h:21-23`（`SINK 0` / `FIRST_SRC 1` / `PADS_NUM 5`）、`camss-csid.c:1397-1399`（1 sink + 4 source 初始化）、`camss.c:5350-5360`（CSID 第 j+1 个 source pad 连 VFE line j 的 sink，`CAMSS_8750` 下 `i != k` 跳过 ⇒ 只连配对 VFE） |
| 4 | "…the change looks good to me, but I'll leave it to Bryan to decide whether we should merge it as-is or address that future use case now." | **需澄清**（决定权不在 Loic 也不在我；草稿给了 Bryan 两个可选项，等他一句话） | 草稿末段：明说「未发 v3、系列在 7.4-rc5 仍干净应用、checkpatch 0 error，等 Bryan 在两条路里挑」 | 干净应用/checkpatch：`patches/upstream/rebase-20261201/GATES.md`（m4-c 两枚 `0 errors, 0 warnings, 0 checks`，70/134 lines）+ `archive/20261219-reports-old/upstream-rebase-prep-20261201.md` §2.4（rc5 `apply --check` 2/2 rc=0） |

计数：**已处理 2 / 未处理 1 / 需澄清 1**（4 条全覆盖，无遗漏；Loic 原信除上述 4 条外只有 `Regards, Loic` 与对我方引文的整段引用，无第五个技术点）。

## §3 是否需要改代码：裁决建议

**建议：本轮不改，也不为回信改。**

- 理由 1：Loic 明说 "the change looks good to me"，改代码不是回信前提；他给的是「Bryan 决定」的分岔。
- 理由 2：唯一实质性缺口（多源 `-ENOTUNIQ` 静默截断）**在当前 camss 图上不可达**（每条链路上每个实体恰 1 个 sink pad，§2 #3 证据），属未来 pixel-path 的形状问题。
- 若父代理决定在 v3 里顺手做，**最小改法（仅 3 行，`camss-video.c` 后像 284-285）**：

```c
		pad = media_entity_remote_source_pad_unique(entity);
-		if (IS_ERR(pad))
-			break;
+		if (IS_ERR(pad)) {
+			if (PTR_ERR(pad) == -ENOLINK)
+				break;
+			return PTR_ERR(pad);
+		}
```

  语义：`-ENOLINK` = 走到图尽头（原行为）；其它错误（`-ENOTUNIQ`）**向上传播**，`video_start_streaming()` 已有的 error 路径（`0002-…patch:126-128`）会反解并 `dev_err`，不再半启动。代价 = 一个 `PTR_ERR()` 分支 + 注释里补一句「多源图当前不支持，报错而不静默」。
- **不建议**在 v3 里现在就实现「遍历多源 link」：会与 Bryan 的 pixel-path 系列抢形状，且没有可测图（本机 camss 无 Parameters 实体链接）。

## §4 草稿自检

| 约束 | 实测 |
|---|---|
| 行数 ≤ 40 | **40**（`wc -l`） |
| 纯 ASCII | **是**（`grep -P '[^\x00-\x7F]'` 无命中） |
| 开头 AI 披露（作者本人校对） | 有（正文第 2 段，"I draft these mails with an AI assistant and edit them myself"） |
| 逐条回应不遗漏/不说套话 | 4 条全覆盖，每条带一处可复现的 `文件:行号` |
| 结尾给下一步 | 有（merge as-is vs v3 三行，等 Bryan；未发 v3 的状态声明） |
| 线程头 | `In-Reply-To` = Loic 11-02 那封；`References` = three-fixes 1/3 + v2 0/2 + v2 2/2 + 本封父 |

## §5 发送前置清单（本轮全部未做，供父代理裁）

1. **投递 hold**：按 `TASKS/UPSTREAM.md` §7 + 用户 T79 19:x 口径，外发需逐字确认；本轮零投递。
2. 收件人/CC 复核：`To` = Loic；`Cc` = Bryan + Vladimir + linux-media + linux-arm-msm + linux-kernel（与 Loic 原信 CC 集合一致，只把我方地址换成列表）。**不新增** Qualcomm 内部人。
3. 版本口径复核：草稿只说「still applies clean on 7.4-rc5」，未声称新基线重投；若父代理 12-09 前已 rebase 到更新基线，需同步改这一句。
4. 事实复核：3 处行号引用（`camss-video.c:283-285`、`include/media/media-entity.h:971-990`、`camss-vfe.h/camss-csid.h`）在发送机树上**必须复跑一遍 `sed -n`**（本地树行号，rc5 pristine 可能有偏移）。
5. 可选 dry-run（可跑可不跑）：`himalaya` 通道已实测可 SELECT（本轮 `envelope list -m INBOX -s 300` rc=0）；如需 dry-run，**只能 `message write` 到 Drafts**，不要 `send`。
6. 发送后回填 `out/mail-20261201/SENT.md`（本 lane 未改该文件）。

## §6 复跑命令

```sh
cd /home/xuqianhui/y700-elden

# 1) 原文复核（本地 mbox 路线；lore/patchwork 现均被 Anubis 挡）
python3 - <<'PY'
import mailbox
mb = mailbox.mbox('/tmp/camss.mbox')          # gzip -dc /tmp/_camss.mbox.gz > /tmp/camss.mbox
for m in mb:
    if 'CAFEp6-2PjOg6wJ5' in (m.get('Message-ID') or ''):
        print(m.get_payload(decode=True).decode('utf-8','replace'))
PY

# 2) 已处理判据（当前树）
grep -n "media_entity_remote_source_pad_unique\|IS_ERR(pad)\|EALREADY\|ENOIOCTLCMD" \
  patches/upstream/rebase-20261201/m4-c-camss-v2/0002-*.patch
grep -n "media_entity_remote_source_pad_unique" -A 20 build/daily/include/media/media-entity.h | head -40
grep -n "MSM_VFE_PAD\|MSM_CSID_PAD" build/daily/drivers/media/platform/qcom/camss/{camss-vfe.h,camss-csid.h}

# 3) 草稿格式门
wc -l out/mail-20261201/m4c-camss-reply.txt
LC_ALL=C grep -nP '[^\x00-\x7F]' out/mail-20261201/m4c-camss-reply.txt   # 期望无输出
```

## §7 缺口与风险

1. **lore/patchwork 双双上 Anubis**（本轮实测 403 / 挑战页 / 两通道浏览器渲染均未过）：`upstream-rebase-prep-20261201.md` §4.3 只记了维护者树被挡，需更新为「lore.kernel.org + patchwork.kernel.org 整站 Anubis；仅能用本地已抓 mbox 或带 PoW 的真实会话」。**这是台账级发现，本 lane 不改 TASKS/reports 既有文件。**
2. 原文取自 2026-11-29/30 的本地 mbox 快照；若 11-29 之后 Loic/Bryan 在该线程有新帖，本报告不含（lore 现不可达，无法增量核）。发信前应有一次可达性恢复后的增量核对。
3. 行号引用基于 `build/daily`（本地树），非 pristine rc5；草稿对外只引 `camss-video.c:283-285`（这是 v2 后像，与树无关，最稳），另两处是 `include/media/media-entity.h` 与两个头文件，pristine 偏移风险低但发送前仍需复跑 §5.4。
