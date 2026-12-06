# droidloom 61 vs 55 composer 指令流差分（第三十一轮 lane A）

- 轮次：2026-12-06 第三十一轮 lane A（纯主机离线；无设备动作）
- 承接：`reports/droidloom-composer-abi-r30-20261206.md`（ABI 六面 NO-DIFF）+ `TASKS/next/T104.md` §下一步 1
- 对象：`out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so`（sha 见 T104 引用的 r30 报告；本轮复核未变）
- 判据脚本（已入仓）：`scripts/droidloom-composer-diff/`（`extract2.sh` 抽函数、`surface.sh` 全符号面、`calls.sh` 调用集合差分、`run.sh` 一键复跑）；产物落 `out/droidloom-composer-abi-20261206/fdiff/`
- 门禁：`bash .pi/plans/2026-12-06-第三十轮-composer-ABI-limbus-bootimage-磁盘余量/gate.sh --all`（rc=0）

## 0. 结论行

1. **答案：61 没有读「55 路径永不写入」的字段偏移。** 两版 `Composer` 的布局差（+0x20）全部落在 **composer 自己分配的堆对象**里；跨 dylib 的按值类型尺寸逐字不变（`TaskWindow` 0x160→0x180 的 +0x20 增量**恰好等于** Composer 的 +0x20，说明里面的 `ReservedTaskWindowSpec`/`Option<TaskWindowSpec>` 没长）。
2. **真差异是调用契约，不是布局**：`Composer::cancel_unsubmitted_target` 的 5 处调用点在 61 被换成了 `Composer::configure`（`TaskWindowSet::{reserve,bind_task}`、`hwc3::Session::execute_commands`、`task_control` 的 reserve/bind_task 全一致）。即 61 把「回滚未提交 target」的路径改成了「重新 configure 显示」。
3. 因此 T104 x12（55 树 + 只叠 61 composer）的 FAIL **不是内存越界、不是符号缺失，而是行为**：55 的 aidl 只按 55 的 AIDL 契约驱动这批新 configure 路径，缺少 61 期望的刷新率/模式输入。
4. `present_display` / `accept_display_changes` 两个函数**零新增指令形状**：前者形状 diff 只有 2 条指令的 `ldr↔ldur` 编码等价替换（同一地址对），后者 0 条。

## 1. 方法与可复跑

```sh
cd out/droidloom-composer-abi-20261206
./fdiff/run.sh                                                 # 一键（脚本源 = scripts/droidloom-composer-diff/）
./fdiff/extract2.sh composer-55.dylib.so <symbol> /tmp/x55.s   # 抽单函数，保留 #imm，只抹分支地址
./fdiff/extract2.sh composer-61.dylib.so <symbol> /tmp/x61.s
./fdiff/surface.sh   # 全部 64 个共同导出符号：IDENTICAL / OFFSET-SHIFT-ONLY / STRUCTURAL
./fdiff/calls.sh     # 每个共同符号的 bl 调用集合差分
```
归一化口径：去掉指令地址与原始字节，保留助记符与全部立即数；分支/符号引用压成 `<symbol>`（不保留 `+0xNN`，避免代码搬动造成假差异）。"形状 diff" = 再把所有 `#imm` 压成 `#N`。

## 2. 单函数结果

| 函数 | 55 指令数 | 61 指令数 | 精确 diff | 形状 diff | 判读 |
|---|---|---|---|---|---|
| `Composer::present_display`（420 B） | 264 | 264 | 38 行 | **4 行 / 2 条指令**（`ldr/ldur` 互换） | 仅字段偏移搬移 |
| `Composer::accept_display_changes`（364 B） | 217 | 217 | 30 行 | **0 行** | 仅字段偏移搬移 |
| `TaskWindowSet::reserve`（+0x74 = +116 B） | 2305 | 2376 | 1003 行 | 675 行 | 真新增逻辑（见 §4） |

`present_display` 的形状 diff 全文只有：
```
ldr  q0, [x0, #N]   →  ldur q0, [x0, #N]
ldur q0, [x0, #N]   →  ldr  q0, [x0, #N]
```
同一对相邻访问的两条编码互换（缩放立即数越界后编译器改用非缩放形式），语义等价。

## 3. `Composer` 布局映射（由 `present_display`/`destroy_layer`/`update_layer` 的偏移对反解）

以 `self = x0` 统计读/写偏移，两版逐对对齐后得到唯一映射：

| 55 偏移 | 61 偏移 | Δ |
|---|---|---|
| 0, 8 | 0, 8 | 0 |
| 32, 40, 44, 60, 64, 80, 88, 104, 112, 120 | 56, 64, 68, 84, 88, 104, 112, 128, 136, 144 | **+24 (0x18)** |
| 232, 240, 248, 256, 264, 272, 274, 276, 277, 278 | 264, 272, 280, 288, 296, 304, 308, 309, 310 | **+32 (0x20)** |

⇒ 61 的 `Composer` 有**两处插入**：`[32,56)` 的 24 B（一个 `Vec`/map 量级 = 刷新率模式表）与 `(144,264)` 的 8 B（活跃速率）。合计 +0x20，与 `TaskWindow` 条目尺寸 +0x20 一致。

`build/droidloom-54-src/graphics/droidloom-composer/src/lib.rs` 的 12 字段结构可对照：`refresh_millihz: u32` 这一格在 61 被刷新率子系统（`modes`/`active_rate`/`choose_rate`/`set_refresh_rates`）取代 —— 与 r30 的导出符号增量逐条对应。

## 4. `TaskWindowSet::reserve` 的行为差（本轮唯一实差）

调用集合差分（`fdiff/calls-diff.txt`，6 个函数同形）：

| 被调者 | 55 | 61 |
|---|---|---|
| `Composer::cancel_unsubmitted_target` | 5 | **0** |
| `Composer::configure` | 0 | **5** |
| `ReservedTaskWindowSpec::validate` | 1 | 2 |
| `String::clone` | 4 | 5 |

同函数内其它量化差：
- 栈帧 `sub sp, sp, #0x8d0` → `#0x980`（+176 B）；validate 输出槽 `sp+0x358` → `sp+0x388`（+48）。
- `TaskWindow` 条目 memcpy：`0x158`(344) → `0x178`(376)，迭代步长 `0x160`(352) → `0x180`(384)。
- 内层会话对象里的条目表头偏移 `3970/3976` → `4322/4328`（+352 = 恰好一个条目）。

## 5. 跨 dylib 按值契约复核（判「是否内存越界」）

`composer_aidl` 只通过导出函数跨界，按值/按引用传递的类型逐个核对：

| 契约 | 55 | 61 | 结论 |
|---|---|---|---|
| `TaskWindow`（含 `ReservedTaskWindowSpec` + `Option<TaskWindowSpec>` + `Composer`） | 0x160 | 0x180 | 增量 = Composer 的 +0x20 ⇒ 前两项尺寸不变 |
| `TaskWindowSpec::validate` | 81 指令 | **字节相同** | 该类型布局未变 |
| `DenialTaskBinding::new`（sret，aidl 侧分配） | 70 指令 | **字节相同** | 该类型尺寸未变（写入止于 #96） |
| `DenialTaskBinding::{apply_event,prepare_present,...}` | 偏移集 `[0,8,16,40..96,186,192]` | 同一集合 | 未变 |
| `TaskWindowError`/`ComposerError` 的 `Display::fmt` | — | 仅偏移搬移 | 未变 |

⇒ 没有「55 分配、61 越界写」的通道。所有长出来的字节都在 composer dylib 自己 `__rust_alloc` 的对象里。

## 6. 对 T104 下一步 1 的正式答复

> 问：61 是否读 55 路径永不写入的字段偏移？

**否。** 61 读的新字段（61 偏移 `32..56`、`(144,264)`）只在 61 自己 `Composer::new`/`configure` 写入的对象上；55 代码从不持有这种对象，也不按尺寸复制它。x12 的 FAIL 因此只能来自 §4 的调用契约替换：61 的 reserve/bind_task/execute_commands 把「回滚未提交 target」换成「重新 configure 显示」，而 55 的 AIDL 侧既不调用、也不提供 61 期望的刷新率模式输入（61 的 aidl 才导入 `Composer::{active_rate,modes}`）。

## 7. 剩余缺口（下一步 2）

61 源码不在本地（`build/droidloom-{51,52,54}-src` 均早于 `set_refresh_rates`）。要闭合「61 configure 到底要哪些输入」，需取 `v0.1.0-61` 源码包（`denialwm/droidloom`），直读 `graphics/droidloom-composer/src/{lib.rs,hwc3.rs}` 的 `configure` 与 `bind_task` 调用侧。

## 8. 输入 sha

```
sha256sum out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so
c3e09f6662312729437fe4d5b968b54808ae9bc4ed4aa47d2bce702a2667ddd9  ~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/libdroidloom_composer_aidl.dylib.so
```
