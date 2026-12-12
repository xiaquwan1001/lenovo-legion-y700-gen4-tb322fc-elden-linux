# 横屏分栏软键盘（split 几何）落地 + 上机验收 — 2026-12-13

> 上一轮（2026-12-13 早）只出草案：`.pi/plans/2026-12-13-横屏分栏键盘草案.md`。
> 本轮 = 按草案**默认档 A** 实现几何、交叉编译、装到设备、按 §8 判据实测；§9 三条产品裁决**仍未裁决**（实现取的是最保守的默认）。
> 设备现态：TB322FC / 面板 3040×1902（横屏，scale=3 → logical 1013×634）；OSK = `phosh-osk-stevia`，systemd 用户单元 `mobi.phosh.OSK.service`。

## 0. 三行数字

- **静态门全绿**：`scripts/check-split-kbd-geometry.py --layout …/us-split.json --src …/pos-osk-widget.c --measured 240 --selftest` → `half=290 gap=409 (40.4%) vertical=241` / `measured u=53 half=285 gap=419 (41.4%)`，**13 个负控制全红**，rc=0。
- **上机几何**（`split04.png` 像素实测，logical px）：键 pitch **59**、单键墨迹 **49**（键盒 **53**，CSS padding 2）、外边距 **12**、单栏宽 **285**、中央留白 **419 = 屏宽 41.4%**（左栏末键右沿 297 vs 右栏首键左沿 716）、空格 **236 居中**（388–624）、键区纵向 **227**（4×53+3×5）。
- **语义回归**：手打 `qweas` → 符号层 `1` → 两次 ⌫ → `ABC` → ⇧ + `q` 得到 **`qweaQ`**（逐键可对账）；`osk-flows.sh --go backspace` **PASS**、`ime-single-stack.sh --check` **FAIL=0 SKIP=1**。

## 1. 实现（源码 + 补丁）

基线 = 设备在役源树 `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 + 13 枚本地补丁，`HEAD=810aba7`）。
本轮 5 个文件，1 枚补丁：`patches-userland/stevia-split-kbd-20261213/0001-osk-widget-split-two-thumb-layouts.patch`
（`git apply --check` 干净；对预编辑快照 apply 后与工作树**逐字节相同**）。

| 文件 | 改动 |
|---|---|
| `src/pos-osk-widget.c` | 布局 JSON 读 `split`/`split-margin`/`split-gap`；split 层**不走** `add_common_keys_*`，改由 `add_split_functional_row()` 生成第 4 行（菜单/⇧/123/空格/⌫/⏎）；`pos_osk_widget_size_allocate_split()` 按「空格键为分界」把每行键分到左右簇，空格居中；`locate_key` 加 split 命中分支（盒±2 px、取最近中心） |
| `src/pos-input-surface.c` | 每个 xkb 布局按 `<layout>-split.json` 是否存在**追加一个 split 变体** OSK（`name=xkb:us:split`、`layout_id` 与主布局相同 ⇒ 键盘映射不变、只换几何），出现在既有布局菜单里 |
| `src/layouts/us-split.json`（新） | `"split": true`、`locale=en-US`；4 层 × 3 行 × 10 键（5+5），长按变音沿用 `us.json`，新增 `;` `'` |
| `src/phosh-osk-stevia.gresources.xml` | 登记新布局资源 |
| `src/layouts/meson.build` | `layouts=[…]` 登记（json-glib 校验与 `layouts.json` 生成都吃到） |

几何公式（与静态门 A6 同源）：`u = floor((H-(R+1)·g)/R)`、`top = (H-(R·u+(R-1)·g))/2`、左簇锚 `margin`、右簇锚 `W-margin-簇宽`、空格 `4u+4g` 居中；`g=5`、`margin=12` 仍是 C 宏（`SPLIT_KEY_GAP`/`SPLIT_KEY_MARGIN`）。

**两条保底**（避免「候选/竖屏被几何带坏」）：
1. `u < 32` 或中央留白 `< 25% W` ⇒ **退回普通几何**（竖屏选着 split 布局也不会挤成一团，见 §3-C4b）；
2. 任何行左右簇加起来超宽时只 `g_debug` 告警、不静默摊平（草案 §5 的「两侧空白」病根不被搬进 split 层）。

## 2. 构建与部署

```console
$ ninja -C ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase -j26      # rc=0，0 warning
  [4/4] Linking target src/phosh-osk-stevia
$ ls -l _b-059-rebase/src/phosh-osk-stevia                                  # 2 299 032 B
$ sha256sum out/stevia-split-20261213/phosh-osk-stevia
  2e3ef4f036ca4da792d2f45e34f6be293e184d60f51bb4501f870a5f63d4c77a
```

部署（`device-ctl put` → 设备侧 `install -m755`；stevia 已有 `dpkg-divert` 到 `.dpkg-dist` 且 `apt-mark hold`，apt 不会冲掉）：

| 项 | 值 |
|---|---|
| 设备现役 | `/usr/bin/phosh-osk-stevia` sha256 `2e3ef4f0…c77a`（= 本件） |
| 回滚件 1（本轮前在役） | `out/stevia-split-20261213/phosh-osk-stevia.pre-split` sha256 `55a7aba7…792c`（2 279 656 B） |
| 回滚件 2（发行版原件） | 设备 `/usr/bin/phosh-osk-stevia.dpkg-dist` sha256 `23b83b5b…2e73` |
| 重启 | `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK` |
| 选中 split | 布局菜单第 2 项 `English (US) (Split)`（`device-ctl tap` 150,583 → 213,346） |

## 3. 上机验收（判据 → 读数）

帧全部留在 `out/stevia-split-20261213/`。

| 判据 | 读数 | 结论 |
|---|---|---|
| C0 现态 | `wlr-randr` DSI-1 1904×3040 scale=3；横屏 = `--transform 270`（`device-ctl tap` 只标定了 270）；log 出现 `Using 10x3 layout, 4 layers`（= us-split 被解析） | ✅ |
| C1 两簇 + 中线空 | `split04.png`：行 0–2 每行 10 键、左簇 x∈[12,297]、右簇 x∈[716,1001]；中线 x∈[297,716]、y∈[键区] **零键墨迹**；第 4 行只有 236 px 居中空格跨中 | ✅ |
| C2 键距 | 相邻键中心距 **59**（pitch）、键盒 53、墨迹 49（= 53 − 2·2 padding）、栏宽 285、gap 419（41.4%） | ✅ |
| C3 输入语义 | 逐键打 `q w e a s` → 屏上 `qweas`；`123` 进符号层（1–5 / 6–0 / @#$%& / -+()* …）；点 `1`、两次 ⌫、`ABC`、⇧、`q` ⇒ **`qweaQ`**；`osk-flows.sh --go backspace` **1 PASS / 0 FAIL**；`ime-single-stack.sh --check` **FAIL=0 SKIP=1** | ✅ |
| C4 阴性对照（关 split） | 选回 `English (US)` ⇒ `plain_land2.png`：行 0 = 10 键满宽（键盒 ~97、x∈[0.7,1010.7]、**无缝**）、行 1 = 9 键居中（旧行为不变） | ✅ |
| C4b 竖屏保底 | 竖屏（transform normal）时仍选着 split 布局 ⇒ `portrait_split.png` 退回满宽 10 列（中央留白 <25% W 触发回退） | ✅ |
| C5 命中盒（手工补测） | 中线中央 (506,412) ⇒ **不输入任何字符**（`hit_gapcenter.png`）；键缝正中 x=68（q 盒右沿 65.3、w 盒左沿 70.3）⇒ **空**（±2 px 扩边后剩 1 px 死条，与草案 §4 一致）；q 盒左沿内侧 x=13 ⇒ `q`；w 盒左沿外 0.3 px 的 x=70 ⇒ `w`（扩边生效） | ✅ |
| C6 候选条共存 | 拼音 pipe 补全器在 split 下照常出候选（`longpress.png`：气温/权威/气味/请问/全文… 全宽一行，**不参与分栏**，键区仍在底部） | ✅ |

## 4. 与草案的口径差（都是整数截断/取舍，已回写草案）

> 未测面（诚实边界）：长按变音弹窗（`pos-char-popup`）——设备侧没有「真长按」原语（`hold-arc` 会走成按键重复，
> 与 split 无关，满宽布局同行为）；弹窗位置走同一条 `pos_osk_key_get_box()`，键盒已逐键对齐，风险面只剩视觉。

1. **H=240 不是 241**：`pos-size-manager.c` 的 `45 mm / 0.1871 mm/px = 240.5` 存进 `guint` 截成 **240** ⇒ `u=floor((240−25)/4)=53`（草案写 54）。实测键盒 53 与公式一致。⇒ 单栏 285、gap **419 (41.4%)**、键 9.9 mm，A3 下限（u≥48、gap≥25% W）仍成立（门里 `--measured 240` 就是这条）。
2. **空格 236 而不是 240**：取 `4u+4g`（网格对齐、可复算），实测 388–624 居中；比草案表小 4 px。
3. **第 4 行多了菜单键**：草案 §3 只写 `⇧ Fn | 空格 | ⌫ ⏎`；实际保留布局菜单键（否则 split 下无法切布局/终端/键盘设置）⇒ `菜单 ⇧ 123 | 空格 | ⌫ ⏎`，且 ⇧/⌫ 从「z 行两端」搬到第 4 行。
4. **入口是手选，不是横屏自动切**：`English (US) (Split)` 出现在既有布局菜单；自动切（草案 §9.1 推荐做法）要 `landscape-split` gschema + 方向回调穿到 `pos-input-surface`（`pos-app` 才有 output），本轮没做。

## 5. 未决（仍等用户，§9 原样）

1. 横屏自动切 vs 手选（本轮 = 手选，最保守）；
2. 空格「居中 236」vs 变体 C「拆两枚 2u 贴两栏内缘」；
3. 是否要键位可编辑（本轮只做固定 US 分栏）。

## 6. 指针

- 草案（已回写实测口径）：`.pi/plans/2026-12-13-横屏分栏键盘草案.md` §1/§2/§8
- 补丁与部署/回滚：`patches-userland/stevia-split-kbd-20261213/README.md`
- 静态门：`scripts/check-split-kbd-geometry.py`（A1–A3 设计档 + A5 布局形状 + A6 C 常量 + A7 实测反推，`--selftest` 13 个负控制）
- 帧：`out/stevia-split-20261213/{split04,plain_land2,portrait_split,sym01,typed01,typed02,menu01}.png`
- 基线源树与构建目录：`~/elden-cache/wt/stevia-rebase-20261202`（`_b-059-rebase`）
