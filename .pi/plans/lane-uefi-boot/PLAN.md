# PLAN: lane-uefi-boot — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D7`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

Mu esp-first 重放 OK=84 / FAIL=0；p69 证 `BOOTAA64.EFI` **未被执行**（走 Mu LinuxLoader 直接交核）；Gunyah 已结项。

## 2. 开放项清单

- ① 区分「RAM 形态 UFS 读不出 ESP」vs「本载荷没进 BDS」= flashed 形态复现。源：`TASKS/dim/D7.md` L7 开放项①。
- ② BDS/GRUB 菜单屏上取证。源：同 L7 开放项②。
- ③ `boot_a` 冷起回归（改过 UEFI/EDK2 侧后，Android 槽冷起必须仍可）。源：同 L7 开放项③。

## 3. 判据

- ① 的判据（源：`archive/20261219-reports-old/uefi-mu-espfirst-replay-20261121.md` §8 重放夹具）：同载荷两形态（RAM vs flashed）读数可直接对比；
  已立结论 = 84/0 的前提是 RAM 形态 ⇒ flashed 形态需复跑同一夹具。
- ② 的判据：屏上取证（人肉看屏后落截图/目视记录）；按 AGENTS「上机先过 QEMU」先写/跑 QEMU 对照，
  QEMU 判不了的面（真 UEFI 固件路径、EFI-stub 差异、电源域）显式写「需上机」。
- ③ 的判据：`boot_a` 冷起后 Android 可起（槽属性自检 + 冷起一次，不写盘方案优先）。

## 4. 指针

- 源：`TASKS/dim/D7.md`（L7 开放项①②③）。
- 报告：`archive/20261219-reports-old/uefi-mu-espfirst-replay-20261121.md` §8、`archive/20261219-reports-old/uefi-dtbo-a-rootcause-20261110.md`；
  QEMU 口径 `archive/20261219-reports-old/qemu-usage-survey-20261112.md`、`scripts/qemu-full-chain-smoke.sh`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D7 行）。
- 边界：本 lane 是**非主线**拓展面（`TASKS/README.md` §4），不阻塞 G1–G3。
