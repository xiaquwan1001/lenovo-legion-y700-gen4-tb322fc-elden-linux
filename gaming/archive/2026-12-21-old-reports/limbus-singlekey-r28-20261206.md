# limbus 反作弊 r28 lane e：属性面「入口级」新证（foreach/read 否证）+ 单键矩阵判决

> 2026-12-06 10:35–10:50 CST。设备 **只读为主**：整笔 `scripts/device-lock.sh` 窗（4 笔，见 §7），零分区/零槽位写入、
> 零 supervisor 替换、零 `pm clear`、零重装、不改宿主内核；`adb -s 10.177.0.2:5555`（`MDX5T…` P40pro 未触碰）。
> 唯一设备写面 = tracefs 临时探针（用后已清，`TRACE_CLEANED`）+ `/tmp` 临时件。宿主侧 Steam/LimbusCompany.exe 未触碰。

## §0 结论先行（四条，都能指证据）

1. **属性面 API 侧「全表枚举」被否证（本轮新事实）**：r22 的 uprobe 只打了 `__system_property_find` / `__system_property_get`
   两个入口。本轮把 bionic 属性面**全部 7 个入口**都打上（含 `read`/`read_callback`/`foreach`/`find_nth`/`serial`），
   在 7.79 s 窗、84 828 条事件里：**`__system_property_foreach` = 0、`__system_property_find_nth` = 0、`__system_property_read` = 0**
   （全系统 0，app 家族 0）⇒ 「AppSealing 用全表枚举找可疑属性」这条**在 API 层不成立**。
   `__system_property_read_callback` 有 118 次（app 家族 17 次），但它的 `prop_info*` 只可能来自 `__system_property_find`
   ⇒ **键集不扩大**，`find/get` 的键清单就是完整读取集。
2. **判定线程 `Thread-3` 的读取集本轮逐键复现**（方法有牙）：两代 `Thread-3-529527`（+0.236 s）与 `Thread-3-529869`（+3.460 s，
   Δ3.22 s ≈ 历史 SIGALRM 3.13 s）各读 `ro.build.fingerprint`×2、`ro.build.product`×2、`ro.build.version.incremental`×1、
   **`ro.bootimage.build.fingerprint`×2**。前三条已被历史单键全阴性否证。
3. **下一件该测的单键已判决 = `ro.bootimage.build.fingerprint` 的「存在性」**（本机 **空**，零售机 = `ro.build.fingerprint`）——
   r22 把它归为「空值 ⇒ 非判据」，但**空值本身**就是一条廉价的一致性信号，而它正是 Thread-3 每代必读的两条键之一。
   本轮**没有**执行这条实验，原因见 §5（前置条件被打破，硬来会把实验做成混淆实验）。
4. **单键二进制实验的前置条件本轮 BLOCKED**：在役 `/usr/bin/droidloom-supervisor` = `0f175d5c…`（3 164 608 B），
   用当前树 + 既有交叉编配方**复现不出来**（重建 = `a5eaf0ad…` / 还原残留后 `7674b461…`，2 422 600 B；
   `.text` 只差 0.09% 但 symtab 10 053 vs 4 784）。附带发现并已还原：源码树里残留着 **r22 incremental 实验**的
   `app_properties.rs` 改动（`ro.build.version.incremental` 硬编码 `2026120500`），上一轮只还原了 `development.rs`。

## §1 前置门与基线回读（本轮实测）

```
# 前置门（改动前，10:35:56 CST，e01-explore.txt）
$ adb -s 10.177.0.2:5555 shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany
com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity            # rc=0，门过

# 在役件（改前=改后，逐字节未变；e04/e21/e31/e40）
0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76  /usr/bin/droidloom-supervisor  3 164 608 B
2f44f1b0ab1ebf51a9f319bd829ad22d3e2c708828bd7866b0079539f6c56d8d  /usr/bin/droidloomd
```

一次真实 launch（`droidloomctl launch` → `task=175`，10:41:17 CST）的**基线回读**（`e28-launch-judge.txt` / `e29-hkr-baseline.txt`）：

| 判据 | 要求（阳性） | 本轮实测 |
|---|---|---|
| `.hkr` `Root_Detection` | 翻 0 | **1**（`2026-12-06AM024220.hkr`，`createdTime 02:42:20AM GMT`） |
| `.hkr` `ErrCode` | ≠20059 | **20059**；`Emulator_Detection` 空；`hackingDetectedTimeFromLaunch=82` |
| `E AppSealing: Kill Process` 计数 | 0 | **3**（02:41:17.625 / 02:41:20.806 / 02:41:28.108，均 `[20059]`） |
| 存活 | >60 s | t+10 `pidof` = 空；t+70 = 空 |
| cell 态 | `Android is ready` | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready` |

⇒ 判定链与历史 23/23 一致（`hackTime` 47–90 ms 带内，本轮 82 ms），**判据没被本轮取证动作吞掉**。

## §2 本轮新取证：属性面 7 入口 uprobe（主证据）

- 载入点 = cell bionic libc `/proc/<zygote>/root/apex/com.android.runtime/lib64/bionic/libc.so`
  （sha `ca50882f…`，1 362 528 B，`e02-symbols.txt`）。7 个入口偏移（`readelf -sW` 实测）：
  `find=0x9e230`、`get=0x9e290`、`read=0x9e250`、`read_callback=0x9e270`、`serial=0x9e2f0`、`find_nth=0x9e340`、`foreach=0x9e360`。
- 探针语法与 r22 同（`key=+0(%x0):string`，对 `find`/`get`/`read_callback` 取键名；`read`/`foreach`/`find_nth` 只计数）。
- **教训（PITFALLS 候选）**：本机内核新建 uprobe 事件 `enable` **默认 = 0** —— 第一笔照着 r22 的流程定义完就 `tracing_on=1`
  只收到 **0 事件**（`e11-uprobe-trace.txt`，12 行全是表头）；必须 `echo 1 > $TR/events/uprobes/enable`（或逐事件 enable）
  再开 trace。同理清理必须先 `echo 0 > events/uprobes/enable` 再 `echo > uprobe_events`，否则 EBUSY（本轮实测）。
- 采集窗：buffer 2 048 KB/CPU，`entries-in-buffer/entries-written = 93 279/93 279` ⇒ **无覆盖丢失**；解析 84 828 行。

| 入口 | 全系统 | app 家族 | 判决 |
|---|---|---|---|
| `__system_property_find` | 2 730 | 292 | 键清单主来源（r22 已覆盖） |
| `__system_property_get` | 742 | 177 | 同上 |
| `__system_property_read_callback` | 118 | 17 | 键由 find 取得 ⇒ 不扩大键集 |
| `__system_property_read` | **0** | **0** | bionic 内部专用，外部 0 调用 |
| `__system_property_foreach` | **0** | **0** | **全表枚举假说否证** |
| `__system_property_find_nth` | **0** | **0** | 同上（foreach 的另一半） |
| `__system_property_serial` | 81 238 | 11 130 | 轮询面（binder/Unity 自旋），非判定入口 |

`Thread-3` 两代读取集（`e32-trace-analysis.txt`）：

```
Thread-3-529527  +0.236 s  身份键={fingerprint:2, build.product:2, incremental:1, bootimage.build.fingerprint:2}
Thread-3-529869  +3.460 s  同上（第二代码名，Δ3.22 s ≈ SIGALRM 看门狗 3.13 s）
```

**方法边界**：uprobe 只能看 API 入口。app 进程的 maps 里有 `/dev/__properties__` 的 `r--s` 映射（T57 §18 同 inode 307 / 00:54 实测）
⇒ 「直接 mmap 字节扫描属性区、完全不调 API」这条路**本轮看不见、仍未否证**，且现在它是属性面唯一剩下的解释（API 面 7 入口全阴性）。

## §3 属性值清单（只读，`e34-identity-inventory.txt`）——为什么下一条是 bootimage

| 键 | 本机值 | Thread-3 读 | 零售机应然 | 备注 |
|---|---|---|---|---|
| `ro.build.fingerprint` | `Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys` | ✔×2/代 | 同形 | 3 段单键已全阴性 |
| **`ro.bootimage.build.fingerprint`** | **空** | ✔×2/代 | **= ro.build.fingerprint** | **唯一「读到了但值是空」的身份键** |
| `ro.product.build.fingerprint` | `generic/aosp_cf_arm64_only_phone/vsoc_arm64_only:…` | ✘ | = 分区指纹 | 未读 |
| `ro.vendor.build.fingerprint` | `Droidloom/droidloom_arm64/droidloom_arm64:17/…/eng.logix:user/release-keys` | ✘ | 同形 | 第 4 段 `eng.logix` |
| `ro.odm.build.fingerprint` | 空 | ✘ | 空或同形 | — |
| `ro.hardware` / `ro.boot.hardware` | `droidloom` | ✘（主进程读 1 次） | 平台名 | 未读于判定线程 |
| `ro.hardware.egl` | `mesa` | ✘ | `adreno`/`mali` | 未读于判定线程 |
| `ro.build.host` | `ec994f08804b` | ✘ | 构建机名 | 容器 id 形态 |
| `ro.build.description` / `display.id` | `aosp_cf_arm64_only_phone-user 17 …` | ✘ | 同形 | cuttlefish 串 |
| `ro.serialno` / `ro.boot.serialno` | `droidloom` | ✘ | 设备序列号 | — |

## §4 下一件该测什么 + 为什么（判决，不是承诺）

**首选 = `ro.bootimage.build.fingerprint`（存在性单变量，值为 `ro.build.fingerprint` 同串）。** 理由按证据强度排序：
1. 它在**判定线程每代读 2 次**的读取集里（本轮实测），而历史单键把「读过且非空」的键全否证了——剩下唯一「读过但值为空」的就是它；
2. 零售机上它恒等于 `ro.build.fingerprint`，本机为空 ⇒ 一条**不依赖品牌串、只看有无/不一致**的判据，正好对上 `hackTime 47–90 ms`
   这种「一两个 getprop 就够」的时间尺度；
3. 严格单变量可行：它是 init 从 `ro.bootimage.build.*` 派生的叶子键，**不是** fingerprint 派生的输入；在 supervisor 的
   `bind_product_properties()` 末尾追加一行即可（与 r22 `ro.product.name` 同机制，已验证该机制能压掉派生），**不触碰任何
   `ro.product.*` ⇒ 不会重演 2026-11-29「六键同改致 PM 层 launcher 不可解析」**；回滚 = supervisor sha。

**次选（若首选阴性）= 属性区「组合脱敏」而不是继续单键**：本轮已把 API 面 7 入口全否证，若单键仍不翻绿，
唯一自洽的解释是「按整体像不像改造过的 cell 判」或「mmap 直扫属性区」，两者都要求一次性把 `aosp_cf*`/`droidloom`/`mesa`/`eng.logix`
这组值一起换掉（R3 路线），且必须先修 PM 面（六键同改的历史副作用）。**不建议**再逐键烧 15–20 min/条。

**不建议现在做的事**：`maps` 内容面（父代理 2026-12-05 已裁「不开新采集窗」）、`libbinder` 内容面（必致 cell 不 ready）、
`maps fd 复读 1181`（父代理已裁不投入）。

## §5 BLOCKED：单键二进制实验的构建可复现性（本轮最重要的负面发现）

要做的实验必须满足「实验件与在役件只差一个键」。本轮按 r22 的同一棵树重建：

```
$ cd build/droidloom-54-src && CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
      cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor --bin droidloom-supervisor
   Finished `release` profile [optimized] target(s) in 12.64s
$ sha256sum target/…/droidloom-supervisor   → a5eaf0adb1f3141477f5ec41491e1c94ea09390a965923451eb3d09505e7385c  2 422 440 B
在役件（期望值）                            → 0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76  3 164 608 B
```

追因（`e35-build-delta.txt`）：`.text` 1 290 264 vs 1 291 384（差 +0.09%）、`.rodata` 114 108 vs 127 220、
symtab 条目 **10 053 vs 4 784**（局部 `r`/`t` 符号多一倍）⇒ **代码面几乎一致，差在符号表/常量表**，即「构建配方不同」而非「源码不同」。
本轮只追到这一步（时间盒），**没有再往下试配方**（不拿未验证的二进制上机）。

附带发现并已还原（**取证在 e36**）：源码树 `app_properties.rs` 里残留着 r22 incremental 实验的改动 ——
`release_properties()` 把 `ro.build.version.incremental` 硬编码成 `2026120500`（`git diff` 见 `e36-tree-residue-app_properties.diff`）。
r22 报告称「源码已还原为改动前 sha」，实际只还原了 `development.rs`；这条残留会在**下一次 cell 重启**时把 incremental 改成 2026120500。
本轮已 `git checkout --` 还原（该文件现与 HEAD 一致，树回到「7 个既有本地补丁」状态）。

⇒ **下一轮的前置动作**（给父代理排程）：先把「在役件可复现」修回来（对 `.rodata`/symtab 差值试配方：是否 `debug=1`+`strip --strip-debug`、
是否整 workspace 构建、是否 `-C link-dead-code`），再跑 §4 首选单键。

## §6 回滚与逐字节核对（本轮零写）

| 项 | 改前 | 改后 | 判决 |
|---|---|---|---|
| `/usr/bin/droidloom-supervisor` | `0f175d5c…` 3 164 608 B | `0f175d5c…` 3 164 608 B | 逐字节相同（**本轮未写**） |
| `/usr/bin/droidloomd` | `2f44f1b0…` | `2f44f1b0…` | 未动 |
| cell 态 | `Android is ready` | `Android is ready`（10:49:27 CST 复核） | 复验通过 |
| `resolve-activity` | 可解析 | 可解析（10:49:28 CST） | 门仍过 |
| tracefs | 空 | `tracing_on=0`、`uprobe_events` 0 B、`kprobe_events` 0 B、`trace` 515 B（表头）、`r28` 探针残留 0 | **TRACE_CLEANED**（`e33-trace-cleanup-final.txt`） |
| 源码树 | 7 M + 2 ?? | 7 M + 2 ??（`app_properties.rs` 由残留还原） | `git status --porcelain` 同开工时 |

**命令级回滚（若后续部署了实验件）**：`systemctl --user stop droidloom.service` → `install -m755 <在役备份> /usr/bin/droidloom-supervisor`
→ `sha256sum` 对 `0f175d5c…` → `systemctl --user start droidloom.service` → `droidloomctl status` 出现 `Android is ready` → 复验 `resolve-activity`。
tracefs 回滚 = `echo 0 > events/uprobes/enable; echo > uprobe_events; echo > trace`（顺序不能反，否则 EBUSY）。

## §7 时序（锁内串行，4 笔锁窗）

| 时刻 (CST) | 动作 | 件 |
|---|---|---|
| 10:35:55 | 锁窗 1：只读勘探（cell/件 sha/tracefs/zygote/driver 竞争面） | `e01-explore.txt` |
| 10:36:10 | 锁窗 2：cell libc 定位 + 7 入口符号 + uprobe 可定义性 | `e02-symbols.txt` |
| 10:38:41 | 锁窗 3：第一笔 launch+trace（**0 事件**，enable 默认 0） | `e08`–`e15`、`e11-uprobe-trace.txt` |
| 10:40:10 | 锁窗 3b：uprobe 调试（发现 `events/uprobes/*/enable=0`） | `e16-uprobe-debug.txt` |
| 10:41:14 | 锁窗 3c：修正版 launch+trace（84 828 事件）+ 判据 + 清理 | `e20`–`e31`、`e26-uprobe-trace.txt.gz` |
| 10:47:23 | 锁窗 4：tracefs 终清 + 身份键清单 | `e33`、`e34` |
| 10:49:27 | 锁窗 5：收尾回读（sha/cell/门/hkr 只读取回） | `e40-final-readback.txt`、`hkr-2026-12-06AM024220.hkr` |
| 10:5x | 主机侧：构建复现性验证 + 残留还原 + 矩阵/报告 | `e35`、`e36` |

## §8 残余与边界

1. **未做真正的单键改动**（PLAN 建议的 flavor/device 已于 2026-12-05 全阴性，重复无信息量；新选的 bootimage 单键卡在 §5 构建不可复现）。
   本轮交的是「只读取证 + 下一件判决」，按派工单口径算完成，但**不声称**任何键被本轮否证。
2. `Thread-3` 的绝对时刻与 `.hkr` `hackTime=82 ms` **不同轴**（trace 用 monotonic、hkr 用 AppSealing 自计时），本报告只做
   「同窗 + 两代节拍」对齐，不推「哪条读发生在 82 ms 内」。
3. read_callback 的键名无法从 `%x0`（`prop_info*`）取得；本轮结论「键集不扩大」依赖「`prop_info` 只能由 find 取得」——
   `foreach`/`find_nth` = 0 是本轮实测支撑，若将来看到这两个入口非 0，则该结论要重开。
4. 宿主存在另一个无人值守会话（`pi-auto-limbus-auto`）可能并发 launch；本轮 3 条 kill 行与本轮 `task=175` 时间窗对齐，
   且判据（`Root_Detection=1`/20059/`hackTime 82`）与历史逐项一致，未见外部读数混入。
5. 单次采样（每态 1 次 launch），采样成本按时间盒控制；统计口径要 3 次以上。
6. 属性区 mmap 直扫通道**完全未观测**（uprobe 不可见），是本报告唯一的「结构性盲区」。

## §9 件索引（`out/limbus-r28-20261206/`，共 30 件）

| 件 | 内容 |
|---|---|
| `matrix.tsv` | 16 行通道矩阵（`channel/decision/evidence`，含历史 5 条单键 + 本轮 4 条新证 + 3 条不可测面） |
| `e26-uprobe-trace.txt.gz` | 本轮主证据：7 入口 uprobe 原始 trace（93 279 条，7.79 s 窗，无覆盖丢失） |
| `e32-trace-analysis.txt` | 解析结果（入口计数 / app 键清单 / Thread-3 两代读取集 / 负对照） |
| `analyze-r28.py` | 可复跑分析器（读 .gz，重算 e32 全部读数） |
| `e05-getprop-baseline.txt` / `e34-identity-inventory.txt` | 668 键基线 / 24 条身份键现值（含 bootimage 空值） |
| `e28-launch-judge.txt` / `e29-hkr-baseline.txt` / `hkr-2026-12-06AM024220.hkr` | 三判据读数 / `.hkr` 字段 / `.hkr` 原件 |
| `e01`/`e02`/`e16` | 勘探 / 符号表 / uprobe enable 调试（含 0 事件教训） |
| `e33-trace-cleanup-final.txt` / `e40-final-readback.txt` | TRACE_CLEANED 终态 / 设备收尾回读 |
| `e35-build-delta.txt` / `e36-tree-residue-app_properties.diff` | 构建不可复现的段/symtab 差值 / r22 树残留 diff |
| `10`/`11`/`20`/`21`/`22`/`30`/`40-*.sh` | 本轮全部驱动脚本（可复跑，全部 `timeout -k` + device-lock） |
