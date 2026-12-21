# N2 重放：nt36536 panel 4 枚 → v7.4-rc5（2026-12-01）

> **性质**：把 `patches/upstream/m3-4-2026-10-13/` 那 4 枚「一直 upstream-ready 但从未投递」的 panel 补丁
> 重放到 **v7.4-rc5（`fe6ff8d5d675c`）**，复跑门禁，产出可投系列。**零投递**（只跑到 `SEND.sh --dry-run`）、
> **零仓内 commit**、未动 `TASKS/`、未重生成 `reports/README.md`。
> 出件目录 = `patches/upstream/novatek-nt36536-panel-v1-20261201/`（README/GATES/SEND.sh 在该目录内）。

## 1. 结论先行

| 项 | 结果 |
|---|---|
| **上游是否已把这 4 枚做掉** | **0/4**。一条都没被吸收，也**不需要改形状**（判据见 §2） |
| 干净应用 | `git apply --check`/`apply` 累计 **4/4 rc=0**；`git am` **rc=0**，4 提交，工作区空 |
| checkpatch `--strict --no-tree` | **4/4 = 0 errors / 0 warnings / 0 checks**；cover 亦 **0E/0W/0C** |
| 编译（arm64） | `make … O=/tmp/n2-panel-out drivers/gpu/drm/panel/` **rc=0**，`panel-novatek-nt36536.o` 66 856 B，**0 warning** |
| binding/DTS 门 | **N/A**（本系列 1 file changed，只动 `.c`） |
| 收件人 | `get_maintainer.pl` 现查 8 条（7 人 + `dri-devel@`）；LKML 为惯例补 CC（非本次输出） |
| 投递 dry-run | `bash SEND.sh --dry-run` **rc=0**，**5 封**（1 cover + 4 patch），patch 2–4 正确挂 cover 线程 |
| 上游化账面 | 系列**已备料待放行**，N2 的「补丁已 upstream-ready」状态从「原件 7.3-rc7」升级为「v7.4-rc5 已复验」 |

## 2. 上游覆盖现查（判据 = 文件内容，不是提交历史）

`git show fe6ff8d5d675c:drivers/gpu/drm/panel/panel-novatek-nt36536.c`（486 行，落地 `/tmp/n2-panel-20261201-logs/02-upstream-file.c`）：

| 枚 | 判据 | 上游现状 | 判定 |
|---|---|---|---|
| 0001 40Hz/24Hz | 模式表 `.clock` 计数 | **6** 条：120 / 60 / 30 / 165 / 144 / 90 Hz，**无 40、无 24** | ✅ 仍需投 |
| 0002 setup-before-attach | `probe()` 里 `devm_mipi_dsi_attach` 与 backlight 的相对位置 | `attach` 循环内顺带设 format/flags；backlight 在**整个 attach 循环之后**建 | ✅ 仍需投（hunk 逐字节可套） |
| 0003 power-off-on-any-prepare-f | `prepare()` 错误回滚路径 | 仍只在 `init_sequence` 失败时回滚，`return backlight_enable(...)` 直接吞错 | ✅ 仍需投 |
| 0004 reject-enable-when-prepare | `novatek_panel_funcs` 有无 `.enable` | 无 `.enable`；`include/drm/drm_panel.h` 的 `bool prepared` 仍在（前提成立） | ✅ 仍需投 |

> **浅克隆注意**：`elden-cache/src/geekidos-linux` 是 `--depth` 型浅克隆（`git rev-parse --is-shallow-repository` = `true`，
> `rev-list --count HEAD` = 8835），`git log -- <file>` 只能看到边界提交，**不能**用来判「上游有没有人改过」。
> 本报告的判据全部是 **`git show <rev>:<file>` 的内容比对**，可复跑。

## 3. 重放结果与相对 2026-10-13 内部件的差异（3 条，全部记录）

1. **基线**：7.3-rc7（`24a19b953e`）→ **v7.4-rc5（`fe6ff8d5d675c`）**。4 枚补丁**源码零改动**：
   触及的 hunk 在两棵树里逐字节相同，只是行号平移（单跑 pristine 校验时 0002 报「偏移 -22 行」、
   0004 报「打补丁失败」= 缺前序补丁的正常现象，累计跑法 4/4 干净）。
2. **作者/签名拼写** `Xu Qianhui` → `Qianhui Xu`（同一人同一邮箱），与 `git config user.name`
   及本仓 2026-11 起的系列（`wl2868c-v12-*`、`nt36536-ts-20261201`）统一。**只改姓名行，不动正文。**
3. **diffstat 口径**：原件 README 写 `62 insertions(+), 18 deletions(-)`，本系列是
   **58/16** —— 差额 +4/−2 正是当时**被排除的 H1 `to_primary_dsi` hunk**（原件 README 的
   `git diff` 是「本地全量」而非「4 枚之和」）。逐枚 shortstat 相加 = 22+15+14+7 / 11+5 = 58/16，一致。

**H1 仍然阻断**：`to_primary_dsi()` 无条件返回 `dsi[0]` 那条**没进系列**（板级布线事实套在树内唯一
panel desc 上，会改既有 `csot,pp8807hb1-1` 的 DMA/命令主口）；拟定设计仍是 per-panel desc 字段
`u8 primary_dsi;`（`archive/20261219-reports-old/m3-4-display-slice-20261013.md` §5）。本轮未推进该设计。

## 4. 门禁（逐条命令 + 原始输出摘要 = 出件目录 `GATES.md`）

| 门 | 结果 |
|---|---|
| 槽位 | `build-slot take y700-elden:n2-panel --jobs 6` → `-j6`；**收工已 `build-slot drop`** |
| G2 应用 | 累计 `git apply --check`+`apply` **4/4** |
| G3 落地 | `git am` **rc=0** → `fbbd44e6f5ed8` … `2ad8c9e877ac3`（4 提交） |
| G4/G5 checkpatch | 原件 4/4、出件 5/5 全 **0E/0W/0C**（空目录跑，避 `patches/upstream/README.md` §1 的假绿坑） |
| G6 编译 | `defconfig` + `O=/tmp/n2-panel-out make -j6 drivers/gpu/drm/panel/` **rc=0**；`nm` 见 `novatek_enable` |
| G7 binding/DTS | **N/A**（无 yaml/DTS 改动，`dt-doc-validate`/`dtbs_check` 无对象） |
| G8 收件人 | 8 条，见 §5 |
| G10/G11 SEND | dry-run rc=0（5 封）；人为缺件 → **exit 3** |

原始日志：`/tmp/n2-panel-20261201-logs/`（`00`…`12`，含 `02-upstream-file.c` 与新树成品文件）。
**注意 `/tmp` 会被清理**；要长期留证据请拷进 `reports/artifacts/n2-panel-20261201/`（本轮按约束未另建目录）。

## 5. 出件（`patches/upstream/novatek-nt36536-panel-v1-20261201/`）

```
0000-cover-letter.patch                       b4ced740be579d51…  [PATCH 0/4] 含 changes-since-internal + AI 披露
0001-…-add-40Hz-and-24Hz-modes-fo.patch       25b2b5550b579e01…  [PATCH 1/4]  22+
0002-…-finish-setup-before-attach.patch       c1eec8980efd5d94…  [PATCH 2/4]  15+/11−
0003-…-power-off-on-any-prepare-f.patch       12d0c7b82b4d5df1…  [PATCH 3/4]  14+/5−
0004-…-reject-enable-when-prepare.patch       0f024fe44cb53bb8…  [PATCH 4/4]   7+
README.md  GATES.md  SEND.sh
```

`SEND.sh` 分派：**To** = Neil Armstrong + Jessica Zhang + `dri-devel@lists.freedesktop.org`；
**Cc** = Maarten Lankhorst / Maxime Ripard / Thomas Zimmermann / David Airlie / Simona Vetter +
`linux-kernel@vger.kernel.org`（LKML 为惯例补，**不是** `get_maintainer` 本次输出——7.4-rc5 的
`DRM PANEL DRIVERS` 条目只列 `dri-devel@`；2026-10-13 那版 README 带 LKML 属当时口径）。

**状态：未投递**（本目录无 `SENT.md`）。投递需用户放行（`TASKS/README.md` §7 + 现行冻结口径）。

> 本轮**未碰** `TASKS/`：开工时 `TASKS/NEXT.md`(16:46)、`TASKS/UPSTREAM.md`(16:45) 已是 modified 状态（同轮其他工作面所改），
> 本轮只新增 `patches/upstream/novatek-nt36536-panel-v1-20261201/` 与本报告两个未跟踪路径。

## 6. 现场保留与清理

- **worktree 保留**：`/tmp/n2-panel-20261201`（detached @ `2ad8c9e877ac3`，= `fe6ff8d5d675c` + 4 提交，
  内含 `/tmp/n2-panel-out` 构建产物）。删树命令：
  ```sh
  git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree remove --force /tmp/n2-panel-20261201
  rm -rf /tmp/n2-panel-out
  ```
- **构建槽位已释放**：`build-slot drop 164551-3092704-y700-elden_n2-panel`。

## 7. 残留风险 / 待办

| # | 项 | 影响 | 建议动作 |
|---|---|---|---|
| R1 | **0004 是新模式**（`.enable` 返回 `-EIO`）：`grep -rn 'panel->prepared' drivers/gpu/drm/ --include=*.c` 除本文件外**只命中 `drivers/gpu/drm/drm_panel.c` 核心**，没有任何 panel 驱动在自己的回调里读它 | reviewer 可能要求重做/丢弃 | cover 已如实写「可拆可弃 + 两个备选」；被问时优先承诺「拆成独立 RFC」而不是硬辩 |
| R2 | **0003 范围偏大**（一次改动同时管 PPS/压缩/backlight 三类失败） | reviewer 可能要求 split | 备好拆法：`accum_err` 一改、backlight 错误一改，顺序可独立落地 |
| R3 | 收件人无 LKML（`get_maintainer` 现查如此） | 少一处归档面 | 已按惯例补 CC，README 写明来源，别当「get_maintainer 输出」引用 |
| R4 | 模式时钟算式 `(952+138+16+16)*2*(3040+6826+4+330)*40/1000` 依赖 datasheet vtotal | 若 datasheet 版本不同会被质疑 | 手上 datasheet 页码/截图未随件；被问时补 |
| R5 | 原始日志在 `/tmp` | 重启即失 | 需要长期证据时拷 `reports/artifacts/`（本轮被约束限定不能另写目录） |
| R6 | 未上机验证 40Hz/24Hz 实际出图 | 只是数据补全 | 上机复跑需 QEMU 先过 + 真屏看（本轮不在范围） |

## 8. 复跑命令（一条链）

```sh
cd /home/xuqianhui/y700-elden
build-slot take y700-elden:n2-panel --jobs 6
git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree add --detach /tmp/n2-panel-20261201 fe6ff8d5d675c
cd /tmp/n2-panel-20261201
git am /home/xuqianhui/y700-elden/patches/upstream/m3-4-2026-10-13/000[1-4]-*.patch   # 期望 rc=0
# checkpatch（空目录）：见 patches/upstream/README.md §1 的 TMPSER 写法
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out defconfig
make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out drivers/gpu/drm/panel/
bash /home/xuqianhui/y700-elden/patches/upstream/novatek-nt36536-panel-v1-20261201/SEND.sh --dry-run
build-slot drop 164551-3092704-y700-elden_n2-panel     # 或 `build-slot status` 现查 id 后 drop
```
