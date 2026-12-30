# E8-F v3 宿主侧 aarch64 构建记录（host-only，**未上机 / 未部署 / 未 commit / 未 push / 零外发**）

- 日期：2026-12-30（UTC 05:13–05:15）
- 任务：E8-F v3 宿主侧 aarch64 构建备料（用户已批准构建；仅 host-side，不上机、不部署、不 commit、零外发）。
- 边界：未 ssh/adb/fastboot/device-lock、未改 `device/out/droidloom-74/`（另见「环境偏差」）、未改补丁文件本体、未 git commit/push/stage。

## 1. 结论（先数字）

| 项 | 读数 |
|---|---|
| sysroot | `device/out/sysroot-trixie-arm64`（本次新建，gitignored）：662 包 / 1.7G，`libc6=2.41-12+deb13u5`；14/14 关键 `.pc` ok |
| 临时源树 | `/tmp/droidloom-74-e8f-build`（pristine 74 复制 + 仅 apply `0001-e8f-selinux-file-appearance.patch`） |
| 补丁 sha256 | `4e3457d9fc7cabd433cd4e272ab99edc1aa41c02628b18c049497ab6710c6bc8`（未改） |
| patched `development.rs` | `6d14ce99fbec62ec885ee3aa709437f81685217cf7fc92c017174f8fe889e9e4`（与 README 记录一致） |
| 工具链 | `RUSTUP_TOOLCHAIN=1.93.0`（rustc 1.93.0 / cargo 1.93.0）+ `aarch64-linux-gnu-gcc 15.2.0` + `kernel/cache/build/tools/aarch64-cc-sysroot.sh` |
| 构建 | `cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor`；baseline 29.28 s，E8-F 9.14 s |
| 产物目录 | `device/out/droidloom-74-e8f/`（**新目录**，不覆盖在役件） |
| 产物 pair | `runtime-bins/droidloom-supervisor` `c0d79c58…926c24`（3 246 144 B）／`runtime-bins/droidloomd` `d3178ca3…2681f6`（6 388 600 B） |
| 同源配对 | 同批 `supervisor + droidloomd`（PITFALLS #630）；`droidloomctl` 同批构建但未随最小 pair 投放 |
| ELF 验证 | 两件 `ELF64 aarch64 PIE`、`interpreter /lib/ld-linux-aarch64.so.1`、`NEEDED=libgcc_s.so.1 libc.so.6`、max **GLIBC_2.39 ≤ 设备 2.41**、not stripped |
| A/B（vs 同环境重建 pristine 74） | supervisor 新增符号 `development::{provide_selinux_file_appearance,create_read_only_placeholder}` + `std::fs::File::set_times`，无删除符号；`droidloomd` 非布局符号 diff 为空 |
| QEMU 只读自检 | `qemu-aarch64 -L <sysroot> <bin> --help` 两件 rc=0（动态加载/参数解析可用） |
| 宿主单测 | `selinux_file_appearance_creates_read_only_placeholders_once ... ok`（1 passed; 0 failed） |
| 静态自检 | `droidloom-e8f-static-check.sh` → `RESULT PASS`（20 PASS，rc=0） |
| 状态 | **未上机 / 未部署**（设备侧行为、cell 挂载、SELinux 文件外观均未在设备/QEMU 全链验证） |

## 2. 构建命令（可复现）

### 2.1 sysroot（零 root；优先用仓内脚本）

```sh
cd /home/xuqianhui/y700-elden
export http_proxy=http://127.0.0.1:7890 https_proxy=http://127.0.0.1:7890 \
       HTTP_PROXY=http://127.0.0.1:7890 HTTPS_PROXY=http://127.0.0.1:7890
SYSROOT=$PWD/device/out/sysroot-trixie-arm64 LOCK=/tmp/sysroot-trixie-e8f.lock \
  bash distro/scripts/sysroot-add.sh
```

- 首轮并发下载有 17 个包失败（代理瞬断），脚本幂等重跑第二轮补齐 **662/662**；check 关键 `.pc` 全 `[ok]`、lock↔debs 一致、清单未解入 0。
- 用 `LOCK=/tmp/sysroot-trixie-e8f.lock` 避免改写仓库内 `distro/rootfs/sysroot-trixie.lock`。

### 2.2 源树与补丁

```sh
rm -rf /tmp/droidloom-74-e8f-build
cp -a /tmp/droidloom-74-pristine /tmp/droidloom-74-e8f-build
cd /tmp/droidloom-74-e8f-build
sha256sum runtime/droidloom-supervisor/src/development.rs   # c54a9537…
git apply --check /home/xuqianhui/y700-elden/droidloom/local-patches/patches/droidloom-e8f-20261230/0001-e8f-selinux-file-appearance.patch
git apply        /home/xuqianhui/y700-elden/droidloom/local-patches/patches/droidloom-e8f-20261230/0001-e8f-selinux-file-appearance.patch
sha256sum runtime/droidloom-supervisor/src/development.rs   # 6d14ce99…
```

单变量确认：`diff -qr /tmp/droidloom-74-pristine .` 仅 `runtime/droidloom-supervisor/src/development.rs` 不同；`git apply --check -R` rc=0。

### 2.3 交叉构建（同 e1e2 的 env 口径）

```sh
export RUSTUP_TOOLCHAIN=1.93.0
REPO=/home/xuqianhui/y700-elden
export ELDEN_AARCH64_SYSROOT="$REPO/device/out/sysroot-trixie-arm64"
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_SYSROOT_DIR="$ELDEN_AARCH64_SYSROOT"
export PKG_CONFIG_LIBDIR="$ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$ELDEN_AARCH64_SYSROOT/usr/share/pkgconfig"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$REPO/kernel/cache/build/tools/aarch64-cc-sysroot.sh"
export CC_aarch64_unknown_linux_gnu="$CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER"
export RUSTFLAGS="-L $ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu"
export CARGO_TARGET_DIR=/tmp/droidloom-74-e8f-build-target
export CARGO_BUILD_JOBS=4
cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor
```

> `-p droidloom-supervisor` 同时产出 `droidloom-supervisor`、`src/bin/droidloomd`、`src/bin/droidloomctl`；按 e1e2 最小 pair 口径只投放 `droidloom-supervisor + droidloomd`（PITFALLS #630）。

## 3. 产物（`device/out/droidloom-74-e8f/`）

| 文件 | 大小 (B) | sha256 |
|---|---:|---|
| `runtime-bins/droidloom-supervisor` | 3 246 144 | `c0d79c587f94f2337781d380a516b932613bb41751cbe3b373571a0e1e926c24` |
| `runtime-bins/droidloomd` | 6 388 600 | `d3178ca39643445c489d44120e528fae5ada788b409e672e80cf33a45e2681f6` |
| `SHA256SUMS` | 190 | 含上两行（`sha256sum -c` 2/2 OK） |
| `BUILD-INFO.txt` | — | 构建/验证完整记录 |

同批构建未投放：`droidloomctl` `d37073c4…40eb43`（2 762 168 B），不属最小 pair。
详细 `file`/`readelf`/符号/字符串/QEMU 读数见 `device/out/droidloom-74-e8f/BUILD-INFO.txt`；对照基线（同环境重建 pristine 74）：
`droidloom-supervisor 8199e3ed…cf4493`（3 243 184 B）、`droidloomd bcfda8e6…f52081`（6 388 576 B）。

## 4. 宿主验证命令与结果

```sh
# ELF/GLIBC
file device/out/droidloom-74-e8f/runtime-bins/droidloom-supervisor device/out/droidloom-74-e8f/runtime-bins/droidloomd
readelf -h/-l/-d/--version-info  <两件>   # ELF64 aarch64 PIE；NEEDED libgcc_s.so.1 libc.so.6；max GLIBC 2.39
# 补丁与符号面
nm -C --defined-only <baseline|e8f> | ... # e8f 仅 +2 个 development 函数 + File::set_times；无删除
strings -a <e8f> | grep -F ...            # "inspect/timestamp/write SELinux appearance placeholder"、"sys/fs/selinux"、"enforce"；无 selinux_version
# QEMU 用户态只读自检（不是上机）
qemu-aarch64 -L device/out/sysroot-trixie-arm64 .../droidloom-supervisor --help   # rc=0
qemu-aarch64 -L device/out/sysroot-trixie-arm64 .../droidloomd --help             # rc=0
# 宿主单测 + 静态自检
cd /tmp/droidloom-74-e8f-build && RUSTUP_TOOLCHAIN=1.93.0 cargo test -p droidloom-supervisor \
  --offline --target-dir /tmp/droidloom-74-e8f-test-target selinux_file_appearance
sh droidloom/local-patches/patches/droidloom-e8f-20261230/droidloom-e8f-static-check.sh
```

## 5. 遇到的坑 / 环境偏差 / 残余风险

1. **首轮 sysroot 下载 17 包失败**：`distro/scripts/sysroot-add.sh` 并发 `apt-get download` 经代理有瞬断，单包重试仍失败；**幂等重跑一次**即补齐 662/662（无需改脚本）。
2. **本工作区缺 `device/out/droidloom-74/`（在役 74 产物目录）与 `device/out/droidloom-74-e1e2/`**：任务开始时 `ls` 报不存在。因此未能直接对在役二进制做 A/B；改用**同环境重建 pristine 74 baseline**（size 与 e1e2 报告基线逐字节一致）做符号/字符串 A/B，并用 `integrity/reports/limbus-droidloom-e1-e2-host-prep-20261228.md` 记录的在役 sha 做人工对账。本任务未创建/删除/修改该两目录，需父会话留意该偏差。
3. **未与 E1/E2 叠加**：按任务要求只 E8-F 单变量构建；补丁本身仍可单独与 E1/E2 同树 apply（static-check 已验证）。
4. **QEMU 自检边界**：只验 `--help`（动态解释器/GLIBC/参数解析）；未在 QEMU 内跑 cell 或验证 `/sys/fs/selinux/{load,enforce}` 创建与 epoch-0 时间戳——该行为属**未上机**，等待批准窗口按 README §3 读回。
5. **残余风险**：重建基线 sha 与 e1e2 报告 baseline sha 不同（构建树路径/metadata 差异，符号面与 size 一致）；上机前仍应按 README §3.2 备份并在设备核对在役三件 sha；`droidloomd` 仅 metadata 变化，需与 supervisor 同批换。
