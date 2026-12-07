# 第四十六轮（2026-12-07）PLAN —— deploy 门期望值对齐设备现态（T88 基线 = 官方包）

> 来源 = 第四十五轮 lane a 的同趟发现（`reports/kbd-grid-dedup-r45-20261207.md` §3 的 D1/D3）：
> `deploy-desktop-shell.sh --check` 有两条 MISS **不是设备坏，是门的期望值停在旧栈**：
> - D1 `MISS phosh-osk-stub`：设备已随 phosh 0.59 全量对齐走 `phosh-osk-stevia 0.59.0-1`（`phosh-osk-stub` 不在位）；
> - D3 `MISS phosh-mobile-settings 版本 0.59.0-1（期望 0.55.0-elden1）`：设备已是**官方包 0.59.0-1**（T88 裁决 = 长期基线对齐发行版全量包），
>   而门只认自编 `0.55.0-elden1`。
> D2（语音输入 `--selftest` 红）需 STT 件/模型 ⇒ 归人，不在本轮。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **a** deploy 门期望对齐 | `PKGS` 的 OSK 件改 `phosh-osk-stevia`（0.59 栈）并把 `pms` 版本判据改成「**允许集** 0.55.0-elden1 / 0.59.0-1 + 其它 6 条事实判据不变」，run 档不再降级官方包；注释同步 | L0 | `scripts/deploy-desktop-shell.sh`、`reports/deploy-gate-expectations-r46-20261207.md`、`TASKS/next/T77.md`（指针） | `bash gate.sh --lane a` |

## 判据

- ① `bash -n scripts/deploy-desktop-shell.sh` rc=0；
- ② 版本谓词有判别力（**自证**）：`pms_ver_ok 0.59.0-1` 与 `pms_ver_ok 0.55.0-elden1` 各 rc=0；`pms_ver_ok 0.46.0-1`、`pms_ver_ok ''` 各 rc=1（函数体从脚本里现取，不另写一份）；
- ③ `PKGS` 里不再有 `phosh-osk-stub`、含 `phosh-osk-stevia`；`PKGS` 条目数不变（改前实测 12），`grep -c` 现查；
- ④ 设备上 `deploy-desktop-shell.sh --check` 的 §2 与 §24 全 `ok`（只剩语音输入 1 条 MISS，归人）；整体 rc 只要不比改前多 MISS 即算进步（记录两档数字）；
- ⑤ 报告含改前/改后两档 `--check` 的 MISS 清单与原始行。

## 收尾（L0）

`gate.sh --all`、`docs-health --brief`、`check-doctor.sh` ⇒ FAIL=0；reports 索引/孤儿双 rc=0；`git commit`。
