# #767 phosh 在 `iio-sensor-proxy` 重启后**永不重新 claim** 加速度计（客户端侧缺重连 + 属性竞态 + 缓存失效）

- **日期**：2026-11-28（现场症状：状态栏方向 auto 档位消失、只剩纵向/横向；自动旋转整体失效）
- **定位**：`phosh 0.46.0-3+deb13u1`、`iio-sensor-proxy 3.9`（本机已打 claim 延迟补丁）
- **状态**：**已修并上机验证**（`phosh +elden3`，见「处置」；判据 = 只重启代理、不重启会话，2 s 内重新 claim）

## 三层缺陷（都实测，不是推断）

- **①** **只监听两个属性**：`PhoshRotationManager`（`src/rotation-manager.c` 的 `constructed`）只连
   `notify::has-accelerometer` 与 `notify::accelerometer-orientation` ⇒ 代理重启而这两值不变时没有回调，
  `self->claimed` 仍是 `TRUE` ⇒ 会话内不再 claim。
- **②** **属性竞态**：新代理实例先拿 bus name、**后**完成 discovery ⇒ 名字出现那一刻读
  `HasAccelerometer` 还是 `false`（journal：`Found no accelerometer` → `Setting mode: 0` →
  `Claiming accelerometer: 0`）。**只补一层「name owner 变了就重新 claim」不够**，必须在窗口内重试。
- **③** **`GDBusProxy` 属性缓存不会自己刷新**（本轮新证，原先的「notify 收不到」结论已推翻）：
  name owner 变化时 `GDBusProxy` 把已缓存属性**清空**，只靠后续 `PropertiesChanged` 重新填充；而
  `iio-sensor-proxy` 重启后**不会重发** `HasAccelerometer`（只有传感器才会有变化信号）⇒ 生成代码的
  getter 在会话余下时间恒返回 `false`。对照实验（PyGObject，`Gio.DBusProxy.new_for_bus_sync` `Flags.NONE`）：
  重启后 `g-properties-changed` 只带一次「清空」，随后 `get_cached_property('HasAccelerometer')`
  **恒为 `None`**，而同刻新建连接的 `Properties.GetAll` 返回 `true`。
  ⇒ 判定必须用**显式 `Properties.Get`**（绕开缓存），不能读生成 getter。

## 更正（2026-11-28 21:0x 实证）

早前记的「phosh 内 `notify::g-name-owner` 回调一次都没被调用」**是错的**：装 `0001` 后 journal 明确有
`Sensor proxy name owner changed: none` / `:1.2789` 两条 ⇒ notify **会**触发，失效点是 ②+③。
`g_bus_watch_name` 仍然更直接（与 `PhoshSensorProxyManager` 的 GDBusProxy 生命周期解耦），0002 沿用它，
但修法核心是「名字出现后窗口内重试 + 显式 Properties.Get」。

## 判据

```sh
# phosh 侧决策（需要 G_MESSAGES_DEBUG=phosh-rotation-manager，本机 /etc/profile.d/99-phosh-debug.sh 已配）
sudo journalctl -b _PID=$(pgrep -x phosh) | grep -E "Sensor proxy .* (appeared|vanished)|Claim retry|Claiming accelerometer|Claimed accelerometer"
sudo journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer   # 记基线 N
sudo systemctl restart iio-sensor-proxy; sleep 60
sudo journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer   # 期望 ≥ N+1 且 phosh PID 未变
```

注意：`AccelerometerOrientation` / `AccelerometerTilt` 在**平放**时本来就是 `'undefined'`（face-up 不折算成
四个 orientation），不能拿它当「是否 claim 成功」的判据；用 `ClaimAccelerometer` 计数 + `Accel sent by driver` 出流。

## 处置

- **临时（无补丁时）**：只能重启会话（`systemctl restart greetd`）。运行时三条自愈（点快捷设置旋转图标 /
  `orientation-lock` 翻转 / 强制 `true→false`）**实测全部无效**（③ 缓存不刷新，任何「读属性再动作」的路径都读不到 `true`）。
- **根治补丁（已上位）**：`patches-userland/phosh-reclaim-20261128/0002-*.patch` + 可装件
  `phosh_0.46.0-3+deb13u1+elden3_arm64.deb`（只换 `/usr/libexec/phosh`；装/回滚 =
  `scripts/deploy-phosh-reclaim.sh`，divert + `apt-mark hold` 双层钉住）。
  0002 = `g_bus_watch_name` 监听总线名 + 名字出现后 1 s×5 次重试 + 每次用显式 `Properties.Get` 读
  `HasAccelerometer`（绕开 ③ 的缓存）⇒ 实测 `restart iio-sensor-proxy` 后 **2 s** 内 `claim=15→16`、phosh PID 不变。
- 同族缺口仍在：`ambient`/`proximity` 也共享这条 `PhoshSensorProxyManager`，代理重启后它们的缓存同样作废，
  只是 `LightLevel`/`ProximityNear` 会持续变化 ⇒ 靠新的 `PropertiesChanged` 自愈；`mode=OFF` 这类「不变属性」
  才致命。上游真修法应是**name owner 变化时重建 `PhoshSensorProxyManager`**（`shell.c` 单点创建，4 个消费者共享），
  本轮为避免改 shell 生命周期先用消费者侧重试落地。
- 关联：`#764`（代理侧 claim 竞态，同一族问题的另一半）；部署/迭代记录 = `archive/20261219-reports-old/sensors-t52-deploy-20261128.md` §6、`archive/20261219-reports-old/phosh-reclaim-patch-20261128.md` §9–§11。
