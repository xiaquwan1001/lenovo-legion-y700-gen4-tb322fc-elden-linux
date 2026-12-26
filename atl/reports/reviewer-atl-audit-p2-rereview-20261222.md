# 独立二复 · ATL 审计遗留修复返工（P1-1 干净树自测 / P2-1 门收敛 / P2-2~7 收口）

> 复核者纪律：**只读**被复核树（不改任何被复核文件、不 commit / 不 push / 不投上游 / **未查 GitLab**）；
> 唯一落盘文件 = 本报告。阴性对照全部在仓外临时目录（`/tmp/rv-atl-rereview/` 内：本仓 `git clone --no-hardlinks`
> 副本、最小树、mock 沙箱目录）完成，未污染工作区；外部命令均套 `timeout -k`。
> 复核对象 = `git diff`（`atl/` 12 文件 + 未跟踪 2 报告 `atl/webview/reports/atl-p2-fixes-20261222.md`、
> `atl/reports/reviewer-atl-audit-p2-20261222.md`；`phosh/` 另 2 条仍核对为本工单无关）。

## 结论

**OK with notes —— P0 = 0 / P1 = 0 / P2 = 3**。首轮 P1-1 与 P2-1 均已**真闭合**（独立干净树/最小树实测 68/68 rc=0；
门收敛用真四臂日志 + 合成 `sandbox.out` 双向验证通过），P2-2/3/4/5/7 的代码与文档修复基本到位；
仅剩 2 条报告数字/登记口径的小偏差 + 1 条可选加固，均不阻断。

## 1. 逐项闭合核对

| 首轮项 | 复核读数 | 闭合 |
|---|---|---|
| **P1-1** `--self-test` 干净树 63/65 | 干净 clone（无 `device/out/atl-webview-dialogs-*`、无任何 `…/java/dex/android_translation_layer` 目录）= **68/68 rc=0**；仅拷脚本的最小树 `/tmp/rv-atl-rereview/min`（只有 `atl/webview/scripts/atl-webview-dialogs.sh`）= **68/68 rc=0**。自测 gate 子壳（`atl/webview/scripts/atl-webview-dialogs.sh:881-937`）把 `OUT`/`PREFIX`/`REPO_ROOT`/`PATH` 全指向 `$tmp/sbgate`，并 `mkdir -p "$gate/out/prefix/lib/x86_64…"`（`$gate/out/prefix-base` 同目录在用；前缀缺件 case 单独用 `$tmp/no-such-prefix`）；不依赖任何未跟踪文件 | ✔ |
| **P2-1** 门过宽（真回归读成 rc=2） | `run_one()`（`:570-595`）rc=2 条件已收敛为：缺 `sandbox.out`/缺 `stage=`/`attribution=`、`stage=2-art-boot`、`attribution=ran_nowindow`、`attribution=unclear 且 signal=0`；`signal>0` 与 `stage=3-native`/`4-framework`（`vulkan|gl|native_symbol|java_class|webview|system_service`）走原 verdict 路径。**我自建 mock 实测见 §3**：真四臂日志全部按原契约出 verdict（无一 rc=2），真回归（fixed 臂无回调日志）出 FAIL/rc=1；`verdict_of` 判据逻辑与首轮报告所述一致（见 §4 局限） | ✔ |
| **P2-2** allowlist 重冻结数字 | 44/99 → 76/186 ✔；新增 42 路径 / +103 hits ✔（42 条全部已在 HEAD 存在；其中 3 条 12-22 报告 5+2+1=8 hits ✔）；`--update` 结果与现行文件**逐字节相同** ✔；本轮 diff 12 个已跟踪 `atl/` 文件命中差值**全为 0** ✔。**但**：「移除 10 路径 / **−16** hits」实测为 **−17**；且保留路径 `MIGRATION.md` 2→3（+1，旧基线本就少记 1）未提；「**7** 篇已删旧报告」实测为 **8** 篇。详情 Finding P2-1 | ⚠ 数字差 1 |
| **P2-3** patch README 重放标题 | `atl/webview/patches/atl-webview-dialogs-20261221/README.md` 已改「## 重放（在**主仓仓根**执行；…）」，并补 `ATL_DIALOG_OUT=…replay-20261222` 提示；`回退` 节 `out/`→`device/out/`（同文件） | ✔ |
| **P2-4** 默认 OUT 护栏 | `:37-40, 956, 981-984`：`HIST_OUT` 默认 + `OUT_EXPLICIT`（env 或 `-o/--out` 置 1）。实测裸 `--run`/`--build` ⇒ `[env-unavailable] … rc=2`（不动历史目录）；`--run -o /tmp/showcase-out`、`ATL_DIALOG_OUT=/tmp/… --run` 均**过护栏**继续（rc=2 只因新目录尚无 APK，属预期）；`--help` rc=0、`--self-test` rc=0（两模式在护栏前 dispatch，`:973-985`）；缺模式 rc=2 | ✔ |
| **P2-5** 「历史目录只读未改」措辞 | `atl/webview/reports/atl-p2-fixes-20261222.md:3-5` 已写「本轮（13:48 起）只读未写入；12-22 11:13–12:41 的 `src/`, `build/` 为当日上午前轮改动（非本轮）」。实测历史目录 `find … -newermt "2026-12-22 13:40:00"` = **0 项**（最新 mtime = 12:41）；顶层 `Dec 21 20:29`、`prefix`/`prefix-base` `Dec 4 10:36` | ✔ |
| **P2-7** 小瑕疵 | ① `:564` 已恢复 `# shellcheck disable=SC2086`（真 shellcheck 不再对该行报 SC2086；对 HEAD 版同跑未见新增警告/错误，仅原有 2 条 warning `SC2046`/`SC2318`）；② `trajectory-check.py --today 2026-13-40` ⇒ 友好 `TRAJECTORY FAIL: --today 非法日期` rc=1（`:137-142`）；③ `redline-check.py` 从 `cd /tmp` 调用 ⇒ `REDLINE OK 76/186` rc=0（脚本按自身路径定位主仓）；拷到非 git 树 ⇒ `REDLINE ERROR: 无法定位 git 仓库…` rc=2（无 traceback，`:69-75`）。**但**报告未登记这三项代码改动（见 Finding P2-2）；另 `trajectory-check.py --selftest` 在非 git 树仍 traceback（Finding P2-3） | ✔（代码） |
| **P2-6 / !379 冻结** | `atl-p2-fixes-20261222.md:119-125`「遗留 / 未做」如实登记：无 client（`HAS_CLIENT=false`）已覆盖，显式覆写回调 `return false` 分支未设变体；`!379` 远端/MR 描述/补丁未改、保持 Draft；`generated_headers`+首轮 nit 保留为已知 note。实测 `git diff --name-only -- atl/webview/patches/atl-webview-dialogs-20261221/upstream/` 仅 `README.md`+`SENT.md`；两枚 patch、`MR-DESCRIPTION.md` 与 HEAD 字节相同 | ✔ |

## 2. 重跑读数（本轮我自己执行，非引用报告）

| 命令 | rc | 读数 |
|---|---|---|
| `python3 atl/scripts/tools/trajectory-check.py` | 0 | `TRAJECTORY OK: TRAJECTORY.md front-matter 有效且未过期 (today=2026-12-22)` |
| `python3 atl/scripts/tools/trajectory-check.py --selftest` | 0 | `SELFTEST OK: 1 positive + 6 negative cases (all red as expected)` |
| `python3 atl/scripts/tools/redline-check.py` | 0 | `REDLINE OK: 76 files / 186 hits <= frozen baseline (76 allowlisted paths)` |
| `bash atl/webview/scripts/atl-webview-dialogs.sh --self-test`（工作区） | 0 | `SELF-TEST PASS: 68/68` |
| 同上（干净 clone，无 `device/out/atl-webview-dialogs-*`） | **0** | `SELF-TEST PASS: 68/68`（首轮此处 63/65 rc=1） |
| 同上（最小树：只放该脚本） | **0** | `SELF-TEST PASS: 68/68` |
| `bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test` | 0 | `SELF-TEST PASS: 32/32` |
| clone 内 `redline-check.py --update` | 0 | `updated … 76 files, 186 lines`；与现行 allowlist `diff` **空**；再查 `REDLINE OK 76/186` rc=0 |
| clone 内 `trajectory-check.py` / `--selftest` | 0 / 0 | 同工作区读数 |

## 3. 独立阴性对照（仓外 `/tmp/rv-atl-rereview`，未改工作区）

**3.1 门（P2-1）** — 私有 mock `atl-sandbox.sh` + 真 `atl.log` + 真/合成 `sandbox.out`，直接跑 `run_one()`：

| 输入 | 实测 rc / verdict |
|---|---|
| 真 4 臂日志 + 真 `sandbox.out`（baseline） | rc=0，**FAIL / dialog-callbacks-missing**（契约 ok） |
| 同上（fixed） | rc=0，**PASS / webview-dialogs-ok** |
| 同上（blank） | rc=0，**FAIL / negative-control-blank** |
| 同上（unhandled） | rc=0，**PASS / unhandled-dismissed-ok** |
| 合成 `stage=5-window/ran_ok/window_hit=1` + 真 fixed 日志 | rc=0，PASS（正对照，门不误伤） |
| 合成 `4-framework/webview` sig=0；`4-framework/java_class` sig=0；`3-native/gl` sig=0；`3-native/native_symbol` sig=0；`3-native/vulkan` sig=0；`4-framework/system_service` sig=0 | **均非 rc=2**，走 verdict（真 fixed 日志 ⇒ PASS；换成真 baseline 日志 ⇒ **rc=1 FAIL alert-not-reported**） |
| 合成 `4-framework/unclear` **signal=2**（崩溃） | 走 verdict（**非 rc=2**） |
| 合成 `4-framework/ran_nowindow` sig=0 / `2-art-boot/unclear` sig=0 / `4-framework/unclear` sig=0 | **rc=2**，不写 `verdict.txt` |
| `sandbox.out` 缺 `stage=`/`attribution=` 字段 | **rc=2** |

**3.2 `verdict_of` 对真四臂日志复核**（source 脚本函数段，`verdict_of` 未改路径）：四臂输出与
`summary.tsv` 逐字一致（FAIL/dialog-callbacks-missing、PASS/webview-dialogs-ok、FAIL/negative-control-blank、
PASS/unhandled-dismissed-ok）。

**3.3 工具阴性**：`trajectory-check.py --file` 缺 front-matter ⇒ rc=1；`source_commit=deadbeef…` ⇒ rc=1；
非 git 树里拷 `redline-check.py` ⇒ rc=2 `REDLINE ERROR` 无 traceback。

## 4. 四臂证据 / 历史目录 / 改动面（只读核对）

- 四臂证据目录 `device/out/atl-webview-dialogs-p2-20261222/`（未跟踪产物）**未被本轮返工改动**：
  APK `13:48`、`run-dialog-{baseline,fixed,blank,unhandled}/verdict.txt` `13:49/13:50/13:51/13:52`、
  `summary.tsv` `13:52:52`；三枚 APK sha256 与 `probe-apks.sha256` 逐字相同
  （probe `419514d7…f7bfa` / blank `f93accfe…c9a40` / unhandled `240b4f8a…4e443`）；
  `build/{probe,blank,unhandled}/src/gen/…/ProbeData.java` = `(true,true)/(false,true)/(true,false)`；
  四臂 `sandbox.out` 均 `stage=5-window/attribution=ran_ok/window_hit=1`；关键 PROBE 行与首轮一致
  （fixed 含 `…-PROMPT action=confirm` + `…-PROMPT-CANCEL action=cancel` + `prompt_cancel_null=true`；
  unhandled 零 `js_alert|js_confirm|js_prompt` + `page_finished` + `yes=false&no=false&prompt=null&prompt_cancel_null=true`）。
- `prefix` / `prefix-base` 仍为**软链**，`readlink -f` 指 `device/out/atl-webview-dialogs-20261221/{prefix,prefix-base}`；
  历史目录 `find … -newermt "2026-12-22 13:40:00"` = **0**（我本轮复核前后各查一次均 0）；
  历史目录顶层 `Dec 21 20:29`，前缀目录 `Dec 4 10:36`（未写穿）。
- `git diff` 面：已跟踪改动 12 个全在 `atl/`（MIGRATION/README/TRAJECTORY、patch README + probe Java、
  upstream README+SENT、`atl-func-webview-dialogs-20261221.md` 1 行、`atl-webview-dialogs.sh`、3 个 tools 文件）；
  未跟踪仅 2 份报告 + `phosh/` 2 条（`phosh/drafts/pms-applications-panel-26/SENT.md` 只含 `!418` 内容；
  `phosh/pms/pms-418/reports/pms-mr418-tyrylu-a11y-20261221.md`）→ 与本工单无关。
- 红线面：两份新报告（`atl-p2-fixes-20261222.md`、首轮复核报告）对三词红线命中数均为 **0** ⇒ 提交后
  仍应保持 76/186（本复核报告同口径，正文不出现那三词）。

## 5. Findings

### P0 / P1
无。

### P2

**P2-1｜`atl-p2-fixes-20261222.md` allowlist 基线分解 off-by-one（报告数字，非代码）**

- 位置：`atl/webview/reports/atl-p2-fixes-20261222.md:20-26`（§A.3）「…移除 **10 路径 / −16 hits**（含 **7 篇**已删旧报告…）」。
- 实测（`git show HEAD:atl/scripts/tools/redline-allowlist.tsv` vs 现行文件逐条对拍，Python 脚本）：
  - 旧 44 路径 / 99 hits；新 76 / 186（✔）；新增 42 / +103（✔）；删除 10 路径，**−17 hits**（逐条求和
    `3+1+3+1+1+3+1+1+2+1=17`）；
  - 保留路径 `MIGRATION.md` 2→**3**（+1，旧基线本就少记 1；HEAD 实测 3、工作区 3，本轮 diff 前后均 3）；
  - 删除的旧报告为 **8 篇**（`atl-forge-r96`、`atl-gap-r69`、`atl-native-wrap`、`atl-opensles`、
    `atl-opensles-standalone`、`atl-p0-step5-r45`、`atl-pilinara-r71`、`atl-upstream-queueinput-offset-size`），
    另 2 条 = 过期 `TRAJECTORY.md`（旧 3 hits / 现 0 hits）+ 改名的 `patches-userland/…`；
  - 对账：99 − 17 + 1 + 103 = 186 ✔（报告写法 99 − 16 + 103 = 186，把 MIGRATION +1 与少算的 1 抵消掉了）。
- 影响：仅报告口径；代码/allowlist 本身正确（`--update` 幂等）。
- 最小修法（改字）：把该句改为「移除 10 路径 / **−17 hits**（**8 篇**已删旧报告 + 过期 `TRAJECTORY.md` 条目 +
  改名 `patches-userland/→patches/`）；另有 `MIGRATION.md` 2→3（+1，旧基线本偏小）」。

**P2-2｜首轮 P2-7 的三项加固已改代码但未在 `atl-p2-fixes-20261222.md` 登记**

- 事实：`:564` `# shellcheck disable=SC2086`→`disable=SC2086`、`trajectory-check.py:137-142` 非法 `--today` 友好报错、
  `redline-check.py:26,69-75` 仓外/非 git 树友好报错（rc=2）在**当前工作区确已生效**（§2/§3 实测），
  但该报告全文 125 行未提 `shellcheck`/`--today`/`traceback`（`grep` 仅命中自测表一行 `today=…`）。
- 影响：报告与 diff 不完全对应，后续审计会误以为 P2-7 未动。
- 最小修法：在 §A.3 或 §自测 加一行：「P2-7 加固：恢复 `# shellcheck disable=SC2086`、`trajectory --today`
  非法值友好报错 rc=1、`redline-check` 仓外调用友好报错 rc=2（非 git 树）」。

**P2-3｜`trajectory-check.py --selftest` 在非 git 树仍抛 traceback（可选加固，非阻断）**

- 位置：`atl/scripts/tools/trajectory-check.py:78-79`（`selftest()` 内 `git -C root rev-parse HEAD` 未包 try）。
- 复现：把脚本拷到 `/tmp/rv-atl-rereview/min/atl/scripts/tools/`（无 `.git`），`python3 …/trajectory-check.py --selftest`
  ⇒ `subprocess.CalledProcessError` traceback，rc=1（非友好文字）；主仓/克隆内均正常 rc=0。
- 说明：首轮 P2-7 点的是「`--today` 非法值」与「redline 仓外调用」，两项已修；本条是同类边角、且只在非 git 树触发。
- 最小修法（可选）：`selftest()` 里包 `try/except` → 打 `SELFTEST FAIL: 需要 git 仓库…` 并 return 1；
  或 `--selftest` 无 git 时跳过 `HEAD` 用例。

## 6. 局限 / 未独立复核面

- 四臂证据由 13:49–13:52 的执行产生，而脚本的最后编辑 mtime = 14:24（本轮门/自测/shellcheck 改动）；
  **无法**对「返工前脚本快照」做逐字节 diff（未 commit 无快照）。旁证：① 首轮复核报告对 `verdict_of` 的描述
  （prompt×2、`prompt_cancel_null`、`unhandled` 断言 `jsd==0`+`page_finished`+精确 `js_result`）与当前代码逐条一致；
  ② 用**当前** `verdict_of` 重放四臂真日志 ⇒ 与 `summary.tsv` 逐字一致；③ 四臂真 `sandbox.out` 在新门下仍走
  verdict 路径（§3.1）⇒ 证据与现行判据自洽。
- 未查 GitLab（纪律：不查写、本轮亦未做远端读）；`!379` 只做本地冻结核对（两枚 patch / `MR-DESCRIPTION.md`
  与 HEAD 无 diff）。
- 远端 CI/门禁 receipt 未重验（引首轮复核读数，非本报告实测）；`clang-format` 未再验。

## 7. 最小返工项（可选，清零 3 条 P2）

1. `atl/webview/reports/atl-p2-fixes-20261222.md:20-26`：`−16`→`−17`、`7 篇`→`8 篇`、补 `MIGRATION.md 2→3` 一句（P2-1）。
2. 同报告补一条 P2-7 加固登记（P2-2）。
3. （可选）`trajectory-check.py` `--selftest` 非 git 树友好报错（P2-3）。

## 8. 本轮复核者实际跑过的命令（供复现；均套 `timeout -k`）

```bash
cd <主仓仓根>
python3 atl/scripts/tools/trajectory-check.py                      # rc=0
python3 atl/scripts/tools/trajectory-check.py --selftest            # rc=0
python3 atl/scripts/tools/redline-check.py                          # rc=0, 76 files / 186 hits
bash atl/webview/scripts/atl-webview-dialogs.sh --self-test                 # rc=0, 68/68
bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test        # rc=0, 32/32
bash atl/webview/scripts/atl-webview-dialogs.sh --run                       # rc=2（P2-4 护栏，不动历史目录）
bash atl/webview/scripts/atl-webview-dialogs.sh --run -o /tmp/showcase-out  # 过护栏（rc=2 仅缺 APK，预期）
ATL_DIALOG_OUT=/tmp/rv-atl-rereview/envout bash atl/webview/scripts/atl-webview-dialogs.sh --run  # 过护栏
find device/out/atl-webview-dialogs-20261221 -newermt "2026-12-22 13:40:00" | wc -l          # 0
sha256sum device/out/atl-webview-dialogs-p2-20261222/*.apk                                    # 与 probe-apks.sha256 一致
git diff --name-only -- atl/webview/patches/atl-webview-dialogs-20261221/upstream/                    # 仅 README.md/SENT.md
# 仓外（/tmp/rv-atl-rereview）：
git clone -q --no-hardlinks <主仓> repo && git diff -- atl | git -C repo apply                  # 干净 clone 68/68 rc=0
#   clone 内 redline-check.py --update ⇒ 与现行 allowlist diff 空
#   最小树 min/ 仅放 atl-webview-dialogs.sh ⇒ 68/68 rc=0
#   gate mock：真四臂日志 + 真/合成 sandbox.out 14 例 ⇒ 见 §3.1
#   shellcheck -S warning 对 HEAD 版 vs 工作区版 ⇒ 同 2 条既有 warning，无新增
```
