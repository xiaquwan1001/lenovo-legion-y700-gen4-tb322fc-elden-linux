# 机器人评审全扫 · 2026-12-04（e 轮 / 第十轮 lane D · reviewer）

## 三行结论

1. **self-test 39/39 PASS（rc=0）**；全扫 **rc=2**、**61 个目标 / 未核 35 / 机器人结论 61 条（19 High · 24 Medium · 18 Low）/ 未处理 0（High 0 · Medium 0 · Low 0）**，`net=114`。
2. **43 条 `[High]`/`[Medium]` 逐条取证完毕**：41 条「真缺陷（其中 37 条已在后续版本修到，4 条经 12-03 裁决为成立但不改代码/仅披露）」+ **2 条「误报」**（`993aa7f0ae4bd8bc` 描述符偏移、`1073552cbe03401e`/`8dd4b7ec8824c304` 校验和偏移），**0 条「需人裁（未裁）」**。
3. **key 迁移债未恶化**：`台账 key 114 个；新口径命中 61（= 本轮全部 61 条结论都在新口径 key 下兑住）；仅旧口径兑住 0；无法映射 0`（上一轮 d 轮 = 112 / 57 / 0 / 9；c 轮是 51/56 的假红风险）⇒ **「入口 mid 一变就全扫假红」的债为 0**；残留的是 51 行旧口径**冗余**行（hygiene，非阻塞）。

- 扫描窗口：`2026-12-04T06:4xZ → 06:5xZ`（UTC）；脚本 `scripts/bot-review-check.py` md5 = **`5d571ab8aa527978aca8288718a46d2d`**（= d 轮记录值，未变；`git diff` 对该文件为空）。
- 只读：**零外发、零台账写、零系列文件改动、零设备接触、不续轮。**

---

## ① self-test 读数

```
$ timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
[selftest] 39/39 PASS        # rc=0
```

无退化（d 轮 39/39、c 轮 34/34→复跑 39/39）。

## ② 全扫读数（正式读数 = 本次唯一一次运行）

```
$ timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" > /tmp/e-sweep.log 2>&1
RC=2

$ grep -E '数据来源|小结' /tmp/e-sweep.log
数据来源：net=114
小结：61 个目标，未核 35，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）

$ for s in High Medium Low; do printf "%s=" $s; grep -c "^\[$s\] " /tmp/e-sweep.log; done
High=19
Medium=24
Low=18
```

| 项 | 读数 | 说明 |
|---|---|---|
| rc | **2** | = **扫描不完整**（35 个目标取不到 MID/线程）；未处理项为 0 时才可能是 2 |
| 目标数 | **61** | 与 d 轮同（无新系列目录进扫） |
| 未核 | **35** | = **取不到 MID 的诚实口径**，**不是「没有机器人回复」**（工具逐条 stderr 打印判据，见下表与 §⑥） |
| 结论条数 | **61（19H/24M/18L）** | 与 d 轮逐项一致 ⇒ **本轮无新增机器人结论**（最后一封仍是 04:19:24Z 的 `[Low]` panel v3） |
| 未处理 | **0（0H/0M/0L）** | 61 条全部在台账（`versions/bot-review-handled.tsv`）兑住 |
| net | 114 | 与 d 轮正式读数同值（无 lore 瞬断） |

未核 35 条（照抄工具输出，**判据未成立 ≠ 没有机器人回复**）：`ath12k-bdf-20261201`、`board-dts-conformance-20261201`、`board-dts-pending-20261202`、`camss-csiphy-24-v2-20261117`、`camss-drop-contiguous-20261113`、`camss-icc-20261031`、`charger-icl-20261125`、`dispcc-reset-v2-20261113`、`dsi-phy-muxes-v2-20261116`、`elden-dts-v12-20261201`、`iris-rc5-20261130`、`kaanapali-tnoc-periphid-20261127`、`kbuild-dtbinst-20261129`、`m-gic-its-claim-20261024`（**取到 MID 但线程 404**）、`m1-pas-dtbfw-20261027`、`m2-2026-10-13`、`m2-a2-linuxnext-20261027`、`m3-1-v5-dt-resend-20261102`、`m3-3-2026-10-13`、`m3-4-2026-10-13`、`m3-6-2026-10-13`、`m3-dwc3-v7-20261106`、`m3v5-fix-20261030`、`m4-camss-fixes-20261029`、`m4-camss-series-20261029-v3`、`m4-camss-v2-20261031`、`m6-b5-v2-20261102`、`phoc-im-keyboard-grab-2026-10-18`、`pstore-ram-initrd-overlap-20261116`、`q28-dispcc-v2-20261029`、`rebase-20261204`、`sm8750-battmgr-silent-success-20261202`、`sm8750-eas-capacity-20261202`、`wayland-navigation-intent-20261129`、`wl2868c-driver-20261028`（34 个「无 `logs/sent-*`、`.patch` 无 `Message-ID`」+ 1 个线程 404）。与 d 轮未核名单**同集合**。

---

## ③ `[High]` / `[Medium]` 逐条判定（43 条，全部取过证）

判定四选一：**真缺陷（含已修/已裁决不改）** / **误报** / **已修** / **需人裁**。为保证可核，每条给「现查文件:行」级证据。
共同取证命令见 §⑥；`legacy←` 表示该新口径 key 在台账里是**迁移行**（`supersedes legacy key …`），实质判定文本在旧口径行，两者我**都读了**。

### ③-1 `aw88461-20261201-v3`（1 Medium）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `5ede47293a961b96`（legacy←`24c60ae94d4a7bf9`） | aw88461: incomplete TXEN and volume reset | **真缺陷 / 已修** | `patches/upstream/aw88461-20261201-v3/0002-…speaker-a.patch:220` `+ if (regmap_update_bits(map, AW88461_SYSCTRL, AW88461_TXEN, 0))`、`:223` `+ if (regmap_update_bits(map, AW88461_SYSCTRL2, AW88461_VOLUME, 1023))`；v3 cover 明列「aw88461_down() now also drops TXEN and restores the volume to 1023」 |

### ③-2 `board-dts-single-20261113-sent-20261117`（3 Medium）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `84ee2999fceacfef`（←`9b9f8f3ac52e5a8f`） | undocumented `lenovo,elden` compatible | **真缺陷 / 已修** | `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0001-…Y700.patch:27` `+              - lenovo,elden`（qcom.yaml SM8750 段）；v10-0002:78 的同名 compatible 因此有据 |
| `fe3fd0ec31ea2820`（←`c0e6b47065364263`） | undocumented `willsemi,wl2868c` compatible | **真缺陷 / 已过期（本系列不再动作）** | binding 由独立 wl2868c 系列提供并**已进 linux-next**（v10 cover 引「84e67d2ee13f in regulator.git for-7.5」）⇒ 不是误报，是「已由别的系列消解」；台账口径「已过期」标注正确 |
| `78e2e8c82b5c7fbb`（←`d51f65210c17173f`） | `sm8750-lenovo-elden.dts` lacks core boot | **真缺陷 / 已过期（范围外且维护者接受）** | v10 cover 原文「Not described, not claimed … boots nothing by itself」 + `archive/…/v10-0001-…patch` 补丁体含 `Acked-by: Krzysztof Kozlowski`（`SENT.md:11,16` 记 v8 给出、v9 漏带、v10 补回）⇒ 判定成立，处置=书面划界 |

### ③-3 `drm-panel-failed-state-20261203`（2 Medium）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `50f60164743a4464` | `drm_panel_disable()` skips disable when not enabled | **真缺陷（告警误导）/ 已修**；机器人后半句「应该照常调 disable」**不成立** | `patches/upstream/drm-panel-failed-state-v6-20261204/0001-…patch` hunk `@@ -743,12 +763,15 @@`：`+ if (!panel->prepare_failed)` `dev_warn(…Skipping disable…)`、随后 `+ goto exit;`——**只抑制误告警**，`!enabled` 时仍跳过回调（补丁注释「A quick prepare() failure is an expected reason … only the warning is dropped」），与既有 ABI 语义一致 |
| `49ee5ce8ead06915` | unlocked access + TOCTOU race on `prepare_failed` | **真缺陷 / 已修** | 同 patch hunk `@@ -627,6 +630,18 @@`（`+ mutex_lock(&panel->follower_lock);` 前移到 `prepare_failed` 读取之前）与 `@@ -638,11 +653,9 @@`（早退在锁内、`goto exit` 统一出口） |

### ③-4 `drm-panel-failed-state-v5-20261204`（1 Medium）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `a03a53c6bd7a6b3d` | unlocked `prepared`/`enabled` checks race with `prepare_failed` | **真缺陷 / 已修（v3 已实发 04:03:32Z）** | v6 目录 0001 的**四个 helper 全部**在状态检查前取锁：`@@ -581,17 +581,20 @@`(patch:40)、`@@ -627,6 +630,18 @@`(:65)、`@@ -683,12 +696,17 @@`(:97)、`@@ -733,6 +751,8 @@`(:117)；`prepare_failed` 字段与其 kernel-doc 在 `@@ -280,6 +280,14 @@`(:146-157) ⇒ `prepared && prepare_failed` 不可并存，机器人所述 unprepare 态泄漏路径不可达 |

### ③-5 `haptics-v3-20261118`（1 High）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `52d0110f513fe605`（←`a10cdd369ae762af`） | aw86927: race in `aw86927_close()` and unbind queues | **真缺陷 / 已修** | `patches/upstream/haptics-v3-20261118/0006-…stop-playback-over-suspend-and-on-shut.patch:147` 与 `:195` `+ disable_work_sync(&haptics->play_work);`（devm 复位动作前 drain 并保持关闭） |

### ③-6 `m3-v4-20261026`（6 High / 6 Medium → 系列已被 `dwc3-v17` 取代，按**现役代码**取证）

| key | 结论 | 判定 | 证据（现查 `patches/upstream/dwc3-v17-20261130/v17-000{1,2,3}`） |
|---|---|---|---|
| `17ba61d4f6112f23`（←`618b4eb177db797c`）| M: mux-state if-then 允许重复值 | 真缺陷/已修 | v17-0001:83 `oneOf:`（互补约束）、:56 `required: [mux-controls]` |
| `363cebd2d68e2e4a`（←`49f61afdff7a7173`）| M: port 缺 endpoint 校验 | 真缺陷/已修 | v17-0001:147/153 `unevaluatedProperties: false`（port@0 走 `graph.yaml#/$defs/port-base`） |
| `863ef5faff8173b1`（←`7f5bbabb1a78172f`）| M: 自定义 mux 属性/约束不全 | 真缺陷/已修 | v17-0001:123 `mux-controls:`（标准属性替代 `port-select-gpios`）、:56 then 分支 required |
| `0ded4945f5d4e2c6`（←`860eb548d05f0813`）| H: `usb_role_switch_at_endpoint` 不传 -EPROBE_DEFER | 真缺陷/已修 | v17-0002:60 `+usb_role_switch_at_endpoint(struct fwnode_handle *fwnode)`、:50 `ERR_PTR(-EPROBE_DEFER)` |
| `1dac834dbbfc15f1`（←`f0c43ac0da432e72`）| H: `dwc3_mux_role_*` 里 `dwc->lock` 递归自死锁 | 真缺陷/已修 | v17-0003:283 `+ struct mutex lock;`、:566 `mutex_init(&mux->lock)`、:396/494/609 `mutex_lock(&mux->lock)` |
| `31d069763f745243`（←`2b0f663c01e5a5c5`）| H: 控制器无 `usb-role-switch` 时 mux 不可达 | 真缺陷/已修 | 同 `17ba61d4` 的 binding 强制 + v17-0003 `mux->ready` 门控 |
| `852176ce9aa06b7b`（←`f6e7d75697359342`）| H: `dwc3_role_mux_init()` 初始化竞态/退出无清理 | 真缺陷/已修 | v17-0003:405 `if (!mux->ready)`、:495 `mux->ready = false;`、:633 `mux->ready = true;` |
| `55acbd470c97289f`（←`af3025aa11b16ff6`）| H: same-role mux 时 SUSPHY 未清 | 真缺陷/已修 | v17-0003:169 `+ dwc3_enable_susphy(dwc, false);` |
| `212621b4351e2629`（←`05d8668c1e9d9665`）| H: `dwc3_mux_role_get()` 隐藏 pending role | 真缺陷/已修 | v17-0003:457 `+static enum usb_role dwc3_mux_role_get(...)` 直接返回 `port->role` |
| `8bcb1e2956378c5d`（←`1ddd55ef5d91a179`）| M: `dwc3_role_mux_init()` 错误路径 fwnode 泄漏 | 真缺陷/已修 | v17-0003:330 与 :424 `fwnode_handle_put(...)`（退出/错误路径全覆盖） |
| `67c78bae96f962d4`（←`57f624d447e33886`）| M: `mux->error` 上报破损且竞争 | 真缺陷/已修 | v17-0003:145 `+ mux->ports[mux_port].errors++;`（去掉 sticky error，按端口计） |
| `1b215070f6d16e9f`（←`c1dd84534223d868`）| M: `dwc3_mux_role_set()` 缺 `dwc3_pre_set_role()` | 真缺陷/已修（**采纳在后续 v17，不在 v4**） | v17-0003:436 `+ dwc3_pre_set_role(dwc, selected_role);`；但 v4 当时的 cover 写「not adopted in this series」（`m3-v4-20261026/0000-cover-letter.patch:131-133`）⇒ 见 §⑤ 第 3 条口径注 |

### ③-7 `m8-mdss-v5-20261114` / `m8-mdss-v6-20261202`（3 Medium）

| key | 结论 | 判定 | 证据（现查） |
|---|---|---|---|
| `c3f6591fad5a5f2e`（←`5d5d4237c5dab221`）| M: unattached INT2 domain reset | **真缺陷（事实成立）/ 已过期（书面答复，代码按实测保留）** | v5 cover + 3/3 message 正面答复「mdss node does not attach that domain …」，且 3/3 带 Abel/Dmitry/Konrad 三个 `Reviewed-by`（`reports/bot-review-backlog-triage-20261202.md:72`） |
| `3b1b6cbdca00265a`（←`d16afe24cd91c6ee`）| M: 同上（重投线程 `…1677541-4`） | 同上 | 同 `c3f6591fad5a5f2e`（同因重报） |
| `f92334475c4e5a62` | M: unattached INT2（v6 线程） | **真缺陷（事实成立）/ 不改代码，处置=message 披露** | `patches/upstream/m8-mdss-v6-20261202/0000-cover-letter.patch:18` 与 `0001-…mdss-common.patch:9`「DISP_CC_MDSS_CORE_INT2_BCR, which belongs to the second MDSS core domain」；裁决记录 = `reports/mdss-v6-bot-triage-20261203.md`（判「成立+需澄清」，v7 不发） |

### ③-8 `nt36536-ts-20261201`（11 High / 9 Medium；现态 = **v4 已实发 2026-12-02T06:14Z**）

| key | 结论 | 判定 | 证据（现查 `patches/upstream/nt36536-ts-20261201/`） |
|---|---|---|---|
| `1a94e8ce5a7a0b75`（←`aae9a4dfd0e1c5e3`）| H: 缺 `dev_set_drvdata()` ⇒ suspend/resume 空指针 | 真缺陷/已修 | `0002-…split-bus-independent-core-out.patch:250` `+ dev_set_drvdata(dev, data);` |
| `04ffc5e0325a32e5`（←`66d7a60755f6e7e0`）| H: suspend/resume NULL deref | 真缺陷/已修 | 同上 |
| `ba5df9b898cd93b2`（←`170b1dbb16b50fbf`）| H: 缺 `dev_set_drvdata()`（v1 第三封） | 真缺陷/已修 | 同上 |
| `417e9e2893db0501`（←`39330c908502ebef`）| M: `device_get_match_data` 对 `spi_device_id` 返回 NULL | 真缺陷/已修 | `0002:390` `+ i2c_get_match_data(client)`、`0003:204` `+ spi_get_device_match_data(spi)`（胶水层各查各的表） |
| `d1946628f0f0575f`（←`5ac1100dd938a066`）| H: X/Y 轴设置破损（chip_id 0） | 真缺陷/已修 | `0005:273-282`：`+ if (width) input_set_abs_params(ABS_MT_POSITION_X…) else input_set_capability(input, EV_ABS, ABS_MT_POSITION_X)`（Y 同），**在** `touchscreen_parse_properties()` 之前；其后缺尺寸即 `dev_err(…missing)` + `-EINVAL` |
| `8b02c72dd5208bcd`（←`d01d6c6c1fecbed1`）| H: DT 轴设置破损（v2 换词同因） | 真缺陷/已修 | 同上 |
| `21aa562412a83de4`（台账直接行）| H: X/Y 轴设置破损（v2 线程重复上报） | 真缺陷/已修 | 同上（同因重报，非新问题） |
| `fefe41f274e0b31c`（←`a89f080b765d436d`）| H: 报文 offset 差一（payload） | 真缺陷/已修 | `0005:391` `+ #define NVT_TS_NT36XXX_PACKET_SIZE 108`、`0005:135-137` 记录从 `data->buf[i * NVT_TS_TOUCH_SIZE]` 起（= buf[0]） |
| `9a30303b461a5893`（←`d0e66e9f9b10293a`）| H: `nvt_ts_spi_write()` DMA from stack | 真缺陷/已修 | `0007:716` `+ xfer = kmalloc(count, GFP_KERNEL);`、`:721` `+ error = spi_write(spi, xfer, count);`（注释「spi_write() does not bounce the buffer」） |
| `bf2a128c0b050eba`（台账直接行）| H: 同上（v2 线程重复） | 真缺陷/已修 | 同上 |
| `2493489a48963c6c`（←`3da0ca16623ae76f`）| H: 缺 `linux/bitfield.h`（FIELD_GET） | 真缺陷/已修 | `0005:62` `+ #include <linux/bitfield.h>` |
| `8a305b1a24f84bba`（←`20863e3b63ea8186`）| H: 同上（另一线程） | 真缺陷/已修 | 同上（`0007:107` 该 include 上下文承接） |
| `def1c6cab7bf8dbc`（←`eedb7529d7ce6975`）| M: 未注册 `ABS_MT_TOUCH_MAJOR`（v1） | 真缺陷/已修 | `0005:280-281` `+ if (chip->reports_width)` `input_set_abs_params(input, ABS_MT_TOUCH_MAJOR, 0, 255, 0, 0);`（NT36536 的 `+ .reports_width = true` 在 `0005:332`） |
| `53d7847afecde0eb`（←`0ec9351ea2687338`）| M: 同上（v2 6/7） | 真缺陷/已修 | 同上 |
| `a281e14e71f8aa99`（←`d123e9f4148a5c08`）| M: 同上（v2 5/7） | 真缺陷/已修 | 同上 |
| `e7d6008e2d80586b`（←`944fd2948713f6d6`）| M: `ABS_MT_TOUCH_MAJOR` **无条件**注册 | 真缺陷/已修（v4 实发） | `0005:280` 的 `chip->reports_width` 门控；`0005:416` 字段注释「the packets of this controller carry the contact width」；v4 实发证据 `logs/sent-20261202T061414Z.txt` + `README.md:3`（**注：台账该行文本仍写「v4 未发」，陈旧，见 §⑤ 第 2 条**） |
| `0636ba3253d0eb74`（←`5b7101a1ea69767b`）| M: `nvt_ts_start()` 失败后 IRQ/regulator 不平衡 | 真缺陷/已修 | `0007:659` `+ data->powered = true;`、`:668` `+ if (!data->powered)`、`:671` `+ data->powered = false;`（resume 上传失败不再二次 disable） |
| `1ef8b52c2e4786dd`（←`fcded88bcd0c48d1`）| M: `nvt_ts_stop()` 后 disable 不平衡（v2 同因） | 真缺陷/已修 | 同上 |
| `5c49d53b6b3790c1`（←`993aa7f0ae4bd8bc`）| H: `nvt_ts_fw_parse()` 描述符偏移错 | **误报** | 机器人把 `limit` 判错：`0007:349` `limit = header_end;`…`:375 for (pos = 0x30; pos <= limit - 0x10; pos += 0x10)`…`:393 if (!size \|\| file_offs != limit)` 这一组条件**对真实 253952 B 镜像实测**才成立（`reports/bot-review-sweep-20261203-c.md:82` 记为误报并留证据）；改后无法定位 cascade 描述符 |
| `1073552cbe03401e`（←`8dd4b7ec8824c304`）| M: 校验和偏移差一 | **误报** | 逐字节等价证明：本地在跑驱动 `build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c:640-642` `for (i=0;i<NVT_POINT_CHECKSUM_LEN-1;i++) checksum += data[i+1];` + `:644 return checksum == data[NVT_POINT_CHECKSUM_LEN];`（= `sum(data[1..64])` 对 `data[65]`）⇔ 补丁 `0005:104-112` `sum(buf[0..63])` 对 `buf[64]`；v4 只把 `PACKET_SIZE` 109→108（`0005:391`）对齐真实报文长度，判定依据 `reports/nt36536-ts-v4-bot-review-20261202.md §2.1`（可复现命令在该报告里） |

> 台账完整性旁证：上表 43 个新口径 key **全部**在 `versions/bot-review-handled.tsv` 存在（114 数据行），其中 37 行是迁移行、实质判定文本在对应旧口径行；43 条涉及的旧口径 key **全部**能在 `reports/` 里找到逐条证据（`bot-review-backlog-triage-20261202.md` / `nt36536-ts-v2-botfix-20261202.md` / `bot-lowrisk-fixes-20261202-b.md` / `nt36536-ts-v4-bot-review-20261202.md` / `mdss-v6-bot-triage-20261203.md` / `bot-review-sweep-20261203-c.md`），**无空心登记**。

---

## ④ key 迁移债现状（对应 d 轮 §⑥）

```
$ timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit > /tmp/e-audit.log 2>&1
RC=2
# 汇总：台账 key 114 个；新口径命中 61；仅旧口径兑住 0；无法映射（台账 key 本轮无结论兑到）0
# 数据来源：net=114 ；小结：61 个目标，未核 35，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）
```

| 项 | e 轮（本轮） | d 轮 | c 轮 | 判定 |
|---|---|---|---|---|
| 台账 key 总数 | **114**（文件 116 行 = 2 注释行 + 114 数据行） | 112（115 行） | — | +2 = d 轮之后又登记 2 条（`a03a53c6…` 与 `b139208a…`） |
| 新口径命中（结论数被新口径 key 兑住） | **61 / 61** | 57 | — | 本轮全部结论**在新口径 key 下兑住** |
| **仅旧口径兑住（阻塞型迁移债）** | **0** | 0 | **51 / 56** | **未恶化，且 c 轮的假红风险已彻底清零** |
| 无法映射（台账 key 本轮无结论兑到） | **0** | 9 | — | 无「入口 mid 变了、结论认不出台账」的行 |
| 台账里仍保留的旧口径**冗余**行（`supersedes legacy key …`） | **51 行** | 51 行 | — | hygiene 级：两套 key 并存、不影响兑住 |

**结论（数据的口径要说准）**：`--key-migration-audit` 的 `new-key-hit` 语义是「**结论**的新口径 key 已在台账」，不是「台账里还有多少行写的是旧写法」。因此：

- **阻塞型债（只靠旧口径兜住、入口 mid 一变就假红）= 0，与 d 轮同，未恶化。**
- 仍存在的是 **51 行「旧口径 + 新口径各一行」的冗余登记**（每行内容是 `supersedes legacy key …`，实质判定文本在旧口径行）。若要收敛，正确动作是**把旧行内容并进新行后删旧行**（或反之），而不是 d 轮 §⑥ 所写的「57 行旧写法可机械重写」——那句话把 `new-key-hit` 读成了「待重写行数」，与脚本语义不符（P2，见 §⑤ 第 1 条）。**本轮按红线不动台账。**

---

## ⑤ 残留风险与 P2 观察（只报告，本轮不动）

1. **P2 · 报告口径**：d 轮 §⑥ 把「新口径命中 57」解释为「57 行旧写法可机械重写」。按 `scripts/bot-review-check.py:488-530` 的 docstring 与实现，`new-key-hit` = 「该结论的新口径 key 在台账」⇒ 那是**覆盖率**指标，不是待重写行数。正确读数 = 「61/61 结论已被新口径覆盖；0 条只靠旧口径；51 行旧口径冗余行」。建议下一轮修这句口径（本文 §④ 已给出正确读法）。
2. **P2 · 台账陈旧文本（2 行，Medium，已被 v4 修但 note 说「未发」）**：`versions/bot-review-handled.tsv` 的 `944fd2948713f6d6` 与 `8dd4b7ec8824c304` 两行仍写「v4 未发」；而 v4 **已于 2026-12-02T06:14Z 实发**（`patches/upstream/nt36536-ts-20261201/logs/sent-20261202T061414Z.txt`、`README.md:3`）。仅文案陈旧，不影响「已处理」结论；最小修 = 改 note 一句（改台账 = 需授权，本轮不做）。
3. **P2 · 「同一结论由后继系列采纳」的口径**：`1b215070f6d16e9f`（`dwc3_pre_set_role()`）在 m3-v4 **v4** 里是「not adopted」（`m3-v4-20261026/0000-cover-letter.patch:131-133`），到 `dwc3-v17` 才采纳（`v17-0003:436`）。台账写「已修」对**现役代码**成立、对 m3-v4 v4 不成立。建议 note 补「(later adopted in v17)」。同类：`8bcb1e2956378c5d` 等其余 m3-v4 行均以 v17 取证，读法一致，不算错，只是需要读者知道基准是 v17。
4. **「已登记但未修」的两条尾巴（都是 Low，登记制固有代价）**：`b139208a0a19cd02`（panel v3，`drm_panel.h` kernel-doc 未同步 + commit claim 过宽，折叠进 v4，v4 **须批准才能发**）与 `35fbbdce615295a4`（board-dts 非字母序 phandle：现查 `board-dts-single-20261113-sent-20261117/0001-…patch:118 +&qupv3_2` 仍在 `:122 +&i2c10` 之前 ⇒ **活的小尾巴**，drop-in 备料 `board-dts-pending-20261202` 已改对 `:132/:189`）。两条台账都写着落点，**不要因为「未处理 = 0」就当已修**。
5. **35 个未核不是绿**：其中 34 个「无 `logs/sent-*`、`.patch` 无 `Message-ID`」（多为 M 系列/归档目录），1 个线程 404（`m-gic-its-claim-20261024`）。`rebase-20261204` 这类多 patch 聚合目录按现有工具口径**永远未核** ⇒ 若要 rc 归 0，需要工具侧「无 MID 目录」登记口径或 `--patchwork-backfill` 点名（不属本 lane）。
6. **单次读数必须带 `net`**：网络瞬断会改变未核数（d 轮一轮内出现 net=107/114/89 三态）。本轮 net=114 = 平静态，读数可用。

---

## ⑥ 数据来源（命令原文，全部可复现；只读）

```bash
cd /home/xuqianhui/y700-elden

# ① 自检
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test

# ② 全扫（正式读数）
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" > /tmp/e-sweep.log 2>&1
grep -E '数据来源|小结' /tmp/e-sweep.log
for s in High Medium Low; do printf "%s=" $s; grep -c "^\[$s\] " /tmp/e-sweep.log; done

# ④ key 迁移债（只读，不写台账）
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit > /tmp/e-audit.log 2>&1
grep -n "汇总：" /tmp/e-audit.log

# ③ 判真取证（逐条对应 §③ 的「现查」列）
md5sum scripts/bot-review-check.py                                   # 5d571ab8aa527978aca8288718a46d2d
wc -l versions/bot-review-handled.tsv                                # 116（2 注释 + 114 数据）
grep -c "supersedes legacy key" versions/bot-review-handled.tsv      # 51

# aw88461
grep -n "TXEN\|1023" patches/upstream/aw88461-20261201-v3/0002-*.patch
# board-dts
grep -n "lenovo,elden" archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0001-*.patch
grep -n "Acked-by" archive/topics/patches-upstream/elden-dts-v10-20261126/SENT.md
# drm-panel
grep -n "@@\|mutex_lock(&panel->follower_lock)" patches/upstream/drm-panel-failed-state-v6-20261204/0001-*.patch
sed -n '93,145p' patches/upstream/drm-panel-failed-state-v6-20261204/0001-*.patch
# haptics
grep -n "disable_work_sync" patches/upstream/haptics-v3-20261118/0006-*.patch
# m3-v4（现役基准 = dwc3-v17）
grep -n "dwc3_pre_set_role\|enable_susphy\|errors++\|role_get\|mux->ready\|mutex_init" patches/upstream/dwc3-v17-20261130/v17-0003-*.patch
grep -n "oneOf\|unevaluatedProperties\|mux-controls" patches/upstream/dwc3-v17-20261130/v17-0001-*.patch
grep -n "EPROBE_DEFER\|usb_role_switch_at_endpoint" patches/upstream/dwc3-v17-20261130/v17-0002-*.patch
sed -n '95,165p' patches/upstream/m3-v4-20261026/0000-cover-letter.patch   # 「add dwc3_pre_set_role(): not adopted」
# m8-mdss
grep -rn "INT2" patches/upstream/m8-mdss-v6-20261202/*.patch
# nt36536
grep -n "dev_set_drvdata" patches/upstream/nt36536-ts-20261201/0002-*.patch
grep -n "i2c_get_match_data\|spi_get_device_match_data" patches/upstream/nt36536-ts-20261201/000{2,3,5}-*.patch
sed -n '265,300p' patches/upstream/nt36536-ts-20261201/0005-*.patch          # 轴设置 + reports_width
grep -n "bitfield.h\|PACKET_SIZE\|reports_width" patches/upstream/nt36536-ts-20261201/0005-*.patch
grep -n "kmalloc\|spi_write" patches/upstream/nt36536-ts-20261201/0007-*.patch
grep -n "powered" patches/upstream/nt36536-ts-20261201/0007-*.patch
sed -n '26,27p;640,644p' build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c   # 校验和等价证明
ls patches/upstream/nt36536-ts-20261201/logs/sent-20261202T061414Z.txt                    # v4 已实发

# 台账完整性 / 旧口径旁证
grep -rl "<每个 legacy key>" reports/            # 43 条的旧口径 key 均有报告级证据
# 尾巴复查
grep -n "^+&i2c10\|^+&qupv3_2" patches/upstream/board-dts-single-20261113-sent-20261117/0001-*.patch
git status --short
```

- 未使用 `web_fetch`/lore 在线取件：本轮所需证据全部落在仓内（台账 + 系列 `logs/sent-*` + 补丁体 + `reports/`），故无外网请求（`net` 计数只来自扫描脚本自身）。

---

## ⑦ 声明

- **零外发**：未发任何邮件/issue/PR，未调用 `scripts/send-approval.sh`，未产生 MID。
- **零台账写**：未执行 `--record`/`--mark-done`（`--mark-done` 现为只读别名），`versions/bot-review-handled.tsv` **116 行未变**（`git status` 中该文件不出现）。
- **零系列文件改动**：`patches/upstream/**`、`TASKS/**`、`versions/**` 全部未动。
- **零设备接触**：未 ssh/adb/fastboot，未碰 U1/U2。
- **不续轮**：本 lane 无 `grow_loop` 调用。
- 本报告的计数只对 `scripts/bot-review-check.py` md5 `5d571ab8aa527978aca8288718a46d2d` 这一版负责。

---

## ⑧ gate 自检

```
$ bash .pi/plans/2026-12-04-第十轮-派发/gate.sh --lane d
ok: reports/bot-review-sweep-20261204-e.md (~28 KB；字节数因本节自引用而每次编辑后变，判据是「四行 ok + GATE_RC=0」)
ok: reports/bot-review-sweep-20261204-e.md 含 self-test 读数
ok: reports/bot-review-sweep-20261204-e.md 含 未核计数（诚实口径）
ok: bot-review-check --self-test rc=0
GATE_RC=0
```

## ⑨ 越界核对（`git status --short`，2026-12-04T06:5xZ）

```
 M HISTORY/days/2026-12-04.md                 ← 并发 lane
 M TASKS/next/T101.md                        ← 并发 lane
 M reports/pending-approvals-20261204.md      ← 并发 lane
 M scripts/README.md                          ← 并发 lane
 M versions/firmware-manifest.tsv              ← 并发 lane
 M versions/kernel-src-archive.tsv             ← 并发 lane
 M versions/vk-kernel-identity.tsv             ← 并发 lane（lane B）
 M versions/vk-ledger-known-issues.tsv         ← 并发 lane
?? .pi/plans/2026-12-04-第十轮-派发/
?? patches/replay-20261204-lts/                ← lane A
?? reports/bot-review-sweep-20261204-e.md      ← 本 lane（唯一产出）
?? reports/d10-monitor-20261204-e.md           ← lane C
?? reports/t101-lts72-qmpphy-gap-20261204.md    ← lane A
?? reports/vk-ledger-debt-20261204.md          ← lane B
```

**本 lane 命中路径 = 1 个新文件**（`reports/bot-review-sweep-20261204-e.md`）。`versions/bot-review-handled.tsv`、`patches/upstream/**`、`TASKS/**` 均**不在** `git status` 里 ⇒ 零台账写、零系列改动、零 TASKS 改动，与 §⑦ 声明一致。其余改动来自并发 lane（A/B/C），非本 lane 产生。
