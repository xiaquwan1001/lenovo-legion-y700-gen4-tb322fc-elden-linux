# 项目进度与派单顺序（2027-01-02）

**17:41（UTC+8）按用户要求关闭本仓 systemd 五分钟轮值。** 执行 `systemctl --user disable --now elden-workspace-keepalive.timer`，回读定时器 `disabled / inactive`、服务 `inactive`，无下次触发；过 17:45 未再运行。只停新轮值，不强杀在途工作，不影响 UX 抽检等其他定时器。以下是复盘，不是新派单或恢复轮值的指令。

## 1 月 2 日复盘：哪些结果改变了判断

截至关停，主线 `d166a5445e..87fb3b6e9d` 共 **70 次提交**（测试 34、文档 22、修正 11、功能 3，按标题）。按任务板 `finished_at` 截至 17:41 统计（北京时间，含归档）：**14 张完成、5 张失败、4 张旧卡取消**。完成包含交付反例，不代表 14 项功能通过；5 张失败卡的 `result_json.gate` 也都为 `pass`，不能单看这个字段。17:54:39 在途的 `e55e54` 另结 1 张，计入收尾共 **15 张完成**。另有 **51 张需后续上机**（48 new、2 blocked、1 todo），不是今天新增的失败数。

| 范围 | 今天证实了什么 | 限制与未解问题 |
|---|---|---|
| [Phoc 旋转真机对照](../../phosh/phoc/rotation/reports/phoc-438-budget-ab-20270102.md) | 4 档 × 3 场景 × 11 次。每档 33 次，基线与冻结、150 ms、200 ms 三档的提交黑帧为 **779 / 0 / 0 / 0**，另测时长预算 **20/20**。推荐 150 ms。[!838 转正式评审、流水线成功，#438 两次回帖已回读](../../phosh/phoc/phoc-838/reports/issue438-reply-and-mr838-ready-20270102.md)。 | 单内屏，不是物理扫描全程或双屏结论。150 ms 档同尺寸翻转比基线多 **128–148 ms**；终端前台四档各 **3/11** 次仍等约 3 秒。原件已恢复，动画未部署；!838 是前置 MR，不是动画已合入。 |
| [ATL 弹窗](../../atl/reports/atl-dialog-dismiss-device-20270102.md#arm64-三臂实录) | arm64 的 OK、Cancel 都在首次原生关闭返回前再次请求关闭，两个请求各派发一次；无按钮仅一次。恰好一次 **1/3**。 | 不是同一请求派发两次，也未证实由 !383 引入。宿主候选首关 3/3，同一实例再显示后收到回调却仍可见，第二次关闭 **0/1**；不送上机。 |
| [UFS 同根取证](../../forensic/reports/h2-c1-early-cache-device-20270102.md) | 生产只读 1 窗，缓存两读一致，只有 EUI，B17 要求的 NAA 为 **0**。实测否决路线，停止扩测。 | 不是读取失败，不能把实测值倒填为独立预期。三启动同根 0 组，USB A4.C 连续健康配对 0 对。 |
| [日用内核](../../kernel/build/reports/daily-h09-review-20270102.md) | 夜间补背光、触控、关窗与失联演练；[生产桌面归属](../../kernel/daily-next/display-input/reports/d02-production-20270101.md#桌面会话与-python-gi)实读 2 个套接字和 3 项服务。D00 隔离 41/41（原 40 加[交接回执漂移](../../kernel/build/reports/daily-d00-window-20270102.md#写入回执必须逐字节确认)）、本机传输退出 5/5，另验封闭和写入先后 2/2。 | 本机两锁可取时，模拟对端仍从 1/3 写到 3/3。远端恢复未证实。旧批 vk218 的 15/22 不滚入新批：生产基线 **0/4**、独立 RAM 启动 **0/3**、灭亮 **0/20**；未上机，不是实测全败。 |
| 桌面、输入与上游 | [PMS](../../phosh/pms/reports/pms-panel-prod-readonly-20270102.md) 现装件的注册函数直接返回，6 个占位页初始禁用；[Droidloom 74](../../ime/reports/droidloom74-ime-prod-readonly-20270102.md) 默认 HostInputMethod，可用项 2。[iio !415](../../sensors-userspace/reports/iio-415-20261230.md) 宿主移除回调在持名前 5/5，基线在持名后 5/5。[Outlook](../pitfalls/sessions/597-分页判据只认Next-page-page-N.md) 查询失败不再按空箱成功返回。 | 同一只读窗口不能算两次功能验收。Wi-Fi 落页、实际绑定和中文上屏未证实。iio 仅验证时序，回帖未投递。 |

### 失败成本与改进顺序

- **5 张失败卡分两类。** 技术上，ATL 候选被复用反例否决（`670085`），[独立 GTK4](../../atl/reports/atl-dialog-dismiss-device-20270102.md#独立-gtk4-首关与再显示中止) 再显示时中止（`1cb4d3`，缺原始诊断，不能据此归因）。执行上，Git 路径用错（`bc24b5`）、批量编辑重叠（`4dccd6`）、准备命令报错后漏停（`8fb433`）占 **3/5**。建议在准备阶段先校验路径和输入摘要，逐步检查退出码，编辑与实验失败分开记。第 8 批回报 2/2、验收 0/2，之后的独立复核不改写原卡。
- **自动轮值的收益按新增判断算。** 当日同名服务日志有 163 次启动，24 次明确创建会话、138 次跳过，01:10 的 1 次仅见启停。11:50 换版后 71 次中创建 8 次、跳过 63 次。14:00 至关停的 26 次提交集中在设备工具与记录（11）、内核（10）和 ATL（5），未新增候选核上机样本。派前单窗检查已撤销，见[批量选卡](#批量选卡)。[机械调度](hw-scheduler-decision-20270102.md)首个生产窗 0/1、未部署；不以触发次数或模拟通过数决定重开。
- **优先验证日用核能否安全恢复。** `d8eecf` 先核失联后谁还能写、谁能独立撤销及读回，再审同批模块和启动对照。关停后在途[第二次查槽对照](../../kernel/build/reports/daily-d00-window-20270102.md#进入写者后第二次查槽)（17:47，另计）证实输出正确但退出 37 时原件仍尝试建目录；仅补丁副本能提前拒收。没有恢复证据，不进 D01、D02。
- **桌面优先查等待和复用。** 先分离布局等待与动画耗时；[Stevia S3](../../phosh/stevia/reports/stevia-s3-trace-20270102.md) 需同版 Phoc 0.59.0-1 源包，按层对齐请求、提交与销毁，不预设旋转和撤屏同因。ATL 应对照隐藏与销毁后再显示，同时核窗口可见性、回调次数和迟到事件；不再只测首关。

### 会话复核：谁测了，谁把验证留给了下一轮

**8 个执行会话有直接触机证据：3 个测目标行为，1 个取得路线反证，4 个只读前置或现态。另 2 个申请过但未获租。** 范围为 01-02 零点至 17:41（北京时间）启动或接续的本仓任务，跟踪在途至 17:54:39。按执行者去重，不计定时抽检、父审回放和只查宿主租约。会话列前八位，卡号默认省略 `t-20270102-`，派出的 worker 按卡号查 `taskboard show` 的 `report.session`。异常会话只用元数据与独立证据。

| 执行者 / 卡 | 直接证据与边界 |
|---|---|
| `01a2d42f` 建 `bbc6a5`，`12be6817` 实测 | [Phoc 归档](../../phosh/phoc/rotation/reports/phoc-438-ab-20270102-data/summary.csv)与 [JSON](../../phosh/phoc/rotation/reports/phoc-438-ab-20270102-data/summary.json) 26 组逐行一致，251 次，主对照 132；原件恢复。事件 8662 建卡、9138 结卡，中间无领取，attempt=0。板上没领卡不代表没跑，也没有该卡持板锁的证据。 |
| `08692b13` 自领 `2b2574`；`f4e8e8` worker | ATL [首窗](../../atl/reports/artifacts/atl-dialog-dismiss-device-20270102/events.txt)两按钮都是 1 点击、2 回调；[第二窗](../../atl/reports/artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt)两次重入、无按钮仅一次。后者执行/业务检查/恢复码 0/10/0，回放仍为 10。是 arm64 行为反例，不是实体手势，也不是后续修补件已上机。 |
| `99a2e9` worker | [B18](../../forensic/reports/h2-c1-early-cache-device-20270102.md) 09:20 单窗 1.407 秒否决 B17；事件 8388 已有实测，8394 写者退出冻结，8397 复核、8400 收单。不能按中断或三启动 0 组判未触机。 |
| `363d4f0c`、`e0e1de8f` 和 `9dc4eb`、`160702` 的两名 worker | 00:28 租约内 who、SSH 读生产槽与屏态（会话回执，非正式基线）；05:00 [桌面与 GI](../../kernel/daily-next/display-input/reports/d02-production-20270101.md#桌面会话与-python-gi)；09:30 [输入与投影](../../ime/reports/input-preflight-device-20270102.md)；11:59 [PMS 与 cell 合窗](../../ime/reports/droidloom74-ime-prod-readonly-20270102.md)。都不等于候选或交互验收。 |
| `10b932d3` 派 `e34c9f`、`8e9461` | 派前见空，10:58:16、11:12:39 派出（事件 8968、9041），到[实际申请](../../ime/reports/artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L1-L11)相隔约 6 分 16 秒、12 分 54 秒。其间 `12be6817` 分别在 10:59:07、11:20:37 启动两段 Phoc 独占测试。两单各等 60 秒，0 查询。第二单所写“该窗口已结束”不等于整项结束，不是 worker 拒测。 |

**执行卡与实测会话怎么对应。** 从 `taskboard list --all --archived` 的 306 张卡中，按新卡号及领取、派出事件核得 **23 张**（22 次 `dispatch.spawned`、1 次自领）。7 张真机单中 5 张取数、2 张未获租；16 张离线单中 9 完成、5 失败、2 中断。5 张取数单加上未走领取的 Phoc、跨日 D02 现态和独立 GI 清点，就是上表 8 个执行会话。

### 谁开始连续只派离线任务

**从 `7a485cff` 的第 4 批开始，不是统一简报改成了禁上机。** 12:40–17:25 对照保活日志与启动审计，8/8 次自动协调都是新会话（`parentSession=null`、`reused=false`），均投递同一份 1,803 B 轮值简报（`6456586d25` 版），明确允许持锁派真机。`posted` 只证明投递。时间线如下：

- 12:45 `198374a6` 只派 ATL 离线单 `8c69c6`，但 13:31 `312f8b1c` 又混派 `cfa583` 离线和 `f4e8e8` 真机（事件 9483、9485）。13:45:34 给 `eb4d84c5` 的“只做宿主离线”限于[调度脚本设计](hw-scheduler-decision-20270102.md)。14:00 因模拟传输仍持双锁给 D00 标“不派”（9553），14:17 另记调度首窗（9559）。均不是全仓停令。
- 14:25:59 `7a485cff` 明说“再选能独立推进的离线工作”，14:28:01 建两单（9577、9578），14:28:33 派 D00 退场与 ATL 候选（9582、9584）。ATL 候选复用失败后才在 14:51 标“不派”（9607），不能倒作 14:28 的理由。
- 15:07 `017f3874` 判断“51 张待测登记里没有可直接派发的真机窗口”。此后 `b55aa9d3 / 000aec00 / eb835ac0 / 1441df16` 也只派离线。**不能直接派现有登记卡，不等于不能另审独立只读前置。** 未证实当时具体哪项已满足全部准入。

14:28–17:30 六轮协调共派出 **11 张，全限离线**（D00 5、ATL/GTK 3、调度 3）。执行者无权改做真机。离线工作揭示了对端仍在写、弹窗复用失败等反例，但未见同批入口串联验证。[D00 与 D02 要求同一路径下的文件有不同内容](../../kernel/build/reports/daily-h09-review-20270102.md#同一批的窗口不能同时满足两个原型)，不能把新批未上机全归因于提示词。

### 提示词和结论从哪里变严

用户明确[允许派真机](unattended-device-decision-20261231.md)（01-01 21:03，`1c33afae`），又要求每轮未测项留卡（`859a320a`，`3d7165ba8a`）。**留卡不等于一律禁派，父会话分配窗口也不等于用户逐次批准。** 下列按可核对的规则、交接和执行记录归因，不推断动机，不增加停令。

1. **夜间目标没有送到接班人。** `9dc098e6` 把优先实测生产 Linux 的任务排给自己，21:56 结束。01-01 22:00 至 01-02 08:00，用户服务 `elden-night-20270101-{work,report}` 日志显示 10 次推进、1 次收尾（07:40）全投到该会话；复核时 11 个对应文件仍在 pending。同期保活服务另建 19 个会话，按创建时间逐一匹配，可核开场的 17 个都是 `f5709d96b5` 的通用“已授权的待办”，另 2 个只核元数据。不能说 19 个会话都拒绝了实测指令。预约举例的 [vkcube Wayland 支持](../../kernel/daily-next/display-input/reports/d02-production-20270101.md#程序与包)仍未在生产机证实；[宿主软件渲染](../../kernel/daily-next/display-input/reports/d02-render-20270101.md#为什么不能用枚举fps-或超时证明用卡)不能代替。
2. **交接把协调责任写成人工条件。** 01-01 `d52f16ef` 限定七单收验时不追加上机；`1c33afae` 随后按用户澄清派了生产只读两单。01-02 `363d4f0c → c0bd3c20 → c491324a` 三次在交接 `human` 栏写入“缺父会话窗口”，最后给 `198783c0` 的范围缩为仅离线收尾；`fe023c4f`、`20e9b51a` 的收尾也限定离线。[D 卡共约](../../kernel/build/drafts/vk214-daily-acceptance.md#真机共约)自 `cd3d069ed7` 起就要求父审。实体手指和观感要人，组织审查、打通入口和独立只读核查不因此变成人工任务。
3. **板锁没有随工作交接。** `t-20270101-acffe4` 事件 8119：00:25:18 `363d4f0c` 领 `device:1`、TTL 4 h；8120 已说明无候选窗口。之后 9 个会话更新验收文字，未见任务板转交或续租；04:46:25 因过期冻结（8193），04:47:53 `e159626e` 复核转 blocked（8195）。领取至复核 **4:22:35**，不是物理租约占用时长，也无证据证明整段有人排队。该会话正确清了占位，但把后续父审和现场人员一起列给用户；下一会话即完成独立生产只读。
4. **把整项门槛套给了可单独核查的前提。** 06:05 `714d52b1` 据几张受限卡得出无安全分支；06:40 `deca3189` 重跑 B7/B11/B13/B15/B16，没有提出独立只读判据。`67601ecc / 1c77ffd5` 的挂载和 LUN 对照有独立价值；`2673523c` 已区分主动查询与缓存，也明确提出要核生产缓存，但先按[仅接受 NAA](../../forensic/reports/h2-c1-early-root-20270101.md#b17-缓存-vpd-与主动查询)完成 14 次 QEMU 对照。09:13 `d617d937` 拆出 B18，不开 RAM、不碰原停令就取得反证。可改进的是验证顺序，不能倒推凌晨已有同等准入。01-01 `e50d5d26` 的 [A4.C 真机回退](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md#真机记录)另算，健康配对 0 不等于没启动。
5. **登记被扩成一律拒派。** `c5da1556` 发现旧检查会放过正文只登记的 D00、Stevia 两卡，10:32 在 `f397aa867c` 把限制扩大到所有带标记卡，写入 skill、脚本和测试。11:44 `af23e564` 沿用该判断，11:46 用户明确可持锁派，11:52 另派单窗 `160702`（不是直接派登记卡），12:01 `c0dd12e9a3` 改回逐卡检查。取各版 `check(..., selected=True)` 离线对照：同一张锁、目标、预算齐全且无停令的标记单窗，在 `7354f6864d → f397aa867c → c0dd12e9a3` 依次为放行、拒绝、放行；正文只登记的对照为放行、拒绝、拒绝。以上为历史行为，现行见[批量选卡](#批量选卡)。

   **25 张有锁登记专用卡中，24 张在改规则前已自限。** `3a1a92af / c5da1556 / 312f8b1c` 分别于 08:39–41、10:26、14:17 新建 15/9/1 张以“本卡只登记”开头的有锁卡。前两轮用户要求是整合标记和整理规划，不能因当轮没上机归责。当时逐张检查 51 张登记，13 张唯一结构拒因是 `registration-only`（前两批各 6，另 1 张跨日）。这不证明 13 张都具备实物、权限或恢复条件。
6. **本地缺件被留作下一轮前置。** `c5da1556` 给 `980a20` 加了禁网络；`198374a6` 12:59 [核的是本地缺同版源包](../../phosh/stevia/reports/stevia-s3-trace-20270102.md#派前核对-debian-源包)。后续未见独立取源交付。复盘只读查 [Debian 同版 .dsc](https://deb.debian.org/debian/pool/main/p/phoc/phoc_0.59.0-1.dsc) 得 200，Source=phoc、Version=0.59.0-1；原包、签名和 Debian 差异包 HEAD 均 200，长度 851428/833/19920 B 与清单一致。未下载附件或验签，不证明当时网络或构建可用。缺本地件不是必须由人提供。
7. **首错停被用到离线准备错误。** 当时的轮值简报在真机条款要求首错停。离线卡并非一直加严：`017f3874` 的 `1cb4d3` 已写“非预期错误”，`b55aa9d3` 两单写“非预期反例”，`000aec00 / eb835ac0` 后四单又写“非预期错误”。下表 `bc24b5 / 4dccd6` 在路径、编辑出错时停下，`8fb433` 在检索出错后继续，后续结果不签收。对照[早班 S3](../../phosh/stevia/reports/stevia-s3-trace-20270102.md#版本和本轮实测边界)遇正则错误后按字面重查。现行[轮值简报](../../.agents/skills/elden-decision-review/references/workspace-round.md)允许纠正无副作用的准备错误，不追认历史失败结果。

复盘建议：预约要核对**实际接班会话是否收到**，不以 `queued` 为准。交接时写清限制来自哪条用户要求、哪张卡或哪次实测，适用到哪一步、由谁解除。下一轮先查能单独验证的前提，不把整卡的现场条件照搬下去。

## 五分钟轮值与首轮派发

- 用户级 [timer](../systemd-user/elden-workspace-keepalive.timer) 启用时全天每五分钟调用一次 [oneshot](../systemd-user/elden-workspace-keepalive.service)，不补跑错过的时点。沿用 pi-auto 的用户单元模板，不把仓库加入全局开机清单：仅开 TUI 不能判定其它会话，也不能靠邮箱启动离线项目。[检查脚本](../scripts/pi-workspace-keepalive.mjs) 对本仓加锁，遇本地或 Hub 在线会话（包括空闲）、任务板预留或在途 worker 则跳过；任务板读取失败或 Hub 视图不完整不拉起。只有空窗才通过 pi-peer-agent 新建一个会话，投递[轮值简报](../../.agents/skills/elden-decision-review/references/workspace-round.md)并回查。定时器不直接操作设备，不回收租约，不启用自动补槽。
- 01-02 11:50 CST 部署，用户管理器 linger=yes。手动触发和 11:55、12:00 两次自动触发均识别本仓在线 1、未重复开会话。真实 CLI 干跑计划为 spawn；[隔离回归](../scripts/test-workspace-keepalive.mjs) 11/11 含空窗、单次投递、互斥、残留行与失败拒绝，未在有会话时强造空窗。
- 前两单 `e34c9f / 8e9461` 各等 60 秒、0 获租、0 查询。收验 [Phoc #438](../../phosh/phoc/rotation/reports/phoc-438-budget-ab-20270102.md) 后不再排旋转：主样本 132 次，黑帧 779/0/0/0，含预算及首轮的归档数 251，非回执的 260。11:48 [B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM 两件摘要吻合，[全链](../scripts/qemu-full-chain-smoke.sh) 4/4；11:51 设备、队列及板锁均空。11:52 两单按预览各派出一次，回读 `device`、`elden-h09-pack` 各 1/1；板锁不等于获租。

以下为当时的安装记录，单元默认仓在 `%h/y700-elden`。定时器按用户要求保持关闭，不执行下列启用步骤：

```sh
u=elden-workspace-keepalive
install -Dm644 -t "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user" device/systemd-user/"$u".service device/systemd-user/"$u".timer
systemctl --user daemon-reload && systemctl --user enable --now "$u.timer"
systemctl --user list-timers "$u.timer"
journalctl --user -u "$u.service" -n 6
```

## 当日执行记录

| 顺序与任务板编号 | 交付及停止条件 | 接回原卡 |
|---|---|---|
| 首轮 · 生产只读 `t-20270102-160702`，18 分钟 | 11:59:55–58 CST，独占与桥锁同窗，前后同 boot、Linux `_b` vk189、Off/4；退出 `leased=0 free=1 queue=0`，板锁释放。两份证据只算 1 窗。 | `77a282 / 435c54`；只读不代签 Wi-Fi 入口和中文上屏。 |
| 首轮 · 内核构建 `t-20270102-c1a424`，90 分钟 | [D00 外层与独立撤销](../../kernel/build/reports/daily-d00-window-20270102.md)初版 36 例，父审抽跑 12 例。删 NEG 串口日志仍返回 0；补[逐臂文件核验](../../kernel/build/pitfalls/sessions/982-d00-q01-log.md)后全跑 40/40，独立撤销 3 例读回、14 例保留隔离，80 行 argv 与读回一致。 | `d8eecf`；仅隔离实现，未放行 D00。 |
| 2 · ATL 离线 `t-20270102-8c69c6` | [三臂观测](../../atl/reports/atl-dialog-dismiss-device-20270102.md#三臂来源观测)：宿主两窗按钮 4/4 在原生关闭返回前同实例重入，两次请求各派发一次；无按钮 `hide()` 2/2 只派发一次。[父审](../../atl/reports/atl-dialog-dismiss-device-20270102.md#派前复核1328-cst)另建副本，7 个 class、原 dex 和新两件摘要相符，复跑 55 行相同，普通及优化各 5 组。 | `c48902`；原 arm64、新宿主均 rc=10。缺行、异实例拒收，不把宿主机制写成真机原因。 |
| 3 · ATL 真机 `t-20270102-f4e8e8`，45 分钟 | 13:46:48–13:47:05 CST [arm64 实录](../../atl/reports/atl-dialog-dismiss-device-20270102.md#arm64-三臂实录) 55 行，两个按钮均在首次原生关闭内重入，两请求各派发一次；无按钮 `hide()` 仅一次。[恢复记录](../../atl/reports/artifacts/atl-dialog-dismiss-trace-20270102/arm64-window.txt#L44-L64) 5 份快照摘要与 PID 相同，Off/4，私有目录消失，租约释放。 | `c48902`；取数 0、检查器 10、恢复 0。按钮恰一次 **0/2**，无按钮 **1/1**；不将插桩结果归因为 !383 引入。 |
| 3 · H09 离线 `t-20270102-cfa583`，75 分钟 | [原版控制器](../../kernel/build/reports/daily-d00-window-20270102.md#原版控制器的前台退出不等于传输退场)：正常上传 11/11；落位失联、stage 丢回执、超时首错 1/255/124，均未重启、重发或交接。超时 61.002 秒后前台已退，SSH 桩仍持锁，专项非零；不与原 40 例合计。 | `d8eecf`；[退场反例 #983](../../kernel/build/pitfalls/sessions/983-d00-transport-lock.md)保留，后继只核本机进程与锁。 |
| 4 · H09 离线 `t-20270102-7d9a32`，75 分钟 | [本机退场](../../kernel/build/reports/daily-d00-window-20270102.md#本机传输退场与双锁复核) 5/5，原 40 例另计。父审复跑超时 124/65、TERM 143/65；两次在隔离销毁前额外进程均为 0，原锁可取 2/2。 | `d8eecf`；模拟端仍留四件、已装条件和隔离。先独立核实失联后写入边界和恢复，不派真机。 |
| 4 · ATL 离线 `t-20270102-670085`，60 分钟 | [同 APK 各一窗](../../atl/reports/atl-dialog-dismiss-device-20270102.md#宿主候选与后继关闭反例)，B 首关 3/3，但原对象再显示后直接关闭，回调到了，1.5 秒后仍可见，后继 0/1。A 也仍可见，末标后另有 105 次回调，`fatal=1`，不签完整来源。 | `c48902`；父审重建摘要相符，A/B 均拒收，保留失败，不重派。候选 arm64 0/3。 |
| 5 · H09 离线 `t-20270102-1d45a2`，65 分钟 | 事件 9691 后保留 blocked。[父审实跑](../../kernel/build/reports/daily-d00-window-20270102.md#写入回执必须逐字节确认)：旧版空回执会误删上传、CRLF 会放行模拟重启。逐字节核后异常 8/8 保留四件和隔离，完整 1/1。 | `d8eecf`；[回执 #986](../../kernel/build/pitfalls/sessions/986-d00-guard-receipt.md)不签远端恢复。交接文件漂移拒收后原矩阵 41/41，退场 5/5，分列。 |
| 5 · GTK4 离线 `t-20270102-1cb4d3`，50 分钟 | [默认臂 1 窗](../../atl/reports/atl-dialog-dismiss-device-20270102.md#独立-gtk4-首关与再显示中止)：首次关闭后窗口退出顶层列表；第二轮 `present` 前快照后 SIGABRT，第二次关闭、隐藏臂均 0，拒收。 | `c48902`；先补异常诊断的脱敏留存再审。保持失败，不重跑，不归因 !383。 |
| 6 · H09 离线 `t-20270102-0472d5`，65 分钟 | [独立写者 1/1](../../kernel/build/reports/daily-d00-window-20270102.md#双锁可取时写者仍在)，首错 255、清理 65。原两锁可取时仅标记 1/3，写者随后写完 3/3，观察者收 7 B、控制端收 0 B。父审复跑 6 行逐字相同。 | `d8eecf`；写完不等于已撤销，回执不明保留隔离。 |
| 6 · GTK4 离线 `t-20270102-5295f9`，50 分钟 | [异常诊断](../../atl/reports/atl-dialog-dismiss-device-20270102.md#离线异常诊断和清场)合成 13/13 后，父审发现服务计数缺失会掩盖原事件缺行。补组合回归后普通、优化各 14/14。 | `c48902`；不启动 GTK4 或 ATL，不推测原 150 B 内容。 |
| 7 · H09 离线 `t-20270102-bc24b5`，65 分钟 | [预检](../../kernel/build/reports/daily-d00-window-20270102.md#对端写者互斥预检) Git 路径错误，16/18，stage 0 次。父审另核 18/18，[同一标记上的写者互斥](../../kernel/build/reports/daily-d00-window-20270102.md#同一标记上的写者互斥) 1 次：写至 1/3 忙，尚未取锁和写完 3/3 均可取；换同字节新 inode 拒收。轮值复跑 6 行与归档完全一致，不加分母。 | `d8eecf`；仍缺阻止迟到写入、真实对象锚和独立恢复。 |
| 7 · 机械调度离线 `t-20270102-bdfdd4`，55 分钟 | [限定首读](hw-scheduler-decision-20270102.md#限定首读的隔离对照)事件 9878 冻结、9887 复核后保留 blocked。轮值独立实跑补丁副本每轮 14 例仅调 SSH 桩、18 例不调客户端。原件忽略新参数，仍枚举 adb，断联还查 fastboot。 | `818f60`；补丁未应用，不把私有桥和桩退出当生产退场。 |
| 8 · H09 离线 `t-20270102-4dccd6`，65 分钟 | [封闭草稿与首错](../../kernel/build/reports/daily-d00-window-20270102.md#同轮准入封闭草稿与首错)：编辑范围重叠被拒，未运行候选。新时序 **0/2**、stage **0 次**。父审核 `0a873d7e0e` 四个路径、旧输入 21/21 和草稿摘要相符，专用锁释放。 | `d8eecf`；保留失败，不重派。封闭在先须拒迟到写者，写者在先须报忙，另缺漂移拒收。 |
| 8 · 机械调度离线 `t-20270102-8fb433`，55 分钟 | [外层中断](hw-scheduler-decision-20270102.md#限定首读的外层中断)：准备阶段 `rg` 正则报错后未停。父审只核 `ba7165e61f` 四个路径、输入 4/4、脚本摘要及[随后三例](artifacts/who-supervisor-20270102/summary.txt)：首码 0/124/143，清理均 0，各重取原模拟双锁 2/2，额外 PID 0。 | `818f60`；三例不计验收，不重跑。真实传输、板方独占和跨入口冻结未证实。 |
| 关停前派出 · 调度离线 `t-20270102-e55e54` | 17:30:58 派出、17:54:39 收单（事件 9977、9995）。[私有锁改名](hw-scheduler-decision-20270102.md#私有锁必须核原件)旧版误收，改核原件后普通与优化各 45/45。额外链接检查脚本报错，不计验收。 | `818f60`；只验私有模拟，生产 0/1。 |
| 草稿 · 桌面 `t-20270102-980a20`，60 分钟 | [派前核包](../../phosh/stevia/reports/stevia-s3-trace-20270102.md#派前核对-debian-源包)确认 arm64 ELF 1/1 与 S1 一致，但本地 .dsc 只有 0.58.0-1 和 0.59~rc1-1，未派。先补 Debian Phoc 0.59.0-1 同版源包，再走[指定入口](../../AGENTS.md)。 | `f125bd`；插桩 newim、mapped 各 0/1，实体 0 窗，不以二进制或合成流替代。 |

13:28 CST，同批 B01 IMAGE/SLIM 前后校验相符，全链 J1–4 4/4，只作 ATL 窗口安全对照。13:31:08 设备调度 `leased=0 free=1 queue=0`、设备板锁空闲；本仓 headless 预览仅 `cfa583 / f4e8e8`，两单执行者和板锁各回读 1/1，不代表已获租或有实测。当时 `d8eecf` 仍只登记（事件 9489）；14:00 加“不派”后，当时选卡检查拒绝 `do-not-dispatch`；旧 B02 模块清单与 UTS 1522/1522、旧 Q01 日志 10/10 不抵新批。**第一场候选相关窗口只做生产 D00**，须另审非桩入口和实际传输、未收到回执时的隔离与恢复、同批 B01 完整模块、B02 和 Q01，再定单窗。生产只读不占用 D00 额度。

14:28:33 CST，第 4 批本仓 headless 预览与实际各 2/2，只有 `7d9a32 / 670085`。两单各用一次预算，回读 `elden-h09-pack / elden-atl-dismiss` 各 1/1；14:30 首报 2/2。15:01 两单均已回报，两把专用锁均已释放。未动生产设备、定时器或自动派发。

15:11:43 CST，第 5 批本仓 headless 预览与实际均仅 `1d45a2 / 1cb4d3`，两单各 1/1，分别持 `elden-h09-pack / elden-atl-dismiss`。15:13:09 首报：前者核 7/7 输入摘要及四类命名空间隔离，后者核两树 JNI 文件摘要一致和 GTK 4.22.4。15:19:53 H09 唯一写者消失，核退出和落盘后 15:23:16 复核解冻，未重派；父会话另验上述代码。15:32:31 GTK4 报失败，回放 11 行在第 12 行拒收。两把专用锁均已释放，原卡不派。[索引检查](../scripts/test-report-links.py)首跑发现设备索引漏列空窗调度正文，补直链后 2/2。

15:49:23 CST，第 6 批仅派 `0472d5 / 5295f9`。本仓 `headless --limit 2` 预览与实际一致，两名执行者各 1/1，回读 `elden-h09-pack / elden-atl-dismiss` 各占 1/1。15:50:35 GTK4 首报核原 11 行和第 12 行拒收；15:51:00 H09 首报核 17/17 输入、四种命名空间和三件只读控制器文件。16:12:15、16:15:47 两单分别回报，核提交 `e1f6959360 / 8ae8814c06` 各 4 个限定路径，专用锁均已释放。未提升任何待测卡，未开启自动补槽。

17:01:43 CST，第 8 批本仓 `headless --limit 2` 预览及实际均仅 `4dccd6 / 8fb433`，两名执行者各用一次预算，回读 `elden-h09-pack / elden-who-scope` 各占 1/1，设备板锁 0/1。17:04:22 两单均首报。17:14:13、17:19:10 分别报失败，两名执行者均退出，两把专用锁均释放。准备阶段也须逐项核返回码，不串接无关末项掩盖首错。未开启自动补槽。两单均不抵扣真机分母。

## 队列口径（含关停后在途收尾）

- 本仓非终态 **64**：51 张上机登记、2 张中断的离线执行卡（H09、限定首读）、1 张 S3 离线草稿、8 张其他条件或边界记录、2 张未获租的生产只读执行卡。上机登记 48 张 `new`、2 张 `blocked`、1 张 `todo` 等双依赖；30 张有设备锁，21 张旧草稿无锁。`bbc6a5` 已另结。终态旧卡按 `keep=10 / older-than=0` 轮回归档 214 张（只置 `archived_at`，原行和事件保留）；另有 3 张此前已归档。
- [机械调度首窗](hw-scheduler-decision-20270102.md#首个实机小窗的上线清单非执行指令) `t-20270102-818f60` 不派。独立宿主模拟优先级、忙转空、串行消费、恢复与分批收验，补[短预约唤醒](../pitfalls/sessions/984-hw-scheduler-wakeup.md)及[中断初始化拒收](../pitfalls/sessions/985-hw-scheduler-init.md)后普通和优化各 36/36，加上锁对象回归后各 45/45。脚本未接入真实设备，不能用模拟结果抵扣生产验证。
- [批量选卡](#批量选卡)取代原派前单窗规则；本节统计是关停时快照。
- 两份 12 月 26 日清单按正文去重 **64** 个编号：33 张 `done/pass`（仅原范围）、6 张取消、24 张草稿、1 个查无卡号。缺号 `t-20261226-d3a96f` 对应五条 E 门，草案与自测在 `6d7f60ab1f` 已退役，不重建。旧表见 `9ec0be0735`，已移除重复派单清单。取消不计通过：如 [0019 复验](../../kernel/dts/reports/dts-hardware-audit-20261222.md)有原件，[iio 单件](../../sensors-userspace/reports/iio-3.9-4elden-deploy-20261228.md)不能代签 [libssc 独立试验](../../sensors-userspace/reports/libssc-disable-device-20261228.md)或两件联合部署。
- 四张历史草稿按 01-02 用户清理要求强制取消，原行与事件保留：`3b39a0` [p71 重叠复现](../../uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md)、`7b3f9a` [iio 已报](../../sensors-userspace/reports/iio-421-integration-20261230.md)、`b5321d` [P10 清点 41 项](../../phosh/shell/reports/phosh-packages-device-20270101.md)、`383f8b` N5 设计。P10 的 29 个在机、9 个另有候选、3 个无 policy 不是补装指令；Stevia 无 divert/hold，覆盖风险未解。
- 其余 8 张：A4.F 专项门 `ad4e83`；[GTK 角色接口](../../upstream/versions/upstream-watch.tsv) `7ca443` 等接口变化或征测；[ATL 真 OpenXR 只读核查](../../atl/openxr/reports/openxr-runtime-preflight-20270102.md) `164342`：本地模拟新增 5 包、5,194 KiB；默认前缀含模拟返回标记，缺同批 ART、APK 和可用 runtime，0/2，未下载安装；原厂系统、布局与游戏专项 `47480d / 2d0aad / 117083 / d9b3d8 / 10a322` 不排入 Linux 测试，不解除停令、不改变引导。[开机向导](../../Android/archive/reports/zuxos-boot-scope-decision-20261231.md)不立项。

## 补齐的条件与现场项（10 张）

| 登记卡 | 为什么不能用现成记录结单 |
|---|---|
| P8 `t-20261226-77a282` | [#1378 维护者回复](../../phosh/drafts/external-drafts-20261220/SENT-20261220.md#L67-L69)明确启用 PMS 面板，反对 Phosh 回退。[现装 0.59.0-1 同摘要程序](../../phosh/pms/reports/pms-panel-prod-readonly-20270102.md#p8-离线核对注册函数和内嵌模板)注册函数只有 `bti c; ret`，控制中心占位页初始禁用 6/6，模板无 `applications`。核发行补丁和可回退件后另测 Wi-Fi 落页 0/1 与三项回归；[旧 T138](../../phosh/pms/reports/t138-pms-gcc-panels-20261217.md)不能代替当前套件。不重发、不替用户选装。 |
| Phoc `t-20270102-fdb2d3`、GRUB `t-20270102-103104` | [实物抽检](human-device-batches-20261226.md)分开：双输出/动态热插拔 H1/H2 0/2，菜单按键与看屏 0 窗。不是 Stevia 事务或 p71 复现。无实物和专项窗口不派；观感不单独开工单。 |
| pstore `t-20270102-b30616` | [B2 纯 bootconfig](../../kernel/reliability-next/pstore/reports/pstore-b2-20270101.md)仅 QEMU。缺真实保留、裁尾与模块晚探测，须独立安全载具与专项窗口，不触发 D23。 |
| APSS `t-20270102-fefbed`、SCMI `t-20270102-d6287c` | [reserved](../../kernel/reliability-next/watchdog/reports/apss-decision-20270101.md) 0/3，先排除板端覆盖，禁启动默认风险负例；[CPU](../../kernel/reliability-next/cpu-opp/reports/scmi-decision-20270101.md)另固定 disabled，缺有无表首错、两簇实频与带宽配对。 |
| Iris `t-20270102-de6fdc` | [旧组合](../../kernel/reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md#L54-L66)独立冷→暖 10/10，连续第三跳日志 0/4，不能混算。[新草稿](../../kernel/display/drafts/iris-shutdown-b2-20261231/README.md)缺 3/3 IRQ 前提，禁止启用；[生产硬解](../../kernel/daily-next/media/reports/iris-vk212-20270101.md)也不代签退出链。 |
| GPU `t-20270102-0f8829`、灯控 `t-20270102-5f5c5a` | [生产绑定](../../kernel/reliability-next/gpu-thermal/reports/gpu-bindings-20261231.md)32/32，候选另核实际档位与跨 bin；[关断重试](../../kernel/reliability-next/flash/reports/flash-stop-decision-20261231.md)24/24 仅主机，缺独立断电测光台架，不向平板注错。 |
| 换基父项 `t-20270102-107964` | [保留检查](../../kernel/mainline-next/baseline/reports/repin-decision-20270101.md#L68-L72)17 文件中 6 缺行，不起试迁 W。只按最终选入增量核 DPU、DSC、DSP 回包、[限流](../../kernel/reliability-next/charge-limit/reports/icl-replay-decision-20261231.md)等，不把主机请求序列当电流，不提前展开整套重复卡。 |

## 早班收验（09:04–09:55，UTC+8）

**收回 5 张执行卡（派出 4、自领 1），其中 3 次真机窗口、2 项离线审阅；回填 10 张原卡，未用前置或反例签收整卡。** 真机先后使用同一台 elden，核过同批 [B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM，[QEMU 全链](../scripts/qemu-full-chain-smoke.sh) J1–4 4/4 只作安全对照。3 窗均核同窗前后 boot 不变、Off/4 和租约释放；无 RAM、刷写、在役件替换或 A4 实验。

| 执行卡 | 结果 | 原卡与下一步 |
|---|---|---|
| `t-20270102-99a2e9` 生产只读 | [B18](../../forensic/reports/h2-c1-early-cache-device-20270102.md)缓存 2/2 一致，只有 LU EUI，合格 NAA 0；B17 拒收。 | `t-20270101-906553` **停止按 B17 推进**。先有独立的 LU 与分区预期再另审，不能靠扩测 QEMU 补齐。见[踩坑 #980](../../forensic/pitfalls/sessions/980-b17-device-first.md)。 |
| `t-20270102-9dc4eb` 生产只读 | [输入与传感器](../../ime/reports/input-preflight-device-20270102.md)：Stevia 在役件是本地 overlay，非 !350；语音桥在，监听归属未证实。Droidloom 74 的 IME、传感器投影声明分别 1、0。 | `t-20261226-36ef1d`、`t-20261226-742db7`、`t-20261226-435c54`、`t-20261226-8bd3a3` 只核前置；不据此认定手指、语音、中文上屏或 HAL 注册与样本。 |
| `t-20270102-2b2574` 自领、私有无头环境 | [ATL !383](../../atl/reports/atl-dialog-dismiss-device-20270102.md)：OK、Cancel 各一次应用内点击，同实例各 1 次 onClick、2 次 onDismiss。 | `t-20261226-c48902` 重复通知未解，恰一次 0/2；仅有新观测点或候选再测，非手指测试。 |
| `t-20270102-552319` 离线 | [H09 重建](../../kernel/build/reports/daily-h09-review-20270102.md)历史摘要 12/12，普通、优化各 8/8，新批启动及独立恢复入口 0/4。 | `t-20270102-d8eecf`、`t-20270102-bb9849`、`t-20270101-acffe4`：先补新启动和恢复，D02 另缺非桩探针及操作者。 |
| `t-20270102-38d778` 离线 | [Stevia S3](../../phosh/stevia/reports/stevia-s3-trace-20270102.md)补丁正反套一致，合成 12、拒绝 58，插桩实跑 0。 | `t-20270102-f125bd`：缺同包插桩复现和实体撤插，不认定超时归属。 |

## 日用核：先审新执行器，再测同一批（10 张）

[原批签收 15/22](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/accepted.tsv)到 [D00 4/4](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/result.md)、[D01 3/3](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)。vk218 依赖临时用户态条件，不与[早一批 2/3](../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md)拼样。[旧 H09](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/H09/launch.sh.txt#L11)只接 D00/D01；[新原型](../../kernel/build/scripts/launch-daily-d02.py)只检查和隔离演练。旧批助手列出 D02–07 是依赖满足，不是实机入口。先审新 H09、实际跨机传输与失败恢复，另开 RUN，复核 B01 同包制品及完整模块、B02、Q01；按[真机共约](../../kernel/build/drafts/vk214-daily-acceptance.md#真机共约)给定窗口，同机串行。下表是**新批**缺项，不撤销旧记录。

| 卡与任务板编号 | 待测范围与前置 |
|---|---|
| D00 `t-20270102-d8eecf` → D01 `t-20270102-bb9849` | 新基线 0/4，本机传输退场和坏回执拒收均不证明远端恢复，不派。三次独立 RAM 启动、健康与回生产 0/3。旧 D01 不证明断电冷启或日用资格。 |
| D02 `t-20270101-acffe4` | 保留 3 项旧前置，追加新 D01。渲染 0/2、亮度 0/3、五点 0/10、双指和滑动各 0/1、灭亮 0/20；键盘与面板观感未证实。另核跨权限 SSH、120 秒采集、5 秒关窗和退出清理。 |
| D03 `t-20270102-84f310` | 同批 D01 后；声学 0/3、马达 0/2，需现场同意测试音与录音，分辨左右和实体振感。 |
| D04 `t-20270102-c7faa1` | 同批 D01 后；Wi-Fi 0/3、蓝牙 0/2、并发 0/1。需 AP、对端及实物，不走 USB 替代。 |
| D05 `t-20270102-745368` | 同批 D01 后；充放电各 0/12、温控、双口双向实传、支持口 DP 0/2，需独立控制与接线。 |
| D06 `t-20270102-e78597` | 同批 D01 后；双摄独立开流 0/6，Iris 两种码流各 0/24 帧，核实出帧与硬解。 |
| D07 `t-20270102-ea6617` | 同批 D01 后；旋转 0/8、光感 0/3、Binder 0/2、UFS/卡及取证服务，只核恢复通道，不触发崩溃。 |
| D08 `t-20270102-c2c569` | D02–07 同批全过后真挂起 0/5，需唤醒和救援手段。其后 R00 是独立审阅，不另算设备卡。 |
| D09 `t-20270102-81f62d` | D02、D05 后可选；两核每项各至少 3 个有效样本，未做不阻断 R00，实测回退不得隐去。 |

**D02 已有的生产对照。** 生产机 3 次：[节点与工具清点](../../kernel/daily-next/display-input/reports/d02-production-20270101.md)（4/4 工具、1 render、1 DSI、1 背光、1 SPI 触摸）、[会话探针](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md#真机只读会话探针)（未发 SetActive）、[GI 与桌面归属](../../kernel/daily-next/display-input/reports/d02-production-20270101.md#桌面会话与-python-gi)（2 个套接字、3 项服务）。各窗前后均 Off/4，不能沿用为候选 On/0 起点。

[H09 隔离 238/238](../../kernel/build/reports/daily-d02-window-20270101.md)含四段失联 28 例，4 例释放、24 例继续隔离；DPMS 采集从旧 90 秒改为单独 360 秒，非实测保证。[控制器退出与目录清理](../../kernel/daily-next/display-input/reports/d02-touch-20270101.md#控制器退出与控制目录清理)另验私有 GTK 24/24、双 UID 初轮 29/30 后两轮各 30/30；[原始字节回执](../../kernel/daily-next/display-input/reports/d02-touch-20270101.md#操作者回执原始字节)17/17，82 次跨 UID 读回拒绝。专项不相加；身份、退出或清理未证实不重启。

## USB 与取证：早期、晚期和健康配对分开（12 张）

- **HW-03 父项** `t-20261229-02f2ae` 不直接派。**A4.C** `t-20270101-393d8e` 的首次写前停止是旧尝试；[新入口真机记录](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md#真机记录) C0 恢复读回 4/4、严格 LINE 2/4、全项 1/4。C1 探针前回退，另一次诊断到 SSH 不算。按 [C2](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核)不重开、不复用 STOP。独立救援及全备恢复等重新核准后，仍须新 C0 全过，C1 从其末次生产 UUID 接续。
- **早期 B7.HW** `t-20270101-906553` 不派。[B4 生产只读一次](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-snapshots-20270101.md)：仅诊断轮有快照，不能把 412 条锚点补给回退轮。[B11–17](../../forensic/reports/h2-c1-early-file-20270101.md#b7hw-后续上机)普通、优化各 53/53，三启动同根真机 0 组。[切根与父 LUN](../../forensic/reports/h2-c1-early-root-20270101.md)须核唯一挂载 ID、分区、父盘及独立 LU 预期；[B18 实测](../../forensic/reports/h2-c1-early-cache-device-20270102.md)缓存 2/2 仅 EUI，合格 NAA 0；[停止按 B17 推进](../../forensic/pitfalls/sessions/980-b17-device-first.md)，不扩大模拟矩阵，不主动读 UFS 串。缺标识就停，空槽不重发；无观察器、只采、采写分别核准。
- **晚期 K.HW** `t-20270102-5e941e` 条件项。[K3](../../forensic/reports/h2-c1-tail-qemu-20270101.md)两组 QEMU 各 9/9；新模块未入实机包，另审同包及恢复，不移植负控、不用诊断代 LINE，不推断旧帧写者。
- **A4.F** `t-20261231-11a02e` 保留 A4.C 和 `t-20270101-ad4e83` 双依赖。后者只记[专项许可与救援条件](../../kernel/usb/reports/h2-c1-constraint-drift-20270101.md)，不标为测试。**A4.N** `t-20261231-e1afb3` 只作原核 nosplash 备选，追加 0/1。均不自动执行。
- [H2 其余六张旧草稿](../../kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md#需再次上机的待办)：HW-01 `t-20261230-3c2850`、02 `t-20261230-835364`、04 `t-20261230-0d708a` 等 03；05 `t-20261230-c65589` 等 01、04；06 `t-20261230-432193` 先核隔离台架；07 `t-20261230-25616d` 等 02、05、06。保持禁止注入、双伙伴和换路的边界。

## 其他实物与现场条件（9 张）

| 任务板编号 | 证据与尚缺的实测 |
|---|---|
| `t-20270102-f125bd` | [Stevia 撤屏](../../phosh/stevia/reports/stevia-replug-20270101.md)候选 7/7 正常退出但 3/7 超时。[S2](../../phosh/stevia/reports/stevia-pending-20270101.md)复算同批 3/10，余 1 归属未证实；先用同包插桩核对 Phoc 每层计数，再测真实拔插、焦点与输入恢复。 |
| `t-20270102-28df52` | [WCN7861](../../kernel/mainline-next/wireless/reports/wcn7861-reentry-20270101.md)重进 16/16；1,023 个子集只有 16 个与全量消息相同。另核主线组合冷启、供电实际读回与双无线恢复，不能靠 D04 推断留票，不搬宿主注错。 |
| `t-20270102-9bc5a9` | [AW99706](../../kernel/mainline-next/display-input/reports/aw99706-probe-decision-20261231.md)主机 24/24；[断电首读与亮屏接管](../../kernel/display/drafts/aw99706-probe-b1-20261231/README.md#最小判别对照需上机)需独立台架和同板可逆方案，三臂各至少 3 次，不用 D02 暖启动代替。 |
| `t-20270102-69e410` | [N5 外接键盘](../../ime/reports/stevia-120-decision-20270101.md) 0/5，仅条件登记。先决定立项并有可关闭的实现及隔离回归；不重派设计，不授权投稿或部署。 |
| `t-20270102-cc32bc` | [耳机夹具](../../kernel/audio/reports/audio-headset-fixture-20261231.md)机检 9/9，HPH 环回和假麦 0/2，另缺物理插拔；需 line-in、保护负载、线材和信号源。 |
| `t-20261226-311adf` | [校时隔离 14/14](../../hostnet/reports/time-baseline-offline-20270101.md)，302 和 step 日志不证明设时成功。[现场](../../hostnet/reports/time-baseline-captive-portal-investigation-20261219.md#74-残余未做)仅 DNS 通、NTP 不通 1 次，仍缺强制门户与完全离线两种冷启。 |
| `t-20261226-824bd9` · `t-20261226-742db7` | [Phosh !2018](../../phosh/shell/phosh-2018/reports/phosh-2018-fixture-f5-f6-device-20261227.md)夹具不替代真旋转与手指；[Stevia !350 T4](../../phosh/stevia/stevia-350/reports/stevia-350-t4-a2-keydrag-20261228.md) 79/79 是注入，另核在役件、真手指与长按。 |
| `t-20261226-c48902` | [ATL !383 旧证据边界](../../atl/reports/atl-dialog-click-closure-gap-20261229.md)由首窗独立计数、第二窗插桩分别补证；[同实例重入](../../atl/pitfalls/sessions/981-dismiss-callback.md)不是同请求重复派发。[重入保护候选](../../atl/reports/artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L7-L13)未通过宿主同实例后继关闭。独立 GTK4 首关后丢失顶层登记，再显示中止，复用原因未证实。另有通过该门的可回退件再审，不原样补跑。 |

## 同步标记的 Linux 存量（9 张，非昨晚新增实验）

- 内核与平台：T124 压力复现 `t-20261226-8c761c`、[新拓扑开机加载](../../kernel/audio/reports/audioreach-topology-99-device-20261226.md) `t-20261226-4875f4`、D23 全链 `t-20261226-f4e11b`。分别不能用 D02 短跑、声卡重绑、[原 run9 转储](../../forensic/reports/kexec-warm-boot-panic-test-20261222.md#L83-L108)代签。不得据此写 boot 或触发崩溃。
- 应用与输入法：ATL !373–376 `t-20261226-5ec399` 仅按需；[正式补全延迟](../../ime/stevia-formal-ime/reports/stevia-formal-ime-57-comment-20261222.md#L106) `t-20261226-0903c8` 待实现；[当前根触摸三项](../../ime/TRAJECTORY.md#L29) `t-20261226-36ef1d` 已辨在役件，尚缺交互及录音许可；[Steam/Proton](../../gaming/TRAJECTORY.md#L29) `t-20261226-850072` 需本人登录窗口。
- [Droidloom 74](../../droidloom/reports/droidloom-74-upgrade-20261228.md)：[传感器](../../droidloom/sensors/reports/hal-delta-20261229.md) `t-20261226-8bd3a3` 未见约定投影或 socket，当前 -19 与注册未证实，启用仍需人在场；中文输入 `t-20261226-435c54` [现连只读](../../ime/reports/droidloom74-ime-prod-readonly-20270102.md)：74 宿主件 3/3、cell 2/3；默认 HostInputMethod、可用 2。先核同版字段格式，当前绑定和中文实输未证实。

## 旧回执与后继结果

**47 条待确认 → 0。** 23 条交付回执、2 条取消、1 条 A4.C 历史阻塞、21 条同伴回报。按同一交付去重，不按条数累加实验；确认回执不变更任务结果。

- 12 对回报属于[内核布局迁移](../../kernel/upstream/reports/kernel-layout-closeout-20261231.md)，[消费端规则已在主线](../../kernel/upstream/reports/kernel-layout-consumer-switch-20270101.md)，不重拣；另 9 份 B1–B3 备稿见[P0 复核](../../kernel/upstream/reports/vk216-p0-20261231.md)，pstore 以迁入后的路径为准，不等同于部署或外发。余下 11 条交付含上表相关前置、[单屏动画](../../phosh/stevia/reports/stevia-353-anim-20261230.md)、[旧 A4.0](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-recovery-20261231.md)、[独立锁告警](../../kernel/usb/reports/dwc3-v19-h2-c1-lockdep-followup-20270101.md)与 [ATL 8 项回读](../../atl/open-mrs-rework-20261226/VERIFY-CLOSE-20261231.md)。不重复投递。
- 两张失败卡保留。PMS !418 `efa116` 功能 6/6 但 Reset 触发一次 CRITICAL；[后继 b5930e](../../phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md) 6/6、CRITICAL 0。Stevia `ae6c46` 的[原 T4](../../phosh/stevia/reports/stevia-350-fixture-device-20261227.md)有 12 项不符；后继 79/79 使用逐键契约，不改旧判定。另有 [GTK !10837](../../phosh/gtk/gtk-10837/reports/gtk-10837-arm64-device-runtime-20261226.md) 和 [Droidloom 74 相机](../../droidloom/reports/droidloom-74-camera-20261228.md)实测，不沿早期缺件清单再派。
- 本轮离线复核：[布局](../../kernel/upstream/scripts/tests/test-kernel-layout.py) 9/9；[日用索引](../../kernel/upstream/scripts/tests/test-daily-next-links.py)首次因生产报告重复直链报错，合并生产和触摸重复条目后 8/8，5 叶 17 篇。H09 重建 8/8、S3 合成 12/拒绝 58、ATL 两臂各两次关闭（预期 rc=10），均非新增真机数据。当时的队列回归 9/9 是旧规则记录。

## 批量选卡

按用户要求撤销派单层的三项限制。`[需后续上机]` 只用于盘点；不解析标题、任务说明或验收中的停派文字，不要求 `device` 板锁，不按其他在途、冻结或本次拟选的数量拒派。直接选原卡，不为通过检查另建执行卡。见[登记规则](../../.agents/skills/elden-decision-review/SKILL.md#待测登记)和[轮值简报](../../.agents/skills/elden-decision-review/references/workspace-round.md)。

[检查器](../scripts/check-hw-queue.py)无参数盘点，传多个 ID 时只核所选卡自身。`6456586d25` 的旧检查器对 51 张逐张检查，结构通过 0；本版 35 张通过、16 张有状态或依赖缺项，其中 1 张也已用尽次数。35 张仍是草稿，其中 16 张无设备板锁、8 张标题含“不派”（两者可重叠）。同一批 35 张一起检查返回 0。对 51 张逐一替换标记、停派文字及板锁，结果 51/51 不变。这不代表已派发或实测。`d8eecf / 906553 / e1afb3 / c48902` 同批只读检查 4/4；[回归](../scripts/test-hw-queue.py)普通、优化各 4/4。该次只改选卡规则，未改任务板。

**清除旧卡上的额外限制。** 本仓事件 10144–10192 共 48 次 `update`，仅更新验收栏，逐卡回读 48/48。47 张 `new`、1 张 `blocked`，未改任务状态、依赖、锁、预算或历史结果，未派单、未重启轮值。

- 21 张旧卡删去因无板锁禁派、必须另开执行窗的模板。另 25 张撤销建卡时的登记限派。`taskboard update` 不支持改 `spec`；复用原卡，以验收栏开头的勘误为准，不改库或重建卡。
- 日用核 9 张新卡及跨日 D02 `t-20270101-acffe4` 区分协调审查与人工操作。此次另开 RUN 是因为 [H09 窗口及清单不兼容](../../kernel/build/reports/daily-h09-review-20270102.md#同一批的窗口不能同时满足两个原型)，不把任何工具改动都当作重测理由。D00 `d8eecf` 仍缺远端恢复证据，不能据选卡检查签收。
- Stevia S3 `t-20270102-980a20` 可从 [Debian 官方](https://deb.debian.org/debian/pool/main/p/phoc/phoc_0.59.0-1.dsc)取同版源码，核签名和摘要后按指定入口构建。未执行构建或实机操作，`f125bd` 实体重插仍为 0 窗。
- 对仍含旧说明的 25 张及 D02、S3 用本机 `buildWorkerBrief` 离线生成简报，27/27 在原说明之后带入最新验收。51 张待测中结构通过仍为 35，未把草稿转为可领。

[轮值简报](../../.agents/skills/elden-decision-review/references/workspace-round.md)去掉从当次三张卡计划（`f397aa867c`）沿用的固定两路上限，按任务板容量与实际资源安排。没有可完整执行的卡时先核独立前置；交接不再把父审、排窗写成等用户审批。
