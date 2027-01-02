# y700 空窗调度：预约与执行分开（2027-01-02）

**宿主模拟连续 2/2、重启重放 0，[锁对象回归](#私有锁必须核原件)后普通及优化各 45/45；登记首窗后自动放行 0/51，未上机、未部署。** [调度器](../scripts/hw-scheduler.py)没有实机后端。只做宿主离线演练，不改轮值、自动补槽或真机入口，不由脚本写任务板。范围比[无人值守边界](unattended-device-decision-20261231.md)更窄：只设计固定的 Linux `_b` 同机同 boot 只读窗口；不接刷写、引导、切槽、注错、安装、真实交互、外发或现场救援。

## 首检：为什么不能把 ready 接到 shell

13:47 CST，基点 `71da6016bd`。[盘点](../scripts/check-hw-queue.py) 50 张登记，47 new、2 blocked、1 todo，21 无板锁，ready 0；逐张 `check(selected=True)` 无一结构全过。另有 ATL `f4e8e8` 在途，非本队列。只读 list，不做 probe、claim 或设备查询。字符串只作否决提示，不能证明同意、消除停令或生成命令。参见 [#979](../pitfalls/sessions/979-taskboard-device.md)。

- 读本机 pi-taskboard 的 `src/cli.mjs` 和 `src/core/tasks-write/{claim,lifecycle,finish}.mjs`：显式 `claim <id> --cwd …` 只接 todo，不接 new 或派发预留。它在事务外探针，事务内重核快照、依赖、容量和锁，一起写 doing、attempt+1、租期和资源锁。但 `promote` 另有事务，中间能被通用派发抢走；显式 claim 没有“按审批时版本只认这一次”的接口。`release` 回 todo，`run` 仅尽力心跳，有 acceptance 且 rc=0 就按 pass 收单。都不能直接接无人值守队列。不开 auto-dispatch 也挡不住手工 dispatch。
- 最小缺口：板方提供限定本仓、执行器独占的**单窗草稿原子领取**（不可通用 promote/dispatch），同时校验原卡与执行卡版本、授权、停令、依赖、有效期、`device:y700`、`device:1` 容量恰 1、attempt=0/max=1；成功才扣一次并返回带期限的执行权。需可安全传递凭证、确认续持、冻结不明窗口且不自动回队。不能用加一把本地 flock、改库或抢占替代。只模拟此契约，实机没有降级路径。
- 外部 `dev-lease` 的 `lib/dev_lease.py`：`run --mode critical` 同时钉住租约与已配置的整机桥锁，将桥传到 fd 9；失败可能留下 recovery，退出码 3 也可能来自子命令。不可用 `take`、同名 owner、自设环境变量或再加一把不同路径的锁。[桥锁库](../scripts/lib-device-lock.sh)给出唯一规范路径。[who](../scripts/device-ctl#L915) 会列举 adb，SSH 不通还可能查询首台 fastboot；上线前须限制为目标独占的 Linux 路径，不能把输出原样交给 Agent。
- 借用 [device-job](../scripts/device-job.sh) 分段日志和[夹具](../fixtures/README.md)的基线/断言/恢复分栏，不接任意 argv、默认续跑、输入或熄屏写操作。只读要求前后 **Off 且 4**，不是夹具的一项命中。现有[五分钟轮值](../scripts/pi-workspace-keepalive.mjs)遇活会话或在途卡会跳过，不是执行时钟。

## 从预约到收验

1. **先审后约。** 设计者核原卡停令、依赖、授权和恢复路径，限定一张专用执行卡、一个版本、一个窗口、一种测试、时间段和一次预算。宿主演练仅认 `sample` 的 `sim-origin-N → sim-window-N`，两种独立读数 `kernel-v1 / input-v1`。`reserve` 要求逐字一致的配方及明确指定的审核摘要（含目标、输入、同包 J1–4、基线、判据、恢复、预算和优先级），拒绝额外参数、改件、过期或重复预约；在私有 SQLite 保存原件，交付后即可退出。**摘要只绑定字节，不是签署或权限凭证；样本里没有真实授权、制品或 QEMU 结果。** 真板 JSON 只可从 stdin 做计数，不能喂给执行器。
2. **独立消费。** 新建私有模拟目录，整队只有一个非阻塞 `runner` flock。`tick` 默认最多领 8 笔，每笔重新分拣；按 `max(入队,最早开窗) - 优先级×60s` 升序，同分 FIFO，0–3 档最多超前 180s。预约不超过 24h，示例整窗预算 15s，含退出读回。`drain` 默认最多 20 轮，空闲时按最近有效预约 `next_start` 醒来，遇锁忙则不早于 `retry_at` 领取；单次睡眠至多 15s，不持任何锁，队空即退。并发 tick 立即让位；不启动模型、worker、设备或任务板客户端。
3. **单窗提交点。** 私有 `board/critical/bridge` 是三个模拟锁文件，既非板锁、租约也非真 fd 9。先试空闲，再用短事务提交 `active/attempt=1`，此后绝不重放。锁齐重核材料、许可和时间，先 `who`，再核同机 Linux `_b`、boot、Off/4 与无残留，另一个短事务提交 `measure-intent` 后才取数；独立核 `who-after`、基线、退出和恢复，再读回租约/桥及板锁释放，之后才进下一窗。测试、还原、租约、板锁四栏独立，缺证不填成功。事务不跨取数或等待。`active` 持久记录在 SIGTERM/KILL 后由下个获得 runner 的 tick 转隔离；写盘失败保留隔离或未决意图，不能以“无回执”重试。
4. **周期收验。** `status` 看 `eligible/would_skip/skipped/waiting/blocked`、累计次数及 `unread`，`inbox --if-pending` 只读未确认批次，空时无输出，隔离优先。只取固定枚举、编号、时间与计数，不读原卡正文、令牌、串号或原始日志。先逐窗 `evidence` 核摘要和事件、对照原验收分母，再由收验者单独回填原卡，最后 `ack` 这批**确切窗口号**。重复读不消费，ack 原子、幂等，不跨过新到项，不消隔离、不改判、不操作任务板。失败、部分实测和未确认项留在原范围。

### 不可控情况

| 机器结果 | 例子 | 处理及恢复条件 |
|---|---|---|
| 等待，不扣次数 | `future`、`busy-*`、`concurrent-tick`、`paused` | 仅明确尚未领取且未触机才可让位重查。竞争输在领取之后的 `busy-after-claim` 计一次、封单并退让，不回队。 |
| `skipped` | 依赖、需人、材料不符、停令、撤销、预算不足、过期、相关失败 | 登记只预览；其他拒收保存原因。补齐缺项、解除原停令，重新审一个新窗口；不能换卡绕停。 |
| `review` | 业务符合，或取得完整反例，且恢复、退场、释放均实证 | 不自动通过。反例封存，同配方停止，仅明确独立的另一配方可继续。`ack` 也不解禁同配方。 |
| `quarantine` | 身份或 boot 漂移、Off/4 不全、失联、回执不明、超时、残留、续持或释放不明、意图后中断 | 整队停止；保留首错现场。超时、PID 消失、锁后来可取都不能解除。离线无解隔离命令；实机须升级给独立恢复者，核进程树与 pin/fd、同机同 boot、远端动作边界、清理与终态，再按专项恢复流程审查，禁止自行 recover、reap、强制释放或重发。 |

`pause` 阻止新领取，`resume` 只解除普通暂停。`cancel <窗口>` 仅限排队，`revoke <窗口>` 还可撤在途授权：在进入、取数意图前再查，已提交的动作不能撤回，已取数只完成必要收尾并留审。隔离与暂停都不靠删目录回退。

## 复跑与观测

仓根运行，[回归](../scripts/test-hw-scheduler.py)只用 Python 标准库和临时目录；第一条清点单独执行，不是测试依赖：

```bash
set -eo pipefail
s=device/scripts/hw-scheduler.py
taskboard list --cwd "$PWD" --json | python3 -IBS "$s" preview
for f in -IBS -OIBS; do
    env -i PATH=/nonexistent "$(command -v python3)" "$f" device/scripts/test-hw-scheduler.py
done
```

14:08 CST `62fca50ca5` 复查：50 张按**首个原因互斥计数**为无锁 21 → 标题停派 5 → 状态/依赖 11 → 仅登记 13，结构全过 0。按**重叠项**：锁 21、停派 6、次数 23、状态/依赖 16、仅登记 42；不能相加。没有借人员在场、用旧准入放行或提升卡片。

离线演练：每次新建空目录，以下自动取摘要只用于固定样本。长期模拟状态也可在忽略的 `device/out/hw-scheduler/<运行号>` 下，先建父目录。无 `--sim-dir` 不能执行。未装 timer。

```bash
set -eu
s=device/scripts/hw-scheduler.py
d=$(mktemp -d /tmp/y700-scheduler.XXXXXXXX)
q() { python3 -IBS "$s" --sim-dir "$d/sim" "$@"; }
q init
q sample 1 kernel-v1 --priority 1 >"$d/one.json"
q sample 2 input-v1 >"$d/two.json"
for f in "$d/one.json" "$d/two.json"; do
    q reserve "$f" --reviewed "$(sha256sum "$f" | cut -c1-64)"
done
q status
# 另一个进程占用模拟板锁；本次 0 领取，后续由独立宿主命令等空并串行接单。
flock -n "$d/sim/board" python3 -IBS "$s" --sim-dir "$d/sim" tick
q drain --ticks 3
q tick
q inbox --if-pending
q evidence sim-window-1
q evidence sim-window-2
# 收验者核过后另执行：q ack sim-window-1 sim-window-2
```

宿主实跑将调度进程的 PATH 指向不存在的目录，两个预约进程退出并删样本原文件后，忙时 `attempts=0`；`drain` 后 `attempts=2 measured=2 review=2 unread=2`。再次 `tick` 读数不变，确认两笔后 `unread=0`、静默轮询无输出。`wait_ms=15091`（第一次观测忙至再领取，含限频）、`held_ms=415`（模拟领取至封单 196+219，不含不明窗口）、`gap_ms=14`（前窗封单到后窗领取）。三者是宿主队列耗时，不是设备性能；等锁可与空档重叠。可控时钟同项 15000/2500/0 ms。

- [ATL f4e8e8](../../atl/reports/atl-dialog-dismiss-device-20270102.md#arm64-三臂实录)合成反例：`window_rc=0 cleanup_rc=0 judge_rc=10`，第一笔 `test=fail`，同配方跳过，独立项执行；缺字段或未知回执隔离。
- [H09 cfa583 / #983](../../kernel/build/pitfalls/sessions/983-d00-transport-lock.md)合成反例：`124/65` 且真实 Python 子进程继承两把私有 flock；另测 `0/0` 但锁未退。两者都隔离，子进程退出后仍拦后单。另测独立进程取数中被 SIGTERM、SIGKILL，板锁续持不明、丢联、SQLite 写回失败和确认竞态。只模拟控制面，不声称复现真机、实际 fd 号、外部租约或远端恢复。

## 父审：独立进程复跑

`5feb7aa748` 在无可用命令的 PATH 下普通与优化模式各 31/31，[原队列回归](../scripts/test-hw-queue.py) 4/4。另用私有目录，由两个短进程分别预约 21、22，删除输入副本后结束预约阶段。模拟 critical 忙时 0 领取，释放后独立 `drain` 优先取后约的高优先级 22 再取 21。两窗各一次取数、还原、释放和待审，重启 `tick` 未重放；两次读取相同，按窗口号分批确认 2→1→0，空轮询静默。等锁 15,066 ms、占用 413 ms、窗间 15 ms，四把模拟锁均可重新独占。只核宿主行为，不与上轮相加或估算设备吞吐。

父审发现[短预约错过 #984](../pitfalls/sessions/984-hw-scheduler-wakeup.md)。补入最近开窗和剩余退让两项回归后，普通与优化各 **33/33**。另以真实时钟运行模拟 CLI，2 秒后开窗、23 秒到期，预约进程已退，`drain --ticks 2` 只领一次，领取记录距开窗 1 ms；单个样本不保证精度。

登记 [首个生产只读窗口](#首个实机小窗的上线清单非执行指令)后，14:17 CST 按首因互斥计数：无锁 21、停派 6、状态/依赖 11、仅登记 13。51 张均未放行；新增的 1 张是调度器自身的待测，不是新接入的自动任务。

### 中断初始化不能报空

14:31 CST，两套回归共用的外部命令在 45 秒到限，未取得完整结果。临时模拟库只有 `control/jobs`，缺 `events`，旧版静默轮询仍返回 0。按[反例 #985](../pitfalls/sessions/985-hw-scheduler-init.md)改为原子建表并在连接时核对：独立子进程在创建事件表前被终止，旧版留 2 张表、新版 0 张；新入口对两份残库的状态、静默轮询、消费各 3/3 拒收。不会原地补建，也不把不可读当成零待审。保留现场核对，另起模拟须用新的私有目录。

新增 3 项回归后按上方命令分开跑，普通与优化各 **36/36**，不累加早前样本。只验证模拟库，不改变板方领取、设备租约或对生产的授权。原卡 `t-20270102-818f60` 仍不派，生产 **0/1**。

### 私有锁必须核原件

**同一握手：旧版误收 2 窗，新版隔离首窗、后窗取数 0。** 01-02，`ad3cab33fa`，非特权 Linux，独占 `TemporaryDirectory` 和 0700 模拟目录。先约 `kernel-v1`，再约 `input-v1`。首个 `measure` 用 `/proc/self/fdinfo` 选中持独占的私有 `bridge`，`os.dup` 留存，原件改名，原名另建 0600 普通文件。`tick(2)` 返回后独立打开两件试锁：原件忙、新件空；关闭副本后原件可取。两版均如此，不同的是队列判定：

- **旧版首错**：按路径重开，把新文件可锁当成原桥锁退出。两窗各走完五步，实际取数 / `measured` 为 **2 / 2**，均 `review/evidence`，业务 `pass`，恢复、租约、板锁均 `verified`。
- **新版**：只走首窗 `who → before → measure` 三步，实际取数 / `measured` 为 **1 / 0**，`quarantine/bridge-identity`，四栏均 `unknown`。取数意图已提交，不采信失去锁身份证据后的回执，也不补取。此处 `who` 只是 Python 模拟步骤。

按 [#988](../pitfalls/sessions/988-hw-scheduler-lock-object.md) 在[模拟器](../scripts/hw-scheduler.py#L195)为每把锁保留独立打开的原件，持有时共享试取须忙；关闭持有端后在同一观察端非阻塞取独占，三把同时持至封单，提交前再核名称与原件。只把领取前的路径试锁用作忙让位提示。发现漂移、缺名、失去独占或释放不明即停止，原有超时与清理回执不被覆盖。

[替换回归](../scripts/test-hw-scheduler.py#L505)每行对 `board / critical / bridge` 各跑独立队列，每模式 **21/21 隔离**，后窗 `queued/attempt=0`。步数是首窗 `who → before → measure → who-after → after` 的前缀长度；`measured` 只计已采信的业务结果，不是实际调用数。

| 替换点 | 步数 | 取数 / measured | 板锁 | 租约 | 业务 | 恢复 |
|---|---:|---:|---|---|---|---|
| claim 内，未留副本 | 0 | 0 / 0 | unknown | n/a | not-run | n/a |
| before 返回前 | 2 | 0 / 0 | unknown | unknown | not-run | unknown |
| measure 返回前 | 3 | 1 / 0 | unknown | unknown | unknown | unknown |
| closeout 返回 0/0 | 5 | 1 / 1 | unknown | unknown | pass | unknown |
| closeout 返回 124/65 | 5 | 1 / 1 | unknown | unknown | pass | unknown |
| 关闭持有端、观察端试取独占时 | 5 | 1 / 1 | unknown | unknown | pass | verified |
| 试取成功、封单未提交，未留副本 | 5 | 1 / 1 | unknown | unknown | pass | verified |

除 `124/65` 保留 `timeout` 和两码外，其余首因按锁分别为 `board-identity`、`critical-identity`、`bridge-identity`。无 `lease-out`、`board-out` 或 `review` 事件落账。留副本的 15 组均核原件仍忙、新件可取；清场后 21 组均核本进程无对应锁 fd，原件与四个规范路径同时可取。`ack`、`resume` 和重开模拟库，在到期前后都不能再领。另测桥锁缺名和同 inode 独占降共享，均在取数前隔离。

仓根分开执行，逐条退出 0。旧版原套普通 / 优化各 **36/36**，未覆盖替换；新版各 **45/45**（7 项三锁分测、另 2 项，子例不累加）。正常连窗、[继承原两锁的子进程](../scripts/test-hw-scheduler.py#L619)、板锁单独未退、忙让位、撤销、超时与中断均在内。子进程只继承持锁端，等待退出后核返回 0、锁可重取。

```sh
env -i PATH=/nonexistent /usr/bin/python3 -IBS device/scripts/test-hw-scheduler.py -fv
env -i PATH=/nonexistent /usr/bin/python3 -OIBS device/scripts/test-hw-scheduler.py -fv
```

两套回归后，额外的 Markdown 链接检查（`env -i PATH=/nonexistent /usr/bin/python3 -IBS -` 内联脚本）退出 1。`<stdin>:10` 对正则捕获的元组调用 `target.partition('#')`，报 `AttributeError: 'tuple' object has no attribute 'partition'`。这项检查未核到链接，留证不重跑，不计入上述回归。

仅证本次私有仿真在离散检查点的对象身份与锁冲突。文件名和 SQLite 提交不具跨进程原子性，不能排除两次检查间换走又换回或末次检查后的变化；不为 `runner`、其他入口或重启后的锁身份作保证。锁可取不证明实际传输退场或远端恢复，见 [#983](../../kernel/build/pitfalls/sessions/983-d00-transport-lock.md)。未接实机或真实板锁，生产首窗 **0/1**，`t-20270102-818f60` 不派。

## 派前核在途窗口

**非原子预检，不是独占领取。** 01-02 15:54 CST，本仓 51 张登记、2 张在途离线卡，不带登记标记的真机在途 0。按[单窗反例 #987](../pitfalls/sessions/987-hw-window-conflict.md)把旧执行卡的状态只在内存中改成在途，旧预检漏看；现有一张在途时再选一张，4/4 组拒绝，移除在途的单选对照 1/1。普通与优化模式[派前回归](../scripts/test-hw-queue.py)各 7/7；不计入模拟器 36 例。

`ef7ad91079` 又补上[冻结也占窗](../pitfalls/sessions/987-hw-window-conflict.md#冻结也占窗)：设备卡 `review-required` 尚保留板锁，盘点即拒绝；若再选一张则同时报冲突。两种标题下冻结各拒绝，`blocked` 对照不占窗。普通及优化各 **9/9**。复核写者退出与业务恢复仍是两件事。

[派前检查](../scripts/check-hw-queue.py)按本仓一次快照核 `reserved/doing/review-required` 和本次拟选卡的并集；[模拟预览](../scripts/hw-scheduler.py)仍仅对登记做分类，不用于推断设备空闲。快照之后仍可能被其他入口领取，跨入口冻结和恢复不明都不能靠此脚本解决。生产首窗 0/1，`t-20270102-818f60` 不派。

## 限定首读的隔离对照

**现行入口不能加一个参数就用。** `t-20270102-bdfdd4` 在首报后中断，事件 9878 冻结，9887 核唯一写者退出后保留 blocked，不重派。复核时只见补丁；测试文件在事件 9887 后出现，不作该卡的交付。轮值复查无在途写者，原件和两个库与 `cf72cb288a` 一致，另审并实跑[补丁](../patches/who-linux-only/0001-device-ctl-who-linux-only.patch)与[隔离测试](../scripts/test-who-linux-only.py)，**未应用到工作树**。

- [原分派](../scripts/device-ctl#L1704)忽略参数。对原件传 `who --linux-only`，模拟 SSH 在线仍枚举 adb 一次；SSH 不通还调用 fastboot 两次（枚举和查首台槽位）、adb 一次。补丁副本普通 `who` 两例的输出和调用序列与原件相同。上线前必须核实际执行件，不能用真机试探是否支持参数。
- 限定模式普通、优化各 **32/32**，每轮 **14** 例仅一次 SSH 桩调用（正常、有效帧但退出 255、实等超时、11 种身份或帧错误）；另 **18** 例无客户端调用（参数 8、dry-run 2、目标 5、桥 3）。两轮超时分别 8.020、8.019 秒。限定模式 adb、fastboot、scp 均 0。每次核原模拟桥锁可重取、PID 空间只余初始进程，末尾核未建日志，正反套及 `bash -n` 均过。
- 非特权 bwrap 隔离 PID、网络、用户、挂载，白名单工具与只读副本，私有锁、桩客户端和保留测试地址。核实际 timeout 和 SSH 参数、目标及唯一只读命令，传输和整帧都符合才输出固定的 `who=linux_b`。原件、补丁、正套件 SHA-256 前缀分别为 `f7a434f5 / 3f005c4c / aa7479e9`。仓根复核：

```sh
set -e
git apply --check device/patches/who-linux-only/0001-device-ctl-who-linux-only.patch
for m in -IBS -OIBS; do
    env -i PATH=/usr/bin:/bin LC_ALL=C python3 "$m" device/scripts/test-who-linux-only.py
done
```

显式 IPv4、环境标志和 fd 9 同文件不证明目标映射、租约或持锁独占；内核只核 UTS 格式，不比生产版本。严格 SSH 主机核验、真实帧、同机同 boot、原 pin 与桥及异常后所有传输退场都未实测。不能放宽核验或回退普通枚举；生产首窗仍 **0/1，不派**。

### 限定首读的外层中断

**按停令不签收，生产 0/1。** 离线卡 `t-20270102-8fb433` 在 17:02:56 CST 只读查源码时，`rg` 模式中的左括号未转义，报 `unclosed group`。组合命令末项 `date` 退出 0，不能抵消这个首错。执行者未当场停，继续读取源码、隔离预检并运行了一次新对照，复核时才报告。按“非预期错误即留证停”保留[首错和随后读数](artifacts/who-supervisor-20270102/summary.txt)，不重跑，不把这些读数计作前置验收，也不追认上一卡。

[测试脚本](../scripts/test-who-supervisor.py)只在非特权 bwrap 的私有 PID、网络、用户、挂载空间内定义监督逻辑。清环境、白名单工具、私有空 `/dev` 下用普通文件作 null；未挂宿主家目录、设备或 `/run`。按 `0952c19504` 核原件、两库及补丁摘要，只正套副本。实际命令为仓根 `env -i PATH=/usr/bin:/bin LC_ALL=C python3 -IBS device/scripts/test-who-supervisor.py </dev/null`。三份独立夹具各仅一次 `who --linux-only`，观察者在桩阻塞期间核实际 Bash 父链、`timeout -k 5 8`、异组 SSH 全参数、测试目标 `root@192.0.2.7` 及唯一命令 `uname -s && uname -r && hostname && qbootctl -a`，桩不解释该字符串。其余客户端调用均为 0。

| 夹具 | 外层首码 / 本机清理 | 定码 / 含退场复核（ms） | 原双锁先忙 → 同时独占 | 多余进程（含僵尸） |
|---|---|---:|---|---:|
| 正常，有完整回执 | 0 / 0 | 37.0 / 37.8 | 2 → 2 | 0 |
| 外层 2 秒到限，无回执 | 124 / 0 | 2001.4 / 2273.8 | 2 → 2 | 0 |
| 仅向监督者发 TERM，无回执 | 143 / 0 | 32.0 / 299.3 | 2 → 2 | 0 |

- [监督者](../scripts/test-who-supervisor.py#L154)参照 [#983](../../kernel/build/pitfalls/sessions/983-d00-transport-lock.md)，只收本次子树。整窗 4 秒，留 1.5 秒收割，早于内层 8 秒。两次中断均先记录首码；控制器随后为 −15。逐个以 pidfd 核直属、发 TERM，250 ms 后升级，收养并等到同一忽略 TERM 的 SSH 桩被 SIGKILL，直到 `ECHILD`。没有靠桩自行到期或沙箱销毁退场。
- [独立观察者](../scripts/test-who-supervisor.py#L245)在监督者、控制器、timeout、SSH 核模拟 pin（fd 8）和桥（fd 9）的原对象及 `fdinfo` 独占锁归属；保留两份独立打开、先试锁忙的描述符。等监督者退出即比私有 PID 全集，原描述符同时取独占，再开同一对象试共享仍忙。无回执不继续，锁可取只说明这次本机现象；远端、真实租约、跨入口冻结均未证实。未部署，不恢复、不重发、不开下一窗，`t-20270102-818f60` 仍不派。

## 首个实机小窗的上线清单（非执行指令）

1. **先补板方接口及防双派。** 独占草稿、原子领取和原卡单窗占位对所有派发入口有效，通用派发不得绕过。按版本复核原卡与执行卡、已审配方和实际输入摘要、同包 QEMU 原件、终态与恢复证据；预览仅这一笔，不把原卡变成可领取任务。宿主写不可重放意图后才发领取请求，回执不明即冻结。现行 `reap.mjs` 已会冻结带资源的过期写者，不是可重试信号。
2. **独立宿主托管。** 核本机别名与目标映射、规范桥路径及唯一容量。仅用长寿命宿主监督进程绑定板租约、私有传递 token，按 TTL 的 1/3 前确认 heartbeat 的卡、尝试、归属及新期限；续租不是延长单窗预算。整窗 `dev-lease run` 指定目标、critical、零排队，锁内核租约 pin、fd 9 指向及独占、版本及撤销。唯一首动作是已限制查询范围的 `device-ctl who`；另核 DT/根/UTS、boot 和 Off/4。先做进程树超时控制与异常冻结演练：模拟器只有阶段间预算检查，不能打断卡死的真实传输。禁止沿用模拟目录作为实机队列，后者须按唯一物理目标持久化、跨进程及重启生效，板侧冻结和设备调度侧隔离都须能挡住本执行器以外的入口。
3. **先一窗，不接第二窗。** 需后续上机 **0/1**：独立授权的生产 Linux `_b` 同机只读基线，限定一次执行和零写入，前后同 boot、身份和 Off/4；先有同包 QEMU 对照及独立恢复路径。核全部后代退出、远端无残留与终态，critical 退出后回读对应 pin、桥、`leased=0 free=1 queue=0`，再用 token 和预期版本将**执行卡**转 `blocked` 待审（不 `release` 回 todo），回读板锁无本窗持有者。任一不明先全局冻结，不能让另一路真机派发穿过；单窗收验前不开放连续真机。父会话已登记 `t-20270102-818f60`，只登记不派；选卡检查返回 `do-not-dispatch`。
4. **周期收验与回退。** 未来单独的宿主触发器只消费经审队列；只读巡检以非空 `inbox --if-pending` 为交接条件，不从锁内通知、不按每单启动 Pi。当前轮值不读取本队列；上线前将拉取未确认摘要纳入现有收验者每轮开头和结束，活会话承担，跳过或在途时留存至下一轮，定期报积压与最老时间，隔离走独立运维告警。无回执不追加模型调用。停用先 pause 并停止新触发，等已入窗者核完退出；不明保持冻结，证据与未审结果原地保留，不能直接切回手工派发。
