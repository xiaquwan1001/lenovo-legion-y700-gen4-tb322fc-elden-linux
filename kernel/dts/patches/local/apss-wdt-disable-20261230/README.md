# elden 板级 APSS watchdog 隔离

**0/1 → 3/3 到候选 SSH** 是旧二进制 DT 对照，不是本补丁的上机记录。仅对 elden 设置 `disabled`，不推断 MMIO 归属，不修改通用驱动。代价是该 watchdog 不可用。

[补丁](0001-arm64-dts-qcom-sm8750-elden-disable-apss-watchdog.patch) 适用 B01 `e0b91505a034`（H08 后），交下一 RUN 的 H08 集成。详见[诊断和复核命令](../../../../build/reports/vk215-apss-wdt-boot-20261230.md)、[主机编译结果](../../../../build/reports/artifacts/vk215-regressions-20261230/host.txt)。未上机、未部署。
