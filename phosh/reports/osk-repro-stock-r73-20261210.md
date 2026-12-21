# OSK 复现 A/B/C 三面实测（r73 接管版，2026-12-10 18:08–18:13 CST）

> 判据：`sm.puri.OSK0 Visible`（唯一真值）+ 拖拽期设备侧 0.15 s 稠密采样 + 截图 sha。
> 驱动：`scripts/osk-face-run.sh`（本次新增；`--check` 可对 readings.tsv 复判）。
> 原始读数：`out/osk-r73-manual/{A,B,C}/{readings.tsv,env.txt,shots/}`；拖拽期稠密采样的 `true` 计数已抄进 `readings.tsv`
> 的 `drag-poll` 行（设备侧 `/tmp/oskr73-*/vis-<face>-s1.log` 在收尾清理中已删，原始行号不可再查——这是本轮的一个可复现性折扣，已照实记）。
> 前置 lane 的诚实复盘（含发行版原件 sha 链、前半段的设备侧坑）：`reports/osk-repro-stock-r73-20261210-lane.md`。
> **★2026-12-10 第七十四轮补正（不影响本报告任何结论）**：本驱动写死的 native 坐标存在**方向镜像**（`scripts/osk-retrigger-probe.sh` 的
> `lg2ph` 当时漏了 `Transform 270` 的 `nat_x = 1904 - ly*scale`）⇒ 报告正文里凡写「拖拽向上/上滑」的地方，
> **实际执行的是向下拖**（`1600→500` ⇒ 屏幕 ly 101→468）。判据（`sm.puri.OSK0 Visible` 采样 + 件 sha）与「触摸按下落在已启用 text-input 的表面上」
> 这条被测路径都不受影响；细节与新映射见 `PITFALLS #895`、`reports/firefox-touch-injection-r74-20261210.md`。

## §0 结论（一句话 + 四行读数）

**上游 phoc 0.59.0 不复现「拖拽滚动时 OSK 反复弹起」；该现象只在我们 2026-12-03 的本地补丁 T98 上复现；
T114 已把它修掉。而原先担心的「窄缺口」（面板被 IM 自己收起后点不回来）在发行版原件上也不成立。**

四场景 × 三面（每格 = 收面板后 `Visible` / 拖拽期稠密采样 `true` 计数）：

| 场景 | A 发行版原件 `0f2b6bd8…` | B 原件+T98 `82c0c595…` | C 原件+T114 `345d1e64…` |
|---|---|---|---|
| **s1** 收起（Super→overview→Escape）+ 拖 3 段 | **保持隐藏** / 0 | **弹起** / 10 | **保持隐藏** / 0 |
| **s1b** 同上收起后 tap 同一文本区 | 能请回（true） | 能请回（true） | 能请回（true） |
| **s1c** **IM 自隐**（`SetVisible false`，焦点不变）后 tap | **能请回（true）** | 能请回（true） | 能请回（true） |
| **s1d** **IM 自隐**后拖 3 段 | **保持隐藏** / 0 | **弹回** / 12 | **保持隐藏** / 0 |

- **s1d 是「无混淆」版本**：收起动作不碰焦点（直接调 OSK 自己的 `SetVisible(false)`，与 phosh `osk-manager.c:105`
  锁屏/主页键盘按钮用的是同一个调用），所以 s1d 的 false 不可能来自「客户端 text-input 被 disable」这种假阴性。
- **窄缺口结论**：s1c 三面都 `true` ⇒ “面板被 IM 收起后，点同一输入框能请回来”。**窄 issue 不立项**。
  剩余不确定性：我们只测了 `gnome-text-editor`（GTK4）一个客户端；**能请回的机制未定因**（可能是点击时客户端重发
  `show_input_panel`，也可能是 phoc 在焦点回到 text-input 面时重发 `enable`）——这一点尚未取证，不在任何对外稿里写成结论。
- 三面共用 `phosh 0.59.0-1+b1`（`8f6dc44b…`）、`phosh-common 0.59.0-1`、`phosh-osk-stevia 0.59.0-1`（`733828df…`），
  `dpkg -V` 四包空；每面 `env.txt` 头一行就是当时的 `/usr/bin/phoc` sha（运行时二次核对过）。
- **正向对照（tap 文本区 ⇒ OSK 必须弹起）在每个场景开头都跑**；不过就判 SKIP，不作阴性引用。


## §1 场景与判据

1. **s1 主场景**：tap 编辑器文本区（正向对照，OSK 必须弹起）→ 收起 → 3 段触摸拖拽（每段 40 步 / 14 ms）
   → 拖拽期设备侧 0.15 s 稠密采样 `Visible` → drag-end 读数。
   判红 = drag-end `Visible=true` 或稠密采样出现 true。
2. **s1b 阴性缺口（旧版收起路径）**：Super→overview→Escape 收起后再 tap 同一文本区，OSK 是否回来（判 SKIP 而非 PASS）。
3. **s1c 窄缺口（干净版）**：`busctl --user call sm.puri.OSK0 … SetVisible b false`（= phosh 自己用来隐藏面板的调用，
   `phosh-t120-r73/src/src/osk-manager.c:105`），焦点/客户端 enabled 状态不变 → tap 同一文本区 → 看面板是否回来。
4. **s1d 无混淆主场景**：同 3 的收起方式，然后拖 3 段 → 判红同 s1。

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

| 面 | 换件 | 会话/SHA 生效 | 读数窗口（一次 `--scenario all`） | 结果 |
|---|---|---|---|---|
| A | `345d1e64` → `0f2b6bd8` + 停 user session → `restart greetd` | ~19:11:45（按键过 greeter） | 19:12:29–19:13:10 | s1 false/0、s1b true、s1c true、s1d false/0 |
| B | `0f2b6bd8` → `82c0c595` + 同上 | ~19:13:15 | 19:13:41–19:14:22 | s1 **true/10**、s1b true、s1c true、s1d **true/12** |
| C | `82c0c595` → `345d1e64` + 同上 | ~19:14:35 | 19:15:15–19:15:57 | s1 false/0、s1b true、s1c true、s1d false/0 |

- 每面一个文件：`out/osk-r73-manual/<face>/readings.tsv`（行格式 = 时刻/面/场景/阶段/Visible/截图 sha8），
  文件头 `# run … phoc=<sha8> scenario=…` 标明本次跑的件；`env.txt` 头行 = 当时的 `/usr/bin/phoc` sha（二次核对）。
- 截图取自 `out/osk-r73-manual/<face>/shots/`（`grim`，先 `rm` 再写）。B 面 `s1d-drag-end.png` 目视可见面板已展开。
- 复判：`scripts/osk-face-run.sh --check out/osk-r73-manual/<face>/readings.tsv`（只针对 s1 行；s1c/s1d 看 tsv 直接读）。
- 早期（18:08–18:13）有过一轮同样的三面 s1/s1b，结论一致；那批 tsv 被当时脚本的 `: >` 清掉了（已修成追加），
  本表用的是 19:12–19:15 重跑的完整一轮。

## §4 对 issue #436 的处置建议（待用户放行，未发）

1. **#436 不能留成现状**：它的 5 句事实陈述已被我们自己证伪（`reports/osk-code-logic-r73-20261210.md`），
   现在又有 A 面实测（发行版原件不复现）。**建议由我们主动改写为「已撤回」并关闭**，或按维护者意愿由他关；
   回复稿 = `out/gitlab-r73-phoc/reply-guidog-draft-v3.md`（已填 A/B/C 读数与四场景结论）。
2. **窄 issue 不立项**（已查清、不再挂账）：s1c/s1d 两场景× 三面读数见 §0：
   - 收起后 **tap** 同一输入框：三面均能请回（s1c），与是发行版还是我们的补丁无关；
   - 收起后 **拖拽**：只有 T98 弹回（s1d），发行版/T114 不弹。
   ⇒ 原设想的那条缺口（“面板被 IM 收起后客户端无法再要回来”）在发行版原件上**观察不到**；
   `out/gitlab-r73-phoc/narrow-issue-draft.md` 已顶部标作废、不投。
3. **MR !830 已被维护者关闭**，不重开。

## §5 与前半段 lane 报告的差异（避免两份说法）

- lane 报告（`reports/osk-repro-stock-r73-20261210-lane.md`）结论是「面 A SKIP，未完成」——**那是 17:41 的状态**；
  本报告是 19:12–19:15 的接管实测（早于它的 18:08 轮已在 §3 末说明），**以本报告为准**（lane 报告仍有效的是 §1.2 发行版件双源 sha 链与 §2 的坑清单）。
- lane 未解决的四件事在本轮解决：① 收起不用 Escape（改 Super+Escape；Escape 不隐藏 OSK 有源码依据 `keyboard.c:191`）；
  ② 正向对照做成硬闸；③ 换件后客户端要重拉、greeter 锁屏要用按键过闸（`PITFALLS #894`）；
  ④ `restart greetd` 前先停 user session target（`PITFALLS #889`）。

