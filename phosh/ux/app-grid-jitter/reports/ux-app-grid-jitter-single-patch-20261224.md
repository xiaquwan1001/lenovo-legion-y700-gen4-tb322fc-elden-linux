# App 网格首滑抖动：单枚补丁隔离与复核（2026-12-24）

> 性质：**设备侧 A/B 实测（n=3/臂）**。目标是在同一台 elden 上分别只装 `!2007`、只装 `#607/!2022`，按 2026-12-23 报告的 vblank 口径复测首滑，并验证测后恢复原版 phosh。
> 状态：**单枚贡献部分证实；最终因果未定（n=3，含输入注入自身抖动风险）；人眼/录屏观感未证实**。不写「已修复」。

## 1. 输入与对照件

- 旧报告：`phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-20261223.md`（组合包两轮：max gap 90.9–97.0 ms → 30.3 ms，gaps>25 ms 3–4 → 1；单枚未隔离）。
- 补丁备料：`phosh/ux/app-grid-jitter/patches/ux-app-grid-jitter-20261223/`
  - `0001-app-grid-removing-overshoot.patch` = `0c31539a`（MR !2007，去 overshoot CSS）
  - `0002-app-grid-button-no-sync-icon-load.patch` = `c7d8f097`（#607 / MR !2022，图标 idle 预加载）
- 源树与构建（0.59.0 tarball `/tmp/phosh-059-base`，分别只打一枚到独立副本；test hunk 对 0.59.0 有偏移，构建 `-Dtests=false`，测试文件已还原为基线；`src/app-grid-button.c` / `src/stylesheet/common.css` 与组合树逐字节一致）：
  - `/tmp/phosh-059-2007only`：仅 `src/stylesheet/common.css` 改动
  - `/tmp/phosh-059-607only`：仅 `src/app-grid-button.c` 改动
  - 构建命令（两棵各跑一次，均 `RESULT: PASS`，718 目标）：
    ```
    sudo -n /usr/local/sbin/elden-chroot-build /tmp/phosh-059-2007only --name phosh-059-2007only \
      --subprojects-from /opt/elden/arm64-sid/build-phosh-src0580/phosh -- \
      -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled
    sudo -n /usr/local/sbin/elden-chroot-build /tmp/phosh-059-607only --name phosh-059-607only \
      --subprojects-from /opt/elden/arm64-sid/build-phosh-src0580/phosh -- <同上参数>
    ```
- 产物（`device/out/phosh-059-jitter-ab/`，未纳管）：
  | 件 | sha256 | 大小 | `strings \| grep -c phosh-btn-preloaded-icon` |
  |---|---|---:|---:|
  | `phosh-0.59.0-orig`（设备原件，`get` 备份） | `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e` | 2365464 | 0 |
  | `phosh-0.59.0-2007only` | `4d83c16d50e20f8bfe9b335f3a321b45c90769dedfe4d113ef568f30d05b128e` | 10843072 | 0 |
  | `phosh-0.59.0-607only` | `be751c9f541c1400ef90f576cdb03b88276e7ce4f29b7c469ba8fa83e9545559` | 10851976 | 1 |
  | `phosh-0.59.0-bothfixes`（复用 12-23 组合件） | `fd6806bd6db66178beed54c5be8555a084029d1515993b199fd1f8f5880cf3c2` | 10851976 | 1 |

## 2. 方法（沿用 12-23 口径，附两处必需补丁式说明）

- 设备/环境：elden TB322FC，Linux 槽，生产内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；phosh `0.59.0-1+b1`、phoc `0.59.0-1`；DSI-1 `1904x3040@165Hz` Transform 270 Scale `3.199219`。
- 每轮（全部经 `device/scripts/device-lock.sh -w 7200` 串行）：
  1. `device-ctl put <候选件> /usr/libexec/phosh --mode 755` 并核对设备 sha256 = 本地 sha256；
  2. `loginctl terminate-user xuqianhui1001`（**新增**：连续多轮 `systemctl restart greetd` 会残留 `gnome-session-init-worker` 导致新会话卡住不拉起 phosh，观测到 2 次；先终止用户会话再重启 greetd 后稳定）→ `systemctl restart greetd`；
  3. 等 `phoc=1 && phosh=1` 连续 3 s；上滑解锁（`device-ctl swipe 475 520 475 150 300`）；等桌面窗口 `Bettbox` 连续 2 s 后静置 3 s（确认 shell 已加载完成而非启动 spinner）；
  4. `device-ctl key 125`（Super 进 overview app grid），等 2.5 s，`device-ctl grab` 存 before；静置 1 s；
  5. 单条远端命令开 `drm/drm_vblank_event` 并按原动作注入首滑：
     ```
     cd /sys/kernel/tracing
     echo 0 > tracing_on; echo 1 > events/drm/drm_vblank_event/enable; echo > trace
     VS_W=1904 VS_H=3040 uinput-touch swipe 304 1600 1104 1600 15 >/dev/null 2>&1 &
     sleep 0.45; echo 1 > tracing_on; sleep 1.35; echo 0 > tracing_on; wait; cat trace
     ```
     （与原报告同一原生坐标/步数 = 逻辑 `500,500 → 500,250`、300 ms、15 步；**注明**：背景启动 uinput-touch 再 0.45 s 起 trace，是为了避开 uinput `UI_DEV_CREATE` 的 400 ms 固定等待空隙，使 trace 从动作起点覆盖约 1.35 s；原报告是 trace 与 uinput 同起、窗口约 1.3 s，读数口径仍为 `drm_vblank_event crtc=0` 事件间隔 max gap 与 gaps>25 ms。）
  6. `device-ctl grab` 存 after；滑后截屏与滑前截屏采样像素差 11.2%–13.3%（12/12 轮），确认网格确实滚动而非注入空转。
- 排除：早期 7 轮批量运行中出现过的启动 spinner / Super 过早（未到 app grid）轮次全部作废并删除，不参与统计；下文 12 轮为完成上述就绪判定后的干净数据。每臂 n=3。
- 解析：事件用 `time=`（ns）；间隔 = 相邻事件差；`median` 基准 6.06 ms。

## 3. 读数（每臂 3 轮，原始 trace 在证据目录）

| 臂/轮 | events | span ms | median ms | max gap ms | gaps>25 ms（毫秒值） |
|---|---:|---:|---:|---:|---|
| 基线#1 | 139 | 1339.4 | 6.06 | 363.6 | 4（54.5/66.7/30.3/363.6） |
| 基线#2 | 132 | 963.6 | 6.06 | 66.7 | 2（60.6/66.7） |
| 基线#3 | 159 | 1339.4 | 6.06 | 242.4 | 3（42.4/36.4/242.4） |
| !2007#1 | 151 | 963.6 | 6.06 | 18.2 | 0（—） |
| !2007#2 | 143 | 975.8 | 6.06 | 90.9 | 1（90.9 @ ~412 ms） |
| !2007#3 | 165 | 1127.3 | 6.06 | 84.8 | 1（84.8 @ ~418 ms） |
| #607#1 | 175 | 1345.5 | 6.06 | 187.9 | 2（30.3/187.9 @ ~964 ms） |
| #607#2 | 154 | 963.6 | 6.06 | 24.2 | 0（—） |
| #607#3 | 155 | 969.7 | 6.06 | 24.2 | 0（—） |
| 组合#1 | 148 | 969.7 | 6.06 | 36.4 | 2（36.4 @ ~103/30.3 @ ~394） |
| 组合#2 | 161 | 1024.2 | 6.06 | 24.2 | 0（—） |
| 组合#3 | 155 | 969.7 | 6.06 | 18.2 | 0（—） |

汇总：

| 臂 | max gap 中位数（范围） | gaps>25 次数 | 尾部（~964–970 ms）>25 尖峰 |
|---|---|---|---|
| 基线 | 242.4（66.7–363.6） | 4/2/3 | 2/3 轮（363.6、242.4） |
| 仅 !2007 | 84.8（18.2–90.9） | 0/1/1 | 0/3 轮 |
| 仅 #607/!2022 | 24.2（24.2–187.9） | 2/0/0 | 1/3 轮（187.9） |
| 组合 | 24.2（18.2–36.4） | 2/0/0 | 0/3 轮 |

## 4. 判定（严格区分证实与未证实）

- **基线与组合复现旧结论方向**：基线与原报告一样出现 60–97 ms 级卡顿，且 2/3 轮在 ~964–970 ms 处有 242–364 ms 尾部大间隙（原报告基线#1 亦为 406.1 ms @ 976 ms，基线#2 为 90.9 ms @ 970 ms）；组合 3/3 轮 max ≤36.4 ms、2/3 轮 gaps>25 为 0。
- **单枚贡献（部分证实，方向一致）**：
  - **!2007（去 overshoot CSS）**：3/3 轮消除 ~964–970 ms 尾部大间隙（0/3 出现 >25 ms 尾部尖峰；基线为 2/3）；但在 ~412–418 ms 处仍有 2/3 轮 84.8–90.9 ms 尖峰。支持「!2007 主要削掉尾部/overshoot 渲染开销」。
  - **#607/!2022（图标 idle 预加载）**：2/3 轮完全无 gaps>25（max 24.2 ms），仅 #607#1 残留 30.3 ms（~394 ms）+ 187.9 ms（~964 ms）尾部尖峰。支持「#607 主要削掉滑动中段卡顿，但单枚时尾部尖峰仍可出现（1/3）」。
  - **没有任一单枚在 3/3 轮都达到组合的干净度**；组合的稳健收敛来自两枚共同作用（!2007 管尾部、#607 管中段），与机制假设一致。
- **未证实 / 残余风险**：
  1. **n=3/臂**，变异大（同一臂 max gap 可从 18.2 到 90.9 ms），不能做统计定因；只能写「部分证实」。
  2. ~412–418 ms 的尖峰紧邻 `uinput-touch` 抬指后固定 `usleep(120 ms)` + 销毁虚拟设备时刻（触控 300 ms + 120 ms ≈ 420 ms），**可能混入输入注入自身抖动**；因此 !2007#2/#3 的 84–91 ms 尖峰不能全归给图标加载，需更长距离滚动/不同注入器或内核侧 trace 复核。
  3. **人眼/录屏复核未证实**：设备上无 `wf-recorder`/`kooha`，未找到可直接启用的 Wayland 录屏链路；本轮仅有滑前/滑后截图（像素差 11–13% 证明确实滚动）与 DRM vblank 时序，**实际观感抖动/是否「不抽搐」未证实，需人眼确认**。
  4. 本轮 trace 起点改为动作起点（避开 uinput 400 ms 建设备空隙），span 为动作自然结束（0.96–1.35 s）；与原报告「窗口固定约 1.3 s」的差异只影响窗口尾部是否含静止段，max gap / gaps>25 口径一致，但跨报告比较仍需注意。

## 5. 测后恢复与最终状态（已实测）

- 恢复动作：`device-ctl put device/out/phosh-059-jitter-ab/phosh-0.59.0-orig /usr/libexec/phosh --mode 755`；`loginctl terminate-user xuqianhui1001` + `systemctl restart greetd`，等 `phoc=1/phosh=1`（82 s）。
- 最终核对（2026-12-24 17:30 左右，经 device-lock）：
  - `/usr/libexec/phosh` sha256 = `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`，大小 2365464
  - `dpkg-query -W phosh` = `phosh 0.59.0-1+b1`；`dpkg-query -W phoc` = `phoc 0.59.0-1`
  - `dpkg-divert --list | grep -c phosh` = `0`；`apt-mark showhold` 仍为原有 `iio-sensor-proxy,libssc-bin,libssc2`（无 phosh）
  - `strings /usr/libexec/phosh | grep -c phosh-btn-preloaded-icon` = `0`
  - 运行中进程 `/proc/181413/exe` sha256 同 `8f6dc44b…b6a69e`（phosh=1，phoc=1）
- 全过程未写分区/GPT/boot/固件；未使用旧读数宣称 PASS。

## 6. 证据指针与复现命令

- 原始采样：`phosh/reports/artifacts/ux-app-grid-jitter-single-patch-20261224/trace-{base,p2007,p607,both}-{1,2,3}.txt`（12 份，sysfs trace 原文）。
- 截屏：`device/out/phosh-059-jitter-single-patch-20261224/{arm}-{1,2,3}-{unlocked,before,after}.png`（未纳管）。
- 对照件：`device/out/phosh-059-jitter-ab/phosh-0.59.0-{orig,2007only,607only,bothfixes}`（未纳管）。
- 解析命令（等价）：
  ```
  python3 - <<'EOF'
  import re,statistics
  ts=[]
  for line in open('trace.txt'):
      m=re.search(r'drm_vblank_event: crtc=0, seq=(\d+), time=(\d+)', line)
      if m: ts.append(int(m.group(2))/1e9)
  gaps=[(b-a)*1000 for a,b in zip(ts,ts[1:])]
  big=[round(g,1) for g in gaps if g>25]
  print(len(ts), round(statistics.median(gaps),2), round(max(gaps),1), len(big), big)
  EOF
  ```
- 构建/轮次命令见 §1、§2；设备访问全部经 `device-lock.sh -w 7200` 或 `device-ctl`，未裸 ssh。
- 说明：§5 恢复核对（sha/dpkg-divert/hold/进程 exe）当时取自 `device-ctl` 输出，未单独落盘为文件；原始 trace 12 份已入库，复核恢复态可复跑同一 `device-ctl` 断言。
