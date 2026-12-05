# STATUS（交接用，2026-12-05 16:59 CST）— 第二十一轮进行中

> 本文件由父代理在交接前写入，供**新会话**接续。权威判据 = 同目录 `PLAN.md` §2 + `gate.sh`。

## 0. 已完成 ✅

| lane | 状态 | 证据 |
|---|---|---|
| **c** D10 + 上游到期复核（只读） | **已完成，父代理验收 gate rc=0** | `reports/d10-monitor-20261205-d.md`、`reports/upstream-recheck-20261205.md`（20 个可核锚点、四项 patch id + MID + 树内 marker 命令；IMAP 因 keyring 锁死按规矩写 SKIP） |

验收读数：窗内人类增量 **0** / 机器人增量 **0** / 需我方动作新增 **0**；四项 12-09 判定 = A2/P3/pas/camss **全部按期 ping、无需提前、不可取消**（均未进 torvalds 与 next，`handled-elsewhere` 按 `PITFALLS #724` 不采信）。

## 1. 进行中 ⏳（两个异步子代理，父代理已交接，见下）

| lane | child run id | 状态（交接时刻） | 产物路径 |
|---|---|---|---|
| **a** limbus `libbinder` 内容面 | `0bb0dc54` workflow 的 task-1 | running（**持有设备锁** `pid 3371611`） | `reports/limbus-libbinder-surface-20261205.md`、`out/limbus-libbinder-20261205/`、`patches-userland/droidloom-libbinder-neutral-20261205/` |
| **b** ATL `fault 0xd8` | `0bb0dc54` workflow 的 task-2 | running | `reports/atl-pthread-0xd8-20261205.md`、`out/atl-t111-20261205/`、`scripts/atl-pthread-probe.sh` |

**接续要点**
1. 先 `subagent({action:"status", id:"0bb0dc54"})` 看 workflow 状态；子代理完成会 native 唤醒。若已死（网关 `APIConnectionError` 是本机今日高频故障），**按全局规则 21 由父代理自己收尾**（读它落盘的证据 → 补报告 → 跑 gate），**不要第三次重派同一工单**。
2. 设备锁：若 `scripts/device-lock.sh --status` 显示 BUSY 且 holder pid 已不存在 ⇒ 按 `scripts/device-lock.sh --help` 的释放路径清理，并在报告写明。
3. 两条 lane 的 gate 现态必为红（产物未到）：`bash .pi/plans/2026-12-05-第二十一轮-libbinder内容面-ATL-0xd8-通信复核/gate.sh --lane a|b`。

## 2. 收口清单（lane a/b 回来后做）

1. L0 复核（不压 L0）：独立重跑 `gate.sh --lane a` / `--lane b`；亲自 `ssh elden` 核 `libbinder.so` sha 与 `.hkr` 现值（lane a）、亲看 `0xd8` 栈与源码 `file:line` + 复跑默认档矩阵（lane b）。
2. SSOT 同步：`INDEX.md` §0 加第二十一轮块（同时把「核对日期」前缀改成 `2026-12-05 17:xx CST（第二十一轮…）`）、`TASKS/NEXT.md` 加轮块、`TASKS/next/T57.md` 追加 libbinder 面结论、`TASKS/next/T105.md` 追加 0xd8 定因、`reports/upstream-batch-20261209-20261205.md` 若被 c 的复核更新则同步一句话。
3. 生成器：`python3 scripts/reports-index.py`、`python3 scripts/gen-scripts-index.py`（新增报告/脚本会让 `check-doctor` 判红）。
4. 提交 + 推送：`timeout -k 10 1200 bash scripts/close-txn.sh --push`；然后 `git checkout -- HISTORY/`（见 §4 非收敛）。
5. 汇报：数字结论 + `收尾:` 一行。

## 3. 当前仓库状态（交接时刻）

- `HEAD = acbab4a51a`（第二十轮收口），与 `origin/main`、`github/main` 同点。
- worktree：3 个 untracked（本轮 plan 目录 + c 的两份报告），无其他改动。
- `check-doctor` rc=0（4 小时内我亲自跑过 3 次）；`reports` 孤儿 0（1152 篇）；`docs-health` 0 FAIL。
- 设备：在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；`adb` 侧只有 P40pro（**他人机，禁碰**）。

## 4. 已知坑（本会话踩过，别再踩）

1. **`gen-history.sh --check` 恒「落后 1 条」**：日档由 git log 生成，最后一次提交无法包含自身 ⇒ 永远非收敛。`close-txn --fix` 后**不要**为它追提交，`git checkout -- HISTORY/` 即可。
2. **网关断连**：今日 `custom.ustc-pool/ustc-dsf2` worker 被 `APIConnectionError` 掐死 4 次（都在 20–30 min 处）。判据 = 子代理产物是否落盘；落盘就父代理收尾，不重派。
3. **子代理报「Output path changed after it was claimed」= 产物其实已落盘**，去读 `reports/` 即可，不是真失败。
4. **write-guard**：对未读过的文件整篇覆盖会被拦（`.pi/plans/*/PLAN.md` 用 round-new.sh 生成后要先 `read` 再 `write`）。
5. **lane c 类改动别删指针**：`reports-orphan-check.py --check` 的判据刻度只认 `[all]` 行（`[readme]/[top]` 是别的刻度，取错会得 1088）。
6. 设备侧脚本只写 POSIX sh、整文件 `scp` 到 /tmp 再 `sh`；`pkill -f`/`pgrep -f` 用字符组防自匹配。

---

## 5. 收口记录（新会话接手后填写，2026-12-05 17:3x CST）

- lane a/b 两个异步子代理**均正常收口**（未被网关掐死）：lane a 89 行会话、lane b 233 行会话，各自 `gate --lane a|b` rc=0。
- **L0 独立复核（父代理，不采信自报）**
  - 三条 lane gate 独立重跑：a rc=0 / b rc=0 / c rc=0。
  - lane a：`ssh elden sha256sum …/libbinder.so` = `82165e0e…`（= 本地 `libbinder.so.orig`，回滚干净）；`libbinder.so.orig`/`.neutral` 均 **985760 B**、`cmp -l`=**33**；原文两串各 1 处、中性件中已消失；线上最新 `.hkr`（`2026-12-05AM093110.hkr`）`Root_Detection=1`/`ErrCode=20059`/`hackTime 79`（阴性对照那次）。
  - lane b：`libpthread.c:499-502` 逐行核对（assert 在 500、`INIT_IF_NOT_MAPPED` 在 501）；`addr2line 0x3d71` = `libpthread.c:501`；反汇编 `3d71: mov (%rax),%rax` 与 tombstone 一致；真 log 里 `fault addr 0xd8` + `#00 pc 0x3d71 … bionic_pthread_mutex_lock+64` 原文在位；`scripts/atl-pthread-probe.sh --self-test` = **PASS=13 FAIL=0**；`~/.local/atl-2026120{4,5-patched}` 的 `libpthread_bio.so.0` sha 相同、mtime 仍 2026-12-04（只读未破）。
  - lane b 矩阵独立复跑：`out/atl-l0check-20261205/matrix`（`env -u DISPLAY -u WAYLAND_DISPLAY vscreen exec lob-remake --` 起跑，首次误带宿主 `DISPLAY=:0` 被沙箱闸拦住 = 闸有牙，已按正确姿势复跑）。
- 设备锁：收尾 `device-lock.sh --status` = **free**；锁文件内容是更早 holder 的陈旧记录，实际持有者是 `lane-a-run.sh`（flock 判定 BUSY 期间正确）。
- 生成器：`reports-index.py`（1156 篇 / 326 组）、`gen-scripts-index.py`（488 入口）；`check-doctor` **FAIL=0 / WARN=19**（存量）；`reports-orphan --check` `[all]` **孤儿 0**；`docs-health --brief` **0 FAIL**。
- **L0 复跑还修了一条判据噪声**（详见 `reports/atl-pthread-0xd8-20261205.md` §10）：宿主显存被 `LimbusCompany.exe` 占 7.4/8.0 GiB 时 GSK 自己 `vkCreateDevice` 失败的三行 `Gdk-WARNING … VK_ERROR_INITIALIZATION_FAILED` 被计进 `vulkan` ⇒ `5-window ran_ok` 降级成 `3-native/vulkan`（`window_hit=1`）。三次同命令对照：修前 **3/5** → 强制 lavapipe **5/5** → 修后同条件 **5/5**（`sample_unity` 仍 `signal=2/atl_rc=10`）。改动 = `scripts/atl-run.sh`+`atl-sandbox.sh` 的 `nv=` 剥离正则加 `Gdk-WARNING|Gtk-WARNING`（两份同步；自检 10/0 与 17/0 仍绿；PITFALLS #838 补了补充节）。证据目录已裁到 tsv+runs+raw/*.log（284 KB/组），避免 out 生命周期账本红。
- **用户退出游戏后的补测（第 4 组）**：显存 `952/8188 MiB`、`vulkaninfo` 已见 RTX 4060 真设备 ⇒ 同命令 nvidia 真 ICD 复跑 = **5/5 `5-window ran_ok`**，全 `vulkan=0`、`vkCreateDevice` 失败 **0** 条（`sample_unity` 仍 `signal=2/atl_rc=10` = 已知 0xd8 残留）。证据 `out/atl-l0check-clean-20261205/`（284 KB，已裁到 tsv+runs+raw/*.log）。
