# PMS 生产面板只读核查（2027-01-02）

**生产只读 1 窗，10/10 包在机，3/3 主包校验无输出。离线核同摘要程序：6/6 个控制中心占位页初始禁用，注册函数直接返回。** 现装二进制与 [12 月 26 日恢复的原件](../pms-418/reports/pms-418-rework-device-20261226.md#L98-L100) 大小和完整 SHA-256 一致，不是 [T138 自编件](t138-pms-gcc-panels-20261217.md)。Wi-Fi Settings 实际落页未证实。

## P8 打包与保护 · `t-20261226-77a282`

- [包状态及保护](artifacts/pms-panel-prod-readonly-20270102/window.txt#L20-L36)：`dpkg-query -W` 均为 `ii`。phosh 0.59.0-1+b1，phoc、phosh-mobile-settings、phosh-osk-stevia 均为 0.59.0-1，phosh-core/full 57.1，mobian-phosh 0.5.6，gsettings-desktop-schemas 51.0-2，GTK 4 4.24.1+ds-1，libadwaita 1.10.0-2。
- phosh、phoc、PMS 分别 `dpkg -V`，均 rc=0、0 行。`dpkg-divert --list` 对四个指定可执行路径及禁用缓存的 `apt-mark showhold` 对四个对应包（含 Stevia）均为 0。没有把 Stevia 算入三包校验；[此前的 Stevia 覆盖风险](../../shell/reports/phosh-packages-device-20270101.md)未解。
- [文件、包清单和进程](artifacts/pms-panel-prod-readonly-20270102/window.txt#L37-L49)：`/usr/bin/phosh-mobile-settings` 为 0755、uid:gid 0:0、789608 B，解析仍指本路径，SHA-256 `765a0acf…7a77`，未见同名 `.dpkg-dist`。`dpkg-query -L` 共 36 行，二进制、桌面入口、服务和 schema 各 1，独立 `.gresource/.ui/.blp` 各 0。`ps -eo pid=,comm=` 精确计数：`phosh-mobile-se` 0，phosh、phoc、`phosh-osk-stevi` 各 1。未启动 PMS。

## 面板证据与缺项

[对现装主程序取证](artifacts/pms-panel-prod-readonly-20270102/window.txt#L50-L68)：ASCII 子串和 `strings -a` 均未见 `CcWifiPanel`、`CcNetworkPanel`、`CcBluetoothPanel`、`CcSoundPanel`、`MsApplicationsPanel`，均见 `ms_cc_panels_add_all` 1 次。`gresource list` 列出 49 项；按路径含 wifi/network/bluetooth/sound/applications 且以 `.ui` 结尾计，分别为 0/0/0/1/0。

[源码路由](../../shell/reports/phosh-mobile-panel-routing-audit-20261220.md#L125-L131)显示关闭 `gcc-panels` 时仍有同名空函数；一条含 sound 的资源也不能证明 Sound 页可用。反过来，单个可执行文件中没找到类名不能证明系统无此页。仍需独立交互窗，从 Wi-Fi 状态页点 **Wi-Fi Settings**（不是热点插件同名入口）核实是否进入 PMS 的 Wi-Fi 页，再核 Bluetooth、Sound、Applications 回归。

## P8 离线核对注册函数和内嵌模板

**Wi-Fi 页名存在，但本件不会通过控制中心注册函数填入该页。** 用 [12 月 26 日留存的原件](../pms-418/reports/pms-418-rework-device-20261226.md#L98-L106)比对[本窗主程序](artifacts/pms-panel-prod-readonly-20270102/window.txt#L44)：789608 B、SHA-256 全长相同。另两份恢复副本也相同，三份只算一个程序，未启动。

- AArch64 ELF 的 `ms_cc_panels_add_all` 有直接调用点（`0x33e64`），但函数总长仅 8 B：`0x3fdc0: d503245f bti c`、`0x3fdc4: d65f03c0 ret`。该函数没有创建或插入任何面板。与[关闭 gcc-panels 的源码分支](../../shell/reports/phosh-mobile-panel-routing-audit-20261220.md#L120-L135)一致。
- 内嵌 `ms-window.ui` 共 20 个栈页。`wifi / network / bluetooth / sound / wwan / online-accounts` 的子对象均为通用 `MsPanel`，显式 `enabled=False`；那一项 sound 资源是 `MsSoundRow`（行），不是面板。这里没有 `applications` 页，不能把 !418 或 T138 的应用页算给发行件。
- 另一个禁用项是 `language`（`MsLangPanel`），不属于上述六项。将上游 0.59.0 发布包的同名模板（SHA-256 `7a16f5e2…`）与内嵌模板（`56d191ac…`）逐行比较，发行件仅在此处多两行：指向 [Debian #1133781](https://bugs.debian.org/1133781) 的注释和禁用属性。不能把[上游模板和打包规则](../../shell/reports/phosh-mobile-panel-routing-audit-20261220.md#L188-L194)原样套给发行件。本轮未取得 Debian 同版完整差异包和构建日志，不据此反推实际构建命令。

仓根离线复核（只读本地留件，不随 Git 分发；缺件即停）。输出末列 `-` 仅表示模板未显式指定，不代表运行时启用。替换为同目录 !418 自编件时摘要门拒收。

```bash
set -euo pipefail
p=phosh/pms/reports/artifacts
f=$p/pms-418-rework-device-20261226/orig-phosh-mobile-settings.bin
sha=$(awk '$1=="file" && $2=="/usr/bin/phosh-mobile-settings" {sub(/^sha256=/,"",$NF); print $NF}' "$p/pms-panel-prod-readonly-20270102/window.txt")
printf '%s  %s\n' "$sha" "$f" | sha256sum -c -
aarch64-linux-gnu-objdump -d --disassemble=ms_cc_panels_add_all "$f"
python3 -IB - "$f" <<'PY'
import subprocess, sys, xml.etree.ElementTree as ET
ui = subprocess.check_output(['gresource', 'extract', sys.argv[1],
                              '/mobi/phosh/MobileSettings/ui/ms-window.ui'])
pages = ET.fromstring(ui).findall('.//object[@class="AdwViewStackPage"]')
print('pages', len(pages))
for page in pages:
    child, = page.findall('property[@name="child"]/object')
    print(page.findtext('property[@name="name"]'), child.attrib['class'],
          child.findtext('property[@name="enabled"]', '-'))
PY
```

**上机范围不变**：本次新增 0 窗，Wi-Fi Settings 落页 0/1。遵照 [#1378 回复](../../drafts/external-drafts-20261220/SENT-20261220.md#L67-L69)，核发行补丁与启用控制中心面板的可回退件，不做 Phosh 回退。另审用户交互窗口和恢复条件后，按上文入口核实际落页及三项回归；不能用模板推断点击后呈现哪一页。

## 单窗与复跑条件

父会话 03:48:14–30 UTC 核 [B01](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM 摘要，[QEMU](../../../device/scripts/qemu-full-chain-smoke.sh) J1–J4 4/4，仅作安全对照，不证明生产同核或用户态。

- [03:59:55–58 UTC](artifacts/pms-panel-prod-readonly-20270102/window.txt#L13-L18)，`t-20270102-160702` 与 [Droidloom 74](../../../ime/reports/droidloom74-ime-prod-readonly-20270102.md) 共用一次前台 `dev-lease run elden:pms-ime-ro -s y700 --mode exclusive --wait 60 --ttl 10m -- …`。y700、elden、SSH 目标均解析为租约同机；fd 9 与不带覆盖的[仓库锁](../../../device/scripts/lib-device-lock.sh)同文件，独占写锁。设备首步 [device-ctl](../../../device/scripts/device-ctl) `who`（隔离工作站 adb，禁用 fastboot 回退）：TB322FC/elden、host elden、Linux `_b`。
- 随后仅限时 `device-ctl ssh`。前后均为 DT `lenovo,elden` + `qcom,sm8750`、Linux `_b`、根源及 UTS 与 [D00](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv) 一致，窗内 boot_id 摘要相同，DSI-1 Off / bl_power 4。[退出](artifacts/pms-panel-prod-readonly-20270102/window.txt#L69-L72)：工作站临时命令日志已清，rc=0，`dev-lease status -s y700 --json` 回读 `leased=0 free=1 leases=0 queue=0 own=0`。未上传、部署、改包或设置、启停服务、唤屏、操作桌面、输入或录音。另开窗须重新过准入，未获租、身份或屏态异常、权限错误、超时即停，不重发。

## 前两次申请（未上机，另计）

[排队与退出](artifacts/pms-panel-prod-readonly-20270102/window.txt#L1-L11)：`t-20270102-e34c9f` 03:04:32–03:05:32 UTC、`t-20270102-8e9461` 03:25:33–03:26:33 UTC，均为两主题合并申请，各等 60 秒仍忙，首错 rc=3。两次均未获租、未进入前台、设备查询 0 次；03:05:33、03:26:33 UTC 分别回读 `leased=1 free=0 leases=1 queue=0 own=0`，未抢占、未释放他人租约、未重发。
