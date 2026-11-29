# SENT — kbuild dtbinst 并行 mkdir 竞态修复

- patch: `0001-kbuild-fix-parallel-dtbs_install-race-on-leading-dir.patch`
  （基线 v7.4-rc4，checkpatch --strict 0E/0W/0C；commit message 已按 2026-11-29 事实核验改写）
- cover: `cover-letter.txt`（顶部已加 `STATUS: NOT SENT` 标记）
- 状态：**未投递（决定不投，2026-11-29 父代理裁决，选 A）**。

## 不投的三条理由

1. 根因在 userland 实现：**uutils coreutils ≤0.10.0 的 `install -D` 对并发 EEXIST 不宽容**，
   且 uutils 上游已修（issue #14862）；
2. **GNU install 不受影响**（真 GNU 9.7 / podman 真 GNU 9.5 实测 0 失败 + `src/install.c`
   的 `make_ancestor()`/gnulib `make_dir_parents()` 源码佐证），上游 kbuild 大概率判 not-our-bug；
3. 本机规避已足够：打包段 `DEB_BUILD_OPTIONS=parallel=1`，或 recipe 加 `mkdir -p` 前缀 /
   切回 GNU `install`（`/usr/bin/gnuinstall`）。

## 投递命令草案

**勿直接执行。** 收件人段已按裁决删除；若将来重开投递，需先重查 `linux/MAINTAINERS`
（Kbuild 条目现维护者 Nathan Chancellor / Nicolas Schier，L: linux-kbuild@vger.kernel.org）
并用 `scripts/get_maintainer.pl` 复核后再重建命令。

## 事实沿革（父代理纠正与再纠正，详见 reports/…20261129.md §10）

1. 上一 lane 判「GNU 容忍、uutils 中招」→ 2. 父代理自称 GNU 9.5 也失败（误判：
   其 `/usr/bin/coreutils` 是 uutils 多调用二进制，`dpkg -S` = rust-coreutils）→
   3. 本 lane 用真 GNU 二进制复现失败（9.7 `-j16`×60 轮 0 失败；podman 真 GNU 9.5
   12000/12000、0 失败），归因回到原判。patch/cover 因此降级为「本地加固候选，不投」。

## 报备栏

- 未发送，无 MID / lore 链接 / patchwork 状态。
- 后续若改判投递：先按上一节重建收件人，发送后 60–120 s 内 lore 复核并回填本栏。
