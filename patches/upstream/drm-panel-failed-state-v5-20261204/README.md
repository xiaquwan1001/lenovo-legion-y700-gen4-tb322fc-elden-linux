# drm/panel: skip enable after a failed prepare — v2（2026-12-04，**已实发**）

> 来源 = `0001` 已发版（patchwork **15051099**，`<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>`）
> 收到 sashiko-bot 3 条评审后的修法件；逐条判读见 `archive/20261219-reports-old/panel-core-v4-sashiko-20261204.md`。
> 本目录 = **已发件**（2026-12-04T01:12:10Z，见文末「投递事实」）。`SEND.sh` 已按 `SEND-TEMPLATE.sh`
> 填好 send 段，仍受 preflight receipt + `send-approval` 批准两道硬门约束。

## 为什么是「v2 重发整枚」而不是另出一枚 0002

已发那枚是**单枚** `[PATCH]`（无系列），3 条 finding 里有一条（`[Low]`）是 **commit message 与
kernel-doc 的事实错误**，而 commit message 不可能用后续补丁修 —— 只能重发同一枚的 v2。另外
C 侧的改动落在 0001 已改过的同一批 hunk 上（`prepare()` 的失败分支、`unprepare()`/`disable()`
的早退），出 0002 会与前一枚直接冲突、也无法表达「替换」语义。故：`[PATCH v2]` 单枚重发。

## 修法（对 3 条 finding）

| finding | 处置 | 落点 |
|---|---|---|
| `[Medium]` `drm_panel_disable()` 在 `prepare_failed` 时跳过 disable | 真问题：改成**不跳过**，只用标志抑制那句预期噪声警告 | `drm_panel_disable()`，`drivers/gpu/drm/drm_panel.c` |
| `[Medium]` `prepare_failed` 无锁（TOCTOU / data race） | 真问题：标志的**读写全部**移到 `follower_lock` 内；为此 `unprepare()`/`disable()` 把状态检查也移进锁内 | `prepare/unprepare/enable/disable` 四个函数 |
| `[Low]` commit rationale 不准 + `@prepare_failed` 文档不全 | 真问题：正文改为「enable() 不能靠 `prepared`，因为有些驱动（`sti_dvo_pre_enable()`）不 prepare 就 enable」；kernel-doc 补「prepare()/unprepare() 都会清标志」 | commit message + `include/drm/drm_panel.h` |

净变化：2 文件，**39+/8−**（v1 是 31+/1−）。语义要点：

- `prepare()`：进锁后先清标志，`funcs->prepare()` 返回负值时置位（同 v1）。
- `enable()`：进锁后若标志为真，警告并跳过 `funcs->enable()`、backlight、followers。
- `disable()`：**保持原有 `!panel->enabled` 判定与完整关断路径**；标志只用来省掉
  「already disabled」警告 ⇒ 「先 enable 后 prepare 失败」的驱动（`anx6345_bridge_enable()`
  在 `anx6345_start()` 之前就 `drm_panel_enable()`）仍会被正常 disable。
- `unprepare()`：进锁后若标志为真 → 清标志并返回（回调与 followers 从未跑过）。
- `follower_lock` 的获取点前移到状态检查之前（`unprepare()`/`disable()`），
  使 `prepare_failed` 的读/写与该锁的写者（`prepare()`）串行化。

## 基线（2026-12-04 现取，drm-misc-next）

| 树 | ref | commit | `drivers/gpu/drm/drm_panel.c` blob | `include/drm/drm_panel.h` blob |
|---|---|---|---|---|
| **drm-misc-next（补丁基线）** | `refs/heads/drm-misc-next` | `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf` | `26d9378563f5ceae851d953fe07052c2127f8f13` | `d9059a9606fcf818ca060d90ffa0f6679de048f2` |
| mainline master（对照） | `mlcheck` HEAD `ca0fb2a`（2026-12-03 现取） | — | `ecc44ec38f3ebe9d57e5f7ed5d8b5017c918b0aa` | `a9e1fbaa4d4c1295cf3d5b08cd8eff3910f933db` |

两棵树已分叉：next 缺 `drm_panel_bridge_add_typed()` / `devm_drm_panel_bridge_add*()` 等导出项，
`struct drm_panel` 字段顺序也不同；本补丁按 next 生成，对 mainline 仍 `rc=0` 但**行偏移 85**（不保证语义
等价，见下 G1b）。基线记录见 `BASELINE.tsv`（tree_ref = `drm-misc@drm-misc-next`）。

## 门禁（本轮实跑原始读数，2026-12-04）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 apply（**真** drm-misc-next 树） | `git clone --depth 1 --branch drm-misc-next --filter=blob:none --no-checkout https://gitlab.freedesktop.org/drm/misc/kernel.git /tmp/dmn` + `sparse-checkout set drivers/gpu/drm include/drm` → `git -C /tmp/dmn checkout a5646fb` → `git apply --check -v 0001-*.patch` | **rc=0**（`drivers/gpu/drm/drm_panel.c` / `include/drm/drm_panel.h` 两个文件均 ok，无 offset） |
| G1b apply（mainline 对照） | `git -C /tmp/drmpanel/mlcheck apply -v 0001-*.patch`（HEAD `ca0fb2a`，工作树先反打过 v1 回到 pristine） | **rc=0**，6 hunk @ `drm_panel.c` 偏移 85、1 hunk @ `drm_panel.h` 偏移 21 |
| G2 checkpatch | `perl build/daily/scripts/checkpatch.pl --strict --no-tree --no-signoff 0001-*.patch` | `total: 0 errors, 0 warnings, 0 checks, 96 lines checked`；`has no obvious style problems and is ready for submission.` **rc=0** |
| G3 msg-style | `python3 scripts/msg-style-check.py 0001-*.patch` | 正文 12 行 / 最长行 73 列 / 3 段；**VERDICT: GREEN rc=0** |
| G4 编译 | `make -C /tmp/drmpanel/mlcheck O=/tmp/drmpanel/build-x86 -j8 W=1 drivers/gpu/drm/drm_panel.o`（`CONFIG_DRM=y`、`CONFIG_DRM_PANEL=y`） | `CC drivers/gpu/drm/drm_panel.o`；**rc=0**，W=1 无 warning；`strings` 里可见新串 `failed to prepare`（证明编译的是改后代码） |
| G5 漂移门 | `scripts/upstream-blob-drift.sh --check --series <本目录>` | 2 行全 `same`，**NO-DRIFT rc=0** |

G4 的编译树是 mainline（`/tmp/drmpanel/mlcheck` + 先反打 v1 再打 v2），因为本机没有可编译的
drm-misc-next 全树；`drm_panel.c` 四个函数体在 next/mainline 逐字一致（只差行号与 struct 字段顺序），
所以这道门验的是**这段 C 能编过、无 warning**，不是 next 树的完整 Kbuild 结果。

## 落树（apply）

```sh
git -C /tmp/dmn checkout a5646fb87c1c70c9da9f2f173029d5b6cd4773cf
git -C /tmp/dmn apply --check 0001-drm-panel-skip-enable-after-a-failed-prepare.patch   # rc=0
git -C /tmp/dmn apply         0001-drm-panel-skip-enable-after-a-failed-prepare.patch
```

## 投递事实（2026-12-04）

| 项 | 值 |
|---|---|
| 实发时刻 | 2026-12-04T01:12:10Z（用户当日两次放行：先 12-03 批准 v1，本日 **panel core v2 允许发**） |
| Message-Id | `<20261204011210.2494057-1-xiaqinghuan@mail.ustc.edu.cn>` |
| Subject | `[PATCH v2] drm/panel: skip enable after a failed prepare`（单枚无关补丁 ⇒ **不带 N/M**，`PITFALLS #812`） |
| To | Neil Armstrong、Jessica Zhang（`get_maintainer.pl` 对 `drm-misc-next a5646fb8` 现取） |
| Cc | Maarten Lankhorst、Maxime Ripard、Thomas Zimmermann、David Airlie、Simona Vetter、dri-devel、linux-kernel |
| 发送通道 | `SEND.sh --yes`（git-send-email 2.53.0 / USTC SMTP 465 SSL），`Result: 250` ×1，日志 `logs/sent-0001-panel-failed-prepare.txt` |
| 门 | preflight receipt `reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T011133Z.txt`（G1 apply@drm-misc-next `a5646fb8` / G2 claim / G3 checkpatch strict 0E / G4 rcpt 0 REJECTED / G5 msg-style 绿 / G6 订阅 confirmed）⇒ `VERDICT: OK`；`send-approval --status` = approved，指纹 `957a2ef6…`（与申请时一致） |
| patchwork（发送后待归档） | 首发时按 msgid 查 `/api/1.2/patches/?msgid=…` 仍空；归档后补 id 与 URL |
| 评审 | 已修 sashiko 3 条（v1 = `15051099`）：`[Medium] disable()`、`[Medium] prepare_failed 无锁`、`[Low] commit/doc`，判读见 `archive/20261219-reports-old/panel-core-v4-sashiko-20261204.md` |

### 后续（`reports/bot-review-sweep-20261204-b.md` P2-1）

**v2 发出后必须把新的 cover/单枚 MID 写进本 README 再重扫 robots**（本表已记新 MID）；否则
`bot-review-check.py` 仍按 v1 MID 取线程 ⇒ v2 的机器人回帖会落「未核」而不报错。
