# #850 跨 dylib 按值枚举**中段插入**变体 ⇒ 判别值整体位移、尺寸不变（`objdump` 还会把它伪装成「调用点被换掉」）

> 发现：2026-12-06 第三十一轮 lane A（droidloom 61 起不来，T104 x12 档）。代价 = 一次假结论（先误判「5 处调用点被换成 `configure`」）与半天返工。

## 现象

`libdroidloom_composer.dylib.so` 55→61 单件替换（其余 runtime 仍是 55）⇒ 卡在 `Android boot phase`：
**无 `undefined symbol`、无段错误、无越界崩溃**，就是不动。ABI 六面（DT_NEEDED/导出符号/版本需求/段布局/strings/`st_size`）全 NO-DIFF，
看上去「装得进去、语义兼容」。

## 根因（两层）

- **（一层）枚举中段插入**：`droidloom_denial_protocol::DenialMessage` 在 61 把新变体 `RefreshRates` 插在 **第 10 位**
  （`KeyboardInset` 与 `Insets` 之间），19→20 变体；`AppliedDenialEvent` 同理插在第 3 位（10→11）。
  Rust 判别值 = 声明顺序 ⇒ `Insets` 及其后所有变体的**判别值 +1**，而**枚举尺寸不变**（最大变体没变；`apply_event` 的
  sret 写入上界两版都是 `#96`+8）⇒ 任何「尺寸/符号」门都看不见。
- **（二层）协议 crate 被静态链进两个 dylib**：`composer` 的 `DT_NEEDED` 只有 `transport/libstd/libc`。
  aidl 侧解码 wire 得到 `&DenialMessage`（按 aidl 那份的判别值），composer 侧 `match`（按自己那份的判别值）⇒
  55 aidl 解的 `Insets`(10) 被 61 读成 `RefreshRates`(10)，回给 aidl 的 3 号被 55 读成 `Density`(3)。消息流整体错位。

## 判据（怎么当场看穿）

- **源码**：`awk '/pub enum X/,/^}/' file.rs | grep -oE '^ {4}[A-Z][A-Za-z]+' | nl` 逐版列顺序，比**位置**而不是比存在性；
   计数差 1 且插入点在中段 ⇒ 必然位移。
- **二进制**：`apply_event` 的判别表覆盖范围 55 = `0..=0x10`、61 = `0..=0x14`（`cmp x9,#0x9` / `sub x10,x9,#0x12; cmp #0x2`）。
- **跨界通道**：`nm -D --undefined-only <consumer>` 看它 import 了哪些 producer 函数（本处 = `DenialTaskBinding::apply_event`），
   再回源码看该函数的参数/返回值是不是这些枚举。

## 反向陷阱（本轮真踩到，比一层更值钱）

**别抹 `bl` 目标的 `+0xNN`。** objdump 会把落在未命名局部分块里的 `bl` 目标标成「最近的前一个符号 `+0xNN`」：

```
55:  bl 12a7c <...Composer25cancel_unsubmitted_target@@Base+0x444>
61:  bl 1372c <...ComposerNtB5_8Composer9configure@@Base+0x50c>
```

两者其实是**同一个共享局部分块**（不同符号就近标注）。若归一化时把 `+0xNN` 抹掉，就得到「55 的 5 处 `cancel_unsubmitted_target`
在 61 被换成 `configure`」的假结论；源码 `lib.rs` 的 diff 里根本没有这种替换（只有新增字段/方法）。
**判据：只有 delta=0 才算函数入口调用**（`scripts/droidloom-composer-diff/calls2.sh`）。

## 现在怎么做

- 升级 droidloom 这类「同一 crate 编成多个 dylib」的包，**必须整组换**（composer + composer_aidl + 其静态链的协议件），
  单件替换不成立；判据 = 上述三条 + `TaskWindow` 条目尺寸（本例 0x160→0x180 的增量恰好等于 `Composer` 的 +0x20 ⇒ 跨界按值类型尺寸没变）。
- 全账：`reports/droidloom-composer-instruction-diff-r31-20261206.md`；工具 `scripts/droidloom-composer-diff/`（`run.sh` 约 5 s）。
