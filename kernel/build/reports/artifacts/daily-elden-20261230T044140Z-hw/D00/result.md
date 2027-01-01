# D00 5/5 · vk212 生产基线与恢复

RUN `elden-20261230T044140Z-hw`。实载 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，映射 GRUB 默认 0 的 vk212，不按 LOCALVERSION 猜版本。[窗口基线](window-baseline.tsv) SHA-256 `8173761262d6b4f74b26b9c6d45903d3dac6ea2f66d0fc8880558f1f90b1f6d4`；[系统与恢复](baseline.tsv) `d670f0181ae8702b9cd85c289fcaa69d6087f5d3054c87f3c2f10c5329d37bb6`。

1. H09 `467bbe50fc9ca59f4a0d6ba2fe5a6113124e37216a0a1599dfe7f2469d384568` 经 critical 执行 D00 rc=0。[前检](round-1/pre.tsv) active=b，boot_b `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`，SOC 100%，25.3°C，USB online，空闲，根 /dev/sda17。cmdline 已对租约核身份，不公开设备标识。
2. [快速回归](quick.json) 8 PASS、0 FAIL、2 SKIP（零窗口、未选 UI）。[功能清点](round-1/baseline/functions.tsv) `ecc59a9f438c16d72af8eb8211bda45b55b3b5eba0d5a46f7fd52e4f4d368c60`：Wayland EGL Adreno 830，Turnip，DSI connected，Lenovo-Y700-Gen4 2 播放 / 1 采集，ADSP/CDSP running；[原始摘要](round-1/baseline/private.sha256)。Vulkan 枚举不代表渲染负载通过，vkcube 120 帧命令 20 秒超时 rc=124。
3. [基线故障原句](kernel-observations.txt)：0.33–0.35 秒 DSI PLL(0) 同型锁失败 4 行；GC08A8 读 ID 超时 -110，只有一颗传感器绑定，模块加载不等于出帧。普通重启后只读复查同型 PLL 4 行，GC08A8 12-0031 已绑定；间歇性未解。0 failed、0 deferred。外设预约：实体触控、左右声学和双马达、无线对端、双口/DP、双摄图卡、旋转光感及唤醒夹具、隔夜供电均未证实。
4. [事件](round-1/events.tsv) `3b5e35ec6827b913ff6c789daeb199a633d675a47b1fadd43c0451e74787a148`，普通重启，66 秒后 SSH 返回，[读回](round-1/post.tsv) boot_id `81d3291f-0258-457f-abc8-f9e2255c8a03` → `bb8dd8e8-cecd-4ef0-a849-db2d536a7252`，槽、UTS、boot_b、GRUB、根一致，无新增失败单元。
5. [清理](round-1/baseline/cleanup.tsv)、[熄屏](round-1/screen.txt) Off / 4，restore=0，租约 0。未进 BL、未部署模块。此卡只确认基线可比和恢复路径，不给任何候选功能签收。
