# hexagonrpc PR #31 重构：外发 review/PR 草稿与用户决策记录（2026-12-24）

- 状态：**已外发**（PR #31 comment 2026-12-24T08:10Z，实际正文见 `hexagonrpc-pr31-comment-20261224.md`；gate rc=0、回读一致）
- 工作树：`/tmp/hexagonrpc-pr31-refactor`（HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`，基线 `3702396`）
- 补丁：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/`（full-series 16 枚 / incremental 8 枚）
- B 备料：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/`
- 上机备料与结果：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/`（`runs/20261224T113421`、`runs/20261224T113517`）
- 报告：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261223.md`、`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`

## 1. 英文可外发 comment / PR 说明草稿（已压缩实发，正文见 `hexagonrpc-pr31-comment-20261224.md`；本长稿留档）

> Draft for upstream. No greeting/meta text; on-device results (TB322FC) have been filled in.

Reworked the series to serve the writable overlay through the existing
mapped file type instead of a separate global overlay/vpath layer.

What changed:
- The overlay now lives in the `hexagonfs_mapped` backend: mapped nodes
  get their own overlay state, copy-up, merged readdir and write
  open/unlink/rename/mkdir operations. `hexagonfs.c` is back to plain tree
  resolution; there is no `vpath`, no `overlay_root` and no global overlay
  hook.
- The DSP-visible tree is what it was, except the
  `/vendor/etc/sensors/registry/config` alias entry is dropped. All registry
  aliases now share one directory definition, so undeclared entries such as
  `registry/fstempfile` and `cam_registry_dump.txt` are writable while the
  declared entries keep their previous behavior. The overlay mirrors the
  DSP-visible paths under `<ovl>/persist/sensors/...` (not
  `<ovl>/mnt/vendor/persist/...`); `config` remains at
  `/vendor/etc/sensors/config`.
- Open modes: a `w` open keeps the overlay copy instead of passing
  `O_TRUNC` (baseline A). We intentionally did not use standard `O_TRUNC`
  semantics (option C): on TB322FC that shrinks the registry
  (`fstempfile` 6851 B -> 699 B) and the accelerometer and proximity
  sensors disappear from the sensor list, because the firmware reopens the
  same registry files for writing several times while building them.
  An alternative "defer truncate until the first write" variant (option B)
  is prepared as a separate variant, not part of this series and not
  enabled by default; it still needs on-device results before we choose.
- `registry/registry` stays a directory. The firmware uses
  `.../registry/registry` as a directory (`registry/DIR`, ...); opening it
  as a file returns `-EISDIR`, which preserves the existing behavior.
- The 512 KiB inline `inbufs` allocation stays as is (only hoisted out of
  the per-request loop and reused); no paging changes are included.
- Whiteout support is not added in this series (option A). Deleting or
  renaming a file that exists only in the read-only tree fails with `-EPERM`
  and logs `Refusing to remove/rename ...: it only exists in the read-only
  tree`. Deleting or renaming a file that was copied up removes/renames only
  the overlay copy, after which the read-only original is visible again; this
  is covered by a test. This matches the earlier #21 discussion: on 2026-05-27
  lumag wrote to "just error out and return `-ENOPERM` and SCREAM to the logs"
  for files in `/usr/share/qcom`, and z3ntu's 2026-03-25 write-up started with
  deleting only the overlay copy and returning an error for the read-only
  original, listing deleted-file tracking (whiteout-style) only as a later
  option.
- On-device results (TB322FC, existing kernel
  `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`, no bootloader or
  kernel switch): services come up on a fresh boot with the patched
  `72e90cb` binary, the overlay is populated under
  `<ovl>/persist/sensors/...` (declared entries plus 7 undeclared registry
  files created by the DSP), `HasAccelerometer`/`HasAmbientLight`/
  `HasProximity` are all true, `ssccli` returns accelerometer samples,
  `systemctl --failed` is 0, `NRestarts=0`, and no `Refusing to
  remove/rename ... read-only tree` log appeared in the daemon journal.
  Restore of the original binary and read-only tree was verified against a
  snapshot manifest (491/491 files), and the production baseline was
  re-verified after a second reboot.

## 2. 中文决策记录（用户 2026-12-24 已定）

1. **w 截断（基线 A）**：保持不截断。另备料 B（deferred truncate：w 打开不立即截断、首次 `fwrite` 前 `ftruncate(0)`；参考 fpestudios48 SM8550 经验），独立 variant，不改默认 A。外发草稿明确不选 C（标准 `O_TRUNC`），依据 TB322FC 实测：`fstempfile` 6851→699 B、accelerometer/proximity 丢失。
2. **registry/registry 形态（A）**：保持目录形态。固件把 `.../registry/registry` 当目录用（`registry/DIR`、`sns_odp_config_params.bin` 等）；当文件写返回 `-EISDIR`，保持兼容，不改成文件。
3. **whiteout（A）**：本轮不加 whiteout。研究结论：公开上游（#21）无维护者要求 whiteout（lumag 原话 `-ENOPERM`+SCREAM logs；z3ntu 草案同形，whiteout 列为后续选项）；flamingradian 在 #31 两次批评复杂度/集成。保持 A；仅当后续日志出现 lower-only remove/rename（`Refusing … read-only tree`）**且**伴随 DSP assert/reset 或 registry/传感器异常时才考虑独立后续 PR 补 B（deleted marker）。本轮真机 attach journal 中该日志 0 次。
4. **512 KiB inline inbuf**：保持现状（缓冲已外提），不改分页。
5. **树/路径变化（A）**：接受 `/vendor/etc/sensors/registry/config` 移除，overlay 镜像基准改为 `<ovl>/persist/sensors/...`；上机脚本判据已同步。
6. **listener 错误 outbuf 形状**：本轮不改（signature mismatch 按 def `OUT_BLOB` 尺寸；def==NULL 分支零 outbuf）。2026-12-24 真机 attach 未触发异常/无 crash（active、NRestarts=0、journal 反例串=0）；未做畸形 RPC 专项测试。

## 3. 待回填项

- [x] 上机真机结果（attach/journal/overlay 尺寸/三传感器属性/`ssccli`/restore/生产基线恢复）——**2026-12-24 已上机通过**：`ATTACH_RESULT=PASS`（overlay 4 声明项 + 7 未声明 registry 文件、三属性 true、`accelerometer_lines=5`、`failed=0`、`NRestarts=0`、journal 反例串 0、`Refusing to remove/rename` 0 次）；`RESTORE_OK`（manifest 491/491，旧 binary sha `55ac86a0…`）；`BASELINE_RESTORE_VERIFY_OK`（manifest 491/491、overlay 4、sensorspd enabled/active/NRestarts=0、三属性 true）。跑在既有 kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，未切 BL/未换 kernel。
- [x] whiteout 调研结论——保持 A；公开上游无维护者要求（lumag PR #21 `-ENOPERM`+SCREAM logs、z3ntu 草案）；仅当日志出现 lower-only remove/rename 且伴随 DSP assert/reset 才考虑 B。
- [x] B variant 是否上机——**判定不上机（未证实）**：本轮 attach/malformed 期间 journal 无 `Refusing`、无 DSP assert/reset，overlay 与上轮同形（4 声明项+7 未声明，无 `fstempfile`），无「`w` 打开不写」触发证据；B 仅在 `w` 打开不写时优于 A，对「多次 `w` 打开且每次写」与 C 同风险；保持 A、B 仅作条件备料。证据：`kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md` §5、`kernel/sensors/reports/hexagonrpc-pr31-variant-b-evaluation-20261224.md`。
- [x] listener 错误 outbuf 形态/畸形 RPC 专项——**2026-12-24 设备专项已做**（`kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md`）：设备 aarch64 静态桩测（同源 72e90cb `listener.c`/`iobuffer.c` + 真实 `apps_std` defs，stub FastRPC 传输）主矩阵 **23/23 PASS**（def==NULL、handles、unsupported handle/method、扩展方法号缺失/过短、impl==NULL、inbuf 截断/尺寸不符/缺 outbuf、错误 outbuf 形状 `[8,0]`/`[96]`/`[8]`/`[0]`、错误后正常调用仍成功）；同时活服务同 PID、`NRestarts=0`、`failed=0`、journal 17 条反例/异常/Refusing 串全 0、三属性 true、accelerometer 采样 5 行；生产基线恢复 `BASELINE_RESTORE_VERIFY_OK`（manifest 491/491、binary sha `55ac86a0…`、sensorspd/iio active、hexagonrpcd* masked）。**另证 2 条上游既有（3702396 起，非本 PR 引入）缺口**：`n_in=0` 时 `count_sizes4` 越界读（ASan 确定；设备 probe 侥幸 rc=0）；`n_out` 少于 def 所需（fread `n_out=1`）`alloc_outbufs4` 越界写、设备 probe rc=139 SIGSEGV；协议栈两处均未在本 PR 修改，**待用户/维护者决定 PR 内修或另开 issue**；零长 outbuf 尾部未初始化字节/未对齐 store 为观察项。真机 DSP 端到端畸形 RPC 仍无法从 AP 注入（未证实）。
- [ ] 维护者确认 `w` 语义（A vs B）以及 `registry/registry` 作为目录的既有形态。
- [ ] release 交叉构建遗留 warning（2 条 `test_overlay.c` `-Wstringop-truncation`，见 20261224 报告）是否清理。
- [x] 外发前按用户确认，将本文件 §1 压缩成实际 PR comment/cover——已发 `https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-8026085275`（2026-12-24T08:10Z，正文 sha 与回读一致，receipt `receipt-hexagonrpc-pr31-comment.json`，records.tsv 已落账）。
