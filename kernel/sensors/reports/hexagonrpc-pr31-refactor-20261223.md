# hexagonrpc PR #31 改造与验证报告（2026-12-23 备料 / 2026-12-24 门禁复跑 / 2026-12-24 review 返工）

- 状态：**未投递、未上机**（本报告只覆盖本机 x86_64 构建/单测与 aarch64 交叉构建；真机验证“未上机”）
- 上游基线：`linux-msm/hexagonrpc` `3702396`
- 原 PR #31 head：`7eeb885`
- 改造 HEAD：`72e90cba72cf75ec2dd35308dfe5fae439482894`（8 个增量 commit，自 `7eeb885` 起；后 2 个为 review 返工）
- 工作副本：`/tmp/hexagonrpc-pr31-refactor`（`git status` 干净，无 staged 文件）
- 清单来源：`/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/outputs/e3211dd5-b282-47e2-8fa2-288370f44ac0/research.md`
- Review 证据：`/home/xuqianhui/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/d3a98a06-0597-4e58-bc1c-e1be808a1a80_reviewer_0_output.md`
- 补丁目录：`kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/`（`full-series/` 16 枚 = `3702396..HEAD`；`incremental/` 8 枚 = `7eeb885..HEAD`）

## 0. Review findings 修复映射（2026-12-24 返工）

| review finding | 级别 | 修复 commit | 修复内容与证据 |
|---|---|---|---|
| Finding 1：新 overlay 只能写 dirent 树预声明条目，`/persist/sensors/registry/fstempfile`、`/persist/sensors/cam_registry_dump.txt` 返回 `-ENOENT`（PR #31 上机日志 `device-attach.log:35-36` 的既有行为回归） | **blocker** | `bd6fc77` | `/persist/sensors` 与 `/persist/sensors/registry`（及 `/sns`、`/mnt/vendor`、`/system/vendor` 别名，`sensors` 目录共用一个定义）改为 `hexagonfs_virt_overlay_dir_ops`：声明子项 `registry`/`sns_reg_version`/`parsed_file_list.csv` 仍走原 virt_dir 语义；未声明名字走其背后的 mapped overlay 目录（lower=`<prefix>/sensors[/registry]`，upper=`<ovl>/persist/sensors[/registry]`），`openat_write`/`mkdir`/`unlink`/`rename`/`readdir` 均委托；lower-only 删改仍 `-EPERM`+日志。测试：`test_overlay.c:test_production_tree_writes()`（生产 `construct_root_dir()` 树，覆盖两条真实路径、别名读同一 overlay 文件、声明项仍可读、lower-only 拒删改、无 `-O` 返回 `-EROFS`）；`test_rpcd_builder.c` 断言 `sensors`/`registry` 新目录类型与 lower/upper 路径 |
| Finding 2：`mapped_overlay_from_dirent()` 把目录路径当普通文件开：无尾斜杠 `opendir` 只看到 lower/upper 一侧、dirfd 相对写 `-EROFS` | **major** | `bd6fc77` | `mapped_overlay_from_dirent()` 打开后按 `fstat()` 判定 `S_ISDIR`（并检查 upper 是否为目录），目录则补开 lower/upper 双 dirfd、`prepare_upper_dir()` 镜像 upper、设 `writable = upper_fd >= 0`；普通文件仍 upper 优先。测试：`test_overlay.c:test_production_tree_dir_without_slash()`（`/persist/sensors/registry/registry` 无尾斜杠打开，断言合并 readdir 同时含 `lower.txt`/`upper.txt` 且 `.`/`..` 各 1 次，断言该 dirfd 相对 `openat_write("rel.txt")` 成功并落到 `<ovl>/persist/sensors/registry/rel.txt`） |
| Finding 3：`apps_std_fclose_fd`（方法 35）无自动化测试 | minor | `72e90cb` | `tests/test_apps_std.c:test_fclose_fd()` 调 `procs[35].impl`（标量 `[35][fd]`）断言返回 0、fd 真被关（再 `call_close` 失败）、首字方法号被跳过（用 `[0][fd]` 仍返回 0）、`procs[35].def == &apps_std_fclose_fd_def` |
| Finding 4：`/vendor/etc/sensors/registry/config` 条目被移除未在 README/报告说明 | minor | `bd6fc77` + 本报告/补丁 README | `README.md` 与 `hexagonrpcd.1` 写明“所有 registry 别名共享同一目录定义，旧 `/vendor/etc/sensors/registry/config` 不再暴露，`config` 仍为 `/vendor/etc/sensors/config`”；`test_rpcd_builder.c` 加断言确认该路径不存在；本报告 §1、补丁 README“已知变化”记录 |
| Finding 5：报告/commit 对 listener 错误回复措辞偏宽（只有 mismatch 按 def OUT_BLOB 分配） | minor | `72e90cb`（commit 说明）+ 本报告/补丁 README | 统一收紧为：**signature mismatch 按 def 的 `OUT_BLOB` 尺寸分配；def==NULL 的 unsupported method / handle / 扩展方法号缺失分支为零 outbuf**。`tests/test_listener.c` 未新增（reviewer 称可选），缺口仍在 §4.6 披露 |
| Finding 6（`registry/registry` 作为文件写仍 `-EISDIR`） | minor/既有形态 | 未改形态 | 已写入补丁 README/本报告已知变化；无尾斜杠打开为目录已由 Finding 2 修复；是否把 `registry/registry` 当 msgpack 文件写待维护者裁决 |

返工后独立复跑两个 review 复现路径（自写探针 `/tmp/fix_probe` 与 `/tmp/fix_probe_mnt`，生产 `construct_root_dir()` 树，输出摘要）：
- `hexagonfs_openat_write(..., "/persist/sensors/registry/fstempfile", 0)` 与 `/mnt/vendor/persist/sensors/registry/fstempfile`（别名，两次探针各测）均 -> `1`，`<ovl>/persist/sensors/registry/fstempfile` 内容 `temp`；`/persist/sensors/cam_registry_dump.txt` 与 `/mnt/vendor/persist/sensors/cam_registry_dump.txt` 均 -> `1`，`<ovl>/persist/sensors/cam_registry_dump.txt` 内容 `camdump`。
- 无尾斜杠 `openat("/persist/sensors/registry/registry")` -> `1`，readdir `. fstempfile upper.txt .. sns_reg_version lower.txt parsed_file_list.csv`（lower/upper 合并）；该 dirfd 相对写 `rel.txt` -> `2`，`<ovl>/persist/sensors/registry/rel.txt` 内容 `rel`；`dirfd` 相对删 lower-only 文件与两条绝对删 lower-only 均 `-EPERM` 且 lower 文件仍在（stderr 打印 `Refusing to remove lower.txt: it only exists in the read-only tree`）。

## 1. 改动映射（commit ↔ 清单项 ↔ 测试）

| commit | 清单项 | 主要改动 | 覆盖测试 |
|---|---|---|---|
| `2f6de59` `interface/apps_std: expand method definitions` | P2-1 | 去掉宏展开，逐方法显式定义 5 `fwrite`/23 `fsync`/24 `fremove`/33 `frename`/34 `fopen_fd`/35 `fclose_fd`/36 `fopen_with_env_fd`，注释 inbufs 对应关系 | `test_method_table` 断言 `n_procs==37`、`procs[i].def->msg_id==i`、5 个方法 def 指针与 `n_args` |
| `ba05b5f` `apps_std: fix argument indices and unify open modes` | P0-5、P0-6 | 24/33/34/36 的 `inbufs[]` 下标按 def 修正；19/34/36 共用 `apps_std_open_path()`；NUL 检查；`strerror(-ret)`；24/33 失败 stderr 日志；`n_procs` 由表长推导 + `_Static_assert` | `test_apps_std.c`：`call_remove`/`call_rename`/`call_open` 按真实标量+字符串布局构造；19/34/36 × `{r,w,a}` × `{-O off, -O on}` 矩阵，`-O off` 写模式统一 `AEE_EUNSUPPORTED`；lower-only remove 失败 |
| `20c6811` `listener: answer invalid requests without exiting` | P1-5、P1-6（部分） | unsupported handle/method/handle-arg/signature mismatch 全部 `reply_error()` 后继续循环；**signature mismatch 错误 outbuf 按 def 的 `OUT_BLOB` 分配，def==NULL 的 unsupported/handle/扩展号缺失分支为零 outbuf**；日志统一带 method id；512 KiB `inbufs` 分配移到 `run_fastrpc_listener()` 循环外复用 | 无独立 listener 单测（见 §4.6）；由编译与代码路径检查覆盖 |
| `bb5c973` `hexagonfs_mapped: make writable state deterministic` | P0-1、P0-2、P1-3 | `mapped_ctx` 改 `calloc` 并显式 `writable=false`；`mapped_stat()` 只在 `ctx->writable` 时置 `S_IWUSR`；`mapped_write()` 短写循环；三张 mapped 表补 `write`/`fsync`（`mapped_or_empty` 缺失文件写返回 `-EROFS`）；`hexagonfs_fsync()` 无实现返回 `-ENOSYS` | `test_mapped_readonly_stat()`（断言无 `S_IWUSR`）；`test_mapped_or_empty_write()`（断言 `-EROFS`）；`test_overlay.c` 断言 overlay 节点 `S_IWUSR`、plain/无 `-O` 节点无 `S_IWUSR` |
| `5050226` `host the writable overlay in the mapped file type` | P0-3、P0-4、P1-1、P1-2、P1-4、P2-2、P2-3、P2-4、P2-5(man) | 删除 `overlay_root`/`fd->vpath`/`path_*`/`overlay_vpath`/`overlay_phys_path`/`open_maybe_overlaid`/`walk_openat`，`hexagonfs_openat()` 回到树解析；overlay 收进 `hexagonfs_mapped.c`（双 dirfd、upper 优先、merged readdir、copy-up、`mkdirat`、不 truncate）；`file_ops` 增加目录级 `openat_write/mkdir/unlink/rename/open_write`；remove/rename 走 `resolve_parent()`（尊重 `dirfd`、拒 `..`、lower-only `-EPERM` + stderr 日志）；`rpcd_builder` 四组 registry 别名共享同一目录定义（3 项）；`hexagonfs.h` 收窄公共面；`hexagonrpcd.1` 更新 | `test_overlay.c` 重写（copy-up/overlay 优先、`w` 不截断、`O_APPEND`、merged readdir、新目录递归创建、lower-only remove/rename `-EPERM`、`dirfd` 相对路径、`..` 拒绝、stat 写位）；`test_rpcd_builder.c` 覆盖 6 个别名路径、精确 3 项、`lower/upper/or_empty` 与共享指针同一性；`test_apps_std.c` 加入 `tests/meson.build` |
| `cdc0d64` `document the mapped-overlay write semantics` | P2-5(README) | `README.md` 补 `-O` 约定：别名共用 overlay、lower-only 删改 EPERM+日志、`w` 不截断 | 文档项 |
| `bd6fc77` `serve undeclared registry entries and no-slash dir fds` | Review Finding 1+2+4 | 新增 `hexagonfs_virt_overlay_dir_ops`（声明子项 + mapped overlay 目录兜底）并用于 `/persist/sensors`、`/persist/sensors/registry`（别名共享）；`mapped_overlay_from_dirent()` 用 `fstat()` 识别目录、开双 dirfd、mirror upper、`writable`；README/man 更新可写目录与已知树变化 | `test_overlay.c` 新增 2 个生产树用例；`test_rpcd_builder.c` 适配新目录类型、断言 sensors/registry overlay 路径与 `/vendor/etc/sensors/registry/config` 不存在 |
| `72e90cb` `tests: cover the apps_std fclose_fd method 35` | Review Finding 3+5 | `test_apps_std.c` 新增方法 35 用例；commit 说明收紧 listener 错误 outbuf 措辞 | `test_apps_std.c:test_fclose_fd()` |

### 检查项对照（任务点名的行为）

- `hexagonfs.c` 中已无 `overlay_root`/`vpath`/`walk_openat`：`grep -n "overlay_root\|vpath\|walk_openat" hexagonrpcd/*.c hexagonrpcd/*.h` 输出为空。
- overlay 仅在 mapped 后端内：`hexagonfs_mapped_overlay_ops` 实现 `from_dirent/openat/openat_write/mkdir/unlink/rename/open_write/readdir/stat`。
- remove/rename：`resolve_parent()` 从 `rootfd`/`dirfd` 解析父目录；父目录无 `unlink/rename` 时 `-EPERM` + `fprintf(stderr, "Refusing to ...: read-only tree")`；lower-only 由 `mapped_overlay_unlink/rename` 返回 `-EPERM` 并打印 “only exists in the read-only tree”；新的 virtual overlay dir 委托同一条路径并在无 overlay 时把 `-EROFS` 归为 `-EPERM`+日志。
- mapped writable 初始化/stat：`mapped_ctx_alloc()` 用 `calloc`，`mapped_from_dirent/mapped_openat/mapped_overlay_*` 均显式赋 `writable`；`mapped_stat()` 不再读未初始化值。
- `mapped_write()`：`while (written < size)` 循环处理短写/EINTR。
- listener：`invoke_requested_procedure()` 的扩展方法号缺失、handle 参数、未知 handle、未知/空 method、signature mismatch 均走 `reply_error()` 返回 0 并继续循环；只有内存分配失败/协议解码失败才退出。错误 outbuf：signature mismatch 按 def OUT_BLOB 尺寸；def==NULL 分支零 outbuf。
- 新 overlay 可写面：`/persist/sensors` 与 `/persist/sensors/registry`（别名共用）允许未声明文件写入 `<ovl>/persist/sensors/...`；声明项不变；lower-only 拒删改；无 `-O` 写返回 `-EROFS`（apps_std 映射 `AEE_EUNSUPPORTED`）。

## 2. 验证命令与实测结果（2026-12-24 返工后复跑）

工作树：`/tmp/hexagonrpc-pr31-refactor`；构建目录：`/tmp/pr31-fix-build`、`/tmp/pr31-fix-a64`。

### 2.1 本机 x86_64 构建与单测

```sh
rm -rf /tmp/pr31-fix-build && \
meson setup /tmp/pr31-fix-build /tmp/hexagonrpc-pr31-refactor && \
ninja -C /tmp/pr31-fix-build 2>&1 | tee /tmp/fix-build.log && \
meson test -C /tmp/pr31-fix-build --print-errorlogs
```

实测摘要：
- `meson setup` 成功；`ninja` 完成 `[56/56]` 目标，退出码 0。
- `grep -ci warning /tmp/fix-build.log` → **`0`**（期望 0，符合）。
- `meson test`：
  - `1/6 fastrpc:iobuffer OK`
  - `2/6 fastrpc:hexagonfs OK`
  - `3/6 fastrpc:rpcd_builder OK`
  - `4/6 fastrpc:hexagonrpc OK`
  - `5/6 fastrpc:apps_std OK`
  - `6/6 fastrpc:overlay OK`
  - **`Ok: 6  Fail: 0`**（退出码 0）。

### 2.2 `MALLOC_PERTURB_` 阴性对照

```sh
MALLOC_PERTURB_=1   meson test -C /tmp/pr31-fix-build --print-errorlogs
MALLOC_PERTURB_=255 meson test -C /tmp/pr31-fix-build --print-errorlogs
```

实测摘要：两种扰动下均为 `Ok: 6 / Fail: 0`（退出码 0）。`test_hexagonfs` 内 `test_mapped_readonly_stat()` 显式断言只读 mapped 句柄无 `S_IWUSR`；`test_overlay` 同时断言 overlay 节点有 `S_IWUSR`、无 `-O`/普通节点无 `S_IWUSR`。

### 2.3 静态分析（gcc -fanalyzer）

```sh
gcc -fanalyzer -I . -I include -c hexagonrpcd/hexagonfs.c -o /tmp/analyzer.o
gcc -fanalyzer -I . -I include -c hexagonrpcd/hexagonfs_mapped.c -o /tmp/analyzer.o
gcc -fanalyzer -I . -I include -c hexagonrpcd/hexagonfs_virt_dir.c -o /tmp/analyzer.o
```

实测摘要：三文件均无任何 stderr 输出（退出码 0）；未出现此前 `mapped_stat` 读未初始化 `writable` 的告警。`valgrind` 本机未安装（`find_program('valgrind')` 为 NO），未跑 valgrind。

### 2.4 aarch64 交叉构建

复用 cross 文件：`/home/xuqianhui/y700-elden/device/out/hexagonrpc-pr31-20261221/aarch64.txt`（`aarch64-linux-gnu-gcc`/`ar`/`strip`）。

```sh
rm -rf /tmp/pr31-fix-a64 && \
meson setup --cross-file /home/xuqianhui/y700-elden/device/out/hexagonrpc-pr31-20261221/aarch64.txt \
  /tmp/pr31-fix-a64 /tmp/hexagonrpc-pr31-refactor && \
ninja -C /tmp/pr31-fix-a64 2>&1 | tee /tmp/fix-cross-build.log
```

实测摘要：
- `meson setup` 成功；`ninja` 完成 `[56/56]`，退出码 0。
- `grep -ci warning /tmp/fix-cross-build.log` → **`0`**。
- 产物：`/tmp/pr31-fix-a64/hexagonrpcd/hexagonrpcd`（aarch64 ELF，**169152 B**），另生成 `tests/test_overlay`、`tests/test_apps_std` 等 aarch64 测试二进制。
- 交叉产物单测未运行（aarch64 二进制，无目标机/未使用 qemu-user）；真机行为“未上机”。

### 2.5 其他检查

- `git diff --check`：无输出（空白/冲突标记检查通过）。
- `git status --short`（工作副本）：空（无未提交改动、无 staged 文件）。
- 补丁重生成：`full-series/` 16 枚、`incremental/` 8 枚；干净副本 `git am` 两者 tree 均为 `b542c72bf3ee3678a96cf19e7dc274a44576cd58`（= HEAD tree）；README 含 patch↔commit↔清单映射。

## 3. 产物位置

- 补丁：`/home/xuqianhui/y700-elden/kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/full-series/`（`0001`–`0016`）
- 增量补丁：`/home/xuqianhui/y700-elden/kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/incremental/`（`0001`–`0008`）
- 说明：`/home/xuqianhui/y700-elden/kernel/hexagonrpc/sensors/patches/hexagonrpc-pr31-refactor-20261223/README.md`
- 本报告：`/home/xuqianhui/y700-elden/kernel/sensors/reports/hexagonrpc-pr31-refactor-20261223.md`
- 原始构建日志：`/tmp/fix-build.log`、`/tmp/fix-cross-build.log`、`/tmp/fix-setup.log`、`/tmp/fix-cross-setup.log`（未要求入库，仅本机留存）

## 4. 未验证 / 待维护者确认（状态：未证实或未上机）

1. **真机固件行为（未上机）**：未刷机、未跑 `device-test.sh` attach；`Unknown search directory $` 是否消失、`sns_reg_version`/`parsed_file_list.csv` 打开与 registry 读写、`fstempfile`/`cam_registry_dump.txt` 落盘大小是否符合预期，均需上机复核。注意 overlay 镜像路径以 `/persist/...` 为基准，若设备脚本仍按旧 PR #31 的 `<ovl>/mnt/vendor/persist/...` 判据检查，需要同步路径判据（本改造别名共用一个 overlay 文件）。
2. **`w` 是否截断（未证实）**：保持“不截断”并写入测试/man/README（依据 TB322FC 实测 6851 B/三属性 vs 699 B/accel+prox 现象）；是否与固件期望完全一致待维护者/固件确认。
3. **`registry/registry` 文件 vs 目录形态（未证实）**：`rpcd_builder` 仍把 `registry` 目录下的 `registry` 项映射为可写 mapped 节点；无尾斜杠打开时现可同时列出 lower/upper 并支持 dirfd 相对写（Finding 2 已修），但把它当文件写仍 `-EISDIR`（见已知变化），固件是否真的写该路径为文件待确认。
4. **512 KiB inline inbuf（未证实）**：仅把每次 invoke 的 `malloc(512 KiB)` 提到 listener 循环外复用，未改成按页/分块读取；是否需要在 upstream 讨论改变量或改为 `get_in_bufs2` 路径待确认。
5. **错误回复 outbuf 形状（未证实）**：signature mismatch 的错误回复按 def 的 `OUT_BLOB` 尺寸分配；def==NULL 的 unsupported/handle/扩展号缺失分支为零 outbuf；DSP 对空 outbuf 序列的接受度需真机验证。
6. **listener 无自动化测试（未证实）**：`apps_std`/listener 接口目前只有 `apps_std` 方法表、open 矩阵与 `fclose_fd` 测试、overlay 文件系统测试；未新增 listener 合成消息单测（reviewer 称可选，本轮未扩范围；其桩探针已验证 5 条错误分支回复并继续）。
7. **`valgrind` 未安装**：未跑 valgrind 门禁；未初始化读由 `MALLOC_PERTURB_=1/255` 与 `test_hexagonfs` 断言覆盖。
8. **交叉测试未在目标机运行（未上机）**：aarch64 构建通过，但未运行 aarch64 测试二进制与真机 smoke。

## 5. 2026-12-24 后续（用户决策 / B variant / 上机备料）

- 用户 2026-12-24 已定 6 项决策（`w` 截断取 A、`registry/registry` 保持目录、暂不加 whiteout、512 KiB 保持、接受树/路径变化、listener outbuf 等上机），落地记录见 `kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` 与草稿 `kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`。
- B variant（deferred truncate，独立分支 `variant-b-deferred-truncate`，commit `60b097e`，**未上机、默认不启用**）补丁位于本目录 `variant-b-deferred-truncate/`。
- 上机脚本与 aarch64 交叉产物：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/`、`device/out/hexagonrpc-pr31-refactor-20261224/`（dry-run 通过，仍**未上机**）。
