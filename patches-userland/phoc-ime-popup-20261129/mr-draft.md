# MR DRAFT — phoc: implement zwp_input_popup_surface_v2（只落盘，不投递）

> 状态：草稿。**投递由父代理逐条裁决**；本文件只是底稿。
> 补丁正文 = 本目录 `0001-*.patch` + `0002-*.patch`（`git am` 可直接承接）。

## 目标仓

- **World/Phosh/phoc**（https://gitlab.gnome.org/World/Phosh/phoc）
- 基线分支：`main` @ `v0.59.0-9-g4931414`（2026-11-29 复核为 !829 同代）
- 关联 issue：**#77**（open，2019-09-20 起）——commit message 与 MR 描述均应写
  `Closes: #77`

## Commit 1

```
input-method: Add support for input popup surfaces

phoc does not implement zwp_input_popup_surface_v2 (issue #77, open
since 2019-09-20), so popup surfaces requested by input methods
(candidate word lists, long-press menus) are never created and never
shown.

Track the input method's popup surfaces, position them near the
text-input cursor rectangle (clamped to the output of the focused
view) and forward the text-input rectangle back to the input method
as required by the protocol.

Closes: #77
Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)
Signed-off-by: <由用户核对后填写>
```

## Commit 2

```
output/render: Render input popup surfaces

Render mapped input popups below the overlay layer and include them
in the output's surface iteration (frame callbacks/damage). Prevent
fullscreen view scanout while an input popup is mapped so popups
never disappear.

Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)
Signed-off-by: <由用户核对后填写>
```

## MR 描述（三段）

**1. 问题**：`zwp_input_popup_surface_v2` 的 XML phoc 自带
（`protocols/input-method-unstable-v2.xml`），wlroots 0.20 也已暴露
`new_popup_surface` 信号与
`wlr_input_popup_surface_v2_send_text_input_rectangle()`，但 phoc 从不消费
`new_popup_surface`（上游 main grep 0 命中），`relay_send_im_done()` 里至今挂着
`TODO: pass intent, display popup size`。结果：任何创建 popup 的输入方法
（候选词条、长按菜单）在 phoc 下什么都不显示。

**2. 方案**：commit 1 在 `PhocInputMethodRelay` 挂 popup 链表并监听
`new_popup_surface`/`commit`/`map`/`unmap`/`destroy`，新增 `src/input-popup.c`
（结构仿 `drag-icon.c`）负责定位：以 focused text-input 的
`cursor_rectangle`（经 root surface → view 的 layout 坐标）为锚，默认放光标
下方，越输出边界时翻转/夹取，并按协议把 `text_input_rectangle`（相对 popup
原点）回发给 IM。commit 2 把 mapped popup 纳入 output 的 surface 迭代与渲染
（overlay 层之前），并在 fullscreen scanout 检查中排除有 mapped popup 的情形。

**3. 范围与后续**：这是最小可用实现——不做视觉打磨（边距、缩放、动画），
不处理 popup 与锁屏/layer-shell 的组合场景（设计上 popup 渲染在 overlay 之前，
与 OSK 提层讨论解耦）。后续可基于同一 listener 集做位置策略打磨。

## 本地验证命令 + 期望输出

```sh
# 1. 干净承接（pristine v0.59.0-9 worktree）
git am /path/to/000{1,2}-*.patch        # 期望：无冲突，两 commit 落地
# 等价：patch -p1 --fuzz=0 < 0001-*.patch 等   # 期望：无 .rej/.orig

# 2. 交叉编（静态嵌入 wlroots 0.20.2）
meson setup _b --cross-file <cross.ini> -Dtests=false -Dembed-wlroots=enabled \
  --default-library=static && ninja -C _b src/phoc
# 期望：rc=0

# 3. 产物检查
file _b/src/phoc
# 期望：ELF 64-bit LSB pie executable, ARM aarch64 ...
readelf -d _b/src/phoc | grep -c NEEDED          # 39（本机 sysroot 全有，缺失 0）
readelf -d _b/src/phoc | grep wlroots            # 期望：无输出（静态嵌入）
objdump -T _b/src/phoc | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1
# 期望：GLIBC_2.38（≤2.41）

# 4. 行为冒烟（设备窗，见 TESTPLAN.md T0–T7）
WAYLAND_DEBUG=1 <im-client> 2>&1 | grep -E 'zwp_input_popup_surface_v2|text_input_rectangle'
# 期望：global/bind/configure/text_input_rectangle 事件齐全；deactivate 后 destroy
```

2026-11-29 本机实测：1–3 全过（数字见 README.md §③）。
