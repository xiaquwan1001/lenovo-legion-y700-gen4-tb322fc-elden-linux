# 机器人评审全扫 —— b 轮（2026-12-03，工具修复后复扫 + 覆盖缺口补核）

> 触发 = 用户 2026-12-02 起「每轮必做」项（`TASKS/UPSTREAM.md` D10 常设 lane），本轮为 a 轮
> （`reports/bot-review-sweep-20261203.md`）之后**父代理修过工具**的复扫。
> 本轮**只读**：未改 `patches/**`、未写 `versions/bot-review-handled.tsv`、未回任何机器人、未 commit/push、未上机/写设备。
> 取证环境：`patches/upstream` 现态（123 个目录 / 57 个含 `.patch`）、lore `t.mbox.gz`（PITFALLS #814）、
> pristine 代码树 `build/elden-tree`（`git log -1` = `aebb72744764 Linux 7.4-rc3`，工作区 clean）。

---

## 0. 结论摘要

| 项 | b 轮读数 | a 轮读数（对照） |
|---|---|---|
| ① `--self-test` | **24/24 PASS**，rc=0 | 22/22 PASS |
| ② 空缓存全扫 `--series-dir patches/upstream` | **rc=2**（扫描不完整，**无未处理评级**） | rc=3（1 条假红） |
| 目标 / 未核 / 机器人结论 | 57 / **34** / **56 条（未处理 0：H0 M0 L0）** | 57 / 34 / 57 条（未处理 1） |
| 数据来源 | `net=109`（全走网络，空缓存 ⇒ 无命中） | `net=109` |
| 台账 | 未给 `--done-ledger` ⇒ 自动认仓内 `versions/bot-review-handled.tsv`（60 行，已按工具约定只读） | 显式给 |
| ③ 官方扫描内待判 High/Medium | **0 条**（无可判项） | 0 条 |
| ③ 覆盖缺口补核出的**台账未登记**结论 | **21 条：6 High / 11 Medium / 4 Low**（4 个线程；逐条判定见 §4） | 手工补核 14 条（2H/5M/4L + 3M），判「已过期」 |
| 其中**仍需跟的活的 High** | **1 条**（m2 [High] `_dpu_crtc_get_gc_lut()` 越界读 → 已有在飞 v2 + Dmitry R-b）与其伴生 1 条（严重度存疑，见 §4.1） | 未列 |
| 净结论 | 官方扫描**无新增、需立即改代码的缺陷**；rc=2 是**真实的覆盖缺口**（34 个未核里 9 个其实投过），不是假红 | rc=3 全由 dwc3-v17 的 no-issues 假红造成 |

两处**对 a 轮的更正**（本报告以证据为准）：

1. `m2-2026-10-13` 在 a 轮被归入「从未投出 / 无 MID 可核（预期内）」，**该判定不成立**：
   同目录 `README.md:28-31` 明写「投递结果（2026-10-13 08:21 +0800，已发送）」并列出两枚 MID
   （`20261013002124.332074-1` DPU / `20261013002124.332111-1` battmgr）。工具没取到只因 MID 写成
   **反引号包裹、无尖括号**（`patch_mids()` 的 `.md` 正则要求 `<…>`，`scripts/bot-review-check.py:162`）。
   该线程上有 sashiko 的 **2 条 [High]**（§4.1）。
2. `m3-dwc3-v7-20261106` 的真发信 MID 是 `20261104032706.210042-1` 与 `20261106112811.963923-1`（本目录内实测）；
   a 轮写的 `20261106114208/114252.988…` 在目录内 grep 0 命中，本轮按实测 MID 复核（§4.2）。

---

## 1. ① 工具自测读数

```
$ python3 scripts/bot-review-check.py --self-test
[selftest] 24/24 PASS
rc=0
```

父代理本轮的两处修已**被 selftest 锁死**（读数从 a 轮 22/22 → 24/24）：

| 变异点 | 源码锚点 | 说明 |
|---|---|---|
| sashiko「found no issues」不算未处理 | `scripts/bot-review-check.py:199-205`（`NOISSUE_RE` 分支） | 变异 6 含**阳性对照**：把 `found no issues` 换成 `found 1 potential issue` 后必须仍判未处理 ⇒ 该判据有判别力、不是恒绿 |
| 不给 `--done-ledger` 时自动认仓内台账 | `:591-597` | 每次使用都在 stderr 打印 `[台账] 未指定 --done-ledger ⇒ 用仓内 …`，不静默 |

其余仍被覆盖的变异点（未回归）：mbox 切分 / `is_bot` 人类阴性 / 评级正则 / 非 gzip（Anubis）⇒ 报「取不到」而不是「没有回复」/
**变异 1** 首系列无 MID 不短路 / **变异 2** 缓存默认不读 + `--cache-ttl` 复用必打 age / **变异 3** 去重与评级解析改坏即红 /
**变异 4** 同一封回帖在多线程共 1 key、旧口径 key 兼容 / **变异 5** 跨版本同措辞不互相吞。
⇒ 工具**解析正确性**仍可信；本轮 §4/§5 的问题全部是**取值面（覆盖规则）**，不是解析错。

---

## 2. ② 空缓存全扫原始读数

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$(mktemp -d)"
[台账] 未指定 --done-ledger ⇒ 用仓内 /home/xuqianhui/y700-elden/versions/bot-review-handled.tsv
… （逐条 34 行「未核 …（不是「没有机器人回复」）」）
数据来源：net=109
小结：57 个目标，未核 34，机器人结论 56 条（未处理 0：High 0 / Medium 0 / Low 0）
rc=2
```

- **rc=2 符合 `rc_for()` 语义**（`:287`）：无未处理评级 + 有未核 ⇒ 2，**不报 0**。
- rc 3 → 2 的变化原因只有一个：dwc3-v17 那封 sashiko「found no issues」不再被记成未处理（a 轮 §3 的假红），
  结论条数 57 → 56 也正差这一条。**不是**扫描面变窄。
- 56 条结论覆盖 11 个系列，全部 `handled=True`（台账 60 行里的新口径 key 或旧口径 `mid_key`）。
  逐系列分布与 a 轮 §2.1 一致，未另列。

### 2.1 34 个「未核」目标

| 类 | 数量 | 判据 |
|---|---|---|
| **A. 从未投出（本项目从未发信）** | 25 | 目录内 MID 形态字符串 grep **0 命中**，且 `SENT.md/README.md` 明写未投/草稿/被取代：`ath12k-bdf-20261201`、`board-dts-conformance-20261201`、`board-dts-pending-20261202`、`camss-csiphy-24-v2-20261117`（`SENT-PREP.md` 首段「仍不发送」）、`camss-drop-contiguous-20261113`、`camss-icc-20261031`、`charger-icl-20261125`、`dispcc-reset-v2-20261113`、`elden-dts-v12-20261201`、`iris-rc5-20261130`、`kbuild-dtbinst-20261129`（`SENT.md`「未投递（决定不投）」）、`m3-1-v5-dt-resend-20261102`、`m3-3/m3-4/m3-6-2026-10-13`、`m3v5-fix-20261030`、`m4-camss-series-20261029-v3`、`m4-camss-v2-20261031`、`m6-b5-v2-20261102`、`phoc-im-keyboard-grab-2026-10-18`（GitLab 面）、`sm8750-battmgr-silent-success-20261202`、`sm8750-eas-capacity-20261202`、`wayland-navigation-intent-20261129`（GitLab 面） |
| **B. 真投过，但工具取不到 MID（覆盖缺口）** | 9 | §4 表 |
| **C. MID 存在但线程 404** | 1（`m-gic-its-claim-20261024`） | 目录里第一个被取到的 MID 是 **dry-run 预生成**的 `20261024073343.795643-1`，lore `HTTP=404`；真发信 MID `20261024075856.835932-1` `HTTP=200`、0 条机器人回帖 |

> A 类「核不了」的原因是**语义上的**（没有信件可核），不是网络问题；C 类是 MID 记录错，改一行 README 即可。
> 工具把两者都记成「取不到 MID / 取不到线程」并计入未核，方向正确（不假绿），但**区分不出**这三类，见 §5 修法建议。

---

## 3. ③ 官方扫描内的 [High]/[Medium] 判真伪

**官方扫描未处理 High/Medium = 0 条**，无逐条可判项。已 handled 的 6 High 均在台账里有处置行
（`nt36536-ts` 5 条 + `haptics-v3` 1 条 + `m3-v4` 6 条），本轮抽核 2 条与现态一致：

- `nt36536-ts [High] DMA from stack in nvt_ts_spi_write()`（key `bf2a128c0b050eba`）→ **确已修**：现役
  `patches/upstream/nt36536-ts-20261201-v5-20261202/0007-…patch:707-727` 里 `nvt_ts_spi_write()` 先
  `xfer = kmalloc(count, GFP_KERNEL)` + `memcpy()` 再 `spi_write(spi, xfer, count)` + `kfree()`，注释明写
  「spi_write() does not bounce the buffer」；v3/v4 回帖未再提该条，与台账行一致。
- `haptics-v3 [High] race in aw86927_close() and unbind queues`（key `52d0110f513fe605`）→ 台账记「v4 实投已修」。

真正的判真伪工作量在 §4：官方扫描**看不到**的 21 条。

---

## 4. ③ 覆盖缺口补核：21 条台账未登记结论的逐条判定

**方法**（可复查）：对 34 个未核目录做 `grep -rhoE '[0-9]{14}\.[0-9]{3,}-[0-9]+-xiaqinghuan@mail\.ustc\.edu\.cn'`
得到 25 个 distinct MID；逐个 `GET https://lore.kernel.org/all/<mid>/t.mbox.gz`（20 个 200/gzip，5 个 404）并用
**工具自身的** `mbox_messages/is_bot/RATE_RE/finding_key` 解析、与台账 60 个 key 比对（含旧口径 `mid_key`）。
=> 台账未登记 = 6 High / 11 Medium / 5 Low −（`kaanapali` 那 1 条 Low 已由旧口径 key `b02cef05bfe902f8` 命中）= **21 条**。

### 4.1 `m2-2026-10-13`（MID `20261013002124.332074-1`，2026-10-13 真投，sashiko 信 `sashiko-outbox-168803@kernel.org`）—— **2 条 [High]：均「真」，但都不是本系列引入**

| # | key | 断言 | 判定 | 可复查证据 |
|---|---|---|---|---|
| 1 | `0b7a73f6c3511ef4` | `_dpu_crtc_get_gc_lut()` 越界读（缺 gamma_lut 精确长度校验） | **真（既有上游缺陷）** | pristine `build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c:818-845`：`lut = (struct drm_color_lut *)state->gamma_lut->data;`（:825）后 `for (i = 0; i < PGC_TBL_LEN; i++)` 无任何长度判断；同文件无任何长度校验：`grep -n 'max_size\|gamma_lut->length' dpu_crtc.c` **0 命中**，`gamma_lut` 仅出现在 `:825`（取 `->data`）、`:883`（判空）、`:1406`/`:1426`（保留资源判断） |
| 2 | `efad3fde2738e630` | `dpu_crtc_atomic_begin()` → `_dpu_crtc_setup_cp_blocks()` 内 `kzalloc_obj()`（GFP_KERNEL）⇒「sleep in atomic」 | **代码事实真 / 危害不成立（严重度判误报）** | 代码面：`dpu_crtc.c:886` `gc_lut = kzalloc_obj(*gc_lut);`，调用链 `dpu_crtc_atomic_begin()`(:901) → `_dpu_crtc_setup_cp_blocks()`(:847)，:931 实调。**反向证据**：msm 的 `atomic_begin` 走 `msm_atomic_commit_tail()` → `drm_atomic_helper_commit_planes(dev, state, 0)`（`build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c:248`，`nonblock=0`），commit_tail 在 workqueue 中执行 ⇒ 该路径**可睡眠**，`GFP_KERNEL` 合法。DRM 树内文档亦未把该回调列为不可睡眠：`include/drm/drm_modeset_helper_vtables.h:352-370`「atomic_begin」段只说「power state 取决于 helpers」，无 non-sleeping 约束；`drm_atomic_helper.c` 全文 `grep -n sleep` 0 命中。⇒ 报 High 过重，`m2` 同日的处置判断（「既有问题、未捆绑、可按需单独发」）比机器人更准 |

**处置建议（不改代码、不动台账）**：
- #1 = **活的**：修件已在飞（`patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-…patch`，
  commit message 已带 `Fixes: 39a750ff5fc9` 与 `Reviewed-by: Dmitry Baryshkov`），2026-11-29 侦察仍判未合
  （`reports/upstream-m-series-recon-20261129.md:71`）⇒ 建议台账按「成立 + 在飞 v2（R-b 已得，未合）」登记，避免下一轮又被当成新缺陷。
- #2 = 建议台账按「成立但严重度不成立（msm nonblock=0 可睡眠）+ 未跟」登记，若日后有人真在 non-block 路径调 `commit_planes`，这条会变成真 bug。

### 4.2 `m3-dwc3-v7-20261106` 两条老线程（`20261104032706.210042-1`、`20261106112811.963923-1`）—— **5 条 [High]/[Medium]：判「已过期（被 v9 全量重写取代）」**

| 线程 | 条目 | key | 判定 + 反向证据 |
|---|---|---|---|
| 11-04 | [High] `race and reversed teardown order in dwc3_role_mux_init()` | `7b85a629a3e22173` | **已过期**：v17 的 `dwc3_role_mux_init()/dwc3_role_mux_exit()` 已重写为「先关 ready 闸、再注销 role switch、再 fwnode_handle_put」，并把 work 排空交给调用者（`dwc3-v17-20261130/v17-0003-…patch:484-497`）；sashiko 对重写后的 3/3 自 v13 起多次判「no issues」（`v17-0000-cover-letter.patch:213`「sashiko reported them with no issues」） |
| 11-04 | [High] `torn port and role state in dwc3_mux_role_set()` | `c15a5647bff496f4` | **已过期**：`dwc3_role_mux_deselect()` 现按「先清 `active_port`（`dwc->lock` 内）→ 再 `mux_control_deselect()`」且要求调用者先排空 `dwc->drd_work`（v17-0003:506-525）；`dwc3_mux_role_set()` 全程持 `mux->lock`（v17-0003:488、:607 注释明写串行化） |
| 11-04 | [Medium] `dt-bindings: missing endpoint/mux-state required=` | `a9c30db6911cf7f4` | **已过期（binding 已重写）**：v17 cover 逐条答「port@0 保持 generic graph port、只有 mux-controls 分支才强制 endpoint/usb-role-switch/mux-state」（`v17-0000:310-330`） |
| 11-04 | [Medium] `port@2 missing from top-level ports=` | `052f6f7f37a0c7d9` | **已过期**：`port@2` 自 v9 起已删除，第二个连接器改为 `port@0` 的第二个 endpoint（`v17-0000:341`、`:357`） |
| 11-04 | [Medium] `Linux-specific mux binding and port=` | `db0d03a7dfd022d5` | **已过期**：v15 起「$defs 内联、mux-controls 分支不再提驱动函数名」（`v17-0000:333-340`） |
| 11-06 | [Medium]×2 + [Low]×1（`818971978c3b38ca` / `219180427d74517a` / `d16c7e7c280d6143` / `41a52e901edbe662`） | — | **已过期**，同上：均为 v8 期 binding 形状（`hs-port` `$ref`、`port@2`、shared HS mux 当独立口），v14/v15 已按 sashiko 自己的 [Low] 报告重构（`v17-0000:170-200`） |

> 同一目录里 11-06 的两封无评级回帖 + v12 期的 `20261026123211.243224-1`（= `m3-v4-20261026` 同一线程，12 条已 handled）
> 都属同一沿用历史；本轮不重复判。

### 4.3 `wl2868c-driver-20261028` 唯一可取线程 `20261028120442.99375-1`（= 2026-10-28 board-DTS 草稿线程，11 条：2H/5M/4L）—— **判「已修 / 代码面已消失」**

| 条目 | key | 判定 + 反向证据 |
|---|---|---|
| [High] `enables i2c10 with qupv3_2 disabled` | `eec47be03c1467ff` | **曾成立，现已在飞系列修掉**：`board-dts-single-20261113-sent-20261117/0001-*.patch:118-124` 里 `&qupv3_2 { status = "okay"; }` 与 `&i2c10 { status = "okay"; }` 并存 |
| [High] `wrong GPIOs in cci1_1_default/cci1_1_sleep` | `a617e4c8b20ebdf2` | **代码面已消失**：`grep -rl 'cci1_1_default\|cci@ac7b000' patches/upstream/{elden-dts-v12-20261201,board-dts-single-20261113-sent-20261117,board-dts-pending-20261202}` = **0 命中**；CCI-dtsi 补丁已在后续代次删除 |
| [Medium]×2 `undocumented camera (lens) compatibles / unlinked` | `89ab9664659371ae`、`85e4f65ca7c766d0` | **代码面已消失**：现役板文件仅两处 `compatible`（`lenovo,elden`/`qcom,sm8750`、`willsemi,wl2868c`），无 camera/lens 节点（`grep -n 'compatible = "' …/0001-*.patch` = 2 行）；wl2868c binding 已进树（`reports/bot-review-backlog-triage-20261202.md:64`） |
| [Medium]×2 `cci0_i2c1 / cci1_i2c1 disabled despite…` / `marked disabled` | `ad8ad62e83b4e8d1`、`490567b906669a05` | **代码面已消失**（同上，`grep -c cci` = 0） |
| [Medium] `board DT lacks boot interface` | `ca1f8a81a279f37f` | **已处理**：台账另有同措辞行（`78e2e8c82b5c7fbb`，board-dts-single 线程）；该草稿已被取代 |
| [Low]×3 | `d53629c9c9ecd366`、`17fc56f36366ec51`、`cabd6c7c7f45caf2` | 同上（CCI pinctrl 字母序 / binding+SoC+board 混一提交 / CCI 节点次序），面已消失；`f54b16fc2b879045`（`qcom.yaml` 无关改动）→ 现役 wl2868c 变体已拆出 binding 件 |

> 这批与 a 轮 §4.1 结论**方向一致**（「已过期/被取代」），本轮把它细化到**逐条 + 反向 grep**，
> 并纠正一处：其中 1 条 High 是「真修好了」（i2c10/qupv3_2），不是「面消失」，台账文案应区分这两种。

### 4.4 Low 面（4 条 + 1 条已由旧口径 key 命中）

`kaanapali-tnoc-periphid-20261127` 的 [Low] `missing Fixes trailer for tn@109ab000`（`ef2c9004ae3dab79`）
**已由旧口径 key `b02cef05bfe902f8`（入口 mid = `…932414-1`）命中**——这正是 `dedupe()`/台账兼容判据要解决的问题，
本轮用 `-2` 作入口 mid 探测时它会显示「未处理」，是**探测参数**造成的，不是台账缺口。其余 4 条 Low 落在 4.2/4.3 的「已过期」组。

---

## 5. ④ 未核的核不了原因 + 修法建议（含工具复审发现）

### 5.1 9 个「真投过但取不到 MID」的具体格式缺口

| 系列 | 工具为何漏（源码锚点） | 真实 MID |
|---|---|---|
| `dsi-phy-muxes-v2-20261116` | MID 在**目录根**的 `40-sent.txt`；`patch_mids()` 只读 `logs/sent-*`（`:150-158`） | `20261116145020.54586-1`、`20261116150334.78710-1` |
| `pstore-ram-initrd-overlap-20261116` | `logs/40-sent.txt`（不匹配 `sent-` 前缀，`:154`） | `20261116040049.434247-1..3` |
| `m1-pas-dtbfw-20261027` | `SENT.md` 里 MID 用反引号、**无尖括号**（`:162` 正则要求 `<…>`） | `20261027132944.242550-1` |
| `m2-a2-linuxnext-20261027` | 同上 | `20261027132949.242685-1` |
| `m4-camss-fixes-20261029` | `Message-ID：` 标签后**换行**才给值（`:162` 只认同行 `<…>`） | `20261029123107.28705-1`（`-2/-3/-4` 写成压缩式 `-2/-3/-4-`） |
| `q28-dispcc-v2-20261029` | 同上 | `20261029123238.29877-1`（同样压缩式） |
| `m2-2026-10-13` | 反引号无尖括号；且 `README.md` 的「投递结果」表用 `|` 表格 | `20261013002124.332074-1`、`…332111-1`、`20261013020425.408928-1` |
| `m3-dwc3-v7-20261106` | MID 只在 `artifacts/send-email-dry-run.log`（**dry-run 预生成**，4 个 MID lore 全 404）与 quote 正文里 | 真投 `20261104032706.210042-1`、`20261106112811.963923-1` |
| `m-gic-its-claim-20261024` | `README.md` 第一个 `<…>` 是 **dry-run** MID（`:42`），404；真发信在 `:70` | `20261024075856.835932-1`（200，0 条机器人回帖） |

### 5.2 修法建议（只改 `patch_mids()` 与未核分类，最小改动）

| # | 改法 | 效果 |
|---|---|---|
| **P1** | `patch_mids()` 的 `.md` 正则放宽：允许反引号/加粗包裹与**无尖括号**的形式 `\b(1[0-9]{13}\.[0-9]{3,}-\d+-xiaqinghuan@mail\.ustc\.edu\.cn)\b`；并把「`Message-ID：` 标签 + 下一行值」纳入（当前把值吃掉一半） | 立刻收口 `m1-pas`、`m2-a2`、`m4-camss-fixes`、`q28-dispcc`、`m2-2026-10-13` 5 个系列（§4.1 的 2 High 才会**自动**进视野） |
| **P1** | `logs/` 分支从 `fn.startswith("sent-")` 改为 `re.search(r'sent', fn)`（或用 `*sent*.txt`） | 收口 `dsi-phy-muxes-v2`、`pstore-ram-initrd` |
| **P2** | 展开压缩式 MID 区间 `…-2/-3/-4-xiaqinghuan@…`（把 `-2/-3/-4` 拆成 3 个 MID） | 逐 patch 的机器人回帖才看得见（sashiko 常按 patch 单独回帖） |
| **P2** | `fetch()` 区分 `HTTP 404` 与网络失败（现在 `curl rc=0` + 空 body ⇒ 打印 `fetch failed rc=0`，`:96`），并把 404 记为 `MID 不存在（dry-run/记错）` 而非「取不到线程」 | `m-gic-its-claim` 与 4 个 dry-run MID 不再把 rc 拖到 2；同时暴露「README 记错 MID」这类真 bug |
| **P2** | `--series-dir` 对「无 `.patch`」的 66 个目录（`:617-620`）打印一行 `跳过（无 .patch）` 计数 | 现在这 66 个既不算目标也不算未核，摘要「57 个目标」读起来像全覆盖（a 轮 §4.3 已提出，本轮仍在） |
| **P2** | `.patch` 取 MID 的 `f.read(4000)`（`:168`）应扫全文，并**标注来源**（header vs 正文引用）：`wl2868c-driver-20261028` 目录里唯一的 MID 形态字符串是**正文引用的 board-DTS 线程**，若单纯放宽扫描会把 11 条板件评审**张冠李戴**到 wl2868c 名下（a 轮 §4.1 已据此误判过归属） | 避免「取到 MID 但取到的是错的线程」这一类新假绿 |
| **P3** | `analyse()` 里无评级回帖的去重身份 = `("-", level, text, from)`（`:239`），`text` = Subject；同一 subject 的两封不同机器人信会被合并 | 报-only：目前不影响正确性（都算未处理），但修 `NOISSUE_RE` 后建议改用 `bot_mid` 做身份 |

### 5.3 对「未核」语义的建议（P2，比代码更能防误读）

现在三类原因（A 从未投 / B 记录格式不合 / C 404）在 stderr 里是同一句话「取不到任何 MID」。
建议 `scan()` 的 `note()` 自带分类：目录内有 `SENT.md`/`logs/*sent*` 却解析不出 MID ⇒ **`gap`**（要修工具）；
目录内完全没有发信痕迹 ⇒ **`never-sent`**（正常，可从 rc 判定里排除）；MID 404 ⇒ **`bad-mid`**（要改 README）。
这样「rc=2」才有明确 owner —— 否则每轮都会像本轮这样，由人再手工补核一遍。

---

## 6. 复现命令

```bash
cd /home/xuqianhui/y700-elden

# ① 自测（24/24）
python3 scripts/bot-review-check.py --self-test

# ② 空缓存全扫（约 2 min；rc=2）
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$(mktemp -d)"

# ③ 覆盖缺口：枚举未核目录里所有 MID 形态（本报告 §4 的起点）
for d in patches/upstream/*/; do
  grep -rhoE '[0-9]{14}\.[0-9]{3,}-[0-9]+-xiaqinghuan@mail\.ustc\.edu\.cn' "$d" 2>/dev/null | sort -u | sed "s|^|$d\t|"
done | grep -E 'dsi-phy-muxes-v2|pstore-ram|m1-pas|m2-2026|m2-a2|m3-dwc3-v7|m4-camss-fixes|q28-dispcc|wl2868c-driver|m-gic'

# ③' 逐条取真伪（示例：m2 的两条 High）
python3 scripts/bot-review-check.py --mid 20261013002124.332074-1-xiaqinghuan@mail.ustc.edu.cn --cache "$(mktemp -d)"

# ③'' pristine 代码行号（本报告 §4.1 的取证树）
git -C build/elden-tree log --oneline -1        # aebb72744764 Linux 7.4-rc3
grep -n 'gamma_lut->data\|PGC_TBL_LEN\|kzalloc_obj' build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
grep -n 'drm_atomic_helper_commit_planes' build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c   # :248 nonblock=0

# ③''' 反向证据：CCI 面是否仍在在飞系列里
grep -rl 'cci1_1_default\|cci@ac7b000' patches/upstream/{elden-dts-v12-20261201,board-dts-single-20261113-sent-20261117,board-dts-pending-20261202}
```

---

## 7. 待父代理处置清单（本 agent 未改动任何文件）

| # | 事项 | 证据锚点 | 建议 |
|---|---|---|---|
| P1 | `patch_mids()` 放宽 `.md` MID 形态 + `logs/` 用 `*sent*` | §5.1/§5.2 | 改 `patch_mids()` 两个分支 + 补 selftest 夹具（反引号 MID、`40-sent.txt`、压缩式 `-2/-3/-4`） |
| P2 | 台账补登 §4 的 21 条（建议按「成立」「已修」「已过期」「严重度不成立」四档写 note） | §4 各表 | 仅登记；本轮**未写** `versions/bot-review-handled.tsv`（遵指令） |
| P2 | `m-gic-its-claim-20261024/README.md:42` 的 dry-run MID 改成真发信 MID `20261024075856.835932-1` | §5.1 | 改一行 README（不动 patch） |
| P2 | `fetch()` 区分 404 / 网络失败；`--series-dir` 打印「无 `.patch` 跳过」计数 | §5.2 | 工具小改，防误读 |
| P2 | m2 [High] #1 的修件（dpu gamma LUT v2，已有 Dmitry `Reviewed-by`）仍在飞未合 ≈ 2 周 | `reports/upstream-m-series-recon-20261129.md:71` | 若要与维护者 ping，按 `§7` 口径**先走 `scripts/send-approval.sh --request`**，本轮不发信 |
| P3 | m2 [High] #2（atomic_begin 里 GFP_KERNEL）：本轮判「代码事实成立、危害不成立（msm `nonblock=0` 可睡眠）」，若日后有人改非阻塞路径才成真 bug | §4.1 | 记备忘，不立项 |

---

## 8. 本轮边界（如实）

- 未改 `patches/**`、未写/未读改 `versions/bot-review-handled.tsv`（仅只读加载）、未 `--record`、未回任何机器人、未 commit/push、未上机/写设备。
- §4 的 21 条来自**手工补核**（工具自身固有限制），全部由 `t.mbox.gz` 原文 + 工具自身 key 函数 + pristine 树行号三方取证；
  其中 1 条（`kaanapali` [Low]）在裸 `--mid` 探测下会显示「未处理」，是**探测入口 mid 选错**所致，已在 §4.4 澄清。
- 代码行号基线 = `build/elden-tree` 的 `aebb72744764 Linux 7.4-rc3`（clean）；在飞系列各自的基线（v7.4-rc4/rc5）未逐件重生成，
  但 §4.1 的两个函数在 `reports/upstream-m-series-recon-20261129.md:71` 的 11-29 复核里被独立确认「本窗无长度校验类 commit」。
- 5 个 404 MID（4 个 m3-dwc3 dry-run + 1 个 m-gic dry-run）已改用真发信 MID 复核，不存在「取不到就当没有」。
