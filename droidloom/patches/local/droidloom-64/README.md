# patches/local/droidloom-64 — 我方 2 条 local 提交在 v0.1.0-64 上的重打

**来源**：`patches/local/droidloom-58/`（**原件保留不动**）。本目录是 64 代的工作副本，
树 = `/tmp/dl64` @ `67eff7a`（`v0.1.0-64`）拷到 `build/droidloom-64-src/`。

| 件 | 58 原件 | 64 现状 | 处理 |
|---|---|---|---|
| `0001` resolvers lease | `0001-local-lease-…` | 上游 `8fea479`（release 61）已在 `runtime/droidloom-supervisor/src/dhcp_responder.rs:60` 以 `fn dns()` 收掉 | **不重打**（已于 61 期退役） |
| `0002` IME `held` | `0002-local-keep-the-host-text-input-enabled-while-Android.patch` | 64 树 `git grep -n held -- graphics/droidloom-wayland/src/text_input.rs` = **rc=1**（仍无） | **语义移植**（`text_input.rs` 582 → 717 行；hunk 对应表写在本文件 patch 的提交信息里） |
| `0003` 键路由 `key_target` | `0003-local-route-keys-to-the-task-whose-surface-holds-the.patch` | `git grep -n key_target` = rc=1 | **原样重放**（4 hunk 全部 clean 落位，偏移 37/53 行） |

**校验**（2026-12-12，`/tmp/dl64` 干净树）：
`git apply --check` 两件均 **rc=0**；`cargo test --release -p droidloom-wayland --bin droidloom-wayland`
= **120 passed / 0 failed / 2 ignored**（含移植后的 `t38_withholds_disable_while_entered_and_holds_state`）。

**产物验证**（`out/droidloom-64/runtime-bins/droidloom-wayland` aarch64，`nm -S -C`，与同树未打补丁的
64 对照件 `TextInput::update` 0x80c 比）：
`TextInput::update` = **0x894**（+0x88，0002 在位）；三个键盘回调各 **+0x14**
（`repeat_key` 0x1e4→0x1f8 / `release_key` 0x1e0→0x1f4 / `press_key` 0x2f0→0x304 ⇒
`key_target()` 被内联进三处，0003 在位）。`nm` 里**没有**独立 `key_target` 符号 = 内联所致，不是缺补丁。

**不做**：不改 58 原件、不改上游 `patches/upstream/**`、不投 upstream（`#74` 已 closed「不收」）。

重打方法（可复现）：

```sh
cp -a /tmp/dl64 build/droidloom-64-src
cd build/droidloom-64-src
git apply <本目录>/0002-*.patch <本目录>/0003-*.patch
```
