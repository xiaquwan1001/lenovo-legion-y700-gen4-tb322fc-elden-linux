# #920 `droidloomctl restart` 在 root / `su` 下是**假重启**（旧实例继续跑）；`cell.json` 曾被清成 0 字节

**现象（2026-12-13 r94，上机部署 sensors HAL 探针时现查）**

- **改了 `/etc/droidloom/cell.json` 的 `vendor_image` 后**：
  - `ssh root@… droidloomctl restart` ⇒ `Droidloom package setup failed: Droidloom's desktop owner must be an ordinary user` +
     `droidloomctl: Droidloom setup did not complete; the runtime was not started`；
   - `su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 droidloomctl restart'` ⇒ 同形状，报 `Permission denied (os error 13)`；
   - **两者之后 `droidloomctl wait` 都打印 “Droidloom is running; Android is ready”** —— 因为**旧实例没停**。
     于是紧接着的判据读到的是**旧镜像的状态**（本轮第一次 L1 读 `-19` 就是被它骗的，而新镜像其实已挂上、40 s 后自己就绿了）。
- **同一窗口里 `/etc/droidloom/cell.json` 被清成 0 字节**，当天 `cp -a` 出来的备份也是 0 字节；
   随后回滚脚本 `cp -a <0字节备份> cell.json` 把 0 字节又写了一遍（连带 mtime 被 `-a` 保留，很容易误判「文件没变过」）。

**判据 / 正确做法**

- **唯一可靠的重启入口 = 桌面属主的 user unit**：
  `su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart droidloom.service'`
  （unit `Type=notify`，`ExecStartPost=droidloomctl start --cell`，`ExecStopPost=… stop --cell`；实测 3 次都真重启且 `cell.json` 不变）。
- `droidloomctl restart` 只在这条 unit 的 *用户会话* 里、且由 `droidloom-wayland` 拉起时才有意义；**别在 root/`su -c` 里拿它当重启**。
- **重启前后必须核 `cell.json` 的大小/sha**（本轮已写进 `deploy.sh`：`CELL_SHA_BEFORE/AFTER` + 0 字节即 FATAL）。
  常备一份**不参与日常读写**的基线：`/etc/droidloom/cell.json.r94-baseline`（sha `5f7941…`，与
  `/root/droidloom-backup-64-20261212-182203/cell.json`、`/etc/droidloom/cell.json.pre-t113`、`/root/cell.json.pre-gapps` 三份同 sha 互证）。
- 回滚脚本**不许** `ls -1t cell.json.r94-bak.* | head -1` 自动挑「最新备份」——最新那份可能正是 0 字节现场；用固定基线文件。

**未定位**：0 字节的触发条件。事后单跑 root 的 `droidloomctl restart` **不再**复现截空；droidloomd 持有 inotify 且随运行时重启而重启，
最可能是它重写 `cell.json` 与我们同一秒的 `cp -a` / `json.dump` 竞争（三次尝试均无法复现，**按未证实记账**）。
本轮"没被这一步毁掉"只因为盘上另有三份同 sha 副本——**这就是备份口径存在的理由**。

**指针**：`patches-userland/droidloom-sensors-hal-20261213/deploy.sh`（`restart_cell()` 与 sha 护栏）·
`reports/sensors-r94-20261213.md` §4 · 同日事故同族 `#913`（droidloom 升级中途复位留 0 字节件）

---

## #920 补记（2026-12-14，T134 ⑤ 复现时现查）：`droidloomctl stop` 同样是**假成功**，`systemctl stop droidloomd` 只停守护进程不是「cell 启停」

**现象（同一台机器，root 经 ssh，三条读数）**

- **`droidloomctl stop`** ⇒ **1 s** 返回 rc=0 + `Droidloom is stopped`（`--json` 同：`{"ok":true,"state":"stopped"}`）；
   紧接着 `droidloomctl status --json` 仍 `state=running`、`host_pid` 未变（2373），
   `ps -o etime -p 2373` 从 39:35 走到 40:05 —— **cell 一动没动**。
   机制：#920 本体同一个坑的延伸 —— root 的 `XDG_RUNTIME_DIR=/run/user/0` 下没有 `droidloom.service`（那是
   桌面属主的 **user** unit），`session_lifecycle("stop")` 走的 `systemctl --user stop droidloom.service` 在 root 下
   空过，ctl 照样打印 stopped。⇒ **`droidloomctl {stop,start,restart}` 在 root/`su -c` 下的成功字样一律不算数。**
- **单元级 `systemctl stop droidloomd.service`**（system unit，cgroup 即 cell 根）确实杀掉了 cell，
   但 **`systemctl start droidloomd.service` 不会把 Android 带回来**（droidloomd 起来后日志只到
   `delegated cgroup controllers +memory +pids`，`droidloomctl status` = `{"state":"stopped","message":"cell is stopped"}`）。
   连跑 4 轮后第 5 轮卡死在这里（`wait_ready` 900 s 超时）。⇒ 它只能当「杀 cell」用，**不是启停**。
- **真启停 = #920 本体那条**：`su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user {stop,start} droidloom.service'`
   （`Type=notify`，`ExecStartPost=droidloomctl start --cell` / `ExecStopPost=… stop --cell`）。实测一轮
   stop→start **5–6 s**，`system_server` 的 etimes 从 17–18 s 回到 2 s、`host_pid` 每轮换新 ⇒ Android 真重开。

**判据（怎么在一行里证明「真启停」）**

- 别拿命令 rc 或 `droidloomctl` 字样当判据；取 **`ps -eo etimes,comm | awk '$2=="system_server"'`** 前后值：
  变小才算重开（`0` = Android 没起）。辅以 `droidloomctl status --json` 的 `host_pid` 变化。
- 设备侧进程计数按本仓口径 `ps -eo comm | grep -c '^droidloom-super'`（`comm` 截断到 15 字符，写全名恒 0）。

**本轮用途**：`scripts/t134-reset-repro.sh` 的 `cell` 模式按第 3 条实现，并把第 1/2 条做成 `VACUOUS` 判据
（system_server 没变小 ⇒ 该轮不计入复位率分母且报告里红字），所以「假成功」不会再静默变成「无复位」。
账 = `reports/t134-reset-repro-20261214.md`。
