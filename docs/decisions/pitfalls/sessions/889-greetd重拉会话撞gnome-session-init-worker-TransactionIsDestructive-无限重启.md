## #889 greetd 重拉会话时 `gnome-session-init-worker` 撞 systemd `TransactionIsDestructive` ⇒ SIGABRT ⇒ 无限重启循环

**日期**：2026-12-10（第七十二轮：用户报「开 Firefox / Fcitx5 配置会让 phosh 重启」，取证后改判）
**类别**：桌面会话生命周期 / 取证判据

## 现象与判据（成对）

- 用户视角：点开某个 app ⇒ 整个桌面重启（图标栏重来、窗口全关），而且「一串一串地重启」。
- 真实读数：`phoc[..]: Session terminated: Child process killed by signal 6 (0)`；`phoc` PID 连换；`greetd: check_children: greeter exited without creating a session`。
- **关键判据 = 谁是 phoc 的直接子进程**：`ps -eo pid,ppid,comm` 看到 `gnome-session-i` ⇒ abort 的是 **gnome-session**，不是 phoc/phosh，
  更不是那个 app。看 app 侧日志永远找不到原因。
- Core 里的 abort 消息（`/var/crash/core.gnome-session-i.253647`，从 core 内存串提取）：

  ```
  Failed to start unit gnome-session@phosh.target: GDBus.Error:org.freedesktop.systemd1.TransactionIsDestructive:
  Transaction for gnome-session@phosh.target/start is destructive
  (gnome-session-pre.target has 'stop' job queued, but 'start' is included in transaction).
  ```

  ⇒ `gnome-session-init-worker` 调 `g_error()` → SIGABRT。

## 机制

greetd `Restart=always` 重拉新会话时，**上一条会话的 user 单元 stop job 还没排完**；新会话的 `start` 与旧的 `stop`
落在同一 transaction 里 ⇒ systemd 判为破坏性事务并拒绝 ⇒ worker 认为「无法起会话」直接 abort ⇒ 又触发下一次重拉 ⇒ 循环，
直到旧单元全部停完才站住。**所以第一次死亡的原因往往另有其人**（本例 = 我方一个上机中的 phoc 构建 UAF），
后续每一次 abort 都是这个竞态在自我放大。

## 规避与取证

- 规避：`systemctl restart greetd` 之前先 `systemctl --user stop gnome-session@phosh.target`，或确认 `systemctl --user list-jobs` 为空再重启。
- 取证（要在下一次 abort 前就准备好）：
  1. `DefaultLimitCORE=0` 会让 core 永远拿不到；`LimitCORESoft=` 在 systemd 262 里**不被识别**（`Unknown assignment`）⇒
     用 `greetd.service.d/zz-forensics-core.conf` 写 `LimitCORE=infinity`（临时，事后删）。
  2. `core_pattern` 改成写盘路径（原值先备份），事后**必须**验证回滚。
  3. `gdb -batch -ex bt /usr/libexec/gnome-session-init-worker <core>`；stripped 件只能看到帧号，需 `gnome-session-dbgsym` 才能落到源行。
- **不要**把「app 与重启时间重合」当因果：本轮 3 个候选 app × 5 种启动路径 = 0/3 复现。
