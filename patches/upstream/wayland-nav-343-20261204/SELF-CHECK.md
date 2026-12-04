# SELF-CHECK — `xdg-nav-intent-v1.xml`（2026-12-04，本地）

判据来源：上游 `README.md`（`/tmp/wp-src`，git `ee78491` = v1.49）的 "Interface naming
convention" / "Use of RFC 2119 keywords" / "The staging phase" 三节 + `tests/`。

| # | 检查项 | 结果 | 读数/命令 |
|---|---|---|---|
| 1 | XML 良构 | ✅ | `python3 -c "import xml.dom.minidom,sys;xml.dom.minidom.parse(sys.argv[1])" xdg-nav-intent-v1.xml` → `minidom OK`；另 `wayland-scanner client-header --strict` rc=0、`server-header`/`private-code` 均 rc=0（`wayland-scanner 1.24.0`，无告警） |
| 2 | protocol 名 ↔ 文件名，interface 带 `_v1` 主版本后缀 | ✅ | 文件 `xdg-nav-intent-v1.xml`；`<protocol name="xdg_nav_intent">`；interface = `xdg_nav_intent_manager_v1` / `xdg_nav_intent_v1`，均 `version="1"` |
| 3 | 命名空间前缀符合 `README.md` 判据 | ⚠️ | 用 `xdg_`（照 agx 3828435 的 `xdg-nav` 命名）；但 `README.md` 把 `xdg_` 限定给"允许 client 配置窗口管理"的协议，本协议不配置 → 见 `README.md` ④-2，需维护者定 `xdg_`/`wp_` |
| 4 | `description summary` 齐备 | ✅ | 顶层 protocol、2 个 interface、4 个 request、1 个 event 均有 `<description summary>`；5 个 `enum` entry 用 `summary=` 属性（与 `xdg-shell.xml`、`fractional-scale-v1.xml` 同形）；`wayland-scanner --strict` 无 "missing summary" 告警 |
| 5 | `since=` 用法 | ✅（按惯例省略） | interface 均为 v1，`README.md` 规定 `since` 用于向后兼容新增；上游树内 `grep -r 'since="1"' stable staging` → 0 hit，故 v1 成员不写 `since`，后续版本新增成员时才加 `since="2"` |
| 6 | staging 阶段必带声明 + RFC 2119 声明 | ✅ | 顶层 description 首段逐字含 `README.md` 要求的 "Warning! The protocol described in this file is currently in the staging phase. …" 整段；第三段逐字含 RFC 2119 关键字段落 |

本条目不属协议内容自查，只记「提交前仍未做」：落 `staging/xdg-nav-intent/` 需同时加
`meson.build`（`wp_protocols`/`install` 条目）与协议级 `README.md`（GOVERNANCE 2.3：维护者与
测试状态），并附 `Signed-off-by` 提交信息。本次任务只备料，未生成这些件。
