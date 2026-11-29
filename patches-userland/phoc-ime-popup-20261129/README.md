# phoc-ime-popup-20261129 — phoc `zwp_input_popup_surface_v2` 最小实现（T28 P2）

> 状态：**主机侧补丁系列 + 交叉编 PASS（2026-11-29）**；未上机、未投递。
> 目标树 = **phoc 上游 main `v0.59.0-9-g4931414`**（本仓验证树 `build/phoc-mr-20261128`）。
> 本目录只含补丁与说明；不 commit 主仓、不改 `TASKS/**`。

## 三问门

### ① 上游是否缺这个能力（证据）

**缺。** 证据链：

- 上游 main（`v0.59.0-9`，!829 同代）`grep -rn new_popup_surface src/` = **0 命中**
  （2026-11-29 本 lane 复核）；
- `src/input-method-relay.c` 仍挂着 `/* TODO: pass intent, display popup size */`；
- phoc **issue #77**（`zwp_input_popup_surface_v2` 支持）open 自 2019-09-20、
  0 notes（https://gitlab.gnome.org/World/Phosh/phoc/-/issues/77）——7 年零动作；
- 协议 XML phoc 自带（`protocols/input-method-unstable-v2.xml`），wlroots 0.20.2
  已提供 `new_popup_surface` 信号与
  `wlr_input_popup_surface_v2_send_text_input_rectangle()`——phoc 只差消费端。
- 对照：sway（`sway/input/text_input.c` constrain_popup）、Hyprland 均已实现同类 popup 定位。

### ② 为什么必须在 phoc 而非 phosh / 客户端

`zwp_input_popup_surface_v2` 是**合成器侧**协议：popup surface 由 IM 客户端创建，
但**创建入口（global 广播 + `new_popup_surface` 事件消费）、定位（相对活跃文本输入的
cursor rectangle）、映射与合成（渲染进 output 场景）全部是合成器职责**。phosh 是
Wayland 客户端（壳），既不实现 input-method 协议的服务端，也无法把别的客户端的
surface 合成到屏幕；squeekboard/fcitx5 是 IM 侧，只能创建 popup，落在哪里由
合成器说了算。所以唯一能补缺口的层 = phoc。

### ③ 本机验收判据（已全部满足）

| 判据 | 结果 |
|---|---|
| 逐份补丁对 pristine `v0.59.0-9` 过 `patch -p1 --fuzz=0 --dry-run` | 2/2 CLEAN |
| `git am` 序列承接 | 2/2 成功（worktree 实测，无冲突无 fallback） |
| 交叉编（wlroots 0.20.2 静态嵌入，lane 环境） | `ninja src/phoc` rc=0 |
| 产物 `file` | ELF 64-bit **aarch64** pie，动态链接 |
| NEEDED 缺失数（对 sysroot-sid/trixie） | **0**（39 项全有；无 `libwlroots*.so` = 静态嵌入 ✓） |
| 最高 GLIBC 符号版本 | **2.38** ≤ 2.41（trixie 在机）✓ |
| 体积 | 8,799,112 B（未 strip，含 debug_info；strip 后同量级 0.59 基线） |

## 补丁清单（按序应用）

| # | 文件 | 动点 | 上游状态 |
|---|---|---|---|
| 1 | `0001-input-method-Add-support-for-input-popup-surfaces.patch` | 新文件 `src/input-popup.{c,h}`（仿 `drag-icon.c`）：消费 `new_popup_surface`、按 focused text-input 的 `cursor_rectangle` 定位（夹在输出内、越界翻转）、回发 `text_input_rectangle`；relay 挂 popup 链表 + `new_popup_surface`/destroy 监听；`relay_send_im_done` 的 TODO 兑现一半 | 无（phoc#77 无人认领） |
| 2 | `0002-output-render-Render-input-popup-surfaces.patch` | `output.c` 新增 `phoc_output_input_popups_for_each_surface`（damage 迭代）+ fullscreen scanout 时有 mapped popup 则禁用；`render.c` 在 overlay 层前渲染 popup | 无 |
| 3 | `0003-output-Include-input-popups-in-the-generic-surface-i.patch` | **补 0002 的缺口**：`phoc_output_for_each_surface()`（frame-done 分发，`output.c`）漏了 input popups ⇒ 等 frame callback 再首绘的 IM（Squeekboard 类）永不首绘。2 行：在 drag-icons 之后加 `phoc_output_input_popups_for_each_surface()` | 无 |

> 0003 的来源与实证：`reports/phoc-ime-popup-visible-20261129.md` §1.5/§2.1（补丁 dry-run rc=0、ninja 560/560、产物 sha256 与 max GLIBC 见该报告）。

两份头均带 `Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)`；**无
`Signed-off-by`**（作者由用户核对后加）。

## 复现（主机侧）

```sh
cd /home/xuqianhui/y700-elden
git -C build/phoc-mr-20261128 worktree add /tmp/phoc-pristine 4931414
cd /tmp/phoc-pristine
git am ../../patches-userland/phoc-ime-popup-20261129/*.patch   # 或 patch -p1 --fuzz=0
meson setup _b-popup --cross-file ../../build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
ninja -C _b-popup src/phoc
```

注意：本 lane 复用 `build/sync-phoc-20261129` lane 环境（wlroots 0.20.2 静态、
wayland-protocols 1.50 enum 头、pixman 0.46.2、Xwayland 24.1.9）。曾把 1.50
协议 enum 头与 sid xkbcommon 1.13.1 头补进 `out/sysroot-sid-arm64`（原值备份在
`usr/include/.ime-popup-bak-20261129/` 与 `out/sysroot-trixie-arm64.dirty-20261129`）。

## 范围与不做

- **不做**视觉打磨（翻转边界微调、缩放、动画）——P2 后续；
- **不声称修 fcitx5 候选窗**（fcitx5 waylandim 不消费 popup；MR 口径 = 协议完整性 +
  与 sway/Hyprland 对齐 + 关 #77）；
- popup 与锁屏/layer-shell 的冲突未实测（TESTPLAN 有覆盖项，待设备窗）。
