# `scripts/bot-review-check.py` 三处缺陷修复（2026-12-02）

> 触发：`reports/d10-monitor-20261202-c.md` §4-B（item 6 = 机检 rc，item B = 两处工具缺陷）。
> 范围：只改 `scripts/bot-review-check.py`（无其它代码调用方，见 §7）；本文件为报告。
> 未发信、未 commit、未改 `TASKS/` 与 `INDEX.md`。

## 0. 一句话结论

三处缺陷都已修：**短路 → 逐系列记「未核」后仍继续扫、末尾汇总点名**；**缓存默认不读（`--cache-ttl` 显式开启且必打 age）**；**`--done-ledger` 成为主名、`--mark-done` 保留为只读别名**。自检从 5 条扩到 **15 条**，并新增 4 类变异测试（把修复改回旧行为 ⇒ 自检必红，§4.2 逐条有 rc=1 原始输出）。

---

## 1. 缺陷 1：`--series-dir` 在第一个无 MID 的系列上短路退出

**旧行为**（`git show HEAD:scripts/bot-review-check.py`，`main()` 原第 261–273 行）：`for t in targets: if not tmids: print(...); return 2`。

**实测复现**（旧版本，`patches/upstream` 51 个系列）：

```
$ python3 /tmp/oldver/old.py --series-dir patches/upstream ; echo rc=$?
(空 stdout)
stderr: patches/upstream/ath12k-bdf-20261201：取不到任何 MID（没有 logs/sent-*、.patch 无 Message-ID）⇒ 本系列判据未核，不是「没有机器人回复」
rc=2        real 0m0.03s        # 一个系列都没扫；0 行 stdout
```

`ath12k-bdf-20261201` 排字母序第一 ⇒ 后面 50 个系列连同 nt36536 的 14 条未处理评级全部没出现，而终端只留一行 stderr。

**改法**：新增 `scan()`（`scripts/bot-review-check.py:212` 起）——每个目标失败只 `unverified.append({target,reason,detail})` 并**继续**（同一系列的其它 MID 也不放弃），stderr 逐条 `未核 <目标>：<原因>（不是「没有机器人回复」）`；`main()` 末尾再打印「★ 扫描不完整：N 个目标未核」+ 逐条清单，然后由 `rc_for()` 决定退出码。

**退出码**（`rc_for()`，也已写进模块 docstring 与 `--help`）：

| 优先级 | rc | 含义 |
|---|---|---|
| 1 | 1 | 有未处理 `[High]`（**即使扫描不完整也报 1**，未核清单同时打印 —— 急件信号不能被「未核」吃掉） |
| 2 | 3 | 有未处理 `[Medium]/[Low]` |
| 3 | 2 | 扫描不完整（有未核）且无未处理评级 ⇒ **有未核就永不返回 0** |
| 4 | 0 | 全部核到且无未处理项 |

---

## 2. 缺陷 2：默认缓存永不失效 ⇒ 假绿

**旧行为**：`fetch()` 里 `if os.path.exists(path) and size>0: return cached`。缓存写于 sashiko 回帖之前 ⇒ 之后每轮都读旧线程 ⇒ `rc=0`。

**先查能不能做「条件请求」**（任务给的第二个选项）：lore 的 `t.mbox.gz` **不回 `ETag` / `Last-Modified`**——

```
$ curl -sSI -A pi/1 "https://lore.kernel.org/all/20261202010542.2508257-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz"
HTTP/2 200
server: nginx
date: Wed, 02 Dec 2026 01:52:30 GMT
content-type: application/gzip
content-disposition: inline; filename=…mbox.gz
…（无 etag / last-modified）
```

没有验证器 ⇒ `If-None-Match` / `If-Modified-Since` 无从比对，方案 2 不可用。

**改法（选定：默认不缓存 + 显式 TTL + `--offline`）**：

* `--cache-ttl` 默认 **0 = 只写缓存、永不读**，每次重取 → 默认路径上**不可能**出现「用旧数据」；
* `--cache-ttl N`（>0）显式允许复用 N 秒内的缓存，**每次复用都在 stderr 打一行** `[缓存] <系列> mid=… 来源=cache(age=Ds)`，并汇总 `数据来源：net=A cache=B`；
* `--offline` 只读缓存（每条也打 age，标签 `cache(offline,age=Ds)`），无缓存 ⇒ 记「未核」。
* `--json` 的每条 finding 多一个 `src` 字段（`net` / `cache(...)`），机器读也不瞎。

**为什么不选 TTL≤10 min 的「半默认」**：本轮事故的证据就是「缓存 01:07Z、sashiko 01:15Z 回帖、重跑 01:20Z」——8 min 的差。任何默认 TTL 只要 ≥ sashiko 的首回延迟量级（~10–40 min）就会重现假绿；默认 0 是唯一能保证「默认路径不出旧数据」的取值。代价是速度：51 个系列 80 次请求实测 **80 s**（§5.2），单系列 ~6 s，对「每轮一跑」可接受；要更快就显式 `--cache-ttl 300`（有 age 标签，不是静默）。

---

## 3. 缺陷 3：`--mark-done` 其实只读

* 主名改为 **`--done-ledger <FILE>`**，`--mark-done` 保留为 argparse 别名（`add_argument("--done-ledger", "--mark-done", dest="done_ledger")`），既有调用不需要改；
* `--help` 原文：`已处理台账（只读，不会写入）：每行首列 = 未处理判据里用的 key。旧名 --mark-done 保留为别名，语义相同。`
* 顺带补上「真写入」入口（任务里的「更好但不强求」）：`--record <key> --note "<一句处置>"` 追加 `key\t-\t-\tnote\tYYYY-MM-DD` 到台账，并在 stderr 回显路径（格式与 `versions/bot-review-handled.tsv` 现有 5 列一致）。

验证（同一系列、`--cache /tmp/stalecache3`）：

```
$ … --mark-done versions/bot-review-handled.tsv | grep -c 已处理      → 3
$ … --done-ledger versions/bot-review-handled.tsv | grep -c 已处理    → 3
$ … --done-ledger /tmp/led.tsv --record deadbeefcafe1234 --note "selftest 追加"
  台账新增行：deadbeefcafe1234	-	-	selftest 追加	2026-12-02
  stderr：已追加登记 key=deadbeefcafe1234（台账 /tmp/led.tsv）
```

---

## 4. 判别力（`--selftest`）

### 4.1 用例从 5 条扩到 15 条

原有 5 条全部保留（mbox 切封 / 机器人判定 / 评级抽取 / 人类阴性 / 非 gzip 拦截），新增：

| # | 用例 | 防的是什么 |
|---|---|---|
| 6 | 变异1 第一个系列（`aaa-nomid`，无 MID）记为未核 | 短路被吞掉 |
| 7 | 变异1 后续系列（`bbb-has-bot`）仍被扫出 `[High],[Low]` | 短路后「0 条」被当成没事 |
| 8 | 变异1 未核时 `rc_for()` ≠ 0 | 未核被算成绿灯 |
| 9 | 变异2 默认路径看到**缓存之后**到达的新回帖（`NOVEL late finding`） | 缓存假绿 |
| 10 | 变异2 默认路径确实走网络（`srcs['net']==1`） | 悄悄改了默认来源 |
| 11 | 变异2 有新 `[High]` ⇒ rc=1 | 假绿 |
| 12 | 变异2 `--cache-ttl 600` 复用时打印 `[缓存] … age=` | 静默用旧数据 |
| 13 | 评级解析给出确切 `[('High','Input'),('Low','foo: ')]` | RATE_RE 被改坏 |
| 14 | 去重把跨线程重复结论压成 1 条 | dedupe 失效（重复计数） |
| 15 | 去重**不误并**：同级别、不同正文各算一条 | dedupe 键丢正文（漏报） |

夹具是真件走真代码：`_fake_series()` 造 `logs/sent-*.txt`，`scan()` 用注入的 `http` 回调供 mbox，`fetch()` 的缓存路径没被绕过。

```
$ python3 scripts/bot-review-check.py --selftest
[selftest] 15/15 PASS
rc=0
```

### 4.2 变异测试：把修复改回旧行为 ⇒ 自检必红（4/4 都红）

把改好的文件复制到 `/tmp/mut/<名字>.py` 后逐条打回旧行为，跑 `--selftest`：

```
=== shortcircuit   (continue → break，即第一个系列无 MID 就停)
[selftest] FAIL 变异1 后续系列仍被扫出评级（旧行为=短路 0 条） []
[selftest] 14/15 PASS            rc=1
=== cachealways    (if have and cache_ttl>0 and age<=ttl → if have，即旧「有缓存就用」)
[selftest] FAIL 变异2 默认路径不用旧缓存（看到新回帖） ['Input: missing dev_set_drvdata', 'foo: nit about naming']
[selftest] FAIL 变异2 默认路径确实走了网络 {'cache': 1}
[selftest] 13/15 PASS            rc=1
=== badrate        (RATE_RE 只留 High)
[selftest] FAIL 变异1 后续系列仍被扫出评级（旧行为=短路 0 条） ['High']
[selftest] FAIL 评级解析给出确切的 2 条（改坏 RATE_RE 即红） [('High', 'Input')]
[selftest] 12/15 PASS            rc=1
=== badededupe     (去重键 (level,text,from) → (level,from)，即丢正文)
[selftest] FAIL 去重不误并（同级别不同结论各算一条 ⇒ 键含正文才过） [('High', 'Input: first')]
[selftest] 14/15 PASS            rc=1
```

`badrate` 里「变异1」那条也红是预期的连锁（评级解析坏了，后续系列的期望值也不成立）。

---

## 5. 三条验收命令与原始输出

### 5.1 `--selftest` 全绿 + 变异必红

见 §4.1（`15/15 PASS`、rc=0）与 §4.2（4 个变异各 rc=1）。

### 5.2 `--series-dir patches/upstream`（空缓存）

```
$ C=$(mktemp -d); time python3 scripts/bot-review-check.py --series-dir patches/upstream \
      --cache "$C" --done-ledger versions/bot-review-handled.tsv > /tmp/run_empty.out 2> /tmp/run_empty.err
rc=1     real 1m19.8s    stdout 240 行 / stderr 65 行
```

stderr 首三行与末行（ath12k 记未核但**没停**）：

```
未核 patches/upstream/ath12k-bdf-20261201：取不到任何 MID（没有 logs/sent-*、.patch 无 Message-ID）（不是「没有机器人回复」）
未核 patches/upstream/board-dts-conformance-20261201：取不到任何 MID（…）
未核 patches/upstream/camss-csiphy-24-v2-20261117：取不到任何 MID（…）
…
数据来源：net=79
小结：51 个目标，未核 31，机器人结论 48 条（未处理 45：High 15 / Medium 17 / Low 12）
```

stdout 里 nt36536 照扫出来（前三条 = 台账里已登记，后 14 条未处理；全表 `grep -c '^\[High\]'` = 17，其中 nt36536 占 10）：

```
[High] nt36536-ts-20261201
  来自 sashiko-bot@kernel.org
  mid=20261202003159.1321846-1-xiaqinghuan@mail.ustc.edu.cn key=aae9a4dfd0e1c5e3
  Input: missing dev_set_drvdata() in nvt_ts_probe() causes
  状态: 已处理
[Medium] nt36536-ts-20261201 … key=39330c908502ebef … 状态: 已处理
[High] nt36536-ts-20261201 … key=72a13b4ee42e11a5
  Input: novatek-nvt-ts - broken X/Y axis setup in nvt_ts_probe()
  状态: **未处理**
```

`未核 31` 的构成：30 个目录本来就没有任何 MID（老系列、无 `logs/sent-*`）+ **1 个真 404**——`m-gic-its-claim-20261024` 的 README MID `<20261024073343.795643-…>`：

```
$ curl -sS -o /dev/null -w "http=%{http_code} size=%{size_download}\n" https://lore.kernel.org/all/20261024073343.795643-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz
http=404 size=0
```

旧代码走到这条也会 `return 2` 中止（`fetch failed rc=0`）；现在只把它记成未核。

### 5.3 默认缓存路径连跑两遍：第二次不得比第一次少报

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv > /tmp/run_def1.out 2> /tmp/run_def1.err ; echo rc=$?
rc=1    real 1m20.7s
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv > /tmp/run_def2.out 2> /tmp/run_def2.err ; echo rc=$?
rc=1    real 1m22.1s
$ diff /tmp/run_def1.out /tmp/run_def2.out && echo "stdout identical"
stdout identical
$ tail -1 /tmp/run_def1.err ; tail -1 /tmp/run_def2.err
小结：51 个目标，未核 31，机器人结论 48 条（未处理 45：High 15 / Medium 17 / Low 12）
小结：51 个目标，未核 31，机器人结论 48 条（未处理 45：High 15 / Medium 17 / Low 12）
```

（`--cache-ttl 0` ⇒ 两次都 `数据来源：net=79` 重取（79 次成功取回的线程；第 80 个 MID 即上面的 404）；第二次条目数与第一次完全相同。）

---

## 6. 旧行为对照（同一份陈旧缓存，新旧脚本各跑一次）

造法：把 nt36536 系列的 14 个 MID 的缓存文件全填成 **aw88461-v3 线程**（该线程里没有任何 sashiko 回帖）——

```
seeded 14 stale cache files; 内容 = 20261201060310.2982169-1-xiaqinghuan@mail.ustc.edu.cn 线程（13614 B，无 sashiko 回帖）
```

| 脚本 | 命令 | 结果 |
|---|---|---|
| 旧（HEAD 版） | `--series patches/upstream/nt36536-ts-20261201 --cache /tmp/stalecache2` | `没有机器人回复（1 个系列）` **rc=0** ← 假绿（复现 d10 §4-B 的实测） |
| 新（默认） | 同上 | `数据来源：net=14`；`小结：… 机器人结论 17 条（未处理 17：High 10 / Medium 6 / Low 1）` **rc=1** |
| 新（`--cache-ttl 600`） | 同上 + `--cache-ttl 600`（`/tmp/stalecache3`） | 14 行 `[缓存] … age=0s` + `数据来源：cache=14`；`机器人结论 0 条` rc=0 ← **显式**选择用旧数据，且每条留痕 |

另：`--offline` 且无缓存 ⇒ `rc=2`，stderr `未核 14`、`小结：… 机器人结论 0 条` —— 不会退化成 0。

---

## 7. 其它改动/调用方

* `analyse()` 里删掉一处死代码（`"patch": os.path.basename(series_dir) if False else ""`，只在「无评级」分支里出现、其它分支没有，属字段不一致）；`--json` 因此对所有条目都是同一套字段 + 新增 `src`。
* 新增 `dedupe()` / `rank` 无变化；去重口径没动（`(level,text,from)`）。
* **调用方**：全仓 `*.sh` / `*.py` / `*.json` 里没有任何脚本调用 `bot-review-check.py`（`grep -rn bot-review-check --include=*.sh --include=*.py` 只命中它自己）；`scripts/README.md:77` 只是汇总表一行，不需要改。`scripts/check-doctor.sh` 里**没有**这一项（任务里「如存在」的假设不成立，故未改）。
* `TASKS/NEXT.md:29-30` 仍写 `--self-test`（拼写与实现不符，实现是 `--selftest`）与 `--mark-done`；按本轮「不改 TASKS」的禁令**未动**，留给父代理处置（建议同轮把 `--self-test` → `--selftest`、`--mark-done` → `--done-ledger` 顺手改）。
* 工作区里 `patches/upstream/nt36536-ts-20261201/*.patch` 的改动**不是本次所为**（另一 lane 在改这些补丁），本报告与脚本改动不涉及、也未触碰它们。

---

## 8. 残留风险 / 已知取舍

1. **默认变慢**：全扫 51 个系列 ≈ 80 s（旧版命中缓存时近乎瞬时）。这是「默认不读旧数据」的代价；需要快就 `--cache-ttl 300`（有 age 留痕）。
2. **`--cache-ttl` / `--offline` 仍可能用旧数据**：这是显式选择，输出会逐条打 age；判据上不再可能「静默」。
3. **未核数量含噪**：30 个老系列目录本来就没有 MID（`patch_mids()` 只认 `logs/sent-*`、`*.md` 内的 MID、`.patch` 头）。要压噪得给这些目录补 MID 台账，属另一件事，本轮未做。
4. **rc 优先级是取舍**：有未处理 `[High]` 时给 1、不给 2。若调用方希望「扫描不完整」硬优先（任何未核一律 2），改 `rc_for()` 一行即可 —— 但那样会把 15 条未处理 High 埋在一个「环境问题」码后面，故未采用。
5. **`未核` 按「系列 + 每次取不到」逐条计**（所以 `--offline` 无缓存时是 14 不是 1）；汇总的「未核 N」是**条目数**不是系列数，正文措辞已写「个目标」。
6. **`level="-"`（非 sashiko 机器人、不猜评级）** 的条目仍按未处理计（保持旧口径）。
