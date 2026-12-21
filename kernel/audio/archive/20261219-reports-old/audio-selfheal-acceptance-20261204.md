# 音频自愈验收 + vk200 上机（第十一轮设备窗，2026-12-04 15:5x–16:0x CST）

> 前序：`archive/20261219-reports-old/audio-boot-race-20261204.md`（定因 = ACP 探测竞态）、`archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`（vk200 件的零写盘试机）、
> `archive/20261219-reports-old/vk200-preserve-mask-20261204.md`（件与账）、`archive/20261219-reports-old/device-deployed-gate-20261204.md`（新门）。
> 设备 TB322FC/`HA2EXB0E`，起点 = 生产 boot_b `7.3.6-debug-vk189-suspend-ga6726a2def8f`，本轮零人工干预。

## 0. 一句话

「音频自愈」在交接时**其实一次也没生效过**（三处实现缺陷，实测抓到），修好后 `sysrq` 重启一次即达标：
无需任何人工动作，`wpctl` 同时有 `内置音频 Speaker playback` 与 `Internal analog microphone (WCD939x AMIC1)`，
自愈 unit 自己打印「真 sink+source 在（第 1 次检查）⇒ 无需动作」。随后把 vk200（preserve-mask）持久化进 boot_b，
`SMR mask … out of range` 22→**0**、fastrpc cb 11→**15**、其余回归全绿。

## 1. 交接态实测（修之前，15:37–15:45）

| 判据 | 读数 | 命令 |
|---|---|---|
| 音频节点 | 只有 `37. 虚拟输出`，Sources 空 | `wpctl status`（以 uid 1001 + `XDG_RUNTIME_DIR`） |
| unit 状态 | `is-enabled`=enabled、`is-active`=failed | `systemctl --user is-enabled/is-active wireplumber-alsa-selfheal` |
| 历史 journal | `第 1 次 ⇒ 重启 wireplumber` 后 **4 ms** `status=15/TERM`；随后 `start-limit-hit` | `journalctl --user -b -o short-precise` |

## 2. 三处实现缺陷（都是实测，不是推测）

| # | 现象 | 机制 | 修法 |
|---|---|---|---|
| ③ | 脚本打印「第 1 次」后 **4 ms** 被 `15/TERM` | unit 写了 `After=wireplumber.service`：`systemctl restart wireplumber` 的**停序**会先停它自己（journal 里 TERM 在 `Stopping wireplumber.service` 之前 1.5 ms） | unit 改 `After=pipewire.service`；就绪由脚本自己轮询 `wpctl status` |
| ④ | 自愈 120 s 被 `TimeoutStartSec` 杀（`Failed with result 'timeout'`） | `systemctl --user restart wireplumber.service` 不带 `--no-block` 时客户机会一直等 job，实测 **>40 s 不返回**（单独在 shell 里跑同样卡） | 改 `restart --no-block`，由轮询判结果 |
| ⑤ | 轮询很慢、3 次尝试能耗掉整分钟 | 坏态下 **`wpctl status` 单次 14 906 ms**（15:46 实测）；原脚本每次检查调两次、且用「数 sleep」计 WAIT | 每次检查只调一次 `wpctl` 并套 `timeout 6`；轮询改**壁钟截止**（`date +%s`） |

另修一处部署脚本缺陷：`as_user()` 里 `XDG_RUNTIME_DIR=… cmd1; cmd2` 只作用于 cmd1，后面的
`systemctl --user enable/reset-failed` 落到 root bus（实测报 `Failed to connect to user scope bus`）⇒ 改 `export`。
部署脚本原先**只装 wait 那两件**（自愈脚本/unit 没进部署路径），本轮补齐为四件 + `enable`。

件（仓内真源，设备上 sha 已核）：`scripts/wireplumber-alsa-selfheal.sh`、`scripts/systemd/wireplumber-alsa-selfheal.service`、
`scripts/deploy-wireplumber-alsa-wait.sh`（`--verify-only` 可复查四件）。

## 3. 反作弊（阴性对照）

用假 `wpctl`（只打印 `虚拟输出`）在设备上直接跑脚本 `/tmp/fakebin/wpctl`：

```
[alsa-selfheal] 第 1 次：只有虚拟节点（sink=0 source=0）⇒ 重启 wireplumber
[alsa-selfheal] 已达上限 1 次仍未出现真 sink+source ⇒ 交给人工（…）
neg_rc=0
```

= 判据会红、会在上限后诚实退出（exit 0、不挂、不自杀），不是恒 PASS。假的 `wpctl` 撤掉后真机复查仍 PASS。

## 4. 重启验收（`echo b > /proc/sysrq-trigger`）

| 项 | 值 |
|---|---|
| boot_id | `f8058eaa-ceb3-4b64-88b4-f1029d2e2bfe` → **`677dbbd5-9158-4d6f-9ebe-a339f2f0e2b6`** |
| 开机 journal | `[wait-alsa] ready after 0s（mixer 控件 122）` → `[alsa-selfheal] 真 sink+source 在（第 1 次检查）⇒ 无需动作` → `Finished wireplumber-alsa-selfheal.service` |
| Audio 段 | `56. 内置音频 Speaker playback` + `57. 内置音频 Internal analog microphone (WCD939x AMIC1)`，两者都是 `*`（默认） |
| 采集实测 | `pw-record --target 57 … /tmp/mic.wav` → 1 124 644 B（不是「只有节点」） |
| 播放 | `device-regression --quick` 的 `[PASS] audio` 项同时命中 Speaker |

## 5. vk200 持久化（`scripts/flash-b.sh out/boot-elden-vk200.img --reboot`）

```
signed 件 sha256=7bb214c4…2bb3bd（O_DIRECT 直读，96 MiB）
boot_b 写前属性 byte6=0x77 retry=6 active=1 succ=1 unbootable=0
readback sha256=7bb214c4…2bb3bd  ⇒ OK
```

新 boot 后（boot_id `78f20fa7-0ec6-4d41-a018-b4039433b47f`）：

| 判据 | vk199（生产，上一 boot） | **vk200（本 boot）** |
|---|---|---|
| `dmesg \| grep -c 'SMR mask .* out of range'` | 22 | **0** |
| `Adding to iommu group` 行数 | 26 | **35** |
| `fastrpc:compute-cb@…: Adding to iommu group` | 0（11 个 cb 被打挂） | **15** |
| `Unhandled context fault` | 0 | 0 |
| `card0-DSI-1` | connected | connected |
| `phoc` / `--failed` | 1 / 0 | 1 / 0 |
| `device-regression --quick` | 7P/0F/3S | **8P/0F/2S**（audio 由 SKIP 转 PASS） |
| 音频 sink+source | 有（自愈前=无） | 有 |
| 传感器 | — | `ssccli --sensor accelerometer` = `X=-1.60 Y=0.05 Z=-9.48 m/s²`（face-up） |

注：`AccelerometerTilt` 在 ssh shell 里读回 `undefined` 是**会话面**现象（`monitor-sensor` 报
`Sensor claim not allowed`：claim 只发给 seat 会话），非设备故障；真值用 `ssccli` 直接证。

## 6. 新门（`scripts/doctor/46-device-deployed.py`）真机首跑

`python3 scripts/doctor/46-device-deployed.py` → **rc=0，13 项全绿**，2 条 WARN（UTS 命中 vk199/vk200 两行、
BT 控制器 `Powered: no`）。JSON 落 `out/device-deployed/latest.json`。

**首跑抓到一个判据 bug（门自己暴露的）**：`video-nodes` 原来数 `/sys/class/video4linux/` 目录共 51 条，
其中 32 条是 `v4l-subdev*`（**本来就没有 /dev 节点**，访问走 media controller）⇒ 恒判 19 vs 51 假红。
已改为只数 `video[0-9]+`（19 vs 19）；`--selftest` 9/9 仍绿、离线仍诚实 SKIP。

## 7. 复跑命令

```sh
bash scripts/deploy-wireplumber-alsa-wait.sh --verify-only
python3 scripts/check-device-deployed.py --json
python3 scripts/doctor/46-device-deployed.py
bash scripts/device-regression.sh --quick
ssh root@192.168.7.1 'dmesg | grep -c "SMR mask .* out of range"; dmesg | grep -c "Adding to iommu group"'
```
