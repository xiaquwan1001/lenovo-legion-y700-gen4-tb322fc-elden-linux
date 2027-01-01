# CPU 调频与内存带宽

[SCMI 首项失败、重试和投票](reports/scmi-decision-20270101.md) · [两轮 QEMU 记录](reports/artifacts/scmi-20270101/repeat.tsv) · [离线回归](scripts/test-scmi.py) · [本地预查差分](patches/0001-scmi-check-icc-before-registration.patch)。

保留 [elden 板级回退](../../dts/patches/local/scmi-cpufreq-20261230/0001-arm64-dts-qcom-sm8750-elden-keep-scmi-dvfs.patch)。[生产 vk212 采集](scripts/collect-policy.sh)只读，不在平板加载[虚拟机模块](scripts/scmi-lab.c)。APSS watchdog 另验，不能为验证带宽恢复默认 watchdog。
