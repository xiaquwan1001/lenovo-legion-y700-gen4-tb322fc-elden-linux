# OSK 复现 A/B/C 三面实测（r73 接管版，2026-12-10 18:08–18:13 CST）

> 判据：`sm.puri.OSK0 Visible`（唯一真值）+ 拖拽期设备侧 0.15 s 稠密采样 + 截图 sha。
> 驱动：`scripts/osk-face-run.sh`（本次新增；`--check` 可对 readings.tsv 复判）。
> 原始读数：`out/osk-r73-manual/{A,B,C}/{readings.tsv,env.txt,shots/}`；拖拽期稠密采样的 `true` 计数已抄进 `readings.tsv`
> 的 `drag-poll` 行（设备侧 `/tmp/oskr73-*/vis-<face>-s1.log` 在收尾清理中已删，原始行号不可再查——这是本轮的一个可复现性折扣，已照实记）。
> 前置 lane 的诚实复盘（含发行版原件 sha 链、前半段的设备侧坑）：`reports/osk-repro-stock-r73-20261210-lane.md`。

## §0 结论（一句话 + 三行读数）

**上游 phoc 0.59.0 不复现「拖拽滚动时 OSK 反复弹起」；该现象只在我们 2026-12-03 的本地补丁 T98 上复现；
T114 已把它修掉。issue #436 的前提在我们这一侧，不在上游。**

| 面 | `/usr/bin/phoc` sha256 | s1 拖拽期 OSK | 稠密采样 true | s1b（收起后再点文本区） |
|---|---|---|---|---|
| **A** 发行版原件 `phoc 0.59.0-1` | `0f2b6bd8f4627663…`（= Debian 包内件，`dpkg-deb -x` 双源核对） | **保持隐藏**（drag-end false） | **0** | **能请回来**（Visible=true）⇒ 窄缺口不成立 |
| **B** 发行版 + T98（`out/phoc-t98-20261203/phoc`，我们的 12-03 补丁件） | `82c0c5953d964cdc…` | **弹起**（drag-end true） | **8** | 未跑（s1 已判红后按设计不继续） |
| **C** 发行版 + T114（`out/phoc-t114-tap-r72/phoc`，现役件） | `345d1e643a7aebeb…` | **保持隐藏**（drag-end false） | **0** | **能请回来**（Visible=true） |

- 三面共用同一套 `phosh 0.59.0-1+b1`（`/usr/libexec/phosh` = `8f6dc44b…`）、`phosh-common 0.59.0-1`、
  `phosh-osk-stevia 0.59.0-1`（`733828df…`）；`dpkg -V` 四包空（见各面 `env.txt`）。
- 会话：A 面会话为 17:20:55 起（未换 phoc）；B/C 面各 `systemctl restart greetd` 换件后重拉（时刻见 §3）。
- 正向对照（tap 文本区 ⇒ OSK 必须弹起）三面都过；**对照不过的面一律不作阴性引用**（前半段 lane 的两次 s1 就是这个原因作废的，见 lane 报告 §0）。

## §1 场景与判据

1. **s1 主场景**：tap 编辑器文本区（正向对照，OSK 必须弹起）→ 收起 → 3 段触摸拖拽（每段 40 步 / 14 ms）
   → 拖拽期设备侧 0.15 s 稠密采样 `Visible` → drag-end 读数。
   判红 = drag-end `Visible=true` 或稠密采样出现 true。
2. **s1b 阴性缺口**：收起后再 tap 同一文本区，OSK 是否回来（判 SKIP 而非 PASS：回来 = 缺口不成立）。

## §2 方法学与**已知限制**（照实记，别当无条件结论）

- **收起路径不是 Escape**：`phoc:src/keyboard.c:191` 的 `XKB_KEY_Escape` 分支只做 `end_grab`，**不隐藏 OSK**；
  实测 `wtype -k Escape` 后 `Visible` 仍 true。本驱动改用 **Super（进 overview，焦点离开 ⇒ OSK 隐藏）→ Escape（回应用）**，
  实测三面都能稳定收起（`collapse=false` 三面全成立）。
- **拖拽在 gnome-text-editor 里是选区不是滚动**：实测拖拽后出现选区手柄、文本未滚动（截图 `A/shots/s1-drag-end.png`）。
  ⇒ 本实验测的是「**触摸按下落在已启用 text-input 的表面上**」这条代码路径（正是 T98/T114 与上游的差异点），
  **不是**"滚动"本身。上游 #436 正文里的 "drag-to-scroll" 措辞我们不再引用。
- **触摸坐标映射未收敛**：旋转屏（`Transform 270`、缓冲 3040×1902、逻辑 1013×634）下 native↔逻辑换算
  在本机多次标定互相矛盾（`PITFALLS #893` 家族）；因此驱动**只依赖"落点在文本区内"**（整屏几乎都是文本），
  不依赖任何精确坐标，也不做"点某个按钮"的操作。
- **会话重启后 greetd 停在「向上滑动以解锁」页**：触摸上滑手势本机未标定成功；实测键盘按键可通过
  （`wtype -k space/Return/Escape`），驱动在换件重启后自动过这道闸。
- **误判防线**：三面各带正向对照；A/C 面的 false 是"对照已过 + 收起已成立"之后测到的，不是输入未达。

## §3 逐面时间线（重启时刻 + 读数）

| 面 | 换件 | 会话/SHA 生效 | 读数时刻 | 结果 |
|---|---|---|---|---|
| A | 无（已是发行版件） | 17:20:55 起的会话（phoc pid 109824） | 18:08:01–18:08:24 | s1 false/0；s1b retap true |
| B | `0f2b6bd8` → `82c0c595` + `restart greetd` | 18:10 前后（`wtype` 过 greeter 闸） | 18:11:54–18:12:22 | s1 **true/8** |
| C | `82c0c595` → `345d1e64` + `restart greetd` | 18:12:5x | 18:12:59–18:13:23 | s1 false/0；s1b retap true |

读数原文（每行 = 时刻 / 面 / 场景 / 阶段 / Visible / 截图 sha8）：

```
A 18:08:04 s1 focus true 16f2fd63 | 18:08:09 s1 collapse false 5bd2cdab | 18:08:12 s1 drag-end false 4560f9a0 | dense true_count=0
  18:08:15 s1b focus true 18cec1c7 | 18:08:21 s1b collapse false 2cb91267 | 18:08:24 s1b retap true bd1863bb
B 18:11:57 s1 focus true 3dc43f06 | 18:12:02 s1 collapse false 1eab60d2 | 18:12:21 s1 drag-end true 8a0d9478 | dense true_count=8
C 18:13:03 s1 focus true fa24227b | 18:13:08 s1 collapse false 88d810d4 | 18:13:11 s1 drag-end false 2bcd5170 | dense true_count=0
  18:13:14 s1b focus true ecffa8db | 18:13:20 s1b collapse false e578844e | 18:13:23 s1b retap true e08c201c
```

- 截图取自 `out/osk-r73-manual/<face>/shots/`（`grim`，先 `rm` 再写；sha8 与读数一一对应）。
  B 面 `s1-drag-end.png` 目视可见：键盘已展开、候选行在位。
- 复判命令：`scripts/osk-face-run.sh --check out/osk-r73-manual/<face>/readings.tsv`。

## §4 对 issue #436 的处置建议（待用户放行，未发）

1. **#436 不能留成现状**：它的 5 句事实陈述已被我们自己证伪（`reports/osk-code-logic-r73-20261210.md`），
   现在又有了 A 面实测（发行版原件不复现）。**建议由我们主动改写为"已撤回"并关闭**，
   或按维护者意愿由他关；回复稿 = `out/gitlab-r73-phoc/reply-guidog-draft-v2.md`（待填 A/B/C 读数）。
2. **窄 issue 不立项**：A 面 s1b 实测"收起后点文本区能请回 OSK"（Visible=true）⇒ 原设想的那条缺口在发行版上不成立
   （`out/gitlab-r73-phoc/narrow-issue-draft.md` 因此作废，不投）。
3. **MR !830 已被维护者关闭**，不重开。

## §5 与前半段 lane 报告的差异（避免两份说法）

- lane 报告（`reports/osk-repro-stock-r73-20261210-lane.md`）结论是「面 A SKIP，未完成」——**那是 17:41 的状态**；
  本报告是 18:08–18:13 的接管实测，**以本报告为准**（lane 报告仍有效的是 §1.2 发行版件双源 sha 链与 §2 的坑清单）。
- lane 未解决的三件事在本轮解决：① 收起不用 Escape（改 Super+Escape，且 Escape 不隐藏 OSK 有源码依据）；
  ② 正向对照做成硬闸；③ 换件后客户端要重拉、greeter 锁屏要用按键过闸。
