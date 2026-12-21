# SENT —— coresight MODULE_DEVICE_TABLE v1（2026-11-27T11:31Z / 19:31 CST）

- 发件人：Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>（USTC smtp 通道）
- 收件人：`TO` suzuki.poulose@arm.com；`Cc` mike.leach@arm.com, james.clark@linaro.org,
  leo.yan@arm.com, alexander.shishkin@linux.intel.com, coresight@lists.linaro.org,
  linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
- 日志：`logs/sent-20261127-193137.txt`

| # | Subject | Message-ID | Result |
|---|---|---|---|
| 0/2 | [PATCH 0/2] coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA | `<20261127113137.931578-1-xiaqinghuan@mail.ustc.edu.cn>` | 250 |
| 1/2 | coresight: ctcu: add missing MODULE_DEVICE_TABLE() | `<20261127113137.931578-2-…>` | 250 |
| 2/2 | coresight: tpda: add missing MODULE_DEVICE_TABLE() | `<20261127113137.931578-3-…>` | 250 |

## lore 复核（2026-11-27T12:30Z 实测回填 —— **归档实证**）

**结论**：cover + 1/2 + 2/2 **三封全部进 lore 归档**，Subject **逐字未改写**，三封成串（两封 `In-Reply-To`/`References` → cover），
patchwork **已摄取，state = new**；两封均**未进** linux-next / torvalds（v7.4-rc4 现查）。**截至 12:30Z 无任何回复**。

### 可用端点（关键：UA 决定命运）

| 端点 | HTTP | 特征 |
|---|---|---|
| `GET /all/<cover-MID>/t.mbox.gz`（**默认 curl UA**） | **200** | `application/gzip` 6951 B → 解压 19534 B mbox，**3 封** ✔ |
| 同上换成浏览器 UA | 200 | Anubis 挑战页（`<title>Making sure you're not a bot!`，7746 B） |
| `GET /all/<MID>/`·`/all/<MID>/raw`·`/all/<MID>/t/` | **403** | `nginx` 裸 403，146 B |
| `GET /r/<MID>` | 302 → `/all/...` | 浏览器 UA 下 |
| `GET /all/?q=<MID 片段>`·`/linux-arm-kernel/?q=...` | 200 | **Anubis 挑战页**（非命中/未命中证据） |
| `GET /all/<伪造 MID>/t.mbox.gz` | **404** | 用于标定：403 不是「不存在」信号，404 才是 ✔ |
| `GET /linux-arm-kernel/<cover-MID>/t.mbox.gz` | 200 | `application/gzip` 6932 B（本系列主列表命中） |
| `GET /lkml/<cover-MID>/t.mbox.gz`（`/linux-kernel/` 302→`lkml`） | 200 | 6951 B |
| `GET /coresight/<MID>/t.mbox.gz` | 404 | lore 无该列表路径（不可据此判未投） |

证据串（实测）：
```
$ curl -sS -o ctc.mbox.gz -w '%{http_code} %{size_download} %{content_type}\n' \
    https://lore.kernel.org/all/20261127113137.931578-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz
200 6951 application/gzip
$ gunzip -c ctc.mbox.gz | grep -c '^From mboxrd'   -> 3
Subject: [PATCH 0/2] coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA
  Message-ID: <20261127113137.931578-1-...>  Date: Fri, 27 Nov 2026 19:31:35 +0800  List-Id: <linux-kernel.vger.kernel.org>
Subject: [PATCH 1/2] coresight: ctcu: add missing MODULE_DEVICE_TABLE()
  Message-ID: <...-2->  Date: 19:31:36  In-Reply-To/References: <...-1->
Subject: [PATCH 2/2] coresight: tpda: add missing MODULE_DEVICE_TABLE()
  Message-ID: <...-3->  Date: 19:31:37  In-Reply-To/References: <...-1->
$ curl -sS -o /dev/null -w '%{http_code}\n' https://lore.kernel.org/all/20260101000000.999999-1-nobody@example.invalid/t.mbox.gz
404            # 伪造 MID 的标定结果 —— 上面的 200 是真的命中
```

### patchwork（**已摄取**，API 可用；注意 `?msgid=` 不是有效过滤，见报告 §3）

| 对象 | id | state | 链接 |
|---|---|---|---|
| series（`linux-arm-kernel`, project 62） | **1224350** | `received_all: true`, v1, total 2 | <https://patchwork.kernel.org/series/1224350/> |
| cover 0/2 | 14177379 | cover（API 1.2 不记 state） | <https://patchwork.kernel.org/project/linux-arm-kernel/cover/20261127113137.931578-1-xiaqinghuan@mail.ustc.edu.cn/> |
| 1/2 ctcu | **15029441** | **new** | <https://patchwork.kernel.org/project/linux-arm-kernel/patch/20261127113137.931578-2-xiaqinghuan@mail.ustc.edu.cn/> |
| 2/2 tpda | **15029442** | **new** | <https://patchwork.kernel.org/project/linux-arm-kernel/patch/20261127113137.931578-3-xiaqinghuan@mail.ustc.edu.cn/> |

### 进树状态（**未进**，2026-11-27T12:35Z 查 cgit `plain`）

- `drivers/hwtracing/coresight/coresight-ctcu-core.c`（torvalds **与** linux-next 均 `v7.4-rc4`）：`ctcu_match[]` 在 294 行，**无 `MODULE_DEVICE_TABLE`**。
- `drivers/hwtracing/coresight/coresight-tpda.c`：`tpda_ids[]` 在 618 行，**无 `MODULE_DEVICE_TABLE`**；全文 `grep -c MODULE_DEVICE_TABLE` = 0。
  （另注：本系列 1/2 改的就是 `coresight-ctcu-core.c`，不是 `coresight-ctcu.c`，与上游现名一致 ✔）

> 复核脚本化提示：`curl -sS https://lore.kernel.org/all/<MID>/t.mbox.gz`（**别带浏览器 UA/header**，否则吃 Anubis 挑战页）；
> 判命中用 `gzip` magic + `grep -c '^From mboxrd'`，别用 HTTP 码单判。完整逐项证据 = `archive/20261219-reports-old/upstream-sent-backfill-20261127.md`。

## v2（2026-11-27T13:30Z / 21:30 CST）—— James Clark 的 R-b + Fixes 标签

- 触发：James Clark `<6f997513-27da-47e5-83bb-18c267e930c6@linaro.org>`（13:02Z）给
  `Reviewed-by: James Clark <james.clark@linaro.org>`，并提「Could probably do with fixes: tags for both commits」。
- 改动（**零代码改动**，两处 hunk 与 v1 逐字节相同）：
  - 每封加 `Fixes:` —— ctcu = `f78d206f3d73 ("Coresight: Add Coresight TMC Control Unit driver")`（2025-03-03），
    tpda = `5b7916625c01 ("Coresight: Add TPDA link driver")`（2023-01-17）。两个哈希取自 GitHub API
    对这两个文件的提交列表（本机内核树历史残缺，`git log` 读不到那条）。
  - 每封带 James 的 `Reviewed-by`；cover `---` 之下写 v2 changelog + v1 链接。
- 门禁：checkpatch --strict 每封 **0 errors**；唯一 warning 是 `Unknown commit id 'f78d206f3d73'`
  （本机 checkpatch 跑的树是 7.4-rc3 浅克隆，看不到 2025-03 的提交 ⇒ 假阳性，已在 README 记）。
- 发送：`bash SEND.sh --yes`（脚本已切到 `v2-000*.patch`），**3×250**，日志 `logs/sent-20261127-213017.txt`。

| # | Subject | Message-ID | Result |
|---|---|---|---|
| 0/2 | [PATCH v2 0/2] coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA | `<20261127133017.1606830-1-xiaqinghuan@mail.ustc.edu.cn>` | 250 |
| 1/2 | coresight: ctcu: add missing MODULE_DEVICE_TABLE() | `<20261127133017.1606830-2-…>` | 250 |
| 2/2 | coresight: tpda: add missing MODULE_DEVICE_TABLE() | `<20261127133017.1606830-3-…>` | 250 |

**lore 复核（父代理现查，默认 curl UA）**：`GET /all/<cover>/t.mbox.gz` = **200 gzip 7229 B**，
解出 3 封（cover/1/2/2/2）且 `grep -c '^Fixes: |^Reviewed-by: James Clark'` = **4**（2 Fixes + 2 R-b）。

**列表投递**：v2 三封仍收到 `coresight-bounces … awaits moderator approval` —— 订阅尚未确认完成
（确认邮件 `<9e940513…>` 走 `-confirm+<token>@` 回复 + `-request@` 的 `confirm <token>` 两条路都没被受理；
MM3 的网页确认要登录态）。**影响**：列表侧可见性仍靠 Cc 进 lore，不阻塞评审（James 就是从 lore/Cc 读到的）。

## applied —— Greg KH 四封「patch added」自动通知（2026-12-12 07:42 +0100 发信 / 15:0x CST 到件）

**判词：被合入的是 v2，不是 v1。** 判据 = 通知正文里的 `Link:` 指向 **v2 系列 MID**
`20261127133017.1606830-*`（v1 的 MID 是 `20261127113137.931578-*`），且合入的 commit message
带着 `Fixes:` + `Reviewed-by: James Clark` —— 这两个标签**只存在于 v2 件**（v1 件没有，见上表 v2 一节）。
覆盖前提更正：任务书里「Link 指向 v1 系列」与实测不符，实测是 v2。

| # | MID | 树（分支） | patch | 通知 Date |
|---|---|---|---|---|
| 13309 | `<2026121225-batch-uncoated-5cb6@gregkh>` | `gregkh/char-misc.git` **char-misc-testing** | coresight: ctcu: add missing MODULE_DEVICE_TABLE() | Sat, 12 Dec 2026 07:42:25 +0100 |
| 13310 | `<2026121226-litigate-slit-bb30@gregkh>` | char-misc-testing | coresight: tpda: add missing MODULE_DEVICE_TABLE() | 07:42:26 +0100 |
| 13311 | `<2026121254-dipped-arrival-1b99@gregkh>` | **char-misc-next** | coresight: tpda: add missing MODULE_DEVICE_TABLE() | 07:42:54 +0100 |
| 13312 | `<2026121254-animal-conflict-65e4@gregkh>` | char-misc-next | coresight: ctcu: add missing MODULE_DEVICE_TABLE() | 07:42:54 +0100 |

⇒ **两棵树 × 两枚 = 4 封**，两个分支都收下了两枚（不是「各收一枚」）。

**合入提交（独立取证，cgit，2026-12-12 现查）**：

| patch | commit | committer | committer date |
|---|---|---|---|
| ctcu | `27ac8d26ec3d637bc72da0127d4823e5ea13ba95` | Suzuki K Poulose | 2026-12-11 17:37:56 +0000 |
| tpda | `c6ce787f576b493595a65dfd80e74955fbb0d118` | Suzuki K Poulose | 2026-12-11 17:37:56 +0000 |

- 两条 commit 同时出现在 `char-misc.git` 的 `char-misc-testing` 与 `char-misc-next` 的 `/log/` 首页；
  `char-misc-linus` 分支的 `/log/` 首页（200 条，最新一条 = **2026-12-02**）**不含**这两个 sha ⇒ 未进 linus 分支；
  `torvalds/linux` 与 `next/linux-next`（独立仓库）的 `/commit/?id=<sha>` 均 **404**（对象不在该仓）⇒ 尚未进 mainline/linux-next。
- 上游链路 = Suzuki 的 `[GIT PULL] coresight: updates for Linux v7.5`（`<20261211174545.932808-1-suzuki.poulose@arm.com>`，
  2026-12-11T17:46Z；RESEND `<20261211174814.932880-1-…>`）：pull 正文 `Qianhui Xu (2):` 列出两枚，
  `fetch changes up to c6ce787f576b…`（= 我方 tpda 提交），tag `coresight-next-v7.5`。
- 内容级比对：cgit `/patch/?id=<sha>` 与仓内 `v2-000{1,2}-*.patch` 逐段相同（Hunk 只差 base 树偏移/index 行，
  因为 pull 里另有他人改同文件）；维护者只加了 `Signed-off-by: Suzuki K Poulose` + `Link:` 两行。
- patchwork **不可信**（旧口径再次应验）：`15029441`/`15029442` 到 2026-12-12 仍是 `state=new`、`commit_ref=None`，
  而两条 commit 已进维护者树。

完整逐封解析、命令与原始输出 = `reports/gregkh-coresight-applied-r87-20261212.md`。
