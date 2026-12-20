# #924 droidloom 的目录投影：宿主 uid 1001 在 cell 里映射成 `radio`（1001）⇒ 目录 0770 时 cell 内 HAL（`system`=1000）`Permission denied`

**现象（2026-12-13 r95，T131 桩持久化第一次尝试）**

- 把宿主桩从 **user unit** 改成 **system unit**（为了 `StateDirectory=` 自动建 `/var/lib/droidloom-sensors`、开机自起），
  顺手写了 `StateDirectoryMode=0770`。桩起来、socket 在，但 cell 里：
  `dumpsys sensorservice` = `No Sensors on the device`、`devInitCheck : 0`、0 事件；桩侧零 `client connected`。
- cell 内看投影目标：`ls -l /droidloom/sensors` ⇒ **`Permission denied`**；`ls -l /droidloom/` 显示该目录
  `drwxrwx--- radio radio` ⇒ HAL 跑成 `system`，既不是属主也不在组里。

**机制**

- droidloom 的 `android_runtime_directories` 是**目录 bind 投影**，宿主 uid/gid 原样带进 cell：
  宿主 `1001` = Android `radio(1001)`、宿主 `systemd-journald` 之类也各按数字 uid 落地。
- 桩以 `User=xuqianhui1001` 跑 ⇒ 目录属主 1001；cell 内 HAL 的 `system`(=1000) 要**穿过目录**才能连 socket
  （socket 本身 0666 没关系，父目录没有 `x` 就 `EACCES`）。

**判据 / 处置**

- 判据：`adb -s <cell> shell 'ls -l /droidloom/sensors'` 必须能列出内容；报 `Permission denied` 就是本条。
  对应 host 侧 `ls -ld /var/lib/droidloom-sensors` 的 others 位必须是 `x`（`drwxrwxr-x`）。
- 处置：`StateDirectoryMode=0775`（或给目录 ACL/换属主，但 0775 最简单）；不要用 0770/0700。
- 同族：相机桩 `org.braun.Camera1` 走 D-Bus 不经目录投影，所以没踩；**凡走 `android_runtime_directories` 的件**
  （ime / classpath-compat / wifi / sensors）都受同一约束。

**指针**：`patches-userland/droidloom-sensors-hal-20261213/host-stub/droidloom-sensors-stub.service`（注释里写了这条）·
`out/sensors-r95/readings-narrow.txt` §3 · `TASKS/next/T131.md`（r95 段）
