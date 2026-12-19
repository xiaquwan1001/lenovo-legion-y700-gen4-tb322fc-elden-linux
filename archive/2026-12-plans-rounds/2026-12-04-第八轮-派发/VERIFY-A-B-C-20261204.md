# 第八轮 独立验收 L1（reviewer，非产出方）— A / B / C / T106 · 2026-12-04

验收者 = 本轮独立 reviewer L1；**未参与任何产物制作**。时间窗：`2026-12-04T03:04Z → 03:20Z`（宿主 11:04→11:20 CST）。
硬约束执行情况：**零外发**（全部 `curl` / `gh api` 只 GET）、**零设备访问**（无 ssh / adb / fastboot / `device-ctl`）、
**未改任何被测产物**（两处临时改名实验已即刻回滚并校验字节数一致）、**未改 `TASKS/*` 状态行**、外部命令套 `timeout`。

工作区基线核对：验收结束时 `git status --porcelain | wc -l` = **43**（验收开始 37，增量全部来自**并发在飞的 L0/lane 活动**，见 §5；
验收自身净新增 = 本文件一件，未删改任何仓内文件）。

---

## 1. gate 全跑（步骤 1）

命令：`bash .pi/plans/2026-12-04-第八轮-派发/gate.sh`（末次跑于 `03:19Z`）

```
原始读数：ok: 25 行 / MISS: 7 行 / == 汇总: rc=1 ==   GATE_ALL_RC=1
MISS 全部集中在 lane d：
  MISS: archive/20261219-reports-old/t105-atl-p0-20261204.md 缺失或空
  MISS: archive/20261219-reports-old/t105-atl-p0-20261204.md 缺 题② 32 位取证 / wolfSSL 步 / bionic_translation 步
        / art_standalone 步 / ATL 步 / dalvikvm 判据
```

逐 lane 单跑（同 gate，`--lane`）：

| lane | 命令 | rc | 判定 |
|---|---|---|---|
| a | `gate.sh --lane a` | **0** | 通过（9 项全 ok，含 `bot-review-check --self-test rc=0`） |
| b | `gate.sh --lane b` | **0** | 通过（含 `在飞补丁冻结` = `git diff --quiet -- patches/upstream/` 成立） |
| c | `gate.sh --lane c` | **0** | 通过（7 项 ok，含 `grim` / `timeout` / `零上机` 三个 grep 命中） |
| d | `gate.sh --lane d` | **1** | **未交付**，非失败：`archive/20261219-reports-old/t105-atl-p0-20261204.md` 不存在（`ls` 证实）；`scripts/atl-p0-build.sh` **存在且 `bash -n` rc=0**（5 865 B，11:10 仍在被改） ⇒ lane D 仍在飞 |

**gate rc = 1，且唯一红源 = lane d 未交付** ⇒ 按任务口径记「未交付」，A/B/C 三条 lane 的门为真绿。

---

## 2. 抽样复跑（步骤 2，每条命令与原始读数）

### 2.1 lane A

| 项 | 命令 | 原始读数 | 与报告对照 |
|---|---|---|---|
| self-test | `python3 scripts/bot-review-check.py --self-test` | `[selftest] 39/39 PASS` `RC=0` | = `bot-review-tooling-20261204.md` L1 复核（39/39）与 `bot-review-sweep` L1 复核（39/39）**一致** |
| patchwork 对象 | `curl -sS 'https://patchwork.kernel.org/api/1.2/patches/15052584/'` | `state=new`、`msgid=<20261204011210.2494057-1-xiaqinghuan@mail.ustc.edu.cn>`、`date=2026-12-04T01:12:10`、series `1231256` v2、`hash=1a33236e…` | 与 `d10-monitor-…-c.md` §③/§⑫ **逐字一致** |
| 全扫复跑 | `python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d) --key-migration-audit` | `RESCAN_RC=3`；`小结：61 个目标，未核 35，机器人结论 60 条（未处理 1：High 0 / Medium 1 / Low 0）`；`# 汇总：台账 key 112 个；新口径命中 59；仅旧口径兑住 0；无法映射 0` | 与 sweep 报告 §② 的 **`60 个目标`** 差 1（见偏差 D4）；未核 35 / 结论 60 / 未处理 H0·M1·L0 / 台账 112·59·0·0 **逐项一致** |
| 二次复跑（无 audit） | 同上，去掉 `--key-migration-audit` | `小结：61 个目标，未核 35，机器人结论 60 条`；`未核 … m-gic-its-claim … empty body (curl rc=0, http=404)` ×2 | 空 body 新文案在真线上命中（= A3 改动生效）；目标数仍 61 |
| md5 基线 | `git show HEAD:scripts/bot-review-check.py \| md5sum` / `md5sum scripts/bot-review-check.py` | `42e2d6ecb61efeb10bc0fbf00a67ce5d` / `5d571ab8aa527978aca8288718a46d2d` | 「改前 = HEAD」成立；`git diff --stat` = `133 insertions(+), 8 deletions(-)` 与 tooling 报告 L1 复核**逐字一致** |

### 2.2 lane B

| 项 | 命令 | 原始读数 | 与报告对照 |
|---|---|---|---|
| 语法 | `sh -n scripts/send-preflight.sh` | **rc=2**：`send-preflight.sh: 72: Syntax error: "(" unexpected` | ⚠ 与「`bash -n`」不同口径（见偏差 D5）；`bash -n scripts/send-preflight.sh` = **rc=0** |
| self-test | `scripts/send-preflight.sh --self-test` | `self-test 1/4 ok`…`self-test 5/5 ok: BASELINE.tsv tree_ref=drm-misc@drm-misc-next ⇒ 解析到 drm-misc-next 树（rc=0）`，`SELFTEST_RC=0` | = 报告 §2「改后 5 条 / rc=0」**一致** |
| 镜像 sha | `sha256sum out/t101-dbg-20261204/*.img` | `025a317f22abf41881a41587fc24245d2737cc6658a79acf17423d890dd7ba09`（85 536 768 B） | = 报告 L12 **逐字一致** |
| 源镜像 sha | `sha256sum out/boot-elden-lts72-20261203.img` | `cf61d5550e732d2b24b5386d66479d15692fbd176cf90bf7d87bf5da0f1c683c` | = 报告 L7 **一致** |
| 交叉印证 | `sha256sum out/boot-elden-lts72-dbg-20261203.img` | `025a317f…` | 「与 12-03 实验 1 件逐位同 = 确定性重打包」**成立** |
| 分类条数自洽 | 逐节数表行（脚本解析 `### 1.x` 的 markdown 表） | §1.1=**5**、§1.2=**10**、§1.3=**33**、§1.4=**16**、§2=**2** ⇒ **5+10+33+16+2 = 66** ✓；无跨节重复；`/tmp/b2-drift.tsv` = 205 行（表头 1 + **204 行 / 66 系列**，与报告「66 系列 / 204 行」一致） | **自洽成立**；文件系统现算含 `*.patch` 的目录 = **67**，多出的 1 个 = `drm-panel-failed-state-v6-20261204/`（11:08 才出现，晚于报告 10:43）⇒ 属「报告后新增」，不算报告错（见越界 §5-B3） |
| blob 现值抽样 | `timeout 200 bash scripts/upstream-blob-drift.sh --check --series …20261203 --series …v5-20261204` | `rc=0`，4 行全 `same`，`VERDICT: NO-DRIFT` | = 报告 §2 表（两系列 4/4 same）**一致** |
| 门的阴性对照 | 造临时系列（`BASELINE.tsv` 用假别名 / 多 `tree_ref` / 无 `BASELINE.tsv`）跑 `send-preflight.sh --series` | 三种都 **rc=2** 且输出 `baseline tree undeterminable: …`（假别名 / `tree_ref 不一致（drm-misc@drm-misc-next torvalds@master）` / `无 BASELINE.tsv`） | 「不静默回落 mainline」**为真**；临时目录已 `rm -rf`（`git status` 无残留） |

### 2.3 lane C

| 项 | 命令 | 原始读数 | 与报告对照 |
|---|---|---|---|
| `sh -n` | `sh -n scripts/droidloom-58-upgrade.sh` / `-vendor-only.sh` | rc=0 / rc=0 | 一致 |
| `--selftest` | `sh scripts/droidloom-58-upgrade.sh --selftest` | `== selftest 7/7 PASS ==` rc=0（含 `[timeout_external]: PASS`） | ⚠ 报告 §5 / §13.1 表写 **6/6**；§14.5 写「6/6 → 7/7」⇒ 报告内**同一文件前后两个数**（见偏差 D3） |
| `--selftest` | `sh scripts/droidloom-58-vendor-only.sh --selftest` | `== selftest 8/8 PASS ==` rc=0（含 `判据9 … base_imgs`） | 同上：报告 §12/§13.1 = **7/7**，§14.5 = **8/8** |
| `--dry-run` | 两脚本 `--dry-run` | rc=0 / rc=0（缺物料 = 预期告警路径） | 一致 |
| 判据形态 | `grep -n 'timeout .*as_user' scripts/droidloom-58-*.sh` | **4 行**，但逐行看全部是 `#` 注释（`d58-upgrade.sh:101/403/405`、`vendor-only.sh:442`）⇒ **非注释（可执行）匹配 = 0 行**：`grep -h 'timeout .*as_user' … \| grep -vc '^[[:space:]]*#'` = **0** | 修法**已生效**：可执行代码为 `as_user timeout -k 5 "$CTL_TIMEOUT_S" <外部命令>`，两脚本各 3 处（107/262/271 与 99/246/255）。任务给的 grep 形态未把注释排除，**不构成交付缺陷**，但记为验收口径注记（见偏差 D6） |
| 55 脚本未被改 | `git diff --stat HEAD -- scripts/droidloom-55-upgrade.sh`（空）+ `git show HEAD:… \| sha256sum` vs `sha256sum` | 两者均 `c02ac4d8f958080d32235a8474a35929c862e9535a6520e71bc2f3b04a87ab0a`；`git log -1 -- …` = `2ee8690f4e 2026-12-03 06:27:05 +0800` | **未被改动，成立** |
| base 代次抽样 | `gh api repos/denialwm/droidloom/releases/tags/packages --jq '.assets[].name' \| grep '^droidloom-base'` | **4 条，全部 `0.1.0-49`**（pkg.tar.zst ×2 / rpm / deb） | = 报告 §8 与 LANE-C 回执 **一致** |

### 2.4 T106（Mobian CI 现查）

| 项 | 命令 | 原始读数 | 与报告对照 |
|---|---|---|---|
| 最新 pipeline | `curl -sS 'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=3'` | `1229028`（failed，`2026-12-03T16:27:50Z`，sha `064079b8`，ref `mobian-sm8750-7.2`）、`1229010`、`1229000` | **pipeline id 逐字一致**（报告写 1229028 = 最新） |
| bridge | `…/pipelines/1229028/bridges` | bridge job `10766338 execute-foreign-ci` failed `duration=5369.461`，`downstream_pipeline.id=`**1229030** failed | 一致 |
| 子 pipeline job | `…/pipelines/1229030/jobs?per_page=100` | `10766710 build-arm64-cross failed duration=5364.259 finished 2026-12-03T16:27:50.112Z` | job id / 名称 / 状态一致；**duration 见偏差 D2** |
| 匿名可复现性 | 同 URL 无 token | 200（`/jobs/10766710` 单对象 = 401，需 token） | 报告 §0 用 token 形态，**验收侧无需凭据即可复现主读数**（可核性优于自述） |

---

## 3. 判据自证抽查（步骤 3：门「真的会红」）

实验只在 `/tmp` 做副本或即刻改名回滚，**不留脏**。

**① 真产物改名法（lane B）**
```
mv archive/20261219-reports-old/t101-debug-img-20261204.md /tmp/verify-rollback/
bash gate.sh --lane b  →  MISS: archive/20261219-reports-old/t101-debug-img-20261204.md 缺失或空
                           MISS: … 缺 initcall_debug cmdline          NEG_RC=1
mv 回 reports/  →  gate.sh --lane b → ok: (3241 B) / ok: 含 initcall_debug   POS_RC=0
校验：回滚后 wc -c = 3241（与改名前同）、sha256 30b2d2f6… 未变
```

**② 真产物改名法（lane C）**
```
mv archive/20261219-reports-old/droidloom-58-prep-20261204.md /tmp/verify-rollback/
gate.sh --lane c → 4 条 MISS（缺失或空 / timeout / grim / 零上机）  NEG_RC=1
mv 回 → gate.sh --lane c  POS_RC=0 ；git status 仍 ?? 一行（原状态）；字节数 26186 未变
```

**③ /tmp 副本法（lane A，仓库零触碰）**
```
cp gate.sh /tmp/verify-gate/gate2.sh ；副本内把 cd 指向本仓、并把 need() 对
reports/d10-monitor-20261204-c.md 强制返回 1（VERIFY_NEG=1）
→ MISS: reports/d10-monitor-20261204-c.md 缺失或空 [NEGATIVE-CONTROL]，其余 7 项仍 ok → NEG_RC=1
（同副本不带 VERIFY_NEG → POS_RC=0）
```
**结论：A/B/C 三条 lane 的 `need()`/`has()` 门都是真门（缺产物必红、回滚必绿），不是恒绿门。**
另：lane B 的「不静默回落 mainline」门用三种假 `BASELINE.tsv` 实测均 rc=2（§2.2 末行）⇒ 该门亦为真门。

---

## 4. 偏差清单（报告写 A、实测 B）

**抽查 22 处，偏差 6 条**（P2 = 5，P1 = 1）。抽查清单见 §2 各表（每行即一次抽查）。

| # | 级别 | 位置 | 报告写 | 实测 | 影响 |
|---|---|---|---|---|---|
| D1 | **P1** | `reports/d10-monitor-20261204-c.md` L9 / L34 / L119 + `TASKS/dim/D10.md` c 轮行 | 「lore `t.mbox.gz` **仍 404**（索引滞后）」 | `curl` `lore.kernel.org/{all,dri-devel}/<MID>/t.mbox.gz` = **HTTP 200 / 5 870 B**（noproxy 与代理各 3 次，全 200；`gunzip` 正常） | 同一事实在**同轮两份 lane A 报告里互相矛盾**：`bot-review-sweep-…-c.md` L50 写「**200，非 404**，线程含 sashiko 回信全文」——sweep 与实测一致，D10 报告错；且该错已被**抄进 `TASKS/dim/D10.md` 表行**。派生风险：D10 §⑨「下轮须复测 lore 是否补档」= 假待办；「他人经 lore 的维护者还没看到 v2」这条判断被高估 |
| D2 | P2 | `archive/20261219-reports-old/mobian-ci-check-20261204.md` L28 | job `10766710` 历时 **5369 s** | 该 job `duration=5364.259`（`5369` 是 **bridge job 10766338** 的 duration；`TASKS/next/T106.md` L32 已写 5364） | 数字串位（5 s），不影响定因 |
| D3 | P2 | `archive/20261219-reports-old/droidloom-58-prep-20261204.md` §5 L95 / §12 L226 / §13.1 L266-267 vs §14.5 L335 | C1 `6/6`、C2 `7/7` | 现脚本实测 `7/7` / `8/8`（+ `timeout_external`） | 报告**前段未随 §14 更新**（同一文件两处自相矛盾）。LANE-C 回执同样是 `6/6`/`7/7` ⇒ 上报给 L0 的数是改前版本 |
| D4 | P2 | `reports/bot-review-sweep-20261204-c.md` L12 / L133 | 全扫 `60 个目标` | 现全扫 **`61 个目标`**（未核 35 / 结论 60 / 未处理 H0·M1·L0 **全等**；`m-gic-its-claim` 仍 `empty body http=404`） | 差 1 = 扫描后又新增的 `drm-panel-failed-state-v6-20261204/`（11:08）；对「无未处理 High」结论无影响 |
| D5 | P2 | `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md` §1/§4 + 任务书 | `send-preflight.sh` 用 `sh -n` 校验 | `sh -n` **rc=2**（`72: Syntax error: "(" unexpected`）；`bash -n` rc=0。脚本本体是 bash（`#( … )` 数组/进程替换），gate.sh 对 B 也只跑 `bash -n` ⇒ **C 脚本走 `sh -n`、B 脚本走 `bash -n` 的口径不一致** | 非缺陷但会误导后续 lane 用 `sh -n` 判 B 脚本 ⇒ 恒红；建议报告注明「本脚本是 bash，`sh -n` 不适用」 |
| D6 | P2 | `scripts/droidloom-58-*.sh:101/403/405/442`（注释） | 任务书判据：`grep -n 'timeout .*as_user'` **必须 0 行** | 该 grep **返回 4 行**（全为解释性注释）；排除注释后可执行体匹配 = **0 行** | 修法本身正确（`as_user timeout -k 5 …` 在位、`timeout_external` 反例存在且有阴性对照记录）；但**字面判据不满足** ⇒ 建议把注释里的旧写法改成不与 grep 形态相撞的措辞，否则后续自动门会误红 |

**无偏差项（抽查一致，抽样列）**：patchwork `state/msgid/date/series` 四项逐字；`bot-review-check --self-test` = 39/39 rc=0；`send-preflight --self-test` = 5/5 rc=0；镜像 sha `025a317f…` 与源 `cf61d555…`；blob 基线 4/4 `same` rc=0；blob 分类 **5+10+33+16+2 = 66** 自洽（且 66 系列 / 204 行与 `/tmp/b2-drift.tsv` 对得上）；`gh api` base 代次 = 4 条全 `0.1.0-49`；55 脚本 sha256 与 HEAD 相同；salsa pipeline `1229028` / 子 `1229030` / job `10766710`。⇒ **报告与实测的主干数字基本对得上，D1 是唯一会被下轮抄成事实的那条。**

---

## 5. 越界清单（`git status --porcelain` 全量 43 条逐条归属）

**A. lane A（通信与上游评审）**
- `M scripts/bot-review-check.py`（+133/−8）— A3 ✓（与 tooling 报告 L1 复核逐字一致）
- `M TASKS/dim/D10.md`（表尾 +1 行）— 回执自述属 lane A；**注意：`TASKS/dim/D10.md` 不在 PLAN §1 的禁改清单里**（禁改的是 `UPSTREAM/G1/G2`）⇒ 形式不违规，但「L1 回执称越界为空」与此行不完全一致；且该新行含 **D1 的错误读数** ⇒ 建议 L0 同轮修
- `?? reports/d10-monitor-20261204-c.md`、`?? reports/bot-review-sweep-20261204-c.md`、`?? archive/20261219-reports-old/bot-review-tooling-20261204.md` — ✓

**B. lane B（上游化门与基线债）**
- `M scripts/send-preflight.sh`（+105/−…）— B1 ✓
- `?? archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`、`?? archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md`、`?? archive/20261219-reports-old/t101-debug-img-20261204.md`、`?? archive/20261219-reports-old/panel-v6-sashiko-medium-race-20261204.md`（11:09，B 侧追加） — ✓
- `?? reports/artifacts/send-preflight/*.txt`（15 个 receipt）— ✓ 脚本产物。**但其中 `drm-panel-failed-state-v6-…-T030855Z.txt` 的 `baseline_tag: v7.3.6` 与 `tree: …/drm-misc-next` 并存**（同 receipt 缺 `baseline_source:` 行）⇒ 该次跑是显式 `--tree`（走 mainline 默认 BASE_TAG 分支，`scripts/send-preflight.sh:219-240` 只在 BASELINE 推导路径覆盖 `BASE_TAG`）。**不是脚本缺陷**（§2.2 阴性对照证明 BASELINE 路径正确出 `drm-misc-next+<sha>`），但 **`reports/upstream-preflight-tree-ref-…md` §3 只举了 BASELINE 推导那种 receipt，读者会以为 `baseline_tag: v7.3.6` 是残留假红**；`panel-v6-…md` §5 引用的正是这条 receipt ⇒ 建议加一行说明「显式 `--tree` 时 `baseline_tag` 仍是 BASE_TAGS 首命中」
- **`?? patches/upstream/drm-panel-failed-state-v6-20261204/`（新增目录，11:08，含 `[PATCH v3]` + `BASELINE.tsv` + README 11:09）— 形式合规**：PLAN §1 只禁「改在飞系列既有 `.patch` 内容」，明写「只许新建目录」；`git diff --quiet -- patches/upstream/` = **通过**（既有件一字未改，v5↔v6 `BASELINE.tsv` `cmp` = IDENTICAL）
- `M versions/send-approvals.tsv`（**验收过程中 11:09:48 出现的新行**）：`drm-panel-failed-state-v6-20261204  pending  059fc87d…  -  -  20261204T030948Z …` ⇒ **`pending` 不是外发**（外发需 `approved` + 指纹一致），`send-calibration.tsv` 未动 ⇒ **判定 = 待发摘要已生成，未外发**；与 `panel-v6-…md` §6「连 `--request` 也没跑」**矛盾**（实际 `--request` 跑了并落了一行）⇒ P2 文书不一致，请 L0 核对该行由谁写、是否需要注明 `--request` 产生

**C. lane C（droidloom 58）**
- `M scripts/droidloom-58-upgrade.sh`（+314/−…）、`?? scripts/droidloom-58-vendor-only.sh`、`?? scripts/fake-pkg-droidloom-58/`（夹具 ×4）、`?? archive/20261219-reports-old/droidloom-58-prep-20261204.md`、`?? archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md` — ✓
- **`scripts/droidloom-55-upgrade.sh` 未被改动**（sha256 与 HEAD 逐位同）✓；`patches/upstream/**` 未动 ✓；报告内 `ssh/scp/adb` 只出现在「给 L0 的执行单」段（§10/§11）且报告含「未上机」声明 ✓

**D. T106 / lane D / L0**
- `?? TASKS/next/T106.md`、`M TASKS/next/README.md`（T105/T106 +2 行）、`M TASKS/NEXT.md`（T105/T106 +2 行）— **状态行归 L0**（PLAN §1「改动 `TASKS/UPSTREAM.md`/`G1.md`/`G2.md` 状态行 = 归 L0」；`NEXT.md`/`next/README.md` 不在禁改清单，但按 §4「收尾只 L0 动」的口径应算 **L0 或 L0 授权**）⇒ 请 L0 认领
- `?? TASKS/next/T105.md`、`?? archive/20261219-reports-old/android-native-runtime-selection-20261204.md`、`?? scripts/atl-p0-build.sh`（11:10 仍在改）— lane D（T105 线）在飞
- `M reports/README.md`（1170→1171、android 组 19→20、+ `## android`(20) 分组）— **L0 索引重生成**；⚠ 该重生成发生在 10:25，**未收录 10:36 之后落盘的 9 份本轮报告**（t101 / upstream-* / droidloom-* / mobian / d10-c / bot-* / panel-v6）⇒ 收尾前需再跑一次 `reports-index.py`
- `?? .pi/plans/2026-12-04-第八轮-派发/`（PLAN/LANE-A/B/C/gate.sh）+ 本验收件 — L0/验收 ✓
- `?? archive/20261219-reports-old/mobian-ci-check-20261204.md` — T106 ✓

**E. 四类越界专项核查结论**
1. **`patches/upstream/**` 既有补丁改动**：**无**（`git diff --quiet -- patches/upstream/` 通过；`git status` 该路径只有 1 条 `??` 新目录）
2. **`TASKS/UPSTREAM.md` / `G1.md` / `G2.md` 状态行改动**：**无**（`git diff --stat -- 这三个文件` 输出空；gate 的同名断言亦 ok）
3. **设备写入痕迹**：**无**（本轮 9 份产物内 `device-ctl (put|flash|write|reboot)` = 0 命中；ssh/adb 仅出现在「给 L0 执行单」文本；验收侧零设备）
4. **外发痕迹**：**未发现已外发**（9 份报告内 `send-email|git push|glab|gh 写|curl -X POST|已投递` grep 只命中「零外发声明」自身；`send-approvals.tsv` v6 行 = `pending`；但见 §5-B 末项的 `--request` 自述不一致）
5. **验收无关 / 并行工作流**：`git log --since='20 minutes ago'` = **0 条新提交**（HEAD 仍是 10:16 的第七轮收尾）⇒ 10:16→11:20 的所有新增/改动都是**未提交在飞件**，其中 v6 系列 + approval `pending` 行 + panel-v6 报告 = **验收开始前 4 分钟内**（11:08–11:09）刚落盘的并发活动 ⇒ 建议 L0 在收尾 commit 前再取一次 `git status` 快照，别把 lane D 半成品一起提交。

---

## 6. 计数与建议

| 计数 | 值 |
|---|---|
| gate rc | **1**（唯一红源 = lane d 未交付；a/b/c = 0） |
| 偏差 | **6**（P1 ×1 = D1；P2 ×5 = D2–D6） |
| 越界（真违规） | **0**（43 条 porcelain 全部可归位；四类专项全过） |
| 待 L0 认领 / 文书不一致 | **3**（`TASKS/NEXT.md`+`next/README.md`+`T106.md` 归属、`send-approvals.tsv` 的 `--request` 自述矛盾、`reports/README.md` 索引未含本轮 9 份新报告） |
| **P0** | **0** |
| **P1** | **1**（D1：lore 404/200 事实错 + 已抄进 `TASKS/dim/D10.md`） |
| P2 | 5 |

### 建议 L0 处置（≤3 条）
1. **修 D1（P1，阻塞下轮引用）**：把 `reports/d10-monitor-20261204-c.md` L9/§③/§⑨ 与 `TASKS/dim/D10.md` c 轮行的「lore `t.mbox.gz` 仍 404」改为「**200**（复测 `all`/`dri-devel` 两路径各 3 次，5 870 B）」，并删掉「下轮复测 lore 补档」这条假待办；判据一句：`timeout -k 5 60 curl -sS --noproxy '*' -o /dev/null -w '%{http_code}\n' 'https://lore.kernel.org/all/<MID>/t.mbox.gz'` ⇒ `200`。
2. **收口 lane D 判据**：`archive/20261219-reports-old/t105-atl-p0-20261204.md` 目前**不存在** ⇒ gate rc=1 属「未交付」而非「失败」；LANE-D 回执亦未落盘（`.pi/plans/…/` 只有 LANE-A/B/C）。要么让 lane D 出报告后复跑 `gate.sh --lane d`，要么在 PLAN 里把 lane d 标 `SKIP+原因` 再收尾，别把 rc=1 带进 §4 收尾。
3. **一致性小修（一次提交内做完）**：`droidloom-58-prep` §5/§12/§13.1 的 `6/6`/`7/7` 改 `7/7`/`8/8`（对齐 §14.5）；`mobian-ci-check` L28 的 `5369 s` 改 `5364 s`（5 369 是 bridge job）；`send-preflight.sh` 注释里的旧写法措辞改掉（消除 `timeout .*as_user` 的字面命中）；重跑 `reports-index.py` 把本轮 9 份报告收进 `reports/README.md`。

---

### 附：本次验收对仓库的净影响
- 新增 1 件：本文件（`.pi/plans/2026-12-04-第八轮-派发/VERIFY-A-B-C-20261204.md`）。
- 临时实验件：`/tmp/verify-rollback/`（已空）、`/tmp/verify-gate/`（/tmp 内副本，不在仓内）、`mktemp -d` 造的假系列目录（已 `rm -rf`）。
- 回滚校验：`archive/20261219-reports-old/t101-debug-img-20261204.md` = 3 241 B / `30b2d2f6…`、`archive/20261219-reports-old/droidloom-58-prep-20261204.md` = 26 186 B（与实验前一致）；`gate.sh --lane b`/`--lane c` 回滚后均 **rc=0**。
