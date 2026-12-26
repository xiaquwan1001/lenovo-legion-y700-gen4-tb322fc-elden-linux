# hexagonrpc issue #33：listener `count_sizes4`/`alloc_outbufs4` 两处 OOB 离线分析与最小补丁设计（2026-12-26）

- 状态：**纯离线调研完成；未上机、未外发（无 push/评论/issue）、未改现有文件**；本报告为唯一新增文件。未改动 `/tmp/hexagonrpc-pr31-rework-20261226`（HEAD `0caaeaa`，工作树干净）；验证在独立 scratch 目录 `/tmp/hexagonrpc-issue33-verify/` 内完成（只读复制 + 新文件）。
- 上游：`linux-msm/hexagonrpc` **issue #33**（open，0 评论，我方 2026-12-24 开）／PR **#31**（open，rework head `0caaeaa`，未 push）。
- 输入：`kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`、`kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-listener-malformed-issue-20261224.md`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/`。
- 源码对象：`/tmp/hexagonrpc-pr31-rework-20261226` HEAD `0caaeaa31937a8d00b4007464b22090920ed8e74`（下称 **head**）与 `git show 3702396:hexagonrpcd/listener.c`（下称 **base**，issue 报告的行号即 base 行号）。

## 0. 结论先行（数字）

1. 两条 OOB 都是 **`count_sizes4()` 的校验缺口**，不是 `alloc_outbufs4()` 本身算错：`count_sizes4` 既没有在 `n_inbufs==0` 时拒绝（head `listener.c:107-108` 无条件读 `inbufs[0]`，越界读），也没有把「所有 `OUT_BLOB`/`OUT_TYPE` 共享的 `out[0]` 原始输出缓冲」计入 `n_outbufs`（head `listener.c:181-183` 仅 `break`，越界写）。
2. **OOB-A（读）**：触发 = `sc_method<31` 且 `n_in=0`（例：method 4 `fread`、`n_out=2`）。`inbuf_decode_start`（`iobuffer.c:146`）对 `n_inbufs=0` 做 `malloc(0)`（ASan 记为 1 B 区域 / glibc 非 NULL 指针）；`inbuf_decode_is_complete`（`iobuffer.c:166`）视 0 入参为「完整」，于是 `count_sizes4` 读到 `inbufs[0].p/.s` 越界 8 B。ASan 确定（`listener.c:107` READ of size 8）；设备 musl 上侥幸拿到垃圾值后碰巧返回 `result=14`/rc=0，属 UB（不是「安全」）。
3. **OOB-B（写）**：触发 = `n_out` 比 def 所需少「原始输出」1 个槽位（例：method 4 `fread`、`n_in=1` 合法 prim、`n_out=1`；`fread` def = WORD + 2×OUT_BLOB + OUT_BLOB_SEQ，合法需 2 个 outbuf）。`count_sizes4` 对 `OUT_BLOB` 不计数，`n_out=1` 被接受；`alloc_outbufs4`（head `listener.c:304-310`）因存在 `OUT_BLOB` 把 `curr_outbuf` 置为 `&out[1]`，而 `calloc(1, 16)` 只有 1 项，随后 `listener.c:364-365` 写 `out[1].s/p` → heap-buffer-overflow WRITE。ASan 确定（`listener.c:364` WRITE of size 8）；设备 aarch64 musl 实测 SIGSEGV rc=139。
4. **同一根因的第三处可达越界写（本轮新发现，未在既有 23-case 矩阵内）**：def 只有 `OUT_BLOB` 而无 `OUT_BLOB_SEQ`（例：method 26 `opendir` = `BLOB_SEQ + OUT_BLOB`，合法 `n_out=1`）时，`n_in=2`（`[count]["/"]`）、`n_out=0` 也能通过 `count_sizes4`，`alloc_outbufs4` 在 `listener.c:404` 对 `calloc(0)` 的 `out[0].s` 越界写。已用 scratch ASan 复现（`alloc_outbufs4` `listener.c:404`）。
5. **最小补丁**：只改 `count_sizes4()` 两处（共 ~30 行含注释）即可让全部三条路径在 ASan 下清零并返回 `AEE_EBADPARM`：(a) 入口 `if (n_inbufs == 0) return -1;`；(b) 为第一个 `OUT_BLOB`/`OUT_TYPE` 消耗 1 个 outbuf 额度（`has_prim_out` 标志，仅一次）。scratch 验证：head+补丁 `main` 23/23 PASS、`nin0`/`outbuf-short`/`opendir-nout0` 三个 probe 均 ASan 干净并回 `result=14`；base+补丁同样 ASan 干净。
6. **与 PR #31 commit 3（`a5a4ed4`, listener resilience）**：代码**文本/行不重叠**（commit 3 只动 `invoke_requested_procedure`/`run_fastrpc_listener`/新增 `alloc_error_outbufs`/`reply_error`，不改 `count_sizes4`/`alloc_outbufs4`）；但**错误回复语义依赖 commit 3**：在 head 上补丁命中后走 `reply_error(AEE_EBADPARM)` 并继续服务；在 base 上补丁命中后走既有 fatal 路径（`return 1`、不发回复、listener 退出，与 base 上所有 signature mismatch 行为一致）。
7. **建议**：**单独 PR 修 issue #33**（基于 main `3702396`，两枚独立 commit），不并入 #31。理由与备选见 §5：issue #33 正文原本就写「separate from PR #31」；#31 已用 head `0caaeaa` 上机验证且待发草稿明确写「#33 not fixed here」；把修复并入需重写草稿/重跑 gate/可能重上机，且维护者已对 #31 体量与 LLM 参与有保留。若维护者要求并入，同一补丁可干净落到 `0caaeaa` 之上（scratch 已验证）。

## 1. 源码与复现材料（只读）

- **head** `/tmp/hexagonrpc-pr31-rework-20261226`（`writable-overlay-rework`，HEAD `0caaeaa`；`hexagonrpcd/listener.c` 709 行，`git log 3702396..HEAD` 5 枚 commit；`count_sizes4`/`alloc_outbufs4` 与 base 逐字节同源）。
- **base** `git show 3702396:hexagonrpcd/listener.c`：`inbufs[0]` 在 base 行 **103-104**，`curr_outbuf->s = size` 在 base 行 **360**（issue #33 及 12-24 报告引用的 base 行号）；head 对应行 **107-108** 与 **364**（行号位移来自 commit 2/3）。
- 已存在的 ASan 产物（gitignored，无需重编即可复现）：
  - `device/out/hexagonrpc-pr31-rework-20261226/test_listener_malformed.x86.asan`（sha256 `b2f3ec53…`，head 源码构建）
  - `device/out/hexagonrpc-pr31-rework-20261226/src-static/`（head 源码副本，`libhexagonrpc/meson.build` 的 `shared_library→library` 仅副本改动）
  - harness 源码（入库）：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/test_listener_malformed.c`（mode `main`/`nin0`/`outbuf-short`）
  - aarch64 静态桩（设备用）：`device/out/…/test_listener_malformed.aarch64.static`（sha256 `37a6ef78…`）
- 本轮 scratch（新目录，未改任何既有文件）：`/tmp/hexagonrpc-issue33-verify/`
  - `listener.orig.c` = head `src-static/hexagonrpcd/listener.c`（sha256 `f4d26ea0…`）
  - `src/hexagonrpcd/listener.c` = 打补丁后（sha256 `80c3f3ca…`），diff `issue33-listener.diff`（sha256 `9f6b0572…`）
  - `listener.base.c` / `listener.base.patched.c` = base 与 base+补丁
  - 可执行：`test_unpatched.asan`、`test_patched.asan`、`base.asan`、`base.patched.asan`、`head.plain`、`extra_unpatched.asan`、`extra_patched.asan`

## 2. 两条 OOB 的精确分析

### 2.1 OOB-A：`count_sizes4` 在 `n_in=0` 时越界读（issue #33 第一条；head `listener.c:107-108`）

**触发输入条件**
- `sc` 的 `REMOTE_SCALARS_METHOD(sc) < 31`（免扩展方法号检查；`>=31` 分支在 `listener.c:593-601` 已先检查 `REMOTE_SCALARS_INBUFS(sc)==0` 并短路，不进入 `count_sizes4`）；
- `REMOTE_SCALARS_INBUFS(sc) == 0`；
- 命中的 `impl->def != NULL && impl->impl != NULL`（`listener.c:623-629`），且 def 需要 prim 输入（`apps_std`/`remotectl`/`apps_mem` 所有 def 均需要，见 §2.3）；
- 任何 `n_out`（不敏感）。最小复现：`sc = REMOTE_SCALARS_MAKE(4, 0, 2)`（method 4 = `apps_std_fread`，def 见 `hexagonrpcd/interface/apps_std.c:63-76`）。

**调用链（head）**
`run_fastrpc_listener`（`listener.c:657`）→ `return_for_next_invoke`（`listener.c:685`）→ `inbuf_decode_start(sc)`（`iobuffer.c:131-156`，`n_inbufs=0` 时 `malloc(sizeof(*inbufs)*0)` 即 `malloc(0)`，第 146 行；返回的 `ctx->inbufs` 未初始化内容；`n_inbufs==0` 时允许为 NULL）→ `inbuf_decode`（`iobuffer.c:169-189`：`while (off < len && ctx->idx < ctx->n_inbufs)` 因 `idx=0 < 0` 为假，不消费任何字节）→ `inbuf_decode_is_complete`（`iobuffer.c:166-168`：`0 >= 0` 为真）→ `inbuf_decode_finish` 返回该 `malloc(0)` 指针（`decoded`）→ `invoke_requested_procedure`（`listener.c:575`）→ `count_sizes4(def, REMOTE_SCALARS_INBUFS(sc)=0, n_out, decoded)`（`listener.c:631`）→ 第 107 行 `const void *pos = inbufs[0].p;` 读 8 B、第 108 行再读 `inbufs[0].s` 8 B：**越界读 16 B**。

**根因**
`count_sizes4` 的契约是「`inbufs[0]` 是 primitive 输入缓冲」（`pos/end` 由它派生，`curr_inbuf = &inbufs[1]`），但函数入口没有验证 `n_inbufs >= 1`。上游 `libhexagonrpc/hexagonrpc.c:620-637`（`count_args`）的编码侧语义是：def 只要有 prim 输入（`n_prim_in != 0`）就 `n_inbufs++`，所以合法调用 `n_in >= 1`；`inbuf_decode_start` 在 `n_in=0` 时不做任何「请求非法」判断，于是畸形 `sc` 把零长 `decoded` 数组送进了假定至少 1 项的 `count_sizes4`。

**为什么 ASan 确定、而设备 rc=0 是 UB**
- ASan 拦截的是「对 `malloc(0)` 区域的 16 字节读」，无论内容是什么都必然越界，所以是确定性的 heap-buffer-overflow（本轮复跑：`0x…0018 is located 7 bytes after 1-byte region`，`READ of size 8`，`listener.c:107`）。
- 普通运行（无 sanitizer）没有内存边界检查：`malloc(0)` 返回非 NULL 指针（glibc/musl 均如此；C 标准允许返回 NULL），`inbufs[0]` 读到的是相邻堆元数据/残留字节。设备（TB322FC musl）那次探测里，读到的 `end = p + s` 恰好让后续 `pos > end` 校验失败，于是走 `count_sizes4` 返回 -1 → `reply_error(AEE_EBADPARM)` → `rc=0`、`result=14`、`outbufs_len=24`。这是**未定义行为下的一次偶然结果**，不是安全：
  - 若残留的 `s >= 8`（fread def 在 `msg_id<=30` 时只需 `pos+4<=end` 即可过 `WORD` 与 `OUT_BLOB_SEQ` 的 `pos` 检查），`count_sizes4` 会返回 **0**，随后 `alloc_outbufs4` 再读 `inbufs[0].p`（`listener.c:293`）并解引用 `*(const uint32_t *)prim_in`（`listener.c:361`）——变成**对垃圾地址的任意读/崩**（更严重）；
  - 若 libc 的 `malloc(0)` 返回 NULL（标准允许，`inbuf_decode_start` 对 `n_inbufs==0` 也接受 NULL），`inbufs[0].p` 是 **NULL 解引用**。
- 因此设备 `rc=0` 不能作为「已防护」证据；上游必须按 ASan/代码路径判缺陷。

### 2.2 OOB-B：`alloc_outbufs4` 越界写（issue #33 第二条；head `listener.c:364-365`，同步覆盖 `:404-405`）

**触发输入条件**
- def 含至少一个 `HRPC_ARG_OUT_BLOB`（或 `OUT_TYPE`；树内所有输出 def 都含 `OUT_BLOB`）；
- `REMOTE_SCALARS_OUTBUFS(sc)` 恰好等于 `OUT_BLOB_SEQ`（及 `OUT_TYPE_SEQ` 内层）个数，即**缺少 `out[0]` 原始输出槽位**的 1 个额度；
- 输入侧合法（使 `count_sizes4` 的输入检查都通过）。
- 最小复现（既有 probe）：method 4 `fread` def（`WORD 4`, `OUT_BLOB 4`, `OUT_BLOB 4`, `OUT_BLOB_SEQ 1`；合法 `n_out=2`），`sc=REMOTE_SCALARS_MAKE(4,1,1)`，`inbufs=[fd=5][size=4]`（8 B prim）。
- **本轮新发现的同根因变体**：def 只有 `OUT_BLOB`、无 `OUT_BLOB_SEQ`（method 26 `opendir` = `BLOB_SEQ 1 + OUT_BLOB 8`，合法 `n_out=1`），`sc=REMOTE_SCALARS_MAKE(26,2,0)`、`inbufs=[count=1]["/"]`、`n_out=0`。

**调用链（head）**
`invoke_requested_procedure`（`listener.c:575`）→ `count_sizes4(...)`（`:631`）返回 0（未拒绝）→ `alloc_outbufs4(def, decoded, n_out)`（`:644`）→ `out = calloc(n_outbufs, sizeof(*out))`（`:300`；`n_out=1` → 16 B 区域；`n_out=0` → `calloc(0)`）→ 保留原始输出槽位循环（`:304-310`）看到 `OUT_BLOB` 把 `curr_outbuf = &out[1]`（`:307`）→ 第二循环处理 `case HRPC_ARG_OUT_BLOB_SEQ`（`:360`）：
- `size = *(const uint32_t *)prim_in; size *= def->args[i].d;`（`:361-362`）
- `curr_outbuf->s = size;`（`listener.c:364`）← **ASan OOB WRITE of size 8（0 bytes after 16-byte region）**
- `curr_outbuf->p = malloc(size);`（`:365`）← 第二个 8 B OOB 写（若 364 未崩）
- `curr_outbuf++`（`:369`）
最后 `prim_out_size != 0` 写 `out[0]`（`:403-408`）。对 `n_out=0` 的 opendir 变体，`calloc(0)` 区域上在 `:404-405` 写 `out[0].s/p`（ASan OOB WRITE at `:404`）。

**根因**
`count_sizes4` 对输出计数的语义与 `alloc_outbufs4` 的布局不一致：
- `alloc_outbufs4` 在 `HRPC_ARG_OUT_BLOB`/`OUT_TYPE` 存在时**预留 `out[0]` 为原始输出缓冲**（`:304-310`），`OUT_BLOB_SEQ`/`OUT_TYPE_SEQ` 从 `out[1]` 起写（`:360-397`）；这与编码侧 `count_args`（`libhexagonrpc/hexagonrpc.c:635-636`：`if (count->n_prim_out) count->n_outbufs++`）一致，故合法 `fread` 是 `n_out = 1(prim) + 1(seq) = 2`；
- `count_sizes4` 的 `case HRPC_ARG_OUT_BLOB:`（`listener.c:181-182`）只有 `break;`：既不检查 `n_outbufs >= 1` 也不扣减；`OUT_BLOB_SEQ`（`:192-201`）只检查/扣减自身那 1 个。于是 `n_out=1`（或 opendir 的 `n_out=0`）通过校验，`alloc_outbufs4` 按「预留 `out[0]`」的布局写到数组外。
- 注意**不是每个 OUT_BLOB 扣 1**：多个 OUT_BLOB 共享同一个 `out[0]`（`prim_out_size` 累加，`:347-349`, `:403`），所以必须用「仅首次扣 1」的 `has_prim_out` 标志；若写成每遇到 `OUT_BLOB` 就 `n_outbufs--`，会错误拒绝 `fread`/`stat` 等合法调用（`fread` 有 2 个 OUT_BLOB、`stat` 有 13 个）。

**为什么 ASan 确定、而设备 rc=139**
- ASan 的越界写是确定性的（`WRITE of size 8` 紧邻 16 B 分配区之后；本轮复跑与 12-24 主机读一致）。
- 设备（aarch64 musl 静态桩）实测 `outbuf_short_rc=139`（SIGSEGV）：`calloc(1, 16)` 后写 `out[1].s`（偏移 16 B）落到不可写/损坏的堆边界，进程直接段错误；没有 sanitizer 时该写的后果取决于堆布局（可能静默破坏堆、被后续 `malloc` 检测到、或段错误），同样是 UB，不能依赖 `rc` 判定。
- 在真实 daemon 中，DSP 若发来少 outbuf 的签名，同一条路径会让运行中的 `hexagonrpcd` 崩溃（不是「回错误后继续」），这与 PR #31 commit 3 的目标直接冲突。

### 2.3 相关调用链与边界/整数检查缺口清单

| # | 位置（head 行号） | 缺口 | 是否本轮最小补丁范围 | 备注 |
|---|---|---|---|---|
| G1 | `listener.c:107-110` `count_sizes4` | `n_inbufs == 0` 未拒绝，读 `inbufs[0]`/构造 `&inbufs[1]` | **是（OOB-A）** | 所有可 dispatch def 均需 prim 输入（见下） |
| G2 | `listener.c:181-183` `count_sizes4` | 原始输出槽位（`OUT_BLOB`/`OUT_TYPE`）不计入 `n_outbufs` | **是（OOB-B，含 opendir 变体）** | 需 `has_prim_out` 仅首次扣 1 |
| G3 | `listener.c:183-191` + `:350-359` TYPE 路径 | `OUT_TYPE` 内层若无 `BLOB` 则编码侧不计 prim out、但 `alloc_outbufs4` 仍预留 `out[1]` 起；TYPE/TYPE_SEQ 两边计数不完全对称 | 否（latent） | 树内所有 def 的 `n_inner_types=0`、无任何 `HRPC_ARG_TYPE*`/`OUT_TYPE*` 实参（grep 验证），当前不可达 |
| G4 | `listener.c:166,183,212` / `:351` 等 | `def->inner_types[def->args[i].d]` 未检查 `d < def->n_inner_types` | 否（latent） | def 是编译期表，非攻击面；若未来 IDL 写错会 OOB 读表 |
| G5 | `listener.c:149` | `size = *(const uint32_t *)pos * def->args[i].d;` 两个 `uint32_t` 相乘按 32 位回绕后再赋给 `size_t`（编码侧 `hexagonrpc.c` 显式 `(size_t)`）；32 位回绕可让 `curr_inbuf->s == 回绕值` 通过校验 | 否（latent；建议另加 `(size_t)` 强化，可顺带） | 树内 `BLOB_SEQ` 的 `d` 均为 1，当前不可达回绕；`count_sizes_in_type4`（`:59-60`）因先赋给 `size_t` 在 64 位安全 |
| G6 | `listener.c:192-201` / `:304-310` | 多给 outbuf（`n_out` 大于所需）被容忍并通过（`fread_extra_outbuf` 23 矩阵已固化该语义）；多给 inbuf 也被容忍 | 否（保持现状） | 多余项被 `calloc` 清零、`outbufs_encode` 对 `s=0` 不拷贝，无越界；若要收紧为「必须相等」需另评估兼容性 |
| G7 | `listener.c:293` `alloc_outbufs4` | 函数入口也假设 `inbufs[0]` 存在（读 `prim_in = inbufs[0].p`）；若未来有 `n_args==0` 的 def 被 listener dispatch，`n_in=0` 仍会在此越界读 | 否（被 G1 的严格 `return -1` 挡住当前可达路径） | 树内 `n_args==0` 的 def 只有 `adsp_listener_init2`/`adsp_default_listener_register`（前向调 DSP 用），不在 hexagonrpcd listener 的 3 个 iface 中（`rpcd.c:208-215`：localctl/apps_std/apps_mem） |
| G8 | `listener.c:645` `invoke_requested_procedure` | `alloc_outbufs4` 返回 NULL 且 `n_out==0` 时仍调 `impl(..., outbufs=NULL)` | 否（既有；当前无 OUT 的 def（fclose/fseek/fsync/fremove）impl 均不解引用 outbufs；G2 修复后任何「有 OUT 但 n_out=0」已在校验阶段拒绝） | 观察项 |
| G9 | `iobuffer.c:219` `outbufs_encode` | 零长 outbuf 条目的 4 B size 后 padding 不写，回复 `outbufs_len > encoded_written`（带未初始化堆字节） | 否（既有观察项，12-24 报告已记） | 不越界，影响低 |
| G10 | `listener.c:685-703` `run_fastrpc_listener` | fatal break 时最后一条 `returned` 未 `iobuf_free`（12-24 LSan 45 B/3 allocs） | 否（既有） | 退出路径小尾巴 |

**为什么 `n_inbufs==0` 可以一律拒绝（G1 的严格判定依据）**：listener 侧可 dispatch 的 def 枚举如下，全部以 prim 输入开头（`count_args` 必有 `n_prim_in>0` → `n_inbufs>=1`）：
- `remotectl_open_def`：`BLOB_SEQ, OUT_BLOB, OUT_BLOB_SEQ, OUT_BLOB`（`libhexagonrpc/interface/remotectl.c:25-38`）
- `remotectl_close_def`：`WORD, OUT_BLOB_SEQ, OUT_BLOB`（`:40-53`）
- `apps_std` 全部 18 个 def（`hexagonrpcd/interface/apps_std.c`）：均为 `WORD`/`BLOB`/`BLOB_SEQ`+`OUT_*` 组合；无纯 `OUT_*` def
- `apps_mem_request_map64_def`：6×`WORD` + 2×`OUT_BLOB`（`hexagonrpcd/interface/apps_mem.c:24-43`）
- `n_args==0` 的 def（`adsp_listener_init2_def`、`adsp_default_listener_register_def`，`hexagonrpcd/interface/adsp_listener.c:24-31`、`adsp_default_listener.c`）不属于 listener 的 ifaces（`rpcd.c:196-215`），不会被 `invoke_requested_procedure` 触达；即便将来触达，`n_in=0` 应被拒绝而不是让 `alloc_outbufs4` 读 `inbufs[0]`（G7）。

## 3. 最小上游补丁设计

### 3.1 修法（diff 对 base/head 同源；下面是 head 上的行号）

```diff
--- a/hexagonrpcd/listener.c
+++ b/hexagonrpcd/listener.c
@@ -104,15 +104,28 @@
 			const struct fastrpc_io_buffer *inbufs)
 {
 	const struct hrpc_inner_type_def_interp4 *inner_type;
-	const void *pos = inbufs[0].p;
-	const void *end = (const char *) inbufs[0].p + inbufs[0].s;
-	const struct fastrpc_io_buffer *inbufs_end = &inbufs[n_inbufs];
-	const struct fastrpc_io_buffer *curr_inbuf = &inbufs[1];
+	const void *pos, *end;
+	const struct fastrpc_io_buffer *inbufs_end, *curr_inbuf;
 	size_t size, i, j;
 	const void *inner_pos;
 	const void *inner_end;
+	bool has_prim_out = false;
 	int ret;
 
+	/*
+	 * inbufs[0] is the primitive input buffer.  Every definition the
+	 * listener serves starts with one, so a request that announces zero
+	 * input buffers cannot match: reject it instead of reading inbufs[0]
+	 * past the caller's array.
+	 */
+	if (n_inbufs == 0)
+		return -1;
+
+	pos = inbufs[0].p;
+	end = (const char *) inbufs[0].p + inbufs[0].s;
+	inbufs_end = &inbufs[n_inbufs];
+	curr_inbuf = &inbufs[1];
+
 	if (def->msg_id > 30)
 		pos = (const uint32_t *) pos + 1;
 
@@ -179,8 +192,29 @@
 
 				break;
 			case HRPC_ARG_OUT_BLOB:
+				/*
+				 * All OUT_BLOB arguments share out[0], the
+				 * primitive output buffer, so consume one outbuf
+				 * for the first one only.  alloc_outbufs4()
+				 * starts indexing at out[1] once an OUT_BLOB or
+				 * OUT_TYPE argument is present, so accepting a
+				 * signature without that buffer would let it
+				 * write past the array.
+				 */
+				if (!has_prim_out) {
+					if (n_outbufs == 0)
+						return -1;
+					n_outbufs--;
+					has_prim_out = true;
+				}
 				break;
 			case HRPC_ARG_OUT_TYPE:
+				if (!has_prim_out) {
+					if (n_outbufs == 0)
+						return -1;
+					n_outbufs--;
+					has_prim_out = true;
+				}
 				inner_type = &def->inner_types[def->args[i].d];
 				ret = count_sizes_out_type4(inner_type,
 							    &n_outbufs,
```

要点：
- `bool` 在 head 已有 `#include <stdbool.h>`（commit 3 加入）；若 base `3702396` 单独投递，需在 `listener.c` 头部显式补 `#include <stdbool.h>`（base 目前仅经 `libhexagonrpc/hexagonrpc.h` 间接包含；scratch 已证可直接编译）。
- 语义不变项：合法请求的 `n_in/n_out` 完全不受影响（`fread` `n_in=1,n_out=2` 等）；`fread_mismatch_nout0`（`n_out=0`）在补丁前由 `OUT_BLOB_SEQ` 检查拒绝、补丁后由 `OUT_BLOB` 首次检查拒绝，结果相同；`fread_extra_outbuf`（`n_out=3`）仍被接受（多余 1 个额度留给后续扣减）；`fremove_mismatch_extra_outbuf`（def 无 OUT、`n_out=1`）仍被接受。
- 顺带可选强化（**未含在上面 diff**，建议作为单独 commit 或注释项）：G5 `size = (size_t) *(const uint32_t *)pos * def->args[i].d;`、G7 `alloc_outbufs4` 入口用 `n_inbufs` 守卫。它们不妨碍本次两处 OOB 的最小修复。

### 3.2 建议提交形式：两枚独立 commit

**commit 1（OOB-A）**
```
hexagonrpcd: listener: reject requests that announce zero input buffers

count_sizes4() reads inbufs[0] to locate the primitive input buffer
without checking n_inbufs, so a request whose scalar signature announces
zero input buffers makes it read past the decoded inbuf array (a
one-byte malloc(0) region handed out by inbuf_decode_start()).  Every
definition the listener serves starts with a primitive input buffer, so
reject n_inbufs == 0 up front; invalid requests then return AEE_EBADPARM
instead of reading uninitialized heap.

Fixes: https://github.com/linux-msm/hexagonrpc/issues/33 (part 1)
Assisted-by: pi
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

**commit 2（OOB-B，含 opendir 变体）**
```
hexagonrpcd: listener: account for the primitive output buffer

alloc_outbufs4() reserves out[0] for the primitive output buffer as soon
as a definition contains OUT_BLOB or OUT_TYPE, and starts OUT_BLOB_SEQ
output buffers at out[1].  count_sizes4() did not consume an outbuf for
OUT_BLOB/OUT_TYPE at all, so a request whose OUTBUFS scalar omits that
slot passed validation and alloc_outbufs4() wrote past the calloc()ed
array (e.g. fread with n_out=1, or opendir with n_out=0).

Consume one outbuf for the first OUT_BLOB/OUT_TYPE only: all OUT_BLOB
arguments share the same out[0] buffer.  Requests that do not announce
the primitive output buffer now fail validation with AEE_EBADPARM.

Fixes: https://github.com/linux-msm/hexagonrpc/issues/33 (part 2)
Assisted-by: pi
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```
（若维护者偏好极小改动，也可以合并成一枚 `hexagonrpcd: listener: validate buffer counts in count_sizes4()`；两处 hunk 性质独立、可分别 review/drop，建议保留两枚。commit message 需按仓内 `upstream-gate` 口径带 AI 披露 + trailer；实际发送前须经用户放行。）

## 4. 与 PR #31 commit 3（`a5a4ed4`）的重叠/依赖判定

- **代码重叠：无。** commit 3 的 diff（`git show a5a4ed4 -- hexagonrpcd/listener.c`）只新增/改 `alloc_error_outbufs`、`reply_error`、`invoke_requested_procedure` 的分支与 `run_fastrpc_listener` 的 inbuf 复用；`count_sizes4` 与 `alloc_outbufs4` 在 `git diff 3702396..HEAD -- hexagonrpcd/listener.c` 中 0 改动。本补丁的 hunk 位于 `count_sizes4` 函数头 + `case HRPC_ARG_OUT_BLOB/OUT_TYPE`，与 commit 3 的 hunk 相隔 ~400 行，`git am`/merge 无冲突（scratch 中已直接应用到 head 源码并构建通过）。
- **行为依赖：仅「错误回复 + 继续服务」这一步依赖 commit 3。**
  - head（含 commit 3）+ 补丁：`count_sizes4` 返回 -1 → `listener.c:632-642` 调 `reply_error(..., AEE_EBADPARM, ...)` → 回 `result=14`、按 def 生成错误 outbufs，listener 继续服务（scratch 实测：`nin0` `result=14 outbufs_len=24`、`outbuf-short` `result=14 outbufs_len=16`、`opendir-nout0` `result=14 outbufs_len=0`，均 ASan 干净；`main` 23/23 PASS）。
  - base（`3702396`）+ 补丁：`count_sizes4` 返回 -1 → base 的 `invoke_requested_procedure` 走既有 `*result = AEE_EBADPARM; return 1;` → `run_fastrpc_listener` 直接 break，**不发回复**、listener 退出（scratch 实测：`driver: ret=1 requests=1 replies=0 impl_calls=0`，ASan 干净）。这与 base 上所有 signature mismatch 的既有行为一致，**不是新回退**；OOB 已消除。
  - `reply_error`/`alloc_error_outbufs` 对「`n_out` 比 def 少」的输入是安全的：`alloc_error_outbufs` 在 `n_outbufs == 0` 时提前返回（`listener.c:515`），不会写 `out[0]`（`opendir-nout0` 实测 `outbufs_len=0` 无 ASan 报错）。
- **结论**：修 OOB 本身**不依赖** commit 3；只有「畸形请求回 EBADPARM 并继续服务」依赖 commit 3。两者组合起来语义最完整，#31 若合入则 #33 的体验闭环；#31 若被 drop，单独 PR 仍应把「不崩溃」作为最低目标。

## 5. 建议：单独 PR 修 issue #33（不并入 #31）

**主建议：以 main `3702396` 为基准备两枚 commit 的独立 PR（标题如 `hexagonrpcd: listener: validate buffer counts in count_sizes4`，正文 `Fixes #33`），不合入 #31。** 依据：

1. **issue #33 的既有口径**：12-24 已发出的 issue 正文写明 "I can send a patch for the listener validation if you want (separate from PR #31)."；PR #31 待发 `PR-BODY.md`/`COMMENT.md` 也明写 "Not fixed here, tracked in #33"。并入 #31 需要改已过 gate preflight（receipt TTL 已过期）的草稿并重跑 preflight，且与已发出的口径不一致。
2. **#31 已完成设备验证**：head `0caaeaa` 的 attach/restore/malformed 桩 23/23/restore 491/491 已上机 PASS（报告 `hexagonrpc-pr31-rework-device-20261226.md`）；追加修改会使已回填的读数（binary sha `4bc00e33…`、malformed 桩 23/23、issue #33 仍复现）过期，需要重新构建/重新上机/重新回填，返工面大。
3. **体量与评审风险**：维护者 `flamingradian` 已在 #31 评论表示对 LLM 参与与集成方式有保留；把 #33 塞进这个已被质疑的大 PR 会增加被整体搁置的概率，而 #33 是独立可审的小补丁（~30 行 + 测试）。
4. **合并冲突可控**：两处 hunk 与 commit 3 不重叠；若 #31 先合入，单独 PR rebase 到新的 main 只需重放两 hunk。若 #31 被 drop，单独 PR 仍然成立（最低目标 = OOB 消除 + 既有 mismatch fatal 行为）；如维护者要求「回错误后继续」，可引用 #31 commit 3 的 `reply_error` 思路，届时再并入。
5. **对 #31 的备选（若维护者回帖要求并入）**：把相同两枚 commit cherry-pick 到 `0caaeaa` 之上作为 commit 6/7（scratch 已验证直接应用可用），并更新 PR body 的 "Not fixed here" 一句。**不主动这么做**，等维护者意见。

独立 PR 的边界说明（写进 PR 描述，避免误导）：
- 在 main 上畸形请求仍走既有 fatal mismatch 路径（listener 退出、不发回复），本 PR 只消除 OOB；与 PR #31 commit 3 组合后变为 `reply_error(AEE_EBADPARM)` 并继续服务（可注明 "tested on top of #31's listener-resilience commit"）。
- 不改变协议，不改变合法请求的 `n_in`/`n_out` 语义；额外 outbuf 仍被容忍。

## 6. 测试用例与 ASan 复现命令

### 6.1 既有 ASan 复现（不重编，直接跑现成二进制）

```sh
OUT=/home/xuqianhui/y700-elden/device/out/hexagonrpc-pr31-rework-20261226
# OOB-A（n_in=0）：head ASan → heap-buffer-overflow READ listener.c:107
ASAN_OPTIONS=detect_leaks=0 "$OUT/test_listener_malformed.x86.asan" nin0
# OOB-B（n_out 短）：head ASan → heap-buffer-overflow WRITE listener.c:364
ASAN_OPTIONS=detect_leaks=0 "$OUT/test_listener_malformed.x86.asan" outbuf-short
```
本轮实跑结果（2026-12-26）：
- `nin0`：`READ of size 8` `listener.c:107` `in count_sizes4`，`0x…0018 is located 7 bytes after 1-byte region`（`inbuf_decode_start` `iobuffer.c:146` 分配）；
- `outbuf-short`：`WRITE of size 8` `listener.c:364` `in alloc_outbufs4`，`0 bytes after 16-byte region`（`calloc` at `listener.c:300`）；
- 退出码均 1（ASan 报告后中止）。

### 6.2 从源码重建 ASan harness（本轮 scratch 用命令）

```sh
SRC=/home/xuqianhui/y700-elden/device/out/hexagonrpc-pr31-rework-20261226/src-static   # head 源码副本（只读引用）
HARNESS=/home/xuqianhui/y700-elden/kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/test_listener_malformed.c
gcc -O0 -g -Wall -Wextra -Wno-unused-parameter -fsanitize=address,undefined \
    -I "$SRC/hexagonrpcd" -I "$SRC/include" \
    "$HARNESS" "$SRC/hexagonrpcd/listener.c" "$SRC/hexagonrpcd/iobuffer.c" \
    "$SRC/hexagonrpcd/interface/apps_std.c" "$SRC/hexagonrpcd/interface/adsp_listener.c" \
    -o test_listener_malformed.x86.asan
```
（stdlib 原生 x86_64 gcc 15.2；`-Wall -Wextra` 0 warning。base 复现则把 `listener.c` 换成 `git -C /tmp/hexagonrpc-pr31-rework-20261226 show 3702396:hexagonrpcd/listener.c > listener.base.c`。）

### 6.3 本轮 scratch 验证读数（补丁前后）

| 构建 / 模式 | 未打补丁 | head+补丁 | base+补丁 |
|---|---|---|---|
| `main`（既有 23-case 矩阵） | 23/23 PASS（ASan；见既有 host-checks） | **23/23 PASS**（`MALFORMED_LISTENER_CASES=23 FAILS=0`） | （base 无 reply_error，矩阵不适用） |
| `nin0`（n_in=0） | ASan `READ listener.c:107`（base：`:103`） | **ASan 干净**，`method 4: invoked with 0/2 buffers, signature mismatch`，`OBS probe_nin0_fread result=14 outbufs_len=24` | ASan 干净，`ret=1 requests=1 replies=0 impl_calls=0`（既有 fatal） |
| `outbuf-short`（fread n_out=1） | ASan `WRITE listener.c:364`（base：`:360`）；无 ASan 的 x86 平跑：`result=0`、`impl_calls=1`（堆破坏） | **ASan 干净**，`method 4: invoked with 1/1 buffers, signature mismatch`，`OBS … result=14 outbufs_len=16` | ASan 干净，`ret=1 replies=0 impl_calls=0` |
| `opendir-nout0`（本轮新增 probe；method 26 n_in=2 n_out=0） | ASan `WRITE listener.c:404` | **ASan 干净**，`method 26: invoked with 2/0 buffers, signature mismatch`，`OBS … result=14 outbufs_len=0` | （未单跑；同理由 G2 覆盖） |

命令（scratch 内）：
```sh
cd /tmp/hexagonrpc-issue33-verify
ASAN_OPTIONS=detect_leaks=0 ./test_patched.asan main      # 23/23 PASS
ASAN_OPTIONS=detect_leaks=0 ./test_patched.asan nin0      # result=14, clean
ASAN_OPTIONS=detect_leaks=0 ./test_patched.asan outbuf-short
ASAN_OPTIONS=detect_leaks=0 ./extra_unpatched.asan opendir-nout0   # OOB at :404
ASAN_OPTIONS=detect_leaks=0 ./extra_patched.asan opendir-nout0     # result=14 clean
ASAN_OPTIONS=detect_leaks=0 ./base.patched.asan nin0               # ret=1 clean
```
补丁文件：`/tmp/hexagonrpc-issue33-verify/issue33-listener.diff`（sha256 `9f6b0572…`）；补丁前/后 `listener.c` sha256 `f4d26ea0…` → `80c3f3ca…`；base 原/补 `dba69160…` → `38d9e5b8…`。

### 6.4 建议的上游回归测试（C 用例）

上游目前没有 listener 单元测试（`tests/` 只有 iobuffer/hexagonfs/overlay/rpcd_builder/apps_std/hexagonrpc，`tests/meson.build` 无 listener 目标）。建议新增 `tests/test_listener.c`（或 `tests/test_listener_bounds.c`），用与本地 harness 相同的 **stub `hexagonrpc()` 传输**（`run_fastrpc_listener()` 只经 `hexagonrpc()` 的 `adsp_listener_init2`/`next2` 两个 def，桩可在 ~200 行内实现），最小 case 集：

1. `zero_inbufs_fread_rejected`：`sc=REMOTE_SCALARS_MAKE(4,0,2)`、无 inbuf；期望 `impl` 未被调用；在 #31 head 上断言 `result == AEE_EBADPARM` 且回复 outbuf 形状 `[8,0]`（`outbufs_len=24`）；在 main 上断言 `run_fastrpc_listener` 返回 1、无回复（既有 mismatch fatal）。
2. `short_outbufs_fread_rejected`：`sc=REMOTE_SCALARS_MAKE(4,1,1)`、prim `[fd=5][size=4]`；断言 `impl_calls == 0`；#31 head：`result == AEE_EBADPARM`、out `[8]`（`outbufs_len=16`）；main：`ret == 1`。**此 case 无需 sanitizer 即可区分**：未修代码 `impl_calls == 1` 且 `result == 0`（本轮 x86 平跑实测），修后 `impl_calls == 0`。
3. `prim_out_missing_opendir_rejected`：method 26 `opendir`、`sc=REMOTE_SCALARS_MAKE(26,2,0)`、`inbufs=[count=1]["/"]`（prim 4 B + seq 1 B）；断言 `impl_calls == 0`、无 ASan；#31 head：`result == AEE_EBADPARM`、`outbufs_len=0`；main：`ret == 1`。
4. `valid_fread_ok`（对照）：`sc=REMOTE_SCALARS_MAKE(4,1,2)`、prim `[fd=5][size=4]`；期望 `result == 0`、`impl_calls == 1`、out 形状 `[8,4]`。
5. `extra_outbuf_tolerated`（对照）：`sc=REMOTE_SCALARS_MAKE(4,1,3)`；期望仍成功（`[8,4,0]`），固化「多余 outbuf 容忍」。
6. （可选）`type_def_latent` 不测（树内无 TYPE def）。

**关于 `n_in=0`（case 1）的测试强度**：该 bug 在普通无 sanitizer 运行时是未定义行为（本轮 x86/设备平跑都侥幸走了 `result=14`，与修后输出相同），所以 case 1 必须靠 **ASan 或 valgrind** 才判定（`tests/meson.build:1-5` 已有 `valgrind` test setup，可加 `test_setup('asan', ...)` 或让 CI 跑 `--setup=valgrind`）；case 2/3 在普通构建即可由 `impl_calls` 与 `result` 确定性判定。为让普通 CI 也能挡 `n_in=0`，可在测试里配合 heap 预填充或直接用 ASan setup；报告如实标注这一限制。

**测试接线的建议（不扩范围）**：`tests/meson.build` 新增 `test_listener` executable（源：`test_listener.c`, `../hexagonrpcd/listener.c`, `../hexagonrpcd/iobuffer.c`, `../hexagonrpcd/interface/apps_std.c`, `../hexagonrpcd/interface/adsp_listener.c`, `../hexagonrpcd/interface/apps_mem.c`，`include_directories: include`）并 `test('listener', test_listener)`；harness 里用 `apps_std_def` 与一个本地 `test_procs[]` 假接口（对齐 method 4/26 槽位）。注意：上游测试里 stub 的 `hexagonrpc()` 与真实 `libhexagonrpc/hexagonrpc.c` 的符号同名——该 executable 不链接 `libhexagonrpc/hexagonrpc.c` 即无冲突（本地 harness 已验证这种独立编译/链接可行）。

## 7. 未证实 / 未解 / 边界

| 项 | 状态 | 说明 |
|---|---|---|
| 真机 DSP 端到端畸形 RPC 注入 | **未证实** | AP 侧无法向 DSP 注入反向调用；设备证据仅 aarch64 静态桩（stub transport）+ 活服务健康读数。本报告未上机（纯离线）。 |
| 补丁后的 aarch64 设备静态桩/真实 daemon 行为 | **未上机** | 本轮只在 x86_64 ASan/无 ASan 与 base/head 验证；aarch64 musl 静态桩需在用户放行后按既有 `device-test` 流程重跑（预计 `nin0`/`outbuf-short` 由 rc=0/139 变为 result=14；`main` 仍 23/23）。 |
| PR #31 维护者是否接受 / 是否要求并入 #33 | **未证实** | 依 §5 建议先独立 PR；备选 cherry-pick 到 `0caaeaa` 已验证可编译。 |
| G3/G4/G5/G7/G8 latent 项 | **未解（非 issue #33 范围）** | TYPE/TYPE_SEQ 路径无 def 使用（`n_inner_types=0`）；`inner_types` 索引未校验；`:149` 32 位乘法回绕；`alloc_outbufs4` 对 `n_args==0` 的 `inbufs[0]` 读；`n_out==0` 传 NULL outbufs 给 impl。均已在 §2.3 列明，建议另开 issue 或随 PR 注释说明，不在最小补丁内。 |
| 上游 CI 是否启用 sanitizer | **未证实** | 需看维护者 CI 配置（本地无仓库 CI 细节）；若普通 CI 无 ASan，case 1 的回归价值受限（case 2/3 仍可确定性拦截）。 |
| 本机 valgrind | 不可用 | `which valgrind` 无输出；宿主用 gcc 15.2 ASan/UBSan 验证。 |
| 设备侧 probe 的 rc=0「侥幸」结论 | 已由本轮源码/ASan 复核，但真机单次样本不构成防护证明 | 依 AGENTS.md：间歇/UB 单次样本无效；设备 `nin0 rc=0` 仅说明该环境下堆残留值恰好使校验失败。 |

## 8. 证据 / 产物指针

- 本报告：`kernel/sensors/reports/hexagonrpc-issue33-oob-analysis-20261226.md`（唯一新增入库文件；无 staged）。
- 只读参考：
  - 源码 `/tmp/hexagonrpc-pr31-rework-20261226`（HEAD `0caaeaa`，工作树干净）
  - `device/out/hexagonrpc-pr31-rework-20261226/`（`test_listener_malformed.x86.asan`、`test_listener_malformed.aarch64.static`、`src-static/`、`host-malformed-x86-asan-main.log`）
  - `kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/test_listener_malformed.c`
  - `kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md`、`kernel/sensors/reports/hexagonrpc-pr31-malformed-rpc-20261224.md`
- 本轮 scratch（不在仓内，重启后可重建）：
  - `/tmp/hexagonrpc-issue33-verify/{listener.orig.c, listener.base.c, listener.base.patched.c, src/hexagonrpcd/listener.c, issue33-listener.diff, test_listener_extra.c}`
  - 日志：`nin0.log`, `short.log`, `base-nin0.log`, `base-short.log`, `base.patched-nin0.log`, `base.patched-short.log`, `patched-main.log`, `patched-nin0.log`, `patched-short.log`, `extra-unpatched.log`, `extra-patched.log`
- 既有 ASan 产物 sha256：`test_listener_malformed.x86.asan` `b2f3ec53f595d0b40e801ddaaad94fc29d72f744d455429550ac9b55ea70dd01`；`test_listener_malformed.aarch64.static` `37a6ef78166142e84acf5b9d904225a7276903e4f9b3a3f3bb07758474d4af32`。
