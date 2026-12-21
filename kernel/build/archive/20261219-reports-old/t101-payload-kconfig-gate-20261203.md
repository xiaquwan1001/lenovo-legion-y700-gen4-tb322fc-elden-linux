# T101：payload 拷进树的 `.c` 有没有人编译它 —— 检测器口径与 §44 门接线（2026-12-03）

## 0. 事故一句话

LTS 7.2.15 重放的 payload 把 `drivers/gpu/drm/panel/panel-novatek-nt36536.c` 拷进了树，但同目录
`Kconfig`/`Makefile` 没登记、`debian/config/arm64/config.elden` 也没开 ⇒ **这个驱动从未被编译**
（编译期零报错）⇒ 运行期面板 bridge 恒 `-ENODEV` ⇒ `dsi_dev_probe()` 走「DSI 端口没接就不算失败」
分支（`return 0` 且不 `component_add`）⇒ DPU 主控 `master has incomplete components` ⇒ **整机无 `card0`**；
**花了两轮上机才定位**（第一轮怀疑 PHY/DP，是错的）。事故全链与修法 = `TASKS/next/T101.md`。

## 1. 被委托的检测器与判据本体

| 件 | 角色 |
|---|---|
| `scripts/payload-kconfig-coverage.py` | 检测器（判据本体）。`--check <tree> --base <git-ref> [--at <ref>]` |
| `scripts/doctor/44-payload-kconfig.py` | check-doctor §44 子门（把检测器的 rc 翻译成 `[ok]/[FAIL]/[warn]` + 反作弊） |
| `scripts/check-doctor.sh` | 接线（第 77 行 `ALL="… 44-payload-kconfig.py"`；FAST 档不含） |

判据：**payload 带进树的每个 `*.c`，其 basename 必须出现在同目录 `Makefile` 的某个 `.o` 里**
（`obj-$(CONFIG_…) += name.o` 一类，注释行不算）。找不到 = 这个文件永远不会进编译图。

子门 A 面（全静态，零 ssh）：

- **A1** 检测器存在且 `--selftest` rc=0（被委托件自带 6 条反作弊：抓到未登记 `.c` / 已登记不报 /
  `foo-y` 多目标也算登记 / Makefile 注释行不算登记 / baseline 带理由可读 / baseline 缺理由必拒）。
- **A2** 主判据：`--check build/replay-20261129/pristine-7.2.15 --base v7.2.15-base`
  ⇒ rc=0 绿；**rc=1 逐条 FAIL 并列出文件路径**；树不在机 ⇒ `[warn] SKIP 树不在机（不判 PASS）`、rc=0
  （诚实口径同 §36/§43）；rc=2 ⇒ FAIL（**取不到判据 ≠ 无事**）。
- **A3** 接线：`check-doctor.sh` 的 `ALL` 含本文件、`FAST` 不含（与 §43 的 A1 同口径；两条都各有负向用例）。
- **A4** 版本身份钉点（判别力证明）：事故负面对照提交 `cc189448e`（拷入面板驱动、尚未登记）若仍在树里，
  跑 `--at cc189448e` **必须 rc=1 且输出含 `panel-novatek-nt36536.c`**。它变绿 = 检测器被改弱或 base ref 漂了
  ⇒ FAIL（比事故本身更糟）；提交已不在树里 ⇒ `[warn] SKIP`（历史重写不是回归，故不判 FAIL 也不判 PASS）。
- **A5** 本报告存在且 `TASKS/next/T101.md` 有指针行（判据不能只活在 `reports/` 里成孤儿）。

## 2. 假红边界：为什么必须带 `--base`

**整树扫描不可用**。2026-12-03 实测同一棵树、同一份检测器：

| 口径 | 扫描量 | 未登记 | 结论 |
|---|---|---|---|
| 整树（不带 `--base`） | 3361 目录 / 36887 个 `.c` | **6762** | 恒红、零判别力 |
| 整树、`--only drivers/gpu/drm/amd` | 275 目录 / 1095 个 `.c` | **355** | 全在上游 `#include` 型目录 |
| `--base v7.2.15-base`（**本门口径**） | 6 目录 / 9 个 `.c` | 0（HEAD）/ 1（`cc189448e`） | 可用 |

上游大量 `.c` 是**被 `#include` 的文件**（amd `dc/hubbub/dcn*/`、dml/dcn*/ 那类：目录里根本没有 `Makefile`，
符号从上一级 `Makefile` 引用的聚合件里展开），按「同目录必须有同名 `.o`」判必然红。所以本门的口径是
**只查相对 base 新增的文件**（= payload 真正带入的 9 个 `.c`），并且：

- `--base` 是**口径而非可选项**：子门里缺 base ref 直接 FAIL，不许悄悄降级成整树扫描；
- 相对 base **之前就存在**的上游件不在判据范围内 —— 子门 `--selftest` 有一条专门盯这条边界
  （夹具里放一个基线起就未登记的 `legacy.c`，断言它**不被抓到**）；
- 若将来确实需要放行某个 payload 新件（例如只做头文件用的 `.c`），走检测器的 `--baseline <file>`：
  **一行一个相对路径 + 必须写理由**，缺理由直接拒（防「静默白名单」）。当前 baseline 为空。

另一处边界（反向：检测器**不**保证的事）：登记名同义改写（如 `obj-$(X) += foo-$(V).o` 而文件名是 `foo.c`
之外的拼法）会被判「已登记」；检测器只看 basename 是否出现，不展开 kbuild 变量。**它只保证「有登记」，
不保证「CONFIG 真被打开」** —— `config.elden` 那一半仍在编译期才暴露，本次事故两处缺口（缺登记 + 缺 config）
只有前者能被静态抓到。

## 3. 两态实测读数

命令与真实输出（2026-12-03，本机，树 = `build/replay-20261129/pristine-7.2.15`，base = `v7.2.15-base`）：

```
$ python3 scripts/payload-kconfig-coverage.py --check build/replay-20261129/pristine-7.2.15 --base v7.2.15-base --at cc189448e
  扫描：6 个目录 / 9 个 .c（v7.2.15-base..cc189448e 新增）
  未登记：1（其中豁免 0）
  [FAIL] drivers/gpu/drm/panel/panel-novatek-nt36536.c  ← cc189448e:drivers/gpu/drm/panel/Makefile 里找不到同名 .o 登记
结论：FAIL                                              → rc=1   ← 抓到谁：panel-novatek-nt36536.c

$ python3 scripts/payload-kconfig-coverage.py --check build/replay-20261129/pristine-7.2.15 --base v7.2.15-base   # HEAD = ea73ed5609cf（已修）
  扫描：6 个目录 / 9 个 .c（v7.2.15-base..HEAD 新增）
  未登记：0（其中豁免 0）
结论：OK（每个 .c 都有编译登记）                          → rc=0
```

即 **红态 rc=1（点名 `panel-novatek-nt36536.c`）/ 绿态 rc=0**，两态都在真树上复跑过；
子门把红态翻译成一并列出文件名的 `[FAIL]`，把绿态翻译成 `[ok]`。
修法的提交 = 7.2.15 树 `ea73ed5609cf`（`panel: register DRM_PANEL_NOVATEK_NT36536 (Kconfig/Makefile/config)`）。

## 4. 门接线与档位（实测墙钟）

接线行：`scripts/check-doctor.sh` 第 77 行（`ALL="… 43-desktop-baseline.py 44-payload-kconfig.py"`）；
`FAST`（第 110 行）不含本文件；`--list` 读数 = `44-payload-kconfig.py full`。

**只进 ALL、不进 FAST** —— 理由是**依赖形状**而不是墙钟：

- 实测墙钟（本机，3 次）：子门整跑 **0.43–0.45 s**；`--no-selftest` 0.16–0.17 s；`--selftest` 0.27 s；
  被委托件单跑 **0.07 s**（`--base` 口径）/ 0.24 s（整树，本门不走）。
  FAST 档现基线总墙钟 2.96–3.11 s、单门最大 3.6 s，预算 = 单门 5 s / 总 6 s ⇒ **加进来不会破预算**。
- 不放 FAST 的真实原因：① 它要 `git diff`/`git show` 读 `build/`（gitignored、可再生）下的一棵树，
  放进 pre-commit 档等于让 commit 依赖一棵不在版本控制下的树，且在无树机器上每次 commit 多一条恒 SKIP 噪声；
  ② 成本随 payload 提交数增长（`git diff --name-only` + 每目录一次 `git show`），不是常数上界；
  ③ 与 §43 同档次（§43 因需 ssh 只进全量）⇒ 判据的「重件只进全量」分档口径保持一致。
- 若要移档：连同子门头注「分档」与本节一起改，否则子门 A3 的 FAST 用例（`--selftest` 第 16 条）会红。

`bash scripts/check-doctor.sh --only 44`（本轮实测，报告 A 面 5 行）：

```
== 44. payload .c 编译登记门（T101：拷进树 ≠ 被编译；无登记 ⇒ 静默 -ENODEV） ==（0.430s）
  [ok]   scripts/check-doctor.sh 已接线：ALL 含 44-payload-kconfig.py、FAST 不含（需要扫 payload 树 ⇒ 只进全量，口径同 §43）
  [ok]   scripts/payload-kconfig-coverage.py --selftest rc=0（反作弊 6 条全过）
  [ok]   build/replay-20261129/pristine-7.2.15（v7.2.15-base..HEAD 新增件）每个 .c 都有同目录 Makefile 的 .o 登记 ⇒ rc=0
  [ok]   钉点复跑：--base v7.2.15-base --at cc189448e ⇒ rc=1 且点名 panel-novatek-nt36536.c（检测器判别力在）
  [ok]   报告在，且 TASKS/next/T101.md 有指针          ← 本报告落盘后的读数（落盘前这行是 [FAIL] 缺报告）
  … 反作弊自检通过（16/16）
== 汇总: FAIL=0  WARN=0  墙钟=0.431s ==
```

★写这条时踩过一次自己的坑（已修，记下以免重跑）：初版内联反作弊把夹具自己的
「`扫描：1 个目录 / 1 个 .c`」统计行当成未知输出⇒往全量 doctor 吐一条无意义 `[warn]`；
现在只留 `SELFTEST …` 判定行并压成单行 ⇒ 本门在全量档 **FAIL=0 / WARN=0**（恒响的告警等于没告警）。

`bash scripts/check-doctor.sh --fast`（接线后实测，本门不在 FAST）：

```
== 汇总: FAIL=0  WARN=3  墙钟=2.955s（预算：单门 5s / 总 6s，只 WARN） ==
```

3 条 WARN 归类（**均非本门产生**，本门 fast 档不跑、全量档 WARN=0）：

| WARN | 归类 |
|---|---|
| HISTORY/days 落后 HEAD | 存量：跑 `scripts/gen-history.sh` 即消（本 lane 不重跑他人线的 HISTORY） |
| `wt/t84-rotation-suggest` 表落后（主线线性前进，非漂移） | 存量：§38 自己写明「待重审、非漂移」 |
| 订阅台账 1 个列表 unknown（`coresight@lists.linaro.org`） | 存量：§39 的「判据未核」提醒，per-list 判据缺件 |

另：本轮开始时 fast 档曾有一条 §8f 粗筛 WARN（`archive/20261219-reports-old/t82-sound-iommu-analysis-20261203.md` 无人引用），
属于别的 lane 的落盘件，后续提交已自行消（真值以 §33 为准，本轮 `--check` = 0 孤儿）。

## 5. 反作弊（`--selftest`：16 条断言，全过）

夹具 = `/tmp` 里现造的假 payload git 仓（`git init` + 基线提交 + 「拷进未登记 `.c`」的 payload 提交
+ 补登记的修复提交），**零写仓、不碰 `build/`**：

1. 基线（无未登记新增）⇒ 检测器 rc=0；
2. payload 拷入未登记 `.c` ⇒ rc=1；
3. 且逐条点名 `drivers/demo/forgotten.c`；
4. **口径边界**：基线里就未登记的 `legacy.c` 不被 `--base` 抓到；
5. 补上 Makefile 登记 ⇒ rc=0（红→绿两态都实测 ⇒ 证明不是恒红死门，修法有效）；
6. 树缺失：检测器 rc=2（契约值）；
7. 树缺失：本门 ⇒ 诚实 SKIP（warn、FAIL=0），**不是 PASS**；
8. 检测器桩件不存在 ⇒ FAIL 不静默 —— 顺带钉住一个坑：`python3 <不存在的件>` 的退出码是 **2**，
   与检测器的「用法/树坏」契约值 2 撞车，会被错翻成「base ref 坏」，故本门先查文件在不在；
9. A2 rc=1 ⇒ 本门逐条 FAIL 且列出文件名；
10. A2 rc=0 ⇒ 本门判 ok（FAIL=0/WARN=0）；
11. A2 rc=2（base ref 坏）⇒ FAIL（不许当无事）；
12. A4 钉点被抓到 ⇒ ok（判别力在）；
13. A4 钉点变绿 ⇒ FAIL（检测器被改弱 / base 漂了）；
14. A4 钉点提交不在树里 ⇒ WARN SKIP（不判 FAIL/PASS）；
15. A3 副本 `ALL` 不含本门 ⇒ FAIL（门写了没人跑 = 没有门）；
16. A3 副本 `FAST` 含本门 ⇒ FAIL（移档必须连同头注一起改）。

## 6. 边界与后续（不在本门范围内的事）

- **只在有 payload 树的机器上有效**：无树 ⇒ A2/A4 走诚实 SKIP。全量 doctor 在别的机器上跑时，
  这条 SKIP 行就是「本判据未核」的显式记录。
- **换 LTS 重放世代要改常量**：子门头部的 `TREE_REL` / `BASE_REF` / `PIN_REF` / `PIN_FILE` 四行
  （钉点提交在新世代会自然消失 ⇒ 走 warn SKIP，不会假红）。
- **`config.elden` 那一半没被抓**：见 §2 末段。要抓「登记了但 CONFIG 没开」需要解析 debian 配置片段
  与 `Makefile` 符号做交集 = 另一个判据（建议后续按同一形状立 §45，检测器复用本件），本轮不扩范围。
- 上游化视角：这是「payload 重放」这类**多世代移植**的通用失效形态（拷源码 ≠ 接进 kbuild）。
  检测器与口径都是设备无关的（不写死产品名以外的特例），若要提给别的 LTS 移植项目可直接复用。
