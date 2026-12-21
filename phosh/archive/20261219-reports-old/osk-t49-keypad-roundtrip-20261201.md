# T49 数字键盘回程：从「真手指」改成机器判据（2026-12-01 上机 PASS）

> 一句话：**数字面板 → 点 `ABC` 到字母 → 布局菜单 → 点「小键盘」→ 数字面板**，四步全部走 AT-SPI `DoAction`，
> 判据是**每步之后屏上可见的数字键个数**。`STEVIA_A11Y=enabled bash scripts/osk-flows.sh --go keypad`
> 上机实测 **PASS**（pre=10 → 字母 0 → 菜单含「小键盘」→ post=10），离线自检 62/62、含 8 条 T49 变异用例。

## 1. 为什么之前跑不起来（两条实测结论，都改了口径）

| # | 现象（2026-12-01 首次上机） | 结论 |
|---|---|---|
| ① | 旧判据的起点断言是「进入前数字键应 0 个」（`KEYPAD_BASELINE_MAX=0`），实测 **pre 恒 10** | 口径本身错了：靶子 `--purpose digits` 一聚焦 OSK 就直接出 `PosKeypad`，**起点就是数字面板**（T49 要解决的正是从这里回不去）。新起点断言 = 可见数字键 ≥ `KEYPAD_PRE_MIN`(=10) |
| ② | 旧的「开布局菜单」按 AT-SPI 名字 `layout-menu-symbolic` 点，树里该按钮 **`name=''`**（icon-only） | 名字这条路走不通 ⇒ 给 `scripts/atspi-probe.py` / `.sh` 加 **`--path <AT-SPI path>`**（精确 path 选中），于是「无名图标按钮」也能点 |

顺带两个环境事实（这次现查，避免再猜）：

- `scripts/device-ctl a11y-dump --app phosh-osk-stevia` **输出非空** ⇒ `mobi.phosh.OSK.service.d/10-a11y.conf`（`GTK_A11Y=1`）**已生效**（不需要再等一次登录）。
- `atspi-probe.py` 的 `ALLOWED_APPS` 现已含 `phosh-osk-stevia`（上一轮加的），所以数字/菜单点击都能过白名单。

## 2. 判据（四步，每步都可能是红的）

| 步 | 动作 | 机判断言 | 假绿堵点 |
|---|---|---|---|
| ① | 起靶子（`--purpose digits`） | 可见数字键 ≥ 10 | 起点不是数字面板 ⇒ **FAIL 不猜**（`post==pre` 会假绿的根源） |
| ② | `DoAction('ABC')` | 字母 deck 上**可见**数字键 = **0** | 「真的离开过」的唯一证据；不离开就 FAIL |
| ③ | `DoAction(path=<整行布局菜单键>)` | 菜单里出现整名匹配 `^(小键盘|Keypad)$` 的可点节点 | `layout/0003` 的 `menu_add_keypad` 没生效就红 |
| ④ | `DoAction('<该项名字>')` | `post` 可见数字键 == `pre` | 回程没换 deck（`select_layout_change_state` 的 `keypad` 分支坏了）就红 |

### 2.1 「可见」必须连 `extents` 一起判（本项头号假绿源）

`HdyDeck` 里**隐藏的 deck 子控件仍留在 a11y 树里**：切到字母 deck 后，数字键节点照样存在、照样带`
点击`动作，只是 `extents` 变成 `-2147483648,-2147483648,<w>,<h>` 哨兵。
⇒ 只数「有动作的单数字节点」会得到 **10**，把「没离开」读成「离开了」。所以 `keypad_probe digits`
的可见性 = `extents[0] != INT_MIN && extents[2] > 1`。

### 2.2 布局菜单键怎么定位（无名字，只能按形状 + path）

patch `0004` 给 keypad 加的第 5 行按钮在 AT-SPI 里 `name=''`。定位规则（`keypad_probe menu-key`）：

- 候选 = phosh-osk-stevia 下 `name` 为空 + 有点击动作 + 有 `extents` 的节点；
- 取**最宽**的那个，且要求宽度 ≥ 1.5 × 数字键宽（实测 1013 vs 253，整行 span）；
- 不满足就 **rc=1 ⇒ FAIL 并点名 `layout/0004`**，绝不猜着点。

拿到 `path`（`/org/a11y/atspi/accessible/18`）后用 `atspi-probe --path … --apply`。

### 2.3 菜单项在中文环境叫「小键盘」

`po/0005` 的 zh_CN 翻译生效 ⇒ 菜单项名 = **小键盘**（不是 `Keypad`）。
判据用整名正则 `^(小键盘|Keypad)$`，两种 locale 都认；菜单里实际还有 `英语（美国）`/`终端`/`表情符号`/`词语补全`
等项，不影响判定。

## 3. 上机证据

```console
$ STEVIA_A11Y=enabled bash scripts/osk-flows.sh --go keypad
[PASS] keypad   数字面板 pre=10(≥10) → 点 ABC 后可见数字键 0（真离开）→ 布局菜单含 '小键盘'(1 个) → 点它 post=10 == pre ⇒ 一键回数字面板
== 1 PASS / 0 FAIL / 0 SKIP ==
日志：out/osk-flows/20261201-132756/
```

（单次 ~87 s；四份树 `keypad-{pre,letters,menu,post}.json` 与 `keypad.log` 都在该目录，可复查每一步的节点集合。）

## 4. 离线判别力（变异测试）

`bash scripts/osk-flows.sh --selftest` **62/62 PASS**，其中 T49 相关 8 条变异（判据改坏/夹具改坏必须变红）：

| 用例 | 改坏什么 | 期望 |
|---|---|---|
| `t49_mutation_stuck_on_letters` | 点 ABC 后仍留在数字面板 | FAIL「没离开数字面板」 |
| `t49_mutation_no_return` | 点了 Keypad 但没回数字面板 | FAIL「没回到数字面板」 |
| `t49_mutation_no_item` | 菜单里没有 Keypad 项 | FAIL「菜单里没有整名匹配」 |
| `t49_mutation_no_keypad_at_start` | 起点不是数字面板 | FAIL「起点不是数字面板」 |
| `t49_mutation_no_menu_key` | keypad 上没有整行布局菜单键 | FAIL 并点名 `layout/0004` |
| `action.rc=3` | DoAction 被白名单拒 | FAIL 并点名白名单 |
| `action-path.rc=4` | 按 path 点菜单键找不到节点 | FAIL 并点名 `layout/0004` |
| `STEVIA_A11Y≠enabled` | 前置不满足 | SKIP（不判红也不假绿） |

夹具 `scripts/osk-flows-selftest.sh: stevia_keypad_json <keypad|keypad-nomenu|letters|menu|menu-no-keypad>`
按真实树形状生成（含隐藏 deck 的 `INT_MIN` extents、无名整行按钮、别的 app 同名 "5" 干扰项）。

## 5. 仍然归人的部分（不许当成已闭合）

- **「顺不顺手／按得准不准」**：`#769` 说 Scale 3.0 下坐标注入对小键位必错键；本判据全程走 `DoAction`，
  **不证**真实手指在 253×48 键位上的误触率。
- **`phosh-osk-stub`（0.46 回退件）上的同一功能**：本轮只在在机件 `phosh-osk-stevia` 0.59 上验。
- 数字面板本身的布局/翻译（zh_CN 标签）只验了「项存在且可点」，没验文案质量。

## 6. 副作用与纪律

- 只在会话里起/关自己的靶子（按 `--app-id elden-osk-flow-t49` 的 `pkill -f` 模式串），不碰用户窗口。
- 全程只读 a11y 树 + 4 次 `DoAction`（点击类动作，白名单约束：应用名 ∈ {phosh, phosh-osk-stevia}，
  名字/动作含 关闭/close/退出/quit 一律拒）。
- 需要 `STEVIA_A11Y=enabled` 显式开（默认 SKIP），因为本项依赖 OSK 注册 AT-SPI 这一前提。

## 7. 台账影响

- `TASKS/next/T49.md`：**余项①（回程一键可验证）从「真手指待验」改为机器判据并上机 PASS**；
  余项②（zh_CN 标签）、③（数字键盘布局菜单键）随 `0004`/`0005` 一并闭合。
- `TASKS/next/T80.md`：T55/T58/T49/T51 四项全部有机判入口（`scripts/osk-flows.sh`、`scripts/gesture-apk-flows.sh`）。
- 能力新增：`atspi-probe --path`（无名图标按钮可点），供后续 T28/其它 OSK 项复用。
