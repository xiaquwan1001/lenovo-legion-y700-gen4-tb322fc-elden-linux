# 01 — `libandroid`：两枚缺失的输入访问器（ATL MR，备好待发）

产物：`0001-libandroid-add-AKeyEvent_getAction.patch`、`0002-libandroid-add-AInputEvent_getDeviceId.patch`（基于上游 pin `b87f0455f`，`git apply --check` 绿）、`mr.md`（可粘贴描述）。

## 三问门

1. **落点为什么是这里**：缺的是 `libandroid.so` 的导出符号（`src/libandroid/input.c`），该文件在 ATL 仓，
   不在 `bionic_translation`（那里只是 `linker/linker.c:1824/:1828` 的解析规则）。所以目标 = `android_translation_layer`。
   （`T109.md` 初版台账把这两条写成「bionic_translation MR」= **口径错误，已在本轮改正**。）
2. **为什么现在提**：这是上游缺 API 型的硬缺，不是本地偏好；`nm -D` 证明上游 test APK 的 `libgame.so`
   就 `U` 这两枚；上游 master（2026-12-06 现查）`src/libandroid/input.c` 仍没有它们（`grep` 只命中 `AKeyEvent_getKeyCode`）。
   不提的后果 = 每个跑 NativeActivity 音频/按键样本的下游都要自带补丁。
3. **被拒了怎么办**：若维护者认为应做成真实现（而非 stub），改法 = 保留 `AInputEvent_getDeviceId` 返回 0 的现状、
   把 `AKeyEvent_getAction` 接到 `make_touch_event` 之外的真按键路径（需要在 `on_event` 里合成 key 事件，成本一轮）；
   若被拒「不需要这两枚」，则回到 fork-local（`patches-userland/atl-20261205/` 保留），不退场。

## 门禁读数（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| 补丁可应用 | `git apply --check`（对 `git archive b87f0455f` 的干净树） | 0001 OK；0002 在 0001 之上 OK |
| 内容 = 已实测件 | `diff <(git show HEAD:src/libandroid/input.c) ~/.local/atl-20261205-patched/src/src/libandroid/input.c` | IDENTICAL（补丁产物与跑过 5/5 矩阵的前缀逐字节一致） |
| 上游 CI lint | `clang-format -Werror --dry-run`（**CI 同版本 22.1.0-rc3**，仓内 `src/.clang-format`） | CLEAN（`input.c` baseline 与 patched 均 CLEAN） |
| 查重 | GitLab 公开只读 API，`state=all`，issues 127 条 + MR 367 条全量落盘 + `search=` 定向 | `AKeyEvent` / `AInputEvent` / `getDeviceId` 各 **0** 命中（issues 与 MR 两处） |
| commit 规范 | 抽查上游最近 6 条 commit | 无 `Signed-off-by`（本系列同风格，不带 SOB），subject 形如 `libandroid: <祈使句>` |

## 发送（**本轮不发**）

```sh
# 下一轮：以 branch 推 fork 后开 MR（目标 master），标题/描述见 mr.md
git -C <fork> checkout -b libandroid-input-accessors
git -C <fork> am 0001-*.patch 0002-*.patch      # 在 b87f0455f 或更新 master 上
# 开 MR 后记录：MR iid、pipeline（lint job）状态、维护者回复
```
