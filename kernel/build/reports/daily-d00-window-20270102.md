# H09：新 D00 生产窗口和独立撤销候选（2027-01-02）

**[写者第二次查槽](#进入写者后第二次查槽)失败仍会尝试建目录，仅补丁副本拒收；[失联时写者仍在 1/1](#双锁可取时写者仍在)、[写入回执 9/9](#写入回执必须逐字节确认)、[本机退场 5/5](#本机传输退场与双锁复核)、隔离回归 41/41，分别计数。** 独立撤销 3 次完整读回、15 次保留隔离。真实设备、真实租约、候选启动及部署均 0 次。 [D00](../drafts/vk214-daily-acceptance.md#d00-生产基线与恢复预演) 新批 **0/4，未上机、未部署**。父审只收离线实现，不是设备窗口、签收或启动许可。原卡 `t-20270102-d8eecf` 仍只登记，不据此派 D01/D02。

## 首要判据：failed 先拦截，如何认领本轮条件

[原 guard](artifacts/daily-elden-20261231T090126Z/H09/guard.sh.txt#L5)只认 critical；重新执行旧 probe 或只比生产 UTS 都不能证明可以删除。[新窗口](../scripts/launch-daily-d00.py#L665)把**身份落盘**和**健康门**分开，只交出两种可核验状态：

1. **pre**：生产清点完成，设备端肯定回答 staged，上传目录和 probe 已清理，仍是出发 boot，未开始重启。若这时信号或 failed 拦截，独立进程只能在这个 boot 撤销；不补发重启。
2. **post**：普通重启只发一次。180 秒内看到新 boot_id，再由 who 和独立 SSH 核生产、且两次 boot_id 一致，先保存 post.tsv，再查 settle 和 failed。因此即使健康门拦截、没进入 guard，仍有明确的**返程** boot 可比。没拿到完整新身份、摘要漂移、已尝试 remove 或没有末尾回执，都不给自动重入路径。

[独立入口](../scripts/launch-daily-d00.py#L738)不是原进程里的重试。新进程要显式提供原 review 与私有 handoff.json 摘要；它们是复核锚，**不是签名或自授权**。重新核前置、别名和 TAB 后，必须只有原 critical 的 recovery 记录；进入 recover 后只允许这条记录和新的前台持有者。[锁核验](../scripts/launch-daily-d00.py#L254)比调度器父进程、原 owner/id/pid、原记录的设备号/inode/摘要、序列摘要、主机 boot，以及从库解析的同一桥锁 inode；另核当前父进程的真实独占 pin 和 fd 9。原 40 例的独立撤销以原 critical 的 flock 已释放为前提；复用的是**同一隔离记录与桥锁对象**，不是假造原持锁标志。[原版控制器超时反例](#原版控制器的前台退出不等于传输退场)表明只看前台退出不能确认这一点。锁忙即退，不强解锁。

[交接读回](../scripts/launch-daily-d00.py#L623)核首错非零、清理码 0、事件摘要与末行、pre/本次身份摘要、stage 和 probe 撤销回执及本机 seal。原工作窗 2700 秒，常规工作最多 2100 秒，发普通重启前工作余量须大于 600 秒；恢复沿用原起点，取主机 CLOCK_BOOTTIME 与墙钟两者耗时的较大者，并受原 UNTIL 限制，独立进入须余 300 秒以上，调用 remove 前余 180 秒以上。60 分钟 TTL 不给恢复续时。

- 先核同机同 boot、生产后缀、active=b、cmdline 的唯一目标和槽、根设备、boot_b、GRUB、完整 cmdline 摘要，再读已装 .window 的摘要。**先比标记，后上传**。只有新建私有目录的四件上传；[设备端](../scripts/d00-sensor.sh)再次核身份、原服务与启动程序、ready 和 condition 字节、目录属主/模式、精确两项、单链接和标记逐字相等。无标记、外来文件、缺件不作“已清理”。只撤销这两件和 seal，daemon-reload，不启动或停止服务。
- [撤销后](../scripts/launch-daily-d00.py#L566)核原 PID、监听 1、节点权限、重启 0、蓝牙上电、两个路径/DropInPaths/ExecCondition 消失；返程另核 journal 的单次等待 0–90 秒、无拒绝。夹具 PASS 外还要求所有屏态行只有 Off 和 4 且二者齐全，复核身份、供电、空闲、failed=0 和锁，退出再核 free=1。撤销成功不改原错、不出基线。没有完成回执时不把删文件当成功，保留隔离和私有现场，不猜测另一个 boot，不自动二次撤销。

## 与旧入口的差异及备料接口

- [外层](../scripts/launch-daily-d00.py#L793)只认 D00。宿主仅有本地检查；启动和恢复路径限定在测试命名空间、专用挂载、PATH 与合成目标，**没有实机开关**。不修改原有离线保护、旧 RUN 或历史签收；未做历史重建。新批按 [H09 与真机共约](../drafts/vk214-daily-acceptance.md#真机共约)在父会话复核时重新备料，不拿历史复核表、产物或本测试生成物启动。
- RUN 形如 elden-YYYYMMDDTHHMMSSZ，排除 2026 年旧批与未来名；约定 A=kernel/build/reports/artifacts/daily-$RUN，O=device/out/daily-$RUN，E=A/D00，W=O/D00。E 初始为空，W 只含下述五件。父会话另备 review.tsv，每行键 TAB 值，[精确字段](../scripts/launch-daily-d00.py#L201)包括 RUN、TASK、TARGET、TAB、IDLE、RECOVERY、SCOPE、FROM、UNTIL、PROBE_TIMEOUT、LEDGER/INPUTS/GUARDS/WINDOW 四个 SHA256。只读且命令行传入整表摘要，拒绝重复、漂移或已有尝试。外层和持锁子进程各核一次，关键动作前再核清单。
- [窗壳](../scripts/d00-window.sh)逐字放 O/H09/window.sh，exec 保留调度器父子关系。[探针](../scripts/d00-probe.sh)和 [sensor](../scripts/d00-sensor.sh)逐字放 W/probe.sh、W/sensor.sh；W/frame.sh 只认 [frame 原文](artifacts/daily-elden-20261231T080901Z/D00/diagnosis/frame.sh.txt)的摘要。W/guards.sha256 精确 4 件：新 Python 入口（含主机 guard）、W/sensor.sh、发行版 ready 与 condition。A/H09/inputs.sha256 精确 23 件，含上述四件、guards 清单、窗壳、探针、frame、编排器/计划、runtime 与共享消费端；[路径集合](../scripts/launch-daily-d00.py#L105)以仓根相对名、摘要后两空格，不接受软链或多余项。测试清单含桩，不可复用；下文传输专项单独只读挂入控制器和两库。
- [前置](../scripts/launch-daily-d00.py#L124)：用现行编排器复核签收 DAG 与 D00 ready。H00/H09/B01/B02/Q01 的 result.md 须有本批名、满分首行和明确摘要锚：依次是 source；window 与 inputs；identity；identity、modules、audit；identity 与 matrix。核 BASE、H00 两份 initrd、B01 七件摘要和 cmdline；遍历模块包，逐件核唯一安全路径、vermagic、数量和 B02 清单，复核零缺口镜像、10 行 Q01 的同包身份、主计数与逐臂独立串口日志摘要。这里不复做 B02 解包、依赖闭包或 QEMU，不靠计数证明 NEG 根因、bootconfig 尾部和 kdump，原始证据仍由父会话审。
- [探针顺序](../scripts/launch-daily-d00.py#L497)：wake → quick → run → stage → restore → 一次普通回生产 → remove → 熄屏。仅生产，既不进 bootloader 也不部署模块。记录 quick 全十项状态，六项必测不许 SKIP；只读清点含 SCMI/蓝牙、Adreno、声卡、用户态和外设。只有正常且确认释放才出 baseline.tsv、window-baseline.tsv 和私有 target.sha256。私有目录保留逐命令 stdout/stderr、事件、摘要、标记、隔离和交接数据，不提交实际机器标识。

## 离线复跑与边界

仓根运行 [黑盒测试](../scripts/test-daily-d00.py)，依赖本机 Python 3、支持非特权 user namespace 的 bwrap、GNU 工具、Bash 和 POSIX sh。每例独立根、设备目录、网络、HOME 和 /tmp；只读挂入白名单程序和材料，无真实设备客户端或调度器。不支持隔离就停。

```bash
python3 -IB kernel/build/scripts/test-daily-d00.py normal recover pre-recover signal-staged
python3 -IB kernel/build/scripts/test-daily-d00.py
bash -n kernel/build/scripts/d00-window.sh && bash -n kernel/build/scripts/d00-probe.sh
dash -n kernel/build/scripts/d00-sensor.sh && shellcheck kernel/build/scripts/d00-*.sh
```

[原 40 例结果](artifacts/daily-d00-window-20270102/cases.tsv)按用例名对账，后增的交接回执漂移单列；首列后两个码分别是启动入口和独立入口，短横线表示没调用。residue 指仍装有临时条件，不含上传目录。正常 1、租约前拒绝 16、仅 critical 异常 6、独立恢复路径 17；最终 20 例保留隔离，只有正常一例生成基线。普通重启为模拟，18 次；禁用动作 0。重点反例：

| 注入 | 实际结果 |
|---|---|
| 失效 review、旧 RUN/轮次、镜像错、模块 UTS 错、B02/Q01 混包、已签报告漂移或分母不满、probe 或 guards 不符、离线门 | 均 65，未申请模拟租约 |
| [Q01 日志](../pitfalls/sessions/982-d00-q01-log.md)缺件、摘要漂移、同内容软链、两臂共用 inode | 均 65，未申请模拟租约 |
| active=a；quick 37 且 probe 清理 76；quick 收 TERM | 分别 65、37（另记 76）、143；均 0 重启 |
| 条件写完但 stage 回执前 TERM；返程 GRUB 漂移；remove 后回执丢失 | 143、65、255；均无交接许可。最后一例文件已不在仍保留隔离 |
| stage 与 restore 已确认后、普通重启前 failed 或 TERM；普通重启后 failed 拦截 | 65/0、143/0、65/0，分别在 pre、pre、post 撤销，独立进程重启 0 次。故障首码保留 |
| 换机、换 boot、换桥锁或原 pin、缺 fd 9、事件或两端标记变更、余时或 TTL 不足、锁忙 | 不上传、不删、不调屏；忙 3，其余 65；原隔离仍在 |
| 外来文件、failed 持续、夹具报 PASS 但 Off/0 | 均 65，第一例设备脚本拒删；后两例虽已删仍不释放 |

[实际 argv 与读回](artifacts/daily-d00-window-20270102/argv.txt)记录正常 76、独立恢复样例合计 78 条入口/调度 run/设备桩调用；order 是行号序列，去重保留参数边界，临时名和变化摘要代以占位符，不含调度器的 serial/status 查询。两例合成返程均为新 boot，摘要相同、条件消失、PID 不变、等待 2 秒、failed=0、Off/4。桩只分发白名单命令，不 eval SSH 字符串；实际运行新外层、窗壳、主机探针、原样 POSIX sensor 和临时文件安装/撤销，真实 flock 只在隔离根内。调度记录、制品、设备控制、服务与读数是合成输入；未执行 frame、runtime、清点内层、真实 quick 或熄屏夹具。真机服务、传输时限、实际设备/调度器配合和物理恢复均未证实。

最初正常样例在 stage 返回 1：head 桩混淆读取 boot_id 和通过管道读槽，按参数分开。随后缺 fd 9 的反例隔离正确但返回 70，已收紧到显式拒绝 65；持锁续查按剩余预算而非每次重算完整 45 分钟。

## 原版控制器的前台退出不等于传输退场

**历史反例 `ae368990bc`：3 例符合预期，1 例退出仍持双锁。** [stage-timeout](artifacts/daily-d00-window-20270102/transport.txt#L92-L95) 中，`sensor` 已写完，桩把 `staged` 回执推迟 75 秒，不伪造超时码。外层实等 60 秒后进入 TERM/KILL 清理分支，`017-stage` 从 start 到 end **61.002 秒**，首错 124、清理 65。整个启动入口返回后、销毁隔离根之前，前台会话首进程已消失，**底层 ssh 桩仍在另一进程组并持有同一 fd 9，重新打开原 pin 和桥锁非阻塞取独占锁，2/2 忙**。这是本机进程和真实 flock 的反例，不是设备失联实测。没有测锁何时最终释放。

当时的限时实现给每次调用新建 session，只向直接子进程所在进程组发信号并等待直接子进程。[原版 ssh 分支](../../../device/scripts/device-ctl#L904-L913)又经本机 `timeout -k 5 90`，其下的桩进程组号与 session ID 不同。**首错和隔离保住了，但不能从 rc=124、调度桩的 recovery 行或直接子进程已退出推断传输已停。** 当时窗口外独立试锁后即停，未改共享工具或离线门。后续的[本机退场实读](#本机传输退场与双锁复核)不代表远端写入与回执，不能因此补发、强解锁或直接撤销。

| 隔离场景 | 底层 ssh / scp、put 成功回执 | 首错 / 清理、退出时实读 |
|---|---|---|
| [正常](artifacts/daily-d00-window-20270102/transport.txt#L81-L83) | 136 / 11，11 份 | 0 / 0。14 次 who 与独立身份核对；stage、模拟普通重启、remove 各一次。新 boot、摘要不变、条件和上传目录消失、PID 不变、Off/4、free=1。 |
| [land-lost](artifacts/daily-d00-window-20270102/transport.txt#L84-L87) | 60 / 7，6 份 | `014-put` 1 / 0。condition 已改名、模式 600、临时名已无，落位回复改为 255；ctl 转为 1，未读末次 SHA 或执行 stage。重新核同机后清空两处上传。**ctl 错误文案说临时名留下，不是残留实读。** |
| [stage-lost](artifacts/daily-d00-window-20270102/transport.txt#L88-L91) | 56 / 7，7 份 | `017-stage` 255 / 65。写入后丢弃 `staged`，只清 probe；保留 guard 四件、已装 helper、condition 和 `.window`，逐件比字节。pin 和桥锁试取均不忙。 |
| [stage-timeout](artifacts/daily-d00-window-20270102/transport.txt#L92-L95) | 56 / 7，7 份 | `017-stage` 124 / 65。文件同上一行，但两锁仍忙。测试入口因此返回 1，不能记作 4/4。 |

后三例都是 **0 重启、0 重发、0 交接票、0 基线**，调度桩保留 1 条隔离记录、free=0。首错是窗口实际收到的调用码，清理码 65 指拒绝清除可能仍在用的上传，不是第二次 stage。所有残留与锁只在各自 bwrap 根内观察；沙箱退出会销毁现场，不代表窗口完成了清理或收到迟到回执。

### 历史核数

[旧版脱敏 stdout](artifacts/daily-d00-window-20270102/transport.txt)取当时无参四例一次，末条 summary 后报 `controller returned with live transport or lock`。本机 bwrap 0.11.1、系统 Python 3.14、`timeout` 为 uutils 0.10.0；耗时不要求逐字相同。共用[非特权隔离](../scripts/test-daily-d00.py#L526-L546)，只挂系统多架构库、Python 标准库、加载器、必要命令和白名单材料，不挂整个 `/usr/lib`（内有 platform-tools）；无真实客户端、网络出口、设备、租约或宿主 HOME。原 40 例仍用 ctl 桩，抽核 9 例（正常、recover、首错、槽 a、离线门和 #982 四例）结果行吻合，80 行 argv 与读回不变，不累加。

- [三件 SHA 和 who](artifacts/daily-d00-window-20270102/transport.txt#L1-L11)：`device-ctl`、`lib-device-lock.sh`、`lib-ssh.sh` 原件直接只读挂在调用路径，未包装。底层逐次从隔离 `/proc` 读 Bash 和 timeout argv，核实后者的子命令、选项、合成 `root@fixture`、同一 serial、前台 pin 与桥锁 fd 9 的独占 flock；who 自身不取新锁，依赖继承。每次 who 四条 8 秒请求，另查生产身份。`order` 引用去重编号，`<OPTS>` 展开为实采核对过的选项，临时目录和随机 seal 摘要替换，`null` 是截止无回执，不是返回 0。
- [一件上传的四步](artifacts/daily-d00-window-20270102/transport.txt#L16-L19)：实跑本机 ctl 的非空、尺寸、本地 SHA、[put 分支](../../../device/scripts/device-ctl#L1126-L1155)和回执；`scp -q` 至 `.dctl-new`、`ssh -n` 读临时 SHA、同次 `chmod 600 && mv -f`、再读终名 SHA，分别 60/15/20/15 秒，均 `-k 5`。**不是可用 110 秒**：[外层单次 guard put 和 stage](../scripts/launch-daily-d00.py#L442-L460)各最多 60 秒且受窗口余时限制；probe 内上传共用 wake 120 秒或 run 200 秒，read 命令内层 180 秒。未验证真实链路能在时限内完成。
- [适配器](../scripts/test-daily-d00-transport.py#L66-L169)只接白名单，不 eval 远端串。复制、改模式、同目录替换、两次读文件摘要均在隔离文件系统；只用构造并核对过的 argv 运行原样 POSIX sensor。普通重启仅变更合成 boot 标记。制品、调度器、服务、quick、屏幕及清点读数仍为桩，不能证明真机传输、基线或恢复。预检时一次检索正则和一次 shell 引号错误均未执行目标检查；修正后最小隔离核验为 0。

## 本机传输退场与双锁复核

**原版控制器 5/5，原 40/40 对照不变。** [两次迟发](artifacts/daily-d00-window-20270102/transport-exit.txt#L10-L11)都实际运行 sensor、写完再等 75 秒才会回执；内层仍是 `timeout -k 5 90`。观察者实读 ssh 桩与 Bash 同会话、不同进程组，且 ssh 桩持原 pin 和桥锁 fd 9。下表只取末版每例一次，**不是远端恢复**。

| 场景 | 首错 / 清理 | stage 耗时；桩开始迟发至锁实读 | 入口退出后、隔离销毁前 |
|---|---|---|---|
| stage-timeout | 124 / 65 | 60.011 s；60.508 s | 额外进程 0，原两锁同取 2/2 |
| stage-term | 143 / 65 | 0.625 s；1.075 s | 同上。观察者只向持锁窗口发 TERM，桩忽略 TERM |
| [stage-lost](artifacts/daily-d00-window-20270102/transport-exit.txt#L12) | 255 / 65 | 丢回执 | 同上 |
| [land-lost](artifacts/daily-d00-window-20270102/transport-exit.txt#L13) | 1 / 0 | 未到 stage，7 次上传中 6 份回执 | 同上，上传目录无残留，保留隔离 |
| [ok](artifacts/daily-d00-window-20270102/transport-exit.txt#L14) | 0 / 0 | 11 份回执，stage、模拟普通重启、remove 各一次 | 同上，另核 free=1、唯一基线 |

前三例各 63 条底层调用、7 份上传回执、1 次 stage；只清 probe，逐件比对 **4 件 guard 上传**及已装 helper、condition、.window，仍保留隔离。四个异常例都无重发、重启、交接票或基线。[退场断言](../scripts/test-daily-d00-transport.py#L215-L253)不读调度状态作判据：独立 guest 父进程先确认私有 PID 空间只有 init 和自己；运行中独立打开两把锁，非阻塞取独占均忙。外层退出马上枚举整个私有 /proc（含僵尸），在同两份打开的文件上同时取得独占，核原设备号与 inode。失败例原 pin 仍在；正常例仅调度桩按原逻辑移除名字，观察者仍在原 inode 上试锁。没有删锁、主动解锁或靠等桩自行退出判定。

### 限定到本次后代

- 只在离线门后的 [--held 专用进程](../scripts/launch-daily-d00.py#L704-L710)设 Linux 子收割器，不在调度器、外层或宿主通用工具里设。[每次调用](../scripts/launch-daily-d00.py#L345-L387)前核单线程、SIGCHLD 默认、没有其他子进程，串行只起一条命令。INT/HUP/TERM 在创建和回收期间先记下，等待时每至多 10 ms 查一次；保留原 probe 清理时的延后处理。即使首进程返回 settle 可接受的 1 或 return-id 可接受的 255，也不能盖过中断或残留进程。
- [回收循环](../scripts/launch-daily-d00.py#L302-L342)只查自己的直接子进程，父进程退出后内核把各组的孤儿交给此窗口。按 pidfd 用 waitid 核亲子关系，再向同一 pidfd 发 TERM、必要时 KILL，逐层收割。子列表可能瞬时漏项，**只有 waitid 返回 ECHILD 才确认退场**；首进程成功但留后代也不放行。不能确认时阻断后续调用和交接，不按 PID、组号或命令名扫杀。
- 仍取原起点、工作 2100 秒、总计 2700 秒和 UNTIL 较紧者。原超时分支 1 秒等待改为 TERM、升级和收割**共用最多 1 秒**，从窗口剩余时间里预留；单次工作取原上限与余时减 1 秒的较小者，按两种时钟复核，不给命令加时。实测仅覆盖本机这套 Linux /proc、子收割器、pidfd、信号和控制器；未覆盖不可中断内核等待、窗口遭 KILL、真实调度器转发或真实 SSH 中断。

### 本轮命令与对账

仓根，三条依次返回 0。先用原隔离核宿主与 guest 的 PID、网络、用户和挂载命名空间不同，核无客户端、三件只读且摘要同历史。一次辅助源码检索正则转义错误未执行目标，改用分开的表达式；未重跑旧批。

```bash
python3 -IB kernel/build/scripts/test-daily-d00-transport.py stage-timeout
python3 -IB kernel/build/scripts/test-daily-d00-transport.py stage-term stage-lost land-lost ok
python3 -IB kernel/build/scripts/test-daily-d00.py
```

[新附件](artifacts/daily-d00-window-20270102/transport-exit.txt)保留输入摘要、5 行 summary 与核数，未覆盖旧件。按每次输出各自的 order 展开编号，四个原场景与 [95 行原件](artifacts/daily-d00-window-20270102/transport.txt)的逐次 argv、回复、控制器 put 回执和首份 who 一致；新增 TERM 例相对超时仅换迟发注记。trace 取 `json.dumps([展开的条目列表, put回执列表, 首份who字符串], separators=(',', ':'))` 的 SHA-256，沿用输出中的选项占位符。初版也通过两组对照；静审发现上述可接受的非零码可能掩盖信号，收紧判定后按末版摘要全测，不累加。原 40 例逐行按用例名对账；矩阵摘要去表头后按整行排序、每行含 LF；正常和独立撤销的 80 行去掉 `TRACE ` 前缀后与原件逐字一致。两套分母不合计。

## 写入回执必须逐字节确认

**[原版控制器专项](artifacts/daily-d00-window-20270102/receipts.txt) 9/9：正常 1、坏回执拒收 8。** 另验交接文件换行漂移 1/1。仅测试隔离根，未接真实 SSH 或设备。执行卡 `t-20270102-1d45a2` 在首报后中断（事件 9691）；核唯一写者退出、两份测试文件稳定后保留 blocked，不重派。父会话审查并接续这两件，以下均为父会话独立执行，不把未交付卡改判通过。

**旧版反例。** 入口 `16867eb2…` 加[测试适配器](../scripts/test-d00-receipt.py#L45-L57)，实跑原 POSIX sensor，先读回实际文件和本轮标记、确认标准输出及命令码 0，只改变交给控制器的字节。三次检查器均返回 1（`receipt verdict`），窗口本身表现不同：

| 注入 | 旧首错 / 清理 | 隔离销毁前观察 |
|---|---|---|
| stage-empty（0 B） | 65 / 0 | 已装条件仍在，却删除了 stage 四件并调用熄屏夹具；未重启，仍隔离。 |
| stage-crlf（末尾 0d 0a） | 0 / 0 | 实收 8 B 被读为 7 个字符，误放行一次模拟重启、remove、熄屏和三件基线输出，free=1。 |
| remove-cut（少末尾 0a） | 65 / 0 | 此前模拟重启一次，条件已撤销；删除 remove 四件并调屏，仍隔离。 |

[入口](../scripts/launch-daily-d00.py#L537-L562)改为仅对这两次写读取原始字节，严格匹配 `staged\n` 或 `removed <正十进制 PID>\n` 后才清除 pending。正常 readback 仍另核 PID。命令失败保留原码；无确切回执不清本次 guard 目录、不调屏、不发交接票。不依据桩的旁路读数决定恢复。[踩坑 #986](../pitfalls/sessions/986-d00-guard-receipt.md)。

- [stage 4/4](artifacts/daily-d00-window-20270102/receipts.txt#L2-L5)：空、缺末 LF、尾加 NUL、CRLF，首错和清理均 65。仅核身份、撤独立 probe；原四件及已装条件、.window 保留，0 重启。
- [remove 4/4](artifacts/daily-d00-window-20270102/receipts.txt#L6-L9)：同四种，均 65/65。之前已核一次返程、一次标记，sensor 已删除条件和标记；本次上传四件仍在，之后设备命令 0 条。两组均保留隔离，未重发、未出基线。清理 65 表示拒绝清理，不是又执行了一次 sensor。
- [正常 1/1](artifacts/daily-d00-window-20270102/receipts.txt#L1) 两次有效回执，清理、恢复、基线和释放均核对。另在[原隔离回归](../scripts/test-daily-d00.py#L455-L474)将已确认的 stage.txt 从 LF 改成 CRLF：独立入口以 `not a clean handoff` 拒收，65/65，恢复阶段未调用控制器，原隔离仍在。这里两个 65 是首次入口和独立入口，非首错与清理。

仓根非特权运行，旧附件不变。末版入口 `fe365c08…`，逐行比较专项输出与附件；原矩阵新增 `receipt-drift` 后 41/41（原 40 行按名相同，80 行 TRACE 逐字一致）。原退场专项 5/5，展开后五份摘要均与 [transport-exit](artifacts/daily-d00-window-20270102/transport-exit.txt#L16-L20) 相同，超时与 TERM 分别 60.011、0.622 秒，原双锁均可取；信号交界普通、优化各 8/8。各组不相加。

```bash
set -eo pipefail
s=kernel/build/scripts
python3 -IB "$s/test-d00-receipt.py" | cmp - kernel/build/reports/artifacts/daily-d00-window-20270102/receipts.txt
python3 -IB "$s/test-daily-d00.py"
python3 -IB "$s/test-daily-d00-transport.py"
for flag in -IB -IOB; do python3 "$flag" "$s/test-d00-interrupt.py"; done
```

## 双锁可取时写者仍在

**1 次 stage，入口退出时只落位 1/3 件，原双锁同时可取 2/2；同一写者随后写到 3/3。** [旧 stage-lost](artifacts/daily-d00-window-20270102/transport.txt#L88-L91) 在 sensor 写完后才丢回执。本次在写完本轮标记、尚未安装 helper 时断开桩。两者控制端都收到 0 B、首错 255、清理 65，不能据此分辨部分落位和写完，更不能认定恢复。

[单窗测试](../scripts/test-d00-inflight.py#L215)仅用 Linux 非特权 bwrap。原输入 17/17 与 `9496dc8ece` 的 Git blob 逐字相同；[摘要](artifacts/daily-d00-window-20270102/inflight.txt#L1)列新测试及七件关键输入。沿用原白名单挂载，实核 PID、网络、用户和挂载命名空间与宿主不同，控制器三件只读。只用合成目标，未接真实客户端、租约或设备。观察者直接持有入口和另起会话的写者，后者不在窗口的子收割树内。观察者和 SSH 桩核命令、目标、控制器父链和持锁，通过私有 FIFO 交请求；观察者按合成身份和 seal 摘要重建固定 argv，不执行传来的命令串。实跑上传的[原样 POSIX sensor](../scripts/d00-sensor.sh)，核 pre 的 boot_id、UTS、槽 b、根、cmdline、boot_b 和 GRUB。只有写者的 PATH 前加[记录桩](../scripts/test-d00-inflight.py#L72)：实调原服务桩、ps 桩和系统 install，分别记录成功返回。

| 同一轮的顺序 | 隔离销毁前的实读 |
|---|---|
| [断联前](artifacts/daily-d00-window-20270102/inflight.txt#L2) | seal 安装已返回，第二次 install 在执行 `-m 755 ready` 前握手，核 sh 与子进程 argv、父链、会话及等待 FIFO。双锁均忙，写者两进程持有这两锁的 fd 共 0。仅有同轮 `.window` 0600，无 helper 和 condition。服务桩依次查 User、enabled、DropInPaths、ExecCondition、active，另查一次 ps，尚未 reload。此时才让 SSH 桩退出 255。 |
| [等待入口退出，仍不放行写者](artifacts/daily-d00-window-20270102/inflight.txt#L3-L4) | 私有 /proc 除 init 和观察者只余原 sh 和 install 桩，控制端残留 0。先前忙的两个原 inode 在同两份观察 fd 上可同时独占。写者仍无锁、无输出，文件和调用记录未变。窗口 `017-stage` 首错 255，清理 65 是拒清 guard。仅允许 who 四查、同机身份、probe 自查 boot 和清其临时目录，实核目录消失。 |
| [放行原写者并等待](artifacts/daily-d00-window-20270102/inflight.txt#L5) | 写者退出 0，观察者独收 `staged\n` 七字节，额外进程 0。窗口没有收到这份输出。 |
| [另读文件和调用记录](artifacts/daily-d00-window-20270102/inflight.txt#L6) | 标记原 inode、字节不变，多出 helper 0755 和 condition 0644。两次 install 后，服务桩 daemon-reload 一次，再查 DropInPaths 和 ExecCondition。此为写完，不是撤销，也不验证真实服务生效。 |

三次取样均核 guard、drop-in 目录 0700，上传 seal、sensor、ready、condition 四件各 0600；逐件比字节、属主、模式、普通文件单链接及目录精确集合。放行前和写者退出后各核原 critical 隔离 1、free=0。失联后重发、remove、交接、调屏、重启、基线均 0；失联前的 wake 只是探针桩。[控制侧对账](../scripts/test-d00-inflight.py#L166)按旧附件 order 展开，逐条只取前四栏（去观察注记），沿用选项、临时名和 seal 摘要占位；与 7 份 put 回执及首份 who 按原紧凑 JSON 算 SHA-256，均为 `703b9c5f…`。63 条中仅第 56 条是 stage。旧件只读，不重跑、不并入分母。

仓根执行（本次脚本 rc=0）。同步靠 FIFO、进程等待和读回，不按睡眠猜状态；超时只判失败。隔离或身份不符、边界不明、原锁或进程集合不符、回执或文件不符、调用越界均否决。此例只证明在给定握手下本机退场可以早于模拟对端写完，不代表真实掉线将继续写或写到哪一步。无回执保留四件和隔离，不补发、不自动撤销；沙箱销毁不计恢复。原卡新 D00 **0/4，不派**。

```bash
set -o pipefail
python3 -IB kernel/build/scripts/test-d00-inflight.py | cmp - kernel/build/reports/artifacts/daily-d00-window-20270102/inflight.txt
```

## 对端写者互斥预检

**0 次 stage；原附件摘要 8/8，Git 逐件核对到 16/18。** 离线卡 `t-20270102-bc24b5` 仓根用 `python3 -IB -` 比对[旧附件首行](artifacts/daily-d00-window-20270102/inflight.txt#L1)后，另与 `e1f6959360` 比字节。[首错](artifacts/daily-d00-window-20270102/writer-fence-preflight.txt#L23)：一次性核对脚本把[绝对路径 TRANSPORT](../scripts/test-d00-inflight.py#L16-L18)直接传入 `git cat-file blob <提交>:<路径>`，Git 128、Python 1。第 17 件 transport 和第 18 件 inflight 未完成 Git 比对，不能判为源件缺失或漂移。按本卡停令未重试。未进入 bwrap，未生成互斥候选或测试，未改控制面。

该卡截至首错时独立判据均**未证实**：[原 sensor](../scripts/d00-sensor.sh#L48-L62) 首次变更是建目录，锁须更早取得，并由写子进程继承。迟到写者尚未取锁时，即便另开本轮 seal 能独占、实装为空，也不能判退场；只落标记时须实测同一 inode 忙；写完后还须独立在锁内核身份、标记、上传和实装集合、权限、服务桩结果，拒收对象或轮次漂移。上节的父进程等待不是这三项证据。任何读数均不替代[原始回执](../pitfalls/sessions/986-d00-guard-receipt.md)，不给删除、补发、撤销或解隔离许可。新 D00 0/4，不派。

## 同一标记上的写者互斥

**父审单独验 1 次隔离 stage，写入中取锁被拒，未起和写完都能取锁。** 执行卡 `bc24b5` 的失败保留，未重派。核 `7688910807` 三个文件和专用锁释放后，按仓根相对路径对照 `e1f6959360`：上列 16 项加 transport、inflight 2 项，共 **18/18** 同字节。[新测试](../scripts/test-d00-writer-fence.py#L152-L170)从只读挂载参数提取原件，统一转仓根相对路径，按路径排序，每行写摘要、两个空格、路径和 LF，核总摘要 `65a7049d…`，漂移即停。用原非特权 bwrap 的私有 PID、网络、用户和挂载空间，控制器三件只读，不运行控制器、SSH、调度器或租约。四件上传为合成标记、原 sensor 和原两份载荷，只有测试根内的写入。

[候选壳](../patches/d00-writer-fence/stage.sh)在调用原 sensor 前只读打开本轮 `seal`，fd 8 非阻塞独占，核设备号、inode、属主、模式、链接数和 sensor 摘要。原 sensor 核本轮标记摘要和模拟身份。夹具在首次 mkdir 和 8 次 systemctl 调用入口核 fd 8，另开同件试锁须得到指定忙码；在第二次 install 前的 FIFO 握手处实读 sensor 和 install 桩的 fd 8 均指向原对象。**不是**控制端的 pin 或 fd 9。每个[独立读者](../scripts/test-d00-writer-fence.py#L33-L69)都在新进程中重新打开 seal，不接收写者 PID、退出码、回执或夹具调用日志。

| [同一轮四个时点](artifacts/daily-d00-window-20270102/writer-fence.txt) | 独立判读与夹具对照 |
|---|---|
| 写进程已启动，尚未获准打开 seal | 取锁成功，模拟身份、四件和属性相符，实装为空，`empty-unknown`。迟到写者仍可进入，不能判退场。 |
| 夹具核只有 .window，尚未装 helper | 读者报 `busy`，不碰实装集合。夹具另核 1/3 及服务桩次序。 |
| 夹具放行并 wait 0，独收 7 B，额外进程 0 | 读者在原锁内核 7 项身份、上传 4 件、标记及两件实装、权限和两项服务属性，`installed-not-restored`。夹具另核 reload 1 次。 |
| 写者退出后，只换同字节、同模式的新 seal inode | 虽可取锁，读者报 `object-drift`；无额外服务操作。 |

这里只证协作写者的互斥，服务属性是文件驱动的桩，不能证明真实 systemd 任务退场、对端断链行为或恢复。真实协议还缺可信的本轮对象锚、阻止迟到写者进入的机制、对端独立终态和恢复读回；不能以空闲或文件齐全替代控制端确切回执。不接入控制面，不做 remove、重发、解隔离或新 RUN。D00 **0/4，不派**。

仓根 Linux、util-linux flock 2.41.3，本轮仅一次 stage；复跑时同样只比较脱敏结果，不并入上节分母：

```bash
set -eo pipefail
dash -n kernel/build/patches/d00-writer-fence/stage.sh
shellcheck -s sh kernel/build/patches/d00-writer-fence/stage.sh
python3 -IB kernel/build/scripts/test-d00-writer-fence.py | cmp - kernel/build/reports/artifacts/daily-d00-window-20270102/writer-fence.txt
```

## 同轮准入封闭草稿与首错

**新时序 0/2，漂移拒收未证实，0 次 stage。** 离线卡 `t-20270102-4dccd6` 在编辑[隔离草稿](../patches/d00-stage-admission/admission.sh)时停止，不是上节旧时序复跑，也不是 `bc24b5` 重试。[首错与摘要](artifacts/daily-d00-window-20270102/stage-admission.txt)：一次批量整理同时替换了注释和包含该注释的块，编辑器拒绝重叠的第 4、2 项，未应用这批修改。按停令未重试。仅回读此前草稿 `e1eb4301…`；未做语法检查、未写新测试、未运行候选，无协议复跑结果。

此前在仓根用 `python3 -IB -` 及 `git cat-file blob 017f98ed0d:<仓根相对路径>` 核 **21/21**：上节 18 件清单摘要、旧壳、旧测试与旧附件原字节相符。沿用原白名单加 flock，非特权 bwrap 只执行隔离探测，PID、网络、用户和挂载命名空间均不同于宿主，只有 init 和观察者，18 项只读，无真实客户端，rc=0。未运行旧 stage、控制器、调度器或租约。

草稿假定四件外另有可信且不重置的私有目录，预置记录绑定原 seal 与目录的设备号、inode、本轮摘要和模拟身份。拟在同一 fd 8 独占内核验，首次创建 `closed` 或 `claimed` 子目录作为单向提交点；只有本次取得 `claimed` 的写者直接继承锁执行原 sensor。该卡**未验证协议**；两种时序的独立试验另见下节。忙、状态不明、轮次或对象漂移均须拒收；四件和隔离须保留。无恢复、重发、删除、解隔离或新 RUN 许可，D00 **0/4，不派**。

## 轮值独立核封闭与写入顺序

**两种时序 2/2，原 sensor 只运行 1 次；另有身份查询失败却能封闭的反例。** 原卡 `t-20270102-4dccd6` 保留失败，不重派。轮值从仓根逐字核 `017f98ed0d` 的 21 件原输入和 `0a873d7e0e` 的草稿 `e1eb4301…`，另写[独立对照](../scripts/test-d00-stage-admission.py)，不改草稿就取得[原六行读数](artifacts/daily-d00-window-20270102/admission-review.txt)。两个非特权 bwrap 根独立；核 PID、网络、用户和挂载命名空间、白名单和只读控制器三件。每个参与者自行打开原 seal；观察者用管道、FIFO 和退出等待控制次序，服务与身份均为桩。不调用控制面。

| 时序 | 读回及反证 |
|---|---|
| 写进程已起，在打开 seal 前等待 | 独立读者看见开放态只给 66；另一进程持锁封闭并退出后才放行。迟到写者 77，sensor 0、服务写入 0、实装 0，独立读回 `closed-empty`。 |
| 写者在锁内先取得 claimed | 在第二次 install 前握手，只有标记 1/3；sensor 和子写者 fd 8 同指原 seal，封闭和独立读者各报忙 75，未改落位。放行后观察者独收 7 B，实装 3/3，reload 1 次，独立读回 `claimed-installed-not-restored`。 |

两根均核 4/4 上传字节、模式、属主、单链接和目录集合，grant 仍标隔离，决策目录未被替换。另换预期 boot 或在原件仍持锁时换成同字节新 seal，两根都拒收 65，销毁前额外进程 0。只证本轮协作协议，不证明真实对端、持久化或跨重启。不能靠对象号抵御 inode 复用，仍需可信的本轮锚，且不允许绕过协议的写者。未做撤销、恢复、交接、解隔离或新 RUN，D00 **0/4，不派**。

**独立否决项**：第三个全新隔离根仅把 `qbootctl -a` 桩改成输出正确槽位后退出 37，不发 stage。草稿的 `[ "$(...)" = … ]` 只取输出，判定沿用外层比较的 0。实际读数：

```text
qbootctl exit=37 expected-slot-output, close= 0 stdout= b'closed\n' stderr= b'' round= ['closed', 'grant'] sensor= False extra= 0
```

因此前两种时序不能证明身份查询异常时安全。这个模拟反例也不证明生产槽位或真实命令行为。

## 身份输出正确也要核命令码

[离线准入壳](../patches/d00-stage-admission/admission.sh)对单行文本单独核命令成功、值及末尾 LF；用于 stat、boot、UTS、槽和根源查询。摘要和服务属性仍走原检查。不是任意二进制回执校验。[新回归](../scripts/test-d00-stage-admission.py#L134)在独立根内只试一次 close：正确槽位输出后退出 37，[新结果](artifacts/daily-d00-window-20270102/admission-query-rc.txt)为 65、决策 0、sensor 0，保留原 grant 和四件。按上节一次性对照的原命令另核，stdout 为空、stderr 为 `round-drift`、目录只余 grant。两种先后各在另一新根检查，五行正文与 `d5a7c5551a` 原件逐字一致，不叠加分母。仓根复核：

```bash
set -euo pipefail
p=kernel/build/patches/d00-stage-admission/admission.sh
dash -n "$p"
shellcheck -s sh "$p"
env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 python3 -IB kernel/build/scripts/test-d00-stage-admission.py </dev/null |
    cmp - kernel/build/reports/artifacts/daily-d00-window-20270102/admission-query-rc.txt
```

[回执双向检查 #986](../pitfalls/sessions/986-d00-guard-receipt.md)只覆盖这个模拟准入点。原 [sensor](../scripts/d00-sensor.sh#L32-L38) 和[控制端身份查询](../scripts/launch-daily-d00.py#L389-L392)仍有管道截首行；前置成功不能证明后一次命令也成功。后续先审真实工具帧及各层错误传播、对象锚来源与服务读回；不能照搬桩的单行格式或仅凭本轮给出恢复许可。D00 0/4，不派。

## 进入写者后第二次查槽

**准入查询返回 0，sensor 再查返回 37：原件仍尝试建目录，补丁副本在此之前拒收 65。** 两次都输出 `Active slot: _b` 和 LF，只有第二次查询的退出码不同。命令经 `head -1` 后，POSIX sh 的管道状态只反映末项，再由 `[ … ]` 比较输出，`set -e` 不会替调用者验首项。[旧机读数](../../../device/reports/artifacts/pstore-guard-v2-20261226/post-production.remote.txt#L6-L8)可见该行，但不证明本批完整帧和退出码。以下没有访问设备。

`87fb3b6e9d` 的一次性最小反例：新隔离根、原 [sensor](../scripts/d00-sensor.sh#L34)，用 `sensor-exec` 记录区分前后两次查询。允许创建本轮 `claimed`，到首次尝试建服务目录时由 mkdir 桩截停，未安装。**97 是测试桩拦截，不是读槽失败码**。无回执，保留隔离。

```text
qbootctl ['0', '37'] sensor ['sensor stage'] first mkdir intercepted True rc 97 stdout 0 stderr 0 installed=0 extra=0
pre-mkdir ['systemctl show -p User --value elden-sensorspd.service', 'systemctl is-enabled elden-sensorspd.service', 'systemctl show -p DropInPaths --value elden-sensorspd.service', 'systemctl show -p ExecCondition --value elden-sensorspd.service', 'systemctl is-active elden-sensorspd.service', 'ps -eo comm']
```

[最小补丁](../patches/d00-stage-admission/sensor-slot.patch)只用于[私有副本对照](../scripts/test-d00-sensor-slot.py)，未应用到原脚本。核 18 项输入清单、夹具和准入壳，只换测试根内只读 sensor 的来源；先在私有副本零模糊正套，反套还原字节。两个全新隔离根各只尝试一次 stage，不重发。额外进程均为 0。[五行记录](artifacts/daily-d00-window-20270102/sensor-slot.txt)：

- 第二次输出正确但退出 37，stage 返回 65，服务和 ps 查询 0，尝试建立服务目录 0。
- 第二次返回 0，对照实读 5 条服务查询与 1 条 ps，尝试建目录 1 次，被同样的桩截停 97。不是成功安装对照。
- 两根均为 `claimed`、上传 4 件、实装 0。**没有实装不等于仍可写入或允许解隔离**。这不是对端恢复，亦未覆盖 remove、非桩槽位命令、控制端与探针的截行、其他工具错误或完整清单换件。仍缺这些证据、同批前置、真实退场和独立恢复。原件及其历史摘要不变，D00 0/4，不派。

仓根仅验补丁副本：

```bash
set -euo pipefail
git apply --check kernel/build/patches/d00-stage-admission/sensor-slot.patch
env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 python3 -IB kernel/build/scripts/test-d00-sensor-slot.py </dev/null |
    cmp - kernel/build/reports/artifacts/daily-d00-window-20270102/sensor-slot.txt
```

## 父审与缺项

初版 `616b4c56eb` 的 36 例中抽跑 12 例，正常和独立恢复的 80 行调用与读回逐字一致。补入 [Q01 日志拒收](../scripts/launch-daily-d00.py#L168-L186) 后全跑 40 例，逐行核矩阵及上述 80 行，分片、抽样均不累加。只读对照 [旧 Q01](artifacts/daily-elden-20261231T090126Z/Q01/matrix.tsv) 10/10 日志是不同的普通文件且摘要一致；[旧 B02](artifacts/daily-elden-20261231T090126Z/B02/modules.txt) 1522/1522 个包内模块路径、清单与 vermagic 的 UTS 相符。未重跑 QEMU，未把历史件移作新批输入。

父审 `ae368990bc`：核对只读挂载三件及 [95 行附件](artifacts/daily-d00-window-20270102/transport.txt)摘要，按 77 个去重条目展开 4 条调用序列，逐项对账 147/67/63/63 次调用和 11/6/7/7 份上传回执。`stage-lost` 与 `stage-timeout` 都留四件和条件，但后者在前台退出后两锁仍忙。该版只收反例，不计新设备样本。按[踩坑 #983](../pitfalls/sessions/983-d00-transport-lock.md)先证明本机传输退场，再单独核对远端状态，不能从父进程退出或锁释放推定恢复。

父审 `f9276adfc6`：按末版 `16867eb2…` 核 7 个输入摘要、5 条展开序列摘要和原矩阵。独立复跑超时与 TERM，stage 分别 60.011 / 0.623 秒，距迟发开始到试锁 60.565 / 1.173 秒，均在原 75 秒迟发前。两个窗口各 63 次调用、首错 124 / 143、清理 65；销毁隔离前额外进程 0，原锁均从忙转为可同时独占。另抽核正常、恢复、离线门、Q01 缺日志、三种信号和丢 remove 回执共 8 行，80 行 TRACE 逐字相符，不增加分母。

[退出码与信号交界](../scripts/test-d00-interrupt.py)单列：中间版 `724e60ef…` 在 `wait` 取到 1 或 255 后同步发 TERM，两个允许该值的调用仍继续。改为 `poll` 后只挂 `wait` 的试验没有触发注入，不计；现用例要求实际捕获一次非空退出码，在返回前同步发信号。仓根 `python3 -IB kernel/build/scripts/test-d00-interrupt.py` 与 `-IOB` 各 8/8：无信号保留 0、1、255、37；有 TERM 时前三项为 143，已失败的 37 仍为 37。只测私有 bwrap 内的真实子进程和等待函数，不证明外部调度器能转发信号。

父审 `e1f6959360`：17 件原输入与 `9496dc8ece` 逐件相同，核[六行附件](artifacts/daily-d00-window-20270102/inflight.txt)列出的 8 个摘要。由旧版 77 条去重记录独立重排出 63 次调用，第 56 次为唯一非零，去观察注记后的摘要与新例一致。按上节命令另起隔离根复核，输出与附件逐字相同；不增加样本。

本机退场和回执拒收均不证明远端已恢复。原卡 `t-20270102-d8eecf` **新批 0/4，仍不派**。新 RUN 仍缺实机入口、同批前置及独立恢复实证。须另审实际调度器与桥锁、设备传输和非桩探针，明确未收到 stage 或 remove 回执时如何保留隔离、核实残留；不得直接去掉离线门。回到[日用待测卡](../../../device/reports/experiments-review-20261224.md#日用核先审新执行器再测同一批10-张)核同批 B01 完整模块、B02、Q01 原始判据与单次窗口。
