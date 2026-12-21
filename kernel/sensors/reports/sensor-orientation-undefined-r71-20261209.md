# `AccelerometerOrientation="undefined"` 只读定因（r71 lane，2026-12-09）

> **已被实测推翻的前提（2026-12-09 21:1x，用户实测）：不计锁屏密码、直接解锁后物理横置，自动旋转已生效。**
> 所以原文的前提「orientation=`undefined` ⇒ 自动旋转不会工作」**不成立**。`undefined` 是「设备自本次
> iio-sensor-proxy 启动以来从未倾斜过 35°」时的**正常初始化值**，不是驱动/udev 缺口，也不是 phosh 读错。
> 本报告据此重构为：① phosh 为何在 `undefined` 下也能转；② `undefined` 何时出现、何时出值；③ 要不要修。
>
> 设备面全程只读：`bash scripts/device-lock.sh -w 60 …`（4 次取锁，均 `[lock] acquired`），只跑
> `dpkg -l` / `busctl get-property` / `journalctl` / `cat udev rules` / `udevadm info -q property` / `strings` / `date`；
> 未 restart/start/stop 任何服务、未改 udev、未重启会话、未跑 `monitor-sensor`、未碰 hexagonrpcd、零写盘。

## 0. 判词（一页）

| 问 | 答 | 关键证据 |
|---|---|---|
| ① phosh 0.59 读什么？ | **只读 `AccelerometerOrientation`**，全文件不读 Tilt、不回退角度、无定时器；`undefined` 时 `return FALSE`（**保留当前 transform**，屏不转但也不乱） | 上游 v0.59.0 `src/rotation-manager.c:123`（唯一取值点）、`:136-137`（undefined→return FALSE）；`grep -c tilt` 全文件 = **0** |
| ② ssc 路径有没有这属性？ | **有**。orientation 由 **driver-agnostic** 的 `accel_changed_func` 计算，ssc 与 iio-buffer 走同一个 callback；`drv-ssc-accel.c` 里没有 orient 代码是**分层分工**（驱动只出数），不是缺失 | 3.9 `src/iio-sensor-proxy.c:848`（accel_changed_func）、`:862`（orientation_calc 调用）、`:982`（DRIVER_TYPE_ACCEL→accel_changed_func）、`:217-220`（accel 类型必带 ORIENTATION 属性）；3.9 `src/drv-ssc-accel.c` `grep -i orient` = **0 命中**（原始件 4253 B） |
| ③ `undefined` 何时出现？ | 当 `|portrait_rotation|` 与 `|landscape_rotation|` **都 <35°**（即平放/未倾斜）时 `orientation_calc()` 直接 `return prev`；prev 初值 = `ORIENTATION_UNDEFINED`。设备一倾斜就立刻出四向值 | 3.9 `src/orientation.c:86`（THRESHOLD_PORTRAIT=35）、`:146-147`（`return prev`）；`iio-sensor-proxy.c:259`/`:1169`（prev 复位 undefined）。现场实测：20:57:28-32 `Emitted orientation changed: undefined→left-up→normal→left-up` |
| **要不要修** | **不修。仅属性面语义缺陷，低优先。** 上游 API 根本没有「flat/平放」这个状态，phosh 侧「undefined = 保持现状」是有意设计；功能面已由用户实测确认正常 ⇒ 不出改造方案、不动 udev/不重编/不重启服务 | 见 §1–§3 |

## 1. 问①：phosh v0.59.0 的 rotation-manager 到底读什么

上游 `Phosh/phosh` tag `v0.59.0` `src/rotation-manager.c`（761 行）：

| 行 | 内容 | 意义 |
|---|---|---|
| `112-145` | `match_orientation()` | 唯一的「按传感器摆屏」函数 |
| `117` | `if (self->orientation_locked \|\| !self->claimed \|\| self->mode == PHOSH_ROTATION_MANAGER_MODE_OFF) return FALSE;` | 前置条件：解锁 + 已 claim + 非 OFF |
| **`123-124`** | `orient = phosh_dbus_sensor_proxy_get_accelerometer_orientation (…)` | **唯一数据源 = `AccelerometerOrientation`（读 GDBusProxy 缓存）** |
| `126-138` | 映射表：`normal`→NORMAL、`right-up`→270、`bottom-up`→180、`left-up`→90 | 只有这 4 个能触发旋转 |
| **`136-137`** | `else if (!g_strcmp0 ("undefined", orient)) return FALSE; /* just leave as is */` | **`undefined` = 保持现状**，不是错误路径 |
| `224-236` | `on_has_accelerometer_changed()` → `mode = has_accel ? SENSOR : OFF` | claim 的前提 |
| `682` | `set_mode()` 读**缓存**的 `has_accelerometer` | r71 已登记的竞态面（#767） |

- **`grep -c 'tilt' -i src/rotation-manager.c` = 0**：phosh 完全不看 `AccelerometerTilt`，也**没有**任何
  「orientation 超时→回退 tilt」逻辑（`reports/h15-phosh-rotation-mr-scope-20261207.md:23` 已登记自己是
  「claim + orientation 变化 + 自管 dwell 计时器」的 MR 方向，主线件里没有）。
- 因此「`undefined` 下仍能转」的机制**不是回退**，而是：**只要设备真的被倾斜，iio-sensor-proxy 就把
  orientation 算成四向值并发 PropertiesChanged，phosh 收到后照表转**；平放阶段保持上一次 transform 不动。

我方 reclaim 补丁（`patches-userland/phosh-reclaim-20261128/0001,0002,0003`）**都不碰 orientation**：

| 补丁 | 改了什么 | 碰 orientation？ |
|---|---|---|
| 0001 | 监听 `notify::g-name-owner`，重置 `claimed` 并重 claim | 否（`grep orientation` 无改动行） |
| 0002 | 换 `g_bus_watch_name` + `get_has_accelerometer_direct()` 直读 + 1 s×5 重试 | 否（仅注释提到该 property 名） |
| 0003 | `set_mode()` 在 `MODE_SENSOR && !has_accel` 时改用直读 | 否（`grep -n orientation 0003*.patch` = 0 命中） |

⇒ 三补丁的作用是「代理重启/启动竞态后仍能 claim」，与 `undefined` 无关，也不被 `undefined` 影响
（`match_orientation` 在 `undefined` 时仅 `return`，claim 状态不受影响）。

## 2. 问②：ssc 路径到底算不算 `AccelerometerOrientation`

**算。orientation 不在驱动里，而在 proxy 核心里，对所有 accel 驱动一视同仁。**

```
驱动只负责出 (x,y,z,+scale)                proxy 核心统一算 orientation/tilt
drv-ssc-accel.c  measurement_cb (:52)  ─┐
drv-iio-buffer-accel.c process_scan      ├→ accel_changed_func (iio-sensor-proxy.c:848)
drv-iio-poll-accel / drv-input-accel    ─┘     ├ orientation_calc()  → :862
                                               └ tilt_calc()         → :1077 附近
```

证据：
1. `iio-sensor-proxy.c:982` `driver_type_to_callback_func()`：`case DRIVER_TYPE_ACCEL: return accel_changed_func;`
   ——**按类型分派，与具体驱动无关**；`driver_open()` 在 `:961`/`:1498` 用它给所有 accel 驱动挂同一 callback。
2. `iio-sensor-proxy.c:217-220` `mask_for_sensor_type()`：`DRIVER_TYPE_ACCEL` 必然带
   `PROP_HAS_ACCELEROMETER | PROP_ACCELEROMETER_ORIENTATION | PROP_ACCELEROMETER_TILT`
   ⇒ **只要有 accel 驱动，属性一定导出**（`:265` 无条件把它塞进 PropertiesChanged；`:614` 处理 Get）。
3. `drv-ssc-accel.c`（3.9 原始件，4253 B）`grep -i orient` **0 命中**：ssc 只做 discover/open/set_polling/close，
   `SensorDriver ssc_accel`（`:145`）里没有 orientation 钩子 —— 这是**上游的分层设计**，不是 ssc 专属缺失。
   （`SensorDriver` 结构本就没有 orientation 回调：`drivers.h` 只有 discover/open/set_polling/close。）

**`undefined` 的产生条件（算术实证）**，`orientation.c:86` 阈值 35°、`:146-147` 双轴都未过阈值即 `return prev`：

| 实测读数 `(x,y,z)`（scale=1.0） | `SCALE()` 后 (×256/9.81) | portrait_rotation | landscape_rotation | `orientation_calc` 结果 |
|---|---|---|---|---|
| **(1, 0, 9)** ← 本机 20:56:49 / 20:58:17 日志原值（平放） | (26, 0, 234) | **6°** | **0°** | 双轴 <35° ⇒ **return prev**（本次启动 prev=undefined） |
| (6, 0, 7)（约 40° 竖抬） | (156, 0, 182) | 41° | 0° | `left-up`（x>0） |
| (9, 0, 0)（竖持） | (234, 0, 0) | 90° | 0° | `left-up` |
| (0, −9, 0)（原生竖屏正向） | (0, −234, 0) | 0° | −90° | `normal` |
| (0, 9, 0)（倒置竖持） | (0, 234, 0) | 0° | 90° | `bottom-up` |

对照现场日志：同一批读数 `1, 0, 9` 下 `AccelerometerTilt` = `face-up`
（`tilt_calc` 用 `atan2(z, hypot(x,y))` = 83.6°，落在 `THRESHOLD_FACE_DOWN=70…TILT_MAX=90`）——
**tilt=face-up 本身就是「平放」的判据**，与 orientation=undefined 完全自洽。

附带（不影响结论，但标定时要记住）：`AccelReadings` 字段是 `int`（`drivers.h:34-38`），
libssc 给的是 `gfloat`（`drv-ssc-accel.c:52`），赋值即截断 ⇒ 原始值有 ~1 m/s² ≈ 6° 量化；
`(6,0,7)` 这类临界姿态会因此抖，但 35° 判据下不会误判「平放 ⇒ 四向」。

## 3. 问③：12-02 的 `normal` 是什么条件下读到的？今天为何是 `undefined`

| 项 | 12-02（`archive/20261219-reports-old/triage-20261202.md` §2） | 今天（r71 只读复读，2026-12-09 20:56–20:58） |
|---|---|---|
| `busctl … AccelerometerOrientation` | **`s "normal"`**（同刻 `AccelerometerTilt="face-up"`、`HasAccelerometer=true`） | 20:56:49 首读 `s "undefined"`；**20:58:17 `s "left-up"`** |
| 当时的姿态 | **报告未记录**（缺证据） | 平放（accel 恒 `1,0,9`，tilt=face-up） |
| 包 | 11-26 起 `iio-sensor-proxy 3.9-1`（ssc 后端编译在内，`sensor-ssc-deploy-20261126.md:17`） | **`iio-sensor-proxy 3.9-3elden`（`hi`）** + `libssc2 0.4.4-2.1`（`dpkg -l`） |
| udev | `IIO_SENSOR_PROXY_TYPE` 含 `ssc-accel`（同 11-26 记录） | 读回 `ssc-light ssc-compass ssc-accel ssc-proximity ssc-light ssc-compass` |
| `ACCEL_MOUNT_MATRIX` | 11-28 终值 | 读回 `-1, 0, 0; 0, 1, 0; 0, 0, -1`（同值） |
| driver 实例 | — | journal 唯一：`Found SSC accelerometer at /sys/devices/virtual/misc/fastrpc-adsp`（无第二个 accel 驱动，故不存在「换了 driver」） |
| 本次启动 claim | 14:27:37 `Handling driver refcounting method 'ClaimAccelerometer'`（phosh 已 claim） | 19:47:29（r71 探针）与 20:50:25 各一次 `ClaimAccelerometer` |

**判定（推断，但被同批日志强支持）**：orientation 是**「保留值」**——
平放时 `orientation_calc` 只能 `return prev`（`orientation.c:146-147`），所以
**平放读到 `normal` 的唯一可能是此前已发生过一次横置**（`prev` 被设成 normal 后一直保留）。
今天读到 `undefined` 的唯一可能是 **本 boot 的 iio-sensor-proxy（19:00:11 起）在读数之前从未见过 ≥35° 倾斜**
（`prev` 初值 undefined，`iio-sensor-proxy.c:259`/`:1169`）。今天 20:57:28 一倾斜就立刻翻：
`undefined → left-up → normal → left-up`，20:58:17 再平放则**停在 `left-up`**（值不变、accel 仍 `1,0,9`）。

⇒ 「当年谁算的 orientation」= **同一个 `accel_changed_func` + `orientation_calc`**，与包版本/udev/driver 都无关；
「现在为何换了」= **不是换实现，是换历史**：proxy 重启把 `prev` 复位成 undefined，而设备此后一直平放。
这条也解释了为什么 r71 早前把它写成「SSC 驱动链不供 orientation 属性」
（`reports/phosh-reclaim-reinstall-r71-20261209.md:114`）——那句话**是错的**，本报告更正。

## 4. 只读验证配方（含阴性对照；无需改任何东西）

目的：证明 `undefined ⇔ 平放且本启动未倾斜`，且功能不受影响。全部命令只读（`busctl get-property` 不发 claim）。

```sh
# P1 基准（平放，设备别动）
busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy \
        AccelerometerOrientation AccelerometerTilt
# 预期：s "undefined"（或上次倾斜后的保留值） + s "face-up"

# P2 正向：竖持、屏幕朝自己、顶边朝上保持 3 s，再读
# 预期：AccelerometerOrientation 变成 left-up / right-up（本机矩阵 (-1,1,-1) 下竖持 = 一者之一）

# P3 正向：横置（长边水平）保持 3 s，再读
# 预期：normal / bottom-up（180° 反过来是另一个）

# P4 阴性对照（关键）：P3 之后平放不动，连读 3 次、间隔 2 s
# 预期：orientation 值【完全不变】（停在 P3 的值），同时 AccelerometerTilt 回到 "face-up"
#   ⇒ 证明「平放不改 orientation」是 orientation.c:146-147 的 return prev，不是驱动掉线/缓存坏

# P5 旁证（只看日志，不触发任何 action）
journalctl -b -u iio-sensor-proxy | grep -E "Emitted orientation changed" | tail
# 预期：每次 P2/P3 动作各出现一行 "from X to Y"；P4 期间零行
```

预期输出已在本轮部分取得（20:57:28-32 三行 transition + 20:58:17 停 `left-up`），P2/P3/P4 需人工手持；
**不需要**解锁/改 udev/重编/重启服务。若 P2/P3 能出四向值而屏不跟随，才轮到 r71 已登记的 claim/mode 面
（`reports/sensor-autorotate-r71-20261209.md` §0），但用户 21:1x 实测已确认跟随。

## 5. 残留与未验证

1. **12-02 当时的物理姿态无记录** —— 「`normal` 是保留值」是**推断**（依据 `orientation.c:146-147`），非直接观测。
2. **12-02 的精确 iio-sensor-proxy 包版本**未核（`3.9-1` / `-2elden` / `-3elden`；本轮只读命令面不含 apt history）。
   对结论无影响：orientation 计算代码在这三个版本间未变（我方 3 个补丁都不碰它，见 §1 表）。
3. **libssc `gfloat`→`int` 截断的量化误差**未实测（估算 ~6°/LSB），仅在临界姿态标定时有意义。
4. 未复跑物理横置（用户已用自己的实测覆盖）；未启 `G_MESSAGES_DEBUG` 取 phosh 侧 `Orientation changed:` debug 行
   （需重启会话，Q28 风险，本轮禁）。

## 6. Sources

Kept:
- `gitlab.freedesktop.org/hadess/iio-sensor-proxy` tag `3.9`：`src/iio-sensor-proxy.c`（`:217-220` 属性掩码、`:848/:862` accel_changed_func、`:982` 回调分派、`:259/:1169` prev 复位）、`src/orientation.c`（`:86` 35° 阈值、`:146-147` return prev）、`src/drv-ssc-accel.c`（0 处 orient，4253 B）—— 判 ② 的**直接证据**。
- 本地镜像（3.9 + 我方 3 补丁）：`/tmp/iio-verify/src/`（`meson.build:2 version '3.9'`），用于读带补丁后的行号与 `drivers.h` 结构。
- 设备原始读数：`dpkg -l`（`3.9-3elden`/`libssc2 0.4.4-2.1`）、`busctl get-property`（`undefined`→`left-up`、tilt `face-up`）、`journalctl -b -u iio-sensor-proxy`（`1, 0, 9`、`Found SSC accelerometer`、`Emitted orientation changed: undefined→left-up→normal→left-up`）、`udevadm info -q property`（`ssc-accel` in type、矩阵 `-1,0,0;0,1,0;0,0,-1`）。
- `gitlab.gnome.org/World/Phosh/phosh` tag `v0.59.0` `src/rotation-manager.c`：`:123` 唯一取值、`:136-137` undefined 分支、`grep tilt`=0 —— 判 ① 的直接证据。
- 仓内：`build/sync-phosh-20261129/src/rotation-manager.c`（带补丁副本，`match_orientation` 在 `:118`、getter `:129`、映射 `:134-144`、`set_mode` `:865/:877`）、`patches-userland/phosh-reclaim-20261128/000{1,2,3}`（均不碰 orientation）、`patches-userland/iio-sensor-proxy-20261128/README.md`（0001 claim race + 0002/0003 ALS，均不碰 orientation）、`archive/20261219-reports-old/triage-20261202.md:37`、`archive/20261219-reports-old/phosh-reclaim-patch-20261128.md:201`（已记「平放本来就是 undefined」）、`reports/phosh-reclaim-reinstall-r71-20261209.md:114`（**更正对象**）、`archive/20261219-reports-old/sensors-t52-deploy-20261128.md:67`。

Rejected:
- `reports/phosh-reclaim-reinstall-r71-20261209.md:114`「undefined 属 SSC 驱动链不供 orientation 属性的形态」—— 与 §2 源码证据矛盾，已在本报告更正。
- `software-development` 类 SEO/聚合页 —— 无源码级价值，未采用。
