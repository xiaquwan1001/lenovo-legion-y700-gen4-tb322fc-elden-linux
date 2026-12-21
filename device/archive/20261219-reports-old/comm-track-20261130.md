# D10 通信跟踪 · 2026-11-30（常设 lane，**只读一轮：零投递 / 零回帖 / 零 commit**）
> **2026-12-05 精简第二轮**：本主题前序 17 篇已出仓 → `~/elden-cache/trim2/20261205/reports/`（台账 `versions/trim2-20261205.tsv`；回滚 `scripts/trim2-20261205-rollback.sh`）。

> **窗口**：上轮 `reports/comms-track-20261129-c.md` 收口 `2026-11-29T11:5xZ` → 本轮读数 `2026-11-29T22:2xZ`（≈10.5 h）。
> 本轮文件命名按派工单 `archive/20261219-reports-old/comm-track-20261130.md`（沿革序列为 `reports/comms-track-<date>[-x].md`）。
> **只读纪律**：未发信、未回帖、未推 MR、未改订阅、未改 `TASKS/NEXT.md`、**未 `git commit`**。写入面仅 4 处：本文件、`TASKS/dim/D10.md` 追加段（≤5 行）、`TASKS/sessions/2026-11-30-D10通信跟踪.md`（角色卡规定的落盘件）、`reports/README.md`（`scripts/reports-index.py` 机械重生成，doctor §31 要求）。

## §0 三行结论

1. **新的外部回复：0 条**（内核 lore 线程 14 条、GitLab 6 条、GitHub 6 条、Mobian 1 条、wayland 邮件列表 1 条，末封全部早于窗口或为我方自己的帖子）。
2. **但我方两条"外部状态"在本窗口之前刚刚发生变化，且台账口径已过时**：① **wl2868c 系列已被 Mark Brown 收进 `for-7.5`**（v12，11-17T16:17:30Z，两枚 commit 已在 linux-next）；② **Debian GitLab(salsa) 账号 11-29T11:11:10Z 已被批准**（Thomas Goirand "Approved"），PAT 11:47:57Z、fork 12:07Z、issue `#61` 13:01Z 均已落地 ⇒ **T41「账号未批 ⇒ Mobian 通道阻塞」应作废**。
3. **新阻塞 1 条**：USTC IMAP 通道本轮**不可用**（keyring 登录集合锁定，见 §4），kernel 侧改以 lore 线程 mbox 取数；GitLab GNOME 的 **notes 正文**仍读不到（无 GNOME PAT，匿名 API 只给列表级 `updated_at`/`user_notes_count`/`sha`）。

---

## §1 逐条状态表

### 1.1 内核邮件（lore 线程 `t.mbox.gz` 实取，数 `^From ` 得封数）

| 条目 | URL（消息/线程） | 最后活动（UTC） | 等我方动作 | 一句摘要 |
|---|---|---|---|---|
| **wl2868c v12**（10-31 线的终点） | <https://lore.kernel.org/all/20261117052257.34849-1-xiaqinghuan@mail.ustc.edu.cn/> | **2026-11-17T16:17:30Z**（Mark Brown） | **否（已闭环）** | **`Applied to …/broonie/regulator.git for-7.5`**，`84e67d2ee13f`(binding) + `602f57223457`(driver)；内容级复核：linux-next 树 `willsemi,wl2868c.yaml` **200**、torvalds **404**（等 7.5 窗口）。线程 5 封，无新回复 |
| **battmgr SDP v3** | <https://lore.kernel.org/all/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-29T09:19:17Z（我方 v3） | 否 | 线程 25 封、末封 = 我方；patchwork `15033864` state=`new`、check=`pending`、series 1225623；**0 回复** |
| **coresight A v2** | <https://lore.kernel.org/all/20261127133017.1606830-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-27T13:30:17Z（我方） | 否 | 线程 3 封全我方；**本轮现查未进树**（torvalds `coresight-ctcu-core.c` / `coresight-tpda.c` 各 200 取到、`MODULE_DEVICE_TABLE` 计数 **0/0**） |
| **dwc3 v16**（dwl/dwc3 线的现役代） | <https://lore.kernel.org/all/20261125142309.3265777-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-25T14:36:13Z（sashiko） | 否 | 线程 5 封；末封 = sashiko **"found no issues"**（零缺陷）；等 Thinh/Greg。仓库内无 `dwl` 通道记录（应为此系列笔误） |
| **elden 板 DTS v10** | <https://lore.kernel.org/all/20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-26T05:30:05Z（sashiko） | 否 | 线程 4 封；sashiko 2×`[Medium]`（缺 wl2868c binding / 缺 `cpus`-类节点）均已在 v10 cover 声明为范围外或已知依赖；等 Bjorn/Konrad |
| **M6 DSI-PHY v3** | <https://lore.kernel.org/all/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-27T20:26:47Z（Dmitry R-b） | 否 | 线程 2 封；`Reviewed-by` 已在手；**本轮现查未进树**（torvalds `dsi_phy_7nm.c` 200 取到、`PLL_SYSTEM_MUXES` 计数 **2**，合并后应为 3） |
| **M8 mdss v5（+ping）** | <https://lore.kernel.org/all/20261113155635.1677541-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-25T02:23:28Z（我方 ping） | 否 | 线程 12 封；ping 后 4.7 天静默 |
| **M10 ADSP fastrpc v3（+ping）** | <https://lore.kernel.org/all/20261111035731.940893-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-25T02:23:28Z（我方 ping） | 否 | 线程 8 封；v3 后 0 人类回复，patchwork `14971025` state=`new` |
| **M11 pstore/ram v1（+ping）** | <https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-25T09:07:09Z（我方 ping） | 否 | 线程 4 封；v1 起 ≈13 天零回复（ping 已发，不再重复） |
| **M4 camss CSID/VFE v2** | <https://lore.kernel.org/all/20261031041154.308030-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-02T09:22:10Z（Loic） | 否 | 线程 11 封；Loic 意见已立案归 M4 lane，无新版本 |
| **iris colorspace v3** | <https://lore.kernel.org/all/20261128023628.24408-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-28T02:36:28Z（我方 v3） | 否 | 线程 7 封；Bryan 11-27 的评审已在 v2/v3 逐条回，现等 Bryan |
| **TNOC periphid B（已撤）** | <https://lore.kernel.org/all/20261127113158.932414-3-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-27T13:23:40Z（我方撤稿） | 否 | 线程 5 封；我方已撤，T23 仍不可关（等 Jie Gan 系列） |
| **aw86927 v4** | <https://lore.kernel.org/all/20261124045040.559317-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-24T04:50:40Z（我方） | 否 | 线程 7 封全我方；连 sashiko 都没审（静默 5.7 天） |
| **dpu gamma LUT v2（+ping）** | <https://lore.kernel.org/all/20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn/> | 2026-11-29T00:39:11Z（我方 ping） | 否 | 线程 2 封；ping 已发，0 人类回复 |
| **wayland-devel navigation-intent** | <https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/> | 2026-11-29T11:42:59Z（我方实发；hyperkitty 线程页显示 `29 Nov 1:42 p.m.`，未标时区） | 否 | **归档已出现、0 回复**（重发件 `<179595257914.1626363…>`；11-28 首帖的旧 MID 仍在 moderator 队列，未见第二份进入列表，符合 SENT.md 预判） |

### 1.2 上游 GitLab（gitlab.gnome.org 无 PAT ⇒ 列表级三件套；salsa 匿名可读）

| 条目 | URL | 最后活动（UTC） | 等我方动作 | 一句摘要 |
|---|---|---|---|---|
| phoc `#125` edge swipe | <https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125> | 2026-11-28T09:42:12Z（我方） | 否 | `opened`、13 notes、0 新；等 guidog 定"back"层位 |
| phoc `!829` navigation intent（Draft） | <https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829> | 2026-11-28T09:42:08Z（我方） | 否 | `opened` draft=True、notes=2、head `c2d2bf38` 未变 |
| phosh `!2005` power mode | <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005> | 2026-11-27T08:24:39Z（我方回帖） | 否 | `opened`、notes=3、head `5300355a`；等 guidog 第三轮 |
| stevia `#127` | <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127> | 2026-11-29T05:54:37Z（我方建帖） | 否 | 0 notes |
| stevia `!344` keypad backspace | <https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344> | 2026-11-29T09:02:31Z（我方回帖） | 否 | notes=2、head `32d3f319`；guidog `07:45:58Z` 那条已由我方 `09:02:31Z` 闭环，**无新** |
| gmobile `!131` elden panel | <https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131> | 2026-11-28T09:39:36Z（我方） | 否 | `opened`、notes=2、head `4865aa8d` |
| Mobian qcom-linux `#61` | <https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/work_items/61> | 2026-11-29T13:01:48Z（我方建帖） | 否 | `opened`、**0 notes**；问分支名/payload 形态，等 `tiol` 回。fork `xuqianhui/qcom-linux` 12:07Z 建好、暂无 `sm87xx` 分支 |

### 1.3 GitHub

| 条目 | URL | 最后活动（UTC） | 等我方动作 | 一句摘要 |
|---|---|---|---|---|
| droidloom `#48` | <https://github.com/denialwm/droidloom/issues/48> | 2026-11-27T14:45:11Z（我方第 3 次报告） | 否 | open、1 comment（全我方） |
| droidloom `#65` | <https://github.com/denialwm/droidloom/issues/65> | 2026-11-28T22:25:57Z（我方 retest） | 否 | **closed**（11-28T17:02:27Z，bot "fixed in release 52"）+ 我方 confirmed |
| droidloom `#69` | <https://github.com/denialwm/droidloom/issues/69> | 2026-11-28T01:55:36Z | 否 | open、0 comments |
| droidloom `#74` / `#75` | <https://github.com/denialwm/droidloom/issues/74> / `…/75` | 2026-11-29T02:36:46Z / `:50Z`（我方建帖） | 否 | open、各 0 comments |
| hexagonrpc PR `#31` | <https://github.com/linux-msm/hexagonrpc/pull/31> | 2026-11-29T00:26:47Z（我方重构 push） | 否 | open、`review_comments=2`、head `a23886a1`；flamingradian 首条评审已回，等下一眼 |

### 1.4 本轮不重做的三条线（派工单口径）

`phoc IME popup 0003`（`archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md`）、`phosh 应用网格菜单`（`archive/20261219-reports-old/phosh-appmenu-20261130.md`）、`边缘手势方向`（`archive/20261219-reports-old/edge-swipe-orientation-20261130.md`）已在 2026-11-30 本轮收口；本节只记通道读数（phoc `#125`/`!829` 见 1.2），**不复核结论**。

---

## §2 需要用户裁决或授权

| # | 事项 | 建议 | 依据 |
|---|---|---|---|
| A | **台账口径更正（需父代理裁定，我不改 SSOT）**：`TASKS/dim/D10.md` 与 `TASKS/UPSTREAM.md` 仍写「T41 Debian GitLab 账号未批 ⇒ Mobian 通道阻塞」 | 改为**已解除**：Thomas Goirand `2026-11-29T12:11:14+0100`（11:11:10Z）"Approved"；PAT `pi` 11:47:57Z；fork 12:07Z；issue `#61` 13:01:48Z | Outlook 邮件 `4859`/`4856`/`4878` 原文 + salsa API |
| B | **GNOME GitLab 无 PAT**（本轮 `glab` = `No token provided`）⇒ 读不到 notes 正文、`!829`/`!2005`/`!344`/`!131` 的"谁最后说话"只能靠 `updated_at` 推 | 若需 notes 级读数，**需用户**在 `gitlab.gnome.org` 建 PAT 并 `glab auth login --hostname gitlab.gnome.org`（我不代建、不代填） | `glab auth status --hostname gitlab.gnome.org`；匿名 `/notes`+`/discussions` = 401、单条 MR = 406（与 `reports/comms-track-20261128.md` §214 记录一致） |
| C | **USTC IMAP 凭据本轮不可用**（`secret-tool`: `Cannot get secret of a locked object`；`git credential fill` rc=128；seat0 上 `gdm-greeter` 会话 21 min idle ⇒ 登录 keyring 未解锁） | **阻塞：需用户**登录一次图形会话解锁 keyring（与 2026-11-26 同一失效模式）；本轮 kernel 侧已用 lore 线程 mbox 覆盖 | 见 §4 命令原文 |
| D | **wl2868c 收尾**：系列已进 `for-7.5`/linux-next，但 `TASKS/UPSTREAM.md` M3-DTS 行仍以「Waiting on bindings」为合并前提 | 待 7.5 合并窗口后由父代理更新 M3-DTS 的"等 v10 1/2 取件"判据（现 `qcom.yaml` `grep -c elden` 仍应为 0） | Mark Brown `Applied` 原文 + `git.kernel.org` plain 200/404 |

> 说明：**本轮不需要任何"回复草稿"** —— 无未答评审。若下一轮出现，按三件必备（AI 披露 / 每论断可复现证据 / 逐条回应）起草，仍须用户按批放行投递。

---

## §3 未做 / 未发 / 未核清单（只读边界）

1. 未发任何邮件、评论、MR；未改订阅；未改 `TASKS/NEXT.md` 的 T 行状态；未 `git commit`。
2. **USTC IMAP 未读**（§2-C）：因此"有没有只发给我、未 Cc 列表的私人回复"这一面**本轮未证实**（风险见 §5）。
3. GitLab GNOME **notes 正文未读**（§2-B）：`#125`/`!829`/`!2005`/`#127`/`!344`/`!131` 的"无新回复"由 `updated_at`/`user_notes_count`/`sha` 三件套推出，非逐条读正文。
4. lore **搜索面**（`?q=`）本轮 403（非挑战页，属禁用），故只做"已知 MID 的线程 mbox"；**未做**"按发件人全量扫新帖"。Anubis 挑战用 `~/.local/bin/lore-query.py` 的 PoW 实现绕过（`t.mbox.gz` 200）。
5. patchwork **列表查询** `?q=` 被 Anubis 拦（`?series=`/`/patches/<id>/` 仍 200）；未做全量 submitter 扫描。
6. 外围仓库（coolapk-desktop `#85`、audio-share `#197`、Ahab `#1042`、Lix `#346`、Bettbox `#682`）顺带查了最后一条评论：**均无待答**（Bettbox 已由维护者关）。

---

## §4 复现命令（全部只读）

```bash
# ── USTC IMAP 为何不可用（阻塞证据）
timeout 10 secret-tool search --all service smtp            # -> "Cannot get secret of a locked object"
python3 ~/.local/bin/read-mail-ustc.py --days 1             # -> keyring 无凭据（rc=128 路径）
loginctl list-sessions                                      # seat0 上 gdm-greeter = 图形会话未登录

# ── Outlook 通道（可用；覆盖 GitLab/GitHub 通知面）
sh scripts/read-mail-outlook.sh --days 2 --mailbox all | head -20
#   4859 Thomas Goirand "Approved" / 4856 Welcome to GitLab / 4878 Debian GitLab PAT
#   4891 gitlab.freedesktop.org PAT / 4849 guidog Re: stevia !344（= 上轮已闭环那条）

# ── 内核线程封数（Anubis 用 lore-query.py 的 PoW；见 /tmp 脚本，等价命令如下）
curl -sS -A 'Mozilla/5.0' -o t.mbox.gz \
  'https://lore.kernel.org/all/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz'
gunzip -c t.mbox.gz | grep -c '^From '          # battmgr = 25；coresight = 3；dwc3 = 5；…（§1.1 表内数值）

# ── wl2868c 已合入（内容级）
curl -sS -o /dev/null -w '%{http_code}\n' \
  'https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml'   # 200
curl -sS -o /dev/null -w '%{http_code}\n' \
  'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml'   # 404（等 7.5 窗口）

# ── GitLab GNOME 匿名三件套（必须 --noproxy '*'，走代理会 406）
curl -sS --noproxy '*' 'https://gitlab.gnome.org/api/v4/projects/16763/issues/125' | head -c 200
curl -sS --noproxy '*' 'https://gitlab.gnome.org/api/v4/projects/19269/merge_requests?state=all&per_page=100'

# ── salsa / GitHub
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/repository/branches?per_page=100&search=sm8'
gh api repos/denialwm/droidloom/issues/48/comments --jq '.[-1] | "\(.created_at) \(.user.login)"'
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) \(.updated_at) \(.head.sha[0:8])"'
```

---

## §5 残余风险

1. **私人回复不可见**（§2-C）：若某维护者只回我、不回列表，本轮看不到；下一轮 keyring 解锁后应用 `--replies-only` 补一次全量。
2. **GitLab 判"无新"是间接证据**（§2-B）：若有人只改了 description 而不发 note，`updated_at` 会变、若只删 comment 则 notes 数会减 —— 两种都不会漏，但"谁说的"读不到。
3. **T41 口径冲突**：本报告 §2-A 判「已解除」，而 SSOT 仍写「阻塞」。在父代理改 SSOT 之前，任何人读 `TASKS/dim/D10.md` 旧段会得到相反结论（本文件已追加更正段，但沿用旧段的读者仍可能误判）。
4. `navigation-intent` 的**旧 MID 件**仍在 moderator 队列：若之后被放行，列表会出现内容相同的第二份（已在 SENT.md 预判，无需动作）。

**产物**：`/home/xuqianhui/y700-elden/archive/20261219-reports-old/comm-track-20261130.md`（本文件）

---

## §9 父代理补记：keyring/PAT 解锁后的**直接读数**（2026-11-30 07:0x，取代本文 §0-②/§4 的「推断」）

用户已登录图形会话并把 GNOME GitLab PAT 放进 keyring，两条通道当场恢复；本节是用**读到的内容**复核 §1 的结论。

| 项 | 复核实测 | 与 lane 结论 |
|---|---|---|
| USTC IMAP | `mail.ustc.edu.cn:993`，keyring `smtp/xiaqinghuan@mail.ustc.edu.cn` 取密码 **0.10 s**；`SELECT INBOX` + `SINCE 30-Nov-2026` = **0 封**；`SINCE 28-Nov` 33 封全为 GitLab 流水线通知 / wayland-devel 订阅回执 / 教务通知 / libcamera 列表件 | 一致（人类新信 0） |
| outlook（himalaya） | `scripts/read-mail-outlook.sh --days 2 --mailbox all`：三箱最新 = **11-29 19:50 +08** 的 GitLab 账号通知（PAT/SSH/2FA，用户建号回执） | 一致（人类新信 0） |
| GNOME GitLab API | 直连 **406**；`7890` 混合端口「自动选择」节点也 **406**；切 **香港WAP-优化2** 后 **200**（`PUT http://127.0.0.1:9090/proxies/节点选择 -d '{"name":"香港WAP-优化2"}'`） | 补上 lane 说的「无 PAT ⇒ 读不到正文」 |
| notes 正文 | phoc `#125` 13 / `!829` 2 / phosh `!2005` 3 / stevia `#127` 0 / `!344` 2 / gmobile `!131` 2 —— **末条全部是我方**（11-28 09:42Z / 11-29 09:02Z） | 一致（0 条需我方动作） |
| 4 个 MR 的 CI | 全部 **success**：phoc `!829` `c2d2bf38`、phosh `!2005` `5300355a`、stevia `!344` `32d3f319`、gmobile `!131` `4865aa8d` | 新增信息（stevia 早前 `2620a215` 的失败流水线已被 `32d3f319` 取代） |

结论不变：**0 条需我方动作、0 条投递**；唯一待外部的是 Mobian `#61`（等 `tiol` 回分支名/payload 形态）与 phoc `#125`（等 guidog 定 "back" 层位）。
