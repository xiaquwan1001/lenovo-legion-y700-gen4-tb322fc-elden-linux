# Stevia !353 主机侧 stock Phoc 服务端证据准备 · 2026-12-29

**43 组主机日志，301/301 个 configure 找到服务端 ack；223 个 serial 有 Phoc current 确认，另 78 个未证实。227 个事务中 208 个正常结束、19 个超时，15 个超时后另见断言。** 这里包含启动、旋转、尺度切换和双屏，不能与[可见旋转的 44 转分母](stevia-353-host-20261229.md)混用。真机服务端 debug/trace 未采集；[下一窗口操作单](stevia-353-device-plan-20261229.md)。

## 1. 主机离线回放

[分析器](../scripts/stevia-353/server/analyse_server.py) · [入口](../scripts/stevia-353/server/collect.sh) · [8 项测试](../scripts/stevia-353/server/test_analyse_server.py) · [汇总](artifacts/stevia-353-server-20261229/summary.json) · [事务](artifacts/stevia-353-server-20261229/transactions.tsv) · [逐 serial](artifacts/stevia-353-server-20261229/serial-evidence.tsv) · [客户端交叉核对](artifacts/stevia-353-server-20261229/controls.tsv) · [旧真机稀疏对照](artifacts/stevia-353-server-20261229/device-negative-controls.json)。

在仓根执行，输出用新目录；需要本机原始 matrix、12-28 的 E0/E3 journal 和归档 serials。入口只读本地输入，不能从普通 journal 还原不存在的协议 trace。

~~~sh
w=kernel/cache/build/stevia-353-20261229
sh phosh/stevia/scripts/stevia-353/server/collect.sh "$w/server-$(date -u +%Y%m%dT%H%M%SZ)"
(cd phosh/stevia/reports/artifacts/stevia-353-server-20261229 && sha256sum -c SHA256SUMS.txt)
~~~

首版解析器错误地放大时间戳并漏识别事务开始，A-rot 三次超时被合并成一次；复核时已改正，并独立逐行数出相同的 227 次开始、208 次完成、19 次超时、15 次断言。原先依赖 commit 时间邻近的匹配不作为验收；最终以逐 serial 的 Phoc 日志为准。本次 8/8 测试、5/5 归档校验通过。

## 2. stock Phoc 0.59.0-1 的服务端日志与开关（静态核对）

核对对象：`kernel/cache/build/stevia-353-20261229/root/usr/bin/phoc`
（sha256 `0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882`，来自
`deb/phoc_0.59.0-1_arm64.deb`）。二进制字符串确认存在 `phoc-layer-surface`、`phoc-layout-transaction`、
`layer-surface ack'ed serial %d`、`self->pending_layer_configures > 0`、
`Timeout (%dms) expired with %u configures pending`、`G_MESSAGES_DEBUG`。
对照 [Phoc commit 回调](https://gitlab.gnome.org/World/Phosh/phoc/-/blob/51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9/src/layer-surface.c#L284-289)和本次实际日志；`WAYLAND_DEBUG` 由 Wayland 库处理，不能靠查 Phoc ELF 的字面量判定支持与否。

| 信号 | 级别/域 | 开关 | 含义（判据口径） |
|---|---|---|---|
| `Timeout (3000ms) expired with N configures pending` | WARNING（默认输出） | 无 | 事务超时并中止 |
| `phoc_layout_transaction_notify_layer_configured: assertion ... failed` | CRITICAL（默认输出） | 无 | 超时后才完成配置提交触发断言；`g_return_if_fail` 不崩服务 |
| `Starting/Finished new layout transaction`、`Would apply layout transaction` | DEBUG `phoc-layout-transaction` | `G_MESSAGES_DEBUG` 含该域 | 事务起止与耗时 |
| `Layersurface 0x…: current pending serial: A, new pending serial B` | DEBUG `phoc-layer-surface` | `G_MESSAGES_DEBUG` 含该域 | pending serial 迁移 |
| `layer-surface ack'ed serial N` | DEBUG `phoc-layer-surface` | 同上 | **commit 触发**（`handle_surface_commit` 中 `current.configure_serial >= pending_serial` 才打印），不是 raw ack 收包 |
| raw ack/commit/configure 收发包 | 协议 trace | `WAYLAND_DEBUG=server` | 服务端收到 `zwlr_layer_surface_v1#ID.ack_configure(N)`、`wl_surface#ID.commit()`；无 client 身份 |

主机 matrix 的 `run.py` 已对 phoc 开启 `G_MESSAGES_DEBUG='phoc-layout-transaction phoc-layer-surface
pos-input-surface'` 与 `WAYLAND_DEBUG=server`（另有 `-v`），因此 matrix 的 `phoc.log` 同时含上述
服务端 debug 与协议 trace。设备旧 journal 只有默认 WARNING/CRITICAL 与 output/backend 行，无 debug 域、
无协议 trace；`e3-trace11` 的 12 行 `Configured osk` 是 Stevia 客户端侧 debug，不是服务端证据。

## 3. 主机侧判据验证（摘要）

- **A-rot（`A` 超时）**：5 个服务端事务，3 个 `timeout_assert`（3 次 Timeout 55.353 / 06.039 / 20.347 与
  3 次 assertion 对应）。serial 21 raw ack 收包 `13:59:52.866916` 已到达，但无服务端确认提交（`ack'ed`
  未出现），事务超时；后续 serial 27/37/50 的确认提交晚于各自超时并触发断言。
- **C-rot（`C` 正常）**：8 个事务全部 `normal`，0 超时 0 断言，finish 60/87/612/229/314/252/307/314 ms；
  serial 21 raw ack `52.862973`、commit 候选 `wl_surface#44`、服务端确认 `52.976`、finish 612 ms。
- **C-nresume（`C` 晚到）**：serial 19 configure `14:07:14.183933`、raw ack 收包 `14:07:14.192355`（早于超时）、
  Timeout `14:07:17.186`、服务端确认 `14:07:17.910`（同毫秒 commit 候选 `wl_surface#48`）并紧接 assertion；
  结论是「ack 早、commit 晚于超时」，不是「ack 晚」。A-nresume 同形。
- **归档正负对照**：服务端按同一运行内的 role/serial 查 ack，301 条均匹配。223 条有 Phoc 的 current 确认，另 78 条记为 `partial-unknown`：其中 60 条客户端已提交但未见独立 current 确认，18 条客户端在下一 ack 或窗口结束前没有单独提交。15 条在超时后才见 current，其中只有 A/C-nresume 的两条是同一 serial 在超时前已 ack；其余不能直接判为该 ack 延迟。事务按开始到下一次开始分组，超时后新 serial 可引发断言；同一组的 timeout 字段不是每个 serial 分别超时。表中 server_commit_ts 指 Phoc 的 current 日志时刻，并非协议包到达或实际呈现时刻。
- **未知与零**：`e0-insvc/journal.txt` 默认级观察到超时 3/断言 3；`e3-trace11/journal.txt` 默认级观察到
  超时 0/断言 0。两者 pending serial、raw ack、commit、事务 finish 全部 **unknown**（debug/trace 未开），
  不写成 0。主机 matrix 的 debug/trace 均在，才把这些字段记为已观测；但 `ack'ed serial` 缺失不能证明
  没有 commit（A-rot serial 24 的同步重配覆盖 pending_serial，日志无该行而 trace 有同毫秒 commit 候选）。
- **多 client 归属**：`WAYLAND_DEBUG=server` 不打印 client 身份，`wl_surface#N` 是连接内命名空间，不能按
  object id 归属给 OSK。服务端权威的是 serial（display 全局）与 Layersurface 指针/事务骨架；commit 仅列
  同毫秒候选并标记 `unique-commit-object-in-ms (not client-attributed)` 或 `ambiguous-object-ids`，
  不作为「Stevia 已 commit」的硬证据。

## 4. 真机 stock Phoc 服务端开关与可行性路径（下一窗口）

**先看旧日志能回答什么，再决定要不要新会话。** [12-28 记录](stevia-osk-ack-commit-device-20261228.md)中的 PID、配置和版本都不是设备现态。先按[准入与恢复清单](stevia-353-device-plan-20261229.md)复核。主窗口不重启现役 Phoc。仅给 OSK 用户服务加环境变量不会改变已运行的合成器。

1. **原会话不重启**：按同 boot、PID、起止 cursor 取 Phoc 默认 journal。适合 A/C 超时和断言增量，不能证明 pending、收包和 finish。缺失字段必须留空。
2. **嵌套 stock Phoc**：另用私有 D-Bus、运行目录和独立 socket，按[主机夹具](../scripts/stevia-353/run.py)只为子进程启用两个 debug 域及 server trace，测后终止本轮子进程。能对照同一用户态，不代表 DSI-1。不要争抢原会话的 OSK 总线名。
3. **物理屏完整取证，须另批维护窗口**：先查实际启动链、服务管理者、环境继承和 stderr 去向；不假设存在独立 phoc.service。启动前备份原配置并安排异常恢复，只给实际 Phoc 启动进程设置 `G_MESSAGES_DEBUG="phoc-layout-transaction phoc-layer-surface"`，若需协议收包另设 `WAYLAND_DEBUG=server`。必须确认可隔离、可恢复，且 stderr 不会落入公共或长期 journal，否则不开全量 trace。启动后核对 exe 哈希、PID、两域和原始收包是否确实可见，分开采无追踪性能样本和追踪归因样本。恢复时仅撤本轮覆盖，按原启动链恢复会话，核验原配置哈希、环境、进程、图形输入、boot ID 和熄屏读回。缺权限或不可恢复就停，不得在单屏基线轮中直接重启。

**隐私**：全量 server trace 涉及所有客户端输入、窗口标题等。只限无真人输入的隔离会话，原件在私有临时目录，权限 0700、umask 077，宿主仅存 device/out，限时清理。入库只留脱敏表。当前工具限单 Phoc 进程、受控单层事务及原生 stderr 格式；多层、跨进程或带 journal 前缀的 trace 需另做校验，不能直接用此表认定物理屏归属。

## 5. 缺口与未证实

- **真机物理输出上的服务端字段未采集**：pending serial 迁移、raw ack/commit、事务 finish、断言前因后果
  目前只有主机 qemu-user/headless/nested 的 stock Phoc 0.59.0-1 matrix 证据；`DSI-1` 物理旋转/真实
  输入/时序需独立的物理屏取证窗口，嵌套对照不能替代。
- **commit 归属**：服务端 trace 无 client 身份，多 client（OSK + foot + wlr-randr 等）下不能仅按 object id
  归属；当前把同毫秒候选与 phoc `ack'ed` 行的 commit 触发语义分开呈现。若需硬归属，下一窗口应同时保留
  客户端侧 drop-in 日志或按隔离单 client 会话采集，并在服务端记录 serial 收包/确认链。
- **`ack'ed` 行不是完整 commit 列表**：同步重配会覆盖 pending_serial 而不打印该行（如 A-rot serial 24），
  只能记「未观测」而非「未提交」；需靠 trace commit 收包 + 客户端对照补足。
- **时间戳**：客户端发送与服务端接收可受批处理和调度影响。工具以同机时钟核对 ack 时间差（−2 至 +250 ms 为本批一致性检查范围，不是协议限时）；不按临近 commit 猜归属。
