# droidloom 61 composer dylib ABI/依赖差分（第三十轮 lane a）

- 轮次：2026-12-06 第三十轮 lane a（纯主机离线；设备侧只做只读 `ls`/`cat`）
- 对象：`libdroidloom_composer.dylib.so` release 55（在役）vs release 61（61 包）
- 承接：`TASKS/next/T104.md` 用 12 档单变量已定因「唯一充分变量 = composer dylib」；本轮把「不兼容」落到可检验的机制面
- 判据脚本：`.pi/plans/2026-12-06-第三十轮-…/gate.sh --lane a`

## 0. 结论行

NO-DIFF: 在 DT_NEEDED / SONAME / 动态符号 / 版本需求 / 段布局 / strings 六个面上，61 composer 相对 55 是**严格超集且无缺失**（55 的每个 NEEDED、每个导出符号、每个未定义符号在 61 都仍在且可解析；61 只多做 3 件事：+5 个导出方法、+1 个 `memcmp@LIBC` 导入、19 个既有导出函数的 st_size 变动）⇒ **T104 第 x12 档（55 树 + 只叠 61 composer）的 FAIL 不发生在加载期符号解析面**，只能来自新 API 的调用侧契约/行为面；ABI 面唯一硬不兼容出现在**反方向**（61 的 `composer_aidl` → 55 的 composer，缺 `Composer::{active_rate,modes}`，必 `undefined symbol`）。

一句话口径：**61 composer 不是「加载不进去」，而是「装得进去、55 的调用方不会驱动它的新刷新率 API」**；这一层需要行为面（源码或 objdump 级）再落一锤，本轮的 ABI 面证据到此为止，不外推。

## 1. 输入与 sha（两件均为父代理取自现场，本轮复核）

| 文件 | sha256 | 大小 |
|---|---|---|
| `out/droidloom-composer-abi-20261206/composer-55.dylib.so` | `eb3787b07e72a27f419ec6d0dc47a155a3a4d6710989d71a5bcbb4250ea82a8a` | 103 864 B |
| `out/droidloom-composer-abi-20261206/composer-61.dylib.so` | `f39934fa46d7c51610e931752d1ab8ce8a3a957fa814952692493d40395e9998` | 103 928 B |

```
sha256sum out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so
```

对照树：61 包 `~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/`（21 件）；55 树 `ssh elden 'ls -1 /usr/lib/droidloom/runtime/lib64/'`（20 件）。
**两棵树只差一个文件名：61 多 `libgui.so`**（`diff tree55-list.txt tree61-list.txt`）；`libgui.so` 不是 composer 的 DT_NEEDED（T104 x9 单独叠它 = PASS，与此一致）。

## 2. Q1 —— DT_NEEDED 有没有新增/改（`readelf -dW`，见 `readelf-d-{55,61}.txt`、`needed.tsv`）

两版 composer 的 `DT_NEEDED` **逐字相同，恰 3 条**，集合差分两侧都是 0：

```
libdroidloom_transport.dylib.so
libstd.dylib.so
libc.so
```

其余动态段字段也一致：`SONAME=libdroidloom_composer.dylib.so`；无 `RPATH`/`RUNPATH`；`FLAGS=BIND_NOW` + `FLAGS_1=NOW`；无 `TEXTREL`。全 `readelf -dW` 输出归一化后 diff **只有两处数值**：`PLTRELSZ 1224 → 1320`（+96 B = 4 条新 PLT reloc）、`STRSZ 7899 → 8252`（+353 B = 新符号名）。

### 交叉核验：61 的每个 DT_NEEDED 在 55 runtime 树里有没有同名 SONAME

| SONAME | 55 树 | 61 包 | 55 侧 SONAME 核对 | 判定 |
|---|---|---|---|---|
| `libdroidloom_transport.dylib.so` | 有（37 008 B） | 有（37 008 B，**sha 相同** `b78baebb…b44be1`） | 拉回后 `readelf -dW` = `libdroidloom_transport.dylib.so`（匹配） | satisfied，且**逐字节同件** |
| `libstd.dylib.so` | 无 | 无 | 树内无此件 | out-of-tree（Android cell 侧解析），两版需求同 ⇒ 非判别项 |
| `libc.so` | 无 | 无 | 树内无此件 | 同上 |

- `ssh elden 'find / -name libstd.dylib.so'` = **0 命中**（55 侧同样不在宿主树里，说明它由 cell 内的 Android/`/apex` 环境提供；55 在役能跑 ⇒ 该解析路径本就可用）。
- ⇒ **「61 独有且 55 树缺失的 SONAME」= 0 条**；「dlopen 必失败」候选在 NEEDED 面**不存在**。

## 3. Q2 —— 导出符号 / 未定义符号 / 版本需求

命令：`nm -D --defined-only`、`nm -D -u`、`readelf -sW --dyn-syms`、`readelf -V`（产物 `symbols-{55,61}-{defined,undefined}.txt`、`symbols-*-diff.txt`、`exports-size-diff.txt`、`readelf-V-*.txt`）。

| 项 | 55 | 61 | 差 |
|---|---|---|---|
| `.dynsym` 导出条数 | 64 | 69 | **+5，无删除** |
| 未定义（UND）条数 | 36 | 37 | +1 |
| `.gnu.version` 条目 | 101 | 107 | +6（=5 新导出 + 1 新导入） |
| 版本需求节点 | `libc.so → LIBC ×1` | 同 | identical |
| `GLIBC_*`/`GLIBCXX_*`/`CXXABI_*`/`ANDROID_*` 需求 | 0 | 0 | identical（本件不链 libstdc++，只有 musl/bionic 的 `LIBC` 节点） |

61 新增的 5 个导出（全部是 `droidloom_composer::Composer` 的方法，AIDL composer 面）：

```
Composer::configure            (308 B)
Composer::set_refresh_rates    (524 B)
Composer::choose_rate          (312 B)
Composer::modes                (348 B)
Composer::active_rate          (344 B)
```

61 新增的唯一未定义符号：`memcmp@LIBC`；其 PLT 调用点**只有 3 处，且全部落在新方法内**（`set_refresh_rates` ×2、`configure` ×1）：

```
aarch64-linux-gnu-objdump -dR composer-61.dylib.so | awk '/^[0-9a-f]+ <.*>:/{sym=$2} /bl.*<memcmp@plt>/{print sym}'
# -> memcmp-callers-61.txt: set_refresh_rates, set_refresh_rates, configure
```

⇒ 新增的 `memcmp` 不是「工具链整体换了 ABI」，而是**新代码在比 mode/rate 描述符**；它不是 55 树解析不了的符号（`memcmp@LIBC` 与两版都已在用的 `memcpy@LIBC` 同属一个 `LIBC` 版本节点）。

既有导出的 st_size 变动：**19 个**，合计 +348 B。集中在 3 个语义热点，其余 16 个都是 +4 B（对齐/编码抖动）：

```
TaskWindowSet::reserve          2404 → 2520  (+116)
DenialTaskBinding::apply_event  1536 → 1696  (+160)
Composer::validate_display      1024 → 1032  (+8)
```

`validate_display` 做了定点核对（避免「+8 B 就是加了新校验」的误读）：

```
aarch64-linux-gnu-objdump -d --start-address=0x11ca8 --stop-address=0x11eb8 composer-55.dylib.so   # 260 insns
aarch64-linux-gnu-objdump -d --start-address=0x124a0 --stop-address=0x128b0 composer-61.dylib.so   # 260 insns
# 指令助记符序列 diff：仅 +2 mov / -stp,-mov 的各一处，无新增分支
```

⇒ `validate_display` 的校验逻辑**未变**；「61 因为 refresh rate 没设置就在 validate 里报错」这条假说被这条负结果否掉。

## 4. Q3 —— 段大小 / build-id / 工具链 / strings

| 项 | 55 | 61 | 读法 |
|---|---|---|---|
| `.text` | 0xeb28 | 0xf468 | +0x940 = 2368 B；其中新导出 1836 B + 既有导出 348 B = 2184 B（**92%**），其余为填充 |
| `.rodata` | 0xd5c | 0xd6c | +0x10（16 B，仅对齐） |
| `.dynsym` / `.dynstr` | 0xbb0 / — | 0xc40 / — | +0x90 = 6 条 × 24 B |
| `.rela.plt` / `.plt` / `.got.plt` | 0x4c8 / 0x350 / 0x1b0 | 0x528 / 0x390 / 0x1d0 | +4 PLT 槽（3 个新方法互调 + memcmp） |
| `.comment` | **节不存在** | **节不存在** | 两版都被 strip 掉 ⇒「LLD vs GNU ld」**无法从 .comment 判定**（不猜） |
| build-id | `1de45cc442d49531c3eec5e75e05ac95` | `ce5cd6a51bdcbc1bb05efb2eb95aec55` | 不同构建，符合预期 |
| `.note.android.ident` | 0x25 (37) | 0x25 (37) | identical |

`strings` 去重差分（`strings-diff.txt`）：噪声全是压缩/编码残片（`.gnu_debugdata` 的 mini-debuginfo 与 lzma 流），**语义串面无新增文案**——两版共用同一批 21 条 Composer 错误串（含 `display configure has no refresh rate`、`present requires one client target`、`required composition changes have not been accepted`），串池起点 0x3f90 vs 0x4240、文本逐字相同。⇒ 61 **没有引入新的错误类型/新接口名**。

## 5. 消费侧交叉核验（composer 的唯一树内消费者 = `libdroidloom_composer_aidl.dylib.so`）

```
readelf -dW | grep -c libdroidloom_composer.dylib.so   # 两树均只有 composer_aidl 命中 = 1
```

两版 `composer_aidl` 的 `DT_NEEDED` 10 条**逐字相同**（`composer_aidl-55.dylib.so` sha `88bdbf32…` vs 61 包 `c3e09f66…`）。导入面：

- **55 aidl 的 composer 导入 ⊆ 61 composer 导出**（`comm -23` 差集为空）⇒ 55 aidl + 61 composer 在符号解析面**完全可加载**。
- **61 aidl 的 composer 导入 − 55 composer 导出 = `{Composer::active_rate, Composer::modes}`** ⇒ 61 aidl + 55 composer 是**硬 `undefined symbol`**（T104 x11「composer 对」FAIL 的加载期解释）。
- 61 aidl 另新增 1 条非 composer 未定义：`std::sync::poison::Condvar::notify_all`。

## 6. 边界（本轮明确「没证到」的部分）

T104 第 x12 档（55 树 + **只叠** 61 composer）是本轮的主目标形态，而它在 ABI 面**没有任何缺口**：符号齐、版本齐、依赖齐、55 的调用方要的每个符号 61 都给。因此剩下的解释只能落在新 API 的**调用契约/行为**：

- 61 的 composer 新增了「刷新率集合」状态与 5 个方法，而 55 的 `composer_aidl` 从不调用 `configure`/`set_refresh_rates`/`modes`/`active_rate`（导入面已证）；
- 但「不调用 ⇒ 卡 boot phase」这一步**尚未取证**：`validate_display` 定点反汇编显示校验逻辑未变，`present_display` st_size 亦未变（420→420）。所以**不得**把「rate 未设置导致报错」写成结论。

## 7. 下一步（可检验，≤3 条）

1. **行为面一锤（主机，纯离线）**：对 `Composer::present_display`(420 B) / `Composer::accept_display_changes`(364 B) / `TaskWindowSet::reserve`(+116 B) 三处做同窗口 `aarch64-linux-gnu-objdump -d` 指令流 diff，逐条回答「61 是否读取 55 路径永不写入的字段（`+0xNNN(%Composer)`）」。判据：若出现「61 独有的 ldr 偏移、且该偏移在 55 版无对应 store」，则新 API 状态是必需契约，x12 的 FAIL 归因成立；否则放弃这条假说，转 2。
2. **设备单变量补一档（需 device-lock + 批准，属 lane b 之外的独立窗口）**：55 树 + 61 composer **+ 61 aidl**（即 x11 已 FAIL）之外，再补「55 树 + 61 composer + 61 aidl + 61 `libgui.so`」一档；若仍 FAIL，说明缺口还在 `TaskWindowSet::reserve`/`apply_event` 的行为面，可排除「缺 aidl 驱动」。
3. **拿 61 源码**：本地 `build/droidloom-54-src` 无 `set_refresh_rates`（`grep -rln set_refresh_rates --include=*.rs` = 0 命中，说明仓内源码早于该 API），需按 T104 下一步 1 取 61 源码包；届时直接读 `Composer::configure` 与调用侧，判断新 API 是否在启动路径上被要求。**在此之前，任何 61 上机实验都按 T104 口径「整包升 61，不单换 composer」**。

## 8. 证据清单（文件 → 生成命令）

| 文件 | 命令 |
|---|---|
| `readelf-d-{55,61}.txt` | `readelf -dW composer-<v>.dylib.so` |
| `readelf-S-{55,61}.txt` | `readelf -SW …` |
| `readelf-V-{55,61}.txt` | `readelf -VW …`（版本需求/定义） |
| `readelf-comment-{55,61}.txt` | `readelf -p .comment …`（两版均无该节） |
| `readelf-notes-{55,61}.txt` | `readelf -nW …`（build-id / android.ident） |
| `symbols-{55,61}-defined.txt` / `-undefined.txt` | `nm -D --defined-only` / `nm -D -u` |
| `symbols-defined-diff.txt` / `symbols-undefined-diff.txt` | 上述两件排序后 `diff` |
| `objdump-T-{55,61}.txt` | `objdump -TW …` |
| `exports-size-diff.txt` | `readelf -sW --dyn-syms`（FUNC/st_size）join 后取差 |
| `reloc-diff.txt` | `readelf -rW`（JUMP_SLOT/GLOB_DAT）排序 diff |
| `memcmp-callers-61.txt` | `aarch64-linux-gnu-objdump -dR composer-61.dylib.so`（`bl <memcmp@plt>` 的宿主符号） |
| `strings-{55,61}-sorted.txt` / `strings-diff.txt` | `strings -a \| sort -u` + `diff` |
| `tree55-list.txt` / `tree61-list.txt` | `ssh elden 'ls -1 …'` / `ls -1 …`（diff = 仅 `libgui.so`） |
| `needed.tsv` | 上表 + `sha256sum` + 61/55 transport 的 `readelf -dW SONAME` |
| `transport-55.dylib.so` | `ssh elden 'cat …/libdroidloom_transport.dylib.so'`（只读拉取，37 008 B） |
| `composer_aidl-55.dylib.so` | `ssh elden 'cat …/libdroidloom_composer_aidl.dylib.so'`（只读拉取） |
| `abi.tsv` | 本轮汇总（35 数据行，末列 `verdict`） |

## 9. 边界声明

全程零外发（无 SEND/mailctl/SMTP/SENT.md）；未改 `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*`、`TASKS/next/*`；未 `git commit`；未在 `:0` 建窗；未碰 `.pi/sessions/`。设备侧只有两次只读 `ls`、两次只读 `cat`、一次只读 `find`（普通用户 `ssh elden`），无 root 写、无 systemctl、无 droidloomctl、未占设备锁。
