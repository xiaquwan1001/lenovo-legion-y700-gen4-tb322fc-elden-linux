# 设备部署门：设备上跑的必须是「进度最新且功能最全」的那一版（2026-12-04，第十一轮 lane G）

> 用户 2026-12-04 明确要求：**设备部署 = 进度最新且功能最全**。本门把它钉成一次只读 ssh 的机器判据。
> 判定本体 = `scripts/check-device-deployed.py`（探针），doctor 接线 = `scripts/doctor/46-device-deployed.py`。
> 计划与门禁 = `.pi/plans/2026-12-04-第十一轮-派发/{PLAN.md,gate.sh}`。

## 0. 一句话

在机内核 UTS 反查到 `versions/vk-registry.tsv` 的 vk 号必须 ≥ 账本末行（缺省）或 `--expect-vk` 指定值，
且 13 项功能判据全绿；否则判 FAIL 并逐条列出「落后几个 vk / 缺什么」。设备不可达 = 诚实 SKIP（rc=0），
**不判 PASS 也不判 FAIL**。

## 1. 为什么需要这道门

- vk 账本记录的是「造了什么」，不是「设备上跑的是什么」。两种假绿此前都无机器判据：
  ① UTS 是新的但 `/lib/modules/<UTS>` 没部署（零部署前提被破坏）；② 内核新了但功能件没上
  （实例 = T82 的 `SMR mask … out of range` 在 vk199 上是 22 行、治本件上机才是 0，
  见 `archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`）。
- 此前只靠人肉读 `device-regression.sh` 与各篇 `reports/*-device-*.md`，没有一条能回答
  「这块板子现在跑的是不是最全的那版」。

## 2. 判据表（探针段 ↔ 命令 ↔ 阈值 ↔ 真机读数）

真机读数由父代理在设备窗回填（lane G 按纪律不连设备）；阈值一列即 FAIL 条件。

| # | 判据 id | 探针段 | 命令（设备侧，一次 ssh 内） | 阈值 | 真机读数（待父代理回填） |
|---|---|---|---|---|---|
| 1 | `uts` | `@@UNAME` | `uname -r` | 非空 | 待补 |
| 2 | `modules-dir` | `@@MODDIR/@@MODCOUNT` | `find /lib/modules/$(uname -r) -name '*.ko*' \| wc -l` | 目录存在且 .ko 数 > 0 | 待补 |
| 3 | `vermagic` | `@@VERMAGIC` | `modinfo -F vermagic $(find … -name '*.ko*' \| head -1)` | 首词 == `uname -r` | 待补 |
| 4 | `vk-current` | 由 1 反查账本 | 主机侧 `versions/vk-registry.tsv` | 在机 vk ≥ 期望 vk（缺省 = 末行） | 待补 |
| 5 | `audio-speaker` | `@@WPCTL` | `setpriv --reuid=1001 … wpctl status` 的 Sinks 段 | 有名字含 `Speaker` 的硬件 PCM | 待补 |
| 6 | `audio-mic` | `@@WPCTL` | 同上，Sources 段 | 有名字含 `Microphone` 的硬件 PCM | 待补 |
| 7 | `fastrpc-adsp` | `@@FASTRPC` | `[ -e /dev/fastrpc-adsp ]` | 存在 | 待补 |
| 8 | `qrtr-svc-400` | `@@QRTR` | `qrtr-lookup \| grep -cE '^ *400 '` | ≥ 1（口径同 `scripts/deploy-ssc-sensors.sh`） | 待补 |
| 9 | `video-nodes` | `@@VIDEO_DEV/@@VIDEO_SYS` | `ls -d /dev/video* \| wc -l` vs `ls /sys/class/video4linux \| wc -l` | 两计数相等且 > 0 | 待补 |
| 10 | `smr-out-of-range` | `@@SMR` | `dmesg \| grep -c 'SMR mask .* out of range'` | == 0（T82 治本件判据） | 待补 |
| 11 | `drm-dsi-1` | `@@DRM` | `cat /sys/class/drm/card0-DSI-1/status` | `connected` | 待补 |
| 12 | `wifi-ipv4` | `@@WIFI` | `ip -4 addr show wlan0` | 有 `inet <IPv4>` | 待补 |
| 13 | `bt-controller` | `@@BT` | `ls /sys/class/bluetooth`（+ `bluetoothctl show`） | 有 `hciN`（`Powered: no` 只 WARN） | 待补 |

**vk 反查口径**：UTS 全文出现在 registry 某行，或 UTS 的 `-g<12hex>` 提交后缀出现在行内 ⇒ 该行即候选，
多个命中取 vk 号最大者（例：在机 `7.3.6-debug-vk189-suspend-ga6726a2def8f` 的 `-vk189-` 是 LOCALVERSION，
不是 vk 号；真实绑定走 `a6726a2def8f` ⇒ vk199/vk200 行）。反查不到 ⇒ FAIL（不许「无法判定就当绿」）。

## 3. 三态与分档

| 状态 | 条件 | rc | 输出 |
|---|---|---|---|
| PASS | 13 项全绿 | 0 | `== 结论: PASS ==` |
| FAIL | 任一缺失 / 落后 n 个 vk | 1 | 逐条 `[FAIL] <id>：<读数>` + `== 结论: FAIL ==` |
| SKIP | 设备不可达（ssh 连接失败/超时/缺 `@@DONE`） | 0 | `[warn] SKIP 设备不可达（不判 PASS）：…` |

- 分档：**只进 `check-doctor.sh` 的 ALL，不进 FAST**（需要一次 ssh；fast 档必须纯 host，口径同 §36/§43）。
- 一次 ssh 取全（`ssh -o BatchMode=yes -o ConnectTimeout=8 root@192.168.7.1 '<POSIX sh 片段>'`），
  只读、不改设备。目标可用 `--host/--ssh-port` 或 `DEVICE_DEPLOYED_HOST/PORT` 覆盖（自检/负例用）。

## 4. 报告落盘

- `out/device-deployed/<UTC>.json` + `latest.json`（`gitignore` 的 `out/`，不入库）。
- 仅**真实默认目标**落盘；`--host` 覆盖、`--input` 自测、`--no-write` 一律不写 —— 否则门禁里的
  「不可达目标」负例会把 `latest.json` 刷成 SKIP。
- 字段：`state / expect_vk / deployed_vk / uts / checks[] / missing[] / warnings[] / behind / ts_utc / host / source`。

## 5. `--selftest` 读数（零设备，桩数据经探针 `--input` 真跑判定）

```
$ python3 scripts/doctor/46-device-deployed.py --selftest
SELFTEST ok   健康桩（vk199 + 13 项全绿） ⇒ rc=0
SELFTEST ok   落后一版（在机 vk198 < 期望 vk199） ⇒ rc=1，抓到「落后 1 个 vk」
SELFTEST ok   缺 /dev/fastrpc-adsp ⇒ rc=1
SELFTEST ok   缺音频 Speaker sink ⇒ rc=1
SELFTEST ok   SMR mask 越界 22 行 ⇒ rc=1
SELFTEST ok   video 计数不符（17 vs 16） ⇒ rc=1
SELFTEST ok   vermagic 与 uname -r 不一致 ⇒ rc=1
SELFTEST ok   模块树缺失（/lib/modules 不存在） ⇒ rc=1
SELFTEST ok   设备不可达 ⇒ 诚实 SKIP（rc=0），不是 PASS
SELFTEST OK 9/9
```

反作弊口径：桩注入走临时 JSON 文件 + 探针 `--input`（真跑判定代码），不依赖真设备；坏件必须红、
离线必须 SKIP。doctor 正常运行时内联跑同一套（`--no-selftest` 可关）。

## 6. 父代理真机回填（设备窗，起草时为空）

| 时间 | 在机 UTS | deployed vk | expect vk | PASS/FAIL | 缺项 | 报告路径 |
|---|---|---|---|---|---|---|
| 2026-12-04T08:0xZ（刷 vk200 后） | `7.3.6-debug-vk189-suspend-ga6726a2def8f` | vk200 | vk200 | **PASS**（13/13） | — | `out/device-deployed/latest.json` |

真机首跑两读：修判据前 **FAIL**，唯一缺项 = `video-nodes`（`/dev/video*`=19 vs class 目录=51）；
修正后 **PASS**。WARN 2 条：① 在机 UTS 同时命中 vk199/vk200 两行（共用提交，只能靠功能矩阵区分）；
② BT 控制器 `hci0` 的 `Powered: no`（不判 FAIL）。

### 6.1 首跑抓到并修掉的判据 bug（门自己暴露的）

`/sys/class/video4linux/` 目录里除 19 个 `videoN` 外还挂着 **32 个 `v4l-subdevN`**——subdev 本来就没有 `/dev`
节点（访问走 media controller）⇒ 原判据「数目录」恒得 19 vs 51 **假红**。已改为只数 `video[0-9]+`（19 vs 19），
`--selftest` 9/9 仍绿、离线仍 `[warn] SKIP`。教训同 §43 的 `grep -cx` 那条：**数分母之前先确认分母是什么**。

## 7. 复跑命令

```sh
scripts/check-device-deployed.py --json                 # 真机读数（一次只读 ssh）
scripts/check-doctor.sh --only 46                       # doctor 人读
DEVICE_DEPLOYED_HOST=127.0.0.1 DEVICE_DEPLOYED_PORT=1 \
  scripts/check-doctor.sh --only 46                     # 离线负例：必须是 SKIP（rc=0）
bash .pi/plans/2026-12-04-第十一轮-派发/gate.sh --lane g
```

## 8. 边界与盲区

- 功能矩阵是「**在跑且有节点**」级判据，不是「出声/出图/联网成功」级：音频只查 PCM 节点、
  WiFi 只查 IPv4、BT 只查控制器。更深的功能回归仍由 `scripts/device-regression.sh` 负责。
- `wpctl status` 以设备用户 1001 身份跑（`XDG_RUNTIME_DIR=/run/user/1001`）；桌面会话不在时读不到 PCM，
  会判 FAIL（这正是「功能最全」要求的一部分，不降级为 WARN）。
- vk 反查依赖 registry 行内出现 UTS 或 12 位提交号；若某行两种都没写，该版无法被反查 ⇒ FAIL 提醒补账。
- 本门不判断「件是否值得部署」，只判断「在机是否已是账本最新 + 功能最全」。

## ★2026-12-05 追加：`wifi-ipv4` 的 boot 早期时序假红已修（PITFALLS #837）

- 现象（第十五轮 lane d，重启复验时当场踩到）：`reboot` 回 ssh（uptime **21 s**）立刻跑 §46 ⇒
  `[FAIL] wifi-ipv4`；**uptime 89 s** 复跑 ⇒ `FAIL=0`（`114.214.224.32/21`），零改动自愈。
- 判据缺陷：`wifi-ipv4` 是**状态量**，而 `wlan0` 由 `ath12k-rescan` 在 `multi-user` 之后拉起，
  接口出现与 DHCP 落址之间有窗口。
- 修法（两处，`scripts/check-device-deployed.py`）：
  ① 探针内置**一次 15 s 重试**（首探无 `inet ` 才 sleep，正常情况下零成本）；
  ② 重试后仍无址但 `uptime < WIFI_GRACE_UPTIME`（90 s）⇒ 该判据记 **SKIP 不判红**并在 warnings 里说明；
  `uptime ≥ 90 s` 仍无址 ⇒ 照旧 FAIL（真缺陷不受掩护）。
- 反作弊：`scripts/doctor/46-device-deployed.py --selftest` **9 → 12 条**，新增三例
  =「uptime 21 s 无址 ⇒ rc=0 且点名 PITFALLS #837」/「uptime 200 s 无址 ⇒ rc=1 点名 wifi-ipv4」/
  「首探无址 + 重试后有址 ⇒ rc=0」；三例都经探针 `--input` 真跑判定（零设备）。
- 真机复跑：`check-device-deployed.py` = **PASS**（在机 vk200，wifi `114.214.224.32/21`）、
  `check-doctor --only 46` = **FAIL=0 / 12/12**。
