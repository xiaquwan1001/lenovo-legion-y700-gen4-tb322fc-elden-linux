# 机器人评审全扫 —— e 轮（2026-12-04，lane B）

> 触发 = `.pi/plans/2026-12-04-第六轮-派发/PLAN.md` §2 lane B / §4「B」；上轮基线 = `reports/bot-review-sweep-20261203-d.md`（d 轮）。
> 判据口径沿用 `PITFALLS #814`（判「有没有人回」只认 lore `t.mbox.gz`）+ `#817`（有「未核」永不报 0）。
> **窗口** = 上轮报告落盘 `2026-12-03T13:41Z` → 本轮收尾 `2026-12-03T22:08Z`（≈ 8.5 h；CST 2026-12-03 21:41 → 2026-12-04 06:08）。
> 写面 = **仅本文件**（PLAN §2 lane B 文件边界）。原始输出留 `/tmp/botsw-e/`（会话临时目录，不入仓）。
> **未改** `scripts/**`、`patches/upstream/**`、`TASKS/**`、`versions/bot-review-handled.tsv`；**未 `--record`、未回任何机器人、零外发、未碰设备**。
> `--mark-done` 调用次数 = **0**（理由见 §6：该参数在现版脚本里是 `--done-ledger` 的只读别名，写路径 `--record` 落 `versions/bot-review-handled.tsv`，出 lane B 边界）。

---

## 0. 结论摘要（e 轮 vs d 轮）

| 项 | e 轮读数 | d 轮 |
|---|---|---|
| ① `--self-test` | **24/24 PASS，rc=0** | 24/24 |
| ② 全扫 `--series-dir patches/upstream` | **58 目标 / 未核 35 / 结论 56（未处理 0：H0 M0 L0）/ `net=109` / rc=2**，2m32s | 57 / 34 / 56 / rc=2 |
| ③ 在飞系列 `--series`（5 个现行版本） | **rc=0**，21 次取件，结论 2 条（全部已处理） | 未单独跑 |
| ④ 窗口内**新**机器人回信 | **0 条**（全缓存 41 封机器人信，最新 = `2026-12-02T09:22:34Z` `sashiko-outbox-245292@kernel.org`） | — |
| ⑤ 覆盖补扫（工具取不到的 11 个目录，用 `--mid` 手给 MID） | **35 条结论（22 条未处理：6 High / 11 Medium / 5 Low）**，全部为 **2026-10-13 ~ 11-27 的历史回帖**，本轮回帖窗口内 0 条 | 只复核了 m2 两条 |
| ⑥ 台账迁移债（c/d 轮 P1） | **已落**：`versions/bot-review-handled.tsv` = 111 行，迁移行在场，故全扫 56 条全 `已处理` | 待 L0 执行 |
| 净结论 | 窗口内**没有需要现在改代码的新机器人意见**；rc=2 仍是「35 个覆盖缺口」造成的**诚实非绿**（非假红）。本轮真正的新增价值 = 把工具盲区里 22 条历史未处理项（含 6 High）挖出并逐条定性，其中 **0 条需要动代码** | — |

---

## 1. ① self-test

```
$ python3 scripts/bot-review-check.py --self-test
[selftest] 24/24 PASS
rc=0
```
24 条含 6 组变异测试（短路/缓存不失效/评级解析与去重/单封多线程一 key/跨版本同措辞/sashiko「no issues」不做未处理），全绿 ⇒ 判据本身未退化，下面两次扫描的 rc 可读。

## 2. ② 全扫（`--series-dir patches/upstream`，空缓存）

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --cache $(mktemp -d)
小结：58 个目标，未核 35，机器人结论 56 条（未处理 0：High 0 / Medium 0 / Low 0）
数据来源：net=109
rc=2   （耗时 2m32s）
```
- **rc=2 的含义**（`rc_for()`，`scripts/bot-review-check.py:243-256`）= 「无未处理评级 + 有未核」⇒ 按 #817 不报 0 是正确的；**未处理 0 ⇒ 无假红**。
- 56 条与 d 轮**逐 key 相同**（`key` 集合交并差 = 0 / 0）：19 High / 21 Medium / 16 Low，11 个系列同构（`nt36536-ts` 23、`m3-v4` 12、`m8-mdss-v5` 6、`board-dts-single` 4、`sm8750-adsp-nonsecure` 3、`haptics-v3` 2、`m8-mdss-v6` 2、`novatek-panel-v2` 2、`aw88461-v3` 1、`sm8750-tnoc-periphid` 1）。**全部 `状态: 已处理`**（= d 轮 P1「台账追加 51 行新口径 key」已执行完毕，`versions/bot-review-handled.tsv` 现 111 行）。
- 发件人分布：**`sashiko-bot@kernel.org` 56/56**。本轮所有已取到的 124 个线程缓存里，**lkp / 0day / syzbot 回信 = 0 封**（`is_bot()` 认定的 41 封唯一的机器人信全部来自 sashiko）。

## 3. ③ 在飞系列定点扫（`--series`）

现行版本（都带 `logs/sent-*` 或 SENT 记录的实发件）：
`nt36536-ts-20261201-v5-20261202`、`novatek-nt36536-panel-v3-20261202`、`m8-mdss-v6-20261202`、`dwc3-v17-20261130`、`sm8250-widgets-20261202`（并抽跑 `aw88461-v3`、`coresight-moduletable`、`sm8750-tnoc-periphid`）。

```
$ python3 scripts/bot-review-check.py --cache <cache> \
    --series patches/upstream/nt36536-ts-20261201-v5-20261202 \
    --series patches/upstream/novatek-nt36536-panel-v3-20261202 \
    --series patches/upstream/m8-mdss-v6-20261202 \
    --series patches/upstream/dwc3-v17-20261130 \
    --series patches/upstream/sm8250-widgets-20261202
小结：5 个目标，未核 0，机器人结论 2 条（未处理 0：High 0 / Medium 0 / Low 0）
数据来源：net=21
rc=0
```
2 条 = `m8-mdss-v6` 的 `f92334475c4e5a62`（Medium，unattached INT2 domain reset）+ `b2e93761d1d04e7a`（Low，binding 措辞），两条均已登记（d 轮结论 = 「成立但只改文本，v7 不发」）。**在飞系列窗口内零新意见。**

## 4. ④ 窗口内「新回复」判定：0 条

| 证据 | 读数 |
|---|---|
| 全缓存（124 个 `t.mbox.gz`，含补扫）里机器人信的 `Date:` 最大值 | `2026-12-02T09:22:34+00:00`（`sashiko-outbox-245292@kernel.org`，m8-mdss-v6 的 Low） |
| 本轮窗口起点 | `2026-12-03T13:41Z` |
| ⇒ 窗口内新机器人信 | **0** |
| 窗口内新人类 reviewer 信 | 不在 lane B 范围（归 lane A 的 D10 巡检） |

## 5. ⑤ 覆盖补扫：35 个未核里 11 个是**工具可修**的假未核

35 个未核的真实构成（逐条见全扫 stderr）：**24 个从未投递**（判据 = 对 24 个目录 grep `Result: 250|已投|已发送`，12 个零命中；另 12 个命中者逐个读 README 首段，抽查其中 8 个确认均为 draft/作废/不投：`charger-icl`「已被上游覆盖，不投」、`sm8750-eas-capacity`「draft only」、`elden-dts-v12`「未投递」、`drm-panel-failed-state-20261203`「不发送，SEND.sh exit 99」、`m4-camss-series-*-v3`「未发」、`m6-b5-v2`「未发送」、`board-dts-pending`「不单独发版」、`iris-rc5`=本机件重放）+ **11 个真投过但 `patch_mids()` 取不到 MID**。

对后 11 个用工具自带 `--mid` 手给 MID 重扫（不改脚本），得到 d/c 轮都没看见的 **35 条历史结论（22 条未处理）**：

| 目录 | MID 来源为何被 `patch_mids()` 漏 | 结论数 / 未处理 |
|---|---|---|
| `m2-2026-10-13` | MID 写在 `README.md` 的**反引号**里（无 `<>`），`scripts/bot-review-check.py:162` 要求 `<…>` | 2 / **2 High** |
| `m3-dwc3-v7-20261106` | MID 在 `artifacts/send-email-dry-run.log` / cover `.patch` 正文散文行 | 21 / **9（2H 6M 1L）** |
| `wl2868c-driver-20261028` | MID 在 `0000-cover-letter.patch` 散文行（行首不是 `Message-ID:`） | 11 / **11（2H 5M 4L）** |
| `kaanapali-tnoc-periphid-20261127` | MID 在 `v1-0000-cover-letter.patch` 正文 | 1 / 0（已登记） |
| `pstore-ram-initrd-overlap-20261116` | `logs/40-sent.txt` 不以 `sent-` 开头（`:154`） | 0 |
| `dsi-phy-muxes-v2`、`m1-pas-dtbfw`、`m2-a2-linuxnext`、`m4-camss-fixes`、`q28-dispcc-v2` | 同上三类（README/SENT/`*sent*.txt`） | 0 |
| `m-gic-its-claim-20261024` | 取线程得**空 body**（curl rc=0）⇒ 记「未核」，`net_get()` 文案误报成 `fetch failed rc=0`（`:95-96`） | 未核 1 |

`m3-dwc3-v7` 那 21 条里 **12 条已登记**（正是 `reports/bot-review-backlog-triage-20261202.md` §1.1 清账的 v4 十二条），交叉印证账本一致。

### 5.1 [High] 逐条判真伪（6 条，全部**不需要现在动代码**）

| # | key | 断言（原句截断） | 判定 | 文件:行号 + 判据 |
|---|---|---|---|---|
| H1 | `0b7a73f6c3511ef4` | `_dpu_crtc_get_gc_lut()` 越界读（m2 线程） | **真缺陷（上游既有）+ 修件在飞未合** → 维持 d 轮判定，只需盯 | `build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c`：`grep -c 'gamma_lut->length'` = **0**（7.4-rc3 仍未修）；修件 `patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch:48-55`。静默 ≈ 17 天 |
| H2 | `efad3fde2738e630` | `atomic_begin` 路径 `kzalloc_obj(GFP_KERNEL)` ⇒ sleep in atomic（m2） | **严重度误报**（代码事实真、危害不成立） | `dpu_crtc.c:886` 经 `:931` 落在 `dpu_crtc_atomic_begin()`；但 `build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c:248` = `drm_atomic_helper_commit_planes(dev, state, 0)`（`nonblock=0`）⇒ commit_tail 在 workqueue、可睡眠，`GFP_KERNEL` 合法 |
| H3 | `7b85a629a3e22173` | `dwc3_role_mux_init()` race + 反序拆除（m3-dwc3 v7/v8 线程） | **已在 dwc3-v17 修** | `patches/upstream/dwc3-v17-20261130/v17-0003-…patch:495`（`mux->ready = false` 在持 `mux->lock` 下先拒新请求）、`:633`（两枚 switch 注册完才置 `ready = true`）、`:641-650`（先 `dwc3_role_mux_exit()` 再 `cancel_work_sync()`，注释即该条原意） |
| H4 | `c15a5647bff496f4` | `dwc3_mux_role_set()` 撕裂 port/role 状态（同上） | **已在 dwc3-v17 修** | 同 patch `:215`（`desired_port` 与 `desired_dr_role` 在同一 `dwc->lock` 临界区内发布）、`:236-243`（`dwc3_set_mode_port()`）、`:444`（mux_role_set 改用 `dwc3_set_mode_port(..., selected)`） |
| H5 | `eec47be03c1467ff` | `sm8750-lenovo-elden` 在 `qupv3_2` 未启用时启用 `i2c10`（wl2868c 10-28 系列） | **已在 elden-dts v10 修**（且系列已被取代） | `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0002-…patch:132-137` = `&qupv3_2 { status = "okay"; }` 先于 `&i2c10 { status = "okay"; }`；日常线现查同形 `build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2581-2583` / `:2134-2135` |
| H6 | `a617e4c8b20ebdf2` | `cci1_1_default` / `cci1_1_sleep` 用错 GPIO（gpio119/120 属 cci2_1） | **技术判断成立，但对象已作废**（CCI 节点从未再提交）⇒ 记备忘 | 佐证：`build/elden-tree/arch/arm64/boot/dts/qcom/sm8650.dtsi:6452-6459`（`cci2_1_default` = gpio119/120）与 `:1558-1559`（`pinctrl-sm8750.c` 两脚为 `cci_i2c_sda/scl`）；现行上游线**只启用 bus 0** 且覆盖 pinctrl：`build/daily/…/sm8750-lenovo-elden.dts:2257-2261`、`:2305-2309`（`pinctrl-0 = <&cci0_0_default>` / `<&cci1_0_default>`）⇒ bus1 的 pads 根本不被 claim，H6 的失败模式在当前件上不发生。**若将来提交 CCI/相机节点，必须先核 gpio111/164 vs 119/120** |

官方 56 条里的 19 条 High **全部 `已处理`**（台账命中）；d 轮抽核的两条判据本轮复跑仍成立（`nt36536-ts` 0007 先 `kmalloc`+`memcpy` 再 `spi_write`；`m8-mdss-v5` 5 条属「v5 被 v6 取代」的过期项）。

### 5.2 [Medium]/[Low] 分类（补扫的 16 条）

| 判定 | 条数 | 明细 |
|---|---|---|
| **已过期（系列被取代 / 结构重做后不适用）** | 14 | wl2868c `89ab9664659371ae`/`85e4f65ca7c766d0`/`ca1f8a81a279f37f`/`ad8ad62e83b4e8d1`/`490567b906669a05`（相机 compatible 未文档化、缺 boot 基建、`cci*_i2c1` disabled 却 claim pins）= 该系列 10-28 版作废且节点未再提交；v10 用「只启用 bus0 + 覆盖 pinctrl」取代 ⇒ 5 条 Medium 的失败模式消失 |
| 同上（binding 形状） | 4 Medium + 1 Low | m3-dwc3 `a9c30db6911cf7f4`/`052f6f7f37a0c7d9`/`db0d03a7dfd022d5`（端口/required 形状）、`818971978c3b38ca`/`219180427d74517a`（hs-port pattern）、`d16c7e7c280d6143`（port@2 缺失）、`41a52e901edbe662`（Low，port@2 建模）⇒ v17 已整体重构为 `port@0` 下 `endpoint@0/endpoint@1`：`v17-0001-…patch:60-83`（`required: [usb-role-switch, mux-state]` + `'^endpoint@([2-9a-f]\|[0-9a-f]{2,})$': false` + `oneOf` 反向 const），port@2 概念整体移除 |
| **真待办** | **0** | — |

## 6. 未处理 / 未核计数（与上轮差异）

| 口径 | e 轮 | d 轮 | 差异来源 |
|---|---|---|---|
| 目标数 | **58** | 57 | 新增 `patches/upstream/drm-panel-failed-state-20261203/`（2026-12-03T23:09 落件，README 明写「**不发送**，`SEND.sh` 硬编码 `exit 99`」）⇒ 进「未核」是**正确且预期**的，不是回归 |
| 未核 | **35** | 34 | 同上 +1 |
| 官方口径未处理 | **0** | 0 | 台账 51 行迁移已落（111 行） |
| 补扫（`--mid`）口径未处理 | **22**（6H/11M/5L） | d 轮只看 2 条 High | 本轮把 11 个假未核目录全部取出并定性；**22 条均判「不需动代码」** |
| 全扫 rc | **2** | 2 | 未核 35 造成，非假红 |

**为什么本轮不 `--record` 那 22 条**：`--mark-done` 是 `--done-ledger` 的只读别名（`scripts/bot-review-check.py:570-572`），写路径是 `--record`，落 `versions/bot-review-handled.tsv`——**出 lane B 文件边界**（PLAN §2）。登记命令与处置文案已备好，交 L0（下一节）。

## 7. 待 L0 处置

| # | 事项 | 证据 | 最小动作 |
|---|---|---|---|
| P1 | 22 条历史项未进台账（若 L0 要在「修覆盖面前」先消红，需先登；否则改完覆盖面全扫会翻 rc=1） | §5.1/§5.2 逐条 key | `python3 scripts/bot-review-check.py --record <key> --note "<§5 判定一句>"`，key 与文案：H3 `7b85a629a3e22173`「v17 0003:495/633/641-650 已修」、H4 `c15a5647bff496f4`「v17 0003:215/236-243/444 已修」、H5 `eec47be03c1467ff`「v10 0002:132-137 已修」、H6 `a617e4c8b20ebdf2`「系列作废；CCI 未再提交，将来提交前必核 gpio111/164」、H1 `0b7a73f6c3511ef4`「真缺陷，修件在飞（dpu-gamma-lut v2）」、H2 `efad3fde2738e630`「严重度误报（msm commit_tail nonblock=0）」+ §5.2 的 16 个 M/L key（每条一句「已过期/被 v17 结构取代」） |
| P1 | `patch_mids()` 三类盲区，共造成 11 个假未核 | `scripts/bot-review-check.py:154`（只认 `sent-*` 前缀）、`:162`（强制 `<…>` 包裹）、`:165`（只读 `.patch` 前 4000 B 且要行首 `Message-ID:`） | 改法沿用 c 轮 §4.3 更正版：正则放宽为 `[0-9]{14}\.[0-9]+-\d+-xiaqinghuan@…`（不要 `<>`）、`logs/*sent*`、`.patch` 全文散文 `<mid>`；**前置门禁** = 先按 P1 上一条登记 22 条，否则全扫立刻翻 rc=1（真红但会掩盖新红） |
| P2 | H1（gamma LUT）静默 ≈17 天 | §5.1 H1 | 若要 ping，先过 `scripts/send-approval.sh --request`；本轮**零外发** |
| P2 | `net_get()` 失败文案把「空 body / curl rc=0」误报成 `fetch failed rc=0`（本轮 `m-gic-its-claim` 命中） | `scripts/bot-review-check.py:95-96` | 一行：`raise RuntimeError("empty body (curl rc=0)" if r.returncode == 0 else "fetch rc=%s" % r.returncode)` |
| P2 | 未投递备料目录（24 个）恒进「未核」 | 58 目标 / 24 个 draft | 可考虑读 `SEND.sh` 的 `exit 99` 或 README「未投递」做**显式**跳过并在 stderr 打「已知不投」；不做也不算错（当前 rc=2 是诚实的） |

## 8. 本轮边界声明（复核用）

- 只读 + 单文件写：`reports/bot-review-sweep-20261204.md`。原始输出（`scan.txt`/`scan.stderr`/`inflight.*`/`mid-*.txt`）在 `/tmp/botsw-e/`，缓存 `/tmp/botsw-cache-Arv6/`，**均不在仓内**。
- 未改 `scripts/**`、`patches/upstream/**`（`git diff --quiet -- patches/upstream` 仍真）、`TASKS/**`、`versions/bot-review-handled.tsv`；**未 `--record` / 未 `--mark-done`**；未发任何邮件或 API 写；未连设备。
- 网络面 = lore `https://lore.kernel.org/all/<mid>/t.mbox.gz` 只读 GET（`net=109 + 21 + 补扫 ≈ 146` 次）。
- gate 复核：`bash .pi/plans/2026-12-04-第六轮-派发/gate.sh --lane b`。
