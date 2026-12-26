# zh-ime-rime 0.46 补丁集 → stevia 0.59 状态（N1，2026-12-20）

> 性质：主机侧只读清点结论；只读本仓与邻仓 `armlinux-phosh`，未改邻仓、未碰设备、未外发。
> 完整映射证据（对应件路径、行号/diff 口径、`git apply --check` 读数）见
> `reports/ime-osk-patch-inventory-20261220.md`；本文件只作本目录的常驻状态页。
> 红线：不写产品/机型标识与含该前缀的本地件全名。

## 数字（已核对）

- 本目录补丁文件实数 **11 枚**（`find patches-userland/zh-ime-rime-20261123 -name '*.patch'`）；
  路线报告 §1.2 表列 10 枚，另有一枚 `rime/0006-osk-stub-completion-bar-paging.patch` 未列入路线表，
  本状态页一并收口。
- 有判词 **11/11**：**已在 0.59 覆盖 4**、**对应但需重对 3**、**已过时 2**、**不适用 2**（合计 11）。
- 现役基线：`phosh-osk-stub 0.46.0`（本目录补丁）→ `stevia 0.59.0`（对应件在邻仓
  `armlinux-phosh/patches-userland/` 的 `stevia-059-rebase-20261202/` 01–13、`stevia-t116-t117-r72/` 14–15、
  `stevia-t55-20261203/0001` 等后续系列）。

## 逐枚判词（11/11）

| # | 本目录补丁 | 0.59/后续对应件（邻仓只读） | 判词 | 上游处理 |
|---|---|---|---|---|
| 1 | `rime/0003-…completer-wiring` | 无（0.59 改 `pipe` completer） | **已过时** | 不投；由 U1 pipe 协议扩展取代 |
| 2 | `rime/0004-…userdir-fallback` | 无（仅 0003 in-tree completer） | **已过时** | 不投；随 0003 |
| 3 | `rime/0005-…completer-always-active` | `stevia-059-rebase` 02/03 + `stevia-t116-t117-r72/15` | **对应但需重对** | U1/U4；main 无 `completer_composes_by_itself()`，需重对 |
| 4 | `haptic/0001-…keypress-haptic-hook` | 无 | **不适用** | 不投（设备硬件/本地封装） |
| 5 | `sound/0002-…keypress-sound-hook` | 无 | **不适用** | 不投（本地音效资产） |
| 6 | `layout/0002-…terminal-arrows` | `stevia-059-rebase/01-0002-terminal-arrows` | **已在 0.59 覆盖** | U6；投前对 main 重核（当前 `git apply --check` 干净） |
| 7 | `layout/0003-…keypad-menu-return` | `stevia-059-rebase/04-0003` + `11-0009-keypad-entry-always` | **已在 0.59 覆盖** | U7；先核 `!348` 后 main 是否已有等价 |
| 8 | `layout/0004-…keypad-menu-key` | `stevia-059-rebase/05-0004-keypad-menu-key` | **已在 0.59 覆盖** | U7；05 对 main `git apply --check` 失败，需重对 |
| 9 | `po/0005-…zh-CN-translation` | `stevia-059-rebase/07-0005-zh-CN-translation` | **已在 0.59 覆盖** | U5；注意上游 main 已有 `po/zh_CN.po`（11-29，覆盖 9/11 条），投前查重（见 N3 报告） |
| 10 | `layout/0006-…backspace-via-input-method` | `stevia-059-rebase/06-0006` + `08-0007` + `stevia-t55/0001` | **对应但需重对** | U8；需设计对齐 + 查重（`#127`/`!348` 已消解大半） |
| 11 | `rime/0006-…completion-bar-paging` | 仅滚动半边被 main 吸收；`page_prev/page_next` 与 Rime 段无对应 | **对应但需重对** | 不随 U1；翻页按钮另议，Rime 段已过时 |

## 边界与用法

- 本目录 11 枚补丁只是 **0.46 历史/证据**：不按 0.46 形态直接投上游；0.59 实物与上游 MR 台账归
  `armlinux-phosh`（见本仓 `README.md` 边界）。
- 未改本目录任何补丁正文；未改邻仓任何文件；未碰设备、未外发、未 push。
