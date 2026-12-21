# D18 上游化评估：键盘设置四类控制面「该问谁 / 只是打包 / 不该上游」

> 2026-11-30 ｜ 叶级评估 lane（**纯主机侧**：零设备动作、零 commit、零发信、零 MR、零 issue、零评论）
> 写入白名单 = 本文件；仓内其它文件一字未改（`git status` 只多本文件，见 §3.5）。
> 现役件只读：`TASKS/dim/D18.md`、`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md`、`archive/20261219-reports-old/haptic-sound-fix-20261130.md`、
> `PITFALLS #791`、`packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings`（851 行）、
> `scripts/deploy-haptic-sound.sh`、`patches-userland/stevia-059-20261129/`、`build/sync-stevia-20261129/`（上游 v0.59.0 树）。
> 上游取证 = 只读 REST/raw（`gitlab.freedesktop.org`、`gitlab.gnome.org`、`sources.debian.org`、`bugs.debian.org`、`git.kernel.org`、`specifications.freedesktop.org`）；
> `gitlab.gnome.org` 需 `-x http://127.0.0.1:7890`，fd.o/kernel.org 直连即可。**每条结论附 file:line / commit / 版本号**。

---

## §0 一页：四行表 + 推荐动作排序

### 0.1 四行表（归属判定 + 最小可投递物）

| # | 控制面 | 归属判定 | 上游对象（唯一正确收件） | 上游现状（带证据） | 最小可投递物 | 上游合入后能撤的本机件 |
|---|---|---|---|---|---|---|
| **1** | 震动强度 | **只是本机打包/版本问题**（上游早已修，我们重复造了一条规则） | `feedbackd`（`gitlab.freedesktop.org/feedbackd/feedbackd`） | **`ATTRS{name}=="aw86927-haptics"` 已在 `data/72-feedbackd.rules:13`**，commit `7a6b113a`（2025-08-22），首发 **v0.8.5**；Debian **trixie 0.8.2-1 没有**（`data/90-feedbackd.rules` 里 `aw86*` 命中 **0**，vibra 行 3 条）、**sid/forky 0.8.11-1 有** | **不提 PR**（会被指回 0.8.5）；可选 = Debian wishlist（升级/backport 请求，草案 **U4**） | `/etc/udev/rules.d/99-elden-haptics.rules`（升级后可删） |
| **2** | 按键声音 | **上游内容缺口**（不是 Debian 打包问题，也不是 stevia 的事） | `xdg/xdg-sound-theme`（`gitlab.freedesktop.org/xdg/xdg-sound-theme`） | 命名规范定义了 `button-pressed`/`button-released`（Sound Naming Spec 输入反馈表），但**上游 `stereo/` 无此文件**（33 项 = `Makefile.am` + 32 个 `.oga`）；Debian sid 0.8-7 文件清单 36 个 `.oga` + `index.theme`，**`button-*` 命中 0**；BTS unstable **0 报告** | **上游 issue**（草案 U2；现有 10 个 open issue 含 #5「New sounds」可挂靠） | 本机 `button-pressed.oga`（4565 B，`0c8bcbcd…a781d`） |
| **3** | 词库引擎 | **混合**：装新引擎 = 本机可做（`pipe` 就是外部进程协议）；**引擎注册/更富协议 = 上游**（试错成本低，但**不必新开 issue**） | `phosh-osk-stevia`（`gitlab.gnome.org/World/Phosh/stevia`） | 引擎名是硬编码 if/else（`src/pos-completer-manager.c:92/112`）；上游 **#28「Make completers loadable modules」（2024-01-07, open）**、**#57「Add a DBus completer」（2025-05-02, open, label `helpwanted`）** | 给 **#57** 提 MR（或 pipe 协议加 surrounding-text 字段），草案 U3 | 无（我们的 pipe 后端是正路，不是 hack） |
| **4** | 自定义功能键 | **混合**：**字符键 = 本机可做（上游文档化的 overlay，不需重编）**；**功能键（shift/回车/keypad/布局菜单）= 需补丁→上游** | `phosh-osk-stevia` | `doc/testing-layouts.md:1-25` 官方给 `G_RESOURCE_OVERLAYS=/mobi/phosh/stevia/layouts=$PWD` 换布局；功能键在 gresource UI + C 里（`src/ui/keypad.ui`、`pos-keypad.c`），**layout JSON 不含功能键**；上游 **#96「Allow to replace built-in layouts」（open, `4. Newcomer`/`helpwanted`）**、**#62「Move special keys to layouts」（open）** | 我们现成两枚补丁：`layout/0006` = **修上游 open bug #127**（首选）；`layout/0004` keypad 布局菜单键 = 新功能（先问 #96） | 上游吸收后撤 `patches-userland/stevia-059-20261129/layout/000{4,6}*` |

### 0.2 推荐动作排序（草案只写，不发）

> 编号对应：`A*` = 动作（本节排序），`U*` = §2 的投递草案；**A1→U1(§2.4)、A2→U2(§2.2)、A3→U3(§2.3)、A4→U4(§2.1)**；**A5 无草案**（不做），U5/U6(§2.5/§2.6) = 备选。

| 序 | 动作 | 类型 | 为什么排这个位置 | 风险 |
|---|---|---|---|---|
| **A1 → U1** | 给 **stevia #127 提 MR**（用我们已在 0.59 上跑过的 `layout/0006-backspace-via-input-method.patch`） | 上游 MR | 上游**已经开了同一个 bug**（#127 open），我们有现成且已在机上回归的修法；成功后**常驻下游补丁少一枚**，纯收益 | 低（单维护者 agx；`delete_surrounding_text` 长度单位=字节，MR 描述里要写明中文多字节只保证不炸） |
| **A2 → U2** | 给 **xdg/xdg-sound-theme 开 issue**（补 `button-pressed`/`button-released`，可附我们那枚 CC0/合成素材作为讨论起点） | 上游 issue | 这是「按键音」唯一能删掉本机补件的路；成本 = 一次 issue | 中（上游 2024-01 后低活跃；维护者可能更想要"设计过的音效"而非 30 ms 双频脉冲；也可能被判为"下游主题自行提供"） |
| **A3 → U3** | 给 **stevia #57 提 MR / 或只评论补 pipe 协议缺口** | 上游 MR/评论 | 词库引擎的真缺口（选区、退格音节、无尾随空格回填）只能修在协议层；已有 issue 承接，**不需新开** | 中（涉及 IM 协议语义，评审会问 `surrounding text` 能力协商） |
| **A4 → U4** | `feedbackd` **包升级**（trixie 0.8.2-1 → sid/forky 0.8.11-1，需 3 个 deb，见 §1.1.5） | **打包动作，不是上游化** | 上游修复确实在 0.8.5+，但直接从 sid 抓包有 glibc/shlibs 未知 + **行为变化**（见 §1.1.6），不值得抢在 U1–U3 前面 | 中（3 包 sid 拉取；`allow-important` 默认值变了 ⇒ 我们 GUI 的 `profile` 语义会失效，必须先复验） |
| **A5** | 提 **aw86927 udev 规则 PR** | ❌ **不做** | 上游 0.8.5 已有逐字同义行（`7a6b113a`）；提了只会被回「already fixed」 | — |

**一句话**：四类里 **1 类根本不该问上游（本机版本落后）**、**1 类是上游内容缺口（该问 xdg/xdg-sound-theme）**、**2 类是真上游对象但上游已开 issue（该去贡献 MR，不该新开）**；**最该先做的是 A1（stevia #127 MR，现成补丁修上游 open bug）**。

---

## §1 逐项证据

### 1.1 震动强度 —— 上游早就修了，我们那条 udev 规则是「重复造」

#### 1.1.1 上游仓现在在哪（三处旧指针已过期）

| 指针 | 现态 | 证据 |
|---|---|---|
| `gitlab.gnome.org/sigxcpu/feedbackd` / `GNOME/feedbackd` | **不是** canonical（`GNOME/feedbackd` 302；API 搜索只找到 lorry 镜像） | `curl https://gitlab.gnome.org/api/v4/projects?search=feedbackd` → 仅 `guidog/libfeedback-rs`、`Infrastructure/Mirrors/lorry-mirrors/source_puri_sm/Librem5/feedbackd` |
| `source.puri.sm/Librem5/feedbackd` | **已停**（main 只剩 README.md） | README：`As of 2025-04-20 Upstream development moved to FDO's gitlab. The new location for code and issues is at https://gitlab.freedesktop.org/agx/feedbackd/` |
| **`gitlab.freedesktop.org/feedbackd/feedbackd`**（= `agx/feedbackd`，同仓不同命名空间） | **canonical**，default branch `main`，last activity 2026-11-26 | `GET /api/v4/projects/feedbackd%2Ffeedbackd` → `default_branch: main` |

Debian 侧同源：`debian/control` 的 `Homepage: https://gitlab.freedesktop.org/agx/feedbackd`、`Vcs-Git: https://salsa.debian.org/DebianOnMobile-team/feedbackd.git`（0.8.11-1）。

#### 1.1.2 关键事实：`aw86927-haptics` 的规则上游已有（v0.8.5 起）

- 上游 `data/72-feedbackd.rules:13`（v0.8.11 / main）：
  `SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT}=="1", SUBSYSTEMS=="input", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"`
- 加它的 commit = **`7a6b113a`「udev: Add rule for AW86927」2025-08-22**（同一提交序列里还有 AW86224 `88883287` 2026-10-27、AW8695、isa1200、CS40L20…）。
- **首发版本 = v0.8.5**（tag `eb02a735`，2025-09-30）：按 tag 取文件 `?ref=v0.8.5` 的 `data/90-feedbackd.rules` 命中 `aw86927` **1 行**；`?ref=v0.8.2`（tag `d7d39d18`，2025-05-10）命中 **0 行**。
- 文件改名：`data/90-feedbackd.rules` → **`data/72-feedbackd.rules`**，commit `01c2aad1`「data: Move udev rule to 72」（2025-10-05，首发 v0.8.6）。

#### 1.1.3 本机为什么没生效 = Debian trixie 的包太旧（版本对照，全部现查）

| 面 | 版本 | `aw86927` 规则 | 证据（逐字） |
|---|---|---|---|
| 本机 Debian 13 trixie | `feedbackd 0.8.2-1` | **无** | `sources.debian.org/data/main/f/feedbackd/0.8.2-1/data/90-feedbackd.rules`：`grep -cE 'aw86'` = **0**；`grep -c vibra` = **3**（platform-vibrator / drv2624 / spmi_haptics） |
| Debian sid/forky | `0.8.11-1` | **有** | 同路径 `0.8.11-1/data/72-feedbackd.rules`：`:11` aw86224、**`:13` aw86927**、`:15` aw8695 |
| Debian suite 归属 | — | — | `sources.debian.org/api/src/feedbackd/` → `0.8.11-1 ['forky','sid']`、`0.8.2-1 ['trixie']`、`0.0.3-1 ['bookworm']`；**无 backports 行** |

⇒ `archive/20261219-reports-old/haptic-sound-fix-20261130.md`（含其附录「上游化备料」草稿）与 `PITFALLS #791` 的**技术判断仍然正确**（trixie 的 0.8.2 确实没有这条），但**「要向 feedbackd 提 udev PR」这个结论已过期**：上游 2025-08-22 就加了，**v0.8.5 首发**。

#### 1.1.4 上游对「设备专用 udev 规则」的态度（问题①的正面回答）

**收，而且这是该文件的常态工作流**：该 rules 文件 24 条历史 commit（`?path=data/72-feedbackd.rules`）里，绝大多数是「加一台设备的 name 匹配」——

`8e69e4d0` gpio/pwm-vibrator 对齐、`61660d86` 更多 haptic 驱动、`30bafbfe` Google Sargo、`9007766f` OnePlus enchilada/fajita、`7a6b113a` AW86927、`8c27a8f5` alert slider、`f1ee7b18` isa1200、`8c644f2a` spmi→pmi8998、`9a5d0daf` CS40L20、`88883287` AW86224。

⇒ 「设备专用 name 匹配」不需要先讨论「抽象成通用 FF 探测」，**直接加一行就是被接受的形状**（`archive/20261219-reports-old/haptic-sound-fix-20261130.md` 附录里「b) 通用 FF 匹配」的提案因此没有讨论价值：上游用 15 条具名行明确选了 a 路线）。
⇒ 但正因为如此，**我们的 `aw86927` 行已经在里面了**，再提 = 重复。

- 通用性确认：整套规则全是「具名 + `FEEDBACKD_TYPE=vibra`」三元组，没有任何 `ID_INPUT_FF`/`capabilities/ff` 式探测；反馈设备枚举完全由 udev 属性驱动（`src/fbd-dev-vibra.c`、`src/fbd-dev-leds.c` 走 `g_udev_client` + `FEEDBACKD_TYPE`）。

#### 1.1.5 「升级包」与「提规则 PR」是两条互斥的路（按父代理要求分开写）

**(A) 升级发行版包 —— 是打包动作，不是上游化**

- 需要 **3 个 deb**（不是 1 个）：`feedbackd_0.8.11-1_arm64`、`feedbackd-common_0.8.11-1_all`（`Depends: feedbackd-common (>= ${source:Version})`）、以及 `feedbackd-device-themes_0.8.10-1_all`——因为 0.8.11-1 带 **`Breaks: feedbackd-device-themes (<< 0.8.5~)`**，而 trixie 现装的是 **`0.8.3-2`**（`sources.debian.org/api/src/feedbackd-device-themes/`），不换就冲突。
- 未验证项（**必须现查，别当已知**）：0.8.11 的 `${shlibs:Depends}` 是否超 trixie 的 glibc/libglib/glib 版本。查法（主机侧即可）：`dpkg -I feedbackd_0.8.11-1_arm64.deb | grep Depends`，或设备上 `apt-get install -s ./feedbackd_0.8.11-1_arm64.deb`。
- 收益：本机 `99-elden-haptics.rules` 可删（上游那份更严格，多 `SUBSYSTEMS=="input"`）；顺带拿到 0.8.3→0.8.11 的 8 个月修复。

**(B) 向上游提 aw86927 规则 PR —— 不做**

- 拒收理由会是「已在 v0.8.5」（`7a6b113a`）；就算提，也只是把上游那行重打一遍。
- 唯一**还站得住的**上游小件：rules 文件里 AW86927 那行的注释仍写 **`# Awinic AW86927 driver (not mainline)`**，但内核驱动 **2025-09-27 已进 mainline**（`drivers/input/misc/aw86927.c`，commit **`52e06d564ce6`**，作者 Griffin Kroah-Hartman / 合并 Dmitry Torokhov；`?h=v6.18` 有文件、`?h=v6.17` 404 ⇒ 首发 v6.18；后续 `Input: aw86927 - respect vibration magnitude levels` 2026-04-01）。⇒ 可选草案 **U6-Opt：一行注释更正 MR**（`(not mainline)` → 删掉），价值极低，只作为「顺手清理」备选。

#### 1.1.6 ★升级的行为陷阱（这一条决定 U4 的排序）

`org.sigxcpu.feedbackd` 的 `allow-important` 默认值变了：

- 0.8.2-1：`['org.sigxcpu.FbdAlertSlider', 'org.gnome.clocks']`
- 0.8.11-1：`['mobi.phosh.Shell', 'mobi.phosh.Stevia', 'org.sigxcpu.FbdAlertSlider', 'org.gnome.clocks', 'sm.puri.OSK0']`（commit `4ba029df`「Allow Stevia OSK to override the global feedback level」2025-07-16 + `56059b36` 扩到所有 OSK，均 ≤ v0.8.5）

Stevia 每次按键都 `lfb_event_set_important(TRUE)`（`build/sync-stevia-20261129/src/pos-input-surface.c:221`）⇒ **升到 ≥0.8.5 后，OSK 按键事件会绕过全局 `profile`**，即我们 GUI 现用的「`profile` = 按键声音开关」（`elden-kbd-settings:57-58`、`:244-253`）**在新版上会失效**（`profile=silent` 不再静音按键）。

正确旋钮（上游自有、我们没用上）：**per-app profile schema** —— `src/fbd-feedback-manager.c:33-34`：`APP_SCHEMA = "org.sigxcpu.feedbackd.application"`、`APP_PREFIX = "/org/sigxcpu/feedbackd/application/"`，schema 里只有 `profile` 一键（`choices full/quiet/silent`），路径按 app-id 定位 ⇒ 「只关按键音」= 对 `mobi.phosh.Stevia` 这个 app-id 设 `silent`，不动全局。
（对照：`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §8.3 写「要做仅按键开关需 per-user 主题覆盖 `~/.config/feedbackd/themes/`」——**这个说法也偏了**：上游给的是 per-app profile，不需要动主题。）

#### 1.1.7 该不该上游：结论

- **上游化对象**：`feedbackd`（规则已在）+ Debian 包（版本）。
- **我们重复造了吗**：是。`scripts/deploy-haptic-sound.sh:29-39` 生成的 `/etc/udev/rules.d/99-elden-haptics.rules` 与上游 v0.8.5+ 那行**语义逐字相同**（只差 `SUBSYSTEMS=="input"` 与注释）。
- **缺什么**：本机什么都不缺（已实测 `FEEDBACKD_TYPE=vibra` + feedbackd 持 fd + `ffrumble` 阳性对照）；缺的只是「发行版落后 3 个小版本」这条账。
- **最小可投递物**：无上游件；可选 Debian wishlist（草案 U4-Debian，§2.1）。
- **预测维护者反应**：若真提 udev PR → 大概率 Kim/agx 回「already in 0.8.5, please update」并关闭；若提 Debian 升级请求 → DebianOnMobile 团队会说要等 trixie point release / 自己从 sid 抓（他们自己就是 uploaders）。
- **风险**：升级带 §1.1.6 的行为变化；不提 PR 的唯一代价 = 本机继续持有一条重复规则（成本≈0）。

---

### 1.2 按键声音 —— 上游内容缺口，收件人是 XDG 音效主题（不是 Debian，也不是 stevia）

#### 1.2.1 责任链（决定「问谁」）

`Stevia 按键 → lfb_event_new("button-pressed")`（`src/pos-input-surface.c:220-222`，**只有这一条**反馈链）
`→ feedbackd 0.8.2 主题 default.json full 档 = {"event-name":"button-pressed","type":"Sound","effect":"button-pressed"}`
`→ libgsound → libcanberra → 主题 "freedesktop" 的 /usr/share/sounds/freedesktop/stereo/button-pressed.oga`
⇒ 缺的**只是一个音效文件**。Stevia 侧无声音键（`data/mobi.phosh.osk.gschema.xml` 全文件无 `sound`/`click` 键，实测 `grep -c 'sound\|keyclick'` = 0；`gsettings list-recursively mobi.phosh.osk` 6 键、无 sound），上游也**没有任何关于按键音的 issue**（`?search=sound` 返回空；`?search=haptic` 只有 **#80「Introduce a haptic feedback on a key touch」——2026-01-08 创建、同日 closed**，因为已由 lfb 链实现）。

#### 1.2.2 是「Debian 打包问题」吗？——**不是**（问题②的正面回答）

| 检查 | 结果 | 证据 |
|---|---|---|
| 上游是否本就没有 | **上游就没有** | `gitlab.freedesktop.org/xdg/xdg-sound-theme` master `stereo/` 共 33 项 = `Makefile.am` + **32** 个 `.oga`，**无 `button-*`** |
| Debian 是否删了文件 | **没有**（照抄上游 + 只加一个符号链接） | sid 0.8-7 文件清单 = `index.theme` + **36** 个 `.oga`（`grep -c '\.oga'` = 36），`button-*` **命中 0**；`debian/` 目录清单 = changelog/control/copyright/docs/gbp.conf/rules/salsa-ci.yml/`.links`/source/upstream/watch ⇒ **无 `patches/` 目录**（`source/format` = `3.0 (quilt)` 但零 patch ⇒ 没改上游内容）；`debian/sound-theme-freedesktop.links` 全文只有一行 `audio-channel-front-center.oga → audio-channel-mono.oga` |
| 规范是否要求这个事件 | **定义了，但没标"必须提供文件"** | Sound Naming Spec（`https://specifications.freedesktop.org/sound-naming/latest/`，输入反馈表）逐字：`button-pressed` = "The sound used when a button is pressed."、`button-released` = "The sound used when a button is released." |
| 是否有别的包提供 | Debian 全库内容搜索 **无任何包** 提供 `button-pressed.oga`（scout 复核） | — |
| 是否已有 bug | **Debian BTS 0 条**（`pkgreport.cgi?pkg=sound-theme-freedesktop;dist=unstable` → "No reports found!"）；上游 10 个 open issue 无此主题 | — |
| 缺文件时有没有兜底 | **没有**：libcanberra 0.30 `sound-theme-spec.c` 的 `DEFAULT_THEME`/`FALLBACK_THEME` 都是 `"freedesktop"`（它就是兜底根）⇒ 缺失 = 静音 | scout 复核（`libcanberra 0.30` tarball） |

⇒ **结论：属于上游（xdg/xdg-sound-theme）内容缺口**。Debian 只能以 `patch` 形式补（并被标 `upstream` 转发），**技术上不如直接上游**；但 Debian 侧 bug 可作并行「让发行版先带上」的短期压力（BTS 现在 0 条，提了是首条）。

#### 1.2.3 我们的本机补件是什么、会不会被打回

- 本机 `/usr/share/sounds/freedesktop/stereo/button-pressed.oga`：**4565 B**、sha256 `0c8bcbcd4276e4a85b918a4678ac0012bcd670374c0f718db913b30872aa781d`、30 ms 双频（1900+1400 Hz）指数衰减、44100 Hz Vorbis 立体声（`archive/20261219-reports-old/haptic-sound-fix-20261130.md` §2）。
- 位置决定它**必被覆盖**：`sound-theme-freedesktop` 升包（0.8-6→0.8-7）会重写该目录 ⇒ 必须靠 `scripts/deploy-haptic-sound.sh` 重放（现状已这么安排）。
- 0.46 期的自制补丁 `patches-userland/zh-ime-rime-20261123/sound/0002-osk-stub-keypress-sound-hook.patch` **已作废**（0.59 用 lfb 链吸收了语义，见 `patches-userland/stevia-059-20261129/README.md` §1「未重落地（有意）」）⇒ **这枚 patch 绝不能上游**（会与上游既有 lfb 通路冲突）。

#### 1.2.4 该不该上游：结论

- **上游化对象**：`xdg/xdg-sound-theme`（音效内容）；`feedbackd` 无需动（它的 default.json 已经指向 `Sound(button-pressed)`，设计正确）。
- **现状**：上游缺文件；我们没重复造「机制」，只补了一个「内容物」。
- **最小可投递物**：一条 issue（草案 U2，§2.2），附「我们的 30 ms 合成件可作起点/或请维护者指定素材来源与许可」。合入后本机补件可删。
- **预测维护者反应**：中性偏慢。该仓 2024-01 后低活跃（10 个 issue 全 open，含 #5「New sounds」、#8「Let's complete phone-* sounds」——说明「补音效」是它接受的议题类型）；阻力点会是①许可/来源（我们那枚是 ffmpeg 合成，可声明 CC0，但维护者可能想要「设计过的点击音」）；②有人会说「按键音本来就该由主题/桌面自己决定」。**保底判断**：即便被拒，本机补件成本≈0（4.5 KB + 部署脚本已在），不构成阻塞。
- **风险**：低。

---

### 1.3 词库引擎 —— 「新增引擎需上游」这句话要拆成三级

#### 1.3.1 现查事实

| 事实 | 证据 |
|---|---|
| 引擎名 list 是硬编码 if/else（`pipe` / `hunspell`） | `build/sync-stevia-20261129/src/pos-completer-manager.c:92`（`g_strcmp0(name,"pipe")`）、`:112`（`"hunspell"`） |
| **`pipe` 本身就是「外部进程」扩展点** | `src/completers/pos-completer-pipe.c` 注释逐字：「This completer feeds the preedit to standard input of the given executable and reads the possible completions from standard output.」 |
| 我们正是这么接中文的 | `mobi.phosh.osk.Completers default='pipe'` + `Completers.Pipe command=/usr/local/bin/elden-pinyin-completer`（`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §1.3） |
| 上游已知「引擎应可加载」 | **#28「Make completers loadable modules」**（2024-01-07, open）："We want completer to be loadable so phosh-osk-stub doesn't need to depend on all the libraries for the different scripts." |
| 上游已知「要更富协议的 completer」 | **#57「Add a DBus completer」**（2025-05-02, open, label **helpwanted**）："…similar to the pipe completer that allows to get completions from a DBus service. **In contrast to `pipe` we could support surrounding text**…" |
| 上游已有中文输入相关 open issue | #108「Support for Chinese word completion」、#109「Allow expanding the completion list for chinese」、#123「uim: Adding Mozc as Japanese input method?」 |

#### 1.3.2 判定（三级）

1. **「装一个新引擎」= 本机可做，不需上游**：写个读 stdin/写 stdout 的脚本 + `gsettings set mobi.phosh.osk.Completers.Pipe command ...`。
2. **「在 UI/运行期注册任意引擎名」= 需上游**，但**已有 #28 承接**（loadable modules），投递形式 = MR，不是新 issue。
3. **「细化参数（选区、退格音节、候选点击无尾随空格）」= 需上游协议扩展**，#57 已承接（"could support surrounding text"）。我们自己的可行性结论一致：`archive/20261219-reports-old/stevia-pipe-completer-feasibility-20261129.md` §3 把缺口收敛成「~30 行补丁形状」。

⇒ 现役 GUI 里「可切换范围 pipe/hunspell/空 ⇒ 需上游」（`elden-kbd-settings:757`、`:766-768`）这个 **UI 文案只对了一半**：切不动的不是「引擎」，而是「引擎注册表」；换引擎完全可做（pipe）。

#### 1.3.3 该不该上游：结论

- **上游化对象**：`phosh-osk-stevia`（`World/Phosh/stevia`）；**不新开 issue**，直接在 #57（或 #28）下投 MR/补 comment。
- **最小可投递物**：草案 U3（§2.3）——优先「给 pipe 协议加 surrounding-text / selection 能力」的 MR 提案，其次才是 DBus completer。
- **预测维护者反应**：#57 已挂 `helpwanted` ⇒ 欢迎贡献；阻力在协议语义（`delete_surrounding_text` 字节 vs 字符，正是我们 #127 也要解释的同一件事）。
- **风险**：中（评审会追问能力协商与兼容）；**不做也不阻塞**（中文已用 pipe 跑通）。

---

### 1.4 自定义功能键 —— 我们的「需上游」结论过粗，一半是本机可做

#### 1.4.1 现查事实（这是本 lane 发现的最大口径修正）

| 事实 | 证据 |
|---|---|
| **字符键 = 每个 layout 一份 JSON，装在 gresource 里**，运行时按 id 取 | `src/pos-osk-widget.c:2013` `"/mobi/phosh/stevia/layouts/%s+%s.json"`、`:2015` `"/mobi/phosh/stevia/layouts/%s.json"`；`src/phosh-osk-stevia.gresources.xml` 列出全部 `layouts/*.json` |
| **上游文档化了「不重编换布局」** | `doc/testing-layouts.md:1-12` 逐字：`G_RESOURCE_OVERLAYS=/mobi/phosh/stevia/layouts=$PWD phosh-osk-stevia --replace`，并给出 `GLib-GIO-Message: Mapped file … as a resource overlay` 的验证输出 |
| **功能键不在 layout JSON 里**（shift/return/空格/退格/布局菜单由代码与 UI 模板加） | 上游 **#96** 描述逐字：「Currently keys like shift, return, etc are added automatically」；`src/ui/keypad.ui`（数字键盘 grid）、`src/ui/input-surface.ui` 承载这些按钮 |
| 上游把「功能键进 layout」列为路线步骤 | **#96「Allow to replace built-in layouts」**（open，label `4. Newcomer`/`helpwanted`）步骤 1 = 移到 #62 **#62「Move special keys to layouts」**（open, 2025-05-24） |
| 我们已经在打功能键补丁 | `patches-userland/stevia-059-20261129/layout/0004-keypad-menu-key.patch`（给 keypad 加布局菜单键，注释逐字「Upstream's keypad has no layout menu key」） |
| 我们有现成补丁**修的是上游 open bug** | `layout/0006-backspace-via-input-method.patch`（改成 `pos_input_method_delete_surrounding_text`，注释指明 IM 活跃时不许把 `KEY_BACKSPACE` 当文本发）↔ 上游 **#127「Keypad backspace types "KEY_BACKSPACE" as text when an input method is active」（open）** |

#### 1.4.2 判定

| 子面 | 归属 | 理由 |
|---|---|---|
| 改/加**字符键**（自定义键位、加语言、临时布局） | **本机打包问题** | `G_RESOURCE_OVERLAYS` 是上游文档化机制（`doc/testing-layouts.md`）；落地方式 = 一个 wrapper 或 systemd user env，不改源码、不重编 |
| 增删/改**功能键**（shift/回车/箭头/keypad/布局菜单） | **需补丁 → 上游** | 在 gresource UI + C 里；上游自己承认不灵活（#96/#62 open） |
| 运行期 UI 里「编键」 | **需上游**（可选，不是本版必需） | #96 步骤 2/3（key-width、非 overlay 的替换）未做 |

⇒ 现役 GUI 文案「Stevia 0.59 的 grid 键编译进 gresource，改布局要重编 phosh-osk-stevia；无 gsettings/配置文件入口」（`elden-kbd-settings:775-778`）**必须改**：对字符键它是错的（有 overlay 入口，只是不是 gsettings）。

#### 1.4.3 该不该上游：结论

- **上游化对象**：`phosh-osk-stevia`。
- **最小可投递物**：**首选 `0006` → #127 的 MR（bug fix）**；次选 `0004`（keypad 布局菜单键）作为 #96 的一小步（新功能，需先问方向是否与 #96 步骤 1/2 冲突）。
- **预测维护者反应**：agx 单维护者 + MR/CI 活跃；**#127 是 open bug + 我们有已回归补丁 ⇒ 过审概率最高的上游件**。`0004` 属新 UI 元素，可能被要求并入 #96 的路线（"more flexible"）而非单独加键。
- **风险**：低（0006）/中（0004）。

---

## §2 可投递物草案清单（**只写草案，不发**）

> 三条前提（项目规则）：① 开头如实披露 AI 辅助；② 每条论断附可复现证据；③ 逐条回应意见。
> 以下全部**未投递**（零 issue / 零 MR / 零邮件 / 零评论，发布需父代理与用户放行）。

### 2.1 U4-Debian（可选，非上游；对应动作 A4）：feedbackd 升级/backport 请求

```
Package: feedbackd
Version: 0.8.2-1
Severity: wishlist
Tags: upstream
X-Debbugs-CC: debian-on-mobile-maintainers@lists.alioth.debian.org

Subject: feedbackd: trixie's 0.8.2 lacks the aw86927 haptics udev rule (fixed upstream in 0.8.5)

Upstream added ATTRS{name}=="aw86927-haptics" to the vibra matchers in
commit 7a6b113a ("udev: Add rule for AW86927", 2025-08-22), first released
in v0.8.5. trixie ships 0.8.2-1, whose data/90-feedbackd.rules has no Awinic
matcher at all, so on devices with the (now mainline, drivers/input/misc/
aw86927.c, v6.18) Awinic AW86927 controller feedbackd never opens the input
node and haptics stay silent.

Could the aw86927 matcher be backported to the trixie package, or a
0.8.11 upload be considered for trixie-backports? Note 0.8.11's rule file
was renamed to 72-feedbackd.rules (01c2aad1) and it Breaks
feedbackd-device-themes (<< 0.8.5~), so a full update needs
feedbackd-device-themes 0.8.10 too.

Reproducer (0.8.2-1):
  udevadm info /sys/class/input/event2 | grep FEEDBACKD_TYPE   # empty
  grep -c aw86 /usr/lib/udev/rules.d/90-feedbackd.rules        # 0
```

（**注意**：这条和 §1.1.5(B) 的 udev PR 不是一回事；Due 到 DebianOnMobile 团队自己就是 uploader，预期回复 = "等 trixie point release 或自行取 sid 包"。）

### 2.2 U2 上游 issue（对应动作 A2）：xdg/xdg-sound-theme 缺标准事件音

```
Repo: https://gitlab.freedesktop.org/xdg/xdg-sound-theme
Title: Add button-pressed / button-released to the freedesktop theme

The Sound Naming Spec defines button-pressed ("The sound used when a button
is pressed") and button-released as standard input-feedback events, but the
reference theme ships neither: stereo/ has 32 .oga files and no button-*.

This is observable as silence in practice: feedbackd's default theme maps
event button-pressed to Sound(button-pressed) in the "full" profile, and
libcanberra's DEFAULT_THEME/FALLBACK_THEME is "freedesktop", so a missing
file is simply silent (no further fallback exists). Result: on-screen
keyboard key presses are silent on any distro shipping this theme.

Debian ships the same content (sound-theme-freedesktop 0.8-7: 36 .oga,
no button-*), and there is no Debian bug about it — this looks like a pure
upstream content gap rather than a packaging issue.

Would you accept such files? I can provide a 30 ms two-tone decaying click
(44100 Hz, Vorbis, stereo, matching bell.oga parameters) as a starting
point, or follow whatever source/licensing rule you prefer for new assets
(e.g. CC0, recorded by me). Same question applies to button-released,
button-toggle-on/off, menu-click etc. from the same table.
```

### 2.3 U3 上游 MR/comment（对应动作 A3）：stevia 词库协议（#57 挂靠）

```
Repo: https://gitlab.gnome.org/World/Phosh/stevia   Issue: #57 (helpwanted)

Proposal outline (MR, not a new issue):
- Extend the pipe completer protocol with an optional surrounding-text /
  selection hint, so external engines can implement:
  (a) commit-without-trailing-space on candidate click,
  (b) syllable-aware backspace (currently only whole-preedit deletion),
  (c) context-sensitive punctuation.
- Backwards compatible: engines that ignore the extra input keep working.
- Alternatively pursue the DBus completer sketched in #57 with the same
  capability set.

Evidence available: a working pipe engine for Chinese
(mobi.phosh.osk.Completers default=pipe, Pipe command=…) plus the exact
list of behaviours that pipe cannot express today.
```

### 2.4 U1 上游 MR：stevia #127（**推荐先做 = 动作 A1**）

```
Repo: https://gitlab.gnome.org/World/Phosh/stevia   Fixes: #127

Title: input-surface: delete backspace through the input method, not as a
       KEY_BACKSPACE string

Two places:
- pos_input_surface_handle_backsapce(): when no IM is active, keep the
  virtual-keyboard keystroke; otherwise delete via
  pos_input_method_delete_surrounding_text(…, 1, 0, TRUE).
- on_keypad_symbol_pressed(): editing keys are not text — never send_string()
  them (this types the literal "KEY_BACKSPACE"); route backspace through the
  IM and keep other KEY_* as keystrokes.
Caveat to state honestly in the MR: delete_surrounding_text length is in
bytes, so multi-byte (CJK) deletion is only guaranteed not to crash; the
semantics are up to the compositor.
Patch: patches-userland/stevia-059-20261129/layout/0006-backspace-via-input-method.patch
Rebased on v0.59.0 and exercised on aarch64 (multi-byte Chinese input).
```

### 2.5 U5 上游 MR（先问方向）：stevia #96 的一小步

```
Repo: https://gitlab.gnome.org/World/Phosh/stevia   Related: #96, #62

Question + optional MR: upstream's keypad (src/ui/keypad.ui) has no layout
menu key, so from the numeric keypad you cannot get back to letters except by
dismissing the keyboard. Would a small btn_layout_menu (emitting
layout-menu-requested, wired in pos-keypad.c) fit #96's roadmap, or should it
wait for "move special keys to layouts" (#62)?
Patch: patches-userland/stevia-059-20261129/layout/0004-keypad-menu-key.patch
```

### 2.6 U6-Opt 上游 MR（价值极低，仅备选）：feedbackd 注释过期

```
Repo: https://gitlab.freedesktop.org/feedbackd/feedbackd
File: data/72-feedbackd.rules  (AW86927 line)
Change: drop the now-stale "(not mainline)" comment — the AW86927 driver has
been in mainline since 52e06d564ce6 (2025-09-27, first release v6.18).
```

---

## §3 不建议上游 + 诚实边界

### 3.1 明确「不建议上游」清单（附理由）

| 件 | 位置 | 不建议理由 |
|---|---|---|
| **`99-elden-haptics.rules`** | `scripts/deploy-haptic-sound.sh:29-39` → 设备 `/etc/udev/rules.d/` | 与上游 v0.8.5+ **逐字同义**（`7a6b113a`）；提了等于重打上游已合并的一行 |
| **本机合成 `button-pressed.oga`（4565 B）** | 设备 `/usr/share/sounds/freedesktop/stereo/` | 只能作为上游 issue 的**素材参考**；不该以「往发行版目录塞文件」的形式上游化（会被包升级覆盖，且绕过包管理） |
| **`elden-kbd-settings`（851 行 GTK4/Adw GUI）本体** | `packaging/elden-userland/extra/usr/local/bin/` | 品牌/本机专用（`org.elden.KbdSettings`、中文文案、依赖我们的部署门 §23）；只包两个旋钮，上游已有 `gnome-control-center`/phosh 设置面板两个既有收件人，塞进去属产品判断，不属本 lane |
| **`/etc/environment` 的 `ELDEN_OSK_{HAPTIC_*,SOUND*}` + `elden-keyboard-apply`** | `packaging/elden-userland/files/usr/local/sbin/` | 0.59 二进制 `strings | grep -c ELDEN` = **0** ⇒ 已废的自打补丁面；上游已用 lfb/feedbackd 取代，**应退役而非上游** |
| **0.46 期按键音/触觉补丁**（`0002-osk-stub-keypress-sound-hook.patch`、`haptic/0001`） | `patches-userland/zh-ime-rime-20261123/` | 与上游 0.59 既有 `lfb_event_new("button-pressed")` 通路**语义重叠**；上游吸收后它们已作废（`patches-userland/stevia-059-20261129/README.md` §1） |
| **我们的「pipe 中文补全器」脚本** | `elden-pinyin-completer` | 是 pipe 协议的**合法消费方**，上游要的是协议能力（#57），不是某个具体引擎 |
| **`aw86927 udev PR`** | — | 见 §1.1.5(B)：已在 0.8.5 |

### 3.2 需要跟着改口径的仓内文件（**本 lane 未改，交父代理决定**）

1. `TASKS/dim/D18.md` 四类表 + `archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §1.4 / §8：把「自定义功能键：grid 键在 gresource ⇒ 需上游/重编」改为 **字符键可 overlay（`doc/testing-layouts.md`）/ 功能键才需补丁**。
2. 同处 §1.3 + §8.4：「新增引擎需上游」改为 **pipe 即扩展点；注册/更富协议才是上游（#28/#57）**。
3. `archive/20261219-reports-old/haptic-sound-fix-20261130.md` 附录：`aw86927` 上游备料**已过期**（首发行 = v0.8.5 / `7a6b113a`），应改写为「等 trixie 跟版」。
4. `archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` §8.3：「仅按键开关 = per-user 主题覆盖」→ 上游提供 **per-app profile**（`org.sigxcpu.feedbackd.application`，路径 `/org/sigxcpu/feedbackd/application/<app-id>/`）。
5. `elden-kbd-settings:775-778` 的 UI 文案（同上 #1）、`:757`/`:766-768`（同上 #2）——**属 GUI 代码，不在本 lane 白名单**。

### 3.3 诚实边界（**没做/没验的，逐条列出**）

1. **零投递**：本 lane 未开 issue/MR/邮件/评论，草稿全部只在 §2。
2. **零设备动作**：所有设备侧读数采自父代理现查与既有报告（`feedbackd 0.8.2-1`、`FEEDBACKD_TYPE` 等），本 lane **未 ssh**。
3. **升级可行性未验**：0.8.11-1 的 `${shlibs:Depends}`（glibc/glib 门槛）与 arm64 包在 trixie 上的可装性 **未测**；命令已给（§1.1.5）。
4. **升级后的行为回归未验**：`allow-important` 变化（§1.1.6）是**读 schema 默认值推出的结论**，未在设备上实测「0.8.11 下 `profile=silent` 是否仍静音按键」。
5. **per-app profile 用法未验**：`APP_PREFIX` 只从源码读到（`src/fbd-feedback-manager.c:33-34`），未实测 `dconf` 写该路径是否即刻生效。
6. **libcanberra 兜底链 + Launchpad/全库内容搜索**：`DEFAULT_THEME`/`FALLBACK_THEME="freedesktop"`（libcanberra 0.30 `sound-theme-spec.c`）、「Debian 全库无任何包提供 `button-pressed.oga`」、`LP #1703946` 这几条来自 secondary scout 的取证，本 lane **未亲自复跑**（本 lane 亲自复跑的 = 上游 `stereo/` 33 项 0 button、sid 文件清单 36 `.oga` 0 button、`debian/` 无 `patches/`、`.links` 一行、BTS 0 报告、spec 三个事件名）。
7. **`xdg/xdg-sound-theme` 维护活跃度**：master last activity 2024-01-10，10 个 issue 全 open ⇒ U2 可能长期无回应（故 §0.2 排第二而非第一）。
8. **`feedbackd` 维护者「设备专用 udev 规则」的明文政策**：**没有找到**公开政策句子（GitLab notes API 未认证返回 401）；§1.1.4 的结论是**从 24 条提交历史的行为推断**（外加文件内 15 条具名行），不是引述。
9. **stevia 上游 issue 的解决方案文本**：notes API 同样 401，未能读维护者回复原文；#96/#127 的结论只依据 issue 正文与标签。
10. **`World/Phosh/stevia` 是否已迁移命名空间**：`World/Phosh/phosh-osk-stevia` 在 API 里 404、`World/Phosh/stevia` 为项目 path（project name = `phosh-osk-stevia`），两者关系未再深挖。
11. **本机 `99-` 规则与上游行不等价处**：上游多 `SUBSYSTEMS=="input"`（更严格），本机行少了该条件；两者在我们的节点上等价（已实测命中），但**未在「同名的非 input 子系统设备」上做差异验证**。
12. **文件行号可能随上游漂移**：所有 `file:line` 以 v0.59.0 / feedbackd v0.8.11 / Debian 0.8.2-1 & 0.8.11-1 为准。

### 3.4 复现命令（全部只读，可原地重放）

```sh
# --- feedbackd：仓在哪 / 规则在哪 / 哪个版本有 aw86927 ---
curl -s https://source.puri.sm/api/v4/projects/Librem5%2Ffeedbackd/repository/files/README.md/raw?ref=main   # 2025-04-20 迁移公告
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd" | grep default_branch
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd/repository/files/data%2F72-feedbackd.rules/raw?ref=v0.8.11" | grep -n 'aw86'
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd/repository/files/data%2F90-feedbackd.rules/raw?ref=v0.8.5"  | grep -c aw86927   # 1
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd/repository/files/data%2F90-feedbackd.rules/raw?ref=v0.8.2"  | grep -c aw86927   # 0
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd/repository/commits?path=data/72-feedbackd.rules&per_page=30"
curl -s "https://gitlab.freedesktop.org/api/v4/projects/feedbackd%2Ffeedbackd/repository/tags?per_page=40"        # v0.8.2=2025-05-10, v0.8.5=2025-09-30
# --- Debian 三个版本面 ---
curl -s https://sources.debian.org/api/src/feedbackd/ | grep -o '"version": "[^"]*"'                            # 0.8.11-1 forky/sid, 0.8.2-1 trixie
curl -s https://sources.debian.org/data/main/f/feedbackd/0.8.2-1/data/90-feedbackd.rules | grep -cE 'aw86'      # 0
curl -s https://sources.debian.org/data/main/f/feedbackd/0.8.11-1/data/72-feedbackd.rules | grep -n aw86927     # :13
curl -s https://sources.debian.org/api/src/feedbackd-device-themes/                                            # trixie 0.8.3-2 (<0.8.5 ⇒ Breaks)
curl -s https://sources.debian.org/data/main/f/feedbackd/0.8.11-1/debian/control | sed -n '40,60p'             # Breaks: feedbackd-device-themes (<< 0.8.5~)
curl -s https://sources.debian.org/data/main/f/feedbackd/0.8.11-1/data/org.sigxcpu.feedbackd.gschema.xml | sed -n '1,75p'  # allow-important 含 mobi.phosh.Stevia
# --- 内核侧 ---
curl -s "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/log/drivers/input/misc/aw86927.c"
curl -s -o /dev/null -w '%{http_code}\n' "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/input/misc/aw86927.c?h=v6.17"   # 404
# --- 音效主题 ---
curl -s "https://gitlab.freedesktop.org/api/v4/projects/xdg%2Fxdg-sound-theme/repository/tree?path=stereo&per_page=100&ref=master"   # 33 项，无 button-*
curl -s https://packages.debian.org/sid/all/sound-theme-freedesktop/filelist | grep -o '/usr/share/sounds/[^<]*' | grep -c button  # 0
curl -sL "https://bugs.debian.org/cgi-bin/pkgreport.cgi?pkg=sound-theme-freedesktop;dist=unstable" | grep -o 'No reports found!'
curl -sL -x http://127.0.0.1:7890 https://specifications.freedesktop.org/sound-naming/latest/ | grep -o 'button-[a-z]*' | sort -u
# --- stevia ---
curl -s -x http://127.0.0.1:7890 "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fstevia/issues?per_page=100&state=all" | grep -E '"(iid|title)"' | head -60
#   关注 #28 completers loadable / #57 DBus completer / #62 special keys to layouts / #96 replace built-in layouts / #127 keypad backspace
grep -n 'G_RESOURCE_OVERLAYS' build/sync-stevia-20261129/doc/testing-layouts.md
sed -n '2010,2020p' build/sync-stevia-20261129/src/pos-osk-widget.c        # layouts/*.json 从 gresource 取
sed -n '90,115p'    build/sync-stevia-20261129/src/pos-completer-manager.c # pipe/hunspell 硬编码
grep -c 'sound\|keyclick' build/sync-stevia-20261129/data/mobi.phosh.osk.gschema.xml   # 0
```

### 3.5 本 lane 的写入面

- 新增：`archive/20261219-reports-old/d18-upstream-eval-20261130.md`（本文件）。
- 未改：`TASKS/`、`docs/`、`packaging/`、`scripts/`、`patches-userland/`、设备、任何 git 索引（**未 commit / 未 stage**）。
- `git status --porcelain` 残留的唯一未跟踪项 `reports/comm-track-20261130-l.md` **属 D10 通信跟踪 lane**（其文件头自述「唯一写入面 = 本文件」），与本 lane 无关。
