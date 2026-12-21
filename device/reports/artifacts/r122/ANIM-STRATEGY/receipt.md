# 回执 — r122 lane E · ANIM-STRATEGY（2026-12-17）

## 1. 结论

**PASS（增量补丁落盘、两条验证门有实测读数、零越界）**

- 产出：`patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch`
  （sha256 `860554937d2f605c96fd9fc164aa6a6bdcd7dc35c1d3481587953f67c1fae074`，`2 files changed, 39 insertions(+), 4 deletions(-)`）
  + 同目录 `README.md`；在 v2 系列 0001–0005 之上追加，**未改**既有 `phoc-upstream-draft-20261216/20261217`、未改 MR !838 分支。
- ① 不延长总时长：淡出从事务结束点开始（= 原 `phoc_output_lower_shield (…, 150)` 同一时刻）、取代而非叠加 shield fade；
  v2 0004 已把 modeset shield raise 去掉（freeze 取代），0006 用 `OUTPUT_TRANSITION_SHIELD_FADE_MS 150` 把该时间槽写成预算。
- ② `output-transition-duration` 默认 `250` → **`200` ms**（150 ms shield fade 与 250 ms shield 常量的中点；相对上游基线 +50 ms/1.2 s 量级的 4%，相对 v2 −50 ms、相对现役 r119 350 ms −150 ms）；`0` 关闭路径不变。
- ③ 阈值：`frozen_us ≥ 400 ms` → 淡出封顶 150 ms（净增 0）；`≥ 1000 ms` → 跳过淡出直接画新帧（3 s 事务超时 `TIMEOUT_LAYER_MS` 必落此区间）。
- 验证：干净 main `51808950fc` + v2 系列 + 0006 `git apply --check` **rc=0**；
  aarch64 chroot 构建（当前 on-disk v2 系列 + 0006）**RESULT: PASS**（712 targets；`output.c.o`、`gschemas.compiled` 重建）；
  另对 12:58 前的 v2 tip `5985f7e` 也 apply+构建 **PASS**（712 targets）。
- 零设备动作、零实发/未开 MR/未 push/未 git commit 仓库文件；未写 TASKS/**、INDEX.md、既有 phoc 补丁目录、其他 lane 报告。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 增量补丁（新） | `patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch` |
| 目录说明（新） | `patches-userland/phoc-anim-strategy-r122-20261217/README.md` |
| 报告 | `reports/t136-anim-strategy-r122-20261217.md` |
| 原始日志 | `reports/artifacts/t136-r122-strategy-20261217/{01-apply-check.log,02-build-5985f7e-tip.log,03-build-current-series.log}` |
| 构建产物日志 | `out/phoc-anim-strategy-r122-20261217/{build.log,build-current-series.log,build.start,build.end}` |
| 临时树（/tmp） | `/tmp/phoc-r122`（`5985f7e` + 0006）、`/tmp/phoc-r122-check`（`51808950fc` + v2 当前系列 + 0006） |
| 本回执 | `reports/artifacts/r122/ANIM-STRATEGY/receipt.md` |

## 3. 关键数字

- 0006 改动：`src/output.c` +34/−2（priv 加 `transition_start_us`；3 个阈值常量；reset/begin 设起点；phase 2 起点判 `frozen_us`；`anim_ms` 延后读取），`data/mobi.phosh.phoc.gschema.xml` +5/−2（默认 250→200 + description）。
- 阈值：`SHIELD_FADE_MS=150`、`SLOW_FREEZE_MS=400`、`SKIP_MS=1000`（编译期常量，`src/output.c:604-606`）；关掉（`output-transition-duration=0`）走原有 `phoc_output_begin_transition()` 早退（`:802-804` 附近）。
- `git apply --check`：v2 5 枚 + 0006 全 **rc=0**（干净树）；diffstat 558→593 insertions（0006 自身 +39/−4）。
- 构建：`elden-chroot-build`（`-Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`）两次均 **RESULT: PASS**、712 targets；chroot 构建目录 `CHROOT/build-t136-anim-strategy-r122{,b}`（`src/libphoc.so.p/output.c.o` 12:59 / 13:0x 重建，`data/gschemas.compiled` 存在 ⇒ gschema XML 合法）。
- 既往日志说明：脚本把 ninja 输出 `tail -20`，完整告警行不在日志 ⇒ 不宣称 "0 warning"。
- 并发面观察（非本 lane 改动）：`patches-userland/phoc-upstream-draft-20261217/series/*.patch` mtime = 2026-12-17 12:58:38（格式/注释清理），该目录 untracked；0006 在该版与 12:58 前 `5985f7e` 上均 apply+构建通过。校验时系列 sha256：0001 `6b75834e…`、0002 `69d5777f…`、0003 `9bdd3ad9…`、0004 `56204a3f…`、0005 `c36964ef…`。
- 外发次数 **0**；设备命令 **0**；`git commit/push`（仓库）**0**（`/tmp` 临时 worktree `/tmp/phoc-r122` 上 1 个本地 commit 仅用于生成 format-patch，未入仓、未 push）。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden

# 1) apply-check（干净 main 51808950fc worktree）
git -C /tmp/phoc-main-t136 worktree add --detach /tmp/phoc-r122-check 51808950fc   # 已有则跳过
cd /tmp/phoc-r122-check && git reset --hard -q 51808950fc && git clean -fdq
for p in /home/xuqianhui/y700-elden/patches-userland/phoc-upstream-draft-20261217/series/000*.patch; do
  git apply --check "$p" && git apply "$p"
done
git apply --check /home/xuqianhui/y700-elden/patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch; echo rc=$?
git apply /home/xuqianhui/y700-elden/patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch

# 2) aarch64 chroot 构建（当前系列 + 0006；不部署不上机）
cd /home/xuqianhui/y700-elden
timeout -k 5 1500 sudo -n /usr/local/sbin/elden-chroot-build /tmp/phoc-r122-check \
  --name t136-anim-strategy-r122b \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled \
  > out/phoc-anim-strategy-r122-20261217/build-current-series.log 2>&1; echo rc=$?
tail -2 out/phoc-anim-strategy-r122-20261217/build-current-series.log   # RESULT: PASS

# 3) sha256 复核
sha256sum patches-userland/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch
# 860554937d2f605c96fd9fc164aa6a6bdcd7dc35c1d3481587953f67c1fae074  (期望值)
```
