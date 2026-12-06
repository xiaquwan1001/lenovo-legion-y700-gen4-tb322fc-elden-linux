# lane c — droidloom supervisor 可复现构建（2026-12-06 11:39–11:58 CST，主机侧）

## 结论
在役 `/usr/bin/droidloom-supervisor` = `0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`（3 164 608 B）
**逐字节复现成功**（两次独立空 target dir）。ROOTCAUSE: r28 e 轮重建用的是 **GNU ld**，在役件是 **rust-lld 21.1.8**
（rustc 1.93.0 toolchain 自带）；同树同路径只换链接器即得 e 轮那个 `7674b461…`/2 422 600 B。次要变量 = 源码**绝对路径**
（进 cargo `-C metadata` ⇒ `.llvm.<hash>` 符号后缀，换路径只动 `.strtab` 里 56 个后缀）。

## 命令
```sh
bash scripts/droidloom-supervisor-repro.sh --self-test   # 离线前置校验，rc=0
bash scripts/droidloom-supervisor-repro.sh --build       # 构建 + sha256.txt + diff.tsv，rc=0
bash scripts/droidloom-supervisor-repro.sh --check       # 只比对
# 归因实验（脚本 --build 配方 + 只改链接器）
cd <real>/build/droidloom-54-src && CARGO_TARGET_DIR=out/…/target-gnuld \
  CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
  cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor --bin droidloom-supervisor -j8
```
配方四变量：① 真实路径 `/home/xuqianhui/elden-cache/build/droidloom-54-src`；② HEAD `bb527c6` + 7 本地补丁（含 R1），
`development.rs` = 536c1287…；③ toolchain `1.93.0`/target aarch64-unknown-linux-gnu/宿主交叉 glibc 2.39（无 sysroot）；
④ 链接器 = `aarch64-linux-gnu-gcc -B<dir>/ld.lld -fuse-ld=lld`（ld.lld → toolchain rust-lld），不 strip、无 remap。

## 原始读数
- 参照（在役副本）：`0f175d5c…` 3 164 608 B；`.comment` = `rustc 1.93.0 (254b59607)` / `Linker: LLD 21.1.8 (/checkout/src/llvm-project/llvm 85a90d1…)` / `GCC 15.2.0`；max GLIBC 2.39。
- 2×2：rust-lld+原路径 = `0f175d5c…`（两次，3 164 608）；GNU ld+原路径 = `7674b461…`（2 422 600，= r28 读数）；rust-lld+副本路径 = `50200a42…`（3 164 552，仅 `.strtab` 差 56 个 `.llvm.<hash>`）。
- A vs B 逐段：`.text` 1 290 264/1 291 368；`.rodata` 114 108/127 092；`.gcc_except_table` 390 448/57 224；`.symtab` 570 720/314 352；`.strtab` 503 715/333 057；`nm` 23 342/12 599。
- `cmp -l` 参照 vs 复现件 = 0（sha 全同）；参照 vs 副本路径 = 155 788（含 EOF，差异全在 `.strtab`）。

## 判据
`--self-test` rc=0（含链接器探针 `.comment` = `Linker: LLD 21.1.8 (/checkout/…`）；`--build` 产物 sha = 期望 `0f175d5c…`；
`build/sha256.txt` 首行 sha 前缀 `0f175d5c`；`build/diff.tsv` 13 行（段/符号/大小/来源 + GNU-ld 对照组）。gate `--lane c` rc=0。

## 回滚
零设备/SSOT 写面（**未上机**、不碰 `/usr/bin/droidloom-*`、无邮件、未 commit）。回滚 = `rm -rf out/droidloom-supervisor-repro`（≈590 MB）。
源码树只读：`build/droidloom-54-src` 的 `git status` 仍 7 M + 2 ??（构建 target dir 外置到 `out/`）。槽位已 drop。

## 遗留（父代理）
`reports-orphan-check --check` rc=1（3 篇孤儿：`droidloom-generation-r28-20261206.md`、`mail-comm-close-r29-20261206.md`、本报告）；
`reports/README.md` 已就地重生成（1191 篇/327 组），若 lane b 之后又动 `reports/` 以其为准。

## 产物
`scripts/droidloom-supervisor-repro.sh`；`reports/droidloom-supervisor-repro-r29-20261206.md`；
`out/droidloom-supervisor-repro/{build/{droidloom-supervisor,sha256.txt,diff.tsv},readings.txt,logs/,target-origpath,target-gnuld,target-pathcheck,src-pathcheck}`。
