# §43 B6 改成「本地 divert 登记制」（T92 待办 1）

> 状态（2026-12-03）：**门已改 + `--selftest` 13/13 + `doctor --only 43` FAIL=0，rc=0**（设备只读探针一次 ssh）。
> phoc **未上机**（T92 待办 2 未做）：本报告只证「门先改」，不证 phoc 件可用。
> 改动面：`scripts/doctor/43-desktop-baseline.py`（B6 + `@@DIVERT` 探针 + selftest）、新建台账
> `versions/local-bins.tsv`、本报告；`scripts/README.md` 由 `scripts/gen-scripts-index.py` 重生成
> （它在我改之前就已过期，取证见 §8 末）。

## 0. 一句话

B6 的 divert 判据从「`dpkg-divert` 里只有 T89 的两条 mesa」改成「**每条本地 divert 的目标路径必须在
`versions/local-bins.tsv` 登记**」：未登记 ⇒ FAIL；已登记且未过期 ⇒ 只 WARN（写明到期日）；已过到期日 ⇒ FAIL；
台账文件缺失 ⇒ FAIL（不 SKIP）。原来 mesa 两条的 sha256 / `apt-mark showhold` 判据原样保留。

## 1. 改前 ↔ 改后（逐面）

| 面 | 改前（HEAD） | 改后（本轮） | 原始行 |
|---|---|---|---|
| B6 divert 判据 | 本地 divert 集合必须**恰好**是 mesa 两条，多出一条含 `phoc/phosh/stevia` ⇒ FAIL（`有额外的桌面栈本地 divert`） | 每条本地 divert 的 `from` 路径查台账：未登记 ⇒ FAIL / 已登记未过期 ⇒ WARN / 过期 ⇒ FAIL / 台账缺失 ⇒ FAIL | §5 `[warn] 本地 divert 已登记且未过期…` ×2 |
| 「本地 divert」怎么认 | 只认 `local diversion of\|from A to B` 行 | `local diversion …` 行 **或** `diversion of A to B by <name>` 且行尾 `<name>` **不是已安装 dpkg 包**（探针在设备侧用 `dpkg-query` 打 `RAW`/`UNOWNED`/`PKG` 标） | §6 |
| mesa sha256 / hold | 有 | **未改**（`MESA_PINS`、`HOLD_REQUIRED` 一字未动） | §5 `[ok] 两件自编 mesa 的 sha256…` / `[ok] apt-mark showhold 含 …` |
| `--selftest` | 9 条（无 divert 台账面） | 13 条：+未登记 divert ⇒ FAIL、+已登记未过期 ⇒ WARN 不许 FAIL、+台账过期 ⇒ FAIL、+台账缺失 ⇒ FAIL | §4 |
| 台账 | 无 | `versions/local-bins.tsv`，4 列 `path/divert/source/reexpire` | §3 |

**为什么必须换口径（2026-12-03 设备侧实测事实，不是推断）**：真机 `dpkg-divert --list` 的两种行形态是
`local diversion of A to B` 与 `diversion of A to B by <pkg>`（§6 原文）；HEAD 代码只 match 前者，而 phoc 安装草案
（`out/phoc-059-rebase-20261202/phoc-059-rebase-install-draft.sh`）用的是**具名** divert
`dpkg-divert --package elden-phoc-059-override --divert /usr/bin/phoc.dpkg-dist --rename /usr/bin/phoc`，
落盘后是 `diversion of /usr/bin/phoc to /usr/bin/phoc.dpkg-dist by elden-phoc-059-override` ⇒ 旧口径对它
**完全失明**（B3 的 `dpkg -S` 也不能顶替：divert 后 `dpkg -S /usr/bin/phoc` 仍归属 phoc 包）。
所以新判据的「本地」必须按「行尾包名不是已安装包」判，台账才有意义。

## 2. 判据全文（改后，源码即判据）

```python
# scripts/doctor/43-desktop-baseline.py（B6 段，节选；完整见 git diff）
ours = parse_diverts(sec['DIVERT'])          # 只留「本地 divert」
ledger = load_local_bins(rep)                # versions/local-bins.tsv → {path: (divert, source, reexpire)}
for path, _to, name, raw in ours:
    row = ledger.get(path)
    if row is None:  rep.bad('本地 divert 未在 versions/local-bins.tsv 登记：…')      # FAIL
    elif TODAY > row[2]: rep.bad('本地 divert 台账条目已过期 N 天（到期 …）：…')        # FAIL
    else: rep.warnf('本地 divert 已登记且未过期（到期 …, 剩 N 天，divert 名 …）：… ← 来源报告')  # WARN
```

台账结构校验（同一函数）：首行必须是 4 列表头 `path/divert/source/reexpire`、`path` 必须是绝对路径、
`source` 必须是仓内**真实存在**的报告、`reexpire` 必须是 ISO 日期、禁止重复登记 —— 任一条坏 ⇒ FAIL。

## 3. 台账内容（`versions/local-bins.tsv`，逐字）

```console
$ cat versions/local-bins.tsv
path	divert	source	reexpire
# 本机自编件台账（唯一真源 = 本文件；检查者 = scripts/doctor/43-desktop-baseline.py 的 B6，T92 待办 1 立）
# 列：path = 设备上被 divert 顶掉的规范路径（dpkg-divert --list 的 `from` 一侧，绝对路径）
#     divert = divert 名，取 dpkg-divert --list 原样词：无 `--package` 的写 `local`，
#              具名安装写 `--package` 的值（例 elden-phoc-059-override）
#     source = 该件的来源报告（仓库相对路径，必须真实存在；决策/做法记录另见 TASKS/next/T89.md 等任务文件）
#     reexpire = 到期复核日 YYYY-MM-DD：过此日 B6 由 WARN 升级为 FAIL（到期 = 重新复核并改日期，或撤 divert 回发行版件）
# 判据（B6）：设备上每条「本地 divert」（`local diversion` 行，或 divert 名不是已安装 dpkg 包的行）
#             都必须在 path 列登记。未登记 ⇒ FAIL；已登记且未过期 ⇒ WARN；已过期 ⇒ FAIL；本文件缺失 ⇒ FAIL。
# 登记时只写**设备实测**的路径与 sha 对应件，不写计划中的件（上机后按实测值补行）。
/usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so	local	archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md	2027-03-31
/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0	local	archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md	2027-03-31
```

取值来源（不凭记忆）：`path` 与 sha 对应件逐字取自 `scripts/doctor/43-desktop-baseline.py` 的 `MESA_PINS`
（`/usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so`、`/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0`）；
`divert` 列取设备 `dpkg-divert --list` 原样词（两条都是 `local diversion` ⇒ 写 `local`）；
来源报告 = `archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md` §1.2 第 3/5 行（两件 sha256 `d4638527…bb096` /
`3cc76405…1fb` 与 divert 条数的原始取证）。`reexpire` = 2027-03-31：与 §43 `/usr/local` 白名单同一到期口径，
到期即由 WARN 升 FAIL，逼一次「mesa 是否还需自编」的复核（T89 §5：mesa 每次升级都要重做）。

## 4. `--selftest` 原始输出（13/13，rc=0）

```console
$ python3 scripts/doctor/43-desktop-baseline.py --selftest ; echo rc=$?

== 43-selftest 反作弊（坏件必红 / 好件必绿 / 白名单与本地件台账都不是无底洞 / 离线不许 PASS） ==
  SELFTEST ok   伪造 /usr/local phoc 私有 bundle ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/lib/phoc-ime-20261129/libphoc.so（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  SELFTEST ok   alternatives Value 改 /usr/local ⇒ 抓到了：[FAIL] Phosh-OSK Value = /usr/local/share/applications/sm.puri.OSK0.desktop（应 = dpkg 件 /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop；指向 /usr/local 即自编件回来了）
  SELFTEST ok   mesa sha256 改一位 ⇒ 抓到了：[FAIL] libgallium-26.2.7-1.so sha256 = d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb090 ≠ T89 钉值 d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096（换了件就得同步改本门常量 + T89 记录 + 报告）
  SELFTEST ok   未登记 /usr/local stevia 件 ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/share/phosh-osk-stevia/ime.json（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  SELFTEST ok   白名单过期（--now 2027-04-01）⇒ 抓到了：[FAIL] 白名单过期 1 天（到期 2027-03-31）：exact /usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo —— 先清理 /usr/local 或显式延期（改本文件常量）
  SELFTEST ok   两个 OSK 启动者（comm 截断名） ⇒ 抓到了：[FAIL] OSK 启动者 2 个 > 1（PITFALLS #818：撞名 ⇒ gnome-session 必需组件失败 ⇒ 整个会话重启）：2889 1507 phosh-osk-stevi | 7001 6230 phosh-osk-stevi
  SELFTEST ok   桌面栈版本漂到 0.46 ⇒ 抓到了：[FAIL] 桌面栈版本偏离 0.59.0-1 系：phoc=0.46.0-1（发行版件被自编件顶掉或源混了）
  SELFTEST ok   好件（T88/T89 基线快照） ⇒ FAIL=0（WARN=3）
  SELFTEST ok   设备离线 ⇒ 诚实 SKIP（warn，rc=0），不是 PASS
  SELFTEST ok   未登记的本地 divert（/usr/bin/phoc，elden-phoc-059-override） ⇒ 抓到了：[FAIL] 本地 divert 未在 versions/local-bins.tsv 登记：/usr/bin/phoc（divert 名 elden-phoc-059-override；dpkg-divert 原文：diversion of /usr/bin/phoc to /usr/bin/phoc.dpkg-dist by elden-phoc-059-override）—— 未登记即 FAIL：先按 path/divert/source/reexpire 登记再上机
  SELFTEST ok   已登记未过期的本地 divert ⇒ WARN ⇒ FAIL=0（WARN=4）：[warn] 本地 divert 已登记且未过期（到期 2027-03-31，剩 118 天，divert 名 local）：/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 ← archive/20261219-reports-old/desktop-baseline-gate-20261202.md
  SELFTEST ok   台账条目已过期 ⇒ FAIL ⇒ 抓到了：[FAIL] 本地 divert 台账条目已过期 336 天（到期 2026-01-01）：/usr/bin/phoc ← archive/20261219-reports-old/desktop-baseline-gate-20261202.md —— 重新复核并改到期日，或撤 divert 回发行版件
  SELFTEST ok   台账文件缺失 ⇒ FAIL ⇒ 抓到了：[FAIL] 缺本地件台账 versions/local-bins.tsv（本地 divert 未登记即 FAIL：台账缺失不能当无事）—— 按表头 path/divert/source/reexpire 建表并逐条登记
  SELFTEST OK 13/13
rc=0
```

## 5. `doctor --only 43` 原始输出（FAIL=0 WARN=3，rc=0）

```console
$ FORCE=1 scripts/check-doctor.sh --only 43 ; echo rc=$?
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 43. forky 桌面栈基线不变量门（T88/T89：官方包可解释 / 无自编覆盖层 / mesa 钉值） ==（0.705s）
  [ok]   scripts/check-doctor.sh 已接线：ALL 含 43-desktop-baseline.py、FAST 不含（与 §36 同口径：需要一次 ssh ⇒ 只进全量）
  [ok]   白名单条目合规且未过期（到期 2027-03-31，剩 118 天）：exact /usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo
  [ok]   两件自编 mesa 的 sha256 钉值与 TASKS/next/T89.md §3 记录一致
  [ok]   报告在，且 RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md 有指针
  [info] 设备查询：单次 ssh（device-ctl ssh，LOCK_WAIT=900）取 15 段，耗时 0.7 s
  [ok]   /etc/debian_version = forky/sid
  [ok]   桌面栈 5 件版本 = 0.59.0-1 系（phosh 0.59.0-1+b1 phoc 0.59.0-1 phosh-osk-stevia 0.59.0-1 phosh-mobile-settings 0.59.0-1 phosh-tour 0.59.0-1）
  [ok]   dpkg -S 解释三个执行体（phoc→phoc / phosh→phosh / phosh-osk-stevia→phosh-osk-stevia）
  [ok]   Phosh-OSK Value = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop，slave = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service（dpkg 件）
  [ok]   OSK 单启动者：ps | grep -cE '^phosh-osk-stev' = 1（55992    1507 phosh-osk-stevi）
  [info] mobi.phosh.OSK.service（桌面用户视角）is-active = active（仅记录：判据看进程计数，unit 状态随会话是否在跑而变）
  [ok]   dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 无输出（包内文件未被就地改）
  [ok]   两件自编 mesa 的 sha256 与 T89 逐字节一致（libgallium-26.2.7-1.so / libEGL_mesa.so.0.0.0）
  [ok]   apt-mark showhold 含 libegl-mesa0 mesa-libgallium
  [warn] 本地 divert 已登记且未过期（到期 2027-03-31，剩 118 天，divert 名 local）：/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 ← archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md
  [warn] 本地 divert 已登记且未过期（到期 2027-03-31，剩 118 天，divert 名 local）：/usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so ← archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md
  [info] 本地 divert 共 2 条，全部已登记且未过期（地图 versions/local-bins.tsv）
  [warn] 白名单遗留件 ×1（到期 2027-03-31，剩 118 天）：/usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo —— 例 1014B 2026-11-29 14:29 → 包内 缺失；包内无同名件 ⇒ 不构成遮蔽（是包缺这条数据）；理由：包内无 zh_CN 翻译（phosh-osk-stevia-common 只有 22 个语言）；删前必须先有上游/Debian 的 zh_CN
  [ok]   /etc/elden-soft-render 不存在（T89 之后走 GPU，不再需要 pixman 软合成）

  [ok]   反作弊自检：伪造 /usr/local phoc 私有 bundle ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/lib/phoc-ime-20261129/libphoc.so（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  [ok]   反作弊自检：alternatives Value 改 /usr/local ⇒ 抓到了：[FAIL] Phosh-OSK Value = /usr/local/share/applications/sm.puri.OSK0.desktop（应 = dpkg 件 /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop；指向 /usr/local 即自编件回来了）
  [ok]   反作弊自检：mesa sha256 改一位 ⇒ 抓到了：[FAIL] libgallium-26.2.7-1.so sha256 = d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb090 ≠ T89 钉值 d4638527379782988f88786f9036590e100fcf9caa69a6983baa06ceff2bb096（换了件就得同步改本门常量 + T89 记录 + 报告）
  [ok]   反作弊自检：未登记 /usr/local stevia 件 ⇒ 抓到了：[FAIL] /usr/local 出现未登记的桌面栈件：/usr/local/share/phosh-osk-stevia/ime.json（自编覆盖层回来了；登记白名单或清掉，判据见本文件 RESIDUE_WHITELIST）
  [ok]   反作弊自检：白名单过期（--now 2027-04-01）⇒ 抓到了：[FAIL] 白名单过期 1 天（到期 2027-03-31）：exact /usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo —— 先清理 /usr/local 或显式延期（改本文件常量）
  [ok]   反作弊自检：两个 OSK 启动者（comm 截断名） ⇒ 抓到了：[FAIL] OSK 启动者 2 个 > 1（PITFALLS #818：撞名 ⇒ gnome-session 必需组件失败 ⇒ 整个会话重启）：2889 1507 phosh-osk-stevi | 7001 6230 phosh-osk-stevi
  [ok]   反作弊自检：桌面栈版本漂到 0.46 ⇒ 抓到了：[FAIL] 桌面栈版本偏离 0.59.0-1 系：phoc=0.46.0-1（发行版件被自编件顶掉或源混了）
  [ok]   反作弊自检：好件（T88/T89 基线快照） ⇒ FAIL=0（WARN=3）
  [ok]   反作弊自检：设备离线 ⇒ 诚实 SKIP（warn，rc=0），不是 PASS
  [ok]   反作弊自检：未登记的本地 divert（/usr/bin/phoc，elden-phoc-059-override） ⇒ 抓到了：[FAIL] 本地 divert 未在 versions/local-bins.tsv 登记：/usr/bin/phoc（divert 名 elden-phoc-059-override；dpkg-divert 原文：diversion of /usr/bin/phoc to /usr/bin/phoc.dpkg-dist by elden-phoc-059-override）—— 未登记即 FAIL：先按 path/divert/source/reexpire 登记再上机
  [ok]   反作弊自检：已登记未过期的本地 divert ⇒ WARN ⇒ FAIL=0（WARN=4）：[warn] 本地 divert 已登记且未过期（到期 2027-03-31，剩 118 天，divert 名 local）：/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 ← archive/20261219-reports-old/desktop-baseline-gate-20261202.md
  [ok]   反作弊自检：台账条目已过期 ⇒ FAIL ⇒ 抓到了：[FAIL] 本地 divert 台账条目已过期 336 天（到期 2026-01-01）：/usr/bin/phoc ← archive/20261219-reports-old/desktop-baseline-gate-20261202.md —— 重新复核并改到期日，或撤 divert 回发行版件
  [ok]   反作弊自检：台账文件缺失 ⇒ FAIL ⇒ 抓到了：[FAIL] 缺本地件台账 versions/local-bins.tsv（本地 divert 未登记即 FAIL：台账缺失不能当无事）—— 按表头 path/divert/source/reexpire 建表并逐条登记
  [ok]   反作弊自检通过（13/13）

== 汇总: FAIL=0  WARN=3  墙钟=0.712s（预算：单门 16s / 总 20s，只 WARN） ==
  43-desktop-baseline.py 0.705s
rc=0
```

## 6. 设备侧 divert 分类的原始取证（只读，一次 ssh）

登记制要能区分「发版包自带的 divert」与「我方安装的 divert」，否则 20 条 usr-merge/luit/vim/dictionaries
也会被拖进台账。`@@DIVERT` 探针因此在**设备侧**逐行打标：`local diversion …` → `RAW`；
`diversion of … by <pkg>` 且 `<pkg>` 已装 → `PKG`；`<pkg>` 未装 → `UNOWNED`（= 我方具名安装，必须登记）。
2026-12-03 真机原始输出：

```console
$ LOCK_WAIT=900 scripts/device-ctl ssh '<@@DIVERT 段的 while 循环>'      # 只读
[lock] acquired（1 pid=116272）
PKG|diversion of /usr/share/dict/words to /usr/share/dict/words.pre-dictionaries-common by dictionaries-common
PKG|diversion of /usr/bin/luit to /usr/bin/luit.x11-utils by luit
RAW|local diversion of /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 to /usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0.dpkg-dist
PKG|diversion of /usr/share/vim/vim92/doc/tags to /usr/share/vim/vim92/doc/tags.vim-tiny by vim-runtime
PKG|diversion of /lib/aarch64-linux-gnu/libhistory.so.8 to /lib/aarch64-linux-gnu/libhistory.so.8.usr-is-merged by libreadline8t64
PKG|diversion of /lib/aarch64-linux-gnu/libext2fs.so.2 to /lib/aarch64-linux-gnu/libext2fs.so.2.usr-is-merged by libext2fs2t64
PKG|diversion of /usr/share/vim/vim92/doc/help.txt to /usr/share/vim/vim92/doc/help.txt.vim-tiny by vim-runtime
PKG|diversion of /lib/aarch64-linux-gnu/libreadline.so.8 to /lib/aarch64-linux-gnu/libreadline.so.8.usr-is-merged by libreadline8t64
PKG|diversion of /lib/aarch64-linux-gnu/libe2p.so.2.3 to /lib/aarch64-linux-gnu/libe2p.so.2.3.usr-is-merged by libext2fs2t64
RAW|local diversion of /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so to /usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so.dpkg-dist
PKG|diversion of /lib/aarch64-linux-gnu/libe2p.so.2 to /lib/aarch64-linux-gnu/libe2p.so.2.usr-is-merged by libext2fs2t64
PKG|diversion of /lib/aarch64-linux-gnu/libtirpc.so.3.0.0 to /lib/aarch64-linux-gnu/libtirpc.so.3.0.0.usr-is-merged by libtirpc3t64
PKG|diversion of /lib/aarch64-linux-gnu/libreadline.so.8.2 to /lib/aarch64-linux-gnu/libreadline.so.8.2.usr-is-merged by libreadline8t64
PKG|diversion of /usr/share/man/man1/luit.1.gz to /usr/share/man/man1/luit.x11-utils.1.gz by luit
PKG|diversion of /lib64 to /.lib64.usr-is-merged by base-files
PKG|diversion of /lib/aarch64-linux-gnu/libhistory.so.8.2 to /lib/aarch64-linux-gnu/libhistory.so.8.2.usr-is-merged by libreadline8t64
PKG|diversion of /libx32 to /.libx32.usr-is-merged by base-files
PKG|diversion of /lib/aarch64-linux-gnu/libext2fs.so.2.4 to /lib/aarch64-linux-gnu/libext2fs.so.2.4.usr-is-merged by libext2fs2t64
PKG|diversion of /lib/ld-linux-aarch64.so.1 to /lib/ld-linux-aarch64.so.1.usr-is-merged by libc6
PKG|diversion of /lib/aarch64-linux-gnu/libtirpc.so.3 to /lib/aarch64-linux-gnu/libtirpc.so.3.usr-is-merged by libtirpc3t64
PKG|diversion of /lib32 to /.lib32.usr-is-merged by base-files
PKG|diversion of /libo32 to /.libo32.usr-is-merged by base-files
# 统计：22 条 = PKG 20 + RAW 2（RAW 两条就是台账那两件 mesa；UNOWNED 0 = 当前机没有具名自编 divert）
```

> 这条取证推翻了我第一版探针：第一版假设行形态是 `diversion by <pkg> from A to B`（前缀式），真机上
> **一行都匹配不到** ⇒ 20 条发版 divert 全落进 `RAW` 分支后被旧正则当「非本地」丢掉。门当时仍绿，但具名
> phoc divert 同样会被丢掉（= 假绿）。改成「行尾 ` by <pkg>` + `dpkg-query` 判已装」后，真机 22 条分类正确
> （本节原文），`--selftest` ⑨ 用同一形态的桩行证明未登记的 phoc divert 必红。

## 7. 到期自毁的原始输出（`--now 2027-04-01`）

```console
$ python3 scripts/doctor/43-desktop-baseline.py --now 2027-04-01 --no-selftest ; echo rc=$?
  [FAIL] 白名单过期 1 天（到期 2027-03-31）：exact /usr/local/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo —— 先清理 /usr/local 或显式延期（改本文件常量）
  [FAIL] 本地 divert 台账条目已过期 1 天（到期 2027-03-31）：/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0 ← archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md —— 重新复核并改到期日，或撤 divert 回发行版件
  [FAIL] 本地 divert 台账条目已过期 1 天（到期 2027-03-31）：/usr/lib/aarch64-linux-gnu/libgallium-26.2.7-1.so ← archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md —— 重新复核并改到期日，或撤 divert 回发行版件
rc=1
```

## 8. 全量 doctor 现状（2 条 FAIL 都在文档侧，§43 段 0 FAIL）

```console
$ scripts/check-doctor.sh > /tmp/doctor-full.txt 2>&1 ; echo rc=$?
rc=1
$ grep -E '^  \[FAIL\]' /tmp/doctor-full.txt
  [FAIL] reports/README.md 过期（rc=1）→ 跑 python3 scripts/reports-index.py 重新生成
  [FAIL] 有孤儿报告 4 篇（rc=1，判据刻度 = all：有指针 99.6% / 孤儿 4 篇）→ 在角度层补**合规**指针…
$ grep -E '^== 汇总' /tmp/doctor-full.txt
== 汇总: FAIL=2  WARN=12  墙钟=5.064s（预算：单门 16s / 总 20s，只 WARN） ==
$ awk '/^== 43\./,/^== 汇总/' /tmp/doctor-full.txt | grep -cE '^  \[FAIL\]'
0
```

- 两条 FAIL 都在文档侧：今日其他 lane 新落了几篇报告 ⇒ `reports/README.md` 过期（§31）+ 孤儿计数（§33）。
  §43 段自身在全量档 **0 FAIL**（上面第三条命令）。
- `scripts/README.md` 在我改之前就已过期（不是本门引入），取证：

```console
$ git show HEAD:scripts/README.md > /tmp/readme-head.md
$ python3 scripts/gen-scripts-index.py --check --readme /tmp/readme-head.md ; echo rc=$?
STALE ../../../tmp/t92/readme-head.md 过期（结构变了：438 个入口，fp da0bf5f0d2c1967c → 88b06f697fb16ef6）→ 跑 python3 scripts/gen-scripts-index.py
rc=1
```

## 9. 边界 / 未做

1. **phoc 未装、未上机**：台账现在只有 T89 的 mesa 两行。phoc 装完后 `dpkg-divert --list` 会多出
   `/usr/bin/phoc … by elden-phoc-059-override`，那时 B6 必红，必须先按实测补一行（`path=/usr/bin/phoc`、
   `divert=elden-phoc-059-override`、`source=` 上机报告）—— 这就是本判据要的行为。
2. **只判登记，不判 sha**：台账按任务指定只有 4 列、不含 sha256。自编件的逐字节身份仍由 B6 的 mesa 钉值 +
   `dpkg -V` 承担；将来要给 phoc 也钉 sha 需立项扩列（不在本轮）。
3. 未改 `scripts/check-doctor.sh`（§43 早已在 ALL、不在 FAST，A1 判据本轮仍绿）。
4. 未上机写设备、未发任何邮件/评论、未 commit（父代理统一提交）。
5. **本报告与 `reports/README.md` 的收尾归父代理**：新报告要在角度层 `README.md` 补一行合规指针（§33 孤儿门
   语料 = 角度 README ± 顶层 md ± sessions），并重生成 `reports/README.md`（§31）。本轮按派工边界**不动**任何
   `README.md` ⇒ 现在 `python3 scripts/reports-orphan-check.py --check` 会把本报告列为孤儿（与另两篇今日报告
   一起）；这是**已知未收尾项**，不是判据失败。

## 10. 复现命令

```sh
cd /home/xuqianhui/y700-elden
cat versions/local-bins.tsv
python3 scripts/doctor/43-desktop-baseline.py --selftest          # 期望：SELFTEST OK 13/13, rc=0
FORCE=1 scripts/check-doctor.sh --only 43                         # 期望：汇总 FAIL=0，divert 两行 WARN
python3 scripts/doctor/43-desktop-baseline.py --now 2027-04-01    # 期望：台账两条变 FAIL（到期自毁）
```

## 11. 指针

- 本门设计/不变量 ↔ 命令对照表：`archive/20261219-reports-old/desktop-baseline-gate-20261202.md`（其 B6 行口径本轮已变，以本报告为准）
- T89（mesa 两件的来源与重建口径）：`TASKS/next/T89.md` §3/§5
- 任务单：`TASKS/next/T92.md` 待办 1
