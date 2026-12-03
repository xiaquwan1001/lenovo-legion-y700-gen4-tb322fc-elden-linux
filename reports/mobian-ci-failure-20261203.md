# Mobian qcom-linux CI 红：两条失败的根因 / 归属 / 修法（2026-12-03）

只读调研。原始证据全部在 `out/mobian-ci-20261203/`（trace 已去 ANSI 前缀，`.clean.txt` 为纯文本）。
token 只在内存中使用（`secret-tool lookup server debian`），未打印、未落盘；对产物目录做过 token 前缀扫描 = 0 命中（本文件自身也不含任何 token 字串）。

## 0. 结论摘要（30 秒版）

| # | 对象 | 一句话根因 | 归属 |
|---|---|---|---|
| ① | 上游 `Mobian-team/devices/kernels/qcom-linux` 分支 `mobian-sdm845-6.12`（pipeline **1228298** → child **1228299** → job **10760643** `[test] linux-rebase`） | 该分支的 quilt 补丁 `debian/patches/sdm845/0033-power-supply-Add-driver-for-Qualcomm-PMIC-fuel-gauge.patch` 的 Makefile hunk **上下文是旧的** `qcom_pmi8998_charger.o`；上游 stable 6.12.118 把 obj 目标改名成 `qcom_smbx.o`（commit `2f755c3ea5e5` Casey Connolly），`gbp pq rebase` 重放补丁时同一行改动冲突 ⇒ `gbp:error: Couldn't run git rebase: it exited with 1` | **上游**（tiol/Marco Mattiolo 11-15 重建该分支时，把 sdm845 队列里这枚补丁留在了改名前的上下文；sdm670-6.12 的同一枚补丁已修好，sdm845 漏了） |
| ② | 我方 fork `xuqianhui/qcom-linux` 分支 `mobian-sm8750-7.2`（pipeline **1226187** → bridge `execute-foreign-ci` → child **1226188**） | child 的 3 个 salsa-ci build job（`build` / `build i386` / `build source`）在第一步 `gbp pull --ignore-branch --pristine-tar --track-missing` 上死：`gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 … fatal: expected 'packfile'`。与 ① **不同源不同类**（不是补丁冲突，是网络/服务端 504） | **环境侧（可复现的传输失败）**，不是打包内容问题；但触发条件与我们分支的放置方式有关（见 §3.2） |
| ③ | `~/bin/ci-watch` 的 `gnome-phosh/phoc/pms` **HTTP 406** | **本轮复现不出 406**：三仓 `pipelines/latest` 与 `pipelines?ref=main` 在**走代理与 `--noproxy '*'` 直连都 = 200**，带 GNOME PAT 也 = 200 ⇒ 与既有台账一致 = **间歇性出口/节点问题**，非 token 缺失、非代理本身、非 WAF 拦截 | 环境；修法一行见 §5 |

## 1. 上游 `mobian-sdm845-6.12`：完整因果链（直接证据）

### 1.1 `linux-rebase` 到底跑什么

- child pipeline 只有一个 job：`test/linux-rebase`（`out/.../up-child-1228299-jobs.json`）。父 pipeline 只有 `prepare/generate-mobian-ci`（作者 = **Arnaud Ferraris / a-wai**，child pipeline `user.username = a-wai`）。
- 该 job `curl` 取 `Mobian-team/packaging-tools` 的 `kernel-minor-rebase` 并 `sh ../kernel-minor-rebase -r`（trace 第 680 行；脚本本体已存 `out/.../kernel-minor-rebase.sh`）。脚本流程：
  1. `uscan --report --dehs` → `status=newer package available`、`current=6.12.117`、`latestNoV=6.12.120`、`upstream_tag=upstream/6.12.120`；若 `status = up to date` 则打印 `already up to date` 并 **exit 0**（这就是绿的那条路径）。
  2. `git fetch --depth=1 origin refs/tags/upstream/6.12.117` + `git fetch --negotiation-tip=… kernel.org refs/tags/v6.12.120:refs/tags/upstream/6.12.120`，`git verify-tag`，`git push origin upstream/6.12.120`。
  3. `gbp pq drop` → `gbp pq import`（trace：`147 patches listed in 'debian/patches/series' imported on 'patch-queue/mobian-sdm845-6.12'`）→ `gbp pq switch` → `git rebase upstream/6.12.120` → **`gbp pq rebase`** ← 死在这一步。
- `debian/gbp.conf`（API 取，`out/.../up-gbp-conf-sdm845-6.12.txt`）：`debian-branch = mobian-sdm845-6.12`、`upstream-branch = linux-6.12.y`、`upstream-vcs-tag = v%(version)s`；`debian/watch` 抓 `kernel.org/pub/linux/kernel/v6.x/ linux-(6.12\.?\d*)`。

### 1.2 冲突的两方（直接证据，非推测）

- 我方（补丁侧）：`debian/patches/sdm845/0033-…-fuel-gauge.patch`（**From: Joel Selvaraj，Date: 2021-02-03**，含 Casey Connolly / Yassine Oudjana 的 co-developed + 后续 squash；`out/.../up-patch-0033-fuelgauge.patch`），其 Makefile hunk：
  ```
  @@ -115,5 +115,6 @@ obj-$(CONFIG_BATTERY_ACER_A500) += acer_a500_battery.o
   obj-$(CONFIG_BATTERY_UG3105)  += ug3105_battery.o
  +obj-$(CONFIG_BATTERY_QCOM_FG) += qcom_fg.o
   obj-$(CONFIG_CHARGER_QCOM_SMB2)       += qcom_pmi8998_charger.o      <-- 旧上下文
   obj-$(CONFIG_FUEL_GAUGE_MM8013)       += mm8013.o
  ```
  在 `debian/patches/series` 里是**第 33 行**（共 147 行；`out/.../up-series-sdm845-6.12.txt`）。
- 上游侧：**6.12.118 stable** 对同一文件只改了 1 行（`out/.../mf-6.12.118-hunk.txt`，来自 `patch-6.12.118.xz`；120 完全相同）：
  ```
  -obj-$(CONFIG_CHARGER_QCOM_SMB2)  += qcom_pmi8998_charger.o
  +obj-$(CONFIG_CHARGER_QCOM_SMB2)  += qcom_smbx.o
  ```
  对应 commit = **`2f755c3ea5e5` "power: supply: pmi8998_charger: rename to qcom_smbx"（Casey Connolly，2026-11-17）**（`scripts-repro/mf-commits-612120.json`，经 salsa 仓库对象图查到）；同一 stable 更新里 `qcom_pmi8998_charger.c` 删除、`qcom_smbx.c` 新建（在 patch-6.12.118.xz 的 693857/694913 行）。
- 冲突形态我已在最小仓库里**复现**（`scripts-repro/repro-minimal.sh`）：把补丁按旧上下文插好，再 rebase 到「改名后」的基线，git 报
  `Auto-merging drivers/power/supply/Makefile` → `CONFLICT (content)` → `error: could not apply <sha>… power: supply: Add driver for Qualcomm PMIC fuel gauge` —— 与 CI trace **逐字同形**。

### 1.3 `0faa57e9d` 是谁的提交

- `0faa57e9d` / `6a8281aa9d71`（11-17）/ `b22e1ea00`（11-30）/ `0dc6f6fd0`（11-29）**都不是仓库里的永久对象**：`GET /repository/commits/0faa57e9d` = **404**，blobless 深取该分支 300 个提交里也找不到。
- 它们 = `gbp pq import` 每次在 **`patch-queue/mobian-sdm845-6.12`** 临时分支上按 series 现造的第 33 个提交（作者/日期取自补丁头 `From:/Date:`，所以 subject 恒为 `power: supply: Add driver for Qualcomm PMIC fuel gauge`，但 **sha 每天变**）。⇒ 结论：`0faa57e9d` 是「 Joel Selvaraj 2021 补丁在 CI 里的临时提交」，不是某个维护者的手工提交。

### 1.4 时间线与「谁 push 的」（判据）

| ref | HEAD（`git ls-remote` 实测） | HEAD 作者/日期 | 最新 pipeline |
|---|---|---|---|
| `mobian-sdm845-6.12` | `f595e26447` | **Mobot**（`group_9279_bot_…@noreply.salsa`）2026-11-15 | **1228298 12-02 failed** |
| `mobian-sdm845-7.2` | `7f7dca806b` | Mobot 2026-11-02 | 1224651 11-28 success |
| `mobian-sdm845-7.3` | `b5b73615c2` | Mobot 2026-12-01（`d/changelog: 7.3.7-1`） | **1228832 12-03 success** |
| `mobian-sdm670-7.3` | `b6a235202e` | — | 1228201 12-02 success |
| `mobian-sdm845-6.18` | `23e16250c3` | — | 1228142 12-02 failed（另一枚补丁：q6dsp-lpass-ports） |

- 该 ref 由 **每日 schedule 触发**（100 条 pipeline 全部 `source=schedule`，约 15:19 UTC），**最后一次人工 push = 2026-11-15**，其时 `tiol`(Marco Mattiolo) 与 a-wai 把 sdm845 分支拆出来重建（`debian/patches/series` 的 11-15 提交序列：`Drop not-SDM845 patches, renumber, update README`、`KVENDOR=sdm845 rather than qcom`、`Refresh patches from sdm845-mainline…`）。
- 红的起点（`out/.../up-pipelines-asc.json`，98 条序列）：
  - 一直绿到 **11-16**（child 1215605：`latestNoV=6.12.117` → `already up to date` → exit 0，0 个 CONFLICT）；
  - **11-17 起失败**（child 1216383 / job 10668184：`git rebase upstream/6.12.118`、`Could not apply 6a8281aa9d71`）—— 与 6.12.118 stable 发布 + `2f755c3ea5e5` 改名同日；
  - 11-18…11-25 **无该 ref 的 pipeline 记录**（缺口，非绿；不下「曾变绿」的结论）；
  - 11-26…12-02 每天 failed；失败模式两种：11-26/11-27/11-28 = `Could not apply d3417611a… # Linux 6.12.117` + **2178 个 add/add CONFLICT**（第一步 `git rebase upstream/6.12.119` 在 `Rebasing (1/264)` 就炸，仓库处于半浅状态）；11-29/11-30/12-02 = 稳定的 `Rebasing (103/217)` → Makefile 冲突。
- 旁证「同类缺陷、别处已修」：同一枚 `qcom_fg` 补丁在
  - `mobian-sdm670-6.12`（`sdm670/0030-…`）= **上下文已是 `qcom_smbx.o`** → 该 ref 11-29…12-03 连绿；
  - `mobian-sdm670-6.18`（`sdm670/0025-…`）、`mobian-sdm670-7.3`（`sdm670/0031-…`）、`mobian-sdm845-7.3`（改用 `pmi8998_fg.o`，`CONFIG_BATTERY_PMI8998_FG`）也全是新上下文；
  - **只有 `mobian-sdm845-6.12` 的 `sdm845/0033-…` 是改名前的旧上下文。**

## 2. 归属判定（①）

**上游的分支在 CI 里自己红了，与我们无关。**判据：

1. 分支 HEAD `f595e26447`（11-15，作者 Mobot = Mobian CI bot）与 pipeline 1228298 的 child pipeline `user = a-wai`；我们账号 `xuqianhui`（id 30840）在该 ref 上没有任何提交、没有 MR、没有 fork→upstream 的 pipeline。
2. 上游 opened MR 只有 3 条，全是 tiol 的（63/62/56），**没有一条来自我们**；且 MR 63 的 head pipeline 也 failed。
3. 我们仓里根本没有 `mobian-sdm845-6.12` 之外的上游 ref 被我们改过；fork 的默认分支恰好是 `mobian-sdm845-6.12`，但 fork 上该 ref **没有 pipeline**（`pipelines?ref=` 返回空）。
4. 失败点在维护者自己的补丁队列（`debian/patches/sdm845/0033-…`），且红的时间点与我们的任何动作无重合（我们唯一一次 push = 11-30 03:09 到 **自己 fork 的 `mobian-sm8750-7.2`**）。

## 3. 我方 fork 的 child pipeline（②）

- 链路：parent 1226187 只有 `prepare/generate-foreign-ci`（success）→ bridge `execute-foreign-ci`（**failed**，`/bridges` 端点给出 `downstream_pipeline = 1226188`）→ child 1226188（`source=parent_pipeline`、`user=xuqianhui`）。
- child 由 `include: packaging-tools/ci/common-ci.yml` + `salsa-ci-team/pipeline/raw/master/recipes/debian.yml` 生成（`traces/fork-gen-foreign-ci-trace.txt` 里 cat 出的 `generated-ci.yml` 原文）。
- child 的 job 结果：`build` / `build i386` / `build source` **failed**；`test-build-any` / `test-build-all` **success（但空跑）**；`lintian / test-uscan / autopkgtest / blhc / debrebuild / piuparts` **skipped**。
- 三个 build job 的失败点**完全相同**（`traces/fork-job-107437{03,04,05}-trace.txt`）：
  ```
  $ gbp pull --ignore-branch --pristine-tar --track-missing
  gbp:info: Fetching from default remote for each branch
  gbp:info: Found detached head at '48bccc6970e08dd51b4dd5874a0a37704d5278c5'
  gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 The requested URL returned error: 504
  fatal: expected 'packfile'
  ```
  这行 `gbp pull` 来自 salsa-ci 的 `.build-script-extract-source`（`out/.../salsa-ci.yml:501`）。
- **不是打包内容错**：`test-build-any/all` 之所以「success」是因为它们在建 `pattern` 匹配前就早退（`### No binary package matched: '.*(any|[^\!]amd64)'. … Stopping test-build-any test.`，arm64-only 的 `debian/control` 在 amd64 runner 上属正常早退）；真正的构建从未开始。
- 触发条件（本地实测，非猜测）：`git clone --branch <our branch> --depth=1`（CI 的 `git clone -n --filter tree:0 --depth 1 --branch …` 同源）把 remote refspec 锁成单分支；**不带 `--depth` 的普通 clone** 则把 fork 的 **全部 54 个分支**纳入默认 refspec（`.git` 4.3 GB）。`gbp pull` 跑的正是「按默认 refspec 全分支 fetch」⇒ 在一个已经装过整个 Linux 历史的仓上再做一次全分支大包协商 = **salsa 侧 504**。（我本机走代理时同类深取也反复 504/超时，见 §6 局限。）
- 与 ① **不同源不同类**：① 是 quilt 补丁上下文过期的 rebase 冲突；② 是传输层 504，我们的 `debian/` 只有一个 regdb 补丁，根本没有 `qcom_fg` 补丁。

### 3.1 顺带修掉的一个真 bug（低风险，待你放行再改）

`debian/watch` 写的是 `https://www.kernel.org/pub/linux/kernel/v6.x/ linux-(7.2\.?\d*)@ARCHIVE_EXT@` —— **目录段是 `v6.x`，但版本正则抓 7.2**，该 URL 上没有 7.2 tarball ⇒ 将来 `test-uscan` / Mobian rebase 脚本一定拿不到新版本。对照上游 `mobian-sdm845-7.3` 用 `v7.x/`。**建议**：`v6.x` → `v7.x`（一行）。真源 = fork 里的 `debian/watch.in`，生成物 `debian/watch` 要一起改。

### 3.2 我方分支形状（与上游惯例不一致的地方，MR 前值得先对齐）

- 上游每个 7.2/7.3 ref 的 payload 都是 **quilt 队列**：`mobian-sdm845-7.2` 的 series = 164 条，`mobian-sdm845-7.3` = 162 条，`mobian-sdm845-6.12` = 147 条。
- 我们的 `debian/patches/series` = **1 条**（只 regdb），162 个文件的 payload 直接落在树里；且 **fork 上没有 `linux-7.2.y` 分支**（`gbp.conf` 的 `upstream-branch = linux-7.2.y` 因此悬空），fork 上也**没有 `upstream/7.2.16`** 之类的后续 tag（有 `upstream/7.2.15`、`v7.2.15`）。
  ⇒ 上游的每日 rebase 机制若套到我们分支上，会先撞上「树内 payload 不是补丁队列」这一形状问题，其次才是传输问题。这正是 issue `#61` 在问的事，我们的判断没变。

## 4. 修法与建议

### 4.1 ①：属上游 —— 该不该我们开 MR？

**该「报」不该「修」**：这是一行补丁上下文的维护，改的是 tiol 在 11-15 亲手重排的 sdm845 队列，且 `gbp pq export --renumber` 之后补丁编号会变（0033 的上下文由 rebase 结果重导出），由维护者自己跑一次 rebase 最自然。我们若提 patch，反而要在他们的队列里制造一次 renumber。
**最小改法（冲突解决后 `drivers/power/supply/Makefile` 应长成这样，顺序即上游现序）**：

```make
obj-$(CONFIG_BATTERY_UG3105)	+= ug3105_battery.o
obj-$(CONFIG_BATTERY_QCOM_FG)	+= qcom_fg.o
obj-$(CONFIG_CHARGER_QCOM_SMB2)	+= qcom_smbx.o
obj-$(CONFIG_FUEL_GAUGE_MM8013)	+= mm8013.o
```

等价于把补丁 `sdm845/0033-…` 的 Makefile hunk 从

```
@@ -115,5 +115,6 @@
 obj-$(CONFIG_BATTERY_UG3105)	+= ug3105_battery.o
-obj-$(CONFIG_CHARGER_QCOM_SMB2)	+= qcom_pmi8998_charger.o      (context, stale)
+obj-$(CONFIG_BATTERY_QCOM_FG)	+= qcom_fg.o
 obj-$(CONFIG_CHARGER_QCOM_SMB2)	+= qcom_pmi8998_charger.o
 obj-$(CONFIG_FUEL_GAUGE_MM8013)	+= mm8013.o
```

改成（**只把 context 行换成 `qcom_smbx.o`，新增行位置/制表符完全不动** —— 与 sdm670-6.12 里同一枚补丁的写法逐字一致，可直接抄）：

```
@@ -115,5 +115,6 @@
 obj-$(CONFIG_BATTERY_UG3105)	+= ug3105_battery.o
+obj-$(CONFIG_BATTERY_QCOM_FG)	+= qcom_fg.o
 obj-$(CONFIG_CHARGER_QCOM_SMB2)	+= qcom_smbx.o
 obj-$(CONFIG_FUEL_GAUGE_MM8013)	+= mm8013.o
```

**能不能 apply**：补丁文本层面能 apply（`patch -p1` / `git apply` 都不成问题，我已用同形数据验证过「旧上下文 ⇒ rebase 冲突、新上下文 ⇒ rebase 干净」两条路径）。
但**不能只改这一枚**：sdm845-6.12 分支还缺 6.12.118/119/120 的整体 rebase（11-26…28 那种 2178 处 add/add 冲突就是队列与浅基线错位的表现），改完 Makefile 只是让 `gbp pq rebase` 过第 103 关。⇒ 结论：**开 issue/在 #61 里附一句给维护者的提示（含上面的 Makefile 与 `2f755c3ea5e5` 两个证据）比开 MR 更划算**；本次不外发（按硬边界），文本待你放行。

### 4.2 ②：属我们（环境侧）—— 可直接 apply 的动作

1. **点 child 的 3 个 build job 重跑**（`build`/`build i386`/`build source` = 10743703/10743704/10743705）。504 是 salsa 侧瞬时故障；**本次未点**（只读边界）。
2. 若再红：在 fork 的 CI/CD 变量里加 `SALSA_CI_DISABLE_BUILD_PACKAGE_I386: '1'`（i386 与本次 arm64 载荷无关）与（可选）`SALSA_CI_DISABLE_BUILD_PACKAGE_ANY: '1'`，少一个 4×GB 级 job 就少一次 504 面。
3. `debian/watch` 的 `v6.x` → `v7.x`（§3.1）。
4. 想要 CI 真跑起来，绕不开「先与 #61 对齐形状」；在此之前把 fork 分支当**评审用参考分支**、不当 CI 目标。

## 5. 对我们自己 MR 的意义

- **「上游 `mobian-sdm845-6.12` 红」不会卡我方 MR**：CI 的 ref 维度独立，红只属于那条分支。同仓其它 ref 现态（同刻实测）：`mobian-sdm845-7.3` success（1228832 12-03）、`mobian-sdm670-7.3` success、`mobian-sm6350-7.2` success（1228444 12-02）、`mobian-sdm670-6.18` success；`mobian-sdm845-6.18` / `mobian-sm6350-6.18` 也在 failed（各自别的补丁的 rebase 冲突），tiol 自己的 MR 63 head pipeline 亦 failed ⇒ **该仓的每日 rebase CI 本来就常年有红**，不是我们的门禁。
- **建议 base**：若要提 MR/给参考实现，用 **`mobian-sdm845-7.3`**（或 `mobian-sdm670-7.3`）作模板与 target，**不要**碰 `mobian-sdm845-6.12`（现役红）也不要拿 7.2 当最新（7.2 是 11-02 的历史 ref；7.3 才是「最新 per-SoC 分支」这一现况成立）。sm8750 上游**没有分支**（`ls-remote` 对 `mobian-sm8750-*` rc=2、`/branches?search=sm8750` = `[]`）⇒ 仍需 #61 回答「新分支名 + 载荷形状」后才能开 MR。
- **别把 fork 默认分支当 CI 目标**：fork 默认分支 = `mobian-sdm845-6.12`（就是上游那条红分支的镜像），`ci-watch` 若指到 fork 会读到误导信号；关注面应固定 upstream project + 具体 ref。
- 我方分支 `mobian-sm8750-7.2` 在拿到 #61 答复前，红不红都不构成投递条件；真正的阻塞项仍是 #61（状态 `opened`，12-03 03:18 我们自己刚更新过描述，**尚无维护者回复**）。

## 6. 406 定因（实测 + 台账对照）

- 现态（`out/.../gnome-406-probe.txt`）：三仓 `pipelines/latest?ref=main` 与 `pipelines?ref=main&per_page=1` × {走 127.0.0.1:7890 代理, `--noproxy '*'` 直连} = **12/12 全 200**；带 GNOME PAT（keyring `host=gitlab.gnome.org`，55 B）代理/直连各 1 次 = **200**；带 `tokens.env` 里的 `GITLAB_TOKEN`（54 B，那是 salsa 的 token，仅按长度描述、未落盘）→ **401**（错主机的 token = 401，不是 406）。`ci-watch` 本轮实跑三项分别是 `manual / success / success`，**没有 406**。
- 结论：406 **不是** token 缺（token 缺 → 200 匿名或 401），**不是**代理链坏（代理直连都 200），**不是** WAF 稳定拦截；与既有台账一致：
  - `reports/comm-track-20261130-k.md:98` 「**406 = 出口未走代理，不等于 token 失效**（PAT 仍 55 B）」；
  - `reports/comm-track-20261130-m.md:15/143` 「GNOME 不是『直连恒 406』……**406 是间歇性出口问题**，406 时先 `-x http://127.0.0.1:7890` 或换节点，别怀疑 PAT」。
  - 另有一条**端点相关**的既有事实（`reports/comm-triage-20261123-b.md:63/66`、`t84-t85-upstream-verdict-20261201.md:125`）：GNOME 的**单资源**端点（`/merge_requests/<iid>`）会 406；本轮复现：`…/phoc/merge_requests/2005` 代理/直连都 **406**（带 PAT 则 404）⇒ 406 有两类：间歇出口 + 个别端点的登录墙/挑战。**`ci-watch` 用的 `pipelines/latest` 不属后者。**
- **一行修法（不改配置）**：406 出现时把该行请求改走代理复跑 —— `curl -x http://127.0.0.1:7890 <url>`（或整轮 `https_proxy=http://127.0.0.1:7890 ci-watch`）；仍 406 再换出口节点。判据 = 换代理后是否 200，而不是 token 长度。

## 7. 证据与局限

产物（`out/mobian-ci-20261203/`）：
- `traces/`：上游 `linux-rebase` 全部相关 trace（10662750 绿 / 10668184 首次红 / 10723434·10728484·10734470 的 6.12.119 形态 / 10747283·10747347·10760643 的 Makefile 形态 / 7.3 绿 trace / 6.18 的另一冲突）+ 我方 fork 的 `generate-foreign-ci` 与 3 个 build trace + `test-build-any` 早退 trace。
- `kernel-minor-rebase.sh`、`salsa-ci.yml`（`gbp pull` 出处在 501 行）、`mobian-common-ci.yml`、`salsa-pipeline-jobs.yml`。
- `up-*series*.txt`（6.12/7.2/7.3/6.18/6.12-family/MR63 各队列）、`up-patch-0033-fuelgauge.patch`、`up-patch-fg-sdm670-6.12.patch`、`up-patch-fg-618.patch`、`local-7.3/fg-makefile-hunk.txt`。
- `mf-6.12.118-hunk.txt` / `mf-6.12.120-hunk.txt`（stable 那一行改名）、`scripts-repro/`（最小复现脚本 + rerere 观察 + salsa 对象图里查到的 commit）。
- `patch-6.12.11{8,20}.xz`（从 tuna 镜像取，替代被 504 挡死的 kernel.org）。

局限（如实）：
1. **未能用 git 验证 patch-6.12.118 里那枚改名 commit 的 sha**：`patch-*.xz` 是 stable 的合并 diff（无 per-commit 头），kernel.org 与 salsa 的深取在本机反复 504/超时（与 ② 同类故障，也算旁证）。`2f755c3ea5e5` 是**经 salsa API 的对象图**得到的，不是从 kernel.org 直接读到的。
2. 11-18…11-25 该 ref 无 pipeline 记录，**无法证明期间 CI 是绿的**；因此「rerere/runner 缓存曾替它解过冲突」只是**假设**，已单独写在 `scripts-repro/rerere-finding.md` 里并标明 trace 中 0 处 rerere 线索。
3. `#61` 的 notes 只读到我们自己发的 4 条（读得到 = 无维护者回复）；如只读某条 note 会 401/406，已按列表端点取。
4. 我方 child pipeline 的 504 根因是「全分支深取 × salsa 侧 504」的**解释**：`gbp pull` 的失败行、clone 后的 refspec 差异、`.git` 体量都是实测；「salsa 因为体积回 504」这一步是推断（同样体积的取回在本机也确实失败），未见服务端日志。
