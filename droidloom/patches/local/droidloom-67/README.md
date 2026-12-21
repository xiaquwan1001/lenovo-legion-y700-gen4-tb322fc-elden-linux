# patches/local/droidloom-67 — 我方 2 条 local 提交在 v0.1.0-67 上的重打

**来源**：`patches/local/droidloom-66/`（**原件保留不动**），其源头 = `patches/local/droidloom-58/`。
树 = `build/droidloom-67-src`（`git archive v0.1.0-67` 解出，67 = `7fc42b5`）。

| 件 | 67 现状 | 处理 |
|---|---|---|
| `0001` resolvers lease | 已于 61 期退役（上游 `8fea479`） | **不重打** |
| `0002` IME `held` | `git grep -n held v0.1.0-67 -- …/text_input.rs` = **rc=1**；`text_input.rs` 66→67 未动 | 原样重放（`git apply` rc=0），产出 `text_input.rs +63/−2` |
| `0003` 键路由 `key_target` | `git grep -n key_target v0.1.0-67` = **rc=1**；`main.rs` 67 仅增 `mod push`/`push::Bridge::start` 3 行 | 原样重放（hunk 偏移），产出 `main.rs +12/−2` |

**校验（2026-12-17）**
- `git apply --check` 两件在干净 67 树上均 **rc=0**；按序 apply 后 `git diff --stat` = `text_input.rs +63/−2`、`main.rs +12/−2`。
- 交叉编译 3 件 rc=0（`out/droidloom-67/build.log`），产物 aarch64、max GLIBC 2.39 ≤ 设备 2.41。
- `TextInput::update` 0xb98（66 为 0xb1c）、`press_key` 0x300 ⇒ 两补丁在产物的符号面可指认（详见 `out/droidloom-67/runtime-bins/ARCH.txt`）。

**不做**：不改 58/64/66 原件、不改 `patches/upstream/**`、不投 upstream。
