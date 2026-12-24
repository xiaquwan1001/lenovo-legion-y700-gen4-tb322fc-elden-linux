# hexagonrpc PR #31：按现有 hexagonfs 文件类型体系改造（2026-12-23 备料 / 2026-12-24 返工，未投递/未上机）

- 上游基线：`linux-msm/hexagonrpc` `3702396`
- 原 PR #31 head：`7eeb885`（`xiaquwan1001/hexagonrpc:writable-overlay`）
- 本次改造 HEAD：`72e90cba72cf75ec2dd35308dfe5fae439482894`（8 个增量 commit，自 `7eeb885` 起；其中 `bd6fc77`、`72e90cb` 为 review 返工）
- 工作副本：`/tmp/hexagonrpc-pr31-refactor`（未改动 `/tmp/hexagonrpc-main` 与 `/tmp/hexagonrpc-pr31`）
- 报告：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261223.md`
- 清单来源：`/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/outputs/e3211dd5-b282-47e2-8fa2-288370f44ac0/research.md`
- Review 证据：`/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/d3a98a06-0597-4e58-bc1c-e1be808a1a80_reviewer_0_output.md`

## 两套补丁（已于 2026-12-24 清空旧文件后重新生成）

- `incremental/`（推荐 reviewer 审阅）：`git format-patch 7eeb885..HEAD`，8 枚，基线 = PR #31 head。
- `full-series/`：`git format-patch 3702396..HEAD`，16 枚 = 原 PR 的 8 枚（`0001`–`0008`）+ 本次改造 8 枚（`0009`–`0016`），可直接从 upstream main 顺序 `git am`。
- 两套补丁在干净副本上 `git am` 后的 tree 均为 `b542c72bf3ee3678a96cf19e7dc274a44576cd58`（= `72e90cb^{tree}`）。

## incremental/ 各补丁对应清单项

| patch | commit | 清单项 | 内容 |
|---|---|---|---|
| `0001-hexagonrpcd-interface-apps_std-expand-method-definit.patch` | `2f6de59` | P2-1 | `interface/apps_std.c` 去掉 `APPS_STD_SIMPLE_DEF`/`W`/`S` 宏，按既有逐方法显式写法展开 23/24/33，并注释 inbufs 对应关系 |
| `0002-hexagonrpcd-apps_std-fix-argument-indices-and-unify-.patch` | `ba05b5f` | P0-5、P0-6 | 方法 24/33/34/36 的 `inbufs[]` 下标按 def 修正（24 path=`[1]`；33 from/to=`[1]/[2]`；34 path/mode=`[1]/[2]`；36 env/path/mode=`[1]/[3]/[4]`）；方法 35 跳过扩展方法号字；19/34/36 共用 `apps_std_open_path()`（w/a 统一走可写路径，`-EROFS`→`AEE_EUNSUPPORTED`）；NUL 检查、`strerror(-ret)` 修正、24/33 失败日志；`n_procs = ARRAY_SIZE` + `_Static_assert` |
| `0003-hexagonrpcd-listener-answer-invalid-requests-without.patch` | `20c6811` | P1-5、P1-6 | 所有 unsupported/mismatch 分支统一“回错误后继续循环”（不再 `return 1` 掀掉 listener）；错误 outbuf：**signature mismatch 按 def 的 `OUT_BLOB` 尺寸分配；def==NULL 的 unsupported/handle/扩展方法号缺失分支为零 outbuf**；日志带 method id；512 KiB `inbufs` 提到 `run_fastrpc_listener()` 循环外复用 |
| `0004-hexagonrpcd-hexagonfs_mapped-make-writable-state-det.patch` | `bb5c973` | P0-1、P0-2、P1-3 | `mapped_ctx` 改 `calloc` 并显式初始化 `writable`（消除 `MALLOC_PERTURB_` 影响 `S_IWUSR`）；`stat` 只在该状态为真时报 `S_IWUSR`；`mapped_write` 短写循环；三张 mapped 表补 `write`/`fsync`（`mapped_or_empty` 虚文件写返回 `-EROFS`）；`hexagonfs_fsync` 无实现返回 `-ENOSYS`；`tests/test_hexagonfs.c` 加只读 stat 与 `-EROFS` 断言 |
| `0005-hexagonrpcd-host-the-writable-overlay-in-the-mapped-.patch` | `5050226` | P0-3、P0-4、P1-1、P1-2、P1-4、P2-2、P2-3、P2-4、P2-5（man page） | 路线 B 主体：删除全局 `overlay_root`/`fd->vpath`/`path_*`/`overlay_vpath`/`overlay_phys_path`/`open_maybe_overlaid`/`walk_openat`，`hexagonfs_openat()` 恢复 upstream 树解析；overlay 收进 `hexagonfs_mapped.c`（`struct hexagonfs_mapped_path{lower,upper,or_empty}` + `hexagonfs_mapped_overlay_ops`，双 dirfd、upper 优先、merged readdir、copy-up、`mkdirat` 建目录、不 truncate）；`file_ops` 增 `openat_write/mkdir/unlink/rename/open_write`；`hexagonfs_openat_write/remove/rename` 树解析 + 拒绝 `..`，只读 lower 源 `-EPERM` 且 `fprintf(stderr)`；`rpcd_builder` 传 `-O`、四组 registry 别名共享同一目录定义、保留 `sns_reg_version`/`parsed_file_list.csv`（or-empty）；`hexagonfs.h` 收窄；`tests/test_overlay.c` 重写、`tests/test_rpcd_builder.c` 覆盖全别名、新增 `tests/test_apps_std.c` 并加入 `tests/meson.build`；`apps_std` deinit 逆序关 fd；`interface/apps_std.h` 声明改 `const`；同步更新 `hexagonrpcd.1` 的 `-O`/NOTES |
| `0006-hexagonrpcd-document-the-mapped-overlay-write-semant.patch` | `cdc0d64` | P2-5（README） | `README.md` 补 `-O` 约定：别名共用 overlay、lower-only 不可删改（EPERM+日志）、`w` 不截断 |
| `0007-hexagonrpcd-serve-undeclared-registry-entries-and-no.patch` | `bd6fc77` | Review blocker + major | **Blocker**：`/persist/sensors` 与 `/persist/sensors/registry`（及 `/sns`、`/mnt/vendor` 别名，共用一个 sensors 目录）改为 `hexagonfs_virt_overlay_dir_ops`：声明子项（`registry`/`sns_reg_version`/`parsed_file_list.csv`）行为不变，未声明名字走 mapped overlay 目录，`fstempfile` 与 `cam_registry_dump.txt` 在 `-O` 下落盘 `<ovl>/persist/sensors/...`；lower-only 删除/改名仍 `-EPERM`+日志。**Major**：`mapped_overlay_from_dirent()` 打开后 `fstat()` 判定 `S_ISDIR`，目录则补开 lower/upper 双 dirfd、mirror upper、设 `writable`，修复无尾斜杠 `opendir` 只列一侧及 dirfd 写 `-EROFS`。补 `test_overlay` 生产树两条固件路径、别名、声明项、lower-only 拒删改、无尾斜杠合并 readdir+相对写；`test_rpcd_builder` 适配新目录类型并断言 overlay 路径；更新 README/man 可写目录与已知树变化 |
| `0008-tests-cover-the-apps_std-fclose_fd-method-35.patch` | `72e90cb` | Review minor | `tests/test_apps_std.c` 调 `procs[35].impl`（标量 `[35][fd]`）断言返回 0、fd 真被关、首字方法号被跳过；commit 说明收紧 listener 错误 outbuf 措辞（mismatch 按 def OUT_BLOB，def==NULL 分支零 outbuf） |

## full-series/ 与原 PR 8 枚的对应

| full-series patch | commit | 来源 |
|---|---|---|
| `0001-interface-apps_std-declare-the-file-methods-the-sens.patch` | `70010cc` | 原 PR #31 |
| `0002-hexagonrpcd-listener-survive-signature-mismatches-an.patch` | `4808b99` | 原 PR #31 |
| `0003-hexagonrpcd-serve-DSP-writes-from-a-copy-up-overlay.patch` | `6f2c09b` | 原 PR #31 |
| `0004-hexagonrpcd-add-O-DIR-for-the-writable-overlay.patch` | `4e435de` | 原 PR #31 |
| `0005-hexagonrpcd-rpcd_builder-map-sns_reg_version-and-par.patch` | `0bc0abb` | 原 PR #31 |
| `0006-tests-cover-the-writable-overlay-and-registry-mappin.patch` | `c922801` | 原 PR #31 |
| `0007-hexagonrpcd-serve-the-overlay-through-the-existing-m.patch` | `096dcab` | 原 PR #31 |
| `0008-hexagonrpcd-reject-.-in-overlay-paths.patch` | `7eeb885` | 原 PR #31 |
| `0009`–`0016` | `2f6de59`…`72e90cb` | 本次改造，与 `incremental/0001`–`0008` 一一对应 |

## 已知变化（用户可见树/行为）

- `/vendor/etc/sensors/registry/config` 条目被移除：四组 registry 别名共享同一 `registry` 目录定义（调研 P1-2 收敛建议），`config` 仍以 `/vendor/etc/sensors/config` 暴露。
- 新可写面：`/persist/sensors` 与 `/persist/sensors/registry`（及别名）除声明项外，未声明文件也落到 `<ovl>/persist/sensors/...`（review 返工恢复 PR #31 上机验证过的 `fstempfile`、`cam_registry_dump.txt`）；overlay 镜像路径以 `/persist/...` 为基准，别名共享同一文件（不是旧 PR 的 `/mnt/vendor/...` 逐别名路径）。
- `/persist/sensors/registry/registry` 作为“文件”写入仍返回 `-EISDIR`（声明项 `registry` 映射到目录；无尾斜杠打开为目录已修）。

## 未纳入（调研中标注为待确认/需硬件 A/B；均“未证伪/未上机”）

- `registry/registry` 文件 vs 目录形态（P1-3 / Contradiction #4）：未改声明项形态，见上。
- `w` 是否应 truncate（Contradiction #1）：保持“不截断”并补测试与文档，待维护者/固件确认。
- 512 KiB inline inbuf 是否改分页（P1-6 商议项）：只做了每 invoke `malloc` 外提，常量仍固定。
- listener 仍无自动化测试（Review minor 可选未做）：报告已披露缺口；reviewer 桩探针已验证 5 条错误分支回复并继续。
- 真机/固件路径覆盖：未上机，详见报告“未验证/待确认”。
