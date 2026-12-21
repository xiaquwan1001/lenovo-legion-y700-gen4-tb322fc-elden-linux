# dwc3 v18 host role 上机前检查单与方案核算（只读准备，2026-12-20）

作者：researcher（只读核验；**未**发信、**未**改台账/补丁、**未**对设备做任何写操作/插拔/reboot/flash）。
本轮全部设备访问 = `timeout -k … ssh -o BatchMode=yes root@192.168.7.1 '…'` 只读命令。
参考件：`reports/dwc3-v18-host-role-test-plan-20261218.md`、`patches/upstream/dwc3-v18-20261216/README.md`、
`reports/dwc3-v18-rework-20261216.md` §5、`reports/dwc3-v18-hwtest-incident-20261216.md`。

> **重要现态提醒（本轮实测）**：写本文时的最新一次只读探针（2026-12-20T03:07–03:08Z = 11:07–11:08 CST）发现
> 设备**已被另一个并发会话**（非本代理）切到 v18 测试内核并已起好 watcher（见 §2.2）。做任何重启/上机动作前先
> `bash scripts/device-lock.sh --status` 并对齐；本轮下级代理只读，不干预。

---

## 1. 件与校验（本轮实测，2026-12-20 11:0x CST）

| 件 | 存在 | 大小(B) | sha256 | 备注 |
|---|---|---|---|---|
| `out/dwc3-v18-20261216/boot-elden-v18-wip-b.img` | ✅ | 85 970 944 | `cb4dcaea5bafeafe4ba3d26a87b87ed16fcb7e79046165734361db8f6e4ffce5` | mtime 12-16 15:30；= run3/run4 用的 `fsa4480=y` 第二版镜像（UTS `7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`） |
| `out/dwc3-v18-20261216/boot-elden-v18-wip.img` | ✅ | 85 966 848 | `b1c5450acb8dd8cae1fbe89950c758cdff6d3ac4c6a8e03f4fe2f2b73327902f` | 第一版（缺 `CONFIG_TYPEC_MUX_FSA4480=y`，事故件）；**不要用** |
| `out/dwc3-v18-20261216/v18-host-watch.sh` | ✅ | 1 743 | `b23b2ad18215ab68c6b12c7437f2db6e03a43cbd928cbcaa4b88623fbffba64e` | mtime 12-18 09:51；主机与设备 `/tmp/v18-host-watch.sh` 均 1 743 B |

- **run4 对应件**：`out/dwc3-v18-20261216/device-watch-run4/watch.tsv` 首行 `boot=22afa07e-c423-42dc-9df9-75eccdf89faa`，
  与 `reports/dwc3-v18-rework-20261216.md` §5.4「18:03 再次 `fastboot boot` -b.img，boot_id `22afa07e…`」一致 ⇒
  run2/3/4 都是 `boot-elden-v18-wip-b.img`。`device-logs-run4/` 空目录（run4 的日志件在 `device-watch-run4/`：
  `watch.tsv`/`events.log`/`kprobe.log`/`kprobe_events.txt`/`dmesg-filter.log`）。
- **镜像内能力核对**（把 -b.img offset 4096 处 gzip 解开后字符串计数，非猜测）：含 `xhci_plat_probe`/`xhci-plat`/
  `xhci-hcd`/`xhci_init_driver`、`usb-storage`、`usbhid`、`dwc3_host_init`、`usb_hs_mux` ⇒ **host 路径驱动在镜像里**
  （XHCI_PLATFORM + usb-storage + usbhid + dwc3 dual-role）。镜像未带 IKCONFIG，不能逐项列 `.config`。
- ramdisk = `out/ramdisk-vk181-working.cpio.gz`（Alpine busybox `init`，无 systemd；该 init 会 switch_root 到盘上
  Debian rootfs，盘上才有 systemd/sshd）。⇒ watcher 的 `systemd-run`/`systemd-inhibit` 在盘根可用（本轮在机已确认
  `/usr/bin/systemd-run`、`/usr/bin/systemd-inhibit` 存在）。
- **脚本落库**：`out/` 被 `.gitignore:54 /out/*` 忽略 ⇒ `v18-host-watch.sh` **未入库**（`git check-ignore` 命中；
  `git ls-files` 无此件）；测试计划与 `patches/upstream/dwc3-v18-20261216/` 已入库。`reports/artifacts/**` 的
  `*.sh`/`*.tsv`/`*.txt` 可入库（`.log` 不入库，需改名或 `git add -f`）⇒ 建议实测后把脚本与 `host-watch.tsv`
  拷到 `reports/artifacts/dwc3-v18-host-role-20261220/`。

---

## 2. 设备只读现态

### 2.1 本轮最早一次探针（2026-12-20T03:03Z ≈ 11:03 CST，生产核）

- `bash scripts/device-ctl who` → **在线（Linux）**，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  `adb` 侧只有 P40pro（他人机，不碰）。
- `bash scripts/device-lock.sh --status` → `free (/tmp/elden-device-root_192_168_7_1.lock)`。
  ⚠ 坑：`device-lock.sh status`（无 `--`）会被当成「拿锁去跑命令 `status`」；查状态必须用 `--status`。
  （本轮一度误用 `status`，随即退出释放，无设备写；锁文件 holder 行后来被别的会话覆盖为
  `cmd=bash /tmp/pr31-attach-test.sh`。）
- `ssh root@192.168.7.1`：`/sys/class/typec/` 有 `port0 port0-partner port1`；`port0`/`port1` `data_role` 均为
  `host [device]`（方括号=当前生效=device）；`gpio29 : out low`；UDC `a600000.usb` = configured；
  `ls /sys/class/mux` 空（vk189 生产核是私有 `port-select-gpios` 路径，与 hwtest plan §0 一致）；
  `serialno=HA2EXB0E`，`slot_suffix=_b`。
- 主机侧 NCM：`enx021e5eede102` 有 `192.168.7.9/24`（`scripts/ncm-host-up.sh --check` → OK）。
- 当前无 `/tmp/v18-host-watch.sh`、无 `/var/tmp/v18-host-watch`、`/tmp/v18*` 不存在。

### 2.2 并发会话已开始的现态（2026-12-20T03:07–03:08Z，**非本代理动作**）

- 设备在 11:07 左右重启进入 **v18 测试核**（`uname -r` = `7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`），
  `boot_id=4e02424c-0042-4a64-914f-e88b19fc3f9e`，uptime 从 0 起算；`/sys/fs/pstore` 空。
- `/tmp/v18-host-watch.sh`（1 743 B，11:07 拷入）；watcher 进程 `sh /tmp/v18-host-watch.sh /var/tmp/v18-host-watch`
  （pid 1558，**ppid=1**，nohup 起、已脱离 ssh），`/var/tmp/v18-host-watch/{host-watch.tsv,events.log}` 已生成。
- 基线行（`host-watch.tsv` 仅 1 行）：
  `2026-12-20T11:07:40+0800  gpio[out_low_func0_2mA_pull_down] d0=host [device] d1=host [device] p0=1 p1=0 udc=configured roles=a600000.usb-role-switch,usb-hs-mux-port0-role-switch,usb-hs-mux-port1-role-switch, mux=muxchip0, usbdev= boot=4e02424c-…`
  （`events.log` 只到开机基线行：devlink cycle 告警 + `Alpine rootfs up` + systemd 起来）。
- **该轮未做 suspend 防护**：`/etc/systemd/system/suspend.target*`、`/run/systemd/system/suspend.target*` 均无、
  `systemd-inhibit --list` 只有 NetworkManager/rtkit/UPower 的 `sleep delay`（无 `handle-power-key` 阻塞）
  ⇒ **短按电源键会挂起（12-16 16:04 事故同因）**；且 usb-testing 基座无显示栈 → 屏黑是预期。
- 测试核里**只有 `usb0` + `lo`**（`wlan0`/tailscale 不存在）⇒ 无带外通道；host role 期间 `usb0`/ssh 必断
  （与 12-16 事故报告「测试镜像只有 usb0」一致）。

---

## 3. 测试计划核对：发现的缺口

| # | 缺口 | 证据/说明 | 建议补法 |
|---|---|---|---|
| G1 | 计划**没写怎么起机**（无命令、无 BL 入口、无 `SER`） | 计划 §步骤 1 只说「用 -b.img 起机（同 run4）」 | 用 §5 的 `to-fastboot.sh --boot` 或手工 `ssh sync; reboot bootloader` → `fastboot -s HA2EXB0E reboot-bootloader` → `fastboot -s HA2EXB0E boot …`（PITFALLS #650/#658/#371；SN=`HA2EXB0E`） |
| G2 | 计划**漏 suspend 防护** | 12-16 16:04 `Power key pressed short → s2idle` 挂起事故；run3/4 靠 `systemd-inhibit --what=handle-power-key:sleep:idle --mode=block` + `systemctl mask --runtime suspend.target` 才稳；当前并发轮没做 | 起 watcher 同批加 inhibit + mask（§5） |
| G3 | 计划**没写 host role 期间 ssh 必断、何时能回读** | 单控制器进 host ⇒ UDC `not attached` ⇒ `usb0` 下；测试核无 wlan0/tailscale | 计划明确：回读只能在用户**拔掉 OTG 并把 PC 线插回长边（port0）**、角色回 device 之后；watcher 必须 `nohup`/`systemd-run` 脱离 ssh 并写盘（`/var/tmp`） |
| G4 | watcher 启动**无进程判据**；且 `ps -eo comm | grep -cx "v18-host-watch"` 会得 0 | 实测 `comm=sh`（`ps -eo args` 才看到 `sh /tmp/v18-host-watch.sh …`） | 判据 = `ps -eo args | grep -c '[v]18-host-watch.sh'` ≥ 1 + `tail -1 /var/tmp/v18-host-watch/host-watch.tsv` 有新行 |
| G5 | 计划**没有把「期望」映射到 watcher 字段** | 表格写的是 `typec/portX/data_role`、`dmesg`、`gpio29`，而脚本落 `d0/d1/p0/p1/usbdev/roles/mux/boot/events.log` | 见 §4 判据表（本轮给出逐字段 grep） |
| G6 | **VBUS/供电未证**（host 模式能不能真的枚举外设） | 板 DTS（`board-dts-v18.dts`）无 vbus/boost regulator 节点；仅 `usb-psy-name="qcom-battmgr-usb"`；12-16 只测过 device role | 判据分两层：「角色级」`d0=[host]`/`p0=1`、`gpio` 翻转；「总线级」`usbdev` 出现 `usb1`/`1-1` + events.log 出现 xhci 枚举行。若只有角色级无总线级 ⇒ 记为 VBUS/供电未知（不是 v18 逻辑错），并在 cover 里只写能证的事实 |
| G7 | 脚本/证据**未落库** | `out/` 被 gitignore（G1 上方） | 实测后拷 `v18-host-watch.sh` 与 `host-watch.tsv`（`events.log`→`.txt` 或 `git add -f`）到 `reports/artifacts/dwc3-v18-host-role-20261220/` |
| G8 | OTG 设备选型无建议 | 计划写「U 盘/键盘」 | 用**低功耗**件（普通 U 盘 / USB 键盘）；外接大功率盘可能触发 VBUS 限流/掉电，干扰判据 |
| G9 | cover 占位替换**没给替换文与门槛** | `v18-0000-cover-letter.patch:22` 行 `controller.  @@HOST_ROLE_TEST@@`；旧 send-gate 收据 `reports/artifacts/send-gate/dwc3-v18-20261216-20261218T014313Z.txt`（fingerprint `b792e590…`）已过 24 h | 替换句 + 删占位符后重跑 `send-gate.sh check`→`request`（见 §6）；**未拿到 host 样本前不得发送** |
| G10 | 计划未提并发/锁纪律 | 本轮确有第二个会话在用设备（`/tmp/pr31-attach-test.sh`、11:07 已切 v18 核） | 上机前 `device-lock.sh --status`；启动窗口用 `device-lock.sh bash -c '…'` 包住（`to-fastboot.sh` 自带锁，别外套） |

---

## 4. 判据（host-watch.tsv / events.log 字段级）

对每个 connector（port0=**长边**、port1=**短边**，来自 hwtest plan §1.5 与 run4 实测）：

| 面 | 字段/文件 | 期望 | grep 示例 |
|---|---|---|---|
| 角色 | `d0=` / `d1=` | 生效方括号在 host：`d0=[host]`（长边）/ `d1=[host]`（短边） | `grep -c 'd0=\[host\]' host-watch.tsv` |
| partner | `p0=1` / `p1=1` | 被插口 = 1 | — |
| mux | `mux=muxchip0`；`roles=` 仍 3 项 | 不变 | `grep -c 'usb-hs-mux-port1-role-switch'` |
| gpio29 | `gpio[out_low…]`=长边，`gpio[out_high…]`=短边 | 随 connector 翻转 | — |
| 总线级 | `usbdev=` | host 时出现 `usb1,`、`1-1`（U 盘/键盘） | `grep -c 'usbdev=.*usb1'` |
| 枚举日志 | `events.log` | 出现 `xhci-hcd … new USB bus registered`、`usb 1-1: new … device` | `grep -icE 'xhci|usb 1-1' events.log` |
| 无错 | `events.log` / `dmesg` | 无 `panic`/`Oops`/`BUG:`/`usb-hs-mux` 报错 | `grep -cE 'panic|Oops|BUG:' events.log` = 0（注意 events.log 的 grep 模式本身已含这些词，需排除基线行） |
| 无重启 | `boot=` 全程同值（=`4e02424c…` 或新 boot_id） | 不变 | `cut -f2 host-watch.tsv | grep -o 'boot=[^ ]*' | sort -u` |
| device role 基线 | 起始行 | `d0=host [device] d1=host [device] p0=1 p1=0 udc=configured` | — |

> 注：单控制器全局一个角色，「长边 host 时短边不可同时 device」——用户换口时应当先**拔掉**再插另一口
> （run4 device role 实测就是这么做的）。`udc=` 在 host 期应为 `not attached`，**不是失败**。

---

## 5. 可执行检查单

### 5.1 需要用户现在做的物理动作（精确到口与停留时长）

> 前提（agent 先确认）：设备在 v18 测试核 + watcher 在跑 + 基线行已出 + suspend 已禁。
> 设备不会亮屏（测试核无显示栈）；**全程不要按电源键**（短按 = 挂起）；**不要长按电源键**除非 §5.4 回退。
> host role 期间 ssh 会掉，**这是预期**，不代表失败。OTG 件用低功耗 U 盘或 USB 键盘；用 Type-A 转 Type-C 的 OTG 转接头。
> 口位：**长边 = port0（现插着 PC 线）**，**短边 = port1**。

1. **长边（port0）**：先把 PC USB 线从长边拔掉 → 停 2–3 s → 把 OTG 转接头 + USB 设备插入**长边口** → **停留 15 s**（心里数 15 拍）→ 拔出。
2. **短边（port1）**：把 OTG 转接头 + 同一 USB 设备插入**短边口** → **停留 15 s** → 拔出。
3. **复位到 device role + 恢复回读通道**：把 **PC USB 线插回长边口（port0）** → 等 10–30 s，直到主机能 ssh 到 192.168.7.1（不行就把线拔插一次/换到短边插一次再回长边）→ 告诉 agent「插完了 / ssh 回来了」。
   - 判据：每侧停留 ≥10 s（watcher 1 s 一采，足够多行）；两侧都要做（Thinh 要 host+device 两 role，两个 connector 都要覆盖）。
   - 若某次插入后需要确认：不用用户看屏（黑屏），只要按上面时长做完即可。

### 5.2 agent 侧命令序列（含 timeout -k；只写命令，不在本轮执行）

**0) 前置核对（只读）**
```sh
cd /home/xuqianhui/y700-elden
sha256sum out/dwc3-v18-20261216/boot-elden-v18-wip-b.img        # 期望 cb4dcaea…ffce5
sha256sum out/dwc3-v18-20261216/v18-host-watch.sh               # 期望 b23b2ad1…ba64e
bash scripts/device-lock.sh --status                            # 期望 free；BUSY 则先对齐
bash scripts/device-ctl who                                     # 期望 在线（Linux）
timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=8 root@192.168.7.1 \
  'uname -r; cat /proc/sys/kernel/random/boot_id; cut -d" " -f1 /proc/uptime; ls /sys/class/typec; cat /sys/class/typec/port0/data_role /sys/class/typec/port1/data_role'
```

**1) 起机（仅当 `uname -r` 不是 `…-dwc3v18-20261216b` 时；零写盘 RAM boot）**

方式 A（推荐，单脚本，自带 device-lock、`reboot-bootloader` 重初始化、SER 校验、孤儿 fastboot 检查）：
```sh
SER=HA2EXB0E timeout -k 10 300 bash scripts/to-fastboot.sh --boot out/dwc3-v18-20261216/boot-elden-v18-wip-b.img
```
方式 B（手工，与 to-fastboot 等价，每步单条 fastboot）：
```sh
timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 'sync; reboot bootloader'
for i in $(seq 1 30); do timeout -k 2 10 fastboot -s HA2EXB0E getvar product 2>&1 | grep -q product && break; sleep 3; done
timeout -k 2 30 fastboot -s HA2EXB0E reboot-bootloader   # PITFALLS #650：ABL 重初始化
for i in $(seq 1 20); do timeout -k 2 10 fastboot -s HA2EXB0E getvar product 2>&1 | grep -q product && break; sleep 3; done
timeout -k 2 60 fastboot -s HA2EXB0E boot out/dwc3-v18-20261216/boot-elden-v18-wip-b.img
```
等 ssh 回来（测试核启动 ~30–60 s；NCM 若未起先 `bash scripts/ncm-host-up.sh --check`，不对再按提示补，需 root 时属人工门）：
```sh
for i in $(seq 1 40); do timeout -k 3 8 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 'true' 2>/dev/null && break; sleep 3; done
timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 'uname -r; cat /proc/sys/kernel/random/boot_id; ls /sys/class/typec; ls /sys/class/mux; ls /sys/class/usb_role'
```
验收：`uname -r` = `7.4.0-rc7-g7a-dwc3v11-20261121-dwc3v18-20261216b`；`ls /sys/class/typec` = `port0 port0-partner port1`；
`ls /sys/class/mux` 含 `muxchip0`；`usb_role` 3 项（`a600000.usb-role-switch` + `usb-hs-mux-port0/1-role-switch`）。
记录 `BOOT=<boot_id>`。

**2) 布 watcher + 禁挂起（同一批；任一失败不上机）**
```sh
timeout -k 5 30 scp -o BatchMode=yes out/dwc3-v18-20261216/v18-host-watch.sh root@192.168.7.1:/tmp/
timeout -k 5 25 ssh -o BatchMode=yes root@192.168.7.1 \
  'nohup sh /tmp/v18-host-watch.sh /var/tmp/v18-host-watch >/dev/null 2>&1 & echo started=$!'
timeout -k 5 25 ssh -o BatchMode=yes root@192.168.7.1 \
  'systemctl mask --runtime suspend.target; systemd-run --unit=v18-inhibit --collect systemd-inhibit --what=handle-power-key:sleep:idle --mode=block --why=v18-host-role sleep infinity; systemctl is-active v18-inhibit'
```
校验 watcher 存活 + 基线行（**不要**用 `ps -eo comm | grep -cx v18-host-watch`，comm 是 `sh`）：
```sh
timeout -k 5 15 ssh -o BatchMode=yes root@192.168.7.1 \
  'ps -eo args | grep -c "[v]18-host-watch.sh"; tail -1 /var/tmp/v18-host-watch/host-watch.tsv'
```
期望：≥1；末行含 `udc=configured`、`mux=muxchip0`、`boot=<BOOT>`、`p0=1 p1=0`（PC 线在长边）。
（本轮并发会话已起好的那份：pid 1558、ppid=1、基线行 `11:07:40` 已出；只差 suspend 防护，可按需补第 2 条命令。）

**3) 请用户做 §5.1 的物理动作；期间 agent 只等（轮询可放 `timeout -k` 的 ssh 探测；断线属正常）**

**4) 回读归档（用户把 PC 线插回长边、ssh 回来后）**
```sh
timeout -k 5 30 scp -o BatchMode=yes -r root@192.168.7.1:/var/tmp/v18-host-watch \
  out/dwc3-v18-20261216/device-watch-host/
mkdir -p reports/artifacts/dwc3-v18-host-role-20261220
cp out/dwc3-v18-20261216/device-watch-host/{host-watch.tsv,events.log} reports/artifacts/dwc3-v18-host-role-20261220/
[ -f reports/artifacts/dwc3-v18-host-role-20261220/events.log ] && mv reports/artifacts/dwc3-v18-host-role-20261220/events.log reports/artifacts/dwc3-v18-host-role-20261220/events.txt   # .log 被 gitignore
cp out/dwc3-v18-20261216/v18-host-watch.sh reports/artifacts/dwc3-v18-host-role-20261220/   # 让脚本落库（G7）
```
判据（按 §4 表逐条 grep；把结果填进报告与 cover 占位）。

**5) 回生产核 vk189（收尾，必须在 host 测试证据回读之后）**
```sh
timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 'sync; systemctl reboot'   # RAM 起机 ⇒ 回槽 _b 生产核
for i in $(seq 1 40); do timeout -k 3 8 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 'uname -r' 2>/dev/null | grep -q 'vk189' && break; sleep 3; done
timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 'uname -r; cat /proc/sys/kernel/random/boot_id; ls /sys/fs/pstore; cat /sys/class/typec/port0/data_role; grep " gpio29 " /sys/kernel/debug/gpio'
timeout -k 5 20 bash scripts/device-ctl who        # 期望 在线（Linux）/ vk189
```
验收：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`/sys/fs/pstore` 空；`device-lock --status` free。

### 5.3 回退口径（出现异常时）

- **测试核里 `sync; systemctl reboot` 后 ssh 一直不回来**（> 2 min）：先 `ping -c2 192.168.7.1` 与
  `bash scripts/ncm-host-up.sh --check`，必要时 `bash scripts/ncm-host-up.sh`（需 root）；仍不回来 = 设备可能已自动回生产槽
  （`panic=15` 在 cmdline 里：内核 panic 后 15 s 自动重启回槽 `_b`）⇒ 再等 30 s 重试 ssh；`uname -r` 若是 vk189 就说明已恢复。
- **确认卡死（ping 也不通、>3 min）**：请用户**长按电源键 ~10 s** 强制重启（不是短按）→ 设备进 BL（fastboot `HA2EXB0E`）或直接回生产槽。
  在 BL 则主机：
  ```sh
  timeout -k 2 30 fastboot -s HA2EXB0E reboot
  ```
  然后按 §5.2(5) 验证回 vk189。测试核是 RAM 启动，**没写 boot 分区**（12-16 已实测），不需刷回任何东西。
- **host 期间设备黑屏**：预期（usb-testing 基座无显示栈），不是故障，**不要按电源键**。
- **host role 一直不出现 `[host]`**：先确认插的是 OTG 转接头（不是普通 PC 线）、`p0=1/p1=1` 出现、`gpio29` 翻转；仍无 ⇒ 记为
  「host role 未触发」，不要伪造证据、不要发信，写报告并回报。

---

## 6. cover 占位替换判据（只给判据，本轮不改件）

现 cover（`patches/upstream/dwc3-v18-20261216/v18-0000-cover-letter.patch` 第 22 行）：
```
Testing: both connectors were exercised in device role on hardware; a
same-role connector switch only moved the mux and did not reinitialise the
controller.  @@HOST_ROLE_TEST@@
```
- **替换门槛**：两个 connector 各有 ≥1 次 `[host]` 生效 + 总线级枚举（或明确只到角色级，并如实写） + `boot=` 未变 + 无 panic/oops；
  否则**不得替换**、不得发送。
- 替换样例（按实测择一，**不预先写好**；只有实测支持的事实才写）：
  - 两侧都枚举：`Both connectors were also exercised in host role with an OTG device; the device was enumerated over xHCI on each connector and a same-role connector switch only moved the mux.`
  - 只有角色级（无枚举/VBUS 未证）：如实写 `In host role the role switch reported host on both connectors but no downstream device was enumerated`（若如此，先评估是否构成阻塞再决定投递）。
- 替换后**删掉 `@@HOST_ROLE_TEST@@` 标记行**；`send-gate.sh check` 的 fingerprint 会变（旧收据 `reports/artifacts/send-gate/dwc3-v18-20261216-20261218T014313Z.txt` 的 `b792e590…` 作废；收据 24 h 有效，须重跑）。
- 重跑（不发送）：
  ```sh
  git -C wt/dwc3-v18-usb-testing worktree add --detach /tmp/dwc3-v18-base ed33571be   # 若已存在则复用
  bash scripts/send-gate.sh check --series patches/upstream/dwc3-v18-20261216 --tree /tmp/dwc3-v18-base --base ed33571be
  bash scripts/send-gate.sh request --series patches/upstream/dwc3-v18-20261216
  ```
  投递仍需用户明确一句（`.pi/AGENT-OPS.md` §7）。

---

## 7. 本轮未做 / 不能证的事（残留风险）

1. 本轮**没有**执行任何 host 插拔/reboot/flash；§2.2 的 v18 测试核是并发会话起好的，本轮只读观察。
2. **VBUS/供电**：板 DTS 没有显式 vbus/boost regulator，host 模式下 U 盘能否上电枚举未知（12-16 只测过 device role）。
3. **host role 是否会触发 UCSI/PPM 上报 DFP**：未实测（v18 driver 的 `set_role` 代码上支持 `USB_ROLE_HOST`：`role > USB_ROLE_DEVICE` 才拒，host=1 允许；但 UCSI 端行为未证）。
4. 测试核**无带外通道**：host 窗口内只能靠盘上持久日志 + 事后回读；若设备在窗口内真的卡死，只能物理重启（§5.3）。
5. **并发**：当前有别的会话在用设备（11:07 已切 v18 核并起 watcher；另有 `/tmp/pr31-attach-test.sh` 的 sensorspd 测试历史）。本报告的 agent 序列在执行前必须先 `device-lock.sh --status` 对齐，避免互相打断。
6. 镜像无 IKCONFIG，`XHCI_PLATFORM`/`usb-storage`/`usbhid` 是从镜像字符串里核的（强证据但不是 `.config` 行）。
7. `v18-host-watch.sh` 目前只在 `out/`（未入库，被 gitignore）；证据回读目录 `out/.../device-watch-host/` 同样未入库。
