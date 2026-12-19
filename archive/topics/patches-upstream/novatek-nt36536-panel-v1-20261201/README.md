# novatek-nt36536 panel v1（4 枚，重放到 v7.4-rc5，2026-12-01）

**状态：✅ 已投递 2026-12-01T09:14:50Z（5 封全 `Result: 250`）** —— 台账与归档复核见同目录 `SENT.md`；本目录其余说明保留下件时点（备料阶段）的原样。

上游化账面缺口 = `TASKS/README.md` **N2**（m3-4 panel 系列 2026-10-13 起一直 upstream-ready 但从未投递）。
来源系列 = `../m3-4-2026-10-13/`（原件，基线 7.3-rc7、`24a19b953e`）；本目录 = 该系列 4 枚的
**v7.4-rc5 重放 + 门禁复跑 + 可投件**，逻辑不改。复盘报告 = `archive/20261219-reports-old/n2-panel-replay-20261201.md`。

## 0. 基线

| 项 | 值 |
|---|---|
| 上游树 | `/home/xuqianhui/elden-cache/src/geekidos-linux` 的 worktree `/tmp/n2-panel-20261201` |
| 基线提交 | `fe6ff8d5d675c` = **Linux 7.4-rc5**（2026-11-29） |
| 目标文件 | `drivers/gpu/drm/panel/panel-novatek-nt36536.c`（基线 486 行，唯一 of_device_id = `csot,pp8807hb1-1`，`is_dual_dsi = true`） |
| 系列总 diff | 1 file changed, **58 insertions(+), 16 deletions(-)** |
| 补丁数 | 4（+ cover = 5 封） |

> 口径差异说明：`../m3-4-2026-10-13/README.md` 写的 `62 insertions(+), 18 deletions(-)` 是**含被排除的
> H1 `to_primary_dsi` hunk**（+4/−2）的本地全量 diff；本系列 4 枚 = 58/16，与逐个 `--shortstat` 相加一致。

## 1. 复跑命令（从零到可投件）

```sh
build-slot take y700-elden:n2-panel --jobs 6
git -C /home/xuqianhui/elden-cache/src/geekidos-linux \
    worktree add --detach /tmp/n2-panel-20261201 fe6ff8d5d675c
cd /tmp/n2-panel-20261201
for p in /home/xuqianhui/y700-elden/patches/upstream/m3-4-2026-10-13/000[1-4]-*.patch; do
    git apply --check "$p" && git apply "$p" || break      # 累计校验（见 GATES.md G2）
done
git checkout -- .                                          # 回到 pristine
git am /home/xuqianhui/y700-elden/patches/upstream/m3-4-2026-10-13/000[1-4]-*.patch
# 门禁见 GATES.md；出件 = git format-patch -4 --cover-letter --no-signature fe6ff8d5d675c..HEAD
```

收工删树：`git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree remove --force /tmp/n2-panel-20261201`
（本目录交付时该 worktree **保留**，`build-slot` 已 drop）。

## 2. 系列（4 枚，按序）

| # | 文件 | 逻辑 | 上游现状（fe6ff8d5d675c 实测） | 判定 |
|---|---|---|---|---|
| 0001 | `add-40Hz-and-24Hz-modes-fo` | 面板模式表加 40Hz + 24Hz（vtotal 10200 / 17000，取自 panel datasheet，排布同既有条目） | 模式表 6 条（120/60/30/165/144/90），**无 40/24** | ✅ 仍需投 |
| 0002 | `finish-setup-before-attach` | backlight 解析 + 全部 DSI device 的 format/mode_flags 都在 `devm_mipi_dsi_attach()` **之前**就位（attach 可能立刻 bind bridge 并 prepare） | `probe()` 仍是 attach 循环里建 backlight（attach 之后），且 format/flags 与 attach 同一个循环 | ✅ 仍需投 |
| 0003 | `power-off-on-any-prepare-f` | `prepare()` 单一 `power_off:` 出口；PPS/压缩命令后查 `dsi_ctx.accum_err`；`backlight_enable()` 错误不再被吞 | `prepare()` 只在 `init_sequence` 失败时回滚，`return backlight_enable(...)` 直接吞错 | ✅ 仍需投 |
| 0004 | `reject-enable-when-prepare` | 新增 `.enable`，`panel->prepared` 未置位时返回 `-EIO`（`drm_panel_prepare()` 无法把失败报给调用方，bridge enable 链会照跑） | 无 `.enable` 回调；`include/drm/drm_panel.h` 的 `bool prepared` 仍在 | ✅ 仍需投 |

**上游覆盖结论：4/4 全部未被上游做掉，无一枚需要判「作废/改形状」。**
（这棵树是**浅克隆**，`git log -- <file>` 不可用，判据一律取 `git show fe6ff8d5d675c:<file>` 的**内容**比对，
见 `GATES.md` G1 与 `/tmp/n2-panel-20261201-logs/02-upstream-file.c`。）

## 3. 不在本系列：`to_primary_dsi` H1（仍然阻断）

原件里让 `to_primary_dsi()` 无条件返回 `ctx->dsi[0]`（原为 `is_dual_dsi ? ctx->dsi[1] : ctx->dsi[0]`）
的那一 hunk **未包含**：它是板级事实（elden DSI 布线）套在树内唯一 panel desc 上，会改既有
`csot,pp8807hb1-1` 的 DMA/命令主口。拟定设计仍是 per-panel desc 字段（`u8 primary_dsi;`），
见 `../../../20261219-reports-old/m3-4-display-slice-20261013.md` §5。**本系列不碰这一条。**

## 4. 门禁（全绿；逐条命令 + 原始输出摘要在 `GATES.md`）

| 门 | 结果 |
|---|---|
| 干净应用 | `git apply --check`/`apply` 累计 **4/4**；`git am` **rc=0**，4 个提交，`git status --porcelain` 空 |
| checkpatch `--strict --no-tree`（空目录跑） | **4/4 = 0 errors / 0 warnings / 0 checks**；cover 亦 0E/0W/0C |
| 编译 | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out drivers/gpu/drm/panel/` **rc=0**，产出 `panel-novatek-nt36536.o`（66856 B，含 `novatek_enable` 符号），**0 warning** |
| binding / DTS | **N/A** —— 本系列不动 `Documentation/devicetree/bindings/**`、不动 `arch/arm64/boot/dts/**`⇒ `dt-doc-validate` / `dtbs_check` 无适用对象（未跑，非 SKIP） |
| 收件人 | `scripts/get_maintainer.pl --no-git-fallback --no-rolestats`（树根现查，见 §5） |
| 投递 dry-run | `bash SEND.sh --dry-run` **rc=0**，5 封（1 cover + 4 patch），线程正确（`In-Reply-To` = cover） |

## 5. 收件人（`scripts/get_maintainer.pl --no-git-fallback --no-rolestats` 现查输出）

```
Neil Armstrong <neil.armstrong@linaro.org>
Jessica Zhang <jesszhan0024@gmail.com>
Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
Maxime Ripard <mripard@kernel.org>
Thomas Zimmermann <tzimmermann@suse.de>
David Airlie <airlied@gmail.com>
Simona Vetter <simona@ffwll.ch>
dri-devel@lists.freedesktop.org
```

`SEND.sh` 的分派：**To** = Neil Armstrong（`DRM PANEL DRIVERS` M:）、Jessica Zhang（同条目 R:）、
`dri-devel@lists.freedesktop.org`；**Cc** = 其余 5 位 + `linux-kernel@vger.kernel.org`。
**LKML 是惯例补的 CC，不是 get_maintainer 本次输出**（7.4-rc5 的 `DRM PANEL DRIVERS` 条目只列
`dri-devel@`；2026-10-13 那版 README 里带 LKML，属当时口径）。

## 6. 投递形态与状态

- Cover：`[PATCH 0/4] drm/panel: novatek-nt36536: mode additions and lifecycle fixes for CSOT PP8807HB1-1`，
  含 `Changes since the 2026-10-13 internal version` 段与 `*** AI-assistance disclosure ***` 段。
- 新线程（无 `--in-reply-to`）。
- **状态：未投递**（`SENT.md` 在本目录尚不存在即未发）。投递口径见 `TASKS/README.md` §7 + 用户放行。

## 7. 出件 sha256

```
b4ced740be579d51c40a36841f321aa094cec1ba23ccc4061caab838d07f6ee6  0000-cover-letter.patch
25b2b5550b579e012323a936aeb493f2e07135baa82c857e63bf09cb8a6bbfa3  0001-drm-panel-novatek-nt36536-add-40Hz-and-24Hz-modes-fo.patch
c1eec8980efd5d94ccbc372e0ac24ef800cdd114328cdc43ea671b1af21d84cf  0002-drm-panel-novatek-nt36536-finish-setup-before-attach.patch
12d0c7b82b4d5df16fbfb69c27e167809fec6e2e52ea7dc06c7d6335d9f8dbc7  0003-drm-panel-novatek-nt36536-power-off-on-any-prepare-f.patch
0f024fe44cb53bb8098689a32255611bd76ff7017ec64b4114029fd8a0bcdc74  0004-drm-panel-novatek-nt36536-reject-enable-when-prepare.patch
```

## 8. 相对 2026-10-13 内部件的差异（唯一改动点）

1. 基线 7.3-rc7 → **7.4-rc5**；4 枚补丁**源码零改动**（触及的 hunk 在两棵树里逐字节相同，只是行号平移）。
2. 作者/签名拼写 `Xu Qianhui` → **`Qianhui Xu`**（同一人同一邮箱），与本仓 2026-11 起的系列
   （`wl2868c-v12` / `nt36536-ts-20261201`）及 `git config user.name` 对齐。
3. 补丁正文、模式数据、prepare/enable 顺序、错误处理**均未改**；原件标注的两个评审风险
   （0003 范围偏大、0004 是新模式）在 cover 里如实写明，0004 明说「可拆可弃」。

## 9. 三问门（`../README.md` §0）

- Q1 子系统：DRM/KMS + `drm_panel` ✅（用现成框架）
- Q2 同类型驱动：扩展树内 `novatek-nt36536`（`of_device_id` 命中，非新写） ✅
- Q3 硬事实 vs 软策略：模式 timing = 数据；probe/prepare/enable 顺序与错误处理 = 驱动策略（允许进 C） ✅
- 违例扫描：无 `module_param`/调试插桩/`of_device_is_compatible("qcom,…")`/跨模块全局变量/cmdline 逃生口 ✅
