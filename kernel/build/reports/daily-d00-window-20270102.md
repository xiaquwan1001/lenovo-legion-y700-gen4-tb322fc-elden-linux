# H09：新 D00 生产窗口和独立撤销候选（2027-01-02）

**原隔离回归 40/40；另测原版控制器，3 例符合预期，1 例超时后仍持双锁，未解。** 独立撤销 3 次完整读回、14 次保留隔离。真实设备、真实租约、候选启动及部署均 0 次。 [D00](../drafts/vk214-daily-acceptance.md#d00-生产基线与恢复预演) 新批 **0/4，未上机、未部署**。父审只收离线实现，不是设备窗口、签收或启动许可。原卡 `t-20270102-d8eecf` 仍只登记，不据此派 D01/D02。

## 首要判据：failed 先拦截，如何认领本轮条件

[原 guard](artifacts/daily-elden-20261231T090126Z/H09/guard.sh.txt#L5)只认 critical；重新执行旧 probe 或只比生产 UTS 都不能证明可以删除。[新窗口](../scripts/launch-daily-d00.py#L598)把**身份落盘**和**健康门**分开，只交出两种可核验状态：

1. **pre**：生产清点完成，设备端肯定回答 staged，上传目录和 probe 已清理，仍是出发 boot，未开始重启。若这时信号或 failed 拦截，独立进程只能在这个 boot 撤销；不补发重启。
2. **post**：普通重启只发一次。180 秒内看到新 boot_id，再由 who 和独立 SSH 核生产、且两次 boot_id 一致，先保存 post.tsv，再查 settle 和 failed。因此即使健康门拦截、没进入 guard，仍有明确的**返程** boot 可比。没拿到完整新身份、摘要漂移、已尝试 remove 或没有末尾回执，都不给自动重入路径。

[独立入口](../scripts/launch-daily-d00.py#L667)不是原进程里的重试。新进程要显式提供原 review 与私有 handoff.json 摘要；它们是复核锚，**不是签名或自授权**。重新核前置、别名和 TAB 后，必须只有原 critical 的 recovery 记录；进入 recover 后只允许这条记录和新的前台持有者。[锁核验](../scripts/launch-daily-d00.py#L250)比调度器父进程、原 owner/id/pid、原记录的设备号/inode/摘要、序列摘要、主机 boot，以及从库解析的同一桥锁 inode；另核当前父进程的真实独占 pin 和 fd 9。原 40 例的独立撤销以原 critical 的 flock 已释放为前提；复用的是**同一隔离记录与桥锁对象**，不是假造原持锁标志。[原版控制器超时反例](#原版控制器的前台退出不等于传输退场)表明只看前台退出不能确认这一点。锁忙即退，不强解锁。

[交接读回](../scripts/launch-daily-d00.py#L556)核首错非零、清理码 0、事件摘要与末行、pre/本次身份摘要、stage 和 probe 撤销回执及本机 seal。原工作窗 2700 秒，常规工作最多 2100 秒，发普通重启前工作余量须大于 600 秒；恢复沿用原起点，取主机 CLOCK_BOOTTIME 与墙钟两者耗时的较大者，并受原 UNTIL 限制，独立进入须余 300 秒以上，调用 remove 前余 180 秒以上。60 分钟 TTL 不给恢复续时。

- 先核同机同 boot、生产后缀、active=b、cmdline 的唯一目标和槽、根设备、boot_b、GRUB、完整 cmdline 摘要，再读已装 .window 的摘要。**先比标记，后上传**。只有新建私有目录的四件上传；[设备端](../scripts/d00-sensor.sh)再次核身份、原服务与启动程序、ready 和 condition 字节、目录属主/模式、精确两项、单链接和标记逐字相等。无标记、外来文件、缺件不作“已清理”。只撤销这两件和 seal，daemon-reload，不启动或停止服务。
- [撤销后](../scripts/launch-daily-d00.py#L499)核原 PID、监听 1、节点权限、重启 0、蓝牙上电、两个路径/DropInPaths/ExecCondition 消失；返程另核 journal 的单次等待 0–90 秒、无拒绝。夹具 PASS 外还要求所有屏态行只有 Off 和 4 且二者齐全，复核身份、供电、空闲、failed=0 和锁，退出再核 free=1。撤销成功不改原错、不出基线。没有完成回执时不把删文件当成功，保留隔离和私有现场，不猜测另一个 boot，不自动二次撤销。

## 与旧入口的差异及备料接口

- [外层](../scripts/launch-daily-d00.py#L722)只认 D00。宿主仅有本地检查；启动和恢复路径限定在测试命名空间、专用挂载、PATH 与合成目标，**没有实机开关**。不修改原有离线保护、旧 RUN 或历史签收；未做历史重建。新批按 [H09 与真机共约](../drafts/vk214-daily-acceptance.md#真机共约)在父会话复核时重新备料，不拿历史复核表、产物或本测试生成物启动。
- RUN 形如 elden-YYYYMMDDTHHMMSSZ，排除 2026 年旧批与未来名；约定 A=kernel/build/reports/artifacts/daily-$RUN，O=device/out/daily-$RUN，E=A/D00，W=O/D00。E 初始为空，W 只含下述五件。父会话另备 review.tsv，每行键 TAB 值，[精确字段](../scripts/launch-daily-d00.py#L197)包括 RUN、TASK、TARGET、TAB、IDLE、RECOVERY、SCOPE、FROM、UNTIL、PROBE_TIMEOUT、LEDGER/INPUTS/GUARDS/WINDOW 四个 SHA256。只读且命令行传入整表摘要，拒绝重复、漂移或已有尝试。外层和持锁子进程各核一次，关键动作前再核清单。
- [窗壳](../scripts/d00-window.sh)逐字放 O/H09/window.sh，exec 保留调度器父子关系。[探针](../scripts/d00-probe.sh)和 [sensor](../scripts/d00-sensor.sh)逐字放 W/probe.sh、W/sensor.sh；W/frame.sh 只认 [frame 原文](artifacts/daily-elden-20261231T080901Z/D00/diagnosis/frame.sh.txt)的摘要。W/guards.sha256 精确 4 件：新 Python 入口（含主机 guard）、W/sensor.sh、发行版 ready 与 condition。A/H09/inputs.sha256 精确 23 件，含上述四件、guards 清单、窗壳、探针、frame、编排器/计划、runtime 与共享消费端；[路径集合](../scripts/launch-daily-d00.py#L101)以仓根相对名、摘要后两空格，不接受软链或多余项。测试清单含桩，不可复用；下文传输专项单独只读挂入控制器和两库。
- [前置](../scripts/launch-daily-d00.py#L120)：用现行编排器复核签收 DAG 与 D00 ready。H00/H09/B01/B02/Q01 的 result.md 须有本批名、满分首行和明确摘要锚：依次是 source；window 与 inputs；identity；identity、modules、audit；identity 与 matrix。核 BASE、H00 两份 initrd、B01 七件摘要和 cmdline；遍历模块包，逐件核唯一安全路径、vermagic、数量和 B02 清单，复核零缺口镜像、10 行 Q01 的同包身份、主计数与逐臂独立串口日志摘要。这里不复做 B02 解包、依赖闭包或 QEMU，不靠计数证明 NEG 根因、bootconfig 尾部和 kdump，原始证据仍由父会话审。
- [探针顺序](../scripts/launch-daily-d00.py#L433)：wake → quick → run → stage → restore → 一次普通回生产 → remove → 熄屏。仅生产，既不进 bootloader 也不部署模块。记录 quick 全十项状态，六项必测不许 SKIP；只读清点含 SCMI/蓝牙、Adreno、声卡、用户态和外设。只有正常且确认释放才出 baseline.tsv、window-baseline.tsv 和私有 target.sha256。私有目录保留逐命令 stdout/stderr、事件、摘要、标记、隔离和交接数据，不提交实际机器标识。

## 离线复跑与边界

仓根运行 [黑盒测试](../scripts/test-daily-d00.py)，依赖本机 Python 3、支持非特权 user namespace 的 bwrap、GNU 工具、Bash 和 POSIX sh。每例独立根、设备目录、网络、HOME 和 /tmp；只读挂入白名单程序和材料，无真实设备客户端或调度器。不支持隔离就停。

```bash
python3 -IB kernel/build/scripts/test-daily-d00.py normal recover pre-recover signal-staged
python3 -IB kernel/build/scripts/test-daily-d00.py
bash -n kernel/build/scripts/d00-window.sh && bash -n kernel/build/scripts/d00-probe.sh
dash -n kernel/build/scripts/d00-sensor.sh && shellcheck kernel/build/scripts/d00-*.sh
```

[40 例结果](artifacts/daily-d00-window-20270102/cases.tsv)按用例名对账；首列后两个码分别是启动入口和独立入口，短横线表示没调用。residue 指仍装有临时条件，不含上传目录。正常 1、租约前拒绝 16、仅 critical 异常 6、独立恢复路径 17；最终 20 例保留隔离，只有正常一例生成基线。普通重启为模拟，18 次；禁用动作 0。重点反例：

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

**1 个必要前提被否决。** [stage-timeout](artifacts/daily-d00-window-20270102/transport.txt#L92-L95) 中，`sensor` 已写完，桩把 `staged` 回执推迟 75 秒，不伪造超时码。外层实等 60 秒后进入 TERM/KILL 清理分支，`017-stage` 从 start 到 end **61.002 秒**，首错 124、清理 65。整个启动入口返回后、销毁隔离根之前，前台会话首进程已消失，**底层 ssh 桩仍在另一进程组并持有同一 fd 9，重新打开原 pin 和桥锁非阻塞取独占锁，2/2 忙**。这是本机进程和真实 flock 的反例，不是设备失联实测。没有测锁何时最终释放。

[限时实现](../scripts/launch-daily-d00.py#L298-L329)给每次调用新建 session，只向直接子进程所在进程组发信号并等待直接子进程。[原版 ssh 分支](../../../device/scripts/device-ctl#L904-L913)又经本机 `timeout -k 5 90`，其下的桩进程组号与 session ID 不同。**首错和隔离保住了，但不能从 rc=124、调度桩的 recovery 行或直接子进程已退出推断传输已停。** [锁实读](../scripts/test-daily-d00-transport.py#L167-L189)在窗口外单独做，未把调度桩状态当成真实调度器结论。按停令到此为止，未改共享工具、候选、判据或离线门。后续须在原预算内证明超时路径的本机传输进程全部退场、继承锁释放；远端写入与回执仍须单独核对，不能因此补发、强解锁或直接撤销。

| 隔离场景 | 底层 ssh / scp、put 成功回执 | 首错 / 清理、退出时实读 |
|---|---|---|
| [正常](artifacts/daily-d00-window-20270102/transport.txt#L81-L83) | 136 / 11，11 份 | 0 / 0。14 次 who 与独立身份核对；stage、模拟普通重启、remove 各一次。新 boot、摘要不变、条件和上传目录消失、PID 不变、Off/4、free=1。 |
| [land-lost](artifacts/daily-d00-window-20270102/transport.txt#L84-L87) | 60 / 7，6 份 | `014-put` 1 / 0。condition 已改名、模式 600、临时名已无，落位回复改为 255；ctl 转为 1，未读末次 SHA 或执行 stage。重新核同机后清空两处上传。**ctl 错误文案说临时名留下，不是残留实读。** |
| [stage-lost](artifacts/daily-d00-window-20270102/transport.txt#L88-L91) | 56 / 7，7 份 | `017-stage` 255 / 65。写入后丢弃 `staged`，只清 probe；保留 guard 四件、已装 helper、condition 和 `.window`，逐件比字节。pin 和桥锁试取均不忙。 |
| [stage-timeout](artifacts/daily-d00-window-20270102/transport.txt#L92-L95) | 56 / 7，7 份 | `017-stage` 124 / 65。文件同上一行，但两锁仍忙。测试入口因此返回 1，不能记作 4/4。 |

后三例都是 **0 重启、0 重发、0 交接票、0 基线**，调度桩保留 1 条隔离记录、free=0。首错是窗口实际收到的调用码，清理码 65 指拒绝清除可能仍在用的上传，不是第二次 stage。所有残留与锁只在各自 bwrap 根内观察；沙箱退出会销毁现场，不代表窗口完成了清理或收到迟到回执。

### 复现和核数

```bash
# 仓根；快速对照应为 0。最后一条在本机触发反例，预期测试进程非零，勿忽略。
python3 -IB kernel/build/scripts/test-daily-d00-transport.py ok land-lost stage-lost
python3 -IB kernel/build/scripts/test-daily-d00-transport.py stage-timeout
```

[入口](../scripts/test-daily-d00-transport.py)无参依次跑上述四例；[脱敏 stdout](artifacts/daily-d00-window-20270102/transport.txt)取无参一次，末条 summary 后报 `controller returned with live transport or lock`。本机 bwrap 0.11.1、系统 Python 3.14、`timeout` 为 uutils 0.10.0；耗时不要求逐字相同。共用[非特权隔离](../scripts/test-daily-d00.py#L513-L534)，只挂系统多架构库、Python 标准库、加载器、必要命令和白名单材料，不挂整个 `/usr/lib`（内有 platform-tools）；无真实客户端、网络出口、设备、租约或宿主 HOME。原 40 例仍用 ctl 桩，抽核 9 例（正常、recover、首错、槽 a、离线门和 #982 四例）结果行吻合，80 行 argv 与读回不变，不累加。

- [三件 SHA 和 who](artifacts/daily-d00-window-20270102/transport.txt#L1-L11)：`device-ctl`、`lib-device-lock.sh`、`lib-ssh.sh` 原件直接只读挂在调用路径，未包装。底层逐次从隔离 `/proc` 读 Bash 和 timeout argv，核实后者的子命令、选项、合成 `root@fixture`、同一 serial、前台 pin 与桥锁 fd 9 的独占 flock；who 自身不取新锁，依赖继承。每次 who 四条 8 秒请求，另查生产身份。`order` 引用去重编号，`<OPTS>` 展开为实采核对过的选项，临时目录和随机 seal 摘要替换，`null` 是截止无回执，不是返回 0。
- [一件上传的四步](artifacts/daily-d00-window-20270102/transport.txt#L16-L19)：实跑本机 ctl 的非空、尺寸、本地 SHA、[put 分支](../../../device/scripts/device-ctl#L1126-L1155)和回执；`scp -q` 至 `.dctl-new`、`ssh -n` 读临时 SHA、同次 `chmod 600 && mv -f`、再读终名 SHA，分别 60/15/20/15 秒，均 `-k 5`。**不是可用 110 秒**：[外层单次 guard put 和 stage](../scripts/launch-daily-d00.py#L382-L396)各最多 60 秒且受窗口余时限制；probe 内上传共用 wake 120 秒或 run 200 秒，read 命令内层 180 秒。未验证真实链路能在时限内完成。
- [适配器](../scripts/test-daily-d00-transport.py#L64-L165)只接白名单，不 eval 远端串。复制、改模式、同目录替换、两次读文件摘要均在隔离文件系统；只用构造并核对过的 argv 运行原样 POSIX sensor。普通重启仅变更合成 boot 标记。制品、调度器、服务、quick、屏幕及清点读数仍为桩，不能证明真机传输、基线或恢复。预检时一次检索正则和一次 shell 引号错误均未执行目标检查；修正后最小隔离核验为 0。

## 父审与缺项

初版 `616b4c56eb` 的 36 例中抽跑 12 例，正常和独立恢复的 80 行调用与读回逐字一致。补入 [Q01 日志拒收](../scripts/launch-daily-d00.py#L164-L182) 后全跑 40 例，逐行核矩阵及上述 80 行，分片、抽样均不累加。只读对照 [旧 Q01](artifacts/daily-elden-20261231T090126Z/Q01/matrix.tsv) 10/10 日志是不同的普通文件且摘要一致；[旧 B02](artifacts/daily-elden-20261231T090126Z/B02/modules.txt) 1522/1522 个包内模块路径、清单与 vermagic 的 UTS 相符。未重跑 QEMU，未把历史件移作新批输入。

父审 `ae368990bc`：核对只读挂载三件及 [95 行附件](artifacts/daily-d00-window-20270102/transport.txt)摘要，按 77 个去重条目展开 4 条调用序列，逐项对账 147/67/63/63 次调用和 11/6/7/7 份上传回执。`stage-lost` 与 `stage-timeout` 都留四件和条件，但后者在前台退出后两锁仍忙。只收反例，不扩测，不计新设备样本。按[踩坑 #983](../pitfalls/sessions/983-d00-transport-lock.md)先证明本机传输退场，再单独核对远端状态，不能从父进程退出或锁释放推定恢复。

新 RUN 仍缺实机入口、同批前置及独立恢复实证。须另审实际调度器与桥锁、设备传输和非桩探针，明确未收到 stage 或 remove 回执时如何保留隔离、核实残留；不得直接去掉离线门。回到[日用待测卡](../../../device/reports/experiments-review-20261224.md#日用核先审新执行器再测同一批10-张)核同批 B01 完整模块、B02、Q01 原始判据与单次窗口。
