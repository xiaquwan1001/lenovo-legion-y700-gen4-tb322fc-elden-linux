# U6 — phoc `#385` / `#376`：单手可达性下拉 与 禁用边缘平铺（T29 U6）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §4.3（#385/#376 行）、§5（P2）、§6（U6，标注「**部分**（需人目视确认诉求真实性）」）。
> **状态**：**BLOCKED** —— 两件的「诉求真实性」都要用户/人手裁决，本 lane 不给结论、不推荐现在投。
> **形态**：`World/Phosh/phoc` **issue 评论**（各一条，不合并；两个 issue 的关注者不同）。

## 1. 问题陈述（两件，分开说）

### U6a —— phoc `#385` `Bottom bar gesture to bring the whole screen down (one hand use)`

- **状态（2026-11-29 本 lane API 现查）**：opened，created **2024-12-17**，**1 note**。
- 上游诉求 = 底缘下拉整屏（reachability / 单手可达）。本轮**无 MR**。
- 我们的相关事实（**代码级，已核**）：phosh 的 overview 拖拽**只能从 home bar 起手**——
  `src/home.c:725,729` 设 `exclusive-zone`/`exclusive` = `PHOSH_HOME_BAR_HEIGHT`，`src/home.h:16` `= 15`（px）；
  ⇒ 屏幕底部**任意位置**起划**不会**拉出 overview（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §2.1 末尾「必读的使用面事实」）。
  这与 #385 的「底缘整条可起手」正好是同一片地皮。

### U6b —— phoc `#376` `Allow to disable edge-tiling`

- **状态（2026-11-29 现查）**：opened，created **2024-07-05**，**0 notes**。
- 上游诉求 = 关掉边缘平铺。**与本机关系：未立论** —— 我们**没有任何**证据说明本机（平板形态、`auto-maximize=false`）
  会被边缘平铺干扰。本 lane 不去编这条理由。

## 2. 现状证据（本仓已有 / 尚缺）

| 项 | 现状 |
|---|---|
| home bar 可拖区 = 15 px | **有（代码级）**：`home.c:725,729` + `home.h:16`（本 lane 逐行核对 0.46.0） |
| 底部任意位置起划不生效 | **有（推论 + 用户实测语境）**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §2.1；用户 2026-11-28 真机裁决「底部 home-bar 手势**保持 phosh 默认即可，是正常的**」（同报告 §9） |
| 单手够不到顶部 / 需要 reachability | **无**：没有任何人（用户/我方）说过「够不到」。这条是**上游 issue 的诉求**，不是我们的 |
| 边缘平铺干扰 | **无**：本机 `sm.puri.phoc auto-maximize=false`、`scale-to-fit=false`，**未观察过**平铺行为 |
| 结论 | ⇒ #385 我们只能提供「phosh 侧可拖区只有 15 px」这条**代码事实**（对上游有用，但那属 **phosh**，不是 phoc）；#376 我们**无话可说** |

## 3. 拟改文件与函数

**本项不改任何代码**（评论件）。若上游日后在 phoc 内建「底缘下拉」：
- 识别点会在 `src/cursor.c` 触摸路径（与 `!829` 同族）；
- 但**真正的动作**（把当前视图整体下移）在 phoc 里没有现成通路：`view->box` 只有 int 坐标 + 立即 damage
  （`src/view.h:60-70`、`view_update_position()`），无补间（`archive/20261219-reports-old/gesture-animation-feasibility-20261128.md` Finding 4，已复核）；
- ⇒ 若上游要做，成本 = 手势 + 一个新的「整体位移」通路，**不是**一个键的事。

## 4. 风险与兼容性

- 纯评论，无代码风险。**主要风险 = 提了一个我们不真的需要的诉求**（尤其 #376，会显成 drive-by comment）。
- #385 的评论若只给「phosh 的 15 px」这条，等于把 phosh 的设计当成 phoc 的输入 —— 有帮助但要看怎么措辞，
  否则会被回「that's phosh's decision, ask there」。

## 5. 验收判据（可复核命令）

```sh
# 代码事实（我们唯一有把握的部分）
grep -n "PHOSH_HOME_BAR_HEIGHT" /tmp/ph046/phosh-0.46.0/src/home.c /tmp/ph046/phosh-0.46.0/src/home.h
# 设备现态（只读）
ssh elden 'gsettings get sm.puri.phoc auto-maximize; gsettings get sm.puri.phoc scale-to-fit'
# 主观判据（未做）：单手竖持时，拇指能否在不移动握持的前提下碰到屏幕顶部 15 px 区域
#   ⇒ 需用户一次目视（T36 同窗），结果只有「够不到 / 够得到」两值；「够得到」⇒ #385 对本机不成立，本件作废
```

**发评论的门**：`主观判据 = 够不到` 才发 U6a；U6b **需要先有「本机被边缘平铺干扰」的实证**，否则不发。

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**不重复（两件都还是 issue，无 MR）**：
- #385（2024-12-17，1 note）—— phoc opened MR 里**无** reachability 件（本 lane 2026-11-29 现查前 5 条：`!829`/`!828`/`!819`/`!805`/`!788`）；
- #376（2024-07-05，0 notes）—— 同样无 MR。
- 相邻件：`#374`（= `!828` 的 issue 侧）属拖拽接受偏移，与这两件无关。

### Q2 — 是否上游已在做（in-flight）

**都没在做**（#385 自 2024-12 起 1 note；#376 自 2024-07 起 0 note）。
但「没在做」≠「值得推动」——两件的诉求都是**上游自己提的**，不是我们的痛点。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**两件都属 phoc，但都要先说清边界**：
- #385：**手势识别与「谁来动整屏」在 phoc**；「底缘多少 px 可起手」在 **phosh**（`PHOSH_HOME_BAR_HEIGHT`）。
  ⇒ 我们若要发声，价值最高的一句是「phosh 侧目前只有 15 px 可拖区，phoc 侧若做整屏下移，
  两个手势会抢同一片底缘，建议先约定谁先吃」（跨仓协调信息，不是 feature request）。
- #376：**phoc**（平铺逻辑在 `toggle-tiled-*` 键绑定/`view` 层，`src/keybindings.c` 注册表见
  `archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §1.3-D）；**与 wlroots 无关**（wlroots 无平铺概念）；**协议无关**。
- 两件都**不该**在 phosh 解决（shell 拿不到别人的 toplevel 几何）。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**都不投（现阶段）**：
1. **U6a（#385）**：用户 2026-11-28 已裁决「底部 home-bar 手势保持默认即可，是正常的」⇒ 本机**没有** reachability 诉求；
   唯一潜在的增量是**跨仓协调信息**（15 px 可拖区 vs 整屏下移抢底缘），价值中等，
   但**只有当上游真的开始做 #385 时**才有用 ⇒ **等它动，我们再贴一句**。
2. **U6b（#376）**：**无本机证据，不投**。写进去只会变成 drive-by。
3. 顺序（若将来要投）：U6a 先（有代码事实可引），U6b 只在真踩到平铺问题后。

## 7. 残留 / 未证实

| # | 项 | 状态 | 需要什么 |
|---|---|---|---|
| R1 | 单手竖持能否碰到屏幕顶部 | **BLOCKED** | 用户一次目视（T36 同窗） |
| R2 | 底缘整条可起手是否真的更好用 | **未证实** | 同上（属手感，本轮一律不判优劣） |
| R3 | 本机是否会被边缘平铺影响 | **未观察** | 需要一次「把窗口拖到屏幕边缘」的实测（未做） |
| R4 | `#385` 的 1 条 note 内容 | **未读**（notes 端点需登录，401） | 有账号后读；或直接读网页 |
