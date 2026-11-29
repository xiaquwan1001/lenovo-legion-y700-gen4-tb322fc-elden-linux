# D10 通信跟踪 · 2026-11-29 晚第三轮（lane D10，只读 + 起草，零投递）

> **窗口**：上轮 `-e` 收口 `2026-11-29T05:47Z` → 本轮收口 `2026-11-29T11:5xZ`。
> **只读纪律**：未发信、未回帖、未推 MR、未注册任何账号/通道；唯一写入 = 本文件。
> **口径**：lore 一律 `t.mbox.gz` + 默认 curl UA（`/raw` 本轮 403，改从线程 mbox 提取原文复核）；
> GitLab 用 `glab`（GNOME 认证态）；GitHub 用 `gh`（`env -u *_proxy`）；
> patchwork 用默认 curl UA 直连（可用）；**git.kernel.org 本轮直连 IPv4/IPv6 均 rc=124 超时**，
> 按全局规则 1 判别后改走本机代理 `127.0.0.1:7890`（0.2 s 200），内容级检查全部经代理完成。

---

## §0 一行结论

**窗口内人类新信 1 条**（guidog `2026-11-29T07:45:58Z` stevia `!344` 评审），**需我方回应 0 条**（我方已于同日 `09:02:31Z` 在该 MR 逐条回帖，现等 guidog 下一眼）；T41 Mobian 通道仍阻塞。

---

## §1 逐线程表

| # | 线程 | 上次状态（基线 `-e` 05:47Z） | 本次状态（11:5xZ） | 最后活动时间（UTC） | 需回应? | 读数命令 |
|---|---|---|---|---|---|---|
| 1a | **battmgr SDP v3**（MID `20261129091917.1324744-1-…`） | 17:19+0800 刚投，`Result: 250` | **0 回复**；lore 线程 25 封（10-27 原线程同 25），末封 = 我方 v3 本身；patchwork **已摄取**：patch id `15033864`、series `1225623`、**project=linux-arm-msm**（非 linux-pm；`project=linux-pm&q=xiaqinghuan` 0 命中）、state=`new`、check=`pending` | 2026-11-29T09:19:17Z（我方 v3） | 否 | `curl 'https://lore.kernel.org/all/<MID>/t.mbox.gz'`；`curl 'https://patchwork.kernel.org/api/1.2/patches/15033864/'` |
| 1b | battmgr v3 lore 原文复核 | —— | **四项全过**：① 收件人 To linux-pm + Cc sre/konradybcio/linux-arm-msm/linux-kernel；② AI 披露段在（"[AI-assistance disclosure] … author has proofread …"）；③ changelog v1→v2→v3 完整；④ diff 完整（28 个 `+` 行，`qcom_battmgr.c` 单文件） | 同上 | 否 | `gunzip -c /tmp/bm3-th.mbox.gz \| awk '/^From /{c++} c==25'` 后 grep 头/正文 |
| 2 | **coresight A v2**（`20261127133017.1606830-1-…`，ctcu/tpda + `Fixes:`） | 3 封，0 人类回复 | **0 新回复**（线程仍 3 封，末 = 我方 11-27）；**未进树**：torvalds 与 linux-next 的 `coresight-ctcu-core.c` / `coresight-tpda.c` `MODULE_DEVICE_TABLE` 计数均 **0**。B 系列 superseded 帖（`20261127113158…` 线程 5 封）无新动 | 2026-11-27T13:30:17Z（我方 v2） | 否 | `curl <git.kernel.org>/plain/drivers/hwtracing/coresight/coresight-{ctcu-core,tpda}.c \| grep -c MODULE_DEVICE_TABLE`（经代理） |
| 3 | **TNOC periphid B**（我方已撤）/ Jie Gan `1214623` | v1（11-18）4 贴，未进树 | **Jie Gan 无新版本**：patchwork `project=linux-arm-msm&q=TraceNoC` 最新 = 11-18 v1（1/4 `handled-elsewhere`、2–4/4 `new`）；内容级 `sm8750.dtsi` `tn@109ab000` 在 torvalds/linux-next 仍无 `primecell-periphid`、`coresight-tnoc.c` 仍是 amba 探测 ⇒ **T23 不可关**，继续「等 Jie Gan 系列进树或出 v2」 | 2026-11-18T07:01:45Z | 否（处置维持「不跟帖」） | `curl 'https://patchwork.kernel.org/api/1.2/patches/?series=1214623'`；`curl <git>/plain/arch/arm64/boot/dts/qcom/sm8750.dtsi \| grep -cE periphid` |
| 4 | **navigation-intent 首帖**（`179585895673.2877352…`） | lore 404（待审核） | **仍 404**，未进归档、无回复；辅助事实：wayland-devel **订阅已确认**（`[10510]` Welcome `11-29T00:28:49Z`），首帖是在订阅生效前投的，继续卡审核队列 | ——（无归档时间） | 否（等归档出现） | `curl 'https://lore.kernel.org/all/179585895673.2877352.14872169215361909869@mail.ustc.edu.cn/t.mbox.gz'` → 404 |
| 5a | **DSI-PHY v3**（M6） | Dmitry R-b 11-27T20:26Z | **0 新**（线程仍 2 封）；未进树：torvalds/linux-next `dsi_phy_7nm.c` `PLL_SYSTEM_MUXES` 均 **2**（合并后应为 3） | 2026-11-27T20:26:47Z | 否 | `curl <git>/plain/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c \| grep -c PLL_SYSTEM_MUXES` |
| 5b | **WCN7861**（M3-6） | 从未投递 | **0 动静**（无外发即无线程，口径 = 无 MID 可查，非 0 命中） | —— | 否（维持「未投」） | —— |
| 5c | **camss CSID/VFE v2**（series 1197609） | Loic 11-02 回帖 | **0 新**（lore 线程仍 11 封，末 = Loic `11-02T09:22:10Z`）；patchwork 两贴均 `state=new`（14928872/14928873） | 2026-11-02T09:22:10Z | 否（意见内容已在 `-e` §3 立案，归 M4 lane） | `curl 'https://lore.kernel.org/all/20261031041154.308030-1-…/t.mbox.gz'`；`curl '…/api/1.2/patches/?series=1197609'` |
| 6 | **gmobile `!131`**（project 22559） | opened，我方 09:40Z 重写 + 回帖 | **无 review/merge 动作**：`opened`、draft=False、notes 最新一条仍 = 我方 `11-28T09:40:15Z`，head `4865aa8d` 不变 | 2026-11-28T09:40:15Z | 否 | `glab api 'projects/22559/merge_requests/131'` + `/notes?sort=desc` |
| 7 | **phoc `#125` + `!829`**（project 16763） | guidog 三封已闭环，我方转 draft | **无维护者新回复**：#125 `opened` 13 notes（末 = 我方 `11-28T09:42:12Z`）；!829 `opened` draft=True，末 note = 我方 `11-28T09:42:08Z`，head `c2d2bf38` 不变 | 2026-11-28T09:42:12Z | 否 | `glab api 'projects/16763/issues/125'` / `'projects/16763/merge_requests/829'` |
| 8 | **stevia `#127` + `!344`**（project 19269） | 05:54/05:55Z 刚投 | **唯一人类新信**：guidog `2026-11-29T07:45:58Z` 在 !344：「the bug is elsewhere though: the keypad can never show when no input method is active … how do you get into this situation?」；**我方 `09:02:31Z` 已回**（IM-active 分支 + `pos-input-surface.c:824` 调用链 + 设备/GTK 双 repro）⇒ 本轮 0 欠回应，等 guidog；CI pipeline `1155224` **success**（06:02Z，63 s）；#127 仍 0 note | guidog 2026-11-29T07:45:58Z / 我方 09:02:31Z | **否（已回应）** | `glab api 'projects/19269/merge_requests/344'` + `/notes?sort=desc` |
| 9a | **droidloom `#65`** | open，全我方 comments | **状态变化：closed** —— `synthia-si[bot]` 于 `11-28T17:02:27Z` 关（state_reason=completed，同分其「fixed in release 52」评论）；我方 `22:25:57Z` retest **confirmed fixed** ⇒ 闭环，无需动作 | 2026-11-28T22:25:57Z | 否 | `gh api repos/denialwm/droidloom/issues/65`（closed_at/closed_by） |
| 9b | droidloom `#69`/`#74`/`#75` | open，0 或全我方 comments | **0 变化**：#69 open 0 comments（updated 11-28T01:55Z）；#74/#75 open 0 comments（updated 11-29T02:36Z = 我方建帖） | 2026-11-29T02:36:50Z | 否 | `gh api repos/denialwm/droidloom/issues/{69,74,75}` |
| 9c | **hexagonrpc PR `#31`** | 首条人类评审已回 | **0 新**：reviews 仅 2 条 = flamingradian `11-28T16:55:55Z` + 我方 `11-29T00:26:47Z`；issue comments 0；`open`、mergeable=true、7 commits | 2026-11-29T00:26:47Z | 否 | `gh api repos/linux-msm/hexagonrpc/pulls/31` + `/reviews` |
| 10 | **T41 Mobian** | 账号申请未批 | **仍阻塞**：Debian GitLab 账号未批 ⇒ Mobian MR 通道不可用；本轮未起草任何投递动作、未创 fork/替身通道 | —— | 否（只记账） | —— |

### 邮箱（窗口 05:47Z→11:5xZ）

USTC INBOX 新增 **0 封上游人类信**：本轮 `--days 1` 拉取与 `-e` 轮一致（最新 `[10514]` 03:00Z GitLab bot、`[10512]` 教务系统），Junk 0、Sent 无新增外发。outlook 未重跑（上轮 5×PASS，本轮无触发条件）。

---

## §2 需回应的草稿

**无。** 唯一的人类新信（guidog stevia `!344` 07:45:58Z）已由同日 `09:02:31Z` 的回帖闭环（该回帖在本窗口之前已发出，非本轮动作）；guidog 的下一条评审落点 = 「keypad 何时可见」的机制分歧，我方已给 `select_layout_by_im_purpose()` 不看 IM-active 的代码级反驳 + 双 repro。若 guidog 维持原判，届时需要的动作是**改 MR 走法**（或在 #127 对齐认知），不是回信——留待下一轮按其回应起草。

---

## §3 未做 / 未发清单

1. 未发任何邮件/评论/MR（含 git send-email、GitHub/GitLab 回帖）——父代理逐条裁决口径。
2. T41：未起草 Mobian 投递、未创 fork、未注册替身通道（仍阻塞，只记账）。
3. lore 搜索/HTML 面（`?q=`、`lore-query.py`）本轮仍被 Anubis 拦（4 轮挑战后仍拦，v1.28.2）——TNOC/上游检索改用 patchwork API + 已知 MID t.mbox.gz，未受阻。
4. `/raw` 端点本轮 403（-e 轮口径失效），battmgr v3 原文复核改从线程 mbox 第 25 封提取，结论等效。
5. git.kernel.org 直连超时为**本轮网络事实**（IPv4/IPv6 均 rc=124；www.kernel.org 200 正常）；内容级检查经本机代理完成，未判「上游不可达」。
6. camss v2 的 Loic 意见正文仍未精读（`-e` 已立案归 M4 lane，本 lane 未重复下载）。

**产物**：`/home/xuqianhui/y700-elden/reports/comms-track-20261129-c.md`

**Verify**：
```bash
curl -sS 'https://patchwork.kernel.org/api/1.2/patches/15033864/' | grep -o '"state":"[a-z]*"'   # state=new
curl -sS -o /dev/null -w '%{http_code}\n' 'https://lore.kernel.org/all/179585895673.2877352.14872169215361909869@mail.ustc.edu.cn/t.mbox.gz'  # 404
gh api repos/denialwm/droidloom/issues/65 --jq .state                                            # closed
glab api --hostname gitlab.gnome.org 'projects/19269/merge_requests/344/notes?per_page=5' | grep -c guidog
```
