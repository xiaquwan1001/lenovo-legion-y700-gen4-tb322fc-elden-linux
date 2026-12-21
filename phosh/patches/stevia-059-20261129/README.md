# stevia 0.59 本地补丁重落地 + 可上机件（2026-11-29）

> 基线 = 上游 **v0.59.0**（`build/sync-stevia-20261129`，lane 内提交号见下表）。
> 旧 9 枚补丁（`../zh-ime-rime-20261123/`，**只读参照**，未改动）→ 本目录重落地 7 件（1 件为编环境 delta，非功能件）。
> 分类依据 = `archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md` §2.3/§3/§4。

## 1. 补丁清单与新旧映射

| 本目录补丁 | 对应旧件 | 落点（0.59） | 落法 | 回归风险 |
|---|---|---|---|---|
| `layout/0002-terminal-arrows.patch` | 旧 `layout/0002`（S6，A 类） | `src/pos-vk-driver.c`、`src/layouts/terminal.json` | 原样 apply（偏移 −24） | 低；row2 提键已被用户否决的历史不再重复（本件保持 opt+shift 层） |
| `rime/0006-pipe-completes-by-itself.patch`（2026-12-02 追加） | （无旧件） | `src/pos-input-surface.c` `completer_composes_by_itself()` | 名字表加 `"pipe"`：0.59 rebase 后只认 `"Rime"`，而我们在用 `pipe` ⇒ 完成条（剪贴板/语音/候选）被 `completer-active` 隐藏 | 极低；1 行 |
| `rime/0005-completer-always-active.patch` | 旧 `rime/0005`（S3，A 类） | `src/pos-input-surface.c` `is_completer_active` 前 | 原样 apply（偏移 +520） | 低；但 completer 名判据是 `"Rime"`，**pipe completer 名为 `pipe`** ⇒ pipe 后端不受此件影响（见 §3） |
| `layout/0003-keypad-menu-return.patch` | 旧 `layout/0003`（S7，B 类） | `menu_activated()`（0.59 拆分后 `:902` 附近）+ `select_layout_change_state()` `"emoji"` 分支之后 | 重落地：`menu_add_keypad` 插在 `menu_add_emoji_picker` 后；`menu_activated` 的类型误用守卫照旧 | 低；依赖枚举 `POS_INPUT_METHOD_PURPOSE_*` 0.59 全部同名（已核 `src/pos-enums.h:76-89`） |
| `layout/0004-keypad-menu-key.patch` | 旧 `layout/0004`（S8，B 类） | `src/ui/keypad.ui`（新增 `btn_layout_menu`，top-attach 4 跨 4 列）+ `src/pos-keypad.c` 新信号 `layout-menu-requested` + `src/ui/input-surface.ui` + `pos-input-surface.c` 两个回调块 | 重落地；**key 信号 handler 已改名 `on_keypad_key_symbol`**（旧补丁写 `on_osk_key_symbol`），本件按 0.59 名接线 | 中低；keypad.ui 新增行位于 grid 第 5 行，若上游 0.60 调整 keypad 行数需重排 |
| `layout/0006-backspace-via-input-method.patch` | 旧 `layout/0006`（S9，B 类） | `pos_input_surface_handle_backsapce()`（0.59 新拆函数，`:318`）+ `on_keypad_symbol_pressed()`（`:821`） | 重落地：主布局退格在 word-mode 未消化后改走 IM delete（0.59 的 `is_bs` 分支收敛到 `handle_backsapce`，比旧补丁少改一处）；keypad 路径同旧件（顺带修 0.59 现存 bug：IM 活跃时 keypad 退格提交字面量 `KEY_BACKSPACE`，见矩阵 §6.4） | 中；`delete_surrounding_text` 长度单位 = 字节 ⇒ 中文多字节只保证退格不炸、语义由合成器转发；上游若吸收此修法请整件撤 |
| `layout/0007-backspace-via-real-key.patch`（2026-12-02 追加） | （无旧件，**部分回退 `layout/0006`**） | `src/pos-input-surface.c` `pos_input_surface_handle_backsapce()` + `on_keypad_symbol_pressed()` | **默认改回上游 0.59 的真 `KEY_BACKSPACE` 键事件**（私有 keymap 已把该码映射到 `BackSpace` keysym）；IM 编辑退到 `POS_BACKSPACE_VIA_IM=delete-surrounding` 后才用，且删「末个 UTF-8 字符」而不是 1 字节；keypad 退格改走共用 `pos_input_surface_submit_symbol()` | 低；但 **droidloom（按事件码转发键）需显式设该环境变量**，否则退格回到 0.59 上游语义 |
| `rime/0007-pipe-empty-stdout.patch`（2026-12-02 追加） | （无旧件） | `src/completers/pos-completer-pipe.c` `on_communicate_finish()` | pipe helper 输出空串（preedit 被删空）时不再读 `stdout_buf[-1]` | 极低；1 行 |
| `po/0005-zh-CN-translation.patch` | 旧 `po/0005`（S10，B 类） | `po/LINGUAS`（22 语言尾插 `zh_CN`）、`po/POTFILES.in`（`src/ui/keypad.ui`）、`po/zh_CN.po`（68 行原样） | 重落地 2 个插入点 + 新文件 | 极低；`zh_CN.po` 的 msgid 行号注释是 0.46 行号，仅注释不影响构建 |
| `0000-build-env-libsoup-floor.patch` | （无旧件） | `meson.build:133` `libsoup >= 3.6.6 → 3.6.5` | **编环境 delta，非功能件**：sysroot 的 libsoup 头 = 3.6.5（trixie 基座；sid 3.8.1 已被基座覆盖，lane K 当时拿到 3.8.1 的前提已不存在），代码未用任何 `SOUP_VERSION_*` 门控 API | 无（运行时不受影响）；上游投递不用此件 |

**未重落地（有意）**：
- 旧 `rime/0003`（S1，597 行 in-tree RIME completer 接线）→ **选 (a) pipe 方案**，依据见 §3；
- 旧 `rime/0004`（userdir fallback）→ 只对 in-tree Rime completer 有意义，pipe 方案下不适用；
- 旧 `haptic/0001`（S5）与 `sound/0002`（S11）→ **作废**：0.59 上游 `pos_input_surface_trigger_feedback()`（5 处按键路径 + `KEY_PRESS_EVENT`）已吸收两者语义（矩阵 §4.2）。

## 2. 交叉编产物（`build/sync-stevia-20261129/_b-059/`）

- 方法：`meson setup _b-059 --cross-file cross-aarch64-stevia.ini -Dtests=false -Dgtk_doc=false -Dman=false && ninja -C _b-059`；
  交叉包装 `cc-aarch64-elden.sh` 本轮补了 pc 绝对前缀漂移（`$SYS/include` → `$SYS/usr/include`）的改写。
- 主件 `src/phosh-osk-stevia`：ELF 64-bit **aarch64** pie；**max GLIBC_2.34 ≤ 2.41**；`NEEDED` 22 项、对 `out/sysroot-sid-arm64` 缺失 **0**；
  **sha256 `baa34fe28e8bae9601f5d51396548d60c1b28ce6636420c08a30958d4cafdb30`**（未 strip，带 debug_info）。
- 附带 `tools/pos-speech-test`（sha256 `7b37703cba9b62dc6876bee2fb075e592e690d1b72cfa70af6f4a216bb11d6f5`）。
- 安装名**现查结果**：0.59 可执行名 = **`phosh-osk-stevia`**（`src/meson.build:140`），desktop = `sm.puri.OSK0.desktop`（`Exec=@bindir@/phosh-osk-stevia --allow-replacement`），systemd user unit = `mobi.phosh.OSK.service`；schema = **`mobi.phosh.osk`**（path `/mobi/phosh/osk/`）。
- **round-trip 已验**：7 件补丁按序对 pristine 810aba7 `git apply` 全绿，结果树与本 lane HEAD 逐字一致（`git diff` 空）。
- payload：`payload/stevia-059-overlay.tar` = `meson install --destdir` 的 `/usr/local` 全量 overlay（二进制 + desktop + unit + gschema xml + 22 个 .mo 含 zh_CN + completers + layouts.json）；`payload/SHA256SUMS`。
  注意 meson 默认 prefix = `/usr/local` ⇒ 落 `/usr/local/bin/phosh-osk-stevia`、`/usr/local/share/...`，XDG 查找顺序天然压过包文件，`/usr/bin/phosh-osk-stub`（0.46 divert 件）原样保留作回退。

## 3. rime/0003 选路：**(a) 不做 in-tree 接线**

依据 = `archive/20261219-reports-old/stevia-pipe-completer-feasibility-20261129.md` + 本轮源码复核：
- 管道候选列表可表达（pipe 协议 = stdin 全量 preedit → stdout 换行候选）；候选条滚动 0.59 已上游吸收。
- **pipe 覆盖不了的**：空格选首选/数字选词/退格音节语义（脚本拿不到键事件）、候选点击的「无尾随空格回填」、`update`/`delete_surrounding` 通路 —— 即纯 pipe **不构成完整中文输入法**；但我们本轮只交付 OSK 本体，中文候选走 pipe PoC（`reports/artifacts/stevia-pipe-20261129/rime-pipe-backend.py` + `gsettings set mobi.phosh.osk.Completers.Pipe command ...`）先保底。
- 选 (a) 而非 (b) 的理由：in-tree 重放 ~250–350 行且每次升级重打；pipe 缺口收敛为一枚 ~30 行的上游补丁形状（可行性报告 §3(a)），上游化代价小一个量级。实测中**未发现 pipe 能覆盖已验证中文行为**的证据，也未发现「必须 in-tree」的行为（PoC 已演示候选），故不触发任务书里「默认 (a) 除非…」的翻转条件。

## 4. schema 改名 `sm.puri.phosh.osk` → `mobi.phosh.osk`：仓内影响清单（实测 grep）

设备升 0.59 后，以下**仓内脚本/包**必须同批改名，否则对应判据恒 FAIL（查不到 key）：

| 文件 | 现状 | 同批改法 |
|---|---|---|
| `scripts/ime-single-stack.sh`（8 处引用） | `:122/:126` C2 读/写 `sm.puri.phosh.osk.Completers default`；`:130/:135` C3 `Completers.Rime user-data` | `sed -i 's/sm\.puri\.phosh\.osk/mobi.phosh.osk/g'`；**C2 语义改**：0.59 无 in-tree rime，应改判 `Completers default`（pipe 时 = `Pipe`，其 `command` 指向 pipe 脚本）或暂降为 WARN |
| `scripts/deploy-desktop-shell.sh` | `:50` PKGS 含包名 `phosh-osk-stub`（保留，会话必需组件仍由它提供 sm.puri.OSK0）；`:505/:527` 读 `sm.puri.phosh.osk.Completers.Rime user-data` | schema 处同上 sed；包名不动 |
| `scripts/ime-candidates-check.sh` | `:77/:153` 进程名 grep 已同时匹配 `phosh-osk-stevia` | **无需改**（已兼容双名） |
| `scripts/doctor/22-desktop-chain.py` | `:81/:104/:266/:300` 匹配包名/组件 `phosh-osk-stub` | **无需改**（包还在，desktop 由 /usr/local overlay 提供） |
| `packaging/keyboard-settings/elden-keyboard-settings.py`（+ `files/usr/local/bin/elden-keyboard-settings` 同源） | `:30 GSCHEMA = "sm.puri.phosh.osk.Completers"` | 改 `mobi.phosh.osk.Completers`；**且** Rime 引擎项在 0.59 下不存在（schema 无 `Completers.Rime`），UI 需改列 Pipe 或隐藏 |
| `patches-userland/zh-ime-rime-20261123/verify/ime-zh-rime-verify.sh` | 旧参照件 | 只读不改；其判据对 0.59 会 FAIL，属预期（0.46 件对 0.46 树） |
| 文档类（`TASKS/NEXT.md`、`TASKS/dim/D18.md`、`PITFALLS/sessions/34{3,6,8}-*.md`、`packaging/keyboard-settings/README.md`） | 提及旧 schema | 收尾轮按需加「0.59 起改名」注记，不阻塞 |

（「15 个脚本」口径 = 全仓 grep 命中数，其中会话日志/报告占多数；**需要改代码的 = 上表前 2 项 + keyboard-settings 两文件**。）

## 5. 回归风险清单：`scripts/ime-single-stack.sh --check` C1–C9（0.59 上机后）

| 判据 | 断不断 | 断因 / 同批改法 |
|---|---|---|
| C1 `screen-keyboard-enabled` | **不断** | 与版本无关（phosh 侧 system-db 锁，前提是 phosh 仍 0.46 + 本 stevia） |
| C2 `Completers default = rime` | **断** | 0.59 schema 无 `rime` 名（无 in-tree completer）；改为接受 `pipe`（或留空 + pipe 后端另判），schema 名换 `mobi.phosh.osk` |
| C3 `Completers.Rime user-data` 非空 | **断（N/A）** | 该 key 在 0.59 schema 不存在；改为 N/A 或迁到 pipe daemon 自己的配置（可行性报告 §3(a)） |
| C4 fcitx5 不在会话 | 不断 | 与版本无关 |
| C5 老路常驻件 | 不断 | 同上 |
| C6 fcitx5 desktop NoDisplay | 不断 | 同上 |
| C7 osk 进程在跑 + 持 `sm.puri.OSK0` | **半断** | 进程名变 `phosh-osk-stevia`（`:196/:199` `grep -cx phosh-osk-stub` 落空）；DBus 名仍 `sm.puri.OSK0`（desktop 名未变）。改：进程 grep 加 `\|phosh-osk-stevia`（`ime-candidates-check.sh` 已是此写法，照抄） |
| C8 每键震动（`strings /usr/bin/phosh-osk-stub \| grep ELDEN_OSK_HAPTIC`） | **断（N/A）** | 0.59 震动走上游 lfb（`/usr/bin/phosh-osk-stevia` 无 `ELDEN_OSK_HAPTIC` 字符串、也不在 `/usr/bin`）；改判据 = `lfb` 事件在位（`gsettings get mobi.phosh.osk feedback-...`/fftheme）+ `KEY_PRESS_EVENT` 行为实测；`/etc/environment` 的 `ELDEN_OSK_HAPTIC_DEV` 行可删 |
| C9 RIME `menu/page_size=20` | **断（N/A→迁移）** | page_size 是 RIME schema 配置；pipe 方案下由 pipe 后端脚本/daemon 控制每页候选数，判据迁到 daemon 配置文件 |

## 6. deploy.sh

见本目录 `deploy.sh`（**默认 `--dry-run`**；`--apply` 实际落；`--rollback` 恢复 `/usr/bin/phosh-osk-stub` divert 件为现役）。动作 = scp overlay tar → 解到 `/` → `glib-compile-schemas /usr/local/share/glib-2.0/schemas` → 重启会话内 OSK 进程。**不自动改 `scripts/ime-single-stack.sh`**（§4/§5 的同批改法需人工过目）。

## 7. r65 增补（2026-12-08）：上游投递面再裁定

- **`layout/0006` / `0007` 均不再投递**：母 issue `#127` 已于 2026-12-02 关闭（我们自认原复现段有误、并撤回 `!344`），
  且我方 cleanup MR **`!348`（2026-12-04 merged）删掉了 `on_keypad_symbol_pressed()`** ⇒ `0006` 的 keypad 段在上游 `main` 已无落点，
  主布局段又反向于上游 `main:332` 的 `KEY_BACKSPACE` 键事件默认。两件**仅作本机串联件保留**（顺序 `0006`→`0007`，已验 `--check` 全绿）。
  裁定与命令读数 = `reports/stevia-draft-r65-20261208.md` §3。**设备行为不变**：默认走上游语义，droidloom 用 `POS_BACKSPACE_VIA_IM=delete-surrounding`。
- **`#57`（completer 注册表 / pipe 协议）= 评论稿**，无补丁：`r65-issue57-comment.md`（1185 字符 / 20 行，含 AI 披露行）。
  依据 = `PosCompleter` 已有 `set_surrounding_text`/`set_selected` vfunc（`src/pos-completer.h:50,70`），而 pipe completer 只实现 4 个 vfunc
  （`src/completers/pos-completer-pipe.c:380-383`）⇒ 缺的是实现不是 API。查重表（`#57` open+`helpwanted`、无实现 MR；`#28/#29/#32/#108/#109` 同族）见报告 §1。
