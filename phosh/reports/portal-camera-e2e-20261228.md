# Droidloom 74 相机授权、枚举与撤销（TB322FC，2026-12-28）

**0 → 2 → 0 → 2 → 2 台**（原版、启用、撤销、重装、只重启 Droidloom）。正式桌面 3 次带相机启动均为 **1 次 AccessCamera、1 次 OpenPipeWireRemote、0 次 AccessDialog**；每次 Android 都读到 Back、Front 各 1 台。当前保留启用，系统 broker、桌面授权及门户路由没有替换。[正式窗口逐次读回](../../droidloom/reports/artifacts/camera-rate-20261228/deploy-table.txt) · [最后一次独立查询](../../droidloom/reports/artifacts/camera-rate-20261228/final/baseline.txt) · [CLI、撤销及离线复跑](../../droidloom/reports/droidloom-74-camera-20261228.md)

## 两个问题分开判

1. **授权**：[前次用户面复核](../../droidloom/reports/droidloom-74-userland-review-20261228.md)实抓的 3 秒 UnknownMethod 重试成立；[Phosh guard 分析](portal-access-unknownmethod-rootcause-20261228.md)指向未关闭 prompt。但此前查 camera 表不能证明没有授权。[XDP 1.22.1 源码读数](artifacts/portal-camera-e2e-20261228/source-check.txt)显示实际是表 `devices`、键 `camera`。[四个隔离窗口的共同基线](artifacts/portal-camera-e2e-20261228/isolated-4/baseline.txt)在本轮测试前就有 `a{sas}v 1 "" 1 "yes" y 0`，当前没有悬挂的用户请求。何时写入未证实。空 app ID 由多种桌面程序共用，**不等于 Droidloom 专属**。只读现有条目，不写、不删，也不批量授予 Android 应用权限。
2. **枚举**：即使 Camera portal 已返回成功，原版 74 在同一台设备上仍为 0。两路 libcamera 源共 **192 + 172 = 364** 条格式，均无 framerate，原版解析器丢弃全部。缺省协商值让两路出现；再补读绑定节点的 location 才能区分前后。没有测试真实画面、帧率或拍照。

## 隔离对照（先于正式部署）

主机 [QEMU J1–J4](artifacts/portal-camera-e2e-20261228/qemu-serial-assert.txt) 与 [镜像核对](artifacts/portal-camera-e2e-20261228/qemu-input.txt)只覆盖启动；图形会话、摄像头和 Android 枚举需上机。首次 inspect 返回 1、窗口退出 2，屏态和临时件正常清理，不计为成功样本。以下见[逐行证据及原日志哈希](artifacts/portal-camera-e2e-20261228/isolated-table.txt)。

[主机窗口](../shell/scripts/portal-camera-window.sh)持设备锁，由[设备脚本](../shell/scripts/portal-camera-device.sh)在私有会话总线和临时 XDG 目录启动真实 XDP、GTK、PermissionStore。仅为本次 broker 加运行时 drop-in；安装并 cmp [方案 A](../shell/patches/portal-access-guard-20261228/phosh-portals.conf)（7c114d19…），不替换桌面后端，B 未部署。每次先读回屏保 false、DPMS On、悬挂请求 0，检测 adb 消失后重启，校验 boot_completed=1 和 droidloomctl Android is ready。

| 窗口 | 操作 | 结果 |
|---|---|---|
| isolated-1 | 单独唤起 GTK 校准框，cell 停止 | 3 次返回 0。用户点击的是校准框，不计作真实 Droidloom 的首次授权 |
| isolated-2 | 私有空库 CLI 预置与桌面相同的 yes；原版 74 | Response=0、打开 PipeWire remote，Android 仍为 0 |
| isolated-3 | 同上，只补缺帧率 | 2 台，Android 两条均为 Front，方向错误 |
| isolated-4 | 同上，再补 node info | 2 台，Back/Front；临时配置与私有库撤销后 0 台 |

按用户追加的“一次部署、CLI 免弹框”要求，**不再要求真实首授弹框点击**。只有隔离库设置过权限。三次 CLI 对照都捕获 droidloom1 的 Response=0；没有 AccessDialog 或 UnknownMethod。每轮退出时私有服务、目录和 drop-in 均清除，校验桌面授权库、路由、配置及总线 owner 与原快照相同；[屏态读回](artifacts/portal-camera-e2e-20261228/isolated-4/restore/screen-teardown.txt)。这不是 Phosh 首授路径的修复验证。

## 正式桌面

持锁检查 Android Home、无活跃相机客户端，使用真实用户总线；只在用户家目录放置配置、broker、启动器和 systemd drop-in。3 次相机启动各采集 18 秒指定 D-Bus 方法头，无对话框、无重试，日志过滤相机错误为 0；两次重复执行同状态操作均未重启。单独重启前后 PID 3151186 → 3154740，文件逐项相同。正式启用/撤销/重装/重启 4 次均通过双绿、系统及用户失败单元 0/0、临时件清理和[熄屏断言](../../droidloom/reports/artifacts/camera-rate-20261228/restart/restore/screen-teardown-camera.txt)。Linux boot_id 全程 `d7658960-3b5c-4985-b248-4c4c5b516419`，未做整机冷启动。
