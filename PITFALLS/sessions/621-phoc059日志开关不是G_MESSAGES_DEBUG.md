## #789 phoc 0.59 的 GLib 日志开关不是 `G_MESSAGES_DEBUG`：改用 `g_log_writer_default_set_debug_domains`（env 按**空格**切）

**日期**：2026-11-30（T29 U3/U4 lane 实测，父代理收录）

- **现象**：想在 phoc 0.59 上抓手势/拖拽内部日志，`G_MESSAGES_DEBUG=all` 或 `G_MESSAGES_DEBUG=phoc` 都**完全没有输出**（不是少，是零），容易误判成「这段代码没跑」。
- **根因**：phoc 0.59 自己调用 `g_log_writer_default_set_debug_domains()`，其取值来自环境变量 `G_MESSAGES_DEBUG` 但**按空格切分**（不是逗号、也不是 `all` 语义）；同时 phoc 没有设 `G_LOG_DOMAIN`，所以日志进 journal 时**不带 `-t phoc`**（用 `journalctl -t phoc` 会查空）。
- **判据（可复跑）**：
  ```sh
  # 抓日志：用 systemd 环境注入，然后看 user journal 带进程名的行（不要 -t phoc）
  systemctl --user set-environment G_MESSAGES_DEBUG="phoc Gtk GLib"
  systemctl --user restart <phoc session>   # 或重启 greetd
  su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 journalctl --user -b --no-pager | grep -i "drag\|gesture"'
  ```
  另一条等效路（不用重启会话）= 运行时 D-Bus 调 phoc 的 debug 开关注入 domain（lane 记录里用的就是这个）。
- **连带坑**：`PITFALLS #783` 说 `grim` 在 idle 熄屏时必报 `failed to copy output`；本机还有一条 —— **`Transform` 与 scale 现查要用 `wlr-randr`**（`Scale: 3.000000`），触摸注入坐标必须 ×3 换算，见 `PITFALLS #769`。

**指针**：`archive/20261219-reports-old/t29-u3u4-pending-accept-20261130.md`、`reports/trials/20261130T0224*.json`。
