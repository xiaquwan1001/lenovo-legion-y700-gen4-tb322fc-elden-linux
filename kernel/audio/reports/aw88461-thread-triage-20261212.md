# aw88461「Re: [PATCH 0/10]」线程收回分诊（检索时刻 2026-12-12T00:45–00:56Z）

> **权限面**：只读。零外发（无补丁投递、无评论、无 MR）、零 `patches/` 改动、
> 零 `versions/send-log.tsv` 改动、零内核树/设备改动（只跑 `git log`/`grep`/`sed`）。
> **唯一写入 = 本文件**。
> 时间锚：`date -u` = `2026-12-12T00:45:36Z`；我方回信发信时刻 `2026-12-12T00:37:30Z`
> （lore 记 `00:37:17Z`，见 `out/mail-r82/SENT.md`）。

## 0. 结论先行

| 问 | 答 | 判据 |
|---|---|---|
| 回信之后有新信吗 | **0 封**（窗口 `2026-12-12T00:37:30Z → 00:56Z`；lore / USTC-IMAP 三箱 / patchwork / lore-raw 四面交叉，共 9 条检索） | §1 表，第 1–9 行 |
| 技术项复验 | 8 组：**6 成立 / 1 部分成立（T4） / 1 未核（T5b 位名 provenance）**；另 1 条流程项（T8）成立 | §4 T1–T8 |
| 对 v2 的影响 | **无新增要求**；`PLAN.md` §3 八条原样有效；新增 3 条「写法/顺序/风险」补充（S1–S3），**与 §3 冲突项 0** | §5 |
| 需要回信吗 | **否**（8 分钟前刚发 77 行长信，之后再无人说话；此刻再发 = 噪声 + 违反节奏） | §6 |
| 草稿 | 附录 A = **standby 草稿（未发）**，只在 S1 被追问时用 | 附录 A |

## 1. 检索面（每条都可回查：命令 + 读数 + 判读）

| # | 命令 | 读数 | 判读 |
|---|---|---|---|
| 1 | `python3 scripts/mailctl.py lore-search 'aw88461'` | **47 条命中，最新一条 = `2026-12-12T00:37:17Z` 我方回信**（`179703583346.2569142.3381923611816641105@mail.ustc.edu.cn`） | 归档里没有比我们回信更新的 aw88461 邮件 |
| 2 | `python3 scripts/mailctl.py lore-search 'aw88461 d:20261212..'` | 1 条 = 只我方回信 | 12-12 起该关键词只有我们 |
| 3 | `python3 scripts/mailctl.py lore-search 's:ASoC d:20261212..'` | 2 条：我方回信 + `[PATCH] ASoC: wm8731…`（`00:24:05Z`，他线，早于我们回信） | 12-12 的 ASoC 面上无本线程新信 |
| 4 | `python3 scripts/mailctl.py lore-search 'f:marco_giunta d:20261211..'` | 1 条 = `2026-12-11T11:32:02Z`（`SN6PR19MB23032A…`） | Marco 在我们回信后没再说 |
| 5 | `python3 scripts/mailctl.py search aw88461 --days 3`（subject 面，覆盖 `INBOX` / `"Junk E-mail"` / `"Sent Items"`，见 `scripts/mailctl.py:56`） | 38 行全量按 `Date` 排序取 **max** = id **554**，`2026-12-12T08:37:13+0800`（= `00:37:13Z`）我方自留副本 | 信箱侧无更新。**Junk 必须算**：Marco 历史上有 4 封落 `[SPAM]`（id 12052/12054/12106/12108），本批 12969 未落 |
| 6 | `python3 scripts/mailctl.py search marco_giunta --field from --days 2`（同法跑 `broonie`、`sashiko-bot`；同样**全量排序取 max**，不是 `tail`） | 6 / 5 / 10 行；max 分别 `2026-12-11T12:31:49+01:00`（= `11:31:49Z`）/ `2026-12-11T15:04:00Z`（rt721，他线）/ `2026-12-11T04:18:53Z` | 三个关键发信人窗口内**均无本线程新信** |
| 7 | `curl -sS 'https://patchwork.kernel.org/api/1.2/patches/?project=121&q=aw88461&per_page=60'` + 逐枚 `comments` | 16 枚（v3 两枚 `accepted`；10 枚全 `new`）；评论最新 `2026-12-11T04:41:45Z`（`[03/10]`，2 条），其余各 1 条、`04:07–04:18Z` | 评审面**无新评论**；10 枚仍 `new` ⇒ 无「已 applied / 已 rebase」类新事实 |
| 8 | `python3 scripts/lore-fetch-raw.py all 179703583346.2569142.3381923611816641105@mail.ustc.edu.cn -o /tmp/lraw` | 8253 B；`Date: Sat, 12 Dec 2026 08:37:13 +0800`；`In-Reply-To: <SN6PR19MB23032A37439C9DC2310C9F00FC532@SN6PR19MB2303.namprd19.prod.outlook.com>` | 我方回信**在档且挂对父节点**（r82 报告的可回查锚成立） |
| 9 | `python3 scripts/mailctl.py unread --days 1`（809 行）`grep -inE 'awin\|88461\|asoc\|giunta\|sashiko'` | 本线程最后一条仍是 `11 Dec 04:16Z` sashiko `08/10`（+ 我方 Sent 副本） | 附加交叉面（含未读火管）也停在 12-11 |

**这条结论的 caveat（写清）**：lore 搜索走 Atom 单页（47 条），**条数上限未定**；因此结论不依赖单页完整性，
而依赖第 2/3/4 行的 `d:` 日期过滤、第 5/6 行的 IMAP 三箱检索、第 7 行的 patchwork 三面交叉。
通道没有一次失败（无 fallback、无 exit 3），所以**不需要**写「通道不可达」。

## 2. 线程账（lore 上该线程自 `2026-12-11T03:59Z` 起共 24 封，最新 = 我方回信）

| UTC | 发信人 | 件 | 备注 |
|---|---|---|---|
| 2026-12-11T03:59:00–03:59:24Z | 我方 | cover + `01/10`–`10/10` = **11 封** | `20261211035836.2233433-{1..11}`，族 `aw88461-followup` |
| 2026-12-11T04:07:44–04:18:54Z | `sashiko-bot@kernel.org` | **10 封**（对每枚各一封） | `sashiko-outbox-262548…262568` |
| 2026-12-11T04:41:52Z | 我方 | `Re: [PATCH 03/10]…`（self-NACK，10 行） | `179696410588.459718.3963701854686135588`；**r76 §4 记的 lore 回读 SKIP 现已可回填**（在档） |
| 2026-12-11T11:32:02Z | Marco Giunta | 长评审（流程 4 + 技术 3） | `SN6PR19MB23032A37439C9DC2310C9F00FC532@SN6PR19MB2303.namprd19.prod.outlook.com`；原文已重取到 `/tmp/marco1211/1.raw`（331 行） |
| **2026-12-12T00:37:17Z** | 我方 | `Re: [PATCH 0/10]…`（77 行回信） | `179703583346.2569142.3381923611816641105`；本线程**最新一条** |

⇒ 11 + 10 + 1 + 1 + 1 = **24**。除此之外无第 25 封（§1）。

## 3. 新信清单（窗口 `> 2026-12-12T00:37:30Z`）

| # | UTC | 发信人 | Message-ID | lore 链接 | 主旨 |
|---|---|---|---|---|---|
| — | — | — | — | — | **（无新信：0 封）** |

**「无新信」的明确结论**：自 `2026-12-12T00:37:30Z` 起至检索结束（`2026-12-12T00:56Z`），
Marco Giunta / Mark Brown / sashiko bot / 其他任何人**均未**就本线程再发信；patchwork 侧也无新评论。
检索命令与时刻见 §1 第 1–9 行（`date -u` 起点 `00:45:36Z`）。
窗口只有 ~19 分钟，本身决定了「0 封」是**预期**结果而不是异常——报告不为凑数编造内容。

## 4. 技术项逐条判定（树 = `/home/xuqianhui/elden-cache/src/sound-for-7.5` @ `f8943fa8851c`）

> 该 HEAD 的提交说明逐字是 `v3 as applied to broonie/sound for-7.5 (2f1e8c7f7cd3 + e316e097ee60)`
> ⇒ 树里 = **v3 已合入态**，我们那 10 枚**一枚都没进**（patchwork 亦全 `new`）。这决定了下面每条「基线」的含义。

### T1 Marco / sashiko：`devm_regulator_get_enable_optional()` 缺 supply ⇒ probe `-ENODEV` —— **成立**

- `drivers/regulator/devres.c:86-88`：`_devm_regulator_get()` 出错即 `return PTR_ERR(r)`（`-ENODEV` 原样上抛）；
  `:110-114` `devm_regulator_get_enable_optional()` = `OPTIONAL_GET`；`:126-130` `devm_regulator_get_enable()` = `NORMAL_GET`（缺 supply 给 dummy）。
- 基线**完全没有 DVDD 处理**：`grep -c regulator sound/soc/codecs/aw88461.c` = **0**；`grep -n dvdd` 空。
- 基线 binding 对 aw88461 **禁止**写 `dvdd-supply`：`Documentation/devicetree/bindings/sound/awinic,aw88395.yaml:95`
  （`else: properties: dvdd-supply: false`；只有 `aw88261` 在 `:91-92` 是 `required: - dvdd-supply`）。
- 我们的实现：`patches/upstream/aw88461-followup-20261210/0003-…patch:69-71` = `_optional` + `if (ret) return dev_err_probe(...)`。

⇒ 三者叠加：DT 不写 `dvdd` 的板（= 该补丁声称要支持的板）probe 必挂。与 r76 self-NACK、r82 §1 同结论。
**v2 动作不变**：改非 optional、不早退。

### T2 Marco：`reset-gpios` 应为可选 —— **成立（代码事实）**

- 基线 `sound/soc/codecs/aw88461.c:607`：`devm_gpiod_get(&client->dev, "reset", GPIOD_OUT_HIGH)`（非 optional）；
  binding `…awinic,aw88395.yaml:67-70`：aw88461 的 `then: required: - reset-gpios - firmware-name`。
- ⇒ 现在**只能是「有 RSTN 的板」**；Marco 的要求是真改动，不是风格偏好。

### T3 sashiko：不能删 `select FW_LOADER`（撤 0004） —— **成立**

- `sound/soc/codecs/Kconfig:671-677`：`config SND_SOC_AW88461` 现含 `select FW_LOADER`。
- `include/linux/firmware.h:98` `#if IS_REACHABLE(CONFIG_FW_LOADER)`；`#else` 分支 `:124-130`
  `static inline int request_firmware(...) { return -EINVAL; }`。
- ⇒ `FW_LOADER=m` 时 `request_firmware()` 变 stub `-EINVAL`，ACF 加载必失败。**撤 0004 正确。**

### T4 sashiko（5 封 Medium）：`aw88461_shutdown()` 不停功放 —— **部分成立，且适用面要改**

- 基线 `aw88461.c:631-637`：`aw88461_cancel_work()` → `guard(mutex)` → `aw88461_reset(amp)`；
  `:70-74` `aw88461_reset()` = `gpiod_set_value_cansleep(amp->reset, 1)`。
- ⇒ **有 RSTN 的板**：shutdown 把芯片按在复位里，输出已断（「unmuted」不成立）；
  **无 RSTN 的板**：按 T2，基线**根本不存在**这种板（binding 强制 `reset-gpios`），
  所以这个空白是 **0003 引入的**，修法只能**随 optional-RSTN 一起落地**（= `PLAN.md` §3 第 8 条）。

### T5 Marco：别动 I2SEN —— **成立（作为改动方向）**；「第二次播放静音」机制 **本机实测不复现**

- 基线驱动只在 `hw_params` 碰 I2SCTRL1：`aw88461.c:424-428`（`val = FIELD_PREP(GENMASK(7,6),width) | FIELD_PREP(GENMASK(5,4),frame) | AW88461_I2SEN`，mask 用 `GENMASK(9, 0)`）。
- `AW88461_I2SEN` 定义 `:36` = `BIT(3)`；全树只有两处引用：`grep -rn I2SEN sound/soc/codecs/` → `aw88461.c:36`、`aw88461.c:425`。
- 寄存器实测（`reports/aw88461-marco-review-r82-20261212.md` §3.2/§3.3）：I2SEN=0 时 PLL 照样锁、SYSST `0x0211`、
  bit5 全程 0；`SWITCHING(bit8)` 只在置 I2SEN=1 后升起（`0x0311`）。
- ⇒ 结论按我们回信的写法成立：**删掉 I2SEN 全部动作，留 I2SCTRL1 字段化**。

### T5b 位名 provenance（`SYSCTRL.I2SEN=bit6`、`SYSST bit5=NOCLKS`） —— **未核（树内无源）**

- 树里**没有 SYSCTRL 的逐位定义**：`sound/soc/codecs/aw88261.h:18` 只给地址 `(0x04)`；`aw88461.c:24-42` 里 SYSCTRL 位只有
  `PWDN BIT(0)`、`AMPPD BIT(1)`、`HMUTE BIT(8)`、`TXEN BIT(13)`、`ULS_HMUTE BIT(15)`，**没有 bit6**。
- SYSST 逐位只有 `aw88461.c:39-42`（`PLL_LOCK`/`BOOST_READY`/`SWITCHING`/`FAULTS`），**没有 NOCLKS**。
- 唯一出处 = **Marco 引数据手册**：重取的原文 `/tmp/marco1211/1.raw:242-243`
  （“The datasheet says that SYSCTRL.I2SEN enables the whole I2S interface module…”）；
  此结论在 `reports/aw88461-followup-review-r72-20261210.md:58` 已立过（“树内无源 … 唯一出处是评审方本人”），本报告复验一致。
- **风险落点**：我方 00:37Z 那封信第 36–39 行把两个位名当事实写（`out/mail-r82/reply-marco-20261212.txt:36-39`）。
  实测读数本身可复现、不受影响；**需要补的只是出处口径**（见 §5-S1 与附录 A）。

### T6 Marco / sashiko：真 bugfix 缺 `Fixes:` —— **成立**；**但两个 ID 在本树不可解析（需先核）**

- `cd patches/upstream/aw88461-followup-20261210 && grep -l '^Fixes:' *.patch` → **空输出**（10 枚一枚都没有）。
- `git rev-parse --is-shallow-repository` = **true**；`git log -1 --format=%s f8943fa8851c` =
  `v3 as applied to broonie/sound for-7.5 (2f1e8c7f7cd3 + e316e097ee60)`；
  而 `git log -1 e316e097ee60` / `2f1e8c7f7cd3` = **`fatal: 未知的版本或路径`**。
- ⇒ ID 只存在于**提交说明文本**里。v2 落 `Fixes:` 前必须在非 shallow 树上（broonie `for-7.5` 或 mainline）核一次，
  否则写错 SHA = 硬伤（比不加更糟）。

### T7 Marco：重复宏 / 「abusing a certain macro」 —— **成立**

- `0006-…patch:34-44` 新增 11 个宏；语义复用问题：
  `AW88461_RESET_DELAY_US` 既用于 reset 后（`:53`）、又用于 stop 路径（`:62`、`:149`）；
  `AW88461_TXEN_DELAY_US` 被用在「清 I2SEN 之后」（`:98`、`:122`）——正是 Marco 点的那句
  （`/tmp/marco1211/1.raw:313-315`：“avoid abusing a certain macro where it doesn't belong, as Sashiko pointed out in its reply to patch 6”）。
- `aw88461_stop()` 里 `AW88461_AMPPD | AW88461_PWDN` 同值同掩码写（`0006-…patch:100-101`，hunk 落在 `aw88461_stop`，见 `:78` 的 `@@ … static int aw88461_stop`）；
  Marco 建议「另加一个 AMPPD 宏」而不是复用（`1.raw:315`）。
- **v2 动作不变**：改 `enum`（照 `aw88261`）+ 去重复 + AMPPD 单独命名。

### T8 Marco：10 枚混装 —— **成立（流程）**；处置已在 r82 §4 第 7 条 + 回信第 61-63 行承诺（fixes 先行、cleanups 之后、0003 拆三枚）

## 5. 对 v2 的影响

**新增要求 = 0 条**（新信 0 封）⇒ `patches/upstream/aw88461-v2-20261220/PLAN.md` §3 八条**逐条原样有效**，
与 §3 **冲突项：无**。复验只产出 3 条**补充/风险登记**，全部是「怎么落地」，不是「改成什么」：

| 编号 | 内容 | 对应 §3 哪条 | 性质 |
|---|---|---|---|
| **S1** | v2 的 cover/commit message 里凡出现 `SYSCTRL.I2SEN`、`SYSST bit5 (NOCLKS)` 位名，必须标出处（数据手册，经 reviewer 引用）；实测值（`0xd343`/`0x0211`/`0x0311`）照旧可复现 | **补充** §3 第 7 条（cover 写「在哪台硬件上测了什么」） | 写法（防「每条论断附可复现证据」硬线被破） |
| **S2** | 「`aw88461_shutdown()` 无 RSTN 走 `aw88461_stop()`」那半**必须与「`reset-gpios` 可选」同系或其后**（T2+T4：基线 binding 强制 `reset-gpios`，没有 optional-RSTN 就不存在无 RSTN 的板） | **补充/顺序约束** §3 第 2 条 + 第 8 条 | 顺序（顺序颠倒会被问「这板怎么 probe 成功的」） |
| **S3** | `Fixes:` 的两个 SHA 先在非 shallow 树核过再写 | **风险登记** §3 第 4 条 | 实施风险（本树 `git log -1 e316e097ee60` = 未知版本） |

其它口径**不动**：
- 节奏/频门（§3 第 7 条）：今天不投；`≥2026-12-18` 承诺与 §2 表「v2 最早 2026-12-20 + 族名
  `aw88461-followup-v2-20261220`」都不变（本报告不碰日历、不碰 `.pi/pending/ledger.jsonl`）。
- `parts/0001-…patch`（DVDD 改非 optional + 无 RSTN shutdown）与 `deferred/0011`
  （`grep -l "devm_regulator_get_enable("` 命中，`patches/upstream/aw88461-followup-20261210/deferred/0011-…patch`）
  与 T1/T4 判定一致，可直接吸收；**本报告未改它们**。
- patchwork 10 枚仍 `new`：v2 作为**新版本重投**（不是 rebase 已 applied 件），`Fixes:`/cover 的措辞按「修 for-7.5 里已合入的 v3」写。

## 6. 需不需要回信

**不需要。** 三条理由（都可回查）：

1. **0 新信**（§1/§3）：`2026-12-11T11:32:02Z` 之后除我们自己的回信外无人发言；
2. 我们 `2026-12-12T00:37:30Z` 刚发 77 行逐条回信（`out/mail-r82/reply-marco-20261212.txt`），
   8 分钟后再发一封 = 自我重复；
3. 我们自己认过的错就是「节奏」（r82 §5：24h 内投 10 枚；回信第 65-67 行承诺 slow down）——
   此刻再发只会加重那条。

**触发条件（将来才用附录 A）**：Marco 或其他评审人要求 `SYSCTRL.I2SEN` / `SYSST.NOCLKS` 的证据链，
或指出我们回信第 36–39 行措辞过硬。除此之外**不要发**。

## 7. 指针与留给总管的台账动作（本 agent 不写共享文件）

- 线程件：`patches/upstream/aw88461-followup-20261210/`（0001–0010 + `SENT.md` + `deferred/0011,0012`）
- 已发回信：`out/mail-r82/reply-marco-20261212.txt`、台账 `out/mail-r82/SENT.md`
- 前序报告：`reports/aw88461-marco-review-r82-20261212.md`（§1/§3/§4/§5）、
  `reports/aw88461-followup-review-r72-20261210.md:58`（位名 provenance）
- v2 计划：`patches/upstream/aw88461-v2-20261220/PLAN.md` §3（本报告 §5 只补充、不冲突）
- **建议由总管改（本 agent 只读）**：
  ① `TASKS/UPSTREAM.md` M4-a′ 行加一句「12-12T00:37Z 回信后 0 新信，分诊 = `reports/aw88461-thread-triage-20261212.md`」；
  ② `out/mail-r76/SENT-aw88461-0003-selfnack.md` §4 的 lore 回读 SKIP 可回填：
     `https://lore.kernel.org/all/179696410588.459718.3963701854686135588@mail.ustc.edu.cn/`（`2026-12-11T04:41:52Z` 在档）。

## 8. 残余风险

| 风险 | 级别 | 说明 / 处置 |
|---|---|---|
| 回信第 36–39 行把 `SYSCTRL.I2SEN=bit6`、`SYSST bit5=NOCLKS` 当事实写 | 中 | 出处仅 reviewer 引数据手册（T5b）。若被追问，用附录 A 的口径补正；否则 v2 cover 里标出处即可 |
| 窗口太短（19 分钟） | 低 | 「0 新信」是时间决定的；若之后到达新信，本报告 §3 结论会过期 —— 重跑 §1 第 1–3 行即可 |
| `Fixes:` SHA 在本树不可解析 | 中 | S3；在非 shallow 树上核 |
| lore Atom 单页 47 条、上限未定 | 低 | 结论不依赖单页完整性（§1 caveat），已用 `d:`/IMAP/patchwork 三面交叉 |

---

## 附录 A：standby 草稿（**未发**；纯 ASCII；仅 S1 被追问时使用）

```
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
To: Marco Giunta <marco_giunta@outlook.it>
Cc: Mark Brown <broonie@kernel.org>,
    Liam Girdwood <lgirdwood@gmail.com>,
    Rob Herring <robh@kernel.org>,
    Krzysztof Kozlowski <krzk+dt@kernel.org>,
    Conor Dooley <conor+dt@kernel.org>,
    linux-sound@vger.kernel.org,
    devicetree@vger.kernel.org,
    linux-kernel@vger.kernel.org
Subject: Re: [PATCH 0/10] ASoC: aw88461: fixes and cleanups on top of the applied series
In-Reply-To: <SN6PR19MB23032A37439C9DC2310C9F00FC532@SN6PR19MB2303.namprd19.prod.outlook.com>

Hi Marco,

A correction to my previous message, on provenance rather than substance.

I wrote "SYSCTRL.I2SEN" and "SYSST bit 5 (NOCLKS)" as if the driver
documented those bit positions.  It does not.  The only per-bit
definitions in the tree are aw88461.c:36-42: I2SEN as BIT(3) of
I2SCTRL1, and PLL_LOCK, BOOST_READY, SWITCHING and FAULTS for SYSST.
There is no SYSCTRL bit map at all (aw88261.h:18 gives the address 0x04
only) and no NOCLKS definition.  Both names come from your description
of the datasheet, and that is how the v2 cover letter will attribute
them.

The measurements do not depend on the names:

- idle SYSCTRL reads 0xd343, and reads 0xd343 again after the test;
- with the module-enable bit held at 0 across a start, SYSST reads
  0x0211 before, during and after the PLL lock poll: bits 0 and 4
  (PLL_LOCK) and bit 9 (BOOST_READY) set, bit 5 clear, bit 8 clear;
- after setting that bit back, SYSST reads 0x0311, i.e. bit 8 rises.

So the observation stands: here the lock poll completes while the I2S
module is disabled, and the audio path only comes up once the bit is
set.  The conclusion I already agreed to also stands: v2 writes no
I2SEN anywhere and leaves the bit to the profile.

Nothing else changes: v2 is not posted before 2026-12-18, it is split
into fixes first and clean-ups afterwards, patch 3 becomes three
patches, select FW_LOADER stays, and the real fixes get Fixes: tags.

Thanks,
Qianhui

(AI-assisted; I reviewed the code and the measurements, and the decision
to post is mine.)
```
