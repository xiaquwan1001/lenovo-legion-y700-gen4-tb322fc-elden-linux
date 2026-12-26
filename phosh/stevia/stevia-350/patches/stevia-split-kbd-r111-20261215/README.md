# stevia MR !350 评审处理（r111 lane B）— 补丁与草稿

MR：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350
源分支：`xuqianhui1001/stevia:osk-split-layouts`（fork project 41784）→ `World/Phosh/stevia:main`（19269）
新 head：`d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`

## 文件

| 文件 | 说明 |
|---|---|
| `0001-osk-widget-Don-t-add-NULL-symbols-to-the-symbol-list.patch` | **fixes**：`887cee2`（NULL symbol 修复 + 回归测试） |
| `0002-osk-widget-Make-PosOskWidget-derivable.patch` | **prep**：`0690e08`（基类可派生/vfunc/priv header，无行为变化） |
| `0003-osk-widget-Add-split-two-thumb-layouts.patch` | **feature**：`d9e43aa`（`PosOskSplitWidget` + `us-split.json` + 测试；`Closes: #72`） |
| `MR-DESCRIPTION.md` | 更新后的 MR 描述（18 行 / 1160 字符；回读逐字节一致 1159 字符去尾换行） |
| `REPLY-test-inline.md` | 回复 guido inline `` `test_` ? ``（discussion `7ad7f78b…`，note `2966723`） |
| `REPLY-design.md` | 回复设计/拆分/测试总评（discussion `a4ada0dc…`，note `2966724`） |
| `REPLY-mr351-inline.md` | 回复 `us-split.json:172`「That's not how such keys are added. See !351」（discussion `a4f8acb9…`，note `2966725`） |
| `SENT.md` | 推送/回帖/回读/pipeline 记录 |

## 补丁 apply 检查

对上游 `main` `8815209ccd967c4ea34f406e2fd44621f318b724` 纯树逐枚 `git apply --check` rc=0
（`reports/artifacts/stevia-r111-20261215/apply-check-final.log`）。

## 设计要点（对应 guido 评审）

- `PosOskWidget` 变为可派生：`parse_layout_extras` / `parse_row` / `allocate_keys` /
  `locate_key` / `get_key_scale` 成为 vfunc；实例结构体移到 `src/pos-osk-widget-priv.h`。
- `PosOskSplitWidget` 只覆盖这些 vfunc（split 几何、`null` 分簇标记、盒内寻键）；
  普通布局走基类路径，基类无 split 特判。
- `us-split.json` 的功能键（shift/backspace/enter/menu/symbols/space）改为普通 key 对象，
  与 !351（`1ef5a9f`）同形；split widget 中不再有 `@...@` marker 解析代码。
- `POS_TEST_LAYOUT` 是上游既有测试钩子（`tools/screenshot-all-layouts.py:76`），本 MR 仅加
  `insert_test_layout()` 把 `us-split` basename 映射到基布局的 `xkb:us:split` widget。
