# #836 gdm3 与 greetd 双 display manager 抢 seat0：屏幕「进锁屏又被关掉」，而 phoc=1/failed=0 判据全绿

> 发现：2026-12-04 23:1x（用户报「设备进 phosh 锁屏后自己关掉、重新上电」，并明确纠正两件事：
> 过热不是自动重启的原因 —— 是用户看到过热后主动重启；且当前不过热）。
> 取证与修复报告：`archive/20261219-reports-old/dual-dm-gdm-greetd-20261204.md`。机检：`scripts/doctor/47-single-dm.py`。

## 现象

- 开机后屏幕短暂出现类似锁屏的界面，随即黑掉/消失，用户以为设备关机，手动重新上电。
- 设备侧一切「常规判据」都正常：`phoc`=1、`phosh`=1、`systemctl --failed`=0、
  `card0-DSI-1 connected`、`device-regression --quick` 8 PASS。
- 各 boot 的 `Reached target gnome-session-shutdown` 计数 **16–24 次**，`gdm-greeter` /
  `gdm-greeter-2` 会话每 **1–2 秒** 一建一拆。

## 成因

- `greetd`（我方登记入口，`packaging/elden-userland/services.tsv` 有行）与 `gdm3`（2026-12-02
   装 GNOME 相关包时被带进来，**services.tsv 里没有**）同时启用。
- `gdm.service` 声明 `Alias=display-manager.service`，装包时抢走了
   `/etc/systemd/system/display-manager.service`（12-02 20:01 创建）。
- GDM 的 greeter GNOME Shell 在这台机器上起不来：
   `org.gnome.Shell@gdm.service: Failed with result 'protocol'` ⇒ GDM 内部每 1–2 s respawn 一轮，
   与 greetd 抢 tty7/seat0。

## 关键坑：`gdm3.service` 只是 `gdm.service` 的符号链接

```
/usr/lib/systemd/system/gdm3.service -> gdm.service   (Debian 侧别名，10-20 创建)
```

⇒ **只 `systemctl mask gdm3.service` 无效**：实测 mask 后 gdm 仍被拉起（pid 21270，
cgroup `/system.slice/gdm.service`）。必须 mask **真名 `gdm.service`**，并同时停掉实例。

## 判据

| 判据 | 命令 | 健康值 |
|---|---|---|
| DM 归属 | `readlink -f /etc/systemd/system/display-manager.service` | 指向 `greetd.service` |
| 双名状态 | `systemctl is-enabled gdm gdm3 gdm.service gdm3.service` | 全 `masked` |
| 进程面 | `pgrep -xc gdm3` | `0` |
| 桌面归属 | `pgrep -x phoc \| wc -l` | `1` |
| 抖动 | `journalctl -b0 --since -90s \| grep -cE 'gdm-greeter\|gnome-session-shutdown'` | `0` |

`phoc`=1 / `--failed`=0 / `card0-DSI-1 connected` **都不能**判这条 —— 抖动结束后它们全部成立。

## 修法（已上机，2026-12-04 23:2x）

```sh
systemctl disable gdm3                      # 仅删别名，不够
systemctl mask gdm3.service                 # 仍不够（它是符号链接）
systemctl mask gdm.service                  # 真名，这一步才生效
systemctl stop gdm.service
rm -f /etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
systemctl daemon-reload
```

修后读数：四个名字全 `masked`+`inactive`、`display-manager ⇒ greetd`、`gdm3 进程 = 0`、
`phoc`=1、`--failed`=0、**45 s 抖动 0 次**。回滚见报告 §3.1。

## 防复发

- 机检：`check-doctor` §47（`scripts/doctor/47-single-dm.py`，ALL 档，不进 FAST），
  `--selftest` 11/11（7 种打坏各自判红，`masked`/`disabled`/`not-found` 合法）。
- 口径：`packaging/elden-userland/services.tsv` 是「我们启用什么」的唯一真源；
  **未登记的服务被装包启用时，必须 mask 真名并登记 mask 口径**，否则下次升级又会抢别名。

## 与「遗留 watchdog」的关系

`q28-boot-watchdog` 经查是 `disabled` 且脚本有四重保护（只认任一 `cardN`、需 Q28 签名、
需 session 失败、`reboot2` 能力自检）⇒ **不是它**。但同类风险成立：任何 `WantedBy=multi-user.target`
的 oneshot 都可能被误认为「误判重启」的嫌疑人，判据应看 cgroup/`is-enabled` 而不是猜。
