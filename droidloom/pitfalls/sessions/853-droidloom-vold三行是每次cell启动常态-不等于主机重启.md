# #853 droidloom 的 `vold: Failed to open default fstab` / `bootctrl` / `reboot_on_failure` 三行是**每次 cell 启动的常态**，不等于主机重启

- **日期**：2026-12-06（第三十三轮；`reports/droidloom-b2a-recipe-override-r33-20261206.md` §3）
- **推翻**：PITFALLS **#851 缺口 3（b2b）**「61 的 vold 失败 ⇒ init `reboot_on_failure` ⇒ 整机重启」——**作废（2026-12-06）**。

## 现场

55 健康态做一次受控 `systemctl --user restart droidloom.service`，系统 journal 原文（14:21:06）：

```
init: Service vold has 'reboot_on_failure' option and failed, shutting down system.
init: init second stage started!
vold: Failed to open default fstab: No such file or directory
vold: Error reading configuration... continuing anyways: No such file or directory
vold: Error getting bootctrl v1.0 module.
```

随后 `droidloomctl status` = `Android is ready`，`boot_id` / `uptime` **不变**。

逐 boot 计数（同一台机）：`fstab` 行 + `reboot_on_failure` 行 = boot0 `2/0`、boot−1 `47/33`、boot−2 `47/42`、boot−3 `1/1`
⇒ 健康 boot 与非健康 boot 都有，**没有区分力**。

## 结论

- `reboot_on_failure` 在这里的语义 = **Android init 关掉 cell 并 re-exec 第二 stage**（紧跟着就有 `init second stage started!`），**不是主机重启**。
- 判「主机重启」只认：`boot_id` 变化 / journal 里的 `kernel: Booting Linux on physical CPU` 行 / `uptime` 归零；三者同时看。
- 「主机重启但 journal 里没有 `systemd-shutdown` / `Reached target Shutdown` / `kernel panic` / `thermal` 行」= abruptly 断电类（POR/硬件面），
  按 `~/hw-stability/AGENTS.md` 取证，**不要在 vold/fstab 上继续找**。
- 61 档实验（2026-12-06 14:00:10 那次）正是这一类：boot −1 末尾无任何 shutdown 标记 ⇒ 成因仍未定，需要 pstore/串口落盘才谈得上定位。

## 机检

```sh
journalctl -b -1 -q | grep -E "systemd-shutdown|Reached target Shutdown|kernel panic|thermal"   # 空 = 无干净关机
journalctl -b 0  -q | grep -c "Booting Linux on physical CPU"                                    # 1 = 本 boot 起点
cat /proc/sys/kernel/random/boot_id                                                              # 跨实验比对
```
