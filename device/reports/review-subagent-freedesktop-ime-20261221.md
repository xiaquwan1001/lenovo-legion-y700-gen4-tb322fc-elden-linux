# 复核报告 — freedesktop 上游化整理包 & stevia 正式 IME 协议草案（2026-12-21）

> 复核方式：**只读**（本地只读命令 + 未认证公开 API GET）。未改被抓包内任何文件、未写设备、未外发。
> 唯一新增文件 = 本报告。临时工作树全部在 `/tmp/rev-wp`、`/tmp/rev-iio`（未入仓）。
> 结论：**两项产物均 PASS（无 P0 / 无 P1）**；共 6 条 P2（报告性/口径微瑕），见 §3。

## 0. 复核对象

- A) `/home/xuqianhui/y700-elden/device/drafts/freedesktop-upstream-20261221/`（README.md + 6 个 `INDEX.md` + 1 枚补丁 + EVIDENCE）
- B) `/home/xuqianhui/projects/armlinux-ime/patches-userland/stevia-formal-ime-protocol-20261221/`
  （DESIGN.md / PROTOCOL.md / ISSUE-REPLY-DRAFT.md / NEXT-STEPS.md / README.md / `org.phosh.osk.Completer1.xml`）

---

## 1. A) freedesktop 整理包 —— 逐项判定

| # | 复核项 | 判定 | 我独立重跑的读数 |
|---|---|---|---|
| A1 | wayland-protocols 补丁 0001 与本地分支产出同物 | **PASS** | 补丁 sha256 `a862924adc4a…47f0d`（11028 B）= `git -C ~/src/wp-minimal-draft format-patch --stdout 18c75ca..71f7797` 的 sha256；`diff` 逐字节相同 |
| A2 | 补丁能干净 apply 到上游 base `18c75ca1` | **PASS** | `git archive 18c75ca \| tar -x -C /tmp/rev-wp/base` → `git apply --check -v` **rc=0**（3 文件：`experimental/xx-navigation-intent/README`、`…-v1.xml`、`meson.build`）；`git apply` 后 XML sha256 = `1a76a77b6661…9fba5`，与 `phosh/drafts/…/draft-20261219/xx-navigation-intent-v1.xml` 相同 |
| A3 | 上游 `main` HEAD 真的还是 `18c75ca1ac8e` | **PASS** | `git ls-remote origin refs/heads/main` → `18c75ca1ac8eb1aaa5f9ef0bb0ceaf01bf4fec95`；`GET /projects/2891/repository/branches/main` → `18c75ca1ac8e`，2026-12-10T14:16:59+08:00 |
| A4 | 补丁符合上游体例（README 无扩展名 + `Maintainers:`、experimental `xx` 命名） | **PASS** | `18c75ca` 树内 `experimental/*/README` 全部无扩展名，格式均为“标题 / Maintainers: / Name <mail> (@handle)”；`GOVERNANCE.md:78` “Experimental protocols begin with the "xx" namespace” |
| A5 | 上游 README 对 commit message / SOB 的要求引用（L81/L94） | **PASS** | 现抓 `README.md`（12721 B）：L81 “explanation and motivation in the commit message…”、L94 “Please include a `Signed-off-by` line at the end of the commit…” 逐字对上 |
| A6 | `#343` 现态（opened / 21 user notes / updated `2026-12-20T11:45:35.886Z` / 作者 xuqianhui） | **PASS** | `GET /projects/2891/issues/343` → `state=opened, user_notes_count=21, updated_at=2026-12-20T11:45:35.886Z, author.username=xuqianhui`；与断言 note `3869271` 时间 `11:45:35.853Z` 秒级一致 |
| A7 | 无同题 MR / 未 fork | **PASS** | `MR?search=navigation&state=all`=1（`!433` merged，xx input-method/text-input，无关）；`search=xx-navigation-intent`=0；`author_username=xuqianhui`=0；`GET /projects/xuqianhui%2Fwayland-protocols` → **404** |
| A8 | iio 锚点（`#441` opened / 2 notes / updated `2026-12-21T09:13:28.320Z`；`master` `ca0d5b08bd64`） | **PASS** | API 现查两值逐字一致（`ca0d5b08bd64`，2026-10-18，`Update .gitlab-ci.yml…`）；fork `29553`（forks from 5287）→ 200 |
| A9 | iio `v2/0001` 在 `3.9`/`master` 干净 apply；上游仍未判空 | **PASS** | 现抓 `drv-ssc-light.c` master L71/95/105 = `error->message`（无 `error ?`）；把 4 个 `drv-ssc-*.c` 按 `ref=master` 与 `ref=3.9` 各建临时树 → `git apply --check` **均 rc=0**（11 hunks，4 files，+11/-11） |
| A10 | wlroots 不投有证据（协议 exclusive 语义 + 上游仍单客户端） | **PASS** | `master` = `9797d0e45dc4`（2026-12-21）；`types/wlr_output_power_management_v1.c` 现抓 L155–161 仍是 `zwlr_output_power_v1_send_failed()` + `output_power_destroy()` + `return`；`!4757` merged（output destroy 时 `failed`）；issue 搜 `output power` 无「允许多客户端」同题 |
| A11 | pipewire 只 issue 无补丁（`#5659`） | **PASS** | API：`state=opened, author=xuqianhui, created_at=2026-12-15T12:28:14.314Z, updated_at=2026-12-21T03:11:42.151Z, user_notes_count=0`；`search=sbc` 列表含 `#5659` 与近缘 `#5608`（per-device configurable features） |
| A12 | mesa 两处已上游化，无需投 | **PASS** | `2061a5ee6184`（2026-08-19，`freedreno: Add chip-id support for A830v1`，diff 确为 `0xffff44050001` 一行）；`78f9b71dd7c1`（2026-10-02）；`MR !42828` merged 2026-10-02T10:33:49Z。另独立核分支：`src/freedreno/common/freedreno_devices.py` 在 **26.1=0 / 26.2=0 / 26.3=1** 命中 `ffff44050001`，与 INDEX “26.1/26.2 无此行、26.3 起有”一致 |
| A13 | wayland（wayland）无本地改动 | **PASS** | 本地核查：`~ /src/wayland-1.26.0` `status` 干净、detached HEAD `87cc8a8`、tag `1.26.0`，无其他分支 |
| A14 | 凭据面：无伪造、无泄露 token | **PASS** | 全包 grep `glpat-`/`PRIVATE-TOKEN`/`xsec-`/`Bearer ` → 0 命中（无 token 值、无伪造凭据串）；README/EVIDENCE 的“未打印 token”声明与现状一致 |
| A15 | gitlab 只读复核是否会泄露到包内（补丁无产品/机型名） | **PASS** | 补丁 grep `y700|TB322|elden|SM8750|Lenovo|phoc` → 0 命中（唯一 `device` 字出现在协议正文的自然语言里） |
| A16 | 总表与 6 个子 INDEX 一致性（分类/状态/是否可投） | **PASS** | 逐行比对：wayland-protocols（3 文件 +191 ✓ 与 diffstat 一致；“#343 opened 21 notes” ✓）、iio（“否；v2/0001 候选+需重新放行”两处同口径）、wlroots（否）、pipewire（否，无 patch）、mesa（否，无需投）、wayland（否）。无事实冲突 |
| A17 | iio “v2/0001 可单投”是否与 `SENT-441.md` 矛盾 | **NOTE（P2-1）** | 结论**不矛盾**（两边都落“不投 / 需用户重新放行”），但 `SENT-441.md` 的行文是“v2 0001 属**夹带其他主题**，不投”，而 INDEX L21 写“**非 #441/!415 同题**”；两者是对同一枚补丁的**不同归因**，读者会以为前轮改口。见 §3 P2-1 |

---

## 2. B) stevia 正式 IME 协议草案 —— 逐项判定

| # | 复核项 | 判定 | 我独立重跑的读数 |
|---|---|---|---|
| B1 | 确实回应 guidog 2026-12-20 `#131` 关闭口径 | **PASS** | 未认证 API 现查 gitlab.gnome.org：`#131 state=closed, closed_by=guidog, closed_at=2026-12-20T11:40:02.723Z, user_notes_count=2`；DESIGN §1.1 引用句与 `zh-ime-pipe-selection-20261220/SENT.md` 记录逐字相同；README 也记 `closed_by=guidog / note 2972009` |
| B2 | 指向 `#57`（DBus completer）且说法属实 | **PASS** | API：`#57 title='Add a "DBus" completer', author=guidog, created 2025-05-02T19:50:05Z, state=opened, labels=['helpwanted'], user_notes_count=0` —— 与 DESIGN §4（“guidog，2025-05-02，open，helpwanted”）一致；回复草案明写 “I'd follow #57 (a DBus completer)” |
| B3 | 是否把 pipe completer 当协议的错误点讲清（且引用属实） | **PASS** | 拿 stevia 0.59.0 本地快照（`device/out/stevia-upstream-20261215/applycheck`，`meson.build: version 0.59.0`）逐点对：`src/pos-completer.c:453-486`（`KEY_BACKSPACE` 460-465、分隔符吞空格 479-482）、`src/pos-input-surface.c:458` `g_strdup_printf ("%s ", …)` 与 `461` `pos_completer_set_selected`、`src/completers/pos-completer-pipe.c:380-383`（仅 4 个 vtable 方法）、`355/359`（“Killing slow” + `g_subprocess_newv`）、`data/mobi.phosh.osk.gschema.xml:121-131`（`command` default `'cat'`）、`doc/phosh-osk-stevia.rst:178-194`（“experiment with different completion patterns…”）。DESIGN 引用的行号为 378-384/443-468/1539-1560 等，与实际差 ≤2 行（快照 vs 2160702a 微差，已在 NEXT-STEPS §4 自标） |
| B4 | 上游 `main` 引用 `2160702a` | **PASS** | API 现查：`World/Phosh/stevia` `branches/main` = `2160702a0e47`，2026-12-20T04:10:25Z ✓ |
| B5 | XML well-formed | **PASS** | 无 `xmllint`（未安装）；用 `python3 xml.etree.ElementTree.parse` → 成功；root=`node`，1 个 `interface mobi.phosh.osk.Completer1`，6 个 method（GetCapabilities/SetContext/SetSurroundingText/Process/Select/Reset），arg 方向与类型逐条可读；注释内无 `--`（XML 非法双连字符）；注释首行 `DRAFT ONLY — not sent upstream, not implemented.` |
| B6 | 回复 ≤12 行、带披露行 | **PASS** | 从文件 ` ``` ` 块抽正文：**12 行 / 745 字符**，末行 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（NEXT-STEPS 的硬线是 ≤1200 字符/30 行 → 合线） |
| B7 | 产品/机型名红线 | **PASS（带 NOTE）** | `python3 tools/redline-check.py` → `REDLINE OK: 53 files / 441 hits <= frozen baseline (53 allowlisted paths)`，**但是**工具只扫 `git ls-files`（tracked），新目录 `git status` = `?? patches-userland/stevia-formal-ime-protocol-20261221/`、`git ls-files <该目录> | wc -l = 0` ⇒ 该读数**不覆盖新文件**。我直接跑同模式 grep `elden|TB322FC|Lenovo` 于新目录 → **0 命中**（另 grep `y700|Xiaomi|OnePlus|SM8750|拯救者` 亦 0）。红线实质干净 |
| B8 | 未声称做过的外发/测试 | **PASS** | 新目录 grep `已发|已外发|已测|实测|已验证|sent upstream|posted|submitted|verified` → 仅命中“未实测/待实测/只做了代码走读”等**否定式**表述；README 全表状态均为「未发出」；无 `/home/xuqianhui`、`~/` 本地路径 |
| B9 | 引用的相邻 issue 是否真实（不虚构） | **PASS** | 现查 stevia #20/23/28/29/32/38/30/48/108/109/113/119 全部存在且标题与 DESIGN §4 括注相符；`phoc#77` = “Support input-popup” ✓ |
| B10 | 未复核到的面 | **NOTE（P2-3）** | `notes` API 未认证 `401`（gnome 与 fdo 均如此），故 note `2972009`/`2972063`（及 fd.o 的 `3869271`/`3870789`）**不能独立核**；仅有 `user_notes_count` 与 `updated_at` 秒级一致间接支持。DESIGN §8 U4 已诚实写明此类边界 |

---

## 3. 问题清单（P0/P1/P2）

**P0：0 项。 P1：0 项。 P2：6 项（均为口径/证据表述微瑕，不影响投递安全）。**

- **P2-1（A，口径张力）** `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/INDEX.md:12` 与 `:21` + `README.md:11`
  - 现象：L12 记前轮 `SENT-441.md` 把 v2/0001 列为「夹带其他主题，不投」；L21/README L11 又把它归为「**独立通用候选**，非 #441/!415 同题」。
  - 证据：`kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md` 行“历史 0001/ALS 0002–0003/v2 0001 均属**夹带其他主题**，不投”；`iio-sensor-proxy-20261128-v2/README.md` 说明 v2 两枚是**叠在历史 3 枚之上**的批。两者其实相容（前轮判的是“打包方式”，本次说的是“补丁内容本身可独立”），但文字没点破。
  - 最小修：在 INDEX L21 判据列尾加一句「前轮“夹带”指当时与 claim/ALS 同批投；**裁定本身（不投）未变**，若要投仍需用户重新放行、且独立开 issue/MR」。
- **P2-2（A，日期当成 created/merged 引）** `wlroots/INDEX.md:13`、`EVIDENCE/readonly-checks-20261221.md:42` 与 `:56`
  - 现象：`!4757 merged（…2024-08-06）` → 实际 `merged_at=2024-08-01T12:31:14Z`，`2024-08-06` 是 `updated_at`；`!415 opened 2026-12-07` → 实际 `created_at=2026-08-29T06:19:49Z`，`2026-12-07` 是 `updated_at`。
  - 最小修：两处把 “12-07/08-06” 标注成 `updated`，或改回真实 created/merged 值。
- **P2-3（A，章节号笔误）** `wayland-protocols/INDEX.md:30`
  - 现象：“按 `GOVERNANCE.md` §2.1.1.1/§2.3.1”；实际 GOVERNANCE 小节为 `#### 2.1.1 Experimental protocol namespacing`（其列表项 1 才说 `xx`）与 `### 2.3.1 Introducing new experimental protocols`，**无 2.1.1.1**。
  - 最小修：改为 §2.1.1（item 1）/§2.3.1。
- **P2-4（A，不可独立复核的 note id）** `README.md:11`、`EVIDENCE/…:30-33`
  - 现象：note id `3869271`/`3870789`、upload id `d3daba53…` 来自带凭据读数；本轮 `GET …/notes` 无凭据 **401**，**无法复核这些 id**（仅 `updated_at`/`user_notes_count` 秒级吻合）。README 未标注该面为“仅上轮带凭据证据”。
  - 最小修：README 或 EVIDENCE 加一行「note id 为上轮带凭据只读记录，本轮无凭据只能复核 updated_at / notes 计数」。
- **P2-5（B，红线门禁覆盖不到新文件）** `NEXT-STEPS.md:31`
  - 现象：第 7 条把 `python3 tools/redline-check.py` 当新文件红线证据；该工具扫 `git ls-files`（tracked），而本目录按红线**未 git add**（`git status`=`??`，`git ls-files`=0），所以工具输出“REDLINE OK”**不含新 6 个文件**。
  - 实测兜底：直接同模式 grep（`elden|TB322FC|Lenovo`）于新目录 = **0 命中**（我已跑）。
  - 最小修：NEXT-STEPS §2 第 7 条补一句「红线段：`tools/redline-check.py` 只覆盖 tracked 文件，新目录需另跑 `grep -rnE 'elden|TB322FC|Lenovo' <新目录>`（本轮 0 命中）」。
- **P2-6（B，文件名与接口名不一致）** `org.phosh.osk.Completer1.xml` 文件名 vs 内文/`PROTOCOL.md:5,20-22` 的 `mobi.phosh.osk.Completer1`
  - 现象：内容（协议）用 `mobi.phosh.osk.Completer1`（与仓内 gschema `mobi.phosh.osk.*` 一致），文件名却是 `org.phosh.*`。虽然 PROTOCOL 已标“文件名/接口名/service 名均为占位”，但**错误前缀会误导**（`org.phosh` 并不存在于该仓 gschema 命名空间：`data/mobi.phosh.osk.gschema.xml`）。
  - 最小修：重命名为 `mobi.phosh.osk.Completer1.xml`（或反向把内文改 `org.phosh.*`），二选一；正文 `README/DESIGN/PROTOCOL` 承诺的随改。

### 仅 NOTE（非缺陷，核对时看到的旁证）
- 工作区还有两个无关 `M` 文件（`device/reports/artifacts/send-preflight/latest.json` mtime 20:29、`device/scripts/android-ksu-flash.sh` 20:06），时间晚于/早于 A 包写入（20:13–20:14），且 `kernel/sensors`/`phosh` 全干净 → 非本包所致，**不可归因**。
- B 的 `ISSUE-REPLY-DRAFT.md` 说 “I wrote up a design sketch: …” — 草案其实只在本仓（未外发/无 URL）；若真贴到 #57，建议加“（will post here / can share）”或在 D2/D3 选项里明确“只问形状、不指向未公开文件”，免得维护者找链接。
- DESIGN 行号在本地 0.59.0 快照上有 ±1~3 行偏移（例：`pos-input-surface.c` set_selected 460→461、`doc/phosh-osk-stevia.rst` 177-196→178-194）；NEXT-STEPS §4 已自记“投前需复核行号”。
- A 包里 `wlroots/INDEX.md:17` 与 `README.md:3` 含 `/home/xuqianhui/…` 与技术名 `y700-elden`/`phoc`（本地证据指针），属**仓内备料文档**不当上游正文；若整包要外贴需先掸一遍（修法：将绝对路径改为相对路径）。

---

## 4. 我独立重跑的命令与读数（可复制复跑）

```text
# 1. wayland-protocols 补丁同物 + sha
$ sha256sum <pkg>/wayland-protocols/0001-…patch
a862924adc4a71375501c0790504472341667840eed25948bba0a17f99447f0d  (11028 B)
$ git -C ~/src/wp-minimal-draft format-patch --stdout 18c75ca..71f7797 | sha256sum
a862924adc4a71375501c0790504472341667840eed25948bba0a17f99447f0d   → diff 无输出（同物）

# 2. 干净 base apply（/tmp，未触 ~/src）
$ git -C ~/src/wp-minimal-draft archive 18c75ca | tar -x -C /tmp/rev-wp/base
$ (cd /tmp/rev-wp/base && git init -q . && git add -A && git apply --check -v <patch>)
正在检查补丁 experimental/xx-navigation-intent/README ...
正在检查补丁 experimental/xx-navigation-intent/xx-navigation-intent-v1.xml ...
正在检查补丁 meson.build ...                                  → rc=0
$ sha256sum /tmp/rev-wp/base/experimental/xx-navigation-intent/xx-navigation-intent-v1.xml
1a76a77b6661a5c9e34511e71f02f2b426734a8c6b5d492e98a40d620869fba5  （= phosh draft 同哈希）

# 3. 上游现态（无凭据 GET / ls-remote）
$ git -C ~/src/wp-minimal-draft ls-remote origin refs/heads/main
18c75ca1ac8eb1aaa5f9ef0bb0ceaf01bf4fec95  refs/heads/main
$ GET /api/v4/projects/2891/issues/343
{'state':'opened','user_notes_count':21,'updated_at':'2026-12-20T11:45:35.886Z','author':'xuqianhui'}
$ GET /api/v4/projects/5287/issues/441
{'state':'opened','user_notes_count':2,'updated_at':'2026-12-21T09:13:28.320Z'}
$ GET /api/v4/projects/pipewire%2Fpipewire/issues/5659
{'state':'opened','user_notes_count':0,'created_at':'2026-12-15T12:28:14.314Z',...}
$ GET /api/v4/projects/wlroots%2Fwlroots/repository/branches/master
9797d0e45dc4 2026-12-21T03:25:37-05:00 'keyboard: short-circuit …'
$ GET /api/v4/projects/mesa%2Fmesa/repository/commits/2061a5ee + /78f9b71d + MR /42828
2061a5ee6184 (2026-08-19) / 78f9b71dd7c1 (2026-10-02) / merged 2026-10-02T10:33:49Z
$ GET .../files/src%2Fdrv-ssc-light.c/raw?ref=master | L71/95/105 → error->message（无 error ?）
$ GET .../files/types%2Fwlr_output_power_management_v1.c/raw?ref=master | L155-161 → send_failed + destroy + return
$ GET mesa freedreno_devices.py refs 26.1/26.2/26.3 → ffff44050001 命中 0 / 0 / 1
$ git -C ~/src/wayland-1.26.0 log --oneline -1; describe --tags; status
87cc8a8 'build: bump to version 1.26.0' / tag 1.26.0 / 干净（detached）

# 4. iio v2/0001 干净 apply（3.9 + master）
$ (cd /tmp/rev-iio/master && git init -q . && git add -A && git apply --check <v2/0001>) → RC=0
$ (cd /tmp/rev-iio/v39  && git init -q . && git add -A && git apply --check <v2/0001>) → RC=0

# 5. B：stevia 上游现态 + 引用
$ GET gnome /projects/World%2FPhosh%2Fstevia/issues/131
{'state':'closed','closed_at':'2026-12-20T11:40:02.723Z','closed_by':'guidog','user_notes_count':2}
$ GET .../issues/57 → {'title':'Add a "DBus" completer','author':'guidog','created_at':'2025-05-02T19:50:05.029Z','state':'opened','labels':['helpwanted'],'user_notes_count':0}
$ GET .../repository/branches/main → 2160702a0e47 2026-12-20T04:10:25Z
$ GET .../issues/{20,23,28,29,32,38,30,48,108,109,113,119} → 全部存在且标题对得上；phoc#77='Support input-popup'

# 6. B：XML / 回复行数 / 红线
$ python3 -c 'ET.parse("org.phosh.osk.Completer1.xml")'  → OK；6 methods；注释无 `--`
$ python3 统计 ISSUE-REPLY 代码块 → lines=12, chars=745, last='Assisted-by: pi coding agent (LLM); reviewed and edited by the author.'
$ python3 tools/redline-check.py  → REDLINE OK: 53 files / 441 hits <= baseline 53
$ git -C armlinux-ime status --short → ?? patches-userland/stevia-formal-ime-protocol-20261221/
$ git -C armlinux-ime ls-files patches-userland/stevia-formal-ime-protocol-20261221/ | wc -l → 0
$ grep -rnE 'elden|TB322FC|Lenovo' <新目录> → 0 命中
```

## 5. Merge verdict

**OK with notes.** 两项产出可作为「本轮备料」继续流程：
- A：补丁 **可直接投递形状已就位**（对上游当前 `main` `18c75ca1` 干净 apply，已本轮重算），但按红线**仍未**任何 fork/MR/评论写动作；真正的投递还需用户放行 + 重跑外发门禁。
- B：设计/协议/回帖草案**未发出**且无夸大，回应口径与 #131/#57 现态一致；若要贴 #57，先处理 P2-6 文件名与 P2-5 红线门禁的表述。
- 无 P0/P1 → 不需要退回重做。
