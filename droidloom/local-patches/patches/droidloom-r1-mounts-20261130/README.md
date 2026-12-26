> **RETIRED 2026-12-06（T110 #17）**：理由 = 实验阴性（mounts 文本清洗后 `Kill Process` 仍 3、`ErrCode` 仍 `20059`），设备已回滚；上游替代 = 无（实验阴性）。文件保留作证据——在役 supervisor 复现配方仍引用本贴（`scripts/droidloom-supervisor-repro.sh` 的 reverse-check）。

# T57 R1 本地补丁：mounts 文本清洗（O1+O2+O3），2026-11-30

一次性实验补丁。基线 = `build/droidloom-54-src` HEAD `bb527c6` + 既有 7 文件本地补丁集
（`development.rs` 换件前 sha256 `246aac33c8ec32bbbde07c0f927ed1cb1f8eaa7842660a50c4e8b37631bce7e3`）。

**判据结果 = 阴性**（AppSealing 照杀），设备已回滚、源码树已回退；本目录只作证据/复现用。

## 文件

| 文件 | 说明 |
|---|---|
| `0001-r1-mounts-cleanup.patch` | 三件改动的纯 diff（6 hunk / 94 行），对 `246aac33…` 状态**正向干净可打** |
| `development.rs.orig` | 换件前 `runtime/droidloom-supervisor/src/development.rs` 原件（回退/对照用） |

## 应用 / 回退

```sh
cd build/droidloom-54-src
# 应用
patch -p1 < /home/xuqianhui/y700-elden/patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch
# 回退（二选一，等价）
patch -p1 -R < /home/xuqianhui/y700-elden/patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch
cp -a /home/xuqianhui/y700-elden/patches/local/droidloom-r1-mounts-20261130/development.rs.orig \
      runtime/droidloom-supervisor/src/development.rs
```

编译（与 `scripts/build-droidloom-userland-crates.sh` 同 env，trixie arm64 sysroot）：

```sh
export ELDEN_AARCH64_SYSROOT=$PWD/../../out/sysroot-trixie-arm64 ...
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
```

## ⚠️ 上机时必须同时换**两件**

`droidloom-supervisor` crate 出两个 bin，`development.rs` 的 `enter_development_cell()` 只编进
**`droidloom-supervisor`**（cell 入口）而不是 `droidloomd`：

```sh
install -m755 target/aarch64-unknown-linux-gnu/release/droidloomd           /usr/bin/droidloomd
install -m755 target/aarch64-unknown-linux-gnu/release/droidloom-supervisor /usr/bin/droidloom-supervisor
```

只换 `droidloomd` ⇒ 改动**静默不生效**（本轮实测：mounts 仍 `droidloom=92`）。

## 三件改动（回退前实测效果）

| # | 改动 | 实测削减 |
|---|---|---|
| O1 | `neutralize_sysfs_superblock_source()`：`enter_development_cell()` 早期 `umount2("/sys",MNT_DETACH)` + 重挂 `sysfs`（源名中性化） | 源字段 `droidloom-u1001` → `sysfs`，**61 行**品牌串归零（挂载点/内容/flags 不变） |
| O2 | cell init `PATH` 去掉 `/system/xbin` | 无挂载变化（`/system/xbin` 的 bind 在 `/etc/droidloom/cell.json`，未动） |
| O3 | 跳过 `source` 后缀 = `compat/removed-app` 的 file override | 挂载点数 **−11**（cell.json 里实为 11 条，含 `ThreadNetworkDemoApp`） |

cell 内合计：`grep -c droidloom /proc/self/mounts` **92 → 31**，总行 **327 → 316**。
判据：`Kill Process` 仍 3、`Root_Detection=1`、`ErrCode=20059`、+87 ms 即杀 ⇒ **mounts 被排除**。
