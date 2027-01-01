# #962 H2 健康对照不能只拼接探针与重启的成功行

[旧核第二轮](../../reports/artifacts/dwc3-v19-h2-c1-a1-stacks-20261230/control/window.txt)有三段观测。即使只改 high1 的宿主口、把起始 debug_locks 改成 0、把探针改绑其他函数或多塞一条 WLAN 请求声明，旧回放仍会接受。原因是只在局部找成功行、只数探针名或只看结束值，没核对完整顺序、探针定义与入口条件。

[回归](../../scripts/hs-mux-h2-c1-test.py)对临时副本独立变异 16 次。逐段绑定同一端口、相邻 devnum、代次、探针组、锁状态、WLAN 见证和唯一重启声明；冲突即拒收，不补发请求。[对照结果与边界](../../../reliability-next/usb-recovery/reports/h2-c1-ufs-healthy-20270101.md)。
