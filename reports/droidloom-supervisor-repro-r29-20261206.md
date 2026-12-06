# droidloom supervisor 可复现构建（第二十九轮 lane c）：在役件 `0f175d5c…` **逐字节复现成功**

> 2026-12-06 11:39–11:55 CST。**主机侧**：只读源码/工具链，产物只写 `out/droidloom-supervisor-repro/`；
> **未上机**（不 ssh、不碰设备，不改 `/usr/bin/droidloom-*`），无邮件外发，未 git commit。
> 参照件 = 在役件本地副本 `out/limbus-howto-20261205/droidloom-supervisor-baseline`（sha = 在役 `0f175d5c…`）。
> 起因 = 第二十八轮 lane e 的 BLOCKED（`reports/limbus-singlekey-r28-20261206.md` §5）：同树重建只得
> `a5eaf0ad…`/`7674b461…`，2 422 600 B，symtab 只有一半 ⇒ 「只差一个键」的对照实验做不了。

## §0 结论（三条，都能指读数）

1. **在役件可逐字节复现**：`0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`，3 164 608 B —
   用**两个互相独立的空 target dir** 各全量构建一次，sha 相同（非偶然命中）。
2. **ROOTCAUSE: 差的是链接器，不是源码。** 在役件 `.comment` = `Linker: LLD 21.1.8 (/checkout/src/llvm-project/llvm 85a90d1…)`，
   即 **rustc 1.93.0 toolchain 自带的 rust-lld**；第二十八轮 e 用的是
   `CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc` ⇒ **GNU ld（bfd）**。
   同树同路径只换链接器即得 e 轮那个 `7674b461…`/2 422 600 B（逐字节相同）⇒ 742 KB 差额全在
   `.gcc_except_table`(390 448→57 224)、`.symtab`(570 720→314 352)、`.strtab`(503 715→333 057)，代码面只差 0.09%。
3. **第二个（次要）变量 = 源码绝对路径**：cargo 把 path 依赖的 `SourceId` 算进 `-C metadata`，rustc 用它派生
   符号内部化后缀 `.llvm.<hash>`。同一份源码换个绝对路径构建，除 `.strtab` 里 56 个 `.llvm.<hash>` 后缀外**所有段逐字节相同**
   （`cmp -l` 差异全部落在 `.strtab`）。故复现必须用**原始绝对路径** `/home/xuqianhui/elden-cache/build/droidloom-54-src`
   （`build` 是符号链接，必须 `readlink -f`）。**不带 R1 补丁 / 源码被改过则照样复现不出**（`development.rs` 必须 = 536c1287…）。

## §1 复现配方（脚本 `scripts/droidloom-supervisor-repro.sh`）

四个变量，缺一不可：

| # | 变量 | 值 | 怎么验 |
|---|---|---|---|
| 1 | 源码树 + 绝对路径 | `build/droidloom-54-src` → 真实路径 `/home/xuqianhui/elden-cache/build/droidloom-54-src` | `--self-test` 打印 `readlink -f` |
| 2 | 源码状态 | HEAD `bb527c6` + 7 个既有本地补丁（**含 R1 mounts**）；`development.rs` = `536c1287…` | `--self-test` 的 sha + R1 reverse-check |
| 3 | 工具链 | `rust-toolchain.toml` 钉 `1.93.0`，target `aarch64-unknown-linux-gnu`，宿主交叉 glibc（GLIBC ≤ 2.39） | `--self-test` 的 rust-lld 版本 |
| 4 | 链接器 | toolchain 的 **rust-lld 21.1.8**（gcc 驱动 `-B<dir>/ld.lld -fuse-ld=lld`），**不 strip、无 remap、无 sysroot** | 产物 `.comment` 的 `Linker: LLD` 行 |

```sh
cd /home/xuqianhui/elden-cache/build/droidloom-54-src      # 真实路径，不是 copy
CARGO_TARGET_DIR=<repo>/out/droidloom-supervisor-repro/target-origpath
CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=<repo>/out/droidloom-supervisor-repro/tools/aarch64-lld-cc.sh
cargo build --release --locked --offline --target aarch64-unknown-linux-gnu \
            -p droidloom-supervisor --bin droidloom-supervisor -j8
```

脚本三档（`--self-test` 不编译、离线，rc=0 = 前置齐）：

```
$ bash scripts/droidloom-supervisor-repro.sh --self-test
  ok: 源码真实路径 = /home/xuqianhui/elden-cache/build/droidloom-54-src（与在役件构建时一致）
  ok: rust-lld = LLD 21.1.8 (/checkout/src/llvm-project/llvm 85a90d119deb25b518867cd37d62c7b93b575a6f)（与在役件 .comment 同源）
  ok: 链接器探针通过（产物 .comment = Linker: LLD 21.1.8 …）
  ok: development.rs = 536c1287…（R1 已打，在役件源码状态）
  ok: R1 mounts 补丁已在树里（reverse-check 通过）
  ok: 在役件本地副本 = 0f175d5c…
$ bash scripts/droidloom-supervisor-repro.sh --build
  逐字节复现：0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76（3164608 B）
```

## §2 证据：2×2 归因实验（同一棵树、同一批源码）

| # | 源码路径 | 链接器 | 产物 sha256 | 大小 |
|---|---|---|---|---|
| **A** | 真实路径（原样） | **rust-lld 21.1.8** | **`0f175d5c…`**（= 在役件） | 3 164 608 |
| A′ | 同上，另一空 target dir 二次全量 | rust-lld | **`0f175d5c…`** | 3 164 608 |
| B | 同上 | **GNU ld**（`aarch64-linux-gnu-gcc`） | `7674b461…`（= r28 e 轮那个） | 2 422 600 |
| C | 同内容副本（别的绝对路径） | rust-lld | `50200a42…`（只差 `.llvm.<hash>`） | 3 164 552 |

逐类差异（A vs B，`out/droidloom-supervisor-repro/build/diff.tsv` 13 行）：

| 类 | 项 | A（在役/复现） | B（GNU ld） |
|---|---|---|---|
| 段 | `.text` | 1 290 264 | 1 291 368 |
| 段 | `.rodata` | 114 108 | 127 092 |
| 段 | `.gcc_except_table` | 390 448 | 57 224 |
| 段 | `.symtab` / `.strtab` | 570 720 / 503 715 | 314 352 / 333 057 |
| 符号 | `nm --defined-only` | 23 342（局部 `r` 15 537） | 12 599（局部 `r` 4 599） |
| 来源 | `.comment` Linker | `Linker: LLD 21.1.8 (/checkout/…)` | （无 Linker 行 = GNU ld） |
| 来源 | max GLIBC | `GLIBC_2.39` | `GLIBC_2.39`（同 glibc，排除 sysroot 变量） |

r28 报的「symtab 10 053 vs 4 784」是另一种计数刻度（e35 用的是 `readelf` 符号条目子集），比值一致（≈2×），不影响归因。

## §3 为什么 e 轮没发现（可执行的下一条定位命令）

e 轮的配方只设了 `..._LINKER=aarch64-linux-gnu-gcc`，而这台机器上**默认 `cc` 也往往就是 gcc** ⇒ 看起来「没设链接器」的
构建，实际是 GNU ld；`.text` 只差 0.09% 很容易被读成「源码几乎一致，差异在符号表/常量表，可能是 strip/debug 策略」。
**最快的判别命令永远先看 `.comment`**：

```sh
readelf -p .comment <binary> | sed -n '1,8p'     # 有 `Linker: LLD …` = rust-lld；没有 = GNU ld/bfd
```

结论式排查顺序（给下一次同类问题的三条命令）：

```sh
readelf -p .comment <在役件副本>                       # 1. 先定链接器
readelf -SW <在役件副本> | awk '$2==".symtab"||$2==".strtab"{print}'   # 2. 有 symtab ⇒ 没 strip
objdump -T <在役件副本> | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1 # 3. 定 glibc 世代（排 sysroot 变量）
```

## §4 给下一轮单键实验的可执行接续（本 lane 未执行，属设备 lane）

1. 打单键补丁（例 `ro.bootimage.build.fingerprint`，机制同 `patches-userland/droidloom-single-key-product-name-20261205/`：
   supervisor 生成的 `android-product.prop` 末尾追加一行）；
2. `bash scripts/droidloom-supervisor-repro.sh --build`（同一配方；只有补丁那一个 hunk 变）；
3. 判据：实验件与在役件 `cmp -l` 的差异应**只落在补丁涉及的 `.text/.rodata` 段与 `.strtab` 的 `.llvm.<hash>`/`.note.gnu.build-id`**，
   size 差 = 补丁字节量级（r19 的单键实验件 = +280 B，可作对照）。若 size 差 ≥ 数百 KB ⇒ 配方又跑偏了，**不要上机**。

## §5 边界与回滚

| 项 | 读数 |
|---|---|
| 设备 | **未上机**：无 ssh / 无 adb / 无 `/usr/bin/droidloom-*` 写入；在役件只在本地副本上比对 |
| 源码树 | 只读：`build/droidloom-54-src` 的 7 M + 2 ?? 与开工一致（构建用 `CARGO_TARGET_DIR` 外置到 `out/`） |
| 外发 | 零邮件（未跑 `SEND.sh --send`/`send-approval`/`mailctl`/SMTP 探针，无 `SENT.md`） |
| git | 未 commit / 未 gc / 未 prune |
| 构建槽 | `build-slot take y700-elden:droidloom-supervisor-repro --jobs 8`，脚本 EXIT trap 自动 `drop`（手工那笔已 drop） |
| 盘 | `out/droidloom-supervisor-repro/` ≈ 590 MB（两份对照 target dir + 产物 + 源副本）；删目录即回收 |

**回滚**：本轮无设备/SSOT 写面。`rm -rf out/droidloom-supervisor-repro` 即完全回退（脚本本身 `scripts/droidloom-supervisor-repro.sh` 无害，可留）。

## §6 工件

| 件 | 内容 |
|---|---|
| `scripts/droidloom-supervisor-repro.sh` | `--self-test` / `--build` / `--check`（三档，离线、带槽位） |
| `out/droidloom-supervisor-repro/build/droidloom-supervisor` | 复现产物（`0f175d5c…`，3 164 608 B） |
| `out/droidloom-supervisor-repro/build/sha256.txt` | sha/size/树提交/development.rs/toolchain/期望值 |
| `out/droidloom-supervisor-repro/build/diff.tsv` | 13 行逐类对照（段/符号/大小/来源 + GNU-ld 对照组） |
| `out/droidloom-supervisor-repro/readings.txt` | 2×2 原始读数、段表、路径敏感性实验、cmp/nm 输出 |
| `out/droidloom-supervisor-repro/logs/build.log`、`logs/self-test-probe.log` | 构建与链接器探针原始日志 |
| `out/droidloom-supervisor-repro/target-origpath/`、`target-gnuld/`、`target-pathcheck/`、`src-pathcheck/` | 三组对照的 target dir 与路径实验源副本（可复跑比对） |

## §7 遗留（给父代理收口）

1. **`reports/README.md` 需重生成**（本轮已就地跑 `scripts/reports-index.py`，若 lane b 之后又改了 `reports/`，以其为准）。
2. **孤儿状态（本轮共 3 篇，非 lane c 独有）**：`reports-orphan-check.py --check` 实测 rc=1，孤儿清单 =
   `droidloom-generation-r28-20261206.md`（28 轮 lane f）、`mail-comm-close-r29-20261206.md`（29 轮 lane a）、
   本报告。语料是角度层（`TASKS/ DEVICE/ RESOURCES/ PITFALLS/ SESSIONS/ HISTORY/ RUNBOOK-BRINGUP/`），
   三条 lane 的边界都不含这些文件 ⇒ 请在收口时统一补指针（本报告建议落在 `TASKS/next/T57.md` 第二节，与 r28 那条同处），
   否则 lane b 的 `b4` 会因孤儿变红。
3. r28 报的 `matrix`/`§5` 里「构建不可复现」的表述已由本报告取代；`TASKS/next/T57.md` 的对应句建议加「已复现，见本报告」。
