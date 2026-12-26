# phosh!2005 第三轮评审应答补丁（2026-12-18）

> **2026-12-23 已合入 upstream main**：MR `World/Phosh/phosh!2005` `state=merged`，`merge_commit_sha=754124168d60f5a6941f16ee68b18b6371d530d4`（marge-bot，`2026-12-23T17:48:59Z`；guidog note 2975212 `Thanks!`）。本地两枚补丁仅作 Debian `phosh 0.59.0` 回移，`phosh>=0.60` 退役；见 `phosh/shell/phosh-2005/reports/phosh-2005-merged-20261223.md`。

> 上游对象：`World/Phosh/phosh!2005`，评审批次 guidog `2026-12-17T15:18:22Z`（note 2969347/2969348/2969349 + 2969350）。
> 已 push fork `monitor-power-mode-unavailable` head `521037e`（rebase 到 upstream `main@cb545cc`；`999ef42` + `521037e`）。首轮 head `75c0682` 后 MR 显示 `need_rebase`，已无冲突变基并重推；回帖 note `2969966` + 2969350 线程回复 `2969967`；4 条讨论已 resolve。

## 逐条

| note | 意见 | 处理 |
|---|---|---|
| 2969347 / 2969348 | `sigh, a new unrelated indent change.` / `Another unrelated indent change.` | `wlr_output_power_handle_failed()` 签名与 `g_warning()` 恢复 upstream `main` 原格式，diff 不再含无关格式改动 |
| 2969349 | ① `g_return_val_if_fail`/`g_assert` 不能放程序流（会被编译掉）；② "You still skip early and don't introduce a 2nd commit as requested" | ① `phosh_monitor_constructed()` 改为 `if (!phosh_monitor_request_output_power (self)) g_warning (...)`，失败后继续 gamma-control 初始化，不提前 return；② 拆成两枚 commit：`999ef42`（failed handler 状态修正）与 `521037e`（共享 request helper + 重试） |
| 2969350 | 不要在其他 issue 刷评论，把已开 MR 做好 | 回帖确认，本轮没有再在其他 issue 留言；讨论已 resolve |

## 门禁

- `monitor.c` aarch64 单文件编译 rc=0，0 error，7 warning 全为 sysroot 头 `-Wredundant-decls`（`/tmp/cc2005b.err`，复用 `elden-cache/build/phosh-appmenu-20261130-src/_b-appmenu` 的编译参数）。
- `git format-patch cb545cc..HEAD` 两枚补丁即本目录 `0001`/`0002`。
- rebase 后 `monitor.c` 重新单文件编译 rc=0，0 error，7 warning 全为 sysroot `-Wredundant-decls`。
- GitLab 流水线 `1167853`（source project 41528）：`unit-test:native-debian-forky` 首次在 `phosh:integration / shell` 处 SIGABRT（日志显示 finalize 后中止，未触发本轮 monitor 代码路径）；单 job 重试 `7548432` **success**（疑既有 flaky，如实记录）；`check-style` 失败（allow_failure，报告的行是 upstream 既有格式，仅因 function-context 入 chunk）；其余 job 15 success + 2 manual + coverage 在跑。
