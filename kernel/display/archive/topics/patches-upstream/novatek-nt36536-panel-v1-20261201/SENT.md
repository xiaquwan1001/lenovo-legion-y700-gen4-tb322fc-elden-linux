# SENT — novatek-nt36536 panel v1（2026-12-01T17:14:50+0800 = 09:14:50Z）

**状态：✅ 已投递（5 封全 `Result: 250`），未等回信。**

| 项 | 值 |
|---|---|
| 系列 | `[PATCH 0/4] drm/panel: novatek-nt36536: mode additions and lifecycle fixes for CSOT PP8807HB1-1` |
| 基线 | Linux **7.4-rc5** = `fe6ff8d5d675c` |
| 收件人 | To: Neil Armstrong, Jessica Zhang, `dri-devel@lists.freedesktop.org`；Cc: Maarten Lankhorst, Maxime Ripard, Thomas Zimmermann, David Airlie, Simona Vetter, `linux-kernel@vger.kernel.org` |
| 原始日志 | `logs/sent-20261201-171454.txt`（5×`Result: 250`，行 35/67/99/131/163） |

## Message-ID（cover 起点，其后 `-2`…`-5`）

- cover `[0/4]` = `<20261201091454.153619-1-xiaqinghuan@mail.ustc.edu.cn>`
- `1/4` = `-2`、`2/4` = `-3`、`3/4` = `-4`、`4/4` = `-5`

## 归档复核（逐项现状）

| 通道 | 结果 | 命令 / 证据 |
|---|---|---|
| SMTP | **5/5 `Result: 250`** | `logs/sent-20261201-171454.txt` |
| 本机 Sent Items | **6 封命中 `nt36536`**（含 16:28Z 的问信 + 本轮 5 封，返回码 424–429） | `python3 ~/.local/bin/read-mail-ustc.py --days 1 --folders '"Sent Items"' --grep nt36536` |
| patchwork.freedesktop.org | **API 不可用**（`/api/1.2/` 与 `/api/1.2/patches/…` 全 404，站点已改） ⇒ **待人工网页复核**：`https://patchwork.freedesktop.org/project/dri-devel/list/?q=nt36536` | 2026-12-01T09:18Z 现查 |
| lore `dri-devel` | 未取（Anubis 挡，与 11-30 同状） | 技能 `upstream-mail-ustc` §复核口径 |

## 发信前的门禁（本轮父代理复跑，非 worker 自报）

| 门 | 结果 |
|---|---|
| `git apply --check` + 成套 apply（独立 worktree @ `fe6ff8d5d675c`） | **4/4 rc=0**，`git diff --stat` = 1 file, **58+/16−** |
| `checkpatch.pl --strict --no-tree` ×4 | **0 errors / 0 warnings / 0 checks** |
| panel 目录 arm64 编译 | rc=0，`panel-novatek-nt36536.o` 66856 B（含 `novatek_enable` 符号） |
| `SEND.sh --dry-run` | 5 封 OK；缺件保护实测 `exit 3` |
| 收件人存活预检（`scripts/mail-rcpt-check.py`） | **REJECTED 0**；`dri-devel`/`linux-kernel` 因本机出口 IP 被 spamhaus/行为拒判 UNKNOWN（**不是地址问题**） |

## 已知风险（上游可能提出的点）

1. `0004` 用「`.enable` 在 prepare 失败后返回 `-EIO`」这个形态，树内无先例 ⇒ cover 已写明可改成别的形状或整枚丢掉。
2. `0003` 的改动面较宽（`power_off:` 单一出口 + `accum_err` + 背光错误）⇒ 维护者可能要求拆细。
3. 40 Hz / 24 Hz 只在本机 DTS 与面板组合上验证过（本板 CSOT PP8807HB1-1），未在其他板实测。
