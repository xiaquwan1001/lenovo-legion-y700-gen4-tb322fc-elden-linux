# iio-sensor-proxy 刷速 + phoc 输入表膨胀 核查 — 20261212（lane G5）

> 设备：TB322FC / elden（`root@192.168.7.1`，USB-NCM），内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`（boot 0：12-12 09:15:35 起，采集时 uptime 15,133 s ≈ 4 h 12 m）
> 采集：2026-12-12 13:22–13:32 CST，**纯只读 ssh**（`timeout -k 5 30`），每批都在 `scripts/device-lock.sh` 内执行（4 次持锁、逐笔串行）；**设备侧零写盘**（无 fastboot/无重启/无装包/无 systemd 变更）；未碰任何 adb serial（`MDX5T20730009849` = 他人 P40pro）
> 任务书：`TASKS/NEXT.md:281`（§4.17 A3）、`reports/dpu-hang-evidence-20261212.md` §5、`.pi/plans/2026-12-12-next-round/PLAN.md` lane G5
> 写面：仅本文件。

## 0 一句话结论

**任务书的两条数字（iio「~50 Hz」、phoc「一 boot 277 个虚拟 input / ydotoold 重建 262 次」）本轮全部未复现**：
实测 **5 Hz 采样 / 每样本 2 行 journal**（≈2.3 MB/h，12 h ≈ 27 MB，不是 3 G/12 h；3.1 G 是**全 journal 一个月的累积**），
输入表 **8 个设备 / 本 boot 0 次重建**。而**真正的膨胀源 = 一个 2026-11-28 落的 debug drop-in**
（`zz-debug-sensors-lane.conf` → `G_MESSAGES_DEBUG=all`）：它把日志打在**限速逻辑之前**，
所以「限速补丁已在机生效」这件事被日志面掩盖了。设备健康（无重启、pstore 0、桌面 7 项 PASS），
唯一 gate FAIL 是**他人 lane 的 `droidloom-cell-net.service`**（基线已从 8P/0F/2S 漂到 7P/1F/2S）。

## 1 读数①：iio-sensor-proxy 的 journal 刷速

### 1.1 任务书口径 vs 实测

| 任务书说法（`TASKS/NEXT.md:281`） | 本轮实测 | 判词 |
|---|---|---|
| iio **~50 Hz** 刷 journald | **5 Hz 采样**：稳态连续 20 分钟恒为 **300 条 `Light level sent by driver`/分钟**（=5 样本/s）；每样本出 **2 行**（`Message N for sensor N N` + `Light level sent…`）⇒ **600 行/分钟 = 10 行/s** | **推翻**（数量级差 10×） |
| **3 G / 12 h** | 本 boot：iio **84,389 行 / 9,366,701 B / 14,815 s** ⇒ 632 B/s ⇒ **2.3 MB/h**，12 h ≈ **27 MB**。`journalctl --disk-usage` = **3.1 G** 是**全 journal 从 2026-11-05 起跨 boot、全 unit 的累积**（最大单文件 72 MB，文件数远超 boot 数） | **推翻**（差 ~100×）；「3.1 G」被误当成 iio 增量 |

原始读数（设备侧计算，只有数字回传）：

```
journalctl --disk-usage            -> 3.1G（du /var/log/journal = 3.2G；/ 190G 用 71%）
journalctl -b -u iio-sensor-proxy --since -10min | wc -l   -> 1   （13:22，ALS 处于 released 态，见 §3）
journalctl -b -u iio-sensor-proxy --since -1min  | wc -l   -> 1
journalctl -b -u iio-sensor-proxy --since -60min | wc -l   -> 1
journalctl -b -u iio-sensor-proxy --no-pager | wc -l       -> 82,643（后续唤醒后涨到 84,389）
每 boot iio 行数：boot 0=82,643  -1=1  -2=274,483  -3=1,189  -4=20,034
每 boot iio 文本字节占比：boot 0  9,366,701 / 11,258,948 = 83.2%（iio 是全 boot journal 文本的最大噪声源）
                          boot -2 30,990,398 / 34,832,936 = 89.0%
稳态速率样张（`Light level sent by driver` 每分钟条数，09:15–11:34 连续 20 桶）：
  106 171 300 300 300 300 300 300 300 300 300 300 300 300 300 300 300 300 300 300
速率不是常数（另一条独立事实，防误判）：唤醒后两次 10 min 窗口 = 1,334 / 3,094 行
  （=133–309 行/min ⇒ 2.5–4.6 样本/s），**低于**09–11 点的稳态峰值 5 Hz ⇒ 采样率随 claim/lux 变化态浮动；
  但**所有观测窗口都在 2.5–5 Hz 区间**，与「50 Hz」相差整整一个数量级。
```

### 1.2 决定性发现：限速补丁**已经在机**，膨胀来自 debug drop-in

```
设备二进制  sha256(/usr/libexec/iio-sensor-proxy) = 893bc7ccee0b9a1ddcde94388c9d4c46e5c5b2a0b2d2bb9171bdb41bc27a3e4d
仓内 art.  patches-userland/iio-sensor-proxy-20261128/artifacts/iio-sensor-proxy-3.9-3elden-arm64.bin = 同上（逐字节相同）
            （对照：…-3.9-2elden-arm64.bin = e20e690d884aab7b…，未安装）
版本        dpkg: iio-sensor-proxy 3.9-3elden（arm64，local cross build, elden patches），binary mtime 2026-11-28 19:09
本 boot "Emitted light changed" 行数 = 1   （限速后的真实 D-Bus 上报；raw 回调日志 41,101 条）
```

⇒ `0001 claim 竞态 + 0002 deadband/限速（≤1 次/10 s、≤6 次/min）+ 0003 median/EMA` **在机且生效**
（D-Bus 面本 boot 只发出 **1** 次光强变化）。而 journal 膨胀的成因是
`/etc/systemd/system/iio-sensor-proxy.service.d/zz-debug-sensors-lane.conf`（**2026-11-28 16:57**，一行
`Environment=G_MESSAGES_DEBUG=all`）：`g_debug("Light level sent by driver…")` 位于 `light_changed_func()`
**限速判断之前**，所以补丁限不住 journal，只能限住客户端上报。0002 自身的 patch 说明也写着
「The SSC light sensor delivers **~5 samples/s**」（与实测 5 Hz 一致，佐证「50 Hz」是笔误）。

**一句话**：限速该做的已经做了；剩下的是**日志面降噪**（关 debug / 给 journald 加帽），不是改代理二进制。

## 2 读数②：phoc / `/proc/bus/input/devices` 膨胀

| 任务书说法 | 本轮实测（boot 0） | 判词 |
|---|---|---|
| 同一 boot **277 个虚拟 input** | `/proc/bus/input/devices` 的 `I:` 条目 = **8**；`N:` = 8（`aw86927-haptics`×2、`ydotoold virtual device`、`pmic_resin`、`pmic_pwrkey`、`NVTCapacitiveTouchScreen`、`gpio-keys`、`Lenovo-Y700-Gen4 Headset Jack`）；`/dev/input` 下 `event0…event7` + `mice/mouse0/mouse1` | **未复现** |
| `ydotoold` 重建 **262 次** | 本 boot `Started ydotool.service` = **1**（09:15:37）；`input: ydotoold virtual device` 创建 = **1**；进程 = **单实例 PID 1807**（ppid = `systemd --user` 1545，`fds=5`，含 `/dev/uinput`），`systemd show -p NRestarts` = 0 | **未复现**（且**已不可核**：`ydotool.service`(user) 现已 `masked`，无 NRestarts；`journalctl _SYSTEMD_USER_UNIT=` 过滤不到条目，user-unit 行只以 `systemd[1545]:` 形式出现） |

补充量化：

```
kernel `input:` 创建行（每 boot）：boot 0 = 9（7 固定 + ydotoold@09:15:37 + elden-back@11:32:53）
                                 -1=7  -2=10  -3=8  -4=10（-4 里 elden-back 创建 2 次）
瞬态证据：`input: elden-back as /devices/virtual/input/input8` @11:32:53，13:22 快照时已不在（I_count 8）
          ⇒ 是一条「用完即 destroy」的临时 uinput，没有泄漏
/dev/input/event* fd 持有者（全进程扫描）：phoc 6、seatd 6、systemd-logind 2、feedbackd 2、lisgd 1 = 17
phoc PID 1832，与本 boot 同期启动（start_ticks 1195 vs uptime 14,817）——单进程、未重启
```

⇒ 「277 虚拟 input」与「262 次重建」属于**mask 掉重复 root 侧服务之前的历史态**（`TASKS/NEXT.md:281` 自身也写了
「root 侧重复服务已 mask」）；当前 boot 这两个放大器都不在。

## 3 新增事实：刷速的开关是「ALS 是否被 claim」，不是代理常驻行为

```
11:32:57  iio-sensor-proxy[1188]: Handling driver refcounting method 'ReleaseLight' …
          iio-sensor-proxy[1188]: Disabling sensor (5230347032368999062 3046173514946711665)
          iio-sensor-proxy[1188]: Sensor disable request sent successfully
11:32:57 → 13:25   10min/60min 计数 = 1（静默，~112 分钟零样本）
13:25     device-regression 的 grab 唤醒显示（backlight 1024/4095，DSI-1 connected）
13:25:xx–13:26:36   逐分钟 86 / 364 行；1min=450、2min=452
13:29 / 13:31      10min 计数 = 1,334 / 3,094（133–309 行/min，未回到 600 行/min 的稳态峰值）
```

- **推论**：`journalctl -b -u iio-sensor-proxy --since -10min | wc -l` 单点采样会掉进「released 静默」而误判为「刷速已消失」；
  判据必须写「**claimed 态**的每分钟样本数」（=300/min）或改成「每 boot 行数 / uptime」。
- released 态 D-Bus 属性 `LightLevel = 0`（`HasAmbientLight=true`），重新 claim 后立刻给出 256 / 288 / 368 lux
  ⇒ 代理释放后属性是**空值 0**，此时读属性的客户端（gsd-power 一类）会把「0 lux」当事实。
  与 `PITFALLS` #764（幽灵 claim）/ #767（phosh 永不重 claim）同族，**标未证实**为回归、本轮未做 A/B。

## 4 主机侧「限速 / 去重」最小方案草案（不改设备）

按「零设备写 → 一次设备写」排序；**本轮一条都没执行**，全部只出草案。

| # | 动作 | 类型 | 成本 | 预期读数变化 | 回退 | 风险 |
|---|---|---|---|---|---|---|
| **D0** | 把 `zz-debug-sensors-lane.conf` 纳入台账（谁在 11-28 16:57 落的、为何保留）：新增**只读** doctor 判据「该 drop-in 存在且无排障窗口标记 ⇒ WARN」+ 报告指针 | 主机侧，零设备写 | 1 核 <1 min | doctor WARN +1（可登记豁免） | 删判据 | 无 |
| **D1** | **删该 debug drop-in**：`rm /etc/systemd/system/iio-sensor-proxy.service.d/zz-debug-sensors-lane.conf` → `systemctl daemon-reload` → `systemctl restart iio-sensor-proxy` | **一次设备写**（需放行） | 设备 1 窗 <1 min | 每样本 2 行 → **1 行**：600→300 行/min、2.3→**1.15 MB/h**、12 h 27→**14 MB**；`Message N for sensor N N` 归零 | 复原文件 + `daemon-reload` + restart | restart 触发 #764 幽灵 claim（ALS 可能不再上报）⇒ **必须与 phosh 重 claim 窗口同批**，A/B 门 = 唤醒后 2 min 行数 452 → 应 ≈226 |
| **D2** | journald 加帽：`/etc/systemd/journald.conf.d/50-cap.conf` → `[Journal] SystemMaxUse=1G / SystemMaxFileSize=64M / RateLimitIntervalSec=30s / RateLimitBurst=2000` | **一次设备写**（需放行） | 设备 1 窗 <1 min | `journalctl --disk-usage` 3.1 G → **≤1 G**（现值 = 默认 4 GiB 上限，实测已吃 3.1 G） | 删 drop-in + restart `systemd-journald` | 会砍掉旧 boot 历史（`dpu-hang` 证据在 `out/dpu-hang-20261212/` 已有副本，可接受） |
| **D3** | 输入面**去重已成立**，改成「守住」：只读门 input `I:` 计数 ≤ 12、`ydotoold` 进程数 ≤ 1、每次快照间 `I:` 计数不回涨 | 主机侧门（读数来自 `device-ctl`） | 1 核 <10 s | 277 类回归可机检 | 删门 | 无（注意别用 `pgrep -f`，会自匹配） |
| **D4** | lane 规范一句话 + 门：临时 uinput（如 `elden-back`）创建方必须显式 destroy；门 = 两次快照差集为空 | 主机侧 | 文书 | 无 | — | 无 |

**不推荐**：改 iio-sensor-proxy 二进制/再发酵限速参数 —— 0002/0003 已在机生效（§1.2），
D-Bus 面本 boot 只发 1 次；再收紧只会伤害自动亮度响应。也**不要**用「kill/restart 代理」当降噪手段（#764）。

## 5 门读数：`bash scripts/device-regression.sh --quick`

```
[PASS] ssh            （0s，root@192.168.7.1）
[PASS] session        phoc=1 phosh=1 phosh-osk-stevia=1
[FAIL] failed-units   systemctl --failed = 1 个单元失败
[SKIP] windows        0 个 toplevel（空 ≠ 坏）
[PASS] screenshot     grab.png 1,265,084 B > 20000
[PASS] topbar-color   (952,20) 标定 (10,112,112) tol=16 · 竖屏 1904x3042
[PASS] a11y           phosh 动作节点 181 ≥ 5
[PASS] audio          Sink 含 Speaker（vol 0.12）
[PASS] lock-state     state=no
[SKIP] ui-row         未跑（--ui 才跑）
== 7 PASS / 1 FAIL / 2 SKIP ==  GATE_RC=1
日志：out/device-regression/20261212-132551/（每项一文件 + grab.png）
```

- **与任务书基线 8P/0F/2S 不符**：唯一 FAIL = `droidloom-cell-net.service`
  （`Result=timeout`，09:15:59 起、09:24:25 被 TERM、`ExecMainStatus=15`；日志「等出网 20s/300s：cell adb 端点
  `10.177.0.2:5555` 未就绪」）—— **他人 lane 的 cell keep-alive unit，比本 lane 窗口早 ~4 h，与本轮只读无因果关系**。
  基线已漂移，需父会话裁定：修 unit（回到 8P/0F/2S）**或**把基线口径改成「除 `droidloom-cell-net` 外 8P/0F/2S」。
- **设备是否仍健康：健康**。同一窗口内：uptime 15,133 s 无重启、内核串未变、`/sys/fs/pstore` = 0 条、
  `loadavg` 0.74、`dmesg` 末 200 行 1 条 error/warn、桌面 7 项全 PASS、`grab` 1.27 MB。
- 设备锁全程独占：`device-lock.sh --status` 起手 `free`，各批 `[lock] acquired (/tmp/elden-device-root_192_168_7_1.lock)`。

## 6 未做项 / 边界 / 建议改口径

1. **未做任何设备写**（D1/D2 一律未执行）；未重启、未 fastboot、未装包、未改 systemd/journald、未碰他人 adb serial。
2. **未做全 journal 扫描**：`journalctl -u iio-sensor-proxy | wc -lc` 在设备侧 150 s 超时（3.1 G 全库扫），**已停手**（不重试）；
   iio 的「全库累计字节」因此**未测**，改用 per-boot 采样（boot 0 = 9.37 MB，boot -2 = 31.0 MB）代替。
3. **262 次重启不可核**（§2）：unit 已 masked/未加载 ⇒ 无 NRestarts；要复原历史只能翻旧 boot 的 user-unit 行，
   而 user-unit 匹配键本轮试 `_SYSTEMD_USER_UNIT=` 得 0 条目 —— **标未证实**，不建议再花设备窗口。
4. **未定位 50 Hz 的原始出处**（只知写在 `TASKS/NEXT.md:281` A3 一行）。建议父会话把该行改口径为
   **「5 Hz 采样 / 每样本 2 行（debug 开）/ 2.3 MB/h」**，并把「277 虚拟 input、262 次重启」标为
   **历史态·已随 mask 消除（2026-12-12 复测 8 设备 / 0 重启）**。
5. 未做「ALS released ⇒ LightLevel=0」的 A/B（§3，需 claim/release 操作 = 设备写）。

## 7 复现命令（最小集）

```bash
cd /home/xuqianhui/y700-elden
bash scripts/device-ctl who                       # 确认是本机平板 + 他人 adb serial 名单

# ① iio 刷速（claimed 态看每分钟样本数；--since -10min 单点会掉进 released 静默）
#    远端脚本走 stdin（避免多层引号）；每批都在 device-lock.sh 内
cat <<'EOF' > /tmp/g5-rate.sh          # 内容：
journalctl --disk-usage
journalctl -b -u iio-sensor-proxy --no-pager | wc -l
journalctl -b -u iio-sensor-proxy -o short-iso --since -25min | cut -c1-16 | uniq -c
EOF
bash scripts/device-lock.sh bash -c 'timeout -k 5 30 ssh root@192.168.7.1 bash -s < /tmp/g5-rate.sh'

# ② 输入表 + ydotoold
cat <<'EOF' > /tmp/g5-input.sh
 grep -c '^I:' /proc/bus/input/devices
 grep '^N:' /proc/bus/input/devices | sort | uniq -c
 pgrep -a ydotoold
 systemctl --user status ydotool.service | head -3
 journalctl -b -k --no-pager | grep -c 'input:'
EOF
bash scripts/device-lock.sh bash -c 'timeout -k 5 30 ssh root@192.168.7.1 bash -s < /tmp/g5-input.sh'

# ③ 二进制身份（限速是否在机）
sha256sum patches-userland/iio-sensor-proxy-20261128/artifacts/iio-sensor-proxy-3.9-3elden-arm64.bin
bash scripts/device-lock.sh bash -c "timeout -k 5 30 ssh root@192.168.7.1 'sha256sum /usr/libexec/iio-sensor-proxy'"

# ④ 门
bash scripts/device-lock.sh bash -c 'bash scripts/device-regression.sh --quick'
```
