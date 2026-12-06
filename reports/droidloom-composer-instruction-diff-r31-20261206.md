# droidloom 61 vs 55 composer 指令流差分（第三十一轮 lane A）

- 轮次：2026-12-06 第三十一轮 lane A（纯主机离线；无设备动作）
- 承接：`reports/droidloom-composer-abi-r30-20261206.md`（ABI 六面 NO-DIFF）+ `TASKS/next/T104.md` §下一步 1/3
- 对象：`out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so`；61 源码 `build/droidloom-61-src/`（`v0.1.0-61` tarball，4 319 269 B），对照 55 的祖先 `build/droidloom-54-src/`
- 判据脚本（已入仓）：`scripts/droidloom-composer-diff/`；产物 `out/droidloom-composer-abi-20261206/fdiff/`
- 门禁：`bash .pi/plans/2026-12-06-第三十轮-composer-ABI-limbus-bootimage-磁盘余量/gate.sh --all`（rc=0）

## 0. 结论行

1. **`Composer` 的布局差 = +0x20，逐字对上源码**：61 新增 `refresh_rates: Vec<u32>`（24 B）与 `chosen_rate: Option<u32>`（8 B），对应指令流里 `[32,56)` 的 24 B 与 `(144,264)` 的 8 B 插入。`TaskWindow` 条目 0x160→0x180 的增量**恰等于**这 +0x20 ⇒ 同一结构体里的 `ReservedTaskWindowSpec` / `Option<TaskWindowSpec>` 尺寸未变。
2. **`present_display`(420 B) / `accept_display_changes`(364 B) 零新增形状**：前者形状 diff 只有 2 条指令的 `ldr↔ldur` 编码等价替换，后者 0 条；其余全是字段偏移搬移。
3. **61 没有读「55 路径永不写入」的字段偏移**：所有长出来的字节都在 composer 自己 `__rust_alloc` 的对象里，跨界按值类型的**尺寸**面未变（`TaskWindowSpec::validate`、`DenialTaskBinding::new` 两版字节相同）。
4. **x12 的真机制 = 两个跨 dylib 按值枚举在中段插入了一个变体**，判别值整体位移：
   - `droidloom_denial_protocol::DenialMessage` 在 61 把 `RefreshRates` 插在**第 10 位**（`KeyboardInset` 与 `Insets` 之间）⇒ `Insets` 及其后 10 个变体的判别值全部 +1；
   - `droidloom_composer::denial::AppliedDenialEvent` 在 61 把 `RefreshRates` 插在**第 3 位**（`Configure` 与 `Density` 之间）⇒ 其后 8 个变体全部 +1。
   - 这两个类型分别由 **aidl 侧解码构造**、**composer 侧 match/构造**（协议 crate 静态链进两个 dylib，`composer` 的 `DT_NEEDED` 里没有 protocol 件）。x12 = 55 aidl + 61 composer ⇒ `Insets`(55 的 10) 被 61 读成 `RefreshRates`，回给 aidl 的 3 号被 55 读成 `Density` —— 消息流整体错位，与「停在 `Android boot phase`、无 undefined symbol、无越界」的现场一致。
5. **二进制侧同向证据**：61 的 `apply_event` 判别表覆盖到 `0x14`（20 变体），55 只到 `0x10`（19 变体）。

## 1. 方法与可复跑

```sh
cd out/droidloom-composer-abi-20261206
./fdiff/run.sh                    # 全符号面 + 调用集合 + 三个重点函数，约 5 s
./fdiff/extract2.sh composer-55.dylib.so <symbol> /tmp/x55.s   # 抽单函数，保留 #imm，只抹分支地址
./fdiff/calls2.sh                 # 调用集合差分（保留 +0xNN：只有 delta=0 才算函数入口调用）
```
归一化口径：去指令地址与原始字节，保留助记符与**全部立即数**；分支/符号引用压成 `<symbol>`。"形状 diff" = 再把所有 `#imm` 压成 `#N`。

**坑（本轮踩过一次，已修正）**：objdump 把落在未命名局部分块里的 `bl` 目标标成「最近的前一个符号 `+0xNN`」。第一版脚本把 `+0xNN` 也抹掉，于是 55 的 `cancel_unsubmitted_target@@Base+0x444` 与 61 的 `configure@@Base+0x50c` 变成「5 处调用点被换成 configure」的假结论。保留 `+0xNN`、只认 delta=0 后该结论归零（源码 `lib.rs` 的 diff 也只有新增字段/方法，没有任何 cancel→configure 替换）。

## 2. 单函数结果

| 函数 | 55 指令数 | 61 指令数 | 精确 diff | 形状 diff | 判读 |
|---|---|---|---|---|---|
| `Composer::present_display`（420 B） | 264 | 264 | 38 行 | **4 行 / 2 条指令**（`ldr↔ldur`） | 只搬字段偏移 |
| `Composer::accept_display_changes`（364 B） | 217 | 217 | 30 行 | **0 行** | 只搬字段偏移 |
| `TaskWindowSet::reserve`（+0x74 = +116 B） | 2305 | 2376 | 1003 行 | 675 行 | 条目变大带来的复制/校验展开（§3） |

`present_display` 的形状 diff 全文：
```
ldr  q0, [x0, #N]   →  ldur q0, [x0, #N]
ldur q0, [x0, #N]   →  ldr  q0, [x0, #N]
```

## 3. `Composer` 布局映射（反解 + 源码对账）

以 `self = x0` 统计读/写偏移，两版逐对对齐后得到唯一映射：

| 55 偏移 | 61 偏移 | Δ |
|---|---|---|
| 0, 8 | 0, 8 | 0 |
| 32, 40, 44, 60, 64, 80, 88, 104, 112, 120 | 56, 64, 68, 84, 88, 104, 112, 128, 136, 144 | **+24** |
| 232, 240, 248, 256, 264, 272, 274, 276, 277, 278 | 264, 272, 280, 288, 296, 304, 308, 309, 310 | **+32** |

⇒ 两处插入：61 `[32,56)` 的 24 B、`(144,264)` 的 8 B。源码 `build/droidloom-61-src/graphics/droidloom-composer/src/lib.rs` 的 `Composer::new` 里正好多出 `refresh_rates: Vec<u32>`（24 B）与 `chosen_rate: Option<u32>`（8 B），两版字段顺序其余逐字相同 ⇒ 反解与源码逐项对应。

同函数内的其它量化差：
- 栈帧 `sub sp, sp, #0x8d0` → `#0x980`（+176 B）；`ReservedTaskWindowSpec::validate` 输出槽 `sp+0x358` → `sp+0x388`（+48）。
- `TaskWindow` 条目 memcpy `0x158`(344) → `0x178`(376)，迭代步长 `0x160`(352) → `0x180`(384)。
- 内层会话对象里的条目表头偏移 `3970/3976` → `4322/4328`（+352 = 恰好一个条目）。

## 4. 跨界按值契约复核

composer 的 `DT_NEEDED` 只有 `libdroidloom_transport` / `libstd` / `libc`（r30 已核）；`droidloom_denial_protocol` **静态链进** aidl 与 composer 两个 dylib。aidl 只通过导出函数跨界，逐项核：

| 契约 | 55 | 61 | 结论 |
|---|---|---|---|
| `TaskWindow`（`ReservedTaskWindowSpec` + `Option<TaskWindowSpec>` + `Composer`） | 0x160 | 0x180 | 增量 = Composer 的 +0x20 ⇒ 前两项尺寸不变 |
| `TaskWindowSpec::validate` | 81 指令 | **字节相同** | 布局未变 |
| `DenialTaskBinding::new`（sret，aidl 侧分配） | 70 指令 | **字节相同** | 尺寸未变（写入止于 #96） |
| `DenialTaskBinding::{apply_event,prepare_present,…}` 对 `self`/参数的偏移集 | `[0,8,16,40..96,186,192]` | 同一集合 | 未变 |
| sret 写入上界（`apply_event` → `AppliedDenialEvent`） | `#96`+8 | `#96`+8 | 尺寸未变 |
| **`DenialMessage` 判别值** | 19 变体 | **20 变体（`RefreshRates` 插在第 10 位）** | **位移：`Insets` 起 +1** |
| **`AppliedDenialEvent` 判别值** | 10 变体 | **11 变体（`RefreshRates` 插在第 3 位）** | **位移：`Density` 起 +1** |

**跨界通道（源码级）**：aidl 的 `graphics/droidloom-composer-aidl/src/denial.rs` 里
`let event = task.binding.apply_event(session, message)?;`（55 树 444 行 / 61 树 481 行），`message: &DenialMessage`
—— 枚举值由 **aidl 那份编译**解出、按引用交给 composer 那份编译去 `match`，这正是判别值必须逐版一致的通道。

变体顺序（源码现查，`awk '/pub enum …/,/^}/'`）：

```
DenialMessage        54 ～55: … Configure(7) Density(8) KeyboardInset(9) Insets(10) Visibility(11) Close(12) BufferReleased(13) Presented(14) ScenePresented(15) Input(16) Error(17) Ping(18) FrameGrant(19)
                     61:      … Configure(7) Density(8) KeyboardInset(9) RefreshRates(10) Insets(11) Visibility(12) Close(13) BufferReleased(14) Presented(15) ScenePresented(16) Input(17) Error(18) Ping(19) FrameGrant(20)
AppliedDenialEvent   54 ～55: FormatFeedback(1) Configure(2) Density(3) KeyboardInset(4) Insets(5) Visibility(6) Close(7) BufferReleased(8) Presented(9) Input(10)
                     61:      FormatFeedback(1) Configure(2) RefreshRates(3) Density(4) KeyboardInset(5) Insets(6) Visibility(7) Close(8) BufferReleased(9) Presented(10) Input(11)
```
（`54` 树即 55 发布前的同源树；55 的 `.so` 上 `apply_event` 的判别表与 54 源一致，`61` 的表多一格。）

`RefreshRates` 在 `DenialMessage` 里是**中段插入**（不是追加），这就是「尺寸不变、判别值整体位移」的成因；`AppliedDenialEvent` 同理。二进制侧：61 `apply_event` 的判别表覆盖 `0..=0x14`（`cmp x9,#0x9` / `sub x10,x9,#0xa; cmp #0x7` / `sub x10,x9,#0x12; cmp #0x2`），55 只覆盖 `0..=0x10`（`sub x10,x9,#0x5; cmp #0xb`）。

## 4.5 适用范围（**别外推**）

本轮机制只解释**混装**档，不能外推到「61 lib64 自身自洽」的档：

| 档（`out/droidloom-r28-20261206/generations.tsv`） | 是否有「解码侧 vs match 侧不同编译」 | 本轮机制能否解释 |
|---|---|---|
| x11 = 55 树 + 61 composer **对**（aidl+composer） | **有**：`libdroidloom_denial_ipc/denial_protocol` 仍是 55（解码侧） | **能** |
| x12 = 55 树 + 只叠 61 composer | **有**：aidl 55 解码、composer 61 match | **能** |
| x7 = 61 lib64 全集（bin/framework 55） | 无（100% 61 自洽） | **不能** ⇒ 另一问题，未解 |
| x10 = 55 树 + 61 的 7 个 droidloom dylib + libgui | 无（7 件里含 denial_ipc/denial_protocol 61） | **不能** ⇒ 同一未解问题 |
| 061-full | 无 | **不能** ⇒ 同一未解问题 |

解码侧证据：`libdroidloom_composer_aidl.dylib.so` 的 `DT_NEEDED` 里有 `libdroidloom_denial_ipc.dylib.so`（55/61 两份都是这 10 条、逐字相同），
`DenialMessage` 由协议件解出后**按引用**穿过 aidl 交给 composer 的 `apply_event`（§4 源码行号）。所以只要 denial_ipc/protocol 与 composer 不是同一次编译，位移就成立。

⇒ T104 若要继续 61 升级，问题是**两个**：(a) 混装档 = 本轮已解（必须整组换）；(b) 61 lib64 自洽档仍 FAIL = 本轮未解，需在机取证（`journalctl --user -u droidloom*` 与 AIDL `getDisplayConfigs` 调用侧），口径上与 (a) 分开记。

## 5. 对 T104 下一步 1 / 3 的正式答复

> 问 1：61 是否读 55 路径永不写入的字段偏移？

**否。** 61 读的新字段（61 偏移 `32..56`、`(144,264)`）只出现在 61 自己 `Composer::new`/`configure` 写入的对象上；55 侧既不持有这种对象，也不按尺寸复制它。跨界按值类型尺寸与 sret 上界均未变。

> 问 3：61 的 `configure` 与调用侧到底改了什么？

源码逐条（`lib.rs` / `denial.rs` diff，纯新增）：
- `configure` 返回值 `()` → `bool`（`modes_changed`：比较 `latest_configure()` 的尺寸与 `modes()`）；
- 新增 `modes()` / `active_rate()` / `choose_rate()` / `set_refresh_rates()`；
- `apply_event` 的 `Configure` 分支改用 `modes_changed`，并新增 `DenialMessage::RefreshRates` 分支（调 `set_refresh_rates`）；
- aidl 侧新增 `Composer::{active_rate,modes}` 消费者（r30 已从符号面看到）。

**⇒ x12 FAIL 的可检验机制 = §4 的两处枚举中段插入导致 aidl↔composer 判别值错位**，不是内存越界、不是符号缺失。升级到 61 必须整组换：`composer` + `composer_aidl`（协议 crate 静态链进两者，随包一起换）——与 x11（61 aidl 对 + 55 composer）FAIL、61-full PASS 的现状一致。

## 5.5 (b) 档的现有证据：x7 是**静默**停（不是报错停）

从既有产物直接读（`out/droidloom-r28-20261206/x7/`，未重跑设备）：

| 项 | 读数 | 出处 |
|---|---|---|
| 判据 1/2（journal 主信号 + `droidloomctl status` / adb） | **FAIL** | `x7/apply.log` |
| 判据 3–8（journal 干净 / 无 failed unit / release=61 / wayland 在 / wlr-randr 非零 / helper 形态） | **PASS** | 同上 |
| cell journal 里的错误行 | **0 条**（33 行全是 start/stop 与 ABI 横幅） | `x7/cell-journal.txt` |
| 最后两条正向日志 | `Droidloom graphics: fallback targets allocated on demand` / `Droidloom direct input: connected to InputFlinger, wire ABI 9` | `x7/cell-journal.txt` tail |
| `markers.txt`（property service / `ABI N !=` / panicked / boot phase / installd / health） | **空文件** | `x7/markers.txt` |

⇒ (b) 不是「61 某个 dylib 加载失败被日志记下」，而是**cell 起来、wayland 侧连上了 InputFlinger，但没有 adbd、没有 ready**。
要判就只能往 Android 侧追（SurfaceFlinger/composer3 服务注册面、cell 内 `logcat`、或 droidloom 自己的 trace 级别），
这是独立一轮的取证工作，**不在本轮**。

## 6. 未闭合项

- 该机制的**实时证据**（在机 `journalctl --user` 里错位消息的具体序列）尚未取；需上机复跑 x12 并抓 denial 侧日志（属设备动作，非本轮范围）。
- `droidloom_denial_protocol` 的 wire 层是否有版本协商（能否让 55↔61 的判别值不位移）需读该 crate 的 hello/version 段，未做。

## 7. 输入 sha

```
sha256sum out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so
c3e09f6662312729437fe4d5b968b54808ae9bc4ed4aa47d2bce702a2667ddd9  ~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/libdroidloom_composer_aidl.dylib.so
4319269 B  codeload.github.com/denialwm/droidloom  tar.gz/refs/tags/v0.1.0-61 → build/droidloom-61-src/
```
