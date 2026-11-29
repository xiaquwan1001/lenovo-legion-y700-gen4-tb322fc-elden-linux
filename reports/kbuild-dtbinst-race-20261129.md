# `Makefile.dtbinst` 高并行 mkdir 竞态 — 根因、复现与上游 patch 候选（2026-11-29）

Lane：独立小件（kbuild，非 sm8750 专属）。零设备动作、零外发（只备料）。
上游现状核实 + reproducer + 修法 + 门禁全部完成。
**2026-11-29 更新（本 lane）：经复现验证，patch 降级为「本地加固候选，不投递」**——
根因确认是 uutils `install -D` 一家的问题，GNU install 不受影响（见 §1 与 §9），
上游 kbuild 大概率判 not-our-bug。详见 SENT.md。

## 1. 上游现状：linux 侧未修；根因 = uutils `install -D` 一家不合规，GNU 不受影响

- `git log v7.3..v7.4-rc4 -- scripts/Makefile.dtbinst scripts/Makefile.lib` → **空**；
  该文件自 8f66864cee447（"simplify dtbs_install by reading the list of compiled DTBs"）后
  一直用 `cmd_dtb_install = install -D -m 0644 $< $@`，v7.2 与 v7.4-rc4 逐字相同。
- lore（linux-kbuild，"dtbinst mkdir"/"dtbs_install File exists"）无相关线程（2026-11-29 检索）。
- **根因与影响面（2026-11-29 本 lane 复现验证，GNU 侧用真 GNU 二进制）**：
  - **uutils coreutils 0.10.0（本机默认 `install`，`rust-coreutils` 包）**：受影响。
    合成树 `-j16`×10 轮 9 轮失败；真树（7.2.15，1983 项 dtbs-list）`-j10`×6 轮 5 轮失败。
    uutils 上游 [#14862 "install -D isn't concurrency-safe"](https://github.com/uutils/coreutils/issues/14862)
    已 closed（修复），0.10.0 早于修复。
  - **GNU coreutils**：**不受影响**。本地 GNU 9.7（`/usr/bin/gnuinstall`）`-j16`×60 轮 0 失败；
    xargs `-P40` 直接并发 `install -D`（40 目录×30 文件）×3 轮 = 1200/1200、0 次 mkdir 失败；
    podman `ubuntu:plucky` 真件 **GNU 9.5**（9.5-3ubuntu2.1）同形状 ×10 轮 = 12000/12000、0 失败；
    真树 `dtbs_install -j10`×3 轮（未打补丁）0 失败。源码侧：GNU `src/install.c` 的
    `make_ancestor()` 走 gnulib `make_dir_parents()`，对并发 EEXIST（目录已被别人建好）容忍继续；
    `diff src/install.c v9.5..v9.7` 不触及该路径。
- 结论：**这是 uutils `install -D` 的实现缺陷（对 EEXIST 不宽容，不符合 mkdir 惯例），不是 kbuild 的 bug**。
  本仓 patch（给 recipe 加 `mkdir -p` 前缀）降级为**本地加固候选，不投递**：① 根因在 userland 且 uutils 上游已修；
  ② GNU 侧无缺陷，上游 kbuild 大概率判 not-our-bug；③ 本机规避（`DEB_BUILD_OPTIONS=parallel=1` 或
  加 `mkdir -p` 前缀 / 切回 GNU install）已够。留档见 `patches/upstream/kbuild-dtbinst-20261129/`。

## 2. 根因（哪一行竞争，贴代码）

`scripts/Makefile.dtbinst`（v7.4-rc4:19-20）：

```make
quiet_cmd_dtb_install = INSTALL $@
      cmd_dtb_install = install -D -m 0644 $< $@
```

`install -D` 隐式创建目标文件的前导目录。`-jN` 下多个 recipe 同时观察同一缺失目录，
各自在 install(1) 内部做 mkdir，输家拿 EEXIST 直接致命退出。真树 syscall 级证据
（7.2.15 树，`strace -f -e trace=mkdirat make ... dtbs_install -j10`，留痕 `/tmp/dtbinst-strace.log`）：

```
2496162 mkdirat(3, "amlogic", 0755) = 0
2496159 mkdirat(3, "amlogic", 0755) = -1 EEXIST (文件已存在)
```

两个相邻 PID 的并发 install 对同一目录 mkdirat，EEXIST 一方 abort → 整个 make 退出。
`scripts/package/builddeb`（`set -e`）第一步就是 `dtbs_install` → 废 deb（388 KB / 23 KB 两例，留痕
`/tmp/dpkg-build-lts.log`、`/tmp/dpkg-pack-lts.log`，后者第 55 行 `install: cannot create directory
'debian/linux-image-7.2-sm8750/usr/lib/linux-image-7.2-sm8750/allwinner'`）。

## 3. Reproducer 数字（绝对值）

`probes/kbuild-dtbinst-race/repro.sh`（POSIX sh，`timeout -k`，全部工作在 `mktemp -d`，含
`--selftest`、`--kernel-tree DIR` 真树模式、防「空跑假通过」的文件数守卫）。

合成树（40 vendor 目录 × 30 假 dtb，recipe 与 Makefile.dtbinst 逐字同型；2026-11-29 本 lane 复跑）：

| 场景 | install | 轮数 | 失败 |
|---|---|---|---|
| 未修，`-j16` | uutils 0.10.0 | 10 | **9**（本轮复跑；上一 lane 实测 10/10） |
| 未修，`-j16` | GNU 9.7（`/usr/bin/gnuinstall`） | 60 | **0** |
| 未修，`-j1`（阴性对照） | uutils | 3 | **0** |
| 已修，`-j16` | uutils | 10 | **0**（1200/1200 文件落盘，上一 lane 实测） |

另：GNU 9.5（podman `ubuntu:plucky` 真件）xargs `-P40` 直接并发 `install -D` ×10 轮 = 12000/12000、0 次 mkdir 失败。

真树（`build/replay-20261129/pristine-7.2.15`，1841 dtb + 142 dtbo = dtbs-list 1983 项；2026-11-29 本 lane 复跑）：

| 场景 | install | 轮数 | 失败 |
|---|---|---|---|
| 未修，`-j10` | uutils 0.10.0 | 6 | **5**（toshiba/altera/actions/xilinx/socionext；上一 lane 实测 2/6） |
| 未修，`-j10` | GNU 9.7 | 3 | **0** |
| 已修，`-j10` | uutils | 6 | **0**（1983 项全部落盘） |
| 已修，`-j10` | GNU 9.7 | 3 | **0** |
| 已修，`-j1` | uutils | 3 | **0** |

## 4. 修法 diff 与理由

在 `linux/` v7.4-rc4 干净 worktree（已 remove）实施，worktree commit `f5c6d6f180e6`：

```diff
--- a/scripts/Makefile.dtbinst
+++ b/scripts/Makefile.dtbinst
@@ -17,7 +17,10 @@ include $(srctree)/scripts/Kbuild.include
 dst := $(INSTALL_DTBS_PATH)

 quiet_cmd_dtb_install = INSTALL $@
-      cmd_dtb_install = install -D -m 0644 $< $@
+# mkdir -p is idempotent and tolerates a concurrent creator (EEXIST), unlike
+# some install implementations, whose leading-directory creation fails when
+# two parallel recipes race on the same missing directory.
+      cmd_dtb_install = mkdir -p $(dir $@) && install -D -m 0644 $< $@
```

理由：`mkdir -p` 幂等且对并发创建者容忍 EEXIST（对照实验 0 失败），把目录创建从
install(1) 的隐式、racy 行为里拿出来；`-j1`/串行语义不变（多一次幂等 mkdir）；不动任何
其他行为。patch：`patches/upstream/kbuild-dtbinst-20261129/0001-kbuild-fix-parallel-dtbs_install-race-on-leading-dir.patch`
（`git format-patch` 形态，正文英文，含复现数字 + `Reported-by`/`Link: uutils#14862`/`Signed-off-by`）。

## 5. 门禁输出

- `perl scripts/checkpatch.pl --strict 0001-*.patch`（v7.4-rc4 树内）：
  **total: 0 errors, 0 warnings, 0 checks, 11 lines checked**。
- 修后真树 `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dtbs_install -j10` × 8 轮全过，
  1983 项全落盘；`-j1` × 3 轮全过。
- 修后合成 `-j16` × 10 轮全过（1200/1200 文件）。

## 6. 投递命令草案

见 `patches/upstream/kbuild-dtbinst-20261129/SENT.md`（含 `git send-email` 命令；
收件人按 v7.4-rc4 MAINTAINERS「KERNEL BUILD + files below scripts/」= Nathan Chancellor +
Nicolas Schier + linux-kbuild@vger；任务原文写 Masahiro Yamada 已过时，按 MAINTAINERS 收件，
发送前建议 `scripts/get_maintainer.pl` 复核）。**本 lane 未执行 send-email。**

## 7. 三条可复跑命令（本轮实跑输出）

```sh
# ① 高并行 reproducer（未修，合成树，uutils 默认 install）
timeout -k 5 600 probes/kbuild-dtbinst-race/repro.sh -j16 -r10
#   → 2026-11-29 复跑：9 failed（round 8 FAILED install: cannot create directory '.../dst-8/v19' …）

# ①b GNU 侧对照（同命令，切 GNU install）：60 轮 0 失败
mkdir -p /tmp/bin-gnu && ln -sf /usr/bin/gnuinstall /tmp/bin-gnu/install
PATH=/tmp/bin-gnu:$PATH timeout -k 5 1800 probes/kbuild-dtbinst-race/repro.sh -j16 -r60
#   → 0 failed

# ② -j1 阴性对照
timeout -k 5 300 probes/kbuild-dtbinst-race/repro.sh -j1 -r3
#   → 0 failed

# ②b 真树（需 ARCH；repro.sh 现从环境透传 ARCH/CROSS_COMPILE）
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
timeout -k 5 900 probes/kbuild-dtbinst-race/repro.sh -j10 -r6 \
  --kernel-tree "$PWD/build/replay-20261129/pristine-7.2.15"
#   → 未修（uutils）5 failed；打上 mkdir -p 前缀后 0 failed

# ③ checkpatch 计数（需在内核树内跑；linux/ 缺 MAINTAINERS，用临时 worktree；仅备料留档）
cd linux && git worktree add /tmp/cp-check v7.4-rc4
cd /tmp/cp-check && perl scripts/checkpatch.pl --strict \
  /home/xuqianhui/y700-elden/patches/upstream/kbuild-dtbinst-20261129/0001-*.patch
#   → total: 0 errors, 0 warnings, 0 checks, 11 lines checked（上一 lane 实测，patch 未改）
cd /home/xuqianhui/y700-elden/linux && git worktree remove /tmp/cp-check
```

## 8. 本机规避（两条，均验证过）

1. 打包段：`DEB_BUILD_OPTIONS=parallel=1`（已实测稳定），或给 recipe 加 `mkdir -p $(dir $@) &&`
   前缀（本仓 patch 即此法，真树 `-j10`×6 轮 0 失败）。
2. 切回 GNU coreutils 的 `install`（本地 `/usr/bin/gnuinstall`，GNU 9.7；或容器/发行版装
   `gnu-coreutils`），不受该竞态影响。

## 9. 怎么区分 GNU 与 uutils 的 install（判别方法，本 lane 沉淀）

Ubuntu 25.x 的 `coreutils` 是 meta 包，`/usr/bin/install` 可能被 uutils 顶替，且
`/usr/bin/coreutils` 是 **uutils 多调用二进制**（同名不同物），容易被误认成 GNU：

```sh
install --version | head -1        # "install (GNU coreutils) 9.x" = GNU；"install (uutils coreutils) 0.10.0" = uutils
dpkg -S "$(command -v install)"    # gnu-coreutils = GNU；rust-coreutils = uutils
coreutils --version | head -1      # 若输出 "coreutils 0.10.0 (multi-call binary)" 则 /usr/bin/coreutils 是 uutils
```

## 10. 父代理纠正与再纠正（2026-11-29）

1. 上一 lane 原文写「GNU install 历来容忍该 EEXIST 竞态，只是 uutils 0.10.0 的 bug」。
2. 父代理随后称在「GNU coreutils 9.5」实测 16/1200 mkdir 失败，据此要求改稿为
   「GNU 与 uutils 均中招」。本 lane 复现该论断**失败**：真 GNU 9.7（`/usr/bin/gnuinstall`）
   合成树 `-j16`×60 轮 0 失败、xargs `-P40` ×3 = 1200/1200；podman `ubuntu:plucky` 真
   **GNU 9.5** 同形状 ×10 轮 = 12000/12000、0 失败；`diff src/install.c v9.5..v9.7` 不触及
   目录创建路径。
3. 再纠正（父代理认错）：其「9.5」实测用的是 `/usr/bin/coreutils`，实为 **uutils 多调用二进制**
   （`coreutils --version` = `coreutils 0.10.0 (multi-call binary)`、`dpkg -S` = `rust-coreutils`、
   `install --version` = `install (uutils coreutils) 0.10.0`），那 16 次 EEXIST 仍是 uutils，不是 GNU。
4. 终局口径：**归因回到上一 lane 的原判**——GNU 容忍并发 EEXIST（源码 + 真件复现），
   uutils ≤0.10.0 不容忍；kbuild patch 降级为本地加固候选，不投递（理由见 §1）。

## 11. 残留 / 移交

1. **投递决策已收口：不投**。patch/cover 保留作本地加固候选；`SENT.md` 标「未投递（决定不投）」。
2. PITFALLS 条目（GNU/uutils install 判别 + 本机规避）由父代理落盘，不在本 lane 范围。
3. 真树未修基线样本量小（本轮 5/6，上一 lane 2/6）；竞态概率性导致，绝对值以
   reproducer 合成树为准。
