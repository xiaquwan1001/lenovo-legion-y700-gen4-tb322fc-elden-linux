# drm/panel: failed-prepare state in core（2026-12-03，**已发**）

> 触发 = panel v3 4/4 撤回信（`<179630866361.3175134.11453698336357849006@mail.ustc.edu.cn>`，2026-12-03T14:5xZ）
> 对 Neil「This is a hack, fix it in the core instead」的承诺：另开一个针对 **drm-misc-next** 的 core 侧改动。
> 本目录 = **已发那一版（v1）的存档**：`0001-*.patch` 内容冻结，不再改动；后续修订见
> `../drm-panel-failed-state-v5-20261204/`。

## 投递事实（2026-12-04 台账纠偏）

| 项 | 值 |
|---|---|
| 实发时刻 | 2026-12-03T15:09:51Z |
| Message-Id | `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>` |
| patchwork | **id 15051099**，project `DRI Development`（dri-devel），submitter `xiaqinghuan@mail.ustc.edu.cn`，state `new` |
| patchwork URL | `https://patchwork.kernel.org/project/dri-devel/patch/20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn/` |
| 评审 | sashiko-bot 2026-12-03T15:33:29Z 一条评论，含 3 条 finding：`[Medium] drm_panel_disable() 跳过 disable` / `[Medium] prepare_failed 无锁（TOCTOU）` / `[Low] commit rationale + kernel-doc` |
| 我方处置 | 3 条逐条判读 + 修法 + 四道门 = `archive/20261219-reports-old/panel-core-v4-sashiko-20261204.md`；修法落 `../drm-panel-failed-state-v5-20261204/`（`[PATCH v2]` 单枚），**待用户二次核对后由 `scripts/send-approval.sh` 放行** |

> 本文件此前写「**未投递** / `SEND.sh` exit 99」= 备料期状态，实发后未同步（2026-12-04 纠正）。
> 评论取数命令：`curl -sS --noproxy '*' https://patchwork.kernel.org/api/patches/15051099/comments/`。

## 补丁

`0001-drm-panel-skip-enable-after-a-failed-prepare.patch`（2 文件，31+/1−）

- `drivers/gpu/drm/drm_panel.c`：`drm_panel_prepare()` 在 `funcs->prepare()` 返回负值时置
  `panel->prepare_failed = true`；`drm_panel_enable()` 在该标志为真时跳过 `funcs->enable()` 与后继
  follower/backlight 链；`drm_panel_unprepare()` 清标志并静默返回；`drm_panel_disable()` 静默返回。
- `include/drm/drm_panel.h`：`struct drm_panel` 增 `bool prepare_failed;`（在 `prepared`/`enabled` 之后）。
- **不改** `funcs->prepare/enable` 的返回类型（void 契约不动）。

## 基线（2026-12-03T14:5xZ 现取）

| 树 | ref | commit | `drivers/gpu/drm/drm_panel.c` blob | `include/drm/drm_panel.h` blob |
|---|---|---|---|---|
| **drm-misc-next（补丁基线）** | `refs/heads/drm-misc-next` | `22277c925f6a727dd4c551bfaa1752986f2d11a4` | `26d9378563f5ceae851d953fe07052c2127f8f13`（1234 行） | `d9059a9606fcf818ca060d90ffa0f6679de048f2` |
| mainline master（对照） | `refs/heads/master` | `d06ce6f1eb5eeffd4ebcfde345dc34a98131d106` | `c00529bfb706badd12ea6708849aa55c21845ea7`（1320 行） | `58113ea7d63a070158db7ae3df903e4bf67a960c` |

两树差异 = next 已删 `drm_panel_bridge_add_typed()` / `devm_drm_panel_bridge_add*()` / `drmm_of_get_bridge()`
等导出项（−86 行），函数行号随之不同：next `prepare/unprepare/enable/disable` =
**576/622/678/728**，mainline = **661/707/763/811**。本补丁按 next 的上下文生成；对 mainline **v7.4.0
（`c00529b`）** 亦 `rc=0`（见门禁）。⚠ 2026-12-04 的 mainline master 已再分叉（`drm_panel.c` blob
`ecc44ec`，1342 行），同一枚补丁要偏移 85 行才能落 —— 见下「基线记录」。

取数命令：
```sh
curl -sS "https://gitlab.freedesktop.org/drm/misc/kernel/-/raw/drm-misc-next/drivers/gpu/drm/drm_panel.c" -o next-drm_panel.c
curl -sS "https://gitlab.freedesktop.org/drm/misc/kernel/-/raw/drm-misc-next/include/drm/drm_panel.h" -o next-drm_panel.h
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/gpu/drm/drm_panel.c" -o mainline-drm_panel.c
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/include/drm/drm_panel.h" -o mainline-drm_panel.h
git hash-object next-drm_panel.c next-drm_panel.h mainline-drm_panel.c mainline-drm_panel.h
git ls-remote https://gitlab.freedesktop.org/drm/misc/kernel.git refs/heads/drm-misc-next
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git refs/heads/master
```

## 落树（apply）

```sh
# 干净 next 树（本目录用 git archive/临时 worktree 复现，不改工作树）
git -C <drm-misc-next-worktree> apply --check 0001-drm-panel-skip-enable-after-a-failed-prepare.patch   # rc=0
git -C <drm-misc-next-worktree> apply         0001-drm-panel-skip-enable-after-a-failed-prepare.patch
```

## 门禁（本轮实跑原始读数）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 apply（next 基线） | `git -C /tmp/drmpanel/nextcheck apply --check …patch` | **rc=0** |
| G1b apply（mainline v7.4.0 对照） | `git apply --check …patch` @ `wt/eas-capacity-20261202` HEAD（`c00529b`） | **rc=0** |
| G2 checkpatch | `perl build/daily/scripts/checkpatch.pl --strict --no-tree --no-signoff …patch` | `total: 0 errors, 0 warnings, 0 checks, 65 lines checked`；`has no obvious style problems and is ready for submission.` **rc=0** |
| G3 msg-style | `python3 scripts/msg-style-check.py …patch` | `subject: drm/panel: skip enable after a failed prepare`；正文 10 行 / 最长 72 列 / 2 段；**VERDICT: GREEN rc=0** |
| G4 编译 | `make O=/tmp/drmpanel/build-x86 -j6 drivers/gpu/drm/` @ mainline v7.4.0 树 + 本补丁（`x86_64_defconfig` + `CONFIG_DRM=y/DRM_PANEL=y`） | `CC drivers/gpu/drm/drm_panel.o`；`make rc=0`；日志无 warning/error（32 s，-j6） |

> 编译树 = `wt/eas-capacity-20261202` HEAD `c00529b` 的 `git archive`（v7.4.0）；该树
> `drm_panel.c` 的四个函数体与 next 逐字一致，只差行号，故编译对 next 语义有效。
> 门禁原始日志未入库（临时目录）；命令可整段复跑。

## 基线记录（`BASELINE.tsv`）

本目录 2026-12-04 补 `BASELINE.tsv`：两行 `file<TAB>tree_ref<TAB>blob_sha`，tree_ref =
**`drm-misc@drm-misc-next`**。为什么不是 `scripts/upstream-blob-drift.sh` 的默认 `torvalds@master`：

- DRM 补丁合并进的是 **drm-misc-next**，`git apply` 的上下文取自它 ⇒「pre-image 有没有漂」只有对
  next 判才有意义；对 master 判只能说明 mainline 也变了，不能决定本系列要不要 rebase。
- 两棵树**已经分叉**（2026-12-04 现取）：next 缺 `drm_panel_bridge_add_typed()` /
  `devm_drm_panel_bridge_add*()` / `drmm_of_get_bridge()`（−86 行），`struct drm_panel` 字段顺序也不同；
  同一枚补丁在 master 上要偏移 85 行才落。
- 侧证：本目录 2026-12-03 的「对 mainline 亦 rc=0」是在 mainline **v7.4.0（`c00529b`）**上测的；
  2026-12-04 的 master（`drm_panel.c` blob `ecc44ec`，1342 行）已经不能再原样落，说明拿 master 当基线会误导。

核法（只读 GET，2026-12-04 实跑 `NO-DRIFT rc=0`）：

```sh
scripts/upstream-blob-drift.sh --check --series patches/upstream/drm-panel-failed-state-20261203
# series	file	tree_ref	recorded	current	verdict
# …drm-panel-failed-state-20261203	drivers/gpu/drm/drm_panel.c	drm-misc@drm-misc-next	26d9378…	26d9378…	same
# …drm-panel-failed-state-20261203	include/drm/drm_panel.h	drm-misc@drm-misc-next	d9059a9…	d9059a9…	same
```

## 状态

- **已 `git send-email`**（见上表：2026-12-03T15:09:51Z / patchwork 15051099）；未 push、未建 MR。
- `SEND.sh` 保持 `exit 99`：本目录**已发过**，脚本永不重发；重发/修订必须先走
  `scripts/send-approval.sh --request --series <目录>` + 用户 `--approve`（见 `.pi/AGENT-OPS.md` 外发闸）。
- 修订件（v2，含 sashiko 3 条的修法）= `../drm-panel-failed-state-v5-20261204/`。
