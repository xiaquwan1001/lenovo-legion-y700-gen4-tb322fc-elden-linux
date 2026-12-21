# forky 桌面栈基线不变量门（check-doctor §43）— 2026-12-02

**结论（数字在前）**：新增 1 个 doctor 子门 `scripts/doctor/43-desktop-baseline.py`（静态 4 类 + 设备 8 类判据，
反作弊 **8/8**），把 T88（forky 基线）与 T89（mesa 830v1）两轮的人工验收读数固化成可复跑的机器判据。
本轮首跑即**抓出一处真实遗留**：T88 §6.1 步 7 的 P3 只清了可执行件，`/usr/local` 下还有 4 类自编 stevia
运行时数据（27 个路径），且它们**在数据搜索路径上真的遮蔽包内件**（phosh 进程 `XDG_DATA_DIRS` 里
`/usr/local/share/` 先于 `/usr/share/`）—— 见 §4b。按 2026-12-02 用户裁决 B，这 4 类走**带到期日的白名单
WARN**（到期 `2026-12-16` 后自动升级为 FAIL），其余任何回归一律 FAIL，所以门当场是绿的（`FAIL=0 WARN=4`），
但白名单会自己到期。设备侧只读、整组查询合并成 **1 次 ssh**（本轮实测 0.4 s），设备离线时**诚实 SKIP**（`[warn]`，rc=0）。

| 项 | 值 |
|---|---|
| 新增件 | `scripts/doctor/43-desktop-baseline.py`（本报告 = 它的设计/实测/边界） |
| 接线 | `scripts/check-doctor.sh`：ALL 末尾 + 头注释子门清单 + 日期登记块；只进 **[全量]**（要一次 ssh，与 §36 同口径） |
| 单跑墙钟 | `--no-selftest` 实测 **0.4 s**（其中设备查询 0.4 s）；`--selftest` ~0.05 s（纯桩数据、零设备） |
| 本轮结果 | FAIL=0，WARN=4（4 条白名单遗留件），反作弊 8/8 |
| 判据面 | FAIL 面 12 条 / WARN 面 2 条（白名单组 + soft-render）/ 诚实 SKIP 面 1 条 |

## 1. 为什么要有这一节

T88 把用户态切到 Debian forky、让「在跑的东西」全部可被 `dpkg -S` 解释；T89 用自编 mesa 两件
（`dpkg-divert` + `apt-mark hold`）把 GPU 渲染换回来（`GL renderer: Adreno (TM) 830v1`）。
两轮的验收（T88 §6.2 的 V1–V5、T89 §4）**全是人工读数**：

- `dpkg -S` 三行、`update-alternatives --query` 的 Value、`ps -eo comm | grep -cx phosh-osk-stev`、
  `dpkg -V` 的空输出、两件 mesa 的 sha256 —— **没有任何一条写成了门**。

后果不是理论上的：`/usr/local` 覆盖层、`/usr/bin/phoc` 的本地 divert、手写 `mobi.phosh.OSK.service`、
把 mesa 的 hold 去掉，这四类动作**都不会让任何东西变红**，只会在下一次「桌面又不对了」时以
「像内核坏 / 像屏坏 / 像源坏」的形式重新出现（PITFALLS #681–#685、#818、#654 的同一形状）。
本门把这 6 条不变量钉成机器判据，并把「唯一允许的自编件」（T89 的两件 mesa）写成**带 sha256 的钉值**：
换件必须同时改门内常量 + `TASKS/next/T89.md` 的记录（A3 会核对两侧一致），否则判红。

## 2. 判据（分级 + 三态退出码 + 诚实 SKIP）

三层，按 `acceptance-gate-design` 的口径（硬违规 FAIL / 软违规登记 WARN / 无数据不许折成 PASS）：

| 层 | 内容 | 判法 |
|---|---|---|
| **A 静态**（不需要设备） | A1 门已接线（`check-doctor.sh` 的 ALL 含本文件、FAST **不**含）；A2 白名单结构（`kind/pattern/reason/expires` 四字段齐、模式段数 ≥4 且禁 `**`、理由 ≥8 字、到期日 ISO）+ **到期自毁**；A3 门内 mesa sha 常量 ↔ `TASKS/next/T89.md` §3 一致；A4 本报告存在且被 `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` S13 指向（判据不能只活在 reports/ 里成孤儿） | 每条一行 `[ok]/[FAIL]` |
| **B 设备**（一次 ssh） | B1 `/etc/debian_version`；B2 五个桌面栈包版本 = `0.59.0-1` 系；B3 `dpkg -S` 解释三个执行体；B4 alternatives `Value`+slave；B5 OSK 单启动者；B6 `dpkg -V` 空 + 两件 mesa sha + 两个 hold + divert 只有这两条；B7 `/usr/local` 覆盖层；B8 `/etc/elden-soft-render` | FAIL / WARN 见 §4 |
| **SKIP** | 设备不可达 / 超时 / 查询没跑完（缺 `@@DONE`） | `  [warn] SKIP 设备离线（不判 PASS）`，**rc=0**（与 §36 同口径：收尾轮在有设备的机器上跑全量补核） |

**违规分两级（2026-12-02 用户裁决 B）**：可执行件 / phoc bundle / `mobi.phosh.*` gschema / alternatives
Value / 版本 / `dpkg -V` / mesa sha = **FAIL**；只有「非可执行遗留数据」进白名单走 **WARN**，白名单条目
**带到期日**，`--now`（缺省 `date +%F`）超过到期日即把该条升级为 FAIL（输出写明「白名单过期 N 天」）。
白名单只匹配**列出的具体路径/前缀/单段通配**（`pattern_depth ≥ 4`，禁 `**`），
`/usr/local` 下任何**未登记**的 phoc/phosh/stevia 件仍然 FAIL —— 自检第 ④ 例就是拿这个打门的（§5）。

**设备查询契约**：`scripts/device-ctl ssh '<整段只读脚本>'`（内部持 device lock，`LOCK_WAIT=900`、
`S_TIMEOUT=45`、整次 `timeout=90`），远端 `export LC_ALL=C` 后一次往返取 14 段
（`@@DEBIAN_VERSION/@@PKGS/@@DPS/@@ALT/@@OSKPROC/@@OSKUNIT/@@DPKG V/@@HOLDS/@@DIVERT/@@MESA/@@LOCAL/@@STATS/@@SOFTRENDER/@@DONE`）。
`DEVICE_CTL_OUT` 指向临时目录，doctor 全程**不往仓里写文件**。

## 3. 不变量 ↔ 命令对照表

每条不变量都能在下面指回**门内哪一行**和**原始命令**；`--only 43` 或单跑本门即可复现。

| # | 不变量（T88/T89 的验收面） | 原始命令（设备侧只读） | 门内位置 | 期望 |
|---|---|---|---|---|
| 1 | `/etc/debian_version` 含 forky/sid；phosh/phoc/phosh-osk-stevia/phosh-mobile-settings/phosh-tour 版本 = `0.59.0-1` 系（允许 `+bN`） | `cat /etc/debian_version`；`dpkg-query -W -f='${Package}|${Version}|${Status}\n' <5 包>` | `check_device` → B1/B2 | 有 `forky`/`sid`；五件全 installed 且版本 regex `^0\.59\.0-1(\+b\d+)?$` |
| 2 | `dpkg -S` 解释三个执行体；`/usr/local` 下无 phoc 私有 bundle / phosh-osk-stevia / `mobi.phosh.*` gschema 覆盖 | `dpkg -S /usr/bin/phoc /usr/libexec/phosh /usr/bin/phosh-osk-stevia`；`find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print` | B3 + B7 | `pkg: path` 三行；未登记路径 = FAIL（列全路径），登记的 4 类 = WARN |
| 3 | `Phosh-OSK` alternatives 的 Value 指向 dpkg 件；OSK 只有一个启动者 | `update-alternatives --query Phosh-OSK`；`ps -eo comm \| grep -cx phosh-osk-stev` | B4 + B5 | `Value: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`、slave = 同包 `.service`；计数 ≤1（`comm` 截断 15 字符，PITFALLS #818） |
| 4 | `dpkg -V` 六件无输出；例外白名单 = 两件 mesa 必须保持 T89 的 sha256，且 `apt-mark showhold` 含两包（+ divert 登记在案） | `dpkg -V <6 包>`；`sha256sum /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0`；`apt-mark showhold`；`dpkg-divert --list` | B6 | 空输出；`d4638527…bb096` / `3cc76405…1fb` 逐字节一致；hold 两包；本地 divert **只有**这两条且不触及 phoc/phosh/stevia |
| 5 | `/etc/elden-soft-render` 不得存在（T89 之后走 GPU） | `[ -e /etc/elden-soft-render ] && echo present \|\| echo absent` | B8 | `absent` = ok；`present` = WARN（要求说明，不 FAIL：软合成是可用降级档，不是回归） |
| 6 | 反作弊：至少 3 种坏件必须 FAIL，且好件必须 PASS | `scripts/doctor/43-desktop-baseline.py --selftest` | `selftest()` | 8/8（§5） |

## 4. 本轮实测输出原文

```console
$ python3 scripts/doctor/43-desktop-baseline.py            # rc=0（FAIL=0 WARN=4）

== 43. forky 桌面栈基线不变量门（T88/T89：官方包可解释 / 无自编覆盖层 / mesa 钉值） ==
  [ok]   scripts/check-doctor.sh 已接线：ALL 含 43-desktop-baseline.py、FAST 不含（与 §36 同口径：需要一次 ssh ⇒ 只进全量）
  [ok]   白名单条目合规且未过期（到期 2026-12-16，剩 14 天）：exact /usr/local/share/phosh-osk-stevia/layouts.json
  [ok]   白名单条目合规且未过期（到期 2026-12-16，剩 14 天）：prefix /usr/local/share/phosh-osk-stevia/completers/
  [ok]   白名单条目合规且未过期（到期 2026-12-16，剩 14 天）：glob /usr/local/share/locale/*/LC_MESSAGES/phosh-osk-stevia.mo
  [ok]   白名单条目合规且未过期（到期 2026-12-16，剩 14 天）：exact /usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml
  [ok]   两件自编 mesa 的 sha256 钉值与 TASKS/next/T89.md §3 记录一致
  [ok]   报告在，且 RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md 有指针
  [info] 设备查询：单次 ssh（device-ctl ssh，LOCK_WAIT=900）取 14 段，耗时 0.4 s
  [ok]   /etc/debian_version = forky/sid
  [ok]   桌面栈 5 件版本 = 0.59.0-1 系（phosh 0.59.0-1+b1 phoc 0.59.0-1 phosh-osk-stevia 0.59.0-1 phosh-mobile-settings 0.59.0-1 phosh-tour 0.59.0-1）
  [ok]   dpkg -S 解释三个执行体（phoc→phoc / phosh→phosh / phosh-osk-stevia→phosh-osk-stevia）
  [ok]   Phosh-OSK Value = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop，slave = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service（dpkg 件）
  [ok]   OSK 单启动者：ps -eo comm | grep -cx phosh-osk-stev = 0（≤1）
  [info] mobi.phosh.OSK.service（桌面用户视角）is-active = active（仅记录：判据看进程计数，unit 状态随会话是否在跑而变）
  [ok]   dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 无输出（包内文件未被就地改）
  [ok]   两件自编 mesa 的 sha256 与 T89 逐字节一致（libgallium-26.2.7-1.so / libEGL_mesa.so.0.0.0）
  [ok]   apt-mark showhold 含 libegl-mesa0 mesa-libgallium
  [ok]   本地 divert 只有 T89 的两件 mesa（无 phoc/phosh/stevia 私有 divert）
  [warn] 白名单遗留件 ×2（到期 2026-12-16，剩 14 天）：/usr/local/share/phosh-osk-stevia/layouts.json —— 例 6660B 2026-11-29 14:29 → 包内 7035B 2026-11-15 00:05；XDG_DATA_DIRS 中 /usr/local/share/ 先于 /usr/share/ ⇒ 包内件被遮蔽；理由：T88 P3 只清可执行件，自编 0.59 的 layouts.json 遗留
  [warn] 白名单遗留件 ×2（到期 2026-12-16，剩 14 天）：/usr/local/share/phosh-osk-stevia/completers/ —— 例 5240B 2026-11-29 14:29 → 包内 5158B 2026-11-15 00:05；XDG_DATA_DIRS 中 /usr/local/share/ 先于 /usr/share/ ⇒ 包内件被遮蔽；理由：T88 P3 遗留的自编 stevia completer
  [warn] 白名单遗留件 ×23（到期 2026-12-16，剩 14 天）：/usr/local/share/locale/*/LC_MESSAGES/phosh-osk-stevia.mo —— 例 1116B 2026-11-29 14:29 → 包内 1116B 2026-11-15 00:05；XDG_DATA_DIRS 中 /usr/local/share/ 先于 /usr/share/ ⇒ 包内件被遮蔽；理由：T88 P3 遗留的自编 stevia 翻译；22 个与包内同字节，zh_CN 只在 /usr/local（删前先核包内语言集）
  [warn] 白名单遗留件 ×1（到期 2026-12-16，剩 14 天）：/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml —— 例 13136B 2026-11-29 14:29 → 包内 13136B 2026-11-15 00:05；XDG_DATA_DIRS 中 /usr/local/share/ 先于 /usr/share/ ⇒ 包内件被遮蔽；理由：T88 P3 遗留的自编 stevia appdata（包内同名件在 /usr/share/metainfo）
  [ok]   /etc/elden-soft-render 不存在（T89 之后走 GPU，不再需要 pixman 软合成）

  [ok]   反作弊自检：伪造 /usr/local phoc 私有 bundle ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/lib/phoc-ime-20261129/libphoc.so（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  [ok]   反作弊自检：alternatives Value 改 /usr/local ⇒ 抓到了：[FAIL] Phosh-OSK Value = /usr/local/share/applications/sm.puri.OSK0.desktop（应 = dpkg 件 /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop；指向 /usr/local 即自编件回来了）
  [ok]   反作弊自检：mesa sha256 改一位 ⇒ 抓到了：[FAIL] libgallium-26.2.7-1.so sha256 = d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb090 ≠ T89 钉值 d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096（换了件就得同步改本门常量 + T89 记录 + 报告）
  [ok]   反作弊自检：未登记 /usr/local stevia 件 ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/share/phosh-osk-stevia/ime.json（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  [ok]   反作弊自检：白名单过期（--now 2026-12-17）⇒ 抓到了：[FAIL] 白名单过期 1 天（到期 2026-12-16）：exact /usr/local/share/phosh-osk-stevia/layouts.json —— 先清理 /usr/local 或显式延期（改本文件常量）
  [ok]   反作弊自检：桌面栈版本漂到 0.46 ⇒ 抓到了：[FAIL] 桌面栈版本偏离 0.59.0-1 系：phoc=0.46.0-1（发行版件被自编件顶掉或源混了）
  [ok]   反作弊自检：好件（T88/T89 基线快照） ⇒ FAIL=0（WARN=4）
  [ok]   反作弊自检：设备离线 ⇒ 诚实 SKIP（warn，rc=0），不是 PASS
  [ok]   反作弊自检通过（8/8）
```

单跑口径：`scripts/doctor/43-desktop-baseline.py`。设备查询段耗时 0.4 s（一次 ssh，14 段），整门 0.4 s。

`check-doctor` 里同档位（`--only 43` 与单跑逐字相同；只进全量）：

```console
$ scripts/check-doctor.sh --list | tail -2
42-send-preflight.sh full
43-desktop-baseline.py full
```

## 4b. 本轮真实捕获：T88 P3 未收尾的 4 类数据件（27 个路径）

门第一次跑就把这件事摊开了（T88 §6.1 步 7 的 P3 只移走了**可执行件**与 3 个 gschema）：

| 类 | 路径 | 本机件 | 包内件 | 关系 |
|---|---|---|---|---|
| layouts | `/usr/local/share/phosh-osk-stevia/layouts.json` | 6660 B / 2026-11-29 14:29 | `/usr/share/phosh-osk-stevia/layouts.json` 7035 B / 11-15 00:05 | **字节不同**（自编 0.59 的布局表） |
| completer | `/usr/local/share/phosh-osk-stevia/completers/hunspell.completer` | 5240 B / 11-29 14:29 | `/usr/share/…/completers/hunspell.completer` 5158 B / 11-15 00:05 | **字节不同** |
| 翻译 | `/usr/local/share/locale/*/LC_MESSAGES/phosh-osk-stevia.mo`（**23 个**） | 11-29 14:29 | `/usr/share/locale/…`（**22 个**） | 22 个同字节；**`zh_CN` 只在 `/usr/local`**（删前必须补进包或确认包内语言集） |
| appdata | `/usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml` | 13136 B / 11-29 14:29 | `/usr/share/metainfo/…` 13136 B / 11-15 00:05 | **sha256 相同**（`e6d8d99e…d153`）⇒ 纯重复 |

为什么这不是「无害的重复文件」：桌面会话的 `XDG_DATA_DIRS` 是 `/usr/share/gnome:/usr/local/share/:/usr/share/`
（实测读自 `phoc`/`phosh` 进程 environ）⇒ **`/usr/local/share` 先于 `/usr/share`**，上面两类**字节不同**的件
（layouts / completer）就是**当前在生效的实现**，包内件被顶掉。复现命令：

```console
# 设备侧（只读）
find /usr/local -xdev \( -path '*phoc*' -o -path '*phosh*' \) -print | sort     # 27 条
find /usr/local/share/locale -name 'phosh-osk-stevia.mo' | wc -l                  # 23
find /usr/share/locale     -name 'phosh-osk-stevia.mo' | wc -l                    # 22
comm -3 <(…先按 locale 目录名 sort) <(…)                                          # 差集只有 zh_CN
grep -ao 'XDG_DATA_DIRS=[^ ]*' /proc/$(pgrep -x phosh | head -1)/environ
```

**处置（按用户裁决 B）**：这 4 类进白名单 `RESIDUE_WHITELIST` 走 WARN，**到期 `2026-12-16`**；
设备侧清理另立任务、**写设备需用户批准**（本轮硬约束 = 只读）。清理时注意 `zh_CN` 的缺口（上表第 3 行）。
白名单外任何新出现的 `/usr/local` phoc/phosh/stevia 件（bin / libexec / gschema / 数据一律）仍 **FAIL**。

## 5. 反作弊（8 条断言，纯桩数据、零设备、零写仓）

坏件全部由**改桩数据**造出来（桩 = 2026-12-02 真机快照，去掉重复 locale 行）：

```console
$ python3 scripts/doctor/43-desktop-baseline.py --selftest            # rc=0

== 43-selftest 反作弊（坏件必红 / 好件必绿 / 白名单不是无底洞 / 离线不许 PASS） ==
  SELFTEST ok   伪造 /usr/local phoc 私有 bundle ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/lib/phoc-ime-20261129/libphoc.so（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  SELFTEST ok   alternatives Value 改 /usr/local ⇒ 抓到了：[FAIL] Phosh-OSK Value = /usr/local/share/applications/sm.puri.OSK0.desktop（应 = dpkg 件 /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop；指向 /usr/local 即自编件回来了）
  SELFTEST ok   mesa sha256 改一位 ⇒ 抓到了：[FAIL] libgallium-26.2.7-1.so sha256 = d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb090 ≠ T89 钉值 d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096（换了件就得同步改本门常量 + T89 记录 + 报告）
  SELFTEST ok   未登记 /usr/local stevia 件 ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/share/phosh-osk-stevia/ime.json（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  SELFTEST ok   白名单过期（--now 2026-12-17）⇒ 抓到了：[FAIL] 白名单过期 1 天（到期 2026-12-16）：exact /usr/local/share/phosh-osk-stevia/layouts.json —— 先清理 /usr/local 或显式延期（改本文件常量）
  SELFTEST ok   桌面栈版本漂到 0.46 ⇒ 抓到了：[FAIL] 桌面栈版本偏离 0.59.0-1 系：phoc=0.46.0-1（发行版件被自编件顶掉或源混了）
  SELFTEST ok   好件（T88/T89 基线快照） ⇒ FAIL=0（WARN=4）
  SELFTEST ok   设备离线 ⇒ 诚实 SKIP（warn，rc=0），不是 PASS
  SELFTEST OK 8/8
```

覆盖的 8 条：① 伪造 `/usr/local/lib/phoc-ime-20261129/libphoc.so`（phoc 私有 bundle 回来）；
② `Phosh-OSK` 的 `Value` 改成 `/usr/local/share/applications/sm.puri.OSK0.desktop`；
③ `libgallium-26.2.7-1.so` 的 sha256 改**一位**；④ **不在白名单**的 `/usr/local/share/phosh-osk-stevia/ime.json`
（证明白名单不是无底洞）；⑤ 白名单**过期**（`--now 2026-12-17` ⇒ 升级为 FAIL）；
⑥ 栈版本漂到 `0.46.0-1`；⑦ **好件必须 FAIL=0**（否则门是「永远 FAIL」的死门；白名单条走 WARN 不走 FAIL）；
⑧ 设备离线必须走**诚实 SKIP**（`[warn] SKIP 设备离线（不判 PASS）`，rc=0），不许折成 PASS。

第 ⑦/⑧ 两条是本门的「门禁自测」口径：`acceptance-gate-design` 的第 8 条（门自己要自测）+ 第 4 条（诚实 SKIP）。

## 6. 误报/漏报边界（这门**判不了**什么）

诚实写清，免得把「绿」当成「桌面没问题」：

**判不了（明确不做）**
- **会话视觉是否正确**：黑底转圈、帧率、锁屏/桌面内容、旋转、输入法是否真的弹出来 —— 全都判不了。
  那是 `scripts/device-ctl grab` + 目视 / `assert-color` / `assert-a11y` 的活（本门零截图、零 Wayland 交互）。
- **GPU 是否真的在用**：本门只验「两件自编 mesa 在位且 sha 对 + 有 hold + 有 divert」。`GL renderer: Adreno (TM) 830v1`、
  `renderD128` fd、`fd_pipe_new2` 报错计数仍要 `journalctl -b -t phoc` + `S12` 的判据（需上机目视/读日志）。
- **`/usr/local` 数据件是否「正确」**：白名单只判「这些路径被登记过、且在到期日之前」，不判内容对不对。
  §4b 的 zh_CN 缺口就是这类：门不会告诉你删掉它会让中文翻译消失。
- **升级是否会把自编件冲刷掉**：hold 只保证「现在 hold 着」，不防有人在 dist-upgrade 时加
  `--allow-change-held-packages`（那会让 sha 变 ⇒ 下一次跑门才红，不是当场拦）。
- **包来源是否纯 Debian**：本门没查 `apt policy` 的源优先级；混装半升级（T88 §0 表 B）在版本号一致时判不出来。

**可能误报（已知、可解释）**
- 设备侧 `systemctl --user is-active mobi.phosh.OSK.service` 只作 `[info]`：root 的 user manager 与桌面用户
  （uid 1001）不是同一个实例，拿它当判据会假绿/假红 —— 判据只用进程计数（PITFALLS #818 的 `comm` 截断 15 字符）。
- `/etc/elden-soft-render` 存在只 WARN：它是**可用降级档**（pixman），不是回归；但要求说明（谁加的、为什么）。
- `dpkg -V` 对**conffile** 的改动会输出 `??5??????` 一类行；本门只查 6 个桌面栈包，含 conffile 的包
  若被合法改配置也可能命中 —— 目前的 6 件没有 conffile，暂不触发；将来加包要复核这一点。
- `wl_index` 的「白名单条目的父目录也算覆盖」规则：目录本身不是覆盖件，所以
  `/usr/local/share/phosh-osk-stevia`（目录）算被覆盖，而它**里面**未登记的文件仍单独 FAIL。

**本轮并发提醒**：全量 `check-doctor`（11.9 s）此刻报 `§33 FAIL=1`，孤儿是
`forky-baseline-claim-audit-20261202.md` / `forky-vs-minimal-install-diff-20261202.md` 两篇 ——
它们是**另一条会话 21:42/21:43 正在写的报告**（本门开跑前 §33 实测 `[ok] reports/ 无孤儿`），与本轮改动无关；
本报告自身有角度层指针（RUNBOOK S13），不是孤儿。

## 7. 接线、档位与成本

| 位置 | 改动 |
|---|---|
| `scripts/doctor/43-desktop-baseline.py` | 新增门本体（静态 A1–A4 + 设备 B1–B8 + 反作弊 8 连） |
| `scripts/check-doctor.sh` | ALL 末尾追加 `43-desktop-baseline.py`；头注释子门清单加一行；加 2026-12-02 日期登记块；`-h` 的 sed 范围 65→66 |
| `scripts/README.md` | `python3 scripts/gen-scripts-index.py` 重新生成（437 入口；`--check-struct` 已复核） |
| `reports/README.md` | `python3 scripts/reports-index.py` 重新生成（§31 门要求） |
| `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` | 新增 **S13 桌面栈基线**（判据 + 唯一允许的自编件 + 报告指针）—— 这是本报告的**角度层指针**，也是「读手册的人知道有这道门」的唯一入口 |

**档位**：只进 **[全量]**。理由与 §36 相同（fast 档预算 6 s 且必须纯 host；本门要一次 ssh）。
`--fast` 本轮实测（本门不在里面，档位未变）：

```console
$ scripts/check-doctor.sh --fast | grep '^== 汇总'
== 汇总: FAIL=0  WARN=3  墙钟=3.399s（预算：单门 5s / 总 6s，只 WARN） ==
```

墙钟随机器负载在 3.4–4.8 s 间浮动，上面数字取其中一次实测。
3 条 WARN 全是存量、与本轮无关：`HISTORY/days` 落后（要跑 `scripts/gen-history.sh`）、
`versions/repo-boundaries.tsv` 一行待重审、订阅台账 1 个列表 `unknown`。

**成本**：单跑 0.4 s（设备在线）/ 5 s 上限（设备离线时的 ConnectTimeout）/ `--selftest` ~0.05 s。

## 8. 后续（都不是本轮做的事）

1. **`/usr/local` 4 类数据件清理**（§4b）—— 需要写设备 ⇒ 需用户批准；做完后把 `RESIDUE_WHITELIST` 置空
   （A2 会 `[warn] 白名单为空`，属正常收口，不是 FAIL）。
2. **zh_CN 翻译缺口**：清理前确认 `phosh-osk-stevia` 包内语言集是否需要补 zh_CN（否则删了中文就没了）。
3. **mesa 每次升级都要重做**（T89 §5）：换件时同步改本门 `MESA_PINS` + `TASKS/next/T89.md` §3（A3 会核对）。
4. 白名单到期 `2026-12-16`：届时本门自动红，逼一次「清完或显式延期」，不依赖人记得。


---

## 9. 父代理独立复核（2026-12-02 21:5x）：B5 判据曾假绿，已修

独立复跑本门 + 逐条对设备复查时发现门自己带了一个**假绿**（不是门没抓到违规，而是它压根看不到）：

- 原 B5 用 `ps -eo comm | grep -cx phosh-osk-stev`（照抄 T88 §4 的不变量）。`comm` 被截到 **15 字符**（真名 `phosh-osk-stevi`），
  14 字符的 `-x` 精确匹配 **恒 0** ⇒ 即使**两个** OSK 启动者并存也会判 `[ok] 0（≤1）`，正是 `PITFALLS #818` 那个 bug 的判据。
- **当场实测**（设备在线，pid 2889 在跑）：`ps -eo comm | grep -cx phosh-osk-stev` = **0**，`ps -eo comm | grep -cE '^phosh-osk-stev'` = **1**。
  原报告 §5 里那行 `[ok] … = 0` 就是这次的假绿读数（当时 OSK 其实在跑）。
- 修法：`PROBE` 改 `grep -cE '^phosh-osk-stev'`，并新增 `@@OSKNAMES` 段打印 `pid ppid comm`；计数 >1 时 FAIL 行把进程列出来。
  反作弊补第 ⑤b 例「两个 OSK 启动者（comm 截断名）⇒ 必须 FAIL」，好件桩改成真机快照（1 条 `phosh-osk-stevi`，旧判据同一时刻 = 0）。

修后实测（原文）：

```console
$ scripts/doctor/43-desktop-baseline.py --selftest | tail -1
  SELFTEST OK 9/9
$ scripts/doctor/43-desktop-baseline.py | grep OSK单\|单启动者
  [ok]   OSK 单启动者：ps | grep -cE '^phosh-osk-stev' = 1（2889    1507 phosh-osk-stevi）
```

连带修正：T88 §4 的不变量行已改成前缀匹配写法（`TASKS/next/T88.md`）；`PITFALLS #818` 与
`archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md` §1/§1 附注里的同款写法按「历史记录不改」处理，
正确写法以本门与 T88 为准。

---

## 10. T91 清理后（2026-12-02 22:0x，用户批准写设备）

`/usr/local` 的 27 条 → **1 条**：只留 `/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo`
（`phosh-osk-stevia-common` 的 22 个语言里没有 zh_CN，删了中文 UI 回退）。白名单到期日随之改 **2027-03-31**。

```console
$ scripts/doctor/43-desktop-baseline.py | grep -cE '\[FAIL\]'   → 0
  [warn] 白名单遗留件 ×1（到期 2027-03-31，剩 119 天）：…/zh_CN/…mo —— 例 1014B → 包内 缺失；
         包内无同名件 ⇒ 不构成遮蔽（是包缺这条数据）；理由：包内无 zh_CN 翻译
  SELFTEST OK 9/9
```

门自身也修了一处措辞错误：包内**没有**同名件时不再说「遮蔽」（原实现对所有白名单条目都追加 SHADOW_NOTE）。
反作弊桩同步到清理后的真机态（好件 = `FAIL=0 WARN=1`），白名单过期用例改判 2027-04-01。
