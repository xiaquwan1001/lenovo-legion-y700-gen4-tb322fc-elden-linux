# stevia 0.59 rebase 补丁集（2026-12-02，lane G）

> 基线 = 上游 tag **v0.59.0**（`build/sync-stevia-20261129` = `810aba7`）。
> worktree = `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（分支 `stevia-rebase-20261202`，未做任何 commit；
> 逐件 rebase 用 `git write-tree`/`git diff-tree` 取树间 diff，产物即本目录）。
> 来源 = `patches-userland/stevia-059-20261129/`（TSV 行 21–30）+ `patches-userland/stevia-keypad-backspace-20261129/`（TSV 行 31，MR !344）。

## 0. 三行数字

- **补丁总数 = 11**（layout 5 + rime 3 + po 1 + 编环境 1 + !344 1）
- **rebase 净成功 = 10**（全部干净落上 v0.59.0；含 1 件重写）
- **需重写 = 1**（rime/0006：原文件 hunk 行数错，非内容冲突）；**已吸收/跳过 = 1**（!344，语义被子件覆盖）

> 2026-12-03 追加 11–13 三件（lane H5 的 11/12 与本轮 L5 的 13）：在役件 `out/stevia-059-rebase-20261202/phosh-osk-stevia`（`e223f94a…`，12 枚补丁，设备 `/usr/bin/phosh-osk-stevia` 现测同一 sha256）；
> T98 件 `out/stevia-t98-20261203/phosh-osk-stevia`（`1cff4249…`，13 枚补丁）。

## 1. 逐件台账（apply 顺序 = 编号）

| # | 本目录补丁 | 来源 | git apply --check 结果 | 裁决 |
|---|---|---|---|---|
| 01 | 0002-terminal-arrows | stevia-059-20261129/layout | 干净 | 原样（偏移不变） |
| 02 | 0005-completer-always-active | stevia-059-20261129/rime | 干净 | 原样（0.59 无该函数，整件为新增，无偏移问题） |
| 03 | 0006-pipe-completes-by-itself.REWRITTEN | stevia-059-20261129/rime | **原文件损坏**（hunk 少一行尾部上下文，git apply 报「第 24 行损坏」） | **重写**：按 1 行语义（`"Rime" \|\| "pipe"`）重新生成 hunk；未跑 meson/ninja，仅 sed + 树间 diff |
| 04 | 0003-keypad-menu-return | stevia-059-20261129/layout | 干净 | 原样 |
| 05 | 0004-keypad-menu-key | stevia-059-20261129/layout | 干净 | 原样（keypad.ui 第 5 行，0.60 若改行数需重排） |
| 06 | 0006-backspace-via-input-method | stevia-059-20261129/layout | 干净（**必须排在 05 之后**；单独对 pristine check 会因上下文落空失败，属顺序依赖非冲突） | 原样 |
| 07 | 0005-zh-CN-translation | stevia-059-20261129/po | 干净 | 原样 |
| 08 | 0007-backspace-via-real-key | stevia-059-20261129/layout | 干净（同样依赖 06 在前） | 原样 |
| 09 | 0007-pipe-empty-stdout | stevia-059-20261129/rime | 干净 | 原样 |
| 10 | 0000-build-env-libsoup-floor | stevia-059-20261129（TSV 行 30，obsolete-drop/编环境 delta） | 干净 | 原样保留（仅为交叉 sysroot 3.6.5；上游投递与纯 /usr 打包不用此件） |
| — | stevia-keypad-backspace-20261129/0001（MR !344，TSV 行 31） | 独立目录 | **check 失败：`src/pos-input-surface.c:827 补丁未应用`** | **已吸收，不 apply**：layout/0006+0007 落上后 `on_keypad_symbol_pressed()` 已把 IM 活跃时的 keypad 退格改走 `pos_input_surface_submit_symbol()`（工作树 `src/pos-input-surface.c:865`），与 !344 语义逐字等价。上游 MR 仍 open，投递照旧从原目录取 |
| 11 | 0009-keypad-entry-always | 2026-12-03 lane H5（无旧件） | 干净 | 布局菜单里**无条件**加 `Keypad`；见 `archive/20261219-reports-old/osk-user-feedback-20261203.md` §1 |
| 12 | 0011-completion-mode-button-hidden | 2026-12-03 lane H5（无旧件） | 干净 | `pipe` 补全器无 mode 时藏掉 `mode_button`；见 `archive/20261219-reports-old/osk-ui-path-and-candidates-20261203.md` |
| 13 | ime-activate-on-press | 2026-12-03 lane L5（T98，无旧件） | 干净（`pos-app.c`/`pos-input-method.c` 不被 01–12 触碰 ⇒ 对 pristine v0.59.0 也能单独 check） | 隐藏后「再点输入区」不回调的 stevia 半：`PosInputMethod` 新增 `activate` 信号（重复 activate 也发），`pos-app.c` 在「已 active + surface 被隐藏 + 门控允许」时把 surface 重新显示；**必须配** `../phoc-t98-20261203/0001-…`（唯一能发 activate 的是 compositor）。判定链 = `archive/20261219-reports-old/t98-ime-deactivate-20261203.md` |

## 2. 验证（全部离线，未编译）

1. 10 件按序对 pristine v0.59.0 `git apply --check` + apply → **全绿**；round-trip 最终树 = 首轮树（`489e990b`）。
2. 最终树与旧 lane HEAD `533a9b3`（= v0.59.0 + 7 个本地 commit，2026-11-29/12-02 已两次构建验证）**`git diff` 为空**，逐字节一致。
3. 「上游是否已实现」取证（复核 TSV 行 21–31 的 grep 结论，全部仍成立）：
   `git -C build/sync-stevia-20261129 show v0.59.0:src/layouts/terminal.json | grep -cE '"(Left|Up|Right|Down|Home|End)"'` = 0；
   `grep -c 'btn_layout_menu\|BACKSPACE_VIA_IM\|composes_by_itself' v0.59.0 -- src` = 0；
   `show v0.59.0:po/LINGUAS | grep -c zh_CN` = 0；
   `show v0.59.0:src/completers/pos-completer-pipe.c` `:315` 仍 `&stdout_buf[strlen(stdout_buf)-1]`；
   `ls-remote origin refs/merge-requests/344/head` = `32d3f31…`（!344 仍 open）。

## 3. 旧目录关系

**只读，未改动** `stevia-059-20261129/` 与 `stevia-keypad-backspace-20261129/`；本目录为独立 rebase 产物。
后续编译/打包/投递应以本目录 10 件为准（03 件在旧目录里本来就是坏的，不能直接用）。

## 4. 13 号件（T98）的 round-trip 与自检

```console
$ # pristine v0.59.0（git archive 810aba7）→ 按序 apply 01..12 → apply 13
$ diff -q src/pos-app.c <worktree>/src/pos-app.c && diff -q src/pos-input-method.c <worktree>/src/pos-input-method.c
ROUNDTRIP-IDENTICAL
$ sh ../phoc-t98-20261203/verify.sh      # 两件一起的静态自检，含变异测试
```

编译注记：`~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase` 增量 `ninja -j12` = 5/5 通过（不需要 `--allow-shlib-undefined`；
max GLIBC 2.34、`NEEDED` 21 项与在役件逐项相同、`preinstall-soname-check.sh` 全绿）。
