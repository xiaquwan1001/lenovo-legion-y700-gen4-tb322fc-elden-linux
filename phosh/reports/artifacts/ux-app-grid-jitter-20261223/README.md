# ux-app-grid-jitter-20261223 原始采样

设备：elden（TB322FC），phosh 0.59.0，phoc 0.59.0，DSI-1 1904x3040@165Hz Transform 270 Scale 3.2。
采样：tracefs `drm/drm_vblank_event`（165 Hz 基准间隔 6.06 ms），在 app grid overview 里注入同一条首滑
`uinput-touch swipe 304 1600 1104 1600 15`（= device-ctl 逻辑坐标 500,500→500,250，300 ms），
每轮 trace 窗口约 1.3 s 含滑动+惯性；解析连续事件时间戳间隔。

## 对照结果

| 轮次 | 二进制 | events | span ms | median ms | max gap ms | gaps>25ms |
|---|---|---:|---:|---:|---:|---|
| 基线#0（原会话首滑） | Debian phosh 0.59.0-1+b1 | 161 | 1303 | 6.1 | 97.0 | 4（42.4/66.7/97.0/36.4） |
| 基线#1（重启 greetd 后，trace-base-1） | 同上 | 178 | 2054.6 | 6.1 | 406.1* | 4（303.0/60.6/72.7/406.1*） |
| 基线#2（重启 greetd 后，trace-baseb-1） | 同上 | 180 | 1369.7 | 6.1 | 90.9 | 3（30.3/30.3/90.9） |
| 组合补丁#1（trace-fix-1） | 0.59.0 + !2007 + #607/!2022 | 198 | 1315.2 | 6.1 | 30.3 | 1（30.3） |
| 组合补丁#2（trace-fixx-1） | 同上 | 191 | 1297.0 | 6.1 | 30.3 | 1（30.3） |

\* 基线#1 的 303/406 ms 间隙含 uinput 建设备等待与惯性结束后尾事件，不计作纯动画段；即便如此，
基线两轮首滑内的 60–97 ms 卡顿（<25 fps）与组合补丁两轮仅剩一次 30.3 ms（~33 fps）对比明确。
基线#2 为同方法干净重启会话读数，max 90.9 ms；组合补丁两轮 max 均 30.3 ms，收敛一致。

## 复现/验证命令（主机侧）

- 构建：`sudo -n /usr/local/sbin/elden-chroot-build /tmp/phosh-059-fix --name phosh-059-fix --subprojects-from /opt/elden/arm64-sid/build-phosh-src0580/phosh -- -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled`（0.59.0 tarball + 两枚 patch；`strings` 含 `phosh-btn-preloaded-icon`）
- 二进制：`device/out/phosh-059-jitter-ab/phosh-0.59.0-bothfixes`（sha256 `fd6806bd6db66178beed54c5be8555a084029d1515993b199fd1f8f5880cf3c2`）
- 基线原件：`device/out/phosh059-sid-debs/` 的 `phosh_0.59.0-1+b1_arm64.deb`（`/usr/libexec/phosh` sha256 `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`）
- 实验后设备已恢复发行版原件（无 divert/hold），设备现 `sha256sum /usr/libexec/phosh` = `8f6dc44b...`。
