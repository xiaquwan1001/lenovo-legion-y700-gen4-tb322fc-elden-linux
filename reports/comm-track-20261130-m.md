# D10 通信跟踪 · 2026-11-30（m 轮，常设 lane：**只读，零投递 / 零回帖 / 零评论 / 零 MR / 零订阅变更 / 零 commit**）

> **窗口（实际 UTC）**：`2026-11-30T05:23:14Z`（= l 轮 `reports/comm-track-20261130-l.md` §0 的读数末点）→ 读数末点 `2026-11-30T05:48:43Z`（≈25.5 min）。
> **时钟核对**：本地 `date -u` = `2026-11-30T05:43:55Z` vs lore HTTP `date: Mon, 30 Nov 2026 05:43:56 GMT`（差 1 s）⇒ 一致，直接采信。
> **只读纪律**：本轮未发信 / 未回帖 / 未评论 / 未开 MR / 未改订阅 / 未改 `TASKS/` 或任何共享文档 / 未 `git commit`。**唯一写入面 = 本文件**（`reports/comm-track-20261130-m.md` 写入前不存在，已核）。
> **取数复用**既有资产：`~/.local/bin/lore-query.py`、`/tmp/d10i_lore.py`（i 轮四线程版，仍可用）、`scripts/read-mail-outlook.sh`、`~/.local/bin/read-mail-ustc.py`、`gh`（登录态 `xiaquwan1001`）、`secret-tool`（GNOME PAT）。**本轮未新建任何脚本、未新增任何文件到仓库外敏感位置**。
> **凭据**：GNOME PAT 经 `secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org` 读取（**55 B**），**未写入本文件或任何文件**；fd.o 仍**无任何 token**。
> **禁止项遵守**：**未**执行 `scripts/reports-index.py --help`（只跑 `--check`）。

---

## §0 三行结论

1. **本轮（≈25.5 min）九项必查全部零增量：零人类新信、零新评审、零新 pipeline、零新 commit。** 六类「负向确认」与 l 轮**逐字相同** —— fd.o `#343` 仍 `user_notes_count=1` / `updated_at=2026-11-30T03:41:42.707Z`（**第 7 轮连续确认无第二条回复**，首条人类回复距今 2.12 h），dwc3 v17 仍 `msgs=5` / 四类 trailer 全 0（Greg 末封 `11-29T16:52:26Z`、Thinh 末封 `11-25T02:49:23Z`，二人窗口内 0 封，v17 静默 263 min），iris v4l2 线程仍 `msgs=7` / 末封 = v3 cover `11-28T02:36:28Z`（v3 后 0 人类回复，静默 51.20 h）+ `175036` 仍 `under-review`/`check=success`/`/checks/` 12 条全 success，salsa `#61` 仍 1 note（我方 `03:11:32Z`，2.62 h 无回）/ pipeline 仅 `1226187 failed` / heads 53 / `last_activity_at=03:09:26.564Z`，droidloom `#79` 仍 `c=1`（我方 `01:12:14Z`，4.61 h 无维护者回）、`#69/#74/#75` 与 issue/PR/release 面全静，GNOME 七件 7/7 未变 + 组聚合窗口内 `0/0`，hexagonrpc `#31` 仍 `action_required`（末活动 `11-29T00:26:47Z`，29.37 h）。
2. **两条通道口径本轮有实测变化（都是「变好」，不是新故障）**：① **GNOME 直连 `--noproxy '*'` 本轮 = 200 / 4464 B**（l 轮同探针 = 406 / 0 B），`-x http://127.0.0.1:7890` 同样 200 / 4464 B，节点仍 `香港WAP-优化2` ⇒ 406 是**间歇性出口问题**，不是 PAT/权限问题（PAT 仍 55 B）；② patchwork **linuxtv `/checks/` 连续第 2 轮可读**（`patches/175036/checks/` = **200 / 5844 B / 0 处 anubis**），而 **kernel.org 仍 Anubis**（200 / 7045 B / 7 处）⇒ l 轮的「曾挡过」口径继续成立，kernel.org 侧继续记「通道不可用」而非 0 读数；另 fd.o `discussions.json` **连续第 5 轮 Anubis**（200 / 7458 B / 7 处）。
3. **门禁进 lane 前是绿的、基线已从 l 轮的 906 涨到 909**（`reports-index.py --check` = `reports/README.md 是最新的（909 篇）`；`reports-orphan-check.py --check` = `CHECK OK: all 刻度 0 孤儿（909 篇全部有角度层合规指针）`）⇒ 本文件为第 **910** 篇，落盘后 README 会按预期变「过期」，需父代理重跑索引（见 §2-B）。

---

## §1 逐条状态表（九项一项不落；「读数」列一律为原始输出值；「= l」= 与 l 轮逐字相同）

### 1.1 必查 ① — fd.o `wayland-protocols#343`：**有没有第二条回复？→ 没有（第 7 轮确认）**

| 项 | 本轮读数（05:44Z 取） | 增量 |
|---|---|---|
| `GET /api/v4/projects/wayland%2Fwayland-protocols/issues/343` | HTTP **200 / 4883 B**；`iid=343` `state=opened` `author=xuqianhui` `created=2026-11-29T12:16:32.171Z` **`updated_at=2026-11-30T03:41:42.707Z`** **`user_notes_count=1`** | **= l（四字段逐字未变 ⇒ 仍只有 1 条人类回复）** |
| `/-/issues/343/discussions.json` | HTTP **200 / 7458 B**，正文仍是 **Anubis 挑战页**（`grep -c -i anubis` = **7**，`Making sure you&#39;re not a bot!`） | **连续第 5 轮不可用**（h 轮一次性 200；i/j/k/l/m 均 Anubis；B 7457→7458 = 挑战页长度抖动，非状态变化） |
| Outlook inbox 最新（`--days 1`，首行即最新） | **`4915 * 2026-11-30 11:41 Yves Auxier (@orowith2os)  Re: wayland-protocols | Navigation/…(#343)`**（= `03:41Z`）—— **其后无任何 inbox 条目** | **= l（0 新；`#343` 无第二条通知）** |
| Outlook junk 最新 | `161 2026-11-30 05:45 GoRaven …`（= `11-29T21:45Z`，窗口前） | 0 新 |
| 判读 | 三信号同向（`notes=1` / `updated_at` 停在 `03:41:42.707Z` / Outlook 无新通知） | **第二条人类回复 = 无** |

**结论**：`#343` 仍只有 1 条人类回复（`orowith2os` `03:41:42Z`，距今 **2.12 h**）⇒ 不触发「追加回帖」分支；§2-A 的决策（是否投出既有草稿）**原样挂起第 6 轮**，草稿 `out/mail-20261130/fdo-343-reply.md` 仍在位（3529 B，mtime `11-30 12:01` 本地 = `04:01Z`，未改动）。

### 1.2 必查 ② — iris v4l2 线程（`linux-media`）+ patchwork linuxtv `175036` state/check/`/checks/`

| 项 | 读数 | 增量 |
|---|---|---|
| 线程 `t.mbox.gz`（v1/v2/v3 三个 MID 解析回**同一线程**，三 URL 字节全同） | `ct=application/gzip`，**gz 16939 B / 展平 57949 B**，**`msgs=7`**；逐封 `[1..4]` 我方 v1 `-4/-1/-3/-2`（`Fri, 27 Nov 2026 23:20:2x +0800`）、`[5]` **Bryan O'Donoghue `<6505dda0-f534-4705-bcea-ecf5f6b9ec30@kernel.org>` `16:04:09 +0000`**、`[6]` 我方 v2 cover `11-28T08:37:37+0800`、`[7]` 我方 v3 cover `11-28T10:36:28+0800` | **= l（字节/封数/逐封 MID 逐字相同）** |
| **末封** | **`2026-11-28T02:36:28Z`（v3 cover `<20261128023628.24408-1-…>`）= 线程末封** | = l |
| v3 之后是否有人回 | **没有**。`linux-media` 倒序检索（`?q=iris colorspace&x=A`）首条仍是 `[PATCH v3] …` **`2026-11-28T02:36:43Z`**，次条 v2 `00:37:47Z` | **0 人类回复（静默 51.20 h）** |
| 线程 trailer | `reviewed-by=0` `tested-by=0` `acked-by=0` `reported-by=0` `signed-off-by=6` | = l（唯一人类评审仍是 Bryan `11-27T16:04:09Z`） |
| patchwork `175036` 主体 | HTTP **200 / 15696 B**：`state=under-review`、`check=success`、`archived=false`、`date=2026-11-28T02:36:28`、`name=[v3] …`、`series=34987`、`delegate.id=68966`（`username` 字段原样 = `0xB0D`，见下注） | **= l（三件全未变）** |
| patchwork `175036/checks/` | **HTTP 200 / 5844 B / 0 处 anubis**；**12 条 checks 全 `success`**（`HTML_report / report / bisect / doc / build-basic / cocci / static / abi / media-patchstyle / 1-media_style / checkpatch / 1-checkpatch`，时间 `2026-11-28T04:26:44–51`） | **= l（连续第 2 轮可读，口径稳定）** |
| 我方提交者全量（前 12） | `175036 under-review`（v3）· `175033 superseded`（v2）· `174913/174907/174910 changes-requested`（v1 三封）· `168139/168136 new`（camss v2 10-31）· `167839/167842/167848 new`（camss 10-29）· `167575/167572 rejected`（camss v2 10-28） | = l |

> **口径注（更正 l 轮 §2-C② 的表述，不改共享文档）**：l 轮把我方记的 `0xB0D` 判为「与 id 68966 不符的十六进制误写」，**实际不是误写** —— patchwork linuxtv 的 API 里 `delegate` 对象是 `{"id": 68966, "username": "0xB0D", "first_name": "Bryan", "last_name": "O'Donoghue", "email": "bryan.odonoghue@linaro.org"}`，即 **`0xB0D` 是账号的 `username` 字面值**（Patchwork 用户名可以是这种形式），与数字 id 68966（= `0x10D66`）**本来就是两个字段**。建议 D10 后续统一写「delegate id 68966 / username `0xB0D`（Bryan O'Donoghue）」，不要再用「hex 不一致」的说法。

**结论**：维护者最后人类消息仍是 **Bryan 的 v1 评审（11-27T16:04:09Z）**；**我方欠动作 = 无**（等 Bryan 对 v3 表态，不催）。

### 1.3 必查 ③ — dwc3 v17（cover `<20261130012603.189458-1-…>`）+ trailer 四类 + Greg/Thinh 最新一封

| 项 | 本轮读数 | 增量 |
|---|---|---|
| 线程 `t.mbox.gz` | `ct=application/gzip`，**gz 28060 B / 展平 83658 B**，**`msgs=5`**；`[1..4]` 四封全 `Qianhui Xu`（`Mon, 30 Nov 2026 09:26:0x +0800`，`-3/-4/-2/-1`）、`[5]` **`sashiko-bot@kernel.org` `01:35:30 +0000` `<sashiko-outbox-240210@kernel.org>`** | **= l（封数/字节/MID 逐字相同，0 新）** |
| **四类 trailer** | **`reviewed-by` 0 · `tested-by` 0 · `acked-by` 0 · `reported-by` 0**；另 `signed-off-by` **3** | **= l（四类全 0）** |
| 线程 From 清单 | `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` ×4 + `sashiko-bot@kernel.org` ×1 | 0 位人类评审者 |
| **Greg KH**（`f:gregkh`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-29T16:52:26Z`** — `Re: [PATCH] USB: hso: fix skb leak on device close and teardown`（`2026112954-sedan-unstamped-3781@gregkh`）；次条 `16:42:09Z`（`[NOTE] usb: dwc3: qcom: .shutdown …` 回信）、三条 `14:07:00Z`（**均非我方 v17 线程**） | **= l（窗口内 0 封）** |
| **Thinh Nguyen**（`f:Thinh.Nguyen`，`linux-usb`，`x=A` 倒序首条） | **`2026-11-25T02:49:23Z`** — `Re: [PATCH] usb: dwc3: skip extcon lookup for fixed-role mode`（`awZKeWuFsccOiJCC@vbox`） | **= l（静默 122.99 h ≈ 5.1 天）** |
| 旁证：整串检索（`?q=dwc3+two+connectors&x=A`，非只靠 mbox 归并） | 首条仍是 `Re: [PATCH v17 0/3] …` = **`sashiko-bot` `2026-11-30T01:35:31Z`**，其后 4 条全为我方 `01:26:16Z` 投出件 | **确认 v17 之后除机器人外无任何新消息** |
| 静默时长 | cover `01:26:00Z` → `05:48:43Z` = **263 min（4.38 h）** | +26 min，仍属正常 |

**结论**：v17 唯一外部反馈仍是机器人「no issues」（**不得当审核背书、不得在 vN 覆盖信里引用**）；**我方欠动作 = 无，不催**。

### 1.4 必查 ④ — denialwm/droidloom（`gh` 登录态 `xiaquwan1001`）

| 对象 | 读数 | 增量 |
|---|---|---|
| `#79` | `open` `upd=2026-11-30T01:12:14Z` `c=1`；评论仅 `7265933108 xiaquwan1001 2026-11-30T01:12:14Z` | **= l（维护者 0 回；现龄 4.61 h）** |
| `#69` | `open` `upd=2026-11-28T01:55:36Z` `c=0` | = l |
| `#74` | `open` `upd=2026-11-29T02:36:46Z` `c=0` | = l |
| `#75` | `open` `upd=2026-11-29T02:36:50Z` `c=0` | = l |
| 新 issue（`state=all&sort=created&desc` 前 8） | `#79 2026-11-30T01:05:47Z`（最新）· `#78 11-29T10:08:14Z` · `#77 11-29T08:39:55Z` · `#76 11-29T06:57:21Z` · `#75` · `#74` · `#73 11-28T20:48:08Z` · `#72 closed 11-28T16:29:20Z` | **= l（无新件）** |
| 新 PR | `search?q=repo:denialwm/droidloom+type:pr` ⇒ **`total_count=0`** | = l（结构性 0） |
| 新 release / 仓状态 / 新 commit | release 仅 `packages 2026-09-11T13:09:20Z`（= l）；`pushed_at=2026-11-30T00:53:24Z`、`open_issues_count=36`、`stars=628`（= l）；`commits?since=2026-11-30T05:23:14Z` ⇒ **`0`** | **窗口内 0 提交** |

### 1.5 必查 ⑤ — salsa `Mobian-team/devices/kernels/qcom-linux` `#61` + fork

| 项 | 读数 | 增量 |
|---|---|---|
| `#61` 主体 | HTTP 200 / 4298 B；`state=opened` `created=2026-11-29T13:01:48.181Z` `updated=2026-11-30T03:11:32.250Z` `user_notes_count=1` `iid=61` | **= l** |
| `#61` `discussions.json` | HTTP **200 / 8737 B**；list **长度 1**；唯一 note `id=839158 created=2026-11-30T03:11:32.187Z author=xuqianhui system=False` | **= l（1 note 仍是我方自答；维护者 0 回，已 2.62 h）** |
| **pipeline** | `GET /projects/120653/pipelines?per_page=6`（200 / **323 B**）⇒ **只有 1 条**：`1226187 failed source=push ref=mobian-sm8750-7.2 sha=48bccc69 created=2026-11-30T03:09:27.955Z updated=03:13:37.792Z` | **= l（无新 pipeline）** |
| fork heads | `git ls-remote --heads` ⇒ `48bccc6970e08dd51b4dd5874a0a37704d5278c5 refs/heads/mobian-sm8750-7.2`；**heads 总数 53** | **= l（53 未变，无新 push）** |
| fork `last_activity_at` | `2026-11-30T03:09:26.564Z`（`/projects/120653`，200 / 2108 B） | = l |

> **口径提醒**：fork CI 红**已定因**（Mobian 打包面 × Debian 通用 salsa-ci 的 `build`/`build i386`/`build source` 失败，非内容问题），见 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`。本轮仍**不把「红」当新问题**，只记「有没有新 pipeline」= **没有**。

### 1.6 必查 ⑥ — gitlab.gnome.org 七件（PAT 55 B；按要求一律 `-x http://127.0.0.1:7890`）

| 对象 | `state` / `updated_at` / `user_notes_count` / `sha` | notes 总条数与**末 3 条** | 增量 |
|---|---|---|---|
| phosh `!2013`（16747） | `opened` / `2026-11-30T00:38:37.779Z` / **0** / `bc6975ae` | **2** 条，全 system（`00:38:42.292Z` mentioned in commit、`00:38:44.170Z` added 1 commit `bc6975ae`）；pipelines 仍 `1155582 manual bc6975ae`（created `00:38:44.487Z` / updated `00:45:02.402Z`）+ `1155581/1155580 canceled` | **= l** |
| phoc `#125`（16763） | `opened` / `2026-11-28T09:42:12.077Z` / **13** | **20** 条；末 3：`11-28T08:50:53.677Z guidog`(人) → `09:40:36.516Z xuqianhui1001`(sys) → **`09:42:12.057Z xuqianhui1001`(人，我方)** | = l |
| phoc `!829`（16763） | `opened` / `2026-11-28T09:42:08.756Z` / **2** / `c2d2bf38` | **8** 条；末 3：`09:40:45.673Z`(sys 改描述) / `09:40:54.705Z`(sys 改描述) / **`09:42:08.734Z xuqianhui1001`(人)** | = l |
| phosh `!2005`（16747） | `opened` / `2026-11-27T08:24:39.948Z` / **3** / `5300355a` | **7** 条；末 3：`11-24T06:46:10.656Z`(sys) / `06:53:31.610Z`(sys) / **`11-27T08:24:39.881Z xuqianhui1001`(人，AI 披露)** | = l |
| stevia `#127`（19269） | `opened` / `2026-11-29T05:54:37.698Z` / **0** | **3** 条，全 system（`05:54:57.509Z` / `05:55:04.409Z` / `06:01:27.756Z`） | = l |
| stevia `!344`（19269） | `opened` / `2026-11-29T09:02:31.779Z` / **2** / `32d3f319` | **4** 条；末 3：`11-29T06:01:40.767Z`(sys) → **`11-29T07:45:58.731Z guidog`(人，对方)** → **`11-29T09:02:31.752Z xuqianhui1001`(人，我方)** | = l（仍等 guidog） |
| gmobile `!131`（22559） | `opened` / `2026-11-30T01:29:59.259Z` / **2** / `4865aa8d` | **7** 条；末 3：`11-28T09:39:36.240Z`(sys) → `11-28T09:40:15.485Z xuqianhui1001`(人) → **`2026-11-30T01:29:59.294Z xuqianhui1001`(sys，标题改写 = 父代理 T29 动作，非第三方)** | = l |
| 组聚合（窗口） | `groups/World%2FPhosh/{issues,merge_requests}?state=all&updated_after=2026-11-30T05:23:14Z` ⇒ **`0` / `0`**（两组均 HTTP 200 / 2 B = `[]`） | — | **窗口内 0/0** |

> **通道备注（本轮变化）**：同一探针 `19269/issues/127` 本轮 **直连 `--noproxy '*'` = 200 / 4464 B**、**`-x http://127.0.0.1:7890` = 200 / 4464 B**，节点仍 `香港WAP-优化2`；七件全部 200（每件 `HTTP=200` 逐条列在 §4）。⇒ l 轮记的「直连恒 406」**不成立为恒定规律**，应改述为「**406 间歇出现（出口/节点相关），406 时先换 `-x 7890` 或换节点，不要怀疑 PAT**」；PAT 长度仍 55 B、按指派仍走代理取数。

### 1.7 必查 ⑦ — GitHub `linux-msm/hexagonrpc` PR `#31`

| 项 | 读数 | 增量 |
|---|---|---|
| PR 主体 | `open` `upd=2026-11-29T00:26:47Z` `sha=a23886a1` `mergeable=true` `mergeable_state=unstable` `review_comments=2` `comments=0` `commits=7` `changed_files=13` | **= l** |
| reviews（逐条） | `COMMENTED flamingradian 2026-11-28T16:55:55Z` → `COMMENTED xiaquwan1001 2026-11-29T00:26:47Z` | = l |
| inline review comments（2 条） | `flamingradian 2026-11-28T16:55:55Z hexagonrpcd/hexagonfs.c:452`、`xiaquwan1001 2026-11-29T00:26:47Z hexagonrpcd/hexagonfs.c:452`；issue comments = **空**（`[]`） | = l |
| check / runs | check-runs 仅 **`DCO completed/success`**；workflow runs 最新 5 条全 `Build+test completed/action_required`（`46206410234 2026-11-29T00:26:45Z`、`45932485832 11-27T03:09:14Z`、`45931859495 11-27T03:02:53Z`、`45930247762 11-27T02:45:58Z`、`45928503504 11-27T02:28:11Z`） | **= l（首贡献者待维护者点批准，末活动 29.37 h）** |

> **通道备注**：`gh api` 首次批量取时 4/6 条报 `net/http: TLS handshake timeout`（GitHub 侧抖动），逐条重试后全部成功；**计数结论不受影响**（主体现取即已 200）。记此以免后续把「重试成功」误读成「数据变化」。

### 1.8 必查 ⑧ — 双邮箱（USTC + Outlook）

| 通道 | 读数（原始） | 窗口内新信 |
|---|---|---|
| USTC 登录 | `read-mail-ustc.py` `get_pw()` 成功（keyring 未锁）；`IMAP4_SSL mail.ustc.edu.cn:993` `login OK` | — |
| USTC `INBOX` | **`ALL=10521`**；`SEARCH SINCE 30-Nov-2026` ⇒ **`['10519','10520','10521']`**（与 l 完全相同），`BODY.PEEK` 头：`10519 Mon, 30 Nov 2026 00:36:02 -0000 Patchwork <patchwork@linuxtv.org> [linux-media] Patch notification: 2 patches updated` · `10520 Mon, 30 Nov 2026 01:35:30 +0000 sashiko-bot@kernel.org Re: [PATCH v17 0/3] …` · `10521 Mon, 30 Nov 2026 09:39:14 +0800 Jie Gan <jie.gan@oss.qualcomm.com> Re: [PATCH 0/2] … TNOC AMBA`；`10522/10523` 不存在（fetch 返回 None） | **0**（末封 `10521` = `01:39:14Z` < 窗口起点；`ALL` 天花板仍 = `10521` ⇒ 无漏检） |
| USTC `"Junk E-mail"` | **`ALL=240`**；`SINCE 30-Nov` ⇒ **`[]`** | 0 |
| USTC `"Sent Items"` | **`ALL=413`**；`SINCE 30-Nov` ⇒ **`['410','411','412','413']`**（= 09:26 CST 那 4 封 v17，k 轮已逐封复核 subject） | **0 发信** |
| Outlook `--check` | **6/6 PASS**（himalaya `/usr/bin/himalaya` / XOAUTH2 `len=1420` / inbox·junk·sent 三箱 SELECT） | 通道正常 |
| **Outlook inbox**（`--days 1`，首行最新） | 最新 5：**`4915 * 2026-11-30 11:41 Yves Auxier (@orowith2os) Re: wayland-protocols | …(#343)`**（= `03:41Z`）· `4912 11:13 Debian GitLab Failed pipeline 48bccc69` · `4909 11:13` 同 · `4905 09:58 GNOME Discourse [Summary]` · `4891 11-29 19:50 GitLab PAT created` | **0**（`4915` 之后无任何新条目，首行序号未变 ⇒ 无新信） |
| Outlook junk | 首条仍 `161 2026-11-30 05:45 GoRaven …`（= `11-29T21:45Z`，窗口前） | 0 |
| Outlook sent | **空**（`--mailbox all` 的 sent 段落 0 行） | 0 发信 |
| ★必查①的结论来源 | Outlook 无 `#343` 新通知 **+** issue API `notes=1` / `updated_at` 未变 | 一致 |

### 1.9 必查 ⑨ — patchwork kernel.org 是否仍 Anubis（+ linuxtv 对照）

| 项 | 读数 | 增量 |
|---|---|---|
| patchwork **kernel.org** | `api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20` ⇒ HTTP **200 / 7045 B**（**非 JSON**），`grep -c -i anubis` = **7**，正文 `<title>Making sure you&#39;re not a bot!</title>` | **仍 Anubis（记「通道不可用」≠ 0 读数）**；B 7042→7045 = 非确定性挑战页长度，非状态变化；两次取均 7 处 |
| patchwork **linuxtv**（对照） | `patches/175036/` **200 / 15696 B**、`patches/175036/checks/` **200 / 5844 B**、`patches/?submitter=…&per_page=12` **200 / 23852 B** ⇒ **全部正常、0 处 anubis** | **覆盖不对称继续存在；`/checks/` 连续第 2 轮可读** |

---

## §2 需父代理决策 / 需处理项（只列真需要的）

| # | 事项 | 类型 | 建议 / 待选 |
|---|---|---|---|
| **A** | **fd.o `#343` 回帖草稿仍挂起（承 h/i/j/k/l/m 轮，第 6 轮挂起）**：草稿 `out/mail-20261130/fdo-343-reply.md` 在位（3529 B，`04:01Z` mtime 未动），**本轮第 7 次确认无第二条人类回复**，首条回复已过 2.12 h ⇒ 「等第二条意见再回」的收益继续为 0 | **需决策（写操作，本 lane 不做）** | 三选一：(a) **投出既有草稿**（推荐；回在同 issue 面对得上号，投递需**用户当批放行**）；(b) 先按 reviewer 两条方向（threshold-based / 不绑 `xdg-shell`）出 RFC 草案再回；(c) 继续等。**约束**：`#343` **正文本轮仍读不到**（`discussions.json` 连续 5 轮 Anubis、`/notes` 恒 401、fd.o 无 PAT）⇒ 草稿若引用对方原话，只能引用 h 轮那两次独立读数 |
| **B** | **本文件落盘后索引门禁会变红**：进 lane 前实测 `reports-index.py --check` = **`reports/README.md 是最新的（909 篇）`**、`reports-orphan-check.py --check` = **`CHECK OK: all 刻度 0 孤儿（909 篇…）`**（**当前绿**；基线由 l 轮的 906 涨到 909 —— 本轮之间另有 3 篇报告入库）；本文件为第 **910** 篇 | 需父代理跑一条命令 | 修法：`python3 scripts/reports-index.py`（**不要**用 `--help` 探测）；建议同时在 `TASKS/dim/D10.md` 追加单行指针：<br>`- comm-track-20261130-m.md — D10 通信跟踪 m 轮（只读，≈25.5 min）：九项零增量；fd.o #343 第 7 轮确认无第二条回复（notes=1、updated_at 03:41:42.707Z 逐字未变，首条回应距今 2.12 h）；iris v4l2 msgs=7/末封 v3 cover 11-28T02:36:28Z（静默 51.2 h），175036 under-review/check=success 且 /checks/ 连续第 2 轮可读（12/12 success）；dwc3 v17 仍 5 封/四类 trailer 全 0（Greg 11-29T16:52:26Z、Thinh 11-25T02:49:23Z）；salsa #61 无新 pipeline/heads 53；GNOME 七件静默（直连本轮 200，406 属间歇）；hexagonrpc #31 仍 action_required；patchwork kernel.org 仍 Anubis。` |
| **C** | **D10 两条通道口径需再改一次**（本 lane 不改共享文档）：① GNOME **不是「直连恒 406」** —— 本轮直连 200 / 4464 B（l 轮同探针 406），应记「**406 间歇**（出口/节点相关）⇒ 406 时先 `-x http://127.0.0.1:7890` 或换节点，别怀疑 PAT」；② l 轮 §2-C② 的「`0xB0D` 与 id 68966 不符」**是误判** —— API 实证 `delegate = {id: 68966, username: "0xB0D", …}`，两者是不同字段，不是 hex 换算关系 | 需父代理回填 `TASKS/dim/D10.md` | 建议改成：「GNOME 406 为间歇性出口问题（27 例中直连也出现过 200）；patchwork delegate 统一写 `id 68966 / username 0xB0D (Bryan O'Donoghue)`」 |

**观察项（无动作，合并记账）**：dwc3 v17 静默 263 min / 0 人类评审 / 四类 trailer 全 0；iris v3 静默 51.20 h；salsa `#61` 2.62 h 0 回；droidloom `#79` 4.61 h 0 回；hexagonrpc `#31` 仍 `action_required`（首贡献者待批，已 ≈29.4 h 无任何活动）；phosh `!2013` 的 `1155582 manual` 自 `00:45:02Z` 起未动（manual 是仓库常态）。

---

## §3 残余风险

1. **窗口仅 ≈25.5 min**（`05:23:14Z` → `05:48:43Z`）。所有「0」均为分钟级结论，**不可外推全天**；dwc3（美西时段）与 iris（Bryan 在 +01 时区）在窗口内本就大概率静默。
2. **fd.o `#343` 的「无第二条回复」是负向结论**，依赖 `user_notes_count=1` + `updated_at` 停在 `03:41:42.707Z` + Outlook 无新通知。`updated_at` 未动可排除「改描述/加标记不发 note」，但**正文读不到**（Anubis 连续 5 轮 + `/notes` 401）⇒ 若对方在正文里编辑了技术条件而无 note，本轮不可见。
3. **iris 线程判据的边界**：lore 把 v1/v2/v3 并成同一线程（三个 MID 的 `t.mbox.gz` 字节/封数完全相同），且 v2/v3 均为单补丁、线程里只出现 cover。故「末封 = v3 cover」等价于「v3 之后无人回」，但严格说只覆盖 lore 的归并结果；缓解证据 = `linux-media` 倒序检索首条仍是 v3（`02:36:43Z`）。
4. **GNOME 406 口径已翻新**：本轮直连也 200 ⇒ 后续任何人只看单条 406 就断言「PAT 失效/账号被限」会得出错误结论；反之只看本轮 200 就断言「406 已修复」同样过强（l 轮 3 次复现过 406）。**判据应以「换代理/换节点后是否 200」为准**。
5. **patchwork 覆盖不对称**：kernel.org 仍 Anubis ⇒ dwc3 v17、TNOC、elden、battmgr、pstore、fastrpc 的 `state/delegate/checks` 本轮**全盲**，只能靠 lore 邮件面判断；若其中某系列被标 `changes-requested`/`superseded`，本报告看不到。
6. **salsa 写面未碰**：`jobs/<id>/trace` 仍 401（无 token）。CI 红定因结论引自 `reports/mobian-fork-ci-diagnosis-20261130.md` / `PITFALLS #794`，本 lane **未独立复核**该结论，只核了「没有新 pipeline」这一事实。
7. **GitHub 取数出现 TLS 抖动**：本轮 `pulls/31/{reviews,comments}`、`issues/31/comments`、`check-runs`、`actions/runs` 首轮报 `net/http: TLS handshake timeout`，逐条重试后成功。若后续轮次在**同一分钟**内连续复合失败，应记「通道抖动」而非「0 变化」。
8. **索引门禁**：本文件落盘后 `reports/README.md` 会变「过期」（进 lane 前实测 **909 篇 / 0 孤儿 / 绿**，本文件为第 910 篇）⇒ **预期内**，非仓库损坏。
9. **未覆盖项**（九项之外，本轮按指派不查）：wayland-devel 归档中 `navigation-intent` 旧 MID 是否已进档、battmgr/elden/fastrpc/TNOC 等其它 lore 线程的封数、Mobian `!46`、salsa `#61` 正文全文、GNOME Discourse Summary（`4905`）内容。若父代理需要，需另派一轮。

---

## §4 原始命令（可复现，节选）

```bash
# 时钟
date -u +%FT%TZ                                              # 2026-11-30T05:43:55Z（末次读数 05:48:43Z）
curl -sI --noproxy '*' --max-time 20 https://lore.kernel.org/all/ | grep -i '^date:'   # date: Mon, 30 Nov 2026 05:43:56 GMT

# ① fd.o #343（API + discussions + Outlook 三信号）
curl -sS --noproxy '*' 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
#   ⇒ 200 / 4883 B / state=opened / updated=2026-11-30T03:41:42.707Z / user_notes_count=1
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/m_fdo343d.json -w '%{http_code} %{size_download}\n' \
  'https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343/discussions.json'
grep -c -i anubis /tmp/m_fdo343d.json                          # 200 / 7458 / 7  ⇒ 仍 Anubis（第 5 轮）

# ②③ lore 四线程（脚本 i 轮已建，本轮未新建）
python3 /tmp/d10i_lore.py     # dwc3-v17: gz 28060 / 83658 B / msgs=5 / [5] 01:35:30Z sashiko-bot
                              # iris-v1|v2|v3: gz 16939 / 57949 B / msgs=7 / [7] 11-28T10:36:28+0800
                              # trailers: reviewed-by=0 tested-by=0 acked-by=0 reported-by=0 signed-off-by=3(dwc3)/6(iris)
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-media/?q=iris+colorspace&x=A'   # 首条 v3 2026-11-28T02:36:43Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3Agregkh&x=A'          # 首条 2026-11-29T16:52:26Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=f%3AThinh.Nguyen&x=A'    # 首条 2026-11-25T02:49:23Z
python3 ~/.local/bin/lore-query.py 'https://lore.kernel.org/linux-usb/?q=dwc3+two+connectors&x=A' # 首条 sashiko 2026-11-30T01:35:31Z
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/'                    # 200 / 15696 / under-review / check=success
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/175036/checks/'             # 200 / 5844 / anubis 0 / 12 条全 success
curl -sS --noproxy '*' 'https://patchwork.linuxtv.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=12'   # 200 / 23852
#   delegate 原始对象 = {"id":68966,"username":"0xB0D","first_name":"Bryan","last_name":"O'Donoghue",...}

# ④ droidloom
gh api repos/denialwm/droidloom/issues/79 --jq '"\(.state) upd=\(.updated_at) c=\(.comments)"'
gh api repos/denialwm/droidloom/issues/79/comments --jq '.[]|"\(.id) \(.user.login) \(.created_at)"'
for i in 69 74 75; do gh api repos/denialwm/droidloom/issues/$i --jq '"#\(.number) \(.state) upd=\(.updated_at) c=\(.comments)"'; done
gh api 'repos/denialwm/droidloom/issues?state=all&sort=created&direction=desc&per_page=8' --jq '.[]|"#\(.number) \(.state) \(.created_at) \(.title[0:60])"'
gh api 'search/issues?q=repo:denialwm/droidloom+type:pr' --jq .total_count                     # 0
gh api repos/denialwm/droidloom --jq '"pushed=\(.pushed_at) open_issues=\(.open_issues_count) stars=\(.stargazers_count)"'
gh api repos/denialwm/droidloom/releases --jq '.[]|"release \(.tag_name) \(.published_at)"'     # packages 2026-09-11T13:09:20Z
gh api 'repos/denialwm/droidloom/commits?since=2026-11-30T05:23:14Z' --jq 'length'              # 0

# ⑤ salsa #61 + fork
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues/61'   # 200/4298 notes=1
curl -sS --noproxy '*' 'https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux/-/issues/61/discussions.json'      # 200/8737 list len 1 / note 839158 03:11:32.187Z xuqianhui
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=6'                              # 200/323 仅 1226187 failed
curl -sS --noproxy '*' 'https://salsa.debian.org/api/v4/projects/120653'                                                   # last_activity 03:09:26.564Z
GIT_TERMINAL_PROMPT=0 git ls-remote --heads https://salsa.debian.org/xuqianhui/qcom-linux.git > /tmp/m_heads.txt; wc -l < /tmp/m_heads.txt   # 53
grep 8750 /tmp/m_heads.txt                                   # 48bccc69… refs/heads/mobian-sm8750-7.2

# ⑥ GNOME 七件（PAT from secret-tool；按要求带 -x 代理；本轮直连也 200）
TOK=$(secret-tool lookup protocol https user xuqianhui1001 host gitlab.gnome.org)              # len 55
curl -sS --noproxy '*' --max-time 20 -o /dev/null -w 'direct %{http_code} %{size_download}\n' -H "PRIVATE-TOKEN: $TOK" \
  'https://gitlab.gnome.org/api/v4/projects/19269/issues/127'                                 # 本轮 direct 200/4464（l 轮 = 406）
curl -sS -x http://127.0.0.1:7890 --max-time 30 -o /dev/null -w 'proxy %{http_code} %{size_download}\n' -H "PRIVATE-TOKEN: $TOK" \
  'https://gitlab.gnome.org/api/v4/projects/19269/issues/127'                                 # 200/4464
for p in projects/16747/merge_requests/2013 projects/22559/merge_requests/131 projects/16763/merge_requests/829 \
         projects/16763/issues/125 projects/16747/merge_requests/2005 projects/19269/merge_requests/344 projects/19269/issues/127; do
  curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/$p"                          # 7/7 = 200
  curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" "https://gitlab.gnome.org/api/v4/$p/notes?per_page=100&sort=asc"
done
curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" 'https://gitlab.gnome.org/api/v4/projects/16747/merge_requests/2013/pipelines?per_page=10'
for k in issues merge_requests; do curl -sS -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOK" \
  "https://gitlab.gnome.org/api/v4/groups/World%2FPhosh/$k?state=all&updated_after=2026-11-30T05:23:14Z&per_page=20"; done   # 0 / 0
curl -sS --max-time 8 'http://127.0.0.1:9090/proxies/%E8%8A%82%E7%82%B9%E9%80%89%E6%8B%A9' | python3 -c "import json,sys;print(json.load(sys.stdin)['now'])"   # 香港WAP-优化2

# ⑦ hexagonrpc #31（首轮 4 条 TLS timeout ⇒ 逐条重试）
gh api repos/linux-msm/hexagonrpc/pulls/31 --jq '"\(.state) upd=\(.updated_at) sha=\(.head.sha[0:8]) mergeable=\(.mergeable) ms=\(.mergeable_state) rc=\(.review_comments) comments=\(.comments) commits=\(.commits) changed=\(.changed_files)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/reviews --jq '.[]|"\(.state) \(.user.login) \(.submitted_at)"'
gh api repos/linux-msm/hexagonrpc/pulls/31/comments --jq '.[]|"\(.user.login) \(.created_at) \(.path):\(.line)"'
gh api repos/linux-msm/hexagonrpc/issues/31/comments --jq '.[]|"\(.user.login) \(.created_at)"'   # 空
gh api "repos/linux-msm/hexagonrpc/commits/a23886a1e4b5b62de30b20cf78740af99e360c67/check-runs" --jq '.check_runs[]|"\(.name) \(.status)/\(.conclusion)"'
gh api 'repos/linux-msm/hexagonrpc/actions/runs?per_page=5' --jq '.workflow_runs[]|"\(.id) \(.status)/\(.conclusion) \(.created_at)"'

# ⑧ 邮箱
sh scripts/read-mail-outlook.sh --check                            # 6/6 PASS
sh scripts/read-mail-outlook.sh --days 1 --mailbox all             # inbox 首行 4915 (11:41) / junk 161 / sent 空
python3 - <<'EOF'   # USTC：三箱 ALL 计数 + SEARCH SINCE 30-Nov-2026 + BODY.PEEK 头（不改已读态）
import importlib.util, sys
spec = importlib.util.spec_from_file_location("rm","/home/xuqianhui/.local/bin/read-mail-ustc.py")
rm = importlib.util.module_from_spec(spec); sys.argv=["x"]; spec.loader.exec_module(rm)
M = rm.imaplib.IMAP4_SSL("mail.ustc.edu.cn", 993); M.login("xiaqinghuan@mail.ustc.edu.cn", rm.get_pw())
for box in ['INBOX','"Junk E-mail"','"Sent Items"']:
    M.select(box, readonly=True)
    t,d = M.search(None,'ALL'); t,d2 = M.search(None,'(SINCE "30-Nov-2026")')
    print(box, len(d[0].split()), [i.decode() for i in d2[0].split()])
M.select("INBOX", readonly=True)
for i in ["10519","10520","10521","10522","10523"]:
    r = M.fetch(i,'(BODY.PEEK[HEADER.FIELDS (DATE FROM SUBJECT)])')
    print(i, r[1][0][1].decode('utf-8','replace').replace('\r\n',' ')[:170] if r[1] else "(none)")
M.logout()
EOF
# ⇒ INBOX 10521 ['10519','10520','10521'] / "Junk E-mail" 240 [] / "Sent Items" 413 ['410','411','412','413'] / 10522·10523 不存在

# ⑨ patchwork kernel.org Anubis（两次取）
curl -sS --noproxy '*' -A 'Mozilla/5.0' -o /tmp/m_pwk.out -w '%{http_code} %{size_download}\n' \
  'https://patchwork.kernel.org/api/1.2/patches/?submitter=xiaqinghuan@mail.ustc.edu.cn&order=-date&per_page=20'
grep -c -i anubis /tmp/m_pwk.out                                # 200 / 7045 / 7（第二次仍 7045）

# 门禁（只读；禁用 --help）
python3 scripts/reports-index.py --check                        # 进 lane 前：reports/README.md 是最新的（909 篇）
python3 scripts/reports-orphan-check.py --check                 # 进 lane 前：CHECK OK: all 刻度 0 孤儿（909 篇）
```

---

**产物**：`/home/xuqianhui/y700-elden/reports/comm-track-20261130-m.md`（本文件，唯一写入面）
