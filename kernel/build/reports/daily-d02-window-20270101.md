# D02：隔离复跑 H09 窗口与失败恢复（2027-01-01）

**候选离线回归 86/86 符合预期（原 55、新 D02 31）。旧内层 4/4 没有调用临时条件，3/3 熄屏反例返回 0；候选 3/3 拒收。真机调用 0，日用签收仍为 15/22。** 这是对 [D02](../drafts/vk214-daily-acceptance.md#d02-gpu内屏触控和桌面) 执行顺序的主机演练，不是显示、触控或真实恢复验收。未上机、未部署。

## 为什么不能在旧入口增加一个卡号

- [旧外层](artifacts/daily-elden-20261231T090126Z/H09/launch.sh.txt#L11)只接 D00、D01。以下旧版对照只在沙箱里以合成 D02 输入调用**内层副本**，不运行这个外层。原批 [H09](artifacts/daily-elden-20261231T090126Z/H09/result.md) 的执行器为 `fc3b9a03…`，33/33 输入在本机复算一致。[D01 三轮](artifacts/daily-elden-20261231T090126Z/D01/result.md)有临时 FastRPC、蓝牙、hapticd 和跟踪条件。旧内层给 D02 的调用只有两次 `run → restore`，没有 `stage / health / unstage`。返回 0 不能证明同条件启动。
- [适配器](../../../device/fixtures/adapters/screen.sh#L58)把**较晚的独立 SSH 读回写在前面**，`# screen-teardown` 后才是较早的 blank 命令输出。[D01 第一轮](artifacts/daily-elden-20261231T090126Z/D01/round-1/screen.txt)就有先列 Off/4、再列 On/4 的实例。旧内层在全部行里找到 Off 或 4 就接受。三组桩均给封装 rc=0 和 PASS：较晚 On/4、较早 Off/0；较晚 Off/0、较早 Off/4；较晚仅 Off、较早 Off/4。不能借早样补晚样，也不能只认某一列。这是窗口消费端的反例，不是实测夹具会产生这三种输出。

## 候选改动与边界

[入口原型](../scripts/launch-daily-d02.py)只提供本机 `--check` 和 H09 沙箱 `--rehearse`，没有实机模式。它读而不生成复核表，核 DAG、H00/H09/B01/D00 摘要锚、H09 清单、D02 探针与夹具清单、时间和空轮次；演练时另核别名与 TAB 同机，使用一层前台 critical，退出后再查状态。合成 review、签收、目标和模块只存在于隔离目录。旧签收不能匹配新执行器。

[窗口补丁](../patches/daily-d02/window.patch)只让 D02 的启动前布置、180 秒检查和回生产撤销走该卡 `hooks.sh`。生产及候选的 `run / restore` 仍走独立 `probe.sh`。D02 不进入 D01 模块部署或第三轮 UI。只校验本轮脚本、标记与清单，不复用 D01 的轮次目录。生产收尾在原封装成功前提下，还必须从较晚快照得到唯一 Off/4；不更改其他卡。D02 仍是 3600 秒，工作至 3060 秒，留 540 秒恢复。两负载串行至少 120 秒、20 次灭亮的固定等待至少 160 秒，仅这两项已超过旧入口 200 秒；演练取 900 秒，**不是**实测足够。进入负载时仍受剩余工作时间截断。

## 复跑

```sh
bash kernel/build/scripts/test-daily-d02.sh legacy
bash kernel/build/scripts/test-daily-d02.sh full
```

[回归入口](../scripts/test-daily-d02.sh)从 Git 中的[起始窗口](artifacts/daily-elden-20261230T044140Z/H09/window.sh)及存档差异重建，补齐未随 [wake](artifacts/daily-elden-20261231T082443Z/H09/wake.patch) 归档的[桩差异](../patches/daily-d02/wake-mock.patch)。原窗口、桩、隔离封装和夹具 4 项逐字节核 SHA，才给临时副本加[测试差异](../patches/daily-d02/mock.patch)。既有隔离封装固定调度器、桥锁库和编排器摘要，要求本机 x86-64、Python 3.14、非特权 bwrap；不满足即停，不直接运行桩。独立网络、设备目录、HOME 和租约板，设备命令只记录 argv，不执行 SSH 参数。无需历史 `device/out` 产物。`d02` 只跑新增用例。

## 实测结果

[35 条 D02 轨迹](artifacts/daily-d02-window-20270101/d02.tsv)从两次沙箱 stdout 的 `D02-` 行提取，按套件列命令返回、模拟 RAM 启动和普通重启次数、租约末态、探针和钩子顺序。2027-01-01 UTC 12:51:29–12:51:49 `legacy` rc=0；12:51:16–12:55:04 `full` rc=0，候选窗口 SHA-256 `b25c947f70f315a5c8dfa153f18eebac409577c9e9232f2b481c64cfb9bb6823`。两套独立临时目录。`full` 共 86 例，禁用动作 0；其中 31 例 D02 模拟 RAM 启动 15 次、普通回程 12 次、模块部署 0 次。

| D02 输入 | 结果 |
|---|---|
| 旧锚点、缺 D01、缺复核或钩子摘要、过期、200 秒、输入漂移、旧轮次、目标不符 | 9/9 rc=65；未进 critical，设备桩调用 0 |
| 正常 | 1/1 rc=0；生产 `run/restore` → `stage` → 候选 `health` → quick → `run/restore` → 生产 `unstage` → 熄屏；3 次钩子分别见 boot 1/2/3，租约释放 |
| 进入 critical 后的反例 | 21/21 非零且保留 `recovery`。布置失败 75 不进引导；健康失败 77 不进候选负载；quick 必测项跳过时仍清理；3 组熄屏反例均 65 |
| 其中：探针和恢复同时失败 | 主错 37；撤销失败另记 76，生产哈希漂移另记 65，不用后错覆盖。收到 TERM 时主错 143，仍有清理和普通回程 |
| 其中：回程少的 3 次 | 失去模式 39、候选 UTS 错 65、SSH 超时 124；无法确认身份，不猜测重启或撤销。另有槽闸失败和生产摘要漂移，各自停在门前，不报已撤销 |

首轮 `d02` 分组在外层工具 45 秒上限被截断，仅留下 20 条完整用例，不作通过数；上述结果来自另起的完整 `full`，不拼样本。`bash -n`、ShellCheck 检查回归入口均 rc=0。直链回归首轮遇并行 `display-input` 新报告尚未入索引，入索引后复跑 8/8。

## 还需验证

本轮实跑的是窗口与调度路径，设备命令、`hooks.sh` 和功能探针用桩替身。实际夹具副本只核摘要及 Bash 语法，**没有**证明在役用户态仍满足布置、回退与清理前提。后续[20 轮 DPMS 采集到验收](../../daily-next/display-input/reports/d02-dpms-20270101.md#从采集到验收)隔离 26/26，尚未接入窗口；窗口默认 SSH 90 秒不足。仍需同卡图形负载、亮度、实体输入采证、主机取件与可中断清理，审完整依赖清单、最坏耗时与独立恢复。执行器摘要变化，应另开 RUN 复核前置，不修改[已签收记录](artifacts/daily-elden-20261231T090126Z/accepted.tsv)。同包 QEMU、生产基线、三轮临时启动、设备窗口及现场观察仍要分别落实。未签收 D02，未生成实机许可。
