# Stevia 撤屏：第二代销毁与 Phoc 事务（2027-01-01）

**3/10 超时（候选 3/7、原版 0/3），3/3 都在第二代末次 raw ack 后、同号 `wl_surface.commit()` 出现前销毁，3/3 超时均报余 1。** 另 7 轮只可核超时为 0，其中 2 轮 OSK 异常退出。上游 0.59.0 的全局计数路径能解释这组现象；**余下的 1 是否就是第二代未核销的项，未证实**。这不是候选与原版在相同第二代时序下的比较。仅复核宿主文本，未上机、未部署。

[检查器与负例](../scripts/stevia-353/check-pending.py) · [输入身份](artifacts/stevia-replug-20270101/inputs.txt#L5-L13) · [十轮表](artifacts/stevia-replug-20270101/runs.tsv) · [编号摘录](artifacts/stevia-replug-20270101/events.txt) · [原试验及限制](stevia-replug-20270101.md)

## 复算与反例

仓根仅需 Python 3.8+ 标准库，读取上述三份文本，不调用采集器、图形、总线、QEMU 或设备：

```sh
python3 -B phosh/stevia/scripts/stevia-353/check-pending.py --self-test
```

实测 `rc=0`，`timeout=3/10 controls=7`，`negatives rejected=50/50`。退出 0 表示**与存档吻合**；[原分析器](../scripts/stevia-353/check-replug.py#L109-L118)按故障返回 1（2 轮退出异常、3 轮超时）。原夹具首个不可测点是 `fix-burst-1` 撤至零屏再 `--on` 返回 1（`unknown output WL-2`）；`fix-mapped-1` 同样不能算重插。离线复核首错为 `rg` 样本头模式报 `unclosed character class`，改用字面左括号后重查；自查命令也曾因换行转义报 `SyntaxError`，改用直接 heredoc，复核 22 个本地链接及两文件行尾空白。

- 在各样本内分别按 O（OSK）、P（内层 Phoc）的 IM 请求和 `get_layer_surface(...,"osk")` 次序划代，对齐两端 IM、角色和主面，重取前须有旧 IM destroy；退出时不要求服务端必收最后一包。以**下一代创建**截断第二代搜索，不跨代补 ack 或 destroy。P 号也会跨样本重复。
- [摘录规则](../scripts/stevia-353/check-replug.py#L125-L156)只为超时样本保留第二代末 ack 至主面 destroy 的连续 P 行。逐号校验含两端，`P1704 | close-WL-2` 是接在同号原行后的动作，不占原行。其余区域是筛选结果；查不到不等于原日志没有。语义检查后再核三份文件 SHA256，防稀疏段删行；不是任意新日志的分析器。
- 内存中分别删 **41** 个窗内原行（含端点），另 **9** 例：改成同面 commit、错面销毁、借第三代 serial、删第三代创建、错代 current、删余数、错代 IM 提交、删超时、删稀疏对照行。前 49 例核具体语义错误，最后一例由摘要拒绝。未写临时日志。

## 三个连续窗与七个对照

下表均为服务端 P 原行号；`G2` 为第二次创建，非 Phoc 的事务代数。时间差来自同份日志，末 configure 到 WARNING 仅为时间对照（WARNING 只到毫秒），不是测得的定时器起点。

|样本（直达摘录）|G2 IM / 角色 / 主面|末 configure → ack|角色 destroy / 主面 destroy / IM destroy|ack 至主面 destroy（行数、间隔、同面 commit）|超时 / 距末 configure|
|---|---|---|---|---|---|
|[fix-mapped-1](artifacts/stevia-replug-20270101/events.txt#L422-L476)|59 / 62 / 53|32：1702 → 1704|1716 / 1724 / 1735|21、42.375 ms、0|1876 / 3001.506 ms|
|[fix-newim-1](artifacts/stevia-replug-20270101/events.txt#L510-L584)|58 / 62 / 60|29：1616 → 1652|1653 / 1661 / 1673|10、0.282 ms、0|2219 / 2999.481 ms|
|[fix-newim-2](artifacts/stevia-replug-20270101/events.txt#L618-L692)|53 / 62 / 56|29：1445 → 1481|1482 / 1490 / 1502|10、0.229 ms、0|2229 / 2999.710 ms|

- **mapped**：O1362 已 enter WL-2。P1635/1671/1676 的 29 有 configure、raw ack、`ack'ed serial` 三步；32 只有前两步。P1708 `closed`，P1715 只是 `set_buffer_scale`。没有第三代，超时在 stop 前。协议 destroy 行不是内部 `handle_destroy` 的时间戳，尤其输出移除可先触发服务端销毁。
- **newim**：O1304/1133 处理失名，均未见该代 enter，不能反推 Phoc 的 `self->mapped`。第三代 IM 57/55 在 P1703/1532 分别复用 **同一对** 62/60、62/56。超时前 39、42 均有 configure → raw ack → current，且各见 `adding 2th` 和 `has 1`（P1710–1747、1770–1778 / P1539–1576、1599–1607）。超时后才是 44 的三步（P2340/2357/2377、2312/2329/2349），再到末代 IM `commit_string("v")`、`commit(3)`、text-input 转发（P2648–2650、2601–2603）。**IM commit 不是主面 commit，44 也不是迟到的 29**。两轮各两次 2→1 是可见的局部计数，不是完整事务重放。
- **无超时**：[base-burst、base-closed](artifacts/stevia-replug-20270101/events.txt#L2-L88) 各有 `exit`，不能算健康；[base-healthy、fix-burst](artifacts/stevia-replug-20270101/events.txt#L90-L188)、[fix-closed 两轮、fix-healthy](artifacts/stevia-replug-20270101/events.txt#L190-L390) 无该标记。四个有第二代的对照（两轮 healthy、两轮 fix-closed）两代均用 52/48；七轮 `ack_commits=-`，窗内提交数一律未知。原版撤屏后没有同窗 G2 对照。

## 实测件与源码的界线

[inputs 第 13 行](artifacts/stevia-replug-20270101/inputs.txt#L13) 的 Phoc `0f2b6bd8…c882` 全 SHA256 与 [353-server 的 Debian 0.59.0-1 arm64](stevia-353-server-20261229.md#L19-L26) 相同，不是 !838 重排件。A 与 base 指 **Stevia**。本次查本地 Git 对象 `v0.59.0^{commit}=caebbe49fc18ae34af73e8517ced4313000ab65c`，不是直接读重排树 HEAD `6883eff`。下列三个 C 文件分别与 353 引用的 `51808950`、重排前 `01b6fde` 比较均零差异；未核 Debian 源包补丁或重建 ELF，不把 tag 当作二进制逐行溯源证明。

本地该副本存在时，可从仓根只读核对（不切分支）：

```sh
src=/tmp/phoc-838-rework-20261226
git -C "$src" rev-parse 'v0.59.0^{commit}'
for rev in 51808950 01b6fde; do
  git -C "$src" diff --exit-code v0.59.0 "$rev" -- src/layer-shell.c src/layer-surface.c src/layout-transaction.c
done
git -C "$src" grep -nE 'send_configure|pending_serial|pending_layer_configures|handle_(unmap|destroy|output_destroy)|layer_timer_id|get_default \(void\)' v0.59.0 -- src/layer-shell.c src/layer-surface.c src/layout-transaction.c
```

1. `src/layer-shell.c:209–220` 尺寸变化触发发送，`mapped` 限制的是上面的 exclusive 处理。`src/layer-surface.c:735–751` 仅 `!pending_serial` 时给默认事务加一，随后写新 serial；未清旧值时只替换，不能按 configure 包数加一。[重排前后调用差异](../../phoc/phoc-838/drafts/phoc-838-rework-20261226/0001-layout-transaction-Track-layout-transactions-per-out.patch#L23-L52)。
2. `src/layer-surface.c:220–244,284–289` 在 commit 回调中无 output 会早退，还可能先 arrange；仅 pending 非零且 `current.configure_serial >= pending_serial` 才打印 `ack'ed`、通知减计数并清 serial。raw ack 不执行这一步。`375–417` unmap、destroy 无对应退账；output destroy 先置空 output 再销毁角色。服务端 trace 没有 client 身份，窗口内**连同号候选也没有**；窗外不能靠 ID 或缺少 current 行判断是否提交，见 [353-server 判据](stevia-353-server-20261229.md#L35-L50)。
3. `src/layout-transaction.c:144–154,174–190,201–223` 默认实例全局共享，0→1 启动 3000 ms 定时器，继续加项不重启；通知须计数大于零，减到零才取消并完成。`:22,49–69` 超时先报总数再 abort 清总数，不逐面清 serial。**若** G2 已入账且销毁前没有有效通知，就能留下等待项；newim 的 G3 两次加减仍余 1、mapped 撤完输出仍超时均与此相容。摘录没有完整 start/finish、逐面 pending 迁移、所有层和计数变更归属，不能排除其他层或旧项，不能凭约 3 s 或一次余数认定所有者。

## !838 能解释到哪一步

- [旧旋转对照](../../phoc/phoc-838/reports/phoc-3s-osk-ack-attribution-20261226.md#L109-L129) 是存活的 mapped 面收到同尺寸回显，ack 后不再提交；[拆分实测](../../phoc/phoc-838/reports/t136-mr838-split-device-20261226.md#L99-L112) 两件各 11 转均 3 次超时，断言 3 对 0。能说明 raw ack 与 current 不同，不能证明本批也是 GTK 无重绘：两轮 29 是该代第一条，另一轮 32 缺 buffer 对照，三轮均迅速销毁。
- [0001](../../phoc/phoc-838/drafts/phoc-838-rework-20261226/0001-layout-transaction-Track-layout-transactions-per-out.patch#L100-L146) 分输出持有事务，不能单靠隔离消除同输出等待。[0002b](../../phoc/phoc-838/drafts/phoc-838-rework-20261226/0002b-layout-transaction-Do-not-wait-for-configures-that-never-get-acked.patch#L27-L128) 只让 mapped 入账，unmap/destroy 尝试离场，abort 换代防迟到通知。**newim** 若从未 map 可能根本不入账；**mapped** 若 output 先清空，leave 未必通知，需区分输出对象释放取消计时器（`6883eff` 的 `layer-surface.c:70–86,437–443,629–632`、`output.c:1163`、`layout-transaction.c:100`）。[旧 S3/S3b 与 S5/S6](../../phoc/phoc-838/reports/t136-mr838-multioutput-20261227.md#L44-L53) 验过隔离、迟到和撤屏存活，未对齐这三个 ack→销毁窗。不能据此宣称补丁消除本批超时。

**最小可证伪实验（未执行）**：先只在与包匹配、加观测点的隔离 Phoc 上各复现一轮 newim 和 mapped，不换 Stevia。给事务起点、连接、层实例、output 分配不复用的序号；全层记录 send 时旧/新 serial、mapped、add/notify 前后计数、commit current、unmap/destroy 时 output 是否为空、timer 安排/取消/超时及未配对实例。若余项不是 G2 或 G2 从未入账/已退账，否定 G2 残留。配对对照只改变销毁前是否提交：同一代末 ack 后补一次 state-only commit，确认 current（mapped 在撤屏前），核无新 configure 后再销毁；若 G2 已退账仍余 1，追其他层，不能把仍未命中 current 的轮次算反例。后续比较 0001 与叠 0002b 时再区分未入账、显式离场、输出释放三条路径。实体热插拔与设备表现仍未证实。
