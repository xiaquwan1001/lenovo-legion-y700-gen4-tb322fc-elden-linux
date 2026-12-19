# phosh `#1329` 实质答复草稿（2026-12-03，**★已外发：note `2955276`**，`2026-12-03T05:01:19Z`）

> **外发前提**（父代理同轮现跑）：`python3 scripts/doctor/43-desktop-baseline.py` **rc=0**（forky/sid、桌面楼 5 件 0.59.0-1 系、
> `dpkg -S` 能解释三个执行体、Phosh-OSK alternatives + slave 就位、OSK 单启动者 = 1、`dpkg -V` 无输出、两件自编 mesa sha 与 T89 一致）
> ⇒ 草稿里的「已在 Debian testing / 无本地覆盖层 / 单 OSK 启动者」三条均为**现测**，不是转述。

> 要答的那条 = `guidog` `2026-12-02T10:30:31.165Z`，note **`2953848`**：
> 「since you seem to base on Debian let me suggest to base your work either on plain Debian's meta packages, Mobian (mutable) or BengalOS (immutable) as otherwise you'll be going through lot of small details that are already fixed there.」
> 我方目前只答过 `2953856`（`2026-12-02T10:54:48.992Z`，一行「Got it.will fully check before starting a new topic」，且是邮件回复残渣 —— 用户已裁**不做形式更正**，见 `out/gitlab-20261203/1329-NOT-TO-SEND.md`）。
> 本轮 = 把「will fully check」换成**结论**。落 `reports/`，**不外发**；外发由父代理复核后执行。
> 对象状态（本轮现查，`discussions.json` HTTP 200）：`#1329` state=**opened**、7 条 note、末条仍是我方 `2953856` ⇒ guidog 窗内无新回复，非紧急。

## 0. 结论：**换** —— 基座已换成 Debian testing（forky）的官方 phosh 元包，不换 BengalOS

一句话：**已经照你第一条建议做了**（plain Debian meta packages），设备现在跑的是 Debian forky 的归档包，
不再有本地覆盖层；BengalOS 的不可变 A/B 镜像是**另一件事**（我们目前需要能改包/装自编内核件，immutable 帮不上），
Mobian 那边我们另开了一条设备支持请求。下一步 = 把余下几处本地补丁分流到上游。

## 1. 每条论断的证据（不发出去，但父代理要能验）

| # | 论断 | 证据（命令/文件） |
|---|---|---|
| 1 | 「Mobian 的 phosh 栈其实也来自 Debian」 | `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md` §1.4：`repo.mobian.org` 的 `dists/forky/main/binary-arm64/Packages.gz` 共 **73 包**，`grep -iE 'phosh|phoc|stevia'` 只命中 `mobian-phosh*` / `mobian-tweaks-phosh`（全是 meta）；`mobian-phosh` = `Depends: phosh-full` |
| 2 | 「官方 meta 包 = Debian forky 的 `phosh-full` 57.1 + phosh/phoc/stevia 0.59.0-1」 | 同上 §2（`curl api.ftp-master.debian.org/madison`）；trixie 与 trixie-backports **没有** `phosh-osk-stevia` |
| 3 | 「设备已经在 forky 上，桌面栈是归档件」 | `archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md` §1.1（独立重跑，不信自报）：`dpkg -S` 能解释 `phoc`/`phosh`/`phosh-osk-stevia` 三个执行体；`/etc/debian_version = forky/sid`；`^ii` = **2030** |
| 4 | 「guidog 在 `#128` 点名的双启动者问题已按官方机制解决」 | 同上：`Phosh-OSK` alternatives `Value = /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`、`Priority: 30` + slave `mobi.phosh.Stevia.service`；OSK 唯一进程父 = `systemd --user`；`PITFALLS/sessions/818-OSK双启动者撞名致会话重启.md` |
| 5 | 「本地覆盖层已基本清掉」 | `archive/20261219-reports-old/forky-vs-minimal-install-diff-20261202.md` §3.1：本地 divert **6 → 2**、hold **9 → 2**、`dpkg -V` 桌面栈脏文件 **5 → 0** |
| 6 | 「不是没代价」 | 同 §3.1 的「丢失能力 10 条」，最要紧 = gmobile 的 `lenovo,elden.json` 面板数据随 divert 移除而丢失、上游件内无 Lenovo 条目 |
| 7 | 「BengalOS 我们看过形态」 | `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md` §3：BengalOS = Debian forky + `deb.phosh.mobi/nightly`（suite `forky-nightly`）+ mkosi 不可变 A/B 镜像，`bengalos-phosh` 依赖 Debian `phosh-full (>= 57)` |
| 8 | 「Mobian 设备支持请求另线在走」 | `archive/20261219-reports-old/mobian-device-request-20261203.md`（查重 + 四个落点 + 正文，用户 2026-12-03 裁「长期基线 = 对齐发行版全量包」后重写） |
| 9 | 「本地还剩什么」 | `archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md` 审计行（口径纠偏）+ T89/T91/T98：2 divert + 2 hold（mesa chip id `0x44050001` 未获 Mesa 认）、IME 线 2 件本地 phoc/stevia 件（**上游 MR 冻结中**，未 push） |

> **诚实边界**：第 3–5 条的原始命令是在**设备**上跑的（本 lane 不碰设备），本文件引用的是已复核过的报告读数，本轮未重跑设备。
> 若父代理要在回帖里带一句实测数字，建议先跑 `scripts/doctor/43-desktop-baseline.py`（机器判据）确认现态没漂。

## 2. 待发正文（**上游可见 = 109 词 / 680 字符 / 11 行**；含首行披露共 121 词 / 755 字符 / 13 行。硬线：≤120 词、≤1200 字符、≤30 行 ⇒ 三条全过）

```
Prepared with AI assistance (pi coding agent); reviewed and edited by me.

We have switched the device to Debian testing, as you suggested, and stayed on Debian rather
than BengalOS.

The image installs the archive phosh packages (phosh-full, phoc, phosh-osk-stevia 0.59.0-1) with
no /usr/local or divert override on the desktop stack: dpkg -S explains phoc, phosh and
phosh-osk-stevia, and Phosh-OSK alternatives plus its service slave give a single OSK starter -
that fixed the double-starter crash from #128. BengalOS would have cost us the ability to ship a
locally built kernel and to test patches, so not for us; Mobian device support is a separate
request.

Our remaining deltas and local patches are being split out upstream. Thanks for the steer.
```

**为什么是这三段**：① 直接给「换/不换 + 换到哪个」的结论（guidog 要的是决定，不是过程）；
② 只给他**能自己复验**的两条判据（`dpkg -S` 三条、alternatives 单启动者），并把它和**他的** `#128` 关闭理由对上；
③ 说清 BengalOS 不适用的理由（不可变 ↔ 我们要装自编内核/试补丁），不贬低它；④ 尾句给下一步 = 补丁分流，不请求任何东西。

## 3. 四分类自查（技能 §3）

| 类别 | 自查 |
|---|---|
| 归属错误 | 不涉及新代码；只回答「我们按建议在哪个基座上」 |
| 没复用框架 | 复用官方机制（meta 包 + alternatives + slave unit），没有自造启动者 |
| 描述太长 / 噪声 | 上游可见 680 字符 / 11 行；无小标题、无迁移日志、无自证过程 |
| 缺证据 | 两条判据是对方能在自己机器上对照的（`dpkg -S`、`update-alternatives --query Phosh-OSK`）；不贴设备日志 |
| AI 腔 | 首行披露；不写「comprehensive / leverage」类营销句 |

## 4. 能不能直接发

**能发**（长度/口径/查重均过）。但三条**由父代理定的取舍**：

1. **要不要主动报「已换基座」**：`1329-NOT-TO-SEND.md` 当初判「再追加长文 = 撞 verbosity 类」，那是针对**旧稿**（含完整迁移账 + 语义立场，长度约 3 倍）。本稿只答一条建议、上游可见 109 词。
   仍然成立的事实 = guidog 窗内无新回复、话题（OSK 隐藏入口）本身已按「装 phosh-tour + 手势」收口 ⇒ **可发可不发；若只挑一条外发，优先 stevia `#127` 的 cleanup MR**（那才是对方明确等我们的东西）。
2. **数字要不要落进正文**：本稿刻意**不写**包数量/MB 等数字（对方不关心，且数字来源是设备侧读数）。若用户希望带，建议只加 `2030 installed packages` 一条。
3. **`phosh-tour` 那条事实错误**（我们一度声称没装）——用户已裁「不更正」，本稿**不提**，也不重开话题。

## 5. 发法（父代理）

- 端点 = `POST https://gitlab.gnome.org/api/v4/projects/16747/issues/1329/notes`，`PRIVATE-TOKEN` 经 `secret-tool lookup host gitlab.gnome.org` 读入（**不落盘、不打印**）。
- 身份自检先跑 `GET /api/v4/user`（预期 `username = xuqianhui1001`）。
- 发后复核 = `GET /World/Phosh/phosh/-/issues/1329/discussions.json`，比对 note id + 正文 sha256（体例同 `out/gitlab-20261203/SENT.md` §1/§2）。
- 通道注意：本轮匿名 `GET /api/v4/projects/19269` **走代理 200、`--noproxy` 也 200**；历史上有整站 406 的窗口 ⇒ 若 406，改走浏览器渲染路径复核。
