# patches/local/droidloom-66 — 我方 2 条 local 提交在 v0.1.0-66 上的重打

**来源**：`patches/local/droidloom-64/`（64 代工作副本，**原件保留不动**），其源头 = `patches/local/droidloom-58/`。
树 = `build/droidloom-66-src`（`git -C ~/y700-elden/droidloom/external/src/droidloom archive v0.1.0-66` 解出，66 = `fbf986d`）。

| 件 | 64 现状 | 66 现状 | 处理 |
|---|---|---|---|
| `0001` resolvers lease | 已于 61 期退役（上游 `8fea479`） | 同 | **不重打** |
| `0002` IME `held` | 64 树 0 命中 | `git grep -n held v0.1.0-66 -- …/text_input.rs` = **rc=1** | **语义移植**（text_input.rs 64→66 **+183 行**：`Editor.ime_options/action_id`、`Edit.perform_action`、`enter_action()`、submit action 转发）。7/8 hunk 自动落位，**1 个 hunk 手工落位**（forced-enable 段前 66 插了 `enter_action()`/`content_type()` 调用） |
| `0003` 键路由 `key_target` | 64 树 0 命中 | `git grep -n key_target` = **rc=1**；`main.rs` 64→66 **+113 行**（hunk 偏移） | **原样重放**：`git apply --check` rc=0 后直接 apply（偏移 8 行） |

**校验（2026-12-13）**
- `git apply --check` 两件在干净 66 树上均 **rc=0**；两件按序 apply 后 `git diff --stat` = `text_input.rs +63/−2`、`main.rs +12/−2`。
- 打补丁后的树与实编译树逐字节相同（`diff -q` 两文件均无输出）。
- 交叉编译 3 件 rc=0（`out/droidloom-66/build.log`），产物 aarch64、max GLIBC 2.39 ≤ 设备 2.41。
- `TextInput::update` 0xb1c（64 为 0x894）、`press_key` 0x300 ⇒ 两补丁在产物的符号面可指认（详见 `out/droidloom-66/runtime-bins/ARCH.txt`）。

**不做**：不改 58/64 原件、不改上游 `patches/upstream/**`、不投 upstream（`#74` closed「不收」；`#65` 家族不触 `held` 形态）。

重打方法（可复现）：

```sh
git -C ~/y700-elden/droidloom/external/src/droidloom archive v0.1.0-66 | tar -x -C build/droidloom-66-src
cd build/droidloom-66-src
git apply <本目录>/0002-*.patch <本目录>/0003-*.patch
```
