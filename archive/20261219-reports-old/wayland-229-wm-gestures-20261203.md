# !229 `staging/wm-gestures` 关系判定（2026-12-03）

**结论一行**：**同层不同轴 ⇒ 互补不替代**；!229 未包含我方缺口（availability / 合成器在手势结束前仲裁归属），投放动作**不改道**，只在 related work 点名它 + 预备「为什么不继承 xdg_toplevel」的答复。**未做任何外写。**

> 本报告由父代理写：lane `7bf0415b`（researcher）在 19:26 后卡在一个无 `timeout` 的 proxy/`--noproxy` 对照 curl 循环里（被停），产物只剩 `out/wayland-229-20261203/` 的原始数据；判定与述评由父代理据公开 API 原始数据独立完成，逐条可复查。

## 1. 事实（现查，非转述）

| 项 | 读数 | 来源 |
|---|---|---|
| MR | `!229 staging/wm-gestures: Add WM "gestures" protocol`，作者 carlosg | GraphQL `mergeRequest(iid:"229")` |
| 状态 | `opened`、`mergedAt=null`、非 draft | 同上 |
| 创建 / 最后活动 | 2023-07-05 / **2025-07-06**（≈5 个月无动静） | 同上 + notes |
| 合并条件 | Review ☐ / Implementations ☑（mutter !3558、gtk !8745、kwin !4234）/ ACKs ☐ | MR 描述 |
| headSha | `50261e394…`（v3，2025-07-02 jadahl 重构为 manager + toplevel decorator） | GraphQL diffRefs |
| 最新评审信号 | swick 2025-07-03「Rest LGTM」+ 2 条小意见（toplevel 销毁后 inert、越界报 `invalid_input`）；bugaevc 2025-07-06 追加按钮种类 | `mr229-notes-human.txt`（42 条） |
| 协议原文 | `out/wayland-229-20261203/xdg-wm-gestures-v1.xml`（140 行，取自 `refs/merge-requests/229/head`） | fdo files API |

## 2. !229 实际是什么（读原文，不是读标题）

```xml
xdg_wm_gestures_manager_v1.get_wm_gestures(xdg_toplevel) -> xdg_wm_gestures_v1
xdg_wm_gestures_v1.action(serial, seat,
                          action{left_click,double_click,right_click,middle_click},
                          location{titlebar,maximize_button,minimize_button,close_button})
```

- **单方向 C→S**：客户端通知「这次点在装饰区，按你的 WM 策略处理」。
- **无 S→C、无反馈通道、无仲裁**：合成器不回答，也无从问「客户端自己会不会吃掉这个输入」。
- **无导航语义**：没有 back/forward、没有历史/方向。
- 作用域 = `xdg_toplevel` + 装饰位置枚举；原文口径 "kept open and high-level on purpose"。
- 历史争议：emersion 指出 enum 路线不灵活（touch/tablet/pointer-gestures 覆盖不到），jadahl 否掉 region 方案；swick 质疑「为什么不继承 xdg_toplevel」。

## 3. 逐元素对照（我方 `wp-navigation-intent-v1.xml`）

| 轴 | !229 `xdg_wm_gestures` | 我方 `wp_navigation_intent` | 同轴? |
|---|---|---|---|
| 决策方向 | C→S 通知（客户端已判完） | S→C `intent` + C→S `set_availability`（合成器决策 + 客户端预置状态） | ✗ 相反 |
| 时序 | 输入事件**结束后**（带 serial） | 手势**结束前**必须仲裁归属（无 serial/phase/progress） | ✗ |
| 语义 | 任意 WM 动作 | 只有 back/forward 导航方向 | ✗ |
| 作用域 | `xdg_toplevel` + 装饰枚举 | 任意 `wl_surface`（含 popup/输入法面），不依赖 shell | ✗ |
| 触发器 | 鼠标键 | 任意（边缘滑/硬件键/鼠标侧键/无障碍），协议刻意不写触发器 | ✗ |
| 反馈通道 | 无 | `availability` = 本协议存在理由 | ✗ 我方独有 |

**判定：三选一中的「同层不同轴」。** 唯一交叠是母题「客户端表面上的输入要不要交回 WM」，但 !229 只覆盖「客户端先认出来再说」；边缘滑这种「合成器必须在手势结束前猜归属」的场景它无解 —— 那正是 availability 要解决的。

## 4. ≤120 词英文评论草稿（**待用户批准，未发**）

拟发在 **!229 线程**（问而不抢，不出现 NACK/替代品字样，§3.2 硬线）：

> Thanks, this is clear about scope. To make sure I understand: this covers the case where the client has already decided an input belongs to WM policy, so it can name the action and the location.
> I'm wondering about the opposite direction, where the compositor decides before the client is asked — e.g. an edge swipe that is either a back navigation or a WM gesture. Only the client knows whether it has history to go back to, and at that point there is no serial yet, so `action()` cannot express it.
> Is that deliberately out of scope here? If so I'll raise it separately rather than ask you to extend this MR.

词数 ≈ 118（含标点词界）；不含产品名、不含 AI 腔套话。

## 5. 修订后的投放动作

1. **不改投 !229、不往 !229 塞我方设计**。
2. #343 / MR 正文 **related work** 加一行点名 !229：父题同为「输入交回 WM」，!229 是 client-detected 装饰点击，我方是 compositor-decided 导航意图 + availability；不引用其 XML 结构。
3. 可选（用户点头才做）：在 !229 发上面那条 gap note。
4. **预备答复**：`wl_surface` vs `xdg_toplevel` —— 理由 = popup/输入法面也要收 intent、协议不依赖 shell、同一 availability 需按面报；这正好是 swick/jadahl 在 !229 里问过的问题，必须主动写在 MR 正文里。
5. 「有实现」不是我们的加分项（!229 已有 mutter/gtk/kwin 三件套）；卖点只有 availability。

## 6. ★顺带查出的投放硬约束偏差（读 GOVERNANCE.md / README.md 现文）

交接 brief §4.4 的投放写法**有三处要改**（`wayland-nav-protocol-draft-20261203.md` §6 已预判 `xx_` 前缀与声明段，但 XML 本体与路径/评审期口径仍未落地），不改会被直接打回：

| 项 | 现计划写法 | 上游规定（现查） |
|---|---|---|
| 命名空间 | `wp_navigation_intent_*` | **§2.1.1.1：experimental 协议一律 `xx` 前缀**，且不得涉及 wp/xdg/ext ⇒ 应改为 `xx_navigation_intent_manager_v1` / `xx_navigation_intent_v1` |
| 路径 | `experimental/navigation-intent/…` | 目录同样按 xx 例：`experimental/xx-navigation-intent/xx-navigation-intent-v1.xml` + 同目录 `README`（首行标题、`Maintainers:` 行，范例 `experimental/xx-zones/README`） |
| 文件内 warning 段 | 现草案写「staging phase … new major version of the protocol」 | experimental 惯例 = 「**testing** phase … new major version of the **extension**」（范例 `xx-zones-v1.xml` L42–45） |
| 讨论期 | 讨论计划 R8 按下 30 天月级预算 | **§2.3.1.1：experimental = 两周评审**，作者请求即可合，除非有 NACK 或 WAIT；30 天只对 wp/xdg/ext 与升 staging 用 |
| sponsor | 不需要（正确） | §2.5.2 只对 staging/stable ⇒ 维持 |
| 额外义务 | — | §2.3.2：作者 **3 个月不与 MR/邮件互动即被移除**，需持续跟进 |

副作用：`archive/20261219-reports-old/wayland-nav-protocol-draft-20261203.md`、`archive/20261219-reports-old/wayland-343-redescription-20261203.md` 里的接口名与 178 词描述若含 `wp_` 前缀，投放前需同步改名（改名前不动别的）。

## 7. 复查入口

```bash
# MR 元数据（匿名 GraphQL 即可，本机 GITLAB_TOKEN 只有效于 gitlab.gnome.org）
curl -sS https://gitlab.freedesktop.org/api/graphql -H 'Content-Type: application/json' \
  -d '{"query":"{project(fullPath:\"wayland/wayland-protocols\"){mergeRequest(iid:\"229\"){state mergedAt updatedAt headDiffRefs{headSha}}}}"}'
# 协议原文
curl -sS 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/repository/files/staging%2Fxdg-wm-gestures%2Fxdg-wm-gestures-v1.xml/raw?ref=refs%2Fmerge-requests%2F229%2Fhead'
# 规则
curl -sS 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/repository/files/GOVERNANCE.md/raw?ref=main'
```
