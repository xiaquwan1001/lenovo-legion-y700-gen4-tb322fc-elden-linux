# Variant B: deferred `w` truncate（备料，默认不启用）

- 基线（默认 A）：`/tmp/hexagonrpc-pr31-refactor` HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`
- B 分支：`variant-b-deferred-truncate`（工作树 `/tmp/hexagonrpc-pr31-variant-b`）
- B commit：`60b097ebc5cfab7fc38e9cac11b2494add49a3f9`（父 `72e90cb`）
- B tree：`4afa501b49ba1554f68d0210e7e3c0b280d526f7`
- 补丁：`0001-variant-B-defer-w-truncate-until-the-first-write.patch`（`72e90cb..variant-b-deferred-truncate`）

## 与基线 A 的差异

基线 A：`w` 打开完全不带 `O_TRUNC`，写会从偏移 0 覆盖但保留旧文件尾部。

Variant B：`apps_std` 解析 `w`/`w+` 时向 overlay 传 `O_TRUNC`；`hexagonfs_mapped` 打开宿主文件时仍不带 `O_TRUNC`，只在 `mapped_ctx` 记 `truncate_pending`，该句柄**首次 `mapped_write`** 前 `ftruncate(fd, 0)` 一次并清除标志：

- `w` 打开不写 → 旧内容保留（不截断；新文件仍创建为 0 字节）；
- `w` 打开后首次写 → 截断到 0 再写（替换旧内容）；
- 再次 `w`/`w+` 打开再写 → 再次替换；
- 同一句柄多次写 → 只在第一次写截断一次；
- `a`/`a+` → `O_APPEND`，不受影响；`r+` → 可写但不截断；
- `hexagonfs_openat_write` 传入 `flags=0` 仍是 A 语义（不截断），旧 A 用例保持通过。

其它改动：`README.md` 与 `hexagonrpcd.1` 描述更新为 deferred truncate 语义；测试新增 `tests/test_overlay.c:test_deferred_truncate` 与 `tests/test_apps_std.c:test_modes_deferred_truncate`。

## 验证（本机 x86_64 + qemu 未涉及）

```sh
meson setup /tmp/pr31-variant-b-build /tmp/hexagonrpc-pr31-variant-b
ninja -C /tmp/pr31-variant-b-build
meson test -C /tmp/pr31-variant-b-build --print-errorlogs
```

- ninja 56 目标 rc=0，构建日志 **0 warning**。
- `meson test`：**Ok: 6 / Fail: 0**（iobuffer、hexagonfs、rpcd_builder、hexagonrpc、apps_std、overlay）。
- `MALLOC_PERTURB_=1` 与 `MALLOC_PERTURB_=255` 下同样 `Ok: 6 / Fail: 0`。
- 旧 A 用例（`test_copy_up_and_overlay_first`、`open_matrix` 等）全部保留并通过。

## 状态

- **未上机验证；默认不启用**（默认分支/HEAD 仍是 `72e90cb` 的 A 基线，B 仅独立分支与补丁备料）。
- 参考 `fpestudios48` SM8550 经验；是否替代 A 需真机证据与维护者确认。
