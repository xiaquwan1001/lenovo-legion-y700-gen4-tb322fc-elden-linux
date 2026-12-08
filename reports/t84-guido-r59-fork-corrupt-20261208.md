# t84 / phosh !2018：guido 二次评审的处置起点 + fork 仓损坏恢复（r59 lane 中断）

> 2026-12-08。lane `b799f77f`（guido review handling）在跑 `git rebase` 时**异步进程消失**（pi-subagents
> `stale-run reconciliation`，`Process terminal: proof-write-failed`），随后 fork 仓出现 **4 个 0 字节 git 对象**。
> 本文件 = 事故现场 + 已完成的抢救 + 交给下一条 lane 的起点。**零外发**（未发 note、未 push）。

## 1. 上游状态（handling 的对象）

`World/Phosh/phosh#1165`，`guidog` 两条实质评审（2026-12-07T15:03Z / 15:11Z）：

1. 按钮不该在 `orientation-lock` 打开时出现（引 `gsettings describe … orientation-lock`：lock = 永不转）；
2. `orientation-lock` 是 g-s-d 带来的 **legacy 布尔 prop，必须总是释放传感器**；建议**扩 `PhoshRotationManagerMode`**
   （`off` / `sensor-auto` / `sensor-suggest`），并反问「若要第 4 个模式怎么办」。

## 2. 事故与抢救（已完成）

| 项 | 读数 |
|---|---|
| fork 仓 | `build/phosh-fork-1156439`（origin `git@gitlab.gnome.org:xuqianhui1001/phosh.git`） |
| 损坏判据 | `git fsck`：`对象文件 .git/objects/38/0e42271… 为空`、`refs/heads/rs5：无效的 sha1 指针 380e422…`、`HEAD：无效的 sha1 指针` |
| 空对象 | 4 个（`70/4a7fe10…`、`38/0e42271…`、`c4/44f3efa…`、`ca/11e0d59…`） |
| 仍可读 | `refs/heads/rotation-suggestion` = `c0f8357`（= 已推的 MR head）、lane 的 `1cc84de` / `46471b8` 两个 rebase 提交、原 `3bdf790` / `dff82dd` |
| 抢救① | 工作树里 7 个改动文件已拷贝到 **`out/t84-guido-r59-recovered/`**（`src/{quick-settings,rotateinfo,rotation-manager,rotation-manager.h,rotation-suggestion,rotation-suggestion.h}.c/h` + `tests/test-rotation-suggestion.c`） |
| 抢救② | 干净副本 = **`build/phosh-fork-1156439-r59`**（`cp -a` 自 checkout 到 `c0f8357` 的副本，HEAD 干净） |
| 原仓 | **保留未动**（证据）；硬件面按规则 12 挂账：`~/hw-stability/evidence/inbox/20261208-phosh-fork-empty-objects/MANIFEST.md`（单次事件、无可复现性 ⇒ 不深挖） |

## 3. lane 半成品的技术内容（供下一条 lane 判断，不是已验收结论）

恢复件相对 MR head `c0f8357` 的差异（`diff -u` 行数）：`rotation-manager.c` 48、`rotation-suggestion.c` 13、
`tests/test-rotation-suggestion.c` 14、`rotateinfo.c` 4、`rotation-manager.h` 3、`quick-settings.c` 2、`rotation-suggestion.h` 2。

已实现的部分（读代码所见）：

- `PhoshRotationManagerMode` 新增 **`PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST`**（header 注释同步）；
- `phosh_rotation_suggestion_should_hint()` 的形参从 `auto_rotate` 改为 **`suggestion_mode`**；
- `rotateinfo.c`：只在 `MODE_SENSOR` 时跳过自管 transform，`SENSOR_SUGGEST` 与 `OFF` 同走 `on_transform_changed()`；
- `quick-settings.c`：`SENSOR_SUGGEST` 在「切换锁」与「切模式」两处与 `SENSOR` 同分支。

**未完成 / 需复核**：① 提交历史（lane 正在 rebase 第三个提交时死掉：「rotation-suggestion: Add a suggestion for a persistent orientation」/「rotation-manager: Add a mode that suggests a rotation」/「shell: Show a rotate button…」）；② 构建与 `meson test` **一次没跑**；③ 回帖稿与 MR 描述稿不存在。

## 4. 下一条 lane 的起跑线与判据

起点 = `build/phosh-fork-1156439-r59`（HEAD `c0f8357` 干净）+ `out/t84-guido-r59-recovered/` 的 7 个文件。

1. 把恢复件落成**一条或多条**上游风格提交（不 squash 已推的 `c0f8357` 历史；新提交可以是一枚 `rotation-manager: add a sensor-suggest mode`），
   语义必须满足 guidog 两条：`orientation-lock` **恒释放**传感器；建议只在 `SENSOR_SUGGEST` 档生效；`match_orientation()` 在不该转时仍早退；
2. **判据**：`bash scripts/build-phosh-fork-tests.sh build/phosh-fork-1156439-r59` ⇒ 末行 `RESULT: PASS`（开编前 `build-slot run elden:phosh-r59b --jobs 6`）；
   单测含「suggest 档给建议 / sensor 档仍真转 / lock 恒释放」三类断言；
3. `scripts/msg-style-check.py` 对生成的 patch 无 RED（commit message 人话、无产品名）；
4. 出 `out/gitlab-20261208-r59/comment-1165-reply.body.md`（英文 ≤2000 字符、逐条回应两条、含 AI 披露、给真实 sha）；
5. **投递由父会话做**（push 分支 + 发 note 都要过 `send-approval` 之外的 GitLab 侧核对；见 `PITFALLS #866` 出口 = CERNET IPv6 `--noproxy '*'`）。

## 5. 零外发声明

本文件时点：**未 push、未发 note、未改 MR 描述**；fork 原件保留作证据。
