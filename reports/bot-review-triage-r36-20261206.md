# 第三十六轮机器人评审 triage（r36，2026-12-06）— [High] 11 条判读

**范围**：只做 `out/bot-review-r36b.log` 里**未处理 [High] 11 条**（任务书预设「Medium 29 / Low 7 留给下一轮批量」；实测这批**已被逐条登记**、复扫未处理 0 ⇒ 见 §3 口径偏差说明）。
**判读纪律**：每条给「分类 + 可复现指针」，登记走 `scripts/bot-review-check.py --record <key> --note …`（台账 `versions/bot-review-handled.tsv` 只追加）。
**零外发、不碰设备、不改已投件、不 commit。**

## 0. 11 条分布（4 个系列）

| 系列 | High 条数 |
| --- | --- |
| `board-dts-conformance-20261201` | 3（全是 dwc3 双连接器系列的 sashiko 结论） |
| `m2-2026-10-13` | 2（drm/msm DPU gamma LUT） |
| `m4-camss-series-20261029-v3` | 4（csid-980 / csid gen3） |
| `wl2868c-v12-20261117` | 2（elden 板件 DTS，实为 2026-10-28 那代 wl2868c-v3 板件） |

> 说明：日志里 31 条 `[High]` 中 20 条已处理，剩 11 条 = 本表。日志对机器人标题**截断在 72 字符**（`=` 结尾），下表摘要沿用截断形态并以 `…` 标注，未自行补全原话。

## 1. 逐条判读

| 系列 | High 原话摘要（≤80字） | 分类 | 依据 | 处置 |
| --- | --- | --- | --- | --- |
| board-dts-conformance-20261201 | pm: Unbalanced pm_runtime_put_autosuspend on error path in __dwc3_…（key 67f2a581ad315adc） | **true-fixed** | v17 0003 把 mux 选择挪到 `pm_runtime_get_sync()` 之后，且失败路径不再 `goto out`（只 dev_err + 计数后继续 `dwc3_set_prtcap()`），故无「未取引用就 put」。指针 `patches/upstream/dwc3-v17-20261130/v17-0003:120-152`（`active_port = -1` 见 :151-152，注释「A failure here must not abort the mode change half-way」见 :120） | 已登记；本系列 v17 为准，不改 |
| board-dts-conformance-20261201 | usb: dwc3: Double-free/UAF of gadget/host resources on GPIO failur…（key c576ba261fd41bd4） | **true-fixed** | v17 0003 用 `mux_control_select()`（GPIO 直控路径已整体删除），失败写 `active_port = -1` 后继续；`current_dr_role` 不留旧值 ⇒ 不会二次 exit/双释放。指针同上 patch :137（select）、:151-152（-1） | 已登记；不改 |
| board-dts-conformance-20261201 | usb: dwc3: deadlock during suspend due to flush_work() on freezabl…（key da07a19c098a2c29） | **true-fixed** | `grep -c flush_work patches/upstream/dwc3-v17-20261130/*` 全 0 命中（含 0003）；角色切换改成 `mux_control_select()` 睡眠等待 + 异步 `queue_work` ⇒ suspend 期不再阻塞 | 已登记；不改 |
| m2-2026-10-13 | drm/msm/dpu: out-of-bounds read due to missing gamma_lut size check（key 0b7a73f6c3511ef4） | **true-open**（真 bug，修已在飞） | 证据（直读主线条）：`reports/artifacts/b17-20261117/mainline/dpu_crtc.c:831` `for (i = 0; i < PGC_TBL_LEN; i++)` 无条件读 `lut[i*2+1]`，前面只有 `if (!lut) return;`，无 `gamma_lut->length` 检查 ⇒ 小于 1024 项的 LUT 会越界读。上游仍未修。修已在飞：`[PATCH v2] drm/msm/dpu: reject undersized gamma LUT blobs`（2026-11-17 投，MID `20261117052046.32092-1`，2026-11-29 ping；`versions/bot-review-sent-mids.tsv:49` 可见 lore 落到该 subject） | 归 **M2/P3**（DPU 补丁线）；等 review，**本轮不修**（改的是上游在飞件对应代码，重发会撞版） |
| m2-2026-10-13 | drm/msm: GFP_KERNEL allocation in atomic_begin callback causes sle…（key efad3fde2738e630） | **true-open**（真 bug，未备料） | 同文件 `:886` `gc_lut = kzalloc_obj(*gc_lut)` 位于 `_dpu_crtc_setup_cp_blocks()`（`:847`），由 `dpu_crtc_atomic_begin()`（`:901`，`:1863` 注册）调用 ⇒ 原子上下文里 `GFP_KERNEL`。最小修法 = `atomic_check` 里把打好的 LUT 存进 `crtc` 的 state/私有缓冲（一次性分配），`atomic_begin` 只写寄存器；**>30 行且需重新备料** | 归 **M2 线新单枚**（任务号待开，附在 §7 M2 下）；本轮只登记 |
| m4-camss-series-20261029-v3 | media: camss: csid-980: stale AUP/RUP bits in reg_update and aup_u…（key dde8ce3e54bb6c4b） | **true-fixed** | v3 `0004-media-camss-csid-add-the-980-generation.patch` 把 `__csid_aup_update()`/`__csid_rup_update()` 改成「写 CMD 后立刻清位」：`:211-219`（`aup_update |= …` → `writel` → `aup_update &= ~…`）、`:239-247`（rup 同形）⇒ 逐流写不再把上一流的陈旧 RUP/AUP 位重发 | 已登记；不改 |
| m4-camss-series-20261029-v3 | media: camss: csid: INFO_RUP_DONE left masked in csid_configure_st…（key eb82b5920858b881） | **true-fixed** | v3 `0005-media-camss-csid-report-frame-starts-from-CSID.patch:48-52` 在 `csid_configure_stream()` 里 `writel(INFO_CAMIF_SOF \| INFO_RUP_DONE, …_IRQ_CLEAR(i))` 且 `mask = enable ? mask \| INFO_CAMIF_SOF \| INFO_RUP_DONE : mask & ~(…)` ⇒ `csid_isr()` 的 clear 分支可达（原 v2 只 mask 不 unmask） | 已登记；不改 |
| m4-camss-series-20261029-v3 | media: camss: csid: wrong dt_id in __csid_configure_rdi_stream()（key 4e1b1fe50784bacd） | **true-fixed** | v3 `0004-…-980-generation.patch:349` `u8 dt_id = port & 0x03;`（上接注释「CID: VC 3:0 << 2 \| DT_ID 1:0」），对齐上游 gen3 写法；原 `dt_id` 恒 0 的问题消失 | 已登记；不改 |
| m4-camss-series-20261029-v3 | media: camss: csid_set_stream() skips configure_stream() on stop a…（key 5d3bebde31debacf） | **false-positive**（对本系列） | 命中的门 `if (csid->phy.need_vc_update)` 是**上游既有代码**，本系列 9 个补丁里 `need_vc_update` 只在 `0003` 作为**未改动的上下文行**出现（`0003:62` 前缀是空格），即 pristine 就有；停流路径另有 `csid_set_power(0)` + 下次 `power(1)` 置位的兜底。复现判据：`grep -n need_vc_update wt/nt36536-20261201/drivers/media/platform/qcom/camss/camss-csid.c` → `:780` 门 + `:782` 清位，与 patch 无关。（注：台账指针写 775，实际在当前主线树为 **780**，属行号小幅漂移） | 已登记为 false-positive；若坚持要改属**独立 camss 修复线**，不进本系列 |
| wl2868c-v12-20261117 | arm64: dts: qcom: sm8750-lenovo-elden enables i2c10 with qupv3_2 d…（key eec47be03c1467ff） | **true-fixed** | 现在的板件已按依赖顺序展开：`archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0002` 里 `:128 &gpi_dma2` → `:132 &qupv3_2` → `:136 &i2c10`（先 enable 两个父节点再 enable i2c10）。本条 High 针对的是 2026-10-28 那代 wl2868c-v3 板件，已被后续版本覆盖 | 已登记；由 elden-dts 线承接，不另修 |
| wl2868c-v12-20261117 | arm64: dts: qcom: sm8750: wrong GPIOs in cci1_1_default and cci1_1…（key a617e4c8b20ebdf2） | **true-fixed** | wl2868c v5（2026-11-02）把 cci1_1 的 pin 由 gpio119/120 改为 gpio111/164，并在 commit message 里点名 cci2 pads（`archive/topics/patches-upstream/wl2868c-v5-20261102/v5-0003:13-15,177,192`）；后续 elden-dts 只描述 cci0/cci1 bus0 ⇒ `grep -c cci1_1 …/elden-dts-v10-20261126/v10-0002*.patch` = **0** | 已登记；不改 |

## 2. 分类计数（High 11）

| 分类 | 条数 | key |
| --- | --- | --- |
| `true-fixed` | 8 | 67f2a581ad315adc、c576ba261fd41bd4、da07a19c098a2c29、dde8ce3e54bb6c4b、eb82b5920858b881、4e1b1fe50784bacd、eec47be03c1467ff、a617e4c8b20ebdf2 |
| `true-open` | 2 | 0b7a73f6c3511ef4（DPU gamma LUT 越界，修已在飞）、efad3fde2738e630（DPU atomic_begin 里 GFP_KERNEL 分配，未备料） |
| `false-positive` | 1 | 5d3bebde31debacf（`need_vc_update` 门是上游 pristine 代码，非本系列引入） |

**本轮未改任何代码**：2 条 true-open 的修法都 >30 行，且 0b7a73 对应「已在飞」的上游补丁（重发会撞版）、efad3fde 需新备料 ⇒ 按纪律只登记 + 归任务号。

## 3. 登记后未处理数（复扫读数，2026-12-06）

复现命令（串行、读缓存）：

```
timeout -k 10 600 python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800 \
  > out/bot-review-r36-triage-rescan.log 2> out/bot-review-r36-triage-rescan.err
```

读数：`70 个目标，未核 33，机器人结论 121 条（未处理 0：High 0 / Medium 0 / Low 0）`，数据来源 `cache=148 net=26 sent-record=53`，rc=2（= 扫描不完整，仅因 33 条未核，非未处理）。

- **High 11 → 已处理 11**（本表全登记），复扫 High 未处理 = **0**。
- 同时发现：`versions/bot-review-handled.tsv` 里 **2026-12-06 已有 60 行**，其中 **`[Medium]`/`[Low]` 45 行**，已覆盖 r36b 的 Medium 29 / Low 7 ⇒ 复扫 Medium/Low 未处理也是 0。抽查 `5e7b02707983f1ad`/`35a2790560daad18`/`b446909fcfad792f`/`ccae275f247196f9`/`ca30027e18901a18` 均有实质三分类 + 指针（非占位「已读」），故**不是空登记**。

> **口径偏差（需下一轮确认，不自行改写）**：本任务书预设「Medium/Low 29/7 留给下一轮批量」，与实测读数（0 未处理）不一致。诚实记为：**这批 Medium/Low 今天已被逐条登记过**（notes 有实指），因此不存在待批量项；下一轮若要复核，只能做「抽检 notes 质量」而不是「首次判读」。
> **Medium/Low 29/7 留给下一轮批量** —— 实际已无待办（见上）；下一轮改做抽检。

## 4. 顺带发现

1. **台账行号小幅漂移**：`5d3bebde31debacf` 的指针写 `camss-csid.c:775`，当前主线树（`wt/nt36536-20261201`）实际为 **:780**（`:782` 清位）。不影响结论，未改台账旧行（台账只追加）。
2. **33 条未核维持原判**：与 `reports/bot-review-mid-coverage-r36-20261206.md` 的分类一致（类 A 文件名形态读不到 / 类 B 自述未投递 / 类 C 待人工判），本轮未再动覆盖逻辑（属工具 lane 范围）。
3. `m-gic-its-claim-20261024` 报 `http=404`（lore 取不到线程），与 r36b 相同，非本轮引入。

## 5. 收尾

- `bash scripts/check-doctor.sh --fast` → **FAIL=0 WARN=3**（墙钟 3.8 s）。3 条 WARN 全为存量 C 类、与本轮改动无关：① `HISTORY/days 落后`（跑一次 `scripts/gen-history.sh` 即消）；② `wt/t84-rotation-suggest` 该行待重审（主线线性前进，非漂移）；③ `coresight@lists.linaro.org` 订阅台账判据未核。
- 本轮**零外发、未碰设备、未改已投递件、未 commit**；产物 = 本报告 + `versions/bot-review-handled.tsv`（只追加）+ `TASKS/NEXT.md` §4.0 一行读数。
- 复扫原始输出留档：`out/bot-review-r36-triage-rescan.{log,err}`；doctor 输出：`out/doctor-fast-r36triage.log`。
