# 分栏键盘 v3：空格文字标签 + 按键可读性 + 竖屏分栏错落（2026-12-13，上机）

> 接 v2（`reports/stevia-split-kbd-20261213.md`，同日上午）与草案 `.pi/plans/2026-12-13-横屏分栏键盘草案.md`。
> 用户 10:2x 原话要点：**① 横屏两侧空格没有「空格」文字 icon；② 按钮可读性差；③ 竖屏左右分开键盘仍是对齐方块、没有错落**。
> 参考图 = `/home/xuqianhui/图片/Screenshot_20261213_{102353,104629,104631}.jpg`（安卓侧日用键盘）。
> 源码 = `~/elden-cache/wt/stevia-rebase-20261202`；补丁 = `patches-userland/stevia-split-kbd-20261213/0002-*.patch`（增量，叠在 v2 的 0001 上）。

## 0 结论（四行）

- **横屏**：两枚空格都显示 **`空格`**（`_("space")` + `po/zh_CN.po` 翻译；本轮已把 `phosh-osk-stevia.mo` 装到设备 `/usr/share/locale/zh_CN/LC_MESSAGES/`，用户 manager `LANG=zh_CN.UTF-8` ⇒ 实际显示中文），顶层 q 行加 **1–0 数字 hint**，分栏字号再放大 **12%**（键盒 53 logical 不变）。
- **竖屏**：`split` 布局在竖屏**不再退回满宽**，改为真正的左右两簇 + **逐行错落**（a 行内缩 0.25u = 12 px，左右镜像），键盒 **48×48 logical（9.0 mm）**、中央留白 **78 logical（14.6 mm，12.3% 屏宽）**。
- **根因修正**：v2 用「OSK 表面自身宽高比」判竖屏，而 OSK 表面永远是宽条（本例 634×212）⇒ 竖屏分支从不生效；v3 改用 **GdkMonitor 几何**判屏幕方向。
- **语义回归**：最终件逐键 `q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ 正文 **`abq v v`**（两枚空格、两枚 v 都通）。

## 1 改动（3 文件）

| 文件 | 改动 |
|---|---|
| `src/pos-osk-widget.c` | ① `@space@/@space2@` 都 `label=_("space")`（不再只有左枚显示布局名）；② `render_hint` 用正常态键色 × 0.65 透明度（原用 insensitive 色，小键上几乎看不见）；③ `split` 时 `key_scale` +12%；④ `size_allocate_split`：用 `gdk_monitor_get_geometry()` 判竖屏；竖屏 `g=4/m=8`、`stagger×0.5`、中线下限 `max(64, 12%W)`；键边长同时受高度与宽度约束（`row_u` 上限）；加一条 `g_debug("Split layout: surface …")` |
| `src/layouts/us-split.json` | normal 层 q 行加数字 hint：`["q","1"] … ["p","0"]`（长按也出数字，安卓范式） |
| `po/zh_CN.po` | 新增 `msgid "space"` / `msgstr "空格"` |

几何公式仍是 v2 的：`u = floor((H-(R+1)g)/R)`，额外 `u = min(u, floor((W-2m-min_gap-Σgaps)/(Σunits+2·stagger)))`。

## 2 上机读数（journal 的 `g_debug`，现跑）

```console
$ journalctl --user -u mobi.phosh.OSK -b | grep "Split layout"
Split layout: surface 1013x240, u=53 g=5 m=12 portrait=0 widest=628 gap=361
Split layout: surface 634x212, u=48 g=4  m=8  portrait=1 widest=540 gap=78
```

| 项 | 横屏 | 竖屏 |
|---|---|---|
| surface | 1013×240 | 634×212 |
| 键盒 `u` | **53**（9.9 mm） | **48**（9.0 mm） |
| 栏内 gap / 外边距 | 5 / 12 | 4 / 8 |
| 单栏宽（含 4 gap） | 285 | 256 |
| 中央留白 | **414（40.9%）**；a 行错落处最窄 **361（35.6%）** | **102（16.1%）**；a 行错落处最窄 **78（12.3%，14.6 mm）** |
| 错落（a 行） | **0.5u = 26 px** | **0.25u = 12 px** |
| 字号 scale | 134% | 118% |

> 口径：`gap` 公式 = `W − 2m − widest`；`widest` 已计入两侧 stagger，所以 **a 行（唯一错落行）是最窄处**：横屏 361 px，直行 414 px；竖屏 a 行 78 px，直行 102 px。
> 复核用像素量到横屏 423 px、竖屏 86–118 px（键盒 margin/圆角造成 ±5–10 px 差），两者不矛盾。

## 3 判据 → 读数

| 判据 | 读数 | 结论 |
|---|---|---|
| **C1 横屏两枚空格有文字** | `out/stevia-split-v3/land_v3_zh.png`：左下与右下两枚 2u 键都显示 **`空格`**（装 `.mo` 后）；`land_v3c.png` 是装翻译前的 `space` 对照 | ✅ |
| **C2 可读性** | 同帧：q 行每键右上角 1–0 数字 hint；字号 scale 134%（v2 120%）；hint 用亮色 65% 透明度 | ✅（主观项，用户复核） |
| **C3 竖屏分栏 + 错落** | `out/stevia-split-v3/port_v3_zh.png`：左右两簇、两枚 `空格`；q/z/底行 x 锚点对称，a 行内缩 12 px；中央零键墨迹；journal `portrait=1 u=48` | ✅ |
| **C4 语义** | 逐键 `q`+左空格+左`v`+右空格+右`v` ⇒ `abq v v`（`elden-osk-flow-target --dump`，app `v3d`） | ✅ |
| **C5 阴性对照（满宽）** | `out/stevia-split-v3/now.png`：选回 `English (US)` ⇒ 10 列满宽、键盒 ~101、无分栏 | ✅ |
| **C6 回退** | 设备 `/root/bak-stevia-pre-v3-20261213` sha `66d22dcc…a3e`（= v2）；主机 `out/stevia-split-20261213/phosh-osk-stevia.v2`；发行版原件 `.dpkg-dist` 仍在 | ✅ |
| **C7 构建** | `ninja -C _b-059-rebase -j24` rc=0、0 warning；件 `out/stevia-split-v3/phosh-osk-stevia.v3` sha `fc67b798cdf5…8439`（2 303 480 B），设备在役同 sha | ✅ |
| **C8 静态几何门** | `scripts/check-split-kbd-geometry.py --layout … --src … --measured 240 --selftest` ⇒ PASS，负控制全红 | ✅ |

## 4 未测面 / 边界（诚实）

1. **竖屏触摸语义未真点**：`device-ctl tap` 的 `touch_native` 只标定 `Transform 270`（横屏）；竖屏 `normal` 会直接 rc=1（PITFALLS #895 收口口径）。
   竖屏帧是「横屏选中 split → 旋转到竖屏」后由合成器重排得到；输入链与横屏共用 `locate_key`，本轮只证几何，不证真手指落点。
2. **hint 是长按符号位复用**：数字 1–0 同时成为长按候选；未测长按弹窗在 split 小键上的视觉（与 v2 同一未测面）。
3. **`space` 文案改为已装翻译**：本轮把构建出的 `phosh-osk-stevia.mo`（1043 B，sha `c534ab8f…85a8`）装到 `/usr/share/locale/zh_CN/LC_MESSAGES/`，用户 manager `LANG=zh_CN.UTF-8` ⇒ 实际显示「空格」；`land_v3_zh.png` / `port_v3_zh.png` 为证。回滚删该 `.mo` 即可回到英文。
4. **中央留白**：竖屏 a 行最窄 78 px（14.6 mm）、直行 102 px；若要更宽留白只能继续压键盒（<9 mm，不推荐）。

## 7 独立复核后的订正（verify-worker，2026-12-13 11:3x）

复核矩阵 PASS 35 / FAIL 4 / 未证实 3。四条 FAIL 已逐条处理：

| 复核项 | 原读数 | 订正 |
|---|---|---|
| L0-1 报告缺件 | 复核时 `reports/stevia-split-kbd-v3-20261213.md` 尚未落盘（时序） | 本文件已落盘；补丁 README 指针指向本文件 |
| L0-4 `SHA256SUMS` 缺件 | 未生成 | 已生成 `out/stevia-split-v3/SHA256SUMS`（含 v3 件与 v2 回滚件） |
| L0-9 空格是英文 | `space` | 已装 `.mo`，实测两枚键显示「空格」（`land_v3_zh.png` / `port_v3_zh.png`） |
| L1-7 keybinding 事实错 | 「只有 close 一个」 | L1 报告已改为「38 处 `phoc_add_keybinding`，close 只是其一」 |

复核给的两个「查法坑」已采用：① `journalctl --user -u mobi.phosh.OSK` 在 root 下查不到，改 `su - xuqianhui1001 -c`；② 几何以 journal `Split layout:` 行为准，像素测量作旁证。

## 5 部署 / 回滚

```console
$ scripts/device-ctl put out/stevia-split-v3/phosh-osk-stevia.v3 /tmp/x --mode 755
$ scripts/device-ctl put ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase/po/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo /tmp/zh.mo
$ scripts/device-ctl ssh 'install -m755 /tmp/x /usr/bin/phosh-osk-stevia; install -m644 /tmp/zh.mo /usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# 回滚（v2）：
$ scripts/device-ctl ssh 'cp -a /root/bak-stevia-pre-v3-20261213 /usr/bin/phosh-osk-stevia; rm -f /usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
```

设备侧 `dpkg-divert`（`elden-stevia-059-override`）与 `apt-mark hold phosh-osk-stevia` 仍在位。

## 6 指针

- 补丁：`patches-userland/stevia-split-kbd-20261213/{0001-…v2,0002-…v3}.patch`、`README.md`
- 帧：`out/stevia-split-v3/{land_v3c,port_v3h,now,menu_now}.png`；件：`out/stevia-split-v3/phosh-osk-stevia.v3`
- 前序：`reports/stevia-split-kbd-20261213.md`、`.pi/plans/2026-12-13-横屏分栏键盘草案.md`
- 相关坑：`PITFALLS #895`（触摸坐标标定）、`PITFALLS #904`（phoc 把 uinput 当物理键盘）
