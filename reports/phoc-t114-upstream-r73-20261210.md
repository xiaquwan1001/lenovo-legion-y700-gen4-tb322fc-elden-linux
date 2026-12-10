# T114 上游化成品包（第七十三轮 lane c，2026-12-10）

> 本轮不外发。产物全在本地仓内，不触发 GitLab 任何 endpoint。

## 0 结论

补丁形状可投：单枚 phoc MR（+91/−3），msg-style 无红，`git apply --check` 对 v0.59.0 干净树 rc=0。
投递形态 = 先 issue 再 MR。phosh/phoc 面回帖口径待 H25 裁定，本轮不外发。

## 1 补丁内容与为何是上游形状

补丁：`0001-input-method-Activate-on-tap-not-on-touch-down.patch`（191 行含 diff）

- 新增 `phoc_input_method_relay_im_activate()`（relay.c +30），守卫复用已有 `is_enabled()`
- cursor.c 鼠标路径：`press_button()` 在 `WLR_BUTTON_PRESSED` 上 activate（+6）
- cursor.c 触摸路径：`handle_touch_down()` 记录 (touch_id, lx, ly, time_msec)（+9）；
  `handle_touch_up()` 判「Δ² ≤ 10² 逻辑 px 且 Δt ≤ 400 ms」才 activate（+18）
- `send_touch_up()` 前提前取 surface 避免 UAF（+1）

上游形状依据：
1. 单提交，commit message 3 段 14 行（≤20 硬线内）；
2. 全用 0.59.0 已有符号（`is_enabled`、`activate_osk`、`relay_get_focused_text_input`）；
3. 不复用 `PhocGesture`（无 tap/press 派生类，TODO 注释指 layer-shell 按压）；
4. `activate_osk()` 对外语义不变；
5. 不提机型、无 `This patch`、无判红词。

## 2 门禁读数

| 门 | 命令 | 结果 |
|---|---|---|
| msg-style-check.py | `python3 scripts/msg-style-check.py …/0001-*.patch` | rc=2 (WARN only) |
| git apply --check | `cd out/phoc-t114-upstream-r73/tree && git apply --check …` | rc=0 PASS |
| 编译门 | `gcc -fsyntax-only src/cursor.c`（临时 apply 后） | **SKIP**: 缺 phoc-config.h (meson 生成) + wlroots-dev 头文件 |
| 遗红验证 | 改坏 @@ hunk header ⇒ apply rc≠0 | PASS |
| check-r73.sh | PASS=10 FAIL=0 SKIP=1 | PASS |
| gate.sh --lane c | PASS=13 FAIL=0 SKIP=0 | **FAIL=0** |

RESULT: PASS（编译 SKIP 因缺交叉构建依赖，诚实标注）

## 3 issue/MR 正文要点

- **issue-body.md**（27 行）：现象→根因（relay.c:268 + cursor.c touch_down）→ 三路径(A/B/C)→引用 #409 #430。含 AI 披露。
- **mr-body.md**（28 行）：根因+方案+Rejected(B 案真缺口=IM→client 无隐藏事件)+测试步骤。含 AI 披露。
- **SEND-PLAN.md**（42 行）：三步投递+前置门表+H25 待裁声明。

## 4 下一手

H25 裁定后：取真机 Visible busctl 读数→补进 MR To test→跑完整编译（需 chroot 或宿主 wlroots-dev）→提 issue。

## 5 L0 独立复核（2026-12-10 14:5x，不采信 lane 自报）

| 项 | 读数 | 命令/出处 |
|---|---|---|
| 干净基线真实性 | 三个被改文件与上游 **`World/Phosh/phoc` tag `v0.59.0` 逐字节相同**（`cursor.c` 67161 B / `input-method-relay.c` 20024 B / `.h` 1963 B，`diff` = SAME） | GitLab API `repository/files/.../raw?ref=v0.59.0` vs `out/phoc-t114-upstream-r73/tree/` |
| 补丁可应用 | `patch -p1 --dry-run` 三文件全过；`git apply --check` 亦过 | 已复跑 |
| 引用的 issue 真实存在 | phoc `#409` = «OSK unfolds too often in chromium»（opened）、`#430` = «text-input protocol 3.2 support»（opened） | GitLab API `World/Phosh/phoc/issues/{409,430}` |
| 查重（同修法 MR） | phoc opened/closed/merged 三态里**无**同修法：仅 2019 `!78 Osk position`、2022 `!379/!81`（layer/elevate）、2023 `!488 text-input: Elevate OSK…` | API `merge_requests?state={opened,closed,merged}&search=OSK` |
| 编译（阴性对照 + 正向） | ① chroot 整树构建对 **未打补丁的上游树同样失败**在同一处（`input-method-relay.c:437 ./440`：`text_input->events.show_input_panel/hide_input_panel` 不存在 ⇒ **环境 wlroots 头版本偏旧**，不是补丁引入）；② 用 chroot 的真实编译命令（`QEMU_LD_PREFIX=/opt/elden/arm64-sid` 在宿主跑 aarch64 `cc`）单编：**patched `cursor.c` rc=0 出 `.o`**，pristine `cursor.c` 同样 rc=0 | `/tmp/patched-cmd.sh`（命令由 `compile_commands.json` 改写）、`out/phoc-t114-upstream-r73/{build-verify.log,build-control.log}` |
| 结论 | 补丁**不引入编译错误**（新增逻辑所在的 `cursor.c` 实编通过）；`relay.c` 的新增函数在本环境量不到，原因是环境缺 wlroots 3.2 面头文件，**与补丁无关**（pristine 同点失败）。该逻辑已在 r72 上机验证（`reports/phoc-t114-tap-r72-20261210.md`） | 两条日志 + `/tmp/patched-*.o` |
