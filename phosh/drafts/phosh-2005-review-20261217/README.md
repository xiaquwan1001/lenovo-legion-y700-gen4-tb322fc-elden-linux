# phosh!2005 第二轮评审应答补丁（2026-12-17）

> **状态：已发送（2026-12-17 12:21–12:22Z，用户授权）。** push `936d952`、回帖 note `2969051`、7 条讨论已 resolve。
> 上游对象：`World/Phosh/phosh!2005`，head `a15d9b6d`，评审人 `guidog`，评审时间 `2026-12-17T11:07:45.811Z–11:07:46.750Z`。

## 来源

- 7 条 inline DiffNote（note id 2968995–2969002）+ 1 条总评（2969003）
  「Looking better. We can still make this more to the point though, I think.」
- 取数：MR notes API（`/projects/16747/merge_requests/2005/notes` 与 `/discussions`，token 由
  `secret-tool lookup host gitlab.gnome.org` 现取，只读 GET）。

## 逐条处理

| note id | 原意见 | 补丁处理 |
|---|---|---|
| 2968995 | failed handler 里 8 行长注释砍成一行 | 删长注释，只留 `g_clear_pointer(...)` + 一行 `/* We no longer have a valid object, assume on... */` + `update_power_mode(ON)` |
| 2968996 | helper 是内部函数 ⇒ 改名为 `update_power_mode()`（或整体去掉） | 重命名为 `update_power_mode()`，移到 `wlr_output_power_handle_mode` 之前 |
| 2969002 | `wlr_output_power_handle_mode` 也要走 helper，让 `power_mode` 只有一个翻转点 | handler 末尾改为 `update_power_mode (self, m);`，删掉直接赋值 + notify |
| 2969000 | `request_output_power` 成功返 `TRUE`，省掉调用方 NULL 检查 | 返回类型改 `gboolean`；`constructed` 用 `g_return_if_fail (phosh_monitor_request_output_power (self));` |
| 2969001 | 空对象早退少一层缩进 | `if (self->wlr_output_power == NULL) return FALSE;` + 后面直接 add_listener/return TRUE |
| 2968999 | `set_power_save_mode` 按返回值改短 comment + `if (!request)` 分支 | comment 压成一行；`if (!phosh_monitor_request_output_power (self)) { update_power_mode (self, mode); return; }`（按语义补了花括号，避免 suggestion 里缩进导致的 return 归属歧义） |
| 2968997 | Nit：add_listener 多余换行（100 列内放得下） | 合并为单行（98 列）；`get_output_power` 合并后 106 列仍超 100，保持两行拆分 |
| 2968998 | line 433 的 xdg_output 缩进改动与本题无关 | 恢复为 `main` 的原始写法 |

## 产物

- `0001-monitor-power-save-review2-fixup.patch`：基于 head `a15d9b6d` 的 `src/monitor/monitor.c` unified diff（a/ b/ 前缀齐全），`git apply --check` rc=0。
- 变更规模：净删注释/重复通知逻辑，未改外部行为。

## 未做

- 已 push（force-with-lease `a15d9b6d` → `936d952`）、已回帖 note `2969051`、7 条讨论已 resolve；未改 MR 描述。
- ~~未跑编译门~~ **已补单文件编译门**（2026-12-17）：复用 `build/phosh-appmenu-20261130-src/_b-appmenu/compile_commands.json`
  的 `monitor.c` 编译参数（aarch64 交叉），对打过补丁的源文件编译 **rc=0**，产物
  `/tmp/p2005v2chk/monitor_monitor.o`；stderr 7 条 warning 全为 sysroot 头文件 `-Wredundant-decls`，`monitor.c` 自身 0 warning/0 error。
- 回帖草稿未写；如需可另备 `out/mail-*`。
