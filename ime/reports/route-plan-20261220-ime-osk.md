# 路线 4：输入法 IME / OSK 相关上游化 —— 可执行路线（2026-12-20）

> 性质：主机侧只读调研 + 文档；**零设备、零外发、零 push**；本文件只在本仓（`armlinux-ime`）落盘。
> 依据：本仓 `README.md`、`TRAJECTORY.md`、`reports/` 下 IME/OSK 报告、`patches-userland/`、`scripts/`、`tools/`；
> 只读参考 源仓（设备私仓） 的 `reports/maintainer-mail-userland-20261220.md`、`reports/progress-consolidated-20261220.md`、`TASKS/HUMAN.md`；
> 只读对照 `armlinux-phosh` 的 `README.md`/`TRAJECTORY.md` 与 `patches-userland/stevia-*` 相关报告。
> 现役设备口径（父代理 2026-12-20 只读实测）：sid 官方 `phoc 0.59.0-1` / `phosh 0.59.0-1+b1` /
> `phosh-mobile-settings 0.59.0-1` / `phosh-osk-stevia 0.59.0-1`（1082 已装包、`systemctl --failed`=0）。
> 红线：`python3 tools/redline-check.py` 必跑；本文件按红线口径不写产品/机型标识与含该前缀的本地件全名（读数见 §5）。
> 状态图例：**【已发】** 已投递、**【在飞】** open 等回复/评审、**【已合】** merged、**【已撤/已关】**、**【未发】** 仅本地备料、**【缺口】** 上游无实现/无 MR。

## §0 一页结论

1. **现役栈已收敛为单栈**：`phoc`（text-input-v3 / input-method-v2 relay）+ `phosh`（`sm.puri.OSK0` 镜像/home 长按）+ `phosh-osk-stevia 0.59.0`（唯一 IM 槽持有者 + 自带完成条 + 可插拔 completer），中文候选走 **`pipe` completer + 外部 helper**。fcitx5/Rime/focusd/squeekboard 是 2026-11-24 单栈收敛前的旧路（已退出）；自绘候选条（layer-shell）已撤。
2. **本仓（armlinux-ime）内的补丁面全部是 0.46 时代资产**：`patches-userland/zh-ime-rime-20261123/` 10 枚补丁 + RIME A/B 源码，基线是 `phosh-osk-stub 0.46.0`；0.59 的 rebase 线（13+ 枚）落在 `armlinux-phosh` 的 `stevia-059-rebase-20261202/` 及其后续系列 ⇒ **两仓边界存在漂移，先收口**（§3.2）。
3. **真正可直接上游化的收益集中在 `stevia` 的 completer/pipe 面**，不是 RIME in-tree 引擎：
   - ① **pipe 选词裁决协议扩展**（空格/数字/退格交给外部引擎裁决 + 无尾空格提交 + 自组词活跃）：~30 行通用补丁形状，能一次关掉 0.46/0.59 两代里 4 个本地补丁的根本理由（可行性报告已论证，**未发**）；
   - ② 附带的通用小修：`pipe` 空 stdout 越界读、无 `mode-symbol` 时隐藏模式键、CJK 候选不追加空格、word-completion 门控、`zh_CN` 翻译、terminal 布局方向键等（逐条见 §2.1）。
4. **不能上游 / 不进上游**：拼音候选 helper 与词库分片、gsettings/环境变量开关、每键震动/按键音钩子（设备硬件与环境变量门）、RIME 守护/薄客户端二进制、fcitx5/focusd/squeekboard 旧件、全部 0.46 历史补丁、IME 判据/取证脚本。均属设备配置或本仓测试资产。
5. **上游在飞状态（2026-12-20 现查口径）**：IME/OSK 直接相关对象里**我方无新近在飞 MR**。相关 open 面：`stevia #120`（keyboard grab，缺口、无 MR）、`stevia !350`（分栏键盘，16 条未 resolve，等设计对齐）、`phoc #77`（input popup，0 评论；备料在 `armlinux-phosh`，未发）、`phosh #1329/#1196/#995`（OSK 显隐/入口；我方仅 #1329 有过回复）；`phoc #436` 与 `!830` **已撤/已关**（本地补丁造成的假阳性，r73 定案）。
6. **主要阻碍**：① 现役根换成 sid 官方 0.59.0 四包，trixie 时代 overlay（自编 stevia、phoc 补丁、helper、gschema）未确认落到新根 ⇒ **本轮所有「上机判据」不可执行**；② 0.46 补丁基线过时且与 `armlinux-phosh` 0.59 线重复；③ pipe 协议扩展需先过维护者设计口味（参考 `stevia !350` 教训：先定设计再写代码）；④ 外发一律人工门。
7. **最小第一步**（~30 分钟、纯只读 + 写表）：产出「本仓 10 枚 0.46 补丁 → 0.59 对应件/已被覆盖/已过时」映射清单，并把两仓 stevia 补丁归属写成一句可引用规则（§4）。

## §1 当前 IME/OSK 栈组件与本地补丁/上游面盘点

### 1.1 现役组件（2026-12-20）

| 组件 | 现役版本/来源 | 在 IME/OSK 链里的职责 | 本仓/邻仓的本地件面 | 上游落点 |
|---|---|---|---|---|
| `phoc` | sid `0.59.0-1` | 合成器：text-input-v3（version 2）、input-method-v2 relay、`activate_osk()`/`deactivate`、`zwlr_virtual_keyboard_v1` | 历史本地补丁在 `armlinux-phosh`（T98 press→activate、T114 tap-only、ime-popup、pointer-drag、ext-kbd、touch-swipe 等）；**当前根是官方包** | `World/Phosh/phoc` |
| `phosh` | sid `0.59.0-1+b1` | shell：`sm.puri.OSK0` D-Bus（`SetVisible`/`Visible` 镜像）、home powerbar 长按开关 OSK、docked/OSK 规则、顶栏语言标签 | `armlinux-phosh` 有旧本地件（T115/MRU、reclaim、docked 候选、osk-swipe 候选，均非现役） | `World/Phosh/phosh` |
| `phosh-mobile-settings` | sid `0.59.0-1` | OSK 设置面板（无「收起键/候选栏常驻」等开关） | 无本仓补丁；#26 应用面板 MR 与 IME 无关 | `World/Phosh/phosh-mobile-settings` |
| `phosh-osk-stevia` | sid `0.59.0-1`（前身 `phosh-osk-stub 0.46`） | **唯一 IM 客户端**：`zwp_input_method_v2`（commit_string/preedit/delete_surrounding）、自带完成条（粘贴/语音键/候选区/模式键）、completer 框架（hunspell/presage/**pipe**/fzf/varnam）、布局/数字键盘/手势 | 0.46 补丁 10 枚 = 本仓 `patches-userland/zh-ime-rime-20261123/`；0.59 rebase 13+ 枚 = `armlinux-phosh/patches-userland/stevia-059-rebase-20261202/` 与后续系列；**当前根是官方包** | `World/Phosh/stevia` |
| 中文候选引擎（pipe helper） | 设备本地脚本（v5.1：全拼精确/前缀续词/首音节单字/简拼前缀/音节松散；CC-CEDICT + 词频分片） | `stevia` 每次 preedit 变化 spawn 一次，stdin=preedit、stdout=逐行候选 | 设备 local（`packaging/` 与词库分片在 源仓（设备私仓）；本仓只有检查脚本与报告） | **无上游落点**（设备本地件） |
| 可选 RIME 后端 | 本仓 `rime/` 源码 + `verify/aarch64/` 预编译件：A 案（常驻 librime 守护 + 薄客户端走 pipe）/ B 案（in-tree completer） | 候选质量升级备选；A 案零上游改动，B 案需重编 stevia | 源码在 `patches-userland/zh-ime-rime-20261123/rime/`；设备配置在 y700 | 无（RIME 本身不改） |
| 语音输入 | stevia 内置 `pos-speech-input`：连 `http://127.0.0.1:2700`（16 kHz mono S16LE、4000 B/帧、首帧 text config、`partial`/`result` JSON） | 完成条麦克风键 → 本地伪 vosk 桥 | 桥与 user unit 在 y700（`packaging/.../extra/...`）；报告 `reports/osk-voice-vosk-bridge-20261130.md` | 协议是上游已实现的 vosk 方言；无我方补丁 |
| fcitx5 + Rime + fcitx5-gtk + `focusd` + `squeekboard` | 历史路（2026-10-20 ～ 11-24） | 旧唤起/候选链：focusd 监听 kimpanel → `sm.puri.OSK0.SetVisible`；候选靠 fcitx5-gtk 自画 | 本仓 `patches-userland/zh-ime/`（含 `withdrawn/`）、`scripts/deploy-zh-ime.sh`；设备服务文件在 y700 | **已退出整条路**（单栈收敛 2026-11-24；classicui 在 phoc 结构上画不出窗：无 `zwp_input_panel_v1`） |

### 1.2 本地补丁面（按仓分列）

**A. 本仓 `patches-userland/zh-ime-rime-20261123/`（基线 `phosh-osk-stub 0.46.0`，共 10 枚补丁 + 源码）**

| 补丁 | 作用 | 0.59 现状/对应 | 上游化判词 |
|---|---|---|---|
| `rime/0003-…wiring` | B 案 in-tree RIME completer 接线（manager/meson/gschema/gresource + completer 本体） | 0.59 未采用（改用 `pipe`）；schema 无 `Completers.Rime` | **不投**（大件 in-tree 引擎；上游方向应是 pipe 扩展） |
| `rime/0004-…userdir-fallback` | 空 `user-data` 退化到 `$XDG_DATA_HOME/rime` 并自建 | 仅 B 案相关 | 不投（随 0003） |
| `rime/0005-…always-active` | 自组词 completer 恒活跃（完成条常显） | 0.59 由 `stevia-059-rebase` 02/03 重落地为 `completer_composes_by_itself()`（名字判 `"Rime"`/`"pipe"`） | 语义可上游化，但应并入「pipe 协议扩展」一起谈 |
| `haptic/0001-…keypress-haptic-hook` | 每键 env-gated spawn `ffrumble`（设备 `event2`/ms/mag 环境变量） | 0.46 件；0.59 rebase 线不再带 | **不投**（设备硬件/本地封装；如未来要通用触觉 API，另立 feature 讨论） |
| `sound/0002-…keypress-sound-hook` | 每键 env-gated spawn 按键音包装脚本 | 同上 | **不投**（本地音效资产） |
| `layout/0002-…terminal-arrows` | terminal 布局加 ←↑↓→ + vk-driver 补 `KEY_HOME`/`KEY_END` | 0.59 有 `01-0002-terminal-arrows` | 可上游（小、纯数据/查表；需重对 0.59+ main） |
| `layout/0003-…keypad-menu-return` | 数字键盘「ABC」切回数字面板（布局菜单加 `Keypad`） | 0.59 `04-0003`；上游 `!348` 已合入删死函数，本项仍需单独重报 | 可上游（需先复核上游 main 是否已有等价） |
| `layout/0004-…keypad-menu-key` | 数字键盘自带布局菜单键（`keypad.ui` 跨 4 列） | 0.59 `05-0004` | 可上游（小 UI；注意 keypad.ui 行结构） |
| `po/0005-…zh-CN-translation` | 新增 `po/zh_CN.po`（11 条）+ `LINGUAS`/`POTFILES.in` | 0.59 `07-0005` | **最易上游**（纯翻译、无行为风险） |
| `layout/0006-…backspace-via-input-method` | 退格改走 `delete_surrounding_text(1,0,TRUE)`（keypad + 主布局） | 0.59 `06-0006` + `08-0007`（真键事件）+ `stevia-t55`（编辑键保留 evdev 码） | 需上游设计对齐（`#127` 已由 `!348`+上游路径消解大半；投递前先查重） |

附：`rime/` 源码 6 件（`rime-ipc.h`、`librime-piped.c`、`pos-completer-rime.{c,h}`、薄客户端 `.c`、RIME user unit 文件）、`verify/` 3 件、`rime/NOTES-userdir-fallback.md`、`BUILD.md`、各子目录 README。均为**备料/构建资产**，不是上游补丁。

**B. `armlinux-phosh` 的 0.59 线（邻仓，仅作盘点与分工依据）**

- `stevia-059-20261129/`（旧基线，归档只读）；`stevia-059-rebase-20261202/` 13 枚（01 terminal-arrows、02 completer-always-active、03 pipe-completes-by-itself、04 keypad-menu-return、05 keypad-menu-key、06 backspace-via-IM、07 zh_CN、08 backspace-via-real-key、09 pipe-empty-stdout、10 build-env libsoup floor、11 keypad-entry-always、12 mode-button-hidden、13 ime-activate-on-press=T98 stevia 半）；
- 后续：`stevia-t55-20261203/0001`（编辑键保留 evdev 码）、`stevia-t116-t117-r72/`（14 CJK 无尾空格、15 pipe 受 word-completion 门控）、`stevia-T118-candidate-only-r72/`（未部署、已回退）、`stevia-pointer-swipe-20261211/` + `stevia-osk-swipe-r77-20261211/`（鼠标下滑收起）、`stevia-extkbd-candidate-bar-20261211/`（H42 已取销、候选件）、`stevia-127-cleanup-20261203/`（= MR `!348` **已合**）、`stevia-keypad-backspace-20261129/`（`!344` 已关、被 `!348`+上游路径取代）、`stevia-split-kbd-*`（MR `!350` 在飞）；
- phoc 邻接件：`phoc-t98-20261203/`（已废且是 `#436` 假阳性来源）、`phoc-t114-tap-r72/`（本地在役过）、`phoc-ime-popup-20261129/`（`#77` 备料、未发）、`phoc-pointer-drag-20261211/`、`phoc-extkbd-virtual-kbd-20261211/`、`phoc-touch-swipe-20261213/`。
- 结论：**0.59 的 stevia 补丁实物都在 `armlinux-phosh`**；本仓 0.46 补丁集合与它存在大量语义重叠，但文件/基线/依赖顺序不同，不能互推。

**C. 设备配置/本地件（不进两仓补丁面，归 源仓（设备私仓））**

- 拼音候选 helper + 词库分片（`/usr/local/bin/…-pinyin-completer`、`/usr/share/…/shards`、aux 索引）/ RIME 用户目录与 `librime1`/`librime-data` 包；
- gsettings 值：`mobi.phosh.osk.Completers default='pipe'`、`…Completers.Pipe command=…`、`completion-mode`、`screen-keyboard-enabled=true`（system-db 锁）、`ignore-hw-keyboards` 等；
- 震动/音效：环境变量门（`HAPTIC_DEV`/`HAPTIC_MS`/`HAPTIC_MAG`/`SOUND`/`SOUND_VOL`）、`/etc/*keyboard.conf`、马达 FF 节点路径、`ffrumble`/`osk-keysound` 包装；
- 语音桥 `…-vosk-bridge` 与 user unit（127.0.0.1:2700）；
- fcitx5 自启/`GTK_IM_MODULE`/应用网格 `NoDisplay` 覆盖/focusd/toggle 桌面项等旧路残留（收敛脚本 `scripts/ime-single-stack.sh` 的 C4–C6 就是用于把旧路压住）。

**D. 已撤回/停线（只留证，不投）**

- 自绘 layer-shell 候选条（`patches-userland/zh-ime/withdrawn/`）：map/unmap 打断输入上下文；
- `phoc #436` + `MR !830`（T98 假阳性）：已撤回并关（r73 三面实测证伪；规范文本 vs 实现事实的教训）；
- squeekboard 方案 / `wvkbd` / `zh-osk` / `osk-toggle`（`withdrawn/`）；fcitx5 双栈（单栈收敛 `bc6df69`/`ime-single-stack.sh`）；
- `stevia-T118` 候选栏常驻（未部署即撤）、H42 外接键盘候选条（取销、候选件留档）、H41 docked OSK（作废）。

### 1.3 上游面状态（IME/OSK 相关，截至 2026-12-20 现查口径）

| 上游对象 | 主题 | 状态（2026-12-20） | 我方最后动作 | 本路线判词 |
|---|---|---|---|---|
| `stevia` issue **#120** | 处理 `zwp_input_method_keyboard_grab_v2`（硬件键进 IMF） | **open**（2026-10-26，0 notes，无 MR） | 无（登记未做） | **缺口**；外接键盘中文输入的结构阻塞；不自行造桥，P3 仅设计/观察 |
| `stevia` issue **#127** / MR `!344` | keypad 退格提交字面量/死函数清理 | `#127` closed（guidog 12-02）；`!344` closed（我方 11-30 自关）；`!348`（删死函数）**merged 12-04** | 备料留档 | 已闭合；投递前查重（`12-20` 现查报告写「`!344/#127` 的 1-commit cleanup MR 至今未发」与 `!348 merged` 口径冲突，见 §4-⑦） |
| `stevia` issue **#72** / MR **`!350`** | 分栏（split）键盘 | `#72` open；`!350` Draft open，head `d9e43aa6`，**16 条可 resolve 未 resolve**，等设计对齐（普通宽布局 + spring/spacer，先 pin down 设计） | 12-16 回帖 3 条（无代码改动） | **在飞**；属 OSK 通用 UI（`armlinux-phosh` 线），非 IME 核心；按已承诺顺序：先设计提案再动代码 |
| `stevia` issue **`#72`/#127 周边**（#85 已关、#37） | OSK 隐藏/输入相关杂项 | 旧，closed/open 混杂 | 无 | 不追 |
| `phoc` issue **#77** | `zwp_input_popup_surface_v2`（协议候选窗） | **open**（2019-09 起，0 notes） | `armlinux-phosh` 备料 3 枚补丁 rebase 到 main `5180895`、`ninja` 过、MR 描述草稿 1191 字符，**未发** | **能力储备**（P2；fcitx5 waylandim 不消费 popup，stevia 自画候选条，当前无阻塞）；归 `armlinux-phosh`，本仓不交叉投递 |
| `phoc` issue **#302** | 有 IME 时 OSK 不提层（锁屏输入） | open（2022-10，0 notes） | 无 | 不投（与 #77 同文件族，先看 #77） |
| `phoc` issue **#436** / MR **`!830`** | touch-down 重弹 OSK | **已撤/已关**（我方 12-11 回帖 note 2963638 并关；`!830` 被维护者关，不重开） | 撤回稿 + r73 三面实测归档 | 结案；不得复用旧结论 |
| `phoc` MR `!419`/`!820` | keyboard grab 实现 / NULL 解引用修复 | **已合**（`!820` 2026-10-31） | — | 无待办 |
| `phosh` issue **#1329** | OSK 相关（我方 12-03 实质答复 note 2955276） | open；12-20 无新回复；T95 已裁「不更正/不发」 | 已回复 | 零动作 |
| `phosh` issue **#1196 / #995 / #667** | OSK 显隐/收起入口诉求 | open/open/closed（非我方开） | 无 | 背景；不造重复 issue |
| `phosh` issue **#1329 / #1196** 等（OSK 隐藏入口） | 评估结论：官方已有下滑手势、powerbar 长按、D-Bus 三条入口，缺可发现入口 | — | 只评估 | 本地/UI 口味，暂不立项 |
| `wayland-protocols` **#343** | 导航 intent（手势，不是 IME） | open；Draft MR 备料等用户批 | 回帖 12-09 | 非本路线（`armlinux-phosh` 线） |
| `fcitx5` / `Rime` / `squeekboard` | — | **零我方投递** | — | 不投：fcitx5 路线已退出（classicui 无 panel 协议，属废弃协议链）；squeekboard 不在栈；RIME 不改上游 |
| Mobian `droid-juicer !46` / Salsa `qcom-linux #61` | 设备配置/内核，不是 IME | — | — | 不在本路线 |

> 注：上表「状态」取 `reports/maintainer-mail-userland-20261220.md`（45 对象只读现查，12-20T04:22Z）与 `reports/progress-consolidated-20261220.md`，并用本仓/邻仓报告交叉核对；标「口径冲突」处未在有网条件下重查（本轮只主机侧文档，见 §4-⑦）。

## §2 上游化分类

### 2.1 可直接上游化（含落点、形状、已发/在飞状态）

| 序 | 项 | 上游落点 | 形状 | 当前状态 | 备注/前置 |
|---|---|---|---|---|---|
| U1 | **pipe completer 选词裁决协议扩展**：让外部 pipe 引擎能收到/决定分隔符（空格）、数字选词、退格，并支持无尾空格提交与「自组词活跃」声明 | `World/Phosh/stevia`（`src/completers/pos-completer-pipe.c`、`pos-input-surface.c`、gschema） | ~30 行通用补丁 + issue 设计说明（可行性报告 §3(b)） | **未发（无 issue 无 MR）** | **最高价值**：一次关掉「RIME in-tree 重放 4 补丁」的理由；需先过维护者设计偏好（先问设计、后写代码）；`armlinux-phosh` 已有 0.59 源码树/构建线，补丁落地可在该仓，本仓出规格与判据 |
| U2 | **`pipe` 空 stdout 越界读修复**（`pos-completer-pipe.c:315` 对空串取 `strlen-1`） | `stevia` | 1–3 行 + 回归检查 | **未发**（已在 `stevia-059-rebase` 09 号，本地在役过） | 纯 bugfix，最易单独成 MR |
| U3 | **无 `mode-symbol` 时隐藏完成条模式键**（`pos-completion-bar.c` `set_mode_symbol`） | `stevia` | ~3 行 | **未发**（`12-0011`，已在 0.59 rebase 线） | 上游 pipe 路径漏项，低风险 |
| U4 | **CJK 候选不追加尾空格 + pipe 受 word-completion 开关门控**（`pos-input-surface.c:483-489`、`completer_composes_by_itself` 拆分） | `stevia` | 两枚小补丁（`14-0013`、`15-0014`） | **未发** | 行为有用户验收（T116/T117 手感通过），但上游可能讨论「按 ASCII 末字符判空格」与「Rime 豁免」；建议并入 U1 的 issue 一起讨论 |
| U5 | **`zh_CN` 翻译**（`po/zh_CN.po` 11 条 + `LINGUAS`/`POTFILES.in`） | `stevia` | 1 枚纯翻译补丁 | **未发** | 风险最低；注意 upstream `po/` 现状与 POTFILES 差异 |
| U6 | **terminal 方向键/Home/End**（`terminal.json` F 层 + `pos-vk-driver.c` 2 条查表） | `stevia` | ~15 行 | **未发** | 纯数据/查表；投前对 main 复核布局结构 |
| U7 | **keypad 入口/回程/菜单键**（布局菜单始终有 `Keypad`、`select-layout "keypad"`、`keypad.ui` 菜单键） | `stevia` | 3 枚小补丁（0.59 线 04/05/11） | **未发** | 需先核上游 main 在 `!348` 之后是否已覆盖；UI 尺寸需维护者口味 |
| U8 | **编辑键/退格语义**（IM 活跃时退格走 `delete_surrounding_text` vs 真键事件；T55 编辑键保留 evdev 码） | `stevia` | 0.59 线 06/08 + `stevia-t55` | **未发** | 与 `#127`/`!348` 后的上游路径有重叠风险，投前必须查重 + 设计对齐；优先级低于 U1–U5 |
| U9 | **phoc input-popup（`#77`）** | `World/Phosh/phoc` | 3 枚补丁 + MR 草稿（`armlinux-phosh` 已备） | **未发** | 非 IME 瓶颈（无消费方）；能力储备 P2；**归 `armlinux-phosh`** |
| U10 | **`stevia #120` grab_keyboard** | `World/Phosh/stevia` | 无实现；需先设计（吞键风险） | **缺口/未立项** | 外接键盘中文输入的唯一上游入口；P3 仅记录，不擅自造桥 |

### 2.2 不进上游（设备配置 / 本地件 / 历史 / 测试资产）

1. **拼音候选引擎与词库数据**（helper 脚本、分片/索引、设备前缀环境变量）：设备本地件，留在 源仓（设备私仓）；不投 stevia/Rime。
2. **RIME A/B 源码与 aarch64 预编译件**（`rime/`、`verify/aarch64/`）：本地备选后端与构建证据；A 案零上游改动；B 案不投（上游方向是 U1）。
3. **每键震动 / 按键音钩子**（`haptic/0001`、`sound/0002`）：硬件路径 + 环境变量门，属设备 UX；不进上游。
4. **0.46 时代 10 枚补丁**：基线过时（现役 0.59），只作历史与源码证据；不按 0.46 形态直接投。
5. **fcitx5 / Rime / squeekboard / focusd / toggle / 自绘候选条**：旧路已退出（含 `withdrawn/`）；不投、不复活。
6. **gsettings/dconf/服务覆盖/system-db 锁/`NoDisplay`**：设备 profile（y700）。
7. **OSK 行为口味类候选**（候选栏常驻 T118、外接键盘只留候选栏 H42、docked 规则、鼠标指针下滑、分栏键盘本地版、按键布局默认集）：要么需产品裁定，要么上游设计未定；不直接进上游（分栏键盘走 `!350` 在飞，归 `armlinux-phosh`）。
8. **本仓脚本与工具**（`scripts/ime-single-stack.sh`、`scripts/osk-flows.sh` + selftest、`scripts/osk-face-run.sh`、`scripts/osk-retrigger-probe.sh`、`scripts/ime-candidates-check.sh`、`scripts/check-ime-candidates.sh`、`tools/ime-text-input-capture.sh`、`tools/ime-bind-version-probe.py`）：仓库内判据/取证资产，跟随本仓，不投上游。
9. **语音桥**（`vosk` 127.0.0.1:2700 伪服务）：设备本地件；协议本身就是 stevia 既有 vosk 方言，无补丁。

## §3 下一步（按优先级 5 条，每条带验收判据 / 产物路径 / 人工门）

> 纪律：本轮路线只排期，**所有下一步都从主机侧只读/起草开始**；任何上游 issue/MR、任何设备写、任何 push 都另设人工门。

### N1（P1）两仓 stevia 补丁面收口：0.46 → 0.59 映射清单 + 归属规则落文

- **动作**：把本仓 `patches-userland/zh-ime-rime-20261123/` 的 10 枚补丁逐枚对到 `armlinux-phosh` 的 `stevia-059-rebase-20261202/`（01–13）与后续系列（T55/T116-T117/T118/pointer-swipe/ext-kbd/split-kbd），给出四值判词：**已在 0.59 覆盖 / 对应但需重对 / 已过时 / 不适用**；在 `zh-ime-rime-20261123/` 加一份 `STATUS-0.59.md`（只读两仓 + 写文档），并在 `README.md`「边界」补一句 stevia 补丁归属规则（§3.5）。
- **验收判据**：① 10/10 补丁各有判词 + 对应 0.59 补丁号 + 证据（文件/行或 diff 口径）；② `grep`/`git show` 复核两仓对应件所在目录；③ `python3 tools/redline-check.py` = OK（新增文件 0 命中）；④ 零设备命令。
- **产物路径**：`reports/ime-osk-patch-inventory-20261220.md`、`patches-userland/zh-ime-rime-20261123/STATUS-0.59.md`、`README.md`（边界一句话）。
- **人工门**：**无**（纯文档/只读）；不得顺手改 `armlinux-phosh` 或设备。

### N2（P1）`stevia` pipe 选词裁决协议提案包（本土起草，不外发）

- **动作**：以 `stevia-pipe-completer-feasibility-20261129.md`（邻仓报告）§2/§3(b) 为底，写：
  ① issue 设计说明（问题：pipe 只能给候选列表，不能表达空格/数字选词/退格/无尾空格/自组词活跃；两个方案：协议扩展 vs 保留 in-tree 引擎；推荐前者；≤ 一屏、无机型名、含 AI 披露行）；
  ② 最小补丁草稿（对 `v0.59.0`/当前 main 快照的 `pos-completer-pipe.{c,h}` + `pos-input-surface.c` + gschema 说明）；
  ③ 离线判据脚本：用假 pipe helper 验证「空格=选首选上屏、数字选词、退格退音节、CJK 无尾空格」四行为（不连设备、不碰 stevia 进程）。
- **验收判据**：① 补丁 `git apply --check` 于 `stevia v0.59.0`（或 12-20 main）干净，或明确记录偏移与重对点；② 离线判据脚本 `--selftest` = PASS（至少 4 正例 + 4 负例，阴性对照：旧 pipe 协议下同一脚本应 FAIL/缺失事件）；③ 补丁净改动 ≤ ~60 行（不含 gschema/文档）；④ redline-check OK，且草稿逐句对照 `upstream-pr-etiquette`（短、无机型、只写概括句+限定词）。
- **产物路径**：`patches-userland/zh-ime-pipe-selection-20261220/`（`README.md`、`issue-draft.md`、`0001-*.patch`、`selftest.sh`）、`reports/ime-pipe-selection-protocol-20261220.md`、`scripts/ime-pipe-proto-selftest.sh`。
- **人工门**：**外发前必须用户逐件放行**（issue 与 MR 分开批）；且按 `upstream-pr-etiquette` 先发 issue 等设计表态、不直接开 MR；补丁若需上游构建/CI 验证，归 `armlinux-phosh` 的 stevia 构建线执行（只读交接，不跨仓改）。

### N3（P2）IME/OSK 上游对象只读复核（清口径冲突 + 看 main 前进）

- **动作**：只读复核：`stevia #120`、`#127`/`!344`/`!348`（核 12-20 报告「cleanup MR 未发」与 `!348 merged` 的口径冲突）、`!350`（16 unresolved 现状）、`#72`；`phoc #77`/`#302`/`#436`/`!830`；`phosh #1329`；以及 `stevia` main / `phoc` main 自 12-15 后的前进量（看 U1–U8 是否有上游已合入项，避免重复投）。用公开 API/git ls-remote，只读、不评论。并把读数写回本仓台账。
- **验收判据**：① 每个对象有 `state/head/最后我方动作/最后维护者动作/URL/日期` 六字段；② `!348 vs cleanup` 冲突有明确结论（谁对、依据 = API 原文）；③ `stevia` main 新提交里 `grep` 有无 `pos-completer-pipe`/`completer_composes_by_itself`/`grab_keyboard` 变更；④ 零外发（无 POST/PUT）。
- **产物路径**：`reports/ime-osk-upstream-recheck-20261220.md`（含复现命令）。
- **人工门**：无（只读网络命令）；若维护者对现有对象有新回复，只记录并上报父代理，不回帖。

### N4（P2）本仓 IME/OSK 判据脚本适配「sid 官方 0.59 新根」双态

- **动作**：现有判据脚本多按「trixie + `/usr/local` overlay + 本地补丁」写死（如 `scripts/ime-single-stack.sh` 的 C2 `Rime` 分支、C8 震动、C9 `/etc/environment` 页大小；候选/面驱动硬编码在役路径；`tools/ime-text-input-capture.sh` 依赖 `_COMM=phosh-osk-stevi…`）。改为**两态判定**：stock 0.59（sid 官方四包：只判协议/全局/引脚/事件，不把「无本地补丁」判红）与 overlay（本地补丁件在位时跑全量 C1–C9）；同时把已过时的 trixie 专有路径降级为注释/参数化。
- **验收判据**：① 全部改动脚本 `bash -n`/`sh -n`/`dash -n` rc=0；② 纯离线自检（`osk-flows-selftest.sh` 全桩；`ime-single-stack.sh --check` 在 host 上不连设备、只打印检查项并给「无设备/无会话 ⇒ SKIP」而非误红）；③ 每个 check 带「stock/overlay/obsolete」标签，判据表更新进报告；④ redline-check OK（不改历史白名单，新增行 0 命中）。
- **产物路径**：`scripts/ime-single-stack.sh`、`scripts/osk-flows.sh`、`tools/ime-text-input-capture.sh`、`scripts/ime-candidates-check.sh` 及对应 `reports/ime-osk-criteria-stock-059-20261220.md`。
- **人工门**：**任何真机 `--go`/`--run`/`--apply` 需要用户开窗**；本轮不做设备写。

### N5（P3）外接键盘中文输入缺口（`stevia #120`）前置设计笔记（只读，需裁定）

- **动作**：只读 stevia/phoc 现有 `grab_keyboard` 实现（phoc 已合 `!419`/`!820`，stevia 零实现），写一页「若要做：谁请求 grab、吞键边界、与现有 OSK 键/候选条的交互、最小判据」；不写代码、不提 MR。
- **验收判据**：① 代码行号级证据（`phoc_keyboard_get_grab()`/`zwp_input_method_v2.grab_keyboard` 监听缺口）；② 给出「投/不投」建议与前置条件；③ 零外发。
- **产物路径**：`reports/ime-stevia-120-grab-design-20261220.md`。
- **人工门**：**是否立项由用户/父代理裁定**；需要先于维护者在 issue 里对齐方向（参考 `!350` 教训：先设计后代码）。

### 3.5 OSK 的 phosh/stevia 面与 `armlinux-phosh` 仓分工（提案，待用户确认）

现状：两仓 README 已写「`armlinux-ime` 只管中文输入法栈；`armlinux-phosh` 管 phoc/phosh/stevia」，但物理上 `stevia 0.59` 补丁集（含 completer/pipe/CJK/翻译/退格）在 `armlinux-phosh`，而 0.46 同语义补丁在 `armlinux-ime` ⇒ **同一批代码有两代实物、两套台账**。

提案（一句话）：**「源码补丁与上游 MR 台账归 `armlinux-phosh`；中文输入法栈语义、需求规格与验收判据归 `armlinux-ime`」**。落地规则：

| 面 | 归属仓 | 做什么 | 交接物 | 禁止 |
|---|---|---|---|---|
| `stevia` 通用 UI/布局/手势/分栏/构建线、`phoc` relay/input-popup/手势、`phosh` osk-manager/顶栏、`wayland-protocols` | **armlinux-phosh** | 源码补丁文件、构建、CI/门禁、上游 MR/issue 投递与台账（如 `stevia-059-rebase-*`、`stevia-split-kbd-*`、`phoc-ime-popup-20261129`） | 从 ime 拿「需求规格 + 验收判据脚本 + 场景矩阵」 | ime 不新增 stevia/phoc 源码补丁；phosh 不新增中文候选引擎/IME helper |
| 中文候选引擎（pipe helper 契约/质量/词库口径）、RIME 备选、IME/OSK 判据与取证工具（`scripts/ime-*`、`scripts/osk-*`、`tools/ime-*`）、IME 路线/报告 | **armlinux-ime** | 需求规格、复现脚本、离线/真机判据、候选质量报告、上游化路线 | 把「要 stevia 改什么」写成 U 序条目（§2.1）交 phosh 出补丁 | ime 不直接改 stevia/phoc 源码树，不投放 stevia/phoc MR |
| 例外：U1（pipe 选词协议扩展）这类**纯 IME 语义**的小补丁 | 补丁草稿可在 ime 起草（N2），但**上游投递前同步到 armlinux-phosh 台账**、在 phosh 的 stevia 源码树过构建 | 规格+草稿+离线判据（ime）；重对/构建/CI/MR 投递（phosh） | 双仓互指一行指针（不改对方目录） | 同一补丁不在两仓各存一份「在役件」 |
| 设备 profile（gsettings、服务覆盖、helper 部署、震动/音效配置） | 源仓（设备私仓） | 设备配置/安装脚本 | 判据脚本只给检查命令 | 不进任何上游仓 |

- **判据**：本仓 `README.md`「边界」新增该规则（一句话 + 例外），`reports/` 与 `patches-userland/` 不再出现新的 stevia 源码补丁（除 N2 例外且标「草稿，投递归 phosh」）。
- **人工门**：用户/父代理确认这条例外规则（不改 `armlinux-phosh` 任何文件；跨仓引用只写文档指针）。

## §4 当前已知阻碍与最小第一步

### 4.1 已知阻碍（按影响排序）

1. **设备根迁移断层（最大）**：现役 = sid 官方 0.59.0 四包（父代理 12-20 只读包清单）；trixie 时代的本地 overlay（自编 stevia、phoc 补丁、拼音 helper、gschema `/usr/local/share`、震动/音效配置、语音桥）**未确认在新根落地**（[未证实]，包清单是官方件）。⇒ 本仓历史报告的全部「上机判据」在当前根不可直接复跑；任何「已在役」断言须重做或标「当前根未装」。
2. **0.46 补丁基线过期 + 两仓漂移**：本仓 10 枚补丁全部对 `phosh-osk-stub 0.46.0`；现役 `stevia 0.59.0` 的对应 rebase 在 `armlinux-phosh`；两仓对同一批行为各有实物与报告 ⇒ 先 N1 收口，否则上游化会拿错基线/重复投。
3. **上游设计口味前置**：`stevia` 维护者对「先定设计再写代码」要求明确（`!350` 的 16 条 unresolved 与「pin down the full design first」原话；`phoc !829` 亦同）。U1 必须走「issue 设计说明 → 等表态 → 小补丁」，不能先开 MR；U4/U8 亦需设计对齐。
4. **外接键盘中文输入结构性缺口（`stevia #120`）**：上游有 issue 无 MR、无任何实现；外接键盘键入不进 IMF；短时间无「可直接投的补丁」。
5. **候选窗协议空白（`phoc #77`）** 已被 stevia 自画候选条绕过；`fcitx5 waylandim` 不消费 popup ⇒ 投入产出低（P2）；不是当前阻塞。
6. **维护者口径冲突待复核**：`12-20 现查报告` 把 `stevia !344/#127` 的「1-commit cleanup MR」记为未发；`armlinux-phosh` 的取证报告显示 `!348`（同主题 cleanup）已于 12-04 `merged`（marge-bot）。两者可能是不同对象或现查对象表未含 `!348` ⇒ **投递前必须 N3 只读核实**，避免重复投。
7. **外发/设备人工门**：用户口径「上游投递需逐件放行」；本轮与后续起草均零外发。N2 的 issue/MR 需要两道人门（设计发帖一道、MR 一道）。
8. **红线约束**：新文件/新行不得出现产品/机型标识（ratchet 只减不增）；本报告的路径引用因此用「源仓（设备私仓）」代称，后续 N1/N2 新文件同样注意（别把带前缀的本地件全名写进新报告，可引旧报告或写中性名）。
9. **判据脚本的「在役路径」假定**：`ime-single-stack.sh`/`osk-flows.sh`/`ime-text-input-capture.sh` 有 trixie/overlay 时代写死项（如 C8/C9、`_COMM` 过滤、`/usr/local` 路径）；在 stock 0.59 根上会误红/假阴性 ⇒ N4 适配。
10. **历史结论的适用范围**：`ime-osk-zh-matrix`/`ime-rime-backend` 等的源码级判据（pipe 四个硬缺口、classicui 无 panel、text-input v2 版本门）是对当时版本树（0.46/0.48/0.59）的；U1 必须对 12-20 main 重核行号，不能照抄 0.46 行号。

### 4.2 最小第一步（今天可做，~30 分钟，零设备零外发）

**产出「10 枚 0.46 补丁 → 0.59 对应件」映射表（N1 的只读前半）**：

1. 只读 `patches-userland/zh-ime-rime-20261123/`（10 枚补丁 + `BUILD.md`）与 `armlinux-phosh/patches-userland/stevia-059-rebase-20261202/README.md`（01–13）及后续 `stevia-t55`、`stevia-t116-t117-r72`、`stevia-T118`；
2. 每枚补丁落一行：`本仓补丁 | 0.59 对应(有/无+编号) | 语义是否等价 | 判词(已覆盖/需重对/已过时/不适用) | 上游可投性(U 号)`；
3. 落盘 `reports/ime-osk-patch-inventory-20261220.md`，并在 N1 里升级为 `STATUS-0.59.md`；
4. 判据：10/10 行齐 + `python3 tools/redline-check.py` OK + 零设备/零外发命令（只有 `grep`/`git show`/读文件）。

> 为什么是这一步：它同时解掉阻碍 ②⑥、给 N2/N3 提供正确基线、且不需要任何人工门——是整条路线 4 的最短可执行起点。完成后下一步直接进 N2（pipe 选词协议提案包）。

## §5 红线读数 / 本轮边界与未证实项

### 5.1 红线检查（必跑，已跑）

- 命令：`python3 tools/redline-check.py`
- 写报告前基线：`REDLINE OK: 53 files / 441 hits <= frozen baseline (53 allowlisted paths)`，**rc=0**。
- 本报告落盘 + `git add` 后：`REDLINE OK: 53 files / 441 hits <= frozen baseline (53 allowlisted paths)`，**rc=0**。
  - 含义：新增文件 `reports/route-plan-20261220-ime-osk.md` 命中 **0 行**（故文件总数/命中总数仍 53/441，allowlist 未改、无新增路径）；对文件自身按 `tools/redline-check.py` 同一模式（3 个词，正则原文见脚本）逐行扫描 = 无输出（rc=1）。
- 未改 `tools/redline-allowlist.tsv`；历史报告/补丁/脚本未改。
- 中间读数（照实记）：首次写完 §5 时，§5.1 正文里引用了红线正则原文 ⇒ `REDLINE FAIL: 1 file(s) ... hits=1 > allowed=0`，**rc=1**；把正则原文改为指向脚本后重跑 = `REDLINE OK: 53 files / 441 hits`，**rc=0**（即本报告最终 0 命中）。

### 5.2 本轮边界（实际遵守）

- **零设备**：未 ssh/scp/adb/fastboot，未读设备文件、未重启任何服务、未跑任何 `--go/--run/--apply`。
- **零外发**：未发邮件、未评 issue/MR、未 push；本仓仅本地 commit（中文标题，见 `git log -1`）。
- **未写 `armlinux-phosh`**：对它的补丁目录与 README 仅 `ls`/`read` 只读；未改任何文件。
- **未写源仓（设备私仓）**：`maintainer-mail-userland-20261220.md`、`progress-consolidated-20261220.md`、`TASKS/HUMAN.md` 仅只读。
- 本文件写作顺序：§0–§2 落盘 → 修红线命中 → 追加 §3/§4 → `git add` + 跑红线 → 追加 §5 读数 → 再跑红线 → 本地 commit。

### 5.3 未证实 / 需复核（已写入下一步，不在本报告下结论）

1. **新根是否装过任何本地 overlay**：父代理 12-20 只读包清单为 sid 官方 0.59.0 四包；但 `/usr/local`、dconf、`/etc/environment`、`/etc/systemd/user` 覆盖层未在新根现查（本轮零设备） ⇒ 是否「完全未装」标 **[未证实]**；N4 之前不写「已装/未装」结论。
2. **`!348` merged vs 12-20 现查「cleanup MR 未发」**：两个证据均来自只读报告，未在本轮重查 API ⇒ 标「口径冲突，待 N3 只读复核」。
3. **U1–U8 对应的 stevia `main` 行号/语义**：本报告只沿用 0.59.0 树与可行性报告口径；12-20 `main` 是否已合入同类修补未重查 ⇒ N2/N3 必做。
4. **`phoc` `#77` 备料可否直接投**：`armlinux-phosh` 报告称 rebase/构建过，但未见 12-20 最新 main 重测；且无消费方 ⇒ 仅列为 P2 能力储备，本报告不主张投。
5. **`stevia !350` 最新状态**：仅引用 12-16 报告与 12-20 现查摘要（未 resolve 16 条、无新回复）；未重查。

### 5.4 证据指针（本仓/邻仓/只读参考）

- 本仓：`README.md`、`TRAJECTORY.md`、`MIGRATION.md`、`reports/ime-osk-zh-matrix-20261122.md`、`reports/ime-rime-backend-20261123.md`、`reports/ime-native-audit-20261123.md`、`reports/ime-single-stack-20261124.md`、`reports/ime-059-schema-align-20261130.md`、`reports/ime-text-input-capture-20261202.md`、`reports/osk-ui-path-and-candidates-20261203.md`、`reports/osk-user-feedback-20261203.md`、`reports/osk-hide-eval-20261202.md`、`reports/osk-drag-handle-ownership-20261202.md`、`reports/osk-voice-vosk-bridge-20261130.md`、`reports/osk-stevia-blank-row-20261202.md`、`reports/osk-repro-stock-r73-20261210.md`、`reports/osk-code-logic-r73-20261210.md`、`reports/ime-candidates-sjd-20261202.md`；`patches-userland/zh-ime-rime-20261123/{BUILD.md,rime,layout,haptic,sound,po,verify}/`；`patches-userland/zh-ime/{README.md,withdrawn/}`；`scripts/{ime-single-stack.sh,osk-flows.sh,osk-flows-selftest.sh,osk-face-run.sh,osk-retrigger-probe.sh,ime-candidates-check.sh,check-ime-candidates.sh,deploy-zh-ime.sh}`；`tools/{ime-text-input-capture.sh,ime-bind-version-probe.py,redline-check.py}`。
- `armlinux-phosh`（只读）：`README.md`、`TRAJECTORY.md`、`patches-userland/stevia-059-rebase-20261202/README.md`、`patches-userland/stevia-t55-20261203/README.md`、`patches-userland/stevia-t116-t117-r72/README.md`、`patches-userland/stevia-T118-candidate-only-r72/README.md`、`patches-userland/stevia-127-cleanup-20261203/README.md`、`patches-userland/phoc-ime-popup-20261129/`、`reports/stevia-pipe-completer-feasibility-20261129.md`、`reports/ux-ime-line-r72-20261210.md`、`reports/stevia-mr350-guido-timeline-20261216.md`、`reports/stevia-344-verdict-20261212.md`、`reports/phosh-ime-popup-research-20261128.md`、`reports/phosh-extkbd-semantics-r80-20261211.md`、`reports/phoc-input-popup-mr-prep-20261202.md`、`reports/stevia-candidate-only-r72-20261210.md`。
- 只读参考（源仓）：`reports/maintainer-mail-userland-20261220.md`、`reports/progress-consolidated-20261220.md`、`TASKS/HUMAN.md`。

### 5.5 本报告未做之事（明确边界）

- 未新增任何补丁/脚本/代码；未改 `README.md` 或任何历史报告；未开新上游 issue/MR（N1–N5 仅为排期与判据）。
- 未把任何「待复核」写成结论；未重复投递已撤件（`#436`/`!830`、`phoc-t98`、候选条常驻、H42 等）。

