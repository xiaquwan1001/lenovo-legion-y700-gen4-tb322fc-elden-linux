# MR DRAFT — phoc: input popup surfaces (`zwp_input_popup_surface_v2`) —— 最终版（未投递）

> 状态：**MR 备料完成（2026-12-02）**，落盘不投递。投递由父代理逐条裁决。
> 门禁原始输出、缺口清单、CI 口径核对 = `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md`。
> 补丁正文 = 本目录 `0001-*.patch` + `0002-*.patch` + `0003-*.patch`（`git am` 直接承接）。

## 目标仓

- **World/Phosh/phoc**（https://gitlab.gnome.org/World/Phosh/phoc）
- 基线：`main` @ **`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`**（`v0.59.0-8-g5180895`，2026-11-27；
  2026-12-02 `git ls-remote` 复核为最新）
- 关联 issue：**#77**（open，2019-09-20 起）——commit / 描述均写 `Closes: #77`

## 投递前必须补（否则 CI 硬 FAIL / 被 reviewer 挡）

1. **`Signed-off-by:`** —— 三枚 commit 现只有 `Assisted-by:`；上游 `check-commit-log`
   （`ci-fairy check-commits --signed-off-by`）要求 DCO 签字。作者身份由用户核对后填。
2. **`0003` 是 `0002` 的 fixup** —— 同一 MR 内修自己前一枚 commit，上游惯例 squash；
   且 `Fixes: f2ad238` 那个 sha 重放后已不存在（现 `61e0f35`，push 后还会变）。
   要么 squash 成两枚，要么去掉 `Fixes:` tag。
3. **`check-format`（uncrustify，allow_failure）** —— 新增头文件/原型的对齐会被改写；
   在 CI 镜像里跑一次 `./.gitlab-ci/check-style.py -r` 再 `--autosquash` 最省事。

## Commit 1（`17a8d1d`）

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

Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)
Signed-off-by: <由用户核对后填写>
```

## Commit 2（`61e0f35`）

```
output/render: Render input popup surfaces

Render mapped input popups below the overlay layer and include them
in the output's surface iteration (frame callbacks/damage). Prevent
fullscreen view scanout while an input popup is mapped so popups
never disappear.

Assisted-by: claude-sonnet-4-5-20250929 (Anthropic)
Signed-off-by: <由用户核对后填写>
```

## Commit 3（`6704573`）

```
output: Include input popups in the generic surface iteration

phoc_output_for_each_surface() drives frame-done dispatch for all
visible surfaces but forgot the input method popups: popup surfaces
never received frame callbacks, freezing IM clients that draw their
first frame in response to a frame event.

Fixes: f2ad238 (output/render: Render input popup surfaces)
```

> 该枚建议 squash 进 Commit 2 后删除（见上"投递前必须补"#2）。

## MR 描述（最终版，1191 字符 / 11 行）

```text
Closes: #77

phoc never consumes `zwp_input_popup_surface_v2`, so input methods cannot show candidates or long-press menus.

The relay now tracks the surfaces it gets via `new_popup_surface`, places each at the focused text input's cursor rectangle (below it, flipped above and clamped when it does not fit) and answers with `wlr_input_popup_surface_v2_send_text_input_rectangle()`. Popups are rendered with the rest and are part of `phoc_output_for_each_surface()`, so they get frame callbacks and damage; fullscreen scanout is skipped while one is mapped. Placing and compositing another client's surface is the compositor's job — the missing half of the `/* TODO: pass intent, display popup size */` in `input-method-relay.c`.

Shape and lifetime follow `drag-icon.c`: one `PhocInputPopup` per surface, damaged on map/unmap/destroy.

Built with `-Dembed-wlroots=enabled`, `meson test` green except `xwayland`, which needs a real Xwayland. A probe input method shows the global, the popup, a `text_input_rectangle` per commit and destroy on deactivate.

Known gap: only clamped to the output, so caret rectangles outside the surface (terminal scroll offsets) can push popups off screen.
```

> 末行 "Known gap" 如实披露 `archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md` §4 的 G1/G2；
> 若先补了 G1/G2，此行须同步删掉。

## 本地验证（2026-12-02 复跑，数字见报告 §2）

```sh
git am 0001-*.patch 0002-*.patch 0003-*.patch          # 3/3 rc=0，零冲突（基线 5180895）
meson setup _b --cross-file <lane cross.ini> -Dtests=false -Dembed-wlroots=enabled \
  --default-library=static && ninja -C _b src/phoc    # rc=0
file _b/src/phoc                                      # ELF 64-bit … ARM aarch64
readelf -d _b/src/phoc | grep -c NEEDED               # 39，sysroot-trixie 缺 0
readelf -d _b/src/phoc | grep -c wlroots              # 0（静态嵌入）
objdump -T _b/src/phoc | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1   # 2.38
xvfb-run -a meson test -C _b-qemu --print-errorlogs  # 23/24，唯一 FAIL = xwayland（环境）
```

## 行为验收

仍是设备窗待办：`TESTPLAN.md` T0–T8（T0 = 不打补丁的阴性对照）。
本机可先跑的只有 `probe/` 里那个会建 popup 的最小 IM 客户端 + `WAYLAND_DEBUG=1` 抓协议行。
