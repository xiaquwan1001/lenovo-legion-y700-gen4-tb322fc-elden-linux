# phoc-ime-popup-20261129 — phoc `zwp_input_popup_surface_v2` 最小实现（T28 P2）

> 状态：**主机侧补丁系列 + 交叉编 PASS（2026-11-29）**；**2026-12-02 rebase 到上游 main `5180895`、门禁复跑 PASS**；未上机、未投递。
> 目标树 = **phoc 上游 main `51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`**（`v0.59.0-8-g5180895`，2026-11-27）。
> 旧注记的 `v0.59.0-9-g4931414` 里 `4931414` 是**本地** edge-swipe commit（非上游），已弃用为基线。
> 门禁原始输出 / 缺口清单 / 上游 CI 口径核对 = `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md`。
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

| 判据 | 结果（2026-12-02 于基线 `5180895` 复跑） |
|---|---|
| 逐枚 `git am` 到 `5180895` | **3/3 rc=0**，零冲突（旧基线多出的本地 edge-swipe commit 不碰本系列文件） |
| 交叉编（wlroots 0.20.2 静态嵌入，lane 环境） | `ninja src/phoc` rc=0（559/559） |
| 产物 `file` | ELF 64-bit **aarch64** pie，动态链接，8,766,928 B，`sha256=a8522b26…a86227` |
| NEEDED 缺失数（对 sysroot-trixie-arm64） | **0**（39 项全有；无 `libwlroots*.so` = 静态嵌入 ✓） |
| 最高 GLIBC 符号版本 | **2.38** ≤ 2.41（trixie 在机）✓ |
| `meson test`（qemu-aarch64 + xvfb，CI 同款开关） | **23/24 OK**；唯一 FAIL = `phoc:xwayland`（qemu 里起不了 aarch64 Xwayland，环境） |

## 补丁清单（按序应用）

| # | 文件 | 动点 | 上游状态 |
|---|---|---|---|
| 1 | `0001-input-method-Add-support-for-input-popup-surfaces.patch` | 新文件 `src/input-popup.{c,h}`（仿 `drag-icon.c`）：消费 `new_popup_surface`、按 focused text-input 的 `cursor_rectangle` 定位（夹在输出内、越界翻转）、回发 `text_input_rectangle`；relay 挂 popup 链表 + `new_popup_surface`/destroy 监听；`relay_send_im_done` 的 TODO 兑现一半 | 无（phoc#77 无人认领） |
| 2 | `0002-output-render-Render-input-popup-surfaces.patch` | `output.c` 新增 `phoc_output_input_popups_for_each_surface`（damage 迭代）+ fullscreen scanout 时有 mapped popup 则禁用；`render.c` 在 overlay 层前渲染 popup | 无 |
| 3 | `0003-output-Include-input-popups-in-the-generic-surface-i.patch` | **补 0002 的缺口**：`phoc_output_for_each_surface()`（frame-done 分发，`output.c`）漏了 input popups ⇒ 等 frame callback 再首绘的 IM（Squeekboard 类）永不首绘。2 行：在 drag-icons 之后加 `phoc_output_input_popups_for_each_surface()` | 无 |

> 0003 的来源与实证：`archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md` §1.5/§2.1（补丁 dry-run rc=0、ninja 560/560、产物 sha256 与 max GLIBC 见该报告）。
> 2026-12-02 按新基线 `5180895` 重放后 `git format-patch` 重生成（同名覆盖），commit 变为
> `17a8d1d` / `61e0f35` / `6704573`；**hunk 内容与 11-29 版逐字节相同**，只有 `index`/`From:` 行随基线变。
> 若父代理采纳 squash 0003→0002，本表第 3 行将并入第 2 行。

两份头均带 `Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)`；**无
`Signed-off-by`**（作者由用户核对后加）。

## 复现（主机侧）

```sh
cd /home/xuqianhui/y700-elden
git -C build/phoc-mr-20261128 worktree add --detach /tmp/phoc-rb-5180895 5180895
cd /tmp/phoc-rb-5180895
git am /home/xuqianhui/y700-elden/patches-userland/phoc-ime-popup-20261129/000{1,2,3}-*.patch
meson setup _b-popup --cross-file /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
ninja -C _b-popup src/phoc
```

（`embed-wlroots=enabled` 需要 `subprojects/wlroots-0.20.x` 等子项目；从既有 lane 树
`build/phoc-mr-20261128/subprojects` 用 `tar` 复制过去即可，`cp -a` 会因 `.git` 对象权限失败。
`meson test` 跑法（qemu-aarch64 wrapper + xvfb）见 `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md` §6。）

注意：本 lane 复用 `build/sync-phoc-20261129` lane 环境（wlroots 0.20.2 静态、
wayland-protocols 1.50 enum 头、pixman 0.46.2、Xwayland 24.1.9）。曾把 1.50
协议 enum 头与 sid xkbcommon 1.13.1 头补进 `out/sysroot-sid-arm64`（原值备份在
`usr/include/.ime-popup-bak-20261129/` 与 `out/sysroot-trixie-arm64.dirty-20261129`）。

## 范围与不做

- **已知未处理缺口**（均只登记、未改代码）：0 宽 caret rect 已隐式兜底（不需改）；surface 局部/
  含滚动偏移的坐标未按 focused surface 收敛（G1）；翻转后未再夹 output 底（G2）；
  另有 `-Wredundant-decls` 双声明、缺 `Signed-off-by`、0003 的 `Fixes:` sha 失效、
  `check-format` 改写建议 —— 逐条最小改法见 `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md` §4；
- **不做**视觉打磨（翻转边界微调、缩放、动画）——P2 后续；
- **不声称修 fcitx5 候选窗**（fcitx5 waylandim 不消费 popup；MR 口径 = 协议完整性 +
  与 sway/Hyprland 对齐 + 关 #77）；
- popup 与锁屏/layer-shell 的冲突未实测（TESTPLAN 有覆盖项，待设备窗）。
