# CAL lane（第三十八轮，2026-12-06）—— 发信日历 + 缺稿 + pstore 收件面

> 单层执行（未派子代理）。**零外发**：无 `SEND.sh --send`、无 `gh comment`、无 `git send-email`、无 `--record`、未碰设备、未 `git add/commit`。
> 边界内写入：`out/mail-20261209/**`、`versions/mail-subscriptions.tsv`（仅新增 `linux-fsdevel@` 一行 status=unknown）、
> `reports/mail-calendar-r38-20261206.md`、本文件。**未碰** `patches/upstream/**`（WCN7861 v4 只读 `SEND.sh` 取收件人）、`scripts/**`、`TASKS/HUMAN.md`。

## 1. 交付物

| 文件 | 性质 |
|---|---|
| `out/mail-20261209/CALENDAR.tsv` | **真源**：9 行 × 6 列，rc 全 0（门逐行重跑验证） |
| `out/mail-20261209/ping-05-aw86927.txt` | 新稿（12-08）：补 `griffin.kroah@fairphone.com`、krzk 用 `krzk+dt@kernel.org` |
| `out/mail-20261209/ping-06-m6-dsi-phy.txt` | 新稿（12-10）：`To: lumag@kernel.org`（现址），其余沿用 v3 实投面 |
| `out/mail-20261209/ping-07-coresight.txt` | 新稿（12-13 条件件）：**不 Cc** `coresight@lists.linaro.org`，正文一句注明 |
| `out/mail-20261209/ping-08-pstore-v1-ping2.txt` | 新稿（12-15）：补 `linux-fsdevel@` + VFS 三人（`get_maintainer.pl` 现算），删 `linux-arm-msm@` |
| `out/mail-20261209/subscribe-linux-fsdevel.txt` | 订阅前置草稿（`linux-fsdevel+subscribe@vger.kernel.org`），**不代发** |
| `out/mail-20261209/logs/rate-check-calendar-r38.txt` | 9 稿 `send-rate --check` 原始输出 |
| `out/mail-20261209/logs/conflict-matrix-r38.txt` | 假设同日的键交集实证（`checks/cal_keys.py`） |
| `versions/mail-subscriptions.tsv` | 新增 1 行：`linux-fsdevel@vger.kernel.org lore unknown 2026-12-06 …`（无 Welcome ⇒ 不许 confirmed） |
| `reports/mail-calendar-r38-20261206.md` | 日历表 + 逐稿 rc + 冲突矩阵 + 当天复跑清单 + `TASKS/HUMAN.md` 建议 |

## 2. 日历（UTC 日 → 稿，键不相交）

`12-07` WCN7861 v4（只取收件人）/ `12-08` aw86927 ping / `12-09` A2 battmgr ping / `12-10` m6-dsi-phy ping /
`12-11` P3 gamma ping / `12-12` camss ping / `12-13` coresight ping（条件）/ `12-14` dwc3 v17 ping / `12-15` pstore ping2（末封）。
12-16 = 条件件顺延日（coresight 若 12-13 判不过只能取 12-16；pstore 等订阅后重排）。

## 3. 关键读数（2026-12-06 现查，全部写回各自稿的 §FACTS）

- 9 稿 `send-rate --check` 全 **rc=0**（键数 5–11，逐行见 `logs/rate-check-calendar-r38.txt`）。
- 未合入的内容级证据（真发前需重跑）：aw86927 驱动 `AW86937` **0** 命中（24 592 B）；binding **0**；
  msm-next `dsi_phy_7nm.c` `PLL_SYSTEM_MUXES` **2**（47 680 B）；linux-next `coresight-ctcu-core.c` `MODULE_DEVICE_TABLE` **0**（8 518 B）；
  linux-next `init/initramfs.c` `initrd_phys_range` **0**（19 297 B）；torvalds `fs/pstore/ram.c` `initrd` **0**（26 504 B）。
- VFS 维护者现址来源 = `~/src/qcom-for-next`（HEAD `1745cacf888d`）`perl scripts/get_maintainer.pl --no-git-fallback --no-rolestats --no-git 0001-…patch`
  ⇒ `viro@zeniv.linux.org.uk` / `brauner@kernel.org` / `jack@suse.cz` + `linux-fsdevel@` + `linux-kernel@`（**不是**记忆值）。
- `mail-sub-check --verify linux-fsdevel@vger.kernel.org` = `VERDICT: UNKNOWN (rc=1) | HTTP 404 ⇒ 降级 unknown` ⇒ 台账保持 unknown。
- `mail-sub-check --preflight patches/upstream/aw86927-v4-prep-20261124` = **3/3 confirmed**（rc=0）。

## 4. 门禁原始输出（`bash .pi/plans/2026-12-06-第三十八轮/gate.sh CAL; echo rc=$?`）

```text
ok:   C1 行数=9 问题=0
ok:   C2 rc 列全 0
ok:   C3 SEND.sh @ 2026-12-07 → rc=0
ok:   C3 ping-05-aw86927.txt @ 2026-12-08 → rc=0
ok:   C3 ping-01-a2-battmgr.txt @ 2026-12-09 → rc=0
ok:   C3 ping-06-m6-dsi-phy.txt @ 2026-12-10 → rc=0
ok:   C3 ping-02-p3-gamma-lut.txt @ 2026-12-11 → rc=0
ok:   C3 ping-03-camss-loic.txt @ 2026-12-12 → rc=0
ok:   C3 ping-07-coresight.txt @ 2026-12-13 → rc=0
ok:   C3 ping-04-dwc3-v17.txt @ 2026-12-14 → rc=0
ok:   C3 ping-08-pstore-v1-ping2.txt @ 2026-12-15 → rc=0
ok:   C4 天数=9 冲突=0
ok:   C5a ping-01-a2-battmgr.txt 有 In-Reply-To
ok:   C5b ping-01-a2-battmgr.txt 有 AI 披露
ok:   C5c ping-01-a2-battmgr.txt 有头部
ok:   C5a ping-02-p3-gamma-lut.txt 有 In-Reply-To
ok:   C5b ping-02-p3-gamma-lut.txt 有 AI 披露
ok:   C5c ping-02-p3-gamma-lut.txt 有头部
ok:   C5a ping-03-camss-loic.txt 有 In-Reply-To
ok:   C5b ping-03-camss-loic.txt 有 AI 披露
ok:   C5c ping-03-camss-loic.txt 有头部
ok:   C5a ping-04-dwc3-v17.txt 有 In-Reply-To
ok:   C5b ping-04-dwc3-v17.txt 有 AI 披露
ok:   C5c ping-04-dwc3-v17.txt 有头部
ok:   C5a ping-05-aw86927.txt 有 In-Reply-To
ok:   C5b ping-05-aw86927.txt 有 AI 披露
ok:   C5c ping-05-aw86927.txt 有头部
ok:   C5a ping-06-m6-dsi-phy.txt 有 In-Reply-To
ok:   C5b ping-06-m6-dsi-phy.txt 有 AI 披露
ok:   C5c ping-06-m6-dsi-phy.txt 有头部
ok:   C5a ping-07-coresight.txt 有 In-Reply-To
ok:   C5b ping-07-coresight.txt 有 AI 披露
ok:   C5c ping-07-coresight.txt 有头部
ok:   C5a ping-08-pstore-v1-ping2.txt 有 In-Reply-To
ok:   C5b ping-08-pstore-v1-ping2.txt 有 AI 披露
ok:   C5c ping-08-pstore-v1-ping2.txt 有头部
ok:   C6 草稿数 9 ≥ 4
ok:   C7a pstore 头块已补 linux-fsdevel@
ok:   C7b pstore 头块已删 linux-arm-msm@
ok:   C7c pstore 头块 Cc 了 VFS 维护者
ok:   C8 linux-fsdevel 仍待确认（诚实）
ok:   边界：无无人认领的写入（本 lane 命中 3 条自有路径）
== gate CAL: FAIL=0 ==
rc=0
```

## 5. 待裁定（不阻塞本轮，交 L0）

1. **coresight 条件件的顺延位**：我定 12-16（12-15 已被 pstore 占）。若 L0 想让 coresight 优先，则 pstore 顺延到下一轮窗口 —— 两者二选一，键面不允许同日。
2. **pstore 的发送通道**：该系列**没有 `SEND.sh`**，`send-preflight.sh` 跑不了；现有 H13 指令写的 `SEND.sh --yes` 与实际不符（12-03 起 ping 类都走 `send-mail-ustc.py`）。建议 L0 在 H13 里改口径（我只写建议，未改 `TASKS/HUMAN.md`）。
3. **`versions/send-log.tsv` 缺行**（R37 §矛盾 2：pstore 两行、tnoc 撤回一行、11-29 两封挂 `mail-20261129`）不在本 lane 边界内 ⇒ 本日历 rc 读数对 `family:dpu-gamma-lut` / A2 族键是盲区（跨日不影响本月历，真发当天按复跑清单确认）。
