# 决策：phosh 系组件包要不要全部更新到最新（2026-11-29，父代理综合 K/L/M/N 四条 lane）

> 问题（用户）：「落后 19.5 个月会阻碍上游化吗？可以考虑对齐吗？」
> 输入：`archive/20261219-reports-old/upstream-sync-phosh-20261129.md`（H 盘点）、`archive/20261219-reports-old/phosh-059-alignment-feasibility-20261129.md`（K 交叉编）、
> `archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md`（L 补丁矩阵）、`archive/20261219-reports-old/phosh059-podman-feasibility-20261129.md`（N podman 依赖真值）。

## 1. 结论（一句话）

**不需要把组件包全部更新到最新。** 推荐 = **phosh 留 0.46，按「收益/风险」分层选件**（先 gmobile 0.7.5，再 stevia 0.59，phoc 0.59 只作设备窗实验），
**上游化走「补丁改为对上游 main 提交」而不是「升版本」**（首件 = stevia keypad 字面量 bug，零版本依赖）。

## 2. 三条路线实测对照

| | A 全对齐 | B 分层对齐 | **C 不升版本、补丁投 main（推荐）** |
|---|---|---|---|
| 内容 | phosh+phoc+stevia+gmobile 全 0.59/0.7.5 | phoc 0.59 + stevia 0.59 + gmobile 0.7.5，phosh 留 0.46 | 版本不动，把 A 类补丁按上游 main 提交，本机 0.46 回移版继续跑 |
| 技术可行性 | **N 实测：被硬依赖链阻断** | **K 实测：三件全部编出**（GLIBC ≤2.38 / NEEDED 缺失 0） | L 实测：22 件 **A 12 / B 8 / C 2** |
| 关键数字 | trixie 增量 `apt-get install -s` = **exit 100 / 12 条 unmet+Breaks**（`Breaks: gsd<49` vs 48.1、`Breaks: phosh-osk-stub`）；aptitude 首解 = 3 升 / 35 新 / **66 删** | phoc 2,176,032 B（静态嵌 wlroots 0.20.2，无 libwlroots）；stevia 1,086,648 B；gmobile soversion **仍 0** | P2 成本 **0**（先 0001 后 0002 → 4/4 hunks）；**只有 stevia 9 件被版本卡**（~350–450 行，`rime/0003` 占 2/3） |
| glibc 门槛 | **不是门槛**：全链 max **2.39** < 设备 2.41 | 同左 | — |
| 风险 | 66 个包被删、gsd 换 51 连带库链；IME 单栈 C2/C3/C7/C8 全断 | stevia 改名（`phosh-osk-stub`→`phosh-osk-stevia`）会断 IME 单栈 C2/C3/C8；phoc 0.59 × phosh 0.46 **混搭未验** | 无设备风险；只是人工 rebase 工时 |
| 回滚 | 难（整链） | 中（divert/hold 单件回滚） | 无（不动设备） |

**口径更正（N 实测）**：`gnome-session-bin (>= 49)` / `gnome-settings-daemon (>= 49)` 在 Debian 元数据里是 **Recommends**，不是 Depends；
真正的硬约束是 `Breaks: gnome-settings-daemon (<< 49)` + `Breaks: phosh-osk-stub` + `Depends: phosh-common (>= 0.59)`。

## 3. 逐件决策

| 组件 | 决策 | 理由与判据 |
|---|---|---|
| **gmobile 0.7.5** | ✅ **建议升（最低成本）** | soversion 仍 `0`（ABI 兼容）、K 已编出 `libgmobile.so.0`；升它 **直接解决 T33 圆角/刘海避让**（不用自编 libgmobile + gresources）；判据 = `border-radius=80` 生效、顶栏内缩、应用网格不错位 |
| **stevia 0.59** | ✅ **建议升（收益最大，但要配一次 IME 回归）** | 一次解决 **T49**（keypad 回程入口）、**T58**（语音输入：`pos-speech-input.c` 无条件编入、走 WebSocket 接 vosk **不需要本地库**）、**T55 的 keypad 字面量 bug**（上游 0.59 仍在，升后仍有，需要我们的 0006）；代价 = 改名断 IME 单栈 C2/C3/C8 + `rime/0003` 等 7 件要 rebase（L 的 B 类） |
| **phoc 0.59** | 🟡 **只作设备窗实验，不急升** | K 能编（静态 wlroots 0.20.2）；收益 = 上游 `!828`（U3 跳变）+ layer-shell-effects v4 + 我们已合的 `bb1f7465`；但 **phoc 0.59 × phosh 0.46 混搭未验证**，而现役 0.46 + edge-swipe 工作正常 ⇒ 一次窗口测试、失败回滚 |
| **phosh 0.46** | ⛔ **保留** | 全对齐要 `Breaks` 47 个包 + 换 GNOME 49 栈；桌面功能我们没缺；等 trixie-backports 或 gsd 49 进 stable 再看 |
| **上游化节奏** | ✅ **按 L 的矩阵走 C 路** | 首件 = **stevia keypad 字面量 bug（零版本依赖，L 已给报告 §6.4）**；其次 phoc !828/#293 类；stevia 7 件等版本对齐或改投 main |

## 4. 执行顺序（若继续）

1. **gmobile 0.7.5 上机**（最小步骤）：备份 `libgmobile.so.0` / `libgmobile-common` → 替换 → `restart greetd` → 判据 = 圆角 80 px、顶栏内缩、cell 起、`!131` 是否已含（若已含则无需我方补丁）。
2. **stevia 0.59 上机**（第二）：先 rebase 7 件 stevia 补丁 → 编出 → divert/hold 替换 → 同步改 `ime-single-stack.sh` 的 schema 名（`sm.puri.phosh.osk`→`mobi.phosh.osk`）与 autostart 名 → 判据 = C2/C3/C7/C8 重新全绿 + 语音键可见。
3. **phoc 0.59 混搭实验**（可选，独立窗口）：装 K 的件 → 看桌面/手势/cell → 不行即回滚到 `500e32cd…`（U3/U4 件）或 `41bcfc48…`（0.46 原件）。
4. **上游投递**（不依赖设备）：按 L §6.4 首投 keypad 字面量 bug（§7 默认放行 + 报备）。

## 5. 诚实边界

1. N 的 podman 模拟是「**apt 解依赖层面**」的真值，未在真实 trixie 设备上装过 phosh 0.59（66 删的结论来自 aptitude 首解，可能我选错的解；这不改变「全对齐要连带 GNOME 49 栈」的判断）。
2. K 的 phoc 0.59 是**符号/GLIBC 判据全绿**，未上机；stevia 0.59 同样未上机 ⇒ 混搭与 IME 回归都是未知数。
3. L 的 B 类行数是估算，不是改完实测 diff。
4. gmobile 0.7.5 的 `!131`（elden 条目）是否已合**未核**（浅克隆看不到 MR 状态，API 401）。
