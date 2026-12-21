# phosh reclaim 件装回 r71（2026-12-09）— P0/P1 完成，P2 阻塞上报

> lane：physical-exec（用户放行两动作：①装回我方 phosh 件+hold+重启会话；②补 iio-sensor-proxy pin+hold）。
> 设备 TB322FC/elden，`root@192.168.7.1`，全程 `scripts/device-lock.sh` 持锁、每条 `timeout -k` 套壳。
> 日志：`out/sensor-r71/apply-*.log`。上游定因 = `reports/sensor-autorotate-r71-20261209.md`（不再重证）。

## P0 取证与备份 — PASS

命令与关键输出（`apply-p0-forensics.log` / `apply-p0-backup.log`）：

- `dpkg -l | grep -E 'phosh|iio-sensor|libssc'`：`phosh 0.59.0-1+b1`、`phosh-common 0.59.0-1`（forky 原生件，与定因一致）；`iio-sensor-proxy 3.9-3elden`、`libssc2/libssc-bin 0.4.4-2.1` 在位。
- `apt-mark showhold`：`libegl-mesa0 mesa-libgallium phoc phosh-osk-stevia` —— **无 phosh/phosh-common/iio-sensor-proxy/libssc\***（加固缺口确认）。
- `sha256sum /usr/libexec/phosh` = `8f6dc44b86c0…a69e`（原生件）；**`/usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0` 设备上不存在**（forky 原生 phosh 不带该 so；派工单里这条取证项对原生布局不适用，改由 deb 内取证覆盖，见 P2）。
- `dpkg -V phosh` rc=0（干净，未被改过）。
- `nm -D --defined-only libphosh-0.45.so.0 | wc -l`：**0**（文件不存在，同上；符号对比改在 deb 层做：`dpkg-deb -x` 新件 + `objdump -p` NEEDED，见 P2）。
- `ps -eo comm | grep -cx phoc` = 1，`grep -cx phosh` = 1（会话活着）。
- `systemctl is-active`：droidloom（系统级）= **inactive**、iio-sensor-proxy = active、elden-sensorspd = active。
  ⚠ **下一轮注意**：droidloom 系统级服务本 boot 就是 inactive（证据：`systemctl is-active droidloom` → `inactive`，20:38:00 开工采集，本轮未碰它）；**不要默认「cell 还 running」**，凡 droidloom 判据先现查（系统级 + `su xuqianhui1001 -c 'systemctl --user is-active droidloom.service'` 两侧都查）。总管已知晓，未要求本轮拉起。
- `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`；`/usr/share/droidloom/package.json` `release: 61`。
- **备份** `/root/pre-r71/`：`phosh.bin.bak`（sha=运行中二进制 `8f6dc44b…`）+ `phosh_0.59.0-1+b1_arm64.deb`（`eae32c48…`）+ `phosh-common_0.59.0-1_all.deb`（`82f122d5…`）。libphosh so 因设备上不存在无件可备份。

## P1 pin + hold + 体检矩阵 — PASS（14 PASS / 0 FAIL，rc=0）

- pin 文件 `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref` 写入成功（`Package: iio-sensor-proxy / Pin: version 3.9* / Pin-Priority: 1001`，读回一致）。
- `apt-mark hold iio-sensor-proxy libssc2 libssc-bin` 成功；showhold 现含 7 项（原 4 + 新 3）。
- `TARGET=root@192.168.7.1 bash scripts/deploy-ssc-sensors.sh --check`：**14 PASS / 0 FAIL，rc=0，ALL-PASS**（`apply-p1-check.log`）。
  注：派工单预期「15 PASS」；矩阵实测共 14 项（hexagonrpcd/pkg×3/libssc.so.2/qrtr/udev×3/Has\*×3/pin/hold），2 个原 FAIL 项（apt-pin、apt-hold）均已转 PASS。计数差异是矩阵条目数口径，不影响验收（0 FAIL 达成）。

## P2 装回我方 phosh 件 — **FAIL，阻塞上报，未变通**

已做（`apply-p2-scp-verify.log`）：

- scp 两 deb 到设备 /tmp，sha256 与主机侧一致：phosh `76de2b55…5b8b`、phosh-common `33edda0f…acb4` ✅
- `dpkg-deb -f`：`phosh 0.59.0-elden1 arm64`、`phosh-common 0.59.0-elden1 all`；phosh Depends 含 `phosh-common (= 0.59.0-elden1)` ⇒ **两包必须一起装**（单装 phosh 不可行）。

安装失败（`apply-p2-install.log`）：

```
apt-get install -y --allow-downgrades /tmp/phosh_0.59.0_arm64.deb /tmp/phosh-common_0.59.0-elden1_all.deb
→ phosh : 依赖: libgnome-desktop-3-20t64 但是它将不会被安装
  libgnome-desktop-3-20t64:arm64 依赖 gnome-desktop3-data (< 45~)
  但 gnome-desktop3-data 已装 51.0-1（forky），候选只有 51.0-1
→ install-rc=100
```

根因（`apply-p2-diagnose*.log` + `archive/20261219-reports-old/forky-abi20-abi21-rebuild-20261203.md`）：

1. 我方 staged deb 是 11-29 对 **ABI20**（trixie `libgnome-desktop-3.so.20`）交叉编的：`objdump -p` 实测 deb 内 `usr/libexec/phosh` 与 `libphosh-0.45.so.0` 均 `NEEDED libgnome-desktop-3.so.20`。
2. 12-02 forky 刷新把设备换成 `libgnome-desktop-3-21 51.0-1`（`.so.21`）+ `gnome-desktop3-data 51.0-1`，并 **remove 了 `libgnome-desktop-3-20t64`**（apt history 实锤：`Remove: … libgnome-desktop-3-20t64:arm64 (44.3-3) …`；`libgnome-desktop-3-21:arm64 (51.0-1, automatic)`）。
3. 现役原生 phosh 0.59.0-1+b1 `NEEDED libgnome-desktop-3.so.21`（在跑，无冲突）。
4. 12-03 lane 已把 sysroot 升到 51.0 并**重编了 phoc / stevia 到 ABI21**，但 **phosh 本体 deb 未重编** —— staged 件仍是 ABI20。
5. 硬装路径只剩「降 `gnome-desktop3-data` → 44.3-3 + 装 `libgnome-desktop-3-20t64`」，但这与 forky GNOME 51 栈（gnome-session-bin 51.0-2、gnome-control-center 51.1-2、gnome-shell-common 51.0-4 等都依赖 51 data/库）冲突，等于局部回滚 12-02 刷新，**超出本轮授权**（派工单只放行两 deb + hold）。且即便 `dpkg --force-depends` 硬塞，phosh 启动即 `libgnome-desktop-3.so.20: cannot open` ⇒ 会话直接挂，比现状更糟 ⇒ 不做。

**停止位置**：P2 安装步；P3（重启会话）未执行。

本轮设备改动（含未竟项）：

- ✅ `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref`（新文件；回退 = 删除该文件）
- ✅ hold +3：`iio-sensor-proxy libssc2 libssc-bin`（回退 = `apt-mark unhold` 三者）
- ✅ hold +2（安装失败后仍被设置）：`phosh phosh-common`（回退 = `apt-mark unhold` 两者；hold 本身无害，当前装的是 0.59.0-1+b1/0.59.0-1）
- ⏸ 设备 /tmp 下两个 deb（`/tmp/phosh_0.59.0_arm64.deb`、`/tmp/phosh-common_0.59.0-elden1_all.deb`，可随时删）
- ❌ phosh 未被改动（仍 0.59.0-1+b1，`dpkg -s phosh` = `hold ok installed 0.59.0-1+b1`）

回退备案（若后续装回成功后的回退，**本轮未执行**）：

```sh
apt-mark unhold phosh phosh-common
apt-get install -y --allow-downgrades phosh=0.59.0-1+b1 phosh-common=0.59.0-1
# 或 dpkg -i /root/pre-r71/phosh_0.59.0-1+b1_arm64.deb /root/pre-r71/phosh-common_0.59.0-1_all.deb
```

## 需决策（已上报总管）

- **A（推荐）**：按 12-03 phoc/stevia 同款路径，用已升到 51.0 的 `out/sysroot-sid-arm64` 重编 phosh 0.59.0-elden1（reclaim 0001/0002 + report-scale 补丁重放）→ 出 ABI21 deb → 再走 P2/P3。构建 lane，零设备风险；需新派工。
- **B**：设备上局部降 gnome-desktop3-data + 装 libgnome-desktop-3-20t64 硬上 ABI20 件 —— 连锁冲突 forky GNOME 51 栈，不建议。
- **C**：本轮就此收口（P1 成果保留），旋转问题留给下一轮。

（本文件先落盘到 P2；A/B/C 定夺后由后续轮续写 P2 续/P3。）

## 收口（2026-12-09 20:5x，总管裁定）

- **裁定 = A**：本 lane 停在 P2，设备保持 P0/P1 现状（pin+hold 留存，phosh 未动，P3 未执行、无会话风险残留）；另派构建 lane 用 `out/sysroot-sid-arm64`（已 51.0/.so.21）重编 phosh 0.59.0-elden1（reclaim 0001/0002 + report-scale）出 ABI21 deb；**deb 到手后由总管 resume 本 lane 走 P2（装 ABI21 deb + hold）/P3（restart greetd + claim 判据）**。
- 设备回读（收尾）：`systemctl --failed` 与锁状态见 `apply-p4-closeout.log`。

---

# P2b/P3 续（2026-12-09 20:46–20:52，ABI21 件装回 + 会话重启）

> 总管裁定 A 后由构建 lane 出了 ABI21 件：`out/phosh-abi21-r71/phosh_0.59.0-1+b1+elden1_arm64.deb`
> （sha `a230eb1cd1a3…2214c`）+ `phosh-common_0.59.0-1+b1+elden1_all.deb`（sha `7898be1082…d17ec`），
> control Depends 已改 `libgnome-desktop-3-21` / `phosh-common (= 0.59.0-1+b1+elden1)`。本轮继续 P2/P3。

## P2b 安装 — PASS（rc=0）

- 主机侧解包基线（自己算，非转述）：`sha256sum usr/libexec/phosh` = `473d623a44a5…0058`；两处 NEEDED = `libgnome-desktop-3.so.21`；`nm -D --defined-only libphosh-0.45.so.0 | wc -l` = **159**。
- scp 两 deb → 设备 sha256 与主机一致（`apply-p2b-install.log`）。
- 第一次 `apt-get install -y …` **rc=100**：上轮设置的 `phosh/phosh-common` hold 残留，apt 拒绝改 hold 包（`E: 在更改保留软件包的同时使用了 -y 选项…`）。非依赖冲突；补 `--allow-change-held-packages` 重跑 → **rc=0**，`Setting up phosh (0.59.0-1+b1+elden1)`（`apply-p2b-install2.log`）。该旗标同时清掉了两包 hold ⇒ 按派单补 `apt-mark hold phosh phosh-common`（已回读在 hold 列表，共 9 项）。
- 装后判据（`apply-p2b-verify.log`）全绿：
  ① `dpkg -s phosh` Version = **0.59.0-1+b1+elden1**（phosh-common 同）✅
  ② `sha256sum /usr/libexec/phosh` = `473d623a…0058` = 解包件 ✅
  ③ `readelf -d` 两件 NEEDED = `libgnome-desktop-3.so.21` ✅
  ④ `dpkg -V phosh phosh-common` rc=0 ✅
  ⑤ `ldd /usr/libexec/phosh | grep -c 'not found'` = **0** ✅
  ⑥ `nm -D … libphosh-0.45.so.0 | wc -l` = **159** = 基线 ✅

## P3 会话重启 — PASS（含一次解锁尝试，停在锁屏待人工输密码）

前置记录（`apply-p3-restart.log`）：droidloom 系统级 `inactive`（开工即如此，未碰）、**user 级 `active`**（cell 在跑，release 61）；`systemctl restart greetd` rc=0；30 s 后 phoc=1/phosh=1、greetd active。

- 解锁尝试一次（#652/#849）：`device-ctl key space` rc=0；a11y-dump 读到的是 phosh 锁屏（panel/时钟 label）⇒ **会话已起、停在锁屏，需人工输密码解锁**（key space 只唤起键盘，无法代输密码）。loginctl 有新旧两个 1001 会话（c1 旧 user 残留 + c4 新 greeter），无异常。
- 判据（`apply-p3-unlock-judge.log` / `apply-p3-orient-recheck.log`）：
  ① `phoc`=1、`phosh`=1 ✅
  ② ClaimAccelerometer 本 boot 共 2 条：`19:47:29`（ro-lane 探针，已释放）+ **`20:50:25`**；phosh 本次启动 `20:50:24`（`ps -o lstart= -C phosh`）⇒ claim 晚于启动 1 s，**非本轮探针**（本轮全程未跑 monitor-sensor）＝ **reclaim 补丁生效** ✅
  ③ `busctl … AccelerometerOrientation` 有输出 = `s "undefined"`；同刻 proxy 日志 accel 连续出数（`1,0,9` 横置姿态）、`HasAccelerometer=true`。`undefined` 属 SSC 驱动链不供 orientation 属性的形态（只给 accel 数值），判据按「有输出」口径满足；**方向跟随须人工看屏**。
  ④ `systemctl --failed` 空（failed-rc=0）✅
  ⑤ `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f` 未变 ✅
  ⑥ droidloom：系统级 inactive→inactive、user 级 active→active，**未恶化** ✅
- 120 s 内会话未失败，未触发停手条款；未反复重启。

回退备案（仍未执行）：`apt-mark unhold phosh phosh-common && dpkg -i /root/pre-r71/*.deb`。

## 本轮设备改动（累计）

- pin 文件 `/etc/apt/preferences.d/elden-iio-sensor-proxy.pref`；hold：`iio-sensor-proxy libssc2 libssc-bin phosh phosh-common`（共 9 项含原有 4）。
- **phosh = 0.59.0-1+b1+elden1 / phosh-common 同版本**（ABI21 我方件，reclaim 0001/0002 + report-scale）；greetd 重启一次；`device-ctl key space` 一次。
- /tmp 残留 4 个 deb（ABI20 两枚 + ABI21 两枚，可删）。

## 待人工验证（唯一一条）

**解锁屏幕后物理横置平板，看画面是否跟随旋转**（判据②③的远程读数已全绿，最终功能确认必须看屏）。若不解锁，claim 已在（20:50:25），解锁后 phosh 进正常模式即应生效。

**结论：P2b/P3 PASS——我方 ABI21 phosh 已装回并 hold，会话重启后新 phosh 1 s 内完成 ClaimAccelerometer（本 boot 第二次、非探针），全部远程判据绿；锁屏待人工解锁看旋转。**
