# 横屏分栏软键盘（split 几何）落地 + 上机验收 — 2026-12-13

> 草案 = `.pi/plans/2026-12-13-横屏分栏键盘草案.md`。本轮两版：
> **v1（上午）** 按草案默认档 A 做出方格 5+5 分栏（每行严格对齐）；
> **v2（11:0x，用户裁决后重做）** 用户指出「手机上成熟的横屏输入模式**不会破坏每行按键的错落排布**，而且**把一些居中的按钮两边各放一份**」
> ⇒ v2 改为：**逐行错落（stagger）+ 中间键两侧各一份（g/v/&/;/空格）**，仍是固定方格、左右两簇、中央留白。
> 设备现态：TB322FC / 面板 3040×1902（横屏，scale=3 → logical 1013×634）；OSK = `phosh-osk-stevia`，systemd 用户单元 `mobi.phosh.OSK.service`。

## 0. 三行数字（v2 = 当前在役）

- **静态门全绿**：`scripts/check-split-kbd-geometry.py --layout …/us-split.json --src …/pos-osk-widget.c --measured 240 --selftest`
  → `half=290 gap=409 (40.4%) vertical=241` / `measured u=53 half=285 gap=419 (41.4%)`，**15 个负控制全红**，rc=0。
- **上机几何**（`v2_final_letters.png` 像素实测，logical px）：键盒 **53×53**、pitch **59**、外边距 **12**；
  q/z/底行两簇 x∈[12,297] 与 [716,1001] ⇒ 中央留白 **419 = 41.4%**；**a 行整行内缩 26 px（= 0.5 键）**，两簇 x∈[38,323] 与 [689,974]；
  空格拆成两枚 2u（盒子 186–292 / 721–827），`g`、`v`、`&`、`;` 各在分界线两侧各一枚。
- **语义回归**：逐键 `q` + 左空格 + 左簇 `v` + 右空格 + 右簇 `v` ⇒ 正文 **`q v v`**（两枚空格、两枚 v 都通）；
  `osk-flows.sh --go backspace` **1 PASS / 0 FAIL**；`ime-single-stack.sh --check` **FAIL=0 SKIP=1**。

## 1. 两版差异（为什么 v2 取代 v1）

| 面 | v1（上午，已废弃） | v2（当前） |
|---|---|---|
| 行内对齐 | 每层 4 行 **严格 5+5 格网**，所有行左右沿完全对齐 | **逐行错落**：`stagger=[0,0.5,0,0]`（q 行齐边、a 行内缩半键、z/底行齐边），左右两簇**镜像**内缩 |
| 中间键 | 每行中间两键分属左右（无重复）；空格一枚居中 236 | **中间键两侧各一份**：`g`（a 行）、`v`（z 行）、`&`（符号 a 行）、`;`（符号 z 行）；**空格拆两枚 2u** 贴各自簇内缘 |
| z 行功能键 | ⇧/⌫ 在第 4 行 | ⇧ 在 z 行最外、⌫ 在其最外（与手机横屏一致），第 4 行只留菜单/层切换/标点/空格×2/⏎ |
| 布局来源 | 代码生成第 4 行 | **布局文件写全 4 行**：`null` 标分界、`@marker@` 是功能键（enum 属性由代码造），键序/宽度/重复全在数据里 |

## 2. 实现（源码 + 补丁）

基线 = 设备在役源树 `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 + 13 枚本地补丁，`HEAD=810aba7`）。
补丁 = `patches-userland/stevia-split-kbd-20261213/0001-osk-widget-split-two-thumb-layouts.patch`（5 文件；`git apply --check` 干净，
对「预编辑快照」apply 后与工作树**逐字节相同**）。

| 文件 | 改动 |
|---|---|
| `src/pos-osk-widget.c` | 布局 JSON 读 `split`（对象：`margin`/`gap`/`stagger[]`，或 bool）；`parse_row` 认 `null`（左/右簇分界）与 `@menu@/@symbols@/@shift@/@backspace@/@enter@/@space@/@space2@` 七个标记；`pos_osk_widget_size_allocate_split()` 按「每簇锚自己那侧 + 该行 stagger 内缩」铺盒；`locate_key` 加 split 命中分支（盒 ±2 px、取最近中心） |
| `src/pos-input-surface.c` | 每个 xkb 布局按 `<layout>-split.json` 是否存在**追加一个 split 变体** OSK（`name=xkb:us:split`、`layout_id` 与主布局相同 ⇒ 键盘映射不变、只换几何），出现在既有布局菜单 |
| `src/layouts/us-split.json`（新） | `"split": {"margin":12,"gap":5,"stagger":[0,0.5,0,0]}`；4 层 × 4 行；重复键跨分界线 |
| `src/phosh-osk-stevia.gresources.xml` / `src/layouts/meson.build` | 登记新布局资源 |

几何公式：`u = floor((H-(R+1)·g)/R)`、`top = (H-(R·u+(R-1)·g))/2`、左簇锚 `margin + stagger[r]·u`、右簇右沿 `W - margin - stagger[r]·u`；
`g=5`、`margin=12` 是 C 宏（`SPLIT_KEY_GAP`/`SPLIT_KEY_MARGIN`）。

**保底**：`u < 32` 或「最宽行 + 两侧留白」吃掉 25% 屏宽 ⇒ 退回普通几何（竖屏选着 split 也不会挤成一团）。

## 3. 构建与部署

```console
$ ninja -C ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase -j26      # rc=0，0 warning
  [8/8] Linking target src/phosh-osk-stevia
$ sha256sum out/stevia-split-20261213/phosh-osk-stevia.v2
  66d22dccbff4b4b5…aa96a3e                                                 # 2 299 616 B
```

| 项 | 值 |
|---|---|
| 设备现役 | `/usr/bin/phosh-osk-stevia` sha256 `66d22dcc…a3e`（= 本件） |
| 回滚件 1（本轮前在役） | `out/stevia-split-20261213/phosh-osk-stevia.pre-split` sha256 `55a7aba7…792c` |
| 回滚件 2（发行版原件） | 设备 `/usr/bin/phosh-osk-stevia.dpkg-dist` sha256 `23b83b5b…2e73` |
| 重启 | `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK` |
| 开关（选 split） | 布局菜单第 2 项 `English (US) (Split)`（`device-ctl tap` 160,583 → 330,349） |

`dpkg-divert`（`elden-stevia-059-override` → `.dpkg-dist`）与 `apt-mark hold phosh-osk-stevia` 均在位，apt 不会静默冲掉自编件。

## 4. 上机验收（判据 → 读数）

帧全部留在 `out/stevia-split-20261213/`（v2 帧前缀 `v2_`）。

| 判据 | 读数 | 结论 |
|---|---|---|
| C0 现态 | `wlr-randr` DSI-1 1904×3040 scale=3；横屏 = `--transform 270`（`device-ctl tap` 只标定 270）；journal 见 `Using 10x4 layout, 4 layers` | ✅ |
| C1 两簇 + 中线空 | `v2_final_letters.png`：q/z/底行两簇盒子 x∈[12,297] 与 [716,1001]；a 行 x∈[38,323] 与 [689,974]；中线零键墨迹 | ✅ |
| C2 键距/错落 | pitch **59**、键盒 **53**（墨迹 49 = 53 − 2·2 padding）、栏宽 285、gap **419（41.4%）**、**a 行错落 26 px = 0.5 键**（左右镜像） | ✅ |
| C3 输入语义 | `q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ **`q v v`**；`123`/`ABC` 层切换正常（`v2_final_sym.png`：`@#$%&｜&-+()`、`*\"':;｜;!?_/`）；`osk-flows --go backspace` 1 PASS/0 FAIL；`ime-single-stack --check` FAIL=0 SKIP=1 | ✅ |
| C4 阴性对照（关 split） | 选回 `English (US)` ⇒ `plain_land2.png`：行 0 = 10 键满宽（键盒 ~97、无缝）、行 1 = 9 键居中（旧行为不变） | ✅ |
| C4b 竖屏保底 | 竖屏仍选着 split ⇒ `portrait_split.png` 退回满宽 10 列（中央留白 <25% W 触发回退） | ✅ |
| C5 命中盒 | 中线中央 (506,412) ⇒ 不输入任何字符；键缝正中（±2 px 扩边后剩 1 px 死条）⇒ 空；键盒外侧 0.3 px 的 x=70 ⇒ `w`（扩边生效） | ✅ |
| C6 候选条共存 | 拼音 pipe 补全器在 split 下照常出候选（全宽一行，不参与分栏） | ✅ |
| C7 中间键两侧各一份 | `g`(a 行两端)/`v`(z 行两端)/`&`(符号 a 行)/`;`(符号 z 行)/空格(两枚 2u) 实测都在位且都能输入 | ✅ |

## 5. 与草案的口径差（已回写草案）

1. **H=240 不是 241**：`pos-size-manager` 把 `45 mm / 0.1871 = 240.5` 存进 `guint` 截成 **240** ⇒ `u=floor((240−25)/4)=53`（草案写 54）。
2. **空格两枚 2u，不是居中 240**（用户裁决 + 手机范式）。
3. **第 4 行** = `菜单 层切换 , 空格 ｜ 空格 . ' ⏎`；⇧/⌫ 在 z 行最外（v1 曾放第 4 行）。
4. **入口 = 手选（不是横屏自动切）**：布局菜单 `English (US)` / `English (US) (Split)` 两个单选项就是「开关」；
   **没有**做 `landscape-split` gschema key（自动切 = 用户明确不要；持久化设置入口属 `TASKS/dim/D18` 键盘设置 GUI）。

## 6. 用户裁决（2026-12-13，§9 三条已全部落地）

1. **不自动切**，给开关即可 ⇒ 保留布局菜单里的两个单选项（`English (US)` / `(Split)`），不做方向回调、不新增 schema key。
2. **空格**：不采用「居中 240」，改为**两枚 2u 各贴一簇内缘**；并顺带把 `g`/`v`/`&`/`;` 也做成两侧各一份。
3. **不要键位可编辑** ⇒ 不做拖拽/自定义功能键面（`T100`/`D18` 不动）。

## 7. 未测面（诚实边界）

- 长按变音弹窗（`pos-char-popup`）：设备侧没有「真长按」原语（`hold-arc` 走成按键重复，与 split 无关，满宽布局同行为）；
  弹窗位置走同一条 `pos_osk_key_get_box()`，键盒已逐键对齐，风险面只剩视觉。
- 鼠标/触控笔命中 split 键：本轮只验了触摸（`uinput-touch`）；`locate_key` 分支与设备无关，未单测。

## 8. 指针

- 草案（已回写）：`.pi/plans/2026-12-13-横屏分栏键盘草案.md` §1/§2/§3/§8/§9
- 补丁与部署/回滚：`patches-userland/stevia-split-kbd-20261213/README.md`
- 静态门：`scripts/check-split-kbd-geometry.py`（A1–A3 设计档 + A5 布局形状 + A6 C 常量 + A7 实测反推 + A8 错落/重复键，`--selftest` 15 个负控制）
- 帧：`out/stevia-split-20261213/{v2_final_letters,v2_final_sym,v2_typed2,plain_land2,portrait_split}.png`（v1 帧 `split04/typed02/…` 留档）
- 基线源树与构建目录：`~/elden-cache/wt/stevia-rebase-20261202`（`_b-059-rebase`）
