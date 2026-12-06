# lane A — 2026-12-06 16:13 复位：时间线与并发重建（只读审计）

## 结论
1. **16:11 与 16:13 是两段、且 16:11 没复位**：window1 的 `--rollback` 在 ssh 被 10 s 硬切时停在就绪轮询（bg1 末行 "等待 cell ready"），cell 于 16:11:54 被全新 Android init 拉起（start 已在切链前下发，run.out:18-19）；16:13:05 的 pre 仍是 55 + 同 boot_id。
2. **真复位点 = 16:13:47**：apply 16:13:17 `stop_all` → 16:13:43.5 客机开始关（"Denial … peer closed"）→ 16:13:46.6 `vold has 'reboot_on_failure' … shutting down system` → `powerctl_shutdown_time_ms:3308:0` → serial closed。host 到最后一刻**无任何内核消息**（journal-prevboot 亦在 ts 7808.8 断，无 panic/"reboot: Restarting system"/watchdog）。
3. 这条"停 cell→vold reboot_on_failure→init 关机"路径当天**至少 4 次**（串口 113855/115307/116752/122886），122886 就是 16:47 那次未复位的 apply ⇒ 该路径本身**已被观测证伪**，不靠对照。

## 时间线（CST；串口 ts 以 close@16:13:47≈ts7808.9 锚定）
- 16:11:19 window1 开；:21 pre release=空 ⇒ FATAL（bg1:1,10）→ cleanup 下发 `--rollback`（run.out:12-19，stop cell→stop droidloomd→restore→start droidloomd→start cell）。
- 16:11:31 ssh 被切，bg1 止于第 19 行（第一轮 poll 中）→ 16:11:48 客机 shutdown#1（ttyACM0:106371 ts7690.05）→ :51 vold reboot_on_failure（106456）→ 16:11:54 全新 init（106747）⇒ cell 回到 ready。
- 16:13:04-16 探针 + stage --push（13 次取锁）；16:13:05 pre=55 / boot 17ddc855；16:13:17 apply `setsid nohup`（window.sh:84, bg2:60-62）。
- 16:13:32-37 boot_id 探针 ssh 连不上 ⇒ DEATH（bg2:63），但串口显示 host 此刻仍活。
- 16:13:43.5 客机 shutdown#2 起（serial-before-reset:158-159 ts7805.48）→ :46.6 vold reboot_on_failure（107858）→ :47 powerctl 3308 / loop3 卸载（sb-r:396-398）→ **serial closed**；16:14:20 重开（新核）。

## Q2 远端进程在被切后是否继续跑
- **可能但本次无证据**：`device-ctl ssh`=`ssh -n`（无 pty）＋内层 `timeout -k 5 ${S_TIMEOUT:-10}` ⇒ 10 s 硬切（device-ctl:188,838；lib-ssh.sh:28）；连接断＝sshd 终止会话进程组（SIGHUP/TERM），`sh --rollback` 大概率 16:11:31-33 即死。
- **纠错**：cell 16:11:54 重启**不能**当"孤儿活着"的证据 —— start 在切链前已下发。
- 判别（只读、未执行）：`ls -l /root/logs/ready-probe-20261206T08*.log`，有 08:11:32Z 之后 poll 行 ⇒ 孤儿活到第二窗；无 ⇒ 16:13:17 的并发不存在。
- 即便活着，它只走 `wait_cell_ready`+`check_all`（全只读，upgrade.sh:501-585）⇒ **不 stop/start 任何 unit**，并发只能表现为负载/阻塞。

## Q3 device-ctl 各子命令副作用
- ssh：仅宿主侧 flock（`/tmp/elden-device-*.lock`，fd9 继承，LOCK_WAIT）＋`-n`/BatchMode/ConnectTimeout=5/ServerAlive 15×3＋内层 10 s；**无 -t、无 sysrq、无 USB reset、无 pkill、不写显示**。
- put：锁＋scp 到 `<dst>.dctl-new`＋sha 复核＋chmod/chown＋`mv -f`＋落位后 sha 复检（拒 0 字节）。get：锁＋scp 回＋双向 sha＋本地 mkdir。wait-ssh：锁＋每 2 s `echo up`。
- **无一子命令做 setsid/nohup**：只有 window.sh:84 对 apply 用 `setsid nohup … &` ⇒ apply 挺过 10 s 切链、rollback 挺不过 —— 两窗行为差异的机制根因。
- **设备侧无锁**：下发脚本 sha `aef8b64…`=HEAD（无 LOCK_FILE/flock/phase）；锁与 PHASE_LOG 是工作区未提交改动（`git status`=M、`git log -S LOCK_FILE` 空）⇒ 16:13 时两设备侧脚本理论上可重叠。

## Q4 stage --push 除 /tmp 外
- 6×`put`（临时名+mv+双向 sha）、`mkdir -p /tmp/droidloom-61/host-bins`、设备侧 `sha256sum -c`、两次 `tar --zstd -xf`（68 MB+12 MB 进 /tmp）、`/root/droidloom-61-material` 写 3 件 + **`sync`（全盘 flush）**（stage:160-181）。不碰 unit、不碰 /usr/lib/droidloom。

## Q5 假设排序（附判别命令）
1. **host 在 apply 第一阶段被卡死后硬复位（未排除，最像）**：唯一异常＝16:13:37 ssh 先死、10 s 后串口才断；输入＝`rm -rf $LIB/runtime|images`+大件 `cp -a`+客机同时关机。判别：复位后 `ls /sys/fs/pstore`、`cat /sys/fs/pstore/console-ramoops*`（有内容=panic/watchdog 软件，空=PMIC/PS_HOLD/热 硬复位）＋`journalctl -b -1 --since 16:13:20 --until 16:13:50`。
2. **孤儿 rollback 并发（未排除，机制弱）**：判别见 Q2 ready-probe；即使活者也只读轮询；单实例锁已备（未提交）。
3. **"停 cell⇒vold reboot⇒整机重启"——已证伪**：同日 4 次同序列含 16:47 绿轮。
4. **"只停 cell" / "停 cell+droidloomd"——已证伪**：rounds.tsv 3/3 reset=0；daemon.log 16:43:43 双停后 boot_id 未变。
5. **"先 push（1.3 GB 进 tmpfs /tmp+tar+sync）再停 cell"——已证伪**：pushv.log 16:46 无复位；复位轮与绿轮都先 push。
6. **"rm -rf runtime/images 与客机关机重叠"——已证伪**：16:47 apply 同样在关机窗口换文件（apply.log:2-6）未复位。

## 矛盾 / 缺失证据
- **矛盾**：16:13:37 判 DEATH（ssh 不通）但串口证明 host 到 16:13:47 仍活 ⇒ `death=1` 比真实复位早 10 s，不可当复位时刻。
- **缺失**：设备侧 16:13 那次的 `/root/droidloom-61-apply-r35.log`、`/root/droidloom-backup-61-20261206-1613xx/`、孤儿 `ready-probe-*.log` 未取（本章只读宿主副本）；`serial-window.log` ts 非单调（非连续切片），不可当单次窗口轴。

## 来源
- 用：`bg-mxbkbece/out.log`、`bg-mxbkdnob/out.log`、`out/droidloom-r35-20261206/{window.log,state.jsonl,run.out,pre.txt,apply.log,serial-before-reset.log,journal-prevboot.log,identity.txt,dmesg-current.log,serial-window.log,stopcell/{rounds.tsv,loop.log,daemon.log,pushv.log}}`、`/var/log/elden-serial/ttyACM0.log`(106367-108015,1125xx-12279x)、`scripts/{droidloom-61-upgrade.sh,droidloom-61-stage.sh,device-ctl,lib-ssh.sh,lib-device-lock.sh}`、`window.sh`、`stopcell-loop.sh`、`git show HEAD:` / `git diff`（只读）。
- 弃：`serial-reset-1205.log`（12-05 事件，与本次无关）；`rollback.log`（16:49 另一次回滚，仅作对照参考）。
