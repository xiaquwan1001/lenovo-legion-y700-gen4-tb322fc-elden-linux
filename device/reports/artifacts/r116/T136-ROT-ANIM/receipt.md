# T136-ROT-ANIM（r116 lane D）回执

## 结论（PASS / FAIL / 未证实）

**PASS（调研目标达成；根因判词为"最可能"，非日志直证闭环）**

1. **根因判词（最可能）**：WIP 0004 上机二进制 `phoc-r113-rotation`（sha256 `f21c02a3…`）在 2026-12-15 22:11:15/16 旋转后触发 `msm_dpu` hangcheck（首个 `[ 6177.79]` ≈ 22:11:54）→ `recover_worker ... offending task: phoc`（6190.27，约 22:12:07）→ `GPU reset (guilty)`（22:12:27），恢复循环持续到 22:12:54 后仍在刷。**唯一变量对照**：同机 freeze 档（0001–0003，`8e8b7219…`）7 次旋转 0 recover/0 timeout/0 core；WIP 档独有的"离屏 LINEAR dmabuf 快照 + 原生 GL（`glTexImage2D`/`glCopyTexSubImage2D`/自写 shader）+ `glFlush` 后立即 `wlr_buffer_drop` 同步销毁 EGLImage/GL 对象"路径（WIP 源码 `src/output.c:702-808`、`:928-984`，见 `/opt/elden/arm64-sid/build-t136-rotation-anim/src/src/output.c`）为最可能触发源。**未证实项**：日志片段无 `gpu fault`/GMU OOB 行（`dmesg | grep … | tail -20` 被 hangcheck 刷满），无 hangrd/crashstate。
2. **上游现查**：phoc 已含 MR !619（layout transaction + shield，0.59 NEWS），**无旧帧动画**；phoc main 0.59 后无旋转动画提交；phoc #209 仍 open；wlroots 0.20.2 无旋转过渡 API 且 renderer v6 删了矩阵接口（任意角连续旋转纯 render_pass 不可表达）；`wlr_scene_node_snapshot()` 仅 open MR !4558；phosh 无。**无可直接 cherry-pick 的上游实现**。
3. **方案/草案已出**：纯 wlroots render_pass 快照（`wlr_allocator_create_buffer`（primary 格式优先）+ `phoc_renderer_render_output` + `wlr_texture_from_buffer`）+ 交叉淡出/缩放收拢（`wlr_render_pass_add_texture`），零原生 GL、零 `glCopy`；补丁 `patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch`（+293 行，`git apply --check` rc=0，aarch64 `-fsyntax-only` rc=0）。**未构建、未上机、未部署、未 push**；零设备写。
4. **社区参考许可**：`alex-kish/begonia-droidian` 0001–0005（+ broken-0002.disabled）**仓内无 LICENSE**（GitHub API `license: null`），phoc 源码为 **GPL-3.0-or-later**，按同源处理（更正 r113 README 的 "Apache/GPL" 表述）。

## 产物

- `reports/t136-rot-anim-r116-20261216.md`（主报告）
- `patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch`（sha256 `8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488`）
- `patches-userland/phoc-rotation-anim-r116-20261216/README.md`
- `out/t136-rot-anim-r116-20261216/logs/r113-lockup-evidence.txt`（dmesg/journal 原文摘录）
- `out/t136-rot-anim-r116-20261216/logs/git-apply-check.log`、`syntax-check.log`、`sha256.txt`
- `out/t136-rot-anim-r116-20261216/test-rotation-anim.sh`（真机验证脚本草案，未执行）
- `reports/artifacts/r116/T136-ROT-ANIM/receipt.md`（本回执）
- 本 lane 研究简报另落：`.pi/sessions/subagent-artifacts/outputs/ad6f6d82-e570-4fd2-97ab-4ebe8c1ae0d3/research.md`

## 关键数字

- 上机事故时间线：旋转 22:11:15/16 → 3 s layout timeout 22:11:21 → 首个 hangcheck `[ 6177.79]`≈22:11:54（旋转后 ~39 s）→ `recover_worker offending task: phoc` `[ 6190.27]`≈22:12:07 → `GPU reset (guilty)` 22:12:27 → `hangcheck recover!` `[ 6236.35]`≈22:12:54；hangcheck 计数 6177→6234 共 12+ 次（每 ~4 s）。
- WIP 源码定位：`src/output.c:755-758`（LINEAR ARGB8888 离屏 buffer）、`:764`+`:770`（pass 内 shader ensure）、`:776-788`（glGenTextures/glTexImage2D 1904×3040）、`:790`（damage 用 buffer 坐标）、`:800-802`（glCopyTexSubImage2D）、`:804-806`（submit 后立刻 wlr_buffer_drop）、`:702-733`（自定义 shader 直画）、`:928-984`（phase2 快照+绘制+commit）。
- 补丁：`+293` 行（仅 `src/output.c`），文件 sha256 `8a6d85a1…`；`git apply --check` rc=**0**；`-fsyntax-only` rc=**0**（1 条既有头文件告警）。
- 两个在役/事故二进制 sha256：freeze `8e8b72197b32d3ac…`（安全在役）、WIP `f21c02a309570667…`（事故）。
- 设备动作 = **0**（零 ssh/零写入/零部署）；`git commit`/push = 0。

## 复现

```sh
cd /home/xuqianhui/y700-elden
# 1) 补丁可打性（基座 = r96 + r113 0001..0003，即 /tmp/t136-phoc-src @ 5f666ae5）
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch
# 2) 语法门（见 out/t136-rot-anim-r116-20261216/logs/syntax-check.log 内的 aarch64-linux-gnu-gcc --sysroot=/opt/elden/arm64-sid 命令，rc=0）
# 3) 证据重放（只读）
grep -n "hangcheck_handler\|offending task: phoc\|GPU reset (guilty)\|Timeout (3000ms)" \
  out/t136-rot-anim-r116-20261216/logs/r113-lockup-evidence.txt
# 4) WIP 源码行号（只读）
sed -n '736,808p;902,991p' /opt/elden/arm64-sid/build-t136-rotation-anim/src/src/output.c
```
