# ATL `bionic_translation` 补丁：`pthread_wrapper` 对非法 mutex 指针早拒（EINVAL）

来源轮次 = 2026-12-05 第二十二轮 lane b（子代理被网关掐死后由父代理收口）。
上游树 = `android_translation_layer`（ATL）内嵌的 `bionic_translation`，基线 = `out/atl-20261204/src/bionic_translation`（**只读**）。
新前缀 = `~/.local/atl-20261205-r22`（不覆盖 `atl-20261204` / `atl-20261205-patched`）。

## 改了什么

只改 `pthread_wrapper/libpthread.c`（1 文件、+40/−0）：

1. 新增 `bionic_mutex_screen()`：只做纯算术筛选——地址 `< 0x10000`（最低用户映射之下）或未按 4 字节对齐（bionic `pthread_mutex_t` = `int32_t[10]`，LP64 下 ABI 对齐是 4，**不是** `__alignof__(bionic_mutex_t)` 的指针对齐）⇒ 判「不可能是真对象」，返回 `EINVAL` 并打一行诊断：
   `libpthread_bio: <fn>: invalid mutex pointer 0x…, refusing (EINVAL)`。
2. `bionic_pthread_mutex_lock` / `_trylock` / `_unlock` 三个入口在 `INIT_IF_NOT_MAPPED` **之前**调用它。

## 为什么

`0xd8` 崩点的根因不在 shim：Unity 的 swappy 记录 `+0x28`（实现体）为 NULL，`+0x8` 基类调整 `+0xd0` 互斥量偏移 ⇒ `mutex = 0 + 8 + 0xd0 = 0xd8`（`reports/atl-pthread-0xd8-20261205.md` §2）。
但 **shim 内解引用会让 tombstone 指向 ATL**（`#00 libpthread_bio.so.0`），把「调用方缺陷」误报成「ATL 缺陷」。

## 效力量化（A/B 实测，`out/atl-r22-20261205/ab/`）

| 档 | 日志原文 | 归因 |
|---|---|---|
| 旧前缀 `atl-20261205-patched`（未修） | `signal 11 (SIGSEGV) … fault addr 0xd8` / `#00 libpthread_bio.so.0 (bionic_pthread_mutex_lock+64)` | 崩在 **shim 内** |
| 新前缀 `atl-20261205-r22`（本补丁） | `libpthread_bio: bionic_pthread_mutex_lock: invalid mutex pointer 0xd8, refusing (EINVAL)` → 随后 `signal 4 (SIGILL) … #00 libunity.so 0x2be8d5` → `System.exit called, status: 10` | 崩在 **libunity 自己**（`ud2`） |
| 对照实验（**非交付件**，已回滚）：非法指针返回 0 | `signal 11 … fault addr 0x150` / `#00 libunity.so 0x593c8d` | 同一 NULL 记录的 `+0x150`，**死法后移而没消失** |

**结论（本补丁唯一诚实的收益）**：消除「shim 内崩溃」这一类误归因，让栈直指调用方；**不延长进程寿命**——`atl_rc=10` 仍在，因为 libunity 在同一条 JNI 里继续解引用那个 NULL 记录。
因此本补丁**不是** `0xd8` 的「修复」，而是 ATL 边界守卫（defense-in-depth），对其它 shim 入口同样适用。

## 应用与回滚

```sh
# 应用（在新前缀源码树里）
cd ~/.local/atl-20261205-r22/work/bionic_translation
patch -p1 < "$ATL_REPO/patches-userland/atl-20261205-r22/0001-pthread-wrapper-screen-invalid-mutex-pointers.patch"   # ATL_REPO=<armlinux-atl 仓根>
# 构建安装
cd ~/.local/atl-20261205-r22/work/build && ninja && ninja install     # 或按 atl-p0-build.sh 的步骤 2
# 回滚：整株丢弃新前缀，回到基线前缀
rm -rf ~/.local/atl-20261205-r22      # 基线 atl-20261204 / atl-20261205-patched 全程未被改动
```

## 复核

- 5 枚默认档矩阵（新前缀）：`out/atl-r22-20261205/matrix/matrix-20261205.tsv` = **5/5 `5-window ran_ok`**。
- A/B 原始日志：`out/atl-r22-20261205/ab/{old,new,exp-new}/sample_unity_app/`，崩溃原文摘录在 `ab/evidence/`。
- 未改上游风格：无平台/产品特例串、无「实际没用」的东西；注释只解释判据与 EINVAL 的选择理由。
