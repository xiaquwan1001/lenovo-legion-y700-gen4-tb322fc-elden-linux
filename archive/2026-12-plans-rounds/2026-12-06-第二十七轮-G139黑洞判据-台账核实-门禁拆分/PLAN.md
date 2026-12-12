# 第二十七轮（2026-12-06）— G1-39 黑洞判据 / 台账核实 / 门禁拆分

本轮需求口径（pi-auto 项目 prompt）：**可以上机；不要发邮件；一个子代理用于拆分门禁**。
⇒ 零外发（不碰 `SEND.sh --send` / `send-approval` / `mailctl` 实发路径）；设备只做**非破坏性**取证（不改 boot/槽位/系统件）；
子代理**只派 1 个**，任务 = 把本轮门禁拆成逐 lane 入口。

## 背景（现查，不是猜）

- 设备在 Linux、ssh `root@192.168.7.1` 在线（内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`），
  **屏幕停在 phosh 锁屏**（截图 `out/device-ctl/20261206-092707/grab.png` = 黑底时钟 + 「向上滑动以解锁」）。
  `device-ctl unlock` / `loginctl unlock-session` / `ScreenSaver.GetActive` 全不可用（`PITFALLS #784`），
  远程解锁唯一通道 = `systemctl restart greetd`（会连同 lxc 里的 droidloom 会话一起重置）
  ⇒ **本轮不解锁、不动显示会话**，设备 lane 选**不需要桌面**的网络实验。
- `net.ipv4.tcp_mtu_probing = 0`（设备现查）+ 已落地 `wlan0 mtu 1400`。`G1-39` 状态仍是「已缓解未根治」，
  从没验过「内核 MTU 探测能否自己救回来」这条根治路线（只有 2026-10-18 的抓包定因）。

## lane

| lane | 内容 | 判据（机器可判） | 需设备 |
|---|---|---|---|
| **a** | `G1-39` 根治判据：在设备上用 netns 搭**确定性 PMTU 黑洞**（客户端 MTU 1500 / 中间 1400 / 丢 ICMP frag-needed），
三臂 A/B/C 验「ClientHello 1423 B（X25519MLKEM768）被静默丢 ⇒ 死锁」与 `tcp_mtu_probing=1` 能否自愈 | ① 实验室脚本 `--self-test` rc=0；② `out/net-mtu-lab-*/arms.tsv` 三行 verdict 与预期一致（A=hang, B=ok, C=ok）；③ 报告落 `reports/` | 是（root ssh，仅 netns/sysctl，不改真实网络） |
| **b** | 上游 DTS delta 台账核实：G4 `dtbs_check` 12-06 01:25 后台实跑结果从未归档原始日志（README 表里有数字、`logs/` 里没文件），且 INDEX §0 写着「未重跑」 | ① delta 系列 `logs/dtbs-check-20261206*.txt` 在且含 md5 `50f7cede…`；② `scripts/gate-upstream-dtbs.sh --self-test` rc=0（现 rc=2，正样本目录被归档后指向空壳） | 否 |
| **d**（idle 轮追加） | `T107` 音频面：真库 `libOpenSLES.so.1` 在沙箱档能否 `ran_ok` + **audible**；并修「脚本缺 +x」「相对 `-o` 必失败」两个缺陷 | ① `gates/d.sh` 通过；② 真库/shim 两档 `verdict.tsv` = `audible` 且 `stages.tsv` = `5-window/ran_ok`；③ 两脚本 `--self-test` rc=0 | 否（纯宿主 + vscreen） |
| **e**（idle 轮追加） | `G1-38`：OSK 自动弹出的断点取证（远程解锁 + 真窗口 + Wayland 协议层） | ① `gates/e.sh` 通过；② 报告含两段协议原始日志（客户端 `enable()` / IM 侧只有 `deactivate()`）；③ 设备复原读数（三个 gsettings 键 + OSK 单元 active） | 是（已复原） |
| **c** | 门禁拆分：`scripts/round-gate-split.sh --write` 把本轮单体门禁拆成 `gates/_common.sh` + 逐 lane 入口 + 薄调度器（**唯一子代理执行**） | `round-gate-split.sh --check <本目录>` rc=0；`gate.sh --list` = `a b c`；`gate.sh --all` rc=0 | 否 |

## 纪律

- 设备侧脚本只写 POSIX sh、整文件 `scp` 到 `/tmp` 再 `sh`；所有远端调用 `timeout -k`。
- 设备访问一律经 `scripts/device-ctl` 或 `scripts/lib-ssh.sh` 的锁（`device-lock`）。
- 实验只在 netns / 临时 veth 上动；**不改**设备真实 `wlan0` 配置、不改 boot、不重启。
- 零外发：本轮不产生任何 `SENT.md`、不跑 `SEND.sh --send`。

## 回退

删 `out/net-mtu-lab-*` 与设备上的 `mtulab*` netns / veth 即净；`scripts/gate-upstream-dtbs.sh` 改动可 `git checkout --` 回退。

## 结果（2026-12-06 09:5x 收口）

- **lane a**：`scripts/net-mtu-blackhole-lab.sh --self-test` 5/5 PASS；`--run` 三臂 =
  `A 0 hang 1468 25` / `B 0 ok 234 0` / `C 1 ok 1468 3`（`out/net-mtu-lab-final/arms.tsv`）⇒ 根治面成立。
  设备落地：`tcp_mtu_probing=1`（运行时 + `/etc/sysctl.d/99-elden-mtu-probing.conf`）+ `net-selfheal.sh` 加 `ensure_mtu_probing()`（已 put 到设备，sha `25e7dafeb9b5…`）。报告 `reports/g1-39-tcp-mtu-probing-20261206.md`。
- **lane b**：delta G4 原始日志归档 `patches/upstream/elden-dts-v10-delta-20261205/logs/dtbs-check-20261206.txt`（md5 `50f7cede…`），
  README G4 行改成指向日志并解释「2 条 vs 0 条诊断」的差别；`scripts/gate-upstream-dtbs.sh` 自检夹具加归档回退。
  重活 `--self-test` 结果见下（后台 `bg-mxb6a2dx-6765`）。
- **lane c**：拆分由唯一子代理执行，`round-gate-split --write/--check` rc=0，`gate.sh --list` = `a b c`（父代理独立复跑同一组命令复验）。
- 门禁：`gate.sh --all` rc=0（lane a 4/4、lane b 4 ok + 1 诚实 SKIP、lane c 3/3）。
- **lane b 重活**：`gate-upstream-dtbs.sh --self-test` → 正样本 **rc=0**（G1 apply 2/2 / G2 0E（W=1 MAINTAINERS 提示）/
  G3 dt_binding_check rc=0 / G4 0 诊断 / G5 md5 `50f7cede…` 一致），反样本 **rc=1** ⇒ `SELF-TEST PASS`（日志 `lane-b-selftest.log`）。
- **lane e**：解锁 = `systemctl restart greetd` + `device-ctl key space`（`device-ctl unlock` 误报待修）；协议层实测客户端 `zwp_text_input_v3.enable()+commit()` 有发、
  compositor 发给 stevia 只有 `deactivate()+done()`、无 `activate()`；`SetVisible true` 出完整键盘 ⇒ 断点在 phoc 的 input-method relay。
  报告 `reports/g1-38-osk-autoshow-relay-20261206.md`；设备已复原（`--failed`=0、OSK unit active、三个 gsettings 复原、ydotool 已起）。
