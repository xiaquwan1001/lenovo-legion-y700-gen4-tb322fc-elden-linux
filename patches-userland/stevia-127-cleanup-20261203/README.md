# stevia `#127` cleanup MR — 补丁目录（2026-12-03；**★已外发：MR !348** <https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/348>，分支已在 fork `xuqianhui1001/stevia` 上，commit `86aac6e`）

**报告 = `reports/stevia-127-cleanup-mr-20261203.md`**（判据、MR 标题与正文、查重证据、门禁原始读数都在那一份；本 README 只放操作面）。

## 文件

| 文件 | 说明 |
|---|---|
| `0001-input-surface-Remove-dead-on_keypad_symbol_pressed.patch` | 唯一一枚：删 `src/pos-input-surface.c` 里永不可达的 `on_keypad_symbol_pressed()` + 它的 `gtk_widget_class_bind_template_callback()` 行。**1 文件 / +0 −19 行**，`git am` 直接承接 |

## 基线与推送目标（父代理执行）

- 上游 = `World/Phosh/stevia`（project id **19269**），基线 = `main` @ **`9ef1759f5bc54c1a630a0de684f35ffdd4127d8d`**（2026-12-03 `git fetch origin main` 实取）。
- 本地树 = `build/sync-stevia-20261129`（HEAD 仍是 `533a9b3` = `v0.59.0-7`，**tracked 零改动**；
  基线件用 `git archive FETCH_HEAD` 取，不动工作树）。
- 源分支 = fork `xuqianhui1001/stevia` 的 `input-surface-drop-dead-keypad-callback`，**只放这 1 枚 commit**：
  不带 `patches-userland/stevia-059-rebase-20261202/` 的任何本地件，也不带编译时为起编做的 libsoup 版本放宽。

## 门禁（原始读数在报告 §4）

```console
$ git apply --check 0001-*.patch          # rc=0（对 git archive FETCH_HEAD 出的 src/pos-input-surface.c）
$ git am 0001-*.patch                     # rc=0，1 file changed, 19 deletions(-)
$ python3 .gitlab-ci/check-style.py --sha HEAD~1      # rc=0（仓内脚本 + 仓内 uncrustify.cfg）
$ ninja -C _b && cmp /tmp/stevia-binary-BASELINE _b/src/phosh-osk-stevia
IDENTICAL     # sha256 233cc7e64e60206b9ef5318d073767403f5640e1d100a2f0ca02d197890a2d44（两侧同一哈希）
```

**最后一行是本补丁的主证据**：同一 meson 目录里只切换 `src/pos-input-surface.c`，
基线（含死函数）与打完补丁两次编译的**链接产物逐字节相同** ⇒ 「无行为变化」是实测。
日志与哈希 = `reports/artifacts/stevia-127-cleanup-ninja-{baseline,patched}.log`、`reports/artifacts/stevia-127-cleanup-binary.sha256`。

## 红线（备料轮实际做到）

（备料轮）未 push、未建 MR、未在 `#127` 留 note、未改任何 issue/MR 状态；所有 `git am` / `meson` / `ninja` 都在 `/tmp` 一次性目录；
`build/sync-stevia-20261129` tracked 文件零改动；零设备操作；查重走匿名只读端点（未用 token）。
