# H09 47/47

**46/46 隔离场景 + 1/1 语法与副本核对，0 次真机调用、0 条刷写或切槽。D01 仍不可上机。** 默认行探针会在平板执行 gcc，见 [verify.txt:12–19](verify.txt#L12-L19)。本卡先拒绝该入口，不改共享脚本、不采纳 GTK4_ROW_PROBE 覆盖、不跳过 UI；模拟 UI 正例不是放行证据。

- RUN elden-20261230T044140Z；仓 HEAD 6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5；核源码 BASE 38d060ca77529cafec597c5858bb937b4a774b27。H00 5/5，[前置](../H00/result.md) SHA-256 ca598be9acd06a5c667f037306ffce1b1082f26261b4f80d2c93dcf8a3263fb6 已与台账仅读比对。UTC 04:45:57 起，05:15 已完成实测，未到半程。
- 真实 UTS、boot SHA、boot_id：本卡只做主机执行器，未构建、未上机；模拟值见 [trace.tsv](trace.tsv#L25-L71)，不引用旧实机身份代替。执行文件 O/H09/window.sh 与 [文本副本](window.sh) 字节相同，SHA-256 **739b74d1574d9c0c41981871691df4740ba658a7cdc7c177b984189a431e6ac0**；调用、探针和隔离规则见 [interface.md](interface.md)。

## 复核与分项

仓根按原清单设置 RUN/TASK=H09 及 A/E/O/W（RUN 如上）。执行 bash "$E/run-mock.sh"，UTC 05:11:40–05:12:52，rc=0。下面每行组内逐案例的输入名、卡号、期望/实际 rc、启动/清理/熄屏等次数均列在 [mock.tsv](mock.tsv)（SHA-256 17a00f73b80509252b1fbd5b848b6152fcc72e0154ec7157ec8a23dfc4ea52bf）；退出原因及末态见 [trace.tsv](trace.tsv)（cf6f43567f304c59231810cf6e08b526a569b1c4da154693df888501ec6b3515）。PASS 仅指离线断言命中，负例不得变成零退出。

|输入与阈值|实测|证据|
|---|---|---|
|无租约、错 owner、TTL 不足、非法卡、缺审查、缺 Q01、B02 漂移、身份未绑定/重复/多键、错镜像 SHA、设备端编译的 UI 均须在设备入口前停|12/12 非零，0 次设备桩调用；UI rc=65|[2–13](mock.tsv#L2-L13)|
|active=a、目标不符、生产 SHA 错、电量不足不可过前检|4/4 rc=65，0 次进 BL|[14–17](mock.tsv#L14-L17)|
|D00、三轮 D01、D09 A/B、D07 成功返回|4/4 rc=0。D00 无部署无 BL，生产普通重启 1 次；D01 部署 1 次，候选 boot_id 尾数 2/4/6，模拟 uptime 60/180 两次×3，恢复 3/5/7，熄屏 3；D09 同一生产 boot_id 完成 A 后 B 启动 1 次；D07 软进 BL 2 次，普通返回 1 次|[18–21](mock.tsv#L18-L21)|
|缺模块、错 vermagic、逐件摘要错、缺 dep、BL 槽闸拒绝|5/5 非零，前四项不进 BL，全部 0 次 RAM 启动|[22–26](mock.tsv#L22-L26)|
|候选错 UTS、旧/跨轮重复 boot_id、SSH 超时|4/4 rc=65/65/65/124；异常轮不盲重启、无冲抵|[27–30](mock.tsv#L27-L30)|
|探针超时/错误/TERM、清理失败、双错、模式未知|6/6 rc=124/37/143/23/37/39；实际 1 秒限时及 TERM 触发清理，双错保留 37 并另记恢复 65；未知模式重启 0|[31–36](mock.tsv#L31-L36)、[退出轨迹](trace.tsv#L117-L143)|
|恢复 boot_b/GRUB 哈希变更、新失败单元、熄屏错误/无读回|5/5 rc=65/65/65/4/65|[37–41](mock.tsv#L37-L41)|
|cmdline/实载 DT、WARNING、180 秒节点缺失、核心项 SKIP、A 臂重启|6/6 非零；A 臂重启后未启动 B|[42–47](mock.tsv#L42-L47)|
|bash -n 两包装器、Python compile、sh -n 设备脚本、cmp 与 sha256sum -c|1/1，各 rc=0；附加 shellcheck 包装器 rc=0，远端片段 rc=1，仅两条 SC2009 信息建议，按 AGENTS 仍用 ps -eo comm 和 grep -cx，不压告警|[verify.txt](verify.txt) SHA 22d4ba65e45bb4ef2660f92578e75f72aca0fd38aa2ec02e21dd22900c80da06|

## 证据、恢复与缺口

- [参数记录](argv.tsv) SHA 5f8265201627e75a019d28de9f5fddb8d7d8b49117a267f068e2154640d64139；303 个不同记录按序还原与原始 1581 行逐字节一致。原始日志本地 W/isolated.D1KHqVpT/{argv.jsonl,events.txt,mock.tsv} 及 run.09gfmLtJ，UTC 和完整 SHA 见 [verify.txt](verify.txt#L20-L31)。首轮 UTC 05:04:49–05:05:56，44/44，旧版哈希与日志仅作历史，不计入分母。最终交付摘要逐件见 [SHA256SUMS.txt](SHA256SUMS.txt)（37462a24d170746479fc9fc364e8b550411b7c35d78ca1d540959b013eda5987）。
- [沙箱](run-mock.sh) 使用非特权 bwrap、独立网络、空工作树、最小 /dev，无运行时套接字或真机客户端；只读引入经摘要核验的主机调度代码、排卡助手、锁库及文本。真实 pin 和桥接 fd 由隔离调度器持有，无手造标志，合成 HOME/调度板/身份与只读测试向量仅在临时命名空间。[桩](mock.py.txt) 只解析 argv，不执行远端命令。4 个正常窗口退出后无占用，41 个非零 critical 仍隔离，另一个无租约直调在前检拒绝；沙箱随进程结束销毁，真实设备和调度状态无变更，无真机恢复操作。
- 仅新增本卡 E 的报告、接口、副本、测试及上述证据，W 存运行件、测试和本地日志；未写项目 accepted.tsv、共享入口或其他卡，未提交。未上机、未部署；无物理观测，无真实候选或真实租约签收。SKIP 仅为桩输入，未计硬件通过。未证实：真实串号映射、DT/电源路径、模块/用户态及恢复路径、真实超时与采样时长；设备命令和远端脚本仅做静态检查或桩响应。下一步父会话审代码和接口，另审 D01 主机交叉编译替代，未具备全部前置和独立授权前禁止上机。
