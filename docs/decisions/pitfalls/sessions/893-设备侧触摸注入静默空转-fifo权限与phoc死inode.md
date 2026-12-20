## #893 设备侧触摸注入「静默空转」两连坑：root 建的 fifo 会话用户写不进 + phoc 抱着已销毁的 event inode

**症状（2026-12-10 第七十三轮，OSK 复现探针 `scripts/osk-retrigger-probe.sh` 面 A）**

- `osk_tap`/`osk_drag` 全部「执行成功」（无报错、无输出），但屏幕**一个像素都不变**：
  连续 4 次 `grim` 截图 sha256 **完全相同**，`sm.puri.OSK0 Visible` 一直是 false，Unlock/唤醒全部"失败"。
- 误判链：先怀疑「锁屏解不开」（phosh 0.59 锁屏不吃 `wtype`），再怀疑「uinput 设备没枚举」——
  实际两个都不是。

**真因 1：fifo 权限**

- helper 与 fifo 都由 `S`（root ssh）创建：`/tmp/oskr73-fifo` = `prw-r--r-- root:root`。
- 注入命令走会话用户（`su - xuqianhui1001 -c ...`）⇒ `printf 'd x y' > /tmp/oskr73-fifo` 是 **EACCES**，
  被 `2>/dev/null` 吞掉 ⇒ 每个 tap/drag 都是空操作。
- 判据：`ls -l /tmp/<fifo>` 的 owner/mode；在**会话用户**身份下 `printf 'u\n' > /tmp/<fifo> && echo OK`。

**真因 2：phoc 抱着死 inode**

- uinput helper 每次重建，`/dev/input/eventN` 号复用（实测一直是 `event9`），但旧 phoc 的 fd 指向**已销毁的那个 inode**；
  journal 有 `phoc: Failed to open device: '/dev/input/event9': No such file or directory`（设备重建那一刻）。
- 结果：libinput 侧 `debug-events` 能看到 `TOUCH_DOWN/MOTION/UP`（事件确实发到内核），compositor 却收不到。
- 判据：`readlink /proc/$(pgrep -x phoc)/fd/*` 里的 `eventN` 必须属于当前 `grep -l oskr73-touch /sys/class/input/input*/name` 的 `inputN`；
  也可直接看 journal 那条 `Failed to open device`。

**处置**

- `mkfifo` 后 `chmod 666`（或让 helper/fifo 都以会话用户身份起）。
- **顺序固定**：先 `start_helper`（枚举设备）→ `chmod 666 fifo` → `systemctl restart greetd`（phoc 重新 open 当前 inode）；
  重启后必须核一遍 fd↔input 对应关系，再跑场景。探针脚本改 helper 时不要在中途重建设备。

**预防**

- 注入类探针先做**最小回显自证**：注入一次点击，看目标是否至少有可观测变化（截图 sha / D-Bus 属性 / 日志）；
  没有就别跑矩阵——否则会拿一串「全 false」当产品结论（本项目差点据此在 issue #436 上再写错一条）。
