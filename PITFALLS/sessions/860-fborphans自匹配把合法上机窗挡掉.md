## #860 `fborphans` 自匹配：脚本名里带 `fastboot` 就把合法上机窗口挡掉（「本机有 4 个 fastboot 进程」）

- **何时** 2026-12-06 第三十六轮（T57 `CONFIG_LOCALVERSION` A/B 取证时）。`scripts/to-fastboot.sh --boot` 在窗口里报
  「`[to-fastboot] ❌ 本机有 4 个 fastboot 进程（#658：先清孤儿再上机）`」并 `exit 2`，实际**本机一个 fastboot 都没有**；
  那一轮只能改手工同命令序列才把窗口做完（`out/limbus-localversion-ab-20261206/10-window-B-runlog.txt` vs `10b-window-B-manualboot.txt`）。
- **根因** 两道都失效：
  1. 旧实现 `pgrep -fc '[f]astboot'`：字符组只挡得住 **pgrep 自己**，挡不住**调用链上的脚本名/命令行**——
     `scripts/to-fastboot.sh`、`scripts/d23-kdump-run.sh`、`scripts/trial.sh` 的命令行里都含 `fastboot` 字样，
     子 shell 一继承就命中；`pgrep -f` 还会把 command-substitution 子进程（同为 `bash -c …fastboot…`）算进去。
  2. 计数前没有排除「自己 + 祖先进程链」，也没有排除空 `cmdline`（内核线程/已退出/僵尸）⇒ 数字比真实孤儿大。
- **判据（会红也会绿，可自查）** 三种情形必须分辨（本轮实测）：
  ```
  # T1 名字含 fastboot 的脚本内调用 ⇒ 期望 0
  bash -c 'set -u; . scripts/lib-fastboot.sh; fborphans'                # 0
  # T2 阴性对照：真孤儿 ⇒ 期望 ≥1
  ( exec -a fastboot sleep 20 & ); bash -c '. scripts/lib-fastboot.sh; fborphans'   # 1
  # T3 自身命令行以 fastboot 开头（并带含该词的子进程）⇒ 期望 0
  exec -a fastboot bash -c '. scripts/lib-fastboot.sh; fborphans'       # 0
  ```
  旧实现 T1 报 4、T3 报 1（子进程被算成孤儿）⇒ **T1/T3 红、T2 绿**；新实现三个都对。
- **修法** `scripts/lib-fastboot.sh` 的 `fborphans()`：
  ① 模式收敛成 `'(^|/)fastboot([[:space:]]|$)'`（路径末段就是 `fastboot`）⇒ `to-fastboot.sh` / `d23-kdump-run.sh` 不再命中；
  ② 对每个命中 pid **沿 `/proc/<pid>/stat` 的 ppid 往上走**，只要链上出现 `$$` 就跳过（一条同时覆盖「祖先进程」与「自己派生的子进程」）；
  ③ `/proc/<pid>/cmdline` 读空/读失败一律不计（顺带把内核线程与瞬时进程排除）。
- **教训（可推广）** `pgrep -f` 的「自匹配」不止 `pkill` 那一种（技能 `pkill-self-match` 只讲了 `[t]tyACM` 字符组这一层）：
  **只要模式词出现在自己或后代的命令行里就会误命中**；凡是「数进程 / 判占用」的门，判据必须包含
  ① 词边界（`(^|/)word([[:space:]]|$)`）、② 自身进程链排除、③ 空 cmdline 排除，并配 T1/T2/T3 三条自查。
- 指针：`scripts/lib-fastboot.sh:86-111`、调用方 `scripts/to-fastboot.sh:70`、`scripts/d23-kdump-run.sh:294`、`scripts/trial.sh:332`；
  本轮报告 `reports/limbus-r36-localversion-ab-20261206.md` §6.6。
