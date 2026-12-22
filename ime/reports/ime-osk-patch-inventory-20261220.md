# IME/OSK 0.46 → 0.59 补丁映射清单（N1，2026-12-20）

> 性质：主机侧只读清点；只读 `armlinux-ime` 与邻仓 `armlinux-phosh`，未改邻仓、未碰设备、未外发。
> 依据：`patches-userland/zh-ime-rime-20261123/`（基线 `phosh-osk-stub 0.46.0`）对照
> `armlinux-phosh/patches-userland/stevia-059-rebase-20261202/`（基线 `stevia v0.59.0`）及后续系列；
> 另在 `/tmp` 的一次性 `stevia` main 快照（`2160702a`，2026-12-20）上跑了 `git apply --check`（只读）。
> 红线：本文件不写产品/机型标识与含该前缀的本地件全名。

## §0 数字

- **本仓补丁文件实数 = 11 枚**（`find patches-userland/zh-ime-rime-20261123 -name '*.patch'`）：
  路线报告 §1.2 表列 10 枚，实际另有一枚 `rime/0006-osk-stub-completion-bar-paging.patch`（未列入路线表，本清单一并收口）。
- **有判词 = 11/11**；四值分布：**已在 0.59 覆盖 4**（layout/0002、layout/0003、layout/0004、po/0005）、
  **对应但需重对 3**（rime/0005、layout/0006、rime/0006）、**已过时 2**（rime/0003、rime/0004）、
  **不适用 2**（haptic/0001、sound/0002）。合计 11 枚。
- **0.59 对应件位置**：`armlinux-phosh/patches-userland/stevia-059-rebase-20261202/`（01–13）+
  `stevia-t116-t117-r72/`（14–15）、`stevia-t55-20261203/0001` 等后续系列。

## §1 逐枚映射表（11/11）

判词口径（四值）：
- **已在 0.59 覆盖**：0.59 rebase/后续系列有直接对应件且语义等价（本仓 0.46 件只作历史/证据）。
- **对应但需重对**：0.59 有对应或被后续件部分覆盖，但语义、拆分或基线（main 前进）不同，投上游前必须重做/查重。
- **已过时**：0.46 时代专用件，0.59 路线已整体弃用。
- **不适用**：设备硬件/本地资产，不进入补丁面。

| # | 0.46 补丁（本仓 `patches-userland/zh-ime-rime-20261123/`） | 0.59/后续对应件（邻仓 `armlinux-phosh/patches-userland/`） | 语义等价 | 判词 | 上游可投性 |
|---|---|---|---|---|---|
| 1 | `rime/0003-osk-stub-rime-completer-wiring.patch`（597 行；manager/meson/gschema/gresource + in-tree completer） | 无（0.59 路线改 `pipe` completer；`data/` 与 `src/completers/` 无 Rime 件） | 否 | **已过时** | 不投（B 案 in-tree 引擎留档；由 U1 pipe 协议扩展取代） |
| 2 | `rime/0004-osk-stub-rime-userdir-fallback.patch`（55 行） | 无（仅 0003 的 in-tree completer 读 `user-data`） | 否 | **已过时** | 不投（随 0003；daemon 侧自行读 XDG 目录） |
| 3 | `rime/0005-osk-stub-rime-completer-always-active.patch`（50 行） | `stevia-059-rebase-20261202/02-0005-completer-always-active.patch`（新增 `completer_composes_by_itself()`）+ `03-0006-pipe-completes-by-itself.REWRITTEN.patch`（`Rime`/`pipe`）+ `stevia-t116-t117-r72/15-0014-pipe-honors-word-completion.patch`（拆出 `completer_only_fills_completion_bar()` 并按 `completion_enabled` 门控） | 部分等价（0.59 把「自组词恒活跃」扩到 `pipe`，15 再把 `pipe` 受 word-completion 开关门控） | **对应但需重对** | U1/U4：当前 main 无 `completer_composes_by_itself()`（`pos-input-surface.c` 的 active 判定直接查 `completion_enabled`），0.59 的 02/03 需重对 main |
| 4 | `haptic/0001-osk-stub-keypress-haptic-hook.patch`（27 行；env 门控 spawn 震动） | 无（0.59 rebase 线未带） | 否 | **不适用** | 不投（设备硬件/本地封装；不进入补丁面） |
| 5 | `sound/0002-osk-stub-keypress-sound-hook.patch`（35 行；env 门控 spawn 按键音） | 无（0.59 rebase 线未带） | 否 | **不适用** | 不投（本地音效资产） |
| 6 | `layout/0002-osk-stub-terminal-arrows.patch`（93 行；`pos-vk-driver.c` +2 符号，`terminal.json` 方向键/Home/End 层） | `stevia-059-rebase-20261202/01-0002-terminal-arrows.patch` | 是（同名同语义；0.59 行号偏移） | **已在 0.59 覆盖** | U6：小件可上游；投前对当前 main 重核布局结构（main 上 `git apply --check` 干净） |
| 7 | `layout/0003-osk-stub-keypad-menu-return.patch`（97 行；布局菜单加 Keypad + 数字用途 `select-layout "keypad"` + `menu_activated` 类型修正） | `stevia-059-rebase-20261202/04-0003-keypad-menu-return.patch` + `11-0009-keypad-entry-always.patch`（无条件加 Keypad 入口） | 是（11 放宽入口；0.59 `!348` 已删死回调 `on_keypad_symbol_pressed`） | **已在 0.59 覆盖** | U7：投前查 main 是否已有等价（`!348` 之后）；`04` 对 main `git apply --check` 干净，`11` 需重对 |
| 8 | `layout/0004-osk-stub-keypad-menu-key.patch`（144 行；`keypad.ui` 菜单键 + `pos-keypad.c` 信号 + `input-surface.ui` 接线） | `stevia-059-rebase-20261202/05-0004-keypad-menu-key.patch` | 是（0.59 行号偏移；`keypad.ui` 行结构变化时需重排） | **已在 0.59 覆盖** | U7：小 UI；投前对 main 重核（05 对 main `git apply --check` 失败于 `pos-input-surface.c:1933` 上下文，需重对） |
| 9 | `po/0005-osk-stub-zh-CN-translation.patch`（79 行；`po/zh_CN.po` 11 条 + `LINGUAS`/`POTFILES.in`） | `stevia-059-rebase-20261202/07-0005-zh-CN-translation.patch` | 是（0.59 `po/LINGUAS` 已有多语种，hunk 需重排） | **已在 0.59 覆盖** | U5：最易上游（纯翻译）；07 对 main `git apply --check` 失败于 `po/LINGUAS:20`，需重对 |
| 10 | `layout/0006-osk-stub-backspace-via-input-method.patch`（36 行；keypad + 主布局退格走 `delete_surrounding_text(1,0,TRUE)`） | `stevia-059-rebase-20261202/06-0006-backspace-via-input-method.patch` + `08-0007-backspace-via-real-key.patch`（默认改真 `KEY_BACKSPACE` 键事件，env 回退 IM 编辑）+ `stevia-t55-20261203/0001-editing-keys-keep-evdev-codes.patch`（编辑键保留 evdev 码） | 部分等价（0.59 把默认路径改为真键事件；IM 编辑降为 env 回退；T55 修编辑键码点） | **对应但需重对** | U8：需上游设计对齐 + 查重（`#127` 已由 `!348`+上游路径消解大半）；06/08 对 main `git apply --check` 均失败，需重对 |
| 11 | `rime/0006-osk-stub-completion-bar-paging.patch`（155 行；`completion-bar.ui` 滚动 + `page_prev/page_next` + Rime page size） | 0.59/main 仅覆盖滚动半边（main `src/ui/completion-bar.ui:34` `GtkScrolledWindow`，`src/pos-completion-bar.c:48`）；`page_prev/page_next` 在 main 0 命中；Rime 部分无对应 | 部分等价（滚动半边已被上游吸收；翻页按钮与 Rime page size 未覆盖/已过时） | **对应但需重对** | 不随 U1；翻页按钮可另议小 UI，Rime 特有段已过时 |

## §2 0.59 及后续系列里没有 0.46 对应件的补丁（只作分工索引）

- `stevia-059-rebase-20261202/09-0007-pipe-empty-stdout.patch`：pipe 空 stdout 越界读修复（对应路线 U2；0.46 无此件）。
- `stevia-059-rebase-20261202/10-0000-build-env-libsoup-floor.patch`：交叉 sysroot 构建环境放宽（非上游件）。
- `stevia-059-rebase-20261202/12-0011-completion-mode-button-hidden.patch`：无 `mode-symbol` 时隐藏模式键（U3；main 需重对？`git apply --check` 干净）。
- `stevia-059-rebase-20261202/13-ime-activate-on-press.patch`：T98 stevia 半（配合 phoc 邻接件；已废/非 IME 核心）。
- `stevia-t116-t117-r72/14-0013-completion-trailing-space.patch`：CJK 候选无尾空格（U4；0.46 无对应件）。
- `stevia-t116-t117-r72/15-0014-pipe-honors-word-completion.patch`：pipe 受 word-completion 门控（U4；见上第 3 行）。
- `stevia-T118-candidate-only-r72/`：候选栏常驻（未部署、已回退；不投）。
- `stevia-127-cleanup-20261203/0001-…patch`：删死回调（= MR `!348`，已合 2026-12-04；见 N3 报告）。
- `stevia-keypad-backspace-20261129/`（`!344` 已关）、`stevia-split-kbd-*`（`!350` 在飞，归 `armlinux-phosh`）、
  `stevia-pointer-swipe-20261211/`、`stevia-extkbd-candidate-bar-20261211/`：0.46 无对应件。

## §3 复核证据（只读命令/结果）

```console
# 本仓实数
$ find patches-userland/zh-ime-rime-20261123 -name '*.patch' | wc -l
11

# 0.59 对应件（邻仓只读）
$ ls ../armlinux-phosh/patches-userland/stevia-059-rebase-20261202/
01-0002-terminal-arrows.patch  02-0005-completer-always-active.patch
03-0006-pipe-completes-by-itself.REWRITTEN.patch  04-0003-keypad-menu-return.patch
05-0004-keypad-menu-key.patch  06-0006-backspace-via-input-method.patch
07-0005-zh-CN-translation.patch  08-0007-backspace-via-real-key.patch
09-0007-pipe-empty-stdout.patch  10-0000-build-env-libsoup-floor.patch
11-0009-keypad-entry-always.patch  12-0011-completion-mode-button-hidden.patch
13-ime-activate-on-press.patch

# 0.59 各枚对当前 main 快照（2160702a，/tmp 只读 clone）的 git apply --check
01-0002-terminal-arrows                     OK
02-0005-completer-always-active             OK
03-0006-pipe-completes-by-itself.REWRITTEN  FAIL  (src/pos-input-surface.c:2546，需先落 02)
04-0003-keypad-menu-return                  OK
05-0004-keypad-menu-key                     FAIL  (src/pos-input-surface.c:1933)
06-0006-backspace-via-input-method          FAIL  (src/pos-input-surface.c:825)
07-0005-zh-CN-translation                   FAIL  (po/LINGUAS:20)
08-0007-backspace-via-real-key              FAIL  (src/pos-input-surface.c:314)
09-0007-pipe-empty-stdout                   OK
11-0009-keypad-entry-always                 FAIL  (src/pos-input-surface.c:1056)
12-0011-completion-mode-button-hidden       OK

# v0.59.0 有 `completer_composes_by_itself` 吗？没有（由 02 新增；main 也没有）
$ git -C <cache>/sync-stevia-20261129 show v0.59.0:src/pos-input-surface.c | grep -c completer_composes_by_itself
0
$ grep -c completer_composes_by_itself /tmp/stevia-main/src/pos-input-surface.c
0

# rime/0006 的翻页按钮在 main 是否已有？
$ grep -c 'page_prev\|page_next' /tmp/stevia-main/src/ui/completion-bar.ui /tmp/stevia-main/src/pos-completion-bar.c
0 / 0
```

## §4 边界

- 只读 `armlinux-phosh` 的 `patches-userland/` 与 README/报告，**未写邻仓任何文件**。
- 未改 `patches-userland/zh-ime-rime-20261123/` 的任何补丁正文；仅新增 `STATUS-0.59.md` 与本报告。
- 未碰设备、未外发、未 push；本地 commit 中文标题。
