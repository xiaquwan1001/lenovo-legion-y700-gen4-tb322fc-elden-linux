# U1 — gmobile：新增 `lenovo,elden` 显示面板条目（T29 U1 / T33）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §4.4 + §6（U1）、`archive/20261219-reports-old/gmobile-panel-entry-prep-20261128.md`（素材）、
> `archive/20261219-reports-old/phosh-replies-20261128.md` §2.1（维护者回复后的改写）。
> **状态**：**已提交（不是待投件）**。上游 **`World/Phosh/gmobile` !131**，`opened` / `draft=false`，
> sha `4865aa8de663cd51be06c1e91da7c51de4b5338f`，2 notes，`updated_at 2026-11-28T09:39:36Z`
> （本目录 2026-11-29 现查 GitLab API 复核，见 §6）。
> 志向 = **留档 + review 跟进用**；`mr-draft.md` 记录的是**已提交的正文原文**，不要重发。

## 1. 问题陈述

`border_radius == 0` ⇒ phosh 顶栏不内缩、phoc 不画 cutout 遮罩。根因是 **设备数据缺失，不是 bug**：

- phosh `src/layout-manager.c:239-286` `get_corner_shift()`：`r = gm_display_panel_get_border_radius(panel)/scale`，
  `r ≈ 0` 就 `goto out`（= 不内缩）。
- phoc `cutouts-overlay.c:156-182` 用 `gm_display_panel_get_cutouts(panel)`，无数据则不画。
- gmobile `src/gm-device-info.c:15-22` 注释原文：*“currently we only look at the built-in gresources”* ⇒
  **运行时丢 JSON 无效**，只能重编 `libgmobile` 或上游收录。

本机 compat = `lenovo,elden`；设备侧 `libgmobile0 0.3.1-1` 内置 display-panels **26 条**、上游 `main` **38 条**，
`grep -iE "lenovo|elden|8750"` **零命中**（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §4.4）。

## 2. 现状证据（本仓实测/取证）

| 量 | 值 | 出处 |
|---|---|---|
| compatible | `/sys/firmware/devicetree/base/compatible` = `lenovo,elden\0qcom,sm8750\0` | 设备只读探测 |
| 分辨率 | 1904 × 3040（竖） | `/sys/class/drm/card0-DSI-1/modes` |
| 圆角半径 | **80 px（四角相同）** | 原厂 Android persist dump：`backup/HA2EXB0E-16+512/unique/part-persist.bin` 里 `RoundedCorner{position=TopLeft, radius=80, center=Point(80,80)}` ×4（同一 dump 还有 `1904 x 3040`、`density 640`） |
| 无开孔 | `cutouts: []` | 官方「无开孔」+ cell 侧 `dumpsys window` 的 `mDisplayCutout` 为空 |
| 有效显示区 | 118.6 × 189.4 mm（由 8.8" 对角 + 16:10 推算，误差 <1%） | `archive/20261219-reports-old/gmobile-panel-entry-prep-20261128.md` §2 |
| 键形态（0.3.1 vs main） | 本机 0.3.1 = 标量 `border-radius`；上游 `main` = `corner-radii: [4 值]` | `strings libgmobile.so.0` 对照 `fairphone,fp5.json` |

## 3. 拟改文件与函数

| 文件 | 改动 |
|---|---|
| `data/devices/display-panels/lenovo,elden.json` | **新增**，`corner-radii:[80,80,80,80]`、`x-res 1904`、`y-res 3040`、`width 119`、`height 189`、`cutouts:[]` |
| `data/gmobile.gresources.xml` | **+1 行** `<file preprocess="json-stripblanks">devices/display-panels/lenovo,elden.json</file>` |

草案文本 = `proposed-change.diff`（**未 apply**，仅留档；已提交件在上游分支 `xuqianhui1001/gmobile:lenovo-elden-panel`）。
本机侧对应件（不可改，只引用）：`patches-userland/gmobile-elden-20261128/{lenovo,elden.json,lenovo,elden.upstream.json}`。

## 4. 风险与兼容性

- **视觉回归面**：80 px @ scale 3.0 = **26.7 逻辑 px** ≥ 顶栏自带 9 px 最小 padding ⇒ 顶栏图标位置**看起来不变**，只影响四角内缩计算（这条已在 !131 的回帖 note `2949022` 里给上游）。
- 若实物圆角与 80 px 不符（原厂 dump 与物理遮罩不一致），只需改一个数值，不影响结构。
- `corner-radii` vs `border-radius` 的**键名分代**：提交的是 `main` 形态；Debian trixie 打包的 0.3.1 不认 ⇒ 本机走 `patches-userland/` 那条下游重编路（T34）。
- 无 ABI/协议变化；gresource 增一条记录，`libgmobile.so` 体积 +约 200 B。

## 5. 验收判据（可复核命令）

```sh
# 上游侧（结构合法 + 被 catalog 收进）
curl -sS --noproxy '*' "https://gitlab.gnome.org/api/v4/projects/22559/repository/files/data%2Fdevices%2Fdisplay-panels%2Flenovo%2Celden.json/raw?ref=lenovo-elden-panel"
# 本机侧（重编 libgmobile 后，见 archive/20261219-reports-old/gmobile-t34-build-deploy-20261128.md）
ssh elden 'gresource list /usr/lib/aarch64-linux-gnu/libgmobile.so.0 | grep -i "lenovo,elden"'
ssh elden 'gsettings get sm.puri.phosh shell-layout'      # 需 = 'device' 才会走 get_corner_shift
ssh elden 'journalctl -b --user -u phosh | grep -i "border.radius\|corner"'
```

生效判据 = 重编件里能 `gresource extract` 出该 JSON，且顶栏四角内缩（**需人目视**，见 §7）。

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**不重复**。上游 gmobile `data/devices/display-panels/` 现有 38 条 **无 `lenovo,elden`**；同目录无 sm8750/legion 件。
唯一相邻件 = **!129**（Motorola Moto G10 面板，已 merged 2026-10-26）—— 那是**提交形态的样板**，不是重复。

### Q2 — 是否上游已在做（in-flight）

**没有别人在做这台设备**。`!131` 是**我们自己的** MR（作者 `xuqianhui1001`），
维护者 Guido 已回复（`2026-11-28T08:43Z`，见 `archive/20261219-reports-old/phosh-replies-20261128.md` §1）：
「Is this AI generated? … Please compare your MR to what others in the same area do and adjust commit message and MR description accordingly」
⇒ 已按该口径改 commit（`display-panels:` → `data:`、补 `Signed-off-by`/`Assisted-by`/`Part-of`、描述压到 3 行，新 sha `4865aa8`）并回帖 `2949022`。
**现状态 = 等 review**，无我方新动作。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**必须进 gmobile**，不是 phosh/phoc/wlroots：
① 数据由 gmobile 的 gresource 提供（`gm-device-info.c:15-22`）；
② phosh 只消费 `border_radius`/`cutouts`，phoc 只消费 `cutouts` —— 改它们只是把同一份数据复制两份；
③ 不进 Wayland 协议（纯设备静态数据）。
下游替代（`patches-userland/` 重编 libgmobile）**只作本机应急**，不是上游形态。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**已投、形态正确、无需重做**。剩余动作只有 review 跟进（T37 / D10 常设 lane）：
若有 review 要求补截图，用设备现拍（`grim`）——**注意**：`grim`/`screencap` 的四角永远是方的（软件帧缓冲不含物理遮罩），
所以「圆角是否真顶到」只能用顶栏图标内缩来看，这一点要在回复里先说清，别让对方拿截图判圆角。

## 7. 残留 / 未证实

| # | 项 | 状态 |
|---|---|---|
| R1 | 80 px 是**原厂 WindowManager 自报值**，未与实物尺量交叉验证 | 未证实（不足以阻塞；数值可改） |
| R2 | 真实生效需重编 `libgmobile` + 一次会话重启 ⇒ 本轮未上机复验顶栏内缩 | 未做（需设备窗） |
| R3 | `width/height`（119/189 mm）是 8.8" 16:10 推算值，非 CAD 真值 | 未证实（不影响圆角功能） |
| R4 | MR 标题仍为 `display-panels: Add Lenovo Legion Y700 Gen4`（commit 已改 `data:`） | 已被维护者点过；**是否改标题需用户/父代理裁决**（改标题会动 MR 元数据，属外发动作） |

## 8. 复现（只读）

```sh
# 上游现态（2026-11-29 本 lane 现查；单件端点会 406，用列表端点）
curl -sS --noproxy '*' "https://gitlab.gnome.org/api/v4/projects/22559/merge_requests?state=all&per_page=20&order_by=updated_at" \
  | python3 -c 'import json,sys; [print(m["iid"],m["state"],m["draft"],m["updated_at"],m["sha"][:8],m["title"]) for m in json.load(sys.stdin) if m["iid"] in (129,131)]'
# 设备侧（只读）
ssh elden 'cat /sys/firmware/devicetree/base/compatible | tr "\0" "\n"; gsettings get sm.puri.phosh shell-layout'
```
