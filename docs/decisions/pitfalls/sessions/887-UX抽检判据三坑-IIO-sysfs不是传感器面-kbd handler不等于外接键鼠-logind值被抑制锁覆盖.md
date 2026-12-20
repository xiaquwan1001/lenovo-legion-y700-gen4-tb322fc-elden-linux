## #887 UX 抽检判据三坑：`/sys/bus/iio/devices` 不是本机传感器面；`kbd` handler ≠ 外接键鼠；logind 的 `HandlePowerKey` 被会话抑制锁覆盖

**日期**：2026-12-10（第七十二轮：新写 `scripts/ux-probe.sh`，首次真机跑出 3 条假红/假绿，当场修口径）
**类别**：判据设计（criterion self-proof）/ 设备面读数

## 事实（三坑，都是「读数取错了面」）

- **S1 传感器判据锚在 IIO sysfs = 假红**。首版判「`ls /sys/bus/iio/devices` 里 iio:device 数 ≥5」，实测只有
   **1**（`spmi-adc5-gen3` = PMIC ADC），据此判 FAIL 并写进台账。取证后证实：**本机传感器走 SSC/QMI**
   （`qrtr-ns` + `hexagonrpcd-patched` + `elden-sensorspd` → `iio-sensor-proxy`），**不落 IIO sysfs**；
   `gdbus call --system --dest net.hadess.SensorProxy … HasAccelerometer/HasAmbientLight` = **true/true**，
   journal 里 ALS lux 实时在流。⇒ 判据面应是 SensorProxy 的 D-Bus 属性，IIO 数量只能当信息行。
- **`kbd` handler 数量 ≠ 外接键鼠**。`/proc/bus/input/devices` 里 `H: Handlers=…kbd` 计数 = 6（`pmic_pwrkey`、
   触摸屏等都算），据此判「键盘类设备在线」= 假绿；同一 boot 里 `I: Bus=0003`（USB）的 input 设备 = **0**
   ⇒ 外接键鼠当轮**根本没插**，相关人肉项应 SKIP 而不是 PASS。
- **logind `HandlePowerKey` 不是「电源键行为」的判据面**。首版写「期望 `ignore`」，实测生效值 `suspend`
   （drop-in 覆盖），据此判 FAIL = **假红**：`systemd-inhibit --list` 里 phosh 与 gsd-media-keys 各持一条
   `handle-power-key … block` 抑制锁 ⇒ logind 那个值根本不生效。正确判据 = **有没有会话侧持有人**。

- **（同轮第二批）`AccelerometerOrientation=undefined` 也不是故障**。首版把它判红，当作「自动旋转失效面」；
   但 `reports/sensor-orientation-undefined-r71-20261209.md` 已定因并**用户实测推翻**：平放/未倾斜 35° 时
   `orientation_calc()` 返回 `prev`（`iio-sensor-proxy` `src/orientation.c:146-147`），初值即 `undefined`；
   phosh 见此值只 `return FALSE`（保持当前 transform）。⇒ 静态读一个属性就判「旋转坏了」= **假红**，
   判据应降为**信息行**，旋转必须靠「人肉把设备转一次」验。

## 修法（已落地）

`scripts/ux-probe.sh`：S1 改用 SensorProxy D-Bus 属性（`HasAccelerometer`/`HasAmbientLight`）；
新增 S4 = `AccelerometerOrientation`（本机实测 **undefined** ⇒ 自动旋转失效的机检面，与本轮取证一致）；
I3/I4 改数 `I: Bus=0003`，0 个即 SKIP；H4 改判「phosh/gsd 持有 `handle-power-key` 抑制锁」，logind 值降为信息行。
自证：`bash scripts/ux-probe.sh --selftest`（坏值必红、好样本不红、空快照必 SKIP）。
S4 已降为信息行（`SKIP`），不再参与判定；修正后复跑 = `PASS 12 / FAIL 0 / SKIP 3`。

## 判据（下次写设备判据时先过这三问）

- 这个面**是不是本机真数据的落点**？（例：传感器看 SensorProxy，不看 `/sys/bus/iio`）
- 这个计数**是不是业务对象**？（例：外接键鼠 = USB 总线设备，不是任意 kbd handler）
- 这个配置值**会不会被上层覆盖**？（例：logind 键位策略被 inhibit 锁覆盖；看持有人而非取值）
