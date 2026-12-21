# 邮件列表订阅状态机判（#815 机制化）：列表台账 + `mail-sub-check.py` + 预检 G6（2026-12-01）

> 范围：只读摸底 + 三件写入面（`versions/mail-subscriptions.tsv`、`scripts/mail-sub-check.py`、`scripts/send-preflight.sh` 的 G6 段）+ 本报告。
> **未发任何订阅信、未登录任何站点、未写任何凭据**；`--verify` 只做匿名 GET。
> 事故背景 = `PITFALLS #815`（alsa-devel 从未订阅 ⇒ aw88461 v1/v2/v3 共 9 封被 `nonmember hold` 静默扣审，SMTP 仍 250）。

## 0. 结论（数字先行，每个都能指回一条命令/文件）

| 数字 | 含义 | 出处 |
|---|---|---|
| **19** | 台账里的列表数（已投 / 待投的全部 SEND.sh ∪ SENT.md 收件人） | `wc -l versions/mail-subscriptions.tsv`（去注释/空行后 19 行；`--all` 首行汇总） |
| **17** | `confirmed` | `python3 scripts/mail-sub-check.py --all` → `confirmed=17` |
| **2** | `unknown`：`freedreno@lists.freedesktop.org`、`coresight@lists.linaro.org` | 同上 → `unknown=2` |
| 0 | `unconfirmed` / `not-needed` / 黑名单命中 | 同上 |
| **4** | 行证据由本轮 `--verify` 现查补上（linux-leds / linux-pci / stable / phone-devel），此前因 SENT.md 未记 per-inbox 命中而滞留在 unknown | §2 表 #11–#14 |
| **10 条**阴性对照全绿 | `--selftest`（`selftest: PASS`，`rc=0`） | §6 原始输出 |
| **1 处**新增门（G6），既有 G1–G5 未动、未重排 | `git diff scripts/send-preflight.sh` | §5 |

一句话：**「以为订阅了其实没订」这件事现在会在预检里变红（G6）**；剩下 2 个真正没确认的列表（freedreno、coresight）被显式标 unknown 并给出动作，不再靠记忆。

## 1. 摸底方法与取数命令（可复跑）

```bash
# 收件人面：22 个系列 SEND.sh + 31 个系列 SENT.md + 6 个 out/mail-*/SENT.md
ls patches/upstream/*/SEND.sh out/mail-*/SEND.sh | wc -l        # 24
for f in patches/upstream/*/SEND.sh out/mail-*/SEND.sh; do
  grep -oE "[A-Za-z0-9._%+-]+@(vger\.kernel\.org|lists\.linux\.dev|lists\.infradead\.org|alsa-project\.org|lists\.linaro\.org|lists\.freedesktop\.org)" "$f"
done | sort -u                                                   # 去重后 16 个列表域地址
# 16（SEND.sh 面）+ SENT.md 逐封收件人补入的 linux-remoteproc / stable / wayland-devel = 台账 19 行
# 归档面证据：SENT.md 里的 lore 命中 URL / HyperKitty 线程 URL / Welcome 回执 UID
grep -rn "lore.kernel.org\|hyperkitty\|Welcome to the" patches/upstream/*/SENT.md out/mail-*/SENT.md
```

判据口径（硬线，写进脚本 docstring 与表头）：

- `confirmed` **只能**来自 ①列表自己发的 `Welcome to the "<list>" mailing list` 回执（箱/UID/时间可复现）、②投递后**本人**在归档里命中（lore 本人地址 / HyperKitty 本人署名）。`Confirmation email sent` / `Confirmed` 只证明命令被处理，**不算**（#815 判据②）。
- 网络不可达 ⇒ `unknown`，`--verify` 回 **rc=5**；404（该站无此列表/归档迁走）⇒ `unknown` 但 **rc=1**（路径错不是「未订阅」的证据）。
- 黑名单（`versions/mail-rcpt-blacklist.tsv`）命中 ⇒ 无论表里写什么状态一律按 REJECTED（判据先于订阅状态）。
- 没证据就写 `unknown`，**不许猜**。

## 2. 列表清单与分类表（19 行）

`kind` 三分类 = ①`lore`（vger / lists.linux.dev / lists.infradead.org；判据 = 投递后 lore 出现自己的 MID）②`hyperkitty`（Mailman3/HyperKitty：alsa-project.org / lists.linaro.org / lists.freedesktop.org）③`other`（GitHub/GitLab MR，无订阅概念）。

| # | 列表 | kind | status | 证据类型 | 证据（可复现） |
|---|---|---|---|---|---|
| 1 | linux-kernel@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/lkml/20261127113158.932414-1-…/t.mbox.gz` 200（sm8750-tnoc SENT:30） |
| 2 | devicetree@vger.kernel.org | lore | confirmed | 归档命中 | dwc3-v9 SENT:4（linux-devicetree 全部命中）+ aw86927-v4 SENT:6 |
| 3 | linux-arm-msm@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/linux-arm-msm/20261127113158.932414-1-…/t.mbox.gz` 200 / 6453 B |
| 4 | linux-usb@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/linux-usb/20261125081219.3661014-1-…/`（dwc3-v15 SENT:18） |
| 5 | linux-sound@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/linux-sound/?q=aw88461` = 4 条（out/mail-20261201 SENT:61） |
| 6 | linux-input@vger.kernel.org | lore | confirmed | 归档命中 | haptics-v2 SENT:4 + aw86927-v4 SENT:6 |
| 7 | linux-pm@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/linux-pm/20261129091917.1324744-1-…/`（battmgr SENT:49） |
| 8 | linux-media@vger.kernel.org | lore | confirmed | 归档命中 | `lore.kernel.org/linux-media/20261127152024.2149804-1-…/`（v4l2-compliance SENT:14） |
| 9 | linux-remoteproc@vger.kernel.org | lore | confirmed | 归档命中 | m1-pas SENT:10（/linux-remoteproc/ 1/1） |
| 10 | linux-arm-kernel@lists.infradead.org | lore | confirmed | 归档命中 | coresight-moduletable SENT:30（`/linux-arm-kernel/<cover>/t.mbox.gz` 200 / 6932 B） |
| 11 | linux-leds@vger.kernel.org | lore | confirmed（**本轮补**） | 归档命中 | `--verify` 2026-12-01：`lore.kernel.org/linux-leds/?q=f:<own>` 本人 1 条 |
| 12 | linux-pci@vger.kernel.org | lore | confirmed（**本轮补**） | 归档命中 | `--verify`：`/linux-pci/?q=f:<own>` 本人 1 条（配合 out/mail-20261202 SENT:39 的 `/all/<MID>/raw` 200） |
| 13 | stable@vger.kernel.org | lore | confirmed（**本轮补**） | 归档命中 | `--verify`：`/stable/?q=f:<own>` 本人 5 条 |
| 14 | phone-devel@vger.kernel.org | lore | confirmed（**本轮补**） | 归档命中 | `--verify`：`/phone-devel/?q=f:<own>` 本人 2 条 |
| 15 | alsa-devel@alsa-project.org | hyperkitty | confirmed | **Welcome 回执** | INBOX[10595] `2026-12-01T13:42:47Z` `Welcome to the "Alsa-devel" mailing list` |
| 16 | dri-devel@lists.freedesktop.org | hyperkitty | confirmed | 归档命中 | m6-dsi-phy SENT:11（`/dri-devel/` 同一 MID）；`--verify` 镜像命中 62 条 |
| 17 | freedreno@lists.freedesktop.org | hyperkitty | **unknown** | 无判据 | `--verify`：HK search 404、`/hyperkitty/list/freedreno@…` 302→`lore.freedesktop.org/freedreno` 404 |
| 18 | coresight@lists.linaro.org | hyperkitty | **unknown** | 反面证据（3 条邮件路全败） | `archive/20261219-reports-old/coresight-list-subscribe-20261127.md §0`；`--verify`：linaro `/archives/search` 0 条 |
| 19 | wayland-devel@lists.freedesktop.org | hyperkitty | confirmed | **Welcome 回执** | INBOX[10510]（out/mail-20261129 SENT:16）+ hyperkitty 线程页 |

分类口径的三个实测坑（写进脚本常量，别改回去）：

1. **lore 的 inbox 路径不能按列表名猜**：`devicetree`→`/linux-devicetree/`、`linux-kernel`→`/lkml/`（技能 `upstream-mail-ustc` 坑1）。
2. **linaro 的 HyperKitty 挂在 `/archives/`**，`/mailman3/hyperkitty` 实测 404。
3. **lists.freedesktop.org 的归档已部分迁到 `lore.freedesktop.org` / `lore.kernel.org`**：HK 搜索页 404 或 0 结果时脚本回退查镜像（`MIRROR_INBOX`：dri-devel / wayland-devel）。

`other`（GitHub/GitLab MR）本轮**没有**入表行：本项目的 MR 通道（如 gmobile MR note，`out/mail-20261201/SENT.md:22-23`）走 web 面、不在邮件订阅语义内；脚本对 `kind=other` 直接判 `not-needed`，将来有需要再加行。

## 3. 两个 `unknown` 的下一步（谁做 / 要什么回执）

| 列表 | 现状（结论只有一个） | 下一步动作（谁做） | 需要什么回执才算 confirmed |
|---|---|---|---|
| `freedreno@lists.freedesktop.org` | 归档路径迁走后**查不到**（HK 404、lore.freedesktop 无该 inbox）；既没 Welcome 也没 per-list 命中 | **用户**（要登录态）：打开 <https://lists.freedesktop.org/mailman3/lists/freedreno.lists.freedesktop.org/> 登录 `xiaqinghuan@mail.ustc.edu.cn` → `Manage subscription` 看是否已在册；不在就 Subscribe | ①`Welcome to the freedreno@lists.freedesktop.org mailing list`（给箱/UID/时间）或 ②Postorius `Manage subscription` 里看到本地址（截图/页面原文）或 ③投一版后 `--verify` 拿到 per-list 命中 |
| `coresight@lists.linaro.org` | **未订阅**（邮件路三条全败：`-join@` / 回 confirm / `-request@ confirm`）；v1/v2 六封均 `awaits moderator approval`；归档搜索 0 条 | **用户**（要登录态，`archive/20261219-reports-old/coresight-list-subscribe-20261127.md §1` 已有逐步清单）：登录 <https://lists.linaro.org/accounts/login/> → 列表页 Subscribe；**别再发 `-join@`/`-confirm@`**（会污染 token） | 同上三条任一；注意 USTC 邮箱会把列表信判 `[SPAM]`，三处箱都要看（INBOX / Junk / Sent） |

两者都**不影响**在飞线程：coresight 的评审意见一直从 lore/Cc 拿到（James Clark 的 `Reviewed-by`），freedreno 只是 Cc 面。要投这两个列表的系列（`coresight-moduletable-20261127`、`m6-dsi-phy-v3-20261126` 的 freedreno Cc）现在会被 G6 拦住 —— 这正是设计意图（#815：宁拦勿静默扣审）。

## 4. `scripts/mail-sub-check.py`（接口与判据）

```
--list <addr>          # 该列表的 kind/status/since/evidence/note + 确认路径与「该拿什么回执」
--all                  # 全表 + 每个非 confirmed 行的下一步；有非 confirmed ⇒ rc=1
--verify <addr>        # 只读探测：lore Atom 检索 `f:<本人>` / HyperKitty 匿名搜索 / 镜像回退
--preflight <系列目录>  # 读该目录 SEND.sh 的**列表**收件人，任一非 confirmed/not-needed ⇒ rc=1
--selftest             # 离线：stub 注入 fetch，≥10 条阴性对照
```

- 退出码：`0` 全绿 / `1` 有列表未确认（`--verify`：探测完成但无正面证据）/ `2` 用法或**表本身非法**（列数、status、kind、confirmed 缺证据、地址非法、重复行、读不到表、系列无 SEND.sh）/ `5` `--verify` 网络不可达。
- `--verify` **不写表**：它只打印「证据串（可粘进表里）」，写表仍是人/上游轮次的事（避免探测失败被自动写成 confirmed）。
- 列表识别：只认白名单域（vger / lists.linux.dev / lists.infradead.org / lists.freedesktop.org / lists.linaro.org / alsa-project.org / lists.osdl.org / lists.sourceforge.net），并排除 `-request/-join/-leave/-owner/-bounces/-subscribe/-unsubscribe/-help` 命令别名 ⇒ `alsa-devel-request@…` 不会被误当收件人。
- **表里没有的列表直接判红**（`未登记在 versions/mail-subscriptions.tsv`）—— 这就是 #815 原场景（alsa-devel 不在任何台账里）的封堵点。

## 5. 预检 G6（`scripts/send-preflight.sh`，最小一段，未动 G1–G5）

位置：既有 G1–G5（G4 之后）与 verdict 之间，共 16 行（含 3 行注释）。判据：

- `rc=0` → `[ok]   G6 列表订阅状态全 confirmed/not-needed`
- `rc=1` → `[FAIL] G6 有列表未确认订阅 ⇒ 拒发（先订阅 + 拿 Welcome 回执）`，并把未确认项原文印进 stdout 与 receipt，`FAIL=1`（⇒ 不印 `PREFLIGHT_OK`）
- `rc=2`（系列无 SEND.sh / 表非法）→ `[warn] ... 未判定，人工复核`，**不计入 verdict**（避免误伤「只发给个人维护者」的系列，也让既有 `--self-test` 的四例语义不变）

实测（`patches/upstream/coresight-moduletable-20261127`，G6 生效、其余门全绿 ⇒ 唯一红门 = G6）：

```
$ bash scripts/send-preflight.sh --series patches/upstream/coresight-moduletable-20261127 --no-rcpt 2>&1 | tail -20
...（G1/G2/G3/G5 全 [ok]）
===== G6 mail-sub-check（列表订阅状态，#815）=====
$ python3 scripts/mail-sub-check.py --preflight patches/upstream/coresight-moduletable-20261127
[FAIL] G6 有列表未确认订阅 ⇒ 拒发（先订阅 + 拿 Welcome 回执）；未确认项：
       [FAIL] coresight@lists.linaro.org                 hyperkitty  unknown    since 2026-12-01 | lore 无 /coresight/ 路径（SENT.md:32 得 404），不能据此判未投

===== verdict =====
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
script_sha256: c13cc0be2d31edb4440a542f47120ecc501bf399e99092d0244e38264e0494d3
PREFLIGHT_FAIL coresight-moduletable-20261127 /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/coresight-moduletable-20261127-20261201T144843Z.txt 20261201T144843Z c13cc0be2d31edb4440a542f47120ecc501bf399e99092d0244e38264e0494d3
receipt: /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/coresight-moduletable-20261127-20261201T144843Z.txt
```

阳性对照（列表全 confirmed 的系列，G6 绿；该系列的红来自既有门，与 G6 无关）：

```
$ bash scripts/send-preflight.sh --series patches/upstream/aw88461-20261201-v3 --no-rcpt 2>&1 | tail -20
===== G6 mail-sub-check（列表订阅状态，#815）=====
$ python3 scripts/mail-sub-check.py --preflight patches/upstream/aw88461-20261201-v3
[ok]   G6 列表订阅状态全 confirmed/not-needed
===== verdict =====
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）        # ← 红门是 G1/G3（既有，本轮未动；见当时 receipt）
```

回归：`bash scripts/send-preflight.sh --self-test` **4/4 通过**（G6 在场后语义不变）：
`1/4 FAIL 系列 rc=1 且无 PREFLIGHT_OK` / `2/4 伪造 VERDICT: FAIL receipt ⇒ 模板 exit 1` / `3/4 msg-style 判红 ⇒ G5 [FAIL]` / `4/4 --allow-verbose 降 [warn] 且理由原样出现`。

## 6. `--selftest` 原始输出（10 条阴性对照 + 4 条阳性对照）

```
$ python3 scripts/mail-sub-check.py --selftest
  [ok]   解析：注释/空行跳过，6 列就位
  [ok]   阳性对照：带证据的 confirmed 放行
  [ok]   阴性1 TSV 列数错（4 列，表要求 6 列）（报错: 第 1 行有 4 列，应为 6 列（list/kind/status/since/evidence/note））
  [ok]   阴性2 status 非法（maybe）（报错: 第 1 行 status='maybe' 非法（只允许 confirmed|unconfirmed|unknown|no）
  [ok]   阴性3 kind 非法（mailman）（报错: 第 1 行 kind='mailman' 非法（只允许 lore|hyperkitty|other））
  [ok]   阴性4 假 confirmed 缺 evidence（报错: 第 1 行 a@vger.kernel.org 标 confirmed 但证据串不可复现: '-'）
  [ok]   阴性5 list 不是合法地址（报错: 第 1 行 list 不是合法地址: 'not-an-address'）
  [ok]   阴性6 lore 命中但地址不是本人 ⇒ 不 confirmed（code=1）
  [ok]   阴性7 HyperKitty 空结果 ⇒ 不 confirmed（code=1）
  [ok]   阴性8 网络不可达 ⇒ unknown/rc=5（alsa-devel@alsa-project.org: 网络不可达（降级 unknown）: URLError: timed out）
  [ok]   阴性8 网络不可达 ⇒ unknown/rc=5（linux-leds@vger.kernel.org: 网络不可达: URLError: timed out ⇒ 降级 unknown）
  [ok]   阴性8b 探测路径 404 ⇒ 不 confirmed 且 rc=1（不是网络不可达 rc=5，code=1）
  [ok]   阳性对照：lore 本人归档命中 ⇒ confirmed
  [ok]   阳性对照：HyperKitty 命中且含本人署名 ⇒ confirmed
  [ok]   阳性对照：列表全 confirmed ⇒ preflight rc=0（-request 别名不计入）
  [ok]   阴性9a 命令别名（-request@）不当列表收件人
  [ok]   阴性9b unknown 状态 ⇒ preflight rc=1 并点名该列表
  [ok]   阴性9c 表里没有该列表（#815 原场景）⇒ preflight rc=1
  [ok]   阴性9d 黑名单地址同命中 ⇒ 即便表里 confirmed 也 rc=1
  [ok]   阴性9e 系列缺 SEND.sh ⇒ rc=2（调用方降级 warn，不判红）
  [ok]   真实表 versions/mail-subscriptions.tsv 可解析（19 行）
selftest: PASS
rc=0
```

`--all` 的汇总行（现查）：`== 19 个列表：confirmed=17 not-needed=0 unconfirmed=0 unknown=2（黑名单命中 0）==`，`rc=1`（因为有 2 个 unknown）。

## 7. 残留风险 / 本轮未做

1. **归档命中 ≠ 列表成员资格**：对 `lore` 型列表，本表按任务口径用「本人归档命中」判 confirmed；它能证明**这封没被扣审**，不能证明「我们订阅了该列表」（vger 对非订户常放行，技能坑8 实测）。真正的成员资格只有 Welcome 回执能给 —— 表里已用 `kind` + `evidence` 区分两类证据，回执类的（alsa-devel / wayland-devel）行内明写箱/UID/时间。
2. **`freedreno` / `coresight` 仍是 unknown**，需要登录态人工操作（§3）。在它们 confirmed 之前，任何 Cc 这两个列表的系列都会被 G6 拦 —— 这是有意的，不是故障。
3. **预检的「漏网」面**：`--preflight` 只看 SEND.sh 里的**列表地址**；若某系列把列表写在个人变量里、或白名单域之外的新列表（如 `lists.linux.dev` 之外的站点、`ath12k@lists.infradead.org` 之外的新家），需先补 `LIST_DOMAIN_RE` 或入表 —— 未登记地址会被判红（不会静默放过），但**域不在白名单**的列表地址会被当个人地址略过，这一条只能在 G6 输出里人工看。
4. `--verify` 对 `lore.kernel.org` 会偶发吃到 Anubis（403，如 2026-12-01 查 `/dri-devel/` 时）；脚本按「网络层错误 ⇒ rc=5 / unknown」处理，不重试、不猜。
5. 本轮未改 `TASKS/`、`INDEX.md`、`AGENTS.md`、`scripts/README.md`（父代理统一改）；台账入口指针待父代理挂到 `TASKS/UPSTREAM.md §7` 与 `PITFALLS #815`。

## 8. 交付路径

| 件 | 路径 |
|---|---|
| 台账 | `versions/mail-subscriptions.tsv`（19 行，表头写判据口径） |
| 脚本 | `scripts/mail-sub-check.py` |
| 预检 G6 | `scripts/send-preflight.sh`（§5 那一段 + 头部注释 G6 三行） |
| 报告 | `archive/20261219-reports-old/mail-sub-check-20261201.md`（本文件） |
| 证据 receipt（G6 红） | `reports/artifacts/send-preflight/coresight-moduletable-20261127-20261201T144843Z.txt` |
