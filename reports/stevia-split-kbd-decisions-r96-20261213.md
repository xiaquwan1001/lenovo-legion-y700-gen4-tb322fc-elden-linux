# 分栏键盘「三条裁决」对照表（r96，2026-12-13）

> 只出表，**不实现**。输入 = `reports/stevia-split-kbd-20261213.md`（v2 落地 + 其 §6 用户裁决、草案 §9）+ `reports/stevia-split-kbd-v3-20261213.md`（v3 上机）。
> 「现状默认」= 2026-12-13 夜设备在役件（`phosh-osk-stevia` v3，sha `fc67b798cdf5…8439`，divert `elden-stevia-059-override` + `apt-mark hold`）。
> 「判据」列给的是**可机器验的读数**（命令或读数名），不给主观口径。

| # | 决策项 | 现状默认（v3 在役） | 改成什么（候选） | 代价 | 判据 |
|---|---|---|---|---|---|
| D1 | 横屏是否**自动切**成 split | 不自动切；开关 = 布局菜单两项 `English (US)` / `English (US) (Split)`，无方向回调、无 gschema key（草案 §9.1 已裁） | ① 加 `landscape-split` gschema key + 方向回调（横屏自动进 split） | ① 新增 schema key ⇒ 需 phosh 侧设置入口（`D18`/`T100` 面）与迁移；② 自动切会让「用户手选满宽」在横屏不可达（需再给一个 override） | ① `gsettings list-keys mobi.phosh.osk` 出现该 key 且 `changed::` 有订阅方；② 旋转 0°↔270° 后 `journalctl --user -u mobi.phosh.OSK` 的 `Split layout` 行里 `portrait=`/宽高比与布局名一致；③ 阴性对照：手选 `English (US)` 后旋转仍保持满宽 |
| D2 | 空格：几枚、放哪 | 两枚 2u，各贴一簇**内缘**；两枚都显示 `空格`（`_("space")` + `po/zh_CN.po`） | ② 回退居中单枚 240 宽；③ 拆成两枚更窄（1u）贴内缘 | ② 失去「中间空」的竖屏用途，竖屏中央留白 78 px（14.6 mm）归零；③ 中文输入下空格更易误触候选条提交（v2 报告已记的风险） | 逐键语义读：`q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ 目标串 `abq v v`（`elden-osk-flow-target --dump`）；几何读：`Split layout` 行的 `widest`/`gap`（横屏 gap=361、竖屏 78） |
| D3 | 是否上「键位可编辑」（拖拽 / 自定义功能键） | 不做；只有固定 US 分栏布局 | ④ 接 `T100` 拖拽 + `D18` 自定义功能键面 | ④ 面大：需要 layout 写回、冲突检测、持久化 schema、GUI 入口；与 `D18` 的键盘设置 GUI 强耦合 | 若开做：① 改动后 `scripts/check-split-kbd-geometry.py --layout … --src … --selftest` 仍 PASS；② 布局写回后重启 OSK 逐键语义不变；③ 冲突检测负控制（故意重叠键位应红） |
| D4 | 每行是否**错落**（stagger） | 保留错落：`stagger=[0,0.5,0,0]`；竖屏 a 行内缩 12 px（0.25u）左右镜像 | ⑤ 全部行对齐（v1 行为） | ⑤ 与安卓日用键盘观感不符（用户 10:2x 反馈第③条的直接反面）；无技术收益 | journal `Split layout:` 的 `widest` 与 a 行最窄值之差（横屏 414→361，竖屏 102→78）；帧 `out/stevia-split-v3/port_v3_zh.png` 的 a 行左缘 x 锚点对称 |
| D5 | q 行数字 hint 是否兼职**长按候选** | 兼职：`us-split.json` 的 q 行 `["q","1"] … ["p","0"]`，数字既是 hint 也是长按符号 | ⑥ hint 只画不参与长按（需在 render 侧把 hint 与 `long-press` 拆成两个字段） | ⑥ 布局格式要加字段（`us-split.json` + 解析器 + 静态门），跨版本兼容要留旧格式；收益是把长按弹窗候选收窄到用户预期 | ① `scripts/check-split-kbd-geometry.py` 的 A5/A6 静态门加字段后仍 PASS；② 长按 `q` 的弹窗候选集合读数（`pos-char-popup` 日志）从 `{1,q…}` 变为只含声明集合；③ 阴性对照：未改布局时长按仍出 `1` |
| D6 | 竖屏 split 的**真手指**验收 | 未证：仅几何（横屏选中 split → 旋转到竖屏由合成器重排），`device-ctl tap` 只标定 `Transform 270`（PITFALLS #895） | ⑦ 给 `tap` 加 Transform 0 标定（或竖屏专用的 uinput touch 脚本） | ⑦ 需一次竖屏标定（触点到 logical 坐标的映射表），并把这套映射写进 `scripts/device-ctl`；一次 ~30 min 上机 | 竖屏逐键：`q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ `abq v v`；且 `tap` 落点误差 < 半个键盒（48 logical / 9.0 mm） |

## 读表口径

- **D1/D2/D4 已在 2026-12-13 由用户裁定并落地**（草案 §9 / v2 报告 §6）；本表的用途是打包成「若要翻案，代价与判据是什么」，**不是**再开讨论。
- **D3 是明确否决项**（用户「不要键位可编辑」）⇒ 除非用户翻案，不进任何 lane。
- **D5/D6 是本轮新暴露的两个真开口**：D5 是实现侧取舍（hint 复用长按符号位），D6 是取证缺口（竖屏触摸语义未真点）。两者都属「可单变量实验」：D5 改布局字段 + 静态门，D6 加 Transform 0 标定后逐键回放。
- 任一候选落地都要过同一组门：`check-split-kbd-geometry.py --selftest`（15 负控制）+ `ninja` rc=0 + 设备在役 sha 与出件 sha 一致（divert/hold 在位）。
