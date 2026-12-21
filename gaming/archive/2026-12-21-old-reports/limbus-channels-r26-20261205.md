# limbus AppSealing「非属性通道」收窄成可判决矩阵（第二十六轮 lane a，只读取证，2026-12-05）

> **结论（先行）**：r24 的 4 类非属性通道已逐条判成 `in-window / out-of-window / undecided`：
> **14 行矩阵 = 6 in-window / 7 out-of-window / 1 undecided**（`out/limbus-r26-20261205/channels.tsv`）。
> 三份原始件（fd readlink 目标 / ptrace 子进程归属 / inotify watch 路径）已落盘，`.hkr` 原件 6 份取回对齐时间轴。
> **边界：通道命中 ≠ 判据，不给「哪条触发 20059」的结论。**

## 0. 方法与零写盘声明

- **零设备写采集**：本轮**没有**做新的 ftrace/kprobe 采集（#843 教训：256 MB/CPU 缓冲曾致硬复位；本轮缓冲面 = 0）。
  判决数据全部来自 r24 已入仓原件 `out/limbus-syscall-r24-20261205/syscall-run3-paths.trace`（10 406 行，带时间戳与路径参数），
  分析器 = `out/limbus-r26-20261205/analyze-r26.py`（纯仓内文件，可复跑）。
- **唯一上机动作 = 只读取回 `.hkr`**：两笔 `scripts/device-lock.sh` 窗口（22:56:50–22:56:51 CST 探测、22:56:52–22:56:56 CST scp 取回），
  全命令 `timeout -k`，只 `ssh`（uname/uptime/droidloomctl status/ls）+ `scp` 读，**未写分区/镜像/前缀/supervisor/getprop，未重启，未 launch**。
  设备现态：Linux 7.3.6-debug-vk189-suspend-ga6726a2def8f，`droidloomctl status` → cell u1001 `Android is ready`（`device-session-r26.log`）。

## 1. 判定时间窗的锚点与阈值

- 锚点 t0 = run3 主进程首活动 **52296.694337**（r24 §2）；`hackingDetectedTimeFromLaunch` 历史区间 + 本轮新读数见 §4。
- 阈值：**in-window = Δt ≤ 150 ms**（覆盖派工单给的 81–132 ms 判定窗 + 裕量；本轮 `.hkr` 实测下探到 47 ms，仍被 150 ms 覆盖）；
  out-of-window = Δt > 150 ms；无逐事件时间戳原件的行 = undecided。

## 2. 判决矩阵（channels.tsv，14 行）

| verdict | 通道行（count） | 关键读数 |
|---|---|---|
| **in-window（6 行）** | maps openat 早段 **5**（首条 **+27.7 ms**）；fd readlinkat 枚举早段 **236**（首条 +20.6 ms）；ptrace 自瞄 **3**（+93.6 ms，r24 §4）；unshare 主线程 **1**（+1.0 ms）；mount 主线程 **10**（+1.5 ms 起）；inotify_add_watch **1**（**+39.2 ms**） | 四类通道**全部**有 in-window 段：判定窗内 app 族真实执行了 maps 读、fd 全表枚举、ptrace、建 mnt ns、inotify watch |
| **out-of-window（7 行）** | maps openat 晚段 **14**（末条 +1445 ms）；fd 枚举晚段 **3404**（重复 pass 至 +3082 ms）；unshare `_zygote` **1**（+522.9 ms）；mount `_zygote` **5**；su 探测 **10**（+557.5 ms）；hosts 读 **10**（+256.7 ms 起）；mounts 文本 **1**（+557.0 ms） | 大体积枚举/环境探测大量发生在判定窗之后 ⇒ 「计数大」≠「在窗内」 |
| **undecided（1 行）** | maps fd 复读 **1181**（read 595 + lseek 586，fd 82） | r24 的 `fd-reads-run3.tsv` 只有计数无逐事件时间戳，仓内无法判窗 ⇒ 如实 undecided，**不给承诺** |

- r24 run2/run3 计数交叉：maps openat 19 / maps fd 复读 1130（单 tid 口径）/1181（fd 82 全体口径）/readlinkat 3270（全族，切片内 3640 含 binder/shim）/ptrace 3/inotify 1+1/unshare 2/mount 15——本轮矩阵与 r24 报告 §2–§5 逐条对得上。

## 3. 三份原始件

| 件 | 内容 | 要点 |
|---|---|---|
| `fd-readlink-targets.tsv`（624 行） | 每个 (tid, fd) 的 readlinkat 计数 + 首/末 Δt + **fd 快照映射目标** | Thread-5（1035090）全表枚举 fd 0–462，重复 ~10 个 pass（357→3081 ms）；目标 = 自己的 jar/apk/memfd/socket/anon_inode，**无外部探测路径**；getprop shim（1035073/1035074）与 `_zygote` fd 69 无快照 ⇒ 标 `UNMAPPED(no-snapshot)`（诚实边界：fd→路径是 t+0.5 活体快照假设，r24 §5b 同口径） |
| `ptrace-child.txt`（53 行） | run4 `41-ident-run4.txt` 原文摘录 | ptrace target `pid=0x2a66`=ns 10854 = host **1041465**，`PPid: 1041450`（主进程）、cmdline 同包名 ⇒ **自瞄子进程归属实证**（PTRACE_ATTACH 0x10 + 2×CONT 0x7） |
| `inotify-watch.txt`（1 行） | run3 trace 切片原文行 | `sys_inotify_add_watch(fd: 0x4d, pathname: "…/.sealing_reports/com…", mask: 0xfff)` ⇒ watch 的是**自己的取证目录** |

## 4. `.hkr` 原件与时间轴对齐（本轮取回，6 份）

`hkr-2026-12-05PM1{23726,23908,24238,24249.so,24605,24753}.hkr`（全部 = Root_Detection **1** / ErrCode **20059** / `Kill Process` 文案）：

| 文件（GMT 命名） | hackTime (ms) |
|---|---|
| 123726 | **87** |
| 123908 | **89** |
| 124238 | **49** |
| 124249（.so.hkr，无 hackTime 字段） | — |
| 124605 | **81** |
| 124753（20:47:53 CST = r24 run5 launch 同秒） | **47** |

- **本轮读数 47–89 ms**，与派工单给的 81–132 ms 历史区间同量级但**下探到 47** ⇒ 判定窗 ≈ launch 后 0.05–0.1 s 级；150 ms 阈值仍然覆盖。
- 时间轴对齐：in-window 通道段（+1～+94 ms）正落在 hackTime 读数带内；out-of-window 段（+257 ms 起）在判定之后（对照 kill ≈ 判定后 3.1 s，r24 §2）。

## 5. 阴性对照（neg.tsv）

同窗同 filter 的无关进程 **phoc**（桌面合成器，run3 pid 1734）：**hits 0**（1 709 行 / 19 种 syscall，静态清单通道全 0）——
引用 r24 §6 原始读数（本轮零设备采集不重复上机，已如实登记在 neg.tsv `reason` 列）。

## 6. 边界声明（不得当判据用）

1. **通道命中 ≠ 判据，不给「哪条触发 20059」的结论。** in-window 只说明「判定窗内这些 syscall 真实发生过」，
   不说明「其中哪条是判定依据」；AppSealing 判定逻辑运行时解密，静态清单只给了通道名。
2. maps fd 复读 1181 次为 undecided（无时间戳原件）；补齐需新采集（sys_exit 面 + 小缓冲），**需要父代理裁决是否投入**。
3. fd→路径映射依赖 t+0.5 活体快照（fd 未被复用的假设），shim/_zygote 部分 fd 无快照已标 UNMAPPED。
4. ptrace 目标 = 自己的 fork-only 子进程（自瞄看门狗），**无证据**表明它参与 20059 判定；要判需改 vendor 侧行为（超只读硬线）。
5. 阴性对照沿用 r24 的 phoc（未换新对照进程）；如父代理要求「本轮新对照」，需新采集窗口。

## 7. 件索引与复现

| 件 | 内容 |
|---|---|
| `channels.tsv` | 14 行判决矩阵（表头 `channel syscall count target verdict`） |
| `analyze-r26.py` | 分析器（从 r24 切片重算全部读数） |
| `fd-readlink-targets.tsv` / `ptrace-child.txt` / `inotify-watch.txt` | 三份原始件 |
| `hkr-*.hkr` ×6 | 本轮取回的 `.sealing_reports` 原件 |
| `neg.tsv` | 阴性对照（phoc，hits 0） |
| `device-session-r26.log` | 两笔锁窗 + 只读命令记录 |

复现（全部仓内可跑，无设备依赖）：

```sh
cd /home/xuqianhui/y700-elden
python3 out/limbus-r26-20261205/analyze-r26.py     # 重算 channels.tsv / fd-readlink-targets.tsv
column -t out/limbus-r26-20261205/channels.tsv
awk -F'\t' 'NR>1{c[$NF]++}END{for(k in c)print k,c[k]}' out/limbus-r26-20261205/channels.tsv
```
