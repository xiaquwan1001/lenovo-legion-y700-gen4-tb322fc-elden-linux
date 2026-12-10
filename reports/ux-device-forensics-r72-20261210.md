# UX 真机只读取证 · 第七十二轮 lane A（2026-12-10）

设备：本机平板（TB322FC/elden），root@192.168.7.1，内核 7.3.6-debug-vk189-suspend-ga6726a2def8f。
全程只读（ssh/dmesg/journalctl/sysfs/libinput/gdbus 查询），经 device-lock 串行，无任何写操作。
用户报障：① 没有电源键熄屏；② 传感器没有；③ 外接键鼠表现糟糕。

## 1. 传感器：IIO 设备只剩 1 个

```
$ ls /sys/bus/iio/devices/ && for d in ...; do cat $d/name; readlink $d/of_node
iio:device0
== /sys/bus/iio/devices/iio:device0
spmi-adc5-gen3
.../soc@0/spmi@c400000/pmic@0/adc@9000
```
`iio:device0` = PMIC ADC5-gen3（电压/温度采样），不是传感器，属正常。

```
$ gdbus call --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy \
  --method org.freedesktop.DBus.Properties.Get net.hadess.SensorProxy HasAccelerometer / HasAmbientLight
(<true>,)   /   (<true>,)
$ journalctl -u iio-sensor-proxy -b | tail    # 实时数据流
Light level sent by driver (quirk applied): 208.000000 (unit: lux)
Message 1025 for sensor 5230347032368999062 ...
```
链路面：ADSP running、`/dev/fastrpc-adsp` 存在、`qrtr-ns` 与 `elden-sensorspd.service`（hexagonrpcd-patched
for elden SSC sensors）均 active，iio-sensor-proxy 注册了 `ssc` QMI client 并持续流出 ALS lux 值。

结论：**传感器链路是活的，本机走 SSC/QMI（qrtr+hexagonrpcd+sensorspd→iio-sensor-proxy），传感器不落在
IIO sysfs 上——「IIO 只有 1 个」是预期而非故障**；D-Bus 侧 accel+ALS 均 true，compass 子节点存在。
遗留噪声：sensorspd 起动时缺 `oemconfig.so`、`parsed_file_list.csv`、若干 `pakala/bonito_*.json`
（journalctl -u elden-sensorspd 可复见），dmesg 里仅 charger_pd/audio_pd 两条 PDR、无 sensors_pd 行。
下一层取证命令：
`gdbus introspect --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy/Compass`
`journalctl -b | grep -iE 'Found SSC|compass'`；`journalctl -u elden-sensorspd | grep -c 'Could not open'`
（若 accel 在 D-Bus 是 true 但应用仍报「无传感器」，再查 wayaglance/phosh 侧订阅，不是驱动层。）

## 2. 电源键：phosh 拿到键但没熄屏

```
$ systemd-analyze cat-config systemd/logind.conf | grep -vE '^\s*#|^\s*$'
[Login]
HandlePowerKey=suspend          ← 有 drop-in 生效，非注释默认
$ busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandlePowerKey IdleAction
s "suspend"   s "ignore"
$ systemd-inhibit --list | grep -E 'phosh|gsd'
xuqianhui1001 phosh           handle-power-key        Phosh handling power key          block
xuqianhui1001 gsd-media-keys  handle-power-key:...    GNOME handling keypresses         block
$ gsettings get org.gnome.settings-daemon.plugins.power power-button-action   （user 1001 会话总线）
'suspend'
$ gsettings get org.gnome.desktop.session idle-delay
uint32 0
$ journalctl -b | grep -ciE 'power key|powerkey'
0
```
输入面：`pmic_pwrkey` 正常注册为 event0，libinput 识别为 keyboard。
结论：**三选一 = 「phosh 拿到但没熄屏」**——phosh 与 gsd-media-keys 都持 `handle-power-key` block
inhibitor，logind 侧 `HandlePowerKey=suspend` 被完全屏蔽（整 boot 0 条 power key 日志佐证）；
但 gsd 侧 `power-button-action='suspend'` 且本 boot 无 suspend 尝试、无熄屏动作 = 按键事件到了
gnome 会话层后被吞。另注：`idle-delay=0` = 自动空闲熄屏也被禁。旁证 gsd-power 本身带伤：
`gsd_power_backlight_abs_to_percentage: assertion 'max > min' failed`。
下一层取证命令：
`journalctl -b --no-pager -t gsd-power -t gsd-media-keys | grep -viE 'backlight|kbd'`（看键被谁吞）；
`sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings list-recursively org.gnome.settings-daemon.plugins.power`

## 3. 外接键鼠：当下不在线，且 USB 主机面可疑

```
$ cat /proc/bus/input/devices | grep 'N: Name'
pmic_pwrkey / pmic_resin / aw86927-haptics×2 / NVTCapacitiveTouchScreen /
gpio-keys / Lenovo-Y700-Gen4 Headset Jack / ydotoold virtual device×2
$ libinput list-devices | grep -E '^Device'    （user 1001 会话）
gpio-keys / NVTCapacitiveTouchScreen / pmic_pwrkey / pmic_resin / Headset Jack / ydotoold×2
$ dmesg | grep -iE 'usb.*(keyboard|mouse|hid)'
（本 boot 无任何 USB HID 键鼠枚举事件；唯一 USB 活动 = gadget 模式 NCM）
$ dmesg | grep -iE 'dwc3|xhci' | tail
[    8.779111] [usb-gadget] bound to a600000.usb
[    8.786620] [init] usb0 up: 192.168.7.1, ssh root@192.168.7.1
（无 xHCI host 探测行；a600000.usb 只以 UDC/gadget 出现）
```
结论：**当前无外接键鼠在线（0 键盘 / 0 鼠标）**，且本 boot 从头到尾没有任何外设 USB 枚举记录，
xHCI host 面疑似未起/未加载——「表现很糟糕」若指外接键鼠，首先应确认用户说的是不是当下这次
（当下根本不可能识别），其次 USB host 驱动缺失本身就是独立嫌疑。
下一层取证命令：
`lsmod | grep -E 'xhci|dwc3'`；`cat /sys/bus/platform/devices/a600000.usb/... mode`（查 dr_mode）；
`dmesg | grep -iE 'qcom.*usb|hsphy|qmp.*phy'`；用户下次真插键鼠后 `dmesg -w` 抓枚举。

## 4. 屏/亮度当前态

```
$ cat /sys/class/drm/card0-DSI-1/dpms; cat .../status; cat /sys/class/backlight/*/brightness; bl_power
On
connected
1024
0
$ dmesg | grep -iE 'dsi|panel|backlight' | tail -20
[    0.305940] DSI PLL(0) lock failed, status=0x00000000   ×4（仅 boot 早期，其后正常）
[   10.239574] msm_dsi ae94000.dsi: timing 1904x3040@165Hz ... (bonded=1 dsc=1 wide=1)
[   10.459812] novatek-nvt36xxx-spi: panel prepared: scheduling firmware upload
```
结论：**屏当前 On/connected、背光 1024、bl_power=0（亮屏态）**；dmesg 末段无握手后掉屏/panic 痕迹
（PLL lock failed 只在 t<0.33s 且随后正常出图）。屏本身健康，问题不在显示链。

## 一句话结论

传感器与电源键的「没有」都是**会话层/预期误读**而非驱动层：传感器经 SSC/QMI 链路活着（accel+ALS
D-Bus 均 true，IIO 只剩 PMIC ADC 属正常），电源键被 phosh+gsd 持 inhibitor 拿走但 gsd 配置为
suspend 且无任何动作（键被吞）；唯一真问题面是 **USB host（外接键鼠）本 boot 零枚举、xHCI 未现**。

下一层取证命令清单（全部只读）：
1. `gdbus introspect --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy/Compass`
2. `journalctl -u elden-sensorspd | grep -c 'Could not open'`（sensorspd 缺配置规模）
3. `sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings list-recursively org.gnome.settings-daemon.plugins.power`
4. `journalctl -b --no-pager -t gsd-power -t gsd-media-keys | grep -viE 'backlight|kbd'`
5. `lsmod | grep -E 'xhci|dwc3'` + `dmesg | grep -iE 'qcom.*usb|hsphy|qmp.*phy'`（USB host 面）
6. 用户下次插键鼠时：`dmesg -w` + `libinput list-devices` 对比抓枚举差异。
