# 时间自愈：断网与锁竞争离线回放（2027-01-01）

**14/14 组分支断言符合当前实现，新增真机样本 0。** 两脚本都不识别 captive portal。给 `time-sync` 的 302 和 200 回复带同一 `Date` 时都触发设时桩；设时返回 1 仍记 `http-date step`。120 s 只管能否开始下一轮，回放中重试段可走到 125 或 145 虚拟秒。两边拿不到锁都立即 exit 0，但**拿到锁后断网不是快退**。这不是校时成功、真实互斥或开机时序验收。

## 复跑与隔离

仓根，Python 3 标准库和 `/bin/dash`；无需网络、特权、设备或 QEMU：

```sh
python3 -I -B -S hostnet/scripts/test-time-baseline-offline.py
```

[回放器](../scripts/test-time-baseline-offline.py) 对两脚本的已审阅字节先验 SHA-256，另验发行副本逐字节相等、两份 systemd unit 关键字段；输入漂移拒跑，勿直接换散列放行。只把内存中重定位后的运行段交给 dash，不直接运行或 source 原件。baseline 只保留 `set -u`、默认 LOG 和无参数 run 段，不测 `--check`。每例独立私有临时目录、结束清理；锁 fd 9、日志、时区文件和空输出都重定位，空目录 PATH、白名单环境、空 stdin。命令均为内建或函数，`timeout` 按参数匹配返回，绝不派发真实子命令；头处理桩限于所列响应格式。没有访问真实网络、日期、锁或服务。每例比对调用顺序、参数、日志要点、退出码、虚拟钟及 fd 9 目标。

[原始回放文本](artifacts/time-baseline-offline-20270101/replay.txt) 两次并行复跑逐字一致。额外负测初次临时 Python 命令转义错误，`SyntaxError: unterminated string literal (line 6)`，未进入测试；改为在内存向各脚本字节追加 `b'# drift'` 调 `prepare`，2/2 在执行前拒绝（`reject-before-exec: elden-time-baseline.sh`、`reject-before-exec: time-sync.sh`）。未修改输入。

## 场景与退出

以下均为**分别**给两个脚本的桩输入，不叠加耗时。默认路由立即出现、DNS 即答、NTP 每次耗 20 s 返回 124、HTTP 即答、服务操作成功且收尾 `ps` 可见 chronyd。虚拟钟每格 0.5 s，只累计显式 sleep 和注入耗时；`reply` 是构造回复，不是探测结果；`set_rc` 是设时桩退出码，`-` 表示未调用。全部 14 例脚本 rc=0。

| 输入 | baseline（5 例） | time-sync（9 例） |
|---|---|---|
| `portal`：DNS 通、NTP 不通，302 + Location + Date | 60 次 no，180 s 后 DNS 通，记「在线/受限网」 | 5 败，125 s；收 302，尝试设时 |
| `dns-http`：同上，200 + 同一 Date | 同上；无 HTTP 探测 | 同上，收 200，仍尝试设时 |
| `offline`：无默认路由，DNS、HTTP 超时 | 60 次 no，180+5=185 s，记「无 DNS」 | 查路由 180 次仍继续；90+20+5+15=130 s，1 败、无 DNS 跳出重试，仍请求 HTTP，无设时 |
| `busy`：模拟对方持锁，`flock -n 9` 非零 | 0 s，记让位，不启 NTP | 0 s，无日志，不查路由、不停启服务 |
| `recover`：恢复正控 | `set-ntp` 失败 → `enable --now chrony.service`；no→yes，3 s 即退，不查 DNS | 首败再等 5 s，第二发 2 s 成功，共 27 s；`tries=1 ntp_ok=0`，无 HTTP |
| `portal-empty`：302 不含 Date | — | 125 s，无设时、无 step 日志 |
| `bad-date`：200 + `Date: invalid` | — | 125 s，设时返回 1，仍有 step 日志 |
| `fast`：NTP 立即失败，DNS 即答 | — | 12 败，12×5=60 s，次数封顶后走 HTTP |
| `slow`：每次 DNS 成功耗 4 s | — | 第 5 轮从 116 s 开始，5×(20+4+5)=145 s，转 HTTP |

`portal` 与 `dns-http` 的差别只在 HTTP 桩；baseline 根本看不到，time-sync 只在 NTP 全败后取首个匹配的 `[Dd]ate: `，不判断状态码、跳转、正文或时间合理性。不能从明文头或日志推定来源可靠或设时成功。`tries` 是失败计数，`ntp_ok=1` 是 NTP 未成功。time-sync 非让位例均核对 stop→重试/可选兜底→start→ps；真实服务失败、裸起 chronyd、无 flock 及进程并发未测。`flock` 桩只返回成败；脚本都以 `command -v flock` 为前提，若缺工具则不互斥。若 baseline 先占锁，time-sync 让位也会跳过 HTTP 兜底。

## 版本、上限和现场边界

- [baseline](../scripts/elden-time-baseline.sh#L121-L165) `9b914f6a31d8` 对比 `b214b9c594:scripts/elden-time-baseline.sh`（`91f80596`）只改注释和 `--check` 路径提示。60 次先查再 sleep，末次 sleep 后不复查；180 s 是 sleep 合计，另有 `timeout 5 getent hosts deb.debian.org` 及没有脚本超时的 timedatectl/systemctl 调用。无 systemctl 时直接退出。
- [time-sync](../scripts/time-sync.sh#L15-L77) 与[发行副本](../../distro/packaging/elden-userland/files/usr/local/sbin/time-sync.sh) 同为 `ce2aa16a131d`。约 90 s 路由等待及停服务在计时起点前；无路由也会写 `default route after ~90s`，不是就绪证明。重试按 `date +%s` 差值在轮首检查 ≥120，非单调钟，未按剩余时间裁切本轮 `timeout 20`、`timeout 5 getent hosts ntp.aliyun.com` 和 sleep 5；其后另有 `timeout 15 curl` 和服务收尾。不能把 120 s 或各项名义值之和当硬上限；脚本末尾状态也可能取决于裸起 chronyd 的结果。
- [baseline unit](../../distro/rootfs/debian/units-extra/elden-time-baseline.service) `6dee7385e035`、[time-sync unit](../../distro/packaging/elden-userland/out/units/systemd/time-sync.service) `15ff1485a6fb` 均 `Type=simple`、`WantedBy=multi-user.target`，不是等待脚本跑完的 oneshot。前者 Wants network-online，After network-online 和 chrony，以 chronyd 路径为条件，`RuntimeMaxSec=300` 是服务运行限制而非保证脚本正常退出；后者 Requires local-fs，After NetworkManager，`Restart=no`，未设 RuntimeMaxSec。仅核仓内 unit 文本，不推断实际加载配置、锁赢家或 target 达成时间。
- [原调查 §7](time-baseline-captive-portal-investigation-20261219.md#7-落实与上机验证2026-12-20-103x104x-cst父会话) 只有 DNS/HTTP 通、NTP 不通条件下 1 次冷启。[当次日志](../../device/reports/artifacts/time-baseline-fix-20261220/post-reboot.txt#L40-L121) 可核 baseline 让位、time-sync 运行 163 s、`tries=5 ntp_ok=1`；不能以模拟的 125 s 替代。**captive 与完全离线两种现场冷启未上机**；真实竞锁及恢复后的时间准确性未证实。另行现场验收需独立确认网络条件，保留同一 boot 的两服务与 target 单调时间线、锁/重试日志、失败单元、同步状态及可信时间对照。本单未部署，不代签原卡。
