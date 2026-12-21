# ATL 残留 `fault addr 0xd8` 定因：libunity 的 swappy 记录空实现 → `bionic_pthread_mutex_lock` 读 `mutex->glibc`

> 2026-12-05 第二十一轮 lane b。承接 `reports/atl-default-arch-20261205.md` §0.5（"残留 `0xd8`，不致命"）。
> 本轮只做**定因**：拆栈 → 对源码 `file:line` → 最小桩复现 → 影响判定 → 修法描述。**ATL 树零改动**（`out/atl-20261204/src/` 与两个前缀全程只读）。
> 结论摘要：崩点在 `libpthread_bio.so.0`，但**根因不在 libpthread、也不在 ATL shim**；是 Unity（`libunity.so`）把一条 swappy 记录的 NULL 字段当对象，链式加偏移后得到 `mutex = 0xd8`。

## §0 结论（五条）

1. **崩点两条指令就完了**：`libpthread_bio.so.0` `pc 0x3d71` = `mov (%rax),%rax`，即 `bionic_pthread_mutex_lock` 里
   `INIT_IF_NOT_MAPPED(mutex, …)` → `IS_MAPPED(x)` → `is_mapped(x->glibc, …)` 的第一次解引用。
   `addr2line 0x3d71` = `pthread_wrapper/libpthread.c:501`。崩溃时 `rdi = rax = r14 = 0xd8` ⇒ **传进来的 `bionic_mutex_t *` 本身就是 0xd8**（不是「指针合法但内部 glibc 字段为 0」）。
2. **NULL 来源在 libunity**：同一条 JNI 路径 = Java `UnityPlayer$e$1.handleMessage:787` → `UnityPlayer.access$300(…)` → JNI 原生入口
   `SwappyVk_setAutoSwapInterval(bool)`（签名串在 libunity `0xae2cbd`）→ 遍历已注册的 swappy swapchain 记录 → 记录的 `+0x28` 字段（实现体）为 **NULL** → `+0x8` 基类调整 → `+0xd0` 互斥量偏移 ⇒ `mutex = 0 + 8 + 0xd0 = 0xd8`。
   **寄存器逐项对上**：崩溃帧 `rbx=0x8` 就是那个 obj（`0x593c7b mov %rdi,%rbx`），`rdi=r14=0xd8` 就是那个 mutex（`0x593c7e lea 0xd0(%rdi),%r14`）。
3. **shim 只挡得住「正好是 0」**：`libpthread.c:500` 的 `assert(mutex)` 对 `0xd8` 不成立（非空），于是直接进 `libpthread.c:501` 解引用。桩的 `--probe null` 实证：传 `NULL` 会被 assert 拦住（SIGABRT），传 `0xd8` 才 SIGSEGV（`si_addr=0xd8`、`+64`）。bionic 真机行为一致（也只会崩），所以这**不是 shim 的缺陷**。
4. **影响判定（更正上一份报告的措辞）**：崩溃**不致命于 5-window 判据，但确实让这次运行提前结束**。
   - 进程**没有存活**：ATL 的 `JVM_Exit` 是 `__attribute__((noreturn))` + `exit(status)`（`art_standalone/art/openjdkjvm/OpenjdkJvm.cc:312-316`），日志尾 `System.exit called, status: 10`，`atl_rc=10`；同批另外 4 枚是 `atl_rc=124`（跑到 60 s 超时）——只有 sample_unity 提前退。
   - 窗口**在崩溃之前已映射**：sway 采样 160/161/126 帧里**恒有且仅有 1 帧**看到 `|My project|`，随后消失（进程退出）。
   - ⇒ 正确表述：「**不影响窗口/WSI 路径能跑通**（窗口在崩前已出、判据仍取 5-window/ran_ok），**但影响本次运行的完整寿命**（崩后 ~1 s 内 `exit(10)`，不存在"崩了还继续渲染"）」。判据之所以仍绿，是因为 `scripts/atl-sandbox.sh:158` 的 `nl>0 && window_hit>0 ⇒ 5-window/ran_ok` 不把 `signal` 计数据当否决项。
5. **同一路径还有第二种死法（本轮实测）**：一次复跑在同一条 JNI 里死在更前面 —— `[Vulkan Loader] ERROR: vkGetDeviceQueue: Invalid device` → `libvulkan` 内 `abort`（SIGABRT，栈见 §6）。即"路径确定、死点不定"，两者都是 Unity swappy 在无真 device/swapchain 上的必然后果。

## §1 栈原文（`out/atl-t110-20261205/final2/sample_unity_app/raw/atl.log`，NUL 已滤）

转储件：`out/atl-t111-20261205/evidence/atl-log-crash-excerpt.txt`。

```
E/CRASH   (    2): pid: 2, tid: 218, name: UnityMain  >>> ~/.local/atl-20261205-patched/bin/android-translation-layer
E/CRASH   (    2): signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0xd8
E/CRASH   (    2): Cause: null pointer dereference
E/CRASH   (    2):     rax 00000000000000d8  rbx 0000000000000008  rcx 00007475e0033c90  rdx 000074764f20f101
E/CRASH   (    2):     r8  0000000000000000  r9  000074764ee74045  r10 000074764dfe0af0  r11 0000000000000202
E/CRASH   (    2):     r12 0000000000000000  r13 0000000012cd2920  r14 00000000000000d8  r15 000074764f20f138
E/CRASH   (    2):     rdi 00000000000000d8  rsi 0000000000000000
E/CRASH   (    2):     rbp 00007477301f6d80  rsp 00007477301f6d70  rip 00007477eb220d71
E/CRASH   (    2): backtrace:
E/CRASH   (    2):       #00 pc 0000000000003d71  …/libpthread_bio.so.0 (bionic_pthread_mutex_lock+64) (BuildId: ba26fd3e…)
	at libpthread_bio.bionic_pthread_mutex_lock(bionic_pthread_mutex_lock:64)
	at libunity.0xa38f15(Native Method)
	at libunity.0x593c8c(Native Method)
	at libunity.0x58ded4(Native Method)
	at libunity.0x58d4a5(Native Method)
	at libunity.0x2bcdca(Native Method)
	at libunity.0x2ab56f(Native Method)
	at libunity.0x2bec05(Native Method)
	at …sample_unity_app.art_jni_trampoline(art_jni_trampoline:157)
	at …boolean com.unity3d.player.UnityPlayer.access$300(boolean …UnityPlayer.access$300:48)
	at …boolean com.unity3d.player.UnityPlayer$e$1.handleMessage(android.os.Message)(…handleMessage:787)
	at …void android.os.Handler.dispatchMessage(android.os.Message)(…dispatchMessage:125)
	at …void android.os.Looper.loop()(…Looper.loop:487)
	at …void com.unity3d.player.UnityPlayer$e.run()(…UnityPlayer$e.run:210)
	…
I/android-translation-layer(    2): System.exit called, status: 10
atl_rc=10
```

注意 `#00` 是**精确**的崩点（`0x3d71`），其余帧的 pc 是「返回地址」，因此比对应 call 指令多 4（对齐时刻的 `-1` 再叠 5 字节 call）。下文一律按「帧值 = call 指令地址 + 4」解读。

## §2 崩点对到源码：`libpthread.c:501`

```c
/* out/atl-20261204/src/bionic_translation/pthread_wrapper/libpthread.c */
  137  #define IS_MAPPED(x) is_mapped(x->glibc, sizeof(*x))          /* ← 解引用 x->glibc */
  140  #define INIT_IF_NOT_MAPPED(x, init) do { if (!IS_MAPPED(x)) init(x); } while(0)
  498  int bionic_pthread_mutex_lock(bionic_mutex_t *mutex)
  499  {
  500      assert(mutex);                                        /* 只挡「正好是 0」 */
  501      INIT_IF_NOT_MAPPED(mutex, default_pthread_mutex_init); /* ← 崩在 pc 0x3d71 */
  502      return pthread_mutex_lock(mutex->glibc);
  503  }
```

反汇编（`out/atl-t111-20261205/disasm/libpthread-bio-lock.txt`）：

```
0000000000003d31 <bionic_pthread_mutex_lock>:
  3d41: cmpq   $0x0,-0x8(%rbp)      ; assert(mutex)
  3d46: jne    3d6d
  3d48..3d68:  __assert_fail 路径（-DP? 未开 NDEBUG）
  3d6d: mov    -0x8(%rbp),%rax     ; rax = mutex = 0xd8
  3d71: mov    (%rax),%rax         ; ← 崩：读 *(0xd8)（= mutex->glibc）
  3d74: mov    $0x28,%esi          ; sizeof(bionic_mutex_t)=40
  3d7c: call   is_mapped
```

`addr2line -e libpthread_bio.so.0 0x3d71` ⇒ `pthread_wrapper/libpthread.c:501`（与 tombstone 的 `+64` 一致：`0x3d71-0x3d31 = 0x40`）。

## §3 谁把 0xd8 递进来：libunity 的 5 段链（`out/atl-t111-20261205/disasm/libunity-callchain.txt`）

APK 里的 `lib/x86_64/libunity.so`（BuildId `0f199727…`，**stripped**，但 `.gnu_debuglink → libunity.sym.so` 未随包），故用反汇编 + 常量字符串定位：

| 帧 | tombstone 帧值 | call 指令 | 关键指令 | 含义 |
|---|---|---|---|---|
| #01 | `0xa38f15` | `0xa38f11` `call pthread_mutex_lock@plt` | `0xa38f10 push %rax; call …; test %eax,%eax; jne → "mutex lock failed"(0xb3f7c3)` | 薄封装：把 rdi 原样转给 `pthread_mutex_lock`，失败时打 `mutex lock failed` |
| #02 | `0x593c8c` | `0x593c88` `call 0xa38f10` | `0x593c7b mov %rdi,%rbx` / `0x593c7e lea 0xd0(%rdi),%r14` / `0x593c88 call` | 锁 `obj+0xd0`；`rbx` 存 obj（崩时 = `0x8`） |
| #03 | `0x58ded4` | `0x58ded0` `call 0x58fc64` | `0x58de78 mov 0x18(%rdi),%rbx`（链表头）/`0x58de8d mov 0x28(%rbx),%rdi`/`0x58de95 test %rbp,%rbp; je 0x58decd`（`rbp=0x30(%rbx)` 为空 ⇒ 走「无 shared_ptr」分支） | 遍历 swappy 记录；**记录的 `+0x28` 实现体 = NULL，`+0x30` 引用计数块 = NULL** |
| #04 | `0x58d4a5` | `0x58d4a1` `call 0x58de6e` | `0x58d483 mov %edi,%ebx`（bool 入参）、`0x58d485 lea 0xae2cbd,%rsi` | JNI 原生入口，签名串 = `void SwappyVk_setAutoSwapInterval(bool)` |
| #05 | JNI | — | `UnityPlayer$e$1.handleMessage:787` → `UnityPlayer.access$300` | Java 侧消息泵（swappy 刷新率/自动交换间隔提示） |

`0xa38f10` 这个薄封装 + `0x593c7e` 的 `+0xd0` 与 `0x58fc64` 的 `add $0x8,%rdi` 合起来正好给出 `0xd8`：

```
0x58de8d  rdi = *(node + 0x28)          ; = 0（记录没有实现体）
0x58fc64  rdi += 8                      ; 基类子对象调整 ⇒ 0x8（= 崩溃时的 rbx）
0x593c7e  r14 = rdi + 0xd0              ; 互斥量 ⇒ 0x8 + 0xd0 = 0xd8（= 崩溃时的 rdi/rax/r14）
0xa38f11  call pthread_mutex_lock@plt   ; → libpthread_bio 的 bionic_pthread_mutex_lock(0xd8)
```

同目录 `0xae2ce5` 是相邻的 `void SwappyVk_setAutoPipelineMode(bool)`（另一条同类入口），可互相印证「这张表按 C++ 签名串注册」的写法。

## §4 桩复现（`scripts/atl-pthread-probe.sh` + `out/atl-t111-20261205/src/pthread_0xd8_probe.c`）

桩**不重编译任何 ATL 产物**：`dlopen()` 只读前缀里的 `libpthread_bio.so.0`，`dlsym("bionic_pthread_mutex_lock")`，在子进程里造出与 libunity 同形的调用，用 `SIGSEGV`/`SIGABRT` 处理器打印 `si_addr` 与 pc 偏移（`ucontext` 的 `REG_RIP`）。

```
$ bash scripts/atl-pthread-probe.sh --probe all
[atl-pthread-probe.sh] probe d8     → ok（…/evidence/d8.txt）
[atl-pthread-probe.sh] probe null   → ok（…/evidence/null.txt）
[atl-pthread-probe.sh] probe uninit → ok（…/evidence/uninit.txt）
[atl-pthread-probe.sh] probe valid  → ok（…/evidence/valid.txt）
```

| 模式 | 输入 | 实测读数（`evidence/*.txt`） | 判据 |
|---|---|---|---|
| `d8` | `mutex = NULL + 0x8 + 0xd0` | `SIGNAL 11 si_addr=0xd8 sym=bionic_pthread_mutex_lock off=64 rip=…d71 rdi=0xd8` | 与 tombstone **同 fault addr、同 pc 偏移** |
| `null` | 正好 `NULL` | `pthread_0xd8_probe: ../pthread_wrapper/libpthread.c:500: … Assertion 'mutex' failed.` + `SIGNAL 6 … stage=assert(mutex)` | 证明 `assert` 只挡 0 |
| `uninit` | 清零的 40 B `bionic_mutex_t` | `lock=0 unlock=0` | shim 的 `mmap` 初始化路径正常 |
| `valid` | `init/trylock/unlock/lock/unlock` | `init=0 trylock=0 unlock=0 lock=0 unlock=0` | 正常路径不受影响 |

`--self-test`（离线，13 条含 NEG）= `PASS=13 FAIL=0`：`si_addr` 换 0x968 → 红、pc 偏移换 96 → 红、没崩 → 红、`d8` 档只拿到 assert → 红、`null` 档真 SIGSEGV（assert 失效）→ 红、`valid` 出现非 0 → 红、空输出 → 红。

## §5 影响判定（逐条有读数）

1. **不影响「窗口/WSI 能跑通」这条结论**：窗口在崩溃**之前**已映射。
   `sway-watch.jsonl` 采样帧 / 命中帧 = `final3: 161/1`、`final2: 126/1`、`t111 matrix: 160/1`、`t111 variant: 161/1` —— 恒为 1 帧，`window_hits=|My project|…`。
2. **影响本次运行的寿命**：`atl_rc=10`（`JVM_Exit` → `exit(10)`，`OpenjdkJvm.cc:312`），对照同批 4 枚 `atl_rc=124`（跑满 60 s 被 `timeout` 收）。所以上一份报告"进程存活"的说法**不成立**，已在本报告更正；"不致命"只在"判据仍取 5-window/ran_ok"这一层成立。
3. **不影响 ART/binder/渲染主路径**：崩的是 `UnityMain` 线程上的**刷新率/自动交换间隔提示**（swappy），不是第一帧的呈现路径；窗口已经出来，说明 GTK↔X11↔Unity 的建窗与首帧路径独立于这条 JNI。
4. **为什么判据没变红**：`scripts/atl-sandbox.sh:151-162` 的归因顺序里 `nl>0 && window_hit>0 ⇒ 5-window/ran_ok`，`signal` 只进 counters（本例 `signal=2`，即两处 SIGSEGV/SIGABRT 文本各命中一次）不参与否决 ⇒ **判据口径本身对"崩了但窗口出过"是宽容的**；这条要写进"读数怎么读"的注脚，不能当作"进程健康"。
5. **同一路径的第二种死法**：`out/atl-t111-20261205/evidence/atl-run-variant-*.log` 中一次复跑在同一条 JNI 上先触发 `[Vulkan Loader] ERROR: vkGetDeviceQueue: Invalid device` → `libvulkan` 内 `abort`（SIGABRT），栈 `libvulkan.0x42a6b ← libunity.0x4ba86d ← … ← 0x2bec05 ← art_jni_trampoline ← access$300`（`evidence/atl-variant-sigabrt.txt`）。⇒ 残留问题按"Unity swappy 在无真 device/swapchain 上的必然后果"归类，不是一次偶发。

## §6 修法（两行级描述；本轮不改 ATL 树）

1. **根因面（推荐、不动代码）**：这是 Unity 侧 swappy 集成在"没有真 Vulkan swapchain"时留下的空记录（`+0x28`/`+0x30` 全 NULL）——真机上 `SwappyVk_setWindow` 成功就不会发生。归入"APK/上游语义缺口（已知残留）"，不改 ATL；若要消掉，正路是让这个 APK 走真 swapchain（`ATL_DIRECT_EGL=1` 档 / 将来的真 Vulkan WSI），而不是在 shim 里猜指针。
2. **两行防御（可选、仅作本机手段）**：`src/libpthread/libpthread.c` 的 `bionic_pthread_mutex_lock/trylock/unlock`（`:498` / `:512` / `:520`）在 `assert(mutex)` 之后各加一句
   `if ((uintptr_t)mutex < 0x10000) return EINVAL;` —— null+偏移 的假指针不再解引用；效果是崩点变成 Unity 自己的 `mutex lock failed`（libunity `0xa38f1c` 那条分支）。
   代价：通用代码里加启发式，上游不会收，且只是"换个死法"，**不建议提上游**。
3. **不建议**在 `is_mapped()` 里做地址合法性探测：`mincore()` 对非法地址返回 ENOMEM 也会被当成"未映射"，随后 `default_pthread_mutex_init()` 会往 0xd8 写 mmap 指针 → 变成写崩，更糟。

## §7 不回归：默认档 5 枚矩阵（`ATL_PREFIX=~/.local/atl-20261205-patched`，`ATL_VKW_DIRECT_APKS=__none__`）

```
ATL_PREFIX=$HOME/.local/atl-20261205-patched ATL_VKW_DIRECT_APKS=__none__ \
ATL_VKW_OUT=$PWD/out/atl-t111-20261205/matrix bash scripts/atl-vulkan-wsi.sh --matrix
```

`out/atl-t111-20261205/matrix/matrix-20261205.tsv`（5 枚，`direct_egl` 全 0）：

| apk | stage | attribution | window_hit | counters | atl_rc |
|---|---|---|---|---|---|
| demo_app | 5-window | ran_ok | 1 | lifecycle=3 signal=0 | 124 |
| gles3jni | 5-window | ran_ok | 1 | lifecycle=3 signal=0 | 124 |
| sample_sdl2_app | 5-window | ran_ok | 1 | lifecycle=4 signal=0 | 124 |
| ndk_sample_endless_tunnel | 5-window | ran_ok | 1 | lifecycle=3 signal=0 | 124 |
| sample_unity_app | **5-window** | **ran_ok** | 1 | lifecycle=3 **signal=2** | **10** |

⇒ 与上一轮 `final3` 一致，**无回归**；`sample_unity` 的 `signal=2`/`atl_rc=10` 就是本报告定因的那条残留（本轮该次复跑取到了第二种死法 SIGABRT，见 §5.5）。

## §8 回滚

删本轮新增的两处即净（都不写系统路径、不装包、不改 ATL 前缀）：

```
rm -rf out/atl-t111-20261205            # 桩源码/二进制、evidence、disasm、matrix、logs
rm -f  scripts/atl-pthread-probe.sh
```

`~/.local/atl-20261204`、`~/.local/atl-20261205-patched`、`out/atl-20261204/src/` 全程只读、未改一个字节（`git status` 里只有本轮新增文件）。

## §9 产物索引（`out/atl-t111-20261205/`）

- `src/pthread_0xd8_probe.c`、`bin/pthread_0xd8_probe`：4 模式最小桩（d8/null/uninit/valid）
- `evidence/d8.txt`、`null.txt`、`uninit.txt`、`valid.txt`：桩的原始输出
- `evidence/atl-log-crash-excerpt.txt`：崩溃栈原文摘录（`final2`）
- `evidence/atl-run-variant-1.log`、`-2.log`：两次单枚复跑（均为 `0xd8`）
- `evidence/atl-variant-sigabrt.txt`：同一 JNI 的 SIGABRT 变体栈
- `disasm/libpthread-bio-lock.txt`：`bionic_pthread_mutex_lock` 反汇编 + `addr2line`
- `disasm/libunity-callchain.txt`：5 段调用链反汇编
- `disasm/libunity-jni-signature.txt`：`void SwappyVk_setAutoSwapInterval(bool)` / `…setAutoPipelineMode(bool)` 两串
- `matrix/matrix-20261205.tsv` + `matrix/<stem>/{raw/,verdict.txt,stages.txt,bwrap-argv.txt}`：默认档 5 枚矩阵与逐枚原始件
  （逐枚的 `appdata/`、`home/`、`tmp/`、`art-cache/` 跑完即删，只把 `tombstone_00` 拷到 `matrix/sample_unity_app/tombstone/`；整个产物树 804 KB）
- `logs/matrix.log`、`logs/variant-{1,2}.log`：编排层输出

## §10 L0 复核（第二十一轮收口，父代理独立复跑，不只信自报）

> 本节由父代理在子代理收口后补写；§0–§9 的读数是 lane b 的原始产物，未改动。

**已逐条核对的定因链**
- `out/atl-20261204/src/bionic_translation/pthread_wrapper/libpthread.c`：`:498` 函数、`:500 assert(mutex)`、`:501 INIT_IF_NOT_MAPPED` 逐行在位。
- `addr2line -e ~/.local/atl-20261205-patched/lib/x86_64-linux-gnu/libpthread_bio.so.0 0x3d71` ⇒ `…/pthread_wrapper/libpthread.c:501`；反汇编 `3d6d mov -0x8(%rbp),%rax; 3d71 mov (%rax),%rax`（+64 = `0x3d71-0x3d31`）。
- 真 log `out/atl-t110-20261205/final2/sample_unity_app/raw/atl.log` 原文：`signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0xd8` + `#00 pc 0000000000003d71 … (bionic_pthread_mutex_lock+64)`。
- `scripts/atl-pthread-probe.sh --self-test` = **PASS=13 FAIL=0**；`evidence/d8.txt` = `si_addr=0xd8 sym=bionic_pthread_mutex_lock off=64`，`evidence/null.txt` = assert 路径 SIGABRT。
- 只读硬线：`~/.local/atl-20261204` 与 `~/.local/atl-20261205-patched` 的 `libpthread_bio.so.0` sha 相同（`3763ef8c…`）、mtime 仍 `2026-12-04 11:29:53`。

**默认档矩阵独立复跑（三次，同一命令，仅环境不同）**

| # | 环境 | 结果 | 证据 |
|---|---|---|---|
| 1 | nvidia ICD，宿主 GPU `7.4/8.0 GiB` 被 `LimbusCompany.exe` 占（pid 4006924） | **3/5 `ran_ok`**；`ndk_sample_endless_tunnel`/`sample_unity_app` 落 `3-native/vulkan` 但 `window_hit=1` | `out/atl-l0check-20261205/matrix/` |
| 2 | 同上 + `VK_DRIVER_FILES=lvp_icd.json`（软件 Vulkan） | **5/5 `5-window ran_ok`**，全 `vulkan=0` | `out/atl-l0check-lvp-20261205/matrix/` |
| 3 | 同 #1（显存仍被占）+ 判据修复（下文） | **5/5 `5-window ran_ok`**，`sample_unity` 仍 `signal=2 / atl_rc=10` | `out/atl-l0check-nvfix-20261205/matrix/` |
| 4 | **补测（用户退出游戏后）**：nvidia ICD，宿主 GPU 空载 `952/8188 MiB` | **5/5 `5-window ran_ok`**，全 `vulkan=0`、`vkCreateDevice` 失败 **0** 条，`sample_unity` 仍 `signal=2 / atl_rc=10` | `out/atl-l0check-clean-20261205/matrix/` |

**差异成因（不是 APK/ATL 回归）**：#1 里 GTK/GSK 自己 `vkCreateDevice` 失败，打
`(android-translation-layer:N): Gdk-WARNING **: Vulkan: Loader Message: terminator_CreateDevice … vkCreateDevice call` +
`vulkaninfo` 同样 `ERROR_INITIALIZATION_FAILED` ⇒ 旧 `attribute()` 正则（`vkCreate[A-Za-z]*|VK_ERROR_[A-Z_]+`）
把这三行算进 `vulkan` 计数（每枚 3 条），于是即使 `window_hit=1` 也被降级。宿主显存一松（#2）就不出现；与 **PITFALLS #838** 同族（合成器自己打的 VK 提示被当成 App 的 Vulkan 失败）。

**判据修复（已应用，两份同步）**：`scripts/atl-run.sh` + `scripts/atl-sandbox.sh` 的 `nv=` 剥离正则加 `Gdk-WARNING|Gtk-WARNING`
（App 侧行从不带这两个前缀；`[Vulkan Loader] ERROR: vkGetDeviceQueue: Invalid device` 这类**App 自己的**行不受影响）。
自检：`atl-sandbox.sh --self-test` **PASS=10 FAIL=0**、`atl-vulkan-wsi.sh --self-test` **PASS=17 FAIL=0**；
配对证据 = 同宿主状态 #1（修前 3/5）↔ #3（修后 5/5），且 #3 里 `sample_unity` 的 `signal=2` 仍照实计数（真失败没被吞）。

**回滚**：删 `out/atl-l0check*-20261205*` 与 `scripts/atl-pthread-probe.sh` 即净；判据改动为两处正则两行（`git revert` 即可）。
