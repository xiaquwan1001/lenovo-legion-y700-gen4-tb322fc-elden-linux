# 机器人评审全扫 · 2026-12-04（f 轮 / reviewer）

**一句话结论**：脚本未变（md5 `5d571ab8a…`）、读数与 e 轮**逐项全同**——self-test **39/39 PASS**，全扫 **rc=2**、**61 目标 / 未核 35 / 结论 61 条（19H·24M·18L）/ 未处理 0**，43 条 `[High]`+`[Medium]` 复判结果不变（**41 真 / 2 误报 / 0 未裁**），**本轮新增 0 条、关闭 0 条**，35 个未核仍是「取不到 MID」而非「无机器人回复」。

- 扫描窗口：`2026-12-04T08:0xZ`（UTC）；只读：**零外发、零台账写、零系列/文档改动、零设备、不 commit**；判真依据全部落仓内（台账 + 系列 `logs/sent-*` + 补丁体 + `reports/` 旧裁决），无外网取件需求。

## ①/② self-test + 全扫读数（本次唯一正式运行）

```
$ timeout -k 5 300 python3 scripts/bot-review-check.py --self-test         # [selftest] 39/39 PASS  rc=0
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" > /tmp/f-sweep.log 2>&1  # RC=2
数据来源：net=114
小结：61 个目标，未核 35，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）   # H19 M24 L18
md5sum scripts/bot-review-check.py   # 5d571ab8aa527978aca8288718a46d2d（= e 轮，未变）
```

| 项 | f 轮 | e 轮 | 说明 |
|---|---|---|---|
| 目标数 | 61 | 61 | 无新系列目录进扫 |
| 未核 | 35 | 35 | **取不到 MID 的诚实口径**，非「没有机器人回复」；名单与 e 轮同集合（34 个无 `logs/sent-*`/无 `Message-ID` + `m-gic-its-claim-20261024` 线程 404） |
| 结论条数 | 61（19H/24M/18L） | 61（同） | 最后一条仍是 04:03:32Z `b139208a0a19cd02`（panel v6 `[Low]`） |
| 未处理 | **0（0/0/0）** | 0 | 全部在新口径 key 下兑住 |
| net | 114 | 114 | 平静态，读数可用 |
| key 迁移 | 114 表 · 新口径命中 61 · 仅旧口径 0 · 无法映射 0 | 同 | 阻塞型迁移债仍为 0（`--key-migration-audit` 复跑同上） |

## ③ `[High]`/`[Medium]` 逐条复判（43 条，全部重取现查证据）

判定：**真/已修**（缺陷成立且后续版本已修）· **真/不改**（成立但裁决不改代码，仅披露）· **误报**。证据列均为本轮现查命中行。

| # | key | 系列 | 结论（摘） | 判定 | 证据（现查） |
|---|---|---|---|---|---|
| 1 | `5ede47293a961b96` | aw88461-v3 | 缺 TXEN/音量复位 | 真/已修 | `aw88461-20261201-v3/0002:220` `AW88461_TXEN, 0`；`:223` `AW88461_VOLUME, 1023` |
| 2 | `84ee2999fceacfef` | board-dts | 未登记 `lenovo,elden` | 真/已修 | `elden-dts-v10-…/v10-0001:27 + - lenovo,elden` |
| 3 | `fe3fd0ec31ea2820` | board-dts | 未登记 `willsemi,wl2868c` | 真/已由他系列消解 | `v10-0000:17` 「Landed as `84e67d2ee13f` … regulator.git for-7.5」 |
| 4 | `78e2e8c82b5c7fbb` | board-dts | dts 缺 core boot | 真/不改（书面划界） | v10 cover「boots nothing by itself」；`SENT.md:11` 记 `Acked-by: Krzysztof` |
| 5 | `50f60164743a4464` | panel-v6 | disable 前不检查 enabled | 真/已修（只抑制误告警）；机器人「照常调 disable」不成立 | `…v6-20261204/0001:122 @@`+`:132 if (!panel->prepare_failed)` 才 warn |
| 6 | `49ee5ce8ead06915` | panel-v6 | `prepare_failed` 竞争/TOCTOU | 真/已修 | 同件 `:61 @@`、`:65 +mutex_lock(&panel->follower_lock)`（读前取锁） |
| 7 | `a03a53c6bd7a6b3d` | panel-v5 | `prepared/enabled` 无锁 | 真/已修（04:03:32Z 实发） | 同件四个 helper 全取锁 `:40/:65/:97/:117`；早退在锁内 `:72` |
| 8 | `52d0110f513fe605` | haptics-v3 | `aw86927_close()` 竞态 | 真/已修 | `haptics-v3/0006:147`、`:195 +disable_work_sync(&haptics->play_work);` |
| 9 | `17ba61d4f6112f23` | m3-v4→v17 | mux-state if-then 重复值 | 真/已修 | `dwc3-v17/v17-0001:83 oneOf:`、`:56 required: [mux-controls]` |
| 10 | `363cebd2d68e2e4a` | m3-v4→v17 | port 缺 endpoint 校验 | 真/已修 | `v17-0001:147/:153 unevaluatedProperties: false` |
| 11 | `863ef5faff8173b1` | m3-v4→v17 | 自定义 mux 属性 | 真/已修 | `v17-0001:123 mux-controls:`、`:56` then 分支 required |
| 12 | `0ded4945f5d4e2c6` | m3-v4→v17 | 缺 -EPROBE_DEFER | 真/已修 | `v17-0002:50 ERR_PTR(-EPROBE_DEFER)`、`:60 usb_role_switch_at_endpoint()` |
| 13 | `1dac834dbbfc15f1` | m3-v4→v17 | `dwc->lock` 递归自死锁 | 真/已修 | `v17-0003:145`… `:566 mutex_init(&mux->lock)`、`:436` 调用点 |
| 14 | `31d069763f745243` | m3-v4→v17 | 无 `usb-role-switch` 时 mux 不可达 | 真/已修 | `v17-0001:60 required: [ports, usb-role-switch]` + `v17-0003:405 if (!mux->ready)` |
| 15 | `852176ce9aa06b7b` | m3-v4→v17 | `dwc3_role_mux_init()` 竞态/无清理 | 真/已修 | `v17-0003:405/:495 mux->ready = false/:633 = true` |
| 16 | `55acbd470c97289f` | m3-v4→v17 | same-role 时 SUSPHY 未清 | 真/已修 | `v17-0003:169 +dwc3_enable_susphy(dwc, false);` |
| 17 | `212621b4351e2629` | m3-v4→v17 | `role_get()` 隐藏 pending role | 真/已修 | `v17-0003:457 dwc3_mux_role_get()` 直返 `port->role` |
| 18 | `8bcb1e2956378c5d` | m3-v4→v17 | 错误路径 fwnode 泄漏 | 真/已修 | `v17-0003:330/:424 fwnode_handle_put()` |
| 19 | `67c78bae96f962d4` | m3-v4→v17 | `mux->error` 破损且竞争 | 真/已修 | `v17-0003:145 + mux->ports[mux_port].errors++;` |
| 20 | `1b215070f6d16e9f` | m3-v4→v17 | 缺 `dwc3_pre_set_role()` | 真/已修（**v17 采纳；v4 cover「not adopted」**） | `v17-0003:436`；`m3-v4/0000-cover:131` 原文 not adopted |
| 21–22 | `c3f6591fad5a5f2e` · `3b1b6cbdca00265a` | mdss-v5 | 未 attach 的 INT2 reset（重投线程重报） | 真/不改（书面答复 + 3×Reviewed-by） | `backlog-triage-20261202.md:72` |
| 23 | `f92334475c4e5a62` | mdss-v6 | 同上（v6 线程） | 真/不改（message 披露） | `m8-mdss-v6/0000:18`、`0001:9`「belongs to the second MDSS core domain」；`mdss-v6-bot-triage-20261203.md` |
| 24–26 | `1a94e8ce5a7a0b75` · `04ffc5e0325a32e5` · `ba5df9b898cd93b2` | nt36536 | 缺 `dev_set_drvdata()` ⇒ suspend/resume NULL（v1 三封同因） | 真/已修 | `nt36536/0002:250 +dev_set_drvdata(dev, data);` |
| 27 | `417e9e2893db0501` | nt36536 | `device_get_match_data` 返 NULL | 真/已修 | `0002:390 i2c_get_match_data`、`0003:204 spi_get_device_match_data` |
| 28–30 | `d1946628f0f0575f` · `8b02c72dd5208bcd` · `21aa562412a83de4` | nt36536 | X/Y 轴设置破损（v2 换词/重报同因） | 真/已修 | `0005:268-277 if (width)/if (height)` 在 `touchscreen_parse_properties()` 前；缺尺寸 `dev_err`+`-EINVAL` |
| 31 | `fefe41f274e0b31c` | nt36536 | 报文 offset 差一 | 真/已修 | `0005:391 PACKET_SIZE 108`；`0005:31-33`「previous offsets shifted every record by one」 |
| 32–33 | `9a30303b461a5893` · `bf2a128c0b050eba` | nt36536 | SPI write DMA from stack（v2 重报） | 真/已修 | `0007:716 xfer = kmalloc(count, GFP_KERNEL)`、`:721 spi_write(spi, xfer, count)` |
| 34–35 | `2493489a48963c6c` · `8a305b1a24f84bba` | nt36536 | 缺 `linux/bitfield.h`（两线程同因） | 真/已修 | `0005:62 +#include <linux/bitfield.h>`；`:30-32` 说明 x86_64 不编译 |
| 36–38 | `def1c6cab7bf8dbc` · `53d7847afecde0eb` · `a281e14e71f8aa99` | nt36536 | 未注册 `ABS_MT_TOUCH_MAJOR`（v1/v2 6/7、5/7） | 真/已修 | `0005:280 if (chip->reports_width)`；`:332 .reports_width = true` |
| 39 | `e7d6008e2d80586b` | nt36536 | 无条件注册该轴 | 真/已修（v4 实发 12-02T06:14Z） | 同上 + `logs/sent-20261202T061414Z.txt` |
| 40–41 | `0636ba3253d0eb74` · `1ef8b52c2e4786dd` | nt36536 | start 失败/stop 后 IRQ·regulator 不平衡 | 真/已修 | `0007:659 powered = true`、`:668 if (!data->powered)`、`:671 = false` |
| 42 | `5c49d53b6b3790c1` | nt36536 | fw 描述符偏移错 | **误报** | `0007:349 limit = header_end;`…`:375 for (pos=0x30; pos <= limit-0x10` 对真实 253952 B 镜像必须如此（`sweep-20261203-c.md:82`） |
| 43 | `1073552cbe03401e` | nt36536 | 校验和偏移差一 | **误报** | 本地在跑驱动 `novatek-nvt36xxx-spi.c:26 CHECKSUM_LEN 65`、`:640-642 sum(data[1..64])`、`:644 == data[65]` ⇔ 补丁 `0005:101-112 sum(buf[0..63]) ~+1 == buf[64]`；机器人把本地缓冲的 `+1` 空位当报文 `+1`（`nt36536-ts-v4-bot-review-20261202.md §2.1`） |

合计 **43 条 = 41 真 + 2 误报 + 0 未裁**；其中真缺陷内部分解 = **36 条已修**（后续版本实投修掉）+ **5 条成立但不改代码**（3 条已书面答复/拒改，1 条由 wl2868c 独立系列消解，1 条 message 披露）；与 e 轮 41/2/0 同结论，仅是内部分类更细。台账旁证：43 个 key 全在 `versions/bot-review-handled.tsv`（114 数据行，51 行 `supersedes legacy key …`），无空心登记。

## ④ 与 e 轮的差量

| 项 | f | e | Δ |
|---|---|---|---|
| 新增 `[High]`/`[Medium]` 结论 | 0 | 0 | **+0** |
| 关闭（未处理清零）的 `[High]`/`[Medium]` | 0 | 0 | **−0**（进轮即 0 存量） |
| 结论总条数 | 61 | 61 | 0 |
| 未核 | 35 | 35 | 0（同集合） |
| 台账 key 数 | 114 | 114 | 0（`wc -l` = 116） |
| 判定迁移（真↔误报↔未裁） | 0 | — | 0 |

## ⑤ 残留（沿用 e 轮结论，本轮按红线不动）

1. **P2 · 台账陈旧文案 2 行**：`944fd2948713f6d6`/`8dd4b7ec8824c304` 仍写「v4 未发」，而 v4 已于 12-02T06:14Z 实发（`nt36536-ts-20261201/logs/sent-20261202T061414Z.txt`、`README.md:3`）；只影响可读性。
2. **P2 · 同一结论「后继系列采纳」口径**：`1b215070f6d16e9f` 等在 m3-v4 v4 是 not-adopted、到 `dwc3-v17` 才修（`v17-0003:436`）；12 条 m3-v4 行的基准是 v17，note 宜注明 (later adopted in v17)。
3. **未修尾巴（Low，勿因「未处理 0」误读）**：`35fbbdce615295a4`（`board-dts-single…-sent-20261117/0001:118 +&qupv3_2` 仍在 `:122 +&i2c10` 之前 ⇒ 活的小尾巴，drop-in 备料 `board-dts-pending-20261202` 已改对）与 `b139208a0a19cd02`（panel doc/message，折叠进下一版）。
4. **35 个未核不是绿**：`rebase-20261204` 这类多 patch 聚合目录按现工具口径永远未核；rc 归 0 需工具侧「无 MID 目录」登记口径（不属本 lane）。

## ⑥ 复现命令（只读）

```bash
cd /home/xuqianhui/y700-elden
S="--series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)"
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
timeout -k 10 900 python3 scripts/bot-review-check.py $S > /tmp/f-sweep.log 2>&1; grep -E '数据来源|小结' /tmp/f-sweep.log
timeout -k 10 900 python3 scripts/bot-review-check.py $S --key-migration-audit > /tmp/f-audit.log 2>&1; grep '汇总：' /tmp/f-audit.log
md5sum scripts/bot-review-check.py; wc -l versions/bot-review-handled.tsv; python3 scripts/reports-index.py --check
```

## ⑦ 声明

零外发（无 `send-approval.sh`、无 MID）· 零台账写（未用 `--record`/`--mark-done`）· 零 `patches/upstream/**`、`TASKS/**`、`versions/**` 改动 · 零设备接触 · 不 commit/push · 本报告为唯一产出；计数只对 `bot-review-check.py` md5 `5d571ab8aa527978aca8288718a46d2d` 负责。
