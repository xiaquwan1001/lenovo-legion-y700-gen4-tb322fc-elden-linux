## #824 判据命令在设备上不存在 ⇒ `cmd | grep -c …` 恒 0，被读成「功能缺失」

- 事实（2026-12-03，本项目当场栽一次）：
  设备 forky 迁移后 `wayland-info` 不在盘上，而判据写的是 `wayland-info | grep -c wp_linux_drm_syncobj_manager_v1`；
  命令不存在 ⇒ stderr 一行、stdout 空 ⇒ `grep -c` = **0** ⇒ 结论被写成「phoc 没广告 syncobj」（据此立项 T97）。
  补装 `wayland-utils 1.3.0-1` 后同一命令 = **1**（58 个 globals），T97 直接作废。
  ```console
  $ runuser -u u -- env … wayland-info 2>&1 | head -1
  env: "wayland-info": 没有那个文件或目录
  $ … wayland-info | grep -c wp_linux_drm_syncobj_manager_v1
  0                      # ← 这个 0 不是「没有」，是「没跑」
  ```
- 判据（写死）：
  1. 任何「设备侧命令 → grep 计数」判据，先跑 `command -v <cmd>`；缺工具时 rc=**SKIP**，不许落到 0/FAIL；
  2. 拿一个**已知为真**的量做阳性对照（例：`wayland-info | grep -c interface:` 应 > 0；为 0 就说明工具/会话坏了）；
  3. 报错一律带 `2>&1` 落盘，别让 `env: … 没有那个文件` 只出现在被丢弃的 stderr 里。
- 一般化：`grep -c` 把「没有匹配」和「输入为空」压成同一个 0；凡判据依赖外部工具，0 都要先证明「工具真的跑了」。
  同类已入账：#821（`comm` 15 字符截断致恒 0）——两者都是「0 有两种含义」。
