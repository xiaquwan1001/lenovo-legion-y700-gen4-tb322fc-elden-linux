# REVIEW-CHECKLIST — `wp_navigation_intent_v1` 投前逐条自查（8 项）

> 对象 = `xdg-nav-v2.xml`（内容名 `navigation_intent_v1`，文件原名 xdg-nav 沿用本仓历史）。
> 判据来源 = 上游 `wayland-protocols` main 快照的 `README.md` / `GOVERNANCE.md`（本机 `/tmp/wpsrc`，2026-12-08 取）
> + 本仓 `archive/20261219-reports-old/gesture-protocol-references-20261201.md`、`archive/20261219-reports-old/wayland-nav-protocol-draft-20261203.md`。
> 每条 = 判据 / 本稿实况 / 结论。**未通过的条目不粉饰**。

---

## 1. 查重立场（硬门：既有件里没有同题，且同层不等于同轴）

- **判据**：README「Protocol development procedure」= 新协议走 MR；先查 issue/MR 全量（不限时间、`state=all`、同义词 ≥3 组）。
- **实况**：`staging/` 目录现取 31 项，无 navigation/back/intent 类（`api/v4/.../repository/tree?path=staging` 直读）。#343 是本仓自开、`state=opened`、`user_notes_count=15`、`updated_at=2026-12-04T09:11:15Z`（issue 元数据 API 200 实测）。同层候选已逐件定性：`!229`（wm-gestures，同层不同轴）、`!526`/`!216`（action↔trigger，无锚定无状态）、`wp_pointer_gesture_*`（touchpad 原始手势）、`xdg-shell#148`（旋转能力声明，另一条轴）。
- **本稿**：email-draft 明写「与 !526/!229 差在哪里，若其长出锚定+状态则并入」。
- **结论**：✅ 通过（查重依据为 2026-12-03/12-08 两次现查；#343 notes 正文匿名 401 读不到，见 §8 限制）。

## 2. 命名（命名空间 / 接口名 / 文件名 / 版本后缀）

- **判据**：GOVERNANCE §2.1.3 = `xdg_` 给「让客户端把 surface 当窗口配置、影响其管理」；§2.1.4 = `wp_` 给 plumbing；README「Interface naming convention」= 接口同词干 + `_v1`；文件名 = 目录/短名 + `-vN`，不带前缀（`archive/20261219-reports-old/wayland-nav-protocol-draft-20261203.md` §6 对 1.49 快照实测 `find -name 'wp-*.xml'` = 0 例）。
- **实况**：v1 用 `xdg_nav_v1` + `xdg_navigation_v1`（词干不一致、`xdg_` 与我们「不绑 xdg-shell」的结论冲突）。v2 = `wp_navigation_intent_manager_v1` + `wp_navigation_intent_v1`，同词干 + `_manager`；提交路径改为 `staging/navigation-intent/navigation-intent-v1.xml`（+ `README` 带 Maintainers，`meson.build` 一行 `'navigation-intent': {'v1': []}`）。本机文件名 `xdg-nav-v2.xml` 是仓内历史名，**投 MR 时改**。
- **存疑（不掩饰）**：`wp_` vs `xdg_` 是对 GOVERNANCE §2.1.3/2.1.4 的判断题；若维护者认为「可用性上报 = 影响窗口管理」则应改 `xdg_`，改动 = 前缀 + 依赖行，形状不变。
- **结论**：✅ 通过（命名空间归属列为待裁决，非阻塞）。

## 3. 兼容（`version` / `since` / 扩展方式）

- **判据**：README「Backward compatible protocol changes」= 向后兼容加东西靠接口版本 + `since`；`since` 只在 v2+ 新增消息上出现（`staging/color-management-v1.xml` 是范例，v1 消息无 `since`）。
- **实况**：两接口 `version="1"`，全部 request/event/entry 无 `since`（= 1）。未来加方向（例如 `direction.reload`）就是 `since="2"` 的 entry，不动既有值。
- **结论**：✅ 通过。

## 4. 与 `xdg_toplevel.configure` 的关系

- **判据**：不得读/依赖 shell 状态（本稿不建 xdg-shell 依赖，`meson.build` deps 为空）。
- **实况**：XML 里 0 处 `xdg_` 依赖；toplevel 最大化/平铺/尺寸/装饰变化不改变 `back` 语义（description 只谈「视图自己的历史」）。`intent` 是独立事件，**不**与 `configure` 序列混排，也**不**参与 configure 的 ack 语义（无需 ack，无状态机）。
- **结论**：✅ 通过。

## 5. 无破坏性（对既有协议/实现）

- **判据**：新 global 可选；不 bind = 不参与；不改任何既有协议的接口版本。
- **实况**：不改 `xdg-shell`、不改 `wp_pointer_gesture_*`、不改核心；合成器不提供 global 合法、客户端不 bind 合法；未上报前默认 `unavailable`，所以合成器行为与「没有本协议」时一致（关窗 fallback 仍可用）。协议不主张抢输入：`intent` 只描述一次已发生的决定。
- **结论**：✅ 通过。

## 6. 可移除（对象生命周期与降级）

- **判据**：per-surface 附加对象必须可单独销毁、surface 销毁即 inert（先例 `wp_tearing_control_v1` / `wp_content_type_v1`）。
- **实况**：`wp_navigation_intent_v1.destroy` 明写「此后不再发 intent，合成器必须不再依赖已上报的可用性；不影响其它对象，不占/不释放任何输入」；manager `destroy` 明写「已创建对象继续有效」；surface 销毁 ⇒ 对象 inert 且应销毁；错误 `navigation_intent_exists` 抛在 manager 上（先例 `wp_content_type_v1.error.already_constructed`、`wp_tearing_control_v1.error.tearing_control_exists`）。
- **结论**：✅ 通过。

## 7. 实现者视角（合成器 & 客户端各要做什么，能落到代码）

- **合成器**：`wl_global_create` + 两对象；`get_navigation_intent` 查 wl_surface 上是否已有对象；手势/按键识别后找到「输入落到的 surface」的对象发 `intent`；按需读 `set_availability` 决定本次输入归谁。无几何、无状态机、无 ack。参考实现 = 本仓 phoc 原型 patch（`0001-phoc-xdg-nav-v1-server-prototype.patch`，按 v2 改：`xdg_surface`→`wl_surface`、删 phase）。
- **客户端**：bind + 每 surface 建对象 + 建后对两方向各发一次 `set_availability` + 历史变化时更新 + 收到 `intent` 同帧内执行导航（不得等后续事件）。工具包接入面 = 一个事件类型 + 一个状态 setter，无需告别本地手势竞技场（本地竞技场让路属工具包实现细节，不进协议）。
- **结论**：✅ 通过（代价已写进 XML：跨多 surface 的视图要重复报同一份状态）。

## 8. 测试者视角（怎么判定实现正确）

- 可观察断言 5 条：① 重复 `get_navigation_intent` 同一 surface ⇒ 收到 `navigation_intent_exists` 错误；② 建对象后不报状态，合成器按 `unavailable` 处理（不许把该 surface 当成可返回）；③ 报 `available` 后合成器发 `intent(back)`，客户端同帧更新栈；④ 报 `unavailable` 后合成器**仍可**发 `intent`，客户端必须忽略且不崩（不得把它当协议错误）；⑤ 销毁对象或 surface 后，合成器不再发 `intent`、也不再依据旧可用性。
- 机器门（已跑，见报告 §2）：`wayland-scanner --strict` 五模式 rc=0、DTD 校验 True、生成代码 `gcc -Werror` 编译通过。
- **限制（不掩饰）**：上游完整测试门（`meson -Dtests=true`）本机跑不了 —— `wayland-scanner 1.24.0` < `1.49` 的 meson 要求的 1.25.0；`#343` notes 正文匿名不可读，故「测试者视角」的上游反馈面仍是空。
- **结论**：✅ 通过（上游 CI 门列为投递前待办）。

---

## 汇总

8/8 通过，其中 **2 条带未决项**：§2 命名空间归属（`wp_` vs `xdg_`，待维护者表态）、§8 上游完整测试门与 #343 最新 notes（本机取不到）。
