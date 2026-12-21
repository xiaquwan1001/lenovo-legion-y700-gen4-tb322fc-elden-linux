# 事故：M8 mdss v7 被误实发（2026-12-12T04:58:29Z）

> 性质：**违反「不发信」要求与逐次批准**。统一入口（send-gate）验收时，worker 把真实 M8 系列副本
> 拷进 `/tmp/m8t` 当夹具跑 `send`，误以为临时仓 = 沙盒；`send-email` 走**全局** `sendemail.*`
> （`smtp.ustc.edu.cn:465`），4 封真信被 SMTP 接受（`Result: 250` ×4）。
> 本报告只记录事实、已做的处置与待裁项；**没有**再发任何信。

## 1 事实（可复核）

| 项 | 值 | 证据 |
|---|---|---|
| 时间 | 2026-12-12T04:58:29Z–04:58:32Z（CST 12:58） | 发信日志 |
| 系列 | `[PATCH v7 0/3] … [PATCH v7 3/3] drm/msm/mdss: reset all block resets described in DT`（cover + 3） | 同上 / Sent Items |
| Message-ID | `<20261212045832.2974122-1..4-xiaqinghuan@mail.ustc.edu.cn>` | 同上 |
| 收件面 | To: linux-arm-msm, dri-devel, freedreno；Cc: devicetree, linux-kernel + Konrad/Abel/Bjorn/Rob/Dmitry 等 | 日志 `RCPT TO` |
| SMTP | `smtp.ustc.edu.cn`，`Result: 250` ×4；Sent Items 4 封 | `scripts/mailctl.py --json inbox --mailbox '"Sent Items"' --days 1` |
| 内容 | 与仓内 `patches/upstream/m8-mdss-v6-20261220/v6-000*.patch` **sha256 逐封相同** | §4 命令 |
| 真台账 | **未记**（worker 用的是临时 `--ledger /tmp/m8-ledger.tsv`） | — |
| 批准 | **无**（`versions/send-approvals.tsv` 无 M8 v7 approved 行） | `scripts/send/approval.sh --status` |
| receipt | **无**（未跑 check，没有 `PREFLIGHT_OK`） | `reports/artifacts/send-gate/` 无对应件 |
| 频率门 | **未跑**（因此 12-12 的 `family:m8-mdss` 当时未红） | — |

发信日志：`/tmp/m8t/reports/artifacts/send-gate/logs/m8-mdss-v6-20261220-sent-20261212T045832Z.txt`（5842 B）。
`/tmp/m8t` **保留**（forensic），未删。

## 2 已做的处置（父会话）

1. **补记真台账**（唯一真源）：
   `python3 scripts/send/rate.py --record --from-log <上列日志> --series m8-mdss-v7-20261220` → rc=0；
   `versions/send-log.tsv` 新增 `2026-12-12T04:58:29Z / m8-mdss-v7-20261220 / n_msg=4 / keys 含 family:m8-mdss`。
   ⇒ 12-12 的 `family:m8-mdss` 现在会 PACE-BLOCKED，防同日二次 M8。
2. **取消 12-23 计划**：`TASKS/UPSTREAM.md` §7 M8 行改为「在飞（12-12 实发）」；
   `out/mail-20261209/CALENDAR.tsv` 追加事故注释；`TASKS/HUMAN.md` 新增 **H47**。
3. **代码硬化**（lane A 执行中）：`send` 默认 dry-run，真发必须 `--yes`；selftest 强制本地
   `--smtp-server` 并断言全局配置被覆盖，加「无 `--yes` ⇒ 0 封」阴性控制；`SEND_GATE_TEST=1`
   且无本地 sink ⇒ exit 2。
4. **未做**：没有向任何列表发更正/撤回；没有 `git commit`；没有改设备。

## 3.0 用户裁定（2026-12-12 05:3x）

**按推荐：不发 in-thread 更正**。12-23 M8 发送取消，以 **2026-12-12** 为 v7 实际投递日；后续只跟维护者按内容回复。

**归档确认**（05:2x）：lore 4/4 已索引（`mailctl.py lore-search`，`2026-12-12T04:58:42Z`）；patchwork series `1240729`（linux-arm-msm）、`1240728`（devicetree），`version=7`、3 patches + cover、`date=2026-12-12T04:58:32`。

## 3 影响与判断

- **内容层面**：出去的就是预期的 v7（回答 Konrad 对 v6 1/3、2/3 的两条评审），收件面与 v6 一致；
  不是错版本、不是残件。**但**它比计划早 11 天，且绕过了批准/预检/频率三道门。
- **后果**：12-23 不得再发 v7（同版本重投）；12-23 日位空出但暂不复用（保留给可能的更正/缓冲）。
- **lore/patchwork**：2026-12-12T05:0xZ 现查 lore 403（Anubis 反爬），patchwork 尚未索引
  （按 msgid 搜索无新行）；**需在 05:30Z 后再查一次**。若列表把非订阅者来信挂起审核，可能根本
  不会归档 —— 那时这件事的对外可见面为零，仍按「已发」记账（保守）。
- **建议（待 H47）**：**不发** in-thread 更正。内容即 v7，补一句「发早了」只会增加噪声；若维护者
  回复，再按内容逐条答。

## 4 复现命令

```bash
# 内容同一性
for f in patches/upstream/m8-mdss-v6-20261220/v6-*.patch; do
  sha256sum "$f"; sha256sum "/tmp/m8t/$f"; done
# 已发核对
python3 scripts/mailctl.py --json inbox --mailbox '"Sent Items"' --days 1 | grep -i mdss
grep -E '^(Subject|Message-ID|Result)' /tmp/m8t/reports/artifacts/send-gate/logs/m8-mdss-v6-20261220-sent-20261212T045832Z.txt
# 台账
grep m8-mdss-v7 versions/send-log.tsv
# 频门（应红）
python3 scripts/send/rate.py --check --date 2026-12-12 --series m8-mdss-v7-20261220 \
  --to linux-arm-msm@vger.kernel.org --cc devicetree@vger.kernel.org,dri-devel@lists.freedesktop.org
```

## 5 根因与防线

- 直接原因：验收夹具用了**真实系列 + 真实收件面**，且 `send` 子命令本身 = 真发入口，没有「默认 dry-run / 显式 --yes」。
- 已实现防线（lane A，2026-12-12 13:0x）：`send` 默认 dry-run、真发必须 `--yes`；selftest 用本地 SMTP sink 并断言全局 `sendemail.smtpserver` 被覆盖；`SEND_GATE_TEST=1` 时 `--yes` 必须同时给 `--smtp-server`，否则 exit 2；验收清单删除 M8（已发），只允许自造 demo 系列。
  读数：`bash scripts/send/selftest.sh` → pass=18 fail=0。
- 流程补一条：**任何临时仓/临时复制品不得使用 `patches/upstream/` 下的真实收件面**；测试用合成
  `SEND.conf`（to/cc = `.invalid`），由 selftest 断言。
