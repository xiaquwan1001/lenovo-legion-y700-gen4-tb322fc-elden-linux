# #962 H2 健康对照不能只拼接探针与重启的成功行

[旧核第二轮](../../reports/artifacts/dwc3-v19-h2-c1-a1-stacks-20261230/control/window.txt)有三段观测。即使只改 high1 的宿主口、把起始 debug_locks 改成 0、把探针改绑其他函数或多塞一条 WLAN 请求声明，旧回放仍会接受。原因是只在局部找成功行、只数探针名或只看结束值，没核对完整顺序、探针定义与入口条件。

[回归](../../scripts/hs-mux-h2-c1-test.py)对临时副本独立变异 16 次。逐段绑定同一端口、相邻 devnum、代次、探针组、锁状态、WLAN 见证和唯一重启声明；冲突即拒收，不补发请求。[对照结果与边界](../../../reliability-next/usb-recovery/reports/h2-c1-ufs-healthy-20270101.md)。

## UFS2 单轮编排（2027-01-01）

接手的未入库草稿中，high 只睡眠，不能证明发生过非故障通知；GO 在重启请求前单独取得，混用两台机器的墙钟，无法证明同一次请求在 190 s 内返回。`H2-GO` 也不是[记录器](../../scripts/hs-mux-h2-shutdown-trace.c)识别的标记。定时器与普通重启各建自己的目录，两个 `mkdir` 都可能成功。这是静态审查发现，不是真机复现。

[离线编排测试](../../scripts/hs-mux-h2-ufs-healthy-runner-test.py)核对 `test-high`、同 UUID 共用一次重启权、请求内 GO 和 `H2-reboot`；[宿主](../../scripts/hs-mux-h2-ufs-healthy.sh)从请求到首行再到新生产 UUID 只用本机单调时钟。即使已见 GO，重启命令失败也不得补发或计作成功。[A4.C 结果与限制](../../reports/dwc3-v19-h2-c1-a4-c-device-20270101.md)。

## 私有原件不能由导出表替代（2027-01-01）

[独立复核](../../reports/dwc3-v19-h2-c1-a4-c-device-20270101.md)抽走 C0 的分区全备等 10 项原件，C1 仍能通过旧预检；完整里程碑也能掩盖 journal 故障，一条 PID 1 的 plymouthd 伪记录会同时满足两类栈。通用回放只承诺检查导出，不能拿它替代 [C1 重新组装 C0 私有回执](../../scripts/hs-mux-h2-ufs-healthy-check.py)。[采样回归](../../scripts/h2_ufs_healthy_test.py)在重算摘要后再检查进程身份、符号和故障行。清理模块也须核路径、类型和挂载情况，不能以文件计数代替归属；[临时根回归](../../scripts/hs-mux-h2-ufs-healthy-runner-test.py)覆盖增删、错属主和嵌套挂载记录。

## 中断后不能据一帧或两份相同数据重试（2027-01-01）

`sha256sum -c` 忽略注释，而回滚单的设备、写入偏移、范围和停止条件恰好写在注释里。基线 `f43acea336` 单改偏移仍能通过私有备份检查。现在从固定脚本逐字节重建整份回滚单，并校验原分区摘要文件。ARM 后在启动观察器前同步回执，恢复前独占创建并同步 `restore.intent`，不以缺确认推断没写过。

初稿要求两次扫描字节相同，误拼第一份两次也会通过；只核 BACKUP、BOOT、WITNESS 还会漏掉租约、启动身份和后续记录冲突。[中断回归](../../scripts/h2_ufs_inspection_test.py)要求不同序号、相同内容和同轮日志前缀。帧合格不补 GO，数据同原件不证明发生过恢复；[检查结果](../../reports/dwc3-v19-h2-c1-a4-c-device-20270101.md)始终否决写入与重试。
