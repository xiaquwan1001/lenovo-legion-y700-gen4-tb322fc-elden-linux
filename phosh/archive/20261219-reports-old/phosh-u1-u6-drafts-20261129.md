# U1–U6 上游件草案包（T29 上游化六件） — 2026-11-29

> **lane 类型**：有界写作。**只写文本**：未编译、未碰设备、未 clone/推上游、未发信、未改
> `TASKS/`、`INDEX.md`、`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md`。
> **写入面** = `patches/upstream/phosh-u{1..6}-*-20261129/`（14 个新文件）+ 本文件。
> **输入材料**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md`（U1–U6 清单）、
> `archive/20261219-reports-old/phosh-ime-popup-research-20261128.md`、`archive/20261219-reports-old/gesture-animation-feasibility-20261128.md`、
> `archive/20261219-reports-old/gmobile-panel-entry-prep-20261128.md`、`archive/20261219-reports-old/d13-gesture-leniency-20261128.md`、
> `archive/20261219-reports-old/phosh-replies-20261128.md`、`patches/phoc-edge-swipe-20261128/`（!829 真编过的草稿）。
> **上游现态复核**：本轮用 GitLab **列表端点**现查（2026-11-29；单件端点 `406`，`notes` 端点 `401`）——
> 逐件的 state/更新日/note 数见各 README；**凡未查到的一律标「未核实」，不猜**。

---

## 0. 逐件状态表

| U# | 目录 | 形态 | 草案齐？ | 状态 | 缺什么 / 为什么不能投 |
|---|---|---|---|---|---|
| **U1** | `phosh-u1-gmobile-elden-panel-20261129` | gmobile 数据件 | ✅ README + mr-draft + proposed-change.diff | **已提交（留档）** | 无缺件。上游 **!131**（opened, sha `4865aa8`, 2 notes）。残余 = review 跟进 + **MR 标题仍 `display-panels:` 而 commit 已 `data:`**（改标题属外发，待放行） |
| **U2** | `phosh-u2-shell-gesture-animation-keys-20261129` | phosh issue（特性请求） | ✅ 三件齐 | **READY 但动机被否 ⇒ 置底** | 用户 2026-11-28 裁决「底部 home-bar 手势保持默认即可」「400/200 ms 暂不评价」⇒ 本机诉求已关闭；技术门是通的（无重复 issue、无 in-flight 冲突），只剩「泛化可配性」这条弱理由 |
| **U3** | `phosh-u3-phoc-828-drag-jump-repro-20261129` | phoc !828 评论 | ✅ 文案齐（硬占位符） | **BLOCKED** | 缺 **`jump_px` 实测**（需设备窗：B1 `WAYLAND_DEBUG` 或 B2 自建 `zphoc_draggable_layer_surface_v1` 客户端 + `tools/uinput-touch.c hold-swipe`）+ 一句人目视。且同题已有人在做（!828, milestone 0.60.0）⇒ 只能补数据、不能提 MR |
| **U4** | `phosh-u4-phoc-293-scale-stepping-repro-20261129` | phoc #293 评论 | ✅ 文案齐（硬占位符） | **BLOCKED** | 缺 **`step_px` 与真实 scale**（`scaling-factor=0` 只说「自动」）；且 `#293` 2.5 年无动作、可能被判 by design ⇒ 优先级最低 |
| **U5** | `phosh-u5-phoc-125-workaround-evidence-20261129` | phoc #125 评论 | ✅ 文案齐 | **HOLD（不建议现在发）** | 我们 **2026-11-28 已发过** note `2949030`，维护者把讨论推给协议层 ⇒ 再发 = 重复表态。增量内容（uinput 只广告 `KEY_BACK` 的实现陷阱，判据 `src/input-device.c:304-341`）改挂到「协议有结论后 / !829 un-draft 时」 |
| **U6** | `phosh-u6-phoc-385-376-reachability-20261129` | phoc #385 / #376 评论 | ✅ 两段分开写 | **BLOCKED（U6a）／不发（U6b）** | U6a 缺用户目视「单手够不到屏幕顶部」（用户已裁「手势正常」）；U6b **无任何本机证据**，明文写 `DO NOT SEND` |

**一句话**：六件里只有 **1 件真的在飞（U1，已提交）**；**1 件可发但动机没了（U2）**；**3 件卡在一次设备窗的量化（U3/U4/U6a）**；
**1 件我们已表过态（U5）**。⇒ 这个方向**本轮没有可投递项**。

## 1. 建议的提交顺序（若日后逐个解冻）

1. **U1** —— 只有 review 跟进（不改代码）；标题一致性那一条要用户/父代理拍（外发动作）。
2. **U5** —— **等**协议层结论（wayland-devel / wayland-protocols）后随 `!829` 一起回；内容已备好，**不是待办是等待**。
3. **U2** —— 若要投，先投 `animation-speed`（有 `#1198` 可引、痛点更普适），`home-drag-threshold` 后置；**优先级低于 1/2**。
4. **U3** —— 一次设备窗（B2 路径最干净：不依赖 phosh 私有协议）取数后可以发；**若 !828 先合入，则改判为「升级后复测」，可能整件作废**。
5. **U6a** —— 只在用户目视「够不到」或上游把 #385 拾起来时发一句协调信息。
6. **U4** —— 顺手有窗再取数；**U6b 永不发**（无证据）。

## 2. 验收（本文件即判据）

```bash
cd /home/xuqianhui/y700-elden
find patches/upstream/phosh-u*-20261129 -type f | wc -l          # → 14
for d in patches/upstream/phosh-u*-20261129; do \
  echo -n "$d 三问门小节="; grep -cE '^### (Q1 |Q2 |Q3 |门结论)' $d/README.md; done   # → 六份各 4
for d in patches/upstream/phosh-u*-20261129; do \
  echo -n "$d Assisted-by="; grep -c 'Assisted-by' $d/mr-draft.md; done               # → 六份各 ≥1
```

实测输出（2026-11-29 本 lane 跑过）：

| 判据 | 期望 | 实测 |
|---|---|---|
| 文件件数 | 14（U1/U2 各 3，U3–U6 各 2） | **14** ✅ |
| 每份 README 的「三问门」小节标题 | 4 个（`### Q1 —` / `### Q2 —` / `### Q3 —` / `### 门结论`） | **6/6 份 = 4** ✅ |
| 每份 mr-draft 的 `Assisted-by` 行 | ≥1 | **4/1/1/1/1/2**（U1–U6）✅ |

**「三问门」四小节 =** ①`Q1 — 是否重复（同一件事已有 issue/MR？）` ②`Q2 — 是否上游已在做（in-flight）`
③`Q3 — 归属层（phosh / phoc / wlroots / 协议）` ④`门结论（三问合成 ⇒ 该不该投、按什么顺序）`。

## 3. 本轮顺带核到/推翻/新增的事实（供父代理判是否入 PITFALLS 或改报告）

> 全部只读可得，**未改**上游报告；下面每条都给了复核命令。

1. **上游现态（2026-11-29，列表端点现查）**：phoc `#77` opened / created **2019-09-20** / updated **2019-09-20** / **0 notes**（= 7 年零更新，与 `phosh-ime-popup-research-20261128.md` 一致）；
   `#125` opened / **13 notes** / updated 2026-11-28；`#293` opened / 2 notes / 2023-12-11；`#302` opened / 0 notes；
   `#374` opened / **0 notes**；`#376` opened / 0 notes；`#385` opened / **1 note**；
   `!828` opened / 2 notes / milestone **Phosh 0.60.0** / sha `3e432b38`；`!829`（我们的）**Draft** / 2 notes / sha `c2d2bf38`；
   gmobile `!131` opened / draft=false / 2 notes / sha `4865aa8d`，`!129` merged。
   ```sh
   curl -sS --noproxy '*' "https://gitlab.gnome.org/api/v4/projects/16763/issues?state=all&per_page=100&page=5&order_by=updated_at" | grep -o '"iid":77,' 
   ```
2. **GitLab 匿名 API 的两个门（补 `phosh-gestures-assessment-20261128.md` §7 的工具事实）**：
   **单件端点仍 406**（`/merge_requests/828` → HTTP 406 size 0），**但列表端点可用**；
   **`/issues/<iid>/notes` 需登录（401）** ⇒ 读别人的 note 正文本轮做不到（U6 的 R4 因此未读）。
3. **phosh schema 迁移的真实时间线**：`!1927`「Move schema to mobi.phosh」**merged 2026-11-04**（本 lane 现查 MR 列表）。
   而 **0.46.0 tarball 里已经同时存在** `data/mobi.phosh.shell.gschema.xml`（含新子 schema）与 **legacy `sm.puri.phosh` 主 schema**（10 个键）。
   ⇒ 「0.46 用 sm.puri.phosh / main 用 mobi.phosh.shell」这个说法只有**主 schema id** 层面成立，`data/` 文件名 0.46 起就是 `mobi.phosh.shell.gschema.xml`。
4. **`phoc_input_device_get_is_keyboard()` 的判据已逐行核实**（`phoc-0.46.0/src/input-device.c:304-341`）：
   `KEY_A && KEY_ENTER && KEY_SPACE` 三者齐全 ⇒ 键盘（`:321-326`），或 udev `ID_INPUT_KEYBOARD`（`:328-331`）。
   这是我们 `uinput-back`「只广告 `KEY_BACK`」约束的**上游依据**（U5 正文引的就是这一行）。
5. **相邻 issue（U2 必须避让的重复风险）**：phosh **`#1198` open**（2025-03-28，3 notes）「Window switching fade does not obey
   `org/gnome/desktop/interface.enable-animations`」—— 与本提案「同一族但不同诉求」，已写进 U2 的 Q1。
6. **U2 的立项动机被用户裁决否掉**（见 §0 U2 行）——这条**父代理合并结论时必须带上**，否则 U2 会被当成「可投」误派。

## 4. T28（IME popup）剩余项 —— 本 lane 未产出，理由与现状

任务同时点名 **T28**。T28 的剩余项按 `TASKS/NEXT.md` 原文 = 「**决策「P2 popup MR 是否开写代码 + 加 test」**」，
**不是** U1–U6 之一，且**写集白名单不含**该件落点（`reports/artifacts/phosh-ime-20261128/` 与 phoc 代码树）。故本轮：

- **不动、不复制、不改**该草稿；现态 = 已备（`reports/artifacts/phosh-ime-20261128/mr-draft.md`，
  正文 + 复现 + AI 披露，见 `archive/20261219-reports-old/phosh-ime-popup-research-20261128.md` §4）。
- 该件的**门**（同一份报告 §4 的三条）与 U1–U6 的结论互不冲突：popup 的实现前置 = ① 代码 5 个动点
  ② `tests/test-input-method-relay.c` 扩一个用例 ③ 口径「协议完整性 + 与 sway/Hyprland 对齐」。
- **状态 = BLOCKED（等裁决，不是等证据）**：要用户/父代理决定「是否投工时写这 5 个动点 + 1 个 test」。
- 本轮唯一新增的相关上游事实：**phoc `#77` 仍 opened / 0 notes / updated 2019-09-20**（第 3 节第 1 条），
  ⇒ 「无人在做」这条依据**比 11-28 那次更硬**（不是「近 60 天无动作」，是「7 年零动作」）；`#302`（提层）仍 0 notes。

## 5. 纪律自检

- **改了什么**：`patches/upstream/phosh-u{1..6}-*-20261129/` 下 14 个新文件 + 本文件。**没改**任何既有文件。
- `git status --porcelain` 里另有 **别人（并行 lane）的改动**，**不是本 lane 动过**（本 lane 只 `write` 到上列 15 个路径，未跑任何编辑命令改既有文件）：
  `M TASKS/NEXT.md`（内容 = **T51** 行的 apk GUI/默认路由进展，mtime 06:46:11，与本 lane 无关）、
  `M scripts/deploy-desktop-shell.sh`（+47 行，§21 判据）、`?? packaging/.../apk-install-gui`、`?? packaging/.../apk-install.desktop`。
  取证：`git diff TASKS/NEXT.md | head -20` 只见 T51 一行改写；`git diff --stat scripts/deploy-desktop-shell.sh` = +47/−0。
  ⇒ **本 lane 的 `git status` 面 = 6 个新目录 + 本报告**；其余为并行作业在飞。
- 未编译、未 `git apply`、未 ssh/未碰设备、未发信、未 push、未改 `TASKS|INDEX|PITFALLS|DEVICE|RESOURCES|AGENTS`。
- 所有 diff 一律标注**「草案/伪 diff，不可 apply」**，并在文件头写明为什么（未 clone `main` 树）。
