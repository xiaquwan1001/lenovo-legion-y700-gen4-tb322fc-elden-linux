# GATES —— novatek-nt36536 panel v1 @ v7.4-rc5（2026-12-01 实测）

树：`/tmp/n2-panel-20261201` = `elden-cache/src/geekidos-linux` 的 detach worktree @ **`fe6ff8d5d675c`（Linux 7.4-rc5）**。
原件：`patches/upstream/m3-4-2026-10-13/000[1-4]-*.patch`。原始日志全部落在 `/tmp/n2-panel-20261201-logs/`。
构建槽位：`TAKE id=164551-3092704-y700-elden_n2-panel -j6`（收工已 drop）。

| # | 门 | 命令 | 结果 |
|---|---|---|---|
| G0 | 槽位 | `build-slot take y700-elden:n2-panel --jobs 6` | ✅ 拿到 -j6（日志 `00-build-slot-take.log`） |
| G1 | 上游覆盖现查 | `git -C /tmp/n2-panel-20261201 show fe6ff8d5d675c:drivers/gpu/drm/panel/panel-novatek-nt36536.c > 02-upstream-file.c; grep -nE '40\|24\|refresh' 02-upstream-file.c` | ⚠ 无覆盖：`4000`/`0xb3, 0x40`/`msleep 40`/`0x89, 0xa4` 等命中与 refresh 无关；模式表 `.clock` 计数 **6**（120/60/30/165/144/90），**无 40 / 24** ⇒ 0001 仍需投（日志 `02-upstream-file.c` + 本文件 G1 摘录） |
| G2 | 累计可应用 | `for p in 000[1-4]-*.patch; do git apply --check "$p" && git apply "$p"; done`（每枚对「已应用 1..N-1」的树校验） | ✅ **4/4** check+apply 全 rc=0（`03-apply-check-cumulative.log`） |
| G3 | 成套落地 | `git am 0001 0002 0003 0004` | ✅ **rc=0**，4 个提交 `git status --porcelain` **空**；最终 HEAD 链 = `fbbd44e6f5ed8`→`0ceb1a6d835b5`→`7b192d6562393`→`2ad8c9e877ac3`（`04-git-am.log` 里记的是作者/签名拼写规范化**之前**的中间 hash，规范化那一步见 `07-author-normalize.log`） |
| G4 | checkpatch `--strict`（原件） | `cd <空目录>; perl /tmp/n2-panel-20261201/scripts/checkpatch.pl --strict --no-tree <枚>` | ✅ 4/4 **0 errors / 0 warnings / 0 checks**：0001 28 行、0002 44 行、0003 32 行、0004 19 行（`05-checkpatch.log`） |
| G5 | checkpatch `--strict`（**出件** 5 封复跑） | 同上，对 `novatek-nt36536-panel-v1-20261201/00*.patch` | ✅ 5/5 **0E/0W/0C**（cover 首轮因 2 行 76 字符得 1 W `Prefer a maximum 75 chars per line`，重排后 0E/0W/0C） |
| G6 | 编译 | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out defconfig` → `scripts/config --file …/.config -e DRM_PANEL_NOVATEK_NT36536` → `make … olddefconfig`（Kconfig 因 `DRM_PANEL=m` 把驱动降回 `=m`，属预期）→ `make -j6 … O=/tmp/n2-panel-out drivers/gpu/drm/panel/` | ✅ **rc=0**；`CC [M] drivers/gpu/drm/panel/panel-novatek-nt36536.o`，产物 **66856 B**，`nm` 见 `novatek_enable`/`novatek_prepare`；**0 warning 0 error**（`06-build.log`；`.ko` 未链，目录目标不跑 modpost 属正常） |
| G7 | binding / DTS | 未跑 | **N/A**：本系列 4 枚只触 `drivers/gpu/drm/panel/panel-novatek-nt36536.c`（`git diff --stat` = 1 file），无 yaml/DTS ⇒ `dt-doc-validate`、`dtbs_check` 无对象（不是 SKIP，是不适用） |
| G8 | 收件人 | `cd /tmp/n2-panel-20261201 && perl scripts/get_maintainer.pl --no-git-fallback --no-rolestats <5 封>` | ✅ 8 条（7 人 + `dri-devel@lists.freedesktop.org`），与 2026-10-13 README 一致，**但本次无 LKML**（`09-maintainers.log`） |
| G9 | 出件 | `git format-patch -4 --cover-letter --no-signature --output-directory <本目录> fe6ff8d5d675c..HEAD` | ✅ 5 文件（`08-format-patch.log`） |
| G10 | 投递 dry-run | `bash SEND.sh --dry-run` | ✅ **rc=0**，`Result: OK` ×5，`RCPT TO` = 3 To + 6 Cc，patch 2..4 带 `In-Reply-To/References` = cover（`11-send-dry-run.log`） |
| G11 | 件数不足守卫 | 临时目录只放 cover+0001 跑同脚本 | ✅ **exit 3** + `❌ 系列不完整（缺 3 枚）⇒ 不投`（`12-send-exit3.log`） |

## G1 摘录（上游现状判据）

```
$ git show fe6ff8d5d675c:drivers/gpu/drm/panel/panel-novatek-nt36536.c | wc -l
486
$ sed -n '/csot_pp8807hb1_1_modes\[\]/,/^};/p' <该文件> | grep -c '\.clock'
6            # 120Hz / 60Hz / 30Hz / 165Hz / 144Hz / 90Hz —— 无 40Hz、无 24Hz
$ grep -n 'return backlight_enable' <该文件>
        return backlight_enable(ctx->backlight);      # 0003 要改的那一行仍在
$ grep -n 'devm_mipi_dsi_attach' <该文件>             # 0002：attach 与 format 仍同一循环
$ grep -n 'panel->prepared' <该文件>                  # 0004：无 .enable 回调
（无输出）
```

⇒ **4/4 未被上游吸收**。注意 `elden-cache` 那棵是**浅克隆**（`git rev-parse --is-shallow-repository` = `true`，
`git log -- <file>` 只能看到边界提交），所以判据一律用**文件内容**而不是提交历史。

## G2 摘录

```
=== 0001-...-add-40Hz-and-24Hz-modes-fo.patch   check rc=0  apply rc=0
=== 0002-...-finish-setup-before-attach.patch   check rc=0  apply rc=0
=== 0003-...-power-off-on-any-prepare-f.patch   check rc=0  apply rc=0
=== 0004-...-reject-enable-when-prepare.patch   check rc=0  apply rc=0
SUMMARY apply ok=4/4
```
（单独对 pristine 跑 `--check` 时 0002 报 `偏移 -22 行`、0004 报 `打补丁失败`，都是**缺前序补丁**的正常现象，
不作门禁结论；累计跑法才是真判据。）

## G4/G5 摘录

```
total: 0 errors, 0 warnings, 0 checks, 28 lines checked    # 0001
total: 0 errors, 0 warnings, 0 checks, 44 lines checked    # 0002
total: 0 errors, 0 warnings, 0 checks, 32 lines checked    # 0003
total: 0 errors, 0 warnings, 0 checks, 19 lines checked    # 0004（原件）
total: 0 errors, 0 warnings, 0 checks, 0 lines checked     # 0000 cover（出件，重排后）
```
> checkpatch 一律在**空临时目录**里跑（`patches/upstream/README.md` §1 的坑：在仓库根跑会把 `*.patch`
> 当源码扫，patch 级检查被跳过，得假绿）。

## G6 摘录

```
### cmd1: make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out defconfig
defconfig rc=0
olddefconfig rc=0
CONFIG_DRM_PANEL_NOVATEK_NT36536=m
# 注：`scripts/config -e` 单独用确实写成 =y，但 `DRM_PANEL=m` 使 tristate 依赖把驱动降回 =m（预期行为）
### cmd2: make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/n2-panel-out drivers/gpu/drm/panel/
  CC [M]  drivers/gpu/drm/panel/panel-novatek-nt36536.o
build rc=0
-rw-rw-r-- 1 xuqianhui xuqianhui 66856 Dec  1 16:47 …/panel-novatek-nt36536.o
$.
$ nm …/panel-novatek-nt36536.o | grep novatek_
0000000000000000 t novatek_enable
0000000000000400 t novatek_prepare
```
（`novatek_enable` 存在 = 0004 的 `.enable` 确实编进去了。）

## 备注

- 本系列**无 DTS/binding 改动**，故 G7 判 N/A 而非「未跑」。
- 本轮**未**做 `git send-email` 真发（不跑 `--yes`），也未做 lore 复核（无 MID）。
- 复跑脚本：`bash SEND.sh --dry-run`（5 封齐全才会往下走，缺件 exit 3）。
