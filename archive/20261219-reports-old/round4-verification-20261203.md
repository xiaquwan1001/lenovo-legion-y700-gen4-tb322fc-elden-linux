# 第四轮独立复核（reviewer，只读）— 2026-12-03

> 性质：纯只读复核。复核者非任何产出方；未改任何被核文件、未外发、未上机（无 ssh/adb/fastboot）。
> 全部网络动作 = 匿名/只读 API GET（kernel.org cgit、gitlab.gnome.org、gitlab.com、salsa.debian.org notes 读取用本机 keyring PAT）+ 本地脚本重跑。

## 0. 总表

| lane | gate rc | 抽样复跑结果 | 阻塞项 |
|---|---|---|---|
| A 上游可发性 | 0 | **一致**（mainline/next 基线 3 项 + battmgr blob hash 比对） | 无 |
| B D10 监测 | 0 | **一致**（窗口算术 + e→f 起点衔接 + phosh !2005 零增量） | 无 |
| C 机器人全扫 | 0 | **一致**（self-test 24/24 rc=0、全扫 rc=2 与报文同、台账 51 迁移行 + 3 行抽查） | 无 |
| D droidloom 聚类 | 0 | **一致**（forks 38/38、pushed/updated/star、issue #83 open） | 无 |
| E 部署门 | 0 | **一致**（--check MISS=6 rc=1、§26 MISS=0 全 ok；无越界设备写） | 无 |
| 外发对账 | — | **一致**（stevia !348、droid-juicer !46 线上与记录逐项相符） | 无 |
| salsa #62 归属 | — | 已定：author=`xuqianhui`（我方账号），非父会话本轮三条外发之一；具体并发 lane **不可定** | 无 |

**一句话总评：gate rc=0、抽样复跑全一致、外发记录与线上零出入、无 P0 —— 本轮可算收口。**

## 1. gate

```
$ bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh
== lane a…e 全 ok（五份报告/D10.md/脚本均存在且含指定锚点）
== 越界检查：ok 无越界
== 门禁：ok check-doctor --fast FAIL=0
RC=0
```

## 2. 逐 lane 抽样复跑

### Lane A（`archive/20261219-reports-old/upstream-ready-check-20261203.md`）
```
$ curl -sS …torvalds/linux.git/plain/Makefile | head -6
  → VERSION=7 PATCHLEVEL=4 SUBLEVEL=0 EXTRAVERSION=-rc5   ✓（报文 R0 同）
$ git ls-remote torvalds/linux refs/heads/master
  → d06ce6f1eb5eeffd4ebcfde345dc34a98131d106              ✓（R0 表）
$ git ls-remote next/linux-next 'refs/tags/next-202612*'
  → next-20261202^{} = 799dd936553182df5770dde7f38d94c8337df75a   ✓
$ git ls-remote torvalds/linux 'refs/tags/v7.4-rc*'
  → v7.4-rc5^{} = fe6ff8d5d675c01793b9f051d16055dd4aa75244        ✓
# blob hash 比对（R1 表第 1 行）
$ curl -sS …/plain/drivers/power/supply/qcom_battmgr.c -o qb.c
$ git hash-object qb.c; wc -c < qb.c
  → 58e238e6fb2a157c7c8b94ab10bcef90332df075 / 51204      ✓（报文 R1：patch_old=58e238e6fb2a1…、51204 B）
```
结论：**A lane 数字可独立复现**（版本号、tag 指向、blob 指纹三类判据全一致）。

### Lane B（`reports/d10-monitor-20261203-f.md`）
- 窗口算术：`e 轮终点 09:10:51Z → f 轮 14:15:05Z`，python 计算 = **18254 s** ✓（报文 §头 18 254 s）；e 轮报告 §行 3/175 明示终点 09:10:51Z，f 轮起点衔接**无重计/无漏段** ✓。
- 零增量断言抽查（phosh `!2005`）：`glab api projects/World%2FPhosh%2Fphosh/merge_requests/2005` → `updated_at=2026-12-02T03:06:18.022Z, state=opened` ✓ 与报文表逐字一致（含 .022Z）。
- 结论：**B lane 窗口与零增量口径成立**。

### Lane C（`reports/bot-review-sweep-20261203-d.md`）
```
$ python3 scripts/bot-review-check.py --self-test → [selftest] 24/24 PASS, rc=0   ✓
$ python3 scripts/bot-review-check.py --series-dir patches/upstream
  → rc=2；末行 [Low] sm8750-tnoc-periphid…「状态: 已处理」；「状态: 已处理」共 56 行   ✓（报文 §1 ②：rc=2、56 条、未处理 0）
$ grep -c '迁移自旧口径' versions/bot-review-handled.tsv → 51                       ✓
# 抽查 3 行：a22babe54d75b2b7 / a40b6c9973339767 / ef2c9004ae3dab79
  → 三行均在台账（sm8750-adsp-nonsecure-20261107 ×2、sm8750-tnoc-periphid-20261127），
    且 key= 在全扫输出各命中 1 次、「状态: 已处理」                                 ✓
```
结论：**C lane rc 语义（rc=2 = 覆盖缺口非假红）与台账迁移 51 行均复现**。

### Lane D（`archive/20261219-reports-old/droidloom-issue48-20261203.md`）
```
$ gh api repos/denialwm/droidloom --jq '{forks_count,network_count,pushed_at,updated_at,stargazers_count}'
  → 38/38, 2026-12-03T09:21:33Z, 2026-12-03T11:29:23Z, 654      ✓（报文 §2 全同）
$ gh api repos/denialwm/droidloom/forks?per_page=100 --jq length → 38          ✓
$ gh api repos/denialwm/droidloom/issues/83 --jq '{state,comments,created_at}'
  → open, 0, 2026-12-01T10:52:20Z                              ✓（报文：#83 0 评论 0 label、12-01 开、仍 open）
```
结论：**D lane forks 三数（总/活跃/改动口径的仓库元数据）与 issue 状态均一致**。

### Lane E（`archive/20261219-reports-old/cell-net-deploy-gate-20261203.md` + `scripts/deploy-desktop-shell.sh`）
```
$ bash scripts/deploy-desktop-shell.sh --check
  → §26 新节：全 ok + 1 组 INFO（判据反例自检 / sh -n / shebang / mode / systemd-analyze verify /
    语义锚点 / 路径自洽 / §12.5 逐字一致 / --selftest 92 通过）→ §26 MISS=0      ✓
  → 总结果: 未达标（MISS=6）、脚本 rc=1                                        ✓（与报文 §「改动前后同数同六行」一致）
# 设备写命令扫描：ssh/scp/systemctl restart 等只出现在既有节（§ 既有部署路径）；
  §26 内的 ssh/systemctl 字样仅出现在 printf 的 INFO 提示文本（行 1537/1540），零执行  ✓
```
结论：**E lane 新节零设备访问成立，MISS 数复现**。

## 3. 外发动作对账

| 对象 | 记录（SENT.md §5 / README.md） | 线上现查 | 一致？ |
|---|---|---|---|
| stevia `!348` sha | `1605171dd473` | `sha=1605171dd…`、`state=opened`、`user_notes_count=0`、`updated_at=2026-12-03T13:50:51.116Z` | ✓ |
| stevia `!348` commits | 仅 1 枚（`1605171d`） | `/commits` length=1，`1605171dd` | ✓ |
| droid-juicer `!46` sha/commits | `b8795b9`、2 commits、`user_notes_count=1`、`updated_at 13:57:37Z` | `b8795b9ce`、2 commits（`b8795b9ce`,`ea9fe3d5c`）、`user_notes_count=1`、`updated_at=2026-12-03T13:57:37.646Z` | ✓ |
| droid-juicer note `4387231095` | 「Added the camera VPU firmware…」更新说明 | note 存在，author=`xiaquwan1001`，2026-12-03T13:57:42Z，正文与 README 记述一致 | ✓ |
| G-E3 裁决「不发厂商函」 | `TASKS/UPSTREAM.md` §G-E3 行 + `archive/20261219-reports-old/droid-juicer-g-e3-decisions-20261203.md` | 台账行在（§第 76 行，2026-12-03 22:0xZ 裁决、不做①、全账指针齐） | ✓ |

未发现任何「记录说没发/发了但线上不符」的出入。（工具注：`glab` 默认实例是 gnome，gitlab.com 对象改用项目 id 41929225 直查；salsa notes 需 PAT，匿名 401，属通道事实非数据问题。）

## 4. salsa `qcom-linux#62` 13:05:18Z 跟帖归属

现查（salsa API，project `Mobian-team/devices/kernels/qcom-linux` = id 88694，issue 62）：
- note `841320` = `a-wai`（Arnaud Ferraris）`12:57:02Z`（B lane 已记）；
- note `841321` = **`xuqianhui`（我方 salsa 账号）`2026-12-03T13:05:18.103Z`**，内容为技术性追问（指出 `mobian-sdm845-6.12` 分支 `sdm845/0033` 仍带旧 context）。

判定：**账号归属确定 = 我方 `xuqianhui`**；**不在父会话本轮三条外发动作内**（父会话只有 stevia !348、droid-juicer !46、G-E3 裁决）；B lane 自证「非本 lane」（其全程只读）。内容是带着「刚查过分支文件」语气的实质跟进，与 D10 报文 ⑦ 观测的「存在并行工作流」（同时段 fork 分支反复跑 pipeline）互相印证。**具体属于哪条并发 lane：本轮证据不可定**，建议父会话按当日各 lane 的时间线自认领。

## 5. 越界与卫生

- `git status --short` = 空（clean）✓；`git log --oneline -2` = `f858cd0a9a`（第四轮收尾 A/B/D）、`a6f531d212`（outbound: repair stevia evidence…）✓。
- gate 内 `check-doctor --fast FAIL=0` ✓（报告均被台账/索引收录）。

## 6. 问题分级

- **P0：无。**
- **P1：无。**
- **P2-1**（流程注记，最小修法 = 在 D10 报文或下一轮 D10 轮记一句）：salsa `#62` 13:05:18Z 跟帖的具体发出 lane 本轮不可定；建议任一使用我方 salsa 账号的并发 lane 在其报文回填「我发了 #62 note 841321」，消除「三条外部写事件」中第三条的归属悬置。
- **P2-2**（工具注记）：`glab api` 对 gitlab.com 用路径（`mobian1%2Fdroid-juicer`）报 404、用项目 id 则通；下轮核 gitlab.com 对象直接用数字 id，避免误判「项目不存在」。

## 7. 复核者可复现命令索引

gate：`bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh`
A：上列 curl/ls-remote/hash-object 三组
B：`python3 -c` 窗口差 + `glab api projects/World%2FPhosh%2Fphosh/merge_requests/2005`
C：`--self-test`、`--series-dir patches/upstream`、`grep -c 迁移自旧口径 versions/bot-review-handled.tsv`
D：`gh api repos/denialwm/droidloom{,/forks?per_page=100,/issues/83}`
E：`bash scripts/deploy-desktop-shell.sh --check`
外发：`glab api projects/19269/merge_requests/348{,/commits}`、`glab api --hostname gitlab.com projects/41929225/merge_requests/46…`、salsa notes（PAT）
