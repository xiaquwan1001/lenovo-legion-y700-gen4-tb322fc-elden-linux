# #955 fastboot boot 只合 active 槽 dtbo：active=a（stock Android）必卡 Lenovo logo 回 fastboot

## 现象与机理

- 两系统共存态：**a 槽 = stock Android**（`dtbo_a` 是原厂 Android DTBO overlay，magic `D7B7AB1E`），**b 槽 = Linux**（`dtbo_b` 是 4 KiB 全 0 假件）。
- `fastboot boot <Linux boot.img>`（零写盘）时 ABL 会把 **active 槽** 的 dtbo 合并进内核 DT：
  - active=`b` ⇒ dtbo_b 假件被跳过 ⇒ 正常起 Linux；
  - active=`a` ⇒ dtbo_a 的 Android overlay 合进 Linux DTB ⇒ **卡在 Lenovo logo 后回到 fastboot**（不是镜像/内核问题）。
- 这是 `#194/#600`（dtbo_a 是 a 槽卡 logo 真根因）在「a 槽装回 stock Android」后的直接复现条件。

## 判据与机械门

```bash
# 现态（含 active 槽风险行）
device/scripts/device-ctl who
# fastboot boot 唯一入口（自动读 getvar current-slot；active=a 直接拒绝）
SER=<SN> device/scripts/device-ctl fb-boot device/out/<img>
SER=<SN> device/scripts/fb-boot.sh --check
# 保 Android 回 b 槽；确需 a 槽试件先清零 dtbo_a（代价 = Android a 槽不可起）
device/scripts/slot-switch.sh b
# 或：SER=<SN> uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh && FB_ALLOW_ACTIVE_A=1 ...
```

- 离线自检：`device/scripts/fb-boot-selftest.sh`（假 fastboot 桩断言 active=a 拒绝 / b 放行 / override）。
- 实现集中在 `device/scripts/lib-fastboot.sh` 的 `fb_boot_guard`/`fb_boot_safe`；`to-fastboot.sh --boot`、`trial.sh`、`autotest-cycle.sh`、`mod-loop.sh` 均已接入。

## 摆放（agent 一眼发现）

1. 仓根 `AGENTS.md` 硬断言一行（每会话常驻加载）。
2. 现态唯一判据 `device-ctl who` 直接打印 active 槽 + 风险（Linux 与 fastboot 两侧）。
3. `fastboot boot` 工具级闸：`device-ctl fb-boot` / `fb-boot.sh`，旧脚本全部对齐。
4. `device/docs/DEVICE/README.md` §槽位、`device/README.md`、`device/docs/RUNBOOK-BRINGUP/README.md` 同口径说明。

- 证据：device/scripts/fb-boot-selftest.sh; device/docs/DEVICE/README.md §槽位; pitfall #194/#600
