# 门 `scripts/doctor/45-user-display-leak.py` — 「测试窗口弹到用户 `:0` 桌面」的机检门（2026-12-04）

- **对应事故** = `PITFALLS/sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md`（#833）；纪律来源 = 全局规则 16（唯一入口 `vscreen`，禁在用户 `:0` 建可见窗口）。
- **本轮 = 第九轮 lane F / L1（worker）**；产物只有四件：门本体、两份夹具 + 夹具 README、`check-doctor.sh` 的 `ALL=`/`FAST=` 两个 token、本报告。
- **零外发、零设备**（全程无 ssh/adb/fastboot；未碰 lane C 的 `scripts/atl-run.sh`、lane A 的 `reports/d10-*`/`reports/bot-review-*`/`versions/bot-review-handled.tsv`、`TASKS/*`、`patches/**`）。
- 判据设计口径 = 技能 `acceptance-gate-design`（三态退出码 / 诚实 SKIP / 每条 FAIL 自带修复指针 / 门自己要自测）+ `criterion-self-proof`（阴性控制、不可判必须显式、允许清单为空 = 反假绿红线）。

## 1. 一句话结论

`vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY <cmd>` 是**唯一**被两层同时放行的形状；
其余任何「本项目工具链的 GUI 客户端连在 `wayland-0` / `:0` 上」的运行时现场，或任何仓内裸跑命令行，都会让 `check-doctor` 变红。
`--selftest` = **17/17 绿**；真树（564 个语料文件）**红 0**；`--only 45` **rc=0**。

## 2. 判据表

### A 运行时层（只读 `/proc`；判定只看两件事：宿主会话 socket + 判决 provenance）

| 条 | 判据 | 三态 | 现场理由 |
|---|---|---|---|
| **A1 触发面** | env `WAYLAND_DISPLAY=wayland-0` **或** `DISPLAY=:0` | — | #833 现场读数就是这两个值；`vscreen` 每 profile 用独立 `XDG_RUNTIME_DIR`（`/tmp/vscreen/<p>/run`，其下独立 `wayland-N`）+ 独立 Xwayland `:N`（现查 `lob-remake` = `:3`、`limbus` = `:2`）⇒ 天然对不上 |
| **A1 provenance ②** | `ANDROID_DATA` / `ANDROID_APP_DATA_DIR` / `ANDROID_ROOT` 落在仓库或 `~/.local/atl-*` | 命中 ⇒ FAIL | ATL harness 必设（#833 现场探针显式写了前两条）；用户桌面进程不会有 |
| **A1 provenance ②b** | `HOME` / `XDG_RUNTIME_DIR` 被**显式改到**项目 / `/tmp/vscreen`（≠ 真实家目录、≠ `/run/user/1000`） | 命中 ⇒ FAIL | 等真实家目录 = 用户自己会话的形状 ⇒ 不算；否则**全桌面的 GUI 都会被判决**（假红 → 门被关掉） |
| **A1 provenance ③** | `exe` 在 `~/.local/atl-*`；或 `argv[0]` 含项目产物路径（`…/y700-elden/out|build/…`、`~/.local/atl-*/…`） | 命中 ⇒ FAIL | ATL 是自编件、装在 `~/.local/atl-<日期>`；exe 一条最硬，但对脚本类客户端无用（`/bin/sh` 的 exe 恒 = dash）⇒ 加 argv0 形状 |
| **A1 provenance ④** | `argv[0]` **就是**本项目会建窗的二进制（含 `<目录>/bin/android-translation-layer`、`wine`、`weston` …） | 命中 ⇒ FAIL | 只看 argv0，**不看参数**：`bash -c 'grim …'` 这类探测命令的 argv0 是 shell ⇒ 不算 GUI 客户端（否则每条设备侧截图命令都变红） |
| **A1 报表证据** | `cwd` 是否在仓库内 | **不判决**，只打印 | 见 §3（★ 实测推翻任务书的那一条） |
| **A1 排除** | comm ∈ `mutter`/`gnome-shell`/`Xwayland*`/`sway`/`phoc`/`phosh`… ；门自己的祖先；cmdline 含本门文件名 | 排除并**计数** | 宿主会话自身**本该**拥有 `:0`；祖先与本门反例现场不能当泄漏 |
| **A1 判定** | 有命中 ⇒ 逐条 FAIL；`scanned>0` 且无命中 ⇒ ok；`scanned=0` ⇒ `[warn] SKIP 不可判`（rc=0，**不判 PASS**） | 会绿 / 会红 / 不可判 | 「/proc 空转 = 什么也没验」，不许折成 PASS |
| **A2 反向观测** | `VSCREEN_PROFILE` 已设（= 已在虚拟屏里）却仍带 `WAYLAND_DISPLAY=wayland-0` | **只 WARN** | 合成器把自己 socket 名 export 给子进程，`vscreen exec` 里 `unset` 过也会被继承回来（现查：limbus 屏里的 `wlinput` 带 `wayland-1`，同理用户屏里的进程会带 `wayland-0`）⇒ 现状拦不住，先立观测，见 §5 |

### B 静态层（只读仓内文本；语料 = 任务书指定的四类）

| 条 | 判据 | 三态 |
|---|---|---|
| **B1 语料** | `scripts/**/*.sh`、`scripts/**/*.py`、`.pi/skills/**/SKILL.md`、`.pi/plans/**/*.md`（现查 **564** 个文件）；空语料 ⇒ `[warn] SKIP 不可判` | 会绿 / **不可判** |
| **B2 token `atl`** | `<前缀>/bin/android-translation-layer`（`$VAR/`、`"…"`、`out|build/…` 三种前缀都算） | 会红 |
| **B2 token `hostbin`** | **命令位**上的桌面二进制（行首 / `;` `&` `|` `(` / 反引号 / shell 关键字之后；允许可选 `VAR=值` 前缀与可选路径前缀）：`android-translation-layer`、`weston`、`cage`、`Xvfb`、`Xephyr`、`wine`、`wine64`、`winetricks`、`wlfreerdp`、`gnome-control-center`、`gtk4-demo*`、`gtk3-widget-factory`、`gtk-launch`、`grim`、`slurp`、`wayland-info`、`xdpyinfo`、`wlr-randr`、`wtype`、`ydotool` | 会红 |
| **B2 token `apk`** | **带路径**的 `*.apk`（apk 运行器的参数形状） | 会红 |
| **B2 非命令行** | 行首 `#`/`//`/`*`/`<!--`/`>`/`\|`（注释、docstring、markdown 引用块与表格行）不判定；hostbin 命中但整行含中文散文标点（`。；！？」（）`）⇒ 计入「散文行」 | 抑制并计数 |
| **B3 抑制顺序** | ① 行内注记 `# display-leak-ok: <理由>`（**必须在命中行行尾**；缺理由 ⇒ 自身成一条红）→ ② 同行 ±3 行有 `vscreen`/`env -u WAYLAND_DISPLAY`/`unset WAYLAND_DISPLAY`/`xvfb-run` → ③ 文件级非宿主（ssh/adb/device-ctl/dpkg/zipfile/aapt2/meson/pidof/`phoc.ini`/`DSI-1`… 或头 6 KB、路径自报 `在设备上`/`设备侧`/`TB322FC`）→ ④ 文件级隔离声明 | 全部计数，不静默放过 |
| **B4 允许清单** | `ALLOW` 常量 4 条（下表）；清单为空 ⇒ FAIL | 反假绿红线 |

### 允许清单（4 条，逐条理由；`C3` 会检查「每条必须有理由」）

| 条目 | 理由 |
|---|---|
| `scripts/doctor/45-user-display-leak.py` | 本门自身：判据常量与反例字面量必然含裸跑形状（技能 `criterion-self-proof` 的元风险：检查器扫到自己 = 恒红死门） |
| `scripts/tests/fixtures/display-leak/` | 本门夹具：一红一绿是**造出来**的反例（README 里也写了命令），只该被 `--selftest` / 复核读到 |
| `scripts/doctor/22-desktop-chain.py` | §22 只做 PKGS/链件静态对账（不 exec 任何 GUI 件），`phoc`/`phosh` 只在包名清单与桩数据里 |
| `scripts/doctor/43-desktop-baseline.py` | §43 设备侧桩数据含 `phosh-osk-stevia` 绝对路径字符串（只读判据，不在宿主建窗） |

> 注：任务书原文把 `scripts/gate-user-display-leak*` 也列为允许对象 —— 本仓没有该件（门就是 `scripts/doctor/45-…`，已由第 1 条覆盖），故未凭空登记。

### C 接线层

C1 `ALL` 含本门（缺 ⇒ FAIL）｜C2 `FAST` 含本门（缺 ⇒ WARN）｜C3 允许清单逐条有理由且非空｜C4 `~/bin/vscreen` 在机（缺 ⇒ WARN）｜C5 本报告在（缺 ⇒ FAIL）｜C6 #833 正文在（缺 ⇒ WARN）。

## 3. ★ 判据标定：一处**实测推翻任务书**的口径修正（必须留档）

任务书给 A 层的 provenance 排序是「① `cwd` 在仓库内（可信度最高）② env 指向 `~/y700-elden`/`~/.local/atl-*` ③ exe 在产物区」。
**① 在本机不成立**，现查证据：

```
$ python3 scripts/doctor/45-user-display-leak.py --no-selftest     # ① 参与判决的第一版，本机第一轮
  [FAIL] A1 泄漏：pid=1898568 exe=…/fnm/…/bin/node cwd=/home/xuqianhui/y700-elden env{WAYLAND_DISPLAY=wayland-0 DISPLAY=:0} provenance=①cwd 在仓库内
  [FAIL] A1 泄漏：pid=3323519 exe=/usr/bin/bash     cwd=/home/xuqianhui/y700-elden env{WAYLAND_DISPLAY=wayland-0 DISPLAY=:0} provenance=①cwd 在仓库内
  …（同一轮共 30 条，含 limbus-auto / lobcorp-remake-rs 的 harness）
```

根因：**shell 自己就继承用户图形会话的 env**（pi 跑在 `wayland-0`/`:0` 里，`rules` 亦记 #105 同族问题）⇒
「cwd 在仓库内 + `wayland-0` + `:0`」是**pi 与其每条 bash/timeout/python3 的默认形状**，而不是 GUI 客户端的形状。
把它当判决 provenance ⇒ `check-doctor --fast` 恒红 ⇒ 门在第一轮就被关掉（比没门更糟）。

处理：**① 降级为报表证据**（仍在 `cwd=` 字段打印，复核时用来判断这条命中大概是谁起的），
判决只用 ②/②b/③/④。同一轮另两处随之收窄（否则同样恒红）：

- `exe 在项目树内` **不算** provenance：`limbus-auto/tools/headless/wlinput` 连的是 limbus 自己的 `wayland-1`，
  只因继承了 `DISPLAY=:0` 而被 ③ 抓走（假红）。`exe` 只认 `~/.local/atl-*`。
- provenance ④ **只看 argv0**，不扫整条 argv：否则仓内/运行中的 `bash -c 'grim …'`、
  `pgrep -x weston` 这类探测命令全算「GUI 客户端」。

**B 层同样做了标定**（同一套正则、同一棵语料树；这条决定了门是「会红」还是「会响到被关掉」）：

| 语料 | 结果 |
|---|---|
| 真树 564 个文件（允许清单生效 + 文件级抑制生效） | **红 0** |
| 21 个曾被误报的件复制到 /tmp 树、**剥掉 `ssh`/`pidof`/`DSI-1`/`phoc.ini` 等文件级标志**（= 模拟「非宿主」判据失效） | **红 1**：`scale.sh:13 wlr-randr --output DSI-1 --scale "$V"` |
| 同上去掉**整文件级**抑制（只留 ±3 行） | 红 9：`android-assets-extract-*.py` 的 `"framework-res.apk"` 常量、`gesture-apk-flows-selftest.sh` 的 `$TMP/fixture/big.apk` 等 —— 全是「apk 常量/夹具路径」而非建窗命令 ⇒ 文件级「非宿主会话」抑制存在的理由 |
| 早期版本把 `phoc`/`phosh`/`foot` 放进判决 token | 红 15+（`.pi/skills/upstream-pr-etiquette/SKILL.md` 里 `` `phoc!829` `` 这类上游引用、`blankspy.sh` 的 `phoc=$php` 取值、`wd-ctl.sh` 的 `pidof phosh`）⇒ **已从判决集合移除**，并在 `WINDOW_BINS` 注释里写明理由 |

复现命令（复核方直接跑）：

```sh
python3 scripts/doctor/45-user-display-leak.py --selftest        # 17/17（含 ①③⑧⑨⑩ 的判别力用例）
python3 scripts/doctor/45-user-display-leak.py --dump-red        # 报表：B 层所有 token 命中（含被抑制的与抑制原因）
A1_SKIP_SCAN=1 python3 scripts/doctor/45-user-display-leak.py --runtime   # A1「不可判」态
```

## 4. 三态实测（每条附原始输出）

### A1 会红（阳性对照：#833 现场形状 —— argv0 = ATL 绝对路径 + `ANDROID_DATA` 指向仓库 `out/`）

```
$ setsid env -i WAYLAND_DISPLAY=wayland-0 DISPLAY=:0 /tmp/fake-atl-probe.sh &     # exec -a "$HOME/.local/atl-20261204/bin/android-translation-layer" … sleep 45
$ python3 scripts/doctor/45-user-display-leak.py --runtime | head -1
  [FAIL] A1 泄漏：pid=4046491 exe=/usr/lib/cargo/bin/coreutils/sleep cwd=/home/xuqianhui/y700-elden env{WAYLAND_DISPLAY=wayland-0 DISPLAY=:0} provenance=②ANDROID_DATA=/home/xuqianhui/y700-elden/out/atl-fake（ATL harness 变量指向项目路径） ⇒ 本项目工具链的 GUI 客户端连在用户会话上；改跑 `vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY <cmd>`
```

同一形状的第二条独立阳性对照（只有 provenance ④，argv0 = `<ATL 前缀>/bin/android-translation-layer`、无 `ANDROID_DATA`）：

```
  SELFTEST ok   ⑫A1 正例（WAYLAND_DISPLAY=wayland-0 + argv0=<ATL 前缀>/bin/android-translation-layer）⇒ 红：
                pid=4029244 provenance=['④argv0 是本项目建窗二进制(/…/atl-selftest/bin/android-translation-layer)']
  SELFTEST ok   ⑭A1 DISPLAY=:0（无 WAYLAND_DISPLAY）⇒ 仍命中：pid=4029244 env={'WAYLAND_DISPLAY': '', 'DISPLAY': ':0'}
```

### A1 会绿（阴性对照 ×2：虚拟屏隔离形状 / 用户自己的客户端形状）

```
# 夹具 1：env -i XDG_RUNTIME_DIR=/tmp/vscreen/lob-remake/run DISPLAY=:3 VSCREEN_PROFILE=lob-remake argv0=…/android-translation-layer
# 夹具 2：env -i WAYLAND_DISPLAY=wayland-0 DISPLAY=:0 argv0=sleep（HOME = 真实家目录 = 用户自己的客户端形状）
$ python3 scripts/doctor/45-user-display-leak.py --runtime | head -1
  [ok]   A1 无泄漏：172 个可读进程（排除：宿主会话/无判决 provenance=93、非本用户=448），墙钟 0.012s
（同一时刻真桌面在跑：mutter / gnome-shell / Xwayland 全部在 `wayland-0`+`:0` 上 ⇒ 一条都不命中 = 阴性控制成立）
```

自检里的第 3 条阴性控制（同 env、argv 无项目形状 ⇒ 不命中，证明 provenance 不是装饰）：

```
  SELFTEST ok   ⑬A1 阴性控制（同 env，argv 无项目形状、HOME=真实家目录）⇒ 不命中：provenance 判别力在
```

### A1 不可判（`/proc` 读不到本用户进程 ⇒ SKIP，不判 PASS）

A 层可实测（`A1_SKIP_SCAN=1` 把「所有 environ 都读不到」这个分支强制走一遍；判据本身不变，
自检第 ⑯ 条就是用这条通道，正常跑绝不要设）：

```
$ A1_SKIP_SCAN=1 python3 scripts/doctor/45-user-display-leak.py --runtime ; echo rc=$?
  [warn] A1 SKIP 不可判：/proc 读不到任何本用户进程的 environ（blocked=642）⇒ 不判 PASS（空转 ≠ 通过）
rc=0        # 不可判 ≠ 通过：rc=0 但打 [warn]，check-doctor 计入 WARN
```

B 层的同类用例（同一条「空输入 ≠ 通过」纪律）：

```
$ python3 scripts/doctor/45-user-display-leak.py --static --root /tmp/gate45-empty
  [warn] B1 SKIP 不可判：语料为空（root=/tmp/gate45-empty，模式 scripts/*.sh, scripts/**/*.sh, scripts/**/*.py, .pi/skills/**/SKILL.md, .pi/plans/**/*.md）⇒ 一条都没扫到 ≠ 全都干净
rc=0        # 诚实 SKIP：rc=0 但打印 [warn]，check-doctor 会把它计入 WARN
```

### B2 会红 / 会绿（一对夹具，只差「隔离那两行」）

```
$ tail -3 scripts/tests/fixtures/display-leak/fixture-bare.sh > /tmp/gate45-demo/scripts/bare.sh      # 剥掉头注释（注释行不判定，见 B2）
$ tail -4 scripts/tests/fixtures/display-leak/fixture-wrapped.sh > /tmp/gate45-demo/scripts/wrapped.sh
$ python3 scripts/doctor/45-user-display-leak.py --static --root /tmp/gate45-demo
  [FAIL] B2 裸跑建窗命令：scripts/bare.sh:3 [atl=$ATL_PREFIX/bin/android-translation-layer] 同行 ±3 行无 vscreen/env -u/unset/xvfb-run ⇒ timeout -k 5 40 "$ATL_PREFIX/bin/android-translation-layer" "$APK"（隔离：`vscreen exec <profile> -- …`，或在**该行尾**加 `# display-leak-ok: <理由>`）
  [info] B 统计：语料 2 文件 / 允许清单 0 / ±3行已隔离 1 / 非宿主会话 0 / 文件级隔离 0 / 散文行 0 / 行内注记 0 / 红 1
rc=1
```

### B3 允许清单 / 行内注记的「不许静默放过」

```
$ python3 scripts/doctor/45-user-display-leak.py --static | head -1
  [ok]   B1–B2 无裸跑建窗命令：语料 564 文件（允许清单 5、±3行已隔离 0、非宿主会话 44、文件级隔离 1、散文行 1、行内注记 0）
# 注记带理由 ⇒ 放行并逐条打印成 `[info] B3 SKIP（行内注记，计入统计）…`；
# 注记缺理由（`display-leak-ok:` 后面什么都没有）⇒ 不放行且**自身**成一条红：
  SELFTEST ok   ⑤B3 `# display-leak-ok: 理由` ⇒ 放行且计入 SKIP 统计：注记 1 条
  SELFTEST ok   ⑥B3 注记缺理由 ⇒ 不放行且自身成红
```

## 5. 已知盲区（诚实登记，别当已覆盖）

1. **`Xwayland :2` / `wayland-1` 这类「非宿主但仍是可见屏」的会话不在触发面**。`USER_WAYLAND={wayland-0}`、`USER_X11={:0}` 是**精确值**匹配（#833 的现场值），所以：limbus 的 `wayland-1`、`vscreen` 的 `:2`/`:3` 一律不算泄漏。代价 = 若有人新开一块**常驻可见屏**（例如又起一个 `Xwayland :0` 之外的用户可见 display），本门看不见。规避 = `vscreen residue --strict` 与 `vscreen orphans`（那两个已有自己的孤儿/陈迹判据）。
2. **非本项目 + 非白名单 comm 的 GUI 客户端不算泄漏**：判决必须有 provenance ②/②b③/④。`nautilus`、`ptyxis`、`Bettbox` 这类用户 app 即使连着 `wayland-0` 也只被计数为「无判决 provenance」（本轮现查：93–124 条）。⇒ 「用户在 `:0` 上开窗口」永远不红（这是设计意图，不是漏）。
3. **`/proc/<pid>/environ` 权限**：非本用户进程（root 侧 448 个）一律读不到 ⇒ 计入 `blocked`；`blocked` 大不影响判定，但**若本用户进程一格都读不到 ⇒ A1 走 SKIP 而非 PASS**。
4. **A 层只看 env，不看连接**：真正的「连在哪块屏」要去问 wayland/X server。反例形状 = 进程自己 `setenv` 后连别的 socket（例如显式 `wl_display_connect("/run/user/1000/wayland-0")` 而 env 里没有该变量）⇒ 本门漏。补法（未做）= `ss -xp` / socket inode 反查，属后续件。
5. **A2 目前只 WARN**：`vscreen exec` 只 `unset WAYLAND_DISPLAY` + `export DISPLAY=<profile 屏>`，但合成器会把自己 socket 名（`wayland-0`）export 给子进程 ⇒ 「已在 vscreen 里却仍带 `wayland-0`」的形状现在拦不住。**升级条件**（等 lane C 收口）= `scripts/atl-run.sh` 的内层断言（该件已在做 `WAYLAND_DISPLAY` 必须为空的 REFUSE）落地为 `unset` 且**不再被继承**，届时把 A2 从 `warnf` 改 `bad`。本轮**没改** `atl-run.sh`（lane C 在飞，禁改）。
6. **B 层是正则不是 shell 解析**：跨行拼接（`\` 续行超过 3 行）与变量间接（`BIN=grim; $BIN x`）会漏；`phoc`/`phosh`/`foot` 已从判决 token 移除（§3），所以**在宿主机上**裸跑 `foot`/`phoc` 的命令行 B 层不判 —— A 层仍会抓（若它真的跑起来并连上 `wayland-0`）。
7. **B 层语料不含 `PITFALLS/**`、`TASKS/**`、`reports/**`**（任务书指定的四类语料）⇒ 文档正文里的示例命令不判（#833 正文自己写了 5 处 `android-translation-layer` 与 3 个 `.apk` 名字，若进语料会恒红）。

## 6. 墙钟与接线（改前 / 改后现查）

| 项 | 读数 |
|---|---|
| A 层本体（全机 `/proc` 扫描，170–210 个可读进程） | **0.012–0.032 s** |
| B 层本体（564 文件） | 0.83–0.87 s |
| `--no-selftest`（A+B+C 判定段） | **0.87 s** |
| `--selftest`（17 条断言，含 4 个真进程夹具） | **2.05–2.3 s** |
| 门总墙钟（判定段 + 反作弊，= doctor 里的单门耗时） | **3.0–4.4 s**（同机并发负载下抖动，与 `27-bootimg-cmdline.sh` 的 3.2–5.5 s 同量级；收工终测：判定 0.82 s + 自测 2.1 s = doctor 单门 4.0 s） |
| `check-doctor --fast` 改前（23 门，同机同负载紧邻两次） | FAIL=2 / WARN=2 / 墙钟 **2.98 / 3.30 s** |
| `check-doctor --fast` 改后（**24 门**） | FAIL=2 / WARN=2 / 墙钟 **3.59 / 4.02 s**（本门净贡献 ≈ +0.6 s，并发下被 `27-bootimg` 的 3.2–5.5 s 遮蔽） |
| 重载时刻的最坏读数（与 lane C 并发编译时） | 改后 **5.60 s**（FAIL=3 WARN=3）—— 多出的 FAIL 来自在飞文档件（§9），墙钟那条软 WARN 由 `27-bootimg` 与本门共同触发 |
| `--only 45` | **rc=0**（FAIL=0 WARN=0，判定段 + 反作弊 17/17；单门墙钟 2.93–3.08 s） |
| 门数变化 | ALL 44 → **45**；FAST 23 → **24** |

**「<0.5 s 才进 FAST」的任务书前提被实测拆分**：A 层单跑 0.02–0.03 s（远小于 0.5 s），但门本体把
`--selftest` 内联跑（技能 `acceptance-gate-design` 第 8 条：门必须自证没死）⇒ 整门 3–4 s。
取舍：**保留 FAST 接线 + 内联自测**，代价是 fast 总墙钟预算（6 s）在重载时刻会响一条
「总墙钟 > 预算」的软 WARN（实测 5.60 s 那次即如此）。不摘自测的理由 = 反假绿；
不摘 FAST 的理由 = 提交前档必须守这条纪律（#833 正是发生在「提交前没人跑」的窗口）。
**若父进程判定 fast 档预算优先**，最小改动 = 把 `45-user-display-leak.py` 从 `FAST=` 去掉
（A 层 0.03 s 的判据仍在全量档守），本门 C2 会自己 WARN 提醒，不会静默失守。

## 7. self-test 读数（17/17，`--selftest` 原文）

```
== 45-selftest 反作弊（B 层红/绿两态 + A 层正/负例/不可判 + 接线副本；夹具零残留） ==
  SELFTEST ok   ①B1 真树语料非空（空语料 = 恒绿死门）：语料 564 文件 / 允许清单 5
  SELFTEST ok   ②B1 语料缺失 ⇒ SKIP 而非 PASS
  SELFTEST ok   ③B2 裸跑 ATL ⇒ 红并点名：scripts/bare.sh:4
  SELFTEST ok   ④B2 同一条命令 vscreen+env -u ⇒ 放行
  SELFTEST ok   ⑤B3 `# display-leak-ok: 理由` ⇒ 放行且计入 SKIP 统计：注记 1 条
  SELFTEST ok   ⑥B3 注记缺理由 ⇒ 不放行且自身成红
  SELFTEST ok   ⑦B3 设备侧件（grim + ssh）⇒ 不误报
  SELFTEST ok   ⑧B2 带路径的 *.apk ⇒ 红
  SELFTEST ok   ⑨B4 裸词 .apk（endswith/比较）⇒ 不误报
  SELFTEST ok   ⑩B2 散文行里的 `grim` ⇒ 不误报
  SELFTEST ok   ⑪C1 ALL 去掉本门 ⇒ FAIL（门写了没人跑必被抓）
  SELFTEST ok   ⑫A1 正例（WAYLAND_DISPLAY=wayland-0 + argv0=<ATL 前缀>/bin/android-translation-layer）⇒ 红：pid=… provenance=['④argv0 是本项目建窗二进制(…)']
  SELFTEST ok   ⑬A1 阴性控制（同 env，argv 无项目形状、HOME=真实家目录）⇒ 不命中：provenance 判别力在
  SELFTEST ok   ⑭A1 DISPLAY=:0（无 WAYLAND_DISPLAY）⇒ 仍命中：pid=… env={'WAYLAND_DISPLAY': '', 'DISPLAY': ':0'}
  SELFTEST ok   ⑮A2 反向观测（VSCREEN_PROFILE + wayland-0）⇒ WARN 不 FAIL：a2=1 fail=0
  SELFTEST ok   ⑯A1 scanned=0 ⇒ SKIP 而非 PASS：fail=0 warn=1
  SELFTEST ok   ⑰夹具进程零残留（禁 pkill -f：按记录 pid + kill）：spawned=4
  SELFTEST OK 17/17
```

夹具进程口径（本轮硬约束）：`setsid` + `Popen` 记 pid + 按 pid/子孙 `kill`（TERM→KILL）+
`Popen.wait()` 收尸（**竞态留档**：不收尸时 `/proc/<pid>` 会因 `<defunct>` 仍在而把「已杀死的僵尸」
算成残留 ⇒ 自检第 ⑯ 条曾经恒红）；全程未用 `pkill -f`/`pgrep -f`；
夹具 cwd 恒在 `/tmp`（在仓库子树里造「带项目 env」的活进程 = 让每次 doctor 的 A 层自己被自己判红）。

## 8. L1 复核（本 lane 自核）

| 锚点 | 方式 | 读数 |
|---|---|---|
| 门本体语法 | `python3 -m py_compile scripts/doctor/45-user-display-leak.py` | 绿 |
| 反作弊 | `--selftest` 独立重跑 ×3 | 16/16 → 17/17 → 17/17（中途把 A1「不可判」补成可实测用例，断言数 16→17） |
| 真树不红 | `--static`（564 文件） | 红 0 |
| A 层阳性 | 手工造 `#833` 形状活进程 → `--runtime` | 1 条 FAIL（provenance ②），清理后残留 0 |
| A 层阴性 | 手工造 vscreen 隔离形状 + 用户客户端形状 | 无泄漏（同刻真桌面 mutter/Xwayland 在 `wayland-0`+`:0`） |
| 接线 | `bash -n scripts/check-doctor.sh`；`git diff --stat` | 语法绿；只有 `ALL=`/`FAST=` 两行、各加一个 token |
| 越界 | `git status --porcelain` 对比开工基线 | 本 lane 只新增 4 件 + 改 `check-doctor.sh` 两行；lane C 的 `scripts/atl-run.sh` 与 `reports/t105-atl-p1-*`、lane A 的 `reports/d10-*`/`reports/bot-review-*`/`versions/bot-review-handled.tsv` 均未由本 lane 改动（开工时它们已在主工作区，见 §9） |
| 抽样一个数指回命令 | 「564 文件」↔ `--static` 输出的 `语料 564 文件` ↔ `--dump-red` 的 `stats['files']` | 一致 |
| 收工终测 | `--no-selftest` rc=0；`--selftest` 17/17 rc=0；`--only 45` FAIL=0 WARN=0；`--fast` 24 门 FAIL=2 WARN=2 墙钟 4.12 s | 绿（2 条 FAIL 见 §9：在飞文档件，非本门） |
| 夹具进程零残留 | 按活口现查（`/proc/*/cmdline` 里 `fixture-gui-client.sh`/`atl-selftest`/`fake-atl-probe` + 我造的 `sleep 30/31/40/45`） | 0 个活口（唯一命中是查询命令自身的 bash 行，非夹具） |
| 禁改件 | `git status --porcelain -- scripts/atl-run.sh reports/t105-atl-p1-* reports/d10-* reports/bot-review-* versions/bot-review-handled.tsv TASKS patches` | 命中的全是 lane A/B/C 与 L0 的在飞件；本 lane 未写它们中的任何一件（开工基线里已有 `M versions/bot-review-handled.tsv`、`M TASKS/NEXT.md`、`?? scripts/atl-run.sh`） |

## 9. 本轮工作区基线（避免被误算成本 lane 的改动）

开工时 `git status --porcelain` 已有：`M PITFALLS/README.md`、`M TASKS/NEXT.md`、
`M versions/bot-review-handled.tsv`、`?? PITFALLS/sessions/833-….md`、`?? scripts/atl-run.sh`、
`?? archive/20261219-reports-old/panel-v3-send-rereview-20261204.md`、`?? archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`、
`?? archive/20261219-reports-old/upstream-rebase-gates-20261204.md`、`?? reports/artifacts/send-preflight/*`、
`?? .pi/plans/2026-12-04-第九轮-派发/`（lane A/B/C + L0 的在飞件）。
本 lane **未新增也未修改**上述任何一件；`check-doctor --fast` 的 2–3 条 FAIL 全部来自那批在飞件
（PITFALLS `#1/#2/#3` 编号撞车、`PITFALLS/README.md:504` 索引行超长、`archive/20261219-reports-old/cloud-archive-20261203.md` 资产缺失），
不是本门带来的回归 —— 收口轮归 L0（`PITFALLS` 重编号与 `reports-index.py`/索引行瘦身）。

### 9.1 一条**必须报备 L0**的连带影响（本 lane 无权处置）

`scripts/README.md` 是生成件（`scripts/gen-scripts-index.py`），其结构指纹只统计
`scripts/` 一层 + **一层子目录**的入口 ⇒ 本门的 `scripts/doctor/45-user-display-leak.py` 与
`scripts/tests/fixtures/display-leak/*.sh` 都会让它过期（实测 `--check-struct`：
`463 个入口，fp 74d13edef392ed58 → c989ef5c0d70da9a`，rc=1）。

- **但这条红不是本 lane 造成的**：把本门从磁盘移开后同一检查**仍 rc=1**（`461 个入口，
  fp → efbb1c2f9c3e940c`），因为 lane C 的未跟踪新件 `scripts/atl-run.sh` 同样进了入口清单；
  `scripts/doctor/24-scripts-index.sh` 在我开工前就是 2 条 FAIL（含「反作弊②收尾失败：
  撤掉探针后 --check 仍 rc=1」= 索引本来就已过期）。
- 修复动作 = `python3 scripts/gen-scripts-index.py`（**会写 `scripts/README.md`，不在本 lane 的四件产物里**
  且会顺带把 lane C 的 `atl-run.sh` 一起登进去）⇒ 按任务书「只许这些产物」的硬约束，
  本 lane **未执行**，交由收口轮（L0）与 lane C 收口同批跑。
