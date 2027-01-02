# PMS 生产面板只读核查（2027-01-02）

**1 窗，10/10 包在机，3/3 主包校验无输出；PMS 五个面板类名命中 0/5。** 现装二进制与 [12 月 26 日恢复的原件](../pms-418/reports/pms-418-rework-device-20261226.md#L98-L100) 大小和完整 SHA-256 一致，不是 [T138 自编件](t138-pms-gcc-panels-20261217.md)。Wi-Fi Settings 实际落页未证实。

## P8 打包与保护 · `t-20261226-77a282`

- [包状态及保护](artifacts/pms-panel-prod-readonly-20270102/window.txt#L20-L36)：`dpkg-query -W` 均为 `ii`。phosh 0.59.0-1+b1，phoc、phosh-mobile-settings、phosh-osk-stevia 均为 0.59.0-1，phosh-core/full 57.1，mobian-phosh 0.5.6，gsettings-desktop-schemas 51.0-2，GTK 4 4.24.1+ds-1，libadwaita 1.10.0-2。
- phosh、phoc、PMS 分别 `dpkg -V`，均 rc=0、0 行。`dpkg-divert --list` 对四个指定可执行路径及禁用缓存的 `apt-mark showhold` 对四个对应包（含 Stevia）均为 0。没有把 Stevia 算入三包校验；[此前的 Stevia 覆盖风险](../../shell/reports/phosh-packages-device-20270101.md)未解。
- [文件、包清单和进程](artifacts/pms-panel-prod-readonly-20270102/window.txt#L37-L49)：`/usr/bin/phosh-mobile-settings` 为 0755、uid:gid 0:0、789608 B，解析仍指本路径，SHA-256 `765a0acf…7a77`，未见同名 `.dpkg-dist`。`dpkg-query -L` 共 36 行，二进制、桌面入口、服务和 schema 各 1，独立 `.gresource/.ui/.blp` 各 0。`ps -eo pid=,comm=` 精确计数：`phosh-mobile-se` 0，phosh、phoc、`phosh-osk-stevi` 各 1。未启动 PMS。

## 面板证据与缺项

[对现装主程序取证](artifacts/pms-panel-prod-readonly-20270102/window.txt#L50-L68)：ASCII 子串和 `strings -a` 均未见 `CcWifiPanel`、`CcNetworkPanel`、`CcBluetoothPanel`、`CcSoundPanel`、`MsApplicationsPanel`，均见 `ms_cc_panels_add_all` 1 次。`gresource list` 列出 49 项；按路径含 wifi/network/bluetooth/sound/applications 且以 `.ui` 结尾计，分别为 0/0/0/1/0。

[源码路由](../../shell/reports/phosh-mobile-panel-routing-audit-20261220.md#L125-L131)显示关闭 `gcc-panels` 时仍有同名空函数；一条含 sound 的资源也不能证明 Sound 页可用。反过来，单个可执行文件中没找到类名不能证明系统无此页。仍需独立交互窗，从 Wi-Fi 状态页点 **Wi-Fi Settings**（不是热点插件同名入口）核实是否进入 PMS 的 Wi-Fi 页，再核 Bluetooth、Sound、Applications 回归。

## 单窗与复跑条件

父会话 03:48:14–30 UTC 核 [B01](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM 摘要，[QEMU](../../../device/scripts/qemu-full-chain-smoke.sh) J1–J4 4/4，仅作安全对照，不证明生产同核或用户态。

- [03:59:55–58 UTC](artifacts/pms-panel-prod-readonly-20270102/window.txt#L13-L18)，`t-20270102-160702` 与 [Droidloom 74](../../../ime/reports/droidloom74-ime-prod-readonly-20270102.md) 共用一次前台 `dev-lease run elden:pms-ime-ro -s y700 --mode exclusive --wait 60 --ttl 10m -- …`。y700、elden、SSH 目标均解析为租约同机；fd 9 与不带覆盖的[仓库锁](../../../device/scripts/lib-device-lock.sh)同文件，独占写锁。设备首步 [device-ctl](../../../device/scripts/device-ctl) `who`（隔离工作站 adb，禁用 fastboot 回退）：TB322FC/elden、host elden、Linux `_b`。
- 随后仅限时 `device-ctl ssh`。前后均为 DT `lenovo,elden` + `qcom,sm8750`、Linux `_b`、根源及 UTS 与 [D00](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv) 一致，窗内 boot_id 摘要相同，DSI-1 Off / bl_power 4。[退出](artifacts/pms-panel-prod-readonly-20270102/window.txt#L69-L72)：工作站临时命令日志已清，rc=0，`dev-lease status -s y700 --json` 回读 `leased=0 free=1 leases=0 queue=0 own=0`。未上传、部署、改包或设置、启停服务、唤屏、操作桌面、输入或录音。另开窗须重新过准入，未获租、身份或屏态异常、权限错误、超时即停，不重发。

## 前两次申请（未上机，另计）

[排队与退出](artifacts/pms-panel-prod-readonly-20270102/window.txt#L1-L11)：`t-20270102-e34c9f` 03:04:32–03:05:32 UTC、`t-20270102-8e9461` 03:25:33–03:26:33 UTC，均为两主题合并申请，各等 60 秒仍忙，首错 rc=3。两次均未获租、未进入前台、设备查询 0 次；03:05:33、03:26:33 UTC 分别回读 `leased=1 free=0 leases=1 queue=0 own=0`，未抢占、未释放他人租约、未重发。
