# 2026-12-18 设备在机待测项（非安卓）：H14 / H5 / H53 / H55

> 设备 = U2 HA2EXB0E，Linux `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，`device-ctl who` 在线。
> 时段：2026-12-18 16:45–17:05 CST。除 H55 按用户操作长按电源重启一次外，零写盘。

## 结论（先看数字）

| 项 | 结果 | 读数 |
|---|---|---|
| **H14** 重启后 mtu 1400 持久化 | ✅ **PASS** | boot `24e132b4…`（16:14 EDL reset 后新 boot，uptime 2170 s 时现查）：`wlan0 mtu 1400`、`/etc/NetworkManager/dispatcher.d/50-net-selfheal` 存在（`-rwxr-xr-x`）、`net-selfheal.sh --check` → `problems=0` rc=0、`systemctl --failed` 空 |
| **H5** nt36536 触屏 `evtest` 真手指 | ✅ **PASS** | `event4 = NVTCapacitiveTouchScreen`；`evtest` 1888 事件 / `BTN_TOUCH` down **20** ↔ up **20** 成对、`ABS_MT_TRACKING_ID` 0..41、`ABS_MT_POSITION_X` 7880..16320、`ABS_MT_POSITION_Y` 3440..30399；日志 `out/h5-touch-20261218/evtest-event4.log`（152 855 B） |
| **H53** 三指下滑截屏 C7/C8 | ❌ **仍 FAIL** | 用户真手指复测「不生效」；`/home/xuqianhui1001/图片/Screenshots/` 无新文件（仍只有 2026-12-13 20:31:42 / 20:32:14 两份） |
| **H55** PON 长按电源样本 | ⚠️ **负结果（判据未成立）** | 用户长按电源关机+重启 → boot `3e337146…`：`elden: pon reason1=0x0 reason2=0x0 reason3=0x0 warm_reset=0x0 fault1=0x0 fault2=0x0 pmic=poff:unknown`、`rt_sts=0x10`，与干净重启样本逐项相同；预期按键类 = `pmic=poff:kpd-long` + `reason2` bit7（`reports/pon-reason-export-20261214.md:227`） |

附带：`python3 scripts/check-device-deployed.py` → **PASS**（19 项，含 `audio-speaker`/`audio-mic` 绿——16:14 重启前 r95 记的音频红两条已随重启恢复；`bt-controller` WARN：hci0 未上电）。

## 命令与原始读数

```
# H14（ssh root@192.168.7.1）
ip -o link show wlan0 | grep -o "mtu [0-9]*"          -> mtu 1400
ls -l /etc/NetworkManager/dispatcher.d/50-net-selfheal -> -rwxr-xr-x 408
/usr/local/sbin/net-selfheal.sh --check                 -> "[net-selfheal] done, problems=0" rc=0
systemctl --failed --no-legend --no-pager | wc -l       -> 0
boot_id                                                 -> 24e132b4-2505-4494-8415-78e980efdb4b

# H5
apt-get install -y evtest                               -> /usr/bin/evtest
timeout 180 evtest /dev/input/event4 > /tmp/evtest-touch.log   # 用户点按/滑动
python 解析                                              -> events=1888 BTN_TOUCH_down=20 up=20 tracking_ids=0..41 X 7880..16320 Y 3440..30399
```

## 未做 / 仍待

- **B33**（M8 mdds 两枚 reset 真 POR 单变量 A/B）：需主机备两臂镜像 + 每臂 9–10 发电物理 POR，本轮未做（需用户确认窗口）。
- **H53**：r96 件 `ac514cf3…` 在役仍不生效；方向判定/自动旋转条件未清，按用户 12-15 裁定优先级下调，不继续在此轮投入。
- **H55**：本样本未读出按键类位；PON 对长按关机→再开机的读数无区分力（`pmic=poff:unknown`），若还要判「按键复位类」需在开机状态长按至硬复位（非关机）再采。
