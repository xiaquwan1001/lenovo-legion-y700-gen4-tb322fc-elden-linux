# hexagonrpc PR #31 Variant B（deferred `w` truncate）评估（2026-12-24）

- 状态：**只读评估 + 主机单测复核；不改默认 A、不启用 B、未上机、未外发。**
- 基线 A：`/tmp/hexagonrpc-pr31-refactor` HEAD `72e90cba72cf75ec2dd35308dfe5fae439482894`（tree `b542c72b…`，未改动）。
- B 分支：`/tmp/hexagonrpc-pr31-variant-b`，commit `60b097ebc5cfab7fc38e9cac11b2494add49a3f9`（父 `72e90cb`，tree `4afa501b49ba1554f68d0210e7e3c0b280d526f7`）。
- 备料/补丁：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/`（README + `0001-variant-B-defer-w-truncate-until-the-first-write.patch`）。
- 上机基线：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`（A 已于 2026-12-24 真机 attach=`PASS` / restore=`RESTORE_OK` / 生产基线恢复=`BASELINE_RESTORE_VERIFY_OK`）。
- 说明：本报告的调研子代理在 2026-12-24 12:54 因交接被中止（未产出最终文件）；以下结论由本会话读取其 transcript、源码/补丁/日志后重新核对，并在主机独立重跑测试得到。

## 0. 一句话结论

**当前建议保持 A（不截断），B 只作为条件备料，不在 PR #31 默认启用。** B 的语义只在一种固件行为下优于 A：
「`w` 打开后**不写**就关闭/重开」；若固件是「多次 `w` 打开并每次写入续写」，B 与 C（标准 `O_TRUNC`）同样会丢前段数据。
现有 TB322FC 实测无法区分这两种写模式（缺 DSP `open/write/close` 序列证据），因此 B 缺少转为默认的实证。

## 1. A vs B 语义与代码事实

| 维度 | A（当前默认 `72e90cb`） | B（`60b097e`） |
|---|---|---|
| `apps_std` `w`/`w+` | 走可写路径，向 `hexagonfs_openat_write` 传 flags=0（不截断） | 解析完整 mode 字符串，`w` 传 `O_TRUNC`（`apps_std_mode_flags()`），`a` 传 `O_APPEND`，`+` 进写路径 |
| overlay 宿主 open | `O_RDWR \| O_CREAT \| (flags & O_APPEND)`，不带 `O_TRUNC` | 同上，仍不带 `O_TRUNC`；在 `mapped_ctx` 记 `truncate_pending = flags & O_TRUNC` |
| 截断时机 | 从不截断；写只覆盖前缀，旧尾部保留 | 句柄**首次** `mapped_write` 前 `ftruncate(fd, 0)` 一次并清标志（`mapped_truncate_pending()`） |
| `w` 打开不写 | 旧内容保留 | 旧内容保留（新建文件仍为 0 字节） |
| 多次 `w` 重开且每次写 | 不截断（保留 6851 B 时是累积/覆盖结果） | 每次重开的首次写都会先 `ftruncate(0)` ⇒ 只剩最后一次写内容，**与 C 同类风险** |
| `a`/`a+`/`r+` | `a` 追加；`r+` 不进写分支（只读打开） | `a` 追加；`r+` 现在进入写路径，走 `ctx->rootfd`，且不再做 `$env` 的 `dirfd`/未知 env 报错（行为变化，见 §4） |
| `flags=0` 的 `hexagonfs_openat_write` | — | 保持 A 语义（不截断），旧 A 用例全部保留 |

改动面（B）：6 文件 `+253/−33`（`apps_std.c` 64、`hexagonfs_mapped.c` 46、`tests/test_apps_std.c` 94、`tests/test_overlay.c` 69、`README.md` 6、`hexagonrpcd.1` 7）。
证据：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/0001-variant-B-defer-w-truncate-until-the-first-write.patch`；
diffstat 克隆在 `kernel/sensors/reports/artifacts/hexagonrpc-pr31-variant-b-20261224/diffstat.txt`。

## 2. 核心判据：TB322FC 旧 A/B 数字能支持到哪一步

来源：`device/pitfalls/sessions/583-写模式w不能O_TRUNC-固件会多次reopen同一registry文件.md`（#744）与
`kernel/sensors/archive/20261219-reports-old/hexagonrpcd-overlay-hexagonfs-20261127.md` §2/§3。

| 2026-11-27 TB322FC 变体 | `fstempfile` | `cam_registry_dump.txt` | iio 三属性 |
|---|---:|---:|---|
| 不截断（A） | **6851 B** | 18628 B | 加速计/环境光/接近全 true |
| `O_TRUNC`（C） | 699 B | 未生成 | `HasAccelerometer=false`、`HasProximity=false` |

推理（标注为**推断，未证实**）：

- C 在每次 `w` open 就清空 ⇒ 最终 699 B ≠ 0，说明最后一次截断 open 之后仍有写；之前写入已丢。
- 如果固件模式是「多次 `w` open，每次都写入」⇒ B 在每次重开的首次写前也 `ftruncate(0)`，最终同样只剩最后一段（大概率 ~699 B），**不能修 C 的失败**。
- 只有当丢失来自「`w` open 后根本没写」的重开时，B 才把 A 的「保留旧尾部」与 C 的「真正替换」折中；该模式由 fpestudios48（OnePlus 11 / SM8550）描述，但**没有 TB322FC 上的 open/write 序列证据**。
- 因此现有数字只证明「A 在 TB322FC 可用」，**不能证明 B 可用或更正确**。

补充：2026-12-24 A 上机 attach（`kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/runs/20261224T113421`）overlay 12 项/0 失败，4 个声明项（`cam_registry_dump.txt=18628`、`parsed_file_list.csv=15719`、`registry/DIR=3`、`sns_reg_version=9`）满足，未声明 registry 文件 7 个；但**未出现 `fstempfile`**（与 11-27 的强制重写流程不同）⇒ 跨次/跨固件写集合不稳定，证据面更薄。

## 3. 上游/社区证据（只引用可复查原文）

- **fpestudios48（OnePlus 11 / SM8550，PR #31 comment `8008143880`）**：称拷贝 overlay 形态更好，且 downstream 对 `w` 是「defer truncate to the first fwrite」，原因原话：DSP 会重开 registry，且**有时以写模式打开但不写**。这是 B 的直接动机；但其实现是 direct-mapped，未测 #31，未给出字节数/属性对照数字（转录中只提到传感器工作）。
- **flamingradian（PR #31）**：两次反对新增 file type/复杂 overlay（`discussion_r4728000684`、`issuecomment-8010205481`）⇒ B 若进主系列会增加维护面，上游接受度不确定。
- **lumag（PR #21，`issuecomment-4558878429`）**、**z3ntu 草案（`issuecomment-4124623447`）**：删除语义上明确倾向 A（错误 + 日志），未要求 whiteout（与 B 的 `w` 截断不同议题，但同样体现“少加 overlay 复杂度”的偏好）。
- 结论：**没有维护者要求 B**；B 仅有单一 SM8550 下游经验支持，且与 TB322FC 非同 SoC。

## 4. B 的额外风险与未证实点

1. **数据丢失风险与 C 同面**：多次 `w` 重开后各写一段的固件模式未被排除（见 §2）。
2. **`r+` 行为变化**：A 下 `r+` 走只读打开+env 解析（未知 env 返回 `AEE_EBADPARM`）；B 下 `r+` 被当作写模式，直接走 `ctx->rootfd` 且跳过未知 env 错误路径——未在真机测过固件是否用 `r+` 或带 env 的 `r+`。
3. **打开后先读/seek 再写**：`truncate_pending` 只在首次写时清，之前 `mapped_read` 会读到未截断的旧数据（非 POSIX 语义）；固件若依赖“`w` 打开后立即读为空”会不一致。
4. **新文件空写**：新建 `w` 文件首次写会多一次 `ftruncate(fd,0)`（无害，但增加 syscall）。
5. **测试覆盖**：现有测试覆盖 `test_overlay.c:test_deferred_truncate` 与 `test_apps_std.c:test_modes_deferred_truncate`（方法 19/34/36 × `w` 不写/写、`w+`、`a`、`r+`）；未覆盖多次 `w` 重开各写一段（正是关键反例）、未跑 aarch64 交叉、未上机。
6. **上游接受度**：新增 253 行与 `README`/man 语义改动，review 成本高于 A；无公开需求支撑。
7. **上机成本**：转 B 需真机强制重写 registry + overlay 字节数/三属性对照（同 11-27 判据），且需要 trace `open/write/close` 序列才能判定是否根治。

## 5. 主机验证复核（2026-12-24 本会话重跑）

| 项 | 命令 | 结果 | 原始日志 |
|---|---|---|---|
| 构建 | `ninja -C /tmp/pr31-variant-b-build`（已有构建目录） | rc=0，`ninja: no work to do`；首建日志 warning 计数 **0** | `artifacts/hexagonrpc-pr31-variant-b-20261224/ninja-build.log` |
| 单测 | `meson test -C /tmp/pr31-variant-b-build --print-errorlogs` | rc=0，**Ok: 6 / Fail: 0**（iobuffer/hexagonfs/rpcd_builder/hexagonrpc/apps_std/overlay） | `.../meson-test-rerun.log` |
| 阴性对照 | `MALLOC_PERTURB_=1 meson test ...` | rc=0，**Ok: 6 / Fail: 0** | `.../meson-test-perturb1.log` |
| 补丁可应用 | `git -C /tmp/hexagonrpc-pr31-refactor apply --check <B patch>` | rc=0（对 A 基线 `72e90cb`） | 命令输出 `PATCH_APPLY_CHECK_OK` |

所有日志归档在 `kernel/sensors/reports/artifacts/hexagonrpc-pr31-variant-b-20261224/`。

## 6. 建议与转入条件

**建议：PR #31 主系列保持 A；B 留独立 variant 备料，不外发为默认方案。**

仅在同时满足以下条件时再转 B（或独立后续 PR）：

1. 真机日志/插桩证明丢失源于「`w` 打开但不写」的重开（而非多次写重开）；或固件文档/上游确认该模式；
2. 补齐反例单测：同一路径多次 `w` 重开且每次写，明确 B 的预期（截断/保留）并与固件行为对齐；
3. 真机强制重写 registry 的 A/B 对照：overlay 文件字节数 + iio 三属性 + 传感器列表，A/B 均需原始读数；
4. `r+`/env 行为变化经固件流量确认无回归；
5. 上游 review 反馈不再增加 overlay 复杂性阻力（参考 flamingradian 反对意见）。

## 7. 未证实项 / 缺失证据

- TB322FC DSP 实际 `open/write/close` 序列（无法从 journal 观察；`HEXAGONRPC_VERBOSE` 未编入真机 binary）。
- 11-27 `fstempfile` 6851→699 与 12-24 attach 无 `fstempfile` 的差异原因。
- B 在 TB322FC 真机的 overlay 字节数与三属性（未上机）。
- fpestudios48 的完整数字与实现细节（仅 PR #31 评论文字，未测 #31）。
- B 未做 aarch64 交叉构建/未一并在设备侧静态单测（主机 x86 已 6/6）。

## 8. 引用

- `kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/variant-b-deferred-truncate/README.md`
- 同目录 `0001-variant-B-defer-w-truncate-until-the-first-write.patch`
- `kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` §2、§4、§5
- `kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md` §1/§2
- `kernel/sensors/archive/20261219-reports-old/hexagonrpcd-overlay-hexagonfs-20261127.md` §2/§3
- `device/pitfalls/sessions/583-写模式w不能O_TRUNC-固件会多次reopen同一registry文件.md`
- 上游评论：`linux-msm/hexagonrpc#31` issue comments `8008143880`、`8010205481`、`discussion_r4728000684`；`#21` issue comments `4558878429`、`4124623447`
