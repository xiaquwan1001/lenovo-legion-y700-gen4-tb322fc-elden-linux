# T102 收口：cell 出网持久化跨重启验证 + APK 全链一条命令（2026-12-04 06:0x CST，父代理设备窗）

> 前置口径：`archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md`（机制与三步安装）、`archive/20261219-reports-old/cell-net-deploy-gate-20261203.md`（门 §26 已接线）、`TASKS/next/T102.md`。
> 本轮只读 + 一条安装件已在位的检查；**零写盘**（无 `fastboot`、无内核换），设备侧唯一文件写入 = 无。

## 0. 一句话结论

**T102 两条验收都成立**：① cell 出网件在两代 boot 上都是「boot 时 apply + `check` 三连绿 + `NRestarts=0`」⇒ **持久化跨重启成立**；② `scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk`（**一条命令**）在 cell 内真装真卸 PASS（包数 149→150→149、残留 0）。余项 = GUI 提示窗（cell 内窗口，宿主判据看不见）仍 SKIP，理由已明写。

## 1. 设备现态（现查，06:0x CST）

| 读数 | 值 | 命令 |
|---|---|---|
| 内核 / host | `7.3.6-debug-vk189-suspend-ga6726a2def8f` / `elden` | `scripts/device-ctl who` |
| 本轮 boot | `boot_id = 17f6ea35-5fdb-402e-aba4-3876c411ef3f`，`uptime -p` = `up 3 minutes`（≈ 06:00:59 起） | `ssh root@192.168.7.1 'cat /proc/sys/kernel/random/boot_id; uptime -p'` |
| 上一代 boot | `8bb0d928…`，结束 2026-12-03 23:29:26（末条 = 4 次 `Power key pressed short`，无 `Reached target Power-Off` 干净停机记录） | `journalctl --list-boots`、`journalctl -b -1 -o short-iso \| tail` |
| 回归 | `scripts/device-regression.sh` = **7 PASS / 0 FAIL / 3 SKIP**（windows/audio/ui-row 三项 SKIP 均为既有诚实 SKIP） | 同命令，日志 `out/device-regression/20261204-060312/` |

★**时钟口径（重要，判读者别被时间戳骗）**：本机无 RTC（`RTC time: 1970-01-18`），boot 前若干行 journal 带 fake-hwclock 的假时间（`2026-11-05 23:40`、`23:00:24`），NTP 同步后回到真实时间。所以「boot 0 的 `Starting` 在第 23 时、`Finished` 在第 06 时」是**同一代 boot 内的时钟跳变**，不是跑了 7 小时。跨 boot 判据一律用 `journalctl --list-boots` + `systemctl show -p ActiveEnterTimestamp/NRestarts`，不用首尾时间戳相减。

## 2. 持久化证据（两代 boot 各一组原始行）

```
# 上一代 boot（-1）：18:31:47 Starting → 18:32:03 三连绿
#   journalctl -b -1 -u droidloom-cell-net | grep -E 'Starting|check 全绿|apply 完成'
2026-12-03T18:31:47+08:00 elden systemd[1]: Starting droidloom-cell-net.service - droidloom cell outbound keep-alive …
2026-12-03T18:32:03+08:00 elden bash[8482]: [ ok ] check 全绿（① 路由 ② 出网 ③ adb）
2026-12-03T18:32:03+08:00 elden bash[8482]: [ ok ] apply 完成：check 三连全绿

# 本代 boot（0）：boot 时 apply 即三连绿
2026-12-04T06:00:59+08:00 elden bash[8088]: [ ok ] check 全绿（① 路由 ② 出网 ③ adb）
2026-12-04T06:00:59+08:00 elden bash[8088]: [ ok ] apply 完成：check 三连全绿
2026-12-04T06:00:59+08:00 elden systemd[1]: Finished droidloom-cell-net.service …

# 单元状态：enabled + active(exited) + NRestarts=0
systemctl is-enabled droidloom-cell-net      → enabled
systemctl show -p ActiveEnterTimestamp -p NRestarts → ActiveEnterTimestamp=Fri 2026-12-04 06:00:59 CST / NRestarts=0
```

**落位件与仓内逐字节相同**（三方一致，`put` 的两侧 sha 口径）：

| 文件 | sha256 |
|---|---|
| `/usr/local/sbin/droidloom-cell-net.sh` == `scripts/droidloom-cell-net.sh` | `23d4360d01ccc68c314d1505399bf37df800aa4e3a07b9926cfd13ae95511207` |
| `/etc/systemd/system/droidloom-cell-net.service` == `scripts/systemd/droidloom-cell-net.service` | `fcc711982ce5b9786acaaa92249467930ccdcf4cfe57a3d1d9eae7eddb8bb885` |

## 3. 手工 `check` 三连（现跑，非引用日志）

```
$ DL_WAIT_EGRESS=1 /usr/local/sbin/droidloom-cell-net.sh check      # rc=0
[ ok ] ① PASS：default via 10.177.0.1 在        （cell 侧 table wlan0 有 default；main 表只有 10.177.0.0/30 直连）
[ ok ] ② PASS：3/3 探针通                        （cell ping 202.38.64.18 / toybox nc 202.38.64.18:53 / toybox nc wifi.vivo.com.cn:80）
[ ok ] ③ PASS：10.177.0.2:5555 device
[ ok ] check 全绿（① 路由 ② 出网 ③ adb）
```

`nft list tables`：`ip dl_dns_redirect`、`inet/ip droidloom_u1001`、`ip droidloom_u1001_nat` 都在。
`ip -4 route show table all` 的宿主 uplink = `default via 114.214.224.1 dev wlan0`。

## 4. APK 全链「一条命令」（T102 第二条验收）

```
$ scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk
made /tmp/apk-roundtrip/tiny.apk (8538 B) package=com.elden.roundtrip
[PASS] apk-roundtrip  roundtrip 通：com.elden.roundtrip 装后 pm 逐字命中且包数 149→150，
       卸后查无且包数回 149（=149）；残留 0（三方列表无、/data/data 无同名目录）
[SKIP] apk-gui        装/卸提示窗在 cell 内：wlrctl（wlr-foreign-toplevel）与 AT-SPI 都只覆盖宿主侧
                      ⇒ 本机判不了（#753 同源）
== 1 PASS / 0 FAIL / 1 SKIP ==
日志：out/gesture-apk-flows/20261204-060323/
```

## 5. 未验/不需验（如实划边）

1. **`apk-gui` 目视档**：窗口在 droidloom cell 内，宿主 `wlrctl` / AT-SPI 看不到（`#753` 同源）；要判需 cell 内 `uiautomator dump`（未做）。
2. **本代 boot 的触发原因未取证**：上一代 boot 以 4 次短按电源键结束、无干净 `Power-Off` target 记录，本代 06:00:59 起。pstore 空、`systemctl --failed = 0`。与 T82 那次「未定因整机复位」不同（那次无 pstore 也无干净停机；本次能量到的只有电源键事件）⇒ 只记录，不当故障。
3. **没有为本轮主动 reboot**：判据已被「上一代 boot 绿 + 本代 boot 绿」覆盖，故不再制造额外重启（避免与 droidloom 收尾互锁）。

## 6. 命令可整段复跑

```sh
scripts/device-ctl who
ssh root@192.168.7.1 'journalctl --list-boots | tail -3; systemctl show droidloom-cell-net -p ActiveEnterTimestamp -p NRestarts -p UnitFileState'
ssh root@192.168.7.1 'DL_WAIT_EGRESS=1 /usr/local/sbin/droidloom-cell-net.sh check; echo rc=$?'
scripts/device-regression.sh
scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk
```
