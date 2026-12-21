# phosh!2005 — guidog 四条代码评审的应答补丁（2026-12-01）

## 来源

- MR：`World/Phosh/phosh!2005`「monitor: Keep power save state consistent when output power setup fails」
- 评审：`guidog` 于 **2026-11-30T21:13:40Z–21:13:47Z** 留 **4 条 inline DiffNote**（+1 条 system note「left review comments」）
- 我方回帖数：**0**（本目录 = 第一轮应答的代码备料）
- 逐字原文取自 `https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005/discussions.json`（网页 JSON，API v4 对该端点 406），
  note id `2952579 / 2952580 / 2952581 / 2952582`，全部锚在 `src/monitor/monitor.c`，`head_sha = 1cee9e7e4ae4e2ab7f4f63e055ffa2cc20eff099`。

| # | note id | 位置（new_line @ head 1cee9e7） | 原文（逐字） | 对应改动 |
|---|---|---|---|---|
| ① | 2952579 | 681（`add_listener` 行） | `This happens in two places now \`constructed\` and here so it should be moved to a common function.` | 抽 `phosh_monitor_request_output_power()`，`constructed` 与本处各调一次 |
| ② | 2952580 | 676（`if (!self->wlr_output_power)` 内层） | `How would that branch be reached? When it is still in use by another client?` | **不改代码**（属举证）；论证见下 §「②的论证」 |
| ③ | 2952581 | 285（注释首段） | `You don't know this for certain and can only assume it so it should be phrased as such.` | 注释改假设语气：`We assume another client holds …` |
| ④ | 2952582 | 288（注释「the only state consistent …」段） | `This is not necessarily true. We can assume \`on\` but the comment is misleading.` | 删掉「the only state consistent with us being able to draw … for the whole session」的断言，改成「我们无法观测面板状态，报 on 只是为了让输入/空闲熄屏继续工作」 |

④ 的锚点在 288 行、正文提到 `on`，与 ③（285 行）同属一段注释；按「同一注释两处措辞都要软化」处理，
若维护者指的是另一句，只需在回帖里补一句澄清，不涉及代码。

## 补丁

`0001-monitor-share-power-save-state-fixup.patch` —— unified diff，`a/` `b/` 前缀齐全，
**基于 MR head `1cee9e7` 的 `src/monitor/monitor.c`**（不是 `main`），`git apply --check` rc=0。
应用到 main 上的 rebase 由下一次 push 时落定（本目录只备料，不 push）。

改动摘要（+26/−21 行）：

1. 新增 `static void phosh_monitor_request_output_power (PhoshMonitor *self)`：
   已有对象则直接返回；否则取 manager、`get_output_power()`、成功时挂 listener。
2. `phosh_monitor_constructed()`：四行请求逻辑替换为一次调用 + 保留原 `g_return_if_fail`。
3. `phosh_monitor_set_power_save_mode()`：同样改为一次调用；返回后仍为空则只同步本地
   mode 并 return（原语义不变）。
4. `wlr_output_power_handle_failed()` 的注释按 ③④ 重写。

## ②的论证（回帖可引用，无需改代码）

- 生成代码 `protocol/wlr-output-power-management-unstable-v1-client-protocol.h:148-156`：
  `get_output_power()` 只返回 `wl_proxy_marshal_flags()` 的结果，**不会**因为别家已占用而返回 NULL。
- wlroots 服务端（0.20.x）`types/wlr_output_power_management_v1.c:155-160`：占用检查是
  `wl_list_for_each(... mgmt->output == output ...)` → `zwlr_output_power_v1_send_failed()`，
  即「已被另一客户端占用」是**异步 failed 事件**，对象本身照样建出来。
- 所以该分支只在 libwayland 建 proxy 失败（内存不足一级）时到达，与 `constructed` 里既有的
  `g_return_if_fail (self->wlr_output_power)` 同一性质；保留它是因为紧接着要
  `add_listener`，空指针会崩。若维护者更希望去掉，可改成调用后不解引用并让 failed 路径兜底 —— 待其表态。
- **不可达性无法静态证明**（`wl_proxy_marshal_flags` 的失败不可在源码层枚举），回帖里按「仅是分配失败兜底」表述。

## 编译门

本机 `meson`/`ninja` 可用，且有 `/tmp/phosh-mr-20261130/_b`（base `726bf75`，aarch64 交叉）配置好的 build，
对 **打过补丁的 `monitor.c`** 复用其 `compile_commands.json` 参数编译：**rc=0，`monitor.c` 自身 0 warning/0 error**
（stderr 里只有 sysroot 头文件的 `-Wredundant-decls` 存量噪声，与本改动无关）。
完整复跑命令见 `archive/20261219-reports-old/phosh2005-review-reply-20261201.md`。

## 未做 / 待确认

- **未 push、未改上游任何东西**；不含 `Signed-off-by`/`Assisted-by` trailer —— 由下一次 commit 生成时按政策加
  （`Assisted-by: pi coding agent (LLM)` 在 commit 尾 + MR 描述末）。
- ② 的「是否干脆去掉该分支」等维护者表态，不在本补丁内定。
- ④ 的具体锚定句有歧义（288 行 vs 293 行 `set_power_mode(..., ON)`）；代码侧已把两处措辞同时软化，回帖不追问。
- 未跑完整 `ninja`（只做单文件编译门）；未上机验证（本次为纯重构 + 注释）。
