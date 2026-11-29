# SENT — stevia keypad backspace 上游实发记录

- 上游仓库现名：**`World/Phosh/stevia`**（id 19269；`phosh-osk-stevia` 已改名，旧路径 404，`glab issue list` 现查）
- glab 账号：`xiaquwan1001`（gitlab.com token）；fork = `xuqianhui1001/stevia`
- 实发时间戳：**2026-11-29T05:54:38Z**（issue）/ **2026-11-29T05:55:04Z**（MR）

## Issue

- **URL: https://gitlab.gnome.org/World/Phosh/stevia/-/issues/127**（#127）
- 标题：`Keypad backspace types "KEY_BACKSPACE" as text when an input method is active`
- 原文：`/tmp/stevia-up/issue-body.md` 已随发（内容 = README 判据 + 复现 + pos-keypad.c:109 / pos-input-surface.c:826-832 源码引用 + 建议 diff + AI 披露行）

## MR

- **URL: https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/344**（!344）
- 分支：`xuqianhui1001/stevia:keypad-backspace-delete-surrounding` → `World/Phosh/stevia:main`（基线 `d78b8f3`）
- 提交：`2620a21 pos-input-surface: Don't submit "KEY_BACKSPACE" as text from the keypad`（`Closes: …/issues/127`，正文含 AI 披露）
- diff = +8/−2，与目录内 0001 补丁逐字节同源（git apply 生成）

## 报备核查

- 仓库无 issue 模板（`.gitlab/issue_templates` 404）、CONTRIBUTING.md 无「先讨论」要求 ⇒ issue + MR 同发，未绕过任何流程。
- 三件前提：① AI 披露行在 issue 与 MR 正文/提交说明均带；② 每条论断附源码文件:行号 + 复现步骤；③ 首投无 review 需回应，后续 review 到达后逐条回。
- 门禁：`git apply --check` rc=0（对 `build/sync-stevia-20261129` = v0.59.0 `810aba7`）；`ninja -C _b-cross` rc=0（aarch64 交叉，4 target 全绿）；源树未留痕（`git status --porcelain` tracked 全空）。

## v2（2026-11-29T06:0xZ，CI 红后修）

- **触发**：用户转来 GitLab 通知「Failed pipeline for keypad-backspace-delete-surrounding | 2620a215」。
- **真因**：`style-checks / sanity` 跑 `ci-fairy check-commits --signed-off-by`，报
  `1. Missing "Signed-off-by: author information"`（首版只有补丁正文 + `Closes:`）。
  其余 8 个 job 全 success；API `detailed_merge_status=mergeable` 与 CI 红互不影响。
  ⇒ 登记 `PITFALLS #775`（本机 SENT 门原来没查 DCO trailer）。
- **同轮改设计**：v1 的 `delete_surrounding_text(1, 0, TRUE)` 长度以字节计（CJK 会删半字）
  ⇒ 改为走共用提交路径 `pos_input_surface_submit_symbol()`（见 README「修法 v2」）。
- **新提交**：`32d3f31 pos-input-surface: Don't submit "KEY_BACKSPACE" as text from the keypad`
  （+ `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` + `Assisted-by: pi coding agent (LLM)`），
  `git push --force-with-lease` 已推（`2620a21...32d3f31`），MR 描述同步改（含「第一版为何改」一段）。
- **本机门禁**：`git apply --check` rc=0（对 v0.59.0 树）/ `ninja -C _b-cross` rc=0（4 target）/
  临时 apply 后 `git checkout -- src/pos-input-surface.c` 恢复，tracked 变更 0。
- **缺口补记**：SENT 门从此加一条 `git log -1 --format=%B | grep -q '^Signed-off-by: '`。
