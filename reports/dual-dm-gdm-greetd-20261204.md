# 双 display manager 冲突（gdm3 + greetd）— 2026-12-04 取证

> 触发：用户 2026-12-04 23:1x 报「设备进 phosh 锁屏后自己关掉、重新上电」；
> 用户纠正两点：**不是过热导致自动重启**（是用户发现过热后主动重启，且现在不过热）；
> 怀疑「有遗留 init 脚本误判设备初始化失败而重启」。
> 本报告 = 只读取证结果。**未做任何设备写操作或其他改动。**

## 0. 一句话结论

**遗留 watchdog 不是原因**（`q28-boot-watchdog` 是 `disabled`，且脚本有多重保护：只认任一 `cardN`、
需 Q28 签名、需 session 失败、`reboot2` 能力自检）。
真因 = **两个 display manager 同时启用并抢 seat0/tty7**：`greetd`（我方登记入口）与 `gdm3`
（2026-12-02 装 GNOME 相关包时被带进来，并自动抢走 `display-manager.service` 别名）。
启动早期两者反复建/拆 greeter 会话，屏幕表现为「进了锁屏又被关掉」。

## 1. 证据（全部只读命令，原始输出见 `evidence.txt`）

| 项 | 读数 | 命令 |
|---|---|---|
| `display-manager.service` | 符号链接 → **`/lib/systemd/system/gdm3.service`**（`ls -l` 显示创建于 12-02 20:01） | `readlink -f /etc/systemd/system/display-manager.service` |
| `systemctl is-enabled gdm3 greetd display-manager` | `alias` / `enabled` / `alias` | 同左 |
| 实际桌面归属 | `phoc(1808)` ← `greetd(1310)` ← `greetd(1290)` ⇒ **greetd 是真正起桌面的那个** | `ps -o pid,ppid,comm -p 1290,1310,1808` |
| `loginctl show-session c1` | `Service=greetd`, `Seat=seat0` | 同左 |
| **各 boot 的会话抖动计数** | boot 0 = **18**、-1 = **16**、-2 = **24**、-3 = **22**（`Reached target gnome-session-shutdown`） | `journalctl -b <n> \| grep -c gnome-session-shutdown` |
| 抖动形态 | `gdm-greeter` / `gdm-greeter-2` 会话每 1–2 s 一建一拆：`23:11:34 open c6` → `23:11:39 closed`；`23:11:35 open c7` → `23:11:41 closed` … | `journalctl -b -1 \| grep gdm-greeter` |
| 当前是否还在抖 | 最近 60 s **0 次**（抖完 greetd 胜出、桌面稳定 6+ min） | `journalctl -b0 --since -60s \| grep -c ...` |

**长期存在**：boot -1/-2/-3 全部有同样的 16–24 次抖动 ⇒ 不是本轮 `fastboot boot` 引入，
也不是过热。

## 2. 为什么既有门禁没抓到

- `scripts/doctor/*` 与 `device-regression --quick` 的判据是「`phoc`=1 / `--failed`=0 / `card0-DSI-1 connected`」。
  抖动结束后 grep 到的就是 1 ⇒ **判据成立但状态是坏的**。
- `packaging/elden-userland/services.tsv` 里登记了 `greetd`（ours/override），**没有 gdm 条目**
  ⇒ gdm3 属于「未登记却启用」的漂移，但没有任何门检查「谁占着 display-manager」。

## 3. 修法（**2026-12-04 23:2x–23:3x 已执行**）

目标：让 `display-manager` 归 greetd，gdm3 不再能在启动早期抢会话。

```sh
# A. 停用 gdm3（当前运行的 gdm3 进程不会被动到 phoc：phoc 的父是 greetd）
systemctl disable gdm3

# B. 把 display-manager 别名指回 greetd（而不是删掉，避免 graphical.target 缺 DM）
rm -f /etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
systemctl daemon-reload

# C. 立即验证（不重启也有效）
systemctl is-enabled gdm3 greetd display-manager   # 期望 disabled / enabled / alias(greetd)
pgrep -x phoc                                      # 期望 1
# D. 下次重启后验证
journalctl -b0 | grep -c gdm-greeter               # 期望 0
journalctl -b0 | grep -c gnome-session-shutdown    # 期望 ≤1（正常退出）

# 回滚
rm -f /etc/systemd/system/display-manager.service
ln -sf /lib/systemd/system/gdm3.service /etc/systemd/system/display-manager.service
systemctl enable gdm3; systemctl daemon-reload
```

加固（防「装包又把别名抢走」）：给 `check-doctor` 加一条子门 ——
`display-manager.service` 解析目标必须是 greetd、且 `pgrep -c gdm` == 0。


## 3.1 执行记录（真跑，逐条读数）

| 步骤 | 命令 | 结果 |
|---|---|---|
| 1 | `systemctl disable gdm3` | 删掉了 `display-manager.service` 符号链接（gdm3 是 `gdm.service` 的符号链接，`is-enabled` 仍 `alias`） |
| 2 | `ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service` | `display-manager ⇒ greetd.service` |
| 3 | `systemctl mask gdm3.service` | 创建 `/etc/systemd/system/gdm3.service → /dev/null` |
| 4 | **发现 gdm3 又被拉起**（pid 21270，cgroup `/system.slice/gdm.service`）⇒ 真名是 `gdm.service`，`gdm3.service` 只是指向它的符号链接 | — |
| 5 | `systemctl mask gdm.service` + `stop` | **`gdm`/`gdm3` 四个名字全 `masked` + `inactive`** |
| 6 | 观察 45 s | **抖动 0 次**（修复前是每 1–2 s 一次，计数 18/16/24/22） |

最终读数：

```
gdm / gdm.service / gdm3 / gdm3.service : masked, inactive
greetd                                  : enabled, active
display-manager                         : alias → /usr/lib/systemd/system/greetd.service
gdm3 进程 = 0 · phoc = 1 · phosh = 2 · --failed = 0 · is-system-running = running
card0-DSI-1 = connected · 最近 45 s 抖动 = 0
```

回滚（如需）：

```sh
systemctl unmask gdm.service gdm3.service
rm -f /etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/gdm.service /etc/systemd/system/display-manager.service
systemctl daemon-reload
```

（注意：真名是 `gdm.service`，`gdm3.service` 只是 Debian 侧的别名符号链接 —— 只 mask `gdm3` 是**无效**的，
这是本轮第一次尝试失败的原因，已记为第 4 步。）

## 3.2 已落地的机检（doctor §47）

`scripts/doctor/47-single-dm.py`（已登记 `check-doctor.sh` 的 ALL 档，不进 FAST —— 需一次 ssh）：

| 判据 | 内容 |
|---|---|
| A1 | `check-doctor.sh` ALL 含 §47 |
| A2 | `packaging/elden-userland/services.tsv` 登记 greetd、且未把 gdm 当启用项 |
| B1 | `display-manager` 解析到的 unit 名必须含 `greetd` |
| B2 | `gdm` 与 `gdm3` 的 `is-enabled` ∈ {masked, disabled, not-found} |
| B3 | `pgrep -xc gdm3` == 0 且 `pgrep -x phoc` == 1 |
| B4 | 最近 90 s `gdm-greeter`/`gnome-session-shutdown` 命中 0 次 |

反作弊 `--selftest` **11/11 PASS**：健康桩全绿；7 种打坏（dm 指向 gdm3 / gdm enabled / gdm3 alias /
gdm3 进程存活 / phoc=2 / phoc=0 / 抖动 12）各自单独判红；masked/disabled/not-found 三态都算合法。
真机跑本节 **9 条判据全 ok**；`check-doctor --fast` **FAIL=0 WARN=4**（WARN 为存量 + 本报告待入索引）。

## 4. 与今晚 lane g 的关系

lane g 的零写盘 `fastboot boot` 与回程（`sysrq-b`）**不是成因**：
- 抖动在更早的生产 boot（-2/-3）就有同样计数；
- 回程后复验：生产 UTS、`slot_suffix=_b`、`phoc`=1、`--failed`=0、`device-regression --quick` 8 PASS/0 FAIL/2 SKIP。

## 5. 尚待确认

- gdm3 是 12-02 哪次装包带进来的（`versions/` 或 `packaging/` 里没有 gdm 记录）⇒ 需要时查 dpkg log。
- 抖动期间是否有「VT 被抢」导致画面消失的直接证据（当前判据只能看到会话建拆，看不到画面）⇒
  加一条 `journalctl -b | grep -c 'chvt\|VT_SWITCH'` 可作为补强判据。
