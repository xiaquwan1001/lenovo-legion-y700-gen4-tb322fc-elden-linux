# 新 H09 的离线审阅包（2027-01-02）

**36 个 Git 输入，12/12 项历史摘要吻合，普通与优化模式各 8/8；新 RUN 可直接使用的启动或独立恢复入口 0/4。** 候选窗口与 D02 启动原型的常量逐字匹配；**补丁改出的钩子不是整窗演练所用的新钩子**。本轮只重建和静态核对，未上机、未部署。未运行归档脚本、调度器、启动器、探针或桩，未读私有设备数据，未生成或改动真实 RUN、签收或许可。

**后续索引**：[新 D00 外层与独立撤销（41/41 隔离用例）](daily-d00-window-20270102.md)；[原版控制器超时仍持双锁的历史反例](daily-d00-window-20270102.md#原版控制器的前台退出不等于传输退场)；[本机退场复核 5/5，含实等 60 秒和 TERM，均无额外进程、原锁重取 2/2](daily-d00-window-20270102.md#本机传输退场与双锁复核)。[写操作原始回执](daily-d00-window-20270102.md#写入回执必须逐字节确认)另核 9/9，仅完整一例放行。[失联时的独立写者 1/1](daily-d00-window-20270102.md#双锁可取时写者仍在)：入口退出、双锁可取时只有标记，放行后同一写者才装完两件，仍保留四件上传及隔离。[对端写者互斥预检](daily-d00-window-20270102.md#对端写者互斥预检)因 Git 路径参数错误停在原件核对，0 次 stage。父审另核 18/18 件，[同标记互斥](daily-d00-window-20270102.md#同一标记上的写者互斥)隔离 stage 1 次：只有写入中拒绝取锁，未起与写完都能取锁。另起的[同轮准入封闭草稿](daily-d00-window-20270102.md#同轮准入封闭草稿与首错)在批量编辑范围重叠时按首错停，原输入与隔离预检不计为协议证据，新时序 0/2。[轮值独立对照](daily-d00-window-20270102.md#轮值独立核封闭与写入顺序)另验两种先后 2/2，但正确槽位输出伴退出 37 时草稿仍封闭。[核命令码后](daily-d00-window-20270102.md#身份输出正确也要核命令码)在封闭前拒收 65，[原 sensor 第二次读槽](daily-d00-window-20270102.md#进入写者后第二次查槽)仍误入建目录，补丁副本拦截，未改原件；控制端及探针另审。各组不合计，不使用下面的历史窗口。远端恢复未证实，可直接上机的入口仍为 0，D00 新批 0/4，不派。

## 复跑与边界

仓根执行，需本地 Git 对象、Python 3、GNU patch 和 Bash。前两条是[自清理回归](../scripts/test-daily-h09-review.py)，第三条用[备料器](../scripts/prepare-daily-h09-review.py)保留一份供人复核；同名再次执行应拒绝，勿删旧件再试。

```bash
python3 -IB kernel/build/scripts/test-daily-h09-review.py
python3 -IOB kernel/build/scripts/test-daily-h09-review.py
python3 -IB kernel/build/scripts/prepare-daily-h09-review.py h09-review-local01
```

输出仅 `device/out/h09-review-local01/review.json`（目录 0700、文件 0600）。`texts` 里是 6 个 JSON 字符串及原字节的 SHA-256，没有可直接交给 Bash 的目录树。`sources` 列出逐源摘要，`historical` 仅核指定子集；`d02_required` 是消费端缺件表，`review_sha256` 指明所审源件或替换文本，**不是**部署清单，尤其不能拿 C 源摘要代替二进制。`entrypoints` 不表示放行。

- 每次锁定一个本地 HEAD，`git cat-file` 读白名单 blob，与工作副本逐字比较；再核按路径排序的 36 行摘要总 SHA-256 `c9f34228fb3e6bda0a60b137c37aaf12cf40efbe22aad6b41761013f312a8e55`。因此即便修改已提交也不能自行刷新基线。使用独占临时目录，`--fuzz=0`，仅取明确的文件段；不依赖历史输出、测试套件、mock 补丁、隔离挂载或交叉工具链。只做 Bash `-n`、内嵌 Python 编译和 AST 读取，不导入启动器。
- 复跑时 HEAD `a1725fe7e0f6`，每次测试两份独立输出逐字一致，最终 JSON SHA-256 `b5417a903fb1f2d0ab14715a6691f6218f7eb97299e4d9858edd23b4898949c0`。8 项分别核重建及消费者、身份迁址、拒覆盖、拒 RUN 名与路径穿越、拒私有副本漂移与等内容软链、拒注桩、拒多件或缺件、拒旧窗口配新入口。两种模式不相加。
- 首个准备错误是一次性摘要命令的换行转义错误（`SyntaxError: unterminated f-string literal`），另有检索式转义错误，均未产包；改用显式换行和简化检索。首版 7/7 后补身份路径反例和消费端离线标记检查，以末版为准。负例中 `window.patch` 多 1 个 LF 即 `worktree drift`；向钩子插入日志桩在打补丁前报 `source pin drift`；旧 `fc3b…` 给新启动器报 `launcher window mismatch`；同名输出 rc=65、原字节/inode/mtime 不变。未重跑[整窗隔离回归](daily-d02-window-20270101.md)，不把历史分母并入本轮。

## 哪些字节可以重建

[初始窗口](artifacts/daily-elden-20261230T044140Z/H09/window.sh)依次应用[模块及阶段差异](artifacts/daily-elden-20261231T004626Z/H09/window.sh.diff.txt)、[唤醒](artifacts/daily-elden-20261231T082443Z/H09/wake.patch)、[传感器](artifacts/daily-elden-20261231T090126Z/H09/sensor.patch)的 H09 段。另取 [020934Z 探针](artifacts/daily-elden-20261231T020934Z/D01/fixture/probe.sh)按 vk218 替换后接后两份的 D00 段；不用已加 AT-SPI 的 D01 探针冒充 D00。只对账[历史清单](artifacts/daily-elden-20261231T090126Z/H09/inputs.sha256)中的窗口、外层、D00 四件、D01 六件，不代表 33 件全齐。

| 审阅对象 | SHA-256 |
|---|---|
| 原窗口 | `fc3b9a03da2733ee34d1d6e0e35cc20d4d614696258cd866eb3f71f76b7b55a4` |
| [候选差异](../patches/daily-d02/window.patch)后的窗口 | `6e1d378f90a8a68051f01aeaea43d527c1de2330592aa230fe00a71e2ea05a82` |
| D00 probe | `671417d8b7d507d8c6c840510f7730b59ff18fad7ef9e71187c8d752842e2b79` |
| [D01 probe](artifacts/daily-elden-20261231T080901Z/H09/probe.sh.txt) | `32c2fe0e9af51dd8b9065e1c7cd7f5b67b5e178ff8a2d0d5331b687e0ec7e6df` |
| [D01 hooks](artifacts/daily-elden-20261231T020934Z/D01/fixture/hooks.sh) | `9bc85a082d174e93bfb09e2f559cf13e53eebfdfb422eaeb8ba032f3f8c1ccb5` |
| 差异尾段改 D01 得到的 D02 多次上传对照 | `551c1dca9d626c3f274f1110fcf47d18b57cbc4a8670a9833eae47aa9ec85299` |
| [D02 单包钩子原文](../scripts/d02-hooks.sh) | `8f533569167987752dde37fccff45f6ecc928636ea57d492909f24f1b08b0675` |

[旧测试入口](../scripts/test-daily-d02.sh#L91)把改出的对照交 `reference`；[整窗夹具](../patches/daily-d02/mock.patch#L99)另读单包原文，在 `umask` 后注入日志或整件换桩，再对**当时的副本**算摘要。审阅包分列 `reference-only/hooks.sh` 与 `D02/hooks.sh`，不进行这一步。候选窗口保留 `/mock/dev-lease` **存在性门**，单包钩子也保留 `offline-fixture` 等门；未注桩不等于可以删门上机。

## 同一批的窗口不能同时满足两个原型

**D00 和 D02 各自能做隔离演练，但同一批冻结输入无法同时通过两者的前检。** 两端按同一 RUN 定位 `device/out/daily-<RUN>/H09/window.sh` 和 `kernel/build/reports/artifacts/daily-<RUN>/H09/inputs.sha256`。静态核对 D00 初版 `616b4c56eb`、后续三次入口修改 `1cf973c310 / f9276adfc6 / 9496dc8ece` 及复盘基点 `67f603116d`，五处均有窗口摘要、输入清单两项冲突。没有运行启动器。

- [D00 路径](../scripts/launch-daily-d00.py#L818-L822)及[清单与摘要检查](../scripts/launch-daily-d00.py#L99-L120)：窗口必须等于[只接 D00 的壳](../scripts/d00-window.sh#L4)，SHA-256 前缀 `c447bb87a25e`。输入清单要求精确集合，不含 D02 启动器。
- [D02 路径与摘要](../scripts/launch-daily-d02.py#L58-L69)要求[另一窗口](../scripts/launch-daily-d02.py#L17) `6e1d378f90a8`，并[要求清单含 D02 启动器](../scripts/launch-daily-d02.py#L85)。[原批 H09](artifacts/daily-elden-20261231T090126Z/H09/result.md)为 `fc3b9a03da27`，[D02 明确排除该旧窗口](../scripts/launch-daily-d02.py#L2-L5)。本次另核的是两个**新**原型之间的冲突。复核可对同一提交分别取 `git show <提交>:kernel/build/scripts/d00-window.sh | sha256sum` 和 `launch-daily-d02.py` 的 `WINDOW_SHA`，再比上列清单条件。
- [原计划](../drafts/vk214-daily-acceptance.md#L19)要求换候选、配置、DTB、模块、关键用户态或标准时另开 RUN。01-01 21:04 的[窗口报告](../../daily-next/display-input/reports/d02-window-20270101.md#L27)（`e7c6b1c1f5`）另列换执行器锚点。22:03 `859a320a` 建卡 `t-20270101-acffe4`（事件 7946），正文写成“执行器变更须新 RUN 重验”；01-02 `3a1a92af` 加入新 D01 依赖（8246），`8ccce9fdaf` 将简写带入验收索引。这是本次输入确实不兼容时的工程判断，不是用户要求每改一处工具都清零。原批 15/22 不变；[编排器](../scripts/daily-acceptance.py#L52-L69)核依赖和报告摘要，旧批 ready 列出 D02–07 不证明上述文件相容。

建议先在宿主用同一套冻结的 H09 输入依次核 D00、D01、D02，期间不覆盖窗口、清单或签收件。再分别评估[写入与恢复](daily-d00-window-20270102.md#进入写者后第二次查槽)、非桩探针及现场观察；仅换批名不能消除冲突。未改入口、签收或上机条件。

## 启动和恢复消费者

| 路径 | 内层能做什么 | 新 RUN 尚缺什么 |
|---|---|---|
| D00 | 只进生产，wake、quick、run 后才 stage 临时访问条件；restore、普通回生产、unstage、熄屏，成功才留基线及同机绑定。 | [旧外层](artifacts/daily-elden-20261231T090126Z/H09/launch.sh.txt#L11)仅接 D00/D01，钉死旧 RUN、窗口与 B01，且会写复核表，不能复用。需重审 frame、[guard](artifacts/daily-elden-20261231T090126Z/H09/guard.sh.txt#L5)、sensor 与新 guards 清单。guard 仅接 critical；若身份门先拦住，另需按同轮标记撤销的恢复入口。 |
| D01 | 三轮独立起返；[首轮仅缺目录才部署](artifacts/daily-elden-20261231T004626Z/H09/window.sh.diff.txt#L46)，已有目录只读全验。stage/health/unstage 经 probe 转 D01 hooks，180 秒健康、quick，第三轮 UI 及 AT-SPI。 | 重审整套模块、UI、D01 清单及临时 FastRPC、蓝牙、hapticd、trace 条件；服务限定 vk218 UTS，不能随换核沿用。D01 hooks 允许 recover 下 unstage，但其上层 probe 只接 critical，不能靠重跑 probe 撤销。[旧 recover](artifacts/daily-elden-20261231T033007Z/D01/fixture/recover.sh.txt#L59)绑定旧批 vk217，要求已回生产、已撤销、恢复码 0，不是候选失联时的通用恢复器。 |
| D02 | 单轮，三段走独立 hooks，两臂 run/restore 仍调 probe；[显示原型](../scripts/d02-dpms-window.sh#L11)生产臂直接返回。无 D01 部署或 UI。 | [启动原型](../scripts/launch-daily-d02.py#L65)只有本地检查和沙箱演练；还要同批 D01、H09 双锚、窗口及启动器清单、新 D02 复核和完整输入。3600 秒中工作 2700、回程 900、探针 1830；不是旧外层的 200 秒。 |
| 独立 recover | [内层交接](../patches/daily-d02/window.patch#L172)仅 D02 沙箱，连续阶段中首次丢 SSH 回执，原错 255、恢复 1、末态 unknown，未尝试清理或重启，原窗剩余须大于 900 秒。 | 普通启动器拒 `D02_RECOVER` 和已有轮次；[真正发起第二进程的代码](../scripts/test-daily-d02-hooks.py#L339)在测试中。需独立复核原隔离持有者、锁、同机同 boot、事件/清单/标记、余时和授权，先关面、清理验原值，再核生产新 boot、摘要、撤销、failed、Off/4 和释放。身份不明、锁忙、hook.pending 或退出未证实则保留隔离，不重启、不改原错。 |

### 23 个 D02 必需文件名不等于 23 件可部署输入

1. 22 名可定位源材料，另 1 名 `probe.sh` 在[基础夹具](artifacts/daily-elden-20261230T044140Z/H09/mock.py.txt#L249)是分发桩，非独立实机入口。`d02-dpms-window.sh` 还直接调用[模拟操作者](../scripts/d02-dpms-window.sh#L41)，渲染、触控、灭亮消费端均写 `OFFLINE_ONLY`。不能把 23 名齐全当实机结论。
2. [身份程序](../../wifi-bt/scripts/elden-bt-identity.py#L40)以文件的 `parents[3]` 定仓根；若原样复制到 `device/out/daily-…/D02/identity.py`，该级是 `device`，再拼会多一层 `device`。清单要求本地普通文件，软链也不合约。[测试安装器](../scripts/test-daily-d02-hooks.py#L82)用合成身份并重映射系统路径；新入口须审固定源码定位、同机私有输入及保密边界，另从源码交叉构建并复核 hapticd。此处只作路径推导。
3. 单包钩子依赖[设备尾段](../scripts/d02-aux.sh)与真实回执。还需验证 [SSH 不转发 stdin](../../../device/scripts/device-ctl#L912)、[上传落位与下载双端摘要](../../../device/scripts/device-ctl#L1126)、25 秒钩子上传及 40 秒取包、跨权限采证与桌面控制、120 秒触摸、5 秒关窗、控制器退出及目录清理。操作者原始字节、启动身份、触摸摘要和关面读回须同轮绑定；[本地隔离证据](../../daily-next/display-input/reports/d02-touch-20270101.md)不能代替真实跨机传输与观察。

按[真机共约](../drafts/vk214-daily-acceptance.md#真机共约)先审新启动与失败恢复，再另开 RUN，复核 H00、H09、B01 制品和完整模块、B02、同包 Q01。由父会话按[待测清单](../../../device/reports/experiments-review-20261224.md#日用核先审新执行器再测同一批10-张)回填并指定同机串行窗口：`t-20270102-d8eecf` D00 0/4 → `t-20270102-bb9849` D01 0/3 → `t-20270101-acffe4` D02 渲染 0/2、亮度 0/3、五点 0/10、双指和滑动各 0/1、灭亮 0/20，键盘与观感未证实。未改这些卡。
