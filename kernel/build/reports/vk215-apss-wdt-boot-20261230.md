# vk215 原件为何停在 D01：APSS watchdog 对照（2026-12-30）

**原件 0/1 到候选 SSH；只禁用 watchdog 的完整诊断件 3/3 到候选、3/3 回生产，严格收尾 2/3，quick 0/3。** 触发条件定位到 elden 的 `/soc@0/watchdog@16410000`。未证实复位原因、第一条出错指令及是否执行到 `/init`。不签 D01，不把诊断件当原件。

## 先核启动身份，再看有无日志

- [D01 时间线](artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-events.tsv)：整套模块 1522/1522；`021-ram` rc=0，约 50 秒后 SSH 可达，但[读回](artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-identity.txt)是生产 `g0c176e8fd5eb`、新 boot_id `7d5f87f6…`，不是 `ge0b91505a034`；身份门及恢复阶段均报 65。一次性 RAM 启动不替换 boot_b；若复位或临时启动中止，后续普通引导仍走原 b 槽。没有证据表明 ABL 重试耗尽、切槽，或一定发生了 watchdog bite。返回生产的新 boot_id 只能证明不是原会话一直在线。
- [逐轮原值摘要](artifacts/vk215-regressions-20261230/rounds.tsv)与[拆包核对](artifacts/vk215-regressions-20261230/image-comparison.txt)：两臂原 DT 均 0 B，两臂生产 DT 均有日志。**最强对照**是 `947bc7f0…` 与 `bff8f52e…`：同 vk215 Image.gz、同 diag ramdisk `7c3d77f3…`、同 header 参数，原 DT 删节点后 pack 与实测 DT 一致，0 → 71,063 B，后者含 `Run /init as init process` 及首尾标记。五臂 `diag_safe_end=1`，这和三次完整系统的 `safe_end` 是两组数字。
- 两个 diag 版本不能混成全矩阵固定 initrd。`k212d215/diag-boot.img` 现为 `3f7f65da…`，不是事件里的 `03b22b76…`；取其 kernel/DTB/header，换回 `k215d212` 的旧 diag ramdisk `62420fd9…`，只在内存重组，精确命中事件 SHA。完整镜像 `c0ed1c0d…` 用 libfdt 扩 4096 B、只设 `status=disabled` 后 DTB SHA `a0e17ba5…`，与 [`6f544c07…` 的载荷](artifacts/vk215-nowdt-ondevice-20261230/watchdog-fix.txt)一致。第 1 轮回生产时失败单元 1、`safe_end=0`；后两轮为 0、1。不能把“回到了原核”计为“全部验收成功”。
- 诊断 `init` 要先挂 proc/sys/dev、等待块设备并挂根才能把日志写入 `/var/tmp`；持久化失败才尝试 USB ACM，最后主动重启。0 B 只能判“没有取到候选 init 标记”。原 DT 的 vk215 控制台只有生产 UTS，没有候选异常栈。只读复查 D01、两次原 DT 诊断及删节点后返回的生产内核 journal，未见可归属候选的 reset reason、external abort 或 panic；`Hard watchdog permanently disabled` 是另一类检测器。

## 代码路径与处置

[上游 6554c11efd6d](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=6554c11efd6dc54583af80808db445be43f55a23) 已在 `8e6c3adc3a61`，不是 pstore v3、旧本地备料或 H08 新增。B01 `e0b91505a034` 的 `sm8750.dtsi:6453` 默认可用，`qcom,apss-wdt-sm8750` 后跟 `qcom,kpss-wdt`，基址 `0x16410000`、长 `0x1000`、sleep_clk、SPI 0 上升沿；无 `sram`、`timeout-sec` 或私有 bark 时间。`Documentation/devicetree/bindings/watchdog/qcom-wdt.yaml:56` 已有该串。两个实测 Image 内嵌 `CONFIG_QCOM_WDT=y`，不等根文件系统加载模块。

B01 `drivers/watchdog/qcom-wdt.c:224–257,263–381,412–422` 用 fallback 匹配 KPSS，映射、开时钟、申请可选 bark IRQ，若到达 bootstatus 读 `WDT_STS`（+0xc），再读 `WDT_EN`；仅已运行才重设超时并标记 `WDOG_HW_RUNNING`。已有接管逻辑，不应先假设漏喂狗。另见 `drivers/firmware/qcom/qcom_scm.c:2436–2471` 的 Gunyah 设备注册分支，B01 未配 `GUNYAH_WATCHDOG`。[旧备料](../../dts/patches/local/apss-wdt-20261125/README.md) 预警过受保护窗口的可能性；hamoa 的 reserved 在 **0x17410000**，不证明本机地址归属。无证据把寄存器读取、IRQ、固件权限或超时中的某一条定为死因。

1. 下一 RUN 由 H08 合入[板级禁用补丁](../../dts/patches/local/apss-wdt-disable-20261230/0001-arm64-dts-qcom-sm8750-elden-disable-apss-watchdog.patch)。代价是没有该 APSS 硬件看门狗；不改全 SoC，不声称有替代硬件保护。[四组主机检查](artifacts/vk215-regressions-20261230/host.txt)复编原 DTB 字节一致，单补丁和与 CPU 回退补丁叠加均可编；源码补丁版未上机。新[成品门](../scripts/check-elden-daily-image.py)对 vk213/214/215/nowdt 分别报 0/9/1/0，0 不证明运行正常。历史 B02 依据旧版检查器，不追改原签收。
2. 要保留 APSS 功能，先取得平台可访问性、复位来源或独立早期串口证据，区分 probe、接管、固件复位；不盲读 MMIO、不用延长 timeout 猜修。未证实前不提全局禁用或所有权结论。现有 [Q01](artifacts/daily-elden-20261230T044140Z/Q01/result.md) 验的是 virt/引导和取证，不模拟此窗口。新候选重走 B01/B02/Q01、整套模块及 D01 三轮；原件不再作为启动正例。

## 复核入口（仓根，离线）

```bash
T=kernel/cache/trees/active/daily-elden-20261230T044140Z-B01
D=device/out/daily-elden-20261230T044140Z-hw/parent
rg 'log_bytes|image_sha|diag_safe_end' "$D"/diag/{prod,k215d212,k212d215,.,nowdt}/boot-result.txt
rg 'observed_boot_id|quick_rc|restored=|safe_end=' "$D"/nowdt-test/{attempt1,attempt2,.}/result.txt
git -C "$T" apply --check "$PWD"/kernel/dts/patches/local/{apss-wdt-disable,scmi-cpufreq}-20261230/*.patch
PYTHONPATH=device/scripts python3 -B - "$D/diag" <<'PY'
from hashlib import sha256
from pathlib import Path
import sys
from mkbootimg import read_image, compose
root = Path(sys.argv[1])
_, parts, hdr = read_image(root/'k212d215/diag-boot.img')
parts['ramdisk'] = read_image(root/'k215d212/diag-boot.img')[1]['ramdisk']
img = compose(**{k+'_data': v for k, v in parts.items()}, **hdr)
assert sha256(img).hexdigest() in (root/'k212d215/boot-result.txt').read_text()
PY
```
