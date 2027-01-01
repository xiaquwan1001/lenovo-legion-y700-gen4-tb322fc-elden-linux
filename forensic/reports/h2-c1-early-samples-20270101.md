# H2-C1 B8：只从客体原始采样能复算什么？（2027-01-01）

**9 份记录：普通 3 + 复核 1 有同一调用内的前后样，迟到 2 只能回读，先导 3 拒收。** 37 项保留原成功行的变异中，32 拒收、2 降为回读、3 仍有独立有效前后样。这里只判读 [B6 记录](h2-c1-early-udevd-20270101.md)的**采样层**。新增客体 0，未上机、未部署；不改变 A4.C/F，不定义生产 ABI，不推断掉电留存。

## 逐轮证据

[冻结清单](artifacts/h2-c1-early-samples-20270101/rounds.txt)固定 `c8bf0880d6` 时的文件名、完整 guest boot ID、SHA-256 和预期类别。它是归档后的复核基准，不是启动前的见证。9 个 boot ID 互异，6 个可读回事件的 InvocationID 互异。[逐字段结果与反例](artifacts/h2-c1-early-samples-20270101/results.txt)含完整调用、PID、exec 及区间。以下均为客体单调 µs，各行不互比；事件取 PID 1 的 `ActiveEnterTimestampMonotonic`，不用串口 Started 时间。

| B6 原件 | 最后有效 pre | 事件 | post 1 | post 2 |
|---|---:|---:|---:|---:|
| [普通 1](artifacts/h2-c1-early-udevd-20270101/run1.txt) | 11638989–11649058 | 11662702 | 11900301–11915192 | 12168528–12181541 |
| [普通 2](artifacts/h2-c1-early-udevd-20270101/run2.txt) | 11527724–11539894 | 11625171 | 11791083–11801374 | 12053055–12061180 |
| [普通 3](artifacts/h2-c1-early-udevd-20270101/run3.txt) | 11094245–11103388 | 11201557 | 11354322–11367512 | 11619641–11627961 |
| [复核](artifacts/h2-c1-early-udevd-20270101/review-first-id.txt) | 10807430–10816777 | 10898754 | 11067696–11076802 | 11328774–11341459 |
| [迟到 1](artifacts/h2-c1-early-udevd-20270101/late.txt) | 无 | 11565107 | 13509776–13518399 | 13770997–13782854 |
| [迟到 2](artifacts/h2-c1-early-udevd-20270101/late2.txt) | 无 | 11285842 | 13144844–13153333 | 13405250–13415954 |

- [先导 1](artifacts/h2-c1-early-udevd-20270101/pilot.txt)没有样本行。[先导 2](artifacts/h2-c1-early-udevd-20270101/pilot2.txt)唯一 active 样本含事件 `10484553 ≤ 10484757 ≤ 10503493`，有效后样 0 笔。[先导 3](artifacts/h2-c1-early-udevd-20270101/pilot3.txt)末笔 `inactive/dead`，首 ID 空、尾非零，PID 仍为 0，不能作前样。后两份各明示省略 12 笔，不能补齐或按完整流验收。
- 复核轮 `[9684002,9772821]` 虽读到 `activating/start`，也是首次 ID 分配。舍弃这笔但锁定尾 ID，之后另有 4 前、2 后。把这 4 笔前样剪去并删掉 `discard` 提示，仅余回读；单改首次尾 ID 则拒收。普通 2 的首次稳定调用样本包含 exec（`10447428 < 10459150 < 10480547`），exec 不是 active 事件，不能要求它早于该次读取开始。

## 判读与拒收边界

[独立解析器](../scripts/h2_early_samples.py)不调用 B6/B7。按文本顺序遍历整份单轮记录，不排序、不选最后三行，不用 `evidence=`、`complete` 或退出码代替样本。`discard` 只作混合状态的必要标记，不能单凭标记跳过任意记录。须有唯一外部预期的非零规范 UUID、PID 1 systemd、私有 socket 且无公共 socket、`unix:path=/run/systemd/private` 对端 PID 1 / UID 0、目标 `GetUnit` 和固定单元路径。若写者带 `B7 claim`，也核对其 boot；不凭它生成预期。

1. 至多 32 笔，`0 < begin ≤ end < 下笔 begin`，每笔 `NRestarts=0`。空调用只能是未绑定的全零空闲样，或首次空转非零时舍弃的那一笔；后者有值的 PID、exec 也不能与后续矛盾。绑定后首尾 ID 均须同一非零值，稳定样 PID > 1、exec 非零且不晚于读完，事件不得早于 exec。调用、PID、exec 或非零事件漂移均拒收。
2. `activating/start` 且事件属性为 0 才是候选前样。只取结束严格早于事件的最后一笔。事件落在读取闭区间内（含边界）不能作前样或后样；若当笔已读出事件，还须与后续事件一致。即便该笔读到的属性仍是 0，也要按后续事件排除跨界候选。两笔独立的 `active/running` 都须严格晚于同一事件；只一笔拒收。无有效 pre 时 `pre=null`，首样已 active 至多回读。
3. [变异测试](../scripts/test-h2-early-samples.py)先核原件摘要，变异直接交给解析器，不靠摘要不符挡下。保留成功行仍能拒绝错轮、双份、异轮有序插样、错误对端、重放、错序、漂移、缺后样等。两个降级是剪光前样、仅剩跨界前样；三个仍能包围事件的是剪去最后前样或使其端点触及事件（均另取上一笔），以及插入跨事件样本后仍另有两后样。首次测试曾将前样结束值连同摘要一起替换，保留断言截住后改为仅替换区间端点。另测删去三条成功行，投影不变。

**全件原样重放无法从相同输入自行判别。** 不同外部预期可拦错轮；同一预期、同一份字节二次提交给无状态函数仍得同一结果。测试用一次性内存计划演示第二次不再发放预期，不等于实现跨启动保护。整段换成另轮自洽样本再改头部也可能通过内部一致性检查，归档清单的原件摘要可发现替换，不能发现原件重放。实际归轮须另有可信轮次、单次 challenge 与已消费状态，独立绑定并核对读回；单行没有 boot ID，不能认证日志来历。

## B7 交叉复核

[第一轮第 49 行](artifacts/h2-c1-early-file-20270101/run1.txt#L49)让初版 B8 拒收了整轮：分次读取的 ActiveState 与 SubState 组合为 `activating/running`。修订后只在紧随唯一丢弃标记、同一调用及进程、区间 [11,012,559, 11,035,718] µs 确实包含两笔后样一致的事件 11,021,792 µs 时舍弃该笔。实际前样结束 10,761,892 µs，首个后样开始 11,287,082 µs。缺前样只算回读，缺一笔后样拒收。

[交叉测试](../scripts/test-h2-early-cross.py)按冻结的写者 UUID 重算 [B7](h2-c1-early-file-20270101.md) 三轮：两普通轮各两次读回，事件槽 84 B 采样字段全部一致；迟到轮两读事件槽均为全零。另测标记缺失或错位、时刻或身份漂移等反例。不是跨启动防重放实现。

## 复跑与调用接口

仓根，Python 3.10+ 标准库，本次 3.14.4。单件 CLI 对 `bracket` / `readback` 输出 JSON 并返回 0，`reject` 返回 1，缺 `--expected-boot` 返回 2；务必看类别而非只看退出码。

```bash
set -euo pipefail
s=forensic/scripts
a=forensic/reports/artifacts/h2-c1-early-samples-20270101
b=forensic/reports/artifacts/h2-c1-early-udevd-20270101
python3 -B "$s/test-h2-early-samples.py" | diff -u "$a/results.txt" -
python3 -B "$s/test-h2-early-cross.py"
python3 -B "$s/h2_early_samples.py" --expected-boot 26ca138c-36e7-479c-ab3f-db0635263088 "$b/run1.txt"
```

`PYTHONPATH=forensic/scripts` 下，传**仅一个写者启动**的 hvc 文本（也接受单份 B6 归档），不是 prepare/write/read/reuse 多轮合卷。预期 UUID 从外部计划或独立冻结记录取得，不能在调用处从待验 hvc 提取。示例中 `readback_boot` 和 `readback_fields` 由调用方独立读回、解码并核过轮次与完整性：

```python
from h2_early_samples import Reject, project

p = project(writer_hvc, expected_boot=expected_guest_uuid)
if p.boot != readback_boot or p.bracket_fields() != readback_fields:
    raise Reject('writer/readback mismatch')
```

`p.kind` 为 `bracket` 或 `readback`，`p.invocation` 为 32 位小写十六进制文本，`p.pid`、`p.exec_us`、`p.event_us` 为整数，`p.pre` 为 `(begin,end)` 或 `None`，`p.post` 为两对 `(begin,end)`。`p.bracket_fields()` 只给前后样，次序为 `(调用的16字节, exec, pre_begin, pre_end, event, post1_begin, post2_begin, post1_end, post2_end, pid)`；回读调用该方法抛 `Reject`，无效流在 `project` 即抛出。用普通 1 的手核值锁定字段顺序，合成匹配/错轮 claim 对照；B7 文件完整性和同步回执另由其自身判据核验。

多次 Get 非原子，不能排除采样外重启、证明服务完整身份（可执行文件、包、drop-in、socket 等仍须另核）、落盘、同步或跨复位留存。不能将客体时刻移给真机回退轮；[最小实验](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md#最小可证伪实验设计不是执行入口)中的真机问题未解。
