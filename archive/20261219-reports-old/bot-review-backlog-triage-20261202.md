# 历史机器人评审清账（sashiko/lkp 未登记项三态判定）— 2026-12-02

> 输入 = 父代理 2026-12-02 10:25Z 的 `scripts/bot-review-check.py --series-dir patches/upstream`
> 原始输出 `/tmp/brc-all.log`（305 行，`net=79`，小结「51 个目标，未核 31，机器人结论 48 条（未处理 31：High 7 / Medium 12 / Low 11）」）。
> 本轮**只读**：不写台账、不改 patch、不 commit、不碰设备、不发信；网络动作全部 `timeout -k` 包裹。
> 本文所有 key 与结论首句逐字取自 `/tmp/brc-all.log`，判定证据逐条指到本地文件:行或 lore 线程原文。

## 摘要（先给结论）

未处理的 31 条里 **24 条是历史噪音**（19 条已在后续版本真修掉、5 条已由书面答复/撤回/「no issues」消解），
**只有 6 个 key（4 件事）是真待办**，且全部是文案/顺序级别，没有一条需要改驱动逻辑。
`m3-v4-20261026` 的 High **不是欠账**：当年那 12 条（6 High + 6 Medium，**不是 7 条 High**）在 v5 折叠修正、
v8 cover 逐条点名回应，v17 代码现查仍在，属「已修但从未登记」。
`haptics-v3-20261118` 的 1 条 High **同样是已修**：v3 0006 把 `disable_work_sync()` 放进 devm reset action，v4 0006 再加
`enabled` 门控与 `open()` 保护。

---

## 1. 总表（按系列归并；31 条全覆盖）

判定口径：**已修** = 后续版本/现查代码已正确；**已过期** = 系列作废/被取代/已书面答复且不再需要动作；
**真待办** = 现在仍需动（进入 §2）。

### 1.1 `m3-v4-20261026`（12 条 = High 6 / Medium 6；系列已被 `dwc3-v5…v17` 取代）

| # | 级别 | key | 结论首句（截断照抄） | 判定 | 证据（一句） |
|---|---|---|---|---|---|
| 1 | Medium | `618b4eb177db797c` | dt-bindings: usb: snps,dwc3: mux-state if-then blocks allow dupl= | 已修 | v17 1/3 把互补性收成 `oneOf`（`endpoint@0=0⇔endpoint@1=1`），两个 `<1>` 现在被拒；v8 cover 明写「mux-state complementarity … one oneOf」 |
| 2 | Medium | `49f61afdff7a7173` | dt-bindings: usb: snps,dwc3: missing endpoint validation in port= | 已修 | v17 1/3 `port@0` 用 `graph.yaml#/$defs/port-base` + `unevaluatedProperties: false` + `'^endpoint@([2-9a-f]\|[0-9a-f]{2,})$': false`；v8 cover「hs-port patternProperties … fixed」 |
| 3 | Medium | `7f5bbabb1a78172f` | dt-bindings: usb: snps,dwc3: custom mux properties and incomplet= | 已修 | ①自定义 `port-select-gpios` 已换成标准 `mux-controls`（v17 1/3 `maxItems: 1`）；②`if: mux-controls` 的 then 分支现 `required: [ports, usb-role-switch]` + `dr_mode: const: otg`（正是该条要求的顶层约束） |
| 4 | High | `860eb548d05f0813` | usb: roles: propagate -EPROBE_DEFER from usb_role_switch_at_endpoi= | 已修 | v17 2/3 `usb_role_switch_at_endpoint()` 用 `if (sw)`（非 `!IS_ERR_OR_NULL`）+ 注释「pass it up so the caller defers」；v8 cover「-EPROBE_DEFER is swallowed … fixed」 |
| 5 | High | `f0c43ac0da432e72` | usb: dwc3: recursive spinlock deadlock on dwc->lock in dwc3_mux_ro= | 已修 | v17 3/3 用 `struct mutex lock`（非自旋锁）串行化请求，`dwc->lock` 只在字段更新时短持；v8 cover「dwc3_set_mode() under dwc->lock self-deadlocks: fixed」 |
| 6 | High | `2b0f663c01e5a5c5` | usb: dwc3: role mux unreachable without controller usb-role-switch= | 已修 | 与 #3② 同一修法：binding 强制控制器节点带 `usb-role-switch`，否则 `dwc3_role_mux_init()` 运行时永不调用；v8 cover 该条列为「usb-role-switch should not be required only indirectly」 |
| 7 | High | `f6e7d75697359342` | usb: dwc3: init race and missing mode cleanup in dwc3_role_mux_ini= | 已修 | v17 3/3 `mux->ready` 门控（未就绪返回 `-ENODEV`）+ 退出顺序 `ready=false → unregister → drain`；v8 cover 逐条叙述同一修法 |
| 8 | High | `af3025aa11b16ff6` | usb: dwc3: SUSPHY not cleared in dwc3_set_prtcap() on same-role mu= | 已修 | v17 3/3 在 `port_switch` 时显式 `dwc3_enable_susphy(dwc, false)`（`v17-0003…patch:169`），理由注释同该条原文 |
| 9 | High | `05d8668c1e9d9665` | usb: dwc3: dwc3_mux_role_get() hides pending role on inactive port | 已修 | v17 3/3 `dwc3_mux_role_get()` 直接返回 `port->role`（注释：隐藏 pending 会让 connector 永不发 `set_role(NONE)`）；该条在 v8 cover 里自述为「found while testing on the board」 |
| 10 | Medium | `1ddd55ef5d91a179` | usb: dwc3: fwnode_handle leak on error path in dwc3_role_mux_ini= | 已修 | v17 3/3 `dwc3_role_mux_exit()` 逐端口 `fwnode_handle_put()`；v8 cover「fwnode references leak … fixed」 |
| 11 | Medium | `57f624d447e33886` | usb: dwc3: broken and racy mux->error reporting in dwc3_mux_role= | 已修 | v17 3/3 去掉 sticky `mux->error`，改 `mux->ports[n].errors++` 并按端口计数；`dwc3_mux_role_set()` 末尾 `return 0`（注释说明为何不回传陈旧错误） |
| 12 | Medium | `c1dd84534223d868` | usb: dwc3: missing dwc3_pre_set_role() call in dwc3_mux_role_set= | 已修 | v17 3/3 在 `mutex_unlock` 前、锁外调用 `dwc3_pre_set_role(dwc, selected_role)`（`v17-0003…patch:436`）；v8 cover「glue layer is never notified: fixed」 |

**总证据**：`patches/upstream/m3-dwc3-v7-20261106/v8-0000-cover-letter.patch:108-190` 以「Sashiko on the binding (three Medium findings)」
+「Sashiko on usb: roles (one High)」+「Sashiko on usb: dwc3 (five High and three Medium)」三段**逐条点名**回应了 v4 的 12 条，
并写「v4 1/3..3/3 -> this series: 5 files changed, 143 insertions(+), 80 deletions(-) … which is the folded v5 fixup」；
v17 是 v16 的纯 rebase（`v17-0000-cover-letter.patch:6-12`），代码与 v11 起逐字节同 ⇒ 上表代码级判定对 v17 成立。
**另注**：v4 的 High 实为 **6 条**，日志亦然（`grep -c '^\[High\] m3-v4' /tmp/brc-all.log` = 6）；任务描述里的「7 条 High」应是把
`haptics-v3` 的 1 条 High 算进了同一句（全树 High 7 = m3-v4 6 + haptics 1）。

### 1.2 `haptics-v3-20261118`（2 条 = High 1 / Low 1；被 `aw86927-v3-prep-20261124`→`aw86927-v4-prep-20261124` 取代）

| # | 级别 | key | 结论首句 | 判定 | 证据 |
|---|---|---|---|---|---|
| 13 | High | `a10cdd369ae762af` | Input: aw86927: race in aw86927_close() and unbind queues | 已修 | lore 原文（`20261117052112.32527-1`，v2 线程）指 devm `aw86927_reset()` **没有** `disable_work_sync()`；v3 0006 的 action 已补 `disable_work_sync(&haptics->play_work)` 并注释「drain … and keep it disabled」，v4 0006 保留并对齐到 inhibited/unbind 场景（`v4-0006…patch:150-157`） |
| 14 | Low | `fd1334a03c5adaf6` | Input: aw86927: commit message and comment mismatch on | 已修 | v3 0006 的 `v2 -> v3:` 段落逐字写「correct the commit message and the frame-callback comment: suspend stops playback and leaves the part in standby, shutdown and unbind assert reset」；v4 0006 重写整段 commit message（`Playback is not stopped across system sleep, device close and shutdown …`） |

**发送史交叉核对**：v3 于 2026-11-24T01:50Z 实投、v4 于 04:50Z 实投且「sashiko 对 v3 的 4 条全部在 v4 6/6 处置」
（`patches/upstream/aw86927-v4-prep-20261124/SENT.md:1-9`）⇒ 这两条不仅改了，还真的发出去了。
（本目录 `haptics-v3-20261118/` 只有 v3 的 patch 与 GATES.md，无 SENT.md，所以脚本按 v3 的旧 MID 报「未处理」。）

### 1.3 `board-dts-single-20261113-sent-20261117`（4 条，v7 板件；现役 = elden-dts v10）

| # | 级别 | key | 结论首句 | 判定 | 证据 |
|---|---|---|---|---|---|
| 15 | Medium | `9b9f8f3ac52e5a8f` | arm64: dts: qcom: undocumented lenovo,elden board compatible | 已修 | `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0001` 给 `qcom.yaml` SM8750 段加 `- lenovo,elden`（v9 cover 写「1/2 is unchanged since v8」⇒ v8 起就在） |
| 16 | Medium | `c0e6b47065364263` | arm64: dts: qcom: undocumented willsemi,wl2868c compatible | 已过期 | binding 由独立 wl2868c 系列提供并**已进 linux-next**（v10 cover「the binding is 84e67d2ee13f in regulator.git for-7.5」）；驱动已在树 ⇒ 本条不再需要本系列动作 |
| 17 | Medium | `d51f65210c17173f` | arm64: dts: qcom: sm8750-lenovo-elden.dts lacks core boot | 已过期 | 已书面划为范围外且维护者接受：v10 cover「Not described, not claimed … SPMI PMICs / RPMh regulators / console … boots nothing by itself」，Krzysztof 对 1/2 给了 Acked-by（TASKS §7 M3-DTS 行） |
| 18 | Low | `35fbbdce615295a4` | arm64: dts: qcom: non-alphabetical phandle node ordering in | **真待办** | v10 2/2 里 `^+&qupv3_2 {` 仍在 `^+&i2c10 {` 之前（patch 文件第 132 / 136 行）；该条要求 `&i2c10` 在前 |

### 1.4 `m8-mdss-v5-20261114`（日志 5 条 = 3 个不同结论，其中 2 条是同一 Low 在重投线程里重复出现）

| # | 级别 | key | 结论首句 | 判定 | 证据 |
|---|---|---|---|---|---|
| 19 | Medium | `5d5d4237c5dab221` | arm64: dts: qcom: sm8750: unattached INT2 domain reset on | 已过期 | v5 cover 与 3/3 重写的 message 已正面答复（「mdss node does not attach that domain … That reading of the code is correct, so v5 no longer calls this an interrupt controller reset」），代码按实测保留；3/3 带 Abel/Dmitry/Konrad 三个 `Reviewed-by` ⇒ 不再需要动作 |
| 20 | Medium | `d16afe24cd91c6ee` | arm64: dts: qcom: sm8750: unattached（`…1677541-4` 线程） | 已过期 | 与 #19 同一结论（重投线程里的同一条），处置同上 |
| 21 | Low | `2c078b078e1c3d8c` | dt-bindings: display: msm: misdescribed MDSS_CORE_INT2 reset in | **真待办** | v5 **1/3** 的 commit message 仍写「a block reset for the MDSS core INT2 **interrupt controller**」（`m8-mdss-v5-20261114/0001-…patch`，message 段逐字可查），与 3/3 的 GDSC/clock 说法矛盾 |
| 22 | Low | `f050f178b116c3ab` | drm/msm/mdss: inaccurate INT2 reset description in commit | **真待办** | v5 **2/3** 的 message 同样仍写「a reset for the MDSS core INT2 interrupt controller」（`0002-…patch` 正文第 3-4 行） |
| 23 | Low | `16bf9092bd479170` | drm/msm/mdss: inaccurate INT2 reset description in（`…1677541-3` 线程） | **真待办** | 与 #22 同一结论（同线程重复上报），一处改动即可一并消账 |

### 1.5 其余 4 个系列（8 条）

| # | 系列 | 级别 | key | 结论首句 | 判定 | 证据 |
|---|---|---|---|---|---|---|
| 24 | `aw88461-20261201-v3` | Medium | `24c60ae94d4a7bf9` | ASoC: aw88461: incomplete TXEN and volume reset in | 已修 | v3 cover「Changes in v3: aw88461_down() now also drops TXEN and restores the volume to 1023」；`0002-…patch:220-227` 现查 `regmap_update_bits(… AW88461_TXEN, 0)` + 音量 1023 + `AMPPD\|PWDN`（该条是对 v2 提的，v3 已实投 2026-12-01T06:03Z） |
| 25 | `sm8750-adsp-nonsecure-20261107` | Low | `bf93203cdb91fce1` | arm64: dts: qcom: sm8750: missing Fixes trailer for commit | 已修 | v3 加 `Fixes: be9d54c35312 ("…")`（12 位短 sha，正合 v2 那条的要求） |
| 26 | 同上 | Low | `ba7d968c26c32350` | arm64: dts: qcom: sm8750: v2 revision note placed in commit | 已修 | v3 把 changelog 移到 `---` 之下（v3 patch 的 `v3: …` 段在 tearline 之后），并写「as requested in review」 |
| 27 | 同上 | Low | `7dc828aeb0717177` | arm64: dts: qcom: sm8750: qcom,non-secure-domain placed before | 已修 | v3 把 `qcom,non-secure-domain;` 放在 `memory-region` 之后（v3 diff 的 `+` 行顺序即证据） |
| 28 | `sm8750-tnoc-periphid-20261127` | Low | `b02cef05bfe902f8` | arm64: dts: qcom: sm8750: missing Fixes trailer for tn@109ab000 | 已过期 | 系列整体作为 Jie Gan `[PATCH 0/4]`（patchwork 1214623）的重复件撤回，撤回稿 `DRAFT-superseded-reply.txt`（未发、待放行）⇒ 不再补 Fixes |
| 29 | `novatek-nt36536-panel-v2-20261201` | Low | `55207fc6705a74c6` | drm/panel: novatek-nt36536: 40Hz mode placed after 30Hz mode | **真待办** | v2 1/4 的 `csot_pp8807hb1_1_modes[]` 顺序 = 120/60/30/40/24，与 commit message 自述「highest to lowest」矛盾；无 v3 |
| 30 | 同上 | Low | `d9cd1a1b3362d8cb` | drm/panel: novatek_enable() reaches into drm_panel core | **真待办** | v2 4/4 新增的 dummy `novatek_enable()` 读 `panel->prepared`；bot 指出 `drm_panel_prepare()` 即使 `funcs->prepare==NULL` 也置 `prepared=true`，所以「不可区分」这个 v2 理由不成立 ⇒ 至少欠一封明确答复 |
| 31 | `dwc3-v17-20261130` | `[-]` | `None` | Re: [PATCH v17 0/3] usb: dwc3: support two connectors sharing one | 已过期 | 该封正文逐字：「Sashiko has reviewed this 3-patch series and **found no issues**.」（`sashiko-outbox-240210@kernel.org`）⇒ 无评级、非缺陷；脚本按「无评级消息」记为未处理，登记时写「no issues」即可 |

**归类计数**：已修 19（#1–14、15、24–27）、已过期 6（#16、17、19、20、28、31）、真待办 6 个 key / 4 件事（#18、21+22+23、29、30）。
合计 31 ✓（High 7 全部落在「已修」）。

---

## 2. 真待办清单（按代价从低到高）

| 序 | 对象 | 级别 | 代价 | 一句话修法 | key |
|---|---|---|---|---|---|
| 1 | `novatek-nt36536-panel-v2` 1/4 | Low | **极低**（1 个 hunk 内搬 8 行，重新 format-patch） | 把新增的 40Hz 条目搬到 30Hz（VFP 10226）之前，915552 KHz 族回到 120/60/40/30/24（数组里另有更高 clock 的条目在其后，不动），与 commit message「highest to lowest」一致；v3 changelog 写一句 | `55207fc6705a74c6` |
| 2 | `m8-mdss-v5` 1/3 + 2/3 | Low | **低**（只改两条 commit message，diff 零变化 ⇒ 三个 `Reviewed-by` 可原样保留） | 1/3、2/3 里「MDSS core INT2 interrupt controller」改成 3/3 已用的说法（dispcc 的第二个 MDSS core 域：`mdss_int2_gdsc` + `disp_cc_mdss_*1_clk`）；v6 只发这两枚 | `2c078b078e1c3d8c`、`f050f178b116c3ab`、`16bf9092bd479170` |
| 3 | `novatek-nt36536-panel-v2` 4/4 | Low | **低-中**（先定策略再动码） | 二选一：①回信说清为何保留（但 bot 的 `funcs->prepare==NULL` 反例已削弱原理由）；②删 `novatek_enable()`，改为在本系列内不改 core、把「prepare 失败后 enable」交给 `drm_panel_enable()` 的上游小改（跨子系统的代价高，不推荐塞进本系列） | `d9cd1a1b3362d8cb` |
| 4 | `board-dts-single` 2/2（现 v10） | Low | **低但需窗口**（板件当前「不可发」：v11 无 diff，等 binding 到位 / 12-10 ping 判据） | `&i2c10 { … }` 整块搬到 `&qupv3_2` 之前（v10 2/2 第 132/136 行）；**不要为这条单独发 v11**，等下次因实质改动重发时带上 | `35fbbdce615295a4` |

判据补充（为什么这 4 件不需要「改代码」）：没有一条触及驱动逻辑或 DT 语义；#1/#2/#4 是排版，,#3 是设计取向的答复。
同时注意 §2 里 **没有** `m3-v4`（12 条）与 `haptics-v3`（2 条）：它们在后续版本真修过并已实投，只需登记。

---

## 3. 未核的 31 个目标：哪些系列值得补 MID

脚本 `patch_mids()`（`scripts/bot-review-check.py:130-166`）只认三种来源：`logs/sent-*.txt` 里的 `Message-ID:`、
`*.md` 里**带尖括号**的 `<14位.序号-编号-…@…>`、`.patch` 前 4000 字节里的 `Message-ID:`。
所以「未核」分三类，**只有 A 类是「补一条记录就能核」的**：

### A. MID 就在本地，只是格式/文件名不合判据（**值得补，8 个系列**）

| 系列 | MID（现查位置） | 缺口原因 |
|---|---|---|
| `dsi-phy-muxes-v2-20261116` | `<20261116145020.54586-1-…>`（`40-sent.txt:34`、`logs-v2-send.log:34`） | 文件名不是 `logs/sent-*`（`40-sent.txt` 在顶层） |
| `m4-camss-fixes-20261029` | `20261029123107.28705-1-…`（`SENT.md:11-12`） | README/SENT.md 里是裸 MID（无 `<>`） |
| `m1-pas-dtbfw-20261027` | `20261027132944.242550-1-…`（`SENT.md:7`） | 同上（裸 MID） |
| `m2-a2-linuxnext-20261027` | `20261027132949.242685-1-…`（SENT.md） | 同上 |
| `m2-2026-10-13` | `20261013020425.408928-1-…` 等（`README.md`） | 同上 |
| `pstore-ram-initrd-overlap-20261116` | `20261116040049.434247-1-…`（README） | 同上 |
| `q28-dispcc-v2-20261029` | `20261029123238.29877-1-…`（`SENT.md`） | 同上 |
| `m3-dwc3-v7-20261106` | `20261106110948.923409-1-…`（README，v8 cover） | 同上；但该线已被 `dwc3-v17` 覆盖，**优先级最低** |

> 两种补法任选：①在这 8 个目录各写一条 `logs/sent-<日期>.txt`（含 `Message-ID: <…>` 行，与既有发送日志同格式）；
> ②把脚本的 `.md` 正则放宽到「带反引号的裸 MID」并把 `*sent*.txt` 一并扫描（属脚本改动，非本轮范围）。
> 另：`m-gic-its-claim-20261024` 的 MID 被脚本认到了（`<20261024075856.835932-1-…>`）但 **fetch 失败** ⇒ 属「取不到线程」而非「没有 MID」，
> 该系列已被 M9 撤回（Marc Zyngier 否方案），**不必补**。

### B. 已投但本地无任何 MID（需 lore/patchwork 反查）
- `m4-camss-v2-20261031`：TASKS §7 M4 记「series 1197609 v2 两枚在审」⇒ 有 patchwork 号可换 MID，值得补（在审、会进 12-09 ping 批）。
- 其余（`camss-csiphy-24-v2-20261117` 等）目录内只有 `SENT-PREP.md`/`logs/` 无发送记录，未做断言。

### C. 从未投出 ⇒ 机器人评审不可能存在（**不补，登记为「无 MID 可核」**）
- 有明文裁决的：`kbuild-dtbinst-20261129`（`SENT.md`: 「未投递（决定不投，2026-11-29 父代理裁决，选 A）」）、
  `board-dts-conformance-20261201`（README「Status: draft only」）、`charger-icl-20261125`（M12 结项作废）、
  `dispcc-reset-v2-20261113`（备料，建议撤回 RFC）、`kaanapali-tnoc-periphid-20261127`（撤回为重复件）、
  `elden-dts-v12-20261201`（README 首行「**未投递**」）、`m3-1-v5-dt-resend-20261102`（v8 cover：「the 11-02 1/2 has no successor and should be ignored」）。
- 判为内部件/未投（目录内无 SENT.md、无 logs/sent-*）：`m3-3/m3-4/m3-6-2026-10-13`、`m3v5-fix-20261030`、`iris-rc5-20261130`、
  `camss-drop-contiguous-20261113`、`camss-icc-20261031`、`wl2868c-driver-20261028`（被 v2…v12 取代）、`m6-b5-v2-20261102`、
  `m4-camss-series-20261029-v3`、`wayland-navigation-intent-20261129`（RFC + issue 稿，走 phoc/GitLab 而非内核 ML）、
  `phoc-im-keyboard-grab-2026-10-18`（phoc 侧）。
  ⚠ 这一组是**「按本地证据判未投」**，不是逐条查证过的否定结论；若某个其实投过，只能从 lore 反查，属 B 类。

---

## 4. 矛盾与缺失证据（如实登记）

1. **任务描述与日志不一致**：任务说 `m3-v4` 有「7 条 [High]」，日志实际是 **6 High + 6 Medium = 12 条**（全树 High 7 = 6 + haptics 1）。本报告按日志。
2. **m8-mdss 的 5 条 = 3 个结论**：`1677541-4` 与 `-1` 是同一 Medium，`-3` 与 `-2` 是同一 Low（该系列曾重复投稿，lore 线程里有两份 cover 与一份 `?` 主题的邮件）。台账按 3 条登记即可，否则会重复计账。
3. **「已修」的版本定位有粗有细**：m3-v4 的 12 条我能指到**逐条 changelog**（v8 cover）与**现查代码**（v17），版本号只能确定「不晚于 v8、v5 折叠」——v5 的 cover 不在本地（`patches/upstream/m3v5-20261030/` 只有 README）。若需精确到 v5，得从 lore 取 v5 series。
4. **`m2-2026-10-13` 的 MID 有多个**（A1 撤稿件 + A2 + P3 三枚），补记录时要按实际在飞的那枚（A2 v3）写，别写成 A1。
5. **未核 31 的「未投」判断**（§3 C）依赖本地目录证据；本轮没有逐个去 lore 反查「是否投过」。

## 5. 来源

**本地（全部现查、逐字可复核）**
- `/tmp/brc-all.log`（2026-12-02 10:25Z 扫描原始输出）— key/级别/首句的唯一来源。
- `patches/upstream/m3-dwc3-v7-20261106/v8-0000-cover-letter.patch:95-240` — v4 十二条的逐条回应（本报告 §1.1 的主证据）。
- `patches/upstream/dwc3-v17-20261130/{v17-0001,v17-0002,v17-0003}-*.patch` — 现役代码（binding 形状 / `if (sw)` / `mux->lock` / SUSPHY / `role_get` / `fwnode_handle_put`）。
- `patches/upstream/dwc3-v17-20261130/v17-0000-cover-letter.patch:6-12,126-215` — v17=纯 rebase、v15/v16 的 sashiko 交互。
- `patches/upstream/haptics-v3-20261118/0006-*.patch`、`patches/upstream/aw86927-v4-prep-20261124/{v4-0006-*.patch,SENT.md}` — haptics 两条已修 + 发送史。
- `archive/topics/patches-upstream/elden-dts-v10-20261126/{v10-0001,v10-0002,v10-0000-cover-letter.patch}` — board-dts 四条。
- `patches/upstream/m8-mdss-v5-20261114/{0001,0002,0003,0000}-*.patch` — mdss 3 条（1/3、2/3 message 仍是旧说法）。
- `patches/upstream/aw88461-20261201-v3/{0000,0002}-*.patch` — TXEN/音量收尾。
- `patches/upstream/sm8750-tnoc-periphid-20261127/DRAFT-superseded-reply.txt` — 撤回依据。
- `scripts/bot-review-check.py:130-166` — MID 发现判据（§3 的成因）。

**lore 原始邮件（`t.mbox.gz` 现取，`timeout -k 5 40`）**
- `20261026123211.243224-1-…`（m3-v4 v4 线程，3 封 sashiko 共 12 条 + Krzysztof 回帖）
- `20261117052112.32527-1-…`（aw86927 v2 线程，sashiko 2 条 + Joonhoe Kim 3 封）
- `20261117052029.31900-1-…`（board DTS v7，sashiko 4 条）
- `20261113155635.1677541-1-…`（mdss v5，sashiko 3 条）
- `20261201103915.3503057-1-…`（novatek panel v2，sashiko 2 条）
- `20261111035731.940893-1-…`（adsp 全线程：v1/v2/v3 + 两封 sashiko）
- `20261130012603.189458-1-…`（dwc3 v17，sashiko：**found no issues**）

**Rejected**：patchwork `comments/` 端点（PITFALLS #814：sashiko 回帖不进 comments，本批实测仍为 0）；
`scripts/bot-review-check.py --json` 重跑（同一 MID 集合、~90 s，与既有日志等价，未重复消耗）。

## 6. 下一步（仅列真正值得做的）

1. 父代理据 §1 把 19 个「已修」+ 6 个「已过期」key 登记进 `versions/bot-review-handled.tsv`（本轮按约束未写）；登记文本可直接抄「证据」列一句。
2. §2 的 4 件真待办：只有 #1（panel 40Hz 顺序）与 #2（mdss 两条 message）值得立刻做——两者都是零风险、且对应系列都还在评审窗口内；#3 需先定策略，#4 等板件下一次实质改动。
3. §3 A 类 8 个系列补 `logs/sent-*.txt`（或让脚本认裸 MID），可把「未核 31」直接压到 ~10 个；`m-gic-its`、§3 C 的 16 个判为「无 MID 可核」即可，不必再花时间。
